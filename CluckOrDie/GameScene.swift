import SpriteKit
import UIKit

// MARK: - Cluck or Die · Alpha 1 (0.1.0)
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
    static let night     = SKColor(red: 0.06, green: 0.08, blue: 0.16, alpha: 1.0)
    static let panel     = SKColor(red: 0.09, green: 0.11, blue: 0.21, alpha: 0.97)
    static let panelSoft = SKColor(red: 0.13, green: 0.16, blue: 0.29, alpha: 0.97)
    static let gold      = SKColor(red: 0.98, green: 0.78, blue: 0.30, alpha: 1.0)
    static let goldDark  = SKColor(red: 0.72, green: 0.52, blue: 0.16, alpha: 1.0)
    static let cream     = SKColor(red: 1.00, green: 0.96, blue: 0.86, alpha: 1.0)
    static let dimText   = SKColor(red: 0.76, green: 0.79, blue: 0.90, alpha: 1.0)
    static let red       = SKColor(red: 0.90, green: 0.26, blue: 0.22, alpha: 1.0)
    static let darkRed   = SKColor(red: 0.42, green: 0.09, blue: 0.10, alpha: 1.0)
    static let green     = SKColor(red: 0.32, green: 0.82, blue: 0.40, alpha: 1.0)
    static let buttonGreen = SKColor(red: 0.16, green: 0.55, blue: 0.27, alpha: 1.0)
    static let buttonDark  = SKColor(red: 0.16, green: 0.19, blue: 0.34, alpha: 1.0)
    static let xpCyan    = SKColor(red: 0.22, green: 0.78, blue: 0.95, alpha: 1.0)
    static let barBack   = SKColor(red: 0.04, green: 0.05, blue: 0.10, alpha: 0.85)
    static let yolk      = SKColor(red: 1.00, green: 0.72, blue: 0.18, alpha: 1.0)
}

enum Fonts {
    static let heavy = "AvenirNext-Heavy"
    static let bold  = "AvenirNext-Bold"
    static let demi  = "AvenirNext-DemiBold"
    static let medium = "AvenirNext-Medium"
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
    static let maxEnemies: Int = 120
    static let bossHP: Double = 6500

    // Pollo
    static let playerHP: Double = 100
    static let playerSpeed: CGFloat = 215
    static let playerRadius: CGFloat = 20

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

    // Enemigos por segundo en cada minuto (0...9). El último minuto baja un
    // poco para que la pelea con El Chef sea una pelea, no una avalancha.
    static let spawnRate: [Double] = [0.85, 1.25, 1.75, 2.35, 3.00,
                                      3.80, 4.60, 5.40, 6.00, 4.20]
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
    case menu, playing, levelUp, paused, ended
}

enum EnemyKind {
    case rat, fox, bat, raccoon, chef
}

enum WeaponID: String, CaseIterable {
    case picotazo, huevos, plumas, cacareo, pollitos, tornado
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
    var baseBlend: CGFloat = 0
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
    enum Kind { case egg, feather, seed }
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

    init(kind: Kind, node: SKSpriteNode) {
        self.kind = kind
        self.node = node
    }
}

final class Drop {
    enum Kind { case corn, heart }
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
    private let tileSize: CGFloat = 128

    // Pollo
    private let playerNode = SKNode()
    private var playerSprite = SKSpriteNode()
    private var playerBaseScaleX: CGFloat = 1
    private var playerGlow = SKShapeNode()
    private var facing: CGFloat = 1
    private var animTimer: Double = 0
    private var animSecondFrame: Bool = false
    private var isMoving: Bool = false
    private var walkCycle: Double = 0
    private var peckLunge: CGPoint = CGPoint.zero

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
    private var props: [SKSpriteNode] = []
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
        Balance.playerSpeed * (1.0 + CGFloat(passiveLevel(.patas)) * 0.08)
    }
    private var magnetRadius: CGFloat {
        95.0 + CGFloat(passiveLevel(.iman)) * 52.0
    }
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

        buildHUD()
        prepareWorld()
        resetRunStats()
        layoutHUD()
        didSetup = true
        showMenu()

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
        rebuildGroundTiles()
        layoutHUD()
        // Los menús se redibujan al tamaño nuevo (rotación no hay, pero el
        // primer layout de la vista sí puede llegar tras crear la escena).
        switch state {
        case .menu: showMenu()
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
        texture.filteringMode = (name == "intro") ? .linear : .nearest
        textureCache[name] = texture
        return texture
    }

    private func makeSprite(_ name: String, width: CGFloat, height: CGFloat) -> SKSpriteNode {
        let sprite = SKSpriteNode(texture: tex(name))
        sprite.size = CGSize(width: width, height: height)
        return sprite
    }

    private func makeSprite(_ name: String, size: CGFloat) -> SKSpriteNode {
        return makeSprite(name, width: size, height: size)
    }

    private func makeShadow(width: CGFloat) -> SKShapeNode {
        let shadow = SKShapeNode(ellipseOf: CGSize(width: width, height: width * 0.30))
        shadow.fillColor = SKColor(white: 0.0, alpha: 0.38)
        shadow.strokeColor = SKColor.clear
        shadow.zPosition = -2
        return shadow
    }

    private func makeLabel(_ text: String, size: CGFloat, color: SKColor = Palette.cream,
                           font: String = Fonts.heavy,
                           align: SKLabelHorizontalAlignmentMode = .center) -> SKLabelNode {
        let label = SKLabelNode(fontNamed: font)
        label.text = text
        label.fontSize = size
        label.fontColor = color
        label.horizontalAlignmentMode = align
        label.verticalAlignmentMode = .center
        return label
    }

    private func makePanel(width: CGFloat, height: CGFloat,
                           fill: SKColor = Palette.panel,
                           stroke: SKColor = Palette.goldDark,
                           radius: CGFloat = 18, lineWidth: CGFloat = 2) -> SKShapeNode {
        let panel = SKShapeNode(rectOf: CGSize(width: width, height: height), cornerRadius: radius)
        panel.fillColor = fill
        panel.strokeColor = stroke
        panel.lineWidth = lineWidth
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
        label.zPosition = 1
        label.position = CGPoint(x: 0, y: 1)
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
        back.size = CGSize(width: width + 4, height: back.size.height)
        fill.position = CGPoint(x: x, y: y)
        fill.size = CGSize(width: width, height: fill.size.height)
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
        hpLabel = makeLabel("100 / 100", size: 13, color: SKColor.white, font: Fonts.bold)
        hpLabel.zPosition = 3
        hudNode.addChild(hpLabel)

        levelLabel = makeLabel("Nv 1", size: 17, color: Palette.xpCyan, align: .left)
        hudNode.addChild(levelLabel)

        timerLabel = makeLabel("0:00", size: 34, color: Palette.cream)
        hudNode.addChild(timerLabel)

        killsIcon = makeSprite("fox", size: 26)
        hudNode.addChild(killsIcon)
        killsLabel = makeLabel("0", size: 18, color: Palette.cream, font: Fonts.bold, align: .right)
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
        let boss = makeBar(height: 15, fillColor: Palette.red)
        bossBack = boss.back
        bossFill = boss.fill
        bossBarNode.addChild(bossBack)
        bossBarNode.addChild(bossFill)
        bossNameLabel = makeLabel("EL CHEF", size: 17, color: Palette.red)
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
    }

    private func layoutHUD() {
        let w = size.width
        let h = size.height
        let top = h / 2 - max(safeTop, 14)
        let bottom = -h / 2 + max(safeBottom, 14)

        xpBarWidth = w - 24
        setBar(xpBack, xpFill, x: -xpBarWidth / 2, y: top - 6, width: xpBarWidth)

        hpBarWidth = min(140, w * 0.36)
        let hpX = -w / 2 + 16
        setBar(hpBack, hpFill, x: hpX, y: top - 36, width: hpBarWidth)
        hpLabel.position = CGPoint(x: hpX + hpBarWidth / 2, y: top - 36)
        levelLabel.position = CGPoint(x: hpX + 2, y: top - 62)

        timerLabel.position = CGPoint(x: 0, y: top - 38)
        timerLabel.fontSize = w < 360 ? 29 : 34

        pauseButton.position = CGPoint(x: w / 2 - 36, y: top - 38)
        killsLabel.position = CGPoint(x: w / 2 - 16, y: top - 78)
        killsIcon.position = CGPoint(x: w / 2 - 16 - 44, y: top - 78)

        bossBarWidth = w - 56
        bossBarNode.position = CGPoint(x: 0, y: bottom + 72)
        setBar(bossBack, bossFill, x: -bossBarWidth / 2, y: 0, width: bossBarWidth)
        bossNameLabel.position = CGPoint(x: 0, y: 22)

        weaponIconsNode.position = CGPoint(x: -w / 2 + 16, y: bottom + 20)
        bannerLabel.position = CGPoint(x: 0, y: h * 0.20)
        bannerSubLabel.position = CGPoint(x: 0, y: h * 0.20 - 36)
        bannerLabel.fontSize = w < 360 ? 27 : 34
    }

    private func refreshHUD() {
        fillBar(hpFill, width: hpBarWidth, fraction: hp / maxHP)
        hpFill.color = (hp / maxHP < 0.30) ? Palette.red : Palette.green
        hpLabel.text = "\(max(0, Int(ceil(hp)))) / \(Int(maxHP))"
        fillBar(xpFill, width: xpBarWidth,
                fraction: xpNeeded > 0 ? Double(xp) / Double(xpNeeded) : 0)
        levelLabel.text = "Nv \(level)"
        timerLabel.text = formatTime(elapsed)
        timerLabel.fontColor = bossSpawned ? Palette.red
            : (elapsed > Balance.runSeconds - 90 ? Palette.gold : Palette.cream)
        killsLabel.text = "\(kills)"
        // El zorrito se pega al número aunque crezca a 4 cifras.
        killsIcon.position.x = killsLabel.position.x - killsLabel.frame.width - 18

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
            let lv = makeLabel("\(weaponLevel(id))", size: 11, color: Palette.gold, font: Fonts.bold)
            lv.position = CGPoint(x: x + 11, y: -11)
            lv.zPosition = 2
            weaponIconsNode.addChild(lv)
            x += 35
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
            let lv = makeLabel("\(passiveLevel(id))", size: 10, color: Palette.xpCyan, font: Fonts.bold)
            lv.position = CGPoint(x: x + 10, y: -10)
            lv.zPosition = 2
            weaponIconsNode.addChild(lv)
            x += 31
        }
    }

    private func showBanner(_ text: String, sub: String = "", color: SKColor = Palette.gold) {
        bannerLabel.removeAllActions()
        bannerSubLabel.removeAllActions()
        bannerLabel.text = text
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

    private func showMenu() {
        state = .menu
        worldNode.isPaused = true
        hudNode.isHidden = true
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

        // Velo inferior para que el texto se lea sobre cualquier arte.
        let veil = SKSpriteNode(color: SKColor(red: 0.03, green: 0.04, blue: 0.10, alpha: 0.55),
                                size: CGSize(width: w + 40, height: h * 0.52))
        veil.position = CGPoint(x: 0, y: -h * 0.26)
        veil.zPosition = -1
        overlayNode.addChild(veil)
        let topVeil = SKSpriteNode(color: SKColor(red: 0.03, green: 0.04, blue: 0.10, alpha: 0.35),
                                   size: CGSize(width: w + 40, height: h * 0.30))
        topVeil.position = CGPoint(x: 0, y: h * 0.37)
        topVeil.zPosition = -1
        overlayNode.addChild(topVeil)

        let titleSize = min(54, w * 0.128)
        let titleY = h / 2 - max(safeTop, 20) - 58
        let shadow = makeLabel("CLUCK OR DIE", size: titleSize, color: Palette.darkRed)
        shadow.position = CGPoint(x: 3, y: titleY - 4)
        overlayNode.addChild(shadow)
        let title = makeLabel("CLUCK OR DIE", size: titleSize, color: Palette.cream)
        title.position = CGPoint(x: 0, y: titleY)
        title.zPosition = 1
        overlayNode.addChild(title)

        let subtitle = makeLabel("El último pollo de la granja.\nSobrevive la noche. Derrota a El Chef.",
                                 size: 17, color: Palette.gold, font: Fonts.demi)
        subtitle.numberOfLines = 0
        subtitle.position = CGPoint(x: 0, y: titleY - 58)
        subtitle.zPosition = 1
        overlayNode.addChild(subtitle)

        // Récord guardado
        let best = loadRecords()
        var recordY = -h * 0.10
        if best.time > 0 {
            var text = "Récord: \(formatTime(best.time))  ·  \(best.kills) derrotados"
            if best.victories > 0 {
                text += best.victories == 1 ? "  ·  1 victoria" : "  ·  \(best.victories) victorias"
            }
            let record = makeLabel(text, size: 15, color: Palette.cream, font: Fonts.demi)
            record.position = CGPoint(x: 0, y: recordY + 74)
            record.zPosition = 1
            overlayNode.addChild(record)
        } else {
            recordY += 10
        }

        let play = makeButton(id: "play", text: "¡A CACAREAR!",
                              width: min(280, w - 70), height: 72,
                              fill: Palette.buttonGreen, fontSize: 27)
        play.position = CGPoint(x: 0, y: recordY)
        play.zPosition = 2
        overlayNode.addChild(play)
        // Latido suave para que el botón llame.
        let grow = SKAction.scale(to: 1.045, duration: 0.55)
        grow.timingMode = .easeInEaseOut
        let shrink = SKAction.scale(to: 1.0, duration: 0.55)
        shrink.timingMode = .easeInEaseOut
        play.run(SKAction.repeatForever(SKAction.sequence([grow, shrink])))

        let how = makeLabel("Arrastra el dedo para correr: el pollo ataca solo.\n"
                            + "Recoge maíz dorado, sube de nivel y arma tu corral.\n"
                            + "A las 8:30 llega El Chef. Que no te haga sopa.",
                            size: 14.5, color: Palette.dimText, font: Fonts.medium)
        how.numberOfLines = 0
        how.position = CGPoint(x: 0, y: recordY - 82)
        how.zPosition = 1
        overlayNode.addChild(how)

        let mute = makeButton(id: "mute", text: sound.muted ? "Sonido: NO" : "Sonido: SÍ",
                              width: 150, height: 40, fontSize: 15)
        mute.position = CGPoint(x: 0, y: -h / 2 + max(safeBottom, 16) + 56)
        mute.zPosition = 2
        overlayNode.addChild(mute)

        let version = makeLabel("Alpha 1 · 0.1.0", size: 13, color: Palette.dimText, font: Fonts.demi)
        version.position = CGPoint(x: 0, y: -h / 2 + max(safeBottom, 16) + 16)
        overlayNode.addChild(version)
    }

    private func showPause() {
        state = .paused
        worldNode.isPaused = true
        endJoystick()
        clearOverlay()
        dimScreen()
        let w = size.width

        let panel = makePanel(width: min(330, w - 44), height: 400)
        panel.zPosition = 0
        overlayNode.addChild(panel)

        let chicken = makeSprite("chicken1", size: 64)
        chicken.position = CGPoint(x: 0, y: 158)
        chicken.zPosition = 1
        overlayNode.addChild(chicken)

        let title = makeLabel("PAUSA", size: 36, color: Palette.cream)
        title.position = CGPoint(x: 0, y: 104)
        title.zPosition = 1
        overlayNode.addChild(title)

        let stats = makeLabel("Tiempo \(formatTime(elapsed))  ·  Nv \(level)  ·  \(kills) derrotados",
                              size: 14.5, color: Palette.dimText, font: Fonts.demi)
        stats.position = CGPoint(x: 0, y: 72)
        stats.zPosition = 1
        overlayNode.addChild(stats)

        let buttonWidth = min(262, w - 96)
        let resume = makeButton(id: "resume", text: "SEGUIR PELEANDO", width: buttonWidth,
                                height: 60, fill: Palette.buttonGreen, fontSize: 19)
        resume.position = CGPoint(x: 0, y: 22)
        resume.zPosition = 2
        overlayNode.addChild(resume)

        let restart = makeButton(id: "restart", text: "Reiniciar la noche", width: buttonWidth,
                                 height: 52, fontSize: 17)
        restart.position = CGPoint(x: 0, y: -44)
        restart.zPosition = 2
        overlayNode.addChild(restart)

        let mute = makeButton(id: "mute", text: sound.muted ? "Sonido: NO" : "Sonido: SÍ",
                              width: buttonWidth, height: 52, fontSize: 17)
        mute.position = CGPoint(x: 0, y: -108)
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

        let corn = makeSprite("corn", size: 52)
        corn.position = CGPoint(x: 0, y: h * 0.335)
        corn.zPosition = 1
        overlayNode.addChild(corn)

        let title = makeLabel("¡NIVEL \(choiceLevelShown)!", size: 38, color: Palette.gold)
        title.position = CGPoint(x: 0, y: h * 0.335 - 54)
        title.zPosition = 1
        overlayNode.addChild(title)

        let sub = makeLabel(pendingLevels > 0
                                ? "Elige una mejora (quedan \(pendingLevels + 1))"
                                : "Elige una mejora, campeón",
                            size: 16, color: Palette.cream, font: Fonts.demi)
        sub.position = CGPoint(x: 0, y: h * 0.335 - 88)
        sub.zPosition = 1
        overlayNode.addChild(sub)

        let cardWidth = min(350, w - 36)
        let cardHeight: CGFloat = 112
        let gap: CGFloat = 15
        var y = h * 0.335 - 88 - 34 - cardHeight / 2

        for (index, choice) in choices.enumerated() {
            let card = SKNode()
            card.position = CGPoint(x: 0, y: y)
            card.zPosition = 2

            let body = makePanel(width: cardWidth, height: cardHeight,
                                 fill: Palette.panelSoft, stroke: Palette.gold,
                                 radius: 20, lineWidth: 2.5)
            card.addChild(body)

            let ring = SKShapeNode(circleOfRadius: 36)
            ring.fillColor = SKColor(red: 0.05, green: 0.07, blue: 0.14, alpha: 0.9)
            ring.strokeColor = Palette.goldDark
            ring.lineWidth = 2
            ring.position = CGPoint(x: -cardWidth / 2 + 52, y: 0)
            ring.zPosition = 1
            card.addChild(ring)

            let icon = makeSprite(choice.icon, size: 56)
            icon.position = ring.position
            icon.zPosition = 2
            card.addChild(icon)

            let textX = -cardWidth / 2 + 102
            let tag = makeLabel(choice.tag, size: 12.5, color: Palette.xpCyan,
                                font: Fonts.bold, align: .left)
            tag.position = CGPoint(x: textX, y: 36)
            tag.zPosition = 2
            card.addChild(tag)

            let name = makeLabel(choice.title, size: 20, color: Palette.cream, align: .left)
            name.position = CGPoint(x: textX, y: 12)
            name.zPosition = 2
            card.addChild(name)

            let detail = makeLabel(choice.detail, size: 14, color: Palette.dimText,
                                   font: Fonts.medium, align: .left)
            detail.numberOfLines = 0
            detail.preferredMaxLayoutWidth = cardWidth - 122
            detail.verticalAlignmentMode = .top
            detail.position = CGPoint(x: textX, y: -6)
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
        hint.position = CGPoint(x: 0, y: -h / 2 + max(safeBottom, 16) + 18)
        overlayNode.addChild(hint)
    }

    private func showEndOverlay() {
        clearOverlay()
        dimScreen(alpha: endedInVictory ? 0.58 : 0.76)
        let w = size.width
        let h = size.height

        let hero = makeSprite(endedInVictory ? "chicken1" : "chef",
                              size: endedInVictory ? 110 : 130)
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
        title.position = CGPoint(x: 0, y: h * 0.30 - 86)
        title.zPosition = 1
        overlayNode.addChild(title)

        let sub = makeLabel(endedInVictory
                                ? "El Chef salió corriendo. La granja es tuya, campeón."
                                : "La noche ganó esta vez... pero el corral no se rinde.",
                            size: 15, color: Palette.cream, font: Fonts.demi)
        sub.numberOfLines = 0
        sub.preferredMaxLayoutWidth = w - 60
        sub.position = CGPoint(x: 0, y: h * 0.30 - 124)
        sub.zPosition = 1
        overlayNode.addChild(sub)

        if newRecord {
            let badge = makeLabel("★ ¡NUEVO RÉCORD! ★", size: 17, color: Palette.gold)
            badge.position = CGPoint(x: 0, y: h * 0.30 - 158)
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
            name.position = CGPoint(x: -panelWidth / 2 + 22, y: y)
            name.zPosition = 1
            overlayNode.addChild(name)
            let value = makeLabel(row.1, size: 17, color: Palette.cream,
                                  font: Fonts.bold, align: .right)
            value.position = CGPoint(x: panelWidth / 2 - 22, y: y)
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

        rebuildGroundTiles()
        scatterProps()

        // El pollo: sombra, halo de luna y sprite con animación de 2 frames.
        playerNode.removeAllChildren()
        playerNode.position = CGPoint.zero
        playerNode.zPosition = 30
        playerNode.zRotation = 0
        playerNode.alpha = 1

        playerGlow = SKShapeNode(circleOfRadius: 86)
        playerGlow.fillColor = SKColor(red: 1.0, green: 0.88, blue: 0.55, alpha: 0.10)
        playerGlow.strokeColor = SKColor.clear
        playerGlow.zPosition = -3
        playerGlow.position = CGPoint(x: 0, y: -6)
        playerNode.addChild(playerGlow)

        let shadow = makeShadow(width: 46)
        shadow.position = CGPoint(x: 0, y: -26)
        playerNode.addChild(shadow)

        playerSprite = makeSprite("chicken1", size: 62)
        playerBaseScaleX = abs(playerSprite.xScale)
        playerSprite.zPosition = 0
        playerNode.addChild(playerSprite)
        worldNode.addChild(playerNode)

        cameraNode.position = CGPoint.zero
        updateGroundTiles()
    }

    private func rebuildGroundTiles() {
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

    private func scatterProps() {
        // Decoración sin colisión (en un survivor, chocar con un árbol mata
        // más que los zorros). Se recicla en anillo según te mueves.
        let kinds: [(String, CGFloat, Int)] = [
            ("hay", 62, 14),
            ("fence", 104, 10),
            ("tree", 128, 12),
            ("barn", 200, 3)
        ]
        for (name, propSize, count) in kinds {
            for _ in 0..<count {
                let prop = makeSprite(name, width: propSize,
                                      height: name == "fence" ? propSize * 0.62 : propSize)
                prop.alpha = name == "barn" ? 0.96 : 1.0
                prop.zPosition = 2
                let angle = randF(0, CGFloat.pi * 2)
                let distance = randF(220, 950)
                prop.position = CGPoint(x: cos(angle) * distance, y: sin(angle) * distance)
                if chance(0.5) { prop.xScale = -abs(prop.xScale) }
                worldNode.addChild(prop)
                props.append(prop)
            }
        }
    }

    private func recycleProps() {
        let center = playerNode.position
        for prop in props {
            if vDistSq(prop.position, center) > 1050 * 1050 {
                let angle = randF(0, CGFloat.pi * 2)
                let distance = randF(720, 980)
                prop.position = CGPoint(x: center.x + cos(angle) * distance,
                                        y: center.y + sin(angle) * distance)
            }
            // Profundidad falsa: lo que está más abajo en pantalla, delante.
            prop.zPosition = 2 + clampF((center.y - prop.position.y) * 0.012, -4, 26)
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
            if state != .playing {
                handleButtonTap(at: point)
                return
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

    private func handleButtonTap(at point: CGPoint) {
        for button in buttons.reversed() {
            if button.node.calculateAccumulatedFrame().contains(point) {
                activate(button.id)
                return
            }
        }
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

        elapsed += dt
        invulnTimer = max(0, invulnTimer - dt)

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
        recycleProps()
        refreshHUD()

        if pendingLevels > 0 {
            openLevelUp()
        }
    }

    private func updatePlayer(dt: Double) {
        let vector = joystickVector
        isMoving = vLength(vector) > 0.05
        if isMoving {
            playerNode.position = vAdd(playerNode.position,
                                       vScale(vector, playerSpeed * CGFloat(dt)))
            if abs(vector.x) > 0.12 {
                facing = vector.x > 0 ? 1 : -1
            }
            walkCycle += dt * 13.0
            animTimer -= dt
            if animTimer <= 0 {
                animTimer = 0.15
                animSecondFrame = !animSecondFrame
                playerSprite.texture = tex(animSecondFrame ? "chicken2" : "chicken1")
            }
        } else if animSecondFrame {
            animSecondFrame = false
            playerSprite.texture = tex("chicken1")
        }

        playerSprite.xScale = playerBaseScaleX * facing
        let bob = isMoving ? abs(sin(walkCycle)) * 5.0 : sin(elapsed * 2.4) * 1.6
        peckLunge = vScale(peckLunge, CGFloat(max(0.0, 1.0 - dt * 14.0)))
        playerSprite.position = CGPoint(x: peckLunge.x, y: CGFloat(bob) + peckLunge.y)
        playerSprite.zRotation = isMoving ? CGFloat(sin(walkCycle)) * 0.05 * facing : 0

        if playerFlashTimer > 0 {
            playerFlashTimer -= dt
            playerSprite.color = Palette.red
            playerSprite.colorBlendFactor = 0.75
        } else {
            playerSprite.colorBlendFactor = 0
        }
        // Parpadeo de invulnerabilidad.
        playerSprite.alpha = invulnTimer > 0
            ? (Int(elapsed * 14) % 2 == 0 ? 0.45 : 1.0)
            : 1.0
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
        for minute in [2, 4, 6] where elapsed >= Double(minute) * 60.0 && !surgesDone.contains(minute) {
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
        var rate = Balance.spawnRate[minute]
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

    /// Un punto justo fuera de la pantalla, en cualquier lado del rectángulo.
    private func spawnPosition(margin: CGFloat) -> CGPoint {
        let center = playerNode.position
        let halfW = size.width / 2 + margin
        let halfH = size.height / 2 + margin
        let extra = randF(0, 130)
        switch Int.random(in: 0...3) {
        case 0:  return CGPoint(x: center.x + randF(-halfW, halfW), y: center.y + halfH + extra)
        case 1:  return CGPoint(x: center.x + randF(-halfW, halfW), y: center.y - halfH - extra)
        case 2:  return CGPoint(x: center.x - halfW - extra, y: center.y + randF(-halfH, halfH))
        default: return CGPoint(x: center.x + halfW + extra, y: center.y + randF(-halfH, halfH))
        }
    }

    private func surge(minute: Int) {
        let count = 12 + minute * 3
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
        // Vida: x1 al empezar, ~x2.3 en el minuto 6, ~x3.5 en el 9.
        let hpMult = 1.0 + minute * 0.22 + max(0.0, minute - 6.0) * 0.18
        let damageMult = 1.0 + minute * 0.07
        let speedMult = CGFloat(1.0 + min(0.18, minute * 0.02))

        var textureName = "rat"
        var displaySize: CGFloat = 42
        var baseHP: Double = 12
        var speed: CGFloat = 98
        var damage: Double = 6
        var xpValue: Int = 1
        var radius: CGFloat = 16

        switch kind {
        case .rat:      // muchas, débiles, pequeñas
            textureName = "rat"; displaySize = 42; baseHP = 12
            speed = randF(92, 112); damage = 6; xpValue = 1; radius = 16
        case .fox:      // rápido y pega de verdad
            textureName = "fox"; displaySize = 58; baseHP = 30
            speed = randF(136, 152); damage = 12; xpValue = 2; radius = 22
        case .bat:      // rapidísimo y vuela en zigzag
            textureName = "bat1"; displaySize = 52; baseHP = 18
            speed = randF(158, 178); damage = 8; xpValue = 2; radius = 18
        case .raccoon:  // tanque lento
            textureName = "raccoon"; displaySize = 68; baseHP = 98
            speed = randF(68, 80); damage = 18; xpValue = 4; radius = 28
        case .chef:     // el jefe final
            textureName = "chef"; displaySize = 128; baseHP = Balance.bossHP
            speed = 94; damage = 24; xpValue = 0; radius = 44
        }

        let isBoss = kind == .chef
        let elite = !isBoss && currentMinute >= 3 && chance(0.035)
        if elite {
            displaySize *= 1.5
            radius *= 1.4
            baseHP *= 5.5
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
            crown.position = CGPoint(x: 0, y: displaySize * 0.58)
            crown.zPosition = 3
            enemy.node.addChild(crown)
        }
        enemy.node.addChild(sprite)

        if kind == .bat {
            let flap = SKAction.animate(with: [tex("bat1"), tex("bat2")], timePerFrame: 0.13)
            sprite.run(SKAction.repeatForever(flap))
        }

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
                enemy.sprite.position.y = CGFloat(sin(enemy.age * 9.0 + enemy.phase)) * 6.0 + 8.0
            case .chef:
                speedNow = updateChef(enemy, dt: dt, direction: &direction, distance: distance)
            default:
                enemy.sprite.zRotation = CGFloat(sin(enemy.age * 10.0 + enemy.phase)) * 0.07
                enemy.sprite.position.y = abs(CGFloat(sin(enemy.age * 10.0 + enemy.phase))) * 3.5
            }

            if distance > 6 || enemy.kind == .chef {
                enemy.position = vAdd(enemy.position,
                                      vScale(direction, speedNow * CGFloat(dt)))
            }

            if abs(direction.x) > 0.08 {
                enemy.sprite.xScale = enemy.baseScaleX * (direction.x > 0 ? CGFloat(1) : CGFloat(-1))
            }
            enemy.node.zPosition = 20 + clampF((player.y - enemy.position.y) * 0.012, -8, 8)

            if let back = enemy.hpBack, let fill = enemy.hpFill {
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
        separateEnemies()
    }

    /// El Chef: persigue, cada ~6 s se planta, tiembla y embiste en línea
    /// recta (esquivable), y de vez en cuando suelta ratas de la cocina.
    private func updateChef(_ chef: Enemy, dt: Double,
                            direction: inout CGPoint, distance: CGFloat) -> CGFloat {
        chef.sprite.zRotation = CGFloat(sin(chef.age * 7.0)) * 0.05

        chef.summonTimer -= dt
        if chef.summonTimer <= 0 {
            chef.summonTimer = 12.0
            if enemies.count < Balance.maxEnemies - 5 {
                for i in 0..<5 {
                    let angle = CGFloat(i) / 5.0 * CGFloat.pi * 2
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
            return 335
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
        return chef.hp < chef.maxHP * 0.3 ? chef.speed * 1.22 : chef.speed
    }

    /// Separación barata O(n²) con tope de 120: nadie se apila en un punto.
    private func separateEnemies() {
        let count = enemies.count
        if count < 2 { return }
        for i in 0..<(count - 1) {
            let a = enemies[i]
            if a.dead { continue }
            for j in (i + 1)..<count {
                let b = enemies[j]
                if b.dead { continue }
                let minDistance = (a.radius + b.radius) * 0.82
                let delta = vSub(b.position, a.position)
                let distSq = delta.x * delta.x + delta.y * delta.y
                if distSq >= minDistance * minDistance || distSq < 0.01 { continue }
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
            }
        }
    }

    private func updateContactDamage() {
        if invulnTimer > 0 { return }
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
        // Tope duro: en el minuto 9 los números no pueden tumbar los fps.
        if damageNumbersAlive > 42 && !big { return }
        if damageNumbersAlive > 64 { return }
        damageNumbersAlive += 1
        let label = makeLabel(text, size: big ? 21 : 15, color: color)
        label.position = position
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
            self?.damageNumbersAlive = max(0, (self?.damageNumbersAlive ?? 1) - 1)
        }
    }

    private func spawnRing(at position: CGPoint, radius: CGFloat, color: SKColor,
                           duration: Double = 0.35, lineWidth: CGFloat = 6,
                           fillAlpha: CGFloat = 0.0) {
        let ring = SKShapeNode(circleOfRadius: radius)
        ring.strokeColor = color
        ring.lineWidth = lineWidth
        ring.fillColor = color.withAlphaComponent(fillAlpha)
        ring.position = position
        ring.zPosition = 60
        ring.setScale(0.12)
        worldNode.addChild(ring)
        let grow = SKAction.scale(to: 1.0, duration: duration)
        grow.timingMode = .easeOut
        ring.run(SKAction.sequence([
            SKAction.group([grow, SKAction.fadeOut(withDuration: duration)]),
            SKAction.removeFromParent()
        ]))
    }

    private func burstFeathers(at position: CGPoint, count: Int, spread: CGFloat = 90) {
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
            ]))
        }
    }

    // MARK: Las 6 armas

    private func updateWeapons(dt: Double) {
        for id in WeaponID.allCases {
            cooldowns[id] = max(-1.0, (cooldowns[id] ?? 0) - dt)
        }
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
            // Arco de picotazo sobre el enemigo.
            let path = CGMutablePath()
            path.addArc(center: CGPoint.zero, radius: 34,
                        startAngle: -1.15, endAngle: 1.15, clockwise: false)
            let slash = SKShapeNode(path: path)
            slash.strokeColor = Palette.cream
            slash.lineWidth = 5
            slash.lineCap = .round
            slash.fillColor = SKColor.clear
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
        let yolk = SKShapeNode(circleOfRadius: egg.explosionRadius * 0.34)
        yolk.fillColor = SKColor(red: 1.0, green: 0.80, blue: 0.30, alpha: 0.85)
        yolk.strokeColor = SKColor.clear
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
        note.position = vAdd(playerNode.position, CGPoint(x: 0, y: 52))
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
            let sprite = makeSprite("chick", size: 34)
            let chick = ChickAlly(sprite: sprite)
            chick.baseScaleX = abs(sprite.xScale)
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
            let factor = CGFloat(min(1.0, dt * 7.0))
            chick.node.position = vAdd(chick.node.position,
                                       vScale(vSub(target, chick.node.position), factor))
            chick.sprite.position.y = abs(CGFloat(sin(elapsed * 11.0 + Double(index) * 1.7))) * 5.0
            chick.sprite.xScale = chick.baseScaleX * (cos(angle) > 0 ? CGFloat(-1) : CGFloat(1))

            chick.cooldown -= dt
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
            let cone = SKShapeNode(ellipseOf: CGSize(width: radius * 1.5, height: radius * 2.0))
            cone.fillColor = SKColor(red: 0.75, green: 0.85, blue: 1.0, alpha: 0.14)
            cone.strokeColor = SKColor(red: 0.80, green: 0.90, blue: 1.0, alpha: 0.35)
            cone.lineWidth = 2
            cone.position = CGPoint(x: 0, y: 18)
            unit.node.addChild(cone)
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
                for enemy in enemies where !enemy.dead && !projectile.hitIDs.contains(enemy.id) {
                    let reach = enemy.radius + 24
                    if vDistSq(enemy.position, projectile.node.position) <= reach * reach {
                        projectile.hitIDs.insert(enemy.id)
                        applyDamage(enemy, projectile.damage,
                                    knockback: vScale(vNorm(projectile.velocity), 90))
                    }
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
            // Corazón: suerte real, y los élites siempre sueltan uno.
            if enemy.elite || chance(heartChance) {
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
        // Si el campo está tapizado de maíz, el viejo se fusiona en mazorcas
        // grandes en vez de seguir creando nodos.
        let corns = drops.filter { $0.kind == .corn && !$0.dead }
        if corns.count > 230 {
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
            SKAction.scale(to: 1.18, duration: 0.32),
            SKAction.scale(to: 1.0, duration: 0.32)
        ])
        node.run(SKAction.repeatForever(pulse))
        drops.append(Drop(kind: .heart, node: node))
    }

    private func updateDrops(dt: Double) {
        let player = playerNode.position
        for drop in drops where !drop.dead {
            drop.age += dt
            let distance = vDist(drop.node.position, player)

            if drop.kind == .corn && distance < magnetRadius {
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
            if drop.kind == .corn {
                drop.node.zRotation = CGFloat(sin(drop.age * 3.0)) * 0.22
            }

            let collectRadius: CGFloat = drop.kind == .corn ? 34 : 40
            if vDist(drop.node.position, player) < collectRadius {
                drop.dead = true
                drop.node.removeFromParent()
                if drop.kind == .corn {
                    sound.play("corn", minInterval: 0.055, volume: 0.85, varyPitch: true)
                    gainXP(drop.value)
                } else {
                    let healed = min(24.0, maxHP - hp)
                    hp = min(maxHP, hp + 24.0)
                    sound.play("heart", minInterval: 0.1)
                    lightHaptic.impactOccurred()
                    spawnDamageNumber(at: vAdd(player, CGPoint(x: 0, y: 46)),
                                      text: healed > 0.5 ? "+\(Int(healed.rounded()))" : "¡lleno!",
                                      color: Palette.green, big: true)
                    spawnRing(at: player, radius: 58, color: Palette.green,
                               duration: 0.4, lineWidth: 4, fillAlpha: 0.12)
                }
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

    private func rollChoices() -> [LevelChoice] {
        var pool: [LevelChoice] = []
        for id in WeaponID.allCases where weaponLevel(id) < 5 {
            pool.append(weaponChoice(id))
        }
        for id in PassiveID.allCases where passiveLevel(id) < 5 {
            pool.append(passiveChoice(id))
        }
        pool.shuffle()
        var picked = Array(pool.prefix(3))

        // Todo al máximo (o casi): premios en vez de cartas vacías.
        let extras: [LevelChoice] = [
            LevelChoice(kind: .heal, icon: "heart", tag: "BANQUETE DEL CORRAL",
                        title: "Sancocho de maíz",
                        detail: "Recupera 50 de vida al instante. Como nuevo."),
            LevelChoice(kind: .vacuum, icon: "corn", tag: "IMÁN TOTAL",
                        title: "¡Todo el maíz!",
                        detail: "Cada grano del campo vuela directo a tu pico."),
            LevelChoice(kind: .score, icon: "chicken1", tag: "GLORIA",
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
        }
    }

    private func passiveIcon(_ id: PassiveID) -> String {
        switch id {
        case .patas:   return "chicken2"
        case .corazon: return "heart"
        case .iman:    return "corn"
        case .cascara: return "egg"
        case .suerte:  return "corn"
        }
    }

    private func weaponChoice(_ id: WeaponID) -> LevelChoice {
        let current = weaponLevel(id)
        let next = current + 1
        let tag = current == 0 ? "★ ARMA NUEVA" : "ARMA · NIVEL \(current) → \(next)"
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
