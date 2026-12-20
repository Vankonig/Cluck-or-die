import SpriteKit
import UIKit

// MARK: - Alpha 5.1 balance: partidas de 30 minutos (William)
//
// Timeline clara, sin solapes (aviso 30 s antes de cada hito):
//   5:00 evento de nivel · 10:00 mini-jefe 1 (Zorro Alfa, cofre)
//   15:00 evento de nivel (en Luna Roja: Quebrantador secreto, cofre)
//   20:00 mini-jefe 2 (Mapache Blindado, cofre)
//   25:00 evento de nivel · 30:00 jefe final del nivel (victoria)
// Si un mini-jefe sigue en pie cuando toca el siguiente hito de jefe,
// el siguiente ESPERA (regla de no-apilado + respiro): nunca hay dos
// jefes a la vez ni mini+final en el mismo minuto por diseño.
//
// Este archivo concentra las perillas nuevas (niveles, Luna Roja,
// topes justos, próximo hito en el HUD) para no pisar menú/personajes/
// niveles/sistemas. Modelo y números: tools/balance-alpha51.py/.md.

enum A51Timeline {
    static let event1: Double = 300        // 5:00
    static let mini1: Double = 600         // 10:00
    static let event2: Double = 900        // 15:00
    static let mini2: Double = 1200        // 20:00
    static let event3: Double = 1500       // 25:00
    static let finalBoss: Double = 1800    // 30:00
    static let warnBefore: Double = 30     // aviso de cada hito
    static let milestones: [(at: Double, label: String)] = [
        (event1, "EVENTO"), (mini1, "MINI-JEFE"), (event2, "EVENTO"),
        (mini2, "MINI-JEFE"), (event3, "EVENTO"), (finalBoss, "JEFE FINAL")
    ]
}

/// Perillas de dificultad/recompensa por nivel (sobre la Granja).
/// La moneda vive en A5Level.coinMult; aquí spawn/HP/daño/velocidad/XP.
struct A51LevelKnobs {
    var spawn: Double
    var hp: Double
    var damage: Double
    var speed: Double
    var xp: Double
    var boss: Double        // jefe final del nivel
    var eliteBonus: Double
}

extension A5Level {
    var a51Knobs: A51LevelKnobs {
        switch self {
        case .granja:
            return A51LevelKnobs(spawn: 1.00, hp: 1.00, damage: 1.00,
                                 speed: 1.00, xp: 1.00, boss: 1.00,
                                 eliteBonus: 0.000)
        case .maizal:
            return A51LevelKnobs(spawn: 1.05, hp: 1.06, damage: 1.04,
                                 speed: 1.01, xp: 1.05, boss: 1.04,
                                 eliteBonus: 0.001)
        case .carniceria:
            return A51LevelKnobs(spawn: 1.08, hp: 1.13, damage: 1.08,
                                 speed: 1.02, xp: 1.10, boss: 1.07,
                                 eliteBonus: 0.002)
        case .ceiba:
            return A51LevelKnobs(spawn: 1.11, hp: 1.20, damage: 1.12,
                                 speed: 1.03, xp: 1.15, boss: 1.10,
                                 eliteBonus: 0.003)
        case .cementerio:
            return A51LevelKnobs(spawn: 1.13, hp: 1.25, damage: 1.14,
                                 speed: 1.03, xp: 1.18, boss: 1.13,
                                 eliteBonus: 0.004)
        case .rio:
            return A51LevelKnobs(spawn: 1.15, hp: 1.30, damage: 1.17,
                                 speed: 1.04, xp: 1.22, boss: 1.16,
                                 eliteBonus: 0.005)
        case .cocina:
            return A51LevelKnobs(spawn: 1.18, hp: 1.35, damage: 1.20,
                                 speed: 1.05, xp: 1.26, boss: 1.20,
                                 eliteBonus: 0.006)
        }
    }
}

extension GameScene {

    var a51Knobs: A51LevelKnobs { a5RunLevel.a51Knobs }

    /// Próximo hito para el HUD: "EVENTO 5:00" / "MINI-JEFE 10:00" /
    /// "JEFE FINAL 30:00". En Luna a las 15:00 el evento es el secreto.
    func a51NextMilestoneText() -> String {
        for milestone in A51Timeline.milestones where elapsed < milestone.at {
            var label = milestone.label
            if milestone.at == A51Timeline.event2 && isBloodRun
                && a5RunLevel != .ceiba {
                label = "SECRETO LUNA"
            }
            return "\(label) \(formatTime(milestone.at))"
        }
        return bossSpawned || a5BossEnemy != nil ? "¡JEFE FINAL!"
            : "JEFE FINAL 30:00"
    }

    /// Etiqueta pequeña bajo el reloj con el próximo hito. Se crea una
    /// vez y solo se reescribe cuando cambia el texto (cada hito).
    func a51RefreshNextMilestone() {
        let name = "a51-next-milestone"
        var label = hudNode.childNode(withName: name) as? SKLabelNode
        if label == nil {
            let created = makeLabel("", size: 13, color: Palette.dimText,
                                    font: Fonts.demi)
            created.name = name
            created.zPosition = 4
            hudNode.addChild(created)
            label = created
        }
        guard let label = label else { return }
        let top = size.height / 2 - max(safeTop, 14)
        place(label, at: CGPoint(x: 0, y: top - 62))
        let text = a51NextMilestoneText()
        if label.text != text { label.text = text }
        // Aviso visual en los 30 s previos al hito.
        let soon = A51Timeline.milestones.contains {
            elapsed >= $0.at - A51Timeline.warnBefore && elapsed < $0.at
        }
        label.fontColor = soon ? Palette.gold : Palette.dimText
    }

    /// Armadura con tope y suelo: nadie se vuelve intocable apilando
    /// Cáscara + personaje tanque (antes la rata tardía pegaba 1).
    func a51DamageAfterArmor(raw: Double, armor: Double) -> Double {
        let cappedArmor = min(armor, Balance.armorCap)
        return max(raw * Balance.armorFloorFraction, raw - cappedArmor)
    }

    /// Smoke de balance (CLUCK_BAL51_ok): timeline, mini-jefes, niveles,
    /// Luna Roja y topes. Sin tocar el save: solo lee constantes y
    /// spawnea en el campo de smoke ya limpio por los ejercicios previos.
    func a51SmokeExercise() {
        var ok = true
        var log: [String] = []
        func check(_ name: String, _ condition: Bool) {
            ok = ok && condition
            log.append("\(name)=\(condition)")
        }
        check("timeline", Balance.runSeconds == 1800
              && Balance.bossAt == A51Timeline.finalBoss
              && Balance.bossWarnAt == 1740
              && A51Timeline.milestones.map(\.at)
                  == [300, 600, 900, 1200, 1500, 1800])
        check("minis", Balance.miniBosses.count == 2
              && Balance.miniBosses[0].at == 600
              && Balance.miniBosses[1].at == 1200
              && Balance.miniBosses[0].kind == .zorroAlfa
              && Balance.miniBosses[1].kind == .mapacheBlindado)
        check("spawn30", Balance.spawnRate.count == 30
              && Balance.spawnRate[29] < Balance.spawnRate[28])
        // Niveles: dificultad y recompensa crecen en cadena 1->7.
        let levels = A5Level.allCases
        var chainOK = levels.count == 7
        for i in 1..<levels.count {
            chainOK = chainOK
                && levels[i].a51Knobs.hp >= levels[i - 1].a51Knobs.hp
                && levels[i].a51Knobs.xp >= levels[i - 1].a51Knobs.xp
                && levels[i].coinMult >= levels[i - 1].coinMult
        }
        check("niveles", chainOK)
        // Luna Roja: claramente más dura Y con recompensa.
        check("luna", Balance.lunaSpawnMult >= 1.35
              && Balance.lunaHPMult >= 1.30
              && Balance.lunaDamageMult >= 1.35
              && Balance.lunaCoinMult >= 1.70
              && Balance.lunaXPMult >= 1.28
              && Balance.lunaScoreMult >= 3.0)
        // Topes justos: armadura con suelo, zorro que no te alcanza.
        check("topes", a51DamageAfterArmor(raw: 10, armor: 99) >= 3.0
              && Balance.foxSpeedCap < 228
              && Balance.lunaFoxSpeedCap < 228)
        // XP de 30 min: primera carta pronto, build completa al final.
        check("xp", xpRequired(forLevel: 1) <= 10
              && xpRequired(forLevel: 20) > xpRequired(forLevel: 10))
        print("CLUCK_BAL51_\(ok ? "ok" : "FALLO") \(log.joined(separator: " "))")
        print("SMOKE-APP: BAL51 \(ok ? "ok" : "FALLO") \(log.joined(separator: " "))")
    }
}
