import SpriteKit
import UIKit
import CoreText

// MARK: - Cluck or Die · Alpha 2.2 (0.2.2)
//
// Horde survivor nocturno en SpriteKit puro, sin dependencias.
// Eres el último pollo de la granja: 10 minutos de zorros, ratas, mapaches
// y murciélagos, maíz dorado, 6 armas, 5 pasivas y, a las 8:30, El Chef.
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
// Niveles 1...5 por arma. Balance generoso a propósito: los primeros minutos
// son fáciles y divertidos, y una corrida razonable eligiendo mejoras con
// cabeza llega a El Chef con daño de sobra para ganarle.

enum Balance {
    static let runSeconds: Double = 600          // 10:00 de noche
    static let bossAt: Double = 510              // El Chef entra a las 8:30
    static let bossWarnAt: Double = 495
    // Alpha 2.2: el presupuesto de rendimiento manda. La presión extra viene
    // de vida/velocidad/élites, no de amontonar más nodos: el tope BAJA.
    static let maxEnemies: Int = 110
    static let bossHP: Double = 7200

    // Pollo
    static let playerHP: Double = 100
    static let playerSpeed: CGFloat = 215
    static let playerRadius: CGFloat = 18   // menor que el arte (72 pt): perdona

    // 1) Picotazo Relámpago
    static let peckDamage:   [Double] = [15, 21, 28, 37, 50]
    static let peckCooldown: [Double] = [0.55, 0.50, 0.45, 0.40, 0.33]
    static let peckRange:    [Double] = [132, 140, 148, 158, 172]
    static let peckTargets:  [Int]    = [1, 2, 2, 3, 4]

    // 2) Huevos Explosivos (rebotan de enemigo en enemigo)
    static let eggDamage:   [Double] = [20, 28, 38, 52, 72]
    static let eggCooldown: [Double] = [1.60, 1.45, 1.30, 1.15, 0.95]
    static let eggCount:    [Int]    = [1, 1, 2, 2, 3]
    static let eggBounces:  [Int]    = [1, 2, 2, 3, 4]   // rebotes EXTRA tras el primer golpe
    static let eggRadius:   [Double] = [76, 84, 92, 102, 118]

    // 3) Plumas Boomerang
    static let featherDamage:   [Double] = [13, 18, 25, 34, 46]
    static let featherCooldown: [Double] = [2.20, 2.00, 1.80, 1.60, 1.35]
    static let featherCount:    [Int]    = [2, 3, 3, 4, 6]
    static let featherRange:    [Double] = [245, 265, 285, 310, 345]

    // 4) Cacareo Sónico (daña y empuja fuerte)
    static let cluckDamage:   [Double] = [12, 18, 26, 36, 52]
    static let cluckCooldown: [Double] = [3.00, 2.80, 2.50, 2.20, 1.80]
    static let cluckRadius:   [Double] = [138, 158, 180, 208, 248]
    static let cluckKnock:    [Double] = [320, 360, 410, 470, 560]

    // 5) Pollitos Valientes (orbitan y disparan maíz)
    static let chickDamage:   [Double] = [9, 13, 18, 24, 33]
    static let chickCooldown: [Double] = [0.90, 0.82, 0.74, 0.66, 0.55]
    static let chickCount:    [Int]    = [1, 2, 2, 3, 4]

    // 6) Tornado de Plumas (daño por segundo)
    static let tornadoDPS:    [Double] = [18, 26, 36, 50, 72]
    static let tornadoCount:  [Int]    = [1, 1, 2, 2, 3]
    static let tornadoRadius: [Double] = [66, 74, 82, 92, 106]

    // 7) Escopeta de Maíz (perdigones cortos en abanico, empuja fuerte)
    static let shotgunDamage:   [Double] = [7, 9, 12, 16, 22]     // por perdigón
    static let shotgunCooldown: [Double] = [1.15, 1.05, 0.95, 0.85, 0.72]
    static let shotgunPellets:  [Int]    = [5, 6, 7, 9, 11]
    static let shotgunRange:    [Double] = [235, 250, 270, 290, 320]

    // 8) Rifle de Huevos (rápido, preciso; atraviesa a niveles altos)
    static let rifleDamage:   [Double] = [18, 25, 34, 46, 62]
    static let rifleCooldown: [Double] = [0.62, 0.55, 0.48, 0.42, 0.34]
    static let riflePierce:   [Int]    = [0, 0, 1, 2, 3]          // enemigos extra que atraviesa

    // 9) Minigun de Plumas (cadencia altísima, daño bajo, leve dispersión)
    static let minigunDamage:   [Double] = [4, 5.5, 7.5, 10, 14]
    static let minigunCooldown: [Double] = [0.16, 0.14, 0.12, 0.10, 0.082]

    // 10) Lanzahuevos (granadas en arco, área grande; vuela SOBRE cercas y props)
    static let launcherDamage:   [Double] = [34, 46, 62, 84, 115]
    static let launcherCooldown: [Double] = [1.90, 1.75, 1.60, 1.45, 1.25]
    static let launcherCount:    [Int]    = [1, 1, 2, 2, 3]
    static let launcherRadius:   [Double] = [105, 118, 132, 148, 170]

    // Alpha 2: slots, dash, pajares, buffs y eventos
    static let maxWeapons: Int = 6              // picotazo + 5 a elegir: build con identidad
    static let dashCooldown: Double = 2.2
    static let dashTime: Double = 0.18
    static let dashSpeed: CGFloat = 880
    static let dashIFrames: Double = 0.30
    static let hayHP: Double = 50   // hay menos pajares: que cada uno se rompa con gusto
    static let hayGoldHP: Double = 90
    static let hayGoldChance: Double = 0.08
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
    static let bombChefDamage: Double = 480
    static let goldenEggXP: Int = 25
    static let pickupLife: Double = 26.0
    static let stampedeAt: [Double] = [150, 360]        // 2:30 y 6:00
    static let bloodMoonStart: Double = 270             // 4:30
    static let bloodMoonEnd: Double = 330               // 5:30
    static let bloodMoonSpawnMult: Double = 1.55
    static let chunkSize: CGFloat = 560

    // Enemigos por segundo en cada minuto (0...9). El último minuto baja un
    // poco para que la pelea con El Chef sea una pelea, no una avalancha.
    // Alpha 2.2 (un poco más serio): minuto 0 idéntico y el 1 casi, para que
    // los primeros 60-90 s sigan amables; del 2 en adelante, +5-9 % de ritmo.
    static let spawnRate: [Double] = [0.85, 1.30, 1.90, 2.60, 3.30,
                                      4.10, 4.90, 5.70, 6.30, 4.50]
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

enum EnemyKind {
    case rat, fox, bat, raccoon, chef
}

enum WeaponID: String, CaseIterable {
    case picotazo, huevos, plumas, cacareo, pollitos, tornado
    case escopeta, rifle, minigun, lanzahuevos
}

extension WeaponID {
    var isGun: Bool {
        switch self {
        case .escopeta, .rifle, .minigun, .lanzahuevos: return true
        case .picotazo, .huevos, .plumas, .cacareo, .pollitos, .tornado: return false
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
    var hpBarWidth: CGFloat = 40
    // Solo El Chef:
    var chargeTimer: Double = 5.0
    var telegraphTimer: Double = 0
    var chargeTimeLeft: Double = 0
    var chargeDirection: CGPoint = CGPoint.zero
    var summonTimer: Double = 11.0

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

final class ChickAlly {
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
    private let worldNode = SKNode()
    private let cameraNode = SKCameraNode()
    private let hudNode = SKNode()
    private let overlayNode = SKNode()
    private var groundTiles: [SKSpriteNode] = []
    private var groundCols: Int = 0
    private var groundRows: Int = 0
    private let tileSize: CGFloat = 170

    // Pollo
    private let playerNode = SKNode()
    private var playerSprite = SKSpriteNode()
    private var playerBaseScaleX: CGFloat = 1
    private var playerGlow = SKSpriteNode()
    private var facing: CGFloat = 1
    private var flipTimer: Double = 0
    private var isMoving: Bool = false
    private var walkPhase: Double = 0        // ciclos de zancada, por distancia real
    private var playerFrame: Int = 0
    private var peckLunge: CGPoint = CGPoint.zero
    private var recoilKick: CGPoint = CGPoint.zero

    // Estado de la corrida
    private var state: GameState = .menu
    private var didSetup: Bool = false
    private var lastUpdateTime: TimeInterval = 0
    private var elapsed: Double = 0
    private var kills: Int = 0
    private var scoreBonus: Int = 0
    private var level: Int = 1
    private var xp: Int = 0
    private var xpNeeded: Int = 4
    private var pendingLevels: Int = 0
    private var hp: Double = Balance.playerHP
    private var invulnTimer: Double = 0
    private var playerFlashTimer: Double = 0
    private var weapons: [WeaponID: Int] = [:]
    private var passives: [PassiveID: Int] = [:]
    private var cooldowns: [WeaponID: Double] = [:]
    private var choices: [LevelChoice] = []
    private var choiceLevelShown: Int = 1
    private var endedInVictory: Bool = false
    private var newRecord: Bool = false

    // Entidades
    private var enemies: [Enemy] = []
    private var projectiles: [Projectile] = []
    private var drops: [Drop] = []
    private var chicks: [ChickAlly] = []
    private var tornados: [TornadoUnit] = []
    private var props: [Prop] = []
    private var loadedChunks: Set<ChunkKey> = []
    private var chunkTimer: Double = 0
    private var fogNodes: [SKSpriteNode] = []
    private var fireflies: [SKSpriteNode] = []
    // Rejillas espaciales (Alpha 2.2): props por chunk y enemigos por celda
    // de 110 pt. Antes cada enemigo recorría TODOS los props cargados (~200)
    // dos veces por frame y la separación era O(n²) con n=120.
    private var propsByChunk: [ChunkKey: [Prop]] = [:]
    private var enemyGrid: [ChunkKey: [Enemy]] = [:]
    private var frameCache: [String: [SKTexture]] = [:]
    private var fxAlive: Int = 0
    private var damageLabelPool: [SKLabelNode] = []
    private var gunAimTimer: Double = 0
    private var gunAimAngle: CGFloat? = nil
    private var ambientTimer: Double = 0
    private var lastGroundBase: CGPoint = CGPoint(x: 1e9, y: 1e9)
    private var lastTimerSecond: Int = -1
    private var lastBuffSignature: String = "\u{1}"
    // Solo --cluck-smoke (CI): horda cargada + medición CLUCK_PERF.
    private var smokeMode: Bool = false
    private var smokeClock: Double = 0
    private var smokeTopUp: Double = 0
    private var perfFrames: Int = 0
    private var perfFrameSum: Double = 0
    private var perfFrameWorst: Double = 0
    private var perfSlow20: Int = 0
    private var perfSlow33: Int = 0
    private var perfUpdateSum: Double = 0
    private var perfUpdateWorst: Double = 0
    private var perfReportTimer: Double = 0
    private let ambientOverlay = SKSpriteNode(color: SKColor.clear, size: CGSize(width: 10, height: 10))

    // Alpha 2: arma visible, dash, buffs y eventos
    private var gunSprite: SKSpriteNode? = nil
    private var gunShown: WeaponID? = nil
    private var lastGun: WeaponID? = nil
    private var gunBaseScaleX: CGFloat = 1
    private var gunBaseScaleY: CGFloat = 1
    private var gunAngle: CGFloat = 0
    private var recoilTimer: Double = 0
    private var muzzleFlash = SKSpriteNode()
    private var shieldRing = SKShapeNode(circleOfRadius: 46)
    private var lastMoveDirection = CGPoint(x: 1, y: 0)
    private var dashTimer: Double = 0
    private var dashCooldownTimer: Double = 0
    private var dashDirection = CGPoint(x: 1, y: 0)
    private var dashTrailTimer: Double = 0
    private var starTimer: Double = 0
    private var magnetTimer: Double = 0
    private var chiliTimer: Double = 0
    private var coffeeTimer: Double = 0
    private var shieldTimer: Double = 0
    private var shieldCharges: Int = 0
    private var stampedesDone: Set<Int> = []
    private var stampedesWarned: Set<Int> = []
    private var bloodMoonActive: Bool = false
    private var bloodMoonAnnounced: Bool = false
    private var bloodMoonEnded: Bool = false
    private var chestPending: Bool = false
    private var chestChoiceActive: Bool = false
    private var showingHowTo: Bool = false
    private var splashFinished: Bool = false
    private var buffHUDTimer: Double = 0
    private let buffsNode = SKNode()
    private let dashButton = SKNode()
    private var dashFill = SKShapeNode(circleOfRadius: 38)
    private var dashIcon = SKSpriteNode()
    private var playerBaseScaleY: CGFloat = 1
    private var nextEnemyID: Int = 1
    private var chickAngle: Double = 0

    // Ritmo de la noche
    private var spawnAccumulator: Double = 0
    private var surgesDone: Set<Int> = []
    private var bossWarned: Bool = false
    private var bossSpawned: Bool = false
    private var boss: Enemy? = nil
    private var shakeTimer: Double = 0
    private var shakeMagnitude: CGFloat = 0
    private var damageNumbersAlive: Int = 0

    // Entrada
    private var buttons: [(id: String, node: SKNode)] = []
    private var joystickTouch: UITouch? = nil
    private var joystickOrigin: CGPoint = CGPoint.zero
    private var joystickVector: CGPoint = CGPoint.zero
    private let joystickBase = SKShapeNode(circleOfRadius: 62)
    private let joystickKnob = SKShapeNode(circleOfRadius: 27)

    // HUD
    private var hpBack = SKSpriteNode()
    private var hpFill = SKSpriteNode()
    private var hpLabel = SKLabelNode()
    private var xpBack = SKSpriteNode()
    private var xpFill = SKSpriteNode()
    private var levelLabel = SKLabelNode()
    private var timerLabel = SKLabelNode()
    private var timerPill = SKShapeNode()
    private var killsLabel = SKLabelNode()
    private var killsIcon = SKSpriteNode()
    private let pauseButton = SKNode()
    private let bossBarNode = SKNode()
    private var bossBack = SKSpriteNode()
    private var bossFill = SKSpriteNode()
    private var bossNameLabel = SKLabelNode()
    private let weaponIconsNode = SKNode()
    private var bannerLabel = SKLabelNode()
    private var bannerSubLabel = SKLabelNode()
    private var hpBarWidth: CGFloat = 128
    private var xpBarWidth: CGFloat = 300
    private var bossBarWidth: CGFloat = 300

    // Servicios
    private let sound = SoundEngine()
    private var textureCache: [String: SKTexture] = [:]
    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let mediumHaptic = UIImpactFeedbackGenerator(style: .medium)
    private let heavyHaptic = UIImpactFeedbackGenerator(style: .heavy)
    private let notifyHaptic = UINotificationFeedbackGenerator()

    // MARK: Estadísticas derivadas (pasivas aplicadas)

    private func weaponLevel(_ id: WeaponID) -> Int { weapons[id] ?? 0 }
    private func passiveLevel(_ id: PassiveID) -> Int { passives[id] ?? 0 }

    private var maxHP: Double {
        Balance.playerHP + Double(passiveLevel(.corazon)) * 20.0
    }
    private var playerSpeed: CGFloat {
        let chili: CGFloat = chiliTimer > 0 ? 1.30 : 1.0
        return Balance.playerSpeed * (1.0 + CGFloat(passiveLevel(.patas)) * 0.08) * chili
    }
    private var magnetRadius: CGFloat {
        if magnetTimer > 0 { return 1100 }
        return 95.0 + CGFloat(passiveLevel(.iman)) * 52.0
    }
    /// El café acelera TODAS las cadencias (los cooldowns corren más rápido).
    private var hasteMult: Double { coffeeTimer > 0 ? 1.38 : 1.0 }
    private var armorPoints: Double {
        Double(passiveLevel(.cascara)) * 2.0
    }
    private var critChance: Double {
        0.05 + Double(passiveLevel(.suerte)) * 0.06
    }
    private var heartChance: Double {
        0.012 + Double(passiveLevel(.suerte)) * 0.012
    }
    private var score: Int {
        kills * 10 + Int(elapsed) * 5 + level * 100 + scoreBonus
            + (endedInVictory ? 5000 : 0)
    }
    private var safeTop: CGFloat { view?.safeAreaInsets.top ?? 0 }
    private var safeBottom: CGFloat { view?.safeAreaInsets.bottom ?? 0 }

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
            run(SKAction.sequence([
                SKAction.wait(forDuration: 2.4),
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

    @objc private func appWillResignActive() {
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
        switch state {
        case .splash: showSplash()
        case .menu:
            if showingHowTo { showHowTo() } else { showMenu() }
        case .paused: showPause()
        case .levelUp: showLevelUpOverlay()
        case .ended: showEndOverlay()
        case .playing: break
        }
    }

    // MARK: Texturas y piezas de UI

    private func tex(_ name: String) -> SKTexture {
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

    /// Ciclo de 4 frames cacheado ("chicken" -> chicken1...4). Si un frame
    /// faltara en el bundle se repite el anterior (y "chick" cae a chick.png):
    /// degradar con elegancia, jamás crashear ni enseñar un hueco.
    private func animFrames(_ prefix: String) -> [SKTexture] {
        if let cached = frameCache[prefix] { return cached }
        var frames: [SKTexture] = []
        var last: SKTexture? = nil
        for index in 1...4 {
            let name = "\(prefix)\(index)"
            if UIImage(named: name) != nil {
                last = tex(name)
            } else if last == nil && UIImage(named: prefix) != nil {
                last = tex(prefix)
            }
            if let frame = last { frames.append(frame) }
        }
        if frames.isEmpty { frames = [tex(prefix + "1")] }
        while frames.count < 4 { frames.append(frames[frames.count - 1]) }
        frameCache[prefix] = frames
        return frames
    }

    func cycleFrame(_ phase: Double) -> Int {
        let wrapped = phase - floor(phase)
        return min(3, max(0, Int(wrapped * 4.0)))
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
    private func preloadTextures() {
        for prefix in ["chicken", "chick", "fox", "rat", "raccoon", "bat", "chef"] {
            _ = animFrames(prefix)
        }
        for name in ["ground", "corn", "egg", "feather", "bullet", "grenade",
                     "heart", "hay", "hay_damaged", "hay_gold", "tree", "rock",
                     "fence_h", "fence_v", "lantern", "barn", "well", "tractor",
                     "gun_shotgun", "gun_rifle", "gun_minigun", "gun_launcher",
                     "star", "magnet", "shield", "chili", "coffee", "bomb",
                     "goldenegg", "chest"] {
            _ = tex(name)
        }
        SKTexture.preload(Array(textureCache.values)) { }
    }

    // MARK: Texturas de efectos generadas (adiós, SKShapeNode por entidad)
    //
    // Causa de lag nº 1 de Alpha 2.1: cada sombra, halo, niebla, luciérnaga,
    // humo y anillo era un SKShapeNode. SpriteKit NO agrupa shape nodes en
    // lotes (cada uno es su propio draw call con su teselación), y en una
    // horda había 100+ sombras y decenas de halos/niebla en pantalla. Ahora
    // son 4 texturas blancas generadas una vez (disco suave, elipse, anillo,
    // arco de picotazo) teñidas por color: sprites normales, agrupables.

    private var fxTextureCache: [String: SKTexture] = [:]

    private func fxTexture(_ key: String, size: CGFloat,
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
    private func softDiscTexture() -> SKTexture {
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

    /// Anillo blanco fino; el grosor escala con el radio, como una onda.
    private func ringTexture(thin: Bool = false) -> SKTexture {
        return fxTexture(thin ? "ringThin" : "ring", size: 256) { ctx, rect in
            ctx.setStrokeColor(SKColor.white.cgColor)
            ctx.setLineWidth(thin ? 3.5 : 9)
            ctx.strokeEllipse(in: rect.insetBy(dx: 6, dy: 6))
        }
    }

    /// Arco de picotazo (antes: un CGPath + SKShapeNode por picotazo).
    private func slashTexture() -> SKTexture {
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

    private func fxSprite(_ texture: SKTexture, width: CGFloat, height: CGFloat,
                          color: SKColor, alpha: CGFloat = 1) -> SKSpriteNode {
        let sprite = SKSpriteNode(texture: texture)
        sprite.size = CGSize(width: max(1, width), height: max(1, height))
        sprite.color = color
        sprite.colorBlendFactor = 1.0   // tiñe la textura blanca, conserva su alfa
        sprite.alpha = alpha
        return sprite
    }

    private func makeSprite(_ name: String, width: CGFloat, height: CGFloat) -> SKSpriteNode {
        let sprite = SKSpriteNode(texture: tex(name))
        sprite.size = CGSize(width: max(1, width), height: max(1, height))
        return sprite
    }

    private func makeSprite(_ name: String, size: CGFloat) -> SKSpriteNode {
        return makeSprite(name, width: size, height: size)
    }

    private func makeShadow(width: CGFloat) -> SKSpriteNode {
        let shadow = fxSprite(softDiscTexture(), width: max(2, width),
                              height: max(1, width * 0.34),
                              color: SKColor.black, alpha: 0.42)
        shadow.zPosition = -2
        return shadow
    }

    /// ¿Vale la pena dibujar este efecto? Fuera de pantalla no nace (Alpha 2.2).
    private func nearScreen(_ point: CGPoint, margin: CGFloat = 90) -> Bool {
        return abs(point.x - cameraNode.position.x) <= size.width / 2 + margin
            && abs(point.y - cameraNode.position.y) <= size.height / 2 + margin
    }

    /// Tope global de partículas sueltas (plumas, paja, humo, casquillos...).
    /// Devuelve false si el campo ya está lleno de confeti.
    private func claimFX(_ count: Int = 1) -> Bool {
        if fxAlive + count > 90 { return false }
        fxAlive += count
        return true
    }

    private func releaseFX(_ count: Int = 1) {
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

    private func resolvedFontSize(_ size: CGFloat, font: String) -> CGFloat {
        // Press Start 2P es ANCHA (cada glifo 1 em) y VT323 es pequeña para
        // su cuerpo: se reescala aquí una sola vez para que los tamaños
        // pedidos en el código sigan significando lo mismo que en Alpha 1.
        if font == Fonts.heavy && Fonts.isPixel { return size * 0.68 }
        if font == Fonts.demi && Fonts.isTerminal { return size * 1.38 }
        return size
    }

    private func opticalCenterEm(_ fontName: String?) -> CGFloat {
        if fontName == "PressStart2P-Regular" { return 0.555 }
        if fontName == "VT323-Regular" { return 0.26 }
        return 0.34   // Avenir Next de emergencia
    }

    /// Coloca una etiqueta para que el centro óptico de su tinta quede en
    /// `point` (en horizontal respeta su alineación: centro, izquierda o
    /// derecha de la tinta, no de la caja de avances).
    private func place(_ label: SKLabelNode, at point: CGPoint) {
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

    private func makeLabel(_ text: String, size: CGFloat, color: SKColor = Palette.cream,
                           font: String = Fonts.heavy,
                           align: SKLabelHorizontalAlignmentMode = .center) -> SKLabelNode {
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
        return label
    }

    /// Ancho de un carácter: ambas fuentes pixel son monoespaciadas.
    private func charWidthEm(_ font: String) -> CGFloat {
        if font == "PressStart2P-Regular" { return 1.0 }
        if font == "VT323-Regular" { return 0.40 }
        return 0.54
    }

    private func wrappedLines(_ text: String, maxChars: Int) -> [String] {
        var lines: [String] = []
        for paragraph in text.components(separatedBy: "\n") {
            var current = ""
            for word in paragraph.split(separator: " ") {
                let piece = String(word)
                if current.isEmpty {
                    current = piece
                } else if current.count + 1 + piece.count <= maxChars {
                    current += " " + piece
                } else {
                    lines.append(current)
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
    private func makeTextBlock(_ text: String, size: CGFloat,
                               color: SKColor = Palette.cream,
                               font: String = Fonts.demi,
                               align: SKLabelHorizontalAlignmentMode = .center,
                               maxWidth: CGFloat, maxHeight: CGFloat = 0,
                               topAnchored: Bool = false) -> SKNode {
        var requested = size
        var lines: [String] = []
        var lineHeight: CGFloat = 10
        for _ in 0..<5 {
            let fontSize = resolvedFontSize(requested, font: font)
            let maxChars = max(8, Int(maxWidth / max(1, charWidthEm(font) * fontSize)))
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

    private func makePanel(width: CGFloat, height: CGFloat,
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
    private func makeButton(id: String, text: String, width: CGFloat, height: CGFloat = 58,
                            fill: SKColor = Palette.buttonDark, fontSize: CGFloat = 21,
                            textColor: SKColor = Palette.cream) -> SKNode {
        let container = SKNode()
        let body = makePanel(width: width, height: height, fill: fill,
                             stroke: Palette.gold, radius: height / 2.6, lineWidth: 2.5)
        body.zPosition = 0
        container.addChild(body)
        let label = makeLabel(text, size: fontSize, color: textColor)
        if label.frame.width > width - 18 && label.frame.width > 0 {
            label.fontSize *= (width - 18) / label.frame.width   // Press Start es ancha
        }
        label.zPosition = 1
        place(label, at: CGPoint.zero)   // tinta en el centro exacto del botón
        container.addChild(label)
        buttons.append((id: id, node: container))
        return container
    }

    private func makeBar(height: CGFloat, fillColor: SKColor) -> (back: SKSpriteNode, fill: SKSpriteNode) {
        let back = SKSpriteNode(color: Palette.barBack, size: CGSize(width: 100, height: height + 4))
        back.anchorPoint = CGPoint(x: 0, y: 0.5)
        let fill = SKSpriteNode(color: fillColor, size: CGSize(width: 100, height: height))
        fill.anchorPoint = CGPoint(x: 0, y: 0.5)
        fill.zPosition = 1
        return (back, fill)
    }

    private func setBar(_ back: SKSpriteNode, _ fill: SKSpriteNode,
                        x: CGFloat, y: CGFloat, width: CGFloat) {
        back.position = CGPoint(x: x - 2, y: y)
        back.size = CGSize(width: max(2, width + 4), height: back.size.height)
        fill.position = CGPoint(x: x, y: y)
        fill.size = CGSize(width: max(1, width), height: fill.size.height)
    }

    private func fillBar(_ fill: SKSpriteNode, width: CGFloat, fraction: Double) {
        let f = CGFloat(clampD(fraction, 0, 1))
        fill.size = CGSize(width: max(0.5, width * f), height: fill.size.height)
        fill.isHidden = f <= 0.001
    }

    // MARK: HUD

    private func buildHUD() {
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
        hpLabel = makeLabel("100 / 100", size: 14.5, color: SKColor.white, font: Fonts.bold)
        hpLabel.zPosition = 3
        hudNode.addChild(hpLabel)

        levelLabel = makeLabel("Nv 1", size: 16, color: Palette.xpCyan, align: .left)
        levelLabel.zPosition = 4
        hudNode.addChild(levelLabel)

        // El reloj vive en su cartelito oscuro: se lee sobre cualquier horda
        // y el número queda centrado en el cartel, no flotando.
        timerPill = makePanel(width: 126, height: 40,
                              fill: SKColor(red: 0.04, green: 0.07, blue: 0.09, alpha: 0.78),
                              stroke: Palette.goldDark, radius: 12, lineWidth: 1.6)
        timerPill.zPosition = 2
        hudNode.addChild(timerPill)
        timerLabel = makeLabel("0:00", size: 30, color: Palette.cream)
        timerLabel.zPosition = 4
        hudNode.addChild(timerLabel)

        killsIcon = makeSprite("fox1", size: 30)
        killsIcon.zPosition = 4
        hudNode.addChild(killsIcon)
        killsLabel = makeLabel("0", size: 18, color: Palette.cream, font: Fonts.bold, align: .right)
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
        bossNameLabel = makeLabel("EL CHEF", size: 17, color: Palette.red)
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

        // Botón de dash: círculo grande abajo a la derecha. El relleno dorado
        // crece con el cooldown; la pluma se enciende cuando está listo.
        let dashBack = SKShapeNode(circleOfRadius: 42)
        dashBack.fillColor = SKColor(red: 0.04, green: 0.08, blue: 0.10, alpha: 0.72)
        dashBack.strokeColor = Palette.goldDark
        dashBack.lineWidth = 2.5
        dashButton.addChild(dashBack)
        dashFill = SKShapeNode(circleOfRadius: 38)
        dashFill.fillColor = SKColor(red: 0.98, green: 0.62, blue: 0.20, alpha: 0.34)
        dashFill.strokeColor = SKColor.clear
        dashFill.zPosition = 1
        dashButton.addChild(dashFill)
        dashIcon = makeSprite("feather", size: 44)
        dashIcon.zRotation = -0.7
        dashIcon.position = CGPoint(x: 0, y: 3)
        dashIcon.zPosition = 2
        dashButton.addChild(dashIcon)
        let dashText = makeLabel("DASH", size: 13, color: Palette.gold)
        place(dashText, at: CGPoint(x: 0, y: -56))   // bajo el círculo, sin pisar la pluma
        dashText.zPosition = 3
        dashButton.addChild(dashText)
        dashButton.zPosition = 60
        hudNode.addChild(dashButton)
    }

    private func layoutHUD() {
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
        place(levelLabel, at: CGPoint(x: hpX + 1, y: top - 60))

        timerLabel.fontSize = resolvedFontSize(w < 360 ? 26 : 30, font: Fonts.heavy)
        timerPill.position = CGPoint(x: 0, y: top - 35)
        place(timerLabel, at: CGPoint(x: 0, y: top - 35))

        pauseButton.position = CGPoint(x: w / 2 - 34, y: top - 35)
        place(killsLabel, at: CGPoint(x: w / 2 - 15, y: top - 74))
        killsIcon.position = CGPoint(x: w / 2 - 15 - killsLabel.frame.width - 20,
                                     y: top - 74)

        bossBarWidth = max(40, w - 56)
        bossBarNode.position = CGPoint(x: 0, y: bottom + 156)   // sobre el dash, sin taparlo
        setBar(bossBack, bossFill, x: -bossBarWidth / 2, y: 0, width: bossBarWidth)
        place(bossNameLabel, at: CGPoint(x: 0, y: 24))

        weaponIconsNode.position = CGPoint(x: -w / 2 + 16, y: bottom + 24)
        bannerLabel.fontSize = resolvedFontSize(w < 360 ? 27 : 34, font: Fonts.heavy)
        place(bannerLabel, at: CGPoint(x: 0, y: h * 0.20))
        place(bannerSubLabel, at: CGPoint(x: 0, y: h * 0.20 - 38))
        buffsNode.position = CGPoint(x: -w / 2 + 16, y: top - 96)
        dashButton.position = CGPoint(x: w / 2 - 66, y: bottom + 86)
        ambientOverlay.size = CGSize(width: w + 60, height: h + 60)
    }

    /// Asigna texto solo si cambió: cada cambio de SKLabelNode re-renderiza
    /// su textura, y esto corría 5 etiquetas x 60 fps (Alpha 2.2).
    private func setText(_ label: SKLabelNode, _ text: String) {
        if label.text != text { label.text = text }
    }

    private func refreshHUD() {
        fillBar(hpFill, width: hpBarWidth, fraction: hp / maxHP)
        hpFill.color = (hp / maxHP < 0.30) ? Palette.red : Palette.green
        setText(hpLabel, "\(max(0, Int(ceil(hp)))) / \(Int(maxHP))")
        fillBar(xpFill, width: xpBarWidth,
                fraction: xpNeeded > 0 ? Double(xp) / Double(xpNeeded) : 0)
        setText(levelLabel, "Nv \(level)")
        if Int(elapsed) != lastTimerSecond {
            lastTimerSecond = Int(elapsed)
            setText(timerLabel, formatTime(elapsed))
        }
        timerLabel.fontColor = bossSpawned ? Palette.red
            : (elapsed > Balance.runSeconds - 90 ? Palette.gold : Palette.cream)
        if killsLabel.text != "\(kills)" {
            killsLabel.text = "\(kills)"
            // El zorrito se pega al número aunque crezca a 4 cifras, a su
            // misma altura óptica.
            killsIcon.position.x = size.width / 2 - 15 - killsLabel.frame.width - 20
        }

        if let chef = boss, !chef.dead {
            bossBarNode.isHidden = false
            fillBar(bossFill, width: bossBarWidth, fraction: chef.hp / chef.maxHP)
        } else {
            bossBarNode.isHidden = true
        }
    }

    /// Iconitos de armas y pasivas que llevas, abajo a la izquierda.
    private func refreshWeaponIcons() {
        weaponIconsNode.removeAllChildren()
        var x: CGFloat = 15
        for id in WeaponID.allCases where weaponLevel(id) > 0 {
            let ring = SKShapeNode(circleOfRadius: 15)
            ring.fillColor = SKColor(red: 0.05, green: 0.06, blue: 0.12, alpha: 0.75)
            ring.strokeColor = Palette.goldDark
            ring.lineWidth = 1.5
            ring.position = CGPoint(x: x, y: 0)
            weaponIconsNode.addChild(ring)
            let icon = makeSprite(weaponIcon(id), size: 23)
            icon.position = CGPoint(x: x, y: 1)
            icon.zPosition = 1
            weaponIconsNode.addChild(icon)
            let badge = SKShapeNode(circleOfRadius: 8.5)
            badge.fillColor = SKColor(red: 0.04, green: 0.06, blue: 0.08, alpha: 0.95)
            badge.strokeColor = Palette.goldDark
            badge.lineWidth = 1.2
            badge.position = CGPoint(x: x + 12, y: -12)
            badge.zPosition = 2
            weaponIconsNode.addChild(badge)
            let lv = makeLabel("\(weaponLevel(id))", size: 12, color: Palette.gold, font: Fonts.bold)
            place(lv, at: badge.position)
            lv.zPosition = 3
            weaponIconsNode.addChild(lv)
            x += 32
        }
        for id in PassiveID.allCases where passiveLevel(id) > 0 {
            let ring = SKShapeNode(circleOfRadius: 13)
            ring.fillColor = SKColor(red: 0.05, green: 0.06, blue: 0.12, alpha: 0.65)
            ring.strokeColor = Palette.xpCyan
            ring.lineWidth = 1.2
            ring.position = CGPoint(x: x, y: 0)
            weaponIconsNode.addChild(ring)
            let icon = makeSprite(passiveIcon(id), size: 19)
            icon.position = CGPoint(x: x, y: 1)
            icon.zPosition = 1
            weaponIconsNode.addChild(icon)
            let badge = SKShapeNode(circleOfRadius: 7.5)
            badge.fillColor = SKColor(red: 0.04, green: 0.06, blue: 0.08, alpha: 0.95)
            badge.strokeColor = Palette.xpCyan
            badge.lineWidth = 1.1
            badge.position = CGPoint(x: x + 11, y: -11)
            badge.zPosition = 2
            weaponIconsNode.addChild(badge)
            let lv = makeLabel("\(passiveLevel(id))", size: 11, color: Palette.xpCyan, font: Fonts.bold)
            place(lv, at: badge.position)
            lv.zPosition = 3
            weaponIconsNode.addChild(lv)
            x += 27
        }
    }

    private func showBanner(_ text: String, sub: String = "", color: SKColor = Palette.gold) {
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

    private func clearOverlay() {
        overlayNode.removeAllChildren()
        buttons.removeAll()
    }

    private func dimScreen(alpha: CGFloat = 0.72) {
        let dim = SKSpriteNode(color: SKColor(red: 0.02, green: 0.03, blue: 0.08, alpha: alpha),
                               size: CGSize(width: size.width + 40, height: size.height + 40))
        dim.zPosition = -1
        overlayNode.addChild(dim)
    }

    /// Splash de estudio: arte + VANKONIG STUDIOS con fade/escala y cacareo.
    /// ~1,6 s o un toque, lo que llegue antes.
    private func showSplash() {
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

        let artTexture = tex("splash_art")
        let art = SKSpriteNode(texture: artTexture)
        let tw = artTexture.size().width
        let th = artTexture.size().height
        if tw > 1 && th > 1 {
            let scale = max(w / tw, h / th)
            art.size = CGSize(width: tw * scale, height: th * scale)
        } else {
            art.size = size
        }
        art.zPosition = -2
        art.alpha = 0
        overlayNode.addChild(art)
        art.run(SKAction.fadeAlpha(to: 0.92, duration: 0.45))

        let group = SKNode()
        group.zPosition = 2
        group.alpha = 0
        group.setScale(0.82)
        overlayNode.addChild(group)

        let presents = makeLabel("VANKONIG", size: 46, color: Palette.cream)
        place(presents, at: CGPoint(x: 0, y: 26))
        group.addChild(presents)
        let studios = makeLabel("S T U D I O S", size: 24, color: Palette.lantern)
        place(studios, at: CGPoint(x: 0, y: -18))
        group.addChild(studios)
        let rule = SKSpriteNode(color: Palette.goldDark, size: CGSize(width: max(40, min(240, w - 90)), height: 3))
        rule.position = CGPoint(x: 0, y: -48)
        group.addChild(rule)
        let tagline = makeLabel("presenta", size: 17, color: Palette.dimText, font: Fonts.demi)
        place(tagline, at: CGPoint(x: 0, y: -78))
        group.addChild(tagline)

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

    private func finishSplash() {
        if splashFinished || state != .splash { return }
        splashFinished = true
        overlayNode.removeAllActions()
        showMenu()
    }

    private func showMenu() {
        state = .menu
        showingHowTo = false
        worldNode.isPaused = true
        hudNode.isHidden = true
        ambientOverlay.color = SKColor.clear
        endJoystick()
        clearOverlay()
        let w = size.width
        let h = size.height

        // Portada a pantalla completa (aspect-fill con el tamaño real).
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
        overlayNode.addChild(intro)

        let veil = SKSpriteNode(color: SKColor(red: 0.02, green: 0.06, blue: 0.08, alpha: 0.58),
                                size: CGSize(width: w + 40, height: h * 0.50))
        veil.position = CGPoint(x: 0, y: -h * 0.27)
        veil.zPosition = -1
        overlayNode.addChild(veil)
        let topVeil = SKSpriteNode(color: SKColor(red: 0.02, green: 0.06, blue: 0.08, alpha: 0.38),
                                   size: CGSize(width: w + 40, height: h * 0.28))
        topVeil.position = CGPoint(x: 0, y: h * 0.38)
        topVeil.zPosition = -1
        overlayNode.addChild(topVeil)

        let titleY = h / 2 - max(safeTop, 20) - 62
        let shadow = makeLabel("CLUCK OR DIE", size: 56, color: Palette.darkRed)
        place(shadow, at: CGPoint(x: 3, y: titleY - 4))
        overlayNode.addChild(shadow)
        let title = makeLabel("CLUCK OR DIE", size: 56, color: Palette.cream)
        place(title, at: CGPoint(x: 0, y: titleY))
        title.zPosition = 1
        overlayNode.addChild(title)

        let subtitle = makeTextBlock("El último pollo de la granja.\nSobrevive la noche. Derrota a El Chef.",
                                     size: 17, color: Palette.lantern, font: Fonts.demi,
                                     maxWidth: w - 44)
        subtitle.position = CGPoint(x: 0, y: titleY - 64)
        subtitle.zPosition = 1
        overlayNode.addChild(subtitle)

        let best = loadRecords()
        if best.time > 0 {
            var text = "Récord: \(formatTime(best.time))  ·  \(best.kills) derrotados"
            if best.victories > 0 {
                text += best.victories == 1 ? "  ·  1 victoria" : "  ·  \(best.victories) victorias"
            }
            let record = makeLabel(text, size: 15, color: Palette.cream, font: Fonts.demi)
            place(record, at: CGPoint(x: 0, y: -h * 0.135))
            record.zPosition = 1
            overlayNode.addChild(record)
        }

        // PRESS START parpadeante: tocar en cualquier parte empieza, salvo
        // en los botones de abajo, que tienen prioridad en handleButtonTap.
        let pressShadow = makeLabel("PRESS START", size: 34, color: Palette.darkRed)
        place(pressShadow, at: CGPoint(x: 2, y: -h * 0.205 - 3))
        pressShadow.zPosition = 1
        overlayNode.addChild(pressShadow)
        let press = makeLabel("PRESS START", size: 34, color: Palette.gold)
        place(press, at: CGPoint(x: 0, y: -h * 0.205))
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

        let hint = makeLabel("Toca la pantalla para cacarear", size: 14,
                             color: Palette.dimText, font: Fonts.demi)
        place(hint, at: CGPoint(x: 0, y: -h * 0.205 - 34))
        hint.zPosition = 1
        overlayNode.addChild(hint)

        let how = makeButton(id: "how", text: "CÓMO JUGAR", width: 168, height: 52,
                             fill: Palette.buttonDark, fontSize: 16)
        how.position = CGPoint(x: -min(92, w * 0.24), y: -h / 2 + max(safeBottom, 16) + 72)
        how.zPosition = 3
        overlayNode.addChild(how)

        let mute = makeButton(id: "mute", text: sound.muted ? "SONIDO: NO" : "SONIDO: SÍ",
                              width: 168, height: 52, fontSize: 16)
        mute.position = CGPoint(x: min(92, w * 0.24), y: -h / 2 + max(safeBottom, 16) + 72)
        mute.zPosition = 3
        overlayNode.addChild(mute)

        let version = makeLabel("Alpha 2.2 · 0.2.2 · Vankonig Studios", size: 13,
                                color: Palette.dimText, font: Fonts.demi)
        place(version, at: CGPoint(x: 0, y: -h / 2 + max(safeBottom, 16) + 20))
        overlayNode.addChild(version)
    }

    private func showHowTo() {
        state = .menu
        showingHowTo = true
        worldNode.isPaused = true
        hudNode.isHidden = true
        clearOverlay()
        dimScreen(alpha: 0.88)
        let w = size.width
        let h = size.height

        let title = makeLabel("CÓMO JUGAR", size: 34, color: Palette.gold)
        place(title, at: CGPoint(x: 0, y: h / 2 - max(safeTop, 18) - 44))
        title.zPosition = 1
        overlayNode.addChild(title)

        let lines: [(String, String)] = [
            ("chicken1", "Arrastra el dedo para correr.\nEl pollo ataca solo, tú esquivas."),
            ("feather", "Botón DASH: embestida corta que\nte hace intocable un instante."),
            ("gun_shotgun", "Sube de nivel y arma tu corral:\nescopeta, rifle, minigun y más."),
            ("hay", "Rompe pajares acercándote: salud,\nbuffs, bombas... y alguno dorado."),
            ("fence_h", "Graneros, cercas y árboles bloquean.\nÚsalos de escudo; las cercas no\nparan las balas."),
            ("fox1", "2:30 y 6:00 estampida de zorros.\n4:30 luna de sangre: más enemigos,\nmaíz doble."),
            ("chef1", "A las 8:30 llega El Chef.\nQue no te haga sopa.")
        ]
        var y = h / 2 - max(safeTop, 18) - 118
        let step = min(92, (h - 250) / CGFloat(lines.count))
        for line in lines {
            let icon = makeSprite(line.0, size: 48)
            icon.position = CGPoint(x: -w / 2 + 52, y: y)
            icon.zPosition = 1
            overlayNode.addChild(icon)
            let text = makeTextBlock(line.1, size: 15.5, color: Palette.cream,
                                     font: Fonts.demi, align: .left,
                                     maxWidth: w - 92 - 22, maxHeight: step - 8)
            text.position = CGPoint(x: -w / 2 + 92, y: y)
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

    private func showPause() {
        state = .paused
        worldNode.isPaused = true
        endJoystick()
        clearOverlay()
        dimScreen()
        let w = size.width

        let panel = makePanel(width: min(336, w - 40), height: 428)
        panel.zPosition = 0
        overlayNode.addChild(panel)

        let chicken = makeSprite("chicken1", size: 64)
        chicken.position = CGPoint(x: 0, y: 166)
        chicken.zPosition = 1
        overlayNode.addChild(chicken)

        let title = makeLabel("PAUSA", size: 36, color: Palette.cream)
        place(title, at: CGPoint(x: 0, y: 112))
        title.zPosition = 1
        overlayNode.addChild(title)

        let stats = makeLabel("Tiempo \(formatTime(elapsed))  ·  Nv \(level)  ·  \(kills) derrotados",
                              size: 14.5, color: Palette.dimText, font: Fonts.demi)
        place(stats, at: CGPoint(x: 0, y: 80))
        stats.zPosition = 1
        overlayNode.addChild(stats)

        let buttonWidth = min(262, w - 96)
        let resume = makeButton(id: "resume", text: "SEGUIR PELEANDO", width: buttonWidth,
                                height: 60, fill: Palette.buttonGreen, fontSize: 19)
        resume.position = CGPoint(x: 0, y: 28)
        resume.zPosition = 2
        overlayNode.addChild(resume)

        let restart = makeButton(id: "restart", text: "Reiniciar la noche", width: buttonWidth,
                                 height: 52, fontSize: 17)
        restart.position = CGPoint(x: 0, y: -40)
        restart.zPosition = 2
        overlayNode.addChild(restart)

        let mute = makeButton(id: "mute", text: sound.muted ? "Sonido: NO" : "Sonido: SÍ",
                              width: buttonWidth, height: 52, fontSize: 17)
        mute.position = CGPoint(x: 0, y: -106)
        mute.zPosition = 2
        overlayNode.addChild(mute)

        let menu = makeButton(id: "menu", text: "Salir al menú", width: buttonWidth,
                              height: 52, fontSize: 17)
        menu.position = CGPoint(x: 0, y: -172)
        menu.zPosition = 2
        overlayNode.addChild(menu)
    }

    private func showLevelUpOverlay() {
        clearOverlay()
        dimScreen(alpha: 0.66)
        let w = size.width
        let h = size.height

        let corn = makeSprite(chestChoiceActive ? "chest" : "corn", size: 56)
        corn.position = CGPoint(x: 0, y: h * 0.335)
        corn.zPosition = 1
        overlayNode.addChild(corn)

        let title = makeLabel(chestChoiceActive ? "¡COFRE!" : "¡NIVEL \(choiceLevelShown)!", size: 38, color: Palette.gold)
        place(title, at: CGPoint(x: 0, y: h * 0.335 - 54))
        title.zPosition = 1
        overlayNode.addChild(title)

        let sub = makeLabel(chestChoiceActive
                                ? "El élite guardaba un tesoro. Elige gratis."
                                : (pendingLevels > 0
                                    ? "Elige una mejora (quedan \(pendingLevels + 1))"
                                    : "Elige una mejora, campeón"),
                            size: 16, color: Palette.cream, font: Fonts.demi)
        place(sub, at: CGPoint(x: 0, y: h * 0.335 - 88))
        sub.zPosition = 1
        overlayNode.addChild(sub)

        let cardWidth = min(356, w - 32)
        // Altura según la pantalla: en un Max las cartas respiran y el detalle
        // español largo cabe en 3-4 líneas sin tocar el borde; en un SE se
        // aprietan y makeTextBlock baja la fuente antes que desbordar.
        let cardHeight = clampF((h * 0.835 - 202) / 3, 112, 140)
        let gap: CGFloat = 13
        var y = h * 0.335 - 88 - 34 - cardHeight / 2

        for (index, choice) in choices.enumerated() {
            let card = SKNode()
            card.position = CGPoint(x: 0, y: y)
            card.zPosition = 2

            let body = makePanel(width: cardWidth, height: cardHeight,
                                 fill: Palette.panelSoft, stroke: Palette.gold,
                                 radius: 20, lineWidth: 2.5)
            card.addChild(body)

            let ring = SKShapeNode(circleOfRadius: 34)
            ring.fillColor = SKColor(red: 0.05, green: 0.07, blue: 0.14, alpha: 0.9)
            ring.strokeColor = Palette.goldDark
            ring.lineWidth = 2
            ring.position = CGPoint(x: -cardWidth / 2 + 48, y: 0)
            ring.zPosition = 1
            card.addChild(ring)

            let icon = makeSprite(choice.icon, size: 54)
            icon.position = ring.position
            icon.zPosition = 2
            card.addChild(icon)

            // Columna de texto con márgenes fijos: etiqueta, nombre y detalle
            // comparten el mismo borde izquierdo de TINTA y el detalle cuelga
            // de un tope conocido, con tope de altura (Alpha 2.2).
            let textX = -cardWidth / 2 + 94
            let textWidth = cardWidth - 94 - 18
            let tag = makeLabel(choice.tag, size: 12.5, color: Palette.xpCyan,
                                font: Fonts.bold, align: .left)
            if tag.frame.width > textWidth && tag.frame.width > 0 {
                tag.fontSize *= textWidth / tag.frame.width
            }
            place(tag, at: CGPoint(x: textX, y: cardHeight / 2 - 21))
            tag.zPosition = 2
            card.addChild(tag)

            let name = makeLabel(choice.title, size: 19, color: Palette.cream, align: .left)
            if name.frame.width > textWidth && name.frame.width > 0 {
                name.fontSize *= textWidth / name.frame.width
            }
            place(name, at: CGPoint(x: textX, y: cardHeight / 2 - 45))
            name.zPosition = 2
            card.addChild(name)

            let detail = makeTextBlock(choice.detail, size: 13.5, color: Palette.dimText,
                                       font: Fonts.medium, align: .left,
                                       maxWidth: textWidth,
                                       maxHeight: cardHeight - 68, topAnchored: true)
            detail.position = CGPoint(x: textX, y: cardHeight / 2 - 60)
            detail.zPosition = 2
            card.addChild(detail)

            overlayNode.addChild(card)
            buttons.append((id: "card\(index)", node: card))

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

        let hint = makeLabel("Tiempo \(formatTime(elapsed))  ·  Vida \(max(0, Int(ceil(hp))))/\(Int(maxHP))  ·  \(kills) derrotados",
                             size: 13.5, color: Palette.dimText, font: Fonts.demi)
        place(hint, at: CGPoint(x: 0, y: -h / 2 + max(safeBottom, 16) + 18))
        overlayNode.addChild(hint)
    }

    private func showEndOverlay() {
        clearOverlay()
        dimScreen(alpha: endedInVictory ? 0.58 : 0.76)
        let w = size.width
        let h = size.height

        let hero = makeSprite(endedInVictory ? "chicken1" : "chef1",
                              size: endedInVictory ? 120 : 150)
        hero.position = CGPoint(x: 0, y: h * 0.30)
        hero.zPosition = 1
        overlayNode.addChild(hero)
        if endedInVictory {
            let hop = SKAction.sequence([
                SKAction.moveBy(x: 0, y: 16, duration: 0.24),
                SKAction.moveBy(x: 0, y: -16, duration: 0.24)
            ])
            hero.run(SKAction.repeatForever(hop))
        }

        let title = makeLabel(endedInVictory ? "¡AMANECIÓ!" : "TE HICIERON SOPA",
                              size: min(40, w * 0.105),
                              color: endedInVictory ? Palette.gold : Palette.red)
        place(title, at: CGPoint(x: 0, y: h * 0.30 - 86))
        title.zPosition = 1
        overlayNode.addChild(title)

        let sub = makeTextBlock(endedInVictory
                                    ? "El Chef salió corriendo. La granja es tuya, campeón."
                                    : "La noche ganó esta vez... pero el corral no se rinde.",
                                size: 15, color: Palette.cream, font: Fonts.demi,
                                maxWidth: w - 60)
        sub.position = CGPoint(x: 0, y: h * 0.30 - 124)
        sub.zPosition = 1
        overlayNode.addChild(sub)

        if newRecord {
            let badge = makeLabel("★ ¡NUEVO RÉCORD! ★", size: 17, color: Palette.gold)
            place(badge, at: CGPoint(x: 0, y: h * 0.30 - 158))
            badge.zPosition = 1
            overlayNode.addChild(badge)
        }

        let panelWidth = min(320, w - 52)
        let panelY = h * 0.30 - 262
        let panel = makePanel(width: panelWidth, height: 178)
        panel.position = CGPoint(x: 0, y: panelY)
        overlayNode.addChild(panel)

        let records = loadRecords()
        let rows: [(String, String)] = [
            ("Tiempo sobrevivido", formatTime(elapsed)),
            ("Nivel alcanzado", "\(level)"),
            ("Enemigos derrotados", "\(kills)"),
            ("Puntos", "\(score)"),
            ("Récord", "\(formatTime(records.time)) · \(records.kills)")
        ]
        for (index, row) in rows.enumerated() {
            let y = panelY + 64 - CGFloat(index) * 32
            let name = makeLabel(row.0, size: 15, color: Palette.dimText,
                                 font: Fonts.demi, align: .left)
            place(name, at: CGPoint(x: -panelWidth / 2 + 22, y: y))
            name.zPosition = 1
            overlayNode.addChild(name)
            let value = makeLabel(row.1, size: 17, color: Palette.cream,
                                  font: Fonts.bold, align: .right)
            place(value, at: CGPoint(x: panelWidth / 2 - 22, y: y))
            value.zPosition = 1
            overlayNode.addChild(value)
        }

        let again = makeButton(id: "play", text: "JUGAR OTRA VEZ",
                               width: min(272, w - 80), height: 64,
                               fill: Palette.buttonGreen, fontSize: 21)
        again.position = CGPoint(x: 0, y: panelY - 138)
        again.zPosition = 2
        overlayNode.addChild(again)

        let menu = makeButton(id: "menu", text: "Menú principal",
                              width: min(272, w - 80), height: 52, fontSize: 17)
        menu.position = CGPoint(x: 0, y: panelY - 204)
        menu.zPosition = 2
        overlayNode.addChild(menu)
    }

    // MARK: Récords

    private func loadRecords() -> (time: Double, kills: Int, victories: Int, score: Int) {
        let defaults = UserDefaults.standard
        return (defaults.double(forKey: "cluck.bestTime"),
                defaults.integer(forKey: "cluck.bestKills"),
                defaults.integer(forKey: "cluck.victories"),
                defaults.integer(forKey: "cluck.bestScore"))
    }

    private func saveRecords() {
        let defaults = UserDefaults.standard
        let old = loadRecords()
        newRecord = elapsed > old.time || score > old.score
        if elapsed > old.time { defaults.set(elapsed, forKey: "cluck.bestTime") }
        if kills > old.kills { defaults.set(kills, forKey: "cluck.bestKills") }
        if score > old.score { defaults.set(score, forKey: "cluck.bestScore") }
        if endedInVictory {
            defaults.set(old.victories + 1, forKey: "cluck.victories")
        }
    }

    // MARK: Mundo y comienzo de partida

    private func prepareWorld() {
        worldNode.removeAllChildren()
        groundTiles.removeAll()
        props.removeAll()
        enemies.removeAll()
        projectiles.removeAll()
        drops.removeAll()
        chicks.removeAll()
        tornados.removeAll()
        boss = nil
        worldNode.position = CGPoint.zero
        worldNode.isPaused = false

        loadedChunks.removeAll()
        propsByChunk.removeAll()
        enemyGrid.removeAll()
        fxAlive = 0
        lastGroundBase = CGPoint(x: 1e9, y: 1e9)
        fogNodes.removeAll()
        fireflies.removeAll()
        gunSprite = nil
        gunShown = nil
        playerNode.position = CGPoint.zero
        rebuildGroundTiles()
        updateChunks(force: true)
        buildAtmosphere()

        // El pollo: sombra, halo de luna y sprite con animación de 2 frames.
        playerNode.removeAllChildren()
        playerNode.position = CGPoint.zero
        playerNode.zPosition = 30
        playerNode.zRotation = 0
        playerNode.alpha = 1

        playerGlow = fxSprite(softDiscTexture(), width: 190, height: 190,
                              color: SKColor(red: 1.0, green: 0.88, blue: 0.55, alpha: 1.0),
                              alpha: 0.16)
        playerGlow.blendMode = .add
        playerGlow.zPosition = -3
        playerGlow.position = CGPoint(x: 0, y: -6)
        playerNode.addChild(playerGlow)

        let shadow = makeShadow(width: 54)
        shadow.position = CGPoint(x: 0, y: -30)
        playerNode.addChild(shadow)

        playerSprite = makeSprite("chicken1", size: 78)   // x1.05: aire del galope, radio intacto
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

        cameraNode.position = CGPoint.zero
        updateGroundTiles()
    }

    private func rebuildGroundTiles() {
        lastGroundBase = CGPoint(x: 1e9, y: 1e9)
        for tile in groundTiles { tile.removeFromParent() }
        groundTiles.removeAll()
        groundCols = Int(ceil(size.width / tileSize)) + 2
        groundRows = Int(ceil(size.height / tileSize)) + 2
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
    private func updateGroundTiles() {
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

    private func xpRequired(forLevel current: Int) -> Int {
        // 4, 7, 12, 17, 24, 32... Primer nivel en ~10 segundos (diversión
        // inmediata) y unos 20-23 niveles en una corrida completa.
        let k = Double(max(0, current - 1))
        return Int(4.0 + 3.0 * k + 0.5 * k * k)
    }

    private func resetRunStats() {
        elapsed = 0
        kills = 0
        scoreBonus = 0
        level = 1
        xp = 0
        xpNeeded = xpRequired(forLevel: 1)
        pendingLevels = 0
        weapons = [.picotazo: 1]
        passives = [:]
        cooldowns = [:]
        hp = Balance.playerHP
        invulnTimer = 0
        playerFlashTimer = 0
        spawnAccumulator = 0
        surgesDone = []
        bossWarned = false
        bossSpawned = false
        boss = nil
        shakeTimer = 0
        damageNumbersAlive = 0
        facing = 1
        peckLunge = CGPoint.zero
        endedInVictory = false
        newRecord = false
        choices = []
        chickAngle = 0
        lastGun = nil
        gunShown = nil
        recoilTimer = 0
        dashTimer = 0
        dashCooldownTimer = 0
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
    }

    private func startGame() {
        prepareWorld()
        resetRunStats()
        clearOverlay()
        hudNode.isHidden = false
        state = .playing
        worldNode.isPaused = false
        refreshWeaponIcons()
        refreshHUD()
        // Tres ratas de bienvenida para que el primer picotazo no tarde.
        for i in 0..<3 {
            let angle = CGFloat(i) * 2.1 + 0.6
            spawnEnemy(kind: .rat,
                       at: CGPoint(x: cos(angle) * 340, y: sin(angle) * 340))
        }
        showBanner("¡SOBREVIVE LA NOCHE!", sub: "El Chef llega a las 8:30...", color: Palette.cream)
        sound.play("cluck", minInterval: 0)
    }

    private func endRun(victory: Bool) {
        if state == .ended { return }
        endedInVictory = victory
        state = .ended
        endJoystick()
        saveRecords()
        worldNode.isPaused = false   // las animaciones de fondo siguen vivas
        if victory {
            sound.play("victory", minInterval: 0)
            notifyHaptic.notificationOccurred(.success)
            burstFeathers(at: playerNode.position, count: 22, spread: 190)
        } else {
            sound.play("defeat", minInterval: 0)
            notifyHaptic.notificationOccurred(.error)
            heavyHaptic.impactOccurred()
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
                if !handleButtonTap(at: point) && state == .menu && !showingHowTo {
                    sound.play("cluck", minInterval: 0)
                    startGame()
                }
                return
            }
            // El dash manda sobre el joystick y este nunca nace dentro de él.
            if vDist(point, dashButton.position) < 62 {
                tryDash()
                continue
            }
            // La pausa manda sobre el joystick, con margen extra de dedo.
            let pauseFrame = pauseButton.calculateAccumulatedFrame()
                .insetBy(dx: -14, dy: -14)
            if pauseFrame.contains(point) {
                sound.play("tap", minInterval: 0)
                showPause()
                return
            }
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
        for touch in touches where touch === joystickTouch {
            endJoystick()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        endJoystick()
    }

    private func endJoystick() {
        joystickTouch = nil
        joystickVector = CGPoint.zero
        joystickBase.isHidden = true
        joystickKnob.isHidden = true
    }

    @discardableResult
    private func handleButtonTap(at point: CGPoint) -> Bool {
        for button in buttons.reversed() {
            // Margen de dedo: los botones pequeños no deben exigir puntería.
            if button.node.calculateAccumulatedFrame().insetBy(dx: -8, dy: -8).contains(point) {
                activate(button.id)
                return true
            }
        }
        return false
    }

    private func activate(_ id: String) {
        switch id {
        case "play", "restart":
            sound.play("tap", minInterval: 0)
            startGame()
        case "resume":
            sound.play("tap", minInterval: 0)
            clearOverlay()
            worldNode.isPaused = false
            state = .playing
        case "menu":
            sound.play("tap", minInterval: 0)
            prepareWorld()
            resetRunStats()
            showMenu()
        case "how":
            sound.play("tap", minInterval: 0)
            showHowTo()
        case "back":
            sound.play("tap", minInterval: 0)
            showMenu()
        case "mute":
            sound.muted = !sound.muted
            UserDefaults.standard.set(sound.muted, forKey: "cluck.muted")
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
        let perfStart = smokeMode ? ProcessInfo.processInfo.systemUptime : 0
        defer {
            if smokeMode {
                recordPerf(frame: raw,
                           update: ProcessInfo.processInfo.systemUptime - perfStart)
            }
        }
        if smokeMode { updateSmoke(dt: dt) }

        elapsed += dt
        invulnTimer = max(0, invulnTimer - dt)
        updateBuffTimers(dt: dt)
        updateEvents()

        updatePlayer(dt: dt)
        updateSpawning(dt: dt)
        updateEnemies(dt: dt)
        updateWeapons(dt: dt)
        updateProjectiles(dt: dt)
        updateDrops(dt: dt)
        cleanupDead()
        if state != .playing { return }     // El Chef pudo caer en la limpieza
        updateContactDamage()
        if state != .playing { return }     // ...o el pollo

        updateCamera(dt: dt)
        updateGroundTiles()
        updateEnvironment(dt: dt)
        refreshHUD()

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

    private func updatePlayer(dt: Double) {
        let vector = joystickVector
        let positionBefore = playerNode.position
        isMoving = vLength(vector) > 0.05
        if dashTimer > 0 {
            // Dash en subpasos: a 880 pt/s un frame son ~15 pt, y con subpasos
            // de 6 pt ninguna cerca fina se puede atravesar de un salto.
            dashTimer -= dt
            var remaining = Balance.dashSpeed * CGFloat(dt)
            while remaining > 0 {
                let step = min(6, remaining)
                playerNode.position = resolveCollision(
                    vAdd(playerNode.position, vScale(dashDirection, step)),
                    radius: Balance.playerRadius)
                remaining -= step
            }
            dashTrailTimer -= dt
            if dashTrailTimer <= 0 {
                dashTrailTimer = 0.025
                spawnDashFeather()
            }
            isMoving = true
        } else if isMoving {
            lastMoveDirection = vNorm(vector)
            playerNode.position = resolveCollision(
                vAdd(playerNode.position, vScale(vector, playerSpeed * CGFloat(dt))),
                radius: Balance.playerRadius)
            facing = updatedFacing(facing, timer: &flipTimer,
                                   directionX: vector.x, dt: dt, threshold: 0.18)
        }

        // Ciclo de 4 frames por DISTANCIA REAL (Alpha 2.2): una zancada
        // completa cada 94 pt. A 215 pt/s son ~2,3 ciclos/s; con picante las
        // patas se aceleran solas, contra una cerca se quedan quietas y en el
        // dash vuelan. Nada de temporizadores que patinan.
        let travelled = vDist(playerNode.position, positionBefore)
        if travelled > 0.05 {
            walkPhase += Double(travelled) / 94.0
            let frame = cycleFrame(walkPhase)
            if frame != playerFrame {
                playerFrame = frame
                playerSprite.texture = animFrames("chicken")[frame]
            }
        } else if playerFrame != 0 && dashTimer <= 0 {
            playerFrame = 0                     // idle: frame 1 y a respirar
            playerSprite.texture = animFrames("chicken")[0]
        }

        playerSprite.xScale = playerBaseScaleX * facing
        // Balanceo y squash SINCRONIZADOS con la zancada (dos apoyos por
        // ciclo), sutiles: el arte ya trae las alas y las patas.
        let stride = sin(walkPhase * Double.pi * 2.0)
        let running = travelled > 0.05
        let squash: CGFloat = dashTimer > 0 ? 1.08
            : (running ? 1.0 + CGFloat(stride) * 0.035
               : 1.0 + CGFloat(sin(elapsed * 2.2)) * 0.018)   // respiración
        playerSprite.yScale = playerBaseScaleY * squash
        playerNode.zPosition = 30
        updateGunOverlay(dt: dt)
        let bob: CGFloat = running ? CGFloat(abs(stride)) * 4.0
            : CGFloat(sin(elapsed * 2.2)) * 1.4
        peckLunge = vScale(peckLunge, CGFloat(max(0.0, 1.0 - dt * 14.0)))
        recoilKick = vScale(recoilKick, CGFloat(max(0.0, 1.0 - dt * 16.0)))
        playerSprite.position = CGPoint(x: peckLunge.x + recoilKick.x,
                                        y: bob + peckLunge.y + recoilKick.y)
        // Inclinación leve hacia donde corre, sin marear.
        playerSprite.zRotation = running
            ? CGFloat(stride) * 0.035 * facing + lastMoveDirection.x * 0.04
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
            playerSprite.alpha = invulnTimer > 0 && dashTimer <= 0
                ? (Int(elapsed * 14) % 2 == 0 ? 0.45 : 1.0)
                : 1.0
        }
        shieldRing.isHidden = shieldCharges <= 0
        if shieldCharges > 0 {
            shieldRing.alpha = 0.65 + CGFloat(sin(elapsed * 5.0)) * 0.30
        }
    }

    private func updateCamera(dt: Double) {
        let target = playerNode.position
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

    private func shake(_ magnitude: CGFloat) {
        shakeMagnitude = shakeTimer > 0 ? max(shakeMagnitude, magnitude) : magnitude
        shakeTimer = 0.25
    }

    // MARK: Aparición de enemigos

    private var currentMinute: Int { Int(elapsed / 60.0) }

    private func updateSpawning(dt: Double) {
        // Oleadas con nombre propio: el juego respira y luego aprieta.
        for minute in [2, 4, 7] where elapsed >= Double(minute) * 60.0 && !surgesDone.contains(minute) {
            surgesDone.insert(minute)
            surge(minute: minute)
        }

        if !bossWarned && elapsed >= Balance.bossWarnAt {
            bossWarned = true
            showBanner("ALGO HUELE A SOPA...", sub: "El Chef se acerca. Prepárate.",
                       color: Palette.red)
            sound.play("horn", minInterval: 0)
        }
        if !bossSpawned && elapsed >= Balance.bossAt {
            bossSpawned = true
            let chef = spawnEnemy(kind: .chef, at: spawnPosition(margin: 60))
            boss = chef
            showBanner("¡EL CHEF HA LLEGADO!",
                       sub: "Derróbalo y amanece. ¡Que no te haga sopa!",
                       color: Palette.red)
            sound.play("horn", minInterval: 0)
            heavyHaptic.impactOccurred()
            shake(7)
        }

        let minute = min(currentMinute, Balance.spawnRate.count - 1)
        var rate = Balance.spawnRate[minute] * 1.08   // Alpha 2: pollo más fuerte, noche un poco más llena
        if bloodMoonActive { rate *= Balance.bloodMoonSpawnMult }
        if elapsed > Balance.runSeconds { rate = 3.6 }   // prórroga: pelea, no castigo
        spawnAccumulator += rate * dt
        while spawnAccumulator >= 1.0 {
            spawnAccumulator -= 1.0
            if enemies.count < Balance.maxEnemies {
                spawnEnemy(kind: pickEnemyKind(), at: spawnPosition(margin: 80))
            }
        }
    }

    private func pickEnemyKind() -> EnemyKind {
        // Desbloqueo progresivo: ratas y zorros → murciélagos (1:00) →
        // mapaches tanque (2:00), y la mezcla se endurece con la noche.
        let minute = currentMinute
        let roll = Double.random(in: 0...1)
        if minute == 0 {
            return roll < 0.68 ? .rat : .fox
        } else if minute == 1 {
            if roll < 0.50 { return .rat }
            return roll < 0.78 ? .fox : .bat
        } else if minute <= 3 {
            if roll < 0.42 { return .rat }
            if roll < 0.66 { return .fox }
            return roll < 0.87 ? .bat : .raccoon
        } else if minute <= 6 {
            if roll < 0.36 { return .rat }
            if roll < 0.60 { return .fox }
            return roll < 0.82 ? .bat : .raccoon
        } else {
            if roll < 0.30 { return .rat }
            if roll < 0.55 { return .fox }
            return roll < 0.78 ? .bat : .raccoon
        }
    }

    /// Un punto justo fuera de la pantalla, en cualquier lado del rectángulo,
    /// y nunca dentro de un granero o una cerca.
    private func spawnPosition(margin: CGFloat) -> CGPoint {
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

    private func surge(minute: Int) {
        let count = 14 + minute * 3
        let kind: EnemyKind = minute == 4 ? .rat : .bat
        let radius = max(size.width, size.height) / 2 + 110
        for i in 0..<count {
            if enemies.count >= Balance.maxEnemies { break }
            let angle = CGFloat(i) / CGFloat(count) * CGFloat.pi * 2
            spawnEnemy(kind: kind, at: CGPoint(
                x: playerNode.position.x + cos(angle) * radius,
                y: playerNode.position.y + sin(angle) * radius))
        }
        showBanner(minute == 4 ? "¡AVALANCHA DE RATAS!" : "¡NUBE DE MURCIÉLAGOS!",
                   sub: "No dejes de moverte", color: Palette.gold)
        sound.play("horn", minInterval: 0, volume: 0.8)
    }

    @discardableResult
    private func spawnEnemy(kind: EnemyKind, at position: CGPoint) -> Enemy {
        let minute = Double(currentMinute)
        // Vida: x1 al empezar, ~x2.4 en el minuto 6, ~x3.8 en el 9 (Alpha 2.2:
        // un poco más serio sin tocar el arranque, donde el multiplicador es 1).
        let hpMult = 1.0 + minute * 0.24 + max(0.0, minute - 6.0) * 0.20
        let damageMult = 1.0 + minute * 0.08
        let speedMult = CGFloat(1.0 + min(0.20, minute * 0.022))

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
        case .rat:      // muchas, débiles, pequeñas
            textureName = "rat1"; displaySize = 60; baseHP = 12
            speed = randF(92, 112); damage = 6; xpValue = 1; radius = 15
        case .fox:      // rápido y pega de verdad
            textureName = "fox1"; displaySize = 76; baseHP = 30
            speed = randF(140, 157); damage = 12; xpValue = 2; radius = 20
        case .bat:      // rapidísimo y vuela en zigzag
            textureName = "bat1"; displaySize = 77; baseHP = 18
            speed = randF(162, 183); damage = 8; xpValue = 2; radius = 17
        case .raccoon:  // tanque lento
            textureName = "raccoon1"; displaySize = 92; baseHP = 98
            speed = randF(71, 84); damage = 18; xpValue = 4; radius = 26
        case .chef:     // el jefe final
            textureName = "chef1"; displaySize = 160; baseHP = Balance.bossHP
            speed = 98; damage = 26; xpValue = 0; radius = 42
        }

        let isBoss = kind == .chef
        let elite = !isBoss && currentMinute >= 3 && chance(0.042)
        if elite {
            displaySize *= 1.5
            radius *= 1.4
            baseHP *= 6.0
            damage *= 1.4
            xpValue *= 7
            speed *= 0.92
        }

        let sprite = makeSprite(textureName, size: displaySize)
        let enemy = Enemy(id: nextEnemyID, kind: kind, sprite: sprite,
                          hp: isBoss ? baseHP : baseHP * hpMult,
                          speed: isBoss ? speed : speed * speedMult,
                          damage: isBoss ? damage : damage * damageMult,
                          xpValue: xpValue, radius: radius)
        nextEnemyID += 1
        enemy.elite = elite
        enemy.baseScaleX = abs(sprite.xScale)
        enemy.baseScaleY = abs(sprite.yScale)
        enemy.position = position
        enemy.node.zPosition = 20

        let shadow = makeShadow(width: displaySize * 0.72)
        shadow.position = CGPoint(x: 0, y: -displaySize * 0.42)
        enemy.node.addChild(shadow)

        if elite {
            // Élite dorado: se ve de lejos y vale la pena cazarlo.
            sprite.color = Palette.gold
            sprite.colorBlendFactor = 0.35
            enemy.baseBlend = 0.35
            let crown = makeLabel("★", size: 18, color: Palette.gold)
            place(crown, at: CGPoint(x: 0, y: displaySize * 0.58))
            crown.zPosition = 3
            enemy.node.addChild(crown)
            let aura = fxSprite(softDiscTexture(), width: displaySize * 1.25,
                                height: displaySize * 1.25,
                                color: SKColor(red: 1.0, green: 0.78, blue: 0.25, alpha: 1.0),
                                alpha: 0.35)
            aura.blendMode = .add
            aura.zPosition = -1
            enemy.node.addChild(aura)
        }
        enemy.node.addChild(sprite)

        // Mini barra de vida (aparece al primer golpe; El Chef usa la del HUD).
        if !isBoss {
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

        worldNode.addChild(enemy.node)
        enemies.append(enemy)
        return enemy
    }

    // MARK: Enemigos

    private func updateEnemies(dt: Double) {
        let player = playerNode.position
        for enemy in enemies where !enemy.dead {
            enemy.age += dt
            let positionBefore = enemy.position

            if enemy.flashTimer > 0 {
                enemy.flashTimer -= dt
                if enemy.flashTimer <= 0 {
                    enemy.sprite.colorBlendFactor = enemy.baseBlend
                    if enemy.elite { enemy.sprite.color = Palette.gold }
                }
            }

            // Empujones (cacareo, explosiones) con frenado rápido.
            if vLength(enemy.knockback) > 1 {
                enemy.position = vAdd(enemy.position, vScale(enemy.knockback, CGFloat(dt)))
                enemy.knockback = vScale(enemy.knockback, CGFloat(max(0.0, 1.0 - dt * 7.0)))
            }

            let toPlayer = vSub(player, enemy.position)
            let distance = vLength(toPlayer)

            // Si te escapaste lejísimos, el enemigo reaparece por el borde en
            // vez de quedarse perdido en el campo (El Chef, nunca).
            if distance > 1500 && enemy.kind != .chef {
                enemy.position = spawnPosition(margin: 90)
                continue
            }

            var direction = vNorm(toPlayer)
            var speedNow = enemy.speed

            switch enemy.kind {
            case .bat:
                // Vuelo ondulado: perpendicular sinusoidal a la persecución.
                let perpendicular = CGPoint(x: -direction.y, y: direction.x)
                let wave = CGFloat(sin(enemy.age * 6.5 + enemy.phase)) * 0.85
                direction = vNorm(vAdd(direction, vScale(perpendicular, wave)))
            case .chef:
                speedNow = updateChef(enemy, dt: dt, direction: &direction, distance: distance)
            default:
                break
            }

            // Rodeo simple: si hay un sólido justo delante, se mezcla una
            // componente tangencial (lado fijo por enemigo, sin oscilar) y la
            // proyección de colisión hace el resto deslizando. Los murciélagos
            // vuelan POR ENCIMA del campo: ni cercas ni pajares los paran.
            if enemy.kind != .bat && speedNow > 0 {
                direction = steeredDirection(from: enemy.position, direction: direction,
                                             radius: enemy.radius, seed: enemy.id)
            }
            if distance > 6 || enemy.kind == .chef {
                var moved = vAdd(enemy.position, vScale(direction, speedNow * CGFloat(dt)))
                if enemy.kind != .bat {
                    moved = resolveCollision(moved, radius: enemy.radius * 0.9)
                }
                enemy.position = moved
            }

            // Fuera de pantalla se mueve, pero no se anima ni se le toca la
            // barra: eso es trabajo para nadie (Alpha 2.2).
            enemy.onScreen = nearScreen(enemy.position, margin: 150)
            if !enemy.onScreen { continue }

            // Ciclo de 4 frames por distancia real, como el pollo. El arte
            // ya galopa con energía (y el murciélago trae su bob en el frame
            // 3), así que aquí no se suma squash ni balanceo fuerte encima:
            // solo una inclinación mínima y la altura de vuelo del murciélago.
            if enemy.kind == .bat {
                enemy.animPhase += dt * 2.3       // ~9 frames/s de aleteo
                enemy.sprite.position.y = 9
                enemy.sprite.zRotation = direction.x * 0.08
            } else {
                let travelled = vDist(enemy.position, positionBefore)
                enemy.animPhase += Double(travelled) / enemyStride(enemy.kind)
                enemy.sprite.position.y = 0
                enemy.sprite.zRotation = enemy.kind == .raccoon ? 0
                    : CGFloat(sin(enemy.animPhase * Double.pi * 2.0)) * 0.03
            }
            let frame = cycleFrame(enemy.animPhase + enemy.phase * 0.13)
            if frame != enemy.animFrame {
                enemy.animFrame = frame
                enemy.sprite.texture = animFrames(enemyPrefix(enemy.kind))[frame]
            }
            enemy.facingSign = updatedFacing(enemy.facingSign, timer: &enemy.flipTimer,
                                             directionX: direction.x, dt: dt)
            enemy.sprite.xScale = enemy.baseScaleX * enemy.facingSign
            enemy.sprite.yScale = enemy.baseScaleY

            // Z cuantizada a medios puntos y solo si cambia: reordenar la
            // escena entera cada frame por un 0,01 no le sirve a nadie.
            let z = (depthZ(forY: enemy.position.y - enemy.radius) * 2).rounded() / 2
            if z != enemy.node.zPosition { enemy.node.zPosition = z }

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
        // reproyecta (solo terrestres en pantalla; los lejanos se corrigen
        // solos al acercarse, en su propio movimiento).
        for enemy in enemies where !enemy.dead && enemy.kind != .bat && enemy.onScreen {
            enemy.position = resolveCollision(enemy.position, radius: enemy.radius * 0.9)
        }
    }

    /// El Chef: persigue, cada ~6 s se planta, tiembla y embiste en línea
    /// recta (esquivable), y de vez en cuando suelta ratas de la cocina.
    private func updateChef(_ chef: Enemy, dt: Double,
                            direction: inout CGPoint, distance: CGFloat) -> CGFloat {
        chef.sprite.zRotation = CGFloat(sin(chef.age * 7.0)) * 0.05

        chef.summonTimer -= dt
        if chef.summonTimer <= 0 {
            chef.summonTimer = 10.5
            if enemies.count < Balance.maxEnemies - 6 {
                for i in 0..<6 {
                    let angle = CGFloat(i) / 6.0 * CGFloat.pi * 2
                    spawnEnemy(kind: .rat, at: CGPoint(
                        x: chef.position.x + cos(angle) * 90,
                        y: chef.position.y + sin(angle) * 90))
                }
                showBanner("¡RATAS DE COCINA!", sub: "", color: Palette.red)
            }
        }

        if chef.chargeTimeLeft > 0 {
            chef.chargeTimeLeft -= dt
            direction = chef.chargeDirection
            return 350
        }
        if chef.telegraphTimer > 0 {
            chef.telegraphTimer -= dt
            // Tiembla antes de embestir: aviso claro para apartarse.
            chef.sprite.position.x = randF(-3, 3)
            if chef.telegraphTimer <= 0 {
                chef.sprite.position.x = 0
                chef.chargeDirection = direction
                chef.chargeTimeLeft = 0.72
                chef.chargeTimer = Double.random(in: 5.0...7.0)
                sound.play("horn", minInterval: 0.4, volume: 0.7)
            }
            return 0
        }
        chef.chargeTimer -= dt
        if chef.chargeTimer <= 0 && distance > 130 && distance < 560 {
            chef.telegraphTimer = 0.65
            return 0
        }
        // Con poca vida se pone nervioso y corre más.
        return chef.hp < chef.maxHP * 0.35 ? chef.speed * 1.25 : chef.speed
    }

    /// Separación por rejilla (Alpha 2.2): antes O(n²) — 7.140 pares con
    /// n=120 cada frame—; ahora cada bicho solo mira su celda de 110 pt y las
    /// vecinas, que es donde puede estar alguien a menos de ~66 pt.
    private func separateEnemies() {
        for a in enemies where !a.dead {
            forEachEnemy(near: a.position, radius: 80) { b in
                if b.id <= a.id { return true }
                let minDistance = (a.radius + b.radius) * 0.82
                let delta = vSub(b.position, a.position)
                let distSq = delta.x * delta.x + delta.y * delta.y
                if distSq >= minDistance * minDistance || distSq < 0.01 { return true }
                let distance = sqrt(distSq)
                let push = vScale(vNorm(delta), (minDistance - distance) * 0.5)
                if a.kind == .chef {
                    b.position = vAdd(b.position, vScale(push, 2))
                } else if b.kind == .chef {
                    a.position = vSub(a.position, vScale(push, 2))
                } else {
                    a.position = vSub(a.position, push)
                    b.position = vAdd(b.position, push)
                }
                return true
            }
        }
    }

    private func updateContactDamage() {
        if invulnTimer > 0 || starTimer > 0 { return }
        var worst: Enemy? = nil
        for enemy in enemies where !enemy.dead {
            let reach = enemy.radius + Balance.playerRadius
            if vDistSq(enemy.position, playerNode.position) < reach * reach {
                if worst == nil || enemy.damage > (worst?.damage ?? 0) {
                    worst = enemy
                }
            }
        }
        guard let attacker = worst else { return }

        if shieldCharges > 0 {
            shieldCharges -= 1
            invulnTimer = 0.8
            sound.play("escudo", minInterval: 0.1)
            lightHaptic.impactOccurred()
            spawnRing(at: playerNode.position, radius: 72,
                      color: SKColor(red: 0.55, green: 0.85, blue: 1.0, alpha: 1.0),
                      duration: 0.35, lineWidth: 5, fillAlpha: 0.12)
            spawnDamageNumber(at: vAdd(playerNode.position, CGPoint(x: 0, y: 50)),
                              text: shieldCharges > 0 ? "¡BLOQUEADO!" : "¡ESCUDO ROTO!",
                              color: SKColor(red: 0.65, green: 0.90, blue: 1.0, alpha: 1.0), big: true)
            for enemy in enemies where !enemy.dead && enemy.kind != .chef {
                if vDistSq(enemy.position, playerNode.position) < 130 * 130 {
                    enemy.knockback = vAdd(enemy.knockback,
                        vScale(vNorm(vSub(enemy.position, playerNode.position)), 240))
                }
            }
            return
        }

        let dealt = max(1.0, attacker.damage - armorPoints)
        hp -= dealt
        invulnTimer = 0.7
        playerFlashTimer = 0.16
        sound.play("hurt", minInterval: 0.1)
        mediumHaptic.impactOccurred()
        shake(attacker.kind == .chef ? 9 : 5)
        spawnDamageNumber(at: vAdd(playerNode.position, CGPoint(x: 0, y: 42)),
                          text: "-\(Int(dealt.rounded()))", color: Palette.red, big: true)

        // El golpe aparta un poco a los que te están mordiendo: aire para salir.
        for enemy in enemies where !enemy.dead && enemy.kind != .chef {
            if vDistSq(enemy.position, playerNode.position) < 120 * 120 {
                let away = vNorm(vSub(enemy.position, playerNode.position))
                enemy.knockback = vAdd(enemy.knockback, vScale(away, 190))
            }
        }

        if hp <= 0 {
            hp = 0
            endRun(victory: false)
        }
    }

    // MARK: Daño y efectos

    private func nearestEnemies(to point: CGPoint, maxDistance: CGFloat,
                                count: Int, excludingID: Int = -1) -> [Enemy] {
        var found: [(enemy: Enemy, distSq: CGFloat)] = []
        for enemy in enemies where !enemy.dead && enemy.id != excludingID {
            let d = vDistSq(enemy.position, point)
            if d <= maxDistance * maxDistance {
                found.append((enemy, d))
            }
        }
        found.sort { $0.distSq < $1.distSq }
        return found.prefix(count).map { $0.enemy }
    }

    private func applyDamage(_ enemy: Enemy, _ amount: Double,
                             knockback: CGPoint = CGPoint.zero, canCrit: Bool = true) {
        if enemy.dead { return }
        var dealt = amount * Double.random(in: 0.92...1.10)
        let isCrit = canCrit && chance(critChance)
        if isCrit {
            dealt *= 2.0
            sound.play("crit", minInterval: 0.15, volume: 0.8)
        }
        enemy.hp -= dealt
        enemy.sprite.color = SKColor.white
        enemy.sprite.colorBlendFactor = 0.85
        enemy.flashTimer = 0.08

        // Los tanques y El Chef casi no se mueven con los empujones.
        let mass: CGFloat = enemy.kind == .chef ? 0.06
            : (enemy.kind == .raccoon ? 0.35 : (enemy.elite ? 0.4 : 1.0))
        enemy.knockback = vAdd(enemy.knockback, vScale(knockback, mass))

        spawnDamageNumber(
            at: CGPoint(x: enemy.position.x + randF(-12, 12),
                        y: enemy.position.y + enemy.radius + 16),
            text: isCrit ? "\(Int(dealt.rounded()))!" : "\(Int(dealt.rounded()))",
            color: isCrit ? Palette.gold : Palette.cream,
            big: isCrit)

        if enemy.hp <= 0 {
            enemy.dead = true
        }
    }

    private func spawnDamageNumber(at position: CGPoint, text: String,
                                   color: SKColor, big: Bool) {
        // Topes duros y solo en pantalla (Alpha 2.2): antes 64 etiquetas
        // vivas, cada una re-renderizando su textura al nacer, también las
        // de enemigos que nadie estaba viendo. Las etiquetas se reciclan.
        if !nearScreen(position, margin: 40) { return }
        if damageNumbersAlive > 24 && !big { return }
        if damageNumbersAlive > 38 { return }
        damageNumbersAlive += 1
        let label: SKLabelNode
        if let pooled = damageLabelPool.popLast() {
            label = pooled
            label.removeAllActions()
            label.text = text
            label.fontSize = resolvedFontSize(big ? 23 : 17, font: Fonts.heavy)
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
            if self.damageLabelPool.count < 40 { self.damageLabelPool.append(label) }
        }
    }

    private func spawnRing(at position: CGPoint, radius: CGFloat, color: SKColor,
                           duration: Double = 0.35, lineWidth: CGFloat = 6,
                           fillAlpha: CGFloat = 0.0) {
        if !nearScreen(position, margin: radius) { return }
        let group = SKNode()
        group.position = position
        group.zPosition = 60
        if fillAlpha > 0 {
            let disc = fxSprite(softDiscTexture(), width: radius * 2, height: radius * 2,
                                color: color, alpha: min(1, fillAlpha * 2.2))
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
        ]))
    }

    private func burstFeathers(at position: CGPoint, count: Int, spread: CGFloat = 90) {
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

    private func updateWeapons(dt: Double) {
        for id in WeaponID.allCases {
            cooldowns[id] = max(-1.0, (cooldowns[id] ?? 0) - dt * hasteMult)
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
    }

    private func ready(_ id: WeaponID) -> Bool { (cooldowns[id] ?? 0) <= 0 }

    // 1) Picotazo Relámpago: al más cercano en rango, con arco de picotazo.
    private func updatePeck() {
        let level = weaponLevel(.picotazo)
        if !ready(.picotazo) { return }
        let range = CGFloat(tableValue(Balance.peckRange, level))
        let targets = nearestEnemies(to: playerNode.position, maxDistance: range,
                                     count: tableInt(Balance.peckTargets, level))
        if targets.isEmpty {
            // Sin enemigos a pico: si hay un pajar pegado, se pica el pajar.
            if let hay = nearestHay(to: playerNode.position, maxDistance: range + 30) {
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
                        knockback: vScale(direction, 130))
        }
    }

    // 2) Huevos Explosivos: buscan, explotan en área y rebotan a otro.
    private func updateEggs() {
        let level = weaponLevel(.huevos)
        if !ready(.huevos) { return }
        let count = tableInt(Balance.eggCount, level)
        let targets = nearestEnemies(to: playerNode.position, maxDistance: 540, count: count)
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
            egg.speed = 430
            egg.damage = tableValue(Balance.eggDamage, level)
            egg.bounces = tableInt(Balance.eggBounces, level)
            egg.explosionRadius = CGFloat(tableValue(Balance.eggRadius, level))
            egg.life = 4.5
            egg.velocity = vScale(vNorm(vSub(target.position, node.position)), egg.speed)
            projectiles.append(egg)
        }
    }

    private func explodeEgg(_ egg: Projectile, hit: Enemy?) {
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

        for enemy in enemies where !enemy.dead {
            let reach = egg.explosionRadius + enemy.radius
            if vDistSq(enemy.position, center) <= reach * reach {
                let away = vNorm(vSub(enemy.position, center))
                applyDamage(enemy, egg.damage, knockback: vScale(away, 170))
            }
        }

        damageHayInRadius(center: center, radius: egg.explosionRadius, amount: egg.damage)
        if egg.bounces > 0 {
            egg.bounces -= 1
            let next = nearestEnemies(to: center, maxDistance: 400, count: 1,
                                      excludingID: hit?.id ?? -1)
            if let target = next.first {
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
    private func updateFeathers() {
        let level = weaponLevel(.plumas)
        if !ready(.plumas) { return }
        guard let nearest = nearestEnemies(to: playerNode.position,
                                           maxDistance: 480, count: 1).first else {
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
            feather.speed = 500
            feather.damage = tableValue(Balance.featherDamage, level)
            feather.velocity = CGPoint(x: cos(angle) * feather.speed,
                                       y: sin(angle) * feather.speed)
            feather.outTime = Double(range / feather.speed)
            feather.life = 4.5
            projectiles.append(feather)
        }
    }

    // 4) Cacareo Sónico: onda que daña y EMPUJA a todo el corral.
    private func updateCluck() {
        let level = weaponLevel(.cacareo)
        if !ready(.cacareo) { return }
        let radius = CGFloat(tableValue(Balance.cluckRadius, level))
        let inRange = enemies.filter {
            !$0.dead && vDistSq($0.position, playerNode.position)
                <= (radius + 30) * (radius + 30)
        }
        if inRange.isEmpty {
            cooldowns[.cacareo] = 0.18
            return
        }
        cooldowns[.cacareo] = tableValue(Balance.cluckCooldown, level)
        sound.play("cluck", minInterval: 0.3)
        lightHaptic.impactOccurred()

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
                        knockback: vScale(away, knock))
        }
    }

    // 5) Pollitos Valientes: orbitan al pollo y disparan maíz.
    private func updateChicks(dt: Double) {
        let level = weaponLevel(.pollitos)
        let wanted = level > 0 ? tableInt(Balance.chickCount, level) : 0
        while chicks.count < wanted {
            let sprite = SKSpriteNode(texture: animFrames("chick")[0])
            sprite.size = CGSize(width: 46, height: 46)   // x1.10, ciclo nuevo
            let chick = ChickAlly(sprite: sprite)
            chick.baseScaleX = abs(sprite.xScale)
            chick.baseScaleY = abs(sprite.yScale)
            let shadow = makeShadow(width: 24)
            shadow.position = CGPoint(x: 0, y: -15)
            chick.node.addChild(shadow)
            chick.node.addChild(sprite)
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
            let orbit: CGFloat = 72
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
            let frame = cycleFrame(chick.animPhase + Double(index) * 0.27)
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
                                              maxDistance: 360, count: 1).first {
                    chick.cooldown = tableValue(Balance.chickCooldown, level)
                    let node = makeSprite("corn", size: 17)
                    node.position = chick.node.position
                    node.zPosition = 62
                    worldNode.addChild(node)
                    let seed = Projectile(kind: .seed, node: node)
                    seed.target = enemy
                    seed.speed = 480
                    seed.damage = tableValue(Balance.chickDamage, level)
                    seed.life = 1.6
                    seed.velocity = vScale(vNorm(vSub(enemy.position, node.position)), seed.speed)
                    projectiles.append(seed)
                    sound.play("peck", minInterval: 0.14, volume: 0.55, varyPitch: true)
                } else {
                    chick.cooldown = 0.12
                }
            }
        }
    }

    // 6) Tornado de Plumas: deambula alrededor, daña continuo y succiona.
    private func updateTornados(dt: Double) {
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
            let orbit = 165.0 + 75.0 * sin(elapsed * 0.55 + unit.phase)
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
                for enemy in enemies where !enemy.dead {
                    let reach = radius + enemy.radius
                    if vDistSq(enemy.position, unit.node.position) <= reach * reach {
                        // Succión suave hacia el ojo del tornado.
                        let inward = vNorm(vSub(unit.node.position, enemy.position))
                        applyDamage(enemy, tick, knockback: vScale(inward, 55))
                    }
                }
            }
        }
    }

    // MARK: Proyectiles

    private func updateProjectiles(dt: Double) {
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
                                                    maxDistance: 420, count: 1).first {
                    projectile.target = next
                } else {
                    projectile.node.position = vAdd(projectile.node.position,
                                                    vScale(projectile.velocity, CGFloat(dt)))
                    if projectile.age > 0.5 { explodeEgg(projectile, hit: nil) }
                }

            case .seed:
                if let target = projectile.target, !target.dead {
                    projectile.velocity = vScale(
                        vNorm(vSub(target.position, projectile.node.position)), projectile.speed)
                    projectile.node.position = vAdd(projectile.node.position,
                                                    vScale(projectile.velocity, CGFloat(dt)))
                    projectile.node.zRotation += CGFloat(dt * 12.0)
                    if vDist(projectile.node.position, target.position) < target.radius + 10 {
                        applyDamage(target, projectile.damage)
                        projectile.dead = true
                    }
                } else {
                    projectile.node.position = vAdd(projectile.node.position,
                                                    vScale(projectile.velocity, CGFloat(dt)))
                }

            case .feather:
                projectile.node.zRotation += CGFloat(dt * 17.0)
                if !projectile.returning && projectile.age >= projectile.outTime {
                    projectile.returning = true
                    projectile.hitIDs.removeAll()   // a la vuelta vuelve a cortar
                    projectile.hitHayIDs.removeAll()
                }
                if projectile.returning {
                    let toPlayer = vSub(playerNode.position, projectile.node.position)
                    if vLength(toPlayer) < 34 {
                        projectile.dead = true
                        continue
                    }
                    let desired = vScale(vNorm(toPlayer), 620)
                    let turn = CGFloat(min(1.0, dt * 6.5))
                    projectile.velocity = vAdd(projectile.velocity,
                                               vScale(vSub(desired, projectile.velocity), turn))
                } else {
                    // Frena al final del recorrido, como un boomerang de verdad.
                    projectile.velocity = vScale(projectile.velocity,
                                                 CGFloat(max(0.0, 1.0 - dt * 0.8)))
                }
                projectile.node.position = vAdd(projectile.node.position,
                                                vScale(projectile.velocity, CGFloat(dt)))
                // Solo vecinos de rejilla: antes cada pluma recorría la horda
                // entera y todos los props, cada frame.
                forEachEnemy(near: projectile.node.position, radius: 80) { enemy in
                    if projectile.hitIDs.contains(enemy.id) { return true }
                    let reach = enemy.radius + 24
                    if vDistSq(enemy.position, projectile.node.position) <= reach * reach {
                        projectile.hitIDs.insert(enemy.id)
                        applyDamage(enemy, projectile.damage,
                                    knockback: vScale(vNorm(projectile.velocity), 90))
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
                    projectile.hitHayIDs.insert(hay.id)
                    damageHay(hay, projectile.damage)
                }

            case .bullet:
                // Subpasos: una bala de rifle hace ~16 pt por frame y no debe
                // saltarse a una rata fina ni una cerca... bueno, la cerca sí:
                // las cercas no paran balas, los graneros sí (ver abajo).
                var travelled: CGFloat = 0
                let total = vLength(projectile.velocity) * CGFloat(dt)
                let bulletDirection = vNorm(projectile.velocity)
                while travelled < total && !projectile.dead {
                    let step = min(9, total - travelled)
                    projectile.node.position = vAdd(projectile.node.position,
                        vScale(bulletDirection, step))
                    travelled += step
                    // Rejilla, no la horda entera por subpaso: con minigun y
                    // escopeta esto eran decenas de miles de distancias/frame.
                    forEachEnemy(near: projectile.node.position, radius: 70) { enemy in
                        if projectile.hitIDs.contains(enemy.id) { return true }
                        let reach = enemy.radius + 9
                        if vDistSq(enemy.position, projectile.node.position) <= reach * reach {
                            projectile.hitIDs.insert(enemy.id)
                            applyDamage(enemy, projectile.damage,
                                        knockback: vScale(bulletDirection, projectile.knockForce))
                            if projectile.pierce > 0 {
                                projectile.pierce -= 1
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
                            && vDistSq(hay.center, projectile.node.position) <= (hay.radius + 6) * (hay.radius + 6) {
                            hayHit = hay
                            return false
                        }
                        return true
                    }
                    if let hay = hayHit {
                        projectile.hitHayIDs.insert(hay.id)
                        damageHay(hay, projectile.damage)
                        if projectile.pierce > 0 {
                            projectile.pierce -= 1
                        } else {
                            projectile.dead = true
                        }
                    }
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
                    }
                case .seed, .bullet, .grenade:
                    spawnSpark(at: projectile.node.position)
                    projectile.dead = true
                }
            }
        }
        for projectile in projectiles where projectile.dead {
            projectile.node.removeFromParent()
        }
        projectiles.removeAll { $0.dead }
    }

    // MARK: Muertes, maíz y corazones

    private func cleanupDead() {
        var chefFell = false
        for enemy in enemies where enemy.dead {
            enemy.node.removeFromParent()
            kills += 1
            if enemy.kind == .chef {
                chefFell = true
                burstFeathers(at: enemy.position, count: 30, spread: 260)
                spawnRing(at: enemy.position, radius: 220, color: Palette.gold,
                           duration: 0.7, lineWidth: 10, fillAlpha: 0.15)
                shake(10)
                continue
            }
            sound.play("pop", minInterval: 0.07, volume: 0.85, varyPitch: true)
            if enemy.elite || chance(0.35) {
                burstFeathers(at: enemy.position, count: enemy.elite ? 10 : 3, spread: 80)
            }
            if enemy.xpValue > 0 {
                dropCorn(at: enemy.position, value: enemy.xpValue)
            }
            spawnSmoke(at: enemy.position, big: enemy.elite)
            if enemy.elite {
                // El élite siempre deja cofre (mejora gratis) y corazón.
                dropPickup(.chest, at: enemy.position)
                dropHeart(at: vAdd(enemy.position, CGPoint(x: randF(-34, 34), y: randF(-10, 30))))
                sound.play("cofre", minInterval: 0.2)
            } else if chance(heartChance) {
                dropHeart(at: vAdd(enemy.position, CGPoint(x: randF(-26, 26), y: randF(-10, 26))))
            }
        }
        enemies.removeAll { $0.dead }
        if chefFell {
            boss = nil
            // Si el reloj pasó de 10:00 peleando, igual cuenta: nadie pierde
            // una pelea ganada por un cronómetro.
            endRun(victory: true)
        }
    }

    private func dropCorn(at position: CGPoint, value: Int) {
        let value = bloodMoonActive ? value * 2 : value   // luna de sangre: maíz doble
        // Si el campo está tapizado de maíz, el viejo se fusiona en mazorcas
        // grandes en vez de seguir creando nodos.
        let corns = drops.count > 200 ? drops.filter { $0.kind == .corn && !$0.dead } : []
        if corns.count > 190 {
            let oldest = Array(corns.prefix(28))
            if let keeper = oldest.first {
                var total = keeper.value
                for corn in oldest.dropFirst() {
                    total += corn.value
                    corn.dead = true
                    corn.node.removeFromParent()
                }
                keeper.value = total
                keeper.node.size = CGSize(width: 38, height: 38)
                keeper.node.color = Palette.gold
                keeper.node.colorBlendFactor = 0.45
                drops.removeAll { $0.dead }
            }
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
    }

    private func dropHeart(at position: CGPoint) {
        if drops.filter({ $0.kind == .heart }).count >= 6 { return }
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

    private func updateDrops(dt: Double) {
        let player = playerNode.position
        for drop in drops where !drop.dead {
            drop.age += dt
            let distSq = vDistSq(drop.node.position, player)

            if drop.kind == .corn && distSq < magnetRadius * magnetRadius {
                drop.magnetized = true
            }

            if drop.magnetized {
                // Vuela hacia el pico acelerando.
                let desired = vScale(vNorm(vSub(player, drop.node.position)), 700)
                let turn = CGFloat(min(1.0, dt * 8.0))
                drop.velocity = vAdd(drop.velocity, vScale(vSub(desired, drop.velocity), turn))
                drop.node.position = vAdd(drop.node.position, vScale(drop.velocity, CGFloat(dt)))
            } else if vLength(drop.velocity) > 2 {
                drop.node.position = vAdd(drop.node.position, vScale(drop.velocity, CGFloat(dt)))
                drop.velocity = vScale(drop.velocity, CGFloat(max(0.0, 1.0 - dt * 5.0)))
            }
            if drop.kind == .corn && distSq < 650 * 650 {
                drop.node.zRotation = CGFloat(sin(drop.age * 3.0)) * 0.22
            }

            // Los pickups (no el maíz) caducan, parpadeando antes de irse.
            if drop.kind != .corn {
                let life = drop.kind == .chest ? 45.0 : Balance.pickupLife
                if drop.age > life {
                    drop.dead = true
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
                drop.node.removeFromParent()
                collectDrop(drop)
            }
        }
        drops.removeAll { $0.dead }
    }

    private func gainXP(_ amount: Int) {
        xp += amount
        while xp >= xpNeeded {
            xp -= xpNeeded
            level += 1
            pendingLevels += 1
            xpNeeded = xpRequired(forLevel: level)
        }
    }

    // MARK: Subir de nivel

    private func openLevelUp() {
        if pendingLevels <= 0 { return }
        pendingLevels -= 1
        choiceLevelShown = level - pendingLevels
        state = .levelUp
        worldNode.isPaused = true
        endJoystick()
        choices = rollChoices()
        sound.play("levelup", minInterval: 0)
        notifyHaptic.notificationOccurred(.success)
        showLevelUpOverlay()
    }

    /// Pool de cartas Alpha 2: máximo 6 armas (picotazo + 5) para que la
    /// build tenga identidad, pasivas sin slot, y las guns SE VEN: mientras
    /// no lleves ninguna, una de las tres cartas es siempre una gun (y en los
    /// primeros niveles eso significa gun en la primera o segunda carta de
    /// la noche, sí o sí). Con gun ya en la mano, las guns nuevas pesan el
    /// doble que el resto hasta tener dos.
    private func rollChoices() -> [LevelChoice] {
        let ownedWeapons = WeaponID.allCases.filter { weaponLevel($0) > 0 }
        let gunsOwned = ownedWeapons.filter { $0.isGun }.count
        var weaponIDs: [WeaponID] = []
        for id in WeaponID.allCases where weaponLevel(id) < 5 {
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
            var weight = 3
            if id.isGun && weaponLevel(id) == 0 && gunsOwned < 2 { weight = 6 }
            if weaponLevel(id) > 0 { weight = 4 }   // subir lo tuyo apetece más
            for _ in 0..<weight { bag.append(.weapon(id)) }
        }
        for id in PassiveID.allCases where passiveLevel(id) < 5 {
            for _ in 0..<3 { bag.append(.passive(id)) }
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
            case .heal, .score, .vacuum:
                continue
            }
        }
        picked.shuffle()

        // Todo al máximo (o casi): premios en vez de cartas vacías.
        let extras: [LevelChoice] = [
            LevelChoice(kind: .heal, icon: "heart", tag: "BANQUETE DEL CORRAL",
                        title: "Sancocho de maíz",
                        detail: "Recupera 50 de vida al instante. Como nuevo."),
            LevelChoice(kind: .vacuum, icon: "magnet", tag: "IMÁN TOTAL",
                        title: "¡Todo el maíz!",
                        detail: "Cada grano del campo vuela directo a tu pico."),
            LevelChoice(kind: .score, icon: "goldenegg", tag: "GLORIA",
                        title: "Leyenda de la granja",
                        detail: "+1.000 puntos. Pura fama de corral.")
        ]
        var extraIndex = 0
        while picked.count < 3 && extraIndex < extras.count {
            picked.append(extras[extraIndex])
            extraIndex += 1
        }
        return picked
    }

    private func applyChoice(_ choice: LevelChoice) {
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
                hp = min(maxHP, hp + 28.0)   // la vida nueva viene llena y con ñapa
            }
        case .heal:
            hp = min(maxHP, hp + 50.0)
            sound.play("heart", minInterval: 0)
        case .score:
            scoreBonus += 1000
        case .vacuum:
            for drop in drops where drop.kind == .corn {
                drop.magnetized = true
            }
        }
        sound.play("tap", minInterval: 0)
        lightHaptic.impactOccurred()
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

    private func weaponIcon(_ id: WeaponID) -> String {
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
        }
    }

    private func passiveIcon(_ id: PassiveID) -> String {
        switch id {
        case .patas:   return "chicken2"
        case .corazon: return "heart"
        case .iman:    return "magnet"
        case .cascara: return "shield"
        case .suerte:  return "star"
        }
    }

    private func weaponChoice(_ id: WeaponID) -> LevelChoice {
        let current = weaponLevel(id)
        let next = current + 1
        let tag = current == 0 ? (id.isGun ? "★ ARMA DE FUEGO" : "★ ARMA NUEVA") : "ARMA · NIVEL \(current) → \(next)"
        let name: String
        let detail: String

        switch id {
        case .picotazo:
            name = "Picotazo Relámpago"
            detail = "Pica a \(tableInt(Balance.peckTargets, next)) "
                + (tableInt(Balance.peckTargets, next) == 1 ? "enemigo" : "enemigos")
                + " cercanos por \(Int(tableValue(Balance.peckDamage, next))) de daño, "
                + "cada \(String(format: "%.2f", tableValue(Balance.peckCooldown, next))) s. "
                + "El pico no descansa."
        case .huevos:
            name = "Huevos Explosivos"
            detail = "\(tableInt(Balance.eggCount, next)) "
                + (tableInt(Balance.eggCount, next) == 1 ? "huevo que explota" : "huevos que explotan")
                + " por \(Int(tableValue(Balance.eggDamage, next))) en área y "
                + (tableInt(Balance.eggBounces, next) == 1
                    ? "rebota a otro enemigo."
                    : "rebotan \(tableInt(Balance.eggBounces, next)) veces entre enemigos.")
        case .plumas:
            name = "Plumas Boomerang"
            detail = "\(tableInt(Balance.featherCount, next)) plumas que atraviesan "
                + "la manada por \(Int(tableValue(Balance.featherDamage, next))) de daño... "
                + "y regresan cortando otra vez."
        case .cacareo:
            name = "Cacareo Sónico"
            detail = "¡CO-CO-RO-CÓ! Onda de \(Int(tableValue(Balance.cluckDamage, next))) "
                + "de daño que EMPUJA a todos los que te rodean. Aire, por fin."
        case .pollitos:
            name = "Pollitos Valientes"
            detail = "\(tableInt(Balance.chickCount, next)) "
                + (tableInt(Balance.chickCount, next) == 1 ? "pollito aliado orbita" : "pollitos aliados orbitan")
                + " contigo y disparan maíz de \(Int(tableValue(Balance.chickDamage, next))) de daño."
        case .tornado:
            name = "Tornado de Plumas"
            detail = "\(tableInt(Balance.tornadoCount, next)) "
                + (tableInt(Balance.tornadoCount, next) == 1 ? "tornado deambula" : "tornados deambulan")
                + " a tu alrededor: \(Int(tableValue(Balance.tornadoDPS, next))) de daño "
                + "por segundo y succionan enemigos."
        case .escopeta:
            name = "Escopeta de Maíz"
            detail = "\(tableInt(Balance.shotgunPellets, next)) perdigones de maíz en abanico, "
                + "\(Int(tableValue(Balance.shotgunDamage, next))) de daño cada uno y un empujón "
                + "de los que tumban zorros. De cerca, eso sí."
        case .rifle:
            name = "Rifle de Huevos"
            detail = "Tiro preciso de \(Int(tableValue(Balance.rifleDamage, next))) de daño cada "
                + "\(String(format: "%.2f", tableValue(Balance.rifleCooldown, next))) s"
                + (tableInt(Balance.riflePierce, next) > 0
                    ? " y atraviesa \(tableInt(Balance.riflePierce, next)) enemigos más. Francotirador de corral."
                    : ". El zorro más cercano, primero.")
        case .minigun:
            name = "Minigun de Plumas"
            detail = "Una manguera de plumas: \(Int((1.0 / tableValue(Balance.minigunCooldown, next)).rounded())) "
                + "tiros por segundo de \(String(format: "%.0f", tableValue(Balance.minigunDamage, next))) "
                + "de daño. Poco a poco... muy rápido."
        case .lanzahuevos:
            name = "Lanzahuevos"
            detail = "\(tableInt(Balance.launcherCount, next)) "
                + (tableInt(Balance.launcherCount, next) == 1 ? "granada en arco" : "granadas en arco")
                + " de \(Int(tableValue(Balance.launcherDamage, next))) de daño en un área enorme. "
                + "Vuela por encima de cercas y graneros."
        }
        return LevelChoice(kind: .weapon(id), icon: weaponIcon(id),
                           tag: tag, title: name, detail: detail)
    }

    private func passiveChoice(_ id: PassiveID) -> LevelChoice {
        let current = passiveLevel(id)
        let next = current + 1
        let tag = current == 0 ? "PASIVA NUEVA" : "PASIVA · NIVEL \(current) → \(next)"
        let name: String
        let detail: String

        switch id {
        case .patas:
            name = "Patas Ligeras"
            detail = "+8 % de velocidad (total +\(next * 8) %). "
                + "Un pollo rápido es un pollo vivo."
        case .corazon:
            name = "Corazón de Gallina"
            detail = "+20 de vida máxima y te curas 28 ahora mismo. "
                + "Pechuga con aguante."
        case .iman:
            name = "Imán de Maíz"
            detail = "El maíz vuela a tu pico desde mucho más lejos "
                + "(\(Int(95 + next * 52)) pasos de pollo)."
        case .cascara:
            name = "Cáscara Dura"
            detail = "Cada golpe enemigo duele \(next * 2) menos. "
                + "Naciste en una cáscara; úsala."
        case .suerte:
            name = "Trébol del Corral"
            detail = "Críticos de daño doble al \(5 + next * 6) % "
                + "y caen más corazones que curan."
        }
        return LevelChoice(kind: .passive(id), icon: passiveIcon(id),
                           tag: tag, title: name, detail: detail)
    }
}

// MARK: - Alpha 2: entorno con colisión, guns, pajares, buffs, dash y eventos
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
        case .rat:     return 48
        case .fox:     return 68
        case .bat:     return 1
        case .raccoon: return 44
        case .chef:    return 58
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
        let center = chunkKey(for: playerNode.position)
        var wanted: Set<ChunkKey> = []
        for dx in -2...2 {
            for dy in -2...2 {
                wanted.insert(ChunkKey(x: center.x + dx, y: center.y + dy))
            }
        }
        if !force && wanted == loadedChunks { return }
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
        for key in wanted where !loadedChunks.contains(key) {
            generateChunk(key)
        }
        loadedChunks = wanted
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

        if kind == "lantern" {
            // Halo cálido: UN sprite suave aditivo (antes dos SKShapeNode
            // grandes por farol: fill rate y draw calls por nada).
            let glow = fxSprite(softDiscTexture(), width: 215, height: 215,
                                color: SKColor(red: 1.0, green: 0.62, blue: 0.22, alpha: 1.0),
                                alpha: 0.30)
            glow.blendMode = .add
            glow.position = CGPoint(x: 0, y: 96)
            glow.zPosition = 2
            prop.node.addChild(glow)
        }
        if golden {
            let glow = fxSprite(softDiscTexture(), width: 150, height: 150,
                                color: SKColor(red: 1.0, green: 0.82, blue: 0.30, alpha: 1.0),
                                alpha: 0.38)
            glow.blendMode = .add
            glow.position = CGPoint(x: 0, y: 38)
            glow.zPosition = -1
            prop.node.addChild(glow)
        }
        prop.node.addChild(sprite)
        prop.node.zPosition = depthZ(forY: point.y)
        worldNode.addChild(prop.node)
        props.append(prop)
        propsByChunk[chunk, default: []].append(prop)
    }

    // MARK: Colisión (círculo y rectángulo, con deslizamiento por proyección)

    func resolveCollision(_ point: CGPoint, radius: CGFloat) -> CGPoint {
        var result = point
        for _ in 0..<2 {
            // Solo los chunks vecinos (340 pt cubre el granero más grande):
            // antes esto recorría los ~200 props cargados, dos veces, por
            // cada enemigo y cada frame.
            forEachProp(near: result, radius: 340) { prop in
                if !prop.solid { return true }
                if abs(prop.center.x - result.x) > 340 || abs(prop.center.y - result.y) > 340 { return true }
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
        forEachProp(near: point, radius: 340) { prop in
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
        forEachProp(near: point, radius: 340) { prop in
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
        // Límites duros: 6 jirones de niebla y 12 luciérnagas, reciclados.
        // Alpha 2.2: sprites suaves en vez de SKShapeNode (la niebla era
        // fill rate puro sobre toda la pantalla) y un poco menos de cada uno.
        for i in 0..<6 {
            let fog = fxSprite(softDiscTexture(), width: randF(300, 440),
                               height: randF(80, 120), color: Palette.tealFog,
                               alpha: i % 2 == 0 ? 0.10 : 0.15)
            fog.zPosition = 82
            fog.position = CGPoint(x: randF(-500, 500), y: randF(-600, 600))
            worldNode.addChild(fog)
            fogNodes.append(fog)
        }
        for _ in 0..<12 {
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
        let player = playerNode.position
        for prop in props where !prop.dead {
            // Lo lejano ni se reordena ni parpadea: solo existe.
            if abs(prop.center.x - player.x) > 950 || abs(prop.center.y - player.y) > 1100 {
                continue
            }
            let z = (depthZ(forY: prop.center.y) * 2).rounded() / 2
            if z != prop.node.zPosition { prop.node.zPosition = z }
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
        if bloodMoonActive {
            ambientOverlay.color = SKColor(red: 0.62, green: 0.08, blue: 0.08,
                                           alpha: 0.20 + CGFloat(sin(elapsed * 2.2)) * 0.035)
            return
        }
        // Noche teal -> madrugada violeta -> amanecer naranja hacia El Chef.
        let keys: [(Double, CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (0,   0.04, 0.16, 0.20, 0.12),
            (240, 0.05, 0.12, 0.22, 0.12),
            (420, 0.16, 0.10, 0.26, 0.12),
            (510, 0.42, 0.20, 0.16, 0.14),
            (600, 0.95, 0.58, 0.24, 0.18),
            (720, 0.95, 0.58, 0.24, 0.18)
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

    func nearestHay(to point: CGPoint, maxDistance: CGFloat) -> Prop? {
        var best: Prop? = nil
        var bestSq = maxDistance * maxDistance
        forEachProp(near: point, radius: maxDistance) { prop in
            if prop.isHay {
                let d = vDistSq(prop.center, point)
                if d <= bestSq { bestSq = d; best = prop }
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
    func aimedPoint(range: CGFloat) -> CGPoint? {
        let player = playerNode.position
        let enemy = nearestEnemies(to: player, maxDistance: range, count: 1).first
        let hay = nearestHay(to: player, maxDistance: range)
        guard let hay = hay else { return enemy?.position }
        let hayDistance = vDist(hay.center, player)
        guard let enemy = enemy else { return hay.center }
        let enemyDistance = vDist(enemy.position, player)
        if enemyDistance > Balance.hayEnemyRange { return hay.center }
        if hayDistance <= Balance.hayCloseRange && hayDistance < enemyDistance {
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
            if chance(0.55) {
                dropPickup(.chest, at: at)
            } else {
                dropPickup(.goldenegg, at: at)
                dropHeart(at: vAdd(at, CGPoint(x: 36, y: 6)))
            }
            dropCorn(at: vAdd(at, CGPoint(x: -34, y: 4)), value: 5)
            return
        }
        // Tabla de botín: siempre algo útil, a veces algo glorioso.
        let roll = Double.random(in: 0...1)
        if roll < 0.20 {
            dropHeart(at: at)
        } else if roll < 0.40 {
            for i in 0..<3 {
                dropCorn(at: vAdd(at, CGPoint(x: CGFloat(i - 1) * 34, y: randF(-8, 18))), value: 3)
            }
        } else if roll < 0.49 {
            dropPickup(.magnet, at: at)
        } else if roll < 0.58 {
            dropPickup(.shield, at: at)
        } else if roll < 0.68 {
            dropPickup(.chili, at: at)
        } else if roll < 0.78 {
            dropPickup(.coffee, at: at)
        } else if roll < 0.84 {
            dropPickup(.star, at: at)
        } else if roll < 0.91 {
            dropPickup(.bomb, at: at)
        } else {
            dropPickup(.goldenegg, at: at)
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
        let count = big ? 6 : 2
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

    func fireBullet(angle: CGFloat, speed: CGFloat, damage: Double, life: Double,
                    pierce: Int, knock: CGFloat, textureName: String = "bullet",
                    size: CGFloat = 22) {
        let direction = CGPoint(x: cos(angle), y: sin(angle))
        let node = makeAspectSprite(textureName, width: size)
        node.position = vAdd(playerNode.position, vAdd(vScale(direction, 40), CGPoint(x: 0, y: 2)))
        node.zPosition = 64
        node.zRotation = angle
        worldNode.addChild(node)
        let bullet = Projectile(kind: .bullet, node: node)
        bullet.velocity = vScale(direction, speed)
        bullet.speed = speed
        bullet.damage = damage
        bullet.life = life
        bullet.pierce = pierce
        bullet.knockForce = knock
        projectiles.append(bullet)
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
        if chance(shellChance) && claimFX() {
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
        guard let target = aimedPoint(range: range + 50) else {
            cooldowns[.escopeta] = 0.10
            return
        }
        cooldowns[.escopeta] = tableValue(Balance.shotgunCooldown, level)
        let direction = vNorm(vSub(target, playerNode.position))
        let base = atan2(direction.y, direction.x)
        let pellets = tableInt(Balance.shotgunPellets, level)
        for i in 0..<pellets {
            let spread = pellets == 1 ? 0
                : (CGFloat(i) / CGFloat(pellets - 1) - 0.5) * 0.58 + randF(-0.035, 0.035)
            let speed = randF(720, 820)
            fireBullet(angle: base + spread, speed: speed,
                       damage: tableValue(Balance.shotgunDamage, level),
                       life: Double((range + randF(-30, 40)) / speed),
                       pierce: 0, knock: 300, size: 19)
        }
        sound.play("escopeta", minInterval: 0.08, varyPitch: true)
        lightHaptic.impactOccurred()
        shake(2.6)
        gunFired(angle: base, bigFlash: true, shellChance: 0.9)
    }

    func updateRifle() {
        let level = weaponLevel(.rifle)
        if !ready(.rifle) { return }
        guard let target = aimedPoint(range: 640) else {
            cooldowns[.rifle] = 0.10
            return
        }
        cooldowns[.rifle] = tableValue(Balance.rifleCooldown, level)
        let direction = vNorm(vSub(target, playerNode.position))
        let angle = atan2(direction.y, direction.x) + randF(-0.012, 0.012)
        fireBullet(angle: angle, speed: 1020,
                   damage: tableValue(Balance.rifleDamage, level),
                   life: 0.85, pierce: tableInt(Balance.riflePierce, level),
                   knock: 150, size: 26)
        sound.play("rifle", minInterval: 0.06, varyPitch: true)
        gunFired(angle: angle, bigFlash: false, shellChance: 0.8)
    }

    func updateMinigun() {
        let level = weaponLevel(.minigun)
        if !ready(.minigun) { return }
        guard let target = aimedPoint(range: 540) else {
            cooldowns[.minigun] = 0.08
            return
        }
        cooldowns[.minigun] = tableValue(Balance.minigunCooldown, level)
        let direction = vNorm(vSub(target, playerNode.position))
        let angle = atan2(direction.y, direction.x) + randF(-0.07, 0.07)
        fireBullet(angle: angle, speed: 900,
                   damage: tableValue(Balance.minigunDamage, level),
                   life: 0.68, pierce: 0, knock: 55,
                   textureName: "feather", size: 26)
        sound.play("minigun", minInterval: 0.045, volume: 0.75, varyPitch: true)
        gunFired(angle: angle, bigFlash: false, shellChance: 0.35)
    }

    func updateLauncher() {
        let level = weaponLevel(.lanzahuevos)
        if !ready(.lanzahuevos) { return }
        guard let target = aimedPoint(range: 580) else {
            cooldowns[.lanzahuevos] = 0.14
            return
        }
        cooldowns[.lanzahuevos] = tableValue(Balance.launcherCooldown, level)
        let count = tableInt(Balance.launcherCount, level)
        let others = nearestEnemies(to: playerNode.position, maxDistance: 580, count: count + 2)
        for i in 0..<count {
            var landing = target
            if i > 0 {
                if i < others.count {
                    landing = others[i].position
                } else {
                    landing = vAdd(target, CGPoint(x: randF(-110, 110), y: randF(-110, 110)))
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
                SKAction.wait(forDuration: 0.72),
                SKAction.fadeOut(withDuration: 0.12),
                SKAction.removeFromParent()
            ]))
            let grenade = Projectile(kind: .grenade, node: node)
            grenade.damage = tableValue(Balance.launcherDamage, level)
            grenade.explosionRadius = CGFloat(tableValue(Balance.launcherRadius, level))
            grenade.startPosition = node.position
            grenade.endPosition = landing
            grenade.flightDuration = 0.72 + Double(i) * 0.09
            grenade.life = 2.0
            projectiles.append(grenade)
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
        mediumHaptic.impactOccurred()
        for enemy in enemies where !enemy.dead {
            let reach = grenade.explosionRadius + enemy.radius
            if vDistSq(enemy.position, center) <= reach * reach {
                let away = vNorm(vSub(enemy.position, center))
                applyDamage(enemy, grenade.damage, knockback: vScale(away, 300))
            }
        }
        damageHayInRadius(center: center, radius: grenade.explosionRadius,
                          amount: grenade.damage)
    }

    /// El arma en las alas: la última gun tocada (o la de mayor nivel),
    /// apuntando al objetivo con giro suave, volteada sin quedar patas arriba.
    func updateGunOverlay(dt: Double) {
        muzzleFlash.alpha = max(0, muzzleFlash.alpha - CGFloat(dt) * 11)
        recoilTimer = max(0, recoilTimer - dt)
        let owned = WeaponID.allCases.filter { $0.isGun && weaponLevel($0) > 0 }
        guard let shown = (lastGun.flatMap { owned.contains($0) ? $0 : nil })
            ?? owned.max(by: { weaponLevel($0) < weaponLevel($1) }) else {
            gunSprite?.removeFromParent()
            gunSprite = nil
            gunShown = nil
            return
        }
        if gunShown != shown || gunSprite == nil {
            gunSprite?.removeFromParent()
            let width: CGFloat = shown == .minigun ? 84 : (shown == .lanzahuevos ? 78 : 80)
            let sprite = makeAspectSprite(weaponIcon(shown), width: width)
            sprite.anchorPoint = CGPoint(x: 0.24, y: 0.5)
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
            if let target = aimedPoint(range: 580) {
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

        let recoil: CGFloat = recoilTimer > 0 ? -9.0 * CGFloat(recoilTimer / 0.09) : 0
        let direction = CGPoint(x: cos(gunAngle), y: sin(gunAngle))
        gun.position = vAdd(CGPoint(x: 4, y: -2), vScale(direction, recoil))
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

    func floatingText(_ text: String, color: SKColor = Palette.gold) {
        spawnDamageNumber(at: vAdd(playerNode.position, CGPoint(x: 0, y: 58)),
                          text: text, color: color, big: true)
    }

    func collectDrop(_ drop: Drop) {
        let player = playerNode.position
        switch drop.kind {
        case .corn:
            sound.play("corn", minInterval: 0.055, volume: 0.85, varyPitch: true)
            gainXP(drop.value)
        case .heart:
            let healed = min(24.0, maxHP - hp)
            hp = min(maxHP, hp + 24.0)
            sound.play("heart", minInterval: 0.1)
            lightHaptic.impactOccurred()
            floatingText(healed > 0.5 ? "+\(Int(healed.rounded()))" : "¡LLENO!", color: Palette.green)
            spawnRing(at: player, radius: 58, color: Palette.green,
                      duration: 0.4, lineWidth: 4, fillAlpha: 0.12)
        case .star:
            starTimer = Balance.starTime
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
            shieldCharges = Balance.shieldHits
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
            notifyHaptic.notificationOccurred(.success)
            burstFeathers(at: player, count: 12, spread: 140)
            chestPending = true
        }
        buffHUDTimer = 0
    }

    func detonateBomb() {
        sound.play("bomba", minInterval: 0)
        heavyHaptic.impactOccurred()
        shake(13)
        showBanner("¡BUM!", sub: "La granja entera lo oyó", color: Palette.lantern)
        spawnRing(at: playerNode.position, radius: max(size.width, size.height) * 0.72,
                  color: Palette.lantern, duration: 0.55, lineWidth: 12, fillAlpha: 0.18)
        spawnRing(at: playerNode.position, radius: 220, color: Palette.yolk,
                  duration: 0.4, lineWidth: 8, fillAlpha: 0.30)
        // Todo lo que se ve en pantalla; El Chef no muere de una bomba, pero
        // se lleva un golpe de los que se recuerdan.
        for enemy in enemies where !enemy.dead {
            let dx = abs(enemy.position.x - playerNode.position.x)
            let dy = abs(enemy.position.y - playerNode.position.y)
            if dx > size.width / 2 + 60 || dy > size.height / 2 + 60 { continue }
            if enemy.kind == .chef {
                applyDamage(enemy, Balance.bombChefDamage,
                            knockback: vScale(vNorm(vSub(enemy.position, playerNode.position)), 420),
                            canCrit: false)
            } else {
                enemy.hp = 0
                enemy.dead = true
            }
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
        dashCooldownTimer = max(0, dashCooldownTimer - dt)

        // Cooldown del dash: el relleno crece y la pluma se enciende al estar.
        let fraction = CGFloat(1.0 - dashCooldownTimer / Balance.dashCooldown)
        dashFill.setScale(max(0.05, fraction))
        dashFill.alpha = dashCooldownTimer <= 0 ? 1.0 : 0.55
        dashIcon.alpha = dashCooldownTimer <= 0 ? 1.0 : 0.38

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
        chestChoiceActive = true
        state = .levelUp
        worldNode.isPaused = true
        endJoystick()
        choices = rollChoices()
        sound.play("levelup", minInterval: 0)
        showLevelUpOverlay()
    }

    // MARK: Dash

    func tryDash() {
        if state != .playing || dashCooldownTimer > 0 || dashTimer > 0 { return }
        let vector = joystickVector
        dashDirection = vLength(vector) > 0.05 ? vNorm(vector) : lastMoveDirection
        if vLength(dashDirection) < 0.1 { dashDirection = CGPoint(x: facing, y: 0) }
        dashTimer = Balance.dashTime
        dashCooldownTimer = Balance.dashCooldown
        dashTrailTimer = 0
        invulnTimer = max(invulnTimer, Balance.dashIFrames)
        if abs(dashDirection.x) > 0.12 { facing = dashDirection.x > 0 ? 1 : -1 }
        sound.play("dash", minInterval: 0)
        mediumHaptic.impactOccurred()
    }

    func spawnDashFeather() {
        if !claimFX() { return }
        let feather = makeSprite("feather", size: randF(20, 30))
        feather.position = vAdd(playerNode.position,
                                CGPoint(x: randF(-14, 14), y: randF(-16, 20)))
        feather.zPosition = 60
        feather.zRotation = randF(0, CGFloat.pi * 2)
        worldNode.addChild(feather)
        feather.run(SKAction.sequence([
            SKAction.group([
                SKAction.moveBy(x: -dashDirection.x * 46, y: -dashDirection.y * 46 - 12,
                                duration: 0.42),
                SKAction.rotate(byAngle: randF(-6, 6), duration: 0.42),
                SKAction.fadeOut(withDuration: 0.42)
            ]),
            SKAction.removeFromParent()
        ])) { [weak self] in self?.releaseFX() }
    }

    // MARK: Eventos de la noche

    func updateEvents() {
        for (index, at) in Balance.stampedeAt.enumerated() {
            if !stampedesWarned.contains(index) && elapsed >= at - 2.6 {
                stampedesWarned.insert(index)
                showBanner("ALGO VIENE CORRIENDO...", sub: "Se oyen patas. Muchas patas.",
                           color: Palette.lantern)
                sound.play("horn", minInterval: 0, volume: 0.75)
            }
            if !stampedesDone.contains(index) && elapsed >= at {
                stampedesDone.insert(index)
                foxStampede(second: index > 0)
            }
        }
        if !bloodMoonAnnounced && elapsed >= Balance.bloodMoonStart {
            bloodMoonAnnounced = true
            bloodMoonActive = true
            showBanner("¡LUNA DE SANGRE!",
                       sub: "Vienen más... y el maíz vale doble hasta las 5:30",
                       color: Palette.red)
            sound.play("horn", minInterval: 0)
            heavyHaptic.impactOccurred()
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
    func foxStampede(second: Bool) {
        let count = second ? 23 : 16
        let side = Int.random(in: 0...3)
        let center = playerNode.position
        let halfW = size.width / 2 + 120
        let halfH = size.height / 2 + 120
        for i in 0..<count {
            if enemies.count >= Balance.maxEnemies { break }
            let row = CGFloat(i / 5)
            let column = CGFloat(i % 5) - 2.0
            var point: CGPoint
            switch side {
            case 0:  point = CGPoint(x: center.x + column * 74, y: center.y + halfH + row * 78)
            case 1:  point = CGPoint(x: center.x + column * 74, y: center.y - halfH - row * 78)
            case 2:  point = CGPoint(x: center.x - halfW - row * 78, y: center.y + column * 92)
            default: point = CGPoint(x: center.x + halfW + row * 78, y: center.y + column * 92)
            }
            point = resolveCollision(point, radius: 24)
            spawnEnemy(kind: .fox, at: point)
        }
        showBanner("¡ESTAMPIDA DE ZORROS!",
                   sub: second ? "Vuelven, y son más. ¡Dash y a un lado!"
                               : "Todos de golpe. ¡No te quedes en medio!",
                   color: Palette.lantern)
        sound.play("horn", minInterval: 0)
        heavyHaptic.impactOccurred()
        shake(7)
    }

    // MARK: Smoke test cargado y medición (solo --cluck-smoke, CI)

    func startSmokeRun() {
        startGame()
        weapons[.escopeta] = 3
        weapons[.minigun] = 3
        weapons[.huevos] = 2
        weapons[.pollitos] = 2
        weapons[.tornado] = 1
        level = 14
        elapsed = 425                 // minuto 7: vida y ritmo de verdad
        surgesDone = [2, 4, 7]
        stampedesDone = [0, 1]
        stampedesWarned = [0, 1]
        bloodMoonAnnounced = true
        bloodMoonEnded = true
        bossWarned = true
        refreshWeaponIcons()
        topUpSmokeHorde()
        print("SMOKE-APP: partida cargada, enemigos \(enemies.count), props \(props.count)")
    }

    func topUpSmokeHorde() {
        let kinds: [EnemyKind] = [.rat, .fox, .bat, .raccoon, .rat, .fox, .bat, .rat]
        var index = enemies.count
        while enemies.count < 95 {
            let angle = CGFloat(index) * 2.39996   // ángulo dorado: anillo sin filas
            let radius: CGFloat = 250 + CGFloat(index % 5) * 72
            let point = CGPoint(x: playerNode.position.x + cos(angle) * radius,
                                y: playerNode.position.y + sin(angle) * radius)
            spawnEnemy(kind: kinds[index % kinds.count],
                       at: resolveCollision(point, radius: 24))
            index += 1
        }
    }

    func updateSmoke(dt: Double) {
        smokeClock += dt
        hp = maxHP                    // el pollo de CI es inmortal a propósito
        // Corre y gira: chunks, colisión, cámara y suelo trabajan de verdad.
        let angle = CGFloat(smokeClock * 0.45)
        joystickVector = CGPoint(x: cos(angle), y: sin(angle))
        smokeTopUp -= dt
        if smokeTopUp <= 0 {
            smokeTopUp = 1.5
            topUpSmokeHorde()
        }
    }

    func recordPerf(frame: Double, update: Double) {
        if frame > 0 && frame < 1 {
            perfFrames += 1
            perfFrameSum += frame
            perfFrameWorst = max(perfFrameWorst, frame)
            if frame > 0.020 { perfSlow20 += 1 }
            if frame > 0.033 { perfSlow33 += 1 }
            perfUpdateSum += update
            perfUpdateWorst = max(perfUpdateWorst, update)
        }
        perfReportTimer += frame
        if perfReportTimer >= 2.0 && perfFrames > 0 {
            perfReportTimer = 0
            let fps = Double(perfFrames) / max(0.001, perfFrameSum)
            let updateMean = perfUpdateSum / Double(perfFrames) * 1000
            print(String(format: "CLUCK_PERF t=%.1fs frames=%ld fps=%.1f frameWorst=%.1fms slow20=%ld slow33=%ld updateMean=%.2fms updateWorst=%.2fms enemies=%ld props=%ld projectiles=%ld drops=%ld fx=%ld worldChildren=%ld",
                         smokeClock, perfFrames, fps, perfFrameWorst * 1000,
                         perfSlow20, perfSlow33, updateMean, perfUpdateWorst * 1000,
                         enemies.count, props.count, projectiles.count,
                         drops.count, fxAlive, worldNode.children.count))
        }
    }
}
