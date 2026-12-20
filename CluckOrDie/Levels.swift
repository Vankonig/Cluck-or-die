import SpriteKit
import UIKit

// MARK: - Niveles 1-7 (William, Alpha 5.1 local)
//
// 1 La Granja · 2 El Maizal · 3 La Carnicería · 4 La Ceiba ·
// 5 Cementerio de la Granja · 6 Río de Borikén · 7 Cocina del Chef.
// Cadena de desbloqueo jugando (sin monedas): sobrevivir/ganar el nivel
// anterior abre el siguiente; el jefe final de cada nivel cae a las 30:00
// y su derrota es la victoria del nivel (El Chef solo es jefe final en
// Granja/Maizal/Cocina; en el resto no aparece). Sin mascotas ni
// compañeros: los enemigos de nivel son enemigos, no aliados.
//
// Este archivo concentra lo nuevo para no pisar el menú de inicio, las
// mascotas/ranged ni la animación que se tocan en paralelo. Alpha5.swift
// solo llama a los ganchos lvl* desde sus interruptores existentes.

extension A5Level {
    var number: Int {
        switch self {
        case .granja: return 1
        case .maizal: return 2
        case .carniceria: return 3
        case .ceiba: return 4
        case .cementerio: return 5
        case .rio: return 6
        case .cocina: return 7
        }
    }
    var bossName: String {
        switch self {
        case .granja, .maizal, .cocina: return "EL CHEF"
        case .carniceria: return "EL CARNICERO"
        case .ceiba: return "EL QUEBRANTADOR"
        case .cementerio: return "LA LLORONA"
        case .rio: return "EL CAIMÁN DE BORIKÉN"
        }
    }
    /// Tipo de jefe A5 ("" = El Chef, que vive en GameScene como `boss`).
    var bossKind: String {
        switch self {
        case .granja, .maizal, .cocina: return ""
        case .carniceria: return "carnicero"
        case .ceiba: return "quebrantador"
        case .cementerio: return "llorona"
        case .rio: return "caiman"
        }
    }
    var next: A5Level? {
        A5Level.allCases.first { $0.number == number + 1 }
    }
    var iconName: String {
        switch self {
        case .granja: return "barn"
        case .maizal: return "corn_stalk"
        case .carniceria: return "butcher_table"
        case .ceiba: return "ceiba_tree"
        case .cementerio: return "lvl_tombstone"
        case .rio: return "lvl_palm"
        case .cocina: return "lvl_stove"
        }
    }
}

extension GameScene {

    // MARK: Desbloqueo jugando (cadena 1 -> 7, con migración Alpha 5)

    func lvlUnlocked(_ level: A5Level) -> Bool {
        let d = UserDefaults.standard
        if level == .granja { return true }
        if d.bool(forKey: "cluck.a5.unlock.\(level.rawValue)") { return true }
        let normal = loadRecords(.normal)
        let blood = loadRecords(.bloodMoon)
        let bestTime = max(normal.time, blood.time)
        let victories = normal.victories + blood.victories
        // Migración 5.1 (una vez): puertas viejas 4:00/6:00 conservadas.
        if !d.bool(forKey: "cluck.a51.levelMigration") {
            d.set(true, forKey: "cluck.a51.levelMigration")
            if bestTime >= 240 || victories > 0 {
                d.set(true, forKey: "cluck.a5.unlock.maizal")
            }
            if bestTime >= 360 || victories > 0 {
                d.set(true, forKey: "cluck.a5.unlock.carniceria")
            }
            if d.bool(forKey: "cluck.a5.unlock.\(level.rawValue)") {
                return true
            }
        }
        switch level {
        case .granja:
            return true
        case .maizal:
            // Migración: quien ya tenía Carnicería/Ceiba no pierde el Maizal.
            return bestTime >= 600 || victories > 0
                || d.bool(forKey: "cluck.a5.unlock.carniceria")
                || d.bool(forKey: "cluck.a5.unlock.ceiba")
        case .carniceria:
            return bestTime >= 900 || victories > 0
                || d.bool(forKey: "cluck.a5.unlock.ceiba")
        case .ceiba:
            return d.integer(forKey: "cluck.a5.stat.carnicero") > 0
        case .cementerio:
            return d.integer(forKey: "cluck.a5.stat.quebrantador") > 0
        case .rio:
            return d.integer(forKey: "cluck.a5.stat.llorona") > 0
        case .cocina:
            return d.integer(forKey: "cluck.a5.stat.caiman") > 0
        }
    }

    /// Al cerrar la corrida: sobrevivir abre el siguiente en 1 y 2;
    /// ganar cualquier nivel abre el siguiente de la cadena.
    func lvlEndUnlocks(victory: Bool) {
        if a5RunLevel == .granja && (elapsed >= 600 || victory) {
            a5UnlockLevel(.maizal, announce: false)
        }
        if a5RunLevel == .maizal && (elapsed >= 900 || victory) {
            a5UnlockLevel(.carniceria, announce: false)
        }
        if victory, let next = a5RunLevel.next {
            a5UnlockLevel(next, announce: false)
        }
        // La pantalla final no debe decir "El Chef en pie" en niveles
        // cuyo jefe final no es El Chef.
        if a5RunLevel.bossKind != "" { bossSpawned = boss != nil }
    }

    func lvlStartRun() {
        // El jefe final de 3/4/5/6 es el del nivel: El Chef no entra.
        // bossWarned/bossSpawned se fuerzan en lvlMaybeSpawnBosses para
        // que el reloj no nazca en rojo.
        if a5RunLevel == .cocina {
            a5CarniceroDone = false   // aquí: "Chef potenciado ya aplicado"
        }
        lvlClearLevelProps()
        lvlSweepFarmProps()
    }

    // MARK: Menú NIVELES (7 tarjetas que caben sin scroll)

    func lvlShowLevels() {
        a5CurrentScreenRaw = "levels"
        let unlockedCount = A5Level.allCases.filter { lvlUnlocked($0) }.count
        let shell = a5ScreenShell(
            title: "NIVELES",
            sub: "Desbloqueados \(unlockedCount)/7 · gana un nivel para abrir el siguiente")
        let w = size.width
        let topY = shell.top - 92
        let bottomY = shell.bottom + 72
        let cardH = min(92, max(58, (topY - bottomY) / 7 - 8))
        var y = topY
        for level in A5Level.allCases {
            let unlocked = lvlUnlocked(level)
            let isSelected = a5SelectedLevel == level
            let panel = makePanel(width: w - 28, height: cardH,
                                  fill: isSelected ? Palette.panelSoft : Palette.panel,
                                  stroke: isSelected ? Palette.gold : Palette.goldDark,
                                  radius: 14, lineWidth: isSelected ? 3 : 1.6)
            panel.position = CGPoint(x: 0, y: y - cardH / 2)
            panel.zPosition = 1
            overlayNode.addChild(panel)
            let icon = makeSprite(a4Icon(level.iconName, fallback: "barn"),
                                  size: min(58, cardH - 14))
            icon.position = CGPoint(x: -w / 2 + 52, y: panel.position.y)
            icon.zPosition = 2
            if !unlocked {
                icon.color = .black
                icon.colorBlendFactor = 0.65
                icon.alpha = 0.7
            }
            overlayNode.addChild(icon)
            let textCenter = 26
            let name = makeLabel(unlocked ? level.name : "🔒 \(level.name)",
                                 size: 15,
                                 color: unlocked ? Palette.cream : Palette.dimText,
                                 maxWidth: w - 196)
            place(name, at: CGPoint(x: CGFloat(textCenter),
                                    y: panel.position.y + cardH / 2 - 20))
            name.zPosition = 2
            overlayNode.addChild(name)
            let detailText = unlocked
                ? "\(level.detail) Evento 5 · mini 10 · final 30:00: \(level.bossName)."
                : level.unlockText
            let detail = makeTextBlock(detailText, size: 13,
                                       color: unlocked ? Palette.dimText : Palette.gold,
                                       font: Fonts.demi,
                                       maxWidth: w - 128,
                                       maxHeight: cardH - 34)
            detail.position = CGPoint(x: 39,
                                      y: panel.position.y - 12)
            detail.zPosition = 2
            overlayNode.addChild(detail)
            let badge = makeLabel(isSelected ? "ELEGIDO"
                                      : (unlocked ? "x\(String(format: "%.2f", level.coinMult)) 🪙" : "🔒"),
                                  size: 12, color: Palette.gold, align: .right)
            place(badge, at: CGPoint(x: w / 2 - 28,
                                     y: panel.position.y + cardH / 2 - 20))
            badge.zPosition = 2
            overlayNode.addChild(badge)
            let hit = SKNode()
            hit.addChild(SKSpriteNode(color: .clear,
                                      size: CGSize(width: w - 28, height: cardH)))
            hit.position = panel.position
            hit.zPosition = 4
            overlayNode.addChild(hit)
            buttons.append((id: "a5Level-\(level.rawValue)", node: hit))
            y -= cardH + 8
        }
    }

    // MARK: Props de nivel con colisión real (Prop + propsByChunk)

    /// Registra un prop de nivel en el mismo sistema de colisión del
    /// campo: bloquea jugador/enemigos (y proyectiles si blocks=true).
    @discardableResult
    func lvlRegisterProp(node: SKNode, sprite: SKSpriteNode, center: CGPoint,
                         radius: CGFloat = 0, rect: CGRect? = nil,
                         kind: String, solid: Bool = true,
                         blocksProjectiles: Bool = true) -> Prop {
        let prop = Prop(id: "lvl-\(kind)-\(Int(center.x)),\(Int(center.y))",
                        kind: "lvl_\(kind)", chunk: chunkKey(for: center),
                        sprite: sprite, center: center)
        prop.node.position = center
        prop.radius = radius
        prop.rect = rect
        prop.solid = solid
        prop.blocksProjectiles = blocksProjectiles
        node.removeFromParent()
        prop.node.addChild(node)
        node.position = .zero
        let shadow = makeShadow(width: rect.map { $0.width * 0.92 }
                                ?? (radius * 2.4 + 20))
        shadow.position = CGPoint(x: 0, y: -4)
        prop.node.addChild(shadow)
        prop.shadowNode = shadow
        applyPropDepth(prop, z: (depthZ(forY: center.y) * 2).rounded() / 2)
        worldNode.addChild(prop.node)
        props.append(prop)
        propsByChunk[prop.chunk, default: []].append(prop)
        a5EnvNodes.append(prop.node)
        return prop
    }

    func lvlClearLevelProps() {
        let mine = props.filter { $0.id.hasPrefix("lvl-") }
        if mine.isEmpty { return }
        for prop in mine { prop.node.removeFromParent() }
        props.removeAll { $0.id.hasPrefix("lvl-") }
        for key in Array(propsByChunk.keys) {
            propsByChunk[key]?.removeAll { $0.id.hasPrefix("lvl-") }
            if propsByChunk[key]?.isEmpty == true { propsByChunk[key] = nil }
        }
        a5EnvNodes.removeAll { node in mine.contains { $0.node === node } }
    }

    func lvlRemoveProp(near point: CGPoint) {
        guard let prop = props.filter({ $0.id.hasPrefix("lvl-") })
            .min(by: { vDist($0.center, point) < vDist($1.center, point) }),
              vDist(prop.center, point) < 90 else { return }
        prop.node.removeFromParent()
        props.removeAll { $0 === prop }
        propsByChunk[prop.chunk]?.removeAll { $0 === prop }
        a5EnvNodes.removeAll { $0 === prop.node }
    }

    /// Fuera granero/cercas/tractor de los niveles que no son la granja:
    /// la Cocina no tiene un granero en mitad de la sala. Los pajares se
    /// quedan (botín) salvo en interiores, donde serían absurdos.
    func lvlSweepFarmProps() {
        let remove: Set<String>
        switch a5RunLevel {
        case .granja, .maizal:
            return
        case .carniceria, .cocina:
            remove = ["barn", "fence_h", "fence_v", "tree", "tractor",
                      "well", "rock", "hay"]
        case .ceiba, .cementerio, .rio:
            remove = ["barn", "fence_h", "fence_v", "tractor", "well"]
        }
        let doomed = props.filter { remove.contains($0.kind) }
        if doomed.isEmpty { return }
        for prop in doomed { prop.node.removeFromParent() }
        props.removeAll { remove.contains($0.kind) }
        for key in Array(propsByChunk.keys) {
            propsByChunk[key]?.removeAll { remove.contains($0.kind) }
            if propsByChunk[key]?.isEmpty == true { propsByChunk[key] = nil }
        }
    }

    // MARK: Enemigos propios de los niveles 5-7 (armados según su arte)

    func lvlSpawnGhostRat(at point: CGPoint) -> Enemy {
        let enemy = spawnEnemy(kind: .rat, at: point, allowElite: false)
        a4ArmEnemy(enemy, weapon: .slingshot)   // rata fantasma: honda
        enemy.hp *= 1.25; enemy.maxHP = enemy.hp
        a5Restyle(enemy, prefix: "rat",
                  tint: SKColor(red: 0.78, green: 0.92, blue: 1, alpha: 1),
                  blend: 0.65, height: 66, badge: "FANTASMA")
        enemy.sprite.alpha = 0.8
        return enemy
    }

    func lvlSpawnGraveGhost(at point: CGPoint) -> Enemy {
        let enemy = spawnEnemy(kind: .bat, at: point, allowElite: false)
        a4ArmEnemy(enemy, weapon: .shadowBolt)
        enemy.hp *= 1.35; enemy.maxHP = enemy.hp
        a5Restyle(enemy, prefix: "shadow",
                  tint: SKColor(red: 0.72, green: 0.85, blue: 1, alpha: 1),
                  blend: 0.45, height: 78, badge: "ESPÍRITU")
        enemy.sprite.alpha = 0.82
        sound.play("ghost", minInterval: 0.3, volume: 0.7)
        return enemy
    }

    func lvlSpawnCrab(at point: CGPoint) -> Enemy {
        let enemy = spawnEnemy(kind: .raccoon, at: point, allowElite: false)
        a4DisarmEnemy(enemy)   // cangrejo: pinzas, cuerpo a cuerpo tanque
        enemy.guardBrokenTimer = 99999
        enemy.guardNode?.isHidden = true
        enemy.hp *= 1.55; enemy.maxHP = enemy.hp
        enemy.speed = 94
        enemy.damage *= 1.2
        a5Restyle(enemy, prefix: "raccoon",
                  tint: SKColor(red: 1, green: 0.42, blue: 0.3, alpha: 1),
                  blend: 0.6, height: 72, badge: "CANGREJO")
        return enemy
    }

    func lvlSpawnFish(at point: CGPoint) -> Enemy {
        let enemy = spawnEnemy(kind: .bat, at: point, allowElite: false)
        a4ArmEnemy(enemy, weapon: .crowSpit)   // pez volador: escupe agua
        enemy.hp *= 1.2; enemy.maxHP = enemy.hp
        enemy.speed *= 1.08
        a5Restyle(enemy, prefix: "bat",
                  tint: SKColor(red: 0.35, green: 0.85, blue: 1, alpha: 1),
                  blend: 0.6, height: 60, badge: "PEZ VOLADOR")
        sound.play("splash", minInterval: 0.4, volume: 0.6)
        return enemy
    }

    func lvlSpawnCook(at point: CGPoint, sousChef: Bool = false) -> Enemy {
        let enemy = spawnEnemy(kind: sousChef ? .fox : .rat, at: point,
                               allowElite: false)
        a4ArmEnemy(enemy, weapon: .cleaver)   // cocinero: cuchillo lanzado
        enemy.hp *= sousChef ? 2.0 : 1.30; enemy.maxHP = enemy.hp
        enemy.damage *= sousChef ? 1.3 : 1.1
        a5Restyle(enemy, prefix: "chef",
                  tint: SKColor(red: 1, green: 0.9, blue: 0.78, alpha: 1),
                  blend: 0.3, height: sousChef ? 88 : 72,
                  badge: sousChef ? "SOUS-CHEF" : "COCINERO")
        return enemy
    }

    // MARK: Jefes finales 5-6 (+ aviso/final unificado a las 30:00)

    func lvlBossDisplayName(_ kind: String) -> String {
        switch kind {
        case "quebrantador": return "EL QUEBRANTADOR"
        case "carnicero": return "EL CARNICERO"
        case "llorona": return "LA LLORONA"
        case "caiman": return "EL CAIMÁN DE BORIKÉN"
        default: return "JEFE FINAL"
        }
    }

    func lvlBossMusic(_ kind: String) -> String {
        switch kind {
        case "quebrantador": return "quebrantador"
        case "carnicero": return "carniceria"
        case "llorona": return "llorona"
        case "caiman": return "caiman"
        default: return a5RunLevel.music
        }
    }

    /// Jefe final del nivel a las 30:00 (aviso 29:00), sin apilar con
    /// mini-jefes ni con el secreto de Luna de las 15:00.
    func lvlMaybeSpawnBosses() {
        if smokeMode { return }
        // Secreto Luna Roja: Quebrantador en el evento de las 15:00
        // fuera de la Ceiba (cofre); espera si un mini sigue en pie.
        if isBloodRun && a5RunLevel != .ceiba && !a5QuebrantadorDone
            && elapsed >= A51Timeline.event2 && a5BossEnemy == nil
            && activeMiniBoss == nil && elapsed >= nextBossEarliest
            && enemies.count < Balance.maxEnemies {
            a5SpawnBoss(kind: "quebrantador")
            return
        }
        let kind = a5RunLevel.bossKind
        if kind.isEmpty { return }   // Granja/Maizal/Cocina: El Chef (GameScene)
        bossWarned = true            // el aviso de sopa no aplica aquí
        if elapsed >= Balance.bossWarnAt { bossSpawned = true }
        let alreadyDone = kind == "quebrantador"
            ? a5QuebrantadorDone : a5CarniceroDone
        if elapsed >= Balance.bossWarnAt && elapsed < Balance.bossAt
            && !alreadyDone
            && !a5AwakenedCells.contains("lvl-boss-warn") {
            a5AwakenedCells.insert("lvl-boss-warn")
            showBanner("ALGO SE ACERCA...",
                       sub: "\(a5RunLevel.bossName) llega a las 30:00. Prepárate.",
                       color: Palette.red)
            sound.play(kind == "llorona" ? "llorona_cry" : "horn",
                       minInterval: 0)
        }
        if elapsed >= Balance.bossAt && !alreadyDone
            && activeMiniBoss == nil && a5BossEnemy == nil
            && elapsed >= nextBossEarliest
            && enemies.count < Balance.maxEnemies {
            a5SpawnBoss(kind: kind)
        }
    }

    /// Jefes nuevos; carnicero/quebrantador siguen en a5SpawnBoss.
    @discardableResult
    func lvlSpawnBoss(kind: String) -> Enemy {
        let angle = randF(0, CGFloat.pi * 2)
        let point = CGPoint(x: playerNode.position.x + cos(angle) * 430,
                            y: playerNode.position.y + sin(angle) * 430)
        let bossEnemy = spawnEnemy(kind: .raccoon, at: point, allowElite: false)
        bossEnemy.elite = false
        bossEnemy.guardBrokenTimer = 99999
        bossEnemy.guardNode?.isHidden = true
        let coopMult = (a4Coop ? 1.60 : 1.0)
            * (isBloodRun ? 1.18 : 1.0) * a51Knobs.boss
        a5CarniceroDone = true   // "jefe final de nivel ya salió" (5 y 6)
        if kind == "llorona" {
            a4ArmEnemy(bossEnemy, weapon: .shadowBolt)
            bossEnemy.hp = 14800 * coopMult
            bossEnemy.speed = 90
            bossEnemy.damage = isBloodRun ? 40 : 36
            bossEnemy.radius = 46
            bossEnemy.xpValue = 90
            a5Restyle(bossEnemy, prefix: "shadow",
                      tint: SKColor(red: 0.82, green: 0.9, blue: 1, alpha: 1),
                      blend: 0.5, height: 205, badge: "★★★")
            bossEnemy.sprite.alpha = 0.92
            showBanner("¡LA LLORONA!",
                       sub: "Su llanto abre las tumbas. Esquiva las manos.",
                       color: Palette.red)
            sound.play("llorona_cry", minInterval: 0)
        } else {   // caiman
            a4ArmEnemy(bossEnemy, weapon: .crowSpit)
            bossEnemy.hp = 15400 * coopMult
            bossEnemy.speed = 94
            bossEnemy.damage = isBloodRun ? 42 : 38
            bossEnemy.radius = 50
            bossEnemy.xpValue = 100
            a5Restyle(bossEnemy, prefix: "raccoon",
                      tint: SKColor(red: 0.3, green: 0.85, blue: 0.42, alpha: 1),
                      blend: 0.62, height: 215, badge: "★★★")
            showBanner("¡EL CAIMÁN DE BORIKÉN!",
                       sub: "La corriente es suya. Pelea desde el puente.",
                       color: Palette.red)
            sound.play("caiman_snap", minInterval: 0)
        }
        bossEnemy.maxHP = bossEnemy.hp
        bossEnemy.rangedCooldown += 1.2
        a5BossEnemy = bossEnemy
        a5BossKindRaw = kind
        a5BossRewarded = false
        a5BossAttackTimer = 2.2
        a5BossSummonStage = 0
        sound.play("horn", minInterval: 0)
        sound.playMusic(lvlBossMusic(kind))
        throttledHaptic(heavyHaptic)
        shake(9)
        return bossEnemy
    }

    /// Fase del jefe (66 %/33 %): refuerzos y peligro según el jefe.
    /// Devuelve true si el tipo es de los nuevos (ya tratado).
    func lvlBossPhase(kind: String, stage: Int, bossEnemy: Enemy) -> Bool {
        let banner: String
        switch kind {
        case "llorona": banner = "¡LA LLORONA LLAMA A LOS MUERTOS!"
        case "caiman": banner = "¡EL CAIMÁN LLAMA A LOS SUYOS!"
        case "carnicero": banner = "¡EL CARNICERO LLAMA A LOS SUYOS!"
        case "quebrantador": banner = "¡EL QUEBRANTADOR LLAMA SOMBRAS!"
        default: return false
        }
        bossEnemy.speed *= stage == 2 ? 1.16 : 1.08
        bossEnemy.damage *= 1.12
        for i in 0..<3 {
            let angle = CGFloat(i) * 2.1 + randF(0, 0.6)
            let point = CGPoint(x: bossEnemy.position.x + cos(angle) * 160,
                                y: bossEnemy.position.y + sin(angle) * 160)
            if enemies.count >= Balance.maxEnemies - 2 { break }
            switch kind {
            case "llorona": _ = lvlSpawnGraveGhost(at: point)
            case "caiman":
                _ = i == 0 ? lvlSpawnCrab(at: point) : lvlSpawnFish(at: point)
            case "quebrantador": _ = a5SpawnSombra(at: point)
            default: _ = a5SpawnCarniceroRanged(at: point)
            }
        }
        showBanner(banner, sub: stage == 2 ? "Está furioso. Aguanta." : "",
                   color: Palette.red)
        sound.play(kind == "llorona" ? "llorona_cry"
                   : (kind == "caiman" ? "caiman_snap" : "horn"),
                   minInterval: 0, volume: 0.85)
        return true
    }

    func lvlBossHazardKind(_ kind: String) -> String {
        switch kind {
        case "quebrantador": return "root"
        case "llorona": return "grave"
        case "caiman": return "splash"
        default: return "saw"
        }
    }

    /// Recompensa de jefes nuevos + victoria si era el jefe final.
    /// Devuelve true si el tipo es nuevo (ya tratado aquí).
    func lvlRewardBoss(kind: String, at point: CGPoint) -> Bool {
        guard kind == "llorona" || kind == "caiman" else { return false }
        burstFeathers(at: point, count: 26, spread: 230)
        spawnRing(at: point, radius: 210, color: Palette.gold,
                  duration: 0.7, lineWidth: 10, fillAlpha: 0.16)
        dropPickup(.chest, at: point)
        let lunaReward = isBloodRun ? 1.5 : 1.0
        if kind == "llorona" {
            a5AddProgress("llorona", 1)
            let coins = Int(300 * lunaReward)
            a5AddCoins(coins, reason: "La Llorona cayó")
            a5UnlockLegendary(for: .cementerio)
            a5UnlockLevel(.rio, announce: false)
            showBanner("¡LLORONA DERROTADA!",
                       sub: "+\(coins) monedas · Nivel 6 Río de Borikén desbloqueado",
                       color: Palette.gold)
        } else {
            a5AddProgress("caiman", 1)
            let coins = Int(350 * lunaReward)
            a5AddCoins(coins, reason: "El Caimán cayó")
            a5UnlockLegendary(for: .rio)
            a5UnlockLevel(.cocina, announce: false)
            showBanner("¡CAIMÁN DERROTADO!",
                       sub: "+\(coins) monedas · Nivel 7 Cocina del Chef desbloqueada",
                       color: Palette.gold)
        }
        sound.play("unlock", minInterval: 0)
        gatedNotify(.success)
        shake(8)
        lvlBossVictory(kind: kind)
        return true
    }

    /// Si el jefe que cayó era el final del nivel, la noche se gana.
    func lvlBossVictory(kind: String) {
        guard !smokeMode, state == .playing, elapsed >= Balance.bossAt - 1,
              a5RunLevel.bossKind == kind, !kind.isEmpty else { return }
        chefFellAt = elapsed
        endRun(victory: true)
    }

    // MARK: Eventos por nivel cada 5 min (William): 5:00 / 15:00 / 25:00
    //
    // Timeline 30 min sin solapes: evento 5 · mini 10 · evento 15 ·
    // mini 20 · evento 25 · jefe final 30. Aviso 30 s antes, riesgo
    // (anillo/peligros del nivel) y recompensa visible: 5:00 corazón+
    // imán+30 monedas, 15:00 cofre custodiado, 25:00 escudo+corazón+
    // 60 monedas. En Luna Roja el evento de las 15:00 ES el Quebrantador
    // secreto (cofre), salvo en la Ceiba. Si un jefe sigue en pie, el
    // evento espera: nunca se apila con mini/final.

    func lvlEventName(tag: String) -> String {
        switch (a5RunLevel, tag) {
        case (.granja, "5"): return "¡ZORROS DEL GRANERO!"
        case (.granja, "15"): return "¡EL CORRAL SE REBELA!"
        case (.granja, "25"): return "¡LA GRANJA ENTERA!"
        case (.maizal, "5"): return "¡CUERVADA!"
        case (.maizal, "15"): return "¡ESPANTAPÁJAROS!"
        case (.maizal, "25"): return "¡CUERVADA MAYOR!"
        case (.carniceria, "5"): return "¡FREEZER ABIERTO!"
        case (.carniceria, "15"): return "¡CARNICEROS EN FILA!"
        case (.carniceria, "25"): return "¡SIERRAS LOCAS!"
        case (.ceiba, "5"): return "LOS COQUÍES CANTAN"
        case (.ceiba, "15"): return "¡SOMBRAS DE LA CEIBA!"
        case (.ceiba, "25"): return "¡RAÍCES FURIOSAS!"
        case (.cementerio, "5"): return "¡LAS TUMBAS SE ABREN!"
        case (.cementerio, "15"): return "¡EL LLANTO SE ACERCA!"
        case (.cementerio, "25"): return "¡NOCHE DE MUERTOS!"
        case (.rio, "5"): return "¡CRECIDA DEL RÍO!"
        case (.rio, "15"): return "¡CANGREJADA!"
        case (.rio, "25"): return "¡EL RÍO SE REBELA!"
        case (.cocina, "5"): return "¡LAS OLLAS HIERVEN!"
        case (.cocina, "15"): return "¡A LA ORDEN!"
        case (.cocina, "25"): return "¡EL SOUS-CHEF!"
        default: return "¡EVENTO!"
        }
    }

    func lvlTimedEvents() {
        if frameCount % 30 == 0 { lvlSweepFarmProps() }
        if smokeMode || state != .playing { return }
        let marks: [(Double, String)] = [(300, "5"), (900, "15"), (1500, "25")]
        for (at, tag) in marks {
            let warnKey = "lvl-evt-warn-\(a5RunLevel.rawValue)-\(tag)"
            if elapsed >= at - A51Timeline.warnBefore && elapsed < at
                && !a5AwakenedCells.contains(warnKey) {
                a5AwakenedCells.insert(warnKey)
                let secret = tag == "15" && isBloodRun && a5RunLevel != .ceiba
                showBanner(secret ? "LA LUNA ROJA SE MUEVE..."
                                  : "EVENTO EN 30 SEGUNDOS",
                           sub: secret
                               ? "Algo secreto llega a las 15:00. Trae un cofre."
                               : "\(lvlEventName(tag: tag)) a las \(formatTime(at))",
                           color: Palette.gold)
                sound.play("horn", minInterval: 0, volume: 0.7)
            }
            guard elapsed >= at else { continue }
            let key = "lvl-evt-\(a5RunLevel.rawValue)-\(tag)"
            if a5AwakenedCells.contains(key) { continue }
            // Sin solape: con mini/final/secreto en pie, el evento espera.
            if activeMiniBoss != nil || a5BossEnemy != nil || boss != nil {
                continue
            }
            a5AwakenedCells.insert(key)
            // Luna 15:00 fuera de Ceiba: el evento es el secreto.
            if tag == "15" && isBloodRun && a5RunLevel != .ceiba { continue }
            lvlFireEvent(tag: tag)
        }
    }

    /// Recompensa del evento, custodiada por su propio riesgo.
    func lvlEventReward(tag: String) {
        let player = playerNode.position
        switch tag {
        case "5":
            dropPickup(.heart, at: vAdd(player, CGPoint(x: 70, y: 0)))
            dropPickup(.magnet, at: vAdd(player, CGPoint(x: -70, y: 0)))
            a5AddCoins(30, reason: "Evento 5:00")
        case "15":
            dropPickup(.chest, at: vAdd(player, CGPoint(x: 0, y: 90)))
        default:
            dropPickup(.shield, at: vAdd(player, CGPoint(x: 70, y: 0)))
            dropPickup(.heart, at: vAdd(player, CGPoint(x: -70, y: 0)))
            a5AddCoins(60, reason: "Evento 25:00")
        }
    }

    func lvlFireEvent(tag: String) {
        let player = playerNode.position
        let hazardDamage = 20 * a51Knobs.damage
            * (isBloodRun ? 1.15 : 1.0)
        func ring(_ n: Int, _ make: (CGPoint) -> Void) {
            for i in 0..<n {
                if enemies.count >= Balance.maxEnemies { break }
                let angle = CGFloat(i) * 6.283 / CGFloat(max(1, n))
                make(CGPoint(x: player.x + cos(angle) * 380,
                             y: player.y + sin(angle) * 380))
            }
        }
        func hazards(_ n: Int, kind: String) {
            for _ in 0..<n {
                a5SpawnHazard(at: vAdd(player, CGPoint(x: randF(-260, 260),
                                                       y: randF(-260, 260))),
                              radius: 92, kind: kind,
                              telegraph: 1.0, damage: hazardDamage)
            }
        }
        showBanner(lvlEventName(tag: tag),
                   sub: tag == "15" ? "Sobrevive: hay un cofre custodiado."
                       : "Riesgo y recompensa, campeón.",
                   color: Palette.red)
        switch (a5RunLevel, tag) {
        case (.granja, "5"):
            ring(6) { _ = spawnEnemy(kind: .fox, at: $0, allowElite: false) }
        case (.granja, "15"):
            ring(8) { _ = spawnEnemy(kind: .fox, at: $0, allowElite: false) }
            ring(4) { _ = spawnEnemy(kind: .raccoon, at: $0, allowElite: false) }
        case (.granja, "25"):
            ring(10) { _ = spawnEnemy(kind: .fox, at: $0, allowElite: false) }
            ring(6) { _ = spawnEnemy(kind: .bat, at: $0, allowElite: false) }
        case (.maizal, "5"):
            ring(5) { _ = a5SpawnCrow(at: $0) }
        case (.maizal, "15"):
            ring(6) { _ = a5SpawnCrow(at: $0) }
            ring(4) { _ = spawnEnemy(kind: .raccoon, at: $0, allowElite: false) }
        case (.maizal, "25"):
            ring(8) { _ = a5SpawnCrow(at: $0) }
            ring(5) { _ = spawnEnemy(kind: .fox, at: $0, allowElite: false) }
        case (.carniceria, "5"):
            sound.play("freezer", minInterval: 0)
            for enemy in enemies where !enemy.dead && enemy.miniBoss == nil {
                enemy.slowTimer = max(enemy.slowTimer, 2.5)
            }
            ring(2) { _ = a5SpawnCarniceroRanged(at: $0) }
        case (.carniceria, "15"):
            ring(5) { _ = a5SpawnCarniceroRanged(at: $0) }
        case (.carniceria, "25"):
            hazards(5, kind: "saw")
            ring(4) { _ = a5SpawnCarniceroRanged(at: $0) }
        case (.ceiba, "5"):
            sound.play("coqui", minInterval: 0)
            hp = min(maxHP, hp + 14)
            ring(3) { _ = a5SpawnSombra(at: $0) }
        case (.ceiba, "15"):
            ring(6) { _ = a5SpawnSombra(at: $0) }
        case (.ceiba, "25"):
            hazards(5, kind: "root")
            ring(5) { _ = a5SpawnSombra(at: $0) }
        case (.cementerio, "5"):
            sound.play("grave", minInterval: 0)
            ring(3) { _ = lvlSpawnGraveGhost(at: $0) }
        case (.cementerio, "15"):
            sound.play("llorona_cry", minInterval: 0, volume: 0.7)
            hazards(3, kind: "grave")
            ring(4) { _ = lvlSpawnGhostRat(at: $0) }
        case (.cementerio, "25"):
            ring(6) { _ = lvlSpawnGhostRat(at: $0) }
            ring(4) { _ = lvlSpawnGraveGhost(at: $0) }
        case (.rio, "5"):
            sound.play("river", minInterval: 0)
            a5Weather = "crecida"
            a5WeatherTimer = max(a5WeatherTimer, 25)
            ring(3) { _ = lvlSpawnFish(at: $0) }
        case (.rio, "15"):
            ring(4) { _ = lvlSpawnCrab(at: $0) }
            ring(3) { _ = lvlSpawnFish(at: $0) }
        case (.rio, "25"):
            ring(5) { _ = lvlSpawnFish(at: $0) }
            ring(3) { _ = lvlSpawnCrab(at: $0) }
        case (.cocina, "5"):
            sound.play("pot_boil", minInterval: 0)
            hazards(3, kind: "fire")
            ring(2) { _ = lvlSpawnCook(at: $0) }
        case (.cocina, "15"):
            ring(4) { _ = lvlSpawnCook(at: $0) }
            hazards(2, kind: "fire")
        case (.cocina, "25"):
            _ = lvlSpawnCook(at: spawnPosition(margin: 80), sousChef: true)
            ring(4) { _ = lvlSpawnCook(at: $0) }
        default:
            break
        }
        // Luna Roja: manada extra en los eventos de 5:00 y 25:00.
        if isBloodRun && tag != "15" {
            ring(tag == "5" ? 4 : 6) {
                _ = spawnEnemy(kind: .rat, at: $0, allowElite: false)
            }
        }
        lvlEventReward(tag: tag)
        sound.play("horn", minInterval: 0, volume: 0.8)
    }

    // MARK: Entorno 5 · Cementerio de la Granja

    func lvlUpdateCementerio(dt: Double, force: Bool) {
        lvlTimedEvents()
        let cellSize: CGFloat = 560
        let player = playerNode.position
        let centerX = Int(floor(player.x / cellSize))
        let centerY = Int(floor(player.y / cellSize))
        let key = "cementerio-\(centerX),\(centerY)"
        if force || key != a5EnvCellKey {
            a5EnvCellKey = key
            lvlClearLevelProps()
            for node in a5EnvNodes { node.removeFromParent() }
            a5EnvNodes = []
            for dx in -1...1 {
                for dy in -1...1 {
                    let cx = centerX + dx
                    let cy = centerY + dy
                    let hash = a5CellHash(cx, cy, 71)
                    let origin = CGPoint(x: CGFloat(cx) * cellSize,
                                         y: CGFloat(cy) * cellSize)
                    func spot(_ salt: UInt64, _ margin: CGFloat = 110) -> CGPoint {
                        CGPoint(x: origin.x + margin
                                    + CGFloat((hash >> salt) % 340),
                                y: origin.y + margin
                                    + CGFloat((hash >> (salt + 7)) % 340))
                    }
                    // Lápida sólida.
                    let tomb = spot(0)
                    if vDist(tomb, .zero) > 300 {
                        let node = SKNode()
                        let sprite = makeSprite(a4Icon("lvl_tombstone",
                                                       fallback: "rock"),
                                                width: 92, height: 118)
                        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.08)
                        node.addChild(sprite)
                        lvlRegisterProp(node: node, sprite: sprite, center: tomb,
                                        radius: 34, kind: "tombstone")
                    }
                    // Cruz sólida.
                    let cross = spot(14)
                    if vDist(cross, .zero) > 300 {
                        let node = SKNode()
                        let sprite = makeSprite(a4Icon("lvl_cross",
                                                       fallback: "fence_v"),
                                                width: 76, height: 108)
                        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.08)
                        node.addChild(sprite)
                        lvlRegisterProp(node: node, sprite: sprite, center: cross,
                                        radius: 22, kind: "cross")
                    }
                    // Árbol muerto o mausoleo (hito, por celda alterna).
                    let big = spot(28, 150)
                    if vDist(big, .zero) > 340 {
                        let node = SKNode()
                        if (cx + cy) % 3 == 0 {
                            let sprite = makeSprite(a4Icon("lvl_mausoleum",
                                                           fallback: "barn"),
                                                    width: 210, height: 168)
                            sprite.anchorPoint = CGPoint(x: 0.5, y: 0.08)
                            node.addChild(sprite)
                            lvlRegisterProp(
                                node: node, sprite: sprite, center: big,
                                rect: CGRect(x: big.x - 92, y: big.y - 14,
                                             width: 184, height: 62),
                                kind: "mausoleum")
                        } else {
                            let sprite = makeSprite(a4Icon("lvl_dead_tree",
                                                           fallback: "tree"),
                                                    width: 150, height: 170)
                            sprite.anchorPoint = CGPoint(x: 0.5, y: 0.08)
                            node.addChild(sprite)
                            lvlRegisterProp(node: node, sprite: sprite,
                                            center: big, radius: 28,
                                            kind: "dead_tree")
                        }
                    }
                    // Tumba dormida: al acercarte despierta un espíritu.
                    let graveKey = "grave-\(cx),\(cy)"
                    if hash % 100 < 58 && !a5AwakenedCells.contains(graveKey)
                        && !a5Scarecrows.contains(where: { $0.cell == graveKey }) {
                        let point = spot(42, 130)
                        if vDist(point, .zero) > 360 {
                            let node = SKNode()
                            node.position = point
                            node.zPosition = depthZ(forY: point.y) - 1
                            let mound = makeSprite(a4Icon("lvl_grave_mound",
                                                          fallback: "hay"),
                                                   width: 128, height: 86)
                            mound.anchorPoint = CGPoint(x: 0.5, y: 0.1)
                            node.addChild(mound)
                            worldNode.addChild(node)
                            a5EnvNodes.append(node)
                            a5Scarecrows.append(A5Scarecrow(node: node,
                                                            cell: graveKey))
                        }
                    }
                    // Farol apagado con halo frío (decoración, no bloquea).
                    let lamp = spot(49)
                    let lampNode = SKNode()
                    let lampSprite = makeSprite("lantern", width: 54, height: 96)
                    lampSprite.anchorPoint = CGPoint(x: 0.5, y: 0.08)
                    lampSprite.color = SKColor(red: 0.6, green: 0.75, blue: 1,
                                               alpha: 1)
                    lampSprite.colorBlendFactor = 0.55
                    lampNode.addChild(lampSprite)
                    lvlRegisterProp(node: lampNode, sprite: lampSprite,
                                    center: lamp, radius: 0, kind: "grave_lamp",
                                    solid: false, blocksProjectiles: false)
                }
            }
        }
        // Tumbas que despiertan.
        for grave in a5Scarecrows where !grave.awake {
            let point = grave.node.position
            if vDist(point, player) > 1500 {
                grave.node.removeFromParent()
                grave.awake = true
                continue
            }
            if vDist(point, player) < 165 && state == .playing && !smokeMode {
                grave.awake = true
                a5AwakenedCells.insert(grave.cell)
                grave.node.removeFromParent()
                _ = lvlSpawnGraveGhost(at: point)
                floatingTextAt(point, "¡DESPERTÓ!")
                sound.play("grave", minInterval: 0)
                throttledHaptic(mediumHaptic)
            }
        }
        a5Scarecrows.removeAll { $0.awake }
        // Manos de la tierra + enemigos del cementerio + ambiente.
        a5HazardTimer -= dt
        if a5HazardTimer <= 0 && !smokeMode {
            a5HazardTimer = Double.random(in: 8...12)
            a5SpawnHazard(at: vAdd(player, CGPoint(x: randF(-240, 240),
                                                   y: randF(-240, 240))),
                          radius: 94, kind: "grave",
                          telegraph: 1.0, damage: 18)
        }
        a5CrowTimer -= dt
        if a5CrowTimer <= 0 && !smokeMode {
            a5CrowTimer = Double.random(in: 14...20)
            if enemies.count < Balance.maxEnemies - 4 {
                let roll = Int.random(in: 0..<3)
                let at = spawnPosition(margin: 80)
                if roll == 0 { _ = a5SpawnSombra(at: at) }
                else if roll == 1 { _ = lvlSpawnGhostRat(at: at) }
                else { _ = a5SpawnCrow(at: at) }
            }
        }
        a5CoquiTimer -= dt
        if a5CoquiTimer <= 0 {
            a5CoquiTimer = Double.random(in: 6...11)
            sound.play("ghost", minInterval: 0, volume: 0.4)
        }
        if frameCount % 30 == 0 { lvlSweepFarmProps() }
    }

    // MARK: Entorno 6 · Río de Borikén (corriente + puentes)

    func lvlRiverCenterY(_ x: CGFloat) -> CGFloat {
        sin(x / 720) * 190 + sin(x / 310) * 46
    }
    func lvlOnBridge(_ point: CGPoint) -> Bool {
        let spacing: CGFloat = 1400
        let nearest = (point.x / spacing).rounded() * spacing
        return abs(point.x - nearest) < 105
            && abs(point.y - lvlRiverCenterY(point.x)) < 190
    }
    func lvlInRiver(_ point: CGPoint) -> Bool {
        abs(point.y - lvlRiverCenterY(point.x)) < 128 && !lvlOnBridge(point)
    }

    func lvlUpdateRio(dt: Double, force: Bool) {
        lvlTimedEvents()
        let cellSize: CGFloat = 560
        let player = playerNode.position
        let centerX = Int(floor(player.x / cellSize))
        let centerY = Int(floor(player.y / cellSize))
        let key = "rio-\(centerX),\(centerY)"
        if force || key != a5EnvCellKey {
            a5EnvCellKey = key
            lvlClearLevelProps()
            for node in a5EnvNodes { node.removeFromParent() }
            a5EnvNodes = []
            // Banda del río por columna de celda (sigue la curva).
            for dx in -2...2 {
                let cx = centerX + dx
                let midX = CGFloat(cx) * cellSize + cellSize / 2
                let midY = lvlRiverCenterY(midX)
                let slope = (lvlRiverCenterY(midX + 60)
                             - lvlRiverCenterY(midX - 60)) / 120
                let band = SKSpriteNode(
                    color: SKColor(red: 0.08, green: 0.38, blue: 0.55, alpha: 0.88),
                    size: CGSize(width: cellSize + 90, height: 256))
                band.position = CGPoint(x: midX, y: midY)
                band.zRotation = atan2(slope, 1)
                band.zPosition = -90   // sobre el suelo (-100)
                worldNode.addChild(band)
                a5EnvNodes.append(band)
                let foam = SKSpriteNode(
                    color: SKColor(red: 0.55, green: 0.88, blue: 0.95, alpha: 0.35),
                    size: CGSize(width: cellSize + 90, height: 34))
                foam.position = CGPoint(x: midX, y: midY + 40)
                foam.zRotation = band.zRotation
                foam.zPosition = -89
                worldNode.addChild(foam)
                a5EnvNodes.append(foam)
                // Puente de tablones cada 1400 pt (sin corriente encima).
                let bridgeX = (midX / 1400).rounded() * 1400
                if abs(bridgeX - midX) < cellSize / 2 {
                    let node = SKNode()
                    let sprite = makeSprite(a4Icon("lvl_bridge",
                                                   fallback: "fence_h"),
                                            width: 210, height: 300)
                    sprite.zRotation = CGFloat.pi / 2
                    node.addChild(sprite)
                    let center = CGPoint(x: bridgeX,
                                         y: lvlRiverCenterY(bridgeX))
                    lvlRegisterProp(node: node, sprite: sprite, center: center,
                                    radius: 0, kind: "bridge", solid: false,
                                    blocksProjectiles: false)
                }
            }
            for dx in -1...1 {
                for dy in -1...1 {
                    let cx = centerX + dx
                    let cy = centerY + dy
                    let hash = a5CellHash(cx, cy, 83)
                    let origin = CGPoint(x: CGFloat(cx) * cellSize,
                                         y: CGFloat(cy) * cellSize)
                    // Palma sólida en la orilla.
                    let palm = CGPoint(x: origin.x + 100 + CGFloat(hash % 360),
                                       y: origin.y + 100
                                           + CGFloat((hash >> 9) % 360))
                    if vDist(palm, .zero) > 300 && !lvlInRiver(palm) {
                        let node = SKNode()
                        let sprite = makeSprite(a4Icon("lvl_palm",
                                                       fallback: "tree"),
                                                width: 140, height: 180)
                        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.08)
                        node.addChild(sprite)
                        lvlRegisterProp(node: node, sprite: sprite, center: palm,
                                        radius: 26, kind: "palm")
                    }
                    // Roca del río sólida (isla para pelear).
                    let rockX = origin.x + 90 + CGFloat((hash >> 18) % 380)
                    let rock = CGPoint(x: rockX,
                                       y: lvlRiverCenterY(rockX)
                                           + CGFloat(Int(hash >> 27) % 150) - 75)
                    if vDist(rock, .zero) > 320 && !lvlOnBridge(rock) {
                        let node = SKNode()
                        let sprite = makeSprite(a4Icon("lvl_river_rock",
                                                       fallback: "rock"),
                                                width: 118, height: 84)
                        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.12)
                        node.addChild(sprite)
                        lvlRegisterProp(node: node, sprite: sprite, center: rock,
                                        radius: 38, kind: "river_rock")
                    }
                    // Coquí de orilla (ambiente, como en la Ceiba).
                    let coqui = SKNode()
                    coqui.position = CGPoint(
                        x: origin.x + 80 + CGFloat((hash >> 35) % 400),
                        y: origin.y + 80 + CGFloat((hash >> 43) % 400))
                    coqui.zPosition = depthZ(forY: coqui.position.y) + 1
                    let frog = makeSprite(a4Icon("coqui", fallback: "chick1"),
                                          size: 32)
                    frog.color = SKColor(red: 0.45, green: 1, blue: 0.5, alpha: 1)
                    frog.colorBlendFactor = 0.6
                    coqui.addChild(frog)
                    frog.run(SKAction.repeatForever(SKAction.sequence([
                        SKAction.moveBy(x: 0, y: 12, duration: 0.28),
                        SKAction.moveBy(x: 0, y: -12, duration: 0.28),
                        SKAction.wait(forDuration: 1.1)
                    ])))
                    worldNode.addChild(coqui)
                    a5EnvNodes.append(coqui)
                }
            }
        }
        // Corriente: empuja río abajo a quien esté en el agua.
        if state == .playing && dt > 0 {
            let push: CGFloat = a5Weather == "crecida" ? 118 : 58
            if lvlInRiver(playerNode.position) && !a4P1Down {
                playerNode.position.x += push * CGFloat(dt)
                playerNode.position = resolveCollision(playerNode.position,
                                                       radius: 22)
                if frameCount % 45 == 0 {
                    sound.play("splash", minInterval: 0.4, volume: 0.45)
                }
            }
            if a4Coop && lvlInRiver(a4P2Node.position) && !a4P2Down {
                a4P2Node.position.x += push * CGFloat(dt)
            }
            for enemy in enemies where !enemy.dead && enemy.miniBoss == nil
                && enemy.kind != .chef && lvlInRiver(enemy.position) {
                enemy.position.x += push * 0.55 * CGFloat(dt)
            }
        }
        // Salpicaduras telegrafiadas + cangrejos/peces + coquíes.
        a5HazardTimer -= dt
        if a5HazardTimer <= 0 && !smokeMode {
            a5HazardTimer = Double.random(in: 8...12)
            a5SpawnHazard(at: vAdd(player, CGPoint(x: randF(-240, 240),
                                                   y: randF(-240, 240))),
                          radius: 94, kind: "splash",
                          telegraph: 1.0, damage: 18)
        }
        a5CrowTimer -= dt
        if a5CrowTimer <= 0 && !smokeMode {
            a5CrowTimer = Double.random(in: 14...20)
            if enemies.count < Balance.maxEnemies - 4 {
                let at = spawnPosition(margin: 80)
                if Int.random(in: 0..<2) == 0 { _ = lvlSpawnCrab(at: at) }
                else { _ = lvlSpawnFish(at: at) }
            }
        }
        a5CoquiTimer -= dt
        if a5CoquiTimer <= 0 {
            a5CoquiTimer = Double.random(in: 3.5...7)
            sound.play("coqui", minInterval: 0, volume: 0.5)
        }
        if frameCount % 30 == 0 { lvlSweepFarmProps() }
    }

    // MARK: Entorno 7 · Cocina del Chef

    func lvlUpdateCocina(dt: Double, force: Bool) {
        lvlTimedEvents()
        // El Chef de la Cocina es el Chef de verdad, potenciado una vez.
        if let chef = boss, !chef.dead, !a5CarniceroDone {
            a5CarniceroDone = true
            // HP ya lleva la perilla de jefe de Cocina (spawnEnemy):
            // aquí solo daño/velocidad de su casa, sin doble escala.
            chef.damage += 4
            chef.speed += 6
            showBanner("¡EL CHEF EN SU COCINA!",
                       sub: "Aquí manda él. Derróbalo y amanece.",
                       color: Palette.red)
            sound.play("kitchen_clang", minInterval: 0)
        }
        let cellSize: CGFloat = 540
        let player = playerNode.position
        let centerX = Int(floor(player.x / cellSize))
        let centerY = Int(floor(player.y / cellSize))
        let key = "cocina-\(centerX),\(centerY)"
        if force || key != a5EnvCellKey {
            a5EnvCellKey = key
            lvlClearLevelProps()
            for node in a5EnvNodes { node.removeFromParent() }
            a5EnvNodes = []
            for dx in -1...1 {
                for dy in -1...1 {
                    let cx = centerX + dx
                    let cy = centerY + dy
                    let hash = a5CellHash(cx, cy, 97)
                    let origin = CGPoint(x: CGFloat(cx) * cellSize,
                                         y: CGFloat(cy) * cellSize)
                    func spot(_ salt: UInt64) -> CGPoint {
                        CGPoint(x: origin.x + 120 + CGFloat((hash >> salt) % 300),
                                y: origin.y + 120
                                    + CGFloat((hash >> (salt + 8)) % 300))
                    }
                    // Estufa sólida con fuego.
                    let stove = spot(0)
                    if vDist(stove, .zero) > 300 {
                        let node = SKNode()
                        let sprite = makeSprite(a4Icon("lvl_stove",
                                                       fallback: "freezer"),
                                                width: 150, height: 132)
                        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.08)
                        node.addChild(sprite)
                        let glow = fxSprite(softDiscTexture(), width: 180,
                                            height: 180, color: Palette.lantern,
                                            alpha: 0.22)
                        glow.blendMode = .add
                        glow.position = CGPoint(x: 0, y: 70)
                        glow.zPosition = -1
                        node.addChild(glow)
                        lvlRegisterProp(
                            node: node, sprite: sprite, center: stove,
                            rect: CGRect(x: stove.x - 72, y: stove.y - 12,
                                         width: 144, height: 58),
                            kind: "stove")
                    }
                    // Encimera sólida con tabla y cuchillo.
                    let counter = spot(16)
                    if vDist(counter, .zero) > 300 {
                        let node = SKNode()
                        let sprite = makeSprite(a4Icon("lvl_counter",
                                                       fallback: "butcher_table"),
                                                width: 176, height: 128)
                        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.08)
                        node.addChild(sprite)
                        lvlRegisterProp(
                            node: node, sprite: sprite, center: counter,
                            rect: CGRect(x: counter.x - 84, y: counter.y - 12,
                                         width: 168, height: 56),
                            kind: "counter")
                    }
                    // Olla gigante sólida que hierve.
                    let pot = spot(32)
                    if vDist(pot, .zero) > 300 {
                        let node = SKNode()
                        let sprite = makeSprite(a4Icon("lvl_pot",
                                                       fallback: "well"),
                                                width: 124, height: 112)
                        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.08)
                        node.addChild(sprite)
                        lvlRegisterProp(node: node, sprite: sprite, center: pot,
                                        radius: 46, kind: "pot")
                    }
                    // Gancho colgante (decoración, como la Carnicería).
                    let hook = SKNode()
                    let hookSprite = makeSprite(a4Icon("hook",
                                                       fallback: "weapon_horseshoe"),
                                                size: 44)
                    hookSprite.color = SKColor(red: 0.8, green: 0.84,
                                               blue: 0.9, alpha: 1)
                    hookSprite.colorBlendFactor = 0.6
                    hook.addChild(hookSprite)
                    let chain = SKSpriteNode(
                        color: SKColor(red: 0.55, green: 0.58, blue: 0.64,
                                       alpha: 0.9),
                        size: CGSize(width: 5, height: 88))
                    chain.position = CGPoint(x: 0, y: 56)
                    hook.addChild(chain)
                    hook.run(SKAction.repeatForever(SKAction.sequence([
                        SKAction.rotate(toAngle: 0.09, duration: 1.4),
                        SKAction.rotate(toAngle: -0.09, duration: 1.4)
                    ])))
                    let hookAt = spot(44)
                    hook.zPosition = 66
                    lvlRegisterProp(node: hook, sprite: hookSprite,
                                    center: hookAt, radius: 0, kind: "hook",
                                    solid: false, blocksProjectiles: false)
                }
            }
        }
        // Fuego telegrafiado + cocineros + ambiente de cocina.
        a5HazardTimer -= dt
        if a5HazardTimer <= 0 && !smokeMode {
            a5HazardTimer = Double.random(in: 7...11)
            a5SpawnHazard(at: vAdd(player, CGPoint(x: randF(-240, 240),
                                                   y: randF(-240, 240))),
                          radius: 94, kind: "fire",
                          telegraph: 1.0, damage: 19)
        }
        a5CrowTimer -= dt
        if a5CrowTimer <= 0 && !smokeMode {
            a5CrowTimer = Double.random(in: 15...22)
            if enemies.count < Balance.maxEnemies - 4 {
                let at = spawnPosition(margin: 80)
                if Int.random(in: 0..<3) == 0 {
                    _ = a5SpawnCarniceroRanged(at: at)
                } else {
                    _ = lvlSpawnCook(at: at)
                }
            }
        }
        a5CoquiTimer -= dt
        if a5CoquiTimer <= 0 {
            a5CoquiTimer = Double.random(in: 5...9)
            sound.play("pot_boil", minInterval: 0, volume: 0.45)
        }
        if frameCount % 30 == 0 { lvlSweepFarmProps() }
    }

    // MARK: Legendarias 5-7

    func lvlUpdateLegendary(_ id: String) {
        let origin = playerNode.position
        switch id {
        case "legendaria_cementerio":
            a5LegendaryTimer = 3.6
            spawnRing(at: origin, radius: 175, color: Palette.xpCyan,
                      duration: 0.45, lineWidth: 8, fillAlpha: 0.12)
            a4AreaDamage(center: origin, radius: 175, damage: 34, knock: 180,
                         source: origin)
            for enemy in enemies where !enemy.dead && enemy.miniBoss == nil
                && enemy.kind != .chef
                && vDist(enemy.position, origin) < 220 {
                enemy.slowTimer = max(enemy.slowTimer, 1.2)
            }
            sound.play("bell_dead", minInterval: 0.1, volume: 0.8)
        case "legendaria_rio":
            a5LegendaryTimer = 3.6
            spawnRing(at: origin, radius: 195, color: Palette.tealFog,
                      duration: 0.5, lineWidth: 9, fillAlpha: 0.14)
            a4AreaDamage(center: origin, radius: 195, damage: 30, knock: 340,
                         source: origin)
            sound.play("river", minInterval: 0.1, volume: 0.8)
        case "legendaria_cocina":
            a5LegendaryTimer = 2.8
            if let target = nearestEnemies(to: origin, maxDistance: 450,
                                           count: 1, minDistance: 0).first {
                spawnRing(at: target.position, radius: 92, color: Palette.lantern,
                          duration: 0.4, lineWidth: 8, fillAlpha: 0.16)
                a4AreaDamage(center: target.position, radius: 92, damage: 56,
                             knock: 220, source: origin)
                sound.play("kitchen_clang", minInterval: 0.1, volume: 0.85)
            }
        default:
            a5LegendaryTimer = 3
        }
    }

    // MARK: Smoke de niveles (marcador CLUCK_LEVELS_ok)

    func lvlSmokeExercise() -> Bool {
        var ok = true
        var log: [String] = []
        func check(_ name: String, _ condition: Bool) {
            ok = ok && condition
            log.append("\(name)=\(condition)")
        }
        let defaults = UserDefaults.standard
        // Cadena: 7 niveles, siguiente correcto, desbloqueo jugando.
        check("siete", A5Level.allCases.count == 7
              && A5Level.allCases.map { $0.number } == [1, 2, 3, 4, 5, 6, 7])
        check("cadena", A5Level.granja.next == .maizal
              && A5Level.ceiba.next == .cementerio
              && A5Level.cementerio.next == .rio
              && A5Level.rio.next == .cocina
              && A5Level.cocina.next == nil)
        for level in A5Level.allCases where level != .granja {
            defaults.removeObject(forKey: "cluck.a5.unlock.\(level.rawValue)")
        }
        for stat in ["carnicero", "quebrantador", "llorona", "caiman"] {
            defaults.removeObject(forKey: "cluck.a5.stat.\(stat)")
        }
        check("granjaAbierta", lvlUnlocked(.granja))
        a5UnlockLevel(.maizal, announce: false)
        a5UnlockLevel(.carniceria, announce: false)
        a5UnlockLevel(.ceiba, announce: false)
        a5UnlockLevel(.cementerio, announce: false)
        a5UnlockLevel(.rio, announce: false)
        a5UnlockLevel(.cocina, announce: false)
        check("desbloqueo", A5Level.allCases.allSatisfy { lvlUnlocked($0) })
        // Menú Niveles: 7 tarjetas tocables.
        lvlShowLevels()
        let menuIDs = Set(buttons.map { $0.id })
        check("menu7", A5Level.allCases.allSatisfy {
            menuIDs.contains("a5Level-\($0.rawValue)")
        })
        // Cada nivel nuevo: entorno, props sólidos con colisión, enemigo
        // propio, jefe final con fases y recompensa que abre el siguiente.
        let cases: [(A5Level, String, String)] = [
            (.cementerio, "llorona", "legendaria_cementerio"),
            (.rio, "caiman", "legendaria_rio"),
            (.cocina, "", "legendaria_cocina")
        ]
        for (level, bossKind, legendary) in cases {
            a5SelectedLevelRaw = level.rawValue
            a4P1Character = .pollo
            startGame()
            smokeCleanField()
            playerNode.position = CGPoint(x: 20000, y: 20000)
            cameraNode.position = playerNode.position
            a5UpdateEnvironment(dt: 0, force: true)
            let solidProps = props.filter {
                $0.id.hasPrefix("lvl-") && $0.solid
            }
            var collisionOK = false
            if let prop = solidProps.first {
                let inside = prop.rect.map {
                    CGPoint(x: $0.midX, y: $0.midY)
                } ?? prop.center
                let resolved = resolveCollision(inside, radius: 22)
                collisionOK = vDist(resolved, inside) > 4
            }
            let enemyOK: Bool
            switch level {
            case .cementerio:
                enemyOK = lvlSpawnGraveGhost(
                    at: CGPoint(x: playerNode.position.x + 240,
                                y: playerNode.position.y)).ranged
                    && lvlSpawnGhostRat(
                        at: CGPoint(x: playerNode.position.x - 240,
                                    y: playerNode.position.y)).ranged
            case .rio:
                let crab = lvlSpawnCrab(
                    at: CGPoint(x: playerNode.position.x + 240,
                                y: playerNode.position.y))
                enemyOK = !crab.ranged && lvlSpawnFish(
                    at: CGPoint(x: playerNode.position.x - 240,
                                y: playerNode.position.y)).ranged
                    && lvlInRiver(CGPoint(x: 700, y: lvlRiverCenterY(700)))
                    && !lvlInRiver(CGPoint(x: 0, y: lvlRiverCenterY(0)))
            default:
                enemyOK = lvlSpawnCook(
                    at: CGPoint(x: playerNode.position.x + 240,
                                y: playerNode.position.y)).ranged
            }
            var bossOK = true
            if !bossKind.isEmpty {
                // Jefe final a las 30:00, sin apilar, con fases 66/33.
                smokeMode = false
                elapsed = Balance.bossAt + 1
                activeMiniBoss = nil
                a5BossEnemy = nil
                a5BossKindRaw = ""
                if bossKind == "llorona" || bossKind == "caiman" {
                    a5CarniceroDone = false
                }
                lvlMaybeSpawnBosses()
                bossOK = a5BossKindRaw == bossKind
                smokeMode = true
                if let bossEnemy = a5BossEnemy {
                    bossEnemy.hp = bossEnemy.maxHP * 0.6
                    a5UpdateBoss(dt: 0.016)
                    bossOK = bossOK && a5BossSummonStage == 1
                    bossEnemy.hp = bossEnemy.maxHP * 0.3
                    a5UpdateBoss(dt: 0.016)
                    bossOK = bossOK && a5BossSummonStage == 2
                    bossEnemy.hp = 0
                    bossEnemy.dead = true
                    a5UpdateBoss(dt: 0.016)
                    bossOK = bossOK && a5LegendaryUnlocked(legendary)
                        && (level.next.map { lvlUnlocked($0) } ?? true)
                } else {
                    bossOK = false
                }
            } else {
                // Cocina: El Chef potenciado una sola vez + legendaria.
                let chef = spawnEnemy(
                    kind: .chef,
                    at: CGPoint(x: playerNode.position.x + 300,
                                y: playerNode.position.y))
                boss = chef
                let hpBefore = chef.maxHP
                a5CarniceroDone = false
                lvlUpdateCocina(dt: 0.016, force: false)
                bossOK = chef.maxHP == hpBefore
                    && chef.maxHP > Balance.bossHP * 1.10
                    && chef.damage >= Balance.bossDamage + 4
                a5UnlockLegendary(for: .cocina)
                bossOK = bossOK && a5LegendaryUnlocked(legendary)
            }
            check(level.rawValue, a5EnvNodes.count >= 9
                  && solidProps.count >= 3 && collisionOK && enemyOK && bossOK)
            smokeCleanField()
        }
        // Música y sonidos de nivel en el catálogo.
        let report = sound.a5CatalogReport()
        let musicOK = ["cementerio", "rio", "cocina", "llorona", "caiman"]
            .allSatisfy { (report.music[$0] ?? 0) > 3.0 }
        let sfxOK = ["ghost", "grave", "splash", "river", "llorona_cry",
                     "caiman_snap", "stove_fire", "pot_boil",
                     "kitchen_clang", "bell_dead"]
            .allSatisfy { (report.sfx[$0] ?? 0) > 0.03 }
        check("audio", musicOK && sfxOK)
        print("CLUCK_LEVELS_\(ok ? "ok" : "FALLO") \(log.joined(separator: " "))")
        return ok
    }
}
