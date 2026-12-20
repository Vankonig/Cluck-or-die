import SpriteKit
import UIKit
import CoreText

// MARK: - Cluck or Die · Alpha 5.2 (0.5.2)
//
// Horde survivor nocturno en SpriteKit puro, sin dependencias.
// Eres el último pollo de la granja: partidas de 30 minutos, evento
// cada 5, mini-jefe con cofre a las 10:00 y 20:00 y jefe final a las
// 30:00. Sin dash: se esquiva andando.
//
// Decisiones de arquitectura (pensadas para compilar a la primera y correr
// bien sin haberlo podido probar en un Mac):
//  · Todo el movimiento es manual en update() con dt con clamp. Nada de
//    física de SpriteKit: colisiones por distancia, predecibles y baratas.
//  · La escena usa .resizeFill y se diseña en puntos reales de pantalla;
//    la cámara sigue al pollo y el HUD/menús viven pegados a la cámara.
//  · El mundo es infinito: la hierba es una rejilla de tiles que se recoloca
//    bajo la cámara y los props se reciclan en un anillo alrededor del pollo.
//  · Límites duros de entidades (120 enemigos, maíz que se fusiona, números
//    de daño con tope) para que el minuto 9 no funda el iPhone.
//  · Los enemigos muertos se marcan y se limpian una vez por frame, nunca se
//    borran en mitad de un bucle de armas.

// MARK: - Paleta y fuentes

enum Palette {
    static let night     = SKColor(red: 0.03, green: 0.10, blue: 0.12, alpha: 1.0)
    static let panel     = SKColor(red: 0.07, green: 0.13, blue: 0.15, alpha: 0.97)
    static let panelSoft = SKColor(red: 0.11, green: 0.20, blue: 0.21, alpha: 0.97)
    static let gold      = SKColor(red: 0.98, green: 0.78, blue: 0.30, alpha: 1.0)
    static let goldDark  = SKColor(red: 0.72, green: 0.52, blue: 0.16, alpha: 1.0)
    static let cream     = SKColor(red: 1.00, green: 0.96, blue: 0.86, alpha: 1.0)
    static let dimText   = SKColor(red: 0.76, green: 0.79, blue: 0.90, alpha: 1.0)
    static let red       = SKColor(red: 0.90, green: 0.26, blue: 0.22, alpha: 1.0)
    static let darkRed   = SKColor(red: 0.42, green: 0.09, blue: 0.10, alpha: 1.0)
    static let green     = SKColor(red: 0.32, green: 0.82, blue: 0.40, alpha: 1.0)
    static let buttonGreen = SKColor(red: 0.16, green: 0.55, blue: 0.27, alpha: 1.0)
    static let buttonDark  = SKColor(red: 0.16, green: 0.12, blue: 0.09, alpha: 1.0)
    static let xpCyan    = SKColor(red: 0.22, green: 0.78, blue: 0.95, alpha: 1.0)
    static let barBack   = SKColor(red: 0.04, green: 0.05, blue: 0.10, alpha: 0.85)
    static let yolk      = SKColor(red: 1.00, green: 0.72, blue: 0.18, alpha: 1.0)
    static let lantern   = SKColor(red: 1.00, green: 0.62, blue: 0.22, alpha: 1.0)  // farol naranja
    static let wood      = SKColor(red: 0.35, green: 0.22, blue: 0.13, alpha: 1.0)
    static let blood     = SKColor(red: 0.62, green: 0.08, blue: 0.08, alpha: 1.0)
    static let tealFog   = SKColor(red: 0.55, green: 0.80, blue: 0.82, alpha: 1.0)
}

// Fuentes pixel de licencia abierta (SIL OFL 1.1, licencias junto a los TTF
// en CluckOrDie/Fonts/): Press Start 2P para títulos/HUD y VT323 para texto
// largo. Ambas verificadas con á é í ó ú ñ ¡ ¿ ü. Se registran en runtime
// con CTFontManager (además de UIAppFonts en project.yml) porque las fuentes
// llegan al repo como base64 y no queremos depender de si XcodeGen conserva
// la carpeta Fonts/ o aplana los recursos en la raíz del bundle: se buscan
// en los dos sitios. Si algo falla, Avenir Next hace de red de seguridad.
enum FontLoader {
    private static var didRegister = false
    static func registerOnce() {
        if didRegister { return }
        didRegister = true
        for name in ["PressStart2P-Regular", "VT323-Regular"] {
            if UIFont(name: name, size: 12) != nil { continue }  // UIAppFonts ya la puso
            let url = Bundle.main.url(forResource: name, withExtension: "ttf",
                                      subdirectory: "Fonts")
                ?? Bundle.main.url(forResource: name, withExtension: "ttf")
            if let url = url {
                // Si UIAppFonts ya la registró, esto devuelve error y no pasa nada.
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }
    static func available(_ postScriptName: String) -> Bool {
        return UIFont(name: postScriptName, size: 12) != nil
    }
}

enum Fonts {
    // OJO: se evalúan en el primer acceso; GameScene.didMove registra las
    // fuentes antes de construir ninguna etiqueta.
    static let heavy  = FontLoader.available("PressStart2P-Regular") ? "PressStart2P-Regular" : "AvenirNext-Heavy"
    static let bold   = heavy
    static let demi   = FontLoader.available("VT323-Regular") ? "VT323-Regular" : "AvenirNext-DemiBold"
    static let medium = demi
    static var isPixel: Bool { heavy == "PressStart2P-Regular" }
    static var isTerminal: Bool { demi == "VT323-Regular" }
}

// MARK: - Balance (todos los números del juego, en un solo sitio)
//
// Niveles 1...5 por arma. Alpha 3.1 (tools/balance-alpha31.md, números del
// modelo recalibrado con la partida de William): las 10 armas pierden
// 37-76 % de DPS de horda a N5 y DEJAN DE MATAR FUERA DE PANTALLA. Todo
// rango de gun se mide DESDE EL POLLO: la adquisición y la muerte del
// proyectil usan el mismo número. Escopeta casi encima (122-160, falloff),
// minigun media con dispersión (225-272), rifle el único largo (405-465)
// pero lento y con penetración que decae, lanzahuevos con punto ciego de
// 165 pt. La horda base no se toca; los jefes bajan de HP porque el DPS
// cayó a la mitad (Chef 24.000 -> 13.800 es MÁS pelea, no menos). Encima:
// especiales telegrafiados con topes, mapache con blindaje frontal que se
// flanquea y se rompe, ratas en manada y el modo Luna de Sangre entero.
// PERILLAS según la primera partida (una a la vez, §7 del informe):
//  1) Se ahoga: hpMultPerMinute 0.26 -> 0.235, tardío 0.40 -> 0.34.
//  2) Sigue fácil: contactExtraAttacker 0.18 -> 0.24 y especiales antes.
//  3) Jefe esponja/trámite: Chef +-1.500 HP por cada ~8 s de pelea.
//  4) Escopeta inútil: +15 pt de alcance en todos los niveles, no daño.

enum Balance {
    // Alpha 5.1 (William): partidas de 30 minutos. Timeline en
    // BalanceAlpha51.swift: evento 5 · mini 10 · evento 15 · mini 20 ·
    // evento 25 · jefe final 30:00. Modelo: tools/balance-alpha51.py.
    static let runSeconds: Double = 1800         // 30:00 de noche
    static let bossAt: Double = 1800             // jefe final a las 30:00
    static let bossWarnAt: Double = 1740         // aviso 29:00
    // Alpha 2.2: el presupuesto de rendimiento manda. La presión extra viene
    // de vida/velocidad/élites, no de amontonar más nodos: el tope BAJA.
    // Alpha 3 final: 85, y mini-jefes y El Chef cuentan DENTRO (si el tope
    // está lleno, el jefe espera a que caiga alguien, no nace el 86).
    static let maxEnemies: Int = 85
    static let bossHP: Double = 16500   // final 30:00, build completa ~75 s
    static let bossDamage: Double = 34
    static let bossEnragedDamage: Double = 40
    static let bossSpeed: CGFloat = 114
    // Escalado 30 min (ver spawnEnemy): HP x2,5 al mini 1 (10:00),
    // x4,45 al mini 2 (20:00), x6,86 al final. Sin esponja imposible.
    static let hpMultPerMinute: Double = 0.15
    static let hpMultLatePerMinute: Double = 0.09    // extra desde el min 15
    static let hpMultFinalPerMinute: Double = 0.05   // extra desde el min 24
    static let damageMultPerMinute: Double = 0.04    // x2,16 al min 29
    static let speedMultPerMinute: Double = 0.012
    static let speedMultCap: Double = 0.22
    static let eliteChance: Double = 0.007  // base; +0,0004/min, tope 0,018
    // Topes justos: armadura y velocidad del zorro (escapar andando).
    static let armorCap: Double = 7.0
    static let armorFloorFraction: Double = 0.30
    static let foxSpeedCap: CGFloat = 205
    static let lunaFoxSpeedCap: CGFloat = 218
    static let batSpeedCap: CGFloat = 245
    static let playerSpeedCap: CGFloat = 330
    static let playerSpeedCapChili: CGFloat = 385
    // Contacto: rodeado duele más que un mordisco suelto.
    static let contactIFrames: Double = 0.60
    static let contactExtraAttacker: Double = 0.20
    static let contactFactorCap: Double = 1.85
    static let contactKnockback: CGFloat = 95
    static let contactKnockRadius: CGFloat = 100
    static let heartHeal: Double = 18
    static let sancochoHeal: Double = 35
    static let bossSpawnRate: Double = 2.6           // con el jefe final en pie
    static let miniBossSpawnMult: Double = 0.85      // respiro en mini-jefe
    static let overtimeRate: Double = 2.4            // prórroga tras 30:00
    // Un mini-jefe a la vez: si el siguiente (o El Chef) toca y el anterior
    // sigue en pie, ESPERA a que caiga + este respiro. Ignorarlo no apila
    // jefes, pero tampoco deja que amanezca: hay que tumbarlo.
    static let bossBreathingRoom: Double = 20.0  // sin apilar jefes
    // Mini-jefes cada 10 min (William): 10:00 y 20:00, cofre cada uno.
    // El final va a las 30:00: nunca mini+final en el mismo minuto, y si
    // un mini sigue en pie el siguiente jefe espera (no-apilado).
    static let miniBosses: [MiniBossSpec] = [
        MiniBossSpec(kind: .zorroAlfa, at: 600, hp: 4300, damage: 26,
                     speed: 182, radius: 28, xp: 30, displayScale: 1.7),
        MiniBossSpec(kind: .mapacheBlindado, at: 1200, hp: 7400, damage: 34,
                     speed: 92, radius: 38, xp: 45, displayScale: 1.8)
    ]

    // Pollo
    static let playerHP: Double = 100
    // Sin dash (William lo quitó en Alpha 3) el pollo corre un poco más:
    // 228 pt/s confirmado en el balance Alpha 3: escapar en línea recta
    // siempre se puede (zorro tardío ~198); lo que no se puede es quedarse.
    static let playerSpeed: CGFloat = 228
    static let playerRadius: CGFloat = 18   // menor que el arte (72 pt): perdona

    // 1) Picotazo Relámpago: el ancla, ya no carrea (84-114 pt: en la cara)
    static let peckDamage:   [Double] = [12, 16, 21, 28, 36]
    static let peckCooldown: [Double] = [0.70, 0.66, 0.62, 0.58, 0.52]
    static let peckRange:    [Double] = [84, 90, 96, 104, 114]
    static let peckTargets:  [Int]    = [1, 1, 2, 2, 3]
    static let peckKnock: CGFloat = 70                       // era 130

    // 2) Huevos Explosivos: el peor ofensor, el nerf más grande (-76 % N5).
    // Homing contenido: busca 270-330 (era 540), sin rebote a N1 y cada
    // rebote pega el 78 % del anterior.
    static let eggDamage:   [Double] = [15, 20, 27, 36, 48]
    static let eggCooldown: [Double] = [2.00, 1.92, 1.82, 1.72, 1.58]
    static let eggCount:    [Int]    = [1, 1, 2, 2, 2]
    static let eggBounces:  [Int]    = [0, 1, 1, 2, 2]   // rebotes EXTRA tras el primer golpe
    static let eggRadius:   [Double] = [54, 60, 66, 74, 84]
    static let eggRange:    [Double] = [270, 285, 300, 315, 330]
    static let eggBounceRange: CGFloat = 190                 // era 400
    static let eggRetargetRange: CGFloat = 220               // era 420
    static let eggBounceDecay: Double = 0.78
    static let eggKnock: CGFloat = 80                        // era 170

    // 3) Plumas Boomerang: alcance EFECTIVO medido en distancia recorrida
    // (en 0.3.0 frenaban y el nominal mentía), penetración con tope.
    static let featherDamage:   [Double] = [11, 15, 20, 27, 36]
    static let featherCooldown: [Double] = [2.60, 2.45, 2.30, 2.12, 1.92]
    static let featherCount:    [Int]    = [2, 2, 3, 3, 4]
    static let featherRange:    [Double] = [170, 185, 200, 218, 240]
    static let featherMaxHits:  [Int]    = [3, 3, 4, 4, 5]  // por trayecto
    static let featherKnock: CGFloat = 45                    // era 90

    // 4) Cacareo Sónico: utilidad defensiva, no escoba. Radio EXACTO
    // (+ radio del enemigo; fuera el +30 escondido del chequeo viejo).
    static let cluckDamage:   [Double] = [11, 16, 22, 30, 40]
    static let cluckCooldown: [Double] = [3.80, 3.60, 3.40, 3.10, 2.80]
    static let cluckRadius:   [Double] = [108, 122, 138, 156, 178]
    static let cluckKnock:    [Double] = [150, 170, 195, 225, 265]

    // 5) Pollitos Valientes: patrulla contenida (órbita 62 + 205 desde el
    // pollito; semilla con giro limitado, ya no homing perfecto a 432 pt)
    static let chickDamage:   [Double] = [9, 13, 18, 25, 34]
    static let chickCooldown: [Double] = [1.00, 0.94, 0.88, 0.80, 0.70]
    static let chickCount:    [Int]    = [1, 2, 2, 3, 3]
    static let chickOrbit: CGFloat = 62                      // era 72
    static let chickRange: CGFloat = 205                     // era 360, desde el pollito

    // 6) Tornado de Plumas: cerca (órbita 75-145) y succión que sugiere
    static let tornadoDPS:    [Double] = [13, 18, 24, 32, 44]
    static let tornadoCount:  [Int]    = [1, 1, 2, 2, 2]
    static let tornadoRadius: [Double] = [50, 56, 62, 70, 80]
    static let tornadoOrbitBase: Double = 110                // era 165
    static let tornadoOrbitAmplitude: Double = 35            // era 75
    static let tornadoSuction: CGFloat = 25                  // era 55/tick

    // GUNS: una sola verdad por arma. Rango DESDE EL POLLO; la bala nace a
    // gunMuzzleOffset y muere por distancia recorrida en ese rango exacto
    // (nada de vida x velocidad que se pasa un frame). La adquisición usa
    // el mismo número, sin el +50 que tenía la escopeta.
    static let gunMuzzleOffset: CGFloat = 40

    // 7) Escopeta de Maíz: cortísima, casi encima, con falloff
    static let shotgunDamage:   [Double] = [7, 10, 14, 19, 25]   // por perdigón
    static let shotgunCooldown: [Double] = [1.32, 1.24, 1.16, 1.07, 0.97]
    static let shotgunPellets:  [Int]    = [5, 6, 7, 8, 9]
    static let shotgunRange:    [Double] = [122, 130, 138, 148, 160]
    static let shotgunSpread: CGFloat = 0.78                 // era 0.58
    static let shotgunKnock: CGFloat = 85                    // era 180
    static let shotgunFalloffStart: Double = 0.55            // fracción del alcance
    static let shotgunFalloffEnd: Double = 0.45              // daño al final

    // 8) Rifle de Huevos: el ÚNICO largo (465 = la esquina), de cerrojo
    static let rifleDamage:   [Double] = [32, 43, 58, 78, 104]  // sube por tiro
    static let rifleCooldown: [Double] = [1.05, 0.97, 0.90, 0.84, 0.76]
    static let riflePierce:   [Int]    = [0, 1, 1, 2, 2]
    static let rifleRange:    [Double] = [405, 420, 435, 450, 465]
    static let riflePierceDecay: Double = 0.60               // cada atravesado, 60 %
    static let rifleKnock: CGFloat = 90                      // era 150

    // 9) Minigun de Plumas: media distancia y dispersión de verdad
    static let minigunDamage:   [Double] = [4.5, 6.5, 9, 12, 16]
    static let minigunCooldown: [Double] = [0.175, 0.16, 0.145, 0.13, 0.112]
    static let minigunRange:    [Double] = [225, 235, 245, 258, 272]
    static let minigunSpread: CGFloat = 0.13                 // +-35 pt al final
    static let minigunKnock: CGFloat = 22                    // era 55: empuja, no detiene

    // 10) Lanzahuevos: artillería con PUNTO CIEGO. Solo adquiere en el
    // anillo 165-máximo; rodeado, calla y te salvan pico/escopeta/cacareo.
    static let launcherDamage:   [Double] = [28, 37, 49, 65, 86]
    static let launcherCooldown: [Double] = [2.45, 2.32, 2.18, 2.02, 1.88]
    static let launcherCount:    [Int]    = [1, 1, 1, 2, 2]
    static let launcherRadius:   [Double] = [78, 86, 95, 106, 120]
    static let launcherMinRange: CGFloat = 165
    static let launcherRange:    [Double] = [335, 350, 365, 380, 400]
    static let launcherKnock: CGFloat = 150                  // era 300
    static let launcherFlight: Double = 0.92                 // +0,10 por granada extra

    // Especiales telegrafiados (Alpha 3.1): sin dash, todo se esquiva
    // andando. Telégrafo >= 0,45 s, dirección bloqueada antes de salir,
    // recuperación que los deja vendidos y TOPES de simultáneos + token
    // global para que la noche sea dura y no una lotería.
    static let specialMaxActive: Int = 4          // 3 con mini-jefe, 2 con El Chef; Luna 6/5/3
    static let specialMaxPerKind: Int = 3         // Luna 4
    static let specialTokenInterval: Double = 0.75 // Luna 0,50
    static let foxLeapFrom: Double = 110          // Luna 90
    static let foxLeapMinRange: CGFloat = 170
    static let foxLeapMaxRange: CGFloat = 260
    static let foxLeapTelegraph: Double = 0.55
    static let foxLeapLockAt: Double = 0.20       // bloquea dirección a 0,20 del final
    static let foxLeapSpeed: CGFloat = 360
    static let foxLeapTime: Double = 0.42
    static let foxLeapDamageMult: Double = 1.25
    static let foxLeapRecovery: Double = 0.65     // velocidad x0,45
    static let foxLeapCooldown: ClosedRange<Double> = 5.5...8.0
    static let batDiveFrom: Double = 165          // Luna 150
    static let batDiveMinRange: CGFloat = 220
    static let batDiveMaxRange: CGFloat = 340
    static let batDiveTelegraph: Double = 0.45
    static let batDiveLockAt: Double = 0.15
    static let batDiveSpeed: CGFloat = 400
    static let batDiveTime: Double = 0.48
    static let batDiveDamageMult: Double = 1.2
    static let batDiveRecovery: Double = 0.8      // velocidad x0,5
    static let batDiveCooldown: ClosedRange<Double> = 7.0...10.0
    // Mapache: gira lento (flanquear de cerca funciona), placa frontal que
    // se ve y que se ROMPE si insistes. Nadie se queda atascado.
    static let raccoonTurnRate: Double = 1.4      // rad/s hacia el pollo
    static let raccoonFrontArc: Double = 55       // grados a cada lado; Blindado 60
    static let raccoonFrontDirectMult: Double = 0.38   // Blindado 0,45
    static let raccoonFrontAreaMult: Double = 0.65     // Blindado 0,75
    static let raccoonBackMult: Double = 1.35     // >125 grados
    static let raccoonGuardFraction: Double = 0.45     // del HP máx mitigado; Blindado 0,30
    static let raccoonGuardBreakTime: Double = 3.0     // Blindado 4,0
    // Ratas en manada: mismo ritmo y misma mezcla, nacen juntas en media luna
    // Manada por minuto 0...29 (Luna +2, tope 9 en releaseRatPackIfDue).
    static let ratPackSize: [Int] = [4, 4, 4, 4, 4, 4, 5, 5, 5, 5,
                                     5, 5, 6, 6, 6, 6, 6, 6, 7, 7,
                                     7, 7, 7, 7, 8, 8, 8, 8, 8, 8]
    static let ratPackSpeedBonus: Double = 1.12   // con >=4 ratas a <130 pt
    static let ratFlankOffset: ClosedRange<CGFloat> = 35...70
    static let rerollsPerRun: Int = 3             // 30 min: otra mano x3

    // LUNA ROJA (Luna de Sangre, la corrida ENTERA de 30 min): claramente
    // más dura que la noche normal y con recompensa clara. A las 15:00
    // el evento es el Quebrantador secreto (cofre). Tope de 85 intacto.
    static let lunaSpawnMult: Double = 1.38
    static let lunaHPMult: Double = 1.32
    static let lunaDamageMult: Double = 1.38
    static let lunaSpeedMult: Double = 1.10
    static let lunaEliteChance: Double = 0.016  // base; +0,0005/min, tope 0,030
    static let lunaContactExtraAttacker: Double = 0.27
    static let lunaContactFactorCap: Double = 2.10
    static let lunaContactIFrames: Double = 0.55
    static let lunaMiniBossHPMult: Double = 1.32
    static let lunaMiniBossDamageMult: Double = 1.28
    static let lunaBossHP: Double = 19800
    static let lunaBossDamage: Double = 40
    static let lunaBossEnragedDamage: Double = 46
    static let lunaBossSpeed: CGFloat = 122
    static let lunaBossSpawnRate: Double = 3.2
    static let lunaOvertimeRate: Double = 3.0
    static let lunaHeartHeal: Double = 12
    static let lunaHeartChanceMult: Double = 0.65
    static let lunaSancochoHeal: Double = 22
    static let lunaXPMult: Double = 1.30
    static let lunaCoinMult: Double = 1.75       // recompensa: monedas
    static let lunaScoreMult: Double = 3.0        // al total; récord separado

    // Alpha 2: slots, pajares, buffs y eventos (el dash se fue en Alpha 3)
    // Slots Alpha 3 (William: 4+4 por ahora). En UN solo sitio: subirlos
    // en el futuro es cambiar estos dos números; HUD y cartas los leen.
    static let maxWeapons: Int = 4              // picotazo + 3 a elegir
    static let maxPassives: Int = 4
    static let hayHP: Double = 50   // con alcances cortos, romper ya cuesta posición
    static let hayGoldHP: Double = 95
    static let hayGoldChance: Double = 0.06
    // Regla de daño a pajares (ver aimedTarget): un pajar es objetivo de las
    // armas dirigidas si está a <= hayCloseRange y es lo más cercano, o si no
    // hay enemigo a <= hayEnemyRange. El daño en área siempre les pega.
    static let hayCloseRange: CGFloat = 175
    static let hayEnemyRange: CGFloat = 340
    static let starTime: Double = 5.0
    static let magnetTime: Double = 6.0
    static let chiliTime: Double = 8.0
    static let coffeeTime: Double = 8.0
    static let shieldTime: Double = 20.0
    static let shieldHits: Int = 2
    static let bombChefDamage: Double = 850     // Chef y mini-jefes, sin crítico
    static let bombDamage: Double = 320         // normales en pantalla: ya no mata todo
    static let goldenEggXP: Int = 30
    static let pickupLife: Double = 26.0
    static let stampedeAt: [Double] = [420, 1020, 1620] // 7:00/17:00/27:00, sin pisar hitos
    static let bloodMoonStart: Double = 780             // evento Luna 13:00 (solo noche normal)
    static let bloodMoonEnd: Double = 840               // 14:00, antes del evento de las 15:00
    static let bloodMoonSpawnMult: Double = 1.35
    static let chunkSize: CGFloat = 560

    // Enemigos por segundo, minutos 0...29 (3 actos de 10). El minuto 29
    // baja para que el jefe final de las 30:00 sea pelea, no avalancha.
    static let spawnRate: [Double] = [
        0.80, 1.05, 1.30, 1.55, 1.80, 2.00, 2.20, 2.35, 2.50, 2.60,
        2.70, 2.85, 3.00, 3.15, 3.30, 3.45, 3.60, 3.75, 3.90, 4.00,
        4.10, 4.25, 4.40, 4.55, 4.70, 4.85, 4.85, 5.00, 5.15, 4.40]
}

// MARK: - Presupuesto de rendimiento (Alpha 3, etapa 1)
//
// Topes de NODOS, no de balance: la presión de la noche debe venir de vida,
// velocidad y mini-jefes, no de amontonar sprites. Ver
// tools/perf-audit-alpha3.md. La etapa 2 solo debe tocar maxEnemies.

enum Perf {
    /// Flag de vuelta atrás del atlas de campo: en false, todo vuelve a las
    /// texturas sueltas de Alpha 2.2 sin tocar ni una línea más.
    static let useFieldAtlas: Bool = true
    static let fxCap: Int = 60                  // partículas sueltas vivas
    static let fxCapLegacy: Int = 90            // solo fase A del smoke
    static let ringCap: Int = 14                // anillos vivos
    static let cornCap: Int = 120               // maíz duro + mazorca madre
    static let projectileCap: Int = 90          // fusible, no balance
    static let damageNumbersNormal: Int = 12
    static let damageNumbersTotal: Int = 20
    static let damageNumbersPerSecond: Double = 16
    static let spawnsPerFrame: Int = 4
    static let chunksPerFrame: Int = 2
    // Capas Z efectivas fijas (el campo vive en 14...46): sombras todas
    // juntas bajo el campo, halos justo encima y barras sobre los halos.
    // Sin esto, cada sombra/barra caía en la banda de cuerpos de otro sitio
    // y rompía el lote de dibujo cada pocas entidades.
    static let shadowZ: CGFloat = 12
    static let glowZ: CGFloat = 47
    static let hpBackZ: CGFloat = 48
    static let hpFillZ: CGFloat = 48.5
    static let crownZ: CGFloat = 49
}

/// ¿Este golpe merece un número flotante? El tornado pega 72-120 veces/s y
/// la minigun 12/s: cada número es una re-rasterización de texto en la fase
/// de render. En Vampire Survivors el número por tick de DoT tampoco existe.
enum NumberPolicy {
    case normal     // con presupuesto (token bucket + topes)
    case critOnly   // minigun: solo se ven los críticos
    case never      // tornado: el daño continuo no escribe
}

/// Un enemigo esperando en la cola de spawn (oleadas repartidas por frames).
struct PendingSpawn {
    var kind: EnemyKind
    var position: CGPoint
    var resolve: Bool = false   // estampida: proyectar fuera de sólidos al nacer
    var xpOverride: Int? = nil  // adds de jefe/mini-jefe: 0, nada de XP gratis
    var allowElite: Bool = true // ...y tampoco salen élites de la cocina
    var packID: Int = 0         // manada de ratas (0 = suelta)
    var flankOffset: CGFloat = 0
    var speedOverride: CGFloat? = nil   // velocidad de manada sincronizada
}

/// Lee una tabla de balance por nivel (1...5) sin salirse nunca del array.
func tableValue(_ table: [Double], _ level: Int) -> Double {
    let index = min(max(level, 1), table.count) - 1
    return table[index]
}

func tableInt(_ table: [Int], _ level: Int) -> Int {
    let index = min(max(level, 1), table.count) - 1
    return table[index]
}

// MARK: - Matemáticas de vectores (CGPoint como vector)

func vAdd(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
func vSub(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
func vScale(_ a: CGPoint, _ s: CGFloat) -> CGPoint { CGPoint(x: a.x * s, y: a.y * s) }
func vLength(_ a: CGPoint) -> CGFloat { sqrt(a.x * a.x + a.y * a.y) }
func vDist(_ a: CGPoint, _ b: CGPoint) -> CGFloat { vLength(vSub(a, b)) }
func vDistSq(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
    let d = vSub(a, b)
    return d.x * d.x + d.y * d.y
}
func vNorm(_ a: CGPoint) -> CGPoint {
    let len = vLength(a)
    if len < 0.0001 { return CGPoint.zero }
    return CGPoint(x: a.x / len, y: a.y / len)
}
func vDot(_ a: CGPoint, _ b: CGPoint) -> CGFloat { a.x * b.x + a.y * b.y }
/// Diferencia angular firmada en (-pi, pi]: cuánto y hacia dónde girar.
func angleDelta(_ from: Double, _ to: Double) -> Double {
    var d = to - from
    while d > Double.pi { d -= Double.pi * 2.0 }
    while d <= -Double.pi { d += Double.pi * 2.0 }
    return d
}
func clampD(_ value: Double, _ low: Double, _ high: Double) -> Double {
    return min(max(value, low), high)
}
func clampF(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
    return min(max(value, low), high)
}
func randF(_ low: CGFloat, _ high: CGFloat) -> CGFloat {
    return CGFloat.random(in: low...high)
}
func chance(_ probability: Double) -> Bool {
    return Double.random(in: 0...1) < probability
}
func formatTime(_ seconds: Double) -> String {
    let total = max(0, Int(seconds))
    return String(format: "%d:%02d", total / 60, total % 60)
}

// MARK: - Tipos del juego

enum GameState {
    case splash, menu, playing, levelUp, paused, ended
}

/// Modo de corrida (Alpha 3.1). OJO con el nombre: `bloodMoonActive` sigue
/// siendo el EVENTO de las 4:30 de la noche normal; esto es la corrida
/// entera, con récords aparte (cluck.blood.*) y sin evento apilado.
enum RunMode {
    case normal, bloodMoon
    var label: String { self == .bloodMoon ? "LUNA DE SANGRE" : "NOCHE" }
}

enum EnemyKind {
    case rat, fox, bat, raccoon, chef
}

/// Arma que el enemigo lleva en el arte y USA de verdad. La asignación es
/// determinista por tipo/skin (ver a4AssignRanged): si se ve armado,
/// dispara; el balance limita tiradores simultáneos, no su existencia.
enum EnemyWeapon {
    case none, rifle, slingshot, bomb, cleaver, crowSpit, shadowBolt
}

/// Mini-jefes Alpha 3. NO son casos de EnemyKind a propósito: viven como
/// flag sobre su animal (zorro/mapache/murciélago), así heredan sprite,
/// frames, colisión y vuelo sin tocar ni un switch exhaustivo del juego.
enum MiniBossKind {
    case zorroAlfa, mapacheBlindado, murcielagoMayor

    var enemyKind: EnemyKind {
        switch self {
        case .zorroAlfa: return .fox
        case .mapacheBlindado: return .raccoon
        case .murcielagoMayor: return .bat
        }
    }
    var name: String {
        switch self {
        case .zorroAlfa: return "ZORRO ALFA"
        case .mapacheBlindado: return "MAPACHE BLINDADO"
        case .murcielagoMayor: return "MURCIÉLAGO MAYOR"
        }
    }
    var bannerSub: String {
        switch self {
        case .zorroAlfa: return "Embiste en línea recta. ¡Apártate cuando tiemble!"
        case .mapacheBlindado: return "Blindado de verdad. Y se enoja..."
        case .murcielagoMayor: return "Pica desde el cielo y llama a su familia."
        }
    }
    /// Tinte propio sobre el arte que ya hay (sin assets nuevos).
    var tint: SKColor {
        switch self {
        case .zorroAlfa: return SKColor(red: 0.95, green: 0.22, blue: 0.12, alpha: 1.0)
        case .mapacheBlindado: return SKColor(red: 0.35, green: 0.75, blue: 0.95, alpha: 1.0)
        case .murcielagoMayor: return SKColor(red: 0.65, green: 0.30, blue: 0.95, alpha: 1.0)
        }
    }
}

struct MiniBossSpec {
    var kind: MiniBossKind
    var at: Double          // segundo de la noche en que toca
    var hp: Double          // fijo, sin hpMult
    var damage: Double
    var speed: CGFloat
    var radius: CGFloat
    var xp: Int
    var displayScale: CGFloat
}

enum WeaponID: String, CaseIterable {
    case picotazo, huevos, plumas, cacareo, pollitos, tornado
    case escopeta, rifle, minigun, lanzahuevos
    case leche, campana, lazo, herradura, macana, raices, manzana, cuerno, silbato
    case lengua, charco, chispa, bobina
    case agua, lanza
    case hielo, nieve
}

extension WeaponID {
    var isGun: Bool {
        switch self {
        case .escopeta, .rifle, .minigun, .lanzahuevos, .hielo: return true
        case .picotazo, .huevos, .plumas, .cacareo, .pollitos, .tornado,
             .leche, .campana, .lazo, .herradura, .macana, .raices,
             .manzana, .cuerno, .silbato, .lengua, .charco, .chispa, .bobina,
             .agua, .lanza, .nieve: return false
        }
    }
}

enum PassiveID: String, CaseIterable {
    case patas, corazon, iman, cascara, suerte
}

enum ChoiceKind {
    case weapon(WeaponID)
    case passive(PassiveID)
    case heal
    case score
    case vacuum
    case evolution(WeaponID)
}

struct LevelChoice {
    var kind: ChoiceKind
    var icon: String
    var tag: String
    var title: String
    var detail: String
}

final class Enemy {
    let id: Int
    let kind: EnemyKind
    let node = SKNode()
    let sprite: SKSpriteNode
    var hp: Double
    var maxHP: Double
    var speed: CGFloat
    var damage: Double
    var xpValue: Int
    var radius: CGFloat
    var elite: Bool = false
    var miniBoss: MiniBossKind? = nil
    var baseColor: SKColor = SKColor.white   // tinte a restaurar tras el flash
    var enraged: Bool = false                // Chef <35 % / Mapache <50 %
    var stompTimer: Double = 4.0             // solo Mapache Blindado
    var stompTelegraph: Double = 0
    var stompRing: SKNode? = nil
    var addsStage: Int = 0                   // solo Murciélago Mayor (66 %/33 %)
    var dead: Bool = false
    var age: Double = 0
    var phase: Double = Double.random(in: 0...6.28)
    var flashTimer: Double = 0
    var knockback: CGPoint = CGPoint.zero
    var baseScaleX: CGFloat = 1
    var baseScaleY: CGFloat = 1
    var baseBlend: CGFloat = 0
    // Animación de 4 frames por distancia recorrida (Alpha 2.2): la fase
    // avanza con las patas de verdad, así que nunca patinan ni van lentas.
    var animPhase: Double = Double.random(in: 0...1)
    var animFrame: Int = 0
    var facingSign: CGFloat = 1
    var flipTimer: Double = 0
    var onScreen: Bool = true
    var lastBarHP: Double = -1
    var hpBack: SKSpriteNode? = nil
    var hpFill: SKSpriteNode? = nil
    // Alpha 3: referencias para compensar la Z (capas fijas), frames sin
    // buscar por String en cada cambio y steering cacheado escalonado.
    var shadowNode: SKSpriteNode? = nil
    var auraNode: SKSpriteNode? = nil
    var crownNode: SKNode? = nil
    var frames: [SKTexture] = []
    var steerTimer: Double = 0
    var steerCached: CGPoint = CGPoint.zero
    var movedBySeparation: Bool = false
    var hpBarWidth: CGFloat = 40
    // Solo El Chef:
    var chargeTimer: Double = 5.0
    var telegraphTimer: Double = 0
    var chargeTimeLeft: Double = 0
    var chargeDirection: CGPoint = CGPoint.zero
    var summonTimer: Double = 11.0
    // Alpha 3.1: especiales comunes (mismos campos de carga de arriba),
    // blindaje del mapache y manada de ratas.
    var leapHeight: CGFloat = 0        // altura visual; la suma la animación
    var recoverTimer: Double = 0       // vendido tras saltar/picar
    var damageMultNow: Double = 1.0    // x1,25 salto / x1,2 picado, en contacto
    var specialLocked: Bool = false    // dirección ya bloqueada en el telégrafo
    var telegraphMark: SKSpriteNode? = nil   // marca en el suelo, reutilizada
    var facingAngle: Double = 0        // mapache: hacia dónde mira de verdad
    var guardAbsorbed: Double = 0      // daño mitigado por la placa
    var guardBrokenTimer: Double = 0
    var guardBreaks: Int = 0           // cada rotura, la placa vuelve a la mitad
    var guardNode: SKSpriteNode? = nil
    var packID: Int = 0
    var flankOffset: CGFloat = 0
    var ranged: Bool = false
    var rangedWeapon: EnemyWeapon = .none
    var rangedCooldown: Double = 2.5
    var rangedTelegraph: Double = 0
    var rangedAim: CGPoint = CGPoint.zero
    var rangedMark: SKSpriteNode? = nil        // línea de mira (aim line)
    var rangedTargetMark: SKSpriteNode? = nil  // marca en el punto apuntado
    var rangedShotsFired: Int = 0              // evidencia para el smoke
    // Alpha 5.2 anti-kiting: presupuesto de retroceso + pausa de
    // recarga. Sin esto un tirador huía para siempre a 0,92x.
    var rangedRetreatTime: Double = 0
    var rangedRecoverTime: Double = 0
    var rangedReloadPause: Double = 0
    var rangedMarkerNode: SKNode? = nil
    var slowTimer: Double = 0
    var stunTimer: Double = 0
    var rootTimer: Double = 0
    var attackAnimTimer: Double = 0
    var sys51EliteName: String = ""   // élite con nombre (Systems51)
    var sys51EliteTrait: String = ""
    var sys51DiaryID: String = ""     // skin de diario (cuervo, sombra...)

    init(id: Int, kind: EnemyKind, sprite: SKSpriteNode, hp: Double,
         speed: CGFloat, damage: Double, xpValue: Int, radius: CGFloat) {
        self.id = id
        self.kind = kind
        self.sprite = sprite
        self.hp = hp
        self.maxHP = hp
        self.speed = speed
        self.damage = damage
        self.xpValue = xpValue
        self.radius = radius
    }

    var position: CGPoint {
        get { node.position }
        set { node.position = newValue }
    }
}

final class Projectile {
    enum Kind { case egg, feather, seed, bullet, grenade }
    let kind: Kind
    let node: SKSpriteNode
    var velocity: CGPoint = CGPoint.zero
    var speed: CGFloat = 400
    var damage: Double = 10
    var age: Double = 0
    var life: Double = 4.0
    var dead: Bool = false
    var target: Enemy? = nil
    var bounces: Int = 0
    var explosionRadius: CGFloat = 80
    var lastHitID: Int = -1
    var returning: Bool = false
    var outTime: Double = 0.6
    var hitIDs: Set<Int> = []
    var hitHayIDs: Set<String> = []
    var pierce: Int = 0
    var knockForce: CGFloat = 90
    var startPosition: CGPoint = CGPoint.zero   // granada: arco de A a B
    var endPosition: CGPoint = CGPoint.zero
    var flightDuration: Double = 0.7
    var numbers: NumberPolicy = .normal   // minigun: .critOnly
    // Alpha 3.1: rango real. `origin` es el pollo AL DISPARAR y
    // `travelledTotal` cuenta desde ahí (la bala nace a 40): muere en
    // maxRange exacto aunque el frame sea largo. 0 = sin límite.
    var origin: CGPoint = CGPoint.zero
    var maxRange: CGFloat = 0
    var travelledTotal: CGFloat = 0
    var falloffStart: CGFloat = 0
    var falloffMin: Double = 1.0
    var pierceDecay: Double = 1.0      // rifle: 0,60 por atravesado
    var maxHits: Int = 0               // pluma: impactos por trayecto (0 = sin tope)
    var hitsThisLeg: Int = 0

    init(kind: Kind, node: SKSpriteNode) {
        self.kind = kind
        self.node = node
    }
}

final class Drop {
    enum Kind { case corn, heart, star, magnet, shield, chili, coffee, bomb, goldenegg, chest }
    let kind: Kind
    let node: SKSpriteNode
    var value: Int = 1
    var velocity: CGPoint = CGPoint.zero
    var magnetized: Bool = false
    var age: Double = 0
    var dead: Bool = false

    init(kind: Kind, node: SKSpriteNode) {
        self.kind = kind
        self.node = node
    }
}

/// Flecha de borde reutilizable (pool de 5 en el HUD): disco + icono del
/// objetivo + punta que rota. Cero nodos y cero texto por frame.
final class EdgeArrow {
    let node = SKNode()
    let icon: SKSpriteNode
    let tip: SKShapeNode
    var key: String = ""
    init(icon: SKSpriteNode, tip: SKShapeNode) {
        self.icon = icon
        self.tip = tip
    }
}

final class ChickWeaponUnit {
    let node = SKNode()
    let sprite: SKSpriteNode
    var cooldown: Double = 0.3
    var baseScaleX: CGFloat = 1
    var baseScaleY: CGFloat = 1
    var animPhase: Double = Double.random(in: 0...1)
    var animFrame: Int = 0
    var facingSign: CGFloat = 1
    var flipTimer: Double = 0
    init(sprite: SKSpriteNode) { self.sprite = sprite }
}

final class TornadoUnit {
    let node = SKNode()
    let spinner = SKNode()
    var angle: Double = 0
    var tickTimer: Double = 0
    var phase: Double = 0
    var direction: Double = 1
}

// MARK: - Entorno (chunks deterministas con colisión)

struct ChunkKey: Hashable {
    var x: Int
    var y: Int
}

/// RNG determinista (LCG) sembrado por chunk: la misma granja siempre está en
/// el mismo sitio, vayas y vuelvas las veces que quieras.
final class SeededRNG {   // clase: se comparte sin líos de inout/exclusividad
    var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 88172645463325252 : seed }
    func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state >> 33
    }
    func double() -> Double { Double(next() % 100000) / 100000.0 }
    func float(_ low: CGFloat, _ high: CGFloat) -> CGFloat {
        return low + CGFloat(double()) * (high - low)
    }
    func int(_ low: Int, _ high: Int) -> Int {
        if high <= low { return low }
        return low + Int(next() % UInt64(high - low + 1))
    }
    func chance(_ probability: Double) -> Bool { double() < probability }
}

/// Un prop del campo. Colisión por círculo (árbol, roca, pozo, pajar, farol)
/// o por rectángulo (granero, cercas, tractor). `center` es el centro del
/// colisionador (los pies del prop), no el del dibujo: el arte se dibuja con
/// anchor abajo y crece hacia arriba, como en un 2D cenital de verdad.
final class Prop {
    let id: String
    let kind: String
    let chunk: ChunkKey
    let node = SKNode()
    var sprite: SKSpriteNode
    var center: CGPoint
    var radius: CGFloat = 0
    var rect: CGRect? = nil
    var solid: Bool = true
    var blocksProjectiles: Bool = true
    var isHay: Bool = false
    var golden: Bool = false
    var hp: Double = 0
    var maxHP: Double = 0
    var dead: Bool = false
    var flashTimer: Double = 0
    var shakeOffset: CGFloat = 0
    var shadowNode: SKSpriteNode? = nil
    var glowNode: SKSpriteNode? = nil
    var glowLegacyZ: CGFloat = 2   // Z relativa de Alpha 2.2 (fase A del smoke)

    init(id: String, kind: String, chunk: ChunkKey, sprite: SKSpriteNode, center: CGPoint) {
        self.id = id
        self.kind = kind
        self.chunk = chunk
        self.sprite = sprite
        self.center = center
    }
}

// MARK: - La escena

final class GameScene: SKScene {

    // Nodos raíz
    let worldNode = SKNode()
    let cameraNode = SKCameraNode()
    let hudNode = SKNode()
    let overlayNode = SKNode()
    var groundTiles: [SKSpriteNode] = []
    var groundCols: Int = 0
    var groundRows: Int = 0
    let tileSize: CGFloat = 170

    // Pollo
    let playerNode = SKNode()
    var playerSprite = SKSpriteNode()
    var playerBaseScaleX: CGFloat = 1
    var playerGlow = SKSpriteNode()
    var facing: CGFloat = 1
    var flipTimer: Double = 0
    var isMoving: Bool = false
    var walkPhase: Double = 0        // ciclos de zancada, por distancia real
    var playerFrame: Int = 0
    var peckLunge: CGPoint = CGPoint.zero
    var recoilKick: CGPoint = CGPoint.zero

    // Estado de la corrida
    var state: GameState = .menu
    var didSetup: Bool = false
    var lastUpdateTime: TimeInterval = 0
    var elapsed: Double = 0
    var kills: Int = 0
    var scoreBonus: Int = 0
    var level: Int = 1
    var xp: Int = 0
    var xpNeeded: Int = 6
    var pendingLevels: Int = 0
    var hp: Double = Balance.playerHP
    var invulnTimer: Double = 0
    var playerFlashTimer: Double = 0
    var weapons: [WeaponID: Int] = [:]
    var passives: [PassiveID: Int] = [:]
    var cooldowns: [WeaponID: Double] = [:]
    var choices: [LevelChoice] = []
    var choiceLevelShown: Int = 1
    var endedInVictory: Bool = false
    var newRecord: Bool = false
    // Alpha 3.1: selección del menú (persiste) != corrida en curso. Salir
    // al menú resetea stats y la selección tiene que sobrevivir.
    var selectedMode: RunMode = .normal
    var runMode: RunMode = .normal
    var isBloodRun: Bool { runMode == .bloodMoon }
    var rerollsLeft: Int = Balance.rerollsPerRun
    var xpCarry: Double = 0          // fracción del maíz x1,20 de Luna
    var ratCredits: Int = 0          // ratas debidas hasta juntar manada
    var nextPackID: Int = 1
    var ratWaveDone: Bool = false    // 5:00 solo en modo Luna
    var specialTokenTimer: Double = 0
    var specialsActive: Int = 0      // recalculados por frame, nunca a mano
    var foxSpecialsActive: Int = 0
    var batSpecialsActive: Int = 0
    var edgeArrows: [EdgeArrow] = []
    var a4ShowingSelect = false
    var a4SelectPlayer = 1
    var a4Coop = false
    var a4P1Character: CharacterID = .pollo
    var a4P2Character: CharacterID = .pollo
    var a4P2Node = SKNode()
    var a4P2Sprite = SKSpriteNode()
    var a4P2Glow = SKSpriteNode()
    var a4P2HP: Double = 100
    var a4P2Invuln: Double = 0
    var a4P2Flash: Double = 0
    var a4P1Down = false
    var a4P2Down = false
    var a4P1DownTimer: Double = 0
    var a4P2DownTimer: Double = 0
    var a4ReviveProgress: Double = 0
    var a4P1AttackTimer: Double = 0
    var a4P2AttackTimer: Double = 0
    var a4P2Facing: CGFloat = -1
    var a4P2FlipTimer: Double = 0
    var a4P2WalkPhase: Double = 0
    var a4P2Frame: Int = 0
    var a4P2Move = CGPoint.zero
    var a4P2LastDirection = CGPoint(x: -1, y: 0)
    var a4Joystick2Touch: UITouch? = nil
    var a4Joystick2Origin = CGPoint.zero
    var a4Joystick2Base = SKShapeNode(circleOfRadius: 54)
    var a4Joystick2Knob = SKShapeNode(circleOfRadius: 24)
    var a4Evolved: Set<WeaponID> = []
    var a4EnemyShots: [A4EnemyShot] = []
    var a4Zones: [A4Zone] = []
    var a4EventDone: Set<String> = []
    var a4StormUntil: Double = 0
    var a4FullMoonUntil: Double = 0
    var a4FirePoint: CGPoint? = nil
    var a4FireProgress: Double = 0
    var a4UnlockNotice = ""
    var a4SmokeUnlockOverride = false
    var a4Compass = SKNode()
    var a4CompassDots: [SKSpriteNode] = []
    var a4P2HPBack = SKSpriteNode()
    var a4P2HPFill = SKSpriteNode()
    var a4P2HPLabel = SKLabelNode()
    var a4HUDTimer: Double = 0
    // Alpha 5: sistemas (ver Alpha5.swift)
    var a5Coins: Int = 0
    var a5UpgradeLevels: [String: Int] = [:]
    var a5UpgradeEquipped: Set<String> = []
    var a5SelectedLevelRaw: String = "granja"
    var a5RunLevelRaw: String = "granja"
    var a5ShowingScreen: Bool = false
    var a5CurrentScreenRaw: String = ""
    var a5SkinCharacter: CharacterID = .pollo
    var a5MetaLoaded: Bool = false
    var a5Notice: String = ""
    var a5RunKillsSeen: Int = 0
    var a5RunChests: Int = 0
    var a5RunCoinsEarned: Int = 0
    var a5EndCommitted: Bool = false
    var a5PrevChestChoice: Bool = false
    var a5TimeCarry: Double = 0
    var a5ProgressFlushTimer: Double = 0
    var a5EnvNodes: [SKNode] = []
    var a5EnvCellKey: String = ""
    var a5CornPool: [SKSpriteNode] = []
    var a5Scarecrows: [A5Scarecrow] = []
    var a5AwakenedCells: Set<String> = []
    var a5HeartCellsUsed: Set<String> = []
    var a5CrowTimer: Double = 0
    var a5HazardTimer: Double = 0
    var a5CoquiTimer: Double = 0
    var a5Hazards: [A5Hazard] = []
    var a5BossEnemy: Enemy? = nil
    var a5BossKindRaw: String = ""
    var a5BossAttackTimer: Double = 0
    var a5BossSummonStage: Int = 0
    var a5BossRewarded: Bool = true
    var a5QuebrantadorDone: Bool = false
    var a5CarniceroDone: Bool = false
    var a5MusicTimer: Double = 0
    var a5SkinAura1 = SKSpriteNode()
    var a5SkinAura2 = SKSpriteNode()
    var a5SkinBadge1 = SKLabelNode()
    var a5SkinBadge2 = SKLabelNode()
    var a5TintNode = SKSpriteNode()
    var a5BossBarNode = SKNode()
    var a5BossBarBack = SKSpriteNode()
    var a5BossBarFill = SKSpriteNode()
    var a5BossBarLabel = SKLabelNode()
    var a5ChefPhase: Int = 0
    var a5ChefHazardTimer: Double = 0
    var a5LegendaryTimer: Double = 0
    var a5LevelChestsPlaced: Int = 0
    var a5Weather: String = "despejado"
    var a5WeatherTimer: Double = 0
    var a5WeatherTick: Double = 0
    var a5WeatherParticles: [SKSpriteNode] = []
    var a5RunDamage: Double = 0
    var a5EnemyHPSeen: [Int: Double] = [:]
    // Alpha 5.1 sistemas (Systems51.swift): recetario/diario/combos
    var sys51GuideTab: Int = 0
    var sys51GuidePage: Int = 0
    var sys51GuideReturn: String = "menu"
    var sys51GuideOpen: Bool = false
    var sys51ComboTimer: Double = 0
    var sys51RunElites: Int = 0
    var sys51RunEvos: Int = 0
    var sys51RunCombos: Int = 0
    var sys51EliteSeq: Int = 0
    var sys51SmokePersist: Bool = false
    var sys51EvoBadgeNode = SKNode()
    // Alpha 5.2: receta enfocada al abrir el recetario desde una carta.
    var sys51GuideFocusWeaponRaw: String = ""
    var sys51GuideFocusComboID: String = ""
    // Alpha 5.2: conteo por tipo para armar solo a algunos (patrón
    // determinista, proporción garantizada sin azar de rachas).
    var a52SpawnSeenByKind: [String: Int] = [:]
    var a52SpecialSeen: Int = 0

    // Entidades
    var enemies: [Enemy] = []
    var projectiles: [Projectile] = []
    var drops: [Drop] = []
    var chicks: [ChickWeaponUnit] = []
    var tornados: [TornadoUnit] = []
    var props: [Prop] = []
    var loadedChunks: Set<ChunkKey> = []
    var chunkTimer: Double = 0
    var fogNodes: [SKSpriteNode] = []
    var fireflies: [SKSpriteNode] = []
    // Rejillas espaciales (Alpha 2.2): props por chunk y enemigos por celda
    // de 110 pt. Antes cada enemigo recorría TODOS los props cargados (~200)
    // dos veces por frame y la separación era O(n²) con n=120.
    var propsByChunk: [ChunkKey: [Prop]] = [:]
    var enemyGrid: [ChunkKey: [Enemy]] = [:]
    var frameCache: [String: [SKTexture]] = [:]
    var fxAlive: Int = 0
    // Pools separados normal/grande: el tamaño de fuente casi nunca cambia
    // al reciclar (cada cambio invalida la textura de la etiqueta).
    var damageLabelPool: [SKLabelNode] = []
    var damageLabelPoolBig: [SKLabelNode] = []
    var ringsAlive: Int = 0
    var cornCount: Int = 0
    weak var cornMother: Drop? = nil
    var spawnQueue: [PendingSpawn] = []
    var desiredChunks: Set<ChunkKey> = []
    var pendingChunks: [ChunkKey] = []
    var frameCount: Int = 0
    var damageNumberTokens: Double = 8
    var normalDamageNumbersAlive: Int = 0
    var lastHapticTime: Double = 0
    // Vibración suave (Alpha 5.1): ajuste en Ajustes, encendida por
    // defecto; daño/cofre/evolución con intensidad baja. El contador
    // deja al smoke verificar el gate sin Taptic Engine.
    var hapticsEnabled: Bool = true
    var lastSoftHapticTime: Double = 0
    var softHapticCount: Int = 0
    var lastSoftHapticKind: String = ""
    var cachedOwnedGuns: [WeaponID]? = nil
    let allWeaponIDs: [WeaponID] = WeaponID.allCases
    var lastHUDHP: Int = Int.min
    var lastHUDMaxHP: Int = Int.min
    var lastHUDLevel: Int = Int.min
    var lastHUDKills: Int = Int.min
    // Calidad adaptativa (solo presentación, ver updateAdaptiveQuality).
    var qualityLevel: Int = 0
    var forcedQuality: Int? = nil
    var frameEMAms: Double = 16.7
    var qualitySlowTime: Double = 0
    var qualityFastTime: Double = 0
    var qualityChangeCooldown: Double = 0
    // Atlas de campo + modo legacy (solo fase A del smoke A/B).
    var atlasTextures: [String: SKTexture] = [:]
    var atlasReport: String = "CLUCK_ATLAS sin construir"
    var legacyPerfMode: Bool = false
    var safeInsets: UIEdgeInsets = .zero
    var gunAimTimer: Double = 0
    var gunAimAngle: CGFloat? = nil
    var ambientTimer: Double = 0
    var lastGroundBase: CGPoint = CGPoint(x: 1e9, y: 1e9)
    var lastTimerSecond: Int = -1
    var lastBuffSignature: String = "\u{1}"
    // Solo --cluck-smoke (CI): horda cargada + medición CLUCK_PERF.
    var smokeMode: Bool = false
    var smokeClock: Double = 0
    // Fases A/B en la misma corrida: A = legacy (sin atlas, capas y números
    // de 2.2, niebla 6, chunks ±2), B = Alpha 3. 2 s de calentamiento que
    // no se miden + 12 s medidos por fase, con reloj REAL (raw), no el dt
    // clampado: con frames lentos el tiempo de juego va por detrás.
    var smokePhase: Int = 0          // 0 = A legacy, 1 = B alpha3, 2 = fin
    var smokePhaseTime: Double = 0
    var perfFrameTimes: [Double] = []        // ventana de 2 s
    var perfPhaseFrameTimes: [Double] = []   // fase entera
    var perfUpdateSum: Double = 0
    var perfPhaseUpdateSum: Double = 0
    var perfSections: [String: Double] = [:]
    var perfPhaseSections: [String: Double] = [:]
    var perfWindowTime: Double = 0
    var perfUpdateEnd: Double = 0
    var perfActionsEnd: Double = 0
    let ambientOverlay = SKSpriteNode(color: SKColor.clear, size: CGSize(width: 10, height: 10))

    // Alpha 2: arma visible, buffs y eventos
    var gunSprite: SKSpriteNode? = nil
    var gunShown: WeaponID? = nil
    var gunShownEvolved: Bool = false
    var lastGun: WeaponID? = nil
    var gunBaseScaleX: CGFloat = 1
    var gunBaseScaleY: CGFloat = 1
    var gunAngle: CGFloat = 0
    var recoilTimer: Double = 0
    var muzzleFlash = SKSpriteNode()
    var shieldRing = SKShapeNode(circleOfRadius: 46)
    var lastMoveDirection = CGPoint(x: 1, y: 0)
    var starTimer: Double = 0
    var magnetTimer: Double = 0
    var chiliTimer: Double = 0
    var coffeeTimer: Double = 0
    var shieldTimer: Double = 0
    var shieldCharges: Int = 0
    var stampedesDone: Set<Int> = []
    var stampedesWarned: Set<Int> = []
    var bloodMoonActive: Bool = false
    var bloodMoonAnnounced: Bool = false
    var bloodMoonEnded: Bool = false
    var chestPending: Bool = false
    var chestChoiceActive: Bool = false
    var showingHowTo: Bool = false
    var splashFinished: Bool = false
    var buffHUDTimer: Double = 0
    let buffsNode = SKNode()
    var playerBaseScaleY: CGFloat = 1
    var nextEnemyID: Int = 1
    var chickAngle: Double = 0

    // Ritmo de la noche
    var spawnAccumulator: Double = 0
    var surgesDone: Set<Int> = []
    var bossWarned: Bool = false
    var bossSpawned: Bool = false
    var boss: Enemy? = nil
    var activeMiniBoss: Enemy? = nil
    var nextMiniBossIndex: Int = 0
    var miniBossesDefeated: Int = 0
    var nextBossEarliest: Double = 0   // respiro tras tumbar un mini-jefe
    var bossDelayedAnnounced: Bool = false
    var chefFellAt: Double = 0
    var shakeTimer: Double = 0
    var shakeMagnitude: CGFloat = 0
    var damageNumbersAlive: Int = 0

    // Entrada
    var buttons: [(id: String, node: SKNode)] = []
    var joystickTouch: UITouch? = nil
    var joystickOrigin: CGPoint = CGPoint.zero
    var joystickVector: CGPoint = CGPoint.zero
    let joystickBase = SKShapeNode(circleOfRadius: 62)
    let joystickKnob = SKShapeNode(circleOfRadius: 27)

    // HUD
    var hpBack = SKSpriteNode()
    var hpFill = SKSpriteNode()
    var hpLabel = SKLabelNode()
    var xpBack = SKSpriteNode()
    var xpFill = SKSpriteNode()
    var levelLabel = SKLabelNode()
    var timerLabel = SKLabelNode()
    var timerPill = SKShapeNode()
    var killsLabel = SKLabelNode()
    var killsIcon = SKSpriteNode()
    let pauseButton = SKNode()
    let bossBarNode = SKNode()
    var bossBack = SKSpriteNode()
    var bossFill = SKSpriteNode()
    var bossNameLabel = SKLabelNode()
    let weaponIconsNode = SKNode()
    var bannerLabel = SKLabelNode()
    var bannerSubLabel = SKLabelNode()
    var hpBarWidth: CGFloat = 128
    var xpBarWidth: CGFloat = 300
    var bossBarWidth: CGFloat = 300

    // Servicios
    let sound = SoundEngine()
    var textureCache: [String: SKTexture] = [:]
    let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    let mediumHaptic = UIImpactFeedbackGenerator(style: .medium)
    let heavyHaptic = UIImpactFeedbackGenerator(style: .heavy)
    let notifyHaptic = UINotificationFeedbackGenerator()

    // MARK: Estadísticas derivadas (pasivas aplicadas)

    func weaponLevel(_ id: WeaponID) -> Int { weapons[id] ?? 0 }
    func passiveLevel(_ id: PassiveID) -> Int { passives[id] ?? 0 }

    var maxHP: Double {
        a4P1Character.baseHP + Double(passiveLevel(.corazon)) * 18.0 + a5BonusHP
    }
    var a4P2MaxHP: Double {
        a4P2Character.baseHP + Double(passiveLevel(.corazon)) * 18.0 + a5BonusHP
    }
    var playerSpeed: CGFloat {
        let chili: CGFloat = chiliTimer > 0 ? 1.30 : 1.0
        let raw = a4P1Character.baseSpeed
            * (1.0 + CGFloat(passiveLevel(.patas)) * 0.08)
            * chili * a5SpeedMult * a5WeatherSpeedMult
        // Tope justo: apilar velocidad no trivializa contacto/ranged.
        return min(raw, chiliTimer > 0 ? Balance.playerSpeedCapChili
                                       : Balance.playerSpeedCap)
    }
    var magnetRadius: CGFloat {
        if magnetTimer > 0 { return 1100 }
        return min(420, 95.0 + CGFloat(passiveLevel(.iman)) * 52.0
            + a5BonusMagnet
            + (a4P1Character == .caona
               || (a4Coop && a4P2Character == .caona) ? 45 : 0))
    }
    /// El café acelera TODAS las cadencias (los cooldowns corren más rápido).
    var hasteMult: Double { coffeeTimer > 0 ? 1.38 : 1.0 }
    var armorPoints: Double {
        Double(passiveLevel(.cascara)) * 1.5 + a4P1Character.armor
    }
    var critChance: Double {
        min(0.38, 0.05 + Double(passiveLevel(.suerte)) * 0.06 + a5BonusCrit)
    }
    var heartChance: Double {
        let base = 0.006 + Double(passiveLevel(.suerte)) * 0.006 + a5BonusHeart
        return isBloodRun ? base * Balance.lunaHeartChanceMult : base
    }
    var score: Int {
        let base = kills * 10 + Int(elapsed) * 5 + level * 100 + scoreBonus
            + miniBossesDefeated * 1500
            + (endedInVictory ? 10000 : 0)
        return isBloodRun ? Int(Double(base) * Balance.lunaScoreMult) : base
    }
    // Perillas de corrida según modo, en un solo sitio (nada de ternarios
    // esparcidos que luego se desincronizan).
    var contactIFramesNow: Double {
        isBloodRun ? Balance.lunaContactIFrames : Balance.contactIFrames
    }
    var heartHealNow: Double {
        isBloodRun ? Balance.lunaHeartHeal : Balance.heartHeal
    }
    var sancochoHealNow: Double {
        isBloodRun ? Balance.lunaSancochoHeal : Balance.sancochoHeal
    }
    // Safe area REAL, empujada por el view controller cuando la vista entra
    // en la ventana (Alpha 3). Antes se leía view.safeAreaInsets al
    // presentar en viewDidLoad, cuando aún valía CERO, y nada remaquetaba
    // después: por eso el reloj quedaba tapado por la Dynamic Island de
    // William. Respaldo a la vista solo mientras no ha llegado el aviso.
    var safeTop: CGFloat {
        safeInsets.top > 0 ? safeInsets.top : (view?.safeAreaInsets.top ?? 0)
    }
    var safeBottom: CGFloat {
        safeInsets.bottom > 0 ? safeInsets.bottom : (view?.safeAreaInsets.bottom ?? 0)
    }

    /// La llama GameViewController en viewSafeAreaInsetsDidChange y en cada
    /// layout, con max(vista, ventana) por si el .ignoresSafeArea() de
    /// SwiftUI deja los insets de la vista a cero. Idempotente: si no cambió
    /// más de medio punto, no toca nada.
    func applySafeAreaInsets(_ insets: UIEdgeInsets) {
        let changed = abs(insets.top - safeInsets.top) > 0.5
            || abs(insets.bottom - safeInsets.bottom) > 0.5
            || abs(insets.left - safeInsets.left) > 0.5
            || abs(insets.right - safeInsets.right) > 0.5
        safeInsets = insets
        if !didSetup || !changed { return }
        layoutHUD()
        // El splash no usa safe area (arte a pantalla completa y grupo al
        // centro): redibujarlo solo reiniciaría su reloj y su cacareo.
        if state != .splash { relayoutCurrentScreen() }
        if smokeMode { printSafeAreaReport() }
    }

    /// Redibuja la pantalla actual al tamaño/insets nuevos. En partida no
    /// hay nada que redibujar: el HUD ya se remaquetó en layoutHUD().
    func relayoutCurrentScreen() {
        switch state {
        case .splash: showSplash()
        case .menu:
            if a5ShowingScreen { a5RedrawCurrentScreen() }
            else if a4ShowingSelect { a4ShowCharacterSelect() }
            else if showingHowTo { showHowTo() } else { showMenu() }
        case .paused: if sys51GuideOpen { sys51ShowGuide() } else { showPause() }
        case .levelUp: if sys51GuideOpen { sys51ShowGuide() } else { showLevelUpOverlay() }
        case .ended: showEndOverlay()
        case .playing: break
        }
    }

    /// Una línea para el CI: tamaño, insets y dónde queda la pill del reloj.
    /// La pill mide 40 pt y va centrada en top-35, con top = borde - max(
    /// safeTop, 14): su borde superior queda a max(safeTop,14)+15 del borde
    /// físico. Isla (59): 74. Notch (47): 62. Sin notch (0): 29, como en 2.2.
    func printSafeAreaReport() {
        let pillTop = max(safeTop, 14) + 15
        let fallo = safeTop > 30 && pillTop < safeTop + 4
        print(String(format: "CLUCK_SAFE size=%.0fx%.0f insets t=%.0f b=%.0f pillTopDesdeBorde=%.0f%@",
                     size.width, size.height, safeTop, safeBottom, pillTop,
                     fallo ? " FALLO" : ""))
    }

    // MARK: Arranque

    override func didMove(to view: SKView) {
        super.didMove(to: view)
        if didSetup { return }
        // Red de seguridad del crash de Alpha 2: jamas construir pantallas
        // con una escena de tamano cero (los anchos derivados salen
        // negativos y SpriteKit lanza NSInvalidArgumentException).
        if size.width < 100 || size.height < 100 {
            size = UIScreen.main.bounds.size
        }
        FontLoader.registerOnce()
        backgroundColor = Palette.night
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        isUserInteractionEnabled = true
        physicsWorld.speed = 0   // no hay ni un SKPhysicsBody: que ni lo intente
        // --cluck-quality=1|2 fuerza el nivel adaptativo (medir/ver el recorte).
        for argument in ProcessInfo.processInfo.arguments
        where argument.hasPrefix("--cluck-quality=") {
            if let value = Int(argument.dropFirst("--cluck-quality=".count)) {
                forcedQuality = min(2, max(0, value))
                qualityLevel = forcedQuality ?? 0
            }
        }

        addChild(worldNode)
        addChild(cameraNode)
        camera = cameraNode

        hudNode.zPosition = 1000
        overlayNode.zPosition = 2000
        cameraNode.addChild(hudNode)
        cameraNode.addChild(overlayNode)

        joystickBase.fillColor = SKColor(white: 1.0, alpha: 0.07)
        joystickBase.strokeColor = SKColor(white: 1.0, alpha: 0.38)
        joystickBase.lineWidth = 2
        joystickBase.zPosition = 900
        joystickBase.isHidden = true
        joystickKnob.fillColor = SKColor(red: 1.0, green: 0.94, blue: 0.80, alpha: 0.88)
        joystickKnob.strokeColor = Palette.goldDark
        joystickKnob.lineWidth = 2
        joystickKnob.zPosition = 901
        joystickKnob.isHidden = true
        cameraNode.addChild(joystickBase)
        cameraNode.addChild(joystickKnob)

        sound.muted = UserDefaults.standard.bool(forKey: "cluck.muted")
        hapticsEnabled = UserDefaults.standard.object(forKey: "cluck.haptics") == nil
            || UserDefaults.standard.bool(forKey: "cluck.haptics")
        a5LoadMeta()
        selectedMode = UserDefaults.standard.bool(forKey: "cluck.bloodMode")
            ? .bloodMoon : .normal

        // Tinte ambiental (noche -> luna de sangre -> amanecer): un solo
        // sprite de color sobre el mundo y bajo el HUD. Barato y efectivo.
        ambientOverlay.zPosition = 500
        ambientOverlay.isUserInteractionEnabled = false
        cameraNode.addChild(ambientOverlay)

        preloadTextures()
        buildHUD()
        prepareWorld()
        resetRunStats()
        layoutHUD()
        didSetup = true
        showSplash()
        if ProcessInfo.processInfo.arguments.contains("--cluck-smoke") {
            // Solo CI (tools/smoke-test.sh): tras el splash y el título, una
            // partida CARGADA de verdad (minuto 7, ~95 enemigos, guns,
            // pollitos y tornado, pollo corriendo en círculos) con medición
            // CLUCK_PERF en el log. El simulador no es el iPhone de William,
            // pero una regresión de rendimiento se ve aquí antes que en su mano.
            smokeMode = true
            print("SMOKE-APP: arranque, estado=\(stateName) tamano=\(Int(size.width))x\(Int(size.height))")
            run(SKAction.sequence([
                // Arranque rápido: el splash se ejercita 0,3 s y a medir. En
                // 2.2 la espera de 2,4 s + el arranque en frío se comían casi
                // todo el timeout del script y solo se medían ~4 s de partida.
                SKAction.wait(forDuration: 0.3),
                SKAction.run { [weak self] in self?.startSmokeRun() }
            ]))
        }

        // Si la app pasa a segundo plano en mitad de una oleada, pausa sola.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillResignActive),
            name: UIApplication.willResignActiveNotification,
            object: nil)
    }

    @objc func appWillResignActive() {
        if state == .playing {
            endJoystick()
            showPause()
        }
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        if !didSetup { return }
        if size.width < 100 || size.height < 100 { return }
        rebuildGroundTiles()
        layoutHUD()
        // Los menús se redibujan al tamaño nuevo (rotación no hay, pero el
        // primer layout de la vista sí puede llegar tras crear la escena).
        ambientOverlay.size = CGSize(width: size.width + 60, height: size.height + 60)
        relayoutCurrentScreen()
    }

    // MARK: Texturas y piezas de UI

    func tex(_ name: String) -> SKTexture {
        // Atlas primero (salvo fase A legacy del smoke): la subtextura tiene
        // EXACTAMENTE el mismo size() que la suelta, así que makeSprite,
        // makeAspectSprite y los ciclos de animación no notan el cambio.
        if !legacyPerfMode, let atlas = atlasTextures[name] { return atlas }
        return looseTex(name)
    }

    func looseTex(_ name: String) -> SKTexture {
        if let cached = textureCache[name] { return cached }
        let texture = SKTexture(imageNamed: name)
        // Pixel art crujiente; la ilustración grande de portada, suave.
        texture.filteringMode = (name == "intro" || name == "splash_art") ? .linear : .nearest
        // Alpha 2.2, causa de lag medida: el arte llega a 300-650 px y se
        // dibuja a 20-90 pt. Sin mipmaps, la GPU lee la textura ENTERA para
        // cada sprite pequeño (ancho de banda y shimmering); con mipmaps lee
        // el nivel que toca. usesMipmaps viene en false por defecto.
        texture.usesMipmaps = true
        textureCache[name] = texture
        return texture
    }


    // MARK: Atlas de campo generado en runtime (Alpha 3, la palanca grande)
    //
    // En 2.2 cada frame de animación era una textura GPU distinta (16 solo de
    // enemigos) y los ~100 cuerpos visibles eran ~100 draw calls, hiciera lo
    // que hiciera ignoresSiblingOrder. Aquí se empaquetan en UNA página los
    // 58 sprites del campo y sus capas vecinas: pollo/pollitos/enemigos/Chef
    // x4, props, las 4 guns, estrella, maíz, proyectiles y pickups (caben:
    // medido sobre los PNG reales, 4096x1412 con 24 px de separación; el
    // maíz y las balas también dejan de cambiar de textura). Fuera quedan
    // ground (ya es 1 lote y se repite), intro/splash (ilustración grande,
    // .linear) y las texturas FX generadas.
    //
    // Defensivo a propósito (Alpha 2 ya crasheó una vez en el arranque):
    // TODO-O-NADA. Si falta una imagen, si algo no cabe, si la página sale
    // de otro tamaño o si una sola subtextura no devuelve el tamaño exacto
    // de su PNG, se tira el atlas entero en silencio y el juego se ve igual
    // con texturas sueltas. Sin force-unwraps y con tamaños clampados.
    //
    // Mipmaps SÍ, con red: 24 px entre sprites y 8 px de extrusión por lado
    // (la imagen estirada bajo la exacta). El sprite que más se encoge en
    // pantalla @3x es el maíz (136 px -> ~60 px, nivel de mip 1) y la rata
    // apenas 1,4x; a nivel 1-2 aún quedan 6-12 px de separación con el borde
    // extruido del propio sprite, no con el vecino. Sin mipmaps volvería el
    // coste de ancho de banda que 2.2 ya midió. .nearest como siempre.

    static let fieldAtlasNames: [String] = {
        var names: [String] = []
        for prefix in ["chicken", "cow", "horse", "caona", "pig", "goat", "dog", "fox", "rat", "raccoon", "bat", "chef", "butcher", "crow", "quebrantador"] {
            for index in 1...14 { names.append("\(prefix)\(index)") }
        }
        for index in 1...4 { names.append("chick\(index)") }
        names += ["chick", "barn", "tree", "rock", "fence_h", "fence_v", "lantern",
                  "well", "tractor", "hay", "hay_damaged", "hay_gold",
                  "gun_shotgun", "gun_rifle", "gun_minigun", "gun_launcher", "star",
                  "corn", "egg", "feather", "bullet", "grenade", "heart",
                  "magnet", "shield", "chili", "coffee", "bomb", "goldenegg", "chest",
                  "weapon_milk", "weapon_bell", "weapon_lasso", "weapon_horseshoe",
                  "weapon_macana", "weapon_roots", "weapon_apple", "weapon_horn", "weapon_whistle",
                  "milk_splash", "slingshot_stone", "spit", "trap", "coin",
                  "corn_stalk", "scarecrow", "portrait_pig", "portrait_goat", "portrait_dog"]
        return names
    }()

    func buildFieldAtlas() {
        if !Perf.useFieldAtlas {
            atlasReport = "CLUCK_ATLAS desactivado por flag"
            print(atlasReport)
            return
        }
        struct Item { var name: String; var image: UIImage; var size: CGSize }
        var items: [Item] = []
        for name in GameScene.fieldAtlasNames {
            guard let image = UIImage(named: name) else {
                atlasReport = "CLUCK_ATLAS FALLO falta \(name): texturas sueltas"
                print(atlasReport)
                return
            }
            // Píxeles de verdad (los imageset son 1x, pero no nos lo creemos).
            let pixels: CGSize
            if let cg = image.cgImage {
                pixels = CGSize(width: CGFloat(cg.width), height: CGFloat(cg.height))
            } else {
                pixels = CGSize(width: image.size.width * image.scale,
                                height: image.size.height * image.scale)
            }
            if pixels.width < 2 || pixels.height < 2 || pixels.width > 4000 {
                atlasReport = "CLUCK_ATLAS FALLO tamano raro en \(name): texturas sueltas"
                print(atlasReport)
                return
            }
            items.append(Item(name: name, image: image, size: pixels))
        }

        // Estanterías (shelf packing) por alto descendente, orden estable.
        let pageWidth: CGFloat = 4096
        let gap: CGFloat = 24
        let margin: CGFloat = 12
        items.sort {
            $0.size.height != $1.size.height ? $0.size.height > $1.size.height
                                             : $0.name < $1.name
        }
        var placements: [(item: Item, rect: CGRect)] = []
        var x = margin
        var y = margin
        var shelfHeight: CGFloat = 0
        for item in items {
            if x + item.size.width + margin > pageWidth {
                x = margin
                y += shelfHeight + gap
                shelfHeight = 0
            }
            placements.append((item, CGRect(x: x, y: y,
                                            width: item.size.width,
                                            height: item.size.height)))
            x += item.size.width + gap
            shelfHeight = max(shelfHeight, item.size.height)
        }
        let pageHeight = y + shelfHeight + margin
        if pageHeight < 16 || pageHeight > 4096 || placements.count != items.count {
            atlasReport = "CLUCK_ATLAS FALLO no cabe (alto \(Int(pageHeight))): texturas sueltas"
            print(atlasReport)
            return
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1            // 1 pt = 1 px: los rects son los píxeles
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: pageWidth, height: pageHeight), format: format)
        let page = renderer.image { context in
            context.cgContext.interpolationQuality = .none
            for placement in placements {
                // Extrusión: la misma imagen estirada 8 px por lado debajo de
                // la exacta. El anillo que queda es el color del borde del
                // propio sprite (casi todo el arte tiene margen transparente,
                // y donde no, es su borde), así el mipmap no mezcla vecinos.
                placement.item.image.draw(in: placement.rect.insetBy(dx: -8, dy: -8))
                placement.item.image.draw(in: placement.rect)
            }
        }
        guard let cg = page.cgImage,
              CGFloat(cg.width) == pageWidth, CGFloat(cg.height) == pageHeight else {
            atlasReport = "CLUCK_ATLAS FALLO pagina de otro tamano: texturas sueltas"
            print(atlasReport)
            return
        }
        let texture = SKTexture(image: page)
        texture.filteringMode = .nearest
        texture.usesMipmaps = true

        // SKTexture(rect:) normaliza con origen ABAJO a la izquierda; el
        // renderer pinta con origen arriba. De ahí el 1 - maxY/alto.
        var built: [String: SKTexture] = [:]
        for placement in placements {
            let rect = placement.rect
            let normalized = CGRect(x: rect.minX / pageWidth,
                                    y: 1.0 - rect.maxY / pageHeight,
                                    width: rect.width / pageWidth,
                                    height: rect.height / pageHeight)
            let sub = SKTexture(rect: normalized, in: texture)
            sub.filteringMode = .nearest
            sub.usesMipmaps = true
            // La red de verdad: si SpriteKit no devuelve el tamaño exacto del
            // PNG, ese rect está mal y se vería arte cortado. Atlas fuera.
            let got = sub.size()
            if abs(got.width - rect.width) > 1.5 || abs(got.height - rect.height) > 1.5 {
                atlasReport = "CLUCK_ATLAS FALLO rect de \(placement.item.name) "
                    + "\(Int(got.width))x\(Int(got.height)) != "
                    + "\(Int(rect.width))x\(Int(rect.height)): texturas sueltas"
                print(atlasReport)
                return
            }
            built[placement.item.name] = sub
        }
        atlasTextures = built
        atlasReport = "CLUCK_ATLAS ok sprites=\(built.count) "
            + "size=\(Int(pageWidth))x\(Int(pageHeight))"
        print(atlasReport)
    }

    /// Ciclo Alpha 4.1 cacheado: 1-12 caminar/aletear, 13 idle, 14 ataque. Si un frame
    /// faltara en el bundle se repite el anterior (y "chick" cae a chick.png):
    /// degradar con elegancia, jamás crashear ni enseñar un hueco.
    func animFrames(_ prefix: String) -> [SKTexture] {
        if let cached = frameCache[prefix] { return cached }
        var frames: [SKTexture] = []
        var last: SKTexture? = nil
        for index in 1...14 {
            let name = "\(prefix)\(index)"
            if UIImage(named: name) != nil {
                last = tex(name)
            } else if last == nil && UIImage(named: prefix) != nil {
                last = tex(prefix)
            }
            if let frame = last { frames.append(frame) }
        }
        if frames.isEmpty { frames = [tex(prefix + "1")] }
        while frames.count < 14 { frames.append(frames[frames.count - 1]) }
        frameCache[prefix] = frames
        return frames
    }

    func cycleFrame(_ phase: Double, count: Int = 12) -> Int {
        let wrapped = phase - floor(phase)
        return min(count - 1, max(0, Int(wrapped * Double(count))))
    }

    /// Volteo con histéresis: hace falta intención clara (no un temblor del
    /// joystick ni del steering) y hay un mínimo entre volteos. Sin esto, un
    /// bicho que viene casi de frente parpadea de un lado a otro.
    func updatedFacing(_ current: CGFloat, timer: inout Double,
                       directionX: CGFloat, dt: Double,
                       threshold: CGFloat = 0.22) -> CGFloat {
        timer = max(0, timer - dt)
        if timer > 0 { return current }
        if directionX > threshold && current < 0 { timer = 0.14; return 1 }
        if directionX < -threshold && current > 0 { timer = 0.14; return -1 }
        return current
    }

    /// Precalienta texturas y ciclos en el splash: que la primera horda no
    /// pague la decodificación de PNGs en mitad de la partida.
    func preloadTextures() {
        buildFieldAtlas()   // si falla, tex() cae a sueltas y nadie se entera
        for prefix in ["chicken", "cow", "horse", "caona", "pig", "goat", "dog", "sapo", "oveja", "nutria", "pinguino", "chick", "fox", "rat", "raccoon", "bat", "chef", "butcher", "crow", "quebrantador"] {
            _ = animFrames(prefix)
        }
        for name in ["ground", "corn", "egg", "feather", "bullet", "grenade",
                     "heart", "hay", "hay_damaged", "hay_gold", "tree", "rock",
                     "fence_h", "fence_v", "lantern", "barn", "well", "tractor",
                     "gun_shotgun", "gun_rifle", "gun_minigun", "gun_launcher",
                     "star", "magnet", "shield", "chili", "coffee", "bomb",
                     "goldenegg", "chest", "intro"] {   // intro: que el splash tape su decodificación
            _ = tex(name)
        }
        // Picos de "primera vez" (Alpha 3): las texturas FX se generaban
        // perezosamente (el primer picotazo pagaba su renderer, la primera
        // explosión el suyo), cada sonido decodificaba su WAV al estrenarse
        // y las primeras etiquetas de daño nacían sin pool. Todo aquí, en el
        // splash, donde un pelo de arranque no se nota y un tirón sí.
        _ = softDiscTexture()
        _ = ringTexture()
        _ = ringTexture(thin: true)
        _ = slashTexture()
        sound.prewarm()
        for _ in 0..<12 { damageLabelPool.append(makeLabel("0", size: 17)) }
        for _ in 0..<8 { damageLabelPoolBig.append(makeLabel("0", size: 23)) }
        SKTexture.preload(Array(textureCache.values) + Array(atlasTextures.values)) { }
    }

    // MARK: Texturas de efectos generadas (adiós, SKShapeNode por entidad)
    //
    // Causa de lag nº 1 de Alpha 2.1: cada sombra, halo, niebla, luciérnaga,
    // humo y anillo era un SKShapeNode. SpriteKit NO agrupa shape nodes en
    // lotes (cada uno es su propio draw call con su teselación), y en una
    // horda había 100+ sombras y decenas de halos/niebla en pantalla. Ahora
    // son 4 texturas blancas generadas una vez (disco suave, elipse, anillo,
    // arco de picotazo) teñidas por color: sprites normales, agrupables.

    var fxTextureCache: [String: SKTexture] = [:]

    func fxTexture(_ key: String, size: CGFloat,
                           draw: (CGContext, CGRect) -> Void) -> SKTexture {
        if let cached = fxTextureCache[key] { return cached }
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let image = renderer.image { context in
            draw(context.cgContext, CGRect(x: 0, y: 0, width: size, height: size))
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        texture.usesMipmaps = true
        fxTextureCache[key] = texture
        return texture
    }

    /// Disco blanco con borde suave (sombras, halos, niebla, humo, destellos).
    func softDiscTexture() -> SKTexture {
        return fxTexture("disc", size: 128) { ctx, rect in
            let space = CGColorSpaceCreateDeviceRGB()
            let colors = [SKColor(white: 1, alpha: 1).cgColor,
                          SKColor(white: 1, alpha: 0.85).cgColor,
                          SKColor(white: 1, alpha: 0).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: space, colors: colors,
                                         locations: [0, 0.62, 1]) {
                ctx.drawRadialGradient(gradient,
                                       startCenter: CGPoint(x: rect.midX, y: rect.midY),
                                       startRadius: 0,
                                       endCenter: CGPoint(x: rect.midX, y: rect.midY),
                                       endRadius: rect.width / 2, options: [])
            }
        }
    }

    /// Degradado vertical blanco (opaco en un extremo, cero en el otro),
    /// para velos de menú SIN borde duro: el arte 3.1 ya trae sus zonas
    /// oscuras y un rectángulo sólido le cortaba la luna y las patas.
    func gradientTexture(darkAtTop: Bool) -> SKTexture {
        return fxTexture(darkAtTop ? "veilTop" : "veilBottom", size: 128) { ctx, rect in
            let space = CGColorSpaceCreateDeviceRGB()
            let colors = [SKColor(white: 1, alpha: 1).cgColor,
                          SKColor(white: 1, alpha: 0.45).cgColor,
                          SKColor(white: 1, alpha: 0).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: space, colors: colors,
                                         locations: [0, 0.55, 1]) {
                // En la imagen la Y baja, y SpriteKit la muestra tal cual:
                // empezar en y=0 es empezar ARRIBA del sprite.
                let start = CGPoint(x: rect.midX, y: darkAtTop ? 0 : rect.height)
                let end = CGPoint(x: rect.midX, y: darkAtTop ? rect.height : 0)
                ctx.drawLinearGradient(gradient, start: start, end: end, options: [])
            }
        }
    }

    /// Anillo blanco fino; el grosor escala con el radio, como una onda.
    func ringTexture(thin: Bool = false) -> SKTexture {
        return fxTexture(thin ? "ringThin" : "ring", size: 256) { ctx, rect in
            ctx.setStrokeColor(SKColor.white.cgColor)
            ctx.setLineWidth(thin ? 3.5 : 9)
            ctx.strokeEllipse(in: rect.insetBy(dx: 6, dy: 6))
        }
    }

    /// Arco de picotazo (antes: un CGPath + SKShapeNode por picotazo).
    func slashTexture() -> SKTexture {
        return fxTexture("slash", size: 128) { ctx, rect in
            ctx.setStrokeColor(SKColor.white.cgColor)
            ctx.setLineWidth(10)
            ctx.setLineCap(.round)
            // En coordenadas de imagen la Y baja; el arco queda abierto a la
            // izquierda, igual que el path original al pasarlo a SpriteKit.
            ctx.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: 52,
                       startAngle: -1.15, endAngle: 1.15, clockwise: false)
            ctx.strokePath()
        }
    }

    func fxSprite(_ texture: SKTexture, width: CGFloat, height: CGFloat,
                          color: SKColor, alpha: CGFloat = 1) -> SKSpriteNode {
        let sprite = SKSpriteNode(texture: texture)
        sprite.size = CGSize(width: max(1, width), height: max(1, height))
        sprite.color = color
        sprite.colorBlendFactor = 1.0   // tiñe la textura blanca, conserva su alfa
        sprite.alpha = alpha
        return sprite
    }

    func makeSprite(_ name: String, width: CGFloat, height: CGFloat) -> SKSpriteNode {
        let sprite = SKSpriteNode(texture: tex(name))
        sprite.size = CGSize(width: max(1, width), height: max(1, height))
        return sprite
    }

    func makeSprite(_ name: String, size: CGFloat) -> SKSpriteNode {
        return makeSprite(name, width: size, height: size)
    }

    func makeShadow(width: CGFloat) -> SKSpriteNode {
        let shadow = fxSprite(softDiscTexture(), width: max(2, width),
                              height: max(1, width * 0.34),
                              color: SKColor.black, alpha: 0.42)
        shadow.zPosition = -2
        return shadow
    }

    /// ¿Vale la pena dibujar este efecto? Fuera de pantalla no nace (Alpha 2.2).
    func nearScreen(_ point: CGPoint, margin: CGFloat = 90) -> Bool {
        return abs(point.x - cameraNode.position.x) <= size.width / 2 + margin
            && abs(point.y - cameraNode.position.y) <= size.height / 2 + margin
    }

    /// Tope global de partículas sueltas (plumas, paja, humo, casquillos...).
    /// Devuelve false si el campo ya está lleno de confeti.
    var fxCapNow: Int {
        if legacyPerfMode { return Perf.fxCapLegacy }
        return qualityLevel >= 2 ? 18 : (qualityLevel == 1 ? 34 : Perf.fxCap)
    }

    func claimFX(_ count: Int = 1) -> Bool {
        if fxAlive + count > fxCapNow { return false }
        fxAlive += count
        return true
    }

    /// Fusible de proyectiles: con 4 armas no debería tocarse nunca. Si se
    /// toca, muere el disparo MÁS VIEJO, no el que acabas de hacer.
    func addProjectile(_ projectile: Projectile) {
        sys51StyleProjectile(projectile)   // proyectil evolucionado
        if projectiles.count >= Perf.projectileCap,
           let index = projectiles.firstIndex(where: { !$0.dead }) {
            projectiles[index].dead = true
            projectiles[index].node.removeFromParent()
            projectiles.remove(at: index)
        }
        projectiles.append(projectile)
    }

    /// Un háptico cada 0,09 s como mucho: tres granadas juntas eran tres
    /// golpes de Taptic Engine en el mismo frame.
    func throttledHaptic(_ generator: UIImpactFeedbackGenerator) {
        if !hapticsEnabled { return }
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastHapticTime < 0.09 { return }
        lastHapticTime = now
        generator.impactOccurred()
    }

    /// Vibración suave de Alpha 5.1 (daño/cofre/evolución): impacto
    /// ligero con intensidad baja, con su propio throttle de 0,18 s
    /// para que recoger el cofre y abrirlo no sean dos golpes seguidos.
    func softHaptic(_ kind: String, intensity: CGFloat) {
        if !hapticsEnabled { return }
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastSoftHapticTime < 0.18 { return }
        lastSoftHapticTime = now
        lastHapticTime = now
        softHapticCount += 1
        lastSoftHapticKind = kind
        lightHaptic.impactOccurred(intensity: intensity)
    }

    /// Notificaciones hápticas (victoria/nivel/desbloqueo) con el mismo
    /// ajuste on/off: apagada la vibración, no vibra nada.
    func gatedNotify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        if !hapticsEnabled { return }
        notifyHaptic.notificationOccurred(type)
    }

    // MARK: Capas Z fijas por compensación (Alpha 3, Paso A)
    //
    // La Z efectiva de un hijo es la suya más la del padre. En 2.2 la sombra
    // (-2) se dibujaba en la banda de cuerpos de ~91 pt más al norte y la
    // barra de vida (+4/+5) en la de ~200 pt más al sur: aunque todos los
    // cuerpos compartieran textura, sombras y barras rompían el lote cada
    // pocas entidades. Ahora, al cambiar de banda, los hijos se compensan
    // para caer TODOS en la misma capa efectiva. De paso se corrige el
    // dibujo: ninguna sombra pinta sobre un cuerpo y ningún granero del sur
    // tapa una barra de vida. El orden por Y de los cuerpos no se toca.

    func applyEnemyDepth(_ enemy: Enemy, z: CGFloat) {
        enemy.node.zPosition = z
        if legacyPerfMode {
            enemy.shadowNode?.zPosition = -2
            enemy.auraNode?.zPosition = -1
            enemy.crownNode?.zPosition = 3
            enemy.hpBack?.zPosition = 4
            enemy.hpFill?.zPosition = 5
            enemy.guardNode?.zPosition = 2
            enemy.telegraphMark?.zPosition = -2
            return
        }
        enemy.guardNode?.zPosition = Perf.glowZ - z
        enemy.telegraphMark?.zPosition = Perf.shadowZ - z
        enemy.shadowNode?.zPosition = Perf.shadowZ - z
        enemy.auraNode?.zPosition = Perf.glowZ - z
        enemy.crownNode?.zPosition = Perf.crownZ - z
        enemy.hpBack?.zPosition = Perf.hpBackZ - z
        enemy.hpFill?.zPosition = Perf.hpFillZ - z
    }

    func applyPropDepth(_ prop: Prop, z: CGFloat) {
        prop.node.zPosition = z
        if legacyPerfMode {
            prop.shadowNode?.zPosition = -2
            prop.glowNode?.zPosition = prop.glowLegacyZ
            return
        }
        prop.shadowNode?.zPosition = Perf.shadowZ - z
        prop.glowNode?.zPosition = Perf.glowZ - z
    }

    // MARK: Calidad adaptativa (red de seguridad, solo presentación)
    //
    // EMA del frame real con histéresis de verdad: recorta si la media pasa
    // de 19 ms durante 2 s, recupera solo si baja de 17,5 ms durante 6 s
    // (la auditoría decía 15, pero a 60 fps preferidos el vsync pone el
    // suelo en ~16,7: con 15 no se recuperaría JAMÁS), un
    // nivel por vez y 4 s mínimos entre cambios. Jamás toca enemigos, daño
    // ni velocidades. Nivel 1: FX 34, sin niebla/luciérnagas, números solo
    // críticos y jefes, menos humo, sin casquillos. Nivel 2: además sin
    // tinte ni halos de prop, FX 18 y anillos sin disco. En smoke va
    // desactivada (que el A/B mida el código, no al controlador) salvo
    // --cluck-quality=N. Si el juego NECESITA el nivel 2 en horda normal,
    // el arreglo de fondo no ha funcionado y hay que decirlo.

    func updateAdaptiveQuality(raw: Double, dt: Double) {
        if smokeMode || forcedQuality != nil { return }
        if raw <= 0 || raw > 0.250 { return }   // cartas, segundo plano: no cuentan
        frameEMAms += (raw * 1000 - frameEMAms) * 0.05
        qualityChangeCooldown = max(0, qualityChangeCooldown - dt)
        qualitySlowTime = frameEMAms > 19 ? qualitySlowTime + dt : 0
        qualityFastTime = frameEMAms < 17.5 ? qualityFastTime + dt : 0
        if qualityChangeCooldown > 0 { return }
        if qualitySlowTime >= 2.0 && qualityLevel < 2 {
            qualityLevel += 1
            qualitySlowTime = 0
            qualityChangeCooldown = 4.0
            applyQualityVisibility()
        } else if qualityFastTime >= 6.0 && qualityLevel > 0 {
            qualityLevel -= 1
            qualityFastTime = 0
            qualityChangeCooldown = 4.0
            applyQualityVisibility()
        }
    }

    func applyQualityVisibility() {
        let light = !legacyPerfMode && qualityLevel >= 1
        let minimum = !legacyPerfMode && qualityLevel >= 2
        for fog in fogNodes { fog.isHidden = light }
        for fly in fireflies { fly.isHidden = light }
        ambientOverlay.isHidden = minimum
        for prop in props { prop.glowNode?.isHidden = minimum }
    }

    func releaseFX(_ count: Int = 1) {
        fxAlive = max(0, fxAlive - count)
    }

    // MARK: Etiquetas centradas de verdad (Alpha 2.2)
    //
    // Medido en los TTF del proyecto, no a ojo:
    //  · Press Start 2P: ascender 1,00 em, descender 0. La tinta de
    //    mayúsculas y dígitos vive entre +0,125 y +1,00 em sobre la línea
    //    base (centro óptico +0,5625 em), y cada glifo avanza 1,00 em pero
    //    solo pinta 0...0,875: el texto "centrado" por caja se ve corrido a
    //    la izquierda 0,0625 em y alto. Por eso los botones se veían torcidos.
    //  · VT323: ascender 0,80, descendente -0,20, mayúsculas 0...0,56 em,
    //    acentos hasta 0,80 y colas hasta -0,16 (centro óptico ~+0,26 em).
    //    Avance fijo de 0,40 em y tinta casi simétrica.
    // La solución determinista: verticalAlignmentMode = .baseline (el único
    // modo sin ambigüedad) y `place(_:at:)` coloca la línea base para que el
    // CENTRO DE LA TINTA caiga exactamente en el punto pedido, con la
    // corrección horizontal de Press Start según la alineación. Todo el UI
    // pasa por aquí: splash, título, HUD, cartas, pausa, avisos y final.
    // El texto multilínea no usa el numberOfLines de SpriteKit (su caja es
    // justo la que descentraba): makeTextBlock parte las líneas a mano
    // —ambas fuentes son monoespaciadas— y centra el bloque por tinta.

    func resolvedFontSize(_ size: CGFloat, font: String) -> CGFloat {
        // Press Start 2P es ANCHA (cada glifo 1 em) y VT323 es pequeña para
        // su cuerpo: se reescala aquí una sola vez para que los tamaños
        // pedidos en el código sigan significando lo mismo que en Alpha 1.
        if font == Fonts.heavy && Fonts.isPixel { return size * 0.68 }
        if font == Fonts.demi && Fonts.isTerminal { return size * 1.38 }
        return size
    }

    func opticalCenterEm(_ fontName: String?) -> CGFloat {
        if fontName == "PressStart2P-Regular" { return 0.555 }
        if fontName == "VT323-Regular" { return 0.26 }
        return 0.34   // Avenir Next de emergencia
    }

    /// Coloca una etiqueta para que el centro óptico de su tinta quede en
    /// `point` (en horizontal respeta su alineación: centro, izquierda o
    /// derecha de la tinta, no de la caja de avances).
    func place(_ label: SKLabelNode, at point: CGPoint) {
        var x = point.x
        if label.fontName == "PressStart2P-Regular" {
            switch label.horizontalAlignmentMode {
            case .center: x += label.fontSize * 0.0625
            case .right:  x += label.fontSize * 0.125
            case .left:   break   // la tinta nace en 0: ya está donde toca
            @unknown default: break
            }
        }
        label.position = CGPoint(x: x,
                                 y: point.y - opticalCenterEm(label.fontName) * label.fontSize)
    }

    func makeLabel(_ text: String, size: CGFloat, color: SKColor = Palette.cream,
                           font: String = Fonts.heavy,
                           align: SKLabelHorizontalAlignmentMode = .center,
                           maxWidth: CGFloat = 0) -> SKLabelNode {
        let label = SKLabelNode(fontNamed: font)
        label.text = text
        var adjusted = resolvedFontSize(size, font: font)
        if font == Fonts.heavy && Fonts.isPixel {
            // Ninguna línea pixel puede salirse de la pantalla.
            let longest = text.components(separatedBy: "\n").map { $0.count }.max() ?? 0
            if longest > 4 && self.size.width > 10 {
                adjusted = min(adjusted, (self.size.width - 18) / CGFloat(longest))
            }
        }
        label.fontSize = adjusted
        label.fontColor = color
        label.horizontalAlignmentMode = align
        label.verticalAlignmentMode = .baseline   // ver place(_:at:)
        // Alpha 5.2: ajuste por caja real (emoji/símbolos incluidos).
        // Sin maxWidth, al menos nunca más ancha que la pantalla útil;
        // con maxWidth, contenida en su panel/columna/botón.
        let limit = maxWidth > 0 ? maxWidth
            : (self.size.width > 40 ? self.size.width - 24 : 0)
        if limit > 0 { layout52Fit(label, maxWidth: limit) }
        return label
    }

    /// Ancho de un carácter: ambas fuentes pixel son monoespaciadas.
    func charWidthEm(_ font: String) -> CGFloat {
        if font == "PressStart2P-Regular" { return 1.0 }
        if font == "VT323-Regular" { return 0.40 }
        return 0.54
    }

    /// Unidades visuales de una palabra: emoji/símbolos ocupan ~2,4
    /// caracteres de las fuentes pixel (antes desbordaban la caja).
    func layout52VisualUnits(_ text: String) -> CGFloat {
        var units: CGFloat = 0
        for scalar in text.unicodeScalars {
            if scalar.value > 0x2500 { units += 2.4 }
            else if scalar.value > 0x2000 { units += 1.6 }
            else { units += 1 }
        }
        return units
    }

    func wrappedLines(_ text: String, maxChars: Int) -> [String] {
        let limit = CGFloat(max(4, maxChars))
        var lines: [String] = []
        for paragraph in text.components(separatedBy: "\n") {
            var current = ""
            func flush() {
                if !current.isEmpty { lines.append(current); current = "" }
            }
            for word in paragraph.split(separator: " ") {
                var piece = String(word)
                // Palabra más larga que la caja: se parte, nunca se corta.
                while layout52VisualUnits(piece) > limit {
                    flush()
                    var head = ""
                    for character in piece {
                        if layout52VisualUnits(head + String(character)) > limit { break }
                        head.append(character)
                    }
                    if head.isEmpty { head = String(piece.prefix(1)) }
                    lines.append(head)
                    piece = String(piece.dropFirst(head.count))
                }
                if current.isEmpty {
                    current = piece
                } else if layout52VisualUnits(current) + 1
                            + layout52VisualUnits(piece) <= limit {
                    current += " " + piece
                } else {
                    flush()
                    current = piece
                }
            }
            lines.append(current)
        }
        return lines
    }

    /// Bloque de texto con wrap propio, centrado por tinta en su origen
    /// (o colgando de él si topAnchored). Si no cabe en maxHeight, la fuente
    /// baja un poco antes que desbordar la carta o el panel.
    func makeTextBlock(_ text: String, size: CGFloat,
                               color: SKColor = Palette.cream,
                               font: String = Fonts.demi,
                               align: SKLabelHorizontalAlignmentMode = .center,
                               maxWidth: CGFloat, maxHeight: CGFloat = 0,
                               topAnchored: Bool = false) -> SKNode {
        var requested = size
        var lines: [String] = []
        var lineHeight: CGFloat = 10
        for _ in 0..<16 {
            let fontSize = resolvedFontSize(requested, font: font)
            let maxChars = max(6, Int(maxWidth / max(1, charWidthEm(font) * fontSize)))
            lines = wrappedLines(text, maxChars: maxChars)
            lineHeight = fontSize * (font == "PressStart2P-Regular" ? 1.35 : 1.02)
            if maxHeight <= 0 || CGFloat(lines.count) * lineHeight <= maxHeight { break }
            requested *= 0.92
        }
        let node = SKNode()
        let total = CGFloat(lines.count) * lineHeight
        for (index, line) in lines.enumerated() {
            if line.isEmpty { continue }
            let label = makeLabel(line, size: requested, color: color,
                                  font: font, align: align)
            let centerY = topAnchored
                ? -lineHeight / 2 - CGFloat(index) * lineHeight
                : total / 2 - lineHeight / 2 - CGFloat(index) * lineHeight
            place(label, at: CGPoint(x: 0, y: centerY))
            node.addChild(label)
        }
        return node
    }

    func makePanel(width: CGFloat, height: CGFloat,
                           fill: SKColor = Palette.panel,
                           stroke: SKColor = Palette.goldDark,
                           radius: CGFloat = 18, lineWidth: CGFloat = 2) -> SKShapeNode {
        let panel = SKShapeNode(rectOf: CGSize(width: max(10, width), height: max(10, height)), cornerRadius: radius)
        panel.fillColor = fill
        panel.strokeColor = stroke
        panel.lineWidth = lineWidth
        // Marco interior fino, como cartel de madera clavado: el mismo gesto
        // western en paneles, cartas y botones (Alpha 2.2).
        if width > 70 && height > 44 {
            let inner = SKShapeNode(rectOf: CGSize(width: width - 9, height: height - 9),
                                    cornerRadius: max(4, radius - 5))
            inner.fillColor = SKColor.clear
            inner.strokeColor = stroke.withAlphaComponent(0.38)
            inner.lineWidth = 1.2
            inner.zPosition = 0.4
            panel.addChild(inner)
        }
        return panel
    }

    /// Botón de menú: se registra solo para que el toque lo encuentre.
    func makeButton(id: String, text: String, width: CGFloat, height: CGFloat = 58,
                            fill: SKColor = Palette.buttonDark, fontSize: CGFloat = 21,
                            textColor: SKColor = Palette.cream) -> SKNode {
        let container = SKNode()
        let body = makePanel(width: width, height: height, fill: fill,
                             stroke: Palette.gold, radius: height / 2.6, lineWidth: 2.5)
        body.zPosition = 0
        container.addChild(body)
        let label = makeLabel(text, size: fontSize, color: textColor,
                              maxWidth: max(10, width - 18))
        layout52Fit(label, maxWidth: max(10, width - 18),
                    maxHeight: max(10, height - 10))
        label.name = "layout52-button-label"
        label.zPosition = 1
        place(label, at: CGPoint.zero)   // tinta en el centro exacto del botón
        container.addChild(label)
        buttons.append((id: id, node: container))
        return container
    }

    func makeBar(height: CGFloat, fillColor: SKColor) -> (back: SKSpriteNode, fill: SKSpriteNode) {
        let back = SKSpriteNode(color: Palette.barBack, size: CGSize(width: 100, height: height + 4))
        back.anchorPoint = CGPoint(x: 0, y: 0.5)
        let fill = SKSpriteNode(color: fillColor, size: CGSize(width: 100, height: height))
        fill.anchorPoint = CGPoint(x: 0, y: 0.5)
        fill.zPosition = 1
        return (back, fill)
    }

    func setBar(_ back: SKSpriteNode, _ fill: SKSpriteNode,
                        x: CGFloat, y: CGFloat, width: CGFloat) {
        back.position = CGPoint(x: x - 2, y: y)
        back.size = CGSize(width: max(2, width + 4), height: back.size.height)
        fill.position = CGPoint(x: x, y: y)
        fill.size = CGSize(width: max(1, width), height: fill.size.height)
    }

    func fillBar(_ fill: SKSpriteNode, width: CGFloat, fraction: Double) {
        let f = CGFloat(clampD(fraction, 0, 1))
        fill.size = CGSize(width: max(0.5, width * f), height: fill.size.height)
        fill.isHidden = f <= 0.001
    }

    // MARK: HUD

    func buildHUD() {
        let xp = makeBar(height: 9, fillColor: Palette.xpCyan)
        xpBack = xp.back
        xpFill = xp.fill
        hudNode.addChild(xpBack)
        hudNode.addChild(xpFill)

        let hpBar = makeBar(height: 17, fillColor: Palette.green)
        hpBack = hpBar.back
        hpFill = hpBar.fill
        hudNode.addChild(hpBack)
        hudNode.addChild(hpFill)
        hpLabel = makeLabel("100 / 100", size: 14.5, color: SKColor.white, font: Fonts.bold, maxWidth: 118)
        hpLabel.zPosition = 3
        hudNode.addChild(hpLabel)

        levelLabel = makeLabel("Nv 1", size: 16, color: Palette.xpCyan, maxWidth: 92)
        levelLabel.zPosition = 4
        hudNode.addChild(levelLabel)

        // El reloj vive en su cartelito oscuro: se lee sobre cualquier horda
        // y el número queda centrado en el cartel, no flotando.
        timerPill = makePanel(width: 126, height: 40,
                              fill: SKColor(red: 0.04, green: 0.07, blue: 0.09, alpha: 0.78),
                              stroke: Palette.goldDark, radius: 12, lineWidth: 1.6)
        timerPill.zPosition = 2
        hudNode.addChild(timerPill)
        timerLabel = makeLabel("0:00", size: 30, color: Palette.cream, maxWidth: 104)
        timerLabel.zPosition = 4
        hudNode.addChild(timerLabel)

        killsIcon = makeSprite("fox1", size: 30)
        killsIcon.zPosition = 4
        hudNode.addChild(killsIcon)
        killsLabel = makeLabel("0", size: 18, color: Palette.cream, font: Fonts.bold, maxWidth: 72)
        killsLabel.zPosition = 4
        hudNode.addChild(killsLabel)

        // Botón de pausa: círculo con dos barras, zona de toque generosa.
        let circle = SKShapeNode(circleOfRadius: 21)
        circle.fillColor = SKColor(red: 0.05, green: 0.06, blue: 0.12, alpha: 0.72)
        circle.strokeColor = SKColor(white: 1.0, alpha: 0.55)
        circle.lineWidth = 2
        pauseButton.addChild(circle)
        for offset in [CGFloat(-5.5), CGFloat(5.5)] {
            let bar = SKSpriteNode(color: Palette.cream, size: CGSize(width: 5, height: 17))
            bar.position = CGPoint(x: offset, y: 0)
            bar.zPosition = 1
            pauseButton.addChild(bar)
        }
        hudNode.addChild(pauseButton)

        // Barra de El Chef
        let boss = makeBar(height: 16, fillColor: Palette.red)
        bossBack = boss.back
        bossFill = boss.fill
        bossBarNode.addChild(bossBack)
        bossBarNode.addChild(bossFill)
        bossNameLabel = makeLabel("EL CHEF", size: 17, color: Palette.red, maxWidth: 300)
        bossNameLabel.zPosition = 4
        bossBarNode.addChild(bossNameLabel)
        bossBarNode.isHidden = true
        hudNode.addChild(bossBarNode)

        hudNode.addChild(weaponIconsNode)

        bannerLabel = makeLabel("", size: 34, color: Palette.gold)
        bannerLabel.zPosition = 50
        bannerLabel.alpha = 0
        hudNode.addChild(bannerLabel)
        bannerSubLabel = makeLabel("", size: 16, color: Palette.cream, font: Fonts.demi)
        bannerSubLabel.zPosition = 50
        bannerSubLabel.alpha = 0
        hudNode.addChild(bannerSubLabel)

        hudNode.addChild(buffsNode)

        // Flechas de borde (Alpha 3.1): pool fijo de 5 (máx real 4: un jefe
        // + 3 cofres), creadas una vez y ocultas. Sin asset de flecha: la
        // punta es un triángulo de path hecho aquí, que rota; el icono no.
        for _ in 0..<5 {
            let disc = SKShapeNode(circleOfRadius: 24)
            disc.fillColor = SKColor(red: 0.04, green: 0.06, blue: 0.10, alpha: 0.82)
            disc.strokeColor = Palette.goldDark
            disc.lineWidth = 2
            let icon = makeSprite("chest", size: 34)
            icon.zPosition = 1
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 11, y: 0))
            path.addLine(to: CGPoint(x: -8, y: 9))
            path.addLine(to: CGPoint(x: -8, y: -9))
            path.closeSubpath()
            let tip = SKShapeNode(path: path)
            tip.fillColor = Palette.gold
            tip.strokeColor = SKColor.clear
            tip.zPosition = 1
            let arrow = EdgeArrow(icon: icon, tip: tip)
            arrow.node.addChild(disc)
            arrow.node.addChild(icon)
            arrow.node.addChild(tip)
            arrow.node.zPosition = 40   // sobre barras, bajo el banner (50)
            arrow.node.isHidden = true
            hudNode.addChild(arrow.node)
            edgeArrows.append(arrow)
        }
    }

    /// Flechas hacia lo importante que quedó fuera de pantalla: El Chef, el
    /// mini-jefe en pie y los cofres (que no caducan y se quedan donde la
    /// horda te echó). Se apagan en cuanto el objetivo se ve, y al acabar
    /// la corrida. Sin texto: una etiqueta que cambia por frame se
    /// re-rasteriza por frame. La llama refreshHUD, con la cámara ya movida.
    func updateEdgeArrows() {
        var targets: [(point: CGPoint, key: String, icon: String,
                       tint: SKColor, blend: CGFloat, color: SKColor)] = []
        if state == .playing || state == .paused || state == .levelUp {
            if let chef = boss, !chef.dead {
                targets.append((chef.position, "chef", "chef1",
                                SKColor.white, 0, Palette.red))
            } else if let mini = activeMiniBoss, !mini.dead, let kind = mini.miniBoss {
                targets.append((mini.position, "mini-\(kind.name)",
                                enemyPrefix(mini.kind) + "1", kind.tint, 0.30,
                                Palette.red))
            }
            for drop in drops where drop.kind == .chest && !drop.dead {
                targets.append((drop.node.position, "chest", "chest",
                                SKColor.white, 0, Palette.gold))
            }
        }
        let w = size.width
        let h = size.height
        // Rectángulo de proyección asimétrico: arriba manda el HUD (XP,
        // vida, reloj, buffs) y abajo los slots, así que la flecha flota
        // bajo la fila superior en vez de tapar el reloj.
        let halfW = max(40, w / 2 - 36)
        let topY = max(40, h / 2 - max(safeTop, 14) - 86)
        let bottomY = max(40, h / 2 - max(safeBottom, 14) - 62)
        var slot = 0
        for target in targets {
            if slot >= edgeArrows.count { break }
            let rel = vSub(target.point, cameraNode.position)
            // En pantalla (con un pelo de margen) no hay flecha que valga.
            if abs(rel.x) <= w / 2 - 10 && abs(rel.y) <= h / 2 - 10 { continue }
            let arrow = edgeArrows[slot]
            slot += 1
            if arrow.key != target.key {
                arrow.key = target.key
                arrow.icon.texture = tex(target.icon)
                arrow.icon.size = CGSize(width: 34, height: 34)
                arrow.icon.color = target.tint
                arrow.icon.colorBlendFactor = target.blend
                arrow.tip.fillColor = target.color
            }
            let scaleX = abs(rel.x) < 0.001 ? CGFloat.greatestFiniteMagnitude
                : halfW / abs(rel.x)
            let limitY = rel.y >= 0 ? topY : bottomY
            let scaleY = abs(rel.y) < 0.001 ? CGFloat.greatestFiniteMagnitude
                : limitY / abs(rel.y)
            arrow.node.position = vScale(rel, min(scaleX, scaleY))
            let angle = atan2(rel.y, rel.x)
            arrow.tip.zRotation = angle
            arrow.tip.position = CGPoint(x: cos(angle) * 31, y: sin(angle) * 31)
            arrow.node.setScale(1.0 + CGFloat(sin(elapsed * 4.0 + Double(slot))) * 0.06)
            arrow.node.isHidden = false
        }
        while slot < edgeArrows.count {
            edgeArrows[slot].node.isHidden = true
            edgeArrows[slot].key = ""
            slot += 1
        }
    }

    func layoutHUD() {
        let w = size.width
        let h = size.height
        let top = h / 2 - max(safeTop, 14)
        let bottom = -h / 2 + max(safeBottom, 14)

        xpBarWidth = max(40, w - 24)
        setBar(xpBack, xpFill, x: -xpBarWidth / 2, y: top - 6, width: xpBarWidth)

        // Fila superior sin solapes ni en el iPhone estrecho: vida a la
        // izquierda, reloj en su cartel al centro, pausa a la derecha.
        // "10:00" en Press Start son 5 em: el ancho de la vida lo respeta.
        hpBarWidth = min(126, w * 0.32)
        let hpX = -w / 2 + 15
        setBar(hpBack, hpFill, x: hpX, y: top - 34, width: hpBarWidth)
        place(hpLabel, at: CGPoint(x: hpX + hpBarWidth / 2, y: top - 34))
        // Nivel centrado bajo la barra de vida (antes pegado a la izquierda).
        layout52Fit(levelLabel, maxWidth: hpBarWidth)
        place(levelLabel, at: CGPoint(x: hpX + hpBarWidth / 2, y: top - 60))

        timerLabel.fontSize = resolvedFontSize(w < 360 ? 26 : 30, font: Fonts.heavy)
        timerPill.position = CGPoint(x: 0, y: top - 35)
        place(timerLabel, at: CGPoint(x: 0, y: top - 35))

        pauseButton.position = CGPoint(x: w / 2 - 34, y: top - 35)
        // Icono + número como un solo bloque centrado en su zona.
        layout52Fit(killsLabel, maxWidth: 72)
        let killsGroupW = 30 + 6 + killsLabel.frame.width
        let killsCenterX = w / 2 - 15 - killsGroupW / 2
        killsIcon.position = CGPoint(x: killsCenterX - killsGroupW / 2 + 15,
                                     y: top - 74)
        place(killsLabel, at: CGPoint(
            x: killsCenterX - killsGroupW / 2 + 36 + killsLabel.frame.width / 2,
            y: top - 74))

        bossBarWidth = max(40, w - 56)
        layout52Fit(bossNameLabel, maxWidth: bossBarWidth)
        // Sin botón de dash la barra baja: libre de los iconos de armas
        // (bottom+24, techo ~+39) y sin comerse media pantalla de pelea.
        bossBarNode.position = CGPoint(x: 0, y: bottom + 92)
        setBar(bossBack, bossFill, x: -bossBarWidth / 2, y: 0, width: bossBarWidth)
        place(bossNameLabel, at: CGPoint(x: 0, y: 24))

        weaponIconsNode.position = CGPoint(x: -w / 2 + 16, y: bottom + 24)
        bannerLabel.fontSize = resolvedFontSize(w < 360 ? 27 : 34, font: Fonts.heavy)
        place(bannerLabel, at: CGPoint(x: 0, y: h * 0.20))
        place(bannerSubLabel, at: CGPoint(x: 0, y: h * 0.20 - 38))
        buffsNode.position = CGPoint(x: -w / 2 + 16, y: top - 96)
        ambientOverlay.size = CGSize(width: w + 60, height: h + 60)
    }

    /// Asigna texto solo si cambió: cada cambio de SKLabelNode re-renderiza
    /// su textura, y esto corría 5 etiquetas x 60 fps (Alpha 2.2).
    func setText(_ label: SKLabelNode, _ text: String) {
        if label.text != text { label.text = text }
    }

    func refreshHUD() {
        fillBar(hpFill, width: hpBarWidth, fraction: hp / maxHP)
        hpFill.color = (hp / maxHP < 0.30) ? Palette.red : Palette.green
        // Enteros cacheados: ni interpolar 3 strings por frame para nada.
        let shownHP = max(0, Int(ceil(hp)))
        if shownHP != lastHUDHP || Int(maxHP) != lastHUDMaxHP {
            lastHUDHP = shownHP
            lastHUDMaxHP = Int(maxHP)
            hpLabel.text = "\(shownHP) / \(lastHUDMaxHP)"
        }
        fillBar(xpFill, width: xpBarWidth,
                fraction: xpNeeded > 0 ? Double(xp) / Double(xpNeeded) : 0)
        if level != lastHUDLevel {
            lastHUDLevel = level
            levelLabel.text = "Nv \(level)"
        }
        if Int(elapsed) != lastTimerSecond {
            lastTimerSecond = Int(elapsed)
            setText(timerLabel, formatTime(elapsed))
            a51RefreshNextMilestone()
        }
        timerLabel.fontColor = bossSpawned ? Palette.red
            : (elapsed > Balance.runSeconds - 90 ? Palette.gold
               : (isBloodRun ? Palette.lantern : Palette.cream))
        if kills != lastHUDKills {
            lastHUDKills = kills
            killsLabel.text = "\(kills)"
            layoutHUD()   // recentra icono+número como bloque
        }

        // Una sola barra de jefe (abajo, sobre los slots, lejos del safe
        // area): El Chef manda; si no está, el mini-jefe en pie con su nombre.
        if let chef = boss, !chef.dead {
            bossBarNode.isHidden = false
            setText(bossNameLabel, "EL CHEF")
            bossNameLabel.fontColor = Palette.red
            bossFill.color = Palette.red
            fillBar(bossFill, width: bossBarWidth, fraction: chef.hp / chef.maxHP)
        } else if let mini = activeMiniBoss, !mini.dead, let kind = mini.miniBoss {
            bossBarNode.isHidden = false
            setText(bossNameLabel, kind.name)
            bossNameLabel.fontColor = Palette.gold
            bossFill.color = Palette.gold
            fillBar(bossFill, width: bossBarWidth, fraction: mini.hp / mini.maxHP)
        } else {
            bossBarNode.isHidden = true
        }
        updateEdgeArrows()
    }

    /// Slots visibles Alpha 3, abajo a la izquierda: Balance.maxWeapons
    /// aros dorados + Balance.maxPassives aros cian, los vacíos apagados.
    /// Se lee de un vistazo qué llevas, a qué nivel y cuánto hueco queda,
    /// sin tapar la acción (una fila de ~30 pt pegada al safe area).
    func refreshWeaponIcons() {
        weaponIconsNode.removeAllChildren()
        let ownedWeapons = WeaponID.allCases.filter { weaponLevel($0) > 0 }
        let ownedPassives = PassiveID.allCases.filter { passiveLevel($0) > 0 }
        var x: CGFloat = 15
        for slot in 0..<Balance.maxWeapons {
            let id = slot < ownedWeapons.count ? ownedWeapons[slot] : nil
            addSlotIcon(at: x, radius: 15,
                        stroke: id.map { a4Evolved.contains($0) } == true
                            ? Palette.gold : Palette.goldDark,
                        icon: id.map { weaponIcon($0) },
                        level: id.map { weaponLevel($0) } ?? 0,
                        badgeColor: Palette.gold,
                        evolved: id.map { a4Evolved.contains($0) } ?? false,
                        ready: id.map { sys51EvoReady($0) } ?? false)
            x += 32
        }
        x += 8   // aire entre armas y pasivas
        for slot in 0..<Balance.maxPassives {
            let id = slot < ownedPassives.count ? ownedPassives[slot] : nil
            addSlotIcon(at: x, radius: 13, stroke: Palette.xpCyan,
                        icon: id.map { passiveIcon($0) },
                        level: id.map { passiveLevel($0) } ?? 0,
                        badgeColor: Palette.xpCyan)
            x += 27
        }
    }

    func addSlotIcon(at x: CGFloat, radius: CGFloat, stroke: SKColor,
                             icon: String?, level: Int, badgeColor: SKColor,
                             evolved: Bool = false, ready: Bool = false) {
        let ring = SKShapeNode(circleOfRadius: radius)
        ring.fillColor = SKColor(red: 0.05, green: 0.06, blue: 0.12,
                                 alpha: icon == nil ? 0.38 : 0.75)
        ring.strokeColor = stroke
        ring.lineWidth = 1.5
        ring.alpha = icon == nil ? 0.45 : 1.0   // hueco libre: se ve, no grita
        ring.position = CGPoint(x: x, y: 0)
        weaponIconsNode.addChild(ring)
        guard let icon = icon, level > 0 else { return }
        let sprite = makeSprite(icon, size: radius * 1.55)
        sprite.position = CGPoint(x: x, y: 1)
        sprite.zPosition = 1
        weaponIconsNode.addChild(sprite)
        let badge = SKShapeNode(circleOfRadius: 8.5)
        badge.fillColor = SKColor(red: 0.04, green: 0.06, blue: 0.08, alpha: 0.95)
        badge.strokeColor = stroke
        badge.lineWidth = 1.2
        badge.position = CGPoint(x: x + radius - 3, y: -radius + 3)
        badge.zPosition = 2
        weaponIconsNode.addChild(badge)
        let lv = makeLabel("\(level)", size: 12, color: badgeColor, font: Fonts.bold)
        place(lv, at: badge.position)
        lv.zPosition = 3
        weaponIconsNode.addChild(lv)
        if evolved || ready {
            // ★ evolucionada / ¡lista para evolucionar! en el HUD.
            let star = makeLabel("★", size: 15,
                                 color: evolved ? Palette.gold : Palette.green)
            place(star, at: CGPoint(x: x + radius - 2, y: radius + 2))
            star.zPosition = 3
            weaponIconsNode.addChild(star)
        }
    }

    func showBanner(_ text: String, sub: String = "", color: SKColor = Palette.gold) {
        bannerLabel.removeAllActions()
        bannerSubLabel.removeAllActions()
        bannerLabel.text = text
        if Fonts.isPixel && text.count > 4 {
            let base = resolvedFontSize(size.width < 360 ? 27 : 34, font: Fonts.heavy)
            bannerLabel.fontSize = min(base, (size.width - 20) / CGFloat(text.count))
        }
        place(bannerLabel, at: CGPoint(x: 0, y: size.height * 0.20))
        place(bannerSubLabel, at: CGPoint(x: 0, y: size.height * 0.20 - 38))
        bannerLabel.fontColor = color
        bannerSubLabel.text = sub
        layout52Fit(bannerSubLabel, maxWidth: size.width - 36)
        place(bannerSubLabel, at: CGPoint(x: 0, y: size.height * 0.20 - 38))
        bannerLabel.alpha = 1
        bannerSubLabel.alpha = 1
        bannerLabel.setScale(1.35)
        let pop = SKAction.scale(to: 1.0, duration: 0.22)
        pop.timingMode = .easeOut
        bannerLabel.run(SKAction.sequence([
            pop,
            SKAction.wait(forDuration: 1.5),
            SKAction.fadeOut(withDuration: 0.4)
        ]))
        bannerSubLabel.run(SKAction.sequence([
            SKAction.wait(forDuration: 1.72),
            SKAction.fadeOut(withDuration: 0.4)
        ]))
    }

    // MARK: Pantallas

    func clearOverlay() {
        overlayNode.removeAllChildren()
        buttons.removeAll()
    }

    func dimScreen(alpha: CGFloat = 0.72) {
        let dim = SKSpriteNode(color: SKColor(red: 0.02, green: 0.03, blue: 0.08, alpha: alpha),
                               size: CGSize(width: size.width + 40, height: size.height + 40))
        dim.zPosition = -1
        overlayNode.addChild(dim)
    }

    /// Splash de estudio: arte + VANKONIG STUDIOS con fade/escala y cacareo.
    /// ~1,6 s o un toque, lo que llegue antes.
    func showSplash() {
        state = .splash
        splashFinished = false
        worldNode.isPaused = true
        hudNode.isHidden = true
        clearOverlay()
        overlayNode.removeAllActions()
        let w = size.width
        let h = size.height

        let back = SKSpriteNode(color: SKColor(red: 0.02, green: 0.05, blue: 0.07, alpha: 1.0),
                                size: CGSize(width: w + 40, height: h + 40))
        back.zPosition = -3
        overlayNode.addChild(back)

        let artTexture = UIImage(named: "splash") != nil ? tex("splash") : tex("splash_art")
        let art = SKSpriteNode(texture: artTexture)
        let tw = artTexture.size().width
        let th = artTexture.size().height
        if tw > 1 && th > 1 {
            let scale = min(w / tw, h / th)
            art.size = CGSize(width: tw * scale, height: th * scale)
        } else {
            art.size = size
        }
        art.zPosition = -2
        art.alpha = 0
        overlayNode.addChild(art)
        art.run(SKAction.fadeAlpha(to: 0.92, duration: 0.45))

        // El rótulo manda: en el arte (780×1647) la placa de madera ocupa
        // x 5,8–94,2 % e y 69,2–87,1 % desde arriba. Todo el texto se
        // ancla a ESA placa ya escalada —no a la altura de pantalla—, así
        // queda contenido igual con Dynamic Island (franjas arriba/abajo)
        // que en SE (franjas laterales). Antes VANKONIG caía en el
        // centro de la placa y STUDIOS/regla/presenta se salían por abajo.
        let signCenterY = art.size.height * (0.5 - (0.692 + 0.871) / 2)
        let signHeight = art.size.height * (0.871 - 0.692)
        let signInnerWidth = art.size.width * 0.76
        // Unidad de diseño: 1 = placa de 166 pt (iPhone con isla). En SE
        // la placa mide ~119 pt y todo encoge en proporción, sin tocar
        // los bordes ni los tornillos laterales.
        let u = min(1.05, max(0.72, signHeight / 166))

        let group = SKNode()
        group.position = CGPoint(x: 0, y: signCenterY)
        group.zPosition = 2
        group.alpha = 0
        group.setScale(0.94)   // crece desde el centro de la placa
        overlayNode.addChild(group)

        // Sombra cálida desplazada: legible sobre la madera sin halo duro.
        func splashLabel(_ text: String, size: CGFloat, color: SKColor,
                         font: String = Fonts.heavy, y: CGFloat) {
            let shadow = makeLabel(text, size: size * u, color: SKColor(red: 0.16, green: 0.07, blue: 0.02, alpha: 0.85), font: font, maxWidth: signInnerWidth)
            shadow.zPosition = -1
            place(shadow, at: CGPoint(x: 0, y: (y - 2.2) * u))
            group.addChild(shadow)
            let label = makeLabel(text, size: size * u, color: color, font: font, maxWidth: signInnerWidth)
            place(label, at: CGPoint(x: 0, y: y * u))
            group.addChild(label)
        }

        // Pila óptica centrada en la placa: tinta de +48u a −47u sobre una
        // semialtura de ~83u → ~35u de aire arriba y abajo, sin tocar borde.
        splashLabel("VANKONIG", size: 46, color: Palette.cream, y: 34)
        splashLabel("S T U D I O S", size: 24, color: Palette.gold, y: 2)

        // Regla dorada en dos tramos con rombo central, dentro de la placa.
        let ruleWidth = min(210 * u, signInnerWidth * 0.62)
        for side in [-1.0, 1.0] {
            let rule = SKSpriteNode(color: Palette.goldDark,
                                    size: CGSize(width: max(24, ruleWidth / 2 - 9 * u), height: max(1.5, 2.4 * u)))
            rule.position = CGPoint(x: CGFloat(side) * (ruleWidth / 4 + 4.5 * u), y: -20 * u)
            group.addChild(rule)
        }
        let diamond = SKShapeNode(rectOf: CGSize(width: 7 * u, height: 7 * u))
        diamond.fillColor = Palette.gold
        diamond.strokeColor = .clear
        diamond.zRotation = .pi / 4
        diamond.position = CGPoint(x: 0, y: -20 * u)
        group.addChild(diamond)

        splashLabel("presenta", size: 17,
                    color: SKColor(red: 1.00, green: 0.93, blue: 0.78, alpha: 0.95),
                    font: Fonts.demi, y: -40)

        let appear = SKAction.group([
            SKAction.fadeIn(withDuration: 0.4),
            SKAction.scale(to: 1.0, duration: 0.55)
        ])
        appear.timingMode = .easeOut
        group.run(appear)
        sound.play("gallo", minInterval: 0)

        overlayNode.run(SKAction.sequence([
            SKAction.wait(forDuration: 1.6),
            SKAction.run { [weak self] in self?.finishSplash() }
        ]))
    }

    func finishSplash() {
        if splashFinished || state != .splash { return }
        splashFinished = true
        overlayNode.removeAllActions()
        showMenu()
    }

    func showMenu() {
        a5ShowMainMenu()
        return
        state = .menu
        showingHowTo = false
        worldNode.isPaused = true
        hudNode.isHidden = true
        ambientOverlay.color = SKColor.clear
        endJoystick()
        clearOverlay()
        let w = size.width
        let h = size.height
        let blood = selectedMode == .bloodMoon

        // Portada 3.1 a pantalla completa (aspect-fill centrado con el
        // tamaño real: en modernos se pierde ~1,3 % por lado y en SE un
        // 7,9 % arriba/abajo; desplazarla arregla un extremo y rompe el
        // otro, ver tools/intro-alpha31.md). En Luna el arte entero se
        // tiñe: sabes en qué modo estás antes de leer un solo botón.
        let introTexture = tex("intro")
        let intro = SKSpriteNode(texture: introTexture)
        let tw = introTexture.size().width
        let th = introTexture.size().height
        if tw > 1 && th > 1 {
            let scale = max(w / tw, h / th)
            intro.size = CGSize(width: tw * scale, height: th * scale)
        } else {
            intro.size = size
        }
        intro.zPosition = -2
        if blood {
            intro.color = Palette.blood
            intro.colorBlendFactor = 0.42
        }
        overlayNode.addChild(intro)

        // SIN velos de borde duro (los de Alpha 3 cortaban la luna por
        // arriba y al pollo por las patas): dos degradados suaves que
        // mueren antes de la zona del héroe (22-68 % del arte, intocable)
        // y solo aprietan el contraste donde ya hay cielo y suelo oscuros.
        let veilColor = blood
            ? SKColor(red: 0.16, green: 0.02, blue: 0.03, alpha: 1.0)
            : SKColor(red: 0.02, green: 0.06, blue: 0.08, alpha: 1.0)
        let topVeil = fxSprite(gradientTexture(darkAtTop: true),
                               width: w + 40, height: h * 0.22,
                               color: veilColor, alpha: 0.42)
        topVeil.position = CGPoint(x: 0, y: h / 2 - h * 0.11)
        topVeil.zPosition = -1
        overlayNode.addChild(topVeil)
        let bottomVeil = fxSprite(gradientTexture(darkAtTop: false),
                                  width: w + 40, height: h * 0.32,
                                  color: veilColor, alpha: 0.52)
        bottomVeil.position = CGPoint(x: 0, y: -h / 2 + h * 0.16)
        bottomVeil.zPosition = -1
        overlayNode.addChild(bottomVeil)

        // Vida sutil y barata: 8 luciérnagas por los bordes (nunca sobre
        // el pollo), sprites suaves con SKAction. Cero coste por frame.
        for i in 0..<8 {
            let side: CGFloat = i % 2 == 0 ? -1 : 1
            let fly = fxSprite(softDiscTexture(), width: 11, height: 11,
                               color: blood ? Palette.red
                                   : SKColor(red: 1.0, green: 0.85, blue: 0.45, alpha: 1.0),
                               alpha: 0.75)
            fly.blendMode = .add
            fly.zPosition = 0
            fly.position = CGPoint(x: side * (w / 2 - 26 - CGFloat(i % 4) * 17),
                                   y: h * 0.26 - CGFloat(i / 2) * h * 0.17)
            overlayNode.addChild(fly)
            let drift = SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: side * -14, y: 18, duration: 2.2 + Double(i) * 0.3),
                    SKAction.fadeAlpha(to: 0.15, duration: 2.2 + Double(i) * 0.3)
                ]),
                SKAction.group([
                    SKAction.moveBy(x: side * 14, y: -18, duration: 2.2 + Double(i) * 0.3),
                    SKAction.fadeAlpha(to: 0.8, duration: 2.2 + Double(i) * 0.3)
                ])
            ])
            drift.timingMode = .easeInEaseOut
            fly.run(SKAction.repeatForever(drift))
        }

        let titleY = h / 2 - max(safeTop, 20) - 62
        let shadow = makeLabel("CLUCK OR DIE", size: 56, color: Palette.darkRed)
        place(shadow, at: CGPoint(x: 3, y: titleY - 4))
        overlayNode.addChild(shadow)
        let title = makeLabel("CLUCK OR DIE", size: 56,
                              color: blood ? Palette.red : Palette.cream)
        place(title, at: CGPoint(x: 0, y: titleY))
        title.zPosition = 1
        overlayNode.addChild(title)

        let subtitle = makeTextBlock(blood
                ? "La luna entera en sangre.\nMás daño, menos cura. Puntos x2,5."
                : "La granja entera se defiende.\nSobrevive la noche. Derrota a El Chef.",
                                     size: 17, color: Palette.lantern, font: Fonts.demi,
                                     maxWidth: w - 44)
        subtitle.position = CGPoint(x: 0, y: titleY - 64)
        subtitle.zPosition = 1
        overlayNode.addChild(subtitle)

        // Bloque inferior anclado al safe area con alturas FIJAS, no
        // fracciones de h (con el selector nuevo, las fracciones se pisaban
        // en el SE). Cuentas: SE 375x667 (safe 0) -> PRESS START al 71 %
        // del alto, récord 77 %, selector 82 %, botones 90 %; moderno
        // 393x852 (safe 34) -> 75 / 80 / 84 / 90 %. En los dos, el pollo y
        // el pajar (25-68 % del arte) quedan libres y el récord ya no vive
        // encima del pajar naranja, que era lo único ilegible.
        let base = -h / 2 + max(safeBottom, 14)

        // PRESS START parpadeante: tocar en cualquier parte empieza, salvo
        // en los botones, que tienen prioridad en handleButtonTap (por eso
        // el selector puede vivir aquí sin empezar la partida al tocarlo).
        let pressY = base + 178
        let pressShadow = makeLabel("PRESS START", size: 34, color: Palette.darkRed)
        place(pressShadow, at: CGPoint(x: 2, y: pressY - 3))
        pressShadow.zPosition = 1
        overlayNode.addChild(pressShadow)
        let press = makeLabel("PRESS START", size: 34,
                              color: blood ? Palette.red : Palette.gold)
        place(press, at: CGPoint(x: 0, y: pressY))
        press.zPosition = 2
        overlayNode.addChild(press)
        let blink = SKAction.sequence([
            SKAction.fadeAlpha(to: 0.12, duration: 0.08),
            SKAction.wait(forDuration: 0.38),
            SKAction.fadeAlpha(to: 1.0, duration: 0.08),
            SKAction.wait(forDuration: 0.62)
        ])
        press.run(SKAction.repeatForever(blink))
        pressShadow.run(SKAction.repeatForever(blink))

        // Récord DEL MODO elegido, en píldora oscura: se lee sobre lo que
        // sea y es la mitad de la gracia del selector.
        let best = loadRecords(selectedMode)
        var recordText: String
        if best.time > 0 {
            recordText = "\(blood ? "Luna" : "Récord"): \(formatTime(best.time))"
                + "  ·  \(best.kills) derrotados"
            if best.victories > 0 {
                recordText += best.victories == 1
                    ? "  ·  1 victoria" : "  ·  \(best.victories) victorias"
            }
        } else {
            recordText = blood ? "Sin récord aún: la luna espera, campeón"
                               : "Toca la pantalla para cacarear"
        }
        let record = makeLabel(recordText, size: 15, color: Palette.cream,
                               font: Fonts.demi)
        let pillWidth = min(max(120, record.frame.width + 34), w - 24)
        if record.frame.width > pillWidth - 20 && record.frame.width > 0 {
            record.fontSize *= (pillWidth - 20) / record.frame.width
        }
        let pill = makePanel(width: pillWidth, height: 30,
                             fill: SKColor(red: 0.03, green: 0.05, blue: 0.08, alpha: 0.78),
                             stroke: blood ? Palette.red : Palette.goldDark,
                             radius: 15, lineWidth: 1.4)
        pill.position = CGPoint(x: 0, y: base + 142)
        pill.zPosition = 1
        overlayNode.addChild(pill)
        place(record, at: pill.position)
        record.zPosition = 2
        overlayNode.addChild(record)

        // Selector de modo: dos botones y el activo encendido. Tocar el ya
        // activo no hace nada raro; tocar el otro repinta el menú entero.
        let modeWidth = min(172, (w - 36) / 2)
        let normal = makeButton(id: "modeNormal", text: "NOCHE",
                                width: modeWidth, height: 44,
                                fill: blood ? Palette.buttonDark : Palette.buttonGreen,
                                fontSize: 16,
                                textColor: blood ? Palette.dimText : Palette.cream)
        normal.position = CGPoint(x: -modeWidth / 2 - 5, y: base + 102)
        normal.zPosition = 3
        overlayNode.addChild(normal)
        let luna = makeButton(id: "modeBlood", text: "LUNA DE SANGRE",
                              width: modeWidth, height: 44,
                              fill: blood ? Palette.blood : Palette.buttonDark,
                              fontSize: 15,
                              textColor: blood ? Palette.cream : Palette.dimText)
        luna.position = CGPoint(x: modeWidth / 2 + 5, y: base + 102)
        luna.zPosition = 3
        overlayNode.addChild(luna)

        let how = makeButton(id: "how", text: "CÓMO JUGAR", width: 168, height: 48,
                             fill: Palette.buttonDark, fontSize: 16)
        how.position = CGPoint(x: -min(92, w * 0.24), y: base + 50)
        how.zPosition = 3
        overlayNode.addChild(how)

        let mute = makeButton(id: "mute", text: sound.muted ? "SONIDO: NO" : "SONIDO: SÍ",
                              width: 168, height: 48, fontSize: 16)
        mute.position = CGPoint(x: min(92, w * 0.24), y: base + 50)
        mute.zPosition = 3
        overlayNode.addChild(mute)

        let version = makeLabel("Alpha 5.2 · 0.5.2 · Vankonig Studios", size: 13,
                                color: Palette.dimText, font: Fonts.demi)
        place(version, at: CGPoint(x: 0, y: base + 12))
        overlayNode.addChild(version)
    }

    func showHowTo() {
        state = .menu
        showingHowTo = true
        worldNode.isPaused = true
        hudNode.isHidden = true
        clearOverlay()
        dimScreen(alpha: 0.88)
        let w = size.width
        let h = size.height

        let title = makeLabel("CÓMO JUGAR", size: 34, color: Palette.gold, maxWidth: w - 36)
        place(title, at: CGPoint(x: 0, y: h / 2 - max(safeTop, 18) - 44))
        title.zPosition = 1
        overlayNode.addChild(title)

        let lines: [(String, String)] = [
            ("chicken1", "Elige defensor: pollo, vaca, caballo\ny una guardiana secreta. Cada uno\ntiene su arma propia."),
            ("cow1", "CO-OP: P1 usa la mitad izquierda y\nP2 la derecha. Arsenal compartido;\nsi uno cae, el otro lo revive."),
            ("fox1", "Solo algunos enemigos llevan arma:\nrombo rojo = tirador. Pausa al disparar\ny recargar: persíguelo y alcánzalo."),
            ("star", "Muévete con el joystick: las armas\ndisparan solas. Arma al máximo +\npasiva correcta = EVOLUCIÓN."),
            ("hay", "Brújula arriba a la derecha: jefes,\ncofres y eventos. Tormenta, fuego,\nluna llena y toros cambian la noche."),
            ("chef1", "30 min: evento cada 5, mini-jefe\n10:00 y 20:00, jefe final 30:00.\nLUNA ROJA: más dura, más monedas.")
        ]
        var y = h / 2 - max(safeTop, 18) - 118
        let step = min(92, (h - 250) / CGFloat(lines.count))
        for line in lines {
            let icon = makeSprite(line.0, size: 48)
            icon.position = CGPoint(x: -w / 2 + 52, y: y)
            icon.zPosition = 1
            overlayNode.addChild(icon)
            let textWidth = w - 92 - 22
            let text = makeTextBlock(line.1, size: 15.5, color: Palette.cream,
                                     font: Fonts.demi,
                                     maxWidth: textWidth, maxHeight: step - 8)
            text.position = CGPoint(x: -w / 2 + 92 + textWidth / 2, y: y)
            text.zPosition = 1
            overlayNode.addChild(text)
            y -= step
        }

        let back = makeButton(id: "back", text: "VOLVER", width: 190, height: 54,
                              fill: Palette.buttonGreen, fontSize: 18)
        back.position = CGPoint(x: 0, y: -h / 2 + max(safeBottom, 16) + 46)
        back.zPosition = 3
        overlayNode.addChild(back)
    }

    func showPause() {
        sound.setMusicDucked(true)
        state = .paused
        worldNode.isPaused = true
        endJoystick()
        clearOverlay()
        dimScreen()
        let w = size.width

        let panel = makePanel(width: min(336, w - 40), height: 428)
        panel.zPosition = 0
        overlayNode.addChild(panel)

        let chicken = makeSprite(a4P1Character.prefix + "1", size: 58)
        chicken.position = CGPoint(x: 0, y: 166)
        chicken.zPosition = 1
        overlayNode.addChild(chicken)

        let title = makeLabel("PAUSA", size: 36, color: Palette.cream)
        place(title, at: CGPoint(x: 0, y: 112))
        title.zPosition = 1
        overlayNode.addChild(title)

        let stats = makeLabel("\(a4Coop ? "CO-OP · " : "")\(a4P1Character.name)\(a4Coop ? " + " + a4P2Character.name : "") · \(isBloodRun ? "Luna" : "Noche")  ·  \(formatTime(elapsed))  ·  Nv \(level)  ·  \(kills) derrotados",
                              size: 14.5, color: Palette.dimText, font: Fonts.demi,
                              maxWidth: min(336, w - 40) - 28)
        place(stats, at: CGPoint(x: 0, y: 80))
        stats.zPosition = 1
        overlayNode.addChild(stats)

        let weaponCount = WeaponID.allCases.filter { weaponLevel($0) > 0 }.count
        let passiveCount = PassiveID.allCases.filter { passiveLevel($0) > 0 }.count
        let slots = makeLabel("Armas \(weaponCount)/\(Balance.maxWeapons)  ·  Pasivas \(passiveCount)/\(Balance.maxPassives)  ·  Otra mano x\(rerollsLeft)",
                              size: 13.5, color: Palette.gold, font: Fonts.demi,
                              maxWidth: min(336, w - 40) - 28)
        place(slots, at: CGPoint(x: 0, y: 58))
        slots.zPosition = 1
        overlayNode.addChild(slots)

        let buttonWidth = min(262, w - 96)
        let resume = makeButton(id: "resume", text: "SEGUIR PELEANDO", width: buttonWidth,
                                height: 60, fill: Palette.buttonGreen, fontSize: 19)
        resume.position = CGPoint(x: 0, y: 14)
        resume.zPosition = 2
        overlayNode.addChild(resume)

        let restart = makeButton(id: "restart", text: "Reiniciar la noche", width: buttonWidth,
                                 height: 52, fontSize: 17)
        restart.position = CGPoint(x: 0, y: -54)
        restart.zPosition = 2
        overlayNode.addChild(restart)

        let mute = makeButton(id: "mute", text: sound.muted ? "Sonido: NO" : "Sonido: SÍ",
                              width: buttonWidth, height: 52, fontSize: 17)
        mute.position = CGPoint(x: 0, y: -118)
        mute.zPosition = 2
        overlayNode.addChild(mute)

        let menu = makeButton(id: "menu", text: "Salir al menú", width: buttonWidth,
                              height: 52, fontSize: 17)
        menu.position = CGPoint(x: 0, y: -182)
        menu.zPosition = 2
        overlayNode.addChild(menu)
        sys51PauseHook()   // 📖 RECETAS · ARMAS bajo el panel
    }

    func showLevelUpOverlay() {
        clearOverlay()
        dimScreen(alpha: 0.66)
        let w = size.width
        let h = size.height

        // Geometría 3.1 con la franja de OTRA MANO reservada ABAJO y las
        // cartas centradas en lo que queda. SE 667: cabecera 243, cartas
        // de 123 pt, botón sin tocar la tercera carta. Moderno 852 (safe
        // 59/34): cartas de 140 con aire repartido. Antes la fórmula
        // dejaba 19 pt libres en el SE y el botón no cabía ni de broma.
        let headerY = min(h * 0.365, h / 2 - max(safeTop, 14) - 36)
        let bottom = -h / 2 + max(safeBottom, 14)
        let corn = makeSprite(chestChoiceActive ? "chest" : "corn", size: 52)
        corn.position = CGPoint(x: 0, y: headerY)
        corn.zPosition = 1
        overlayNode.addChild(corn)

        let title = makeLabel(chestChoiceActive ? "¡COFRE!" : "¡NIVEL \(choiceLevelShown)!", size: 38, color: Palette.gold, maxWidth: w - 120)
        place(title, at: CGPoint(x: 0, y: headerY - 48))
        title.zPosition = 1
        overlayNode.addChild(title)

        let sub = makeLabel(chestChoiceActive
                                ? "Botín del mini-jefe: una mejora gratis, campeón."
                                : (pendingLevels > 0
                                    ? "Elige una mejora (quedan \(pendingLevels + 1))"
                                    : "Elige una mejora, campeón"),
                            size: 16, color: Palette.cream, font: Fonts.demi,
                            maxWidth: w - 36)
        place(sub, at: CGPoint(x: 0, y: headerY - 80))
        sub.zPosition = 1
        overlayNode.addChild(sub)

        let cardWidth = min(356, w - 32)
        let gap: CGFloat = 10
        let cardsTop = headerY - 100
        let cardsBottom = bottom + 76        // hint + OTRA MANO + aire
        let available = max(240, cardsTop - cardsBottom)
        let cardHeight = clampF((available - gap * 2) / 3, 92, 140)
        let used = cardHeight * 3 + gap * 2
        var y = cardsTop - max(0, (available - used) / 2) - cardHeight / 2

        for (index, choice) in choices.enumerated() {
            let card = SKNode()
            card.name = "layout52-card\(index)"
            card.position = CGPoint(x: 0, y: y)
            card.zPosition = 2

            let body = makePanel(width: cardWidth, height: cardHeight,
                                 fill: Palette.panelSoft, stroke: Palette.gold,
                                 radius: 20, lineWidth: 2.5)
            card.addChild(body)

            // Alpha 5.2: columna de icono a la izquierda y TODO el texto
            // centrado ópticamente en la columna restante. La banda
            // inferior (receta + Ver receta) se reserva antes de maquetar
            // la descripción: nunca la tapa ni se sale de la carta.
            let recipeButtonW: CGFloat = 104
            let recipeW = min(218, cardWidth - 24 - recipeButtonW - 8)
            let hint = sys51CardHintNode(for: choice, maxWidth: recipeW)
            let hasRecipe = hint != nil
            let bandH: CGFloat = hasRecipe ? 36 : 0
            let bandCenterY = -cardHeight / 2 + 8 + bandH / 2
            let contentBottom = hasRecipe ? bandCenterY + bandH / 2 + 4
                                          : -cardHeight / 2 + 10
            let iconCenterY: CGFloat = hasRecipe ? 18 : 0
            let ring = SKShapeNode(circleOfRadius: 30)
            ring.fillColor = SKColor(red: 0.05, green: 0.07, blue: 0.14, alpha: 0.9)
            ring.strokeColor = Palette.goldDark
            ring.lineWidth = 2
            ring.position = CGPoint(x: -cardWidth / 2 + 44, y: iconCenterY)
            ring.zPosition = 1
            card.addChild(ring)
            let icon = makeSprite(choice.icon, size: 48)
            icon.position = ring.position
            icon.zPosition = 2
            card.addChild(icon)

            let textLeft = -cardWidth / 2 + 86
            let textRight = cardWidth / 2 - 14
            let textWidth = textRight - textLeft
            let textCenterX = (textLeft + textRight) / 2
            let tagY = cardHeight / 2 - 13
            let nameY = tagY - 19
            let tag = layout52CenteredLabel(
                choice.tag, size: 12.5, color: Palette.xpCyan,
                font: Fonts.bold, maxWidth: textWidth,
                at: CGPoint(x: textCenterX, y: tagY),
                name: "layout52-cardTag\(index)")
            tag.zPosition = 2
            card.addChild(tag)
            let name = layout52CenteredLabel(
                choice.title, size: 18, color: Palette.cream,
                maxWidth: textWidth,
                at: CGPoint(x: textCenterX, y: nameY),
                name: "layout52-cardName\(index)")
            name.zPosition = 2
            card.addChild(name)
            // Descripción corta (5.2), centrada en el hueco real entre el
            // nombre y la banda reservada, con wrap/shrink.
            let detailTop = nameY - 13
            let detailHeight = max(18, detailTop - contentBottom)
            let detail = makeTextBlock(choice.detail, size: 14,
                                       color: Palette.dimText,
                                       font: Fonts.medium,
                                       maxWidth: textWidth,
                                       maxHeight: detailHeight)
            detail.name = "layout52-cardDetail\(index)"
            detail.position = CGPoint(
                x: textCenterX, y: (detailTop + contentBottom) / 2)
            detail.zPosition = 2
            card.addChild(detail)

            overlayNode.addChild(card)
            buttons.append((id: "card\(index)", node: card))

            if let hint {
                // Receta + botón como un grupo centrado en la carta.
                let groupW = recipeW + 8 + recipeButtonW
                hint.name = "layout52-cardRecipe\(index)"
                hint.position = CGPoint(x: -groupW / 2 + recipeW / 2,
                                        y: bandCenterY)
                hint.zPosition = 3
                card.addChild(hint)
                let recipeButton = makeButton(
                    id: "sys51CardRecipe\(index)", text: "📖 Ver receta",
                    width: recipeButtonW, height: bandH,
                    fill: Palette.wood, fontSize: 13.5,
                    textColor: Palette.gold)
                recipeButton.name = "layout52-cardRecipeButton\(index)"
                recipeButton.position = CGPoint(
                    x: groupW / 2 - recipeButtonW / 2, y: bandCenterY)
                recipeButton.zPosition = 4
                card.addChild(recipeButton)
                // makeButton ya lo registró DESPUÉS de la carta: en
                // handleButtonTap (orden inverso) el botón manda sobre
                // la selección de la carta.
            }

            // Entrada con un saltito, escalonada.
            card.setScale(0.92)
            card.alpha = 0
            let appear = SKAction.group([
                SKAction.fadeIn(withDuration: 0.16),
                SKAction.scale(to: 1.0, duration: 0.20)
            ])
            card.run(SKAction.sequence([
                SKAction.wait(forDuration: Double(index) * 0.07),
                appear
            ]))

            y -= cardHeight + gap
        }

        // OTRA MANO: 2 por corrida, compartidos entre niveles y cofres.
        // Visible siempre (así se aprende que existe), apagado a cero o
        // cuando la mano ya es solo premios (ahí rerollear no cambia nada
        // y cobrarlo sería una trampa). Se añade DESPUÉS de las cartas
        // pero en su franja reservada: no se solapa con la tercera.
        let canReroll = rerollsLeft > 0 && !choicesAreAllExtras
        let reroll = makeButton(id: "reroll",
                                text: "OTRA MANO  x\(rerollsLeft)",
                                width: min(252, w - 64), height: 44,
                                fill: canReroll ? Palette.buttonGreen : Palette.buttonDark,
                                fontSize: 17,
                                textColor: canReroll ? Palette.cream : Palette.dimText)
        reroll.position = CGPoint(x: 0, y: bottom + 46)
        reroll.zPosition = 3
        reroll.alpha = canReroll ? 1.0 : 0.55
        overlayNode.addChild(reroll)

        let hint = makeLabel("Tiempo \(formatTime(elapsed))  ·  Vida \(max(0, Int(ceil(hp))))/\(Int(maxHP))  ·  \(kills) derrotados",
                             size: 13.5, color: Palette.dimText, font: Fonts.demi,
                             maxWidth: w - 28)
        place(hint, at: CGPoint(x: 0, y: bottom + 13))
        overlayNode.addChild(hint)
        sys51CardsHook()   // 📖 recetario sin salir de las cartas
    }

    func showEndOverlay() {
        clearOverlay()
        dimScreen(alpha: endedInVictory ? 0.58 : 0.76)
        if isBloodRun {
            // Velo rojo encima del dim: la Luna se reconoce de un vistazo.
            let bloodDim = SKSpriteNode(
                color: SKColor(red: 0.38, green: 0.04, blue: 0.04, alpha: 0.30),
                size: CGSize(width: size.width + 40, height: size.height + 40))
            bloodDim.zPosition = 0
            overlayNode.addChild(bloodDim)
        }
        let w = size.width
        let h = size.height
        // Alpha 5.2: pila centrada anclada al safe area. En SE todo se
        // compacta; antes panel/botones/historial se pisaban abajo.
        let safeTopY = h / 2 - max(safeTop, 12)
        let safeBottomY = -h / 2 + max(safeBottom, 12)
        let compact = (safeTopY - safeBottomY) < 700
        let heroSize: CGFloat = compact ? 72 : 118
        let heroY = safeTopY - heroSize / 2 - 6
        let hero = makeSprite(endedInVictory ? a4P1Character.prefix + "1" : "chef1",
                              size: heroSize)
        hero.position = CGPoint(x: 0, y: heroY)
        hero.zPosition = 1
        overlayNode.addChild(hero)
        if endedInVictory {
            let hop = SKAction.sequence([
                SKAction.moveBy(x: 0, y: 16, duration: 0.24),
                SKAction.moveBy(x: 0, y: -16, duration: 0.24)
            ])
            hero.run(SKAction.repeatForever(hop))
        }

        let title = makeLabel(endedInVictory
                                  ? (isBloodRun ? "¡LA LUNA CAYÓ!" : "¡AMANECIÓ!")
                                  : "TE HICIERON SOPA",
                              size: min(40, w * 0.105),
                              color: endedInVictory && !isBloodRun ? Palette.gold : Palette.red,
                              maxWidth: w - 36)
        let titleY = heroY - heroSize / 2 - 24
        place(title, at: CGPoint(x: 0, y: titleY))
        title.zPosition = 1
        overlayNode.addChild(title)

        let sub = makeTextBlock(endedInVictory
                                    ? (isBloodRun
                                        ? "★ LUNA DE SANGRE ★  El Chef salió corriendo igual. Leyenda."
                                        : "El Chef salió corriendo. La granja es tuya, campeón.")
                                    : (isBloodRun
                                        ? "★ LUNA DE SANGRE ★  La luna ganó esta vez... casi nadie la pasa."
                                        : "La noche ganó esta vez... pero el corral no se rinde."),
                                size: 15, color: Palette.cream, font: Fonts.demi,
                                maxWidth: w - 60, maxHeight: 42)
        let subY = titleY - 34
        sub.position = CGPoint(x: 0, y: subY)
        sub.zPosition = 1
        overlayNode.addChild(sub)

        if !a4UnlockNotice.isEmpty {
            let badge = makeLabel("★ \(a4UnlockNotice) ★", size: 16, color: Palette.gold, maxWidth: w - 36)
            place(badge, at: CGPoint(x: 0, y: subY - 30))
            badge.zPosition = 1
            overlayNode.addChild(badge)
        } else if newRecord {
            let badge = makeLabel(isBloodRun ? "★ ¡RÉCORD DE LUNA! ★" : "★ ¡NUEVO RÉCORD! ★",
                                  size: 17, color: Palette.gold, maxWidth: w - 36)
            place(badge, at: CGPoint(x: 0, y: subY - 30))
            badge.zPosition = 1
            overlayNode.addChild(badge)
        }

        let panelWidth = min(320, w - 52)
        let panelHeight: CGFloat = compact ? 176 : 216
        let panelY = subY - 30 - 18 - panelHeight / 2
        let panel = makePanel(width: panelWidth, height: panelHeight)
        panel.position = CGPoint(x: 0, y: panelY)
        overlayNode.addChild(panel)

        let records = loadRecords(runMode)
        // Nivel, kills, mini-jefes y cuándo cayó El Chef: con dos partidas
        // de estos números se recalibra el balance de verdad (informe A3).
        let chefRow = endedInVictory ? "Cayó · \(formatTime(chefFellAt))"
            : (bossSpawned ? "En pie" : "No llegó")
        let rows: [(String, String)] = [
            ("Tiempo sobrevivido", formatTime(elapsed)),
            ("Nivel alcanzado", "\(level)"),
            ("Enemigos derrotados", "\(kills)"),
            ("Mini-jefes", "\(miniBossesDefeated)/\(Balance.miniBosses.count)"),
            ("El Chef", chefRow),
            (isBloodRun ? "Puntos (x2,5)" : "Puntos", "\(score)"),
            (isBloodRun ? "Récord de Luna" : "Récord",
             "\(formatTime(records.time)) · \(records.kills)")
        ]
        for (index, row) in rows.enumerated() {
            let rowStep = (panelHeight - 28) / 7
            let y = panelY + panelHeight / 2 - 24 - CGFloat(index) * rowStep
            let name = makeLabel(row.0, size: 15, color: Palette.dimText,
                                 font: Fonts.demi, align: .left,
                                 maxWidth: panelWidth / 2 - 28)
            place(name, at: CGPoint(x: -panelWidth / 2 + 22, y: y))
            name.zPosition = 1
            overlayNode.addChild(name)
            let value = makeLabel(row.1, size: 17, color: Palette.cream,
                                  font: Fonts.bold, align: .right,
                                  maxWidth: panelWidth / 2 - 28)
            place(value, at: CGPoint(x: panelWidth / 2 - 22, y: y))
            value.zPosition = 1
            overlayNode.addChild(value)
        }

        let again = makeButton(id: "play", text: "JUGAR OTRA VEZ",
                               width: min(272, w - 80), height: compact ? 48 : 60,
                               fill: Palette.buttonGreen, fontSize: 21)
        again.position = CGPoint(x: 0, y: panelY - panelHeight / 2 - (compact ? 30 : 36))
        again.zPosition = 2
        overlayNode.addChild(again)

        let menu = makeButton(id: "menu", text: "Menú principal",
                              width: min(272, w - 80), height: 48, fontSize: 17)
        menu.position = CGPoint(x: 0, y: again.position.y - (compact ? 50 : 56))
        menu.zPosition = 2
        overlayNode.addChild(menu)
        a5EndOverlayHook(belowY: menu.position.y - 24)
    }

    // MARK: Récords

    /// Normal = las claves de siempre, intactas (el récord de William no
    /// se mueve ni se pierde). Luna = cluck.blood.* Sin valor por defecto
    /// en el parámetro a propósito: un llamante olvidado no compila.
    func loadRecords(_ mode: RunMode) -> (time: Double, kills: Int, victories: Int, score: Int) {
        let defaults = UserDefaults.standard
        let prefix = mode == .bloodMoon ? "cluck.blood." : "cluck."
        return (defaults.double(forKey: prefix + "bestTime"),
                defaults.integer(forKey: prefix + "bestKills"),
                defaults.integer(forKey: prefix + "victories"),
                defaults.integer(forKey: prefix + "bestScore"))
    }

    func saveRecords() {
        let defaults = UserDefaults.standard
        let prefix = runMode == .bloodMoon ? "cluck.blood." : "cluck."
        let old = loadRecords(runMode)
        newRecord = elapsed > old.time || score > old.score
        if elapsed > old.time { defaults.set(elapsed, forKey: prefix + "bestTime") }
        if kills > old.kills { defaults.set(kills, forKey: prefix + "bestKills") }
        if score > old.score { defaults.set(score, forKey: prefix + "bestScore") }
        if endedInVictory {
            defaults.set(old.victories + 1, forKey: prefix + "victories")
        }
    }

    // MARK: Mundo y comienzo de partida

    func prepareWorld() {
        worldNode.removeAllChildren()
        groundTiles.removeAll()
        props.removeAll()
        enemies.removeAll()
        projectiles.removeAll()
        drops.removeAll()
        chicks.removeAll()
        tornados.removeAll()
        boss = nil
        activeMiniBoss = nil
        worldNode.position = CGPoint.zero
        worldNode.isPaused = false

        loadedChunks.removeAll()
        desiredChunks.removeAll()
        pendingChunks.removeAll()
        propsByChunk.removeAll()
        enemyGrid.removeAll()
        fxAlive = 0
        ringsAlive = 0
        cornCount = 0
        cornMother = nil
        spawnQueue.removeAll()
        lastGroundBase = CGPoint(x: 1e9, y: 1e9)
        fogNodes.removeAll()
        fireflies.removeAll()
        gunSprite = nil
        gunShown = nil
        playerNode.position = CGPoint.zero
        rebuildGroundTiles()
        updateChunks(force: true)
        buildAtmosphere()
        applyQualityVisibility()   // niebla/halos nuevos, nivel que traías

        // El pollo: sombra, halo de luna y sprite con animación de 2 frames.
        playerNode.removeAllChildren()
        playerNode.position = CGPoint.zero
        playerNode.zPosition = 30
        playerNode.zRotation = 0
        playerNode.alpha = 1

        playerGlow = fxSprite(softDiscTexture(), width: 190, height: 190,
                              color: isBloodRun
                                  ? SKColor(red: 1.0, green: 0.42, blue: 0.30, alpha: 1.0)
                                  : SKColor(red: 1.0, green: 0.88, blue: 0.55, alpha: 1.0),
                              alpha: 0.16)
        playerGlow.blendMode = .add
        // Pollo fijo en Z 30: halo y sombra en las capas del campo (47 y 12)
        // en vez de partir la secuencia de cuerpos. En legacy, como en 2.2.
        playerGlow.zPosition = legacyPerfMode ? -3 : Perf.glowZ - 30
        playerGlow.position = CGPoint(x: 0, y: -6)
        playerNode.addChild(playerGlow)

        let shadow = makeShadow(width: 54)
        if !legacyPerfMode { shadow.zPosition = Perf.shadowZ - 30 }
        shadow.position = CGPoint(x: 0, y: -30)
        playerNode.addChild(shadow)

        playerSprite = makeSprite(a4P1Character.prefix + "1", width: a4P1Character.displaySize * 1.25, height: a4P1Character.displaySize)
        playerBaseScaleX = abs(playerSprite.xScale)
        playerBaseScaleY = abs(playerSprite.yScale)
        playerSprite.zPosition = 0
        playerNode.addChild(playerSprite)

        shieldRing = SKShapeNode(circleOfRadius: 48)
        shieldRing.fillColor = SKColor(red: 0.35, green: 0.75, blue: 1.0, alpha: 0.13)
        shieldRing.strokeColor = SKColor(red: 0.55, green: 0.85, blue: 1.0, alpha: 0.85)
        shieldRing.lineWidth = 3
        shieldRing.zPosition = 6
        shieldRing.isHidden = true
        playerNode.addChild(shieldRing)

        muzzleFlash = makeSprite("star", size: 34)
        muzzleFlash.zPosition = 8
        muzzleFlash.alpha = 0
        muzzleFlash.blendMode = .add
        playerNode.addChild(muzzleFlash)
        worldNode.addChild(playerNode)
        a4PreparePlayers()

        cameraNode.position = CGPoint.zero
        updateGroundTiles()
    }

    func rebuildGroundTiles() {
        lastGroundBase = CGPoint(x: 1e9, y: 1e9)
        for tile in groundTiles { tile.removeFromParent() }
        groundTiles.removeAll()
        // +1 basta: la base se pega a la cuadrícula bajo el borde izquierdo/
        // inferior, así que sobra como mucho un tile de desfase (393x852:
        // 4x7=28 tiles en vez de 40; era 1 draw call igual, son nodos).
        groundCols = Int(ceil(size.width / tileSize)) + 1
        groundRows = Int(ceil(size.height / tileSize)) + 1
        for _ in 0..<(groundCols * groundRows) {
            // +1 pt de solape: adiós a las rayitas entre tiles.
            let tile = makeSprite("ground", width: tileSize + 1, height: tileSize + 1)
            tile.zPosition = -100
            worldNode.addChild(tile)
            groundTiles.append(tile)
        }
        updateGroundTiles()
    }

    /// La hierba no existe de verdad: es una rejilla que se recoloca bajo la
    /// cámara, pegada a la cuadrícula del mundo. Mundo infinito, memoria fija.
    func updateGroundTiles() {
        if groundTiles.isEmpty || groundCols == 0 { return }
        let cam = cameraNode.position
        let baseX = floor((cam.x - size.width / 2) / tileSize) * tileSize
        let baseY = floor((cam.y - size.height / 2) / tileSize) * tileSize
        // La rejilla solo se mueve al cruzar un tile, no 28 nodos por frame.
        if baseX == lastGroundBase.x && baseY == lastGroundBase.y { return }
        lastGroundBase = CGPoint(x: baseX, y: baseY)
        var index = 0
        for row in 0..<groundRows {
            for col in 0..<groundCols {
                if index >= groundTiles.count { return }
                groundTiles[index].position = CGPoint(
                    x: baseX + CGFloat(col) * tileSize + tileSize / 2,
                    y: baseY + CGFloat(row) * tileSize + tileSize / 2)
                index += 1
            }
        }
    }

    func xpRequired(forLevel current: Int) -> Int {
        // Alpha 5.1, 30 min: 9, 20, 31, 43... Primera carta ~20 s;
        // build a medias al mini 1 (10:00, ~Nv 15), casi completa al
        // mini 2 (20:00, ~Nv 24) y completa+evoluciones al final
        // (30:00, ~Nv 32). Cofres: mini 10/20 + evento 15 + nivel x2.
        let k = Double(max(0, current - 1))
        return Int(9.0 + 11.0 * k + 0.35 * k * k)
    }

    func resetRunStats() {
        elapsed = 0
        kills = 0
        scoreBonus = 0
        level = 1
        xp = 0
        xpNeeded = xpRequired(forLevel: 1)
        pendingLevels = 0
        weapons = a4StartingWeapons()
        passives = [:]
        cooldowns = [:]
        hp = a4P1Character.baseHP
        invulnTimer = 0
        playerFlashTimer = 0
        spawnAccumulator = 0
        surgesDone = []
        bossWarned = false
        bossSpawned = false
        boss = nil
        activeMiniBoss = nil
        nextMiniBossIndex = 0
        miniBossesDefeated = 0
        nextBossEarliest = 0
        bossDelayedAnnounced = false
        chefFellAt = 0
        shakeTimer = 0
        damageNumbersAlive = 0
        normalDamageNumbersAlive = 0
        damageNumberTokens = 8
        cachedOwnedGuns = nil
        lastHUDHP = Int.min
        lastHUDLevel = Int.min
        lastHUDKills = Int.min
        facing = 1
        peckLunge = CGPoint.zero
        endedInVictory = false
        newRecord = false
        choices = []
        chickAngle = 0
        lastGun = nil
        gunShown = nil
        recoilTimer = 0
        lastMoveDirection = CGPoint(x: 1, y: 0)
        starTimer = 0
        magnetTimer = 0
        chiliTimer = 0
        coffeeTimer = 0
        shieldTimer = 0
        shieldCharges = 0
        stampedesDone = []
        stampedesWarned = []
        bloodMoonActive = false
        bloodMoonAnnounced = false
        bloodMoonEnded = false
        chestPending = false
        chestChoiceActive = false
        buffsNode.removeAllChildren()
        lastBuffSignature = "\u{1}"
        lastTimerSecond = -1
        gunAimAngle = nil
        walkPhase = 0
        playerFrame = 0
        recoilKick = CGPoint.zero
        // Alpha 3.1. OJO: selectedMode NO se toca aquí (salir al menú
        // resetea stats y la selección tiene que sobrevivir).
        rerollsLeft = Balance.rerollsPerRun
        xpCarry = 0
        ratCredits = 0
        nextPackID = 1
        ratWaveDone = false
        specialTokenTimer = 0
        specialsActive = 0
        foxSpecialsActive = 0
        batSpecialsActive = 0
        for arrow in edgeArrows {
            arrow.node.isHidden = true
            arrow.key = ""
        }
        a4ResetRun()
    }

    func startGame() {
        a4ShowingSelect = false
        // El modo de la corrida se fija ANTES de preparar el mundo: el
        // tinte, la niebla y el banner ya nacen en su luna. Reiniciar
        // desde pausa o fin conserva el modo a propósito.
        runMode = selectedMode
        prepareWorld()
        resetRunStats()
        clearOverlay()
        hudNode.isHidden = false
        state = .playing
        worldNode.isPaused = false
        refreshWeaponIcons()
        refreshHUD()
        a4StartRun()
        // Tres ratas de bienvenida para que el primer picotazo no tarde.
        for i in 0..<3 {
            let angle = CGFloat(i) * 2.1 + 0.6
            spawnEnemy(kind: .rat,
                       at: CGPoint(x: cos(angle) * 340, y: sin(angle) * 340))
        }
        if isBloodRun {
            showBanner("¡LUNA DE SANGRE!",
                       sub: "30 min crueles. Monedas x1,75 · puntos x3.",
                       color: Palette.red)
            sound.play("horn", minInterval: 0)
        } else {
            showBanner("¡SOBREVIVE 30 MINUTOS!", sub: "Evento 5:00 · mini 10:00 · final 30:00", color: Palette.cream)
        }
        updateAmbientTint()
        sound.play("cluck", minInterval: 0)
        a5StartRun()
    }

    func endRun(victory: Bool) {
        if state == .ended { return }
        endedInVictory = victory
        if victory && isBloodRun { a4Unlock(.caona, reason: "¡CAONA DESBLOQUEADA!") }
        state = .ended
        endJoystick()
        saveRecords()
        a5EndRun(victory: victory)
        worldNode.isPaused = false   // las animaciones de fondo siguen vivas
        if victory {
            sound.play("victory", minInterval: 0)
            gatedNotify(.success)
            burstFeathers(at: playerNode.position, count: 22, spread: 190)
        } else {
            sound.play("defeat", minInterval: 0)
            gatedNotify(.error)
            throttledHaptic(heavyHaptic)
            burstFeathers(at: playerNode.position, count: 18, spread: 150)
            playerSprite.run(SKAction.group([
                SKAction.rotate(toAngle: CGFloat.pi / 2.2, duration: 0.45),
                SKAction.fadeAlpha(to: 0.55, duration: 0.45)
            ]))
        }
        refreshHUD()
        showEndOverlay()
    }

    // MARK: Entrada táctil

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let point = touch.location(in: cameraNode)
            if state == .splash {
                finishSplash()
                return
            }
            if state != .playing {
                // Los botones mandan; si no se tocó ninguno y estamos en el
                // título, cualquier toque es PRESS START.
                if !handleButtonTap(at: point) && state == .menu && !showingHowTo && !a4ShowingSelect && !a5ShowingScreen {
                    sound.play("cluck", minInterval: 0)
                    a4ShowCharacterSelect()
                }
                return
            }
            // Sin dash, el joystick nace en TODA la pantalla (salvo pausa).
            // La pausa manda sobre el joystick, con margen extra de dedo.
            let pauseFrame = layout52FrameInCamera(pauseButton)
                .insetBy(dx: -14, dy: -14)
            if pauseFrame.contains(point) {
                sound.play("tap", minInterval: 0)
                showPause()
                return
            }
            if a4HandlePlayingTouch(touch, point: point) { return }
            if joystickTouch == nil {
                joystickTouch = touch
                joystickOrigin = point
                joystickVector = CGPoint.zero
                joystickBase.position = point
                joystickKnob.position = point
                joystickBase.isHidden = false
                joystickKnob.isHidden = false
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        a4TouchesMoved(touches)
        guard let active = joystickTouch else { return }
        for touch in touches where touch === active {
            let point = touch.location(in: cameraNode)
            var offset = vSub(point, joystickOrigin)
            let maxRadius: CGFloat = 58
            let length = vLength(offset)
            if length > maxRadius {
                offset = vScale(vNorm(offset), maxRadius)
                // La base persigue un poco al dedo: nunca te quedas sin recorrido.
                joystickOrigin = vSub(point, offset)
                joystickBase.position = joystickOrigin
            }
            joystickKnob.position = vAdd(joystickOrigin, offset)
            if length < 7 {
                joystickVector = CGPoint.zero
            } else {
                // Velocidad completa antes de llegar al borde: se siente ágil.
                let magnitude = min(1.0, length / maxRadius * 1.45)
                joystickVector = vScale(vNorm(offset), magnitude)
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        a4TouchesEnded(touches)
        for touch in touches where touch === joystickTouch {
            endJoystick()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        a4EndJoystick2()
        endJoystick()
    }

    func endJoystick() {
        joystickTouch = nil
        joystickVector = CGPoint.zero
        joystickBase.isHidden = true
        joystickKnob.isHidden = true
    }

    @discardableResult
    func handleButtonTap(at point: CGPoint) -> Bool {
        for button in buttons.reversed() {
            // Margen de dedo: los botones pequeños no deben exigir puntería.
            if layout52FrameInCamera(button.node).insetBy(dx: -8, dy: -8).contains(point) {
                activate(button.id)
                return true
            }
        }
        return false
    }

    func activate(_ id: String) {
        if a5Activate(id) { return }
        if a4Activate(id) { return }
        switch id {
        case "play", "restart":
            sound.play("tap", minInterval: 0)
            startGame()
        case "resume":
            sound.setMusicDucked(false)
            sound.play("tap", minInterval: 0)
            clearOverlay()
            worldNode.isPaused = false
            state = .playing
        case "menu":
            sound.play("tap", minInterval: 0)
            prepareWorld()
            resetRunStats()
            showMenu()
        case "reroll":
            rerollChoices()
        case "modeNormal", "modeBlood":
            let wanted: RunMode = id == "modeBlood" ? .bloodMoon : .normal
            if wanted != selectedMode {
                selectedMode = wanted
                UserDefaults.standard.set(wanted == .bloodMoon,
                                          forKey: "cluck.bloodMode")
                sound.play(wanted == .bloodMoon ? "horn" : "tap",
                           minInterval: 0, volume: 0.8)
                showMenu()
            }
        case "how":
            sound.play("tap", minInterval: 0)
            showHowTo()
        case "back":
            sound.play("tap", minInterval: 0)
            showMenu()
        case "mute":
            sound.muted = !sound.muted
            UserDefaults.standard.set(sound.muted, forKey: "cluck.muted")
            sound.a5MuteChanged()
            if !sound.muted { sound.play("tap", minInterval: 0) }
            if state == .menu { showMenu() } else if state == .paused { showPause() }
        default:
            if id.hasPrefix("card"), state == .levelUp {
                let index = Int(id.dropFirst(4)) ?? -1
                if index >= 0 && index < choices.count {
                    applyChoice(choices[index])
                }
            }
        }
    }

    // MARK: Bucle principal

    override func update(_ currentTime: TimeInterval) {
        let raw = lastUpdateTime == 0 ? 0 : currentTime - lastUpdateTime
        lastUpdateTime = currentTime
        // Clamp: un tirón o volver de segundo plano nunca teletransporta a nadie.
        let dt = clampD(raw, 0, 0.05)
        if state != .playing || dt <= 0 { return }
        frameCount += 1
        updateAdaptiveQuality(raw: raw, dt: dt)
        // Token bucket de números de daño: ~16 nacimientos normales/s con
        // ráfaga de 8 guardada (una explosión se ve; la ametralladora de
        // etiquetas de 2.2, no).
        damageNumberTokens = min(8, damageNumberTokens
                                 + dt * Perf.damageNumbersPerSecond)
        let perfStart = smokeMode ? ProcessInfo.processInfo.systemUptime : 0
        defer {
            if smokeMode {
                perfUpdateEnd = ProcessInfo.processInfo.systemUptime
                recordPerf(frame: raw, update: perfUpdateEnd - perfStart)
            }
        }
        if smokeMode { updateSmoke(dt: dt, raw: raw) }

        elapsed += dt
        invulnTimer = max(0, invulnTimer - dt)
        // measure() solo lee relojes en smoke y solo en los 12 s medidos:
        // en el iPhone de William es una llamada directa y nada más.
        a4Update(dt: dt)
        if state != .playing { return }
        measure("hud") { updateBuffTimers(dt: dt) }
        measure("env") { updateEvents() }

        measure("hud") { updatePlayer(dt: dt) }
        measure("env") { updateSpawning(dt: dt) }
        measure("ene") { updateEnemies(dt: dt) }
        if state != .playing { return }     // un pisotón pudo acabar la noche
        measure("arm") { updateWeapons(dt: dt) }
        measure("pro") { updateProjectiles(dt: dt) }
        measure("dro") {
            updateDrops(dt: dt)
            cleanupDead()
        }
        if state != .playing { return }     // El Chef pudo caer en la limpieza
        measure("dro") { updateContactDamage() }
        if state != .playing { return }     // ...o el pollo

        measure("env") {
            updateCamera(dt: dt)
            updateGroundTiles()
            updateEnvironment(dt: dt)
        }
        measure("hud") { refreshHUD(); a4RefreshHUD(dt: dt) }

        if smokeMode {
            // En CI nadie toca cartas: que la horda siga corriendo.
            pendingLevels = 0
            chestPending = false
        } else if chestPending {
            chestPending = false
            openChestChoice()
        } else if pendingLevels > 0 {
            openLevelUp()
        }
    }

    /// Tiempo por sección, solo smoke medido (ver recordPerf).
    func measure(_ name: String, _ body: () -> Void) {
        if !perfMeasuring { body(); return }
        let start = ProcessInfo.processInfo.systemUptime
        body()
        let spent = ProcessInfo.processInfo.systemUptime - start
        perfSections[name, default: 0] += spent
        perfPhaseSections[name, default: 0] += spent
    }

    var perfMeasuring: Bool {
        smokeMode && smokePhase < 2 && smokePhaseTime > 2.0
    }

    var stateName: String {
        switch state {
        case .splash: return "splash"
        case .menu: return "menu"
        case .playing: return "playing"
        case .levelUp: return "levelUp"
        case .paused: return "paused"
        case .ended: return "ended"
        }
    }

    // Fases de SpriteKit fuera de update(): SKActions y el resto del frame
    // de escena. El render no es medible por API pública; se infiere del
    // frame entero menos esto, y por eso mandan p95 y slow33, no la media.
    override func didEvaluateActions() {
        super.didEvaluateActions()
        if perfMeasuring && perfUpdateEnd > 0 {
            let now = ProcessInfo.processInfo.systemUptime
            perfSections["act", default: 0] += now - perfUpdateEnd
            perfPhaseSections["act", default: 0] += now - perfUpdateEnd
            perfActionsEnd = now
            perfUpdateEnd = 0
        }
    }

    override func didFinishUpdate() {
        super.didFinishUpdate()
        if perfMeasuring && perfActionsEnd > 0 {
            let now = ProcessInfo.processInfo.systemUptime
            perfSections["fin", default: 0] += now - perfActionsEnd
            perfPhaseSections["fin", default: 0] += now - perfActionsEnd
            perfActionsEnd = 0
        }
    }

    func updatePlayer(dt: Double) {
        let vector = a4P1Down ? CGPoint.zero : joystickVector
        let positionBefore = playerNode.position
        isMoving = vLength(vector) > 0.05
        if isMoving {
            lastMoveDirection = vNorm(vector)
            playerNode.position = resolveCollision(
                vAdd(playerNode.position, vScale(vector, playerSpeed * CGFloat(dt))),
                radius: Balance.playerRadius)
            facing = updatedFacing(facing, timer: &flipTimer,
                                   directionX: vector.x, dt: dt, threshold: 0.18)
        }

        // Ciclo de 4 frames por DISTANCIA REAL (Alpha 2.2): una zancada
        // completa cada 94 pt. A 228 pt/s son ~2,4 ciclos/s; con picante las
        // patas se aceleran solas y contra una cerca se quedan quietas.
        // Nada de temporizadores que patinan.
        let travelled = vDist(playerNode.position, positionBefore)
        if travelled > 0.05 {
            walkPhase += Double(travelled) / 104.0
            let frame = cycleFrame(walkPhase)
            if frame != playerFrame {
                playerFrame = frame
                playerSprite.texture = animFrames(a4P1Character.prefix)[frame]
            }
        } else if playerFrame != 0 {
            playerFrame = 0                     // idle: frame 1 y a respirar
            playerSprite.texture = animFrames(a4P1Character.prefix)[12]
        }

        playerSprite.xScale = playerBaseScaleX * facing
        // Balanceo y squash SINCRONIZADOS con la zancada (dos apoyos por
        // ciclo), sutiles: el arte ya trae las alas y las patas.
        let stride = sin(walkPhase * Double.pi * 2.0)
        let running = travelled > 0.05
        let squash: CGFloat = running ? 1.0 + CGFloat(stride) * 0.008
            : 1.0 + CGFloat(sin(elapsed * 2.2)) * 0.018   // respiración
        playerSprite.yScale = playerBaseScaleY * squash
        playerNode.zPosition = 30
        updateGunOverlay(dt: dt)
        let bob: CGFloat = running ? CGFloat(abs(stride)) * 0.7
            : CGFloat(sin(elapsed * 2.2)) * 0.5
        peckLunge = vScale(peckLunge, CGFloat(max(0.0, 1.0 - dt * 14.0)))
        recoilKick = vScale(recoilKick, CGFloat(max(0.0, 1.0 - dt * 16.0)))
        playerSprite.position = CGPoint(x: peckLunge.x + recoilKick.x,
                                        y: bob + peckLunge.y + recoilKick.y)
        // Inclinación leve hacia donde corre, sin marear.
        playerSprite.zRotation = running
            ? CGFloat(stride) * 0.012 * facing + lastMoveDirection.x * 0.02
            : 0

        if playerFlashTimer > 0 {
            playerFlashTimer -= dt
            playerSprite.color = Palette.red
            playerSprite.colorBlendFactor = 0.75
        } else {
            playerSprite.colorBlendFactor = 0
        }
        // Parpadeo de invulnerabilidad.
        if starTimer > 0 {
            playerSprite.alpha = 1.0
            playerSprite.color = Palette.gold
            playerSprite.colorBlendFactor = 0.35 + CGFloat(sin(elapsed * 16.0)) * 0.20
            playerGlow.alpha = 0.42
        } else {
            playerGlow.alpha = 0.16
            playerSprite.alpha = invulnTimer > 0
                ? (Int(elapsed * 14) % 2 == 0 ? 0.45 : 1.0)
                : 1.0
        }
        shieldRing.isHidden = shieldCharges <= 0
        if shieldCharges > 0 {
            shieldRing.alpha = 0.65 + CGFloat(sin(elapsed * 5.0)) * 0.30
        }
    }

    func updateCamera(dt: Double) {
        let target = a4CameraTarget()
        let factor = CGFloat(min(1.0, dt * 9.0))
        cameraNode.position = vAdd(cameraNode.position,
                                   vScale(vSub(target, cameraNode.position), factor))
        if shakeTimer > 0 {
            shakeTimer -= dt
            let strength = shakeMagnitude * CGFloat(clampD(shakeTimer / 0.25, 0, 1))
            worldNode.position = CGPoint(x: randF(-strength, strength),
                                         y: randF(-strength, strength))
            if shakeTimer <= 0 { worldNode.position = CGPoint.zero }
        }
    }

    func shake(_ magnitude: CGFloat) {
        shakeMagnitude = shakeTimer > 0 ? max(shakeMagnitude, magnitude) : magnitude
        shakeTimer = 0.25
    }

    // MARK: Aparición de enemigos

    var currentMinute: Int { Int(elapsed / 60.0) }

    func updateSpawning(dt: Double) {
        // En smoke manda la reposición controlada (<=3/frame), no el reloj
        // de la noche: si no, cada corrida mediría una horda distinta.
        if smokeMode { return }
        // Nubes de murciélagos entre hitos: 4:00 / 14:00 / 24:00
        // (nunca encima de evento 5/15/25 ni de mini 10/20).
        for minute in [4, 14, 24] where elapsed >= Double(minute) * 60.0 && !surgesDone.contains(minute) {
            surgesDone.insert(minute)
            surge(minute: minute)
        }

        // Mini-jefes 10:00 / 20:00, UNO a la vez. Aviso 30 s antes.
        if nextMiniBossIndex < Balance.miniBosses.count {
            let spec = Balance.miniBosses[nextMiniBossIndex]
            let warnKey = "a51-mini-warn-\(nextMiniBossIndex)"
            if elapsed >= spec.at - A51Timeline.warnBefore
                && elapsed < spec.at
                && !a5AwakenedCells.contains(warnKey) {
                a5AwakenedCells.insert(warnKey)
                showBanner("SE ACERCA UN MINI-JEFE...",
                           sub: "\(spec.kind.name) a las \(formatTime(spec.at)). Trae un cofre.",
                           color: Palette.gold)
                sound.play("horn", minInterval: 0, volume: 0.8)
            }
        }
        // Regla de no-apilado
        // (simple y a la vista): si toca el siguiente y el anterior sigue en
        // pie, espera a que caiga + Balance.bossBreathingRoom de respiro; y
        // si el tope de 85 está lleno, espera a que caiga alguien (los jefes
        // cuentan dentro del tope). Ignorar un mini-jefe no lo borra ni
        // deja que llegue lo demás: hay que tumbarlo.
        if activeMiniBoss == nil && nextMiniBossIndex < Balance.miniBosses.count {
            let spec = Balance.miniBosses[nextMiniBossIndex]
            if elapsed >= spec.at && elapsed >= nextBossEarliest
                && enemies.count < Balance.maxEnemies {
                nextMiniBossIndex += 1
                spawnMiniBoss(spec, at: spawnPosition(margin: 60))
            }
        }

        if !bossWarned && elapsed >= Balance.bossWarnAt {
            bossWarned = true
            showBanner("ALGO HUELE A SOPA...", sub: "El jefe final llega a las 30:00. Prepárate.",
                       color: Palette.red)
            sound.play("horn", minInterval: 0)
        }
        // El jefe final tampoco se apila: si a las 30:00 queda un mini en pie,
        // espera fuera (con aviso) hasta que caiga + el respiro. La prórroga
        // sigue corriendo, así que tardar duele, pero nunca es 2 jefes a la vez.
        if !bossSpawned && elapsed >= Balance.bossAt {
            if activeMiniBoss != nil {
                if !bossDelayedAnnounced {
                    bossDelayedAnnounced = true
                    showBanner("EL CHEF ESPERA...", sub: "Primero tumba al mini-jefe, campeón.",
                               color: Palette.red)
                    sound.play("horn", minInterval: 0, volume: 0.8)
                }
            } else if elapsed >= nextBossEarliest && enemies.count < Balance.maxEnemies {
                bossSpawned = true
                let chef = spawnEnemy(kind: .chef, at: spawnPosition(margin: 60))
                boss = chef
                showBanner("¡EL CHEF HA LLEGADO!",
                           sub: "Derróbalo y amanece. ¡Que no te haga sopa!",
                           color: Palette.red)
                sound.play("horn", minInterval: 0)
                throttledHaptic(heavyHaptic)
                shake(7)
            }
        }

        let minute = min(currentMinute, Balance.spawnRate.count - 1)
        var rate = Balance.spawnRate[minute] * a51Knobs.spawn
            * (a4Coop ? 1.48 : 1.0)
            * (elapsed < a4FullMoonUntil ? 1.12 : 1.0)
        if isBloodRun { rate *= Balance.lunaSpawnMult }
        if bloodMoonActive { rate *= Balance.bloodMoonSpawnMult }   // solo noche normal
        if activeMiniBoss != nil { rate *= Balance.miniBossSpawnMult }
        if boss != nil || a5BossEnemy != nil {
            rate = (isBloodRun ? Balance.lunaBossSpawnRate
                               : Balance.bossSpawnRate) * a51Knobs.spawn
        }
        if elapsed > Balance.runSeconds {
            rate = (isBloodRun ? Balance.lunaOvertimeRate
                               : Balance.overtimeRate) * a51Knobs.spawn
        }
        spawnAccumulator += rate * dt
        while spawnAccumulator >= 1.0 {
            spawnAccumulator -= 1.0
            let kind = pickEnemyKind()
            if kind == .rat {
                // Manadas SIN romper el modelo: cada rata que toca es un
                // crédito, y la manada nace entera cuando se juntan las
                // debidas. Gastar 4-7 del acumulador en cada tirada de rata
                // habría convertido la noche en 70 % ratas; así el ritmo y
                // la mezcla son exactamente los simulados, solo que las
                // ratas llegan juntas y en media luna.
                ratCredits += 1
            } else if enemies.count + spawnQueue.count < Balance.maxEnemies {
                spawnQueue.append(PendingSpawn(kind: kind,
                                               position: spawnPosition(margin: 80)))
            }
        }
        releaseRatPackIfDue()
        drainSpawnQueue()
    }

    /// Máx 4 enemigos materializados por frame (Alpha 3): en 2.2 una oleada
    /// de 35 o una estampida de 23 nacían ENTERAS en un frame (5 nodos cada
    /// uno) y ese pico es lo que William llama lag. La cola drena en 0,1-0,15 s
    /// para una estampida y ~0,15 s para la oleada grande: se sigue sintiendo
    /// oleada y la dificultad total no cambia ni un enemigo. El Chef, las 3
    /// ratas de bienvenida y el smoke nacen directos a propósito.
    /// Suelta la manada cuando hay créditos para ella. Si el tope de 85 no
    /// deja entera, nace parcial (mínimo 2) o espera: los créditos no se
    /// pierden, que la presión simulada es la que es.
    func releaseRatPackIfDue() {
        let minute = min(max(currentMinute, 0), Balance.ratPackSize.count - 1)
        let wanted = min(9, Balance.ratPackSize[minute]
                         + (isBloodRun ? 2 : 0))
        if ratCredits < wanted { return }
        let room = Balance.maxEnemies - enemies.count - spawnQueue.count
        let size = min(wanted, room)
        if size < 2 { return }
        ratCredits -= size
        enqueueRatPack(size: size)
    }

    /// Una manada por el mismo borde, en abanico, con velocidad de manada
    /// (+-4 entre ellas) y un desplazamiento de flanqueo por rata: no llega
    /// en fila, llega en media luna (el offset se cierra al acercarse).
    func enqueueRatPack(size: Int, at center: CGPoint? = nil,
                        xpOverride: Int? = nil) {
        if size <= 0 { return }
        let anchor = center ?? spawnPosition(margin: 80)
        let toPlayer = vNorm(vSub(playerNode.position, anchor))
        let side = vLength(toPlayer) < 0.1 ? CGPoint(x: 1, y: 0)
            : CGPoint(x: -toPlayer.y, y: toPlayer.x)
        let packSpeed = randF(102, 114)
        let id = nextPackID
        nextPackID += 1
        for i in 0..<size {
            if enemies.count + spawnQueue.count >= Balance.maxEnemies { break }
            let t: CGFloat = size == 1 ? 0
                : CGFloat(i) / CGFloat(size - 1) - 0.5     // -0,5...0,5
            let point = vAdd(anchor, vAdd(vScale(side, t * 120),
                                          vScale(toPlayer, -abs(t) * 56 + randF(-14, 14))))
            // Centro casi recto, alas abiertas 35-70 pt.
            let magnitude = abs(t) < 0.01 ? CGFloat(0)
                : Balance.ratFlankOffset.lowerBound
                    + abs(t) * 2.0 * (Balance.ratFlankOffset.upperBound
                                      - Balance.ratFlankOffset.lowerBound)
            var pending = PendingSpawn(kind: .rat, position: point, resolve: true,
                                       xpOverride: xpOverride, allowElite: false)
            pending.packID = id
            pending.flankOffset = (t < 0 ? -1 : 1) * magnitude
            pending.speedOverride = clampF(packSpeed + randF(-4, 4), 98, 118)
            spawnQueue.append(pending)
        }
    }

    func drainSpawnQueue() {
        var born = 0
        while born < Perf.spawnsPerFrame && !spawnQueue.isEmpty {
            if enemies.count >= Balance.maxEnemies { return }   // espera a que haya hueco
            let pending = spawnQueue.removeFirst()
            let point = pending.resolve
                ? resolveCollision(pending.position, radius: 24) : pending.position
            spawnEnemy(kind: pending.kind, at: point,
                       xpOverride: pending.xpOverride, allowElite: pending.allowElite,
                       pending: pending)
            born += 1
        }
    }

    func pickEnemyKind() -> EnemyKind {
        // Alpha 5.2: mayoría melee siempre. Rata/murciélago (melee)
        // dominan; zorro/mapache solo a veces llevan arma (ver
        // a52ShouldArm), así el ranged real queda ~1 de cada 5.
        let minute = currentMinute
        let roll = Double.random(in: 0...1)
        if minute == 0 {                    // 76/24
            return roll < 0.76 ? .rat : .fox
        } else if minute == 1 {             // 56/24/20
            if roll < 0.56 { return .rat }
            return roll < 0.80 ? .fox : .bat
        } else if minute <= 3 {             // 48/22/20/10
            if roll < 0.48 { return .rat }
            if roll < 0.70 { return .fox }
            return roll < 0.90 ? .bat : .raccoon
        } else if minute <= 6 {             // 42/24/22/12
            if roll < 0.42 { return .rat }
            if roll < 0.66 { return .fox }
            return roll < 0.88 ? .bat : .raccoon
        } else {                            // 38/25/23/14
            if roll < 0.38 { return .rat }
            if roll < 0.63 { return .fox }
            return roll < 0.86 ? .bat : .raccoon
        }
    }

    /// Un punto justo fuera de la pantalla, en cualquier lado del rectángulo,
    /// y nunca dentro de un granero o una cerca.
    func spawnPosition(margin: CGFloat) -> CGPoint {
        let center = playerNode.position
        let halfW = size.width / 2 + margin
        let halfH = size.height / 2 + margin
        for _ in 0..<8 {
            let extra = randF(0, 130)
            let candidate: CGPoint
            switch Int.random(in: 0...3) {
            case 0:  candidate = CGPoint(x: center.x + randF(-halfW, halfW), y: center.y + halfH + extra)
            case 1:  candidate = CGPoint(x: center.x + randF(-halfW, halfW), y: center.y - halfH - extra)
            case 2:  candidate = CGPoint(x: center.x - halfW - extra, y: center.y + randF(-halfH, halfH))
            default: candidate = CGPoint(x: center.x + halfW + extra, y: center.y + randF(-halfH, halfH))
            }
            if !isInsideSolid(candidate, padding: 26) { return candidate }
        }
        return CGPoint(x: center.x, y: center.y + halfH + 60)
    }

    func surge(minute: Int) {
        let count: Int
        switch (minute, isBloodRun) {
        case (4, true): count = 22
        case (14, true): count = 32
        case (24, true): count = 42
        case (14, false): count = 26
        case (24, false): count = 34
        default: count = 18
        }
        let kind: EnemyKind = .bat
        let radius = max(size.width, size.height) / 2 + 110
        for i in 0..<count {
            if enemies.count + spawnQueue.count >= Balance.maxEnemies { break }
            let angle = CGFloat(i) / CGFloat(count) * CGFloat.pi * 2
            spawnQueue.append(PendingSpawn(kind: kind, position: CGPoint(
                x: playerNode.position.x + cos(angle) * radius,
                y: playerNode.position.y + sin(angle) * radius)))
        }
        showBanner("¡NUBE DE MURCIÉLAGOS!",
                   sub: "No dejes de moverte", color: Palette.gold)
        sound.play("horn", minInterval: 0, volume: 0.8)
    }

    @discardableResult
    func spawnEnemy(kind: EnemyKind, at position: CGPoint,
                            xpOverride: Int? = nil, allowElite: Bool = true,
                            miniBoss spec: MiniBossSpec? = nil,
                            pending: PendingSpawn? = nil) -> Enemy {
        let minute = Double(currentMinute)
        // 30 min: HP x2,5 (10:00) / x4,45 (20:00) / x6,86 (29:00), daño
        // x2,16 al final, velocidad con tope. Nivel y Luna encima.
        var hpMult = 1.0 + minute * Balance.hpMultPerMinute
            + max(0.0, minute - 15.0) * Balance.hpMultLatePerMinute
            + max(0.0, minute - 24.0) * Balance.hpMultFinalPerMinute
        var damageMult = 1.0 + minute * Balance.damageMultPerMinute
        var speedMult = CGFloat(1.0 + min(Balance.speedMultCap,
                                          minute * Balance.speedMultPerMinute))
        hpMult *= a51Knobs.hp
        damageMult *= a51Knobs.damage
        speedMult *= CGFloat(a51Knobs.speed)
        if isBloodRun {
            hpMult *= Balance.lunaHPMult
            damageMult *= Balance.lunaDamageMult
            speedMult *= CGFloat(Balance.lunaSpeedMult)
        }

        var textureName = "rat1"
        var displaySize: CGFloat = 42
        var baseHP: Double = 12
        var speed: CGFloat = 98
        var damage: Double = 6
        var xpValue: Int = 1
        var radius: CGFloat = 16

        // Tamaños Alpha 2.2: las poses de galope/aleteo dejan aire en el
        // canvas, así que el sprite crece (rata x1.15, murciélago x1.20,
        // mapache x1.10, zorro y Chef x1.05) pero los RADIOS de colisión no
        // se tocan: el balance y lo que perdona el juego quedan como estaban.
        switch kind {
        case .rat:      // masa: el picotazo N1 (13) ya no la mata de un golpe
            textureName = "rat1"; displaySize = 52; baseHP = 15
            speed = randF(98, 118); damage = 7; xpValue = 1; radius = 15
        case .fox:      // el que te obliga a moverte
            textureName = "fox1"; displaySize = 66; baseHP = 38
            speed = randF(152, 168); damage = 13; xpValue = 2; radius = 20
        case .bat:      // zigzag, vuela sobre cercas
            textureName = "bat1"; displaySize = 66; baseHP = 22
            speed = randF(176, 192); damage = 10; xpValue = 2; radius = 17
        case .raccoon:  // tanque lento
            textureName = "raccoon1"; displaySize = 80; baseHP = 122
            speed = randF(76, 88); damage = 19; xpValue = 3; radius = 26
        case .chef:     // final 30:00: 16.500 HP (Luna 19.800), ~75 s
            textureName = "chef1"; displaySize = 138
            // Cocina/Maizal: perilla de jefe suavizada (sin doble escala).
            let chefLevelMult = 1.0 + (a51Knobs.boss - 1.0) * 0.6
            baseHP = (isBloodRun ? Balance.lunaBossHP : Balance.bossHP)
                * chefLevelMult
            speed = isBloodRun ? Balance.lunaBossSpeed : Balance.bossSpeed
            damage = isBloodRun ? Balance.lunaBossDamage : Balance.bossDamage
            xpValue = 0; radius = 42
        }

        let isBoss = kind == .chef
        // Élite común: rampa por minuto + nivel (Luna más), maíz grande
        // + corazón al caer y NINGÚN cofre.
        let eliteChanceNow = isBloodRun
            ? min(0.030, Balance.lunaEliteChance
                  + Double(currentMinute) * 0.0005 + a51Knobs.eliteBonus)
            : min(0.018, Balance.eliteChance
                  + Double(currentMinute) * 0.0004 + a51Knobs.eliteBonus)
        let elite = spec == nil && allowElite && !isBoss
            && currentMinute >= (isBloodRun ? 2 : 3)
            && chance(eliteChanceNow)
        if elite {
            displaySize *= 1.5
            radius *= 1.4
            baseHP *= 5.0
            damage *= 1.5
            xpValue *= 5
            speed *= 0.92
        }
        if let spec = spec {
            // Mini-jefe: números fijos de la tabla, sin multiplicadores.
            displaySize *= spec.displayScale
            baseHP = isBloodRun ? spec.hp * Balance.lunaMiniBossHPMult : spec.hp
            damage = isBloodRun ? spec.damage * Balance.lunaMiniBossDamageMult
                                : spec.damage
            speed = spec.speed
            radius = spec.radius
            xpValue = spec.xp
        }
        if let xpOverride = xpOverride { xpValue = xpOverride }
        if let override = pending?.speedOverride { speed = override }
        let fixedStats = isBoss || spec != nil
        if a4Coop {
            if fixedStats { baseHP *= 1.72 } else { baseHP *= 1.34 }
        }
        // Topes de velocidad: escapar andando siempre se puede.
        if !fixedStats && kind == .fox {
            speed = min(speed * speedMult,
                        isBloodRun ? Balance.lunaFoxSpeedCap
                                   : Balance.foxSpeedCap) / speedMult
        }
        if !fixedStats && kind == .bat {
            speed = min(speed * speedMult, Balance.batSpeedCap) / speedMult
        }

        let sprite = makeSprite(textureName, width: displaySize * 1.25, height: displaySize)
        let enemy = Enemy(id: nextEnemyID, kind: kind, sprite: sprite,
                          hp: fixedStats ? baseHP : baseHP * hpMult,
                          speed: fixedStats ? speed : speed * speedMult,
                          damage: fixedStats ? damage : damage * damageMult,
                          xpValue: xpValue, radius: radius)
        nextEnemyID += 1
        enemy.elite = elite
        enemy.miniBoss = spec?.kind
        enemy.baseScaleX = abs(sprite.xScale)
        enemy.baseScaleY = abs(sprite.yScale)
        enemy.position = position
        enemy.node.zPosition = 20
        enemy.frames = animFrames(enemyPrefix(kind))
        // Steering escalonado por id: no toda la horda recalcula el rodeo
        // en el mismo frame.
        enemy.steerTimer = Double(enemy.id % 7) * 0.017
        enemy.packID = pending?.packID ?? 0
        a4AssignRanged(enemy, isBoss: isBoss, spec: spec)
        enemy.flankOffset = pending?.flankOffset ?? 0
        let toChicken = vSub(playerNode.position, position)
        enemy.facingAngle = vLength(toChicken) > 0.1
            ? Double(atan2(toChicken.y, toChicken.x)) : 0
        // Primer especial escalonado: nadie salta al nacer ni en coro (el
        // zorro además exige 2,5 s de vida en su comportamiento).
        if spec == nil && kind == .fox {
            enemy.chargeTimer = Double.random(in: 2.5...6.0)
        } else if spec == nil && kind == .bat {
            enemy.chargeTimer = Double.random(in: 3.0...7.5)
        }
        if kind == .raccoon {
            // La placa: una franja metálica en el frente, hija del nodo y
            // en capa fija. Si el blindaje no se VE, el jugador cree que es
            // un bug de daño; rota con facingAngle y cae al romperse.
            let plate = SKSpriteNode(
                color: spec == nil
                    ? SKColor(red: 0.72, green: 0.82, blue: 0.92, alpha: 0.92)
                    : SKColor(red: 0.45, green: 0.85, blue: 1.0, alpha: 0.95),
                size: CGSize(width: 9, height: radius * 1.75))
            plate.zPosition = 2
            enemy.node.addChild(plate)
            enemy.guardNode = plate
        }

        let shadow = makeShadow(width: displaySize * 0.72)
        shadow.position = CGPoint(x: 0, y: -displaySize * 0.42)
        enemy.node.addChild(shadow)
        enemy.shadowNode = shadow

        if elite || spec != nil {
            // Élite dorado, o mini-jefe con tinte propio, aura y triple
            // estrella: arte existente, pero imposible de confundir.
            let tint = spec?.kind.tint ?? Palette.gold
            sprite.color = tint
            enemy.baseColor = tint
            sprite.colorBlendFactor = spec == nil ? 0.35 : 0.30
            enemy.baseBlend = sprite.colorBlendFactor
            let crown = makeLabel(spec == nil ? "★" : "★★★",
                                  size: spec == nil ? 18 : 20,
                                  color: spec == nil ? Palette.gold : Palette.red)
            place(crown, at: CGPoint(x: 0, y: displaySize * 0.58))
            crown.zPosition = 3
            enemy.node.addChild(crown)
            enemy.crownNode = crown
            let aura = fxSprite(softDiscTexture(), width: displaySize * 1.25,
                                height: displaySize * 1.25,
                                color: tint,
                                alpha: spec == nil ? 0.35 : 0.45)
            aura.blendMode = .add
            aura.zPosition = -1
            enemy.node.addChild(aura)
            enemy.auraNode = aura
        }
        enemy.node.addChild(sprite)

        // Mini barra de vida (al primer golpe; Chef y mini-jefes usan la del HUD).
        if !isBoss && spec == nil {
            enemy.hpBarWidth = max(30, displaySize * 0.72)
            let back = SKSpriteNode(color: Palette.barBack,
                                    size: CGSize(width: enemy.hpBarWidth + 3, height: 7))
            back.anchorPoint = CGPoint(x: 0, y: 0.5)
            back.position = CGPoint(x: -enemy.hpBarWidth / 2 - 1.5, y: displaySize * 0.55)
            back.zPosition = 4
            back.isHidden = true
            let fill = SKSpriteNode(color: Palette.red,
                                    size: CGSize(width: enemy.hpBarWidth, height: 4.5))
            fill.anchorPoint = CGPoint(x: 0, y: 0.5)
            fill.position = CGPoint(x: -enemy.hpBarWidth / 2, y: displaySize * 0.55)
            fill.zPosition = 5
            fill.isHidden = true
            enemy.node.addChild(back)
            enemy.node.addChild(fill)
            enemy.hpBack = back
            enemy.hpFill = fill
        }

        applyEnemyDepth(enemy, z: 20)   // capas fijas desde el nacimiento
        worldNode.addChild(enemy.node)
        enemies.append(enemy)
        sys51OnSpawn(enemy)   // diario + élite con nombre/rasgo/placa
        return enemy
    }

    /// Nace un mini-jefe con banner en español. Directo (no cola): es UN
    /// enemigo y su entrada es un momento, como El Chef.
    @discardableResult
    func spawnMiniBoss(_ spec: MiniBossSpec, at position: CGPoint) -> Enemy {
        let enemy = spawnEnemy(kind: spec.kind.enemyKind, at: position, miniBoss: spec)
        activeMiniBoss = enemy
        // Primera habilidad pronto pero no al nacer fuera de pantalla.
        enemy.chargeTimer = spec.kind == .zorroAlfa ? 3.0 : 3.5
        enemy.stompTimer = 4.0
        showBanner("¡\(spec.kind.name)!", sub: spec.kind.bannerSub, color: Palette.red)
        sound.play("horn", minInterval: 0)
        throttledHaptic(heavyHaptic)
        shake(6)
        return enemy
    }

    // MARK: Enemigos

    func updateEnemies(dt: Double) {
        let player = a4NearestPlayerPosition(to: cameraNode.position)
        // Topes de especiales recalculados por frame, nunca incrementales
        // (un contador a mano se desincroniza con muertes y resets; ya
        // mordió con cornCount). Un pase de <=85: nada.
        specialTokenTimer = max(0, specialTokenTimer - dt)
        specialsActive = 0
        foxSpecialsActive = 0
        batSpecialsActive = 0
        for enemy in enemies where !enemy.dead && enemy.miniBoss == nil
            && (enemy.telegraphTimer > 0 || enemy.chargeTimeLeft > 0) {
            if enemy.kind == .fox {
                specialsActive += 1
                foxSpecialsActive += 1
            } else if enemy.kind == .bat {
                specialsActive += 1
                batSpecialsActive += 1
            }
        }
        for enemy in enemies where !enemy.dead {
            enemy.age += dt
            let positionBefore = enemy.position

            if enemy.flashTimer > 0 {
                enemy.flashTimer -= dt
                if enemy.flashTimer <= 0 {
                    enemy.sprite.colorBlendFactor = enemy.baseBlend
                    enemy.sprite.color = enemy.baseColor   // dorado o tinte de mini-jefe
                }
            }

            // Empujones (cacareo, explosiones) con frenado rápido.
            if vLength(enemy.knockback) > 1 {
                enemy.position = vAdd(enemy.position, vScale(enemy.knockback, CGFloat(dt)))
                enemy.knockback = vScale(enemy.knockback, CGFloat(max(0.0, 1.0 - dt * 7.0)))
            }

            let targetPlayer = a4NearestPlayerPosition(to: enemy.position)
            let toPlayer = vSub(targetPlayer, enemy.position)
            let distance = vLength(toPlayer)

            // Si te escapaste lejísimos, el enemigo reaparece por el borde en
            // vez de quedarse perdido en el campo (Chef y mini-jefes, nunca:
            // ignorar un mini-jefe lo deja en pie, no lo teletransporta).
            if distance > 1500 && enemy.kind != .chef && enemy.miniBoss == nil {
                enemy.position = spawnPosition(margin: 90)
                continue
            }

            var direction = vNorm(toPlayer)
            var speedNow = enemy.speed
            if enemy.guardBrokenTimer > 0 {
                enemy.guardBrokenTimer = max(0, enemy.guardBrokenTimer - dt)
            }
            if enemy.kind == .raccoon {
                // Gira LENTO hacia el pollo (1,4 rad/s): el pollo lo orbita
                // a 150 pt a ~1,5 rad/s, así que flanquearlo de cerca es
                // posible y de lejos no. La placa se dibuja donde mira.
                if distance > 4 {
                    let wanted = Double(atan2(direction.y, direction.x))
                    let turn = Balance.raccoonTurnRate * dt
                    enemy.facingAngle += clampD(angleDelta(enemy.facingAngle, wanted),
                                                -turn, turn)
                }
                if let plate = enemy.guardNode {
                    plate.isHidden = enemy.guardBrokenTimer > 0
                    let a = CGFloat(enemy.facingAngle)
                    plate.position = CGPoint(x: cos(a) * (enemy.radius + 5),
                                             y: sin(a) * (enemy.radius + 5))
                    plate.zRotation = a
                }
            }

            if enemy.stunTimer > 0 || enemy.rootTimer > 0 {
                enemy.stunTimer = max(0, enemy.stunTimer - dt)
                enemy.rootTimer = max(0, enemy.rootTimer - dt)
                speedNow = 0
            } else if enemy.slowTimer > 0 {
                enemy.slowTimer = max(0, enemy.slowTimer - dt)
                speedNow *= 0.55
            }
            if enemy.rangedTelegraph > 0 {
                speedNow = 0   // plantado apuntando; a4RangedBehavior manda
            } else if enemy.miniBoss != nil {
                speedNow = updateMiniBoss(enemy, dt: dt, direction: &direction,
                                          distance: distance)
                if enemy.dead { continue }
            } else {
                switch enemy.kind {
                case .bat:
                    if enemy.ranged {
                        // Cuervo/sombra armados: mantienen distancia y
                        // disparan; el picado melee es del murciélago común.
                        let perpendicular = CGPoint(x: -direction.y, y: direction.x)
                        let wave = CGFloat(sin(enemy.age * 6.5 + enemy.phase)) * 0.45
                        direction = vNorm(vAdd(direction, vScale(perpendicular, wave)))
                    } else if let special = commonSpecial(enemy, dt: dt,
                                                   direction: &direction,
                                                   distance: distance) {
                        speedNow = special
                    } else {
                        // Vuelo ondulado: perpendicular sinusoidal. El picado
                        // es el momento en que por fin va recto, y se lee.
                        let perpendicular = CGPoint(x: -direction.y, y: direction.x)
                        let wave = CGFloat(sin(enemy.age * 6.5 + enemy.phase)) * 0.85
                        direction = vNorm(vAdd(direction, vScale(perpendicular, wave)))
                    }
                case .fox:
                    // Zorro con rifle: dispara y mantiene distancia; el
                    // salto melee queda para el Zorro Alfa (mini-jefe).
                    if !enemy.ranged,
                       let special = commonSpecial(enemy, dt: dt,
                                                   direction: &direction,
                                                   distance: distance) {
                        speedNow = special
                    }
                case .rat:
                    // Media luna: cada rata apunta a un punto desplazado del
                    // pollo que se cierra a cero al llegar a 90 pt.
                    if enemy.flankOffset != 0 && distance > 90 {
                        let factor = clampF((distance - 90) / 110, 0, 1)
                        let perpendicular = CGPoint(x: -direction.y, y: direction.x)
                        let target = vAdd(targetPlayer, vScale(perpendicular,
                                                         enemy.flankOffset * factor))
                        let flanked = vNorm(vSub(target, enemy.position))
                        if vLength(flanked) > 0.1 { direction = flanked }
                    }
                    // Valor de manada: +12 % con 4 ratas cerca (ella incluida).
                    // Sin bonus de daño: el contacto ya escala con atacantes.
                    var nearby = 0
                    for other in enemies where !other.dead && other.kind == .rat {
                        if vDistSq(other.position, enemy.position) < 130 * 130 {
                            nearby += 1
                            if nearby >= 4 { break }
                        }
                    }
                    if nearby >= 4 { speedNow *= CGFloat(Balance.ratPackSpeedBonus) }
                case .raccoon:
                    break   // su juego es la placa, arriba y en applyDamage
                case .chef:
                    speedNow = updateChef(enemy, dt: dt, direction: &direction, distance: distance)
                }
            }

            // ¿En pantalla? Se sabe ANTES de gastar: fuera no hay steering
            // y la colisión va a 1 pasada (Alpha 3; en 2.2 los lejanos
            // pagaban todo y solo se ahorraban la animación).
            var rangedMoved = false
            if let rangedSpeed = a4RangedBehavior(enemy, dt: dt, direction: &direction, distance: distance, target: targetPlayer) {
                speedNow = rangedSpeed
                rangedMoved = true
            }
            enemy.onScreen = nearScreen(enemy.position, margin: 150)

            // Rodeo simple: si hay un sólido justo delante, se mezcla una
            // componente tangencial (lado fijo por enemigo, sin oscilar) y la
            // proyección de colisión hace el resto deslizando. Los murciélagos
            // vuelan POR ENCIMA del campo: ni cercas ni pajares los paran.
            // Cacheado 0,12 s y escalonado por id: el rodeo no necesita 60 Hz
            // (El Chef sí, que es uno y embiste).
            // En embestida no hay rodeo: línea recta telegrafiada y la
            // proyección de colisión lo para/desliza contra el granero, que
            // es justo lo que se le prometió al jugador con el tembleque.
            let chargingStraight = enemy.kind != .chef && enemy.chargeTimeLeft > 0
            // (3.1: también zorro/murciélago comunes, o el steering cacheado
            // curvaría la línea telegrafiada. El Chef sigue como estaba.)
            if enemy.kind != .bat && speedNow > 0 && enemy.onScreen && !chargingStraight
                && !rangedMoved {   // la retirada/strafe ranged no se cachea ni se curva
                if enemy.kind == .chef || enemy.miniBoss != nil {
                    direction = steeredDirection(from: enemy.position, direction: direction,
                                                 radius: enemy.radius, seed: enemy.id)
                } else {
                    enemy.steerTimer -= dt
                    if enemy.steerTimer <= 0 || vLength(enemy.steerCached) < 0.1 {
                        enemy.steerTimer = 0.12
                        enemy.steerCached = steeredDirection(
                            from: enemy.position, direction: direction,
                            radius: enemy.radius, seed: enemy.id)
                    }
                    direction = enemy.steerCached
                }
            }
            if distance > 6 || enemy.kind == .chef || enemy.miniBoss != nil {
                var moved = vAdd(enemy.position, vScale(direction, speedNow * CGFloat(dt)))
                if enemy.kind != .bat {
                    // El salto del zorro pasa POR ENCIMA de cercas y pajares;
                    // graneros, árboles y rocas sí lo paran, como se promete.
                    let leaping = enemy.kind == .fox && enemy.miniBoss == nil
                        && enemy.chargeTimeLeft > 0
                    moved = resolveCollision(moved, radius: enemy.radius * 0.9,
                                             passes: enemy.onScreen ? 2 : 1,
                                             leapOverLow: leaping)
                }
                enemy.position = moved
            }

            if !enemy.onScreen { continue }

            // Ciclo de 4 frames por distancia real, como el pollo. El arte
            // ya galopa con energía (y el murciélago trae su bob en el frame
            // 3), así que aquí no se suma squash ni balanceo fuerte encima:
            // solo una inclinación mínima y la altura de vuelo del murciélago.
            if enemy.kind == .bat {
                enemy.animPhase += dt * 1.9       // aleteo completo, cuerpo estable
                enemy.sprite.position.y = 9 + enemy.leapHeight
                enemy.sprite.zRotation = direction.x * 0.08
            } else {
                let travelled = vDist(enemy.position, positionBefore)
                enemy.animPhase += Double(travelled) / enemyStride(enemy.kind)
                enemy.sprite.position.y = enemy.leapHeight
                enemy.sprite.zRotation = enemy.kind == .raccoon ? 0
                    : CGFloat(sin(enemy.animPhase * Double.pi * 2.0)) * 0.03
            }
            var frame = cycleFrame(enemy.animPhase + enemy.phase * 0.13)
            if enemy.attackAnimTimer > 0 {
                enemy.attackAnimTimer = max(0, enemy.attackAnimTimer - dt)
                frame = 13
            } else if enemy.telegraphTimer > 0 || enemy.rangedTelegraph > 0 {
                frame = 12
            }
            if frame != enemy.animFrame {
                enemy.animFrame = frame
                if frame < enemy.frames.count { enemy.sprite.texture = enemy.frames[frame] }
            }
            enemy.facingSign = updatedFacing(enemy.facingSign, timer: &enemy.flipTimer,
                                             directionX: direction.x, dt: dt)
            enemy.sprite.xScale = enemy.baseScaleX * enemy.facingSign
            enemy.sprite.yScale = enemy.baseScaleY
            // La sombra encoge con la altura: eso es lo que vende el salto.
            enemy.shadowNode?.setScale(1.0 - min(0.38, abs(enemy.leapHeight) / 110.0))

            // Z cuantizada a medios puntos y solo si cambia: reordenar la
            // escena entera cada frame por un 0,01 no le sirve a nadie.
            let z = (depthZ(forY: enemy.position.y - enemy.radius) * 2).rounded() / 2
            if z != enemy.node.zPosition { applyEnemyDepth(enemy, z: z) }

            if enemy.hp != enemy.lastBarHP, let back = enemy.hpBack, let fill = enemy.hpFill {
                enemy.lastBarHP = enemy.hp
                let show = enemy.hp < enemy.maxHP
                back.isHidden = !show
                fill.isHidden = !show
                if show {
                    fill.size = CGSize(
                        width: max(0.5, enemy.hpBarWidth * CGFloat(clampD(enemy.hp / enemy.maxHP, 0, 1))),
                        height: fill.size.height)
                }
            }
        }
        rebuildEnemyGrid()
        separateEnemies()
        // La separación puede empujar a alguien dentro de una cerca: se
        // reproyecta SOLO a quien la separación movió (en 2.2, a toda la
        // horda terrestre en pantalla, dos pasadas, cada frame).
        for enemy in enemies
        where !enemy.dead && enemy.kind != .bat && enemy.onScreen && enemy.movedBySeparation {
            enemy.position = resolveCollision(enemy.position, radius: enemy.radius * 0.9)
        }
    }

    /// Tope de especiales comunes simultáneos según quién esté en pie.
    var specialCapTotal: Int {
        if let chef = boss, !chef.dead { return isBloodRun ? 3 : 2 }
        if activeMiniBoss != nil { return isBloodRun ? 5 : 3 }
        return Balance.specialMaxActive + (isBloodRun ? 2 : 0)
    }

    /// Salto del zorro y picado del murciélago (Alpha 3.1), con los campos
    /// de carga de siempre: esperar -> plantarse, temblar y pintar la marca
    /// en el suelo -> dirección BLOQUEADA antes de salir -> línea recta ->
    /// recuperación vendido. Devuelve la velocidad del frame si el especial
    /// manda, o nil si toca persecución normal. Sin dash todo se esquiva
    /// andando: 0,55 s de aviso son 125 pt de huida y el salto recorre 151
    /// en línea; quedarse quieto duele, dar dos pasos de lado no.
    func commonSpecial(_ enemy: Enemy, dt: Double,
                               direction: inout CGPoint,
                               distance: CGFloat) -> CGFloat? {
        let isFox = enemy.kind == .fox
        let telegraph = isFox ? Balance.foxLeapTelegraph : Balance.batDiveTelegraph
        let lockAt = isFox ? Balance.foxLeapLockAt : Balance.batDiveLockAt
        let chargeSpeed = isFox ? Balance.foxLeapSpeed : Balance.batDiveSpeed
        let chargeTime = isFox ? Balance.foxLeapTime : Balance.batDiveTime
        let damageMult = isFox ? Balance.foxLeapDamageMult : Balance.batDiveDamageMult

        if enemy.chargeTimeLeft > 0 {
            enemy.chargeTimeLeft -= dt
            direction = enemy.chargeDirection
            enemy.damageMultNow = damageMult
            let t = clampD(1.0 - enemy.chargeTimeLeft / chargeTime, 0, 1)
            // Zorro: parábola de salto. Murciélago: baja del hover al suelo.
            enemy.leapHeight = isFox ? CGFloat(4.0 * t * (1.0 - t)) * 38.0
                                     : CGFloat(22.0 * (1.0 - t) - 6.0 * t)
            if enemy.chargeTimeLeft <= 0 {
                enemy.recoverTimer = isFox ? Balance.foxLeapRecovery
                                           : Balance.batDiveRecovery
                enemy.damageMultNow = 1.0
                enemy.leapHeight = 0
                enemy.steerTimer = 0   // nada de rodeo rancio tras la recta
            }
            return chargeSpeed
        }
        if enemy.telegraphTimer > 0 {
            enemy.telegraphTimer -= dt
            if !enemy.specialLocked {
                enemy.chargeDirection = direction   // aún te sigue con la mirada
                if enemy.telegraphTimer <= lockAt {
                    enemy.specialLocked = true       // y aquí se compromete
                }
            }
            enemy.sprite.position.x = randF(-3, 3)
            enemy.leapHeight = isFox ? -4 : 22       // agachado / hover alto
            showTelegraphMark(enemy, length: chargeSpeed * CGFloat(chargeTime))
            if enemy.telegraphTimer <= 0 {
                enemy.sprite.position.x = 0
                enemy.specialLocked = false
                enemy.telegraphMark?.isHidden = true
                enemy.chargeTimeLeft = chargeTime
                let cooldown = isFox
                    ? Double.random(in: Balance.foxLeapCooldown)
                    : Double.random(in: Balance.batDiveCooldown)
                enemy.chargeTimer = isBloodRun ? cooldown * 0.8 : cooldown
                sound.play(isFox ? "pop" : "feather", minInterval: 0.18, volume: 0.75)
            }
            return 0
        }
        if enemy.recoverTimer > 0 {
            enemy.recoverTimer -= dt
            if !isFox {
                // Se pasó de largo y tarda en volver: zigzag amplio.
                let perpendicular = CGPoint(x: -direction.y, y: direction.x)
                let wave = CGFloat(sin(enemy.age * 5.0 + enemy.phase)) * 1.1
                direction = vNorm(vAdd(direction, vScale(perpendicular, wave)))
            }
            return enemy.speed * (isFox ? 0.45 : 0.5)
        }

        enemy.chargeTimer -= dt
        if enemy.chargeTimer > 0 { return nil }
        let from = isFox ? (isBloodRun ? 90.0 : Balance.foxLeapFrom)
                         : (isBloodRun ? 150.0 : Balance.batDiveFrom)
        let minRange = isFox ? Balance.foxLeapMinRange : Balance.batDiveMinRange
        let maxRange = isFox ? Balance.foxLeapMaxRange : Balance.batDiveMaxRange
        // La primera carta y la segunda arma llegan antes que el primer
        // salto, y un telégrafo fuera de pantalla es un golpe sin aviso.
        if elapsed < from || distance < minRange || distance > maxRange
            || (isFox && enemy.age < 2.5)
            || !nearScreen(enemy.position, margin: 60) {
            return nil
        }
        let perKind = Balance.specialMaxPerKind + (isBloodRun ? 1 : 0)
        let mine = isFox ? foxSpecialsActive : batSpecialsActive
        if specialsActive >= specialCapTotal || mine >= perKind
            || specialTokenTimer > 0 {
            // Sin hueco no se quema el cooldown entero: reintento corto y
            // escalonado por id, para que no salgan todos en el mismo frame.
            enemy.chargeTimer = 0.30 + Double(enemy.id % 5) * 0.07
            return nil
        }
        if isFox {
            // Línea más o menos libre: con un granero en medio no salta
            // (cercas y pajares no bloquean proyectiles, y los salta).
            for fraction in [CGFloat(0.35), CGFloat(0.65), CGFloat(0.95)] {
                let probe = vAdd(enemy.position,
                                 vScale(direction, chargeSpeed * CGFloat(chargeTime) * fraction))
                if isInsideProjectileBlocker(probe) {
                    enemy.chargeTimer = 0.6
                    return nil
                }
            }
        }
        enemy.telegraphTimer = telegraph
        enemy.specialLocked = false
        enemy.chargeDirection = direction
        specialTokenTimer = isBloodRun ? 0.50 : Balance.specialTokenInterval
        specialsActive += 1
        if isFox { foxSpecialsActive += 1 } else { batSpecialsActive += 1 }
        showTelegraphMark(enemy, length: chargeSpeed * CGFloat(chargeTime))
        sound.play("crit", minInterval: 0.25, volume: 0.45)   // aviso, no cuerno de jefe
        return 0
    }

    /// Marca en el suelo en la dirección del especial: UN sprite suave por
    /// enemigo, creado perezosamente y reutilizado, en la capa de sombras.
    /// Sin marca no hay justicia que valga; con nodos nuevos por salto, lag.
    func showTelegraphMark(_ enemy: Enemy, length: CGFloat) {
        let mark: SKSpriteNode
        if let existing = enemy.telegraphMark {
            mark = existing
        } else {
            mark = fxSprite(softDiscTexture(), width: length, height: 40,
                            color: Palette.red, alpha: 0.36)
            mark.anchorPoint = CGPoint(x: 0.06, y: 0.5)
            enemy.node.addChild(mark)
            enemy.telegraphMark = mark
            applyEnemyDepth(enemy, z: enemy.node.zPosition)
        }
        mark.isHidden = false
        mark.zRotation = atan2(enemy.chargeDirection.y, enemy.chargeDirection.x)
    }

    /// El Chef: persigue, cada ~6 s se planta, tiembla y embiste en línea
    /// recta (esquivable), y de vez en cuando suelta ratas de la cocina.
    func updateChef(_ chef: Enemy, dt: Double,
                            direction: inout CGPoint, distance: CGFloat) -> CGFloat {
        chef.sprite.zRotation = CGFloat(sin(chef.age * 7.0)) * 0.05
        if chef.rangedTelegraph > 0 { return 0 }   // apuntando el cuchillo

        // Enojo al 35 %: más rápido, pega 36 y embiste más seguido.
        if !chef.enraged && chef.hp < chef.maxHP * 0.35 {
            chef.enraged = true
            chef.damage = isBloodRun ? Balance.lunaBossEnragedDamage : Balance.bossEnragedDamage
            chef.chargeTimer = min(chef.chargeTimer, 2.0)
            showBanner("¡EL CHEF SE ENOJA!", sub: "La sopa se le está quemando...",
                       color: Palette.red)
            sound.play("horn", minInterval: 0)
            shake(6)
        }
        chef.summonTimer -= dt
        if chef.summonTimer <= 0 {
            let kitchen = isBloodRun ? 6 : 5       // Luna: 6 ratas cada 10 s
            chef.summonTimer = isBloodRun ? 10.0 : 12.0
            if enemies.count + spawnQueue.count < Balance.maxEnemies - kitchen {
                for i in 0..<kitchen {
                    let angle = CGFloat(i) / CGFloat(kitchen) * CGFloat.pi * 2
                    // XP 0 y sin élites: nada de farmear la pelea final.
                    spawnQueue.append(PendingSpawn(kind: .rat, position: CGPoint(
                        x: chef.position.x + cos(angle) * 90,
                        y: chef.position.y + sin(angle) * 90),
                        xpOverride: 0, allowElite: false))
                }
                showBanner("¡RATAS DE COCINA!", sub: "", color: Palette.red)
            }
        }

        if chef.chargeTimeLeft > 0 {
            chef.chargeTimeLeft -= dt
            direction = chef.chargeDirection
            return 380   // telegrafía 0,65 s intacta: sin dash hay que poder salir andando
        }
        if chef.telegraphTimer > 0 {
            chef.telegraphTimer -= dt
            // Tiembla antes de embestir: aviso claro para apartarse.
            chef.sprite.position.x = randF(-3, 3)
            if chef.telegraphTimer <= 0 {
                chef.sprite.position.x = 0
                chef.chargeDirection = direction
                chef.chargeTimeLeft = 0.72
                chef.chargeTimer = chef.enraged ? Double.random(in: 4.0...5.5)
                                                : Double.random(in: 5.0...7.0)
                sound.play("horn", minInterval: 0.4, volume: 0.7)
            }
            return 0
        }
        chef.chargeTimer -= dt
        if chef.chargeTimer <= 0 && distance > 130 && distance < 560 {
            chef.telegraphTimer = 0.65
            return 0
        }
        return chef.enraged ? chef.speed * 1.3 : chef.speed
    }

    /// Mini-jefes: temporizadores claros, sin máquina de estados frágil.
    /// Cada uno reusa los campos de carga del Chef y devuelve su velocidad
    /// de este frame, igual que updateChef. Todo telegrafiado y esquivable
    /// ANDANDO (ya no hay dash).
    func updateMiniBoss(_ enemy: Enemy, dt: Double,
                                direction: inout CGPoint, distance: CGFloat) -> CGFloat {
        guard let kind = enemy.miniBoss else { return enemy.speed }
        switch kind {
        case .zorroAlfa:
            // Cada 6 s, a 150-520 pt: tiembla 0,5 s y embiste a 380.
            return chargeBehaviour(enemy, dt: dt, direction: &direction,
                                   distance: distance, every: 6.0, telegraph: 0.5,
                                   chargeSpeed: 380, chargeTime: 0.55,
                                   minRange: 150, maxRange: 520)
        case .murcielagoMayor:
            // Adds al 66 % y al 33 %: 4 murciélagos con XP 0 (y sin élites).
            let stage = enemy.hp <= enemy.maxHP * 0.33 ? 2
                : (enemy.hp <= enemy.maxHP * 0.66 ? 1 : 0)
            if stage > enemy.addsStage {
                enemy.addsStage = stage
                for i in 0..<4 where enemies.count + spawnQueue.count < Balance.maxEnemies {
                    let angle = CGFloat(i) / 4.0 * CGFloat.pi * 2 + 0.6
                    spawnQueue.append(PendingSpawn(kind: .bat, position: CGPoint(
                        x: enemy.position.x + cos(angle) * 80,
                        y: enemy.position.y + sin(angle) * 80),
                        xpOverride: 0, allowElite: false))
                }
                sound.play("horn", minInterval: 0.3, volume: 0.7)
            }
            if enemy.chargeTimeLeft > 0 || enemy.telegraphTimer > 0
                || (enemy.chargeTimer <= dt && distance > 140 && distance < 560) {
                return chargeBehaviour(enemy, dt: dt, direction: &direction,
                                       distance: distance, every: 7.0, telegraph: 0.45,
                                       chargeSpeed: 420, chargeTime: 0.5,
                                       minRange: 140, maxRange: 560)
            }
            enemy.chargeTimer -= dt
            // Zigzag amplio, volando sobre todo (kind .bat: sin colisión).
            let perpendicular = CGPoint(x: -direction.y, y: direction.x)
            let wave = CGFloat(sin(enemy.age * 4.5 + enemy.phase)) * 1.05
            direction = vNorm(vAdd(direction, vScale(perpendicular, wave)))
            return enemy.speed
        case .mapacheBlindado:
            if !enemy.enraged && enemy.hp <= enemy.maxHP * 0.5 {
                enemy.enraged = true
                enemy.speed = 115
                enemy.damage = 34 * (isBloodRun ? Balance.lunaMiniBossDamageMult : 1.0)
                enemy.stompTimer = 2.5
                showBanner("¡EL MAPACHE SE ENOJA!",
                           sub: "Cuidado con el pisotón: sal del anillo rojo.",
                           color: Palette.red)
                sound.play("horn", minInterval: 0)
                shake(6)
            }
            if enemy.stompTelegraph > 0 {
                enemy.stompTelegraph -= dt
                enemy.sprite.position.x = randF(-3, 3)
                if enemy.stompTelegraph <= 0 {
                    enemy.sprite.position.x = 0
                    enemy.stompRing?.removeFromParent()
                    enemy.stompRing = nil
                    enemy.stompTimer = 8.0
                    spawnRing(at: enemy.position, radius: 170, color: Palette.red,
                              duration: 0.4, lineWidth: 9, fillAlpha: 0.20)
                    sound.play("explosion", minInterval: 0.1, volume: 0.9)
                    shake(8)
                    // 18 si sigues dentro de 170 pt al caer: 0,7 s de aviso
                    // dan para salir andando desde el centro del anillo.
                    if vDist(enemy.position, playerNode.position) < 170 {
                        hurtPlayer(18)
                    }
                }
                return 0   // plantado mientras avisa: el anillo no te persigue
            }
            if enemy.enraged {
                enemy.stompTimer -= dt
                if enemy.stompTimer <= 0 && distance < 220 {
                    enemy.stompTelegraph = 0.7
                    let ring = SKShapeNode(circleOfRadius: 170)
                    ring.fillColor = SKColor(red: 0.90, green: 0.20, blue: 0.15, alpha: 0.16)
                    ring.strokeColor = Palette.red
                    ring.lineWidth = 3
                    ring.position = enemy.position
                    ring.zPosition = 10
                    worldNode.addChild(ring)
                    enemy.stompRing = ring
                    sound.play("horn", minInterval: 0.2, volume: 0.7)
                    return 0
                }
            }
            return enemy.speed
        }
    }

    /// Embestida/picado compartidos (Zorro Alfa y Murciélago Mayor), con
    /// los mismos campos que El Chef: esperar -> temblar -> línea recta.
    func chargeBehaviour(_ enemy: Enemy, dt: Double,
                                 direction: inout CGPoint, distance: CGFloat,
                                 every: Double, telegraph: Double,
                                 chargeSpeed: CGFloat, chargeTime: Double,
                                 minRange: CGFloat, maxRange: CGFloat) -> CGFloat {
        if enemy.chargeTimeLeft > 0 {
            enemy.chargeTimeLeft -= dt
            direction = enemy.chargeDirection
            return chargeSpeed
        }
        if enemy.telegraphTimer > 0 {
            enemy.telegraphTimer -= dt
            enemy.sprite.position.x = randF(-3, 3)
            if enemy.telegraphTimer <= 0 {
                enemy.sprite.position.x = 0
                enemy.chargeDirection = direction
                enemy.chargeTimeLeft = chargeTime
                enemy.chargeTimer = every
                sound.play("horn", minInterval: 0.3, volume: 0.7)
            }
            return 0
        }
        enemy.chargeTimer -= dt
        if enemy.chargeTimer <= 0 && distance > minRange && distance < maxRange {
            enemy.telegraphTimer = telegraph
            return 0
        }
        return enemy.speed
    }

    /// Daño directo al pollo (pisotón): respeta estrella, i-frames, escudo
    /// y cáscara, como el contacto, sin duplicar la horda entera.
    func hurtPlayer(_ raw: Double) {
        if state != .playing || starTimer > 0 || invulnTimer > 0 || a4P1Down { return }
        if shieldCharges > 0 {
            shieldCharges -= 1
            invulnTimer = 0.8
            sound.play("escudo", minInterval: 0.1)
            spawnDamageNumber(at: vAdd(playerNode.position, CGPoint(x: 0, y: 50)),
                              text: "¡BLOQUEADO!",
                              color: SKColor(red: 0.65, green: 0.90, blue: 1.0, alpha: 1.0),
                              big: true)
            return
        }
        let dealt = a51DamageAfterArmor(raw: raw, armor: armorPoints)
        hp -= dealt
        invulnTimer = contactIFramesNow
        playerFlashTimer = 0.16
        sound.play("hurt", minInterval: 0.1)
        softHaptic("danio", intensity: 0.45)
        spawnDamageNumber(at: vAdd(playerNode.position, CGPoint(x: 0, y: 42)),
                          text: "-\(Int(dealt.rounded()))", color: Palette.red, big: true)
        if hp <= 0 {
            hp = 0
            a4PlayerDown(1)
        }
    }

    /// Separación por rejilla (Alpha 2.2): antes O(n²) — 7.140 pares con
    /// n=120 cada frame—; ahora cada bicho solo mira su celda de 110 pt y las
    /// vecinas, que es donde puede estar alguien a menos de ~66 pt.
    func separateEnemies() {
        for enemy in enemies { enemy.movedBySeparation = false }
        for a in enemies where !a.dead {
            if a.chargeTimeLeft > 0 && a.miniBoss == nil && a.kind != .chef { continue }
            forEachEnemy(near: a.position, radius: 80) { b in
                if b.id <= a.id { return true }
                if b.chargeTimeLeft > 0 && b.miniBoss == nil && b.kind != .chef {
                    return true   // en el aire no lo empuja la horda
                }
                let minDistance = (a.radius + b.radius) * 0.82
                let delta = vSub(b.position, a.position)
                let distSq = delta.x * delta.x + delta.y * delta.y
                if distSq >= minDistance * minDistance || distSq < 0.01 { return true }
                let distance = sqrt(distSq)
                let push = vScale(vNorm(delta), (minDistance - distance) * 0.5)
                if a.kind == .chef || a.miniBoss != nil {
                    b.position = vAdd(b.position, vScale(push, 2))
                    b.movedBySeparation = true
                } else if b.kind == .chef || b.miniBoss != nil {
                    a.position = vSub(a.position, vScale(push, 2))
                    a.movedBySeparation = true
                } else {
                    a.position = vSub(a.position, push)
                    b.position = vAdd(b.position, push)
                    a.movedBySeparation = true
                    b.movedBySeparation = true
                }
                return true
            }
        }
    }

    func updateContactDamage() {
        if invulnTimer > 0 || starTimer > 0 || a4P1Down { return }
        var worst: Enemy? = nil
        var attackers = 0
        for enemy in enemies where !enemy.dead {
            let reach = enemy.radius + Balance.playerRadius
            if vDistSq(enemy.position, playerNode.position) < reach * reach {
                attackers += 1
                // El peor es el de AHORA: un zorro en el aire pega x1,25.
                if worst == nil
                    || enemy.damage * enemy.damageMultNow
                        > (worst.map { $0.damage * $0.damageMultNow } ?? 0) {
                    worst = enemy
                }
            }
        }
        guard let attacker = worst else { return }

        if shieldCharges > 0 {
            shieldCharges -= 1
            invulnTimer = 0.8
            sound.play("escudo", minInterval: 0.1)
            throttledHaptic(lightHaptic)
            spawnRing(at: playerNode.position, radius: 72,
                      color: SKColor(red: 0.55, green: 0.85, blue: 1.0, alpha: 1.0),
                      duration: 0.35, lineWidth: 5, fillAlpha: 0.12)
            spawnDamageNumber(at: vAdd(playerNode.position, CGPoint(x: 0, y: 50)),
                              text: shieldCharges > 0 ? "¡BLOQUEADO!" : "¡ESCUDO ROTO!",
                              color: SKColor(red: 0.65, green: 0.90, blue: 1.0, alpha: 1.0), big: true)
            for enemy in enemies where !enemy.dead && enemy.kind != .chef {
                if vDistSq(enemy.position, playerNode.position) < 130 * 130 {
                    enemy.knockback = vAdd(enemy.knockback,
                        vScale(vNorm(vSub(enemy.position, playerNode.position)),
                               240 * knockbackMass(enemy)))
                }
            }
            return
        }

        // Alpha 3: el golpe es el del peor, pero cada atacante extra suma
        // 18 % (tope x1,75). En 2.2 te tocaran 1 o 40 era el mismo mordisco
        // cada 0,70 s: quieto rodeado se aguantaba ~11 s. Ahora ~1,6 s.
        let extra = isBloodRun ? Balance.lunaContactExtraAttacker
                               : Balance.contactExtraAttacker
        let cap = isBloodRun ? Balance.lunaContactFactorCap : Balance.contactFactorCap
        let factor = min(cap, 1.0 + extra * Double(max(0, attackers - 1)))
        let dealt = a51DamageAfterArmor(
            raw: attacker.damage * attacker.damageMultNow * factor,
            armor: armorPoints)
        hp -= dealt
        invulnTimer = contactIFramesNow
        playerFlashTimer = 0.16
        sound.play("hurt", minInterval: 0.1)
        softHaptic("danio", intensity: 0.45)
        shake(attacker.kind == .chef ? 9 : 5)
        spawnDamageNumber(at: vAdd(playerNode.position, CGPoint(x: 0, y: 42)),
                          text: "-\(Int(dealt.rounded()))", color: Palette.red, big: true)

        // El golpe aparta un poco a los que te están mordiendo: aire para
        // salir, no una escoba (95 en 100 pt; era 190 en 120). Los jefes
        // pesan lo que pesan: el Mapache Blindado ni se entera.
        let knockRadius = Balance.contactKnockRadius
        for enemy in enemies where !enemy.dead && enemy.kind != .chef {
            if vDistSq(enemy.position, playerNode.position) < knockRadius * knockRadius {
                let away = vNorm(vSub(enemy.position, playerNode.position))
                enemy.knockback = vAdd(enemy.knockback,
                                       vScale(away, Balance.contactKnockback * knockbackMass(enemy)))
            }
        }

        if hp <= 0 {
            hp = 0
            a4PlayerDown(1)
        }
    }

    // MARK: Daño y efectos

    func nearestEnemies(to point: CGPoint, maxDistance: CGFloat,
                                count: Int, excludingID: Int = -1,
                                minDistance: CGFloat = 0) -> [Enemy] {
        // Selección parcial (Alpha 3): en 2.2 esto ordenaba hasta ~80
        // enemigos aunque se pidiera UNO, y se llama 30-40 veces/s (minigun,
        // overlay del arma, rebotes...). Aquí se guardan solo los `count`
        // mejores, ya ordenados por inserción; con count=1 es un mínimo lineal.
        if count <= 0 { return [] }
        let limitSq = maxDistance * maxDistance
        var best: [(enemy: Enemy, distSq: CGFloat)] = []
        best.reserveCapacity(count)
        for enemy in enemies where !enemy.dead && enemy.id != excludingID {
            let d = vDistSq(enemy.position, point)
            if d > limitSq || d < minDistance * minDistance { continue }
            if best.count == count, let worst = best.last, d >= worst.distSq { continue }
            var index = best.count
            while index > 0 && best[index - 1].distSq > d { index -= 1 }
            best.insert((enemy, d), at: index)
            if best.count > count { best.removeLast() }
        }
        return best.map { $0.enemy }
    }

    /// Cuánto de un empujón recibe cada quien. Mapache Blindado 0,05
    /// (inmune en la práctica), Zorro Alfa y Murciélago Mayor 0,15.
    func knockbackMass(_ enemy: Enemy) -> CGFloat {
        if enemy.kind == .chef { return 0.06 }
        if let mini = enemy.miniBoss { return mini == .mapacheBlindado ? 0.05 : 0.15 }
        if enemy.kind == .raccoon { return 0.35 }
        return enemy.elite ? 0.4 : 1.0
    }

    /// `source`/`area` (Alpha 3.1) existen por la placa del mapache: sin
    /// saber de dónde viene el golpe no hay frontal que valga. Sin origen
    /// (bomba, smoke) no hay reducción, a propósito.
    func applyDamage(_ enemy: Enemy, _ amount: Double,
                             knockback: CGPoint = CGPoint.zero, canCrit: Bool = true,
                             numbers: NumberPolicy = .normal,
                             source: CGPoint? = nil, area: Bool = false) {
        if enemy.dead { return }
        var dealt = amount * (1.0 + Double(a4Evolved.count) * 0.03) * Double.random(in: 0.92...1.10)
        var knock = knockback
        var wasFrontal = false
        if enemy.kind == .raccoon, let source = source,
           enemy.guardBrokenTimer <= 0 {
            let blindado = enemy.miniBoss == .mapacheBlindado
            let toSource = vSub(source, enemy.position)
            if vLength(toSource) > 1 {
                let incoming = Double(atan2(toSource.y, toSource.x))
                let degrees = abs(angleDelta(enemy.facingAngle, incoming))
                    * 180.0 / Double.pi
                let arc = blindado ? 60.0 : Balance.raccoonFrontArc
                if degrees <= arc {
                    // De frente: el directo casi rebota, el área le entra
                    // por los lados. Y la placa ACUMULA lo mitigado.
                    wasFrontal = true
                    let mult = area
                        ? (blindado ? 0.75 : Balance.raccoonFrontAreaMult)
                        : (blindado ? 0.45 : Balance.raccoonFrontDirectMult)
                    enemy.guardAbsorbed += dealt * (1.0 - mult)
                    dealt *= mult
                    knock = vScale(knock, 0.10)
                    let fraction = (blindado ? 0.30 : Balance.raccoonGuardFraction)
                        / Double(1 << min(enemy.guardBreaks, 4))
                    if enemy.guardAbsorbed >= enemy.maxHP * fraction {
                        // Insistir también funciona: placa al suelo unos
                        // segundos y luego vuelve a la mitad de aguante.
                        enemy.guardAbsorbed = 0
                        enemy.guardBreaks += 1
                        enemy.guardBrokenTimer = blindado
                            ? 4.0 : Balance.raccoonGuardBreakTime
                        enemy.guardNode?.isHidden = true
                        sound.play("escudo", minInterval: 0.1)
                        spawnSpark(at: enemy.position)
                        if blindado {
                            floatingTextAt(enemy.position, "¡PLACA ROTA!")
                        }
                    } else if !area {
                        sound.play("escudo", minInterval: 0.30, volume: 0.5)
                    }
                } else if degrees > 125 {
                    dealt *= Balance.raccoonBackMult   // por la espalda duele
                }
            }
        }
        let isCrit = canCrit && chance(critChance)
        if isCrit {
            dealt *= 2.0
            sound.play("crit", minInterval: 0.15, volume: 0.8)
        }
        enemy.hp -= dealt
        // El blanco solo se escribe al ENCENDER el destello: el tornado pega
        // al mismo bicho varias veces por segundo y reescribir color/blend
        // de un sprite ya blanco es trabajo de SpriteKit para nada.
        if enemy.flashTimer <= 0 {
            enemy.sprite.color = SKColor.white
            enemy.sprite.colorBlendFactor = 0.85
        }
        enemy.flashTimer = 0.08

        enemy.knockback = vAdd(enemy.knockback, vScale(knock, knockbackMass(enemy)))

        // Política por arma (Alpha 3): tornado no escribe, minigun solo
        // críticos. El Chef y los élites saltan el presupuesto (quieres ver
        // ese número), pero no el tope duro. Mini-jefes incluidos.
        let important = enemy.kind == .chef || enemy.elite || enemy.miniBoss != nil
        // La política manda también sobre jefes: si no, el tornado escribía
        // 12 números/s sobre El Chef y la minigun uno por bala.
        let wantsNumber = legacyPerfMode || numbers == .normal
            || (numbers == .critOnly && isCrit)
        // Presupuesto ANTES de interpolar el texto: en la horda casi todos
        // los golpes normales se quedan sin número, y fabricar el string
        // para tirarlo era allocation por golpe.
        if wantsNumber && damageNumberAllowed(big: isCrit, priority: important) {
            spawnDamageNumber(
                at: CGPoint(x: enemy.position.x + randF(-12, 12),
                            y: enemy.position.y + enemy.radius + 16),
                text: isCrit ? "\(Int(dealt.rounded()))!" : "\(Int(dealt.rounded()))",
                // Número cian = pegó en la placa. Sin esto, parece un bug.
                color: wasFrontal ? Palette.xpCyan
                    : (isCrit ? Palette.gold : Palette.cream),
                big: isCrit, priority: important)
        }

        if enemy.hp <= 0 {
            enemy.dead = true
        }
    }

    /// ¿Cabe un número más? Sin efectos: el token se gasta solo si nace.
    func damageNumberAllowed(big: Bool, priority: Bool) -> Bool {
        if legacyPerfMode {
            if damageNumbersAlive > 24 && !big { return false }
            return damageNumbersAlive <= 38
        }
        if damageNumbersAlive >= Perf.damageNumbersTotal { return false }
        if !big && !priority {
            if qualityLevel >= 1 { return false }
            if normalDamageNumbersAlive >= Perf.damageNumbersNormal { return false }
            if damageNumberTokens < 1 { return false }
        }
        return true
    }

    func spawnDamageNumber(at position: CGPoint, text: String,
                                   color: SKColor, big: Bool,
                                   priority: Bool = false) {
        // Presupuesto de verdad (Alpha 3). En 2.2 el tope (24/38, vida
        // 0,62 s) permitía ~39 nacimientos/s + ráfagas, y cada nacimiento
        // re-rasteriza texto en la fase de render aunque la etiqueta sea
        // reciclada: una explosión en la horda era un pico de frame clásico.
        // Ahora: 12 normales / 20 totales y token bucket de ~16/s. Críticos,
        // jefes/élites y textos de pickup (big/priority) saltan el bucket,
        // no el tope duro. Calidad 1+: solo esos.
        if !nearScreen(position, margin: 40) { return }
        if !damageNumberAllowed(big: big, priority: priority) { return }
        let normal = !big && !priority
        if normal && !legacyPerfMode { damageNumberTokens -= 1 }
        damageNumbersAlive += 1
        if normal { normalDamageNumbersAlive += 1 }
        let label: SKLabelNode
        if let pooled = big ? damageLabelPoolBig.popLast() : damageLabelPool.popLast() {
            label = pooled
            label.removeAllActions()
            label.text = text
            // Solo si de verdad cambia: los pools ya vienen a su tamaño.
            let wanted = resolvedFontSize(big ? 23 : 17, font: Fonts.heavy)
            if label.fontSize != wanted { label.fontSize = wanted }
            label.fontColor = color
            label.alpha = 1
            label.setScale(1)
        } else {
            label = makeLabel(text, size: big ? 23 : 17, color: color)
        }
        place(label, at: position)
        label.zPosition = 80
        worldNode.addChild(label)
        let rise = SKAction.moveBy(x: randF(-10, 10), y: 46, duration: 0.62)
        rise.timingMode = .easeOut
        label.run(SKAction.sequence([
            SKAction.group([
                rise,
                SKAction.sequence([
                    SKAction.wait(forDuration: 0.34),
                    SKAction.fadeOut(withDuration: 0.28)
                ])
            ]),
            SKAction.removeFromParent()
        ])) { [weak self] in
            guard let self = self else { return }
            self.damageNumbersAlive = max(0, self.damageNumbersAlive - 1)
            if normal {
                self.normalDamageNumbersAlive = max(0, self.normalDamageNumbersAlive - 1)
            }
            if big {
                if self.damageLabelPoolBig.count < 20 { self.damageLabelPoolBig.append(label) }
            } else if self.damageLabelPool.count < 20 {
                self.damageLabelPool.append(label)
            }
        }
    }

    func spawnRing(at position: CGPoint, radius: CGFloat, color: SKColor,
                           duration: Double = 0.35, lineWidth: CGFloat = 6,
                           fillAlpha: CGFloat = 0.0) {
        if !nearScreen(position, margin: radius) { return }
        // Tope propio (Alpha 3): en 2.2 los anillos no pasaban por ningún
        // presupuesto y una cadena de explosiones apilaba discos enormes.
        if !legacyPerfMode && ringsAlive >= Perf.ringCap { return }
        ringsAlive += 1
        let group = SKNode()
        group.position = position
        group.zPosition = 60
        // Disco solo si aporta: en calidad mínima fuera, y en anillos
        // grandes (cacareo, bomba) a la mitad, que es overdraw @3x puro.
        let discAlpha = (qualityLevel >= 2 && !legacyPerfMode) ? 0
            : (radius > 200 ? fillAlpha * 0.5 : fillAlpha)
        if discAlpha > 0 {
            let disc = fxSprite(softDiscTexture(), width: radius * 2, height: radius * 2,
                                color: color, alpha: min(1, discAlpha * 2.2))
            group.addChild(disc)
        }
        // El grosor pedido se respeta escalando la textura de anillo: un
        // anillo de bomba no sale como una rosquilla.
        let ring = fxSprite(ringTexture(thin: radius > 240 || lineWidth <= 4),
                            width: radius * 2, height: radius * 2,
                            color: color)
        ring.zPosition = 1
        group.addChild(ring)
        group.setScale(0.12)
        worldNode.addChild(group)
        let grow = SKAction.scale(to: 1.0, duration: duration)
        grow.timingMode = .easeOut
        group.run(SKAction.sequence([
            SKAction.group([grow, SKAction.fadeOut(withDuration: duration)]),
            SKAction.removeFromParent()
        ])) { [weak self] in
            guard let self = self else { return }
            self.ringsAlive = max(0, self.ringsAlive - 1)
        }
    }

    func burstFeathers(at position: CGPoint, count: Int, spread: CGFloat = 90) {
        if !nearScreen(position) || !claimFX(count) { return }
        for _ in 0..<count {
            let feather = makeSprite("feather", size: randF(15, 24))
            feather.position = position
            feather.zPosition = 70
            feather.zRotation = randF(0, CGFloat.pi * 2)
            worldNode.addChild(feather)
            let angle = randF(0, CGFloat.pi * 2)
            let distance = randF(spread * 0.35, spread)
            let fly = SKAction.moveBy(x: cos(angle) * distance,
                                      y: sin(angle) * distance + 24,
                                      duration: Double.random(in: 0.45...0.8))
            fly.timingMode = .easeOut
            feather.run(SKAction.sequence([
                SKAction.group([
                    fly,
                    SKAction.rotate(byAngle: randF(-5, 5), duration: 0.7),
                    SKAction.sequence([
                        SKAction.wait(forDuration: 0.3),
                        SKAction.fadeOut(withDuration: 0.4)
                    ])
                ]),
                SKAction.removeFromParent()
            ])) { [weak self] in self?.releaseFX() }
        }
    }

    // MARK: Las 6 armas

    func updateWeapons(dt: Double) {
        for id in allWeaponIDs {
            cooldowns[id] = max(-1.0, (cooldowns[id] ?? 0) - dt * hasteMult * (a4Evolved.contains(id) ? 1.22 : 1.0))
        }
        if weaponLevel(.escopeta) > 0 { updateShotgun() }
        if weaponLevel(.rifle) > 0 { updateRifle() }
        if weaponLevel(.minigun) > 0 { updateMinigun() }
        if weaponLevel(.lanzahuevos) > 0 { updateLauncher() }
        if weaponLevel(.picotazo) > 0 { updatePeck() }
        if weaponLevel(.huevos) > 0 { updateEggs() }
        if weaponLevel(.plumas) > 0 { updateFeathers() }
        if weaponLevel(.cacareo) > 0 { updateCluck() }
        updateChicks(dt: dt)
        updateTornados(dt: dt)
        a4UpdateNewWeapons(dt: dt)
    }

    func ready(_ id: WeaponID) -> Bool { (cooldowns[id] ?? 0) <= 0 }

    // 1) Picotazo Relámpago: al más cercano en rango, con arco de picotazo.
    func updatePeck() {
        let level = weaponLevel(.picotazo)
        if !ready(.picotazo) { return }
        let range = CGFloat(tableValue(Balance.peckRange, level))
        let targets = nearestEnemies(to: playerNode.position, maxDistance: range,
                                     count: tableInt(Balance.peckTargets, level))
        if targets.isEmpty {
            // Sin enemigos a pico: si hay un pajar pegado, se pica el pajar.
            if let hay = nearestHay(to: playerNode.position, maxDistance: range) {
                cooldowns[.picotazo] = tableValue(Balance.peckCooldown, level)
                sound.play("peck", minInterval: 0.09, varyPitch: true)
                let direction = vNorm(vSub(hay.center, playerNode.position))
                peckLunge = vScale(direction, 13)
                if abs(direction.x) > 0.15 && !isMoving { facing = direction.x > 0 ? 1 : -1 }
                damageHay(hay, tableValue(Balance.peckDamage, level))
                return
            }
            cooldowns[.picotazo] = 0.07    // reintenta enseguida, sin gastar el ciclo
            return
        }
        cooldowns[.picotazo] = tableValue(Balance.peckCooldown, level)
        sound.play("peck", minInterval: 0.09, varyPitch: true)

        for (index, target) in targets.enumerated() {
            let direction = vNorm(vSub(target.position, playerNode.position))
            if index == 0 {
                peckLunge = vScale(direction, 13)
                if abs(direction.x) > 0.15 && !isMoving {
                    facing = direction.x > 0 ? 1 : -1
                }
            }
            // Arco de picotazo sobre el enemigo (sprite cacheado, no un
            // CGPath nuevo por picotazo).
            let slash = fxSprite(slashTexture(), width: 84, height: 84,
                                 color: Palette.cream)
            slash.position = target.position
            slash.zPosition = 65
            slash.zRotation = atan2(direction.y, direction.x) + 0.7
            worldNode.addChild(slash)
            slash.run(SKAction.sequence([
                SKAction.group([
                    SKAction.rotate(byAngle: -1.4, duration: 0.16),
                    SKAction.fadeOut(withDuration: 0.18)
                ]),
                SKAction.removeFromParent()
            ]))
            applyDamage(target, tableValue(Balance.peckDamage, level),
                        knockback: vScale(direction, Balance.peckKnock),
                        source: playerNode.position)
        }
    }

    // 2) Huevos Explosivos: buscan, explotan en área y rebotan a otro.
    func updateEggs() {
        let level = weaponLevel(.huevos)
        if !ready(.huevos) { return }
        let count = tableInt(Balance.eggCount, level)
        let targets = nearestEnemies(to: playerNode.position,
                                     maxDistance: CGFloat(tableValue(Balance.eggRange, level)),
                                     count: count)
        if targets.isEmpty {
            cooldowns[.huevos] = 0.15
            return
        }
        cooldowns[.huevos] = tableValue(Balance.eggCooldown, level)

        for i in 0..<count {
            let target = targets[min(i, targets.count - 1)]
            let node = makeSprite("egg", width: 22, height: 27)
            node.position = vAdd(playerNode.position, CGPoint(x: 0, y: 18))
            node.zPosition = 62
            worldNode.addChild(node)
            let egg = Projectile(kind: .egg, node: node)
            egg.target = target
            egg.speed = 400
            egg.damage = tableValue(Balance.eggDamage, level)
            egg.bounces = tableInt(Balance.eggBounces, level)
            egg.explosionRadius = CGFloat(tableValue(Balance.eggRadius, level))
            egg.life = 2.8
            egg.velocity = vScale(vNorm(vSub(target.position, node.position)), egg.speed)
            addProjectile(egg)
        }
    }

    func explodeEgg(_ egg: Projectile, hit: Enemy?) {
        let center = egg.node.position
        sound.play("egg", minInterval: 0.12)
        spawnRing(at: center, radius: egg.explosionRadius, color: Palette.yolk,
                   duration: 0.32, lineWidth: 7, fillAlpha: 0.28)
        // Yema en el centro.
        let yolk = fxSprite(softDiscTexture(), width: egg.explosionRadius * 0.85,
                            height: egg.explosionRadius * 0.85,
                            color: SKColor(red: 1.0, green: 0.80, blue: 0.30, alpha: 1.0),
                            alpha: 0.9)
        yolk.position = center
        yolk.zPosition = 61
        worldNode.addChild(yolk)
        yolk.run(SKAction.sequence([
            SKAction.group([
                SKAction.scale(to: 1.5, duration: 0.26),
                SKAction.fadeOut(withDuration: 0.26)
            ]),
            SKAction.removeFromParent()
        ]))
        if vDist(center, playerNode.position) < 240 { shake(3.5) }

        // Rejilla, no la horda entera por explosión (una cadena de huevos
        // son ~10 explosiones/s). +80 cubre el radio mayor (Chef, 42) y la
        // deriva de la separación desde que se construyó la rejilla; el
        // alcance exacto se comprueba igual que antes, bicho a bicho.
        forEachEnemy(near: center, radius: egg.explosionRadius + 80) { enemy in
            let reach = egg.explosionRadius + enemy.radius
            if vDistSq(enemy.position, center) <= reach * reach {
                let away = vNorm(vSub(enemy.position, center))
                applyDamage(enemy, egg.damage, knockback: vScale(away, Balance.eggKnock),
                            source: center, area: true)
            }
            return true
        }

        damageHayInRadius(center: center, radius: egg.explosionRadius, amount: egg.damage)
        if egg.bounces > 0 {
            egg.bounces -= 1
            let next = nearestEnemies(to: center, maxDistance: Balance.eggBounceRange,
                                      count: 1, excludingID: hit?.id ?? -1)
            if let target = next.first {
                egg.damage *= Balance.eggBounceDecay   // cada rebote, 78 %
                egg.target = target
                egg.lastHitID = hit?.id ?? -1
                egg.life = max(egg.life, 1.6)
                egg.velocity = vScale(vNorm(vSub(target.position, center)), egg.speed)
                return
            }
        }
        egg.dead = true
    }

    // 3) Plumas Boomerang: salen en abanico, atraviesan y regresan a ti.
    func updateFeathers() {
        let level = weaponLevel(.plumas)
        if !ready(.plumas) { return }
        let featherReach = CGFloat(tableValue(Balance.featherRange, level))
        guard let nearest = nearestEnemies(to: playerNode.position,
                                           maxDistance: featherReach + 20,
                                           count: 1).first else {
            cooldowns[.plumas] = 0.15
            return
        }
        cooldowns[.plumas] = tableValue(Balance.featherCooldown, level)
        sound.play("feather", minInterval: 0.2)

        let count = tableInt(Balance.featherCount, level)
        let baseDirection = vNorm(vSub(nearest.position, playerNode.position))
        let baseAngle = atan2(baseDirection.y, baseDirection.x)
        let range = CGFloat(tableValue(Balance.featherRange, level))

        for i in 0..<count {
            let offset = count == 1 ? 0
                : (CGFloat(i) / CGFloat(count - 1) - 0.5) * (0.42 + CGFloat(count) * 0.16)
            let angle = baseAngle + offset
            let node = makeSprite("feather", size: 34)
            node.position = playerNode.position
            node.zPosition = 63
            worldNode.addChild(node)
            let feather = Projectile(kind: .feather, node: node)
            feather.speed = 470
            feather.damage = tableValue(Balance.featherDamage, level)
            feather.velocity = CGPoint(x: cos(angle) * feather.speed,
                                       y: sin(angle) * feather.speed)
            feather.outTime = Double(range / feather.speed)   // solo de referencia
            feather.maxRange = range        // el alcance se MIDE, no se estima
            feather.origin = playerNode.position
            feather.maxHits = tableInt(Balance.featherMaxHits, level)
            feather.life = 4.5
            addProjectile(feather)
        }
    }

    // 4) Cacareo Sónico: onda que daña y EMPUJA a todo el corral.
    func updateCluck() {
        let level = weaponLevel(.cacareo)
        if !ready(.cacareo) { return }
        let radius = CGFloat(tableValue(Balance.cluckRadius, level))
        let inRange = enemies.filter {
            !$0.dead && vDistSq($0.position, playerNode.position)
                <= (radius + $0.radius) * (radius + $0.radius)
        }
        if inRange.isEmpty {
            cooldowns[.cacareo] = 0.18
            return
        }
        cooldowns[.cacareo] = tableValue(Balance.cluckCooldown, level)
        sound.play("cluck", minInterval: 0.3)
        throttledHaptic(lightHaptic)

        spawnRing(at: playerNode.position, radius: radius, color: Palette.xpCyan,
                   duration: 0.42, lineWidth: 8, fillAlpha: 0.10)
        spawnRing(at: playerNode.position, radius: radius * 0.72, color: Palette.cream,
                   duration: 0.36, lineWidth: 4)
        let note = makeLabel("¡CO-CO-RO-CÓ!", size: 16, color: Palette.xpCyan)
        place(note, at: vAdd(playerNode.position, CGPoint(x: 0, y: 52)))
        note.zPosition = 75
        worldNode.addChild(note)
        note.run(SKAction.sequence([
            SKAction.group([
                SKAction.moveBy(x: 0, y: 30, duration: 0.55),
                SKAction.sequence([
                    SKAction.wait(forDuration: 0.25),
                    SKAction.fadeOut(withDuration: 0.3)
                ])
            ]),
            SKAction.removeFromParent()
        ]))

        damageHayInRadius(center: playerNode.position, radius: radius,
                          amount: tableValue(Balance.cluckDamage, level))
        let knock = CGFloat(tableValue(Balance.cluckKnock, level))
        for enemy in inRange where !enemy.dead {
            var away = vNorm(vSub(enemy.position, playerNode.position))
            if vLength(away) < 0.1 { away = CGPoint(x: 1, y: 0) }
            applyDamage(enemy, tableValue(Balance.cluckDamage, level),
                        knockback: vScale(away, knock),
                        source: playerNode.position, area: true)
        }
    }

    // 5) Pollitos Valientes: orbitan al pollo y disparan maíz.
    func updateChicks(dt: Double) {
        let level = weaponLevel(.pollitos)
        let wanted = level > 0 ? tableInt(Balance.chickCount, level) : 0
        while chicks.count < wanted {
            let sprite = SKSpriteNode(texture: animFrames("chick")[0])
            sprite.size = CGSize(width: 46, height: 46)   // x1.10, ciclo nuevo
            let chick = ChickWeaponUnit(sprite: sprite)
            chick.baseScaleX = abs(sprite.xScale)
            chick.baseScaleY = abs(sprite.yScale)
            let shadow = makeShadow(width: 24)
            if !legacyPerfMode { shadow.zPosition = Perf.shadowZ - 34 }
            shadow.position = CGPoint(x: 0, y: -15)
            chick.node.addChild(shadow)
            chick.node.addChild(sprite)
            chick.node.name = "pollitos-weapon"   // arma orbital, no mascota
            chick.node.zPosition = 34
            chick.node.position = playerNode.position
            worldNode.addChild(chick.node)
            chicks.append(chick)
        }
        while chicks.count > wanted {
            chicks.removeLast().node.removeFromParent()
        }
        if level == 0 { return }

        chickAngle += dt * 2.1
        for (index, chick) in chicks.enumerated() {
            let angle = chickAngle + Double(index) / Double(max(1, chicks.count)) * Double.pi * 2.0
            let orbit = Balance.chickOrbit
            let target = CGPoint(x: playerNode.position.x + CGFloat(cos(angle)) * orbit,
                                 y: playerNode.position.y + CGFloat(sin(angle)) * orbit * 0.82)
            // Persiguen su puesto con un poco de retraso: se sienten vivos.
            let before = chick.node.position
            let factor = CGFloat(min(1.0, dt * 7.0))
            chick.node.position = vAdd(chick.node.position,
                                       vScale(vSub(target, chick.node.position), factor))
            // Patitas por distancia real (zancada corta: son pollitos), sin
            // saltito extra encima del arte.
            let moved = vSub(chick.node.position, before)
            chick.animPhase += Double(vLength(moved)) / 40.0
            let frame = cycleFrame(chick.animPhase + Double(index) * 0.27, count: 4)
            if frame != chick.animFrame {
                chick.animFrame = frame
                chick.sprite.texture = animFrames("chick")[frame]
            }
            if vLength(moved) > 0.05 {
                chick.facingSign = updatedFacing(chick.facingSign, timer: &chick.flipTimer,
                                                 directionX: vNorm(moved).x, dt: dt,
                                                 threshold: 0.25)
            }
            chick.sprite.xScale = chick.baseScaleX * chick.facingSign
            chick.sprite.yScale = chick.baseScaleY

            chick.cooldown -= dt * hasteMult
            if chick.cooldown <= 0 {
                if let enemy = nearestEnemies(to: chick.node.position,
                                              maxDistance: Balance.chickRange, count: 1).first {
                    chick.cooldown = tableValue(Balance.chickCooldown, level)
                    let node = makeSprite("corn", size: 17)
                    node.position = chick.node.position
                    node.zPosition = 62
                    worldNode.addChild(node)
                    let seed = Projectile(kind: .seed, node: node)
                    seed.target = enemy
                    seed.speed = 440
                    seed.damage = tableValue(Balance.chickDamage, level)
                    seed.life = 0.65
                    seed.velocity = vScale(vNorm(vSub(enemy.position, node.position)), seed.speed)
                    addProjectile(seed)
                    sound.play("peck", minInterval: 0.14, volume: 0.55, varyPitch: true)
                } else {
                    chick.cooldown = 0.12
                }
            }
        }
    }

    // 6) Tornado de Plumas: deambula alrededor, daña continuo y succiona.
    func updateTornados(dt: Double) {
        let level = weaponLevel(.tornado)
        let wanted = level > 0 ? tableInt(Balance.tornadoCount, level) : 0
        while tornados.count < wanted {
            let unit = TornadoUnit()
            unit.angle = Double(tornados.count) * 2.1
            unit.phase = Double(tornados.count) * 1.9
            unit.direction = tornados.count % 2 == 0 ? 1 : -1
            unit.node.zPosition = 58
            unit.node.position = playerNode.position

            let radius = CGFloat(tableValue(Balance.tornadoRadius, max(1, level)))
            let cone = fxSprite(softDiscTexture(), width: radius * 1.6,
                                height: radius * 2.1,
                                color: SKColor(red: 0.75, green: 0.85, blue: 1.0, alpha: 1.0),
                                alpha: 0.30)
            cone.position = CGPoint(x: 0, y: 18)
            unit.node.addChild(cone)
            unit.spinner.zPosition = 1
            unit.node.addChild(unit.spinner)
            for i in 0..<9 {
                let feather = makeSprite("feather", size: randF(20, 30))
                let a = CGFloat(i) / 9.0 * CGFloat.pi * 2
                let r = radius * (0.35 + CGFloat(i % 3) * 0.28)
                feather.position = CGPoint(x: cos(a) * r,
                                           y: sin(a) * r * 0.55 + CGFloat(i % 3) * 26 - 10)
                feather.zRotation = a + 1.2
                feather.zPosition = 1
                unit.spinner.addChild(feather)
            }
            worldNode.addChild(unit.node)
            tornados.append(unit)
        }
        while tornados.count > wanted {
            tornados.removeLast().node.removeFromParent()
        }
        if level == 0 { return }

        let radius = CGFloat(tableValue(Balance.tornadoRadius, level))
        for unit in tornados {
            unit.angle += dt * 0.62 * unit.direction
            unit.spinner.zRotation += CGFloat(dt * 9.0 * unit.direction)
            // Órbita que respira: a veces cerca, a veces barriendo el campo.
            let orbit = Balance.tornadoOrbitBase
                + Balance.tornadoOrbitAmplitude * sin(elapsed * 0.55 + unit.phase)
            let target = CGPoint(
                x: playerNode.position.x + CGFloat(cos(unit.angle) * orbit),
                y: playerNode.position.y + CGFloat(sin(unit.angle) * orbit))
            let factor = CGFloat(min(1.0, dt * 2.4))
            unit.node.position = vAdd(unit.node.position,
                                      vScale(vSub(target, unit.node.position), factor))

            unit.tickTimer -= dt
            if unit.tickTimer <= 0 {
                unit.tickTimer = 0.25
                let tick = tableValue(Balance.tornadoDPS, level) * 0.25
                damageHayInRadius(center: unit.node.position, radius: radius, amount: tick)
                // Rejilla: 3 tornados x 4 ticks/s escaneaban la horda entera
                // 12 veces/s para pegar a los de al lado. +80 como en los
                // huevos; el alcance exacto no cambia ni un punto.
                forEachEnemy(near: unit.node.position, radius: radius + 80) { enemy in
                    let reach = radius + enemy.radius
                    if vDistSq(enemy.position, unit.node.position) <= reach * reach {
                        // Succión suave hacia el ojo del tornado.
                        let inward = vNorm(vSub(unit.node.position, enemy.position))
                        applyDamage(enemy, tick,
                                    knockback: vScale(inward, Balance.tornadoSuction),
                                    numbers: .never,
                                    source: unit.node.position, area: true)
                    }
                    return true
                }
            }
        }
    }

    // MARK: Proyectiles

    func updateProjectiles(dt: Double) {
        for projectile in projectiles where !projectile.dead {
            projectile.age += dt
            projectile.life -= dt
            if projectile.life <= 0 {
                projectile.dead = true
                continue
            }

            switch projectile.kind {
            case .egg:
                if let target = projectile.target, !target.dead {
                    let desired = vScale(vNorm(vSub(target.position, projectile.node.position)),
                                         projectile.speed)
                    // Persecución con giro suave: el huevo curva, no se teletransporta.
                    let turn = CGFloat(min(1.0, dt * 9.0))
                    projectile.velocity = vAdd(projectile.velocity,
                                               vScale(vSub(desired, projectile.velocity), turn))
                    projectile.node.position = vAdd(projectile.node.position,
                                                    vScale(projectile.velocity, CGFloat(dt)))
                    projectile.node.zRotation += CGFloat(dt * 7.0)
                    if vDist(projectile.node.position, target.position) < target.radius + 16 {
                        explodeEgg(projectile, hit: target)
                    }
                } else if let next = nearestEnemies(to: projectile.node.position,
                                                    maxDistance: Balance.eggRetargetRange, count: 1).first {
                    projectile.target = next
                } else {
                    projectile.node.position = vAdd(projectile.node.position,
                                                    vScale(projectile.velocity, CGFloat(dt)))
                    if projectile.age > 0.5 { explodeEgg(projectile, hit: nil) }
                }

            case .seed:
                if let target = projectile.target, !target.dead {
                    // Giro limitado (era homing perfecto): a lo que se mueve
                    // rápido de lado, el pollito ya le falla alguna vez.
                    let desired = vScale(
                        vNorm(vSub(target.position, projectile.node.position)), projectile.speed)
                    let turn = CGFloat(min(1.0, dt * 6.0))
                    projectile.velocity = vAdd(projectile.velocity,
                                               vScale(vSub(desired, projectile.velocity), turn))
                    projectile.node.position = vAdd(projectile.node.position,
                                                    vScale(projectile.velocity, CGFloat(dt)))
                    projectile.node.zRotation += CGFloat(dt * 12.0)
                    if vDist(projectile.node.position, target.position) < target.radius + 10 {
                        applyDamage(target, projectile.damage,
                                    source: projectile.node.position)
                        projectile.dead = true
                    }
                } else {
                    projectile.node.position = vAdd(projectile.node.position,
                                                    vScale(projectile.velocity, CGFloat(dt)))
                }

            case .feather:
                projectile.node.zRotation += CGFloat(dt * 17.0)
                if projectile.returning {
                    let toPlayer = vSub(playerNode.position, projectile.node.position)
                    if vLength(toPlayer) < 34 {
                        projectile.dead = true
                        continue
                    }
                    let desired = vScale(vNorm(toPlayer), 560)
                    let turn = CGFloat(min(1.0, dt * 6.5))
                    projectile.velocity = vAdd(projectile.velocity,
                                               vScale(vSub(desired, projectile.velocity), turn))
                    projectile.node.position = vAdd(projectile.node.position,
                                                    vScale(projectile.velocity, CGFloat(dt)))
                } else {
                    // Frena como un boomerang, pero el alcance se MIDE en
                    // distancia recorrida: featherRange es el alcance de
                    // verdad, no un nominal que el frenado recortaba en
                    // silencio. El paso se corta en el rango exacto.
                    projectile.velocity = vScale(projectile.velocity,
                                                 CGFloat(max(0.0, 1.0 - dt * 0.8)))
                    var step = vScale(projectile.velocity, CGFloat(dt))
                    let stepLength = vLength(step)
                    let remaining = max(0, projectile.maxRange - projectile.travelledTotal)
                    if stepLength > remaining && stepLength > 0.001 {
                        step = vScale(step, remaining / stepLength)
                    }
                    projectile.travelledTotal += vLength(step)
                    projectile.node.position = vAdd(projectile.node.position, step)
                    if projectile.travelledTotal >= projectile.maxRange - 0.5 {
                        projectile.returning = true
                        projectile.hitIDs.removeAll()   // a la vuelta vuelve a cortar
                        projectile.hitHayIDs.removeAll()
                        projectile.hitsThisLeg = 0
                    }
                }
                // Solo vecinos de rejilla: antes cada pluma recorría la horda
                // entera y todos los props, cada frame.
                forEachEnemy(near: projectile.node.position, radius: 80) { enemy in
                    if projectile.hitIDs.contains(enemy.id) { return true }
                    // Penetración con tope por trayecto: atraviesa, pero no
                    // a todo el corral de una pasada.
                    if projectile.maxHits > 0
                        && projectile.hitsThisLeg >= projectile.maxHits { return false }
                    let reach = enemy.radius + 24
                    if vDistSq(enemy.position, projectile.node.position) <= reach * reach {
                        projectile.hitIDs.insert(enemy.id)
                        projectile.hitsThisLeg += 1
                        applyDamage(enemy, projectile.damage,
                                    knockback: vScale(vNorm(projectile.velocity),
                                                      Balance.featherKnock),
                                    source: projectile.node.position)
                    }
                    return true
                }
                var hayHits: [Prop] = []
                forEachProp(near: projectile.node.position, radius: 90) { hay in
                    if hay.isHay && !projectile.hitHayIDs.contains(hay.id)
                        && vDistSq(hay.center, projectile.node.position) <= (hay.radius + 20) * (hay.radius + 20) {
                        hayHits.append(hay)
                    }
                    return true
                }
                for hay in hayHits {
                    if projectile.maxHits > 0
                        && projectile.hitsThisLeg >= projectile.maxHits { break }
                    projectile.hitHayIDs.insert(hay.id)
                    projectile.hitsThisLeg += 1
                    damageHay(hay, projectile.damage)
                }

            case .bullet:
                // Subpasos: una bala de rifle hace ~16 pt por frame y no debe
                // saltarse a una rata fina ni una cerca... bueno, la cerca sí:
                // las cercas no paran balas, los graneros sí (ver abajo).
                var travelled: CGFloat = 0
                var total = vLength(projectile.velocity) * CGFloat(dt)
                if projectile.maxRange > 0 {
                    // Rango REAL: el frame se corta en el rango exacto desde
                    // el pollo que disparó. Con solo `life`, una bala de
                    // rifle se pasaba hasta 17 pt y la tabla mentía.
                    total = min(total, max(0, projectile.maxRange
                                              - projectile.travelledTotal))
                    if total <= 0 { projectile.dead = true }
                }
                let bulletDirection = vNorm(projectile.velocity)
                while travelled < total && !projectile.dead {
                    let step = min(9, total - travelled)
                    projectile.node.position = vAdd(projectile.node.position,
                        vScale(bulletDirection, step))
                    travelled += step
                    projectile.travelledTotal += step
                    // Rejilla, no la horda entera por subpaso: con minigun y
                    // escopeta esto eran decenas de miles de distancias/frame.
                    forEachEnemy(near: projectile.node.position, radius: 70) { enemy in
                        if projectile.hitIDs.contains(enemy.id) { return true }
                        let reach = enemy.radius + 9
                        // Ni el cuerpo de alguien cuyo centro quedó fuera del
                        // rango: nada muere más allá de la tabla.
                        if projectile.maxRange > 0
                            && vDistSq(enemy.position, projectile.origin)
                                > projectile.maxRange * projectile.maxRange {
                            return true
                        }
                        if vDistSq(enemy.position, projectile.node.position) <= reach * reach {
                            projectile.hitIDs.insert(enemy.id)
                            applyDamage(enemy,
                                        projectile.damage * falloffMult(projectile),
                                        knockback: vScale(bulletDirection, projectile.knockForce),
                                        numbers: projectile.numbers,
                                        source: projectile.origin)
                            if projectile.pierce > 0 {
                                projectile.pierce -= 1
                                projectile.damage *= projectile.pierceDecay
                            } else {
                                projectile.dead = true
                            }
                            return false
                        }
                        return true
                    }
                    if projectile.dead { break }
                    var hayHit: Prop? = nil
                    forEachProp(near: projectile.node.position, radius: 80) { hay in
                        if hay.isHay && !projectile.hitHayIDs.contains(hay.id)
                            && (projectile.maxRange <= 0
                                || vDistSq(hay.center, projectile.origin)
                                    <= projectile.maxRange * projectile.maxRange)
                            && vDistSq(hay.center, projectile.node.position) <= (hay.radius + 6) * (hay.radius + 6) {
                            hayHit = hay
                            return false
                        }
                        return true
                    }
                    if let hay = hayHit {
                        projectile.hitHayIDs.insert(hay.id)
                        // Falloff también a pajares: una regla, sin excepciones
                        // que explicar (la minigun lejana ya no los roe gratis).
                        damageHay(hay, projectile.damage * falloffMult(projectile))
                        if projectile.pierce > 0 {
                            projectile.pierce -= 1
                            projectile.damage *= projectile.pierceDecay
                        } else {
                            projectile.dead = true
                        }
                    }
                }
                if projectile.maxRange > 0
                    && projectile.travelledTotal >= projectile.maxRange - 0.001 {
                    projectile.dead = true   // muere al llegar, no un frame despues
                }

            case .grenade:
                // Arco de verdad: interpola de A a B y la altura es una
                // parábola; la sombra (el propio nodo no) queda en el suelo
                // gracias a un hijo que contrarresta... más simple: el nodo va
                // por el suelo y el dibujo sube. Aquí el nodo ES el dibujo, así
                // que se mueve por el arco y gira; al llegar, explosión.
                let t = clampD(projectile.age / projectile.flightDuration, 0, 1)
                let ground = CGPoint(
                    x: projectile.startPosition.x + (projectile.endPosition.x - projectile.startPosition.x) * CGFloat(t),
                    y: projectile.startPosition.y + (projectile.endPosition.y - projectile.startPosition.y) * CGFloat(t))
                let height = CGFloat(4.0 * t * (1.0 - t)) * 130.0
                projectile.node.position = CGPoint(x: ground.x, y: ground.y + height)
                projectile.node.zRotation += CGFloat(dt * 11.0)
                if t >= 1.0 {
                    explodeGrenade(projectile, at: projectile.endPosition)
                }
            }

            // Props que paran proyectiles (granero, árbol, roca, pozo,
            // tractor). Cercas, faroles y pajares NO están aquí: la cerca se
            // dispara a través y el pajar es un objetivo, no una pared.
            // La granada vuela por encima; el cacareo y el tornado ni se enteran.
            if !projectile.dead && projectile.kind != .grenade && projectile.age > 0.03
                && isInsideProjectileBlocker(projectile.node.position) {
                switch projectile.kind {
                case .egg:
                    projectile.bounces = 0
                    explodeEgg(projectile, hit: nil)
                case .feather:
                    if !projectile.returning {
                        projectile.returning = true
                        projectile.hitIDs.removeAll()
                        projectile.hitHayIDs.removeAll()
                        projectile.hitsThisLeg = 0
                    }
                case .seed, .bullet, .grenade:
                    spawnSpark(at: projectile.node.position)
                    projectile.dead = true
                }
            }
        }
        var anyDead = false
        for projectile in projectiles where projectile.dead {
            projectile.node.removeFromParent()
            anyDead = true
        }
        if anyDead { projectiles.removeAll { $0.dead } }
    }

    // MARK: Muertes, maíz y corazones

    func cleanupDead() {
        var chefFell = false
        var anyDead = false
        for enemy in enemies where enemy.dead {
            anyDead = true
            enemy.node.removeFromParent()
            enemy.stompRing?.removeFromParent()   // murió avisando el pisotón
            enemy.stompRing = nil
            enemy.rangedMark?.removeFromParent()  // murió apuntando
            enemy.rangedMark = nil
            enemy.rangedTargetMark?.removeFromParent()
            enemy.rangedTargetMark = nil
            enemy.rangedTelegraph = 0
            kills += 1
            sys51OnKill(enemy)   // diario + recompensa élite con nombre
            if enemy.kind == .chef {
                chefFell = true
                chefFellAt = elapsed
                burstFeathers(at: enemy.position, count: 30, spread: 260)
                spawnRing(at: enemy.position, radius: 220, color: Palette.gold,
                           duration: 0.7, lineWidth: 10, fillAlpha: 0.15)
                shake(10)
                continue
            }
            sound.play("pop", minInterval: 0.07, volume: 0.85, varyPitch: true)
            if enemy.elite || enemy.miniBoss != nil || chance(0.35) {
                burstFeathers(at: enemy.position,
                              count: enemy.miniBoss != nil ? 24 : (enemy.elite ? 10 : 3),
                              spread: enemy.miniBoss != nil ? 200 : 80)
            }
            if enemy.xpValue > 0 {
                dropCorn(at: enemy.position, value: enemy.xpValue)
            }
            spawnSmoke(at: enemy.position, big: enemy.elite || enemy.miniBoss != nil)
            if let mini = enemy.miniBoss {
                // EL premio de la noche: 1 cofre + corazón + su maíz. Solo
                // hay 3 cofres en todo el juego y este es uno de ellos.
                if activeMiniBoss === enemy { activeMiniBoss = nil }
                miniBossesDefeated += 1
                a4Unlock(.vaca, reason: "¡VACA DESBLOQUEADA!")
                nextBossEarliest = elapsed + Balance.bossBreathingRoom
                dropPickup(.chest, at: enemy.position)
                dropHeart(at: vAdd(enemy.position, CGPoint(x: 44, y: 8)), force: true)
                spawnRing(at: enemy.position, radius: 180, color: Palette.gold,
                          duration: 0.6, lineWidth: 9, fillAlpha: 0.16)
                showBanner("¡\(mini.name) DERROTADO!",
                           sub: "Dejó un cofre. ¡A por él, campeón!", color: Palette.gold)
                sound.play("cofre", minInterval: 0)
                throttledHaptic(heavyHaptic)
                shake(7)
            } else if enemy.elite {
                // Élite Alpha 3: maíz grande (x5, arriba) + corazón. Sin cofre.
                dropHeart(at: vAdd(enemy.position, CGPoint(x: randF(-34, 34), y: randF(-10, 30))),
                          force: true)
            } else if chance(heartChance) {
                dropHeart(at: vAdd(enemy.position, CGPoint(x: randF(-26, 26), y: randF(-10, 26))))
            }
        }
        if anyDead { enemies.removeAll { $0.dead } }
        if chefFell {
            boss = nil
            // Si el reloj pasó de 30:00 peleando, igual cuenta: nadie pierde
            // una pelea ganada por un cronómetro.
            endRun(victory: true)
        }
    }

    func dropCorn(at position: CGPoint, value rawValue: Int) {
        let value = rawValue + (elapsed < a4FullMoonUntil ? 1 : 0) // luna llena: +maíz
        // Luna de sangre Alpha 3: spawn x1,40 y maíz NORMAL (era x3,1 de XP/min).
        // Tope duro + mazorca madre (Alpha 3, estilo Vampire Survivors).
        // En 2.2 el techo efectivo era ~190 nodos y la fusión hacía filter
        // de todos los drops en cada muerte por encima del techo. Ahora el
        // contador va a mano y, al llegar a 120, el maíz nuevo NO nace: su
        // valor se suma a la mazorca más antigua, que crece por tramos y se
        // tiñe dorada. Cero nodos nuevos en el peor caso, cero XP perdida.
        if cornCount >= Perf.cornCap {
            var mother = cornMother
            if mother == nil || mother?.dead == true {
                mother = drops.first { $0.kind == .corn && !$0.dead }
                cornMother = mother
            }
            if let mother = mother {
                mother.value += value
                let tier: CGFloat = mother.value >= 60 ? 48
                    : (mother.value >= 25 ? 40 : 32)
                mother.node.size = CGSize(width: tier, height: tier)
                mother.node.color = Palette.gold
                mother.node.colorBlendFactor = 0.45
                return
            }
            cornCount = 0   // contador desincronizado y ni un maíz: a empezar
        }

        let size: CGFloat = value >= 7 ? 32 : (value >= 4 ? 27 : (value >= 2 ? 23 : 20))
        let node = makeSprite("corn", size: size)
        node.position = position
        node.zPosition = 6
        if value >= 7 {
            node.color = Palette.gold
            node.colorBlendFactor = 0.4
        }
        worldNode.addChild(node)
        let drop = Drop(kind: .corn, node: node)
        drop.value = value
        let angle = randF(0, CGFloat.pi * 2)
        drop.velocity = CGPoint(x: cos(angle) * randF(30, 95), y: sin(angle) * randF(30, 95))
        drops.append(drop)
        cornCount += 1
    }

    func dropHeart(at position: CGPoint, force: Bool = false) {
        // Tope 6 en pie, salvo premio ganado (mini-jefe/élite): ese no se pierde.
        if !force && drops.filter({ $0.kind == .heart }).count >= 6 { return }
        let node = makeSprite("heart", size: 30)
        node.position = position
        node.zPosition = 7
        worldNode.addChild(node)
        let pulse = SKAction.sequence([
            SKAction.scale(by: 1.18, duration: 0.32),
            SKAction.scale(by: 1.0 / 1.18, duration: 0.32)
        ])
        node.run(SKAction.repeatForever(pulse))
        drops.append(Drop(kind: .heart, node: node))
    }

    func updateDrops(dt: Double) {
        let player = a4NearestPlayerPosition(to: cameraNode.position)
        let magnet = magnetRadius   // propiedad calculada: una vez, no por drop
        var anyDead = false
        for drop in drops where !drop.dead {
            drop.age += dt
            let distSq = vDistSq(drop.node.position, player)
            // Quieto y a más de 900 pt: su update solo importa si vuelves
            // (el imán total lo magnetiza y entonces sí va cada frame).
            if distSq > 900 * 900 && !drop.magnetized
                && vDistSq(drop.velocity, CGPoint.zero) <= 4 && frameCount % 10 != 0 {
                continue
            }

            if drop.kind == .corn && distSq < magnet * magnet {
                drop.magnetized = true
            }

            if drop.magnetized {
                // Vuela hacia el pico acelerando.
                let desired = vScale(vNorm(vSub(player, drop.node.position)), 700)
                let turn = CGFloat(min(1.0, dt * 8.0))
                drop.velocity = vAdd(drop.velocity, vScale(vSub(desired, drop.velocity), turn))
                drop.node.position = vAdd(drop.node.position, vScale(drop.velocity, CGFloat(dt)))
            } else if vDistSq(drop.velocity, CGPoint.zero) > 4 {
                drop.node.position = vAdd(drop.node.position, vScale(drop.velocity, CGFloat(dt)))
                drop.velocity = vScale(drop.velocity, CGFloat(max(0.0, 1.0 - dt * 5.0)))
            }
            // (El balanceo sin() del maíz se fue: a 20 pt y con la horda
            // encima nadie ve mecerse un grano, y eran ~190 senos/frame.)

            // Los pickups (no el maíz) caducan, parpadeando antes de irse.
            if drop.kind != .corn && drop.kind != .chest {
                // El cofre NO caduca: hay 3 por noche y te lo ganaste peleando;
                // si la horda te echó del sitio, ahí sigue cuando vuelvas.
                let life = Balance.pickupLife
                if drop.age > life {
                    drop.dead = true
                    anyDead = true
                    drop.node.removeFromParent()
                    continue
                }
                if drop.age > life - 5.0 {
                    drop.node.alpha = Int(drop.age * 6.0) % 2 == 0 ? 0.35 : 1.0
                }
            }
            let collectRadius: CGFloat = drop.kind == .corn ? 36 : 44
            if vDistSq(drop.node.position, player) < collectRadius * collectRadius {
                drop.dead = true
                anyDead = true
                if drop.kind == .corn {
                    cornCount = max(0, cornCount - 1)
                    if cornMother === drop { cornMother = nil }
                }
                drop.node.removeFromParent()
                collectDrop(drop)
            }
        }
        if anyDead { drops.removeAll { $0.dead } }
    }

    /// Maíz recogido. En Luna x1,20 con la fracción GUARDADA: como el maíz
    /// es Int, truncar por grano haría que la rata de 1 XP no notara nada
    /// y el modo sería matemáticamente imposible (informe §6).
    func gainCornXP(_ value: Int) {
        xpCarry += Double(value) * a51Knobs.xp
            * (isBloodRun ? Balance.lunaXPMult : 1.0)
        // 1,20 en binario es 1,19999...: sin el epsilon, 5 granos daban
        // 5 XP y un resto de 0,99999 en vez de 6. Lo cazó el smoke en papel.
        let whole = Int(xpCarry + 0.000000001)
        if whole > 0 {
            xpCarry = max(0, xpCarry - Double(whole))
            gainXP(whole)
        }
    }

    func gainXP(_ amount: Int) {
        xp += amount
        while xp >= xpNeeded {
            xp -= xpNeeded
            level += 1
            pendingLevels += 1
            xpNeeded = xpRequired(forLevel: level)
        }
    }

    // MARK: Subir de nivel

    func openLevelUp() {
        if pendingLevels <= 0 { return }
        pendingLevels -= 1
        choiceLevelShown = level - pendingLevels
        state = .levelUp
        worldNode.isPaused = true
        endJoystick()
        choices = rollChoices()
        sound.play("levelup", minInterval: 0)
        gatedNotify(.success)
        showLevelUpOverlay()
    }

    /// Pool de cartas Alpha 3: 4 armas + 4 pasivas (Balance.maxWeapons /
    /// maxPassives). Slots llenos -> solo mejoras de lo que llevas, sin
    /// duplicadas ni cartas muertas; todo al máximo -> sancocho/imán/puntos.
    /// Las guns SE VEN: mientras no lleves ninguna (y quede slot de arma),
    /// una de las tres cartas es siempre una gun, así que hay gun en la mano
    /// en el minuto 0-1 si la quieres. El peso doble de guns nuevas se fue:
    /// con 4 slots empujaba a builds de 2 guns sin área; la identidad la
    /// eliges tú (nueva 3, propia 4). El cofre usa este mismo pool.
    /// ¿La mano es ya solo premios (todo al máximo)? Ahí otra mano daría
    /// exactamente lo mismo: el botón se apaga y no se cobra.
    var choicesAreAllExtras: Bool {
        !choices.isEmpty && choices.allSatisfy { choice in
            switch choice.kind {
            case .weapon(_), .passive(_), .evolution(_): return false
            case .heal, .score, .vacuum: return true
            }
        }
    }

    /// OTRA MANO (2 por corrida, niveles y cofres comparten bolsa). No
    /// toca pendingLevels ni chestChoiceActive: es la pantalla actual, y
    /// el título sigue siendo verdad. Anti-repetición suave: si sale la
    /// misma mano se reintenta, y si ni así cambia, no se cobra.
    func rerollChoices() {
        guard state == .levelUp, rerollsLeft > 0, !choicesAreAllExtras else {
            sound.play("tap", minInterval: 0, volume: 0.4)
            return
        }
        let before = choices.map { $0.title }.sorted()
        var fresh = rollChoices()
        var tries = 0
        while fresh.map({ $0.title }).sorted() == before && tries < 6 {
            fresh = rollChoices()
            tries += 1
        }
        if fresh.map({ $0.title }).sorted() == before {
            sound.play("tap", minInterval: 0, volume: 0.4)
            return   // misma mano a la fuerza: no se cobra el reroll
        }
        rerollsLeft -= 1
        choices = fresh
        sound.play("levelup", minInterval: 0, volume: 0.8)
        throttledHaptic(lightHaptic)
        showLevelUpOverlay()
    }

    func rollChoices() -> [LevelChoice] {
        let ownedWeapons = WeaponID.allCases.filter { weaponLevel($0) > 0 }
        let gunsOwned = ownedWeapons.filter { $0.isGun }.count
        var weaponIDs: [WeaponID] = []
        for id in WeaponID.allCases where weaponLevel(id) < 5 && a4WeaponAllowed(id) {
            if weaponLevel(id) == 0 && ownedWeapons.count >= Balance.maxWeapons { continue }
            weaponIDs.append(id)
        }
        var picked: [LevelChoice] = []
        var usedWeapons: Set<WeaponID> = []
        var usedPassives: Set<PassiveID> = []

        if gunsOwned == 0, let gun = weaponIDs.filter({ $0.isGun }).randomElement() {
            picked.append(weaponChoice(gun))
            usedWeapons.insert(gun)
        }

        // Bolsa ponderada: cada carta entra tantas veces como su peso.
        var bag: [ChoiceKind] = []
        for id in weaponIDs where !usedWeapons.contains(id) {
            let weight = weaponLevel(id) > 0 ? 4 : 3   // subir lo tuyo apetece más
            for _ in 0..<weight { bag.append(.weapon(id)) }
        }
        let ownedPassives = PassiveID.allCases.filter { passiveLevel($0) > 0 }
        for id in PassiveID.allCases where passiveLevel(id) < 5 {
            if passiveLevel(id) == 0 && ownedPassives.count >= Balance.maxPassives { continue }
            let weight = passiveLevel(id) > 0 ? 4 : 3
            for _ in 0..<weight { bag.append(.passive(id)) }
        }
        bag.shuffle()
        for kind in bag {
            if picked.count >= 3 { break }
            switch kind {
            case .weapon(let id):
                if usedWeapons.contains(id) { continue }
                usedWeapons.insert(id)
                picked.append(weaponChoice(id))
            case .passive(let id):
                if usedPassives.contains(id) { continue }
                usedPassives.insert(id)
                picked.append(passiveChoice(id))
            case .heal, .score, .vacuum, .evolution:
                continue
            }
        }
        if let evo = a4AvailableEvolution(), !picked.contains(where: { $0.title == evo.title }) {
            if picked.count >= 3 { picked[2] = evo } else { picked.append(evo) }
        }
        picked.shuffle()

        // Todo al máximo (o casi): premios en vez de cartas vacías.
        let extras: [LevelChoice] = [
            LevelChoice(kind: .heal, icon: "heart", tag: "BANQUETE DEL CORRAL",
                        title: "Sancocho de maíz",
                        detail: "Recupera \(Int(sancochoHealNow)) de vida"),
            LevelChoice(kind: .vacuum, icon: "magnet", tag: "IMÁN TOTAL",
                        title: "¡Todo el maíz!",
                        detail: "Todo el maíz vuela a ti"),
            LevelChoice(kind: .score, icon: "goldenegg", tag: "GLORIA",
                        title: "Leyenda de la granja",
                        detail: "+1.000 puntos")
        ]
        var extraIndex = 0
        while picked.count < 3 && extraIndex < extras.count {
            picked.append(extras[extraIndex])
            extraIndex += 1
        }
        return picked
    }

    func applyChoice(_ choice: LevelChoice) {
        switch choice.kind {
        case .weapon(let id):
            weapons[id] = min(5, weaponLevel(id) + 1)
            cooldowns[id] = min(cooldowns[id] ?? 0, 0.12)
            if id.isGun {
                lastGun = id          // la que se ve en las alas es la última tocada
                gunShown = nil        // fuerza a redibujar el overlay
            }
        case .passive(let id):
            passives[id] = min(5, passiveLevel(id) + 1)
            if id == .corazon {
                hp = min(maxHP, hp + 22.0)   // +18 de máxima, y 22 curados ahora
            }
        case .heal:
            hp = min(maxHP, hp + sancochoHealNow)
            sound.play("heart", minInterval: 0)
        case .score:
            scoreBonus += 1000
        case .vacuum:
            for drop in drops where drop.kind == .corn {
                drop.magnetized = true
            }
        case .evolution(let id):
            a4Evolved.insert(id)
            sound.play("levelup", minInterval: 0)
            showBanner("¡EVOLUCIÓN!", sub: a4EvolutionName(id), color: Palette.gold)
            sys51OnEvolution(id)   // visual nuevo + combo si toca
            softHaptic("evolucion", intensity: 0.65)
        }
        cachedOwnedGuns = nil
        sys51IngredientHint(for: choice)   // 📖 pista si es ingrediente
        sound.play("tap", minInterval: 0)
        throttledHaptic(lightHaptic)
        refreshWeaponIcons()
        refreshHUD()

        chestChoiceActive = false
        if pendingLevels > 0 {
            openLevelUp()       // cola de niveles: uno tras otro, sin perder ninguno
        } else {
            clearOverlay()
            worldNode.isPaused = false
            state = .playing
        }
    }

    // MARK: Nombres, iconos y cartas

    func weaponIcon(_ id: WeaponID) -> String {
        if a4Evolved.contains(id) { return sys51EvolutionIcon(id) }
        switch id {
        case .picotazo: return "chicken1"
        case .huevos:   return "egg"
        case .plumas:   return "feather"
        case .cacareo:  return "chicken2"
        case .pollitos: return "chick"
        case .tornado:  return "feather"
        case .escopeta: return "gun_shotgun"
        case .rifle:    return "gun_rifle"
        case .minigun:  return "gun_minigun"
        case .lanzahuevos: return "gun_launcher"
        case .leche: return a4Icon("weapon_milk", fallback: "heart")
        case .campana: return a4Icon("weapon_bell", fallback: "star")
        case .lazo: return a4Icon("weapon_lasso", fallback: "magnet")
        case .herradura: return a4Icon("weapon_horseshoe", fallback: "shield")
        case .macana: return a4Icon("weapon_macana", fallback: "chicken1")
        case .raices: return a4Icon("weapon_roots", fallback: "tree")
        case .manzana: return a4Icon("weapon_apple", fallback: "heart")
        case .cuerno: return a4Icon("weapon_horn", fallback: "star")
        case .silbato: return a4Icon("weapon_whistle", fallback: "magnet")
        case .lengua:  return a4Icon("weapon_lengua", fallback: "heart")
        case .charco:  return a4Icon("weapon_charco", fallback: "shield")
        case .chispa:  return a4Icon("weapon_chispa", fallback: "star")
        case .bobina:  return a4Icon("weapon_bobina", fallback: "magnet")
        case .agua:    return a4Icon("weapon_agua", fallback: "milk_splash")
        case .lanza:   return a4Icon("weapon_lanza", fallback: "hook")
        case .hielo:   return a4Icon("weapon_hielo", fallback: "star")
        case .nieve:   return a4Icon("weapon_nieve", fallback: "egg")
        }
    }

    func passiveIcon(_ id: PassiveID) -> String {
        switch id {
        case .patas:   return "chicken2"
        case .corazon: return "heart"
        case .iman:    return "magnet"
        case .cascara: return "shield"
        case .suerte:  return "star"
        }
    }

    func weaponChoice(_ id: WeaponID) -> LevelChoice {
        let current = weaponLevel(id)
        let next = current + 1
        let tag = current == 0 ? (id.isGun ? "★ ARMA DE FUEGO" : "★ ARMA NUEVA") : "ARMA · NIVEL \(current) → \(next)"
        let name: String
        let detail: String

        switch id {
        case .picotazo:
            name = "Picotazo Relámpago"
            detail = "Pica a \(tableInt(Balance.peckTargets, next)) · daño \(Int(tableValue(Balance.peckDamage, next))) · cada \(String(format: "%.2f", tableValue(Balance.peckCooldown, next))) s"
        case .huevos:
            name = "Huevos Explosivos"
            detail = "\(tableInt(Balance.eggCount, next)) huevos · daño \(Int(tableValue(Balance.eggDamage, next))) en área · alcance \(Int(tableValue(Balance.eggRange, next)))"
        case .plumas:
            name = "Plumas Boomerang"
            detail = "\(tableInt(Balance.featherCount, next)) plumas · daño \(Int(tableValue(Balance.featherDamage, next))) · atraviesa \(tableInt(Balance.featherMaxHits, next)) y vuelve"
        case .cacareo:
            name = "Cacareo Sónico"
            detail = "Empuja cerca · daño \(Int(tableValue(Balance.cluckDamage, next))) · radio \(Int(tableValue(Balance.cluckRadius, next)))"
        case .pollitos:
            name = "Pollitos Valientes"
            detail = "\(tableInt(Balance.chickCount, next)) pollitos · maíz de \(Int(tableValue(Balance.chickDamage, next))) de cerca"
        case .tornado:
            name = "Tornado de Plumas"
            detail = "\(tableInt(Balance.tornadoCount, next)) tornado cerca · \(Int(tableValue(Balance.tornadoDPS, next))) daño/s · succiona"
        case .escopeta:
            name = "Escopeta de Maíz"
            detail = "\(tableInt(Balance.shotgunPellets, next)) perdigones de \(Int(tableValue(Balance.shotgunDamage, next))) · de cerca: \(Int(tableValue(Balance.shotgunRange, next)))"
        case .rifle:
            name = "Rifle de Huevos"
            detail = "Lejos \(Int(tableValue(Balance.rifleRange, next))) · daño \(Int(tableValue(Balance.rifleDamage, next))) · cada \(String(format: "%.2f", tableValue(Balance.rifleCooldown, next))) s"
        case .minigun:
            name = "Minigun de Plumas"
            detail = "\(Int((1.0 / tableValue(Balance.minigunCooldown, next)).rounded())) tiros/s de \(String(format: "%.0f", tableValue(Balance.minigunDamage, next))) · alcance \(Int(tableValue(Balance.minigunRange, next)))"
        case .lanzahuevos:
            name = "Lanzahuevos"
            detail = "\(tableInt(Balance.launcherCount, next)) granadas en área · daño \(Int(tableValue(Balance.launcherDamage, next))) · punto ciego cerca"
        case .leche, .campana, .lazo, .herradura, .macana, .raices, .manzana, .cuerno, .silbato, .lengua, .charco, .chispa, .bobina, .agua, .lanza, .hielo, .nieve:
            let info = a4WeaponInfo(id, next: next)
            name = info.name
            detail = info.detail
        }
        return LevelChoice(kind: .weapon(id), icon: weaponIcon(id),
                           tag: tag, title: name, detail: detail)
    }

    func passiveChoice(_ id: PassiveID) -> LevelChoice {
        let current = passiveLevel(id)
        let next = current + 1
        let tag = current == 0 ? "PASIVA NUEVA" : "PASIVA · NIVEL \(current) → \(next)"
        let name: String
        let detail: String

        switch id {
        case .patas:
            name = "Patas Ligeras"
            detail = "+8 % velocidad · total +\(next * 8) %"
        case .corazon:
            name = "Corazón de Gallina"
            detail = "+18 vida máxima · cura 22"
        case .iman:
            name = "Imán de Maíz"
            detail = "Maíz desde \(Int(95 + next * 52)) pasos"
        case .cascara:
            name = "Cáscara Dura"
            detail = "Cada golpe duele \(String(format: "%.1f", Double(next) * 1.5)) menos"
        case .suerte:
            name = "Trébol del Corral"
            detail = "Crítico x2 al \(5 + next * 6) % · más corazones"
        }
        return LevelChoice(kind: .passive(id), icon: passiveIcon(id),
                           tag: tag, title: name, detail: detail)
    }
}

// MARK: - Alpha 2: entorno con colisión, guns, pajares, buffs y eventos
//
// Todo vive en una extensión en ESTE archivo a propósito: las extensiones del
// mismo archivo pueden usar los `private` de GameScene, y así no hay que
// abrir la clase entera a internal ni arriesgar accesos entre archivos.

extension GameScene {

    // MARK: Profundidad y frames

    /// Z por Y del mundo, relativo al pollo (que vive en 30): lo que está más
    /// abajo en pantalla se dibuja delante. Acotado para no invadir HUD/efectos.
    func depthZ(forY y: CGFloat) -> CGFloat {
        return 30 + clampF((playerNode.position.y - y) * 0.022, -16, 16)
    }

    func enemyPrefix(_ kind: EnemyKind) -> String {
        switch kind {
        case .rat:     return "rat"
        case .fox:     return "fox"
        case .bat:     return "bat"
        case .raccoon: return "raccoon"
        case .chef:    return "chef"
        }
    }

    /// Puntos de mundo por ciclo completo de 4 frames. Elegidos para que a
    /// velocidad normal el ciclo caiga en 8-10 frames/s (la referencia del
    /// arte): rata ~102 pt/s / 48, zorro ~148 / 68, mapache y Chef un poco
    /// más pausados porque pesan. El murciélago aletea por tiempo, no por suelo.
    func enemyStride(_ kind: EnemyKind) -> Double {
        switch kind {
        case .rat:     return 56
        case .fox:     return 76
        case .bat:     return 1
        case .raccoon: return 52
        case .chef:    return 68
        }
    }

    /// Sprite con la proporción real de la textura (graneros y escopetas no
    /// son cuadrados y no queremos estirarlos).
    func makeAspectSprite(_ name: String, height: CGFloat) -> SKSpriteNode {
        let texture = tex(name)
        let size = texture.size()
        let sprite = SKSpriteNode(texture: texture)
        if size.width > 1 && size.height > 1 {
            sprite.size = CGSize(width: height * size.width / size.height, height: height)
        } else {
            sprite.size = CGSize(width: height, height: height)
        }
        return sprite
    }

    func makeAspectSprite(_ name: String, width: CGFloat) -> SKSpriteNode {
        let texture = tex(name)
        let size = texture.size()
        let sprite = SKSpriteNode(texture: texture)
        if size.width > 1 && size.height > 1 {
            sprite.size = CGSize(width: width, height: width * size.height / size.width)
        } else {
            sprite.size = CGSize(width: width, height: width)
        }
        return sprite
    }

    // MARK: Chunks deterministas

    // MARK: Rejillas espaciales (Alpha 2.2)
    //
    // Props indexados por su chunk (560 pt) y enemigos por celdas de 110 pt,
    // reconstruidas una vez por frame tras mover la horda. Las consultas
    // calientes (colisión, steering, separación, balas, plumas) pasan de
    // recorrer ~200 props / 120 enemigos a tocar solo los vecinos de verdad.
    // El cuerpo devuelve false para cortar la búsqueda.

    func forEachProp(near point: CGPoint, radius: CGFloat, _ body: (Prop) -> Bool) {
        let size = Balance.chunkSize
        let x0 = Int(floor((point.x - radius) / size))
        let x1 = Int(floor((point.x + radius) / size))
        let y0 = Int(floor((point.y - radius) / size))
        let y1 = Int(floor((point.y + radius) / size))
        for x in x0...x1 {
            for y in y0...y1 {
                guard let list = propsByChunk[ChunkKey(x: x, y: y)] else { continue }
                for prop in list where !prop.dead {
                    if !body(prop) { return }
                }
            }
        }
    }

    func rebuildEnemyGrid() {
        enemyGrid.removeAll(keepingCapacity: true)
        for enemy in enemies where !enemy.dead {
            let key = ChunkKey(x: Int(floor(enemy.position.x / 110)),
                               y: Int(floor(enemy.position.y / 110)))
            enemyGrid[key, default: []].append(enemy)
        }
    }

    func forEachEnemy(near point: CGPoint, radius: CGFloat, _ body: (Enemy) -> Bool) {
        let x0 = Int(floor((point.x - radius) / 110))
        let x1 = Int(floor((point.x + radius) / 110))
        let y0 = Int(floor((point.y - radius) / 110))
        let y1 = Int(floor((point.y + radius) / 110))
        for x in x0...x1 {
            for y in y0...y1 {
                guard let list = enemyGrid[ChunkKey(x: x, y: y)] else { continue }
                for enemy in list where !enemy.dead {
                    if !body(enemy) { return }
                }
            }
        }
    }

    func chunkKey(for point: CGPoint) -> ChunkKey {
        return ChunkKey(x: Int(floor(point.x / Balance.chunkSize)),
                        y: Int(floor(point.y / Balance.chunkSize)))
    }

    func updateChunks(force: Bool = false) {
        // Chunks que intersectan la vista + margen (Alpha 3), no ±2 fijos:
        // en 2.2 eran 25 chunks de 560 pt (2.800x2.800) y ~96 props (~288
        // nodos) para una pantalla de 393x852 donde se ven 8-12 props.
        // Margen de 440 pt sobre el borde de la vista, derivado del peor
        // caso real y no a ojo: la última fila de la estampida nace a 432 pt
        // del borde (120 + 4x78), la oleada circular a ~340 en X, el pajar
        // que busca aimedPoint está a <=580 del pollo (384 del borde en X),
        // el arte del granero asoma ~305 y spawnPosition prueba a 210. Con
        // 440 todo eso nace/mira sobre chunks cargados, y salen 3x4=12
        // chunks típicos (más solo con el pollo pegado a dos fronteras).
        var wanted: Set<ChunkKey> = []
        if legacyPerfMode {
            let center = chunkKey(for: playerNode.position)
            for dx in -2...2 {
                for dy in -2...2 {
                    wanted.insert(ChunkKey(x: center.x + dx, y: center.y + dy))
                }
            }
        } else {
            let margin: CGFloat = 440
            let halfW = size.width / 2 + margin
            let halfH = size.height / 2 + margin
            let chunk = Balance.chunkSize
            let x0 = Int(floor((playerNode.position.x - halfW) / chunk))
            let x1 = Int(floor((playerNode.position.x + halfW) / chunk))
            let y0 = Int(floor((playerNode.position.y - halfH) / chunk))
            let y1 = Int(floor((playerNode.position.y + halfH) / chunk))
            for x in x0...x1 {
                for y in y0...y1 { wanted.insert(ChunkKey(x: x, y: y)) }
            }
        }
        if !force && wanted == desiredChunks { return }
        desiredChunks = wanted
        // Lo que queda lejos se descarga; al volver, el chunk se regenera
        // idéntico (y los pajares rotos han vuelto a crecer: esa es su
        // reaparición, al alejarte).
        for prop in props where !wanted.contains(prop.chunk) {
            prop.node.removeFromParent()
        }
        props.removeAll { !wanted.contains($0.chunk) }
        for key in Array(propsByChunk.keys) where !wanted.contains(key) {
            propsByChunk[key] = nil
        }
        loadedChunks = loadedChunks.intersection(wanted)
        // Cola por cercanía: lo que se ve primero. Al arrancar (force) se
        // genera todo de una vez, que para eso está el splash.
        let player = playerNode.position
        pendingChunks = wanted.subtracting(loadedChunks).sorted { a, b in
            let ca = CGPoint(x: (CGFloat(a.x) + 0.5) * Balance.chunkSize,
                             y: (CGFloat(a.y) + 0.5) * Balance.chunkSize)
            let cb = CGPoint(x: (CGFloat(b.x) + 0.5) * Balance.chunkSize,
                             y: (CGFloat(b.y) + 0.5) * Balance.chunkSize)
            return vDistSq(ca, player) < vDistSq(cb, player)
        }
        if force {
            for key in pendingChunks {
                generateChunk(key)
                loadedChunks.insert(key)
            }
            pendingChunks.removeAll()
        }
    }

    /// Máx 2 chunks generados por frame: cruzar una frontera en 2.2
    /// generaba 5-9 de golpe (con sus props, sombras y halos) en un frame.
    /// Los lejanos pueden esperar dos frames sin que nadie lo vea.
    func drainChunkQueue() {
        var made = 0
        while made < Perf.chunksPerFrame && !pendingChunks.isEmpty {
            let key = pendingChunks.removeFirst()
            if !desiredChunks.contains(key) || loadedChunks.contains(key) { continue }
            generateChunk(key)
            loadedChunks.insert(key)
            made += 1
        }
    }

    func generateChunk(_ key: ChunkKey) {
        let rng = SeededRNG(seed: UInt64(bitPattern:
            (Int64(key.x) &* 374761393) ^ (Int64(key.y) &* 668265263) ^ 0x5DEECE66D))
        let origin = CGPoint(x: CGFloat(key.x) * Balance.chunkSize,
                             y: CGFloat(key.y) * Balance.chunkSize)
        var placed: [CGPoint] = []
        var counter = 0

        func freeSpot(minSeparation: CGFloat) -> CGPoint? {
            for _ in 0..<12 {
                let point = CGPoint(x: origin.x + rng.float(55, Balance.chunkSize - 55),
                                    y: origin.y + rng.float(55, Balance.chunkSize - 55))
                // El claro inicial: nada sólido encima del spawn del pollo.
                if vDist(point, CGPoint.zero) < 310 { continue }
                var ok = true
                for other in placed where vDist(point, other) < minSeparation { ok = false; break }
                if ok { placed.append(point); return point }
            }
            return nil
        }
        func nextID(_ kind: String) -> String {
            counter += 1
            return "\(key.x),\(key.y),\(kind),\(counter)"
        }

        // Alpha 2.2, campo ABIERTO (feedback directo: "demasiadas piedras,
        // árboles y granjas en el medio todo el tiempo"). Sólidos esperados
        // por chunk de 560 pt: antes ~8,0 (granero 0,09 + cercas 1,44 +
        // árboles 2 + rocas 1 + farol 0,75 + pozo/tractor 0,24 + pajares
        // 2,5), o sea ~8-9 sólidos por pantalla de iPhone con arte alto
        // encima. Ahora ~3,4 por chunk (~3-4 por pantalla): el granero es un
        // hito que se encuentra, no un vecino; las cercas son dos tramos con
        // un hueco de 128 pt; el farol decora y alumbra pero ya no bloquea;
        // y los pajares siguen apareciendo al explorar (~1,7 por chunk).
        if rng.chance(0.04), let spot = freeSpot(minSeparation: 240) {
            addProp(kind: "barn", id: nextID("barn"), chunk: key, at: spot, rng: rng)
        }
        // Tramo corto de cerca: dos segmentos y un hueco generoso en medio.
        if rng.chance(0.22) {
            let horizontal = rng.chance(0.5)
            if let start = freeSpot(minSeparation: 170) {
                for i in [-1, 1] {
                    let offset = CGFloat(i) * 128
                    let point = horizontal
                        ? CGPoint(x: start.x + offset, y: start.y)
                        : CGPoint(x: start.x, y: start.y + offset)
                    if vDist(point, CGPoint.zero) < 310 { continue }
                    placed.append(point)
                    addProp(kind: horizontal ? "fence_h" : "fence_v",
                            id: nextID("fence"), chunk: key, at: point, rng: rng)
                }
            }
        }
        if rng.chance(0.72), let spot = freeSpot(minSeparation: 170) {
            addProp(kind: "tree", id: nextID("tree"), chunk: key, at: spot, rng: rng)
        }
        if rng.chance(0.45), let spot = freeSpot(minSeparation: 150) {
            addProp(kind: "rock", id: nextID("rock"), chunk: key, at: spot, rng: rng)
        }
        if rng.chance(0.50), let spot = freeSpot(minSeparation: 130) {
            addProp(kind: "lantern", id: nextID("lantern"), chunk: key, at: spot, rng: rng)
        }
        if rng.chance(0.05), let spot = freeSpot(minSeparation: 170) {
            addProp(kind: "well", id: nextID("well"), chunk: key, at: spot, rng: rng)
        }
        if rng.chance(0.05), let spot = freeSpot(minSeparation: 180) {
            addProp(kind: "tractor", id: nextID("tractor"), chunk: key, at: spot, rng: rng)
        }
        // Pajares: 1-2 por chunk (antes 2-3), un poco más blandos y con más
        // dorados para que el botín siga valiendo el desvío.
        for _ in 0..<(rng.chance(0.70) ? 2 : 1) {
            if let spot = freeSpot(minSeparation: 140) {
                addProp(kind: "hay", id: nextID("hay"), chunk: key, at: spot, rng: rng)
            }
        }
    }

    func addProp(kind: String, id: String, chunk: ChunkKey, at point: CGPoint,
                 rng: SeededRNG) {
        var height: CGFloat = 80
        var anchorY: CGFloat = 0.06
        var textureName = kind
        let golden = kind == "hay" && rng.chance(Balance.hayGoldChance)
        switch kind {
        case "barn":    height = 305
        case "tree":    height = rng.float(190, 230)
        case "fence_h": height = 74
        case "fence_v": height = 150; anchorY = 0.5
        case "rock":    height = rng.float(56, 76)
        case "well":    height = 112
        case "tractor": height = 122
        case "lantern": height = 128
        case "hay":     height = 86; textureName = golden ? "hay_gold" : "hay"
        default:        height = 80
        }
        let sprite = kind == "fence_h" ? makeAspectSprite(textureName, width: 134)
            : makeAspectSprite(textureName, height: height)
        sprite.anchorPoint = CGPoint(x: 0.5, y: anchorY)
        if rng.chance(0.5) && kind != "fence_v" { sprite.xScale = -abs(sprite.xScale) }

        let prop = Prop(id: id, kind: kind, chunk: chunk, sprite: sprite, center: point)
        prop.node.position = point
        switch kind {
        case "barn":
            prop.rect = CGRect(x: point.x - 128, y: point.y - 16, width: 256, height: 68)
        case "tractor":
            prop.rect = CGRect(x: point.x - 66, y: point.y - 14, width: 132, height: 48)
        case "fence_h":
            prop.rect = CGRect(x: point.x - 64, y: point.y - 8, width: 128, height: 18)
            prop.blocksProjectiles = false
        case "fence_v":
            prop.rect = CGRect(x: point.x - 9, y: point.y - 64, width: 18, height: 128)
            prop.blocksProjectiles = false
        case "tree":    prop.radius = 24
        case "rock":    prop.radius = 33
        case "well":    prop.radius = 38
        case "lantern":
            // Decoración con luz, no un obstáculo: un poste de 11 pt solo
            // servía para atascar pollos y zorros (Alpha 2.2).
            prop.radius = 0
            prop.solid = false
            prop.blocksProjectiles = false
        case "hay":
            prop.radius = 36
            prop.isHay = true
            prop.golden = golden
            prop.hp = golden ? Balance.hayGoldHP : Balance.hayHP
            prop.maxHP = prop.hp
            prop.blocksProjectiles = false   // es un objetivo, no una pared
        default:
            prop.radius = 30
        }

        let shadowWidth: CGFloat = prop.rect.map { $0.width * 0.92 } ?? (prop.radius * 2.5 + 18)
        let shadow = makeShadow(width: shadowWidth)
        shadow.position = CGPoint(x: 0, y: kind == "fence_v" ? -58 : -4)
        prop.node.addChild(shadow)
        prop.shadowNode = shadow

        if kind == "lantern" {
            // Halo cálido: UN sprite suave aditivo (antes dos SKShapeNode
            // grandes por farol: fill rate y draw calls por nada).
            // 170 y no 215: un halo de 215 pt es 0,14 pantallas de overdraw
            // aditivo @3x por farol, y a 170 se lee igual de cálido.
            let glow = fxSprite(softDiscTexture(), width: 170, height: 170,
                                color: SKColor(red: 1.0, green: 0.62, blue: 0.22, alpha: 1.0),
                                alpha: 0.30)
            glow.blendMode = .add
            glow.position = CGPoint(x: 0, y: 96)
            glow.zPosition = 2
            prop.node.addChild(glow)
            prop.glowNode = glow
            prop.glowLegacyZ = 2
        }
        if golden {
            let glow = fxSprite(softDiscTexture(), width: 150, height: 150,
                                color: SKColor(red: 1.0, green: 0.82, blue: 0.30, alpha: 1.0),
                                alpha: 0.38)
            glow.blendMode = .add
            glow.position = CGPoint(x: 0, y: 38)
            glow.zPosition = -1
            prop.node.addChild(glow)
            prop.glowNode = glow
            prop.glowLegacyZ = -1
        }
        prop.node.addChild(sprite)
        applyPropDepth(prop, z: (depthZ(forY: point.y) * 2).rounded() / 2)
        if qualityLevel >= 2 && !legacyPerfMode { prop.glowNode?.isHidden = true }
        worldNode.addChild(prop.node)
        props.append(prop)
        propsByChunk[chunk, default: []].append(prop)
    }

    // MARK: Colisión (círculo y rectángulo, con deslizamiento por proyección)

    func resolveCollision(_ point: CGPoint, radius: CGFloat, passes: Int = 2,
                          leapOverLow: Bool = false) -> CGPoint {
        var result = point
        for _ in 0..<max(1, passes) {
            let before = result
            // Radio 190, no 340 (Alpha 3): lo más ancho es el granero
            // (semiancho 128 desde su centro) y la entidad más grande El
            // Chef (42); 128+42+margen = 190. Con 340 el intervalo de 680 pt
            // cruzaba hasta 3 fronteras de chunk por eje: 4-9 lookups de
            // diccionario y ~35 props por pasada, por enemigo, por frame.
            forEachProp(near: result, radius: 190) { prop in
                if !prop.solid { return true }
                if leapOverLow && (prop.isHay || prop.kind == "fence_h"
                                   || prop.kind == "fence_v") { return true }
                if abs(prop.center.x - result.x) > 190 || abs(prop.center.y - result.y) > 190 { return true }
                if let rect = prop.rect {
                    let closest = CGPoint(x: clampF(result.x, rect.minX, rect.maxX),
                                          y: clampF(result.y, rect.minY, rect.maxY))
                    let delta = vSub(result, closest)
                    let distance = vLength(delta)
                    if distance >= radius { return true }
                    if distance > 0.001 {
                        result = vAdd(closest, vScale(vNorm(delta), radius))
                    } else {
                        // Dentro del rect: salir por el borde más cercano.
                        let left = result.x - rect.minX
                        let right = rect.maxX - result.x
                        let down = result.y - rect.minY
                        let up = rect.maxY - result.y
                        let smallest = min(left, right, down, up)
                        if smallest == left { result.x = rect.minX - radius }
                        else if smallest == right { result.x = rect.maxX + radius }
                        else if smallest == down { result.y = rect.minY - radius }
                        else { result.y = rect.maxY + radius }
                    }
                } else if prop.radius > 0 {
                    let reach = prop.radius + radius
                    let delta = vSub(result, prop.center)
                    let distSq = delta.x * delta.x + delta.y * delta.y
                    if distSq >= reach * reach { return true }
                    let direction = distSq < 0.01 ? CGPoint(x: 1, y: 0) : vNorm(delta)
                    result = vAdd(prop.center, vScale(direction, reach))
                }
                return true
            }
            // Si la primera pasada no movió a nadie, la segunda miraría
            // exactamente lo mismo: fuera.
            if result == before { break }
        }
        return result
    }

    func pointHits(_ prop: Prop, _ point: CGPoint, padding: CGFloat) -> Bool {
        if let rect = prop.rect {
            return rect.insetBy(dx: -padding, dy: -padding).contains(point)
        }
        let reach = prop.radius + padding
        return prop.radius > 0 && vDistSq(point, prop.center) <= reach * reach
    }

    func isInsideSolid(_ point: CGPoint, padding: CGFloat) -> Bool {
        var hit = false
        // 180: granero 128 + padding máximo real (~26) + margen.
        forEachProp(near: point, radius: 180) { prop in
            if prop.solid && pointHits(prop, point, padding: padding) {
                hit = true
                return false
            }
            return true
        }
        return hit
    }

    func isInsideProjectileBlocker(_ point: CGPoint) -> Bool {
        var hit = false
        // 150: granero 128 + padding 2 + margen.
        forEachProp(near: point, radius: 150) { prop in
            if prop.blocksProjectiles && pointHits(prop, point, padding: 2) {
                hit = true
                return false
            }
            return true
        }
        return hit
    }

    /// Steering de rodeo: mira un poco por delante y, si hay pared, prueba a
    /// deslizar por un lado (el preferido de este enemigo) y luego por el otro.
    func steeredDirection(from point: CGPoint, direction: CGPoint,
                          radius: CGFloat, seed: Int) -> CGPoint {
        let probe = vAdd(point, vScale(direction, radius + 44))
        if !isInsideSolid(probe, padding: radius * 0.55) { return direction }
        let perpendicular = CGPoint(x: -direction.y, y: direction.x)
        let preferred: CGFloat = seed % 2 == 0 ? 1 : -1
        for side in [preferred, -preferred] {
            let candidate = vNorm(vAdd(vScale(direction, 0.35),
                                       vScale(perpendicular, side)))
            let candidateProbe = vAdd(point, vScale(candidate, radius + 40))
            if !isInsideSolid(candidateProbe, padding: radius * 0.55) {
                return candidate
            }
        }
        return direction
    }

    // MARK: Atmósfera (niebla, luciérnagas, tinte de la noche)

    func buildAtmosphere() {
        // Límites duros: 4 jirones de niebla y 10 luciérnagas, reciclados
        // (6/12 en la fase legacy del smoke). La niebla a alfa 0,10-0,15 es
        // overdraw suave @3x: se recorta sin que la noche pierda nada.
        // Alpha 2.2: sprites suaves en vez de SKShapeNode (la niebla era
        // fill rate puro sobre toda la pantalla) y un poco menos de cada uno.
        for i in 0..<(legacyPerfMode ? 6 : 4) {
            let fog = fxSprite(softDiscTexture(), width: randF(280, 400),
                               height: randF(80, 120),
                               color: isBloodRun
                                   ? SKColor(red: 0.72, green: 0.26, blue: 0.24, alpha: 1.0)
                                   : Palette.tealFog,
                               alpha: i % 2 == 0 ? 0.10 : 0.15)
            fog.zPosition = 82
            fog.position = CGPoint(x: randF(-500, 500), y: randF(-600, 600))
            worldNode.addChild(fog)
            fogNodes.append(fog)
        }
        for _ in 0..<(legacyPerfMode ? 12 : 10) {
            let fly = fxSprite(softDiscTexture(), width: randF(9, 14), height: randF(9, 14),
                               color: SKColor(red: 1.0, green: 0.85, blue: 0.45, alpha: 1.0),
                               alpha: 0.9)
            fly.blendMode = .add
            fly.zPosition = 84
            fly.position = CGPoint(x: randF(-420, 420), y: randF(-520, 520))
            worldNode.addChild(fly)
            fireflies.append(fly)
        }
    }

    func updateEnvironment(dt: Double) {
        chunkTimer -= dt
        if chunkTimer <= 0 {
            chunkTimer = 0.35
            updateChunks()
        }
        drainChunkQueue()   // <=2/frame, cada frame hasta vaciar
        let player = playerNode.position
        for prop in props where !prop.dead {
            // Lo lejano ni se reordena ni parpadea: solo existe.
            if abs(prop.center.x - player.x) > 950 || abs(prop.center.y - player.y) > 1100 {
                continue
            }
            let z = (depthZ(forY: prop.center.y) * 2).rounded() / 2
            if z != prop.node.zPosition { applyPropDepth(prop, z: z) }
            if prop.flashTimer > 0 {
                prop.flashTimer -= dt
                if prop.flashTimer <= 0 { prop.sprite.colorBlendFactor = 0 }
            }
            if prop.shakeOffset != 0 {
                prop.sprite.position.x = randF(-prop.shakeOffset, prop.shakeOffset)
                prop.shakeOffset = max(0, prop.shakeOffset - CGFloat(dt) * 26)
                if prop.shakeOffset == 0 { prop.sprite.position.x = 0 }
            }
            // Si te escondes detrás del granero, se vuelve translúcido: nunca
            // pierdes de vista a tu pollo.
            if prop.kind == "barn" || prop.kind == "tree" {
                let behind = player.y > prop.center.y
                    && abs(player.x - prop.center.x) < (prop.kind == "barn" ? 150 : 70)
                    && player.y - prop.center.y < (prop.kind == "barn" ? 240 : 170)
                prop.sprite.alpha = behind ? 0.52 : 1.0
            }
        }
        for (index, fog) in fogNodes.enumerated() {
            fog.position.x += CGFloat(dt) * (index % 2 == 0 ? 14 : -10)
            if vDist(fog.position, player) > 850 {
                fog.position = CGPoint(x: player.x + randF(-520, 520),
                                       y: player.y + randF(-640, 640))
            }
        }
        for (index, fly) in fireflies.enumerated() {
            let t = elapsed * 0.7 + Double(index) * 1.93
            fly.position.x += CGFloat(cos(t * 1.7)) * CGFloat(dt) * 26
            fly.position.y += CGFloat(sin(t * 2.3)) * CGFloat(dt) * 20
            fly.alpha = 0.35 + CGFloat(abs(sin(t * 1.3))) * 0.65
            if vDist(fly.position, player) > 720 {
                let angle = randF(0, CGFloat.pi * 2)
                fly.position = CGPoint(x: player.x + cos(angle) * randF(260, 520),
                                       y: player.y + sin(angle) * randF(260, 520))
            }
        }
        ambientTimer -= dt
        if ambientTimer <= 0 {
            ambientTimer = 0.1   // el amanecer no necesita 60 fps de tinte
            updateAmbientTint()
        }
    }

    func updateAmbientTint() {
        if isBloodRun {
            // Rojo sostenido con pulso lento sobre el MISMO overlay (nada
            // de un segundo velo a pantalla completa). Hacia El Chef no
            // amanece naranja: la sangre se aclara un poco y ya. Alfa
            // contenido a propósito: los telégrafos se tienen que leer.
            let dawn = CGFloat(clampD((elapsed - 1740.0) / 240.0, 0, 1))
            ambientOverlay.color = SKColor(
                red: 0.62 + dawn * 0.28,
                green: 0.07 + dawn * 0.16,
                blue: 0.07 + dawn * 0.05,
                alpha: 0.21 + CGFloat(sin(elapsed * 1.1)) * 0.03 + dawn * 0.03)
            return
        }
        if bloodMoonActive {
            ambientOverlay.color = SKColor(red: 0.62, green: 0.08, blue: 0.08,
                                           alpha: 0.20 + CGFloat(sin(elapsed * 2.2)) * 0.035)
            return
        }
        // Noche teal -> madrugada violeta -> amanecer naranja hacia El Chef.
        let keys: [(Double, CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (0,    0.04, 0.16, 0.20, 0.12),
            (720,  0.05, 0.12, 0.22, 0.12),
            (1260, 0.16, 0.10, 0.26, 0.12),
            (1740, 0.42, 0.20, 0.16, 0.14),
            (1980, 0.95, 0.58, 0.24, 0.18),
            (2160, 0.95, 0.58, 0.24, 0.18)
        ]
        var color = SKColor.clear
        for i in 0..<(keys.count - 1) {
            let a = keys[i]
            let b = keys[i + 1]
            if elapsed >= a.0 && elapsed <= b.0 {
                let t = CGFloat((elapsed - a.0) / max(1, b.0 - a.0))
                color = SKColor(red: a.1 + (b.1 - a.1) * t,
                                green: a.2 + (b.2 - a.2) * t,
                                blue: a.3 + (b.3 - a.3) * t,
                                alpha: a.4 + (b.4 - a.4) * t)
                break
            }
        }
        ambientOverlay.color = color
    }

    // MARK: Pajares destruibles

    func nearestHay(to point: CGPoint, maxDistance: CGFloat,
                    minDistance: CGFloat = 0) -> Prop? {
        var best: Prop? = nil
        var bestSq = maxDistance * maxDistance
        forEachProp(near: point, radius: maxDistance) { prop in
            if prop.isHay {
                let d = vDistSq(prop.center, point)
                if d <= bestSq && d >= minDistance * minDistance {
                    bestSq = d
                    best = prop
                }
            }
            return true
        }
        return best
    }

    /// REGLA DE DAÑO A PAJARES (legible y predecible): las armas dirigidas
    /// (guns y picotazo) apuntan al pajar si (a) el pajar está a 175 pt o
    /// menos Y es lo más cercano que hay, o (b) no hay ningún enemigo a
    /// 340 pt. En la práctica: pégate a un pajar y tu pollo lo rompe; si viene
    /// la horda, el pollo se defiende primero. El daño en área (huevos,
    /// granadas, cacareo, tornado, plumas) siempre les pega. Las hordas
    /// nunca los rompen: solo daña el jugador.
    /// 3.1: el alcance del ARMA manda siempre (la escopeta solo apunta al
    /// pajar si está a su alcance cortísimo, y el lanzahuevos solo si el
    /// pajar vive en su anillo, fuera del punto ciego). `hayCloseRange`
    /// queda como techo, y un pajar nunca le roba el tiro a un enemigo más
    /// cercano ni a un jefe en rango.
    func aimedPoint(range: CGFloat, minRange: CGFloat = 0) -> CGPoint? {
        let player = playerNode.position
        // Un jefe en rango gana al pajar siempre (al enemigo común no: el
        // pollo se defiende primero, que es lo que se le prometió).
        var bossPoint: CGPoint? = nil
        if let chef = boss, !chef.dead { bossPoint = chef.position }
        else if let mini = activeMiniBoss, !mini.dead { bossPoint = mini.position }
        let enemy = nearestEnemies(to: player, maxDistance: range, count: 1,
                                   minDistance: minRange).first
        let hay = nearestHay(to: player, maxDistance: range, minDistance: minRange)
        guard let hay = hay else { return enemy?.position }
        let hayDistance = vDist(hay.center, player)
        guard let enemy = enemy else {
            if let bossPoint = bossPoint {
                let d = vDist(bossPoint, player)
                if d >= minRange && d <= range { return bossPoint }
            }
            return hay.center
        }
        if let bossPoint = bossPoint {
            let d = vDist(bossPoint, player)
            if d >= minRange && d <= range { return enemy.position }
        }
        let enemyDistance = vDist(enemy.position, player)
        if enemyDistance > Balance.hayEnemyRange && hayDistance < enemyDistance {
            return hay.center
        }
        let closeCeiling = max(Balance.hayCloseRange, minRange + 40)
        if hayDistance <= closeCeiling && hayDistance < enemyDistance {
            return hay.center
        }
        return enemy.position
    }

    func damageHay(_ hay: Prop, _ amount: Double) {
        if hay.dead || !hay.isHay { return }
        hay.hp -= amount
        hay.sprite.color = SKColor.white
        hay.sprite.colorBlendFactor = 0.7
        hay.flashTimer = 0.07
        hay.shakeOffset = 4
        if !hay.golden && hay.hp < hay.maxHP * 0.5 && hay.hp > 0 {
            hay.sprite.texture = tex("hay_damaged")
        }
        if amount >= 7 {
            spawnDamageNumber(at: CGPoint(x: hay.center.x + randF(-14, 14),
                                          y: hay.center.y + 74),
                              text: "\(Int(amount.rounded()))",
                              color: Palette.yolk, big: false)
        }
        if hay.hp <= 0 { breakHay(hay) }
    }

    func damageHayInRadius(center: CGPoint, radius: CGFloat, amount: Double) {
        // Se recoge primero y se daña después: romper un pajar no debe
        // tocar la lista que se está recorriendo.
        var targets: [Prop] = []
        forEachProp(near: center, radius: radius + 60) { prop in
            let reach = radius + prop.radius
            if prop.isHay && vDistSq(prop.center, center) <= reach * reach {
                targets.append(prop)
            }
            return true
        }
        for prop in targets { damageHay(prop, amount) }
    }

    func breakHay(_ hay: Prop) {
        hay.dead = true
        let at = hay.center
        hay.node.removeFromParent()
        sound.play("pajar", minInterval: 0.08, varyPitch: true)
        spawnStraw(at: CGPoint(x: at.x, y: at.y + 34), count: hay.golden ? 22 : 13)
        if hay.golden {
            sound.play("cofre", minInterval: 0.1)
            showBanner("¡PAJAR DORADO!", sub: "La granja esconde tesoros", color: Palette.gold)
            shake(4)
            // Sin cofre (Alpha 3: los cofres son de los mini-jefes, y solo 3).
            dropPickup(.goldenegg, at: at)
            dropHeart(at: vAdd(at, CGPoint(x: 36, y: 6)), force: true)
            dropCorn(at: vAdd(at, CGPoint(x: -34, y: 4)), value: 4)
            return
        }
        // Tabla Alpha 3: corazón 18 · maíz 2x2 20 · imán 10 · escudo 9 ·
        // picante 11 · café 11 · estrella 4 · bomba 3 · huevo dorado 6 ·
        // resto 8 maíz de 3. Con ~16 pajares/corrida, estrella y bomba
        // salen ~0,6 y ~0,5 veces: raras de verdad, que es su gracia.
        // Luna: corazón 18->10 %, estrella 4->2 %, bomba 3->2 %; lo que
        // sobra es maíz. La curación escasa es media crueldad del modo.
        let roll = Double.random(in: 0...1)
        let t: [Double] = isBloodRun
            ? [0.10, 0.30, 0.40, 0.49, 0.60, 0.71, 0.73, 0.75, 0.81]
            : [0.18, 0.38, 0.48, 0.57, 0.68, 0.79, 0.83, 0.86, 0.92]
        if roll < t[0] {
            dropHeart(at: at)
        } else if roll < t[1] {
            for i in 0..<2 {
                dropCorn(at: vAdd(at, CGPoint(x: CGFloat(i) * 40 - 20, y: randF(-8, 18))), value: 2)
            }
        } else if roll < t[2] {
            dropPickup(.magnet, at: at)
        } else if roll < t[3] {
            dropPickup(.shield, at: at)
        } else if roll < t[4] {
            dropPickup(.chili, at: at)
        } else if roll < t[5] {
            dropPickup(.coffee, at: at)
        } else if roll < t[6] {
            dropPickup(.star, at: at)
        } else if roll < t[7] {
            dropPickup(.bomb, at: at)
        } else if roll < t[8] {
            dropPickup(.goldenegg, at: at)
        } else {
            dropCorn(at: at, value: 3)
        }
    }

    func spawnStraw(at position: CGPoint, count: Int) {
        if !nearScreen(position) || !claimFX(count) { return }
        for _ in 0..<count {
            let straw = SKSpriteNode(color: chance(0.5) ? Palette.yolk : Palette.goldDark,
                                     size: CGSize(width: randF(12, 22), height: 3.5))
            straw.position = position
            straw.zPosition = 68
            straw.zRotation = randF(0, CGFloat.pi * 2)
            worldNode.addChild(straw)
            let angle = randF(0, CGFloat.pi * 2)
            let distance = randF(40, 130)
            let fly = SKAction.moveBy(x: cos(angle) * distance,
                                      y: sin(angle) * distance * 0.7 + 18,
                                      duration: Double.random(in: 0.4...0.75))
            fly.timingMode = .easeOut
            straw.run(SKAction.sequence([
                SKAction.group([
                    fly,
                    SKAction.rotate(byAngle: randF(-7, 7), duration: 0.7),
                    SKAction.sequence([
                        SKAction.wait(forDuration: 0.28),
                        SKAction.fadeOut(withDuration: 0.35)
                    ])
                ]),
                SKAction.removeFromParent()
            ])) { [weak self] in self?.releaseFX() }
        }
    }

    func spawnSmoke(at position: CGPoint, big: Bool) {
        // El puf de muerte: sprites suaves con tope (antes 3-7 SKShapeNode
        // por enemigo caído, y en el minuto 8 caen muchos por segundo).
        // Calidad 1+: el puf se queda, la nube no.
        let count = (!legacyPerfMode && qualityLevel >= 1) ? (big ? 3 : 1)
            : (big ? 6 : 2)
        if !nearScreen(position) || !claimFX(count) { return }
        for _ in 0..<count {
            let puffSize = randF(26, big ? 62 : 42)
            let puff = fxSprite(softDiscTexture(), width: puffSize, height: puffSize,
                                color: SKColor(red: 0.62, green: 0.78, blue: 0.80, alpha: 1.0),
                                alpha: 0.34)
            puff.position = CGPoint(x: position.x + randF(-16, 16),
                                    y: position.y + randF(-6, 18))
            puff.zPosition = 66
            worldNode.addChild(puff)
            puff.run(SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: randF(-24, 24), y: randF(26, 54), duration: 0.55),
                    SKAction.scale(by: 1.7, duration: 0.55),
                    SKAction.fadeOut(withDuration: 0.55)
                ]),
                SKAction.removeFromParent()
            ])) { [weak self] in self?.releaseFX() }
        }
    }

    func spawnSpark(at position: CGPoint) {
        if !nearScreen(position) || !claimFX() { return }
        let spark = makeSprite("star", size: 18)
        spark.position = position
        spark.zPosition = 67
        spark.blendMode = .add
        worldNode.addChild(spark)
        spark.run(SKAction.sequence([
            SKAction.group([
                SKAction.scale(by: 0.4, duration: 0.14),
                SKAction.fadeOut(withDuration: 0.14)
            ]),
            SKAction.removeFromParent()
        ])) { [weak self] in self?.releaseFX() }
    }

    // MARK: Guns

    /// Falloff de la escopeta: 100 % hasta el 55 % del alcance y lineal
    /// hasta el 45 % al final. Se calcula AL PEGAR (una división), nunca
    /// en el bucle de subpasos. Sin falloff declarado devuelve 1.
    func falloffMult(_ projectile: Projectile) -> Double {
        if projectile.maxRange <= 0 || projectile.falloffMin >= 1.0
            || projectile.travelledTotal <= projectile.falloffStart {
            return 1.0
        }
        let span = max(1, projectile.maxRange - projectile.falloffStart)
        let t = clampD(Double((projectile.travelledTotal - projectile.falloffStart) / span),
                       0, 1)
        return 1.0 + (projectile.falloffMin - 1.0) * t
    }

    /// Rango actual de cada gun (una fuente de verdad: adquisición,
    /// proyectil y el cañón que se ve leen el mismo número).
    func gunRange(_ id: WeaponID) -> CGFloat {
        let level = max(1, weaponLevel(id))
        switch id {
        case .escopeta: return CGFloat(tableValue(Balance.shotgunRange, level))
        case .rifle: return CGFloat(tableValue(Balance.rifleRange, level))
        case .minigun: return CGFloat(tableValue(Balance.minigunRange, level))
        case .lanzahuevos: return CGFloat(tableValue(Balance.launcherRange, level))
        case .hielo: return 340
        default: return 0
        }
    }

    func gunMinRange(_ id: WeaponID) -> CGFloat {
        id == .lanzahuevos ? Balance.launcherMinRange : 0
    }

    /// Proyecta un punto al anillo [min, max] desde el centro, conservando
    /// la dirección: las granadas de relleno no caen en el punto ciego ni
    /// encima del pollo ni fuera de la tabla.
    func clampToAnnulus(_ point: CGPoint, center: CGPoint,
                        minRange: CGFloat, maxRange: CGFloat) -> CGPoint {
        var offset = vSub(point, center)
        if vLength(offset) < 0.1 { offset = CGPoint(x: minRange, y: 0) }
        let distance = clampF(vLength(offset), minRange, maxRange)
        return vAdd(center, vScale(vNorm(offset), distance))
    }

    /// La bala nace a gunMuzzleOffset del pollo y su rango se cuenta DESDE
    /// EL POLLO: `travelledTotal` arranca en ese offset y updateProjectiles
    /// la corta en `range` exacto. `life` queda de fusible con gracia.
    func fireBullet(angle: CGFloat, speed: CGFloat, damage: Double, range: CGFloat,
                    pierce: Int, knock: CGFloat, textureName: String = "bullet",
                    size: CGFloat = 22, numbers: NumberPolicy = .normal,
                    falloffStart: CGFloat = 0, falloffMin: Double = 1.0,
                    pierceDecay: Double = 1.0) {
        let direction = CGPoint(x: cos(angle), y: sin(angle))
        let node = makeAspectSprite(textureName, width: size)
        node.position = vAdd(playerNode.position,
                             vScale(direction, Balance.gunMuzzleOffset))
        node.zPosition = 64
        node.zRotation = angle
        worldNode.addChild(node)
        let bullet = Projectile(kind: .bullet, node: node)
        bullet.velocity = vScale(direction, speed)
        bullet.speed = speed
        bullet.damage = damage
        bullet.origin = playerNode.position
        bullet.maxRange = range
        bullet.travelledTotal = Balance.gunMuzzleOffset
        bullet.falloffStart = falloffStart
        bullet.falloffMin = falloffMin
        bullet.pierceDecay = pierceDecay
        bullet.life = Double(max(0, range - Balance.gunMuzzleOffset))
            / Double(max(1, speed)) + 0.15
        bullet.pierce = pierce
        bullet.knockForce = knock
        bullet.numbers = numbers
        addProjectile(bullet)
    }

    func gunFired(angle: CGFloat, bigFlash: Bool, shellChance: Double) {
        gunAngle = angle
        recoilTimer = 0.09
        let direction = CGPoint(x: cos(angle), y: sin(angle))
        muzzleFlash.position = vAdd(vScale(direction, 62), CGPoint(x: 0, y: 2))
        muzzleFlash.zRotation = angle + randF(-0.4, 0.4)
        muzzleFlash.alpha = 1
        // Patada corta del cuerpo, sumada al balanceo: el ciclo de patas
        // sigue a su ritmo, el disparo se siente igual.
        recoilKick = vScale(direction, bigFlash ? -5.0 : -2.5)
        let flashSize: CGFloat = bigFlash ? 52 : 34
        muzzleFlash.size = CGSize(width: flashSize, height: flashSize)
        if chance(shellChance) && (legacyPerfMode || qualityLevel == 0) && claimFX() {
            // Casquillo dorado que sale volando y cae: puro gusto, casi gratis.
            let shell = SKSpriteNode(color: Palette.gold, size: CGSize(width: 4, height: 8))
            shell.position = vAdd(playerNode.position, CGPoint(x: 0, y: 8))
            shell.zPosition = 65
            worldNode.addChild(shell)
            let side: CGFloat = cos(angle) >= 0 ? -1 : 1
            let up = SKAction.moveBy(x: side * randF(18, 38), y: randF(30, 52), duration: 0.16)
            up.timingMode = .easeOut
            let down = SKAction.moveBy(x: side * randF(10, 22), y: -randF(46, 70), duration: 0.24)
            down.timingMode = .easeIn
            shell.run(SKAction.sequence([
                SKAction.group([
                    SKAction.sequence([up, down]),
                    SKAction.rotate(byAngle: randF(-9, 9), duration: 0.4)
                ]),
                SKAction.fadeOut(withDuration: 0.25),
                SKAction.removeFromParent()
            ])) { [weak self] in self?.releaseFX() }
        }
    }

    func updateShotgun() {
        let level = weaponLevel(.escopeta)
        if !ready(.escopeta) { return }
        let range = CGFloat(tableValue(Balance.shotgunRange, level))
        guard let target = aimedPoint(range: range) else {   // sin el +50: de cerca o nada
            cooldowns[.escopeta] = 0.10
            return
        }
        cooldowns[.escopeta] = tableValue(Balance.shotgunCooldown, level)
        let direction = vNorm(vSub(target, playerNode.position))
        let base = atan2(direction.y, direction.x)
        let pellets = tableInt(Balance.shotgunPellets, level)
        for i in 0..<pellets {
            let spread = pellets == 1 ? 0
                : (CGFloat(i) / CGFloat(pellets - 1) - 0.5) * Balance.shotgunSpread
                    + randF(-0.035, 0.035)
            let speed = randF(720, 820)
            // Variación por perdigón solo hacia DENTRO: el sabor no puede
            // pasarse de la tabla (el informe daba -6...+8; +8 mentía).
            let pelletRange = range + randF(-6, 0)
            fireBullet(angle: base + spread, speed: speed,
                       damage: tableValue(Balance.shotgunDamage, level),
                       range: pelletRange,
                       pierce: 0, knock: Balance.shotgunKnock, size: 19,
                       falloffStart: pelletRange * CGFloat(Balance.shotgunFalloffStart),
                       falloffMin: Balance.shotgunFalloffEnd)
        }
        sound.play("escopeta", minInterval: 0.08, varyPitch: true)
        throttledHaptic(lightHaptic)
        shake(2.6)
        gunFired(angle: base, bigFlash: true, shellChance: 0.9)
    }

    func updateRifle() {
        let level = weaponLevel(.rifle)
        if !ready(.rifle) { return }
        let range = CGFloat(tableValue(Balance.rifleRange, level))
        guard let target = aimedPoint(range: range) else {
            cooldowns[.rifle] = 0.10
            return
        }
        cooldowns[.rifle] = tableValue(Balance.rifleCooldown, level)
        let direction = vNorm(vSub(target, playerNode.position))
        let angle = atan2(direction.y, direction.x) + randF(-0.008, 0.008)
        fireBullet(angle: angle, speed: 980,
                   damage: tableValue(Balance.rifleDamage, level),
                   range: range, pierce: tableInt(Balance.riflePierce, level),
                   knock: Balance.rifleKnock, size: 26,
                   pierceDecay: Balance.riflePierceDecay)
        sound.play("rifle", minInterval: 0.06, varyPitch: true)
        gunFired(angle: angle, bigFlash: false, shellChance: 0.8)
    }

    func updateMinigun() {
        let level = weaponLevel(.minigun)
        if !ready(.minigun) { return }
        let range = CGFloat(tableValue(Balance.minigunRange, level))
        guard let target = aimedPoint(range: range) else {
            cooldowns[.minigun] = 0.08
            return
        }
        cooldowns[.minigun] = tableValue(Balance.minigunCooldown, level)
        let direction = vNorm(vSub(target, playerNode.position))
        let angle = atan2(direction.y, direction.x)
            + randF(-Balance.minigunSpread, Balance.minigunSpread)
        fireBullet(angle: angle, speed: 860,
                   damage: tableValue(Balance.minigunDamage, level),
                   range: range, pierce: 0, knock: Balance.minigunKnock,
                   textureName: "feather", size: 26, numbers: .critOnly)
        sound.play("minigun", minInterval: 0.045, volume: 0.75)   // sin pitch: 12/s de procesado no
        gunFired(angle: angle, bigFlash: false, shellChance: 0.35)
    }

    func updateLauncher() {
        let level = weaponLevel(.lanzahuevos)
        if !ready(.lanzahuevos) { return }
        let range = CGFloat(tableValue(Balance.launcherRange, level))
        // Punto ciego de verdad: si todo está encima, no hay objetivo y se
        // reintenta corto. Rodeado, el lanzahuevos calla; esa es su identidad.
        guard let target = aimedPoint(range: range,
                                      minRange: Balance.launcherMinRange) else {
            cooldowns[.lanzahuevos] = 0.14
            return
        }
        cooldowns[.lanzahuevos] = tableValue(Balance.launcherCooldown, level)
        let count = tableInt(Balance.launcherCount, level)
        // Granadas extra: otros enemigos DEL ANILLO, sin repetir el principal
        // (antes los índices se descuadraban si el principal era un pajar).
        var others = nearestEnemies(to: playerNode.position, maxDistance: range,
                                    count: count + 3,
                                    minDistance: Balance.launcherMinRange)
            .filter { vDistSq($0.position, target) > 4 }
        for i in 0..<count {
            var landing = target
            if i > 0 {
                if others.isEmpty {
                    landing = clampToAnnulus(
                        vAdd(target, CGPoint(x: randF(-110, 110), y: randF(-110, 110))),
                        center: playerNode.position,
                        minRange: Balance.launcherMinRange, maxRange: range)
                } else {
                    landing = others.removeFirst().position
                }
            }
            let node = makeSprite("grenade", size: 32)
            node.position = vAdd(playerNode.position, CGPoint(x: 0, y: 16))
            node.zPosition = 70
            worldNode.addChild(node)
            // Diana en el suelo: se lee dónde va a caer el huevo.
            let markerRadius = CGFloat(tableValue(Balance.launcherRadius, level)) * 0.55
            let marker = fxSprite(ringTexture(thin: true), width: markerRadius * 2,
                                  height: markerRadius * 2,
                                  color: SKColor(red: 1.0, green: 0.62, blue: 0.22, alpha: 1.0),
                                  alpha: 0.65)
            marker.position = landing
            marker.zPosition = 5
            worldNode.addChild(marker)
            marker.run(SKAction.sequence([
                SKAction.wait(forDuration: Balance.launcherFlight + Double(i) * 0.10),
                SKAction.fadeOut(withDuration: 0.12),
                SKAction.removeFromParent()
            ]))
            let grenade = Projectile(kind: .grenade, node: node)
            grenade.damage = tableValue(Balance.launcherDamage, level)
            grenade.explosionRadius = CGFloat(tableValue(Balance.launcherRadius, level))
            grenade.startPosition = node.position
            grenade.endPosition = landing
            grenade.flightDuration = Balance.launcherFlight + Double(i) * 0.10
            grenade.life = 2.0
            addProjectile(grenade)
        }
        sound.play("granada", minInterval: 0.1)
        let direction = vNorm(vSub(target, playerNode.position))
        gunFired(angle: atan2(direction.y, direction.x), bigFlash: true, shellChance: 0)
    }

    func explodeGrenade(_ grenade: Projectile, at center: CGPoint) {
        grenade.dead = true
        sound.play("explosion", minInterval: 0.09)
        spawnRing(at: center, radius: grenade.explosionRadius, color: Palette.lantern,
                  duration: 0.38, lineWidth: 9, fillAlpha: 0.30)
        spawnRing(at: center, radius: grenade.explosionRadius * 0.55, color: Palette.yolk,
                  duration: 0.30, lineWidth: 6, fillAlpha: 0.35)
        spawnSmoke(at: center, big: true)
        if vDist(center, playerNode.position) < 320 { shake(5.5) }
        throttledHaptic(mediumHaptic)
        forEachEnemy(near: center, radius: grenade.explosionRadius + 80) { enemy in
            let reach = grenade.explosionRadius + enemy.radius
            if vDistSq(enemy.position, center) <= reach * reach {
                let away = vNorm(vSub(enemy.position, center))
                applyDamage(enemy, grenade.damage,
                            knockback: vScale(away, Balance.launcherKnock),
                            source: center, area: true)
            }
            return true
        }
        damageHayInRadius(center: center, radius: grenade.explosionRadius,
                          amount: grenade.damage)
    }

    /// El arma en las alas: la última gun tocada (o la de mayor nivel),
    /// apuntando al objetivo con giro suave, volteada sin quedar patas arriba.
    func updateGunOverlay(dt: Double) {
        muzzleFlash.alpha = max(0, muzzleFlash.alpha - CGFloat(dt) * 11)
        recoilTimer = max(0, recoilTimer - dt)
        // Cacheado: las armas cambian en applyChoice, no 60 veces/s.
        // OJO etapa 2/smoke: si asignas weapons[...] a mano, pon
        // cachedOwnedGuns = nil después (startSmokeRun ya lo hace).
        if cachedOwnedGuns == nil {
            cachedOwnedGuns = allWeaponIDs.filter { $0.isGun && weaponLevel($0) > 0 }
        }
        let owned = cachedOwnedGuns ?? []
        guard let shown = (lastGun.flatMap { owned.contains($0) ? $0 : nil })
            ?? owned.max(by: { weaponLevel($0) < weaponLevel($1) }) else {
            gunSprite?.removeFromParent()
            gunSprite = nil
            gunShown = nil
            return
        }
        if gunShown != shown || gunSprite == nil
            || gunShownEvolved != a4Evolved.contains(shown) {
            gunSprite?.removeFromParent()
            let evolvedGun = a4Evolved.contains(shown)
            let baseWidth: CGFloat = shown == .minigun ? 40 : (shown == .lanzahuevos ? 38 : 42)
            let width = evolvedGun ? baseWidth * 1.3 : baseWidth
            let sprite = makeAspectSprite(weaponIcon(shown), width: width)
            if evolvedGun {
                sprite.color = sys51EvoDef(shown).tint
                sprite.colorBlendFactor = 0.35
            }
            gunShownEvolved = evolvedGun
            sprite.anchorPoint = CGPoint(x: 0.30, y: 0.5)
            sprite.zPosition = 5
            gunBaseScaleX = abs(sprite.xScale)
            gunBaseScaleY = abs(sprite.yScale)
            playerNode.addChild(sprite)
            gunSprite = sprite
            gunShown = shown
        }
        guard let gun = gunSprite else { return }

        // Buscar objetivo (horda + pajares) 60 veces/s era trabajo tonto:
        // el ojo no nota 12/s y el giro sigue siendo suave cada frame.
        gunAimTimer -= dt
        if gunAimTimer <= 0 {
            gunAimTimer = 0.08
            if let target = aimedPoint(range: gunRange(shown),
                                       minRange: gunMinRange(shown)) {
                let direction = vNorm(vSub(target, playerNode.position))
                gunAimAngle = vLength(direction) > 0.1
                    ? atan2(direction.y, direction.x) : nil
            } else {
                gunAimAngle = nil
            }
        }
        var desired = gunAngle
        if let aim = gunAimAngle {
            desired = aim
        } else if isMoving {
            desired = atan2(lastMoveDirection.y, lastMoveDirection.x)
        }
        var difference = desired - gunAngle
        while difference > CGFloat.pi { difference -= CGFloat.pi * 2 }
        while difference < -CGFloat.pi { difference += CGFloat.pi * 2 }
        gunAngle += difference * CGFloat(min(1.0, dt * 14.0))

        let recoil: CGFloat = recoilTimer > 0 ? -5.0 * CGFloat(recoilTimer / 0.09) : 0
        let direction = CGPoint(x: cos(gunAngle), y: sin(gunAngle))
        gun.position = vAdd(CGPoint(x: facing * 10, y: -10), vScale(direction, recoil * 0.45))
        gun.zRotation = gunAngle
        gun.xScale = gunBaseScaleX
        gun.yScale = cos(gunAngle) < 0 ? -gunBaseScaleY : gunBaseScaleY
        if !isMoving && abs(cos(gunAngle)) > 0.2 {
            facing = cos(gunAngle) > 0 ? 1 : -1
            playerSprite.xScale = playerBaseScaleX * facing
        }
    }

    // MARK: Pickups y buffs

    func pickupTexture(_ kind: Drop.Kind) -> String {
        switch kind {
        case .corn: return "corn"
        case .heart: return "heart"
        case .star: return "star"
        case .magnet: return "magnet"
        case .shield: return "shield"
        case .chili: return "chili"
        case .coffee: return "coffee"
        case .bomb: return "bomb"
        case .goldenegg: return "goldenegg"
        case .chest: return "chest"
        }
    }

    func dropPickup(_ kind: Drop.Kind, at position: CGPoint) {
        if drops.filter({ $0.kind != .corn && !$0.dead }).count >= 14 && kind != .chest { return }
        let node = makeSprite(pickupTexture(kind), size: kind == .chest ? 54 : 42)
        node.position = position
        node.zPosition = 8
        let haloSize: CGFloat = kind == .chest ? 92 : 70
        let halo = fxSprite(softDiscTexture(), width: haloSize, height: haloSize,
                            color: SKColor(red: 1.0, green: 0.82, blue: 0.30, alpha: 1.0),
                            alpha: 0.42)
        halo.zPosition = -1
        halo.blendMode = .add
        node.addChild(halo)
        worldNode.addChild(node)
        // Balanceo y latido: un pickup se tiene que ver de lejos.
        let bob = SKAction.sequence([
            SKAction.moveBy(x: 0, y: 7, duration: 0.55),
            SKAction.moveBy(x: 0, y: -7, duration: 0.55)
        ])
        bob.timingMode = .easeInEaseOut
        node.run(SKAction.repeatForever(bob))
        drops.append(Drop(kind: kind, node: node))
    }

    func floatingTextAt(_ point: CGPoint, _ text: String) {
        spawnDamageNumber(at: vAdd(point, CGPoint(x: 0, y: 58)),
                          text: text, color: Palette.xpCyan, big: true,
                          priority: true)
    }

    func floatingText(_ text: String, color: SKColor = Palette.gold) {
        spawnDamageNumber(at: vAdd(playerNode.position, CGPoint(x: 0, y: 58)),
                          text: text, color: color, big: true)
    }

    func collectDrop(_ drop: Drop) {
        let player = playerNode.position
        switch drop.kind {
        case .corn:
            sound.play("corn", minInterval: 0.08, volume: 0.85)   // sin pitch: es el sonido más frecuente
            gainCornXP(drop.value)
        case .heart:
            let healed = min(heartHealNow, maxHP - hp)
            hp = min(maxHP, hp + heartHealNow)
            sound.play("heart", minInterval: 0.1)
            throttledHaptic(lightHaptic)
            floatingText(healed > 0.5 ? "+\(Int(healed.rounded()))" : "¡LLENO!", color: Palette.green)
            spawnRing(at: player, radius: 58, color: Palette.green,
                      duration: 0.4, lineWidth: 4, fillAlpha: 0.12)
        case .star:
            starTimer = isBloodRun ? 4.0 : Balance.starTime
            sound.play("pickup", minInterval: 0)
            floatingText("¡INTOCABLE!")
            spawnRing(at: player, radius: 86, color: Palette.gold,
                      duration: 0.45, lineWidth: 5, fillAlpha: 0.14)
        case .magnet:
            magnetTimer = Balance.magnetTime
            for corn in drops where corn.kind == .corn { corn.magnetized = true }
            sound.play("pickup", minInterval: 0)
            floatingText("¡IMÁN TOTAL!", color: Palette.xpCyan)
        case .shield:
            shieldCharges = isBloodRun ? 1 : Balance.shieldHits
            shieldTimer = Balance.shieldTime
            sound.play("escudo", minInterval: 0)
            floatingText("¡ESCUDO!", color: SKColor(red: 0.65, green: 0.90, blue: 1.0, alpha: 1.0))
        case .chili:
            chiliTimer = Balance.chiliTime
            sound.play("pickup", minInterval: 0)
            floatingText("¡PICANTE!", color: Palette.red)
        case .coffee:
            coffeeTimer = Balance.coffeeTime
            sound.play("pickup", minInterval: 0)
            floatingText("¡CAFÉ! CADENCIA +", color: Palette.lantern)
        case .goldenegg:
            sound.play("cofre", minInterval: 0)
            floatingText("¡HUEVO DE ORO! +\(Balance.goldenEggXP) XP")
            burstFeathers(at: player, count: 8, spread: 110)
            gainXP(Balance.goldenEggXP)
        case .bomb:
            detonateBomb()
        case .chest:
            sound.play("cofre", minInterval: 0)
            softHaptic("cofre", intensity: 0.55)
            burstFeathers(at: player, count: 12, spread: 140)
            chestPending = true
        }
        buffHUDTimer = 0
    }

    func detonateBomb() {
        sound.play("bomba", minInterval: 0)
        throttledHaptic(heavyHaptic)
        shake(13)
        showBanner("¡BUM!", sub: "La granja entera lo oyó", color: Palette.lantern)
        spawnRing(at: playerNode.position, radius: max(size.width, size.height) * 0.72,
                  color: Palette.lantern, duration: 0.55, lineWidth: 12, fillAlpha: 0.18)
        spawnRing(at: playerNode.position, radius: 220, color: Palette.yolk,
                  duration: 0.4, lineWidth: 8, fillAlpha: 0.30)
        // Todo lo que se ve en pantalla. Alpha 3: 350 a los normales en vez
        // de muerte instantánea (limpia ratas y zorros, no regala élites ni
        // mapaches tardíos) y 900 a Chef/mini-jefes, sin crítico.
        for enemy in enemies where !enemy.dead {
            let dx = abs(enemy.position.x - playerNode.position.x)
            let dy = abs(enemy.position.y - playerNode.position.y)
            if dx > size.width / 2 + 60 || dy > size.height / 2 + 60 { continue }
            let isBoss = enemy.kind == .chef || enemy.miniBoss != nil
            applyDamage(enemy, isBoss ? Balance.bombChefDamage : Balance.bombDamage,
                        knockback: vScale(vNorm(vSub(enemy.position, playerNode.position)), 420),
                        canCrit: false)
        }
        damageHayInRadius(center: playerNode.position, radius: 300, amount: 60)
    }

    func updateBuffTimers(dt: Double) {
        starTimer = max(0, starTimer - dt)
        magnetTimer = max(0, magnetTimer - dt)
        chiliTimer = max(0, chiliTimer - dt)
        coffeeTimer = max(0, coffeeTimer - dt)
        if shieldTimer > 0 {
            shieldTimer -= dt
            if shieldTimer <= 0 { shieldCharges = 0 }
        }
        buffHUDTimer -= dt
        if buffHUDTimer <= 0 {
            buffHUDTimer = 0.25
            refreshBuffHUD()
        }
    }

    func refreshBuffHUD() {
        var items: [(String, String)] = []
        if starTimer > 0 { items.append(("star", "\(Int(ceil(starTimer)))")) }
        if magnetTimer > 0 { items.append(("magnet", "\(Int(ceil(magnetTimer)))")) }
        if chiliTimer > 0 { items.append(("chili", "\(Int(ceil(chiliTimer)))")) }
        if coffeeTimer > 0 { items.append(("coffee", "\(Int(ceil(coffeeTimer)))")) }
        if shieldCharges > 0 { items.append(("shield", "x\(shieldCharges)")) }
        // Antes esto destruía y recreaba anillos, iconos y etiquetas 4
        // veces/s aunque no cambiara ni un segundo (Alpha 2.2).
        let signature = items.map { $0.0 + $0.1 }.joined(separator: "|")
        if signature == lastBuffSignature { return }
        lastBuffSignature = signature
        buffsNode.removeAllChildren()
        for (index, item) in items.enumerated() {
            let x = CGFloat(index) * 42 + 17
            let ring = SKShapeNode(circleOfRadius: 17)
            ring.fillColor = SKColor(red: 0.04, green: 0.08, blue: 0.10, alpha: 0.78)
            ring.strokeColor = Palette.lantern
            ring.lineWidth = 1.6
            ring.position = CGPoint(x: x, y: 0)
            buffsNode.addChild(ring)
            let icon = makeSprite(item.0, size: 27)
            icon.position = CGPoint(x: x, y: 0)
            icon.zPosition = 1
            buffsNode.addChild(icon)
            let label = makeLabel(item.1, size: 13, color: Palette.cream)
            place(label, at: CGPoint(x: x, y: -27))
            label.zPosition = 1
            buffsNode.addChild(label)
        }
    }

    func openChestChoice() {
        softHaptic("cofre", intensity: 0.55)
        chestChoiceActive = true
        state = .levelUp
        worldNode.isPaused = true
        endJoystick()
        choices = rollChoices()
        sound.play("levelup", minInterval: 0)
        showLevelUpOverlay()
    }

    // MARK: Eventos de la noche

    func updateEvents() {
        a4UpdateEvents()
        for (index, at) in Balance.stampedeAt.enumerated() {
            if !stampedesWarned.contains(index) && elapsed >= at - 2.6 {
                stampedesWarned.insert(index)
                showBanner("ALGO VIENE CORRIENDO...", sub: "Se oyen patas. Muchas patas.",
                           color: Palette.lantern)
                sound.play("horn", minInterval: 0, volume: 0.75)
            }
            if !stampedesDone.contains(index) && elapsed >= at {
                stampedesDone.insert(index)
                foxStampede(index: index)
            }
        }
        if isBloodRun && !ratWaveDone && elapsed >= 750 {
            // Luna Roja 12:30 (entre mini 10:00 y secreto 15:00): marea
            // de 36 ratas en manadas. No pisa evento/mini/final.
            ratWaveDone = true
            var left = 36
            while left > 0 {
                let pack = min(8, left)
                enqueueRatPack(size: pack)
                left -= pack
                if enemies.count + spawnQueue.count >= Balance.maxEnemies { break }
            }
            showBanner("¡MAREA DE RATAS!",
                       sub: "La luna las llama a todas. ¡No te encierres!",
                       color: Palette.red)
            sound.play("horn", minInterval: 0)
            throttledHaptic(heavyHaptic)
            shake(6)
        }
        if !isBloodRun && !bloodMoonAnnounced && elapsed >= Balance.bloodMoonStart {
            bloodMoonAnnounced = true
            bloodMoonActive = true
            showBanner("¡LUNA DE SANGRE!",
                       sub: "Vienen más, y vienen con hambre. Hasta las 14:00.",
                       color: Palette.red)
            sound.play("horn", minInterval: 0)
            throttledHaptic(heavyHaptic)
            shake(6)
        }
        if bloodMoonActive && !bloodMoonEnded && elapsed >= Balance.bloodMoonEnd {
            bloodMoonActive = false
            bloodMoonEnded = true
            showBanner("LA LUNA SE CALMA", sub: "Respira, campeón. Queda noche.",
                       color: Palette.tealFog)
            sound.play("cluck", minInterval: 0)
        }
    }

    /// Oleada de zorros en formación desde UN lado: se ve venir, se puede
    /// rodear, y con una cerca o un granero de por medio es un espectáculo.
    func foxStampede(index: Int) {
        // 7:00 / 17:00 / 27:00, sin pisar hitos de 5 min.
        let count = isBloodRun ? [22, 30, 38][min(index, 2)]
                               : [16, 22, 28][min(index, 2)]
        let side = Int.random(in: 0...3)
        let center = playerNode.position
        let halfW = size.width / 2 + 120
        let halfH = size.height / 2 + 120
        for i in 0..<count {
            if enemies.count + spawnQueue.count >= Balance.maxEnemies { break }
            let row = CGFloat(i / 5)
            let column = CGFloat(i % 5) - 2.0
            var point: CGPoint
            switch side {
            case 0:  point = CGPoint(x: center.x + column * 74, y: center.y + halfH + row * 78)
            case 1:  point = CGPoint(x: center.x + column * 74, y: center.y - halfH - row * 78)
            case 2:  point = CGPoint(x: center.x - halfW - row * 78, y: center.y + column * 92)
            default: point = CGPoint(x: center.x + halfW + row * 78, y: center.y + column * 92)
            }
            // La proyección fuera de sólidos también espera a su frame.
            spawnQueue.append(PendingSpawn(kind: .fox, position: point, resolve: true))
        }
        showBanner("¡ESTAMPIDA DE ZORROS!",
                   sub: index > 0 ? "Vuelven, y son más. ¡A un lado!"
                               : "Todos de golpe. ¡No te quedes en medio!",
                   color: Palette.lantern)
        sound.play("horn", minInterval: 0)
        throttledHaptic(heavyHaptic)
        shake(7)
    }

    // MARK: Smoke test cargado y medición A/B (solo --cluck-smoke, CI)
    //
    // Infraestructura de la etapa 1 + escena final de la etapa 2 (4+4 al
    // máximo, horda al tope 85, Mapache enojado dentro de la ventana en
    // AMBAS fases, y un ejercicio sin medir de mini-jefe/cofre/cartas):
    //
    //  · Dos fases en la MISMA corrida y el mismo build, para no gastar una
    //    aprobación de William en un push solo de medición. A ("legacy"):
    //    sin atlas, capas Z de 2.2, números de daño con topes viejos y sin
    //    políticas, niebla 6/12, chunks ±2, FX 90, anillos sin tope.
    //    B ("alpha3"): todo lo nuevo. Las optimizaciones de CPU que no se
    //    pueden conmutar sin ensuciar producción (radios, steering
    //    cacheado, colas, mazorca madre, fusibles) van en AMBAS: el A/B
    //    SUBESTIMA la mejora total, y hay que decirlo al leer los números.
    //  · 2 s de calentamiento descartados + 12 s medidos por fase, reloj
    //    REAL. Reset completo entre fases. Calidad adaptativa apagada.
    //  · Ventanas de 2 s (nada de acumulados desde el arranque, el fallo de
    //    2.2): fps, media, p50, p95, peor, slow20/33, tiempos por sección
    //    de update + SKActions + resto, conteos y nodos RECURSIVOS (2.2
    //    solo contaba hijos directos: 300 contra ~1.100 de verdad), y
    //    estado= en cada línea para cazar pausas tontas.
    //  · El simulador del runner NO es el iPhone de William (CPU compartida,
    //    GPU distinta, sin térmicas): sirve para regresiones y para el A/B
    //    relativo. La verdad final la dice William jugando.

    func startSmokeRun() {
        print(atlasReport)
        printSafeAreaReport()
        smokeExerciseAlpha31()   // antes de medir: la fase empieza limpia
        fflush(stdout)
        a4SmokeExercise(); fflush(stdout)
        a5SmokeExercise(); fflush(stdout)
        sys51SmokeExercise(); fflush(stdout)
        a51SmokeExercise(); fflush(stdout)
        layout52SmokeExercise(); fflush(stdout)
        smokePhase = 0
        beginSmokePhase(legacy: true)
    }

    /// Campo de pruebas lejos de los chunks cargados: ni pajares ni
    /// graneros que le roben el tiro a una comprobación de rango.
    func smokeCleanField() {
        for enemy in enemies {
            enemy.node.removeFromParent()
            enemy.rangedMark?.removeFromParent()
            enemy.rangedTargetMark?.removeFromParent()
        }
        for shot in a4EnemyShots { shot.node.removeFromParent() }
        a4EnemyShots.removeAll()
        for projectile in projectiles { projectile.node.removeFromParent() }
        for drop in drops { drop.node.removeFromParent() }
        enemies.removeAll()
        projectiles.removeAll()
        drops.removeAll()
        spawnQueue.removeAll()
        boss = nil
        activeMiniBoss = nil
        cornCount = 0
        cornMother = nil
        specialTokenTimer = 0
        playerNode.position = CGPoint(x: 20000, y: 20000)
        cameraNode.position = playerNode.position
        rebuildEnemyGrid()
    }

    /// Ejercicios Alpha 3.1 sin medir, con marcador por sistema. El script
    /// de CI FALLA si falta un "ok" o aparece un FALLO: un ejercicio que
    /// deja de correr en silencio no sirve de nada. Comprobaciones con
    /// tolerancia donde hay azar (varianza de daño), exactas donde la tabla
    /// manda (rangos, HP de Luna, topes).
    func smokeExerciseAlpha31() {
        // 1) Menú e intro en los dos modos, cómo jugar y vuelta. El menú
        //    nunca pasaba por CI y es donde viven los crashes de layout.
        selectedMode = .normal
        showMenu()
        activate("modeBlood")
        let bloodMenu = selectedMode == .bloodMoon
        showHowTo()
        activate("back")
        activate("modeNormal")
        print("SMOKE-APP: A31 menu \(bloodMenu && selectedMode == .normal ? "ok" : "FALLO") intro+selector+como-jugar en \(Int(size.width))x\(Int(size.height))")

        // 2) Rangos reales: lejos NO dispara, cerca sí, en las 4 guns; el
        //    lanzahuevos además calla dentro de su punto ciego.
        startGame()
        smokeCleanField()
        elapsed = 200
        let player = playerNode.position
        let dummy = spawnEnemy(kind: .rat, at: CGPoint(x: player.x + 600, y: player.y))
        dummy.hp = 999999
        dummy.maxHP = 999999
        func moveDummy(_ distance: CGFloat) {
            dummy.position = CGPoint(x: player.x + distance, y: player.y)
            rebuildEnemyGrid()
        }
        func clearProjectiles() {
            for projectile in projectiles { projectile.node.removeFromParent() }
            projectiles.removeAll()
        }
        var rangesOK = true
        var rangeLog: [String] = []
        weapons = [.picotazo: 1, .escopeta: 1]
        cachedOwnedGuns = nil
        cooldowns = [:]
        moveDummy(200); updateShotgun()
        let shotgunFar = projectiles.count
        cooldowns[.escopeta] = 0
        moveDummy(100); updateShotgun()
        let shotgunNear = projectiles.count
        rangesOK = rangesOK && shotgunFar == 0 && shotgunNear == 5
        rangeLog.append("escopeta 200:\(shotgunFar) 100:\(shotgunNear)")
        clearProjectiles()
        weapons = [.picotazo: 1, .rifle: 1]
        cachedOwnedGuns = nil
        cooldowns = [:]
        moveDummy(600); updateRifle()
        let rifleFar = projectiles.count
        cooldowns[.rifle] = 0
        moveDummy(380); updateRifle()
        let rifleNear = projectiles.count
        rangesOK = rangesOK && rifleFar == 0 && rifleNear == 1
        rangeLog.append("rifle 600:\(rifleFar) 380:\(rifleNear)")
        clearProjectiles()
        weapons = [.picotazo: 1, .minigun: 1]
        cachedOwnedGuns = nil
        cooldowns = [:]
        moveDummy(350); updateMinigun()
        let miniFar = projectiles.count
        cooldowns[.minigun] = 0
        moveDummy(200); updateMinigun()
        let miniNear = projectiles.count
        rangesOK = rangesOK && miniFar == 0 && miniNear == 1
        rangeLog.append("minigun 350:\(miniFar) 200:\(miniNear)")
        clearProjectiles()
        weapons = [.picotazo: 1, .lanzahuevos: 1]
        cachedOwnedGuns = nil
        cooldowns = [:]
        moveDummy(100); updateLauncher()
        let blind = projectiles.count
        cooldowns[.lanzahuevos] = 0
        moveDummy(250); updateLauncher()
        let launched = projectiles.count
        cooldowns[.lanzahuevos] = 0
        clearProjectiles()
        moveDummy(500); updateLauncher()
        let launcherFar = projectiles.count
        rangesOK = rangesOK && blind == 0 && launched == 1 && launcherFar == 0
        rangeLog.append("lanzahuevos 100ciego:\(blind) 250:\(launched) 500:\(launcherFar)")
        // Y el proyectil muere EN la tabla, no un frame después.
        clearProjectiles()
        moveDummy(3000)
        fireBullet(angle: 0, speed: 980, damage: 10, range: 405, pierce: 0, knock: 0)
        var bulletTravel: CGFloat = 0
        var falloffOK = false
        if let bullet = projectiles.last {
            for _ in 0..<80 {
                updateProjectiles(dt: 0.016)
                if bullet.dead { break }
            }
            bulletTravel = bullet.travelledTotal
            bullet.maxRange = 160
            bullet.falloffStart = 88
            bullet.falloffMin = Balance.shotgunFalloffEnd
            bullet.travelledTotal = 80
            let close = falloffMult(bullet)
            bullet.travelledTotal = 160
            falloffOK = abs(close - 1.0) < 0.001
                && abs(falloffMult(bullet) - 0.45) < 0.001
        }
        rangesOK = rangesOK && abs(bulletTravel - 405) < 0.6 && falloffOK
        print("SMOKE-APP: A31 rangos \(rangesOK ? "ok" : "FALLO") \(rangeLog.joined(separator: " · ")) balaMuereEn=\(Int(bulletTravel)) falloff=\(falloffOK)")

        // 3) Especiales: zorro armado dispara (ya no salta; el salto es
        // del Zorro Alfa), picado de murciélago, topes, placa y manada.
        smokeCleanField()
        elapsed = 200
        let fox = spawnEnemy(kind: .fox, at: CGPoint(x: player.x, y: player.y + 260))
        fox.hp = 999999; fox.maxHP = 999999; fox.age = 5; fox.chargeTimer = 0
        fox.rangedCooldown = 0
        var sawTelegraph = false
        var sawLeap = false
        var maxLeap: CGFloat = 0
        for _ in 0..<120 {
            updateEnemies(dt: 0.016)
            a4UpdateEnemyShots(dt: 0.016)
            if fox.rangedTelegraph > 0 { sawTelegraph = true }
            if fox.chargeTimeLeft > 0 { sawLeap = true }
            maxLeap = max(maxLeap, fox.leapHeight)
            if fox.rangedShotsFired > 0 { break }
        }
        let foxShot = fox.rangedWeapon == .rifle && fox.rangedShotsFired > 0 && !sawLeap
        smokeCleanField()
        elapsed = 200
        let bat = spawnEnemy(kind: .bat, at: CGPoint(x: player.x + 240, y: player.y))
        bat.hp = 999999; bat.maxHP = 999999; bat.age = 5; bat.chargeTimer = 0
        var sawDive = false
        for _ in 0..<120 {
            updateEnemies(dt: 0.016)
            if bat.chargeTimeLeft > 0 { sawDive = true }
        }
        smokeCleanField()
        elapsed = 200
        for i in 0..<8 {
            let angle = CGFloat(i) / 8.0 * CGFloat.pi * 2
            let wolf = spawnEnemy(kind: .bat, at: CGPoint(
                x: player.x + cos(angle) * 260, y: player.y + sin(angle) * 260))
            wolf.hp = 999999; wolf.maxHP = 999999; wolf.age = 5; wolf.chargeTimer = 0
            wolf.speed = 0   // quietos en rango: se mide el tope, no la persecucion
        }
        var maxActive = 0
        for _ in 0..<200 {
            specialTokenTimer = 0   // token forzado: lo que se mide es el TOPE
            updateEnemies(dt: 0.016)
            let active = enemies.filter {
                $0.telegraphTimer > 0 || $0.chargeTimeLeft > 0
            }.count
            maxActive = max(maxActive, active)
        }
        smokeCleanField()
        let raccoon = spawnEnemy(kind: .raccoon,
                                 at: CGPoint(x: player.x + 200, y: player.y))
        raccoon.maxHP = 100000; raccoon.hp = 100000
        raccoon.facingAngle = Double.pi   // mirando al pollo
        applyDamage(raccoon, 100, canCrit: false, source: player)
        let frontLoss = 100000 - raccoon.hp
        raccoon.hp = 100000; raccoon.guardAbsorbed = 0
        applyDamage(raccoon, 100, canCrit: false,
                    source: CGPoint(x: player.x + 420, y: player.y))
        let backLoss = 100000 - raccoon.hp
        raccoon.maxHP = 1000; raccoon.hp = 100000; raccoon.guardAbsorbed = 0
        applyDamage(raccoon, 1000, canCrit: false, source: player)
        let guardBroke = raccoon.guardBrokenTimer > 0
        smokeCleanField()
        enqueueRatPack(size: 6, at: CGPoint(x: player.x + 520, y: player.y))
        drainSpawnQueue()
        drainSpawnQueue()
        let packRats = enemies.filter { $0.kind == .rat }
        let packIDs = Set(packRats.map { $0.packID })
        let specialsOK = sawTelegraph && foxShot && sawDive
            && maxActive <= Balance.specialMaxActive && maxActive >= 3
            && frontLoss < 50 && backLoss > 110 && guardBroke
            && packRats.count == 6 && packIDs.count == 1
        print("SMOKE-APP: A31 especiales \(specialsOK ? "ok" : "FALLO") telegrafo=\(sawTelegraph) zorroRifle=\(foxShot) picado=\(sawDive) topeVisto=\(maxActive)/\(Balance.specialMaxActive) placa frente=\(Int(frontLoss)) espalda=\(Int(backLoss)) rota=\(guardBroke) manada=\(packRats.count)")

        // 4) Otra mano: x3 en 30 min, compartidas; sin manos no cobra
        // ni en cofre.
        smokeCleanField()
        weapons = [.picotazo: 1]
        passives = [:]
        cachedOwnedGuns = nil
        rerollsLeft = Balance.rerollsPerRun
        pendingLevels = 0
        chestChoiceActive = false
        state = .levelUp
        worldNode.isPaused = true
        choices = rollChoices()
        showLevelUpOverlay()
        activate("reroll")
        activate("reroll")
        let afterTwo = rerollsLeft
        activate("reroll")
        openChestChoice()
        activate("reroll")
        let rerollOK = afterTwo == Balance.rerollsPerRun - 2
            && rerollsLeft == 0 && choices.count == 3
        print("SMOKE-APP: A31 reroll \(rerollOK ? "ok" : "FALLO") tras2=\(afterTwo) enCofre=\(rerollsLeft) cartas=\(choices.count) slots=\(Balance.maxWeapons)+\(Balance.maxPassives)")
        if let choice = choices.first { applyChoice(choice) }

        // 5) Flechas: mini-jefe y cofre lejos se ven; encima, se apagan.
        smokeCleanField()
        state = .playing
        worldNode.isPaused = false
        var arrowsOK = false
        var farArrows = 0
        var nearArrows = -1
        if let spec = Balance.miniBosses.first {
            let mini = spawnMiniBoss(spec, at: CGPoint(x: player.x + 900, y: player.y))
            dropPickup(.chest, at: CGPoint(x: player.x - 900, y: player.y))
            updateEdgeArrows()
            farArrows = edgeArrows.filter { !$0.node.isHidden }.count
            mini.position = CGPoint(x: player.x + 50, y: player.y)
            drops.first { $0.kind == .chest }?.node.position =
                CGPoint(x: player.x - 50, y: player.y)
            updateEdgeArrows()
            nearArrows = edgeArrows.filter { !$0.node.isHidden }.count
            arrowsOK = farArrows == 2 && nearArrows == 0
        }
        print("SMOKE-APP: A31 flechas \(arrowsOK ? "ok" : "FALLO") lejos=\(farArrows) enPantalla=\(nearArrows)")

        // 6) Luna de Sangre: multiplicadores exactos, maíz fraccional,
        //    puntos x3, pausa y resultados con distintivo.
        selectedMode = .bloodMoon
        startGame()
        smokeCleanField()
        elapsed = 0
        let bloodFox = spawnEnemy(kind: .fox,
                                  at: CGPoint(x: player.x + 300, y: player.y))
        var lunaOK = isBloodRun
            && abs(bloodFox.maxHP - 38 * Balance.lunaHPMult
                   * (bloodFox.ranged ? 0.90 : 1.0)) < 0.01
            && abs(bloodFox.damage - 13 * Balance.lunaDamageMult) < 0.01
        var miniHP: Double = 0
        if let spec = Balance.miniBosses.first {
            miniHP = spawnMiniBoss(spec, at: CGPoint(x: player.x + 520, y: player.y)).maxHP
            lunaOK = lunaOK && abs(miniHP - 5676) < 0.01   // 4300 x1,32 Luna
        }
        let chef = spawnEnemy(kind: .chef, at: CGPoint(x: player.x + 760, y: player.y))
        boss = chef
        lunaOK = lunaOK && chef.maxHP >= Balance.lunaBossHP
            && chef.damage == Balance.lunaBossDamage
            && chef.speed == Balance.lunaBossSpeed
            && contactIFramesNow == Balance.lunaContactIFrames
            && heartHealNow == Balance.lunaHeartHeal
        for _ in 0..<7 { gainCornXP(1) }   // 7 granos x1,30 = 9: nivel 2
        kills = 100
        lunaOK = lunaOK && level == 2 && score == 3600 && Balance.maxEnemies == 85
        print("SMOKE-APP: A31 luna \(lunaOK ? "ok" : "FALLO") zorroHP=\(String(format: "%.2f", bloodFox.maxHP)) miniHP=\(Int(miniHP)) chef=\(Int(chef.maxHP))/\(Int(chef.damage))/\(Int(chef.speed)) nivel=\(level) puntos=\(score) tope=\(Balance.maxEnemies) sinEvento430=true")
        showPause()
        endedInVictory = false
        state = .ended
        showEndOverlay()
        selectedMode = .normal
        UserDefaults.standard.set(false, forKey: "cluck.bloodMode")
    }

    func beginSmokePhase(legacy: Bool) {
        // 3.1: A = legacy normal (comparación histórica), B = LUNA DE
        // SANGRE con todo lo nuevo: 85 al tope, 6 especiales posibles,
        // placas, manadas y flechas. Es el peor caso que William puede
        // pedirle al iPhone, y cabe en el mismo timeout de 90 s.
        selectedMode = legacy ? .normal : .bloodMoon
        legacyPerfMode = legacy
        qualityLevel = legacy ? 0 : (forcedQuality ?? 0)
        frameCache.removeAll()   // los ciclos apuntan a la otra fuente
        if legacy {
            // Que la fase A no pague decodificar PNGs dentro de la medición.
            for name in GameScene.fieldAtlasNames { _ = looseTex(name) }
        }
        smokePhaseTime = 0
        perfFrameTimes.removeAll()
        perfPhaseFrameTimes.removeAll()
        perfSections.removeAll()
        perfPhaseSections.removeAll()
        perfUpdateSum = 0
        perfPhaseUpdateSum = 0
        perfWindowTime = 0
        perfUpdateEnd = 0
        perfActionsEnd = 0
        sound.resetStats()   // snd* de CLUCK_PERF: acumulado de ESTA fase

        startGame()
        // Peor caso Alpha 3 de verdad, IGUAL en las dos fases (si no, el A/B
        // no compara nada): 4 armas + 4 pasivas al máximo con la build más
        // pesada en CPU/FX que permiten los slots —huevos que rebotan y
        // explotan, tornado con daño continuo, minigun a 12,8 tiros/s y
        // picotazo; imán 5 con el maíz pre-sembrado volando y trébol 5 con
        // críticos escribiendo números—, horda tardía al tope de 85 y un
        // mini-jefe en pie DENTRO de la ventana medida.
        weapons = [.picotazo: 3, .huevos: 3, .tornado: 3, .minigun: 3]
        passives = [.patas: 3, .corazon: 3, .iman: 3, .suerte: 3]
        cachedOwnedGuns = nil
        level = 26
        elapsed = 425                 // minuto 7: vida y ritmo de verdad
        surgesDone = [2, 7]
        stampedesDone = [0, 1]
        stampedesWarned = [0, 1]
        bloodMoonAnnounced = true
        bloodMoonEnded = true
        ratWaveDone = true
        bossWarned = true
        nextMiniBossIndex = Balance.miniBosses.count   // el reloj no mete otro
        smokeExerciseBossAndCards()
        // Y ahora sí, todo al máximo para medir.
        weapons = [.picotazo: 5, .huevos: 5, .tornado: 5, .minigun: 5]
        passives = [.patas: 5, .corazon: 5, .iman: 5, .suerte: 5]
        cachedOwnedGuns = nil
        hp = maxHP
        // Mini-jefe medido: Mapache Blindado ya enojado (45 % de una vida x3,
        // como la horda, para que aguante la fase), con pisotón, anillo y
        // barra del HUD trabajando en ambas fases por igual.
        if let spec = Balance.miniBosses.first(where: { $0.kind == .mapacheBlindado }) {
            let mini = spawnMiniBoss(spec, at: CGPoint(x: playerNode.position.x + 260,
                                                       y: playerNode.position.y + 120))
            mini.maxHP *= 3
            mini.hp = mini.maxHP * 0.45
            mini.stompTimer = 1.0
        }
        refreshWeaponIcons()
        topUpSmokeHorde()
        // Maíz pre-sembrado: en 2.2 el smoke medía con 12-20 drops y la
        // partida real tapa el suelo. 140 pedidos; el tope nuevo hará lo suyo.
        for i in 0..<140 {
            let angle = CGFloat(i) * 2.39996
            let radius: CGFloat = 220 + CGFloat(i % 7) * 70
            dropCorn(at: CGPoint(x: cos(angle) * radius, y: sin(angle) * radius),
                     value: 1 + i % 4)
        }
        print("SMOKE-APP: fase \(legacy ? "A-legacy" : "B-luna31"), enemigos \(enemies.count), props \(props.count), chunks \(loadedChunks.count), maiz \(cornCount), nodos \(recursiveNodeCount(self)), estado=\(stateName)")
    }

    /// Ejercicio SIN medir (antes del calentamiento, idéntico en A y B):
    /// cartas con los slots 4+4 llenos, un mini-jefe que suelta adds, muere,
    /// deja cofre, y el cofre se abre y se elige carta. Si algo de Alpha 3
    /// crashea o deja el juego en pausa, que sea aquí y se vea en el log,
    /// no en el iPhone de William a las 7:35 de la noche.
    func smokeExerciseBossAndCards() {
        let full = rollChoices()
        print("SMOKE-APP: cartas slots llenos=\(full.count) [\(full.map { $0.title }.joined(separator: ", "))]")
        guard let spec = Balance.miniBosses.first(where: { $0.kind == .murcielagoMayor })
        else { return }
        let bat = spawnMiniBoss(spec, at: CGPoint(x: playerNode.position.x + 300,
                                                  y: playerNode.position.y))
        bat.hp = bat.maxHP * 0.60
        updateEnemies(dt: 0.016)      // cruza el 66 %: adds XP 0 a la cola
        drainSpawnQueue()
        let adds = enemies.filter { $0.kind == .bat && $0.miniBoss == nil }.count
        applyDamage(bat, 999999, canCrit: false)
        cleanupDead()                 // cofre + corazón + maíz + banner
        let chest = drops.first { $0.kind == .chest && !$0.dead }
        print("SMOKE-APP: mini-jefe adds=\(adds) derrotados=\(miniBossesDefeated) cofre=\(chest != nil) activo=\(activeMiniBoss != nil)")
        if let chest = chest {
            chest.dead = true
            chest.node.removeFromParent()
            collectDrop(chest)
            drops.removeAll { $0.dead }
        }
        if chestPending {
            chestPending = false
            openChestChoice()         // overlay de cofre con slots llenos
            activate("reroll")        // otra mano dentro del cofre, en ambas fases
            if let choice = choices.first { applyChoice(choice) }
        }
        pendingLevels = 0
        chestPending = false
        print("SMOKE-APP: cofre abierto y elegido, estado=\(stateName), armas=\(weapons.count), pasivas=\(passives.count)")
    }

    /// Horda sostenida sin picos artificiales: la reposición entra a
    /// <=3/frame (en 2.2 topUp metía decenas de golpe cada 1,5 s DENTRO de
    /// la medición). HP x3 para que no se derrita, pero que mueran: queremos
    /// muertes, maíz y FX reales.
    func topUpSmokeHorde(maxBorn: Int = Int.max) {
        let kinds: [EnemyKind] = [.rat, .fox, .bat, .raccoon, .rat, .fox, .bat, .rat]
        var index = enemies.count + frameCount
        var born = 0
        while enemies.count < Balance.maxEnemies && born < maxBorn {
            let angle = CGFloat(index) * 2.39996   // ángulo dorado: anillo sin filas
            let radius: CGFloat = 250 + CGFloat(index % 5) * 72
            let point = CGPoint(x: playerNode.position.x + cos(angle) * radius,
                                y: playerNode.position.y + sin(angle) * radius)
            let enemy = spawnEnemy(kind: kinds[index % kinds.count],
                                   at: resolveCollision(point, radius: 24))
            enemy.hp *= 3
            enemy.maxHP *= 3
            index += 1
            born += 1
        }
    }

    func updateSmoke(dt: Double, raw: Double) {
        smokeClock += dt
        smokePhaseTime += raw > 0 ? raw : dt   // reloj real, no el clampado
        hp = maxHP                    // el pollo de CI es inmortal a propósito
        coffeeTimer = max(coffeeTimer, 2.0)    // cadencia de peor caso
        if elapsed > 490 { elapsed = 460 }     // ni El Chef ni el fin cortan la fase
        // Corre y gira: chunks, colisión, cámara y suelo trabajan de verdad.
        let angle = CGFloat(smokeClock * 0.45)
        joystickVector = CGPoint(x: cos(angle), y: sin(angle))
        if smokePhase < 2 { topUpSmokeHorde(maxBorn: 3) }

        if smokePhaseTime >= 14.0 && smokePhase < 2 {
            printPerfSummary()
            if smokePhase == 0 {
                smokePhase = 1
                beginSmokePhase(legacy: false)
            } else {
                smokePhase = 2
                print("SMOKE-APP: medicion terminada, estado=\(stateName)")
                printSafeAreaReport()
            }
        }
    }

    func recursiveNodeCount(_ node: SKNode) -> Int {
        var total = 1
        for child in node.children { total += recursiveNodeCount(child) }
        return total
    }

    func recordPerf(frame: Double, update: Double) {
        if !perfMeasuring || frame <= 0 || frame >= 1 { return }
        perfFrameTimes.append(frame)
        perfPhaseFrameTimes.append(frame)
        perfUpdateSum += update
        perfPhaseUpdateSum += update
        perfWindowTime += frame
        if perfWindowTime >= 2.0 {
            print(perfLine("CLUCK_PERF", times: perfFrameTimes,
                           updateSum: perfUpdateSum, sections: perfSections))
            perfFrameTimes.removeAll()
            perfSections.removeAll()
            perfUpdateSum = 0
            perfWindowTime = 0
        }
    }

    func printPerfSummary() {
        if !perfFrameTimes.isEmpty {
            print(perfLine("CLUCK_PERF", times: perfFrameTimes,
                           updateSum: perfUpdateSum, sections: perfSections))
            perfFrameTimes.removeAll()
            perfSections.removeAll()
            perfUpdateSum = 0
            perfWindowTime = 0
        }
        print(perfLine("CLUCK_PERF_RESUMEN", times: perfPhaseFrameTimes,
                       updateSum: perfPhaseUpdateSum, sections: perfPhaseSections))
    }

    func perfLine(_ prefix: String, times: [Double], updateSum: Double,
                  sections: [String: Double]) -> String {
        let frames = max(1, times.count)
        let total = max(0.001, times.reduce(0, +))
        let sorted = times.sorted()
        func percentile(_ p: Double) -> Double {
            if sorted.isEmpty { return 0 }
            return sorted[min(sorted.count - 1, Int(Double(sorted.count) * p))] * 1000
        }
        func section(_ name: String) -> Double {
            (sections[name] ?? 0) / Double(frames) * 1000
        }
        // snd*: CoreAudio medido DENTRO de su cola (ronda 2), acumulado de
        // la fase. Si sndMs/sndMax son grandes y arm/pro/dro ya no, el audio
        // era la causa y ya no está en el frame; si sndMs es pequeño, la
        // sospecha era falsa y toca mirar otra cosa. Sin esto, opinar.
        let snd = sound.stats()
        return String(
            format: "%@ fase=%@ t=%.1f frames=%ld fps=%.1f frameMed=%.1f p50=%.1f p95=%.1f peor=%.1f slow20=%ld slow33=%ld upd=%.2f ene=%.2f arm=%.2f pro=%.2f dro=%.2f env=%.2f hud=%.2f act=%.2f fin=%.2f enemigos=%ld props=%ld chunks=%ld proy=%ld maiz=%ld drops=%ld fx=%ld etiq=%ld nodos=%ld calidad=%ld sndN=%ld sndMs=%.2f sndMax=%.1f sndNew=%ld sndDrop=%ld estado=%@",
            prefix, smokePhase == 0 ? "A-legacy" : "B-luna31", max(0, smokePhaseTime - 2.0), times.count,
            Double(times.count) / total, total / Double(frames) * 1000,
            percentile(0.50), percentile(0.95), (sorted.last ?? 0) * 1000,
            times.filter { $0 > 0.020 }.count, times.filter { $0 > 0.033 }.count,
            updateSum / Double(frames) * 1000,
            section("ene"), section("arm"), section("pro"), section("dro"),
            section("env"), section("hud"), section("act"), section("fin"),
            enemies.count, props.count, loadedChunks.count, projectiles.count,
            cornCount, drops.count, fxAlive, damageNumbersAlive,
            recursiveNodeCount(self), qualityLevel,
            snd.plays, snd.meanMs, snd.maxMs, snd.created, snd.dropped, stateName)
    }
}
