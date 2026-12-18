import SpriteKit
import UIKit

// MARK: - Alpha 4: roster híbrido, co-op, especiales, evoluciones,
// enemigos ranged, eventos y brújula. El motor Alpha 3.1 sigue mandando
// en horda/balance/rendimiento; esto se conecta por hooks explícitos.

enum CharacterID: String, CaseIterable {
    case pollo, vaca, caballo, caona, cerdo, cabra, perro
    var name: String {
        switch self {
        case .pollo: return "POLLO"
        case .vaca: return "VACA"
        case .caballo: return "CABALLO"
        case .caona: return "CAONA"
        case .cerdo: return "CERDO"
        case .cabra: return "CABRA"
        case .perro: return "PERRO PASTOR"
        }
    }
    var title: String {
        switch self {
        case .pollo: return "El último del corral"
        case .vaca: return "Tanque de la granja"
        case .caballo: return "Relámpago del llano"
        case .caona: return "Guardiana de la Ceiba"
        case .cerdo: return "Artillería del lodo"
        case .cabra: return "Reina de las cercas"
        case .perro: return "Guardián del rebaño"
        }
    }
    var prefix: String {
        switch self {
        case .pollo: return "chicken"
        case .vaca: return "cow"
        case .caballo: return "horse"
        case .caona: return "caona"
        case .cerdo: return "pig"
        case .cabra: return "goat"
        case .perro: return "dog"
        }
    }
    var portrait: String {
        switch self {
        case .pollo: return "portrait_chicken"
        case .vaca: return "portrait_cow"
        case .caballo: return "portrait_horse"
        case .caona: return "portrait_caona"
        case .cerdo: return "portrait_pig"
        case .cabra: return "portrait_goat"
        case .perro: return "portrait_dog"
        }
    }
    var baseHP: Double {
        switch self {
        case .pollo: return 100
        case .vaca: return 155
        case .caballo: return 92
        case .caona: return 112
        case .cerdo: return 128
        case .cabra: return 98
        case .perro: return 106
        }
    }
    var baseSpeed: CGFloat {
        switch self {
        case .pollo: return 228
        case .vaca: return 196
        case .caballo: return 264
        case .caona: return 238
        case .cerdo: return 208
        case .cabra: return 252
        case .perro: return 244
        }
    }
    var armor: Double { self == .vaca ? 3.0 : (self == .cerdo ? 2.0 : (self == .caona ? 1.0 : 0)) }
    var displaySize: CGFloat {
        switch self {
        case .pollo: return 64
        case .vaca: return 72
        case .caballo: return 70
        case .caona: return 68
        case .cerdo: return 66
        case .cabra: return 64
        case .perro: return 65
        }
    }
    var startingWeapon: WeaponID {
        switch self {
        case .pollo: return .picotazo
        case .vaca: return .campana
        case .caballo: return .lazo
        case .caona: return .macana
        case .cerdo: return .manzana
        case .cabra: return .cuerno
        case .perro: return .silbato
        }
    }
    var innate: String {
        switch self {
        case .pollo: return "Suerte del corral"
        case .vaca: return "Cuero duro · -3 daño"
        case .caballo: return "Patas de viento"
        case .caona: return "Kukú recoge y ataca"
        case .cerdo: return "Suerte y lodo"
        case .cabra: return "Salta cercas"
        case .perro: return "Marca presas"
        }
    }
    var specialName: String {
        switch self {
        case .pollo: return "LLUVIA DE HUEVOS"
        case .vaca: return "EMBESTIDA SÍSMICA"
        case .caballo: return "ESTAMPIDA"
        case .caona: return "RAÍCES DE LA CEIBA"
        case .cerdo: return "LLUVIA DE MANZANAS"
        case .cabra: return "CABEZAZO SÍSMICO"
        case .perro: return "ESTAMPIDA DE OVEJAS"
        }
    }
    var unlockText: String {
        switch self {
        case .pollo: return "Disponible"
        case .vaca: return "Disponible"
        case .caballo: return "Sobrevive 6:00"
        case .caona: return "Gana Luna de Sangre"
        case .cerdo: return "Derrota a El Chef"
        case .cabra: return "Sobrevive 4:00"
        case .perro: return "Derrota 300 enemigos"
        }
    }
    var allowedWeapons: Set<WeaponID> {
        switch self {
        case .pollo:
            return [.picotazo, .huevos, .plumas, .cacareo, .pollitos, .tornado,
                    .escopeta, .rifle, .minigun, .lanzahuevos]
        case .vaca:
            return [.leche, .campana, .plumas, .tornado, .escopeta, .lanzahuevos]
        case .caballo:
            return [.lazo, .herradura, .plumas, .tornado, .rifle, .minigun]
        case .caona:
            return [.macana, .raices, .plumas, .tornado]
        case .cerdo:
            return [.manzana, .huevos, .cacareo, .tornado, .lanzahuevos, .escopeta]
        case .cabra:
            return [.cuerno, .plumas, .cacareo, .pollitos, .rifle, .escopeta]
        case .perro:
            return [.silbato, .pollitos, .plumas, .cacareo, .rifle, .minigun]
        }
    }
}

final class A4EnemyShot {
    let node: SKSpriteNode
    var velocity: CGPoint
    var damage: Double
    var age: Double = 0
    var life: Double = 2.2
    var dead = false
    var trap = false
    var target = CGPoint.zero
    var start = CGPoint.zero
    var flight: Double = 0.8
    init(node: SKSpriteNode, velocity: CGPoint, damage: Double) {
        self.node = node; self.velocity = velocity; self.damage = damage
    }
}

final class A4Zone {
    let node: SKSpriteNode
    var radius: CGFloat
    var damagePerSecond: Double
    var life: Double
    var kind: String
    var tick: Double = 0
    var dead = false
    init(node: SKSpriteNode, radius: CGFloat, dps: Double, life: Double, kind: String) {
        self.node = node; self.radius = radius; damagePerSecond = dps
        self.life = life; self.kind = kind
    }
}

extension GameScene {
    func a4Icon(_ name: String, fallback: String) -> String {
        UIImage(named: name) != nil ? name : fallback
    }

    // MARK: Desbloqueos y migración
    func a4IsUnlocked(_ character: CharacterID) -> Bool {
        if character == .pollo || character == .vaca || a4SmokeUnlockOverride { return true }
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "cluck.unlock.\(character.rawValue)") { return true }
        // Migración Alpha 3.1: el progreso viejo cuenta, nunca se bloquea todo.
        let normal = loadRecords(.normal)
        let blood = loadRecords(.bloodMoon)
        switch character {
        case .vaca:
            return normal.kills > 0 || blood.kills > 0 || normal.victories > 0
        case .caballo:
            return normal.time >= 360 || blood.time >= 360
        case .caona:
            return blood.victories > 0
        case .cerdo:
            return normal.victories > 0 || blood.victories > 0
        case .cabra:
            return normal.time >= 240 || blood.time >= 240
        case .perro:
            return normal.kills >= 300 || blood.kills >= 300
        case .pollo:
            return true
        }
    }

    func a4Unlock(_ character: CharacterID, reason: String) {
        if character == .pollo { return }
        let key = "cluck.unlock.\(character.rawValue)"
        if UserDefaults.standard.bool(forKey: key) { return }
        UserDefaults.standard.set(true, forKey: key)
        a4UnlockNotice = reason
        if state == .playing {
            showBanner(reason, sub: "\(character.name) ya puede defender la granja",
                       color: Palette.gold)
            sound.play("levelup", minInterval: 0)
        }
    }

    func a4StartingWeapons() -> [WeaponID: Int] {
        var result: [WeaponID: Int] = [a4P1Character.startingWeapon: 1]
        if a4Coop { result[a4P2Character.startingWeapon] = 1 }
        return result
    }

    func a4WeaponAllowed(_ id: WeaponID) -> Bool {
        if a4P1Character.allowedWeapons.contains(id) { return true }
        return a4Coop && a4P2Character.allowedWeapons.contains(id)
    }

    func a4OwnerPosition(for weapon: WeaponID) -> CGPoint {
        if a4Coop && !a4P2Down
            && a4P2Character.allowedWeapons.contains(weapon)
            && !a4P1Character.allowedWeapons.contains(weapon) {
            return a4P2Node.position
        }
        if a4P1Down && a4Coop && !a4P2Down { return a4P2Node.position }
        return playerNode.position
    }

    func a4AlivePlayerPositions() -> [CGPoint] {
        var points: [CGPoint] = []
        if !a4P1Down { points.append(playerNode.position) }
        if a4Coop && !a4P2Down { points.append(a4P2Node.position) }
        if points.isEmpty { points.append(playerNode.position) }
        return points
    }

    func a4NearestPlayerPosition(to point: CGPoint) -> CGPoint {
        let points = a4AlivePlayerPositions()
        return points.min(by: { vDistSq($0, point) < vDistSq($1, point) })
            ?? playerNode.position
    }

    func a4CameraTarget() -> CGPoint {
        if a4Coop {
            return CGPoint(x: (playerNode.position.x + a4P2Node.position.x) / 2,
                           y: (playerNode.position.y + a4P2Node.position.y) / 2)
        }
        return playerNode.position
    }

    // MARK: Selección de personaje
    func a4ShowCharacterSelect() {
        state = .menu
        a4ShowingSelect = true
        showingHowTo = false
        worldNode.isPaused = true
        hudNode.isHidden = true
        endJoystick(); a4EndJoystick2()
        clearOverlay()
        let w = size.width, h = size.height
        let intro = SKSpriteNode(texture: tex("intro"))
        let tw = max(1, intro.texture?.size().width ?? w)
        let th = max(1, intro.texture?.size().height ?? h)
        let scale = max(w / tw, h / th)
        intro.size = CGSize(width: tw * scale, height: th * scale)
        intro.zPosition = -3
        intro.color = SKColor(red: 0.10, green: 0.22, blue: 0.24, alpha: 1)
        intro.colorBlendFactor = 0.35
        overlayNode.addChild(intro)
        dimScreen(alpha: 0.58)

        let top = h / 2 - max(safeTop, 16)
        let title = makeLabel("ELIGE TU DEFENSOR", size: 30, color: Palette.gold)
        place(title, at: CGPoint(x: 0, y: top - 28)); title.zPosition = 2
        overlayNode.addChild(title)
        let sub = makeLabel(selectedMode == .bloodMoon
                            ? "LUNA DE SANGRE · puntos x2,5"
                            : "Noche normal · El Chef a las 8:30",
                            size: 15, color: Palette.cream, font: Fonts.demi)
        place(sub, at: CGPoint(x: 0, y: top - 56)); sub.zPosition = 2
        overlayNode.addChild(sub)

        // Solo / co-op y pestaña P1/P2.
        let modeW = min(150, (w - 48) / 2)
        let solo = makeButton(id: "a4Solo", text: "1 JUGADOR", width: modeW, height: 42,
                              fill: a4Coop ? Palette.buttonDark : Palette.buttonGreen,
                              fontSize: 15)
        solo.position = CGPoint(x: -modeW / 2 - 4, y: top - 92); solo.zPosition = 3
        overlayNode.addChild(solo)
        let coop = makeButton(id: "a4Coop", text: "CO-OP 2P", width: modeW, height: 42,
                              fill: a4Coop ? Palette.buttonGreen : Palette.buttonDark,
                              fontSize: 15)
        coop.position = CGPoint(x: modeW / 2 + 4, y: top - 92); coop.zPosition = 3
        overlayNode.addChild(coop)
        if a4Coop {
            for player in [1, 2] {
                let character = player == 1 ? a4P1Character : a4P2Character
                let tab = makeButton(id: "a4Tab\(player)",
                                     text: "P\(player): \(character.name)",
                                     width: modeW, height: 38,
                                     fill: a4SelectPlayer == player
                                        ? Palette.wood : Palette.buttonDark,
                                     fontSize: 14)
                tab.position = CGPoint(x: player == 1 ? -modeW / 2 - 4 : modeW / 2 + 4,
                                       y: top - 136)
                tab.zPosition = 3
                overlayNode.addChild(tab)
            }
        }

        let gridTop = top - (a4Coop ? 178 : 132)
        let cardW = min(118, (w - 36) / 3)
        let cardH = min(190, max(142, (h - (a4Coop ? 390 : 330)) / 3))
        let selected = a4SelectPlayer == 1 ? a4P1Character : a4P2Character
        for (index, character) in CharacterID.allCases.enumerated() {
            let col = index % 3, row = index / 3
            let x = CGFloat(col - 1) * (cardW + 8)
            let y = gridTop - cardH / 2 - CGFloat(row) * (cardH + 10)
            let unlocked = a4IsUnlocked(character)
            let isSelected = selected == character
            let card = makePanel(width: cardW, height: cardH,
                                 fill: isSelected
                                    ? SKColor(red: 0.16, green: 0.24, blue: 0.16, alpha: 0.98)
                                    : Palette.panel,
                                 stroke: isSelected ? Palette.gold : Palette.goldDark,
                                 radius: 16, lineWidth: isSelected ? 3.5 : 2)
            card.position = CGPoint(x: x, y: y); card.zPosition = 1
            overlayNode.addChild(card)

            let portraitName = a4Icon(character.portrait, fallback: character.prefix + "1")
            let portrait = makeAspectSprite(portraitName, height: cardH * 0.43)
            portrait.position = CGPoint(x: x, y: y + cardH * 0.24)
            portrait.zPosition = 2
            if !unlocked {
                portrait.color = SKColor.black
                portrait.colorBlendFactor = 0.72
                portrait.alpha = 0.72
            }
            overlayNode.addChild(portrait)
            if character == .caona && unlocked {
                let kuku = makeSprite("kuku1", size: 34)
                kuku.position = CGPoint(x: x + cardW * 0.30, y: y + cardH * 0.10)
                kuku.zPosition = 3
                overlayNode.addChild(kuku)
            }
            let name = makeLabel(unlocked ? character.name : "???",
                                 size: 15, color: unlocked ? Palette.cream : Palette.dimText)
            place(name, at: CGPoint(x: x, y: y - cardH * 0.035)); name.zPosition = 3
            overlayNode.addChild(name)
            let detailText: String
            if unlocked {
                detailText = "Vida \(Int(character.baseHP)) · Vel \(Int(character.baseSpeed))\n\(a4WeaponName(character.startingWeapon))"
            } else {
                detailText = "🔒 \(character.unlockText)"
            }
            let detail = makeTextBlock(detailText, size: 14.5,
                                       color: unlocked ? Palette.dimText : Palette.gold,
                                       font: Fonts.demi, maxWidth: cardW - 18,
                                       maxHeight: cardH * 0.34)
            detail.position = CGPoint(x: x, y: y - cardH * 0.25)
            detail.zPosition = 3
            overlayNode.addChild(detail)

            // Zona táctil registrada como botón invisible sobre la carta.
            let hit = SKNode()
            let hitShape = SKSpriteNode(color: SKColor.clear,
                                        size: CGSize(width: cardW, height: cardH))
            hit.addChild(hitShape)
            hit.position = CGPoint(x: x, y: y); hit.zPosition = 4
            overlayNode.addChild(hit)
            buttons.append((id: "a4Char-\(character.rawValue)", node: hit))
        }

        let bottom = -h / 2 + max(safeBottom, 14)
        let back = makeButton(id: "a4Back", text: "VOLVER", width: 118, height: 52,
                              fill: Palette.buttonDark, fontSize: 15)
        back.position = CGPoint(x: -w / 2 + 74, y: bottom + 34); back.zPosition = 5
        overlayNode.addChild(back)
        let start = makeButton(id: "a4Start",
                               text: a4Coop ? "¡A DEFENDER! 2P" : "¡A DEFENDER!",
                               width: min(230, w - 170), height: 58,
                               fill: Palette.buttonGreen, fontSize: 18)
        start.position = CGPoint(x: 58, y: bottom + 34); start.zPosition = 5
        overlayNode.addChild(start)
    }

    func a4Activate(_ id: String) -> Bool {
        switch id {
        case "a4Solo":
            a4Coop = false; a4SelectPlayer = 1; sound.play("tap", minInterval: 0)
            a4ShowCharacterSelect(); return true
        case "a4Coop":
            a4Coop = true; sound.play("tap", minInterval: 0)
            a4ShowCharacterSelect(); return true
        case "a4Tab1", "a4Tab2":
            a4SelectPlayer = id == "a4Tab1" ? 1 : 2
            sound.play("tap", minInterval: 0); a4ShowCharacterSelect(); return true
        case "a4Back":
            a4ShowingSelect = false; sound.play("tap", minInterval: 0)
            showMenu(); return true
        case "a4Start":
            a4ShowingSelect = false; sound.play("cluck", minInterval: 0)
            startGame(); return true
        case "a4Special1":
            a4UseSpecial(player: 1); return true
        case "a4Special2":
            a4UseSpecial(player: 2); return true
        default:
            if id.hasPrefix("a4Char-"),
               let character = CharacterID(rawValue: String(id.dropFirst(7))) {
                if a4IsUnlocked(character) {
                    if a4SelectPlayer == 1 { a4P1Character = character }
                    else { a4P2Character = character }
                    sound.play("pickup", minInterval: 0)
                    if a4Coop && a4SelectPlayer == 1 { a4SelectPlayer = 2 }
                } else {
                    sound.play("tap", minInterval: 0, volume: 0.5)
                    throttledHaptic(mediumHaptic)
                }
                a4ShowCharacterSelect()
                return true
            }
            return false
        }
    }

    func a4WeaponName(_ id: WeaponID) -> String {
        switch id {
        case .picotazo: return "Picotazo Relámpago"
        case .huevos: return "Huevos Explosivos"
        case .plumas: return "Plumas Boomerang"
        case .cacareo: return "Cacareo Sónico"
        case .pollitos: return "Pollitos Valientes"
        case .tornado: return "Tornado de Plumas"
        case .escopeta: return "Escopeta de Maíz"
        case .rifle: return "Rifle de Huevos"
        case .minigun: return "Minigun de Plumas"
        case .lanzahuevos: return "Lanzahuevos"
        case .leche: return "Chorro de Leche"
        case .campana: return "Campana del Corral"
        case .lazo: return "Lazo del Llano"
        case .herradura: return "Herraduras"
        case .macana: return "Macana de Caona"
        case .raices: return "Raíces Vivas"
        case .manzana: return "Manzanas Explosivas"
        case .cuerno: return "Cuerno de Cabra"
        case .silbato: return "Silbato Pastor"
        }
    }

    // MARK: Preparación de jugadores / Kukú / HUD Alpha 4
    func a4PreparePlayers() {
        a4P2Node.removeFromParent()
        a4KukuNode.removeFromParent()
        a4P2Node = SKNode()
        a4KukuNode = SKNode()
        if a4Coop {
            a4P2Node.position = CGPoint(x: 72, y: 0)
            a4P2Node.zPosition = 31
            a4P2Glow = fxSprite(softDiscTexture(), width: 150, height: 150,
                                color: Palette.xpCyan, alpha: 0.15)
            a4P2Glow.blendMode = .add
            a4P2Glow.zPosition = Perf.glowZ - 31
            a4P2Node.addChild(a4P2Glow)
            let shadow = makeShadow(width: 48)
            shadow.position = CGPoint(x: 0, y: -27)
            shadow.zPosition = Perf.shadowZ - 31
            a4P2Node.addChild(shadow)
            a4P2Sprite = makeSprite(a4P2Character.prefix + "1",
                                    width: a4P2Character.displaySize * 1.25,
                                    height: a4P2Character.displaySize)
            a4P2Node.addChild(a4P2Sprite)
            let tag = makeLabel("P2", size: 13, color: Palette.xpCyan)
            place(tag, at: CGPoint(x: 0, y: 48)); tag.zPosition = 4
            a4P2Node.addChild(tag)
            worldNode.addChild(a4P2Node)
        }
        let caonaPresent = a4P1Character == .caona || (a4Coop && a4P2Character == .caona)
        if caonaPresent {
            a4KukuNode.zPosition = 34
            a4KukuSprite = makeSprite("kuku1", size: 34)
            a4KukuNode.addChild(a4KukuSprite)
            worldNode.addChild(a4KukuNode)
        }
        a4BuildHUD()
    }

    func a4BuildHUD() {
        a4Compass.removeFromParent()
        a4SpecialButton1.removeFromParent()
        a4SpecialButton2.removeFromParent()
        a4P2HPBack.removeFromParent(); a4P2HPFill.removeFromParent()
        a4P2HPLabel.removeFromParent()
        a4Compass = SKNode(); a4CompassDots = []
        let disc = SKShapeNode(circleOfRadius: 39)
        disc.fillColor = SKColor(red: 0.03, green: 0.07, blue: 0.09, alpha: 0.78)
        disc.strokeColor = Palette.goldDark; disc.lineWidth = 2
        a4Compass.addChild(disc)
        let north = makeLabel("N", size: 11, color: Palette.gold)
        place(north, at: CGPoint(x: 0, y: 30)); north.zPosition = 2
        a4Compass.addChild(north)
        for _ in 0..<8 {
            let dot = SKSpriteNode(color: Palette.gold, size: CGSize(width: 8, height: 8))
            dot.zPosition = 2; dot.isHidden = true
            a4Compass.addChild(dot); a4CompassDots.append(dot)
        }
        a4Compass.zPosition = 30
        hudNode.addChild(a4Compass)

        func specialButton(player: Int) -> (SKNode, SKSpriteNode, SKLabelNode) {
            let node = SKNode()
            let circle = SKShapeNode(circleOfRadius: 37)
            circle.fillColor = SKColor(red: 0.05, green: 0.08, blue: 0.10, alpha: 0.82)
            circle.strokeColor = player == 1 ? Palette.gold : Palette.xpCyan
            circle.lineWidth = 3
            node.addChild(circle)
            let fill = fxSprite(softDiscTexture(), width: 66, height: 66,
                                color: Palette.gold, alpha: 0.25)
            fill.blendMode = .add; fill.zPosition = 1
            node.addChild(fill)
            let label = makeLabel("★", size: 24, color: Palette.cream)
            place(label, at: CGPoint(x: 0, y: 2)); label.zPosition = 2
            node.addChild(label)
            let tag = makeLabel(a4Coop ? "P\(player)" : "ESPECIAL",
                                size: 10, color: Palette.dimText, font: Fonts.demi)
            place(tag, at: CGPoint(x: 0, y: -28)); tag.zPosition = 2
            node.addChild(tag)
            node.zPosition = 35
            hudNode.addChild(node)
            return (node, fill, label)
        }
        let first = specialButton(player: 1)
        a4SpecialButton1 = first.0; a4SpecialFill1 = first.1; a4SpecialLabel1 = first.2
        if a4Coop {
            let second = specialButton(player: 2)
            a4SpecialButton2 = second.0; a4SpecialFill2 = second.1; a4SpecialLabel2 = second.2
            let bar = makeBar(height: 13, fillColor: Palette.xpCyan)
            a4P2HPBack = bar.back; a4P2HPFill = bar.fill
            a4P2HPLabel = makeLabel("P2", size: 12, color: SKColor.white, font: Fonts.bold)
            hudNode.addChild(a4P2HPBack); hudNode.addChild(a4P2HPFill)
            hudNode.addChild(a4P2HPLabel)
        }
        a4LayoutHUD()
    }

    func a4LayoutHUD() {
        let w = size.width, h = size.height
        let top = h / 2 - max(safeTop, 14)
        let bottom = -h / 2 + max(safeBottom, 14)
        a4Compass.position = CGPoint(x: w / 2 - 52, y: top - 132)
        if a4Coop {
            a4SpecialButton1.position = CGPoint(x: -w / 2 + 52, y: bottom + 152)
            a4SpecialButton2.position = CGPoint(x: w / 2 - 52, y: bottom + 152)
            let barW = min(126, w * 0.32)
            setBar(a4P2HPBack, a4P2HPFill, x: -w / 2 + 15, y: top - 58, width: barW)
            place(a4P2HPLabel, at: CGPoint(x: -w / 2 + 15 + barW / 2, y: top - 58))
            place(levelLabel, at: CGPoint(x: -w / 2 + 16, y: top - 86))
        } else {
            a4SpecialButton1.position = CGPoint(x: w / 2 - 52, y: bottom + 152)
        }
    }

    func a4ResetRun() {
        a4P2HP = a4P2MaxHP
        a4P2Invuln = 0; a4P2Flash = 0
        a4P1Down = false; a4P2Down = false
        a4P1DownTimer = 0; a4P2DownTimer = 0; a4ReviveProgress = 0
        a4P1Special = 0; a4P2Special = 0
        a4P1AttackTimer = 0; a4P2AttackTimer = 0
        a4P2Move = .zero; a4P2WalkPhase = 0; a4P2Frame = 0
        a4Evolved = []
        for shot in a4EnemyShots { shot.node.removeFromParent() }
        a4EnemyShots = []
        for zone in a4Zones { zone.node.removeFromParent() }
        a4Zones = []
        a4EventDone = []; a4StormUntil = 0; a4FullMoonUntil = 0
        a4FirePoint = nil; a4FireProgress = 0
        a4EndJoystick2()
    }

    func a4StartRun() {
        a4BuildHUD()
        if a4Coop {
            showBanner("¡CO-OP!", sub: "P1 izquierda · P2 derecha · revívanse",
                       color: Palette.xpCyan)
        }
    }

    func a4OnKill(_ enemy: Enemy) {
        let gain = enemy.miniBoss != nil ? 35.0 : (enemy.elite ? 8.0 : 1.15)
        a4P1Special = min(100, a4P1Special + gain)
        if a4Coop { a4P2Special = min(100, a4P2Special + gain) }
    }
}

extension GameScene {
    // MARK: Entrada co-op / especiales
    func a4HandlePlayingTouch(_ touch: UITouch, point: CGPoint) -> Bool {
        // Botones de especial primero.
        if vDist(point, a4SpecialButton1.position) < 48 {
            a4UseSpecial(player: 1); return true
        }
        if a4Coop && vDist(point, a4SpecialButton2.position) < 48 {
            a4UseSpecial(player: 2); return true
        }
        if !a4Coop { return false }
        // P1 mitad izquierda, P2 mitad derecha. Si un lado ya tiene dedo,
        // el otro jugador puede usar el suyo aunque cruce un poco.
        if point.x > 0 && a4Joystick2Touch == nil {
            a4Joystick2Touch = touch
            a4Joystick2Origin = point
            a4P2Move = .zero
            a4Joystick2Base.removeFromParent(); a4Joystick2Knob.removeFromParent()
            a4Joystick2Base.fillColor = SKColor(red: 0.2, green: 0.7, blue: 0.9, alpha: 0.10)
            a4Joystick2Base.strokeColor = Palette.xpCyan
            a4Joystick2Base.lineWidth = 2; a4Joystick2Base.zPosition = 900
            a4Joystick2Knob.fillColor = Palette.xpCyan
            a4Joystick2Knob.strokeColor = Palette.cream
            a4Joystick2Knob.lineWidth = 2; a4Joystick2Knob.zPosition = 901
            a4Joystick2Base.position = point; a4Joystick2Knob.position = point
            cameraNode.addChild(a4Joystick2Base); cameraNode.addChild(a4Joystick2Knob)
            return true
        }
        if point.x <= 0 && joystickTouch != nil && a4Joystick2Touch == nil {
            return true
        }
        return false
    }

    func a4TouchesMoved(_ touches: Set<UITouch>) {
        guard let active = a4Joystick2Touch else { return }
        for touch in touches where touch === active {
            let point = touch.location(in: cameraNode)
            var offset = vSub(point, a4Joystick2Origin)
            let maxRadius: CGFloat = 54
            let length = vLength(offset)
            if length > maxRadius {
                offset = vScale(vNorm(offset), maxRadius)
                a4Joystick2Origin = vSub(point, offset)
                a4Joystick2Base.position = a4Joystick2Origin
            }
            a4Joystick2Knob.position = vAdd(a4Joystick2Origin, offset)
            a4P2Move = length < 7 ? .zero
                : vScale(vNorm(offset), min(1, length / maxRadius * 1.45))
        }
    }

    func a4TouchesEnded(_ touches: Set<UITouch>) {
        for touch in touches where touch === a4Joystick2Touch { a4EndJoystick2() }
    }

    func a4EndJoystick2() {
        a4Joystick2Touch = nil; a4P2Move = .zero
        a4Joystick2Base.removeFromParent(); a4Joystick2Knob.removeFromParent()
    }

    // MARK: Update Alpha 4
    func a4Update(dt: Double) {
        if elapsed >= 360 { a4Unlock(.caballo, reason: "¡CABALLO DESBLOQUEADO!") }
        a4P1Special = min(100, a4P1Special + dt * 0.55)
        if a4Coop { a4P2Special = min(100, a4P2Special + dt * 0.55) }
        a4P1AttackTimer = max(0, a4P1AttackTimer - dt)
        a4P2AttackTimer = max(0, a4P2AttackTimer - dt)
        a4UpdateP2(dt: dt)
        a4UpdateKuku(dt: dt)
        a4UpdateEnemyShots(dt: dt)
        a4UpdateZones(dt: dt)
        a4UpdateDownRevive(dt: dt)
        // Animación de ataque/especial del P1 sobre el ciclo de caminar.
        if a4P1AttackTimer > 0 && !a4P1Down {
            let frames = animFrames(a4P1Character.prefix)
            if frames.count > 13 { playerSprite.texture = frames[13] }
        }
        if a4P1Down {
            playerSprite.zRotation = CGFloat.pi / 2.3
            playerSprite.alpha = 0.65
        }
        a5Update(dt: dt)
    }

    func a4UpdateP2(dt: Double) {
        guard a4Coop else { return }
        a4P2Invuln = max(0, a4P2Invuln - dt)
        if a4P2Down {
            a4P2Sprite.zRotation = CGFloat.pi / 2.3
            a4P2Sprite.alpha = 0.65
            return
        }
        let before = a4P2Node.position
        let moving = vLength(a4P2Move) > 0.05
        if moving {
            a4P2LastDirection = vNorm(a4P2Move)
            let speed = a4P2Character.baseSpeed
                * (1 + CGFloat(passiveLevel(.patas)) * 0.08)
                * (chiliTimer > 0 ? 1.3 : 1)
            a4P2Node.position = resolveCollision(
                vAdd(a4P2Node.position, vScale(a4P2Move, speed * CGFloat(dt))),
                radius: 17)
            a4P2Facing = updatedFacing(a4P2Facing, timer: &a4P2FlipTimer,
                                       directionX: a4P2Move.x, dt: dt, threshold: 0.18)
        }
        // Correa suave: nadie se pierde fuera de cámara.
        let center = a4CameraTarget()
        let offset = vSub(a4P2Node.position, center)
        let maxOffset = CGPoint(x: size.width * 0.42, y: size.height * 0.42)
        if abs(offset.x) > maxOffset.x || abs(offset.y) > maxOffset.y {
            a4P2Node.position = CGPoint(
                x: center.x + clampF(offset.x, -maxOffset.x, maxOffset.x),
                y: center.y + clampF(offset.y, -maxOffset.y, maxOffset.y))
        }
        let travelled = vDist(a4P2Node.position, before)
        let frames = animFrames(a4P2Character.prefix)
        if a4P2AttackTimer > 0, frames.count > 7 {
            a4P2Sprite.texture = frames[13]
        } else if travelled > 0.05 {
            a4P2WalkPhase += Double(travelled) / 104
            let frame = cycleFrame(a4P2WalkPhase)
            if frame != a4P2Frame && frame < frames.count {
                a4P2Frame = frame; a4P2Sprite.texture = frames[frame]
            }
        } else if a4P2Frame != 0 {
            a4P2Frame = 12; a4P2Sprite.texture = frames[12]
        }
        let stride = sin(a4P2WalkPhase * Double.pi * 2)
        let base = abs(a4P2Sprite.xScale) > 0.01
            ? a4P2Character.displaySize / max(1, a4P2Sprite.texture?.size().width ?? a4P2Character.displaySize)
            : 1
        a4P2Sprite.xScale = base * a4P2Facing
        a4P2Sprite.yScale = base * (travelled > 0.05
            ? 1 + CGFloat(stride) * 0.008
            : 1 + CGFloat(sin(elapsed * 2.2 + 1)) * 0.018)
        a4P2Sprite.position.y = travelled > 0.05 ? CGFloat(abs(stride)) * 0.7 : 0
        a4P2Sprite.zRotation = travelled > 0.05
            ? CGFloat(stride) * 0.012 * a4P2Facing : 0
        if a4P2Flash > 0 {
            a4P2Flash -= dt
            a4P2Sprite.color = Palette.red; a4P2Sprite.colorBlendFactor = 0.75
        } else {
            a4P2Sprite.colorBlendFactor = 0
        }
        a4P2Sprite.alpha = a4P2Invuln > 0 && Int(elapsed * 14) % 2 == 0 ? 0.45 : 1
        a4P2Node.zPosition = 31
        // Contacto P2 (P1 lo hace el motor original).
        a4ContactDamageP2()
    }

    func a4ContactDamageP2() {
        guard a4Coop, !a4P2Down, a4P2Invuln <= 0, starTimer <= 0 else { return }
        var worst: Enemy? = nil
        var attackers = 0
        for enemy in enemies where !enemy.dead {
            let reach = enemy.radius + 17
            if vDistSq(enemy.position, a4P2Node.position) < reach * reach {
                attackers += 1
                if worst == nil || enemy.damage * enemy.damageMultNow
                    > (worst?.damage ?? 0) * (worst?.damageMultNow ?? 1) {
                    worst = enemy
                }
            }
        }
        guard let attacker = worst else { return }
        let extra = isBloodRun ? Balance.lunaContactExtraAttacker : Balance.contactExtraAttacker
        let cap = isBloodRun ? Balance.lunaContactFactorCap : Balance.contactFactorCap
        let factor = min(cap, 1 + extra * Double(max(0, attackers - 1)))
        a4HurtP2(attacker.damage * attacker.damageMultNow * factor)
        for enemy in enemies where !enemy.dead && enemy.kind != .chef {
            if vDistSq(enemy.position, a4P2Node.position) < 100 * 100 {
                enemy.knockback = vAdd(enemy.knockback,
                    vScale(vNorm(vSub(enemy.position, a4P2Node.position)),
                           Balance.contactKnockback * knockbackMass(enemy)))
            }
        }
    }

    func a4HurtP2(_ raw: Double) {
        guard a4Coop, !a4P2Down, state == .playing, starTimer <= 0,
              a4P2Invuln <= 0 else { return }
        let armor = Double(passiveLevel(.cascara)) * 1.5 + a4P2Character.armor
        let dealt = max(1, raw - armor)
        a4P2HP -= dealt
        a4P2Invuln = contactIFramesNow
        a4P2Flash = 0.16
        sound.play("hurt", minInterval: 0.1)
        spawnDamageNumber(at: vAdd(a4P2Node.position, CGPoint(x: 0, y: 42)),
                          text: "-\(Int(dealt.rounded()))", color: Palette.red, big: true)
        if a4P2HP <= 0 {
            a4P2HP = 0
            a4PlayerDown(2)
        }
    }

    func a4PlayerDown(_ player: Int) {
        if !a4Coop {
            endRun(victory: false); return
        }
        if player == 1 {
            if a4P1Down { return }
            a4P1Down = true; a4P1DownTimer = 20
            showBanner("¡P1 CAÍDO!", sub: "P2: quédate cerca para revivirlo",
                       color: Palette.red)
        } else {
            if a4P2Down { return }
            a4P2Down = true; a4P2DownTimer = 20
            showBanner("¡P2 CAÍDO!", sub: "P1: quédate cerca para revivirlo",
                       color: Palette.red)
        }
        sound.play("hurt", minInterval: 0)
        if a4P1Down && a4P2Down { endRun(victory: false) }
    }

    func a4UpdateDownRevive(dt: Double) {
        guard a4Coop, state == .playing else { return }
        if a4P1Down {
            a4P1DownTimer -= dt
            if a4P1DownTimer <= 0 { endRun(victory: false); return }
        }
        if a4P2Down {
            a4P2DownTimer -= dt
            if a4P2DownTimer <= 0 { endRun(victory: false); return }
        }
        let oneDown = a4P1Down != a4P2Down
        if oneDown && vDist(playerNode.position, a4P2Node.position) < 92 {
            a4ReviveProgress += dt
            if a4ReviveProgress >= 3 {
                a4ReviveProgress = 0
                if a4P1Down {
                    a4P1Down = false; hp = maxHP * 0.4; invulnTimer = 1.5
                    playerSprite.zRotation = 0; playerSprite.alpha = 1
                } else {
                    a4P2Down = false; a4P2HP = a4P2MaxHP * 0.4; a4P2Invuln = 1.5
                    a4P2Sprite.zRotation = 0; a4P2Sprite.alpha = 1
                }
                showBanner("¡DE VUELTA!", sub: "La granja no se rinde", color: Palette.green)
                sound.play("heart", minInterval: 0)
            }
        } else {
            a4ReviveProgress = max(0, a4ReviveProgress - dt * 0.7)
        }
    }

    func a4UpdateKuku(dt: Double) {
        guard a4KukuNode.parent != nil else { return }
        let owner = a4P1Character == .caona ? playerNode.position : a4P2Node.position
        let angle = elapsed * 2.4
        let target = CGPoint(x: owner.x + CGFloat(cos(angle)) * 58,
                             y: owner.y + 34 + CGFloat(sin(angle * 1.7)) * 16)
        a4KukuNode.position = vAdd(a4KukuNode.position,
                                   vScale(vSub(target, a4KukuNode.position),
                                          CGFloat(min(1, dt * 7))))
        let frames = animFrames("kuku")
        let frame = Int(elapsed * 5) % 8
        if frame < frames.count { a4KukuSprite.texture = frames[frame] }
        // Kukú picotea cerca y ayuda con el maíz sin robar protagonismo.
        if Int(elapsed * 2) != Int((elapsed - dt) * 2) {
            if let enemy = nearestEnemies(to: a4KukuNode.position,
                                          maxDistance: 150, count: 1).first {
                applyDamage(enemy, 9, knockback: .zero, canCrit: false,
                            source: a4KukuNode.position)
            }
        }
    }

    // MARK: Especiales
    func a4UseSpecial(player: Int) {
        guard state == .playing else { return }
        let character = player == 1 ? a4P1Character : a4P2Character
        let charge = player == 1 ? a4P1Special : a4P2Special
        let down = player == 1 ? a4P1Down : a4P2Down
        if down { return }
        if charge < 100 {
            sound.play("tap", minInterval: 0, volume: 0.45)
            floatingTextAt(player == 1 ? playerNode.position : a4P2Node.position,
                           "ESPECIAL \(Int(charge))%")
            return
        }
        if player == 1 { a4P1Special = 0; a4P1AttackTimer = 0.45 }
        else { a4P2Special = 0; a4P2AttackTimer = 0.45 }
        let origin = player == 1 ? playerNode.position : a4P2Node.position
        showBanner(character.specialName, sub: character.name, color: Palette.gold)
        throttledHaptic(heavyHaptic); shake(7)
        switch character {
        case .pollo:
            sound.play("egg", minInterval: 0)
            for i in 0..<26 {
                let angle = CGFloat(i) / 26 * CGFloat.pi * 2
                let radius = randF(60, 285)
                let point = CGPoint(x: origin.x + cos(angle) * radius,
                                    y: origin.y + sin(angle) * radius)
                let egg = makeSprite("egg", size: 26)
                egg.position = CGPoint(x: point.x, y: point.y + 260)
                egg.zPosition = 72; worldNode.addChild(egg)
                egg.run(SKAction.sequence([
                    SKAction.wait(forDuration: Double(i) * 0.035),
                    SKAction.move(to: point, duration: 0.34),
                    SKAction.run { [weak self] in
                        guard let self = self else { return }
                        self.a4AreaDamage(center: point, radius: 68, damage: 58,
                                          knock: 120, source: origin)
                        self.spawnRing(at: point, radius: 68, color: Palette.yolk,
                                       duration: 0.3, lineWidth: 5, fillAlpha: 0.16)
                    },
                    SKAction.removeFromParent()
                ]))
            }
        case .vaca:
            sound.play("horn", minInterval: 0)
            let direction = player == 1 ? lastMoveDirection : a4P2LastDirection
            for step in 0..<7 {
                let center = vAdd(origin, vScale(direction, CGFloat(step) * 52))
                a4AreaDamage(center: center, radius: 105, damage: 72,
                             knock: 330, source: origin)
                spawnRing(at: center, radius: 105, color: Palette.lantern,
                           duration: 0.45, lineWidth: 7, fillAlpha: 0.12)
            }
            a4AddZone(center: origin, radius: 150, dps: 18, life: 3, kind: "quake")
        case .caballo:
            sound.play("horn", minInterval: 0)
            let direction = player == 1 ? lastMoveDirection : a4P2LastDirection
            let side = CGPoint(x: -direction.y, y: direction.x)
            for lane in -2...2 {
                let start = vAdd(vSub(origin, vScale(direction, 330)),
                                 vScale(side, CGFloat(lane) * 72))
                let ghost = makeSprite("horse1", width: 82, height: 66)
                ghost.position = start; ghost.alpha = 0.72; ghost.zPosition = 66
                ghost.xScale = abs(ghost.xScale) * (direction.x < 0 ? -1 : 1)
                worldNode.addChild(ghost)
                ghost.run(SKAction.sequence([
                    SKAction.move(by: CGVector(dx: direction.x * 760,
                                               dy: direction.y * 760), duration: 0.85),
                    SKAction.removeFromParent()
                ]))
                for step in 0..<8 {
                    let center = vAdd(start, vScale(direction, CGFloat(step) * 92))
                    a4AreaDamage(center: center, radius: 76, damage: 46,
                                 knock: 260, source: origin)
                }
            }
        case .caona:
            sound.play("levelup", minInterval: 0)
            for enemy in enemies where !enemy.dead
                && vDist(enemy.position, origin) < 340 {
                enemy.rootTimer = max(enemy.rootTimer, enemy.miniBoss == nil && enemy.kind != .chef ? 2.6 : 0.7)
                applyDamage(enemy, 64, knockback: .zero, canCrit: false,
                            source: origin, area: true)
                let root = makeSprite(a4Icon("weapon_roots", fallback: "tree"), size: 58)
                root.position = enemy.position; root.zPosition = 58
                worldNode.addChild(root)
                root.run(SKAction.sequence([
                    SKAction.wait(forDuration: 2.4),
                    SKAction.fadeOut(withDuration: 0.4),
                    SKAction.removeFromParent()
                ]))
            }
            spawnRing(at: origin, radius: 340, color: Palette.green,
                       duration: 0.7, lineWidth: 9, fillAlpha: 0.10)
            hp = min(maxHP, hp + 12)
            if a4Coop { a4P2HP = min(a4P2MaxHP, a4P2HP + 12) }
        case .cerdo:
            sound.play("egg", minInterval: 0)
            for i in 0..<20 {
                let angle = CGFloat(i) / 20 * CGFloat.pi * 2
                let point = CGPoint(x: origin.x + cos(angle) * randF(70, 270),
                                    y: origin.y + sin(angle) * randF(70, 270))
                a4AreaDamage(center: point, radius: 74, damage: 54, knock: 150, source: origin)
                spawnRing(at: point, radius: 74, color: Palette.red, duration: 0.35, lineWidth: 5, fillAlpha: 0.14)
            }
            a4AddZone(center: origin, radius: 170, dps: 16, life: 3.5, kind: "mud")
        case .cabra:
            sound.play("horn", minInterval: 0)
            let direction = player == 1 ? lastMoveDirection : a4P2LastDirection
            for step in 0..<6 {
                let center = vAdd(origin, vScale(direction, CGFloat(step) * 58))
                a4AreaDamage(center: center, radius: 96, damage: 66, knock: 360, source: origin)
                spawnRing(at: center, radius: 96, color: Palette.gold, duration: 0.4, lineWidth: 7, fillAlpha: 0.12)
            }
        case .perro:
            sound.play("horn", minInterval: 0)
            let direction = player == 1 ? lastMoveDirection : a4P2LastDirection
            for lane in -2...2 {
                let start = CGPoint(x: origin.x - direction.x * 320 - direction.y * CGFloat(lane) * 64,
                                    y: origin.y - direction.y * 320 + direction.x * CGFloat(lane) * 64)
                for step in 0..<7 {
                    let center = vAdd(start, vScale(direction, CGFloat(step) * 92))
                    a4AreaDamage(center: center, radius: 70, damage: 42, knock: 240, source: origin)
                }
                spawnRing(at: vAdd(origin, vScale(direction, 120)), radius: 150, color: Palette.cream, duration: 0.5, lineWidth: 6, fillAlpha: 0.10)
            }
        }
    }

    func a4AreaDamage(center: CGPoint, radius: CGFloat, damage: Double,
                      knock: CGFloat, source: CGPoint) {
        for enemy in enemies where !enemy.dead
            && vDistSq(enemy.position, center) < (radius + enemy.radius) * (radius + enemy.radius) {
            let direction = vNorm(vSub(enemy.position, center))
            applyDamage(enemy, damage, knockback: vScale(direction, knock),
                        source: source, area: true)
        }
        damageHayInRadius(center: center, radius: radius, amount: damage * 0.7)
    }

    // MARK: HUD / brújula
    func a4RefreshHUD(dt: Double) {
        a4LayoutHUD()
        let show = state == .playing || state == .paused || state == .levelUp
        a4Compass.isHidden = !show
        a4SpecialButton1.isHidden = !show
        a4SpecialButton2.isHidden = !show || !a4Coop
        a4P2HPBack.isHidden = !show || !a4Coop
        a4P2HPFill.isHidden = !show || !a4Coop
        a4P2HPLabel.isHidden = !show || !a4Coop
        a5RefreshVisuals()
        guard show else { return }
        a4SpecialFill1.alpha = 0.12 + CGFloat(a4P1Special / 100) * 0.55
        a4SpecialFill1.setScale(0.45 + CGFloat(a4P1Special / 100) * 0.55)
        a4SpecialLabel1.text = a4P1Special >= 100 ? "★" : "\(Int(a4P1Special))"
        a4SpecialButton1.setScale(a4P1Special >= 100
            ? 1 + CGFloat(sin(elapsed * 7)) * 0.07 : 1)
        if a4Coop {
            a4SpecialFill2.alpha = 0.12 + CGFloat(a4P2Special / 100) * 0.55
            a4SpecialFill2.setScale(0.45 + CGFloat(a4P2Special / 100) * 0.55)
            a4SpecialLabel2.text = a4P2Special >= 100 ? "★" : "\(Int(a4P2Special))"
            a4SpecialButton2.setScale(a4P2Special >= 100
                ? 1 + CGFloat(sin(elapsed * 7)) * 0.07 : 1)
            let barW = min(126, size.width * 0.32)
            fillBar(a4P2HPFill, width: barW, fraction: a4P2HP / a4P2MaxHP)
            a4P2HPLabel.text = a4P2Down ? "P2 CAÍDO \(Int(a4P2DownTimer))"
                : "P2 \(Int(ceil(a4P2HP))) / \(Int(a4P2MaxHP))"
        }
        // Brújula: centro = cámara, escala logarítmica para ver lejos sin mentir.
        var targets: [(CGPoint, SKColor, CGFloat)] = []
        if let chef = boss, !chef.dead { targets.append((chef.position, Palette.red, 13)) }
        else if let mini = activeMiniBoss, !mini.dead {
            targets.append((mini.position, Palette.red, 11))
        }
        for drop in drops where drop.kind == .chest && !drop.dead {
            targets.append((drop.node.position, Palette.gold, 10))
        }
        if let fire = a4FirePoint { targets.append((fire, Palette.lantern, 11)) }
        if a4Coop {
            targets.append((playerNode.position, Palette.cream, 7))
            targets.append((a4P2Node.position, Palette.xpCyan, 7))
        }
        for (index, dot) in a4CompassDots.enumerated() {
            if index >= targets.count { dot.isHidden = true; continue }
            let rel = vSub(targets[index].0, cameraNode.position)
            let distance = max(1, vLength(rel))
            let scaled = min(31, CGFloat(log10(Double(distance) + 1)) * 11)
            dot.position = vScale(vNorm(rel), scaled)
            dot.color = targets[index].1
            dot.size = CGSize(width: targets[index].2, height: targets[index].2)
            dot.isHidden = false
        }
    }
}

extension GameScene {
    // MARK: Armas nuevas y evoluciones
    func a4WeaponInfo(_ id: WeaponID, next: Int) -> (name: String, detail: String) {
        let evo = a4Evolved.contains(id) ? " EVOLUCIONADA." : ""
        switch id {
        case .leche:
            return ("Chorro de Leche",
                    "Cono corto que empapa y frena la horda. Daño \(14 + next * 6), alcance 190.\(evo)")
        case .campana:
            return ("Campana del Corral",
                    "Onda que aturde y aparta enemigos cerca. Daño \(12 + next * 7), radio \(105 + next * 14).\(evo)")
        case .lazo:
            return ("Lazo del Llano",
                    "Atrapa al más peligroso y lo trae a tus patas. Daño \(18 + next * 9), alcance 300.\(evo)")
        case .herradura:
            return ("Herraduras",
                    "\(1 + next / 2) herraduras que rebotan entre enemigos. Daño \(16 + next * 8).\(evo)")
        case .macana:
            return ("Macana de Caona",
                    "Arco amplio cuerpo a cuerpo con Kukú mirando. Daño \(20 + next * 10), alcance 122.\(evo)")
        case .raices:
            return ("Raíces Vivas",
                    "Raíces que agarran y dañan en zona. Daño \(10 + next * 6)/s, alcance 285.\(evo)")
        case .manzana:
            return ("Manzanas Explosivas", "Manzanas en arco que explotan y dejan lodo. Daño \(16 + next * 8).\(evo)")
        case .cuerno:
            return ("Cuerno de Cabra", "Cabezazo en cono que aparta y aturde. Daño \(18 + next * 9).\(evo)")
        case .silbato:
            return ("Silbato Pastor", "Marca enemigos y llama ovejas aliadas. Daño \(12 + next * 6).\(evo)")
        default:
            return (a4WeaponName(id), "")
        }
    }

    func a4EvolutionRecipe(_ id: WeaponID) -> PassiveID {
        switch id {
        case .picotazo, .minigun, .herradura, .cuerno: return .patas
        case .huevos, .pollitos, .rifle, .lazo, .silbato: return .suerte
        case .plumas, .tornado, .raices: return .iman
        case .cacareo, .leche, .macana, .manzana: return .corazon
        case .escopeta, .lanzahuevos, .campana: return .cascara
        }
    }

    func a4EvolutionName(_ id: WeaponID) -> String {
        switch id {
        case .escopeta: return "CAÑÓN DE MAZORCA"
        case .campana: return "CAMPANA DE GUERRA"
        case .lazo: return "LAZO DE ORO"
        case .picotazo: return "PICO DEL AMANECER"
        case .huevos: return "NIDO EXPLOSIVO"
        case .plumas: return "ALAS DE TORMENTA"
        case .cacareo: return "GRITO DE LA GRANJA"
        case .pollitos: return "EJÉRCITO POLLITO"
        case .tornado: return "HURACÁN DE PLUMAS"
        case .rifle: return "RIFLE DEL JUICIO"
        case .minigun: return "METRALLETA DE MAÍZ"
        case .lanzahuevos: return "MORTERO DEL CORRAL"
        case .leche: return "RÍO DE LECHE"
        case .herradura: return "HERRADURAS DEL DESTINO"
        case .macana: return "MACANA DEL CORAZÓN"
        case .raices: return "CEIBA DESPIERTA"
        case .manzana: return "HUERTO EXPLOSIVO"
        case .cuerno: return "CUERNO DEL TRUENO"
        case .silbato: return "SILBATO DEL AMANECER"
        }
    }

    func a4AvailableEvolution() -> LevelChoice? {
        for id in WeaponID.allCases where weaponLevel(id) >= 5
            && !a4Evolved.contains(id)
            && passiveLevel(a4EvolutionRecipe(id)) >= 2 {
            return LevelChoice(
                kind: .evolution(id), icon: weaponIcon(id),
                tag: "★ EVOLUCIÓN",
                title: a4EvolutionName(id),
                detail: "\(a4WeaponName(id)) evoluciona: +daño, cadencia y presencia. La granja lo nota.")
        }
        return nil
    }

    func a4EvoMult(_ id: WeaponID) -> Double {
        a4Evolved.contains(id) ? 1.05 : 1.0
    }

    func a4UpdateNewWeapons(dt: Double) {
        if weaponLevel(.leche) > 0 { a4UpdateMilk() }
        if weaponLevel(.campana) > 0 { a4UpdateBell() }
        if weaponLevel(.lazo) > 0 { a4UpdateLasso() }
        if weaponLevel(.herradura) > 0 { a4UpdateHorseshoe() }
        if weaponLevel(.macana) > 0 { a4UpdateMacana() }
        if weaponLevel(.raices) > 0 { a4UpdateRoots() }
        if weaponLevel(.manzana) > 0 { a5UpdateApple() }
        if weaponLevel(.cuerno) > 0 { a5UpdateHorn() }
        if weaponLevel(.silbato) > 0 { a5UpdateWhistle() }
    }

    func a4Ready(_ id: WeaponID, cooldown: Double) -> Bool {
        if (cooldowns[id] ?? 0) > 0 { return false }
        cooldowns[id] = cooldown
        return true
    }

    func a4UpdateMilk() {
        let level = weaponLevel(.leche)
        guard a4Ready(.leche, cooldown: max(0.55, 1.05 - Double(level) * 0.09)) else { return }
        let origin = a4OwnerPosition(for: .leche)
        guard let target = nearestEnemies(to: origin, maxDistance: 205, count: 1).first else {
            cooldowns[.leche] = 0.12; return
        }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.22)
        let base = atan2(target.position.y - origin.y, target.position.x - origin.x)
        sound.play("pickup", minInterval: 0.12, volume: 0.55)
        for i in 0..<(3 + level) {
            let angle = base + CGFloat(i - (2 + level) / 2) * 0.16
            let node = makeSprite(a4Icon("milk_splash", fallback: "heart"), size: 24)
            node.position = origin; node.zPosition = 64; worldNode.addChild(node)
            let shot = A4EnemyShot(node: node,
                                   velocity: CGPoint(x: cos(angle) * 330, y: sin(angle) * 330),
                                   damage: Double(14 + level * 6) * a4EvoMult(.leche))
            shot.life = 0.62; shot.trap = false
            // Reutiliza el carril de proyectiles con marca amigable en kind.
            shot.target = CGPoint(x: 99999, y: 99999)
            a4EnemyShots.append(shot)
        }
    }

    func a4UpdateBell() {
        let level = weaponLevel(.campana)
        guard a4Ready(.campana, cooldown: max(1.7, 3.1 - Double(level) * 0.26)) else { return }
        let origin = a4OwnerPosition(for: .campana)
        let radius = CGFloat(105 + level * 14) * (a4Evolved.contains(.campana) ? 1.25 : 1)
        guard !nearestEnemies(to: origin, maxDistance: radius, count: 1).isEmpty else {
            cooldowns[.campana] = 0.18; return
        }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.3)
        sound.play("horn", minInterval: 0.2, volume: 0.65)
        spawnRing(at: origin, radius: radius, color: Palette.gold,
                   duration: 0.42, lineWidth: 7, fillAlpha: 0.10)
        for enemy in enemies where !enemy.dead
            && vDist(enemy.position, origin) < radius + enemy.radius {
            if enemy.miniBoss == nil && enemy.kind != .chef {
                enemy.stunTimer = max(enemy.stunTimer, 0.55 + Double(level) * 0.12)
            }
            applyDamage(enemy, Double(12 + level * 7) * a4EvoMult(.campana),
                        knockback: vScale(vNorm(vSub(enemy.position, origin)), 190),
                        source: origin, area: true)
        }
    }

    func a4UpdateLasso() {
        let level = weaponLevel(.lazo)
        guard a4Ready(.lazo, cooldown: max(1.25, 2.2 - Double(level) * 0.18)) else { return }
        let origin = a4OwnerPosition(for: .lazo)
        guard let target = nearestEnemies(to: origin, maxDistance: 300, count: 1).first else {
            cooldowns[.lazo] = 0.15; return
        }
        a4P2AttackTimer = max(a4P2AttackTimer, 0.3)
        a4P1AttackTimer = max(a4P1AttackTimer, 0.3)
        sound.play("feather", minInterval: 0.12)
        let line = SKSpriteNode(color: Palette.lantern,
                                size: CGSize(width: max(10, vDist(origin, target.position)), height: 5))
        line.position = CGPoint(x: (origin.x + target.position.x) / 2,
                                y: (origin.y + target.position.y) / 2)
        line.zRotation = atan2(target.position.y - origin.y,
                               target.position.x - origin.x)
        line.zPosition = 63; worldNode.addChild(line)
        line.run(SKAction.sequence([SKAction.fadeOut(withDuration: 0.28),
                                    SKAction.removeFromParent()]))
        let pull = target.miniBoss == nil && target.kind != .chef
            ? vScale(vNorm(vSub(origin, target.position)), CGFloat(120 + level * 22))
            : .zero
        target.knockback = vAdd(target.knockback, pull)
        target.slowTimer = max(target.slowTimer, 0.8)
        applyDamage(target, Double(18 + level * 9) * a4EvoMult(.lazo),
                    source: origin)
    }

    func a4UpdateHorseshoe() {
        let level = weaponLevel(.herradura)
        guard a4Ready(.herradura, cooldown: max(0.85, 1.55 - Double(level) * 0.13)) else { return }
        let origin = a4OwnerPosition(for: .herradura)
        let targets = nearestEnemies(to: origin, maxDistance: 285, count: 1 + level / 2)
        guard !targets.isEmpty else { cooldowns[.herradura] = 0.14; return }
        a4P2AttackTimer = max(a4P2AttackTimer, 0.25)
        sound.play("toc", minInterval: 0.12)
        for target in targets {
            var current: Enemy? = target
            var from = origin
            var damage = Double(16 + level * 8) * a4EvoMult(.herradura)
            for _ in 0..<(2 + level / 2) {
                guard let enemy = current else { break }
                let shoe = makeSprite(a4Icon("weapon_horseshoe", fallback: "shield"), size: 28)
                shoe.position = from; shoe.zPosition = 65; worldNode.addChild(shoe)
                let destination = enemy.position
                shoe.run(SKAction.sequence([
                    SKAction.group([
                        SKAction.move(to: destination, duration: 0.16),
                        SKAction.rotate(byAngle: 6, duration: 0.16)
                    ]),
                    SKAction.removeFromParent()
                ]))
                applyDamage(enemy, damage, source: origin)
                from = enemy.position
                damage *= 0.78
                current = nearestEnemies(to: from, maxDistance: 175, count: 2)
                    .first(where: { $0.id != enemy.id })
            }
        }
    }

    func a4UpdateMacana() {
        let level = weaponLevel(.macana)
        guard a4Ready(.macana, cooldown: max(0.48, 0.82 - Double(level) * 0.06)) else { return }
        let origin = a4OwnerPosition(for: .macana)
        let targets = nearestEnemies(to: origin, maxDistance: 132, count: 2 + level)
        guard !targets.isEmpty else { cooldowns[.macana] = 0.08; return }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.28)
        a4P2AttackTimer = max(a4P2AttackTimer, 0.28)
        sound.play("tump", minInterval: 0.1)
        let slash = fxSprite(slashTexture(), width: 130, height: 130, color: Palette.green)
        slash.position = origin; slash.zPosition = 66
        slash.zRotation = randF(0, CGFloat.pi * 2)
        worldNode.addChild(slash)
        slash.run(SKAction.sequence([
            SKAction.group([SKAction.rotate(byAngle: -2.2, duration: 0.2),
                            SKAction.fadeOut(withDuration: 0.22)]),
            SKAction.removeFromParent()
        ]))
        for target in targets {
            applyDamage(target, Double(20 + level * 10) * a4EvoMult(.macana),
                        knockback: vScale(vNorm(vSub(target.position, origin)), 130),
                        source: origin)
        }
    }

    func a4UpdateRoots() {
        let level = weaponLevel(.raices)
        guard a4Ready(.raices, cooldown: max(1.8, 3.0 - Double(level) * 0.22)) else { return }
        let origin = a4OwnerPosition(for: .raices)
        guard let target = nearestEnemies(to: origin, maxDistance: 300, count: 1).first else {
            cooldowns[.raices] = 0.18; return
        }
        a4AddZone(center: target.position, radius: CGFloat(72 + level * 10),
                  dps: Double(10 + level * 6) * a4EvoMult(.raices),
                  life: 2.6, kind: "roots")
        sound.play("tump", minInterval: 0.15, volume: 0.7)
    }

    func a4AddZone(center: CGPoint, radius: CGFloat, dps: Double,
                   life: Double, kind: String) {
        let node = fxSprite(softDiscTexture(), width: radius * 2, height: radius * 2,
                            color: kind == "roots" ? Palette.green : Palette.lantern,
                            alpha: 0.28)
        node.position = center; node.zPosition = 18
        worldNode.addChild(node)
        if kind == "roots" {
            let root = makeSprite(a4Icon("weapon_roots", fallback: "tree"),
                                  size: radius * 1.25)
            root.position = center; root.zPosition = 19
            worldNode.addChild(root)
            root.run(SKAction.sequence([
                SKAction.wait(forDuration: life),
                SKAction.fadeOut(withDuration: 0.3),
                SKAction.removeFromParent()
            ]))
        }
        a4Zones.append(A4Zone(node: node, radius: radius, dps: dps,
                              life: life, kind: kind))
        if a4Zones.count > 10 {
            let old = a4Zones.removeFirst()
            old.node.removeFromParent()
        }
    }

    func a4UpdateZones(dt: Double) {
        var anyDead = false
        for zone in a4Zones where !zone.dead {
            zone.life -= dt; zone.tick -= dt
            if zone.life <= 0 {
                zone.dead = true; anyDead = true
                zone.node.removeFromParent(); continue
            }
            if zone.tick <= 0 {
                zone.tick = 0.25
                for enemy in enemies where !enemy.dead
                    && vDistSq(enemy.position, zone.node.position)
                        < (zone.radius + enemy.radius) * (zone.radius + enemy.radius) {
                    if zone.kind == "roots" {
                        enemy.slowTimer = max(enemy.slowTimer, 0.45)
                        if enemy.miniBoss == nil && enemy.kind != .chef {
                            enemy.rootTimer = max(enemy.rootTimer, 0.18)
                        }
                    }
                    applyDamage(enemy, zone.damagePerSecond * 0.25, canCrit: false,
                                numbers: .never, source: zone.node.position, area: true)
                }
            }
        }
        if anyDead { a4Zones.removeAll { $0.dead } }
    }

    // MARK: Enemigos ranged
    func a4AssignRanged(_ enemy: Enemy, isBoss: Bool, spec: MiniBossSpec?) {
        guard !isBoss, spec == nil, !enemy.elite else { return }
        let minute = currentMinute
        let chanceByKind: Double
        switch enemy.kind {
        case .rat: chanceByKind = minute >= 2 ? 0.18 : 0
        case .fox: chanceByKind = minute >= 3 ? 0.22 : 0
        case .bat: chanceByKind = minute >= 4 ? 0.20 : 0
        case .raccoon: chanceByKind = minute >= 5 ? 0.18 : 0
        case .chef: chanceByKind = 0
        }
        let cap = a4Coop ? 7 : 5
        let current = enemies.filter { $0.ranged && !$0.dead }.count
        if current < cap && chance(chanceByKind) {
            enemy.ranged = true
            enemy.rangedCooldown = Double.random(in: 1.6...3.2)
            enemy.speed *= 0.88
            let badge = makeLabel("◎", size: 15, color: Palette.lantern)
            place(badge, at: CGPoint(x: 0, y: enemy.radius + 24))
            badge.zPosition = 5
            enemy.node.addChild(badge)
        }
    }

    func a4RangedBehavior(_ enemy: Enemy, dt: Double,
                          direction: inout CGPoint, distance: CGFloat,
                          target: CGPoint) -> CGFloat? {
        guard enemy.ranged, !enemy.dead else { return nil }
        let onScreen = nearScreen(enemy.position, margin: -20)
        if enemy.rangedTelegraph > 0 {
            enemy.rangedTelegraph -= dt
            enemy.attackAnimTimer = max(enemy.attackAnimTimer, 0.08)
            if enemy.rangedTelegraph <= 0 {
                a4FireRanged(enemy, target: enemy.rangedAim)
                enemy.rangedMark?.removeFromParent()
                enemy.rangedMark = nil
                enemy.rangedCooldown = Double.random(in: 3.6...4.6)
            }
            return 0
        }
        enemy.rangedCooldown -= dt
        if onScreen && distance > 150 && distance < 330 && enemy.rangedCooldown <= 0 {
            // Telégrafo visible y dirección bloqueada: esquivable andando.
            enemy.rangedTelegraph = enemy.kind == .fox ? 0.62 : 0.55
            enemy.rangedAim = target
            let mark = SKSpriteNode(color: Palette.red.withAlphaComponent(0.55),
                                    size: CGSize(width: max(30, distance), height: 4))
            mark.position = CGPoint(x: (enemy.position.x + target.x) / 2,
                                    y: (enemy.position.y + target.y) / 2)
            mark.zRotation = atan2(target.y - enemy.position.y,
                                   target.x - enemy.position.x)
            mark.zPosition = 57
            worldNode.addChild(mark)
            enemy.rangedMark = mark
            return 0
        }
        if distance < 205 {
            direction = vScale(direction, -1) // mantiene distancia
            return enemy.speed * 0.82
        }
        if distance < 300 {
            let side = CGPoint(x: -direction.y, y: direction.x)
            direction = vNorm(vAdd(vScale(direction, 0.25),
                                   vScale(side, enemy.id % 2 == 0 ? 0.75 : -0.75)))
            return enemy.speed * 0.62
        }
        return nil
    }

    func a4FireRanged(_ enemy: Enemy, target: CGPoint) {
        guard nearScreen(enemy.position, margin: 10) else { return }
        enemy.attackAnimTimer = 0.32
        let direction = vNorm(vSub(target, enemy.position))
        let icon: String
        let speed: CGFloat
        let damage: Double
        switch enemy.kind {
        case .fox:
            icon = "bullet"; speed = 430; damage = 13
            sound.play("rifle", minInterval: 0.15, volume: 0.65)
        case .rat:
            icon = a4Icon("slingshot_stone", fallback: "rock"); speed = 300; damage = 9
            sound.play("toc", minInterval: 0.15, volume: 0.6)
        case .bat:
            icon = a4Icon("spit", fallback: "egg"); speed = 285; damage = 11
            sound.play("egg", minInterval: 0.15, volume: 0.55)
        case .raccoon:
            icon = a4Icon("trap", fallback: "bomb"); speed = 0; damage = 15
            sound.play("granada", minInterval: 0.15, volume: 0.65)
        case .chef:
            return
        }
        let node = makeSprite(icon, size: enemy.kind == .raccoon ? 34 : 22)
        node.position = enemy.position; node.zPosition = 68
        node.zRotation = atan2(direction.y, direction.x)
        worldNode.addChild(node)
        let scaledDamage = damage * (1 + Double(currentMinute) * 0.055)
            * (isBloodRun ? 1.18 : 1)
        let shot = A4EnemyShot(node: node,
                               velocity: vScale(direction, speed),
                               damage: scaledDamage)
        if enemy.kind == .raccoon {
            shot.trap = true; shot.start = enemy.position; shot.target = target
            shot.flight = 0.85; shot.life = 0.85
        }
        a4EnemyShots.append(shot)
        if a4EnemyShots.count > 24 {
            let old = a4EnemyShots.removeFirst()
            old.node.removeFromParent()
        }
    }

    func a4UpdateEnemyShots(dt: Double) {
        var anyDead = false
        for shot in a4EnemyShots where !shot.dead {
            shot.age += dt
            let friendly = shot.target.x > 90000
            if shot.trap && !friendly {
                let t = CGFloat(clampD(shot.age / shot.flight, 0, 1))
                shot.node.position = CGPoint(
                    x: shot.start.x + (shot.target.x - shot.start.x) * t,
                    y: shot.start.y + (shot.target.y - shot.start.y) * t
                        + sin(t * CGFloat.pi) * 90)
                shot.node.zRotation += CGFloat(dt) * 7
                if t >= 1 {
                    shot.dead = true; anyDead = true
                    a4AddZone(center: shot.target, radius: 62, dps: 0,
                              life: 0.45, kind: "trap")
                    // La trampa pega a jugadores en el círculo, con aviso previo.
                    if !a4P1Down && vDist(playerNode.position, shot.target) < 72 {
                        hurtPlayer(shot.damage)
                    }
                    if a4Coop && !a4P2Down && vDist(a4P2Node.position, shot.target) < 72 {
                        a4HurtP2(shot.damage)
                    }
                    spawnRing(at: shot.target, radius: 68, color: Palette.red,
                              duration: 0.35, lineWidth: 6, fillAlpha: 0.14)
                    shot.node.removeFromParent()
                }
                continue
            }
            shot.node.position = vAdd(shot.node.position,
                                      vScale(shot.velocity, CGFloat(dt)))
            if friendly {
                // Chorro de leche amigable.
                for enemy in enemies where !enemy.dead {
                    let reach = enemy.radius + 15
                    if vDistSq(enemy.position, shot.node.position) < reach * reach {
                        enemy.slowTimer = max(enemy.slowTimer, 1.4)
                        applyDamage(enemy, shot.damage,
                                    knockback: vScale(vNorm(shot.velocity), 80),
                                    source: a4OwnerPosition(for: .leche))
                        shot.dead = true; anyDead = true
                        shot.node.removeFromParent()
                        break
                    }
                }
            } else {
                if !a4P1Down && vDistSq(shot.node.position, playerNode.position) < 22 * 22 {
                    hurtPlayer(shot.damage)
                    shot.dead = true; anyDead = true; shot.node.removeFromParent()
                } else if a4Coop && !a4P2Down
                    && vDistSq(shot.node.position, a4P2Node.position) < 22 * 22 {
                    a4HurtP2(shot.damage)
                    shot.dead = true; anyDead = true; shot.node.removeFromParent()
                } else if isInsideSolid(shot.node.position, padding: 2) {
                    shot.dead = true; anyDead = true; shot.node.removeFromParent()
                }
            }
            if !shot.dead && shot.age >= shot.life {
                shot.dead = true; anyDead = true; shot.node.removeFromParent()
            }
        }
        if anyDead { a4EnemyShots.removeAll { $0.dead } }
    }

    // MARK: Eventos de granja
    func a4UpdateEvents() {
        if smokeMode { return }
        func once(_ key: String, at time: Double, _ body: () -> Void) {
            if elapsed >= time && !a4EventDone.contains(key) {
                a4EventDone.insert(key); body()
            }
        }
        once("storm", at: 100) {
            a4StormUntil = elapsed + 18
            showBanner("¡TORMENTA!", sub: "Los rayos avisan. No te quedes en el círculo",
                       color: Palette.xpCyan)
            sound.play("horn", minInterval: 0, volume: 0.7)
        }
        if elapsed < a4StormUntil && Int(elapsed * 2) != Int((elapsed - 0.016) * 2)
            && chance(0.55) {
            let center = a4NearestPlayerPosition(to: cameraNode.position)
            let point = CGPoint(x: center.x + randF(-260, 260),
                                y: center.y + randF(-320, 320))
            let mark = fxSprite(ringTexture(), width: 150, height: 150,
                                color: Palette.xpCyan, alpha: 0.8)
            mark.position = point; mark.zPosition = 56; worldNode.addChild(mark)
            mark.run(SKAction.sequence([
                SKAction.wait(forDuration: 0.75),
                SKAction.run { [weak self] in
                    guard let self = self else { return }
                    self.a4AreaDamage(center: point, radius: 75, damage: 70,
                                      knock: 180, source: point)
                    if !self.a4P1Down && vDist(self.playerNode.position, point) < 72 {
                        self.hurtPlayer(16)
                    }
                    if self.a4Coop && !self.a4P2Down
                        && vDist(self.a4P2Node.position, point) < 72 {
                        self.a4HurtP2(16)
                    }
                    self.spawnRing(at: point, radius: 82, color: Palette.xpCyan,
                                   duration: 0.3, lineWidth: 8, fillAlpha: 0.18)
                    self.sound.play("explosion", minInterval: 0.1, volume: 0.7)
                },
                SKAction.removeFromParent()
            ]))
        }
        once("fire", at: 245) {
            let center = a4NearestPlayerPosition(to: cameraNode.position)
            a4FirePoint = CGPoint(x: center.x + randF(-180, 180),
                                  y: center.y + randF(220, 320))
            a4FireProgress = 0
            showBanner("¡GALLINERO EN LLAMAS!",
                       sub: "Sigue la brújula y quédate cerca para apagarlo",
                       color: Palette.lantern)
            sound.play("horn", minInterval: 0)
        }
        if let fire = a4FirePoint {
            if Int(elapsed * 3) != Int((elapsed - 0.016) * 3) {
                spawnSmoke(at: fire, big: true)
                let flame = makeSprite("star", size: randF(38, 58))
                flame.position = CGPoint(x: fire.x + randF(-35, 35),
                                         y: fire.y + randF(-10, 45))
                flame.color = Palette.lantern; flame.colorBlendFactor = 0.65
                flame.zPosition = 62; worldNode.addChild(flame)
                flame.run(SKAction.sequence([
                    SKAction.group([SKAction.moveBy(x: 0, y: 42, duration: 0.5),
                                    SKAction.fadeOut(withDuration: 0.5)]),
                    SKAction.removeFromParent()
                ]))
            }
            let near = a4AlivePlayerPositions().contains { vDist($0, fire) < 105 }
            if near {
                a4FireProgress += 0.016
                if a4FireProgress >= 5 {
                    a4FirePoint = nil
                    dropPickup(.heart, at: fire)
                    dropPickup(.magnet, at: vAdd(fire, CGPoint(x: 52, y: 0)))
                    gainXP(18)
                    showBanner("¡FUEGO APAGADO!", sub: "La granja respira. Premio ganado",
                               color: Palette.green)
                    sound.play("cofre", minInterval: 0)
                }
            }
        }
        once("fullmoon", at: 305) {
            a4FullMoonUntil = elapsed + 35
            showBanner("¡LUNA LLENA!", sub: "Todo corre. El maíz vale más",
                       color: Palette.cream)
            sound.play("horn", minInterval: 0, volume: 0.8)
        }
        once("bulls", at: 365) {
            showBanner("¡ESTAMPIDA DE TOROS!", sub: "Carriles marcados: sal de en medio",
                       color: Palette.lantern)
            sound.play("horn", minInterval: 0); shake(8)
            let center = a4CameraTarget()
            let horizontal = chance(0.5)
            for lane in -2...2 {
                let start = horizontal
                    ? CGPoint(x: center.x - size.width / 2 - 160,
                              y: center.y + CGFloat(lane) * 105)
                    : CGPoint(x: center.x + CGFloat(lane) * 82,
                              y: center.y + size.height / 2 + 160)
                let direction = horizontal ? CGPoint(x: 1, y: 0) : CGPoint(x: 0, y: -1)
                let mark = SKSpriteNode(color: Palette.red.withAlphaComponent(0.28),
                                        size: horizontal
                                            ? CGSize(width: size.width + 320, height: 62)
                                            : CGSize(width: 62, height: size.height + 320))
                mark.position = horizontal
                    ? CGPoint(x: center.x, y: start.y)
                    : CGPoint(x: start.x, y: center.y)
                mark.zPosition = 15; worldNode.addChild(mark)
                mark.run(SKAction.sequence([
                    SKAction.wait(forDuration: 1.15),
                    SKAction.fadeOut(withDuration: 0.25),
                    SKAction.removeFromParent()
                ]))
                let bull = makeSprite("cow1", width: 102, height: 82)
                bull.position = start; bull.zPosition = 67
                bull.color = Palette.wood; bull.colorBlendFactor = 0.35
                worldNode.addChild(bull)
                bull.run(SKAction.sequence([
                    SKAction.wait(forDuration: 1.15),
                    SKAction.move(by: CGVector(
                        dx: direction.x * (size.width + 420),
                        dy: direction.y * (size.height + 420)), duration: 1.25),
                    SKAction.removeFromParent()
                ]))
                run(SKAction.sequence([
                    SKAction.wait(forDuration: 1.35),
                    SKAction.run { [weak self] in
                        guard let self = self else { return }
                        for step in 0..<10 {
                            let point = vAdd(start, vScale(direction, CGFloat(step) * 95))
                            self.a4AreaDamage(center: point, radius: 58, damage: 85,
                                              knock: 320, source: point)
                            if !self.a4P1Down && vDist(self.playerNode.position, point) < 58 {
                                self.hurtPlayer(20)
                            }
                            if self.a4Coop && !self.a4P2Down
                                && vDist(self.a4P2Node.position, point) < 58 {
                                self.a4HurtP2(20)
                            }
                        }
                    }
                ]))
            }
        }
    }
}

extension GameScene {
    // MARK: Smoke Alpha 4 (CI obligatorio)
    func a4SmokeExercise() {
        a4SmokeUnlockOverride = true
        var ok = true
        var log: [String] = []

        // Menús/selección P1/P2 y cada personaje.
        a4Coop = true; a4SelectPlayer = 1
        a4ShowCharacterSelect()
        for character in CharacterID.allCases {
            _ = a4Activate("a4Char-\(character.rawValue)")
        }
        let selectOK = a4ShowingSelect && buttons.count >= 8
        ok = ok && selectOK; log.append("select=\(selectOK)")

        // Solo con cada personaje: arranca, especial llena y se usa.
        a4Coop = false
        for character in CharacterID.allCases {
            a4P1Character = character
            startGame(); smokeCleanField(); elapsed = 200
            let dummy = spawnEnemy(kind: .rat,
                                   at: CGPoint(x: playerNode.position.x + 150,
                                               y: playerNode.position.y))
            dummy.hp = 99999; dummy.maxHP = 99999
            a4P1Special = 100
            a4UseSpecial(player: 1)
            let framesOK = animFrames(character.prefix).count == 14
            ok = ok && framesOK && a4P1Special == 0 && state == .playing
            log.append("\(character.rawValue)=\(framesOK)")
        }

        // Alpha 4.1: ciclo de 12 poses distintas, idle/ataque separados y
        // sin bounce que haga brincar a los terrestres.
        var animOK = true
        for prefix in ["chicken", "cow", "horse", "caona", "fox", "rat", "raccoon", "bat", "chef"] {
            let indices = Set((0..<12).map { cycleFrame(Double($0) / 12.0) })
            animOK = animOK && indices.count == 12 && animFrames(prefix).count == 14
        }
        animOK = animOK && cycleFrame(0.999) == 11
        ok = ok && animOK; log.append("anim41=\(animOK)")

        // Armas exclusivas/nuevas + evolución.
        a4P1Character = .vaca; a4Coop = false
        startGame(); smokeCleanField(); elapsed = 200
        weapons = [.campana: 5, .leche: 3]
        passives = [.cascara: 2]
        let evo = a4AvailableEvolution()
        if let evo = evo { applyChoice(evo) }
        let evoOK = evo != nil && a4Evolved.contains(.campana)
        ok = ok && evoOK; log.append("evo=\(evoOK)")
        let dummy2 = spawnEnemy(kind: .fox,
                                at: CGPoint(x: playerNode.position.x + 140,
                                            y: playerNode.position.y))
        dummy2.hp = 99999; dummy2.maxHP = 99999
        cooldowns = [:]
        a4UpdateNewWeapons(dt: 0.016)
        let weaponsOK = dummy2.hp < 99999 || !a4EnemyShots.isEmpty
        ok = ok && weaponsOK; log.append("weapons=\(weaponsOK)")

        // Ranged: telégrafo en pantalla y proyectil esquivable.
        smokeCleanField(); elapsed = 260
        let fox = spawnEnemy(kind: .fox,
                             at: CGPoint(x: playerNode.position.x + 150,
                                         y: playerNode.position.y + 170))
        fox.hp = 99999; fox.maxHP = 99999; fox.ranged = true
        fox.rangedCooldown = 0
        var sawTelegraph = false
        for _ in 0..<90 {
            updateEnemies(dt: 0.016)
            if fox.rangedTelegraph > 0 { sawTelegraph = true }
            a4UpdateEnemyShots(dt: 0.016)
        }
        let rangedOK = sawTelegraph
        ok = ok && rangedOK; log.append("ranged=\(rangedOK) shots=\(a4EnemyShots.count)")

        // Eventos + brújula.
        smokeCleanField(); state = .playing; worldNode.isPaused = false
        smokeMode = false
        a4EventDone = []
        elapsed = 101; a4UpdateEvents()
        elapsed = 246; a4UpdateEvents()
        elapsed = 306; a4UpdateEvents()
        elapsed = 366; a4UpdateEvents()
        a4RefreshHUD(dt: 0.016)
        smokeMode = true
        let eventsOK = a4EventDone.count == 4 && !a4Compass.isHidden
        ok = ok && eventsOK; log.append("events=\(a4EventDone.count) compass=\(!a4Compass.isHidden)")

        // Co-op: selección, dos joysticks lógicos, down/revive, pausa/exit.
        a4Coop = true; a4P1Character = .pollo; a4P2Character = .caballo
        startGame(); smokeCleanField(); elapsed = 200
        a4P2Move = CGPoint(x: -0.8, y: 0.2)
        let p2Before = a4P2Node.position
        a4UpdateP2(dt: 0.25)
        let p2Moved = vDist(p2Before, a4P2Node.position) > 5
        a4P2Node.position = CGPoint(x: playerNode.position.x + 40,
                                    y: playerNode.position.y)
        a4PlayerDown(2)
        for _ in 0..<24 { a4UpdateDownRevive(dt: 0.15) }
        let reviveOK = !a4P2Down && a4P2HP > 0
        showPause()
        let pauseOK = state == .paused
        _ = a4Activate("a4Special1")
        clearOverlay(); worldNode.isPaused = false; state = .playing
        let coopOK = p2Moved && reviveOK && pauseOK
        ok = ok && coopOK; log.append("coop=\(coopOK) p2move=\(p2Moved) revive=\(reviveOK)")

        // Luna + desbloqueo Caona sin tocar save real en smoke:
        // override ya está activo; se verifica configuración, no persistencia.
        selectedMode = .bloodMoon
        a4Coop = false; a4P1Character = .caona
        startGame(); smokeCleanField()
        let lunaOK = isBloodRun && a4IsUnlocked(.caona)
            && a4KukuNode.parent != nil
        ok = ok && lunaOK; log.append("lunaCaona=\(lunaOK)")
        selectedMode = .normal
        a4Coop = false; a4P1Character = .pollo; a4P2Character = .pollo
        a4SmokeUnlockOverride = false
        print("CLUCK_A4_\(ok ? "ok" : "FALLO") \(log.joined(separator: " "))")
        print("SMOKE-APP: A4 \(ok ? "ok" : "FALLO") \(log.joined(separator: " "))")
    }
}
