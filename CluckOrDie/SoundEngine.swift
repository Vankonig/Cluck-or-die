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
        buildSounds()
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
        queue.async { [weak self] in
            self?.playOnQueue(name: name, data: data, enqueuedAt: now,
                              droppable: droppable, volume: volume,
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
