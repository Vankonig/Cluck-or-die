import SpriteKit
import UIKit

// MARK: - Alpha 5.1 sistemas (William): evoluciones visuales, élites con
// nombre, armas legendarias COMBINADAS y diario de enemigos, con
// RECETARIO visual (iconos grandes, poco texto) en pausa, cartas y
// menú Armas (desde Mejoras; id sys51MenuWeapons listo para el menú).
// Sin mascotas/compañeros. Sin final secreto nuevo.
// Prefijo sys51 para no chocar con el menú a51* de MenuAlpha51.swift.
// Persistencia: UserDefaults cluck.sys51.* (el smoke la restaura).

struct Sys51EvoDef {
    var icon: String        // icono evolucionado (HUD/carta/recetario)
    var projectile: String  // textura del proyectil evolucionado
    var tint: SKColor
    var scale: CGFloat
}

struct Sys51ComboDef {
    var id: String
    var name: String
    var a: WeaponID
    var b: WeaponID
    var icon: String
    var detail: String      // una línea, poco texto
    var cooldown: Double
}

struct Sys51DiaryDef {
    var id: String
    var name: String
    var icon: String
    var tip: String         // una línea corta
}

extension GameScene {

    // MARK: Catálogos

    /// Visual evolucionado por arma (clave rawValue: armas nuevas de
    /// otros agentes no rompen el switch; caen al fallback dorado).
    var sys51EvoDefs: [String: Sys51EvoDef] {
        [
            "picotazo":    Sys51EvoDef(icon: "star", projectile: "star",
                                       tint: Palette.gold, scale: 1.35),
            "huevos":      Sys51EvoDef(icon: "goldenegg", projectile: "goldenegg",
                                       tint: Palette.yolk, scale: 1.30),
            "plumas":      Sys51EvoDef(icon: "weapon_horn", projectile: "feather",
                                       tint: Palette.xpCyan, scale: 1.35),
            "cacareo":     Sys51EvoDef(icon: "weapon_bell", projectile: "star",
                                       tint: Palette.xpCyan, scale: 1.30),
            "pollitos":    Sys51EvoDef(icon: "goldenegg", projectile: "goldenegg",
                                       tint: Palette.gold, scale: 1.30),
            "tornado":     Sys51EvoDef(icon: "weapon_horn", projectile: "feather",
                                       tint: Palette.tealFog, scale: 1.40),
            "escopeta":    Sys51EvoDef(icon: "corn", projectile: "corn",
                                       tint: Palette.yolk, scale: 1.35),
            "rifle":       Sys51EvoDef(icon: "bullet", projectile: "goldenegg",
                                       tint: Palette.gold, scale: 1.40),
            "minigun":     Sys51EvoDef(icon: "corn", projectile: "corn",
                                       tint: Palette.yolk, scale: 1.30),
            "lanzahuevos": Sys51EvoDef(icon: "grenade", projectile: "bomb",
                                       tint: Palette.lantern, scale: 1.35),
            "leche":       Sys51EvoDef(icon: "milk_splash", projectile: "milk_splash",
                                       tint: Palette.cream, scale: 1.35),
            "campana":     Sys51EvoDef(icon: "star", projectile: "star",
                                       tint: Palette.gold, scale: 1.35),
            "lazo":        Sys51EvoDef(icon: "magnet", projectile: "star",
                                       tint: Palette.gold, scale: 1.30),
            "herradura":   Sys51EvoDef(icon: "saw", projectile: "saw",
                                       tint: Palette.xpCyan, scale: 1.35),
            "macana":      Sys51EvoDef(icon: "weapon_roots", projectile: "star",
                                       tint: Palette.green, scale: 1.35),
            "raices":      Sys51EvoDef(icon: "ceiba_tree", projectile: "weapon_roots",
                                       tint: Palette.green, scale: 1.40),
            "manzana":     Sys51EvoDef(icon: "chili", projectile: "chili",
                                       tint: Palette.red, scale: 1.35),
            "cuerno":      Sys51EvoDef(icon: "star", projectile: "star",
                                       tint: Palette.lantern, scale: 1.35),
            "silbato":     Sys51EvoDef(icon: "feather", projectile: "feather",
                                       tint: Palette.cream, scale: 1.30),
            "lengua":      Sys51EvoDef(icon: "magnet", projectile: "star",
                                       tint: Palette.green, scale: 1.35),
            "charco":      Sys51EvoDef(icon: "milk_splash", projectile: "milk_splash",
                                       tint: Palette.green, scale: 1.40),
            "chispa":      Sys51EvoDef(icon: "star", projectile: "star",
                                       tint: Palette.xpCyan, scale: 1.35),
            "bobina":      Sys51EvoDef(icon: "magnet", projectile: "star",
                                       tint: Palette.xpCyan, scale: 1.40),
            "agua":        Sys51EvoDef(icon: "milk_splash",
                                       projectile: "milk_splash",
                                       tint: Palette.xpCyan, scale: 1.40),
            "lanza":       Sys51EvoDef(icon: "hook",
                                       projectile: "weapon_lanza",
                                       tint: Palette.gold, scale: 1.35),
            "hielo":       Sys51EvoDef(icon: "weapon_hielo",
                                       projectile: "weapon_hielo",
                                       tint: Palette.xpCyan, scale: 1.40),
            "nieve":       Sys51EvoDef(icon: "weapon_nieve",
                                       projectile: "weapon_nieve",
                                       tint: Palette.cream, scale: 1.40)
        ]
    }

    func sys51EvoDef(_ id: WeaponID) -> Sys51EvoDef {
        sys51EvoDefs[id.rawValue]
            ?? Sys51EvoDef(icon: "star", projectile: "star",
                           tint: Palette.gold, scale: 1.35)
    }

    func sys51EvolutionIcon(_ id: WeaponID) -> String {
        a4Icon(sys51EvoDef(id).icon, fallback: "star")
    }

    /// Armas legendarias combinadas: 2 armas EVOLUCIONADAS en la misma
    /// corrida las desbloquean para siempre y se equipan solas.
    var sys51ComboDefs: [Sys51ComboDef] {
        [
            Sys51ComboDef(id: "tormenta_maiz", name: "TORMENTA DE MAÍZ",
                          a: .escopeta, b: .minigun, icon: "corn",
                          detail: "Abanico de maíz dorado", cooldown: 6.0),
            Sys51ComboDef(id: "nido_morteros", name: "NIDO DE MORTEROS",
                          a: .huevos, b: .lanzahuevos, icon: "bomb",
                          detail: "Explosiones sobre la horda", cooldown: 7.0),
            Sys51ComboDef(id: "huracan_cortante", name: "HURACÁN CORTANTE",
                          a: .plumas, b: .tornado, icon: "feather",
                          detail: "Anillo que corta y succiona", cooldown: 6.5),
            Sys51ComboDef(id: "grito_amanecer", name: "GRITO DEL AMANECER",
                          a: .picotazo, b: .cacareo, icon: "star",
                          detail: "Nova que aturde y aparta", cooldown: 7.0),
            Sys51ComboDef(id: "madre_ceiba", name: "MADRE CEIBA",
                          a: .macana, b: .raices, icon: "ceiba_tree",
                          detail: "Raíces que dañan y curan", cooldown: 8.0),
            Sys51ComboDef(id: "destino_certero", name: "DESTINO CERTERO",
                          a: .rifle, b: .herradura, icon: "saw",
                          detail: "Golpea a los más peligrosos", cooldown: 6.0),
            Sys51ComboDef(id: "corriente_guardiana",
                          name: "CORRIENTE DE LA GUARDIANA",
                          a: .agua, b: .lanza, icon: "weapon_agua",
                          detail: "Ola que aparta y frena", cooldown: 6.0),
            Sys51ComboDef(id: "ventisca_glacial",
                          name: "VENTISCA GLACIAL",
                          a: .hielo, b: .nieve, icon: "weapon_hielo",
                          detail: "Nova de hielo que frena", cooldown: 6.5)
        ]
    }

    var sys51DiaryDefs: [Sys51DiaryDef] {
        [
            Sys51DiaryDef(id: "rata", name: "RATA", icon: "rat1",
                          tip: "Honda: esquiva la piedra"),
            Sys51DiaryDef(id: "zorro", name: "ZORRO", icon: "fox1",
                          tip: "Rifle y salto telegrafiado"),
            Sys51DiaryDef(id: "murcielago", name: "MURCIÉLAGO", icon: "bat1",
                          tip: "Picado en recta: muévete"),
            Sys51DiaryDef(id: "mapache", name: "MAPACHE", icon: "raccoon1",
                          tip: "Bomba y placa: flanquéalo"),
            Sys51DiaryDef(id: "cuervo", name: "CUERVO", icon: "crow1",
                          tip: "Escupe desde lejos"),
            Sys51DiaryDef(id: "sombra", name: "SOMBRA", icon: "shadow1",
                          tip: "Rayo oscuro telegrafiado"),
            Sys51DiaryDef(id: "carnicero", name: "CARNICERO", icon: "butcher1",
                          tip: "Lanza el cuchillo"),
            Sys51DiaryDef(id: "espantapajaros", name: "ESPANTAPÁJAROS",
                          icon: "scarecrow", tip: "Despierta si te acercas"),
            Sys51DiaryDef(id: "fantasma", name: "RATA FANTASMA", icon: "rat1",
                          tip: "Honda espectral"),
            Sys51DiaryDef(id: "espiritu", name: "ESPÍRITU", icon: "shadow1",
                          tip: "Rayo del cementerio"),
            Sys51DiaryDef(id: "cangrejo", name: "CANGREJO", icon: "raccoon1",
                          tip: "Pinzas: tanque lento"),
            Sys51DiaryDef(id: "pez", name: "PEZ VOLADOR", icon: "bat1",
                          tip: "Escupe agua del río"),
            Sys51DiaryDef(id: "cocinero", name: "COCINERO", icon: "chef1",
                          tip: "Cuchillo lanzado"),
            Sys51DiaryDef(id: "souschef", name: "SOUS-CHEF", icon: "chef1",
                          tip: "Cocinero duro y armado"),
            Sys51DiaryDef(id: "elite", name: "ÉLITE CON NOMBRE", icon: "star",
                          tip: "Dorado: corazón y monedas"),
            Sys51DiaryDef(id: "zorro_alfa", name: "ZORRO ALFA", icon: "fox1",
                          tip: "Mini-jefe: embiste en línea"),
            Sys51DiaryDef(id: "mapache_blindado", name: "MAPACHE BLINDADO",
                          icon: "raccoon1", tip: "Mini-jefe: pisotón en anillo"),
            Sys51DiaryDef(id: "murcielago_mayor", name: "MURCIÉLAGO MAYOR",
                          icon: "bat1", tip: "Mini-jefe: llama a su familia"),
            Sys51DiaryDef(id: "chef", name: "EL CHEF", icon: "chef1",
                          tip: "Jefe final 30:00: esquiva la embestida"),
            Sys51DiaryDef(id: "jefe_carnicero", name: "EL CARNICERO",
                          icon: "butcher1", tip: "Jefe: sierras telegrafiadas"),
            Sys51DiaryDef(id: "quebrantador", name: "EL QUEBRANTADOR",
                          icon: "quebrantador1", tip: "Jefe: raíces y sombras"),
            Sys51DiaryDef(id: "llorona", name: "LA LLORONA", icon: "shadow1",
                          tip: "Jefa: su llanto abre tumbas"),
            Sys51DiaryDef(id: "caiman", name: "EL CAIMÁN", icon: "raccoon1",
                          tip: "Jefe: pelea desde el puente")
        ]
    }

    /// Élites con nombre propio por tipo (rotan; rasgo visible en placa).
    func sys51EliteNames(for kind: EnemyKind) -> [String] {
        switch kind {
        case .rat: return ["LA REINA RENCOROSA", "DON COLMILLO", "LA PESTE"]
        case .fox: return ["EL ZORRO DE ORO", "DOÑA ASTUCIA", "EL RELÁMPAGO"]
        case .bat: return ["LA CONDESA", "EL VAMPIRO", "DOÑA NOCHE"]
        case .raccoon: return ["EL TANQUE", "DON BASURA", "LA FORTALEZA"]
        case .chef: return ["EL CHEF"]
        }
    }

    func sys51PassiveName(_ id: PassiveID) -> String {
        switch id {
        case .patas: return "Patas Ligeras"
        case .corazon: return "Corazón de Gallina"
        case .iman: return "Imán de Maíz"
        case .cascara: return "Cáscara Dura"
        case .suerte: return "Trébol del Corral"
        }
    }

    // MARK: Persistencia / stats

    var sys51CanPersist: Bool { !smokeMode || sys51SmokePersist }

    func sys51Bump(_ key: String, by amount: Int = 1) {
        guard sys51CanPersist else { return }
        let d = UserDefaults.standard
        d.set(d.integer(forKey: key) + amount, forKey: key)
    }

    func sys51Stat(_ key: String) -> Int {
        UserDefaults.standard.integer(forKey: "cluck.sys51.\(key)")
    }

    func sys51DiarySeen(_ id: String) -> Int {
        UserDefaults.standard.integer(forKey: "cluck.sys51.diary.seen.\(id)")
    }

    func sys51DiaryKills(_ id: String) -> Int {
        UserDefaults.standard.integer(forKey: "cluck.sys51.diary.kills.\(id)")
    }

    func sys51EvoCount(_ id: WeaponID) -> Int {
        UserDefaults.standard.integer(forKey: "cluck.sys51.evo.\(id.rawValue)")
    }

    func sys51ComboUnlocked(_ id: String) -> Bool {
        UserDefaults.standard.bool(forKey: "cluck.sys51.combo.\(id)")
    }

    var sys51EquippedCombo: String {
        let saved = UserDefaults.standard.string(
            forKey: "cluck.sys51.comboEquipped") ?? ""
        return sys51ComboUnlocked(saved) ? saved : ""
    }

    func sys51ResetRun() {
        sys51RunElites = 0
        sys51RunEvos = 0
        sys51RunCombos = 0
        sys51ComboTimer = 2.0
        sys51EvoBadgeNode.removeFromParent()
        sys51EvoBadgeNode = SKNode()
    }

    /// Línea corta para resultados/historial.
    func sys51RunStatsLine() -> String {
        "★\(sys51RunEvos) evoluciones · ⚔\(sys51RunCombos) combos · "
            + "♛\(sys51RunElites) élites"
    }
}

extension GameScene {

    // MARK: 1) Evoluciones visuales (sprite/icono/proyectil cambian)

    /// ¿Lista para evolucionar ahora? (arma N5 + pasiva receta N2+)
    func sys51EvoReady(_ id: WeaponID) -> Bool {
        weaponLevel(id) >= 5 && !a4Evolved.contains(id)
            && passiveLevel(a4EvolutionRecipe(id)) >= 2
    }

    /// ¿Tienes algún ingrediente? (arma en mano o pasiva receta)
    func sys51HasIngredient(_ id: WeaponID) -> Bool {
        weaponLevel(id) > 0 || passiveLevel(a4EvolutionRecipe(id)) > 0
    }

    func sys51OnEvolution(_ id: WeaponID) {
        sys51RunEvos += 1
        sys51Bump("cluck.sys51.evo.\(id.rawValue)")
        sys51Bump("cluck.sys51.stats.evolutions")
        gunShown = nil   // el arma en las alas se redibuja evolucionada
        // Explosión visual del color de la evolución sobre el jugador.
        let def = sys51EvoDef(id)
        spawnRing(at: playerNode.position, radius: 120, color: def.tint,
                  duration: 0.5, lineWidth: 9, fillAlpha: 0.16)
        burstFeathers(at: playerNode.position, count: 12, spread: 150)
        let icon = makeSprite(sys51EvolutionIcon(id), size: 64)
        icon.position = vAdd(playerNode.position, CGPoint(x: 0, y: 74))
        icon.zPosition = 80
        worldNode.addChild(icon)
        icon.run(SKAction.sequence([
            SKAction.group([SKAction.moveBy(x: 0, y: 34, duration: 0.9),
                            SKAction.scale(to: 1.25, duration: 0.9),
                            SKAction.sequence([
                                SKAction.wait(forDuration: 0.55),
                                SKAction.fadeOut(withDuration: 0.35)])]),
            SKAction.removeFromParent()
        ]))
        sys51RefreshEvoBadges()
        sys51CheckCombos()
    }

    /// Insignias flotantes: un icono evolucionado por arma sobre el
    /// jugador (presencia visual; no es mascota ni compañero).
    func sys51RefreshEvoBadges() {
        sys51EvoBadgeNode.removeFromParent()
        sys51EvoBadgeNode = SKNode()
        sys51EvoBadgeNode.zPosition = 9
        let evolved = WeaponID.allCases.filter { a4Evolved.contains($0) }
        for (index, id) in evolved.enumerated() {
            let def = sys51EvoDef(id)
            let ring = SKShapeNode(circleOfRadius: 17)
            ring.fillColor = SKColor(red: 0.05, green: 0.06, blue: 0.12,
                                     alpha: 0.82)
            ring.strokeColor = def.tint
            ring.lineWidth = 2.2
            let x = (CGFloat(index) - CGFloat(evolved.count - 1) / 2) * 38
            ring.position = CGPoint(x: x, y: 62)
            sys51EvoBadgeNode.addChild(ring)
            let icon = makeSprite(sys51EvolutionIcon(id), size: 27)
            icon.position = ring.position
            icon.zPosition = 1
            sys51EvoBadgeNode.addChild(icon)
            let star = makeLabel("★", size: 13, color: Palette.gold)
            place(star, at: CGPoint(x: x + 14, y: 76))
            star.zPosition = 2
            sys51EvoBadgeNode.addChild(star)
        }
        if !evolved.isEmpty { playerNode.addChild(sys51EvoBadgeNode) }
    }

    /// Proyectil evolucionado: textura, tinte y tamaño cambian al nacer.
    /// Se infiere por tipo de proyectil + armas evolucionadas en mano.
    func sys51StyleProjectile(_ projectile: Projectile) {
        let weapon: WeaponID?
        switch projectile.kind {
        case .egg: weapon = a4Evolved.contains(.huevos) ? .huevos : nil
        case .grenade: weapon = a4Evolved.contains(.lanzahuevos) ? .lanzahuevos : nil
        case .seed: weapon = a4Evolved.contains(.pollitos) ? .pollitos : nil
        case .feather:
            weapon = a4Evolved.contains(.plumas) ? .plumas
                : (a4Evolved.contains(.minigun) ? .minigun : nil)
        case .bullet:
            weapon = a4Evolved.contains(.escopeta) ? .escopeta
                : (a4Evolved.contains(.rifle) ? .rifle : nil)
        }
        guard let id = weapon else { return }
        let def = sys51EvoDef(id)
        projectile.node.texture = tex(a4Icon(def.projectile, fallback: "star"))
        projectile.node.size = CGSize(
            width: projectile.node.size.width * def.scale,
            height: projectile.node.size.height * def.scale)
        projectile.node.color = def.tint
        projectile.node.colorBlendFactor = 0.35
        projectile.node.name = "sys51-evo-projectile-\(id.rawValue)"
    }

    // MARK: 6) Legendarias combinadas (2 evoluciones = combo)

    func sys51ComboReady(_ def: Sys51ComboDef) -> Bool {
        a4Evolved.contains(def.a) && a4Evolved.contains(def.b)
    }

    /// Pista de combo: tienes una de las dos evoluciones.
    func sys51ComboHint(_ def: Sys51ComboDef) -> Bool {
        a4Evolved.contains(def.a) != a4Evolved.contains(def.b)
    }

    func sys51CheckCombos() {
        for def in sys51ComboDefs where sys51ComboReady(def) {
            if !sys51ComboUnlocked(def.id) {
                if sys51CanPersist {
                    UserDefaults.standard.set(
                        true, forKey: "cluck.sys51.combo.\(def.id)")
                    UserDefaults.standard.set(
                        def.id, forKey: "cluck.sys51.comboEquipped")
                }
                sys51RunCombos += 1
                sys51Bump("cluck.sys51.stats.combos")
                showBanner("⚔ ¡LEGENDARIA COMBINADA!",
                           sub: "\(def.name) · \(def.detail)",
                           color: Palette.gold)
                sound.play("unlock", minInterval: 0)
                spawnRing(at: playerNode.position, radius: 190,
                          color: Palette.gold, duration: 0.7,
                          lineWidth: 10, fillAlpha: 0.18)
            } else if sys51EquippedCombo.isEmpty && sys51CanPersist {
                UserDefaults.standard.set(
                    def.id, forKey: "cluck.sys51.comboEquipped")
            }
        }
    }

    func sys51UpdateCombo(dt: Double) {
        let equipped = sys51EquippedCombo
        guard let def = sys51ComboDefs.first(where: { $0.id == equipped })
        else { return }
        // Solo pega si en ESTA corrida tienes las dos evoluciones:
        // desbloquear es permanente, activarlo se gana cada noche.
        guard sys51ComboReady(def) else { return }
        sys51ComboTimer -= dt
        if sys51ComboTimer > 0 { return }
        sys51ComboTimer = def.cooldown
        let origin = playerNode.position
        switch def.id {
        case "tormenta_maiz":
            spawnRing(at: origin, radius: 195, color: Palette.yolk,
                      duration: 0.45, lineWidth: 9, fillAlpha: 0.14)
            a4AreaDamage(center: origin, radius: 195, damage: 42,
                         knock: 300, source: origin)
            sound.play("escopeta", minInterval: 0.1, volume: 0.8)
        case "nido_morteros":
            let targets = nearestEnemies(to: origin, maxDistance: 460,
                                         count: 5, minDistance: 0)
            for target in targets {
                spawnRing(at: target.position, radius: 78,
                          color: Palette.lantern, duration: 0.4,
                          lineWidth: 7, fillAlpha: 0.18)
                a4AreaDamage(center: target.position, radius: 78,
                             damage: 38, knock: 160, source: origin)
            }
            if !targets.isEmpty {
                sound.play("explosion", minInterval: 0.1, volume: 0.8)
            }
        case "huracan_cortante":
            spawnRing(at: origin, radius: 185, color: Palette.xpCyan,
                      duration: 0.5, lineWidth: 9, fillAlpha: 0.12)
            for enemy in enemies where !enemy.dead
                && vDist(enemy.position, origin) < 185 + enemy.radius
                && enemy.miniBoss == nil && enemy.kind != .chef {
                enemy.knockback = vAdd(
                    enemy.knockback,
                    vScale(vNorm(vSub(origin, enemy.position)), 170))
            }
            a4AreaDamage(center: origin, radius: 185, damage: 34,
                         knock: 60, source: origin)
            sound.play("feather", minInterval: 0.1, volume: 0.8)
        case "grito_amanecer":
            spawnRing(at: origin, radius: 230, color: Palette.gold,
                      duration: 0.5, lineWidth: 10, fillAlpha: 0.16)
            for enemy in enemies where !enemy.dead
                && vDist(enemy.position, origin) < 230 + enemy.radius
                && enemy.miniBoss == nil && enemy.kind != .chef {
                enemy.stunTimer = max(enemy.stunTimer, 0.75)
            }
            a4AreaDamage(center: origin, radius: 230, damage: 32,
                         knock: 340, source: origin)
            sound.play("cluck", minInterval: 0.1, volume: 0.9)
        case "madre_ceiba":
            spawnRing(at: origin, radius: 205, color: Palette.green,
                      duration: 0.55, lineWidth: 9, fillAlpha: 0.16)
            a4AreaDamage(center: origin, radius: 205, damage: 34,
                         knock: 180, source: origin)
            hp = min(maxHP, hp + 3)
            sound.play("heart_tree", minInterval: 0.1, volume: 0.8)
        case "corriente_guardiana":
            spawnRing(at: origin, radius: 215, color: Palette.xpCyan,
                      duration: 0.5, lineWidth: 9, fillAlpha: 0.14)
            for enemy in enemies where !enemy.dead
                && vDist(enemy.position, origin) < 215 + enemy.radius {
                enemy.slowTimer = max(enemy.slowTimer, 1.2)
            }
            a4AreaDamage(center: origin, radius: 215, damage: 46,
                         knock: 300, source: origin)
            sound.play("agua", minInterval: 0.1, volume: 0.8)
        case "ventisca_glacial":
            spawnRing(at: origin, radius: 215, color: Palette.xpCyan,
                      duration: 0.5, lineWidth: 9, fillAlpha: 0.16)
            for enemy in enemies where !enemy.dead
                && vDist(enemy.position, origin) < 215 + enemy.radius {
                enemy.slowTimer = max(enemy.slowTimer, 1.6)
                if enemy.miniBoss == nil && enemy.kind != .chef {
                    enemy.stunTimer = max(enemy.stunTimer, 0.4)
                }
            }
            a4AreaDamage(center: origin, radius: 215, damage: 40,
                         knock: 280, source: origin)
            sound.play("nieve", minInterval: 0.1, volume: 0.8)
        default:   // destino_certero: los de más vida primero
            let targets = enemies
                .filter { !$0.dead && vDist($0.position, origin) < 470 }
                .sorted { $0.hp > $1.hp }
                .prefix(3)
            for target in targets {
                spawnRing(at: target.position, radius: 56,
                          color: Palette.xpCyan, duration: 0.35,
                          lineWidth: 7, fillAlpha: 0.16)
                applyDamage(target, 68,
                            knockback: vScale(
                                vNorm(vSub(target.position, origin)), 200),
                            source: origin)
            }
            if !targets.isEmpty {
                sound.play("rifle", minInterval: 0.1, volume: 0.8)
            }
        }
    }

    // MARK: 3) Élites con nombre + 7) diario de enemigos

    /// Id de diario según tipo/skin/jefe (badge de restyle manda).
    func sys51DiaryID(for enemy: Enemy) -> String {
        if !enemy.sys51DiaryID.isEmpty { return enemy.sys51DiaryID }
        if enemy === a5BossEnemy {
            switch a5BossKindRaw {
            case "carnicero": return "jefe_carnicero"
            case "quebrantador": return "quebrantador"
            case "llorona": return "llorona"
            case "caiman": return "caiman"
            default: break
            }
        }
        if let mini = enemy.miniBoss {
            switch mini {
            case .zorroAlfa: return "zorro_alfa"
            case .mapacheBlindado: return "mapache_blindado"
            case .murcielagoMayor: return "murcielago_mayor"
            }
        }
        if enemy.elite { return "elite" }
        switch enemy.kind {
        case .rat: return "rata"
        case .fox: return "zorro"
        case .bat: return "murcielago"
        case .raccoon: return "mapache"
        case .chef: return "chef"
        }
    }

    /// Hook de a5Restyle: el badge dice qué skin es (cuervo, sombra,
    /// carnicero, fantasma, cangrejo, cocinero... de cualquier nivel).
    func sys51TagRestyled(_ enemy: Enemy, badge: String) {
        let map = ["CUERVO": "cuervo", "SOMBRA": "sombra",
                   "CARNICERO": "carnicero",
                   "ESPANTAPÁJAROS": "espantapajaros",
                   "FANTASMA": "fantasma", "ESPÍRITU": "espiritu",
                   "CANGREJO": "cangrejo", "PEZ VOLADOR": "pez",
                   "COCINERO": "cocinero", "SOUS-CHEF": "souschef"]
        if let id = map[badge] {
            enemy.sys51DiaryID = id
            sys51RecordSeen(id)
        }
    }

    func sys51RecordSeen(_ id: String) {
        sys51Bump("cluck.sys51.diary.seen.\(id)")
    }

    /// Al nacer: diario + élite con nombre, rasgo y placa grande.
    func sys51OnSpawn(_ enemy: Enemy) {
        sys51RecordSeen(sys51DiaryID(for: enemy))
        guard enemy.elite, enemy.miniBoss == nil else { return }
        let names = sys51EliteNames(for: enemy.kind)
        sys51EliteSeq += 1
        let name = names[(sys51EliteSeq - 1) % max(1, names.count)]
        let traits = ["VELOZ", "BLINDADO", "FURIOSO", "DORADO"]
        let trait = traits[(sys51EliteSeq - 1) % traits.count]
        enemy.sys51EliteName = name
        enemy.sys51EliteTrait = trait
        enemy.sys51DiaryID = "elite"
        // Rasgo real, no solo nombre (balance suave sobre el élite base).
        switch trait {
        case "VELOZ":
            enemy.speed = min(enemy.speed * 1.22,
                              enemy.kind == .fox
                                  ? (isBloodRun ? Balance.lunaFoxSpeedCap
                                                : Balance.foxSpeedCap)
                                  : Balance.batSpeedCap)
            enemy.hp *= 0.85; enemy.maxHP = enemy.hp
        case "BLINDADO":
            enemy.hp *= 1.30; enemy.maxHP = enemy.hp; enemy.speed *= 0.88
        case "FURIOSO":
            enemy.damage *= 1.25; enemy.speed *= 1.08
        default:   // DORADO
            enemy.xpValue *= 2
        }
        // Placa con nombre sobre la estrella: se lee de lejos.
        let plate = SKNode()
        let label = makeLabel("♛ \(name)", size: 15, color: Palette.gold)
        let back = makePanel(width: max(120, label.frame.width + 26),
                             height: 30,
                             fill: SKColor(red: 0.04, green: 0.05,
                                           blue: 0.10, alpha: 0.88),
                             stroke: Palette.gold, radius: 15,
                             lineWidth: 1.8)
        plate.addChild(back)
        label.zPosition = 1
        place(label, at: .zero)
        plate.addChild(label)
        let traitLabel = makeLabel(trait, size: 12, color: Palette.xpCyan)
        place(traitLabel, at: CGPoint(x: 0, y: -24))
        traitLabel.zPosition = 1
        plate.addChild(traitLabel)
        plate.position = CGPoint(x: 0, y: enemy.radius * 2.1 + 34)
        plate.zPosition = 7
        plate.name = "sys51-elite-nameplate"
        enemy.node.addChild(plate)
        plate.setScale(0.6)
        plate.run(SKAction.scale(to: 1.0, duration: 0.25))
        if sys51CanPersist {
            var seen = UserDefaults.standard.stringArray(
                forKey: "cluck.sys51.eliteNamesSeen") ?? []
            if !seen.contains(name) {
                seen.append(name)
                UserDefaults.standard.set(
                    seen, forKey: "cluck.sys51.eliteNamesSeen")
            }
        }
    }

    func sys51OnKill(_ enemy: Enemy) {
        let id = sys51DiaryID(for: enemy)
        sys51Bump("cluck.sys51.diary.kills.\(id)")
        if enemy.elite && enemy.miniBoss == nil {
            sys51RunElites += 1
            sys51Bump("cluck.sys51.stats.elites")
            let bonus = enemy.sys51EliteTrait == "DORADO" ? 30 : 15
            if sys51CanPersist && state == .playing {
                _ = a5AddCoins(bonus, reason: enemy.sys51EliteName)
            }
            if !enemy.sys51EliteName.isEmpty {
                floatingTextAt(enemy.position,
                               "♛ \(enemy.sys51EliteName) cayó · +\(bonus)●")
            }
        }
    }

    func sys51Update(dt: Double) {
        sys51UpdateCombo(dt: dt)
    }

    /// Pista al recoger un ingrediente: poco texto, sobre el jugador.
    func sys51IngredientHint(for choice: LevelChoice) {
        guard state == .levelUp || state == .playing else { return }
        var hint = ""
        switch choice.kind {
        case .weapon(let id):
            if sys51EvoReady(id) {
                hint = "📖 ¡LISTO! \(a4EvolutionName(id))"
            } else if weaponLevel(id) > 0 {
                hint = "📖 \(a4WeaponName(id)) N5 + "
                    + "\(sys51PassiveName(a4EvolutionRecipe(id))) N2 → "
                    + a4EvolutionName(id)
            }
        case .passive(let id):
            if let weapon = WeaponID.allCases.first(where: {
                weaponLevel($0) > 0 && !a4Evolved.contains($0)
                    && a4EvolutionRecipe($0) == id
            }) {
                hint = sys51EvoReady(weapon)
                    ? "📖 ¡LISTO! \(a4EvolutionName(weapon))"
                    : "📖 Pista: \(a4WeaponName(weapon)) → "
                        + a4EvolutionName(weapon)
            }
        case .evolution(let id):
            if let combo = sys51ComboDefs.first(where: {
                ($0.a == id || $0.b == id) && sys51ComboHint($0)
            }) {
                let other = combo.a == id ? combo.b : combo.a
                hint = "⚔ Falta \(a4EvolutionName(other)) → \(combo.name)"
            }
        default:
            break
        }
        if !hint.isEmpty {
            floatingTextAt(vAdd(playerNode.position, CGPoint(x: 0, y: 84)),
                           hint)
        }
    }
}

extension GameScene {

    // MARK: Recetario visual (menú Armas / pausa / cartas)
    // Iconos grandes, poco texto: [arma N5] + [pasiva N2] → [evolución]
    // y [evolución] + [evolución] → [legendaria combinada].
    // Lo que ya tienes brilla con ✓; lo que falta se apaga con ✗.

    func sys51OpenGuide(tab: Int, from: String) {
        sys51GuideTab = tab
        sys51GuidePage = 0
        sys51GuideReturn = from
        sound.play("ui_open", minInterval: 0)
        sys51ShowGuide()
    }

    func sys51GuideBack() {
        sys51GuideOpen = false
        sound.play("ui_back", minInterval: 0)
        switch sys51GuideReturn {
        case "pause": a5ShowingScreen = false; showPause()
        case "cards": a5ShowingScreen = false; showLevelUpOverlay()
        case "upgrades": a5ShowUpgrades()
        case "missions": a5ShowMissions()
        default: showMenu()
        }
    }

    func sys51IconBadge(icon: String, size: CGFloat, ring: SKColor,
                        badge: String, badgeColor: SKColor,
                        dimmed: Bool) -> SKNode {
        let node = SKNode()
        let circle = SKShapeNode(circleOfRadius: size * 0.62)
        circle.fillColor = SKColor(red: 0.05, green: 0.06, blue: 0.12,
                                   alpha: 0.9)
        circle.strokeColor = ring
        circle.lineWidth = 2.4
        circle.alpha = dimmed ? 0.45 : 1
        node.addChild(circle)
        let sprite = makeSprite(icon, size: size)
        sprite.zPosition = 1
        sprite.alpha = dimmed ? 0.38 : 1
        if dimmed {
            sprite.color = .black
            sprite.colorBlendFactor = 0.55
        }
        node.addChild(sprite)
        if !badge.isEmpty {
            let label = makeLabel(badge, size: 14, color: badgeColor)
            place(label, at: CGPoint(x: size * 0.52, y: -size * 0.52))
            label.zPosition = 2
            node.addChild(label)
        }
        return node
    }

    func sys51ShowGuide() {
        sys51GuideOpen = true
        a5ShowingScreen = true
        a5CurrentScreenRaw = "guide"
        showingHowTo = false
        a4ShowingSelect = false
        if state == .playing { state = .paused; worldNode.isPaused = true }
        endJoystick()
        a4EndJoystick2()
        clearOverlay()
        dimScreen(alpha: 0.94)
        let w = size.width
        let h = size.height
        let top = h / 2 - max(safeTop, 16)
        let bottom = -h / 2 + max(safeBottom, 14)

        let title = makeLabel("⚔ ARMAS", size: 30, color: Palette.gold, maxWidth: w - 36)
        place(title, at: CGPoint(x: 0, y: top - 28))
        title.zPosition = 2
        overlayNode.addChild(title)
        let sub = makeLabel("Recetario · lo que tienes brilla ✓",
                            size: 15, color: Palette.cream, font: Fonts.demi,
                            maxWidth: w - 36)
        place(sub, at: CGPoint(x: 0, y: top - 56))
        sub.zPosition = 2
        overlayNode.addChild(sub)

        // Pestañas grandes, una palabra cada una.
        let tabs = ["★ EVOLUCIONES", "⚔ COMBOS", "📖 DIARIO"]
        let tabW = (w - 32) / 3
        for (index, text) in tabs.enumerated() {
            let active = sys51GuideTab == index
            let button = makeButton(
                id: "sys51Tab\(index)", text: text, width: tabW - 6,
                height: 46,
                fill: active ? Palette.buttonGreen : Palette.panelSoft,
                fontSize: 14,
                textColor: active ? Palette.cream : Palette.dimText)
            button.position = CGPoint(
                x: -w / 2 + 16 + tabW / 2 + CGFloat(index) * tabW,
                y: top - 92)
            button.zPosition = 3
            overlayNode.addChild(button)
        }

        let contentTop = top - 128
        let contentBottom = bottom + 118
        // Foco desde carta: abrir en la página de ESA receta.
        if sys51GuideTab == 0, !sys51GuideFocusWeaponRaw.isEmpty,
           let focus = WeaponID(rawValue: sys51GuideFocusWeaponRaw),
           let index = sys51SortedEvolutions().firstIndex(of: focus) {
            let perPage = max(3, Int((contentTop - contentBottom) / 80))
            sys51GuidePage = index / perPage
        }
        if sys51GuideTab == 1, !sys51GuideFocusComboID.isEmpty {
            let perPage = max(3, Int((contentTop - contentBottom) / 92))
            if let index = sys51SortedCombos().firstIndex(
                where: { $0.id == sys51GuideFocusComboID }) {
                sys51GuidePage = index / perPage
            }
        }
        let pages: Int
        switch sys51GuideTab {
        case 1:
            pages = sys51GuideCombos(top: contentTop, bottom: contentBottom)
        case 2:
            pages = sys51GuideDiary(top: contentTop, bottom: contentBottom)
        default:
            pages = sys51GuideEvolutions(top: contentTop,
                                         bottom: contentBottom)
        }
        sys51GuidePage = min(sys51GuidePage, max(0, pages - 1))

        // Paginación + volver (texto según de dónde vienes).
        if pages > 1 {
            let prev = makeButton(id: "sys51PagePrev", text: "◀",
                                  width: 64, height: 46,
                                  fill: Palette.panelSoft, fontSize: 18)
            prev.position = CGPoint(x: -92, y: bottom + 88)
            prev.zPosition = 3
            overlayNode.addChild(prev)
            let pageLabel = makeLabel("\(sys51GuidePage + 1)/\(pages)",
                                      size: 16, color: Palette.cream)
            place(pageLabel, at: CGPoint(x: 0, y: bottom + 88))
            pageLabel.zPosition = 3
            overlayNode.addChild(pageLabel)
            let next = makeButton(id: "sys51PageNext", text: "▶",
                                  width: 64, height: 46,
                                  fill: Palette.panelSoft, fontSize: 18)
            next.position = CGPoint(x: 92, y: bottom + 88)
            next.zPosition = 3
            overlayNode.addChild(next)
        }
        let backText = sys51GuideReturn == "pause" ? "VOLVER A PAUSA"
            : (sys51GuideReturn == "cards" ? "VOLVER A CARTAS" : "VOLVER")
        let back = makeButton(id: "sys51GuideBack", text: backText,
                              width: 220, height: 52,
                              fill: Palette.buttonGreen, fontSize: 16)
        back.position = CGPoint(x: 0, y: bottom + 28)
        back.zPosition = 3
        overlayNode.addChild(back)
    }

    /// Evoluciones ordenadas por cercanía: listas, con ingrediente,
    /// arma en mano, resto. Así la pista queda arriba sin buscar.
    func sys51SortedEvolutions() -> [WeaponID] {
        WeaponID.allCases.sorted { lhs, rhs in
            func score(_ id: WeaponID) -> Int {
                if a4Evolved.contains(id) { return 0 }
                if sys51EvoReady(id) { return 1 }
                if weaponLevel(id) >= 5 || passiveLevel(
                    a4EvolutionRecipe(id)) >= 2 { return 2 }
                if sys51HasIngredient(id) { return 3 }
                if sys51EvoCount(id) > 0 { return 4 }
                return 5
            }
            let a = score(lhs), b = score(rhs)
            if a != b { return a < b }
            return weaponLevel(lhs) > weaponLevel(rhs)
        }
    }

    func sys51GuideEvolutions(top: CGFloat, bottom: CGFloat) -> Int {
        let w = size.width
        let rowH: CGFloat = 80
        let perPage = max(3, Int((top - bottom) / rowH))
        let all = sys51SortedEvolutions()
        let pages = max(1, (all.count + perPage - 1) / perPage)
        let page = min(sys51GuidePage, pages - 1)
        var y = top - rowH / 2
        for id in all.dropFirst(page * perPage).prefix(perPage) {
            let evolved = a4Evolved.contains(id)
            let ready = sys51EvoReady(id)
            let passive = a4EvolutionRecipe(id)
            let weaponLv = weaponLevel(id)
            let passiveLv = passiveLevel(passive)
            let focused = sys51GuideFocusWeaponRaw == id.rawValue
            let panel = makePanel(
                width: w - 24, height: rowH - 8,
                fill: ready || evolved ? Palette.panelSoft : Palette.panel,
                stroke: focused ? Palette.xpCyan
                    : (evolved ? Palette.gold
                       : (ready ? Palette.green : Palette.goldDark)),
                radius: 16, lineWidth: focused || ready || evolved ? 3 : 1.6)
            panel.position = CGPoint(x: 0, y: y)
            panel.zPosition = 1
            overlayNode.addChild(panel)

            var x = -w / 2 + 42
            let weaponBadge = evolved || weaponLv >= 5 ? "✓"
                : (weaponLv > 0 ? "N\(weaponLv)" : "✗")
            let weaponNode = sys51IconBadge(
                icon: weaponIcon(id), size: 46,
                ring: weaponLv >= 5 || evolved ? Palette.green
                    : Palette.goldDark,
                badge: weaponBadge,
                badgeColor: weaponLv >= 5 || evolved ? Palette.green
                    : Palette.gold,
                dimmed: weaponLv == 0 && !evolved)
            weaponNode.position = CGPoint(x: x, y: y + 8)
            weaponNode.zPosition = 2
            overlayNode.addChild(weaponNode)
            let weaponReq = makeLabel("N5", size: 12, color: Palette.dimText)
            place(weaponReq, at: CGPoint(x: x, y: y - 30))
            weaponReq.zPosition = 2
            overlayNode.addChild(weaponReq)

            x += 44
            let plus = makeLabel("+", size: 22, color: Palette.cream)
            place(plus, at: CGPoint(x: x, y: y + 8))
            plus.zPosition = 2
            overlayNode.addChild(plus)

            x += 40
            let passiveBadge = passiveLv >= 2 ? "✓"
                : (passiveLv > 0 ? "N\(passiveLv)" : "✗")
            let passiveNode = sys51IconBadge(
                icon: passiveIcon(passive), size: 40,
                ring: passiveLv >= 2 ? Palette.green : Palette.xpCyan,
                badge: passiveBadge,
                badgeColor: passiveLv >= 2 ? Palette.green : Palette.xpCyan,
                dimmed: passiveLv == 0)
            passiveNode.position = CGPoint(x: x, y: y + 8)
            passiveNode.zPosition = 2
            overlayNode.addChild(passiveNode)
            let passiveReq = makeLabel("N2", size: 12, color: Palette.dimText)
            place(passiveReq, at: CGPoint(x: x, y: y - 30))
            passiveReq.zPosition = 2
            overlayNode.addChild(passiveReq)

            x += 44
            let arrow = makeLabel("→", size: 24,
                                  color: ready || evolved ? Palette.green
                                      : Palette.gold)
            place(arrow, at: CGPoint(x: x, y: y + 8))
            arrow.zPosition = 2
            overlayNode.addChild(arrow)

            x += 46
            let resultNode = sys51IconBadge(
                icon: sys51EvolutionIcon(id), size: 56,
                ring: Palette.gold,
                badge: evolved ? "★" : "",
                badgeColor: Palette.gold,
                dimmed: !evolved && !ready && !sys51HasIngredient(id))
            resultNode.position = CGPoint(x: x, y: y + 6)
            resultNode.zPosition = 2
            overlayNode.addChild(resultNode)
            if ready {
                resultNode.run(SKAction.repeatForever(SKAction.sequence([
                    SKAction.scale(to: 1.06, duration: 0.45),
                    SKAction.scale(to: 1.0, duration: 0.45)
                ])))
            }

            // Nombre + estado centrados en su zona, sin corte.
            let textX = x + 42
            let textW = w / 2 - 12 - textX
            let textCenter = textX + textW / 2
            let name = makeTextBlock(a4EvolutionName(id), size: 15,
                                     color: Palette.cream,
                                     maxWidth: textW, maxHeight: 34)
            name.position = CGPoint(x: textCenter, y: y + 16)
            name.zPosition = 2
            overlayNode.addChild(name)
            let status: String
            let statusColor: SKColor
            if evolved {
                status = "★ EVOLUCIONADA"
                statusColor = Palette.gold
            } else if ready {
                status = "¡LISTO! Sube de nivel"
                statusColor = Palette.green
            } else if weaponLv >= 5 {
                status = "Falta \(sys51PassiveName(passive)) N2"
                statusColor = Palette.xpCyan
            } else if passiveLv >= 2 {
                status = "Falta \(a4WeaponName(id)) N5"
                statusColor = Palette.xpCyan
            } else if sys51HasIngredient(id) {
                status = "📖 ¡Ya tienes un ingrediente!"
                statusColor = Palette.gold
            } else if sys51EvoCount(id) > 0 {
                status = "Hecha x\(sys51EvoCount(id)) antes"
                statusColor = Palette.dimText
            } else {
                status = "\(a4WeaponName(id)) + \(sys51PassiveName(passive))"
                statusColor = Palette.dimText
            }
            let statusLabel = makeTextBlock(status, size: 13.5,
                                            color: statusColor,
                                            font: Fonts.demi,
                                            maxWidth: textW, maxHeight: 30)
            statusLabel.position = CGPoint(x: textCenter, y: y - 16)
            statusLabel.zPosition = 2
            overlayNode.addChild(statusLabel)
            y -= rowH
        }
        return pages
    }

    func sys51SortedCombos() -> [Sys51ComboDef] {
        sys51ComboDefs.sorted { lhs, rhs in
            func score(_ def: Sys51ComboDef) -> Int {
                if sys51ComboReady(def) { return 0 }
                if sys51ComboHint(def) { return 1 }
                if sys51ComboUnlocked(def.id) { return 2 }
                return 3
            }
            return score(lhs) < score(rhs)
        }
    }

    func sys51GuideCombos(top: CGFloat, bottom: CGFloat) -> Int {
        let w = size.width
        let rowH: CGFloat = 92
        let perPage = max(3, Int((top - bottom) / rowH))
        let all = sys51SortedCombos()
        let pages = max(1, (all.count + perPage - 1) / perPage)
        let page = min(sys51GuidePage, pages - 1)
        var y = top - rowH / 2
        for def in all.dropFirst(page * perPage).prefix(perPage) {
            let unlocked = sys51ComboUnlocked(def.id)
            let ready = sys51ComboReady(def)
            let hint = sys51ComboHint(def)
            let equipped = sys51EquippedCombo == def.id
            let focused = sys51GuideFocusComboID == def.id
            let panel = makePanel(
                width: w - 24, height: rowH - 8,
                fill: ready || equipped ? Palette.panelSoft : Palette.panel,
                stroke: focused ? Palette.xpCyan
                    : (equipped ? Palette.gold
                       : (ready ? Palette.green : Palette.goldDark)),
                radius: 16,
                lineWidth: focused || ready || equipped ? 3 : 1.6)
            panel.position = CGPoint(x: 0, y: y)
            panel.zPosition = 1
            overlayNode.addChild(panel)

            var x = -w / 2 + 42
            for weapon in [def.a, def.b] {
                let has = a4Evolved.contains(weapon)
                let node = sys51IconBadge(
                    icon: sys51EvolutionIcon(weapon), size: 46,
                    ring: has ? Palette.green : Palette.goldDark,
                    badge: has ? "✓" : "★",
                    badgeColor: has ? Palette.green : Palette.gold,
                    dimmed: !has)
                node.position = CGPoint(x: x, y: y + 10)
                node.zPosition = 2
                overlayNode.addChild(node)
                let req = makeLabel("EVOL.", size: 11,
                                    color: Palette.dimText)
                place(req, at: CGPoint(x: x, y: y - 32))
                req.zPosition = 2
                overlayNode.addChild(req)
                x += 44
                let symbol = makeLabel(weapon == def.a ? "+" : "→",
                                       size: 24,
                                       color: ready ? Palette.green
                                           : Palette.cream)
                place(symbol, at: CGPoint(x: x, y: y + 10))
                symbol.zPosition = 2
                overlayNode.addChild(symbol)
                x += 44
            }
            let resultNode = sys51IconBadge(
                icon: a4Icon(def.icon, fallback: "star"), size: 58,
                ring: Palette.gold, badge: equipped ? "★" : "",
                badgeColor: Palette.gold,
                dimmed: !unlocked && !hint && !ready)
            resultNode.position = CGPoint(x: x, y: y + 8)
            resultNode.zPosition = 2
            overlayNode.addChild(resultNode)
            if ready && !equipped {
                resultNode.run(SKAction.repeatForever(SKAction.sequence([
                    SKAction.scale(to: 1.06, duration: 0.45),
                    SKAction.scale(to: 1.0, duration: 0.45)
                ])))
            }

            let textX = x + 44
            let textW = w / 2 - 12 - textX
            let textCenter = textX + textW / 2
            let name = makeTextBlock(def.name, size: 15,
                                     color: Palette.cream,
                                     maxWidth: textW, maxHeight: 34)
            name.position = CGPoint(x: textCenter, y: y + 26)
            name.zPosition = 2
            overlayNode.addChild(name)
            let status = equipped && ready ? "★ ACTIVA · \(def.detail)"
                : ready ? "¡LISTO! \(def.detail)"
                : hint ? "📖 Falta 1 evolución"
                : unlocked ? "Desbloqueada · 2 evoluciones"
                : "2 evoluciones en 1 noche"
            let statusLabel = makeTextBlock(
                status, size: 13.5,
                color: ready ? Palette.green
                    : (hint ? Palette.gold : Palette.dimText),
                font: Fonts.demi, maxWidth: textW, maxHeight: 30)
            statusLabel.position = CGPoint(x: textCenter, y: y + 2)
            statusLabel.zPosition = 2
            overlayNode.addChild(statusLabel)
            if unlocked {
                let equip = makeButton(
                    id: "sys51ComboEquip-\(def.id)",
                    text: equipped ? "★ USANDO" : "USAR",
                    width: 92, height: 34,
                    fill: equipped ? Palette.buttonGreen
                        : Palette.panelSoft,
                    fontSize: 13)
                equip.position = CGPoint(x: textCenter, y: y - 28)
                equip.zPosition = 3
                overlayNode.addChild(equip)
            }
            y -= rowH
        }
        return pages
    }

    func sys51GuideDiary(top: CGFloat, bottom: CGFloat) -> Int {
        let w = size.width
        let cols = 3
        let cellW = (w - 32) / CGFloat(cols)
        let cellH: CGFloat = 124
        let rowsPerPage = max(2, Int((top - 18 - bottom - 26) / cellH))
        let perPage = cols * rowsPerPage
        let all = sys51DiaryDefs
        let pages = max(1, (all.count + perPage - 1) / perPage)
        let page = min(sys51GuidePage, pages - 1)
        let seenCount = all.filter { sys51DiarySeen($0.id) > 0 }.count
        let header = makeLabel(
            "Vistos \(seenCount)/\(all.count) · ♛ élites "
                + "\(sys51Stat("stats.elites")) · ★ evoluciones "
                + "\(sys51Stat("stats.evolutions")) · ⚔ combos "
                + "\(sys51Stat("stats.combos"))",
            size: 14, color: Palette.gold, font: Fonts.demi,
            maxWidth: w - 24)
        place(header, at: CGPoint(x: 0, y: top - 2))
        header.zPosition = 2
        overlayNode.addChild(header)
        for (index, def) in all.dropFirst(page * perPage)
            .prefix(perPage).enumerated() {
            let col = index % cols
            let row = index / cols
            let cx = -w / 2 + 16 + cellW / 2 + CGFloat(col) * cellW
            let cy = top - 18 - cellH / 2 - CGFloat(row) * cellH
            let seen = sys51DiarySeen(def.id)
            let kills = sys51DiaryKills(def.id)
            let panel = makePanel(
                width: cellW - 8, height: cellH - 8,
                fill: seen > 0 ? Palette.panelSoft : Palette.panel,
                stroke: kills > 0 ? Palette.gold : Palette.goldDark,
                radius: 14, lineWidth: kills > 0 ? 2.4 : 1.4)
            panel.position = CGPoint(x: cx, y: cy)
            panel.zPosition = 1
            overlayNode.addChild(panel)
            let icon = makeSprite(a4Icon(def.icon, fallback: "star"),
                                  size: 58)
            icon.position = CGPoint(x: cx, y: cy + 28)
            icon.zPosition = 2
            if seen == 0 {
                icon.color = .black
                icon.colorBlendFactor = 0.82
                icon.alpha = 0.75
            }
            overlayNode.addChild(icon)
            let name = makeLabel(seen > 0 ? def.name : "???", size: 12.5,
                                 color: seen > 0 ? Palette.cream
                                     : Palette.dimText,
                                 maxWidth: cellW - 14)
            place(name, at: CGPoint(x: cx, y: cy - 14))
            name.zPosition = 2
            overlayNode.addChild(name)
            let detailText = seen > 0
                ? "Visto \(seen) · Caídos \(kills)" : "Aún no aparece"
            let detail = makeLabel(detailText, size: 12.5,
                                   color: Palette.dimText, font: Fonts.demi,
                                   maxWidth: cellW - 12)
            place(detail, at: CGPoint(x: cx, y: cy - 30))
            detail.zPosition = 2
            overlayNode.addChild(detail)
            if seen > 0 {
                let tip = makeTextBlock(def.tip, size: 11.5,
                                        color: Palette.xpCyan,
                                        font: Fonts.demi,
                                        maxWidth: cellW - 14, maxHeight: 24)
                tip.position = CGPoint(x: cx, y: cy - 47)
                tip.zPosition = 2
                overlayNode.addChild(tip)
            }
        }
        // Nombres de élites descubiertos (colección).
        let names = UserDefaults.standard.stringArray(
            forKey: "cluck.sys51.eliteNamesSeen") ?? []
        if !names.isEmpty {
            let label = makeLabel(
                "♛ \(names.joined(separator: " · "))",
                size: 13, color: Palette.gold, font: Fonts.demi,
                maxWidth: w - 32)
            place(label, at: CGPoint(x: 0, y: bottom + 12))
            label.zPosition = 2
            overlayNode.addChild(label)
        }
        return pages
    }

    // MARK: Pistas en cartas + botón en pausa

    /// ¿Esta carta toca una receta? (para reservar la franja y el botón)
    func sys51CardRecipeFocus(for choice: LevelChoice)
        -> (weapon: WeaponID?, comboID: String?) {
        switch choice.kind {
        case .weapon(let id):
            return a4Evolved.contains(id) ? (nil, nil) : (id, nil)
        case .passive(let id):
            let weapon = WeaponID.allCases.first(where: {
                weaponLevel($0) > 0 && !a4Evolved.contains($0)
                    && a4EvolutionRecipe($0) == id
            })
            return (weapon, nil)
        case .evolution(let id):
            let combo = sys51ComboDefs.first(where: {
                $0.a == id || $0.b == id
            })
            return (nil, combo?.id)
        default:
            return (nil, nil)
        }
    }

    /// Tira visual en la carta, contenida en `maxWidth` (Alpha 5.2):
    /// iconos centrados en su zona y nombre centrado con wrap/shrink.
    /// Nunca se sale ni tapa la descripción: la carta reserva su franja.
    func sys51CardHintNode(for choice: LevelChoice,
                           maxWidth: CGFloat = 232) -> SKNode? {
        let leftIcon: String
        let rightIcon: String
        let resultIcon: String
        let text: String
        let hot: Bool
        switch choice.kind {
        case .weapon(let id):
            if a4Evolved.contains(id) { return nil }
            leftIcon = weaponIcon(id)
            rightIcon = passiveIcon(a4EvolutionRecipe(id))
            resultIcon = sys51EvolutionIcon(id)
            hot = sys51EvoReady(id)
                || passiveLevel(a4EvolutionRecipe(id)) >= 2
            text = hot ? "¡PISTA! \(a4EvolutionName(id))"
                : a4EvolutionName(id)
        case .passive(let id):
            guard let weapon = WeaponID.allCases.first(where: {
                weaponLevel($0) > 0 && !a4Evolved.contains($0)
                    && a4EvolutionRecipe($0) == id
            }) else { return nil }
            leftIcon = weaponIcon(weapon)
            rightIcon = passiveIcon(id)
            resultIcon = sys51EvolutionIcon(weapon)
            hot = sys51EvoReady(weapon) || weaponLevel(weapon) >= 5
            text = hot ? "¡PISTA! \(a4EvolutionName(weapon))"
                : a4EvolutionName(weapon)
        case .evolution(let id):
            guard let combo = sys51ComboDefs.first(where: {
                $0.a == id || $0.b == id
            }) else { return nil }
            let other = combo.a == id ? combo.b : combo.a
            leftIcon = sys51EvolutionIcon(id)
            rightIcon = sys51EvolutionIcon(other)
            resultIcon = a4Icon(combo.icon, fallback: "star")
            hot = a4Evolved.contains(other)
            text = hot ? "¡COMBO! \(combo.name)" : combo.name
        default:
            return nil
        }
        let width = max(150, maxWidth)
        let node = SKNode()
        let back = makePanel(
            width: width, height: 36,
            fill: SKColor(red: 0.04, green: 0.07, blue: 0.10, alpha: 0.92),
            stroke: hot ? Palette.green : Palette.gold,
            radius: 18, lineWidth: hot ? 2.6 : 1.8)
        node.addChild(back)
        // Zona de iconos fija a la izquierda; nombre centrado en el resto.
        let iconZone: CGFloat = 104
        var x = -width / 2 + 18
        for (index, iconName) in [leftIcon, rightIcon, resultIcon]
            .enumerated() {
            let icon = makeSprite(iconName, size: index == 2 ? 28 : 23)
            icon.position = CGPoint(x: x, y: 0)
            icon.zPosition = 1
            node.addChild(icon)
            if index < 2 {
                let symbol = makeLabel(index == 0 ? "+" : "→", size: 15,
                                       color: hot ? Palette.green
                                           : Palette.gold)
                place(symbol, at: CGPoint(x: x + 17, y: 0))
                symbol.zPosition = 1
                node.addChild(symbol)
            }
            x += 34
        }
        let textW = width - iconZone - 12
        let label = makeTextBlock(
            text, size: 12.5,
            color: hot ? Palette.green : Palette.gold, font: Fonts.demi,
            maxWidth: textW, maxHeight: 32)
        label.position = CGPoint(x: -width / 2 + iconZone + textW / 2, y: 0)
        label.zPosition = 1
        node.addChild(label)
        if hot {
            // Pulso de brillo, no de escala: el marco nunca se sale.
            back.run(SKAction.repeatForever(SKAction.sequence([
                SKAction.fadeAlpha(to: 0.72, duration: 0.4),
                SKAction.fadeAlpha(to: 1.0, duration: 0.4)
            ])))
        }
        return node
    }

    /// Botón Ver recetas en pausa: abre el recetario y vuelve a pausa
    /// sin perder la corrida.
    func sys51PauseHook() {
        let button = makeButton(id: "sys51GuidePause",
                                text: "📖 Ver recetas",
                                width: min(262, size.width - 96),
                                height: 52, fill: Palette.wood,
                                fontSize: 18, textColor: Palette.gold)
        let safeBottomY = -size.height / 2 + max(safeBottom, 14)
        button.position = CGPoint(x: 0, y: max(-248, safeBottomY + 30))
        button.zPosition = 2
        overlayNode.addChild(button)
    }

    /// Botón libro en la pantalla de cartas (esquina, no tapa cartas).
    func sys51CardsHook() {
        let button = makeButton(id: "sys51GuideCards", text: "📖",
                                width: 54, height: 54,
                                fill: Palette.wood, fontSize: 24,
                                textColor: Palette.gold)
        button.position = CGPoint(
            x: size.width / 2 - 42,
            y: size.height / 2 - max(safeTop, 14) - 34)
        button.zPosition = 4
        overlayNode.addChild(button)
        // Aviso si hay evolución/combo listo entre las cartas.
        let ready = choices.contains { choice in
            if case .evolution = choice.kind { return true }
            return false
        }
        if ready {
            let badge = makeLabel("★", size: 20, color: Palette.green)
            place(badge, at: CGPoint(x: button.position.x + 24,
                                     y: button.position.y + 24))
            badge.zPosition = 5
            overlayNode.addChild(badge)
        }
    }

    func sys51Activate(_ id: String) -> Bool {
        switch id {
        case "sys51MenuWeapons", "sys51MenuGuide":
            sys51OpenGuide(tab: 0, from: "menu"); return true
        case "sys51MenuDiary":
            sys51OpenGuide(tab: 2, from: "menu"); return true
        case "sys51GuidePause":
            sys51GuideFocusWeaponRaw = ""
            sys51GuideFocusComboID = ""
            sys51OpenGuide(tab: 0, from: "pause"); return true
        case "sys51GuideCards":
            sys51GuideFocusWeaponRaw = ""
            sys51GuideFocusComboID = ""
            sys51OpenGuide(tab: 0, from: "cards"); return true
        case "sys51GuideUpgrades":
            sys51OpenGuide(tab: 0, from: "upgrades"); return true
        case "sys51GuideMissions":
            sys51OpenGuide(tab: 2, from: "missions"); return true
        case "sys51GuideBack":
            sys51GuideBack(); return true
        case "sys51Tab0", "sys51Tab1", "sys51Tab2":
            sys51GuideTab = Int(id.dropFirst(8)) ?? 0
            sys51GuidePage = 0
            sound.play("tap", minInterval: 0)
            sys51ShowGuide(); return true
        case "sys51PagePrev":
            sys51GuidePage = max(0, sys51GuidePage - 1)
            sound.play("tap", minInterval: 0)
            sys51ShowGuide(); return true
        case "sys51PageNext":
            sys51GuidePage += 1
            sound.play("tap", minInterval: 0)
            sys51ShowGuide(); return true
        default:
            if id.hasPrefix("sys51CardRecipe"),
               let index = Int(id.dropFirst(15)),
               choices.indices.contains(index) {
                let focus = sys51CardRecipeFocus(for: choices[index])
                sys51GuideFocusWeaponRaw = focus.weapon?.rawValue ?? ""
                sys51GuideFocusComboID = focus.comboID ?? ""
                sys51OpenGuide(tab: focus.comboID != nil ? 1 : 0,
                               from: "cards")
                return true
            }
            if id.hasPrefix("sys51ComboEquip-") {
                let key = String(id.dropFirst(16))
                if sys51ComboUnlocked(key) {
                    UserDefaults.standard.set(
                        key, forKey: "cluck.sys51.comboEquipped")
                    sound.play("equip", minInterval: 0)
                } else {
                    sound.play("ui_back", minInterval: 0, volume: 0.6)
                }
                sys51ShowGuide()
                return true
            }
            return false
        }
    }
}

extension GameScene {

    // MARK: Smoke local/CI (CLUCK_SYS51_ok) — no pisa el save real

    func sys51SmokeExercise() {
        var ok = true
        var log: [String] = []
        func check(_ name: String, _ condition: Bool) {
            ok = ok && condition
            log.append("\(name)=\(condition)")
        }
        let defaults = UserDefaults.standard
        var snapshot: [String: Any] = [:]
        for (key, value) in defaults.dictionaryRepresentation()
        where key.hasPrefix("cluck.sys51.") {
            snapshot[key] = value
            defaults.removeObject(forKey: key)
        }
        let savedCoins = a5Coins
        sys51SmokePersist = true

        // Recetario: 3 pestañas, paginación y volver al menú.
        showMenu()
        sys51OpenGuide(tab: 0, from: "menu")
        let evoGuideOK = sys51GuideOpen
            && buttons.contains { $0.id == "sys51Tab1" }
            && buttons.contains { $0.id == "sys51GuideBack" }
        _ = sys51Activate("sys51PageNext")
        let pageOK = sys51GuidePage >= 1
        _ = sys51Activate("sys51Tab1")
        let comboGuideOK = sys51GuideTab == 1
        _ = sys51Activate("sys51Tab2")
        let diaryGuideOK = sys51GuideTab == 2
            && sys51DiaryDefs.count >= 20
        _ = sys51Activate("sys51GuideBack")
        check("guia", evoGuideOK && pageOK && comboGuideOK && diaryGuideOK
              && !sys51GuideOpen)

        // Evolución visual: icono y proyectil cambian al evolucionar.
        a4Coop = false
        a4P1Character = .pollo
        startGame()
        smokeCleanField()
        elapsed = 200
        weapons = [.huevos: 5, .lanzahuevos: 5]
        passives = [.suerte: 2, .cascara: 2]
        let baseIcon = weaponIcon(.huevos)
        if let evo = a4AvailableEvolution() { applyChoice(evo) }
        let evoVisualOK = a4Evolved.contains(.huevos)
            && weaponIcon(.huevos) == sys51EvolutionIcon(.huevos)
            && weaponIcon(.huevos) != baseIcon
            && sys51EvoCount(.huevos) == 1
        let eggNode = makeSprite("egg", size: 22)
        let egg = Projectile(kind: .egg, node: eggNode)
        sys51StyleProjectile(egg)
        let projectileOK = eggNode.name == "sys51-evo-projectile-huevos"
            && eggNode.size.width > 22
        check("evoVisual", evoVisualOK && projectileOK)

        // Combo legendario: segunda evolución lo desbloquea y pega.
        weapons = [.huevos: 5, .lanzahuevos: 5]
        passives = [.suerte: 2, .cascara: 2]
        if let evo2 = a4AvailableEvolution() { applyChoice(evo2) }
        let comboOK = sys51ComboUnlocked("nido_morteros")
            && sys51EquippedCombo == "nido_morteros"
        let dummy = spawnEnemy(
            kind: .fox,
            at: CGPoint(x: playerNode.position.x + 160,
                        y: playerNode.position.y))
        dummy.hp = 99999
        dummy.maxHP = 99999
        sys51ComboTimer = 0
        sys51UpdateCombo(dt: 0.016)
        check("combo", comboOK && dummy.hp < 99999)

        // Élite con nombre/rasgo/placa + diario visto/caído.
        smokeCleanField()
        elapsed = 240
        let savedRunMode = runMode
        runMode = .bloodMoon   // élite 2,2%: nacimiento real, sin forzar
        var elite: Enemy? = nil
        for _ in 0..<600 where elite == nil {
            let candidate = spawnEnemy(
                kind: .rat,
                at: CGPoint(x: playerNode.position.x + 200,
                            y: playerNode.position.y))
            if candidate.elite { elite = candidate }
            candidate.node.removeFromParent()
            enemies.removeAll { $0 === candidate }
        }
        var eliteOK = false
        if let elite = elite {
            eliteOK = !elite.sys51EliteName.isEmpty
                && !elite.sys51EliteTrait.isEmpty
                && elite.node.children.contains {
                    $0.name == "sys51-elite-nameplate"
                }
                && sys51DiarySeen("elite") > 0
            elite.dead = true
            enemies.append(elite)
            worldNode.addChild(elite.node)
            cleanupDead()
            eliteOK = eliteOK && sys51DiaryKills("elite") > 0
                && sys51RunElites > 0
        }
        runMode = savedRunMode
        check("eliteDiario", eliteOK)

        // Pista en carta + botón recetas en pausa.
        weapons = [.escopeta: 3]
        passives = [.cascara: 2]
        let hint = sys51CardHintNode(for: weaponChoice(.escopeta))
        showPause()
        let pauseOK = buttons.contains { $0.id == "sys51GuidePause" }
        _ = sys51Activate("sys51GuidePause")
        let pauseGuideOK = sys51GuideOpen && sys51GuideReturn == "pause"
        _ = sys51Activate("sys51GuideBack")
        check("pistas", hint != nil && pauseOK && pauseGuideOK
              && state == .paused)

        // Sin mascotas/compañeros en todo lo nuevo.
        check("sinPets", !smokeWorldHasPetNode())

        // Restaurar save real y volver al menú limpio.
        for key in defaults.dictionaryRepresentation().keys
        where key.hasPrefix("cluck.sys51.") {
            defaults.removeObject(forKey: key)
        }
        for (key, value) in snapshot { defaults.set(value, forKey: key) }
        sys51SmokePersist = false
        a5Coins = savedCoins
        a5SaveCoins()
        showMenu()
        print("CLUCK_SYS51_\(ok ? "ok" : "FALLO") \(log.joined(separator: " "))")
        print("SMOKE-APP: SYS51 \(ok ? "ok" : "FALLO") \(log.joined(separator: " "))")
    }
}
