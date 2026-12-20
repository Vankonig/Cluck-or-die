import Foundation
import AVFoundation

// Sonidos 100 % sintetizados por código: se genera el WAV (PCM 16-bit mono)
// en memoria al arrancar y se reproduce con AVAudioPlayer. Cero archivos de
// audio en el bundle, cero dependencias, y si algo fallara en el audio el
// juego simplemente sigue en silencio (todo va con try?).

final class SoundEngine {

    private enum Wave {
        case sine
        case triangle
        case square
        case noise
    }

    private struct Note {
        var freq: Double       // Hz (ignorado en ruido)
        var endFreq: Double    // Hz al final; si es <= 0 se usa freq
        var start: Double      // segundos desde el inicio del sonido
        var duration: Double
        var volume: Double     // 0...1
        var wave: Wave
    }

    private var sounds: [String: Data] = [:]
    private var lastPlayed: [String: Double] = [:]   // solo hilo principal
    var muted: Bool = false
    // Alpha 5: volumen maestro/música persistentes + música en loop.
    // Todo AVAudioPlayer sigue viviendo en `queue` (fuera del main thread);
    // el hilo principal solo encola y actualiza estos valores simples.
    private(set) var masterVolume: Float = 0.85
    private(set) var musicVolume: Float = 0.55
    private var musicTracks: [String: Data] = [:]
    private var musicPlayer: AVAudioPlayer? = nil   // solo la cola
    private var currentMusic: String = ""           // solo hilo principal
    private var desiredMusic: String = ""           // para desmutear
    private var musicDucked = false

    // RONDA 2 de rendimiento (Alpha 3): la medición de CI delataba al audio.
    // Con 85 enemigos, "enemigos" costaba 0,12 ms/frame pero armas 6,27,
    // proyectiles 2,70 y drops 2,50 — y el único trabajo que esas tres
    // secciones tienen y enemigos no es AVAudioPlayer. La cuenta cuadra a
    // ~7-11 ms por sonido que pasaba el intervalo en el simulador de CI:
    // play() en el hilo principal, y encima, en cuanto la lista de voces
    // llegaba a 10, CADA sonido la filtraba preguntando isPlaying a los 10
    // reproductores (10 consultas a CoreAudio por picotazo, bala o maíz).
    // En un iPhone play() es mucho más barato, pero sigue siendo trabajo
    // síncrono de CoreAudio en mitad del frame, decenas de veces por segundo
    // con minigun + maíz + críticos: exactamente la clase de tirón que
    // William nota. Ahora:
    //  · Todo AVAudioPlayer vive en UNA cola serial propia; el hilo
    //    principal solo pasa la puerta de intervalos y encola (microsegundos).
    //  · Cero isPlaying: cada voz recuerda hasta cuándo suena (duración del
    //    WAV / tono), así que el tope de voces y el reciclado son comparaciones
    //    de Double, no IPC.
    //  · Si la cola se atrasa (simulador lento), un sonido frecuente que
    //    llega >0,15 s tarde se descarta en vez de sonar descolgado; los
    //    importantes (minInterval 0: victoria, cofre, nivel) nunca se tiran.
    //  · Pool con tope de verdad: antes, con 6 reproductores ocupados, cada
    //    llamada creaba y decodificaba un AVAudioPlayer nuevo que ni entraba
    //    al pool. Ahora se roba la voz que antes termina.
    //  · enableRate se enciende al CREAR, antes de prepareToPlay (como pide
    //    Apple); antes se tocaba en cada play con pitch, sobre un reproductor
    //    ya preparado.
    private let queue = DispatchQueue(label: "cluck.sound", qos: .userInitiated)

    private final class Voice {
        let player: AVAudioPlayer
        var until: Double = 0      // systemUptime en que deja de sonar
        init(_ player: AVAudioPlayer) { self.player = player }
    }
    private var pool: [String: [Voice]] = [:]        // solo la cola
    private var allVoices: [Voice] = []               // solo la cola

    // Contadores para CLUCK_PERF: cuánto bloquea CoreAudio de verdad, medido
    // dentro de la cola. Si el próximo CI enseña sndMs alto y arm/pro/dro
    // desplomados, la causa raíz queda demostrada, no opinada.
    private let statsLock = NSLock()
    private var statPlays = 0
    private var statSeconds = 0.0
    private var statMax = 0.0
    private var statCreated = 0
    private var statDropped = 0

    func resetStats() {
        statsLock.lock()
        statPlays = 0; statSeconds = 0; statMax = 0
        statCreated = 0; statDropped = 0
        statsLock.unlock()
    }

    /// (sonidos, ms medios por sonido en la cola, peor en ms, creados, tirados)
    func stats() -> (plays: Int, meanMs: Double, maxMs: Double, created: Int, dropped: Int) {
        statsLock.lock()
        defer { statsLock.unlock() }
        let mean = statPlays > 0 ? statSeconds / Double(statPlays) * 1000 : 0
        return (statPlays, mean, statMax * 1000, statCreated, statDropped)
    }

    init() {
        // Ambient: respeta el interruptor de silencio y no corta la música
        // que el jugador tenga puesta.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        let defaults = UserDefaults.standard
        muted = defaults.bool(forKey: "cluck.muted")
        if defaults.object(forKey: "cluck.volume") != nil {
            masterVolume = min(1, max(0, defaults.float(forKey: "cluck.volume")))
        }
        if defaults.object(forKey: "cluck.musicVolume") != nil {
            musicVolume = min(1, max(0, defaults.float(forKey: "cluck.musicVolume")))
        }
        buildSounds()
        buildMusic()
    }

    // MARK: - Reproducción

    /// Reproduce un sonido por nombre. `minInterval` evita ametralladoras de
    /// sonidos repetidos (maíz, picotazos) cuando hay 100 enemigos.
    /// Se llama desde el hilo principal y vuelve enseguida: la puerta de
    /// intervalos se decide aquí (para que el ritmo sea el del juego, no el
    /// de la cola) y CoreAudio trabaja en su cola serial.
    func play(_ name: String, minInterval: Double = 0.06, volume: Float = 1.0, varyPitch: Bool = false) {
        if muted { return }
        guard let data = sounds[name] else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if let last = lastPlayed[name], now - last < minInterval { return }
        lastPlayed[name] = now
        let droppable = minInterval > 0
        let scaledVolume = volume * masterVolume
        queue.async { [weak self] in
            self?.playOnQueue(name: name, data: data, enqueuedAt: now,
                              droppable: droppable, volume: scaledVolume,
                              varyPitch: varyPitch)
        }
    }

    /// Solo en la cola de sonido. Sin isPlaying y sin crear reproductores
    /// salvo que el pool de ese sonido aún no tenga sus 4 voces.
    private func playOnQueue(name: String, data: Data, enqueuedAt: Double,
                             droppable: Bool, volume: Float, varyPitch: Bool) {
        let start = ProcessInfo.processInfo.systemUptime
        if droppable && start - enqueuedAt > 0.15 {
            statsLock.lock(); statDropped += 1; statsLock.unlock()
            return   // llegó tarde: un picotazo de hace 0,2 s solo despista
        }
        // 10 voces sonando como mucho, contadas por reloj propio.
        var active = 0
        for voice in allVoices where voice.until > start { active += 1 }
        if active >= 10 { return }

        let voices = pool[name] ?? []
        let voice: Voice
        if let idle = voices.first(where: { $0.until <= start }) {
            voice = idle
        } else if voices.count < 4, let fresh = makeVoice(data) {
            voice = fresh
            pool[name, default: []].append(fresh)
            allVoices.append(fresh)
        } else if let oldest = voices.min(by: { $0.until < $1.until }) {
            voice = oldest   // robar la que antes termina, no decodificar otro WAV
        } else {
            return
        }

        let player = voice.player
        player.currentTime = 0
        player.volume = volume
        let rate: Float = varyPitch ? Float.random(in: 0.92...1.10) : 1.0
        player.rate = rate
        player.play()
        voice.until = start + player.duration / Double(max(0.5, rate)) + 0.02

        let spent = ProcessInfo.processInfo.systemUptime - start
        statsLock.lock()
        statPlays += 1
        statSeconds += spent
        statMax = max(statMax, spent)
        statsLock.unlock()
    }

    private func makeVoice(_ data: Data) -> Voice? {
        guard let player = try? AVAudioPlayer(data: data) else { return nil }
        player.enableRate = true    // antes de preparar, como pide Apple
        player.prepareToPlay()
        statsLock.lock(); statCreated += 1; statsLock.unlock()
        return Voice(player)
    }

    // MARK: - Volumen / mute / música (Alpha 5)

    func setMasterVolume(_ value: Float) {
        masterVolume = min(1, max(0, value))
        UserDefaults.standard.set(masterVolume, forKey: "cluck.volume")
    }

    func setMusicVolume(_ value: Float) {
        musicVolume = min(1, max(0, value))
        UserDefaults.standard.set(musicVolume, forKey: "cluck.musicVolume")
        applyMusicVolumeOnQueue()
    }

    func setMuted(_ value: Bool) {
        muted = value
        UserDefaults.standard.set(value, forKey: "cluck.muted")
        if value {
            queue.async { [weak self] in self?.musicPlayer?.pause() }
        } else if !desiredMusic.isEmpty {
            let track = desiredMusic
            currentMusic = ""
            playMusic(track)
        }
    }

    /// El mute legacy de la escena escribe `muted` directo: esto sincroniza.
    func a5MuteChanged() { setMuted(muted) }

    func setMusicDucked(_ ducked: Bool) {
        musicDucked = ducked
        applyMusicVolumeOnQueue()
    }

    private func applyMusicVolumeOnQueue() {
        let volume = musicVolume * masterVolume * (musicDucked ? 0.35 : 1.0)
        queue.async { [weak self] in self?.musicPlayer?.volume = volume }
    }

    /// Loop corto sintetizado por contexto/personaje/evento. Dedupe por
    /// nombre; respeta mute (recuerda el deseado) y corre en la cola.
    func playMusic(_ name: String) {
        desiredMusic = name
        if muted { return }
        if currentMusic == name { return }
        guard let data = musicTracks[name] else { return }
        currentMusic = name
        let volume = musicVolume * masterVolume * (musicDucked ? 0.35 : 1.0)
        queue.async { [weak self] in
            guard let self = self else { return }
            self.musicPlayer?.stop()
            guard let player = try? AVAudioPlayer(data: data) else { return }
            player.numberOfLoops = -1
            player.volume = volume
            player.prepareToPlay()
            player.play()
            self.musicPlayer = player
        }
    }

    func stopMusic() {
        desiredMusic = ""
        currentMusic = ""
        queue.async { [weak self] in
            self?.musicPlayer?.stop()
            self?.musicPlayer = nil
        }
    }

    var currentMusicName: String { currentMusic }
    var desiredMusicName: String { desiredMusic }

    /// Catálogo para el smoke: nombres, duración (s) y volumen configurado.
    func a5CatalogReport() -> (sfx: [String: Double], music: [String: Double],
                               master: Float, musicVolume: Float, muted: Bool) {
        func durations(_ catalog: [String: Data]) -> [String: Double] {
            var result: [String: Double] = [:]
            for (name, data) in catalog {
                // WAV PCM16 mono 22050: duración desde el tamaño de datos.
                result[name] = Double(max(0, data.count - 44)) / 2.0 / 22050.0
            }
            return result
        }
        return (durations(sounds), durations(musicTracks),
                masterVolume, musicVolume, muted)
    }

    /// Un reproductor decodificado por sonido, en el splash: que la primera
    /// explosión no pague su WAV en mitad de la horda (Alpha 3). En la cola,
    /// para que el pool tenga un solo dueño.
    func prewarm() {
        let catalog = sounds
        queue.async { [weak self] in
            guard let self = self else { return }
            for (name, data) in catalog where self.pool[name] == nil {
                if let voice = self.makeVoice(data) {
                    self.pool[name] = [voice]
                    self.allVoices.append(voice)
                }
            }
        }
    }

    // MARK: - Catálogo de sonidos

    private func note(_ freq: Double, end: Double = 0, at start: Double = 0,
                      dur: Double, vol: Double = 0.5, wave: Wave = .sine) -> Note {
        return Note(freq: freq, endFreq: end, start: start, duration: dur, volume: vol, wave: wave)
    }

    private func buildSounds() {
        // Picotazo: "toc" corto y seco que baja de tono.
        sounds["peck"] = render([
            note(920, end: 420, dur: 0.07, vol: 0.45, wave: .triangle),
            note(0, dur: 0.03, vol: 0.18, wave: .noise)
        ])
        // Maíz: blip dorado, sube con la variación de pitch.
        sounds["corn"] = render([
            note(1318, end: 1975, dur: 0.09, vol: 0.32, wave: .sine)
        ])
        // Corazón: dos notas dulces.
        sounds["heart"] = render([
            note(659, dur: 0.12, vol: 0.4),
            note(988, at: 0.09, dur: 0.18, vol: 0.4)
        ])
        // Subir de nivel: arpegio triunfal.
        sounds["levelup"] = render([
            note(523, dur: 0.14, vol: 0.42, wave: .triangle),
            note(659, at: 0.08, dur: 0.14, vol: 0.42, wave: .triangle),
            note(784, at: 0.16, dur: 0.14, vol: 0.42, wave: .triangle),
            note(1047, at: 0.24, dur: 0.30, vol: 0.5, wave: .triangle),
            note(2093, at: 0.24, dur: 0.30, vol: 0.14, wave: .sine)
        ])
        // Daño al pollo: cacareo de dolor, cuadrado y descendente.
        sounds["hurt"] = render([
            note(740, end: 330, dur: 0.13, vol: 0.34, wave: .square),
            note(880, end: 440, at: 0.05, dur: 0.10, vol: 0.20, wave: .square)
        ])
        // Cacareo sónico: ¡CO-CO-RO-CÓ! en miniatura.
        sounds["cluck"] = render([
            note(660, end: 520, dur: 0.07, vol: 0.36, wave: .square),
            note(660, end: 520, at: 0.09, dur: 0.07, vol: 0.36, wave: .square),
            note(990, end: 1320, at: 0.18, dur: 0.16, vol: 0.40, wave: .square)
        ])
        // Huevo explosivo: golpe grave + ruido.
        sounds["egg"] = render([
            note(150, end: 55, dur: 0.20, vol: 0.65, wave: .sine),
            note(0, dur: 0.16, vol: 0.35, wave: .noise)
        ])
        // Enemigo derrotado: puf suave.
        sounds["pop"] = render([
            note(420, end: 140, dur: 0.09, vol: 0.28, wave: .triangle),
            note(0, dur: 0.05, vol: 0.10, wave: .noise)
        ])
        // Crítico: destello agudo.
        sounds["crit"] = render([
            note(1760, end: 2637, dur: 0.10, vol: 0.26, wave: .sine)
        ])
        // Pluma boomerang: silbido.
        sounds["feather"] = render([
            note(700, end: 1500, dur: 0.14, vol: 0.14, wave: .sine)
        ])
        // Aviso de oleada / jefe: cuerno grave de granja.
        sounds["horn"] = render([
            note(196, dur: 0.42, vol: 0.45, wave: .square),
            note(147, dur: 0.42, vol: 0.40, wave: .square),
            note(196, at: 0.48, dur: 0.55, vol: 0.48, wave: .square),
            note(98, at: 0.48, dur: 0.55, vol: 0.45, wave: .sine)
        ])
        // Victoria: fanfarria de corral.
        sounds["victory"] = render([
            note(523, dur: 0.16, vol: 0.45, wave: .triangle),
            note(523, at: 0.16, dur: 0.16, vol: 0.45, wave: .triangle),
            note(523, at: 0.32, dur: 0.16, vol: 0.45, wave: .triangle),
            note(659, at: 0.48, dur: 0.42, vol: 0.5, wave: .triangle),
            note(784, at: 0.72, dur: 0.20, vol: 0.45, wave: .triangle),
            note(659, at: 0.92, dur: 0.20, vol: 0.45, wave: .triangle),
            note(1047, at: 1.12, dur: 0.70, vol: 0.55, wave: .triangle),
            note(523, at: 1.12, dur: 0.70, vol: 0.30, wave: .sine),
            note(784, at: 1.12, dur: 0.70, vol: 0.25, wave: .sine)
        ])
        // Derrota: tres notas que se apagan.
        sounds["defeat"] = render([
            note(392, dur: 0.30, vol: 0.42, wave: .triangle),
            note(370, at: 0.30, dur: 0.30, vol: 0.42, wave: .triangle),
            note(311, at: 0.60, dur: 0.80, vol: 0.45, wave: .triangle),
            note(156, at: 0.60, dur: 0.80, vol: 0.30, wave: .sine)
        ])
        // ---- Alpha 2 ----
        // Cacareo de estudio (splash): el gallo entero, con orgullo.
        sounds["gallo"] = render([
            note(660, end: 540, dur: 0.09, vol: 0.36, wave: .square),
            note(660, end: 540, at: 0.12, dur: 0.09, vol: 0.36, wave: .square),
            note(880, end: 1320, at: 0.24, dur: 0.34, vol: 0.42, wave: .square),
            note(440, end: 660, at: 0.24, dur: 0.34, vol: 0.20, wave: .triangle),
            note(0, at: 0.24, dur: 0.10, vol: 0.08, wave: .noise)
        ])
        // Escopeta de maíz: fogonazo grave y ancho.
        sounds["escopeta"] = render([
            note(0, dur: 0.20, vol: 0.72, wave: .noise),
            note(120, end: 48, dur: 0.22, vol: 0.70, wave: .sine),
            note(0, at: 0.13, dur: 0.05, vol: 0.20, wave: .noise)
        ])
        // Rifle de huevos: chasquido seco y preciso.
        sounds["rifle"] = render([
            note(0, dur: 0.09, vol: 0.55, wave: .noise),
            note(210, end: 80, dur: 0.11, vol: 0.55, wave: .sine),
            note(2400, end: 1400, dur: 0.05, vol: 0.16, wave: .square)
        ])
        // Minigun de plumas: tic-tic-tic, corto para no cansar a 12/s.
        sounds["minigun"] = render([
            note(0, dur: 0.045, vol: 0.34, wave: .noise),
            note(340, end: 160, dur: 0.05, vol: 0.32, wave: .triangle)
        ])
        // Granada saliendo: "tump" hueco que sube.
        sounds["granada"] = render([
            note(180, end: 420, dur: 0.16, vol: 0.50, wave: .sine),
            note(0, dur: 0.07, vol: 0.22, wave: .noise)
        ])
        // Explosión de granada.
        sounds["explosion"] = render([
            note(95, end: 38, dur: 0.38, vol: 0.80, wave: .sine),
            note(0, dur: 0.30, vol: 0.55, wave: .noise)
        ])
        // Bomba de pajar: la grande.
        sounds["bomba"] = render([
            note(70, end: 28, dur: 0.80, vol: 0.90, wave: .sine),
            note(0, dur: 0.65, vol: 0.65, wave: .noise),
            note(0, at: 0.08, dur: 0.40, vol: 0.35, wave: .noise)
        ])
        // Pickup bueno: dos blips dorados.
        sounds["pickup"] = render([
            note(1047, dur: 0.10, vol: 0.36, wave: .triangle),
            note(1568, at: 0.07, dur: 0.20, vol: 0.38, wave: .triangle)
        ])
        // Cofre / huevo de oro: arpegio de tesoro.
        sounds["cofre"] = render([
            note(784, dur: 0.12, vol: 0.38, wave: .triangle),
            note(988, at: 0.08, dur: 0.12, vol: 0.38, wave: .triangle),
            note(1319, at: 0.16, dur: 0.30, vol: 0.44, wave: .triangle),
            note(2637, at: 0.16, dur: 0.30, vol: 0.14, wave: .sine)
        ])
        // Pajar rompiéndose: paja seca.
        sounds["pajar"] = render([
            note(0, dur: 0.22, vol: 0.48, wave: .noise),
            note(240, end: 90, dur: 0.14, vol: 0.34, wave: .triangle)
        ])
        // Escudo: campanita metálica.
        sounds["escudo"] = render([
            note(1568, dur: 0.26, vol: 0.32, wave: .sine),
            note(2093, dur: 0.20, vol: 0.18, wave: .sine),
            note(784, dur: 0.26, vol: 0.16, wave: .triangle)
        ])
        // Botón de menú.
        sounds["tap"] = render([
            note(880, end: 1175, dur: 0.08, vol: 0.3, wave: .triangle)
        ])
        // ---- Alpha 5: UI / meta / pickups ----
        sounds["ui_open"] = render([note(660, end: 990, dur: 0.12, vol: 0.3, wave: .triangle)])
        sounds["ui_back"] = render([note(660, end: 440, dur: 0.12, vol: 0.3, wave: .triangle)])
        sounds["coin"] = render([
            note(1568, dur: 0.08, vol: 0.34), note(2093, at: 0.06, dur: 0.16, vol: 0.34)])
        sounds["buy"] = render([
            note(784, dur: 0.1, vol: 0.36, wave: .triangle),
            note(1047, at: 0.08, dur: 0.1, vol: 0.36, wave: .triangle),
            note(1568, at: 0.16, dur: 0.22, vol: 0.4, wave: .triangle)])
        sounds["equip"] = render([note(1047, end: 1319, dur: 0.12, vol: 0.32, wave: .triangle)])
        sounds["unlock"] = render([
            note(523, dur: 0.14, vol: 0.4, wave: .triangle),
            note(784, at: 0.12, dur: 0.14, vol: 0.4, wave: .triangle),
            note(1047, at: 0.24, dur: 0.3, vol: 0.46, wave: .triangle),
            note(1568, at: 0.24, dur: 0.3, vol: 0.2)])
        sounds["mission"] = render([
            note(880, dur: 0.12, vol: 0.36, wave: .triangle),
            note(1175, at: 0.1, dur: 0.2, vol: 0.38, wave: .triangle)])
        sounds["achievement"] = render([
            note(659, dur: 0.12, vol: 0.38, wave: .triangle),
            note(880, at: 0.1, dur: 0.12, vol: 0.38, wave: .triangle),
            note(1319, at: 0.2, dur: 0.32, vol: 0.44, wave: .triangle)])
        sounds["magnet"] = render([note(440, end: 1320, dur: 0.28, vol: 0.3, wave: .sine)])
        sounds["star"] = render([
            note(1319, dur: 0.1, vol: 0.34), note(1760, at: 0.08, dur: 0.18, vol: 0.34)])
        sounds["chili"] = render([note(520, end: 1560, dur: 0.2, vol: 0.36, wave: .square)])
        sounds["coffee"] = render([note(880, end: 1760, dur: 0.18, vol: 0.3, wave: .triangle)])
        sounds["goldenegg"] = render([
            note(1047, dur: 0.1, vol: 0.38, wave: .triangle),
            note(1568, at: 0.08, dur: 0.24, vol: 0.4, wave: .triangle)])
        // ---- Alpha 5: armas (todas) ----
        sounds["picotazo"] = sounds["peck"]
        sounds["huevos"] = sounds["egg"]
        sounds["plumas"] = sounds["feather"]
        sounds["cacareo"] = sounds["cluck"]
        sounds["pollitos"] = render([
            note(1568, end: 2093, dur: 0.08, vol: 0.28, wave: .square),
            note(1568, end: 2093, at: 0.1, dur: 0.08, vol: 0.28, wave: .square)])
        sounds["tornado"] = render([note(300, end: 900, dur: 0.34, vol: 0.26, wave: .noise)])
        sounds["leche"] = render([note(700, end: 420, dur: 0.2, vol: 0.3, wave: .sine),
                                  note(0, dur: 0.12, vol: 0.14, wave: .noise)])
        sounds["campana"] = render([
            note(1568, dur: 0.34, vol: 0.36), note(2093, dur: 0.26, vol: 0.2),
            note(784, dur: 0.34, vol: 0.18, wave: .triangle)])
        sounds["lazo"] = render([note(500, end: 1500, dur: 0.18, vol: 0.26, wave: .triangle)])
        sounds["herradura"] = render([
            note(2093, dur: 0.16, vol: 0.3), note(2637, at: 0.05, dur: 0.14, vol: 0.22)])
        sounds["macana"] = render([
            note(220, end: 90, dur: 0.16, vol: 0.5, wave: .triangle),
            note(0, dur: 0.08, vol: 0.24, wave: .noise)])
        sounds["raices"] = render([
            note(147, end: 98, dur: 0.34, vol: 0.42, wave: .triangle),
            note(0, at: 0.05, dur: 0.24, vol: 0.2, wave: .noise)])
        sounds["manzana"] = render([
            note(880, end: 660, dur: 0.1, vol: 0.32, wave: .triangle),
            note(0, at: 0.08, dur: 0.14, vol: 0.3, wave: .noise)])
        sounds["cuerno"] = render([
            note(392, dur: 0.3, vol: 0.42, wave: .square),
            note(523, at: 0.12, dur: 0.3, vol: 0.36, wave: .square)])
        sounds["silbato"] = render([
            note(2637, dur: 0.1, vol: 0.3), note(2637, at: 0.14, dur: 0.16, vol: 0.3)])
        sounds["lengua"] = render([
            note(900, end: 300, dur: 0.14, vol: 0.34, wave: .sine),
            note(500, end: 1200, at: 0.1, dur: 0.1, vol: 0.26, wave: .sine)])
        sounds["charco"] = render([
            note(320, end: 180, dur: 0.22, vol: 0.3, wave: .sine),
            note(0, at: 0.05, dur: 0.18, vol: 0.18, wave: .noise)])
        sounds["chispa"] = render([
            note(2400, end: 900, dur: 0.09, vol: 0.3, wave: .square),
            note(0, dur: 0.07, vol: 0.22, wave: .noise)])
        sounds["bobina"] = render([
            note(180, end: 720, dur: 0.26, vol: 0.34, wave: .triangle),
            note(1440, at: 0.2, dur: 0.14, vol: 0.24, wave: .square)])
        sounds["agua"] = render([
            note(0, dur: 0.24, vol: 0.3, wave: .noise),
            note(900, end: 480, dur: 0.22, vol: 0.24, wave: .sine)])
        sounds["lanza"] = render([
            note(0, dur: 0.16, vol: 0.26, wave: .noise),
            note(1568, at: 0.12, dur: 0.14, vol: 0.3, wave: .triangle)])
        sounds["hielo"] = render([
            note(2637, end: 1568, dur: 0.16, vol: 0.3, wave: .triangle),
            note(0, dur: 0.1, vol: 0.2, wave: .noise),
            note(3136, at: 0.06, dur: 0.12, vol: 0.2, wave: .sine)])
        sounds["nieve"] = render([
            note(0, dur: 0.2, vol: 0.3, wave: .noise),
            note(420, end: 210, dur: 0.18, vol: 0.3, wave: .sine)])
        sounds["toc"] = render([note(620, end: 380, dur: 0.07, vol: 0.36, wave: .triangle)])
        sounds["tump"] = render([note(180, end: 80, dur: 0.14, vol: 0.48, wave: .sine)])
        // ---- Alpha 5: niveles / jefes / clima ----
        sounds["crow"] = render([
            note(880, end: 620, dur: 0.12, vol: 0.34, wave: .square),
            note(880, end: 620, at: 0.16, dur: 0.14, vol: 0.3, wave: .square)])
        sounds["scarecrow"] = render([
            note(0, dur: 0.3, vol: 0.4, wave: .noise),
            note(196, end: 147, dur: 0.34, vol: 0.4, wave: .triangle)])
        sounds["saw"] = render([
            note(1400, end: 2200, dur: 0.4, vol: 0.24, wave: .square),
            note(0, dur: 0.4, vol: 0.3, wave: .noise)])
        sounds["cleaver"] = render([
            note(2400, end: 900, dur: 0.14, vol: 0.36, wave: .square),
            note(0, at: 0.1, dur: 0.1, vol: 0.3, wave: .noise)])
        sounds["freezer"] = render([note(120, dur: 0.5, vol: 0.3, wave: .sine),
                                    note(240, dur: 0.5, vol: 0.14, wave: .sine)])
        sounds["hook"] = render([note(1760, dur: 0.22, vol: 0.26),
                                 note(2349, at: 0.06, dur: 0.18, vol: 0.18)])
        sounds["coqui"] = render([
            note(2093, dur: 0.07, vol: 0.3), note(2637, at: 0.11, dur: 0.12, vol: 0.32)])
        sounds["root"] = render([
            note(98, end: 65, dur: 0.42, vol: 0.5, wave: .triangle),
            note(0, dur: 0.3, vol: 0.26, wave: .noise)])
        sounds["heart_tree"] = render([
            note(523, dur: 0.22, vol: 0.38, wave: .sine),
            note(784, at: 0.16, dur: 0.34, vol: 0.38, wave: .sine)])
        sounds["corruption"] = render([
            note(110, end: 55, dur: 0.9, vol: 0.55, wave: .square),
            note(117, end: 58, dur: 0.9, vol: 0.4, wave: .square),
            note(0, dur: 0.7, vol: 0.3, wave: .noise)])
        sounds["chef_phase"] = render([
            note(196, dur: 0.3, vol: 0.48, wave: .square),
            note(185, at: 0.26, dur: 0.44, vol: 0.48, wave: .square)])
        sounds["weather"] = render([note(0, dur: 0.6, vol: 0.22, wave: .noise),
                                    note(440, end: 660, dur: 0.4, vol: 0.16, wave: .sine)])
        // ---- Niveles 5-7: cementerio / rio / cocina ----
        sounds["ghost"] = render([
            note(880, end: 1320, dur: 0.34, vol: 0.22, wave: .sine),
            note(1175, end: 784, at: 0.22, dur: 0.4, vol: 0.18, wave: .sine)])
        sounds["grave"] = render([
            note(82, end: 49, dur: 0.5, vol: 0.55, wave: .triangle),
            note(0, dur: 0.42, vol: 0.34, wave: .noise)])
        sounds["llorona_cry"] = render([
            note(1047, end: 1568, dur: 0.34, vol: 0.34, wave: .sine),
            note(1568, end: 880, at: 0.3, dur: 0.55, vol: 0.36, wave: .sine),
            note(784, end: 523, at: 0.78, dur: 0.6, vol: 0.3, wave: .sine)])
        sounds["bell_dead"] = render([
            note(523, dur: 0.7, vol: 0.42, wave: .sine),
            note(784, dur: 0.55, vol: 0.24, wave: .sine),
            note(392, at: 0.36, dur: 0.7, vol: 0.36, wave: .sine)])
        sounds["splash"] = render([
            note(0, dur: 0.3, vol: 0.4, wave: .noise),
            note(620, end: 310, dur: 0.24, vol: 0.24, wave: .sine)])
        sounds["river"] = render([
            note(0, dur: 0.8, vol: 0.3, wave: .noise),
            note(392, end: 587, dur: 0.7, vol: 0.16, wave: .sine),
            note(587, end: 440, at: 0.3, dur: 0.5, vol: 0.13, wave: .sine)])
        sounds["caiman_snap"] = render([
            note(0, dur: 0.09, vol: 0.65, wave: .noise),
            note(147, end: 65, dur: 0.3, vol: 0.55, wave: .square),
            note(0, at: 0.16, dur: 0.09, vol: 0.55, wave: .noise)])
        sounds["stove_fire"] = render([
            note(0, dur: 0.5, vol: 0.42, wave: .noise),
            note(220, end: 440, dur: 0.42, vol: 0.18, wave: .triangle)])
        sounds["pot_boil"] = render([
            note(330, end: 495, dur: 0.16, vol: 0.26, wave: .sine),
            note(440, end: 660, at: 0.14, dur: 0.16, vol: 0.24, wave: .sine),
            note(0, dur: 0.36, vol: 0.16, wave: .noise)])
        sounds["kitchen_clang"] = render([
            note(2093, dur: 0.3, vol: 0.34, wave: .square),
            note(1568, at: 0.07, dur: 0.34, vol: 0.28, wave: .square),
            note(0, dur: 0.12, vol: 0.2, wave: .noise)])
    }

    // MARK: - Música sintetizada (loops cortos por contexto)

    private func midi(_ value: Int) -> Double {
        440.0 * pow(2.0, Double(value - 69) / 12.0)
    }

    /// Secuenciador de 32 pasos: bajo + melodía (0 = silencio), volumen bajo
    /// para convivir con los SFX. Loop de ~7-9 s según BPM.
    private func musicLoop(bpm: Double, bass: [Int], lead: [Int],
                           bassWave: Wave = .triangle,
                           leadWave: Wave = .triangle) -> Data {
        let step = 60.0 / bpm / 2.0   // corcheas
        var notes: [Note] = []
        for i in 0..<32 {
            let b = bass[i % bass.count]
            if b > 0 {
                notes.append(note(midi(b), at: Double(i) * step,
                                  dur: step * 1.8, vol: 0.20, wave: bassWave))
            }
            let l = lead[i % lead.count]
            if l > 0 {
                notes.append(note(midi(l), at: Double(i) * step,
                                  dur: step * 1.5, vol: 0.15, wave: leadWave))
                notes.append(note(midi(l) * 2, at: Double(i) * step,
                                  dur: step, vol: 0.04, wave: .sine))
            }
        }
        return render(notes)
    }

    private func buildMusic() {
        // Menú western tranquilo (La menor), granja alegre, maizal folk,
        // carnicería tensa, Ceiba pentatónica, Luna oscura, mini-jefe,
        // Chef, Quebrantador y Caona.
        musicTracks["menu"] = musicLoop(bpm: 92,
            bass: [45, 0, 52, 0, 43, 0, 50, 0, 41, 0, 48, 0, 40, 0, 47, 0],
            lead: [69, 0, 72, 0, 76, 0, 72, 0, 67, 0, 71, 0, 64, 0, 0, 0])
        musicTracks["granja"] = musicLoop(bpm: 118,
            bass: [48, 0, 55, 0, 45, 0, 52, 0, 43, 0, 50, 0, 47, 0, 55, 0],
            lead: [72, 76, 79, 76, 74, 72, 69, 72, 71, 74, 79, 74, 72, 0, 67, 0])
        musicTracks["maizal"] = musicLoop(bpm: 104,
            bass: [50, 0, 57, 0, 48, 0, 55, 0, 46, 0, 53, 0, 48, 0, 57, 0],
            lead: [74, 0, 78, 81, 78, 74, 71, 0, 72, 0, 76, 79, 76, 72, 69, 0])
        musicTracks["carniceria"] = musicLoop(bpm: 126,
            bass: [40, 40, 0, 46, 40, 40, 0, 51, 39, 39, 0, 45, 38, 0, 50, 0],
            lead: [64, 0, 63, 0, 70, 0, 63, 0, 62, 0, 68, 0, 75, 0, 70, 0],
            bassWave: .square, leadWave: .square)
        musicTracks["ceiba"] = musicLoop(bpm: 88,
            bass: [43, 0, 50, 0, 45, 0, 52, 0, 41, 0, 48, 0, 43, 0, 0, 0],
            lead: [67, 0, 72, 0, 76, 0, 79, 76, 72, 0, 69, 0, 67, 0, 0, 0],
            leadWave: .sine)
        musicTracks["luna"] = musicLoop(bpm: 112,
            bass: [38, 0, 38, 45, 36, 0, 36, 43, 34, 0, 41, 0, 38, 0, 44, 0],
            lead: [62, 0, 65, 0, 69, 65, 62, 0, 60, 0, 64, 0, 68, 0, 0, 0],
            bassWave: .square)
        musicTracks["mini"] = musicLoop(bpm: 132,
            bass: [45, 45, 52, 45, 43, 43, 50, 43, 41, 41, 48, 41, 40, 47, 52, 0],
            lead: [69, 72, 76, 72, 67, 71, 74, 71, 65, 69, 72, 69, 76, 0, 72, 0],
            bassWave: .square, leadWave: .square)
        musicTracks["chef"] = musicLoop(bpm: 138,
            bass: [40, 0, 47, 40, 39, 0, 46, 39, 38, 0, 45, 38, 37, 44, 51, 0],
            lead: [64, 67, 70, 67, 63, 66, 69, 66, 62, 65, 68, 65, 75, 0, 70, 0],
            bassWave: .square, leadWave: .square)
        musicTracks["quebrantador"] = musicLoop(bpm: 96,
            bass: [33, 0, 33, 39, 32, 0, 38, 0, 31, 0, 37, 0, 33, 0, 40, 0],
            lead: [57, 0, 58, 0, 63, 0, 58, 0, 56, 0, 62, 0, 69, 0, 0, 0],
            bassWave: .square, leadWave: .sine)
        // Cementerio: menor lenta con campana; Rio: pentatonica que fluye;
        // Cocina: rapida y picante; Llorona/Caiman: jefes 5 y 6.
        musicTracks["cementerio"] = musicLoop(bpm: 76,
            bass: [38, 0, 0, 45, 36, 0, 0, 43, 34, 0, 0, 41, 36, 0, 0, 0],
            lead: [62, 0, 0, 65, 0, 0, 69, 0, 67, 0, 0, 65, 62, 0, 0, 0],
            bassWave: .sine, leadWave: .sine)
        musicTracks["rio"] = musicLoop(bpm: 108,
            bass: [43, 0, 50, 0, 48, 0, 55, 0, 45, 0, 52, 0, 43, 0, 50, 0],
            lead: [67, 72, 76, 79, 76, 72, 74, 72, 69, 74, 79, 81, 79, 76, 72, 0],
            leadWave: .sine)
        musicTracks["cocina"] = musicLoop(bpm: 134,
            bass: [41, 41, 0, 48, 41, 41, 0, 53, 39, 39, 0, 46, 41, 0, 55, 0],
            lead: [65, 0, 69, 72, 70, 69, 65, 0, 63, 0, 67, 70, 72, 0, 77, 0],
            bassWave: .square, leadWave: .square)
        musicTracks["llorona"] = musicLoop(bpm: 84,
            bass: [33, 0, 33, 0, 32, 0, 38, 0, 31, 0, 31, 0, 36, 0, 0, 0],
            lead: [69, 0, 0, 68, 0, 0, 63, 0, 62, 0, 0, 61, 57, 0, 0, 0],
            bassWave: .sine, leadWave: .sine)
        musicTracks["caiman"] = musicLoop(bpm: 122,
            bass: [36, 36, 0, 43, 36, 36, 0, 48, 34, 34, 0, 41, 36, 0, 46, 0],
            lead: [60, 0, 63, 0, 67, 0, 63, 0, 58, 0, 62, 0, 70, 0, 67, 0],
            bassWave: .square, leadWave: .square)
        musicTracks["caona"] = musicLoop(bpm: 100,
            bass: [45, 0, 52, 0, 48, 0, 55, 0, 43, 0, 50, 0, 45, 0, 0, 0],
            lead: [69, 0, 76, 0, 79, 76, 72, 0, 74, 0, 79, 0, 81, 0, 76, 0],
            leadWave: .sine)
    }

    // MARK: - Síntesis WAV

    private func render(_ notes: [Note]) -> Data {
        let sampleRate: Double = 22050
        var total: Double = 0.05
        for n in notes {
            total = max(total, n.start + n.duration + 0.03)
        }
        let count = Int(total * sampleRate)
        var samples = [Double](repeating: 0.0, count: count)

        for (index, n) in notes.enumerated() {
            let first = Int(n.start * sampleRate)
            let length = Int(n.duration * sampleRate)
            if length <= 0 { continue }
            let endFreq = n.endFreq > 0 ? n.endFreq : n.freq
            var phase: Double = 0
            // Ruido determinista (LCG) para no depender de nada externo.
            var seed: UInt64 = 88172645463325252 &+ UInt64(index + 1) &* 2654435761
            var smoothedNoise: Double = 0

            for i in 0..<length {
                let position = first + i
                if position < 0 || position >= count { continue }
                let t = Double(i) / Double(length)          // 0...1 en la nota
                let freq = n.freq + (endFreq - n.freq) * t
                phase += 2.0 * Double.pi * freq / sampleRate

                var value: Double = 0
                switch n.wave {
                case .sine:
                    value = sin(phase)
                case .triangle:
                    value = (2.0 / Double.pi) * asin(sin(phase))
                case .square:
                    // Cuadrada suavizada: suena a chiptune sin perforar oídos.
                    value = sin(phase) >= 0 ? 0.65 : -0.65
                    value += 0.25 * sin(phase)
                case .noise:
                    seed = seed &* 6364136223846793005 &+ 1442695040888963407
                    let raw = Double((seed >> 33) & 0xFFFF) / 32768.0 - 1.0
                    smoothedNoise = smoothedNoise * 0.55 + raw * 0.45
                    value = smoothedNoise
                }

                // Envolvente: ataque de 4 ms y caída exponencial.
                let seconds = Double(i) / sampleRate
                let attack = min(1.0, seconds / 0.004)
                let decay = exp(-3.2 * t)
                samples[position] += value * n.volume * attack * decay
            }
        }

        return wavData(samples: samples, sampleRate: Int(sampleRate))
    }

    private func wavData(samples: [Double], sampleRate: Int) -> Data {
        var data = Data()
        let dataBytes = samples.count * 2

        func appendText(_ text: String) {
            data.append(contentsOf: Array(text.utf8))
        }
        func append32(_ value: UInt32) {
            data.append(contentsOf: [
                UInt8(value & 0xFF),
                UInt8((value >> 8) & 0xFF),
                UInt8((value >> 16) & 0xFF),
                UInt8((value >> 24) & 0xFF)
            ])
        }
        func append16(_ value: UInt16) {
            data.append(contentsOf: [
                UInt8(value & 0xFF),
                UInt8((value >> 8) & 0xFF)
            ])
        }

        appendText("RIFF")
        append32(UInt32(36 + dataBytes))
        appendText("WAVE")
        appendText("fmt ")
        append32(16)                        // tamaño del bloque fmt
        append16(1)                         // PCM
        append16(1)                         // mono
        append32(UInt32(sampleRate))
        append32(UInt32(sampleRate * 2))    // bytes por segundo
        append16(2)                         // alineación de bloque
        append16(16)                        // bits por muestra
        appendText("data")
        append32(UInt32(dataBytes))

        for sample in samples {
            let clamped = max(-1.0, min(1.0, sample))
            let value = Int16(clamped * 32767.0)
            append16(UInt16(bitPattern: value))
        }
        return data
    }
}
