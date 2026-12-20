import SpriteKit
import UIKit

// MARK: - Alpha 4: roster híbrido, co-op, evoluciones,
// enemigos ranged, eventos y brújula. El motor Alpha 3.1 sigue mandando
// en horda/balance/rendimiento; esto se conecta por hooks explícitos.

enum CharacterID: String, CaseIterable {
    case pollo, vaca, caballo, caona, cerdo, cabra, perro, sapo, oveja, nutria, pinguino
    var name: String {
        switch self {
        case .pollo: return "POLLO"
        case .vaca: return "VACA"
        case .caballo: return "CABALLO"
        case .caona: return "CAONA"
        case .cerdo: return "CERDO"
        case .cabra: return "CABRA"
        case .perro: return "PERRO PASTOR"
        case .sapo: return "SAPO CONCHO"
        case .oveja: return "OVEJA ELÉCTRICA"
        case .pinguino: return "PINGÜINO"
        case .nutria: return "NUTRIA"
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
        case .sapo: return "Voz del charco"
        case .oveja: return "Tormenta de lana"
        case .pinguino: return "El errante del hielo"
        case .nutria: return "Guardiana del río"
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
        case .sapo: return "sapo"
        case .oveja: return "oveja"
        case .pinguino: return "pinguino"
        case .nutria: return "nutria"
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
        case .sapo: return "portrait_sapo"
        case .oveja: return "portrait_oveja"
        case .pinguino: return "portrait_pinguino"
        case .nutria: return "portrait_nutria"
        }
    }
    var baseHP: Double {
        switch self {
        case .pollo: return 100
        case .vaca: return 145
        case .caballo: return 88
        case .caona: return 104
        case .cerdo: return 122
        case .cabra: return 94
        case .perro: return 102
        case .sapo: return 118
        case .oveja: return 102
        case .pinguino: return 110
        case .nutria: return 110
        }
    }
    var baseSpeed: CGFloat {
        switch self {
        case .pollo: return 228
        case .vaca: return 196
        case .caballo: return 258
        case .caona: return 238
        case .cerdo: return 206
        case .cabra: return 248
        case .perro: return 240
        case .sapo: return 222
        case .oveja: return 240
        case .pinguino: return 232
        case .nutria: return 246
        }
    }
    var armor: Double { self == .vaca ? 2.0 : (self == .cerdo ? 2.0 : ((self == .caona || self == .sapo || self == .pinguino) ? 1.0 : 0)) }
    var displaySize: CGFloat {
        switch self {
        case .pollo: return 64
        case .vaca: return 72
        case .caballo: return 70
        case .caona: return 68
        case .cerdo: return 66
        case .cabra: return 64
        case .perro: return 65
        case .sapo: return 67
        case .oveja: return 64
        case .pinguino: return 66
        case .nutria: return 66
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
        case .sapo: return .lengua
        case .oveja: return .chispa
        case .pinguino: return .hielo
        case .nutria: return .agua
        }
    }
    var innate: String {
        switch self {
        case .pollo: return "Suerte del corral"
        case .vaca: return "Cuero duro · -2 daño"
        case .caballo: return "Patas de viento"
        case .caona: return "Macana y raíces de la Ceiba"
        case .cerdo: return "Suerte y lodo"
        case .cabra: return "Salta cercas"
        case .perro: return "Marca presas"
        case .sapo: return "Piel dura · -1 daño"
        case .oveja: return "Lana con chispas"
        case .pinguino: return "Bufanda roja · -1 daño"
        case .nutria: return "Empapa y frena la horda"
        }
    }
    var unlockText: String {
        switch self {
        case .pollo: return "Disponible"
        case .vaca: return "Disponible"
        case .caballo: return "Sobrevive 15:00"
        case .caona: return "Gana en Luna Roja"
        case .cerdo: return "Gana una partida (30:00)"
        case .cabra: return "Sobrevive 10:00"
        case .perro: return "Derrota 900 enemigos"
        case .sapo: return "Derrota 1.800 enemigos"
        case .oveja: return "Sobrevive 20:00"
        case .pinguino: return "Sobrevive 25:00"
        case .nutria: return "Derrota 2.700 enemigos"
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
        case .sapo:
            return [.lengua, .charco, .plumas, .cacareo, .tornado, .lanzahuevos]
        case .oveja:
            return [.chispa, .bobina, .plumas, .cacareo, .pollitos, .minigun]
        case .pinguino:
            return [.hielo, .nieve, .plumas, .cacareo, .tornado, .minigun]
        case .nutria:
            return [.agua, .lanza, .plumas, .cacareo, .tornado, .rifle]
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
    var hostile = true        // false = chorro amigable (leche/agua)
    var slow: Double = 1.4    // freno al impactar (proyectil amigable)
    var knock: CGFloat = 80   // empuje al impactar (proyectil amigable)
    var sourceWeapon: WeaponID = .leche
    var spin: CGFloat = 0     // cuchillo del Chef/Carnicero girando
    var target = CGPoint.zero
    var start = CGPoint.zero
    var flight: Double = 0.8
    var pierce = 0                // enemigos extra que atraviesa (hielo)
    var hitIDs: Set<Int> = []
    var splash: CGFloat = 0       // radio de salpicadura al impactar (nieve)
    var stun: Double = 0          // congelado breve (hielo evolucionado)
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
        // Migración 5.1 (una vez): quien ya cumplía las puertas de la
        // partida de 10 min conserva su personaje; las puertas nuevas
        // son de 30 min y no re-bloquean a nadie.
        if !defaults.bool(forKey: "cluck.a51.unlockMigration") {
            defaults.set(true, forKey: "cluck.a51.unlockMigration")
            let n = loadRecords(.normal), b = loadRecords(.bloodMoon)
            let t = max(n.time, b.time), k = max(n.kills, b.kills)
            if t >= 240 { defaults.set(true, forKey: "cluck.unlock.cabra") }
            if t >= 360 { defaults.set(true, forKey: "cluck.unlock.caballo") }
            if t >= 480 { defaults.set(true, forKey: "cluck.unlock.oveja") }
            if k >= 300 { defaults.set(true, forKey: "cluck.unlock.perro") }
            if k >= 600 { defaults.set(true, forKey: "cluck.unlock.sapo") }
            if defaults.bool(forKey: "cluck.unlock.\(character.rawValue)") {
                return true
            }
        }
        // Migración Alpha 3.1: el progreso viejo cuenta, nunca se bloquea todo.
        let normal = loadRecords(.normal)
        let blood = loadRecords(.bloodMoon)
        switch character {
        case .vaca:
            return normal.kills > 0 || blood.kills > 0 || normal.victories > 0
        case .caballo:
            return normal.time >= 900 || blood.time >= 900
        case .caona:
            return blood.victories > 0
        case .cerdo:
            return normal.victories > 0 || blood.victories > 0
        case .cabra:
            return normal.time >= 600 || blood.time >= 600
        case .perro:
            return normal.kills >= 900 || blood.kills >= 900
        case .sapo:
            return normal.kills >= 1800 || blood.kills >= 1800
        case .oveja:
            return normal.time >= 1200 || blood.time >= 1200
        case .pinguino:
            return normal.time >= 1500 || blood.time >= 1500
        case .nutria:
            return normal.kills >= 2700 || blood.kills >= 2700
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
        let title = makeLabel("ELIGE TU DEFENSOR", size: 30, color: Palette.gold, maxWidth: w - 36)
        place(title, at: CGPoint(x: 0, y: top - 28)); title.zPosition = 2
        overlayNode.addChild(title)
        let sub = makeLabel(selectedMode == .bloodMoon
                            ? "LUNA DE SANGRE · puntos x2,5"
                            : "Noche normal · 30 min · final 30:00",
                            size: 15, color: Palette.cream, font: Fonts.demi,
                            maxWidth: w - 36)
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
                                     fontSize: character.name.count > 11 ? 11 : 14)
                tab.position = CGPoint(x: player == 1 ? -modeW / 2 - 4 : modeW / 2 + 4,
                                       y: top - 136)
                tab.zPosition = 3
                overlayNode.addChild(tab)
            }
        }

        let bottom = -h / 2 + max(safeBottom, 14)
        let gridTop = top - (a4Coop ? 178 : 132)
        let cardW = min(118, (w - 36) / 3)
        // 10 defensores: 4 filas que caben entre la cabecera y los
        // botones de abajo, sin tapar VOLVER / A DEFENDER.
        let rows = CGFloat((CharacterID.allCases.count + 2) / 3)
        let gridBottom = bottom + 70
        let cardH = min(190, max(76,
            (gridTop - gridBottom - (rows - 1) * 10) / rows))
        let selected = a4SelectPlayer == 1 ? a4P1Character : a4P2Character
        for (index, character) in CharacterID.allCases.enumerated() {
            let col = index % 3, row = index / 3
            // Ultima fila incompleta (1 o 2 cartas): centrada.
            let lastRowCount = CharacterID.allCases.count % 3
            let rowOffset = (row == Int(rows) - 1 && lastRowCount != 0)
                ? CGFloat(3 - lastRowCount) * (cardW + 8) / 2 : 0
            let x = CGFloat(col - 1) * (cardW + 8) + rowOffset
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
            if portrait.size.width > cardW - 14 {
                let scale = (cardW - 14) / portrait.size.width
                portrait.size = CGSize(width: portrait.size.width * scale,
                                       height: portrait.size.height * scale)
            }
            portrait.position = CGPoint(x: x, y: y + cardH * 0.24)
            portrait.zPosition = 2
            if !unlocked {
                portrait.color = SKColor.black
                portrait.colorBlendFactor = 0.72
                portrait.alpha = 0.72
            }
            overlayNode.addChild(portrait)
            if character == .caona && unlocked {
                // Kukú solo como portrait/lore en la carta de Caona:
                // no existe en partida, no recoge ni ataca.
                let kukuPortrait = makeSprite("kuku1", size: 34)
                kukuPortrait.name = "kuku-portrait-lore"
                kukuPortrait.position = CGPoint(x: x + cardW * 0.30, y: y + cardH * 0.10)
                kukuPortrait.zPosition = 3
                overlayNode.addChild(kukuPortrait)
            }
            let name = makeLabel(unlocked ? character.name : "???",
                                 size: character.name.count > 11 ? 11 : 15,
                                 color: unlocked ? Palette.cream : Palette.dimText,
                                 maxWidth: cardW - 12)
            place(name, at: CGPoint(x: x, y: y - cardH * 0.035)); name.zPosition = 3
            overlayNode.addChild(name)
            let detailText: String
            if unlocked {
                detailText = "Vida \(Int(character.baseHP)) · Vel \(Int(character.baseSpeed))\n\(a4WeaponName(character.startingWeapon))"
            } else {
                detailText = "🔒 \(character.unlockText)"
            }
            let detail = makeTextBlock(detailText,
                                       size: cardH < 140 ? 12.5 : 14.5,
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

        let back = makeButton(id: "a4Back", text: "VOLVER", width: 118, height: 52,
                              fill: Palette.buttonDark, fontSize: 15)
        let startW = min(230, w - 170)
        let groupW = 118 + 10 + startW
        back.position = CGPoint(x: -groupW / 2 + 59, y: bottom + 34); back.zPosition = 5
        overlayNode.addChild(back)
        let start = makeButton(id: "a4Start",
                               text: a4Coop ? "¡A DEFENDER! 2P" : "¡A DEFENDER!",
                               width: startW, height: 58,
                               fill: Palette.buttonGreen, fontSize: 18)
        start.position = CGPoint(x: groupW / 2 - startW / 2, y: bottom + 34); start.zPosition = 5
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
        case .lengua: return "Lengua del Charco"
        case .charco: return "Charco Venenoso"
        case .chispa: return "Chispa de Lana"
        case .bobina: return "Bobina del Corral"
        case .hielo: return "Cañón de Hielo"
        case .nieve: return "Lanzabolas de Nieve"
        case .agua: return "Cañón de Agua"
        case .lanza: return "Lanza de Pesca"
        }
    }

    // MARK: Preparación de jugadores / HUD Alpha 4
    func a4PreparePlayers() {
        a4P2Node.removeFromParent()
        a4P2Node = SKNode()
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
        // Caona juega sola, sin mascota/compañero: macana + raíces.
        a4BuildHUD()
    }

    func a4BuildHUD() {
        a4Compass.removeFromParent()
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

        if a4Coop {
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
        a4Compass.position = CGPoint(x: w / 2 - 52, y: top - 132)
        if a4Coop {
            let barW = min(126, w * 0.32)
            setBar(a4P2HPBack, a4P2HPFill, x: -w / 2 + 15, y: top - 58, width: barW)
            place(a4P2HPLabel, at: CGPoint(x: -w / 2 + 15 + barW / 2, y: top - 58))
            place(levelLabel, at: CGPoint(x: -w / 2 + 15 + barW / 2, y: top - 86))
        }
    }

    func a4ResetRun() {
        a4P2HP = a4P2MaxHP
        a4P2Invuln = 0; a4P2Flash = 0
        a4P1Down = false; a4P2Down = false
        a4P1DownTimer = 0; a4P2DownTimer = 0; a4ReviveProgress = 0
        a4P1AttackTimer = 0; a4P2AttackTimer = 0
        a4P2Move = .zero; a4P2WalkPhase = 0; a4P2Frame = 0
        a4Evolved = []
        sys51ResetRun()   // stats/insignias de evoluciones y combos
        for shot in a4EnemyShots { shot.node.removeFromParent() }
        a4EnemyShots = []
        for zone in a4Zones { zone.node.removeFromParent() }
        a4Zones = []
        a4EventDone = []; a4StormUntil = 0; a4FullMoonUntil = 0
        a4FirePoint = nil; a4FireProgress = 0
        a52SpawnSeenByKind = [:]
        a52SpecialSeen = 0
        a4EndJoystick2()
    }

    func a4StartRun() {
        a4BuildHUD()
        if a4Coop {
            showBanner("¡CO-OP!", sub: "P1 izquierda · P2 derecha · revívanse",
                       color: Palette.xpCyan)
        }
    }

}

extension GameScene {
    // MARK: Entrada co-op (solo joysticks, sin botones en pantalla)
    func a4HandlePlayingTouch(_ touch: UITouch, point: CGPoint) -> Bool {
        // Solo: todo toque es joystick P1. Co-op: mitad derecha = P2.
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
        if elapsed >= 600 { a4Unlock(.cabra, reason: "¡CABRA DESBLOQUEADA!") }
        if elapsed >= 900 { a4Unlock(.caballo, reason: "¡CABALLO DESBLOQUEADO!") }
        if elapsed >= 1200 { a4Unlock(.oveja, reason: "¡OVEJA ELÉCTRICA DESBLOQUEADA!") }
        if elapsed >= 1500 { a4Unlock(.pinguino, reason: "¡PINGÜINO DESBLOQUEADO!") }
        if kills >= 900 { a4Unlock(.perro, reason: "¡PERRO PASTOR DESBLOQUEADO!") }
        if kills >= 1800 { a4Unlock(.sapo, reason: "¡SAPO CONCHO DESBLOQUEADO!") }
        if kills >= 2700 { a4Unlock(.nutria, reason: "¡NUTRIA DESBLOQUEADA!") }
        a4P1AttackTimer = max(0, a4P1AttackTimer - dt)
        a4P2AttackTimer = max(0, a4P2AttackTimer - dt)
        a4UpdateP2(dt: dt)
        a4UpdateEnemyShots(dt: dt)
        a4UpdateZones(dt: dt)
        a4UpdateDownRevive(dt: dt)
        // Animación de ataque del P1 sobre el ciclo de caminar.
        if a4P1AttackTimer > 0 && !a4P1Down {
            let frames = animFrames(a4P1Character.prefix)
            if frames.count > 13 { playerSprite.texture = frames[13] }
        }
        if a4P1Down {
            playerSprite.zRotation = CGFloat.pi / 2.3
            playerSprite.alpha = 0.65
        }
        a5Update(dt: dt)
        sys51Update(dt: dt)   // legendaria combinada equipada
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
            let speed = min(a4P2Character.baseSpeed
                * (1 + CGFloat(passiveLevel(.patas)) * 0.08)
                * (chiliTimer > 0 ? 1.3 : 1) * a5SpeedMult
                * a5WeatherSpeedMult,
                chiliTimer > 0 ? Balance.playerSpeedCapChili
                               : Balance.playerSpeedCap)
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
        softHaptic("danio", intensity: 0.45)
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
        a4P2HPBack.isHidden = !show || !a4Coop
        a4P2HPFill.isHidden = !show || !a4Coop
        a4P2HPLabel.isHidden = !show || !a4Coop
        a5RefreshVisuals()
        guard show else { return }
        if a4Coop {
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
        let evo = a4Evolved.contains(id) ? " ★" : ""
        switch id {
        case .leche:
            return ("Chorro de Leche",
                    "Cono que frena · daño \(10 + next * 3) · alcance 190\(evo)")
        case .campana:
            return ("Campana del Corral",
                    "Onda que aturde · daño \(10 + next * 5) · radio \(100 + next * 12)\(evo)")
        case .lazo:
            return ("Lazo del Llano",
                    "Trae al peligroso · daño \(20 + next * 9) · alcance 300\(evo)")
        case .herradura:
            return ("Herraduras",
                    "\(1 + next / 2) herraduras que rebotan · daño \(13 + next * 6)\(evo)")
        case .macana:
            return ("Macana de Caona",
                    "Arco cuerpo a cuerpo · daño \(14 + next * 6)\(evo)")
        case .raices:
            return ("Raíces Vivas",
                    "Raíces en zona · daño \(8 + next * 5)/s\(evo)")
        case .manzana:
            return ("Manzanas Explosivas", "Explotan y dejan lodo · daño \(13 + next * 6)\(evo)")
        case .cuerno:
            return ("Cuerno de Cabra", "Cabezazo que aturde · daño \(15 + next * 7)\(evo)")
        case .silbato:
            return ("Silbato Pastor", "Llama ovejas aliadas · daño \(11 + next * 5)\(evo)")
        case .lengua:
            return ("Lengua del Charco",
                    "Atrapa y trae · daño \(11 + next * 5) · alcance 310\(evo)")
        case .charco:
            return ("Charco Venenoso",
                    "Charco que frena · daño \(9 + next * 5)/s\(evo)")
        case .chispa:
            return ("Chispa de Lana",
                    "Rayo que salta · daño \(13 + next * 6) · alcance 300\(evo)")
        case .bobina:
            return ("Bobina del Corral",
                    "Pulso en anillo · daño \(13 + next * 6) · radio \(112 + next * 12)\(evo)")
        case .hielo:
            return ("Cañón de Hielo",
                    "Atraviesa y frena · daño \(16 + next * 6) · alcance 340\(evo)")
        case .nieve:
            return ("Lanzabolas de Nieve",
                    "Bolas que salpican · daño \(9 + next * 4)\(evo)")
        case .agua:
            return ("Cañón de Agua",
                    "Cono que aparta · daño \(9 + next * 4) · alcance 245\(evo)")
        case .lanza:
            return ("Lanza de Pesca",
                    "Atraviesa la fila · daño \(17 + next * 8) · alcance 340\(evo)")
        default:
            return (a4WeaponName(id), "")
        }
    }

    func a4EvolutionRecipe(_ id: WeaponID) -> PassiveID {
        switch id {
        case .picotazo, .minigun, .herradura, .cuerno: return .patas
        case .huevos, .pollitos, .rifle, .lazo, .silbato, .chispa, .lanza: return .suerte
        case .plumas, .tornado, .raices, .lengua, .nieve: return .iman
        case .cacareo, .leche, .macana, .manzana, .charco, .agua: return .corazon
        case .escopeta, .lanzahuevos, .campana, .bobina, .hielo: return .cascara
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
        case .lengua: return "LENGUA INFINITA"
        case .charco: return "PANTANO VIVO"
        case .chispa: return "TORMENTA DE LANA"
        case .bobina: return "NÚCLEO DEL CORRAL"
        case .hielo: return "GLACIAR ERRANTE"
        case .nieve: return "VENTISCA DEL CORRAL"
        case .agua: return "RÍO BRAVO"
        case .lanza: return "LANZA DEL CAIMÁN"
        }
    }

    func a4AvailableEvolution() -> LevelChoice? {
        for id in WeaponID.allCases where weaponLevel(id) >= 5
            && !a4Evolved.contains(id)
            && passiveLevel(a4EvolutionRecipe(id)) >= 2 {
            return LevelChoice(
                kind: .evolution(id), icon: sys51EvolutionIcon(id),
                tag: "★ EVOLUCIÓN",
                title: a4EvolutionName(id),
                detail: "\(a4WeaponName(id)) N5 + \(sys51PassiveName(a4EvolutionRecipe(id))) N2 · +daño y cadencia")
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
        if weaponLevel(.lengua) > 0 { a4UpdateTongue() }
        if weaponLevel(.charco) > 0 { a4UpdatePuddle() }
        if weaponLevel(.chispa) > 0 { a4UpdateSpark() }
        if weaponLevel(.bobina) > 0 { a4UpdateCoil() }
        if weaponLevel(.hielo) > 0 { a4UpdateIceCannon() }
        if weaponLevel(.nieve) > 0 { a4UpdateSnowballs() }
        if weaponLevel(.agua) > 0 { a4UpdateWaterCannon() }
        if weaponLevel(.lanza) > 0 { a4UpdateSpear() }
    }

    func a4Ready(_ id: WeaponID, cooldown: Double) -> Bool {
        if (cooldowns[id] ?? 0) > 0 { return false }
        cooldowns[id] = cooldown
        return true
    }

    func a4UpdateMilk() {
        let level = weaponLevel(.leche)
        guard a4Ready(.leche, cooldown: max(0.70, 1.10 - Double(level) * 0.08)) else { return }
        let origin = a4OwnerPosition(for: .leche)
        guard let target = nearestEnemies(to: origin, maxDistance: 205, count: 1).first else {
            cooldowns[.leche] = 0.12; return
        }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.22)
        let base = atan2(target.position.y - origin.y, target.position.x - origin.x)
        sound.play("pickup", minInterval: 0.12, volume: 0.55)
        for i in 0..<(2 + level) {
            let angle = base + CGFloat(i - (1 + level) / 2) * 0.16
            let node = makeSprite(a4Icon("milk_splash", fallback: "heart"), size: 24)
            node.position = origin; node.zPosition = 64; worldNode.addChild(node)
            let shot = A4EnemyShot(node: node,
                                   velocity: CGPoint(x: cos(angle) * 330, y: sin(angle) * 330),
                                   damage: Double(10 + level * 3) * a4EvoMult(.leche))
            shot.life = 0.62; shot.trap = false; shot.hostile = false
            shot.sourceWeapon = .leche; shot.slow = 1.4
            a4EnemyShots.append(shot)
        }
    }

    func a4UpdateBell() {
        let level = weaponLevel(.campana)
        guard a4Ready(.campana, cooldown: max(2.0, 3.3 - Double(level) * 0.26)) else { return }
        let origin = a4OwnerPosition(for: .campana)
        let radius = CGFloat(100 + level * 12) * (a4Evolved.contains(.campana) ? 1.25 : 1)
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
                enemy.stunTimer = max(enemy.stunTimer, 0.45 + Double(level) * 0.09)
            }
            applyDamage(enemy, Double(10 + level * 5) * a4EvoMult(.campana),
                        knockback: vScale(vNorm(vSub(enemy.position, origin)), 170),
                        source: origin, area: true)
        }
    }

    func a4UpdateLasso() {
        let level = weaponLevel(.lazo)
        guard a4Ready(.lazo, cooldown: max(1.15, 2.1 - Double(level) * 0.18)) else { return }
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
        applyDamage(target, Double(20 + level * 9) * a4EvoMult(.lazo),
                    source: origin)
    }

    func a4UpdateHorseshoe() {
        let level = weaponLevel(.herradura)
        guard a4Ready(.herradura, cooldown: max(0.95, 1.6 - Double(level) * 0.13)) else { return }
        let origin = a4OwnerPosition(for: .herradura)
        let targets = nearestEnemies(to: origin, maxDistance: 285, count: 1 + level / 2)
        guard !targets.isEmpty else { cooldowns[.herradura] = 0.14; return }
        a4P2AttackTimer = max(a4P2AttackTimer, 0.25)
        sound.play("toc", minInterval: 0.12)
        for target in targets {
            var current: Enemy? = target
            var from = origin
            var damage = Double(13 + level * 6) * a4EvoMult(.herradura)
            for _ in 0..<(1 + level / 2) {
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
                damage *= 0.72
                current = nearestEnemies(to: from, maxDistance: 175, count: 2)
                    .first(where: { $0.id != enemy.id })
            }
        }
    }

    func a4UpdateMacana() {
        let level = weaponLevel(.macana)
        guard a4Ready(.macana, cooldown: max(0.58, 0.88 - Double(level) * 0.06)) else { return }
        let origin = a4OwnerPosition(for: .macana)
        let targets = nearestEnemies(to: origin, maxDistance: 132, count: 2 + level / 2)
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
            applyDamage(target, Double(14 + level * 6) * a4EvoMult(.macana),
                        knockback: vScale(vNorm(vSub(target.position, origin)), 130),
                        source: origin)
        }
    }

    func a4UpdateRoots() {
        let level = weaponLevel(.raices)
        guard a4Ready(.raices, cooldown: max(2.0, 3.1 - Double(level) * 0.22)) else { return }
        let origin = a4OwnerPosition(for: .raices)
        guard let target = nearestEnemies(to: origin, maxDistance: 300, count: 1).first else {
            cooldowns[.raices] = 0.18; return
        }
        a4AddZone(center: target.position, radius: CGFloat(68 + level * 9),
                  dps: Double(8 + level * 5) * a4EvoMult(.raices),
                  life: 2.4, kind: "roots")
        sound.play("tump", minInterval: 0.15, volume: 0.7)
    }

    // MARK: Armas Sapo Concho / Oveja Eléctrica (Alpha 5.1)
    func a4UpdateTongue() {
        let level = weaponLevel(.lengua)
        guard a4Ready(.lengua, cooldown: max(0.85, 1.45 - Double(level) * 0.11)) else { return }
        let origin = a4OwnerPosition(for: .lengua)
        let targets = nearestEnemies(to: origin, maxDistance: 310,
                                     count: 1 + level / 2)
        guard !targets.isEmpty else { cooldowns[.lengua] = 0.12; return }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.3)
        a4P2AttackTimer = max(a4P2AttackTimer, 0.3)
        sound.play("lengua", minInterval: 0.12, volume: 0.6)
        for target in targets {
            let line = SKSpriteNode(
                color: SKColor(red: 0.92, green: 0.45, blue: 0.58, alpha: 0.95),
                size: CGSize(width: max(10, vDist(origin, target.position)), height: 7))
            line.position = CGPoint(x: (origin.x + target.position.x) / 2,
                                    y: (origin.y + target.position.y) / 2)
            line.zRotation = atan2(target.position.y - origin.y,
                                   target.position.x - origin.x)
            line.zPosition = 66; worldNode.addChild(line)
            line.run(SKAction.sequence([SKAction.fadeOut(withDuration: 0.22),
                                        SKAction.removeFromParent()]))
            if target.miniBoss == nil && target.kind != .chef {
                target.knockback = vAdd(target.knockback,
                    vScale(vNorm(vSub(origin, target.position)),
                           CGFloat(90 + level * 18)))
            }
            target.slowTimer = max(target.slowTimer, 0.7)
            applyDamage(target, Double(11 + level * 5) * a4EvoMult(.lengua),
                        source: origin)
        }
    }

    func a4UpdatePuddle() {
        let level = weaponLevel(.charco)
        guard a4Ready(.charco, cooldown: max(2.0, 3.2 - Double(level) * 0.24)) else { return }
        let origin = a4OwnerPosition(for: .charco)
        guard let target = nearestEnemies(to: origin, maxDistance: 300, count: 1).first else {
            cooldowns[.charco] = 0.18; return
        }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.28)
        a4P2AttackTimer = max(a4P2AttackTimer, 0.28)
        sound.play("charco", minInterval: 0.15, volume: 0.6)
        a4AddZone(center: target.position, radius: CGFloat(74 + level * 9),
                  dps: Double(9 + level * 5) * a4EvoMult(.charco),
                  life: 3.0, kind: "charco")
    }

    func a4UpdateSpark() {
        let level = weaponLevel(.chispa)
        guard a4Ready(.chispa, cooldown: max(0.80, 1.3 - Double(level) * 0.1)) else { return }
        let origin = a4OwnerPosition(for: .chispa)
        var current = nearestEnemies(to: origin, maxDistance: 300, count: 1).first
        guard current != nil else { cooldowns[.chispa] = 0.12; return }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.28)
        a4P2AttackTimer = max(a4P2AttackTimer, 0.28)
        sound.play("chispa", minInterval: 0.12, volume: 0.55)
        var from = origin
        var damage = Double(13 + level * 6) * a4EvoMult(.chispa)
        var hit: Set<Int> = []
        for _ in 0..<(2 + level / 2) {
            guard let enemy = current else { break }
            hit.insert(enemy.id)
            let line = SKSpriteNode(
                color: SKColor(red: 0.45, green: 0.75, blue: 1, alpha: 0.9),
                size: CGSize(width: max(10, vDist(from, enemy.position)), height: 4))
            line.position = CGPoint(x: (from.x + enemy.position.x) / 2,
                                    y: (from.y + enemy.position.y) / 2)
            line.zRotation = atan2(enemy.position.y - from.y,
                                   enemy.position.x - from.x)
            line.zPosition = 67; worldNode.addChild(line)
            line.run(SKAction.sequence([SKAction.fadeOut(withDuration: 0.2),
                                        SKAction.removeFromParent()]))
            if enemy.miniBoss == nil && enemy.kind != .chef {
                enemy.stunTimer = max(enemy.stunTimer, 0.18)
            }
            applyDamage(enemy, damage, source: origin)
            from = enemy.position
            damage *= 0.8
            current = nearestEnemies(to: from, maxDistance: 190, count: 4)
                .first(where: { !hit.contains($0.id) })
        }
    }

    func a4UpdateCoil() {
        let level = weaponLevel(.bobina)
        guard a4Ready(.bobina, cooldown: max(1.9, 3.0 - Double(level) * 0.24)) else { return }
        let origin = a4OwnerPosition(for: .bobina)
        let radius = CGFloat(112 + level * 12)
            * (a4Evolved.contains(.bobina) ? 1.2 : 1)
        guard !nearestEnemies(to: origin, maxDistance: radius, count: 1).isEmpty else {
            cooldowns[.bobina] = 0.18; return
        }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.3)
        a4P2AttackTimer = max(a4P2AttackTimer, 0.3)
        sound.play("bobina", minInterval: 0.15, volume: 0.6)
        spawnRing(at: origin, radius: radius, color: Palette.xpCyan,
                   duration: 0.42, lineWidth: 7, fillAlpha: 0.10)
        for enemy in enemies where !enemy.dead
            && vDist(enemy.position, origin) < radius + enemy.radius {
            if enemy.miniBoss == nil && enemy.kind != .chef {
                enemy.stunTimer = max(enemy.stunTimer, 0.35 + Double(level) * 0.07)
            }
            applyDamage(enemy, Double(13 + level * 6) * a4EvoMult(.bobina),
                        source: origin, area: true)
        }
    }


    // MARK: Armas Nutria (Alpha 5.1): canon de agua + lanza de pesca.
    // Sin ataque especial y sin mascota: solo estas dos armas automaticas.
    func a4UpdateWaterCannon() {
        let level = weaponLevel(.agua)
        guard a4Ready(.agua, cooldown: max(0.72, 1.18 - Double(level) * 0.09))
        else { return }
        let origin = a4OwnerPosition(for: .agua)
        guard let target = nearestEnemies(to: origin, maxDistance: 245,
                                          count: 1).first else {
            cooldowns[.agua] = 0.12; return
        }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.3)
        a4P2AttackTimer = max(a4P2AttackTimer, 0.3)
        sound.play("agua", minInterval: 0.12, volume: 0.6)
        let base = atan2(target.position.y - origin.y,
                         target.position.x - origin.x)
        let droplets = 3 + level / 2
        for i in 0..<droplets {
            let angle = base + CGFloat(i - (droplets - 1) / 2) * 0.13
            let node = makeSprite(a4Icon("milk_splash", fallback: "heart"),
                                  size: 26)
            node.color = Palette.xpCyan; node.colorBlendFactor = 0.55
            node.position = origin; node.zPosition = 64
            worldNode.addChild(node)
            let shot = A4EnemyShot(
                node: node,
                velocity: CGPoint(x: cos(angle) * 430, y: sin(angle) * 430),
                damage: Double(9 + level * 4) * a4EvoMult(.agua))
            shot.life = 0.58; shot.hostile = false
            shot.slow = 1.0; shot.knock = 165; shot.sourceWeapon = .agua
            a4EnemyShots.append(shot)
        }
    }

    func a4UpdateSpear() {
        let level = weaponLevel(.lanza)
        guard a4Ready(.lanza, cooldown: max(1.05, 1.95 - Double(level) * 0.17))
        else { return }
        let origin = a4OwnerPosition(for: .lanza)
        guard let target = nearestEnemies(to: origin, maxDistance: 340,
                                          count: 1).first else {
            cooldowns[.lanza] = 0.14; return
        }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.3)
        a4P2AttackTimer = max(a4P2AttackTimer, 0.3)
        sound.play("lanza", minInterval: 0.12, volume: 0.6)
        // La lanza vuela y atraviesa la fila: pega a quien este cerca
        // de la linea origen -> objetivo (tope por nivel).
        let dir = vNorm(vSub(target.position, origin))
        let end = vAdd(origin, vScale(dir, 340))
        let spear = makeSprite(a4Icon("weapon_lanza", fallback: "hook"),
                               size: 54)
        spear.position = origin; spear.zPosition = 66
        spear.zRotation = atan2(dir.y, dir.x) - CGFloat.pi / 4
        worldNode.addChild(spear)
        spear.run(SKAction.sequence([
            SKAction.move(to: end, duration: 0.22),
            SKAction.fadeOut(withDuration: 0.08),
            SKAction.removeFromParent()
        ]))
        var hits = 0
        let maxHits = 3 + level
        let sorted = enemies.filter { !$0.dead }
            .sorted { vDistSq($0.position, origin) < vDistSq($1.position, origin) }
        for enemy in sorted {
            if hits >= maxHits { break }
            let rel = vSub(enemy.position, origin)
            let along = rel.x * dir.x + rel.y * dir.y
            guard along > 0 && along < 340 else { continue }
            let side = abs(rel.x * dir.y - rel.y * dir.x)
            guard side < 36 + enemy.radius else { continue }
            hits += 1
            enemy.slowTimer = max(enemy.slowTimer, 0.9)
            applyDamage(enemy,
                        Double(17 + level * 8) * a4EvoMult(.lanza),
                        knockback: vScale(dir, 120), source: origin)
        }
    }

    // MARK: Armas Pinguino (Alpha 5.1): canon de hielo + lanzabolas.
    // Sin ataque especial y sin mascota: solo estas dos armas automaticas.
    func a4UpdateIceCannon() {
        let level = weaponLevel(.hielo)
        guard a4Ready(.hielo, cooldown: max(0.95, 1.5 - Double(level) * 0.11))
        else { return }
        let origin = a4OwnerPosition(for: .hielo)
        guard let target = nearestEnemies(to: origin, maxDistance: 340,
                                          count: 1).first else {
            cooldowns[.hielo] = 0.12; return
        }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.3)
        a4P2AttackTimer = max(a4P2AttackTimer, 0.3)
        sound.play("hielo", minInterval: 0.12, volume: 0.6)
        let evolved = a4Evolved.contains(.hielo)
        let base = atan2(target.position.y - origin.y,
                         target.position.x - origin.x)
        let shards = 1 + (level >= 3 ? 1 : 0) + (evolved ? 1 : 0)
        for i in 0..<shards {
            let angle = base + CGFloat(i - (shards - 1) / 2) * 0.14
            let node = makeSprite(a4Icon("weapon_hielo", fallback: "star"),
                                  size: evolved ? 40 : 34)
            node.position = origin; node.zPosition = 65
            node.zRotation = angle
            worldNode.addChild(node)
            let shot = A4EnemyShot(
                node: node,
                velocity: CGPoint(x: cos(angle) * 520, y: sin(angle) * 520),
                damage: Double(16 + level * 6) * a4EvoMult(.hielo))
            shot.life = 0.66; shot.hostile = false
            shot.sourceWeapon = .hielo
            shot.pierce = 1 + level / 2 + (evolved ? 1 : 0)
            shot.slow = 1.6; shot.knock = 120
            shot.stun = evolved ? 0.35 : 0
            a4EnemyShots.append(shot)
        }
    }

    func a4UpdateSnowballs() {
        let level = weaponLevel(.nieve)
        guard a4Ready(.nieve, cooldown: max(1.6, 2.6 - Double(level) * 0.2))
        else { return }
        let origin = a4OwnerPosition(for: .nieve)
        let targets = nearestEnemies(to: origin, maxDistance: 320,
                                     count: 2 + level)
        guard !targets.isEmpty else { cooldowns[.nieve] = 0.15; return }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.3)
        a4P2AttackTimer = max(a4P2AttackTimer, 0.3)
        sound.play("nieve", minInterval: 0.12, volume: 0.6)
        let evolved = a4Evolved.contains(.nieve)
        for i in 0..<(2 + level) {
            let target = targets[i % targets.count]
            let spread = CGPoint(x: randF(-26, 26), y: randF(-26, 26))
            let aim = vAdd(target.position, spread)
            let dir = vNorm(vSub(aim, origin))
            let node = makeSprite(a4Icon("weapon_nieve", fallback: "egg"),
                                  size: evolved ? 34 : 28)
            node.position = origin; node.zPosition = 65
            worldNode.addChild(node)
            let shot = A4EnemyShot(
                node: node,
                velocity: vScale(dir, 430),
                damage: Double(9 + level * 4) * a4EvoMult(.nieve))
            shot.life = 0.78; shot.hostile = false
            shot.sourceWeapon = .nieve
            shot.splash = CGFloat(58 + level * 7) * (evolved ? 1.25 : 1)
            shot.slow = 1.3; shot.knock = 190
            shot.spin = 6
            a4EnemyShots.append(shot)
        }
    }

    func a4AddZone(center: CGPoint, radius: CGFloat, dps: Double,
                   life: Double, kind: String) {
        let node = fxSprite(softDiscTexture(), width: radius * 2, height: radius * 2,
                            color: kind == "roots" || kind == "charco" ? Palette.green : (kind == "nieve" ? Palette.xpCyan : Palette.lantern),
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
                    if zone.kind == "charco" {
                        enemy.slowTimer = max(enemy.slowTimer, 0.6)
                    }
                    if zone.kind == "nieve" {
                        enemy.slowTimer = max(enemy.slowTimer, 0.8)
                    }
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

    // MARK: Enemigos ranged (Alpha 5.2: solo algunos, alcanzables)
    //
    // William: armas solo en algunos enemigos, mayoría melee, y que los
    // ranged no huyan hasta ser imposibles de alcanzar. Antes TODA rata/
    // zorro/mapache disparaba y retrocedía a 0,92x sin límite: kiting
    // infinito. Regla 5.2:
    //  · Patrón determinista por tipo (sin rachas de azar): rata 1/8,
    //    zorro 1/2, mapache 1/3, murciélago común nunca. Con la mezcla
    //    de spawn nueva el ranged real queda ~18-24 %; melee manda.
    //  · Cap de vivos por nivel/minuto/co-op/Luna Roja y proporción
    //    máxima: aunque un evento pida muchos tiradores, no entran más.
    //  · El armado se lee: rombo rojo sobre la cabeza. El no armado
    //    pelea cuerpo a cuerpo (zorro salta, rata muerde, mapache placa).
    //  · Anti-kiting: distancia preferida razonable (175-205), retroceso
    //    MUCHO más lento que el jugador, presupuesto de huida de 1,15 s
    //    y pausa de recuperación; tras disparar, recarga plantado.
    //    Persiguiendo en línea recta siempre se le alcanza.
    //  · Jefes/mini-jefes/Chef sí disparan entre ataques, pero persiguen:
    //    nunca kitean. Élites: algo más de probabilidad, mismo cap.

    /// Tiradores apuntando a la vez: solo 2, co-op 3, Luna +1.
    var a4RangedTelegraphCap: Int { (a4Coop ? 3 : 2) + (isBloodRun ? 1 : 0) }
    /// Proyectiles enemigos vivos a la vez: solo 6, co-op 9, Luna +2.
    var a4RangedShotCap: Int { (a4Coop ? 9 : 6) + (isBloodRun ? 2 : 0) }

    /// Proporción máxima de ranged comunes entre los vivos.
    var a52RangedMaxShare: Double {
        var share = 0.27 + Double(max(0, a5RunLevel.number - 1)) * 0.008
        if isBloodRun { share += 0.04 }
        if a4Coop { share += 0.03 }
        return min(0.36, share)
    }

    /// Cap absoluto de ranged comunes vivos: sube con nivel, minuto,
    /// co-op y Luna Roja, sin pasar nunca de minoría clara.
    var a52RangedAliveCap: Int {
        var cap = 6 + a5RunLevel.number
        if currentMinute >= 15 { cap += 2 }
        if currentMinute >= 25 { cap += 2 }
        if a4Coop { cap += 3 }
        if isBloodRun { cap += 2 }
        return cap
    }

    func a52RangedAliveCount(excluding enemy: Enemy? = nil) -> Int {
        enemies.filter {
            $0.ranged && !$0.dead && $0.kind != .chef
                && $0.miniBoss == nil && $0 !== enemy
        }.count
    }

    /// ¿Cabe un tirador común más sin romper cap ni proporción?
    func a52RangedSlotAvailable(for enemy: Enemy) -> Bool {
        let alive = enemies.filter { !$0.dead && $0 !== enemy }.count
        let ranged = a52RangedAliveCount(excluding: enemy)
        if ranged >= a52RangedAliveCap { return false }
        // Con pocos vivos se permite el primer tirador; en cuanto hay
        // horda, la proporción manda y el melee queda en mayoría.
        let allowedByShare = max(2, Int(Double(alive + 1) * a52RangedMaxShare))
        return ranged < allowedByShare
    }

    /// Patrón determinista: de cada N de su tipo, uno lleva arma.
    /// Nivel/Luna/co-op acortan un poco el ciclo, sin volverse mayoría.
    func a52ArmPeriod(kind: EnemyKind, elite: Bool) -> Int {
        var period: Int
        switch kind {
        case .rat: period = 8
        case .fox: period = 2
        case .raccoon: period = 3
        case .bat, .chef: period = 0
        }
        if period == 0 { return 0 }
        if elite { period = max(2, period - 2) }
        if a5RunLevel.number >= 5 && kind == .rat { period = max(5, period - 1) }
        if isBloodRun && kind == .rat { period = max(5, period - 1) }
        return period
    }

    func a52ShouldArm(kind: EnemyKind, seenIndex: Int, elite: Bool) -> Bool {
        let period = a52ArmPeriod(kind: kind, elite: elite)
        guard period > 0 else { return false }
        // El primero de cada tipo armado enseña el sistema pronto; el
        // resto del ciclo es melee. Proporción exacta por construcción.
        return seenIndex % period == 0
    }

    func a4RangedBand(_ weapon: EnemyWeapon)
        -> (min: CGFloat, preferred: CGFloat, max: CGFloat) {
        switch weapon {
        case .rifle:      return (135, 205, 320)
        case .slingshot:  return (115, 175, 270)
        case .bomb:       return (130, 195, 300)
        case .cleaver:    return (120, 185, 285)
        case .crowSpit:   return (120, 190, 290)
        case .shadowBolt: return (125, 195, 300)
        case .none:       return (0, 0, 0)
        }
    }

    /// Velocidad máxima retrocediendo: siempre muy por debajo del
    /// jugador (228 base; Luna aprieta un poco, nunca alcanza).
    func a52RetreatSpeed(_ enemy: Enemy) -> CGFloat {
        let playerCap = playerSpeed * (isBloodRun ? 0.66 : 0.62)
        return min(enemy.speed * 0.58, playerCap)
    }

    func a52OrbitSpeed(_ enemy: Enemy) -> CGFloat {
        min(enemy.speed * 0.42, playerSpeed * 0.45)
    }

    func a4RangedTelegraphTime(_ weapon: EnemyWeapon) -> Double {
        let base: Double
        switch weapon {
        case .rifle: base = 0.75
        case .bomb: base = 0.80
        case .slingshot: base = 0.65
        case .cleaver, .crowSpit, .shadowBolt: base = 0.70
        case .none: base = 0
        }
        return base * (isBloodRun ? 0.92 : 1.0)
    }

    func a4RangedCooldown(_ enemy: Enemy) -> Double {
        let range: ClosedRange<Double>
        switch enemy.rangedWeapon {
        case .rifle: range = 4.2...5.2
        case .slingshot: range = 3.6...4.6
        case .bomb: range = 5.0...6.0
        case .cleaver: range = enemy.kind == .chef || enemy.miniBoss != nil
            || enemy.radius >= 44 ? 5.2...6.2 : 4.6...5.6
        case .crowSpit: range = 4.0...5.0
        case .shadowBolt: range = enemy.radius >= 44 ? 5.2...6.2 : 4.6...5.6
        case .none: range = 4.0...5.0
        }
        return Double.random(in: range)
            * (a4Coop ? 0.97 : 1.0) * (isBloodRun ? 0.92 : 1.0)
    }

    /// Marca visible del tirador: rombo rojo sobre la cabeza.
    func a52RefreshRangedMarker(_ enemy: Enemy) {
        enemy.rangedMarkerNode?.removeFromParent()
        enemy.rangedMarkerNode = nil
        guard enemy.ranged, enemy.kind != .chef, enemy.miniBoss == nil else {
            return
        }
        let marker = SKShapeNode(rectOf: CGSize(width: 11, height: 11))
        marker.name = "a52-ranged-marker"
        marker.fillColor = Palette.red
        marker.strokeColor = Palette.cream
        marker.lineWidth = 1.4
        marker.zRotation = .pi / 4
        marker.position = CGPoint(x: 0, y: enemy.radius + 24)
        marker.zPosition = 5
        enemy.node.addChild(marker)
        enemy.rangedMarkerNode = marker
    }

    /// Arma a un enemigo si el patrón/cap lo permite. Los especiales de
    /// nivel (cuervo, sombra, cocinero...) piden arma explícita: entran
    /// si hay hueco; si el cap está lleno pelean melee esa vez.
    func a4ArmEnemy(_ enemy: Enemy, weapon: EnemyWeapon) {
        let isBossLike = enemy.kind == .chef || enemy.miniBoss != nil
            || enemy.radius >= 44
        if weapon != .none, !isBossLike, !a52RangedSlotAvailable(for: enemy) {
            a4DisarmEnemy(enemy)
            return
        }
        let wasRanged = enemy.ranged
        enemy.ranged = weapon != .none
        enemy.rangedWeapon = weapon
        enemy.rangedRetreatTime = 0
        enemy.rangedRecoverTime = 0
        enemy.rangedReloadPause = 0
        if enemy.ranged, !wasRanged, !isBossLike {
            // Tirador = más frágil: alcanzarlo tiene premio claro.
            enemy.hp *= 0.90
            enemy.maxHP *= 0.90
        }
        enemy.rangedCooldown = 1.10 + Double(enemy.id % 5) * 0.38
            + Double.random(in: 0...0.45)
            + (isBossLike ? 1.2 : 0)
        a52RefreshRangedMarker(enemy)
    }

    func a4DisarmEnemy(_ enemy: Enemy) {
        enemy.ranged = false
        enemy.rangedWeapon = .none
        enemy.rangedTelegraph = 0
        enemy.rangedRetreatTime = 0
        enemy.rangedRecoverTime = 0
        enemy.rangedReloadPause = 0
        a4ClearRangedMarks(enemy)
        a52RefreshRangedMarker(enemy)
    }

    func a4ClearRangedMarks(_ enemy: Enemy) {
        enemy.rangedMark?.removeFromParent()
        enemy.rangedMark = nil
        enemy.rangedTargetMark?.removeFromParent()
        enemy.rangedTargetMark = nil
    }

    /// Asignación al nacer: solo algunos llevan arma (patrón por tipo +
    /// cap/proporción). Jefe/mini-jefe siempre; murciélago común nunca.
    func a4AssignRanged(_ enemy: Enemy, isBoss: Bool, spec: MiniBossSpec?) {
        if isBoss || spec != nil {
            switch enemy.kind {
            case .fox: a4ArmEnemy(enemy, weapon: .rifle)
            case .raccoon: a4ArmEnemy(enemy, weapon: .bomb)
            case .chef: a4ArmEnemy(enemy, weapon: .cleaver)
            case .rat: a4ArmEnemy(enemy, weapon: .slingshot)
            case .bat: a4DisarmEnemy(enemy)
            }
            return
        }
        let key = "\(enemy.kind)"
        let seen = a52SpawnSeenByKind[key, default: 0]
        a52SpawnSeenByKind[key] = seen + 1
        guard a52ShouldArm(kind: enemy.kind, seenIndex: seen,
                           elite: enemy.elite) else {
            a4DisarmEnemy(enemy)
            return
        }
        switch enemy.kind {
        case .rat: a4ArmEnemy(enemy, weapon: .slingshot)
        case .fox: a4ArmEnemy(enemy, weapon: .rifle)
        case .raccoon: a4ArmEnemy(enemy, weapon: .bomb)
        case .chef: a4ArmEnemy(enemy, weapon: .cleaver)
        case .bat: a4DisarmEnemy(enemy)
        }
    }

    func a4RangedBehavior(_ enemy: Enemy, dt: Double,
                          direction: inout CGPoint, distance: CGFloat,
                          target: CGPoint) -> CGFloat? {
        guard enemy.ranged, enemy.rangedWeapon != .none, !enemy.dead else {
            return nil
        }
        if enemy.stunTimer > 0 || enemy.rootTimer > 0 {
            if enemy.rangedTelegraph > 0 {
                enemy.rangedTelegraph = 0
                a4ClearRangedMarks(enemy)
                enemy.rangedCooldown = max(enemy.rangedCooldown, 0.8)
            }
            return 0
        }
        let band = a4RangedBand(enemy.rangedWeapon)
        let onScreen = nearScreen(enemy.position, margin: -10)
        let bossLike = enemy.kind == .chef || enemy.miniBoss != nil
            || enemy.radius >= 44

        if enemy.rangedTelegraph > 0 {
            enemy.rangedTelegraph -= dt
            enemy.attackAnimTimer = max(enemy.attackAnimTimer, 0.10)
            if enemy.rangedTelegraph <= 0 {
                if onScreen { a4FireRanged(enemy, target: enemy.rangedAim) }
                a4ClearRangedMarks(enemy)
                enemy.rangedCooldown = a4RangedCooldown(enemy)
                // Pausa de recarga plantado: ventana clara para alcanzarlo.
                enemy.rangedReloadPause = bossLike ? 0.35 : 0.70
                enemy.rangedRetreatTime = 0
            }
            return 0
        }
        if enemy.rangedReloadPause > 0 {
            enemy.rangedReloadPause -= dt
            enemy.rangedCooldown -= dt
            return 0
        }

        enemy.rangedCooldown -= dt
        let busyMelee = enemy.telegraphTimer > 0 || enemy.chargeTimeLeft > 0
            || enemy.stompTelegraph > 0
        if onScreen && !busyMelee && enemy.rangedCooldown <= 0
            && distance >= band.min && distance <= band.max {
            let aiming = enemies.filter { $0.rangedTelegraph > 0 && !$0.dead }.count
            let shotsAlive = a4EnemyShots.filter { $0.hostile && !$0.dead }.count
            if aiming < a4RangedTelegraphCap && shotsAlive < a4RangedShotCap {
                enemy.rangedTelegraph = a4RangedTelegraphTime(enemy.rangedWeapon)
                enemy.rangedAim = target
                enemy.attackAnimTimer = max(enemy.attackAnimTimer, 0.20)
                let line = SKSpriteNode(
                    color: Palette.red.withAlphaComponent(0.60),
                    size: CGSize(width: max(30, distance), height: 5))
                line.name = "enemy-aim-line"
                line.position = CGPoint(x: (enemy.position.x + target.x) / 2,
                                        y: (enemy.position.y + target.y) / 2)
                line.zRotation = atan2(target.y - enemy.position.y,
                                       target.x - enemy.position.x)
                line.zPosition = 57
                worldNode.addChild(line)
                enemy.rangedMark = line
                let markSize: CGFloat = enemy.rangedWeapon == .bomb ? 124 : 44
                let mark = fxSprite(softDiscTexture(), width: markSize,
                                    height: markSize, color: Palette.red,
                                    alpha: enemy.rangedWeapon == .bomb ? 0.30 : 0.42)
                mark.name = "enemy-aim-mark"
                mark.position = target
                mark.zPosition = 56
                worldNode.addChild(mark)
                enemy.rangedTargetMark = mark
                return 0
            }
            enemy.rangedCooldown = 0.35 + Double(enemy.id % 4) * 0.10
        }

        // Jefes/mini-jefes/Chef disparan entre ataques pero persiguen.
        if bossLike { return nil }

        // Ya lo alcanzaste: no se escapa de tu cara. Retroceso corto y
        // lento, o directamente se queda a melee.
        if distance < 72 {
            enemy.rangedRetreatTime = 0
            if enemy.rangedRecoverTime <= 0 {
                enemy.rangedRecoverTime = 0.85
            }
            direction = vScale(direction, -1)
            return a52RetreatSpeed(enemy) * 0.45
        }
        // Recuperación tras huir: strafe lento, sin abrir distancia.
        if enemy.rangedRecoverTime > 0 {
            enemy.rangedRecoverTime -= dt
            let side = CGPoint(x: -direction.y, y: direction.x)
            direction = vNorm(vScale(side, enemy.id % 2 == 0 ? 1 : -1))
            return a52OrbitSpeed(enemy) * 0.55
        }
        if distance < band.min {
            // Huida con presupuesto: 1,15 s máximo y mucho más lenta
            // que el jugador. Al agotarse, pausa obligatoria.
            enemy.rangedRetreatTime += dt
            if enemy.rangedRetreatTime >= 1.15 {
                enemy.rangedRetreatTime = 0
                enemy.rangedRecoverTime = 0.85
                let side = CGPoint(x: -direction.y, y: direction.x)
                direction = vNorm(vScale(side, enemy.id % 2 == 0 ? 1 : -1))
                return a52OrbitSpeed(enemy) * 0.55
            }
            direction = vScale(direction, -1)
            return a52RetreatSpeed(enemy)
        }
        enemy.rangedRetreatTime = max(0, enemy.rangedRetreatTime - dt * 0.5)
        if distance <= band.preferred + 35 {
            // Órbita lenta corrigiendo poco: no gana distancia neta.
            let side = CGPoint(x: -direction.y, y: direction.x)
            let radial: CGFloat = distance < band.preferred ? -0.18 : 0.22
            direction = vNorm(vAdd(vScale(direction, radial),
                                   vScale(side, enemy.id % 2 == 0 ? 0.85 : -0.85)))
            return a52OrbitSpeed(enemy)
        }
        return nil
    }

    /// Smoke 5.2 ranged: proporción/caps/alcanzable persiguiendo.
    func ranged52SmokeChecks() -> (checks: [String], failures: [String]) {
        var checks: [String] = []
        var failures: [String] = []
        func check(_ name: String, _ condition: Bool) {
            checks.append("\(name)=\(condition)")
            if !condition { failures.append(name) }
        }
        // Patrón puro: melee mayoría en cada tipo armado.
        for kind in [EnemyKind.rat, .fox, .raccoon, .bat] {
            let armed = (0..<240).filter {
                a52ShouldArm(kind: kind, seenIndex: $0, elite: false)
            }.count
            // Zorro: exactamente 1 de cada 2; la mayoría melee global
            // la garantiza la mezcla de spawn (muestra real abajo).
            check("patron-\(kind)", kind == .bat ? armed == 0
                  : armed > 0 && armed <= 120)
        }
        // Caps crecen con nivel/Luna/co-op sin volverse mayoría.
        let savedLevelRaw = a5RunLevelRaw
        let savedMode = runMode
        let savedCoop = a4Coop
        a5RunLevelRaw = A5Level.granja.rawValue
        runMode = .normal; a4Coop = false
        let capBase = a52RangedAliveCap
        let shareBase = a52RangedMaxShare
        a5RunLevelRaw = A5Level.cocina.rawValue
        let capLevel = a52RangedAliveCap
        runMode = .bloodMoon; a4Coop = true
        let capLunaCoop = a52RangedAliveCap
        check("capsRanged", capLevel > capBase && capLunaCoop > capLevel
              && a52RangedMaxShare > shareBase && a52RangedMaxShare <= 0.36
              && a4RangedTelegraphCap <= 4 && a4RangedShotCap <= 11)
        a5RunLevelRaw = savedLevelRaw
        runMode = savedMode
        a4Coop = savedCoop

        // Muestra real de spawn: minoría ranged, mayoría melee.
        smokeCleanField()
        state = .playing
        worldNode.isPaused = false
        elapsed = 600
        a52SpawnSeenByKind = [:]
        var spawned: [Enemy] = []
        let kinds: [EnemyKind] = [.rat, .rat, .fox, .bat,
                                  .rat, .fox, .bat, .raccoon]
        for index in 0..<64 {
            let angle = CGFloat(index) / 64 * .pi * 2
            let enemy = spawnEnemy(
                kind: kinds[index % kinds.count],
                at: CGPoint(x: playerNode.position.x + cos(angle) * 420,
                            y: playerNode.position.y + sin(angle) * 420),
                allowElite: false)
            spawned.append(enemy)
        }
        let rangedCount = spawned.filter { $0.ranged }.count
        check("proporcionRanged",
              rangedCount > 0 && rangedCount <= 21
              && spawned.count - rangedCount > rangedCount * 2)
        checks.append("rangedMuestra=\(rangedCount)/\(spawned.count)")

        // Alcanzable: persecución en línea recta contra cada tirador.
        // El jugador avanza a su velocidad base; el enemigo huye/orbita/
        // recarga con su IA real. Debe cerrar a distancia de melee.
        var reachable = true
        for kind in [EnemyKind.fox, .rat, .raccoon] {
            smokeCleanField()
            a52SpawnSeenByKind = [:]
            playerNode.position = CGPoint(x: 20000, y: 20000)
            cameraNode.position = playerNode.position
            var enemy: Enemy? = nil
            for _ in 0..<12 where enemy == nil {
                let candidate = spawnEnemy(
                    kind: kind,
                    at: CGPoint(x: playerNode.position.x + 190,
                                y: playerNode.position.y),
                    allowElite: false)
                if candidate.ranged { enemy = candidate }
                else {
                    candidate.node.removeFromParent()
                    enemies.removeAll { $0 === candidate }
                }
            }
            guard let target = enemy else { reachable = false; continue }
            target.rangedCooldown = 0.25   // también dispara y recarga
            let startDistance = vDist(target.position, playerNode.position)
            var minDistance = startDistance
            for _ in 0..<240 {   // 4 s a 60 fps
                let toEnemy = vNorm(vSub(target.position, playerNode.position))
                playerNode.position = vAdd(
                    playerNode.position,
                    vScale(toEnemy, Balance.playerSpeed / 60))
                cameraNode.position = playerNode.position
                updateEnemies(dt: 1.0 / 60.0)
                minDistance = min(minDistance,
                                  vDist(target.position, playerNode.position))
                if minDistance < 58 { break }
            }
            checks.append("alcance-\(kind)=\(Int(minDistance))")
            reachable = reachable && minDistance < 72
                && a52RetreatSpeed(target) < Balance.playerSpeed * 0.70
        }
        check("rangedAlcanzable", reachable)
        smokeCleanField()
        return (checks, failures)
    }

    func a4FireRanged(_ enemy: Enemy, target: CGPoint) {
        guard enemy.ranged, enemy.rangedWeapon != .none,
              nearScreen(enemy.position, margin: 10) else { return }
        let delta = vSub(target, enemy.position)
        guard vLength(delta) > 0.1 else { return }
        enemy.attackAnimTimer = 0.34   // frame 14 de ataque al soltar
        enemy.rangedShotsFired += 1
        let direction = vNorm(delta)
        let icon: String
        let speed: CGFloat
        let damage: Double
        let size: CGFloat
        var spin: CGFloat = 0
        var tint: SKColor? = nil
        switch enemy.rangedWeapon {
        case .rifle:
            icon = "bullet"; speed = 405; damage = 12; size = 22
            sound.play("rifle", minInterval: 0.15, volume: 0.65)
        case .slingshot:
            icon = a4Icon("slingshot_stone", fallback: "rock")
            speed = 290; damage = 8; size = 20
            sound.play("toc", minInterval: 0.15, volume: 0.6)
        case .bomb:
            icon = a4Icon("bomb", fallback: "grenade")
            speed = 0; damage = 15; size = 34
            sound.play("granada", minInterval: 0.15, volume: 0.65)
        case .cleaver:
            icon = a4Icon("cleaver", fallback: "feather")
            speed = 345; damage = enemy.kind == .chef || enemy.radius >= 44 ? 17 : 14
            size = 34; spin = 16
            tint = SKColor(red: 0.85, green: 0.90, blue: 0.98, alpha: 1)
            sound.play("cleaver", minInterval: 0.15, volume: 0.7)
        case .crowSpit:
            icon = a4Icon("spit", fallback: "egg")
            speed = 300; damage = 10; size = 22
            sound.play("crow", minInterval: 0.2, volume: 0.55)
        case .shadowBolt:
            icon = a4Icon("spit", fallback: "egg")
            speed = 310; damage = enemy.radius >= 44 ? 16 : 12; size = 26
            tint = SKColor(red: 0.55, green: 0.30, blue: 0.95, alpha: 1)
            sound.play("corruption", minInterval: 0.2, volume: 0.5)
        case .none:
            return
        }
        let node = makeSprite(icon, size: size)
        node.name = "enemy-projectile"
        node.position = enemy.position; node.zPosition = 68
        node.zRotation = atan2(direction.y, direction.x)
        if let tint = tint {
            node.color = tint
            node.colorBlendFactor = 0.65
        }
        worldNode.addChild(node)
        // Escalado con tope al minuto 18: a las 29:00 el rifle no pega
        // el doble que al principio; la presión tardía es cantidad.
        let scaledDamage = damage
            * (1 + Double(min(currentMinute, 18)) * 0.045)
            * a51Knobs.damage
            * (isBloodRun ? 1.18 : 1.0) * (enemy.elite ? 1.2 : 1.0)
        let shot = A4EnemyShot(node: node,
                               velocity: vScale(direction, speed),
                               damage: scaledDamage)
        shot.hostile = true
        shot.spin = spin
        if enemy.rangedWeapon == .bomb {
            shot.trap = true; shot.start = enemy.position; shot.target = target
            shot.flight = 0.90; shot.life = 0.90
        } else {
            // Vive lo que tarda en llegar a la marca + un respiro: no
            // cruza el mapa entero ni pega desde fuera de pantalla.
            shot.life = min(1.7, Double(vLength(delta) / max(1, speed)) + 0.45)
        }
        a4EnemyShots.append(shot)
    }

    func a4UpdateEnemyShots(dt: Double) {
        var anyDead = false
        for shot in a4EnemyShots where !shot.dead {
            shot.age += dt
            let friendly = !shot.hostile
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
            if shot.spin != 0 { shot.node.zRotation += shot.spin * CGFloat(dt) }
            if friendly {
                // Proyectil amigable (leche/agua/hielo/nieve): frena,
                // empuja y pega; el hielo atraviesa (pierce) y la nieve
                // salpica en area al impactar (splash).
                for enemy in enemies where !enemy.dead
                    && !shot.hitIDs.contains(enemy.id) {
                    let reach = enemy.radius + 15
                    guard vDistSq(enemy.position, shot.node.position)
                        < reach * reach else { continue }
                    shot.hitIDs.insert(enemy.id)
                    let source = a4OwnerPosition(for: shot.sourceWeapon)
                    if shot.splash > 0 {
                        spawnRing(at: shot.node.position,
                                  radius: shot.splash, color: Palette.xpCyan,
                                  duration: 0.32, lineWidth: 5,
                                  fillAlpha: 0.14)
                        for other in enemies where !other.dead
                            && vDist(other.position, shot.node.position)
                                < shot.splash + other.radius {
                            other.slowTimer = max(other.slowTimer, shot.slow)
                            applyDamage(
                                other,
                                other.id == enemy.id
                                    ? shot.damage : shot.damage * 0.55,
                                knockback: vScale(
                                    vNorm(vSub(other.position,
                                               shot.node.position)),
                                    shot.knock),
                                source: source, area: true)
                        }
                        if a4Evolved.contains(.nieve) {
                            a4AddZone(center: shot.node.position,
                                      radius: shot.splash * 0.8, dps: 6,
                                      life: 1.6, kind: "nieve")
                        }
                    } else {
                        enemy.slowTimer = max(enemy.slowTimer, shot.slow)
                        if shot.stun > 0 && enemy.miniBoss == nil
                            && enemy.kind != .chef {
                            enemy.stunTimer = max(enemy.stunTimer, shot.stun)
                        }
                        applyDamage(enemy, shot.damage,
                                    knockback: vScale(vNorm(shot.velocity),
                                                      shot.knock),
                                    source: source)
                    }
                    if shot.pierce > 0 {
                        shot.pierce -= 1
                        shot.damage *= 0.8
                    } else {
                        shot.dead = true; anyDead = true
                        shot.node.removeFromParent()
                    }
                    break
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
        once("storm", at: 150) {   // 2:30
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
        once("fire", at: 450) {   // 7:30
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
                    gainXP(60)
                    showBanner("¡FUEGO APAGADO!", sub: "La granja respira. Premio ganado",
                               color: Palette.green)
                    sound.play("cofre", minInterval: 0)
                }
            }
        }
        once("fullmoon", at: 1350) {   // 22:30
            a4FullMoonUntil = elapsed + 35
            showBanner("¡LUNA LLENA!", sub: "Todo corre. El maíz vale más",
                       color: Palette.cream)
            sound.play("horn", minInterval: 0, volume: 0.8)
        }
        once("bulls", at: 1050) {   // 17:30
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
    // MARK: Smoke sin mascotas / ranged armado (CI obligatorio)
    //
    // Estos ejercicios NO fuerzan `enemy.ranged = true`: nacen por el
    // spawn real en el minuto 0 y tienen que telegrafiar (línea de mira
    // + marca) y disparar de verdad. Si alguien vuelve a esconder el
    // ranged tras azar/minuto/cap de vivos, CLUCK_RANGED_FALLO tumba CI.
    // Si vuelve una mascota/compañero al mundo, CLUCK_NOPET_FALLO.

    func smokeWorldHasPetNode() -> Bool {
        func scan(_ node: SKNode) -> Bool {
            if let name = node.name?.lowercased(),
               name.contains("pet") || name.contains("companion")
                || name.contains("companero") || name.contains("kuku") {
                return true
            }
            return node.children.contains(where: scan)
        }
        return scan(worldNode)
    }

    func smokeRangedShot(_ enemy: Enemy)
        -> (telegraph: Bool, mark: Bool, fired: Bool, attackFrame: Bool) {
        enemy.hp = 99999; enemy.maxHP = 99999
        enemy.rangedCooldown = 0
        invulnTimer = max(invulnTimer, 10)
        var sawTelegraph = false
        var sawMark = false
        var sawAttack = false
        for _ in 0..<180 {
            updateEnemies(dt: 0.016)
            a4UpdateEnemyShots(dt: 0.016)
            if enemy.rangedTelegraph > 0 {
                sawTelegraph = true
                if enemy.rangedMark?.parent != nil
                    && enemy.rangedTargetMark?.parent != nil {
                    sawMark = true
                }
            }
            if enemy.animFrame == 12 || enemy.animFrame == 13
                || enemy.attackAnimTimer > 0 {
                sawAttack = true
            }
            if enemy.rangedShotsFired > 0 { break }
        }
        return (sawTelegraph, sawMark, enemy.rangedShotsFired > 0, sawAttack)
    }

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

        // Solo con cada personaje: arranca y NO existe botón de ataque
        // especial (ni id activable ni etiqueta en el HUD). // nospecial-smoke
        a4Coop = false
        var noSpecialOK = !a4Activate("a4Special1") // nospecial-smoke
            && !a4Activate("a4Special2") // nospecial-smoke
        for character in CharacterID.allCases {
            a4P1Character = character
            startGame(); smokeCleanField(); elapsed = 200
            let dummy = spawnEnemy(kind: .rat,
                                   at: CGPoint(x: playerNode.position.x + 150,
                                               y: playerNode.position.y))
            dummy.hp = 99999; dummy.maxHP = 99999
            a4RefreshHUD(dt: 0.016)
            func hudHasSpecial(_ node: SKNode) -> Bool { // nospecial-smoke
                if let label = node as? SKLabelNode,
                   (label.text ?? "").uppercased().contains("ESPECIAL") { // nospecial-smoke
                    return true
                }
                return node.children.contains(where: hudHasSpecial) // nospecial-smoke
            }
            noSpecialOK = noSpecialOK && !hudHasSpecial(hudNode) // nospecial-smoke
            let framesOK = animFrames(character.prefix).count == 14
            ok = ok && framesOK && state == .playing
            log.append("\(character.rawValue)=\(framesOK)")
        }
        ok = ok && noSpecialOK; log.append("nospecial=\(noSpecialOK)") // nospecial-smoke

        // Alpha 4.1: ciclo de 12 poses distintas, idle/ataque separados y
        // sin bounce que haga brincar a los terrestres.
        var animOK = true
        for prefix in ["chicken", "cow", "horse", "caona", "sapo", "oveja", "nutria", "pinguino", "fox", "rat", "raccoon", "bat", "chef"] {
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

        // Sapo/Oveja: armas exclusivas pegan de verdad y bobina evoluciona.
        a4P1Character = .sapo; a4Coop = false
        startGame(); smokeCleanField(); elapsed = 200
        weapons = [.lengua: 3, .charco: 3, .chispa: 3, .bobina: 5]
        passives = [.cascara: 2]
        let dummy3 = spawnEnemy(kind: .rat,
                                at: CGPoint(x: playerNode.position.x + 130,
                                            y: playerNode.position.y))
        dummy3.hp = 99999; dummy3.maxHP = 99999
        let dummy4 = spawnEnemy(kind: .rat,
                                at: CGPoint(x: playerNode.position.x + 210,
                                            y: playerNode.position.y))
        dummy4.hp = 99999; dummy4.maxHP = 99999
        cooldowns = [:]
        a4UpdateNewWeapons(dt: 0.016)
        let evoBobina = a4AvailableEvolution()
        if let evoBobina = evoBobina { applyChoice(evoBobina) }
        let sapoOvejaOK = dummy3.hp < 99999 && dummy4.hp < 99999
            && a4Evolved.contains(.bobina)
            && CharacterID.allCases.count >= 11
        ok = ok && sapoOvejaOK; log.append("sapoOveja=\(sapoOvejaOK)")


        // Nutria: canon de agua + lanza pegan de verdad, agua evoluciona
        // con Corazon N2 y no aparece mascota ni boton especial.
        a4P1Character = .nutria; a4Coop = false
        startGame(); smokeCleanField(); elapsed = 200
        weapons = [.agua: 5, .lanza: 3]
        passives = [.corazon: 2]
        let evoAgua = a4AvailableEvolution()
        if let evoAgua = evoAgua { applyChoice(evoAgua) }
        let dummyN = spawnEnemy(kind: .rat,
                                at: CGPoint(x: playerNode.position.x + 170,
                                            y: playerNode.position.y))
        dummyN.hp = 99999; dummyN.maxHP = 99999
        cooldowns = [:]
        a4UpdateNewWeapons(dt: 0.016)
        for _ in 0..<30 { a4UpdateEnemyShots(dt: 0.016) }
        let nutriaOK = dummyN.hp < 99999 && dummyN.slowTimer > 0
            && a4Evolved.contains(.agua)
            && a4EvolutionName(.lanza) == "LANZA DEL CAIMÁN"
            && CharacterID.nutria.startingWeapon == .agua
            && !smokeWorldHasPetNode()
        ok = ok && nutriaOK; log.append("nutria=\(nutriaOK)")
        print("CLUCK_NUTRIA_\(nutriaOK ? "ok" : "FALLO") hp=\(dummyN.hp) slow=\(dummyN.slowTimer) evoAgua=\(a4Evolved.contains(.agua)) roster=\(CharacterID.allCases.count)")

        // Pinguino: hielo perfora y frena, nieve salpica, hielo
        // evoluciona con Cascara N2 y en co-op pega como P2.
        // Sin mascota ni boton especial.
        a4P1Character = .pinguino; a4Coop = false
        startGame(); smokeCleanField(); elapsed = 200
        weapons = [.hielo: 5, .nieve: 3]
        passives = [.cascara: 2]
        let evoHielo = a4AvailableEvolution()
        if let evoHielo = evoHielo { applyChoice(evoHielo) }
        let dummyP = spawnEnemy(kind: .rat,
                                at: CGPoint(x: playerNode.position.x + 150,
                                            y: playerNode.position.y))
        dummyP.hp = 99999; dummyP.maxHP = 99999
        let dummyP2 = spawnEnemy(kind: .rat,
                                 at: CGPoint(x: playerNode.position.x + 230,
                                             y: playerNode.position.y))
        dummyP2.hp = 99999; dummyP2.maxHP = 99999
        cooldowns = [:]
        a4UpdateNewWeapons(dt: 0.016)
        for _ in 0..<40 { a4UpdateEnemyShots(dt: 0.016) }
        let pinguinoSoloOK = dummyP.hp < 99999 && dummyP.slowTimer > 0
            && dummyP2.hp < 99999
            && a4Evolved.contains(.hielo)
            && a4EvolutionName(.nieve) == "VENTISCA DEL CORRAL"
            && CharacterID.pinguino.startingWeapon == .hielo
            && animFrames(CharacterID.pinguino.prefix).count == 14
            && !smokeWorldHasPetNode()
        a4Coop = true; a4P1Character = .sapo; a4P2Character = .pinguino
        startGame(); smokeCleanField(); elapsed = 200
        weapons = [.hielo: 3, .nieve: 3]
        let dummyCoop = spawnEnemy(
            kind: .rat,
            at: CGPoint(x: a4P2Node.position.x + 150,
                        y: a4P2Node.position.y))
        dummyCoop.hp = 99999; dummyCoop.maxHP = 99999
        cooldowns = [:]
        a4UpdateNewWeapons(dt: 0.016)
        for _ in 0..<40 { a4UpdateEnemyShots(dt: 0.016) }
        let pinguinoOK = pinguinoSoloOK && dummyCoop.hp < 99999
        ok = ok && pinguinoOK; log.append("pinguino=\(pinguinoOK)")
        print("CLUCK_PINGUINO_\(pinguinoOK ? "ok" : "FALLO") hp=\(dummyP.hp) hp2=\(dummyP2.hp) slow=\(dummyP.slowTimer) evoHielo=\(a4Evolved.contains(.hielo)) coopHp=\(dummyCoop.hp) roster=\(CharacterID.allCases.count)")

        // Ranged armado SIN forzar el flag y en el minuto 0: zorro con
        // rifle y rata con honda telegrafían (línea+marca) y disparan.
        smokeCleanField(); elapsed = 0
        a52SpawnSeenByKind = [:]
        let fox = spawnEnemy(kind: .fox,
                             at: CGPoint(x: playerNode.position.x,
                                         y: playerNode.position.y + 260))
        let foxShot = smokeRangedShot(fox)
        smokeCleanField(); elapsed = 0
        a52SpawnSeenByKind = [:]
        let rat = spawnEnemy(kind: .rat,
                             at: CGPoint(x: playerNode.position.x,
                                         y: playerNode.position.y + 220))
        let ratShot = smokeRangedShot(rat)
        // Cap de tiradores simultáneos (solo/co-op/Luna), no de existencia.
        let savedRunMode = runMode
        a4Coop = false; runMode = .normal
        let capSolo = a4RangedTelegraphCap == 2 && a4RangedShotCap == 6
        a4Coop = true
        let capCoop = a4RangedTelegraphCap == 3 && a4RangedShotCap == 9
        runMode = .bloodMoon
        let capCoopLuna = a4RangedTelegraphCap == 4 && a4RangedShotCap == 11
        a4Coop = false
        let capLuna = a4RangedTelegraphCap == 3 && a4RangedShotCap == 8
        runMode = savedRunMode; a4Coop = false
        smokeCleanField(); elapsed = 0
        a52SpawnSeenByKind = [:]
        var capRats: [Enemy] = []
        for i in 0..<8 {
            let capRat = spawnEnemy(
                kind: .fox,
                at: CGPoint(x: playerNode.position.x + CGFloat(i % 3 - 1) * 60,
                            y: playerNode.position.y + 220))
            capRat.rangedCooldown = 0
            capRats.append(capRat)
        }
        updateEnemies(dt: 0.016)
        let aimingNow = capRats.filter { $0.rangedTelegraph > 0 }.count
        let rangedOK = fox.rangedWeapon == .rifle && rat.rangedWeapon == .slingshot
            && foxShot.telegraph && foxShot.mark && foxShot.fired && foxShot.attackFrame
            && ratShot.telegraph && ratShot.mark && ratShot.fired
            && capSolo && capCoop && capLuna && capCoopLuna
            && aimingNow == 2
            && capRats.filter { $0.ranged }.count < capRats.count
        ok = ok && rangedOK
        log.append("ranged=\(rangedOK) foxShots=\(fox.rangedShotsFired) ratShots=\(rat.rangedShotsFired) aiming=\(aimingNow)")

        // Eventos + brújula.
        smokeCleanField(); state = .playing; worldNode.isPaused = false
        smokeMode = false
        a4EventDone = []
        elapsed = 151; a4UpdateEvents()
        elapsed = 451; a4UpdateEvents()
        elapsed = 1051; a4UpdateEvents()
        elapsed = 1351; a4UpdateEvents()
        a4RefreshHUD(dt: 0.016)
        smokeMode = true
        let eventsOK = a4EventDone.count == 4 && !a4Compass.isHidden
        ok = ok && eventsOK; log.append("events=\(a4EventDone.count) compass=\(!a4Compass.isHidden)")

        // Co-op: selección, dos joysticks lógicos, down/revive, pausa/exit.
        a4Coop = true; a4P1Character = .nutria; a4P2Character = .oveja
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
            && !a4Activate("a4Special1") && !a4Activate("a4Special2") // nospecial-smoke
        clearOverlay(); worldNode.isPaused = false; state = .playing
        let coopOK = p2Moved && reviveOK && pauseOK
        ok = ok && coopOK; log.append("coop=\(coopOK) p2move=\(p2Moved) revive=\(reviveOK)")

        // Luna + desbloqueo Caona sin tocar save real en smoke:
        // override ya está activo; se verifica configuración, no persistencia.
        selectedMode = .bloodMoon
        a4Coop = false; a4P1Character = .caona
        startGame(); smokeCleanField()
        // Caona jugable en Luna, sola: macana en mano, cero mascota.
        let lunaOK = isBloodRun && a4IsUnlocked(.caona)
            && state == .playing && weaponLevel(.macana) == 1
            && !smokeWorldHasPetNode() && chicks.isEmpty
        ok = ok && lunaOK; log.append("lunaCaona=\(lunaOK)")
        selectedMode = .normal
        a4Coop = false; a4P1Character = .pollo; a4P2Character = .pollo
        a4SmokeUnlockOverride = false
        print("CLUCK_A4_\(ok ? "ok" : "FALLO") \(log.joined(separator: " "))")
        print("SMOKE-APP: A4 \(ok ? "ok" : "FALLO") \(log.joined(separator: " "))")
    }
}
