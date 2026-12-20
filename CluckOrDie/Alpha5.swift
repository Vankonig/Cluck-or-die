import SpriteKit
import UIKit

// MARK: - Alpha 5: sistemas (monedas, mejoras, skins, misiones/logros,
// niveles 1-7 Granja/Maizal/Carnicería/Ceiba/Cementerio/Río/Cocina,
// jefes por nivel; lo nuevo de niveles vive en Levels.swift).
// Se conecta por hooks mínimos (a5* en GameScene/Alpha4); no toca
// CharacterID/WeaponID/selección/gun overlay. Todo persiste en
// UserDefaults con claves cluck.a5.* y degrada sin assets nuevos
// (a4Icon + tinte sobre arte existente).

enum A5Level: String, CaseIterable {
    case granja, maizal, carniceria, ceiba, cementerio, rio, cocina
    var name: String {
        switch self {
        case .granja: return "1 · LA GRANJA"
        case .maizal: return "2 · EL MAIZAL"
        case .carniceria: return "3 · LA CARNICERÍA"
        case .ceiba: return "4 · LA CEIBA"
        case .cementerio: return "5 · CEMENTERIO DE LA GRANJA"
        case .rio: return "6 · RÍO DE BORIKÉN"
        case .cocina: return "7 · COCINA DEL CHEF"
        }
    }
    var shortName: String {
        switch self {
        case .granja: return "GRANJA"
        case .maizal: return "MAIZAL"
        case .carniceria: return "CARNIC."
        case .ceiba: return "CEIBA"
        case .cementerio: return "CEMENTERIO"
        case .rio: return "RÍO"
        case .cocina: return "COCINA"
        }
    }
    var detail: String {
        switch self {
        case .granja: return "La noche de siempre, granero y cercas."
        case .maizal: return "Filas de maíz, espantapájaros y cuervos."
        case .carniceria: return "Mesas, ganchos, freezers y sierras."
        case .ceiba: return "Raíces, corazón, coquíes y sombras."
        case .cementerio: return "Tumbas que despiertan, espíritus y niebla."
        case .rio: return "Corriente que empuja, puentes, cangrejos y palmas."
        case .cocina: return "Estufas, ollas que hierven y cocineros armados."
        }
    }
    var unlockText: String {
        switch self {
        case .granja: return "Disponible desde el inicio"
        case .maizal: return "Sobrevive 10:00 o gana en La Granja"
        case .carniceria: return "Sobrevive 15:00 o gana en El Maizal"
        case .ceiba: return "Derrota a El Carnicero en La Carnicería"
        case .cementerio: return "Derrota a El Quebrantador en La Ceiba"
        case .rio: return "Derrota a La Llorona en el Cementerio"
        case .cocina: return "Derrota a El Caimán en el Río de Borikén"
        }
    }
    var coinMult: Double {
        switch self {
        case .granja: return 1.0
        case .maizal: return 1.20
        case .carniceria: return 1.40
        case .ceiba: return 1.70
        case .cementerio: return 1.85
        case .rio: return 2.10
        case .cocina: return 2.40
        }
    }
    var music: String {
        switch self {
        case .granja: return "granja"
        case .maizal: return "maizal"
        case .carniceria: return "carniceria"
        case .ceiba: return "ceiba"
        case .cementerio: return "cementerio"
        case .rio: return "rio"
        case .cocina: return "cocina"
        }
    }
}

struct A5UpgradeDef {
    var id: String
    var name: String
    var icon: String
    var detail: String
    var maxLevel: Int
    var baseCost: Int
}

struct A5SkinDef {
    var id: String
    var name: String
    var character: CharacterID?   // nil = genérica para todos
    var tint: SKColor
    var blend: CGFloat
    var aura: SKColor
    var badge: String
    var price: Int
    var unlockText: String
}

struct A5MissionDef {
    var id: String
    var kind: String              // kills/time/chests/victories
    var title: String
    var target: Int
    var reward: Int
}

struct A5AchievementDef {
    var id: String
    var kind: String
    var title: String
    var target: Int
    var reward: Int
}

final class A5Scarecrow {
    let node: SKNode
    let cell: String
    var awake = false
    init(node: SKNode, cell: String) { self.node = node; self.cell = cell }
}

final class A5Hazard {
    let node: SKNode
    let point: CGPoint
    let radius: CGFloat
    let kind: String              // root / saw / shadow
    var timer: Double
    var struck = false
    var damage: Double = 20
    init(node: SKNode, point: CGPoint, radius: CGFloat, kind: String, timer: Double) {
        self.node = node; self.point = point; self.radius = radius
        self.kind = kind; self.timer = timer
    }
}

extension GameScene {

    // MARK: Catálogos

    var a5UpgradeDefs: [A5UpgradeDef] {
        [
            A5UpgradeDef(id: "vida", name: "VIDA", icon: "heart",
                         detail: "+12 de vida máxima por nivel", maxLevel: 5, baseCost: 60),
            A5UpgradeDef(id: "velocidad", name: "VELOCIDAD", icon: "feather",
                         detail: "+3% de velocidad por nivel", maxLevel: 5, baseCost: 55),
            A5UpgradeDef(id: "iman", name: "IMÁN", icon: "magnet",
                         detail: "+35 de imán de maíz por nivel", maxLevel: 5, baseCost: 45),
            A5UpgradeDef(id: "suerte", name: "SUERTE", icon: "star",
                         detail: "+1,5% crítico y más corazones por nivel", maxLevel: 5, baseCost: 70),
            A5UpgradeDef(id: "reroll", name: "OTRA MANO", icon: "goldenegg",
                         detail: "+1 reroll por corrida y nivel", maxLevel: 3, baseCost: 120)
        ]
    }

    var a5SkinDefs: [A5SkinDef] {
        [
            A5SkinDef(id: "clasico", name: "Clásico", character: nil,
                      tint: .white, blend: 0, aura: Palette.gold, badge: "",
                      price: 0, unlockText: "Disponible"),
            A5SkinDef(id: "dorado", name: "Dorado", character: nil,
                      tint: Palette.gold, blend: 0.55,
                      aura: SKColor(red: 1, green: 0.82, blue: 0.3, alpha: 1),
                      badge: "★", price: 200, unlockText: "200 monedas"),
            A5SkinDef(id: "fantasma", name: "Fantasma", character: nil,
                      tint: SKColor(red: 0.75, green: 0.92, blue: 1, alpha: 1), blend: 0.6,
                      aura: Palette.xpCyan, badge: "☾",
                      price: 250, unlockText: "250 monedas"),
            A5SkinDef(id: "sangre", name: "Luna de Sangre", character: nil,
                      tint: Palette.red, blend: 0.5, aura: Palette.blood, badge: "☾",
                      price: 300, unlockText: "300 monedas o gana Luna de Sangre"),
            A5SkinDef(id: "hoja", name: "Hoja de Ceiba", character: nil,
                      tint: SKColor(red: 0.35, green: 0.95, blue: 0.45, alpha: 1), blend: 0.45,
                      aura: Palette.green, badge: "❧",
                      price: 350, unlockText: "350 monedas"),
            A5SkinDef(id: "sheriff", name: "Sheriff", character: .pollo,
                      tint: SKColor(red: 0.95, green: 0.72, blue: 0.42, alpha: 1), blend: 0.4,
                      aura: Palette.lantern, badge: "★",
                      price: 150, unlockText: "150 monedas"),
            A5SkinDef(id: "goldcow", name: "Vaca de Oro", character: .vaca,
                      tint: SKColor(red: 1, green: 0.78, blue: 0.2, alpha: 1), blend: 0.65,
                      aura: Palette.gold, badge: "★",
                      price: 250, unlockText: "250 monedas"),
            A5SkinDef(id: "ghosthorse", name: "Caballo Fantasma", character: .caballo,
                      tint: SKColor(red: 0.8, green: 0.9, blue: 1, alpha: 1), blend: 0.7,
                      aura: Palette.xpCyan, badge: "☾",
                      price: 250, unlockText: "250 monedas"),
            A5SkinDef(id: "ceiba", name: "Guardiana Ceiba", character: .caona,
                      tint: SKColor(red: 0.3, green: 1, blue: 0.55, alpha: 1), blend: 0.5,
                      aura: Palette.green, badge: "❧",
                      price: 0, unlockText: "Derrota a El Quebrantador"),
            A5SkinDef(id: "lodo", name: "Rey del Lodo", character: .cerdo,
                      tint: SKColor(red: 0.62, green: 0.42, blue: 0.25, alpha: 1), blend: 0.5,
                      aura: Palette.wood, badge: "♛",
                      price: 200, unlockText: "200 monedas"),
            A5SkinDef(id: "hielo", name: "Reina de Hielo", character: .cabra,
                      tint: SKColor(red: 0.65, green: 0.9, blue: 1, alpha: 1), blend: 0.55,
                      aura: Palette.xpCyan, badge: "❄",
                      price: 200, unlockText: "200 monedas"),
            A5SkinDef(id: "lobo", name: "Lobo de Luna", character: .perro,
                      tint: SKColor(red: 0.55, green: 0.6, blue: 0.85, alpha: 1), blend: 0.55,
                      aura: Palette.dimText, badge: "☾",
                      price: 200, unlockText: "200 monedas"),
            A5SkinDef(id: "charco", name: "Rey del Charco", character: .sapo,
                      tint: SKColor(red: 0.3, green: 0.9, blue: 0.75, alpha: 1), blend: 0.45,
                      aura: Palette.green, badge: "❧",
                      price: 200, unlockText: "200 monedas"),
            A5SkinDef(id: "tormenta", name: "Nube de Tormenta", character: .oveja,
                      tint: SKColor(red: 0.65, green: 0.55, blue: 1, alpha: 1), blend: 0.5,
                      aura: Palette.xpCyan, badge: "⚡",
                      price: 200, unlockText: "200 monedas"),
            A5SkinDef(id: "guardiana", name: "Guardiana de Luna",
                      character: .nutria,
                      tint: SKColor(red: 0.45, green: 0.8, blue: 1, alpha: 1),
                      blend: 0.45, aura: Palette.xpCyan, badge: "☾",
                      price: 200, unlockText: "200 monedas"),
            A5SkinDef(id: "glaciar", name: "Glaciar Errante",
                      character: .pinguino,
                      tint: SKColor(red: 0.55, green: 0.9, blue: 1, alpha: 1),
                      blend: 0.45, aura: Palette.xpCyan, badge: "❄",
                      price: 200, unlockText: "200 monedas")
        ]
    }

    var a5AchievementDefs: [A5AchievementDef] {
        [
            A5AchievementDef(id: "k100", kind: "kills", title: "100 derrotados", target: 100, reward: 40),
            A5AchievementDef(id: "k500", kind: "kills", title: "500 derrotados", target: 500, reward: 120),
            A5AchievementDef(id: "k2000", kind: "kills", title: "2.000 derrotados", target: 2000, reward: 400),
            A5AchievementDef(id: "t600", kind: "time", title: "Sobrevive 30:00 en total", target: 1800, reward: 80),
            A5AchievementDef(id: "t3600", kind: "time", title: "Sobrevive 2 horas en total", target: 7200, reward: 300),
            A5AchievementDef(id: "v1", kind: "victories", title: "Primera victoria", target: 1, reward: 150),
            A5AchievementDef(id: "v5", kind: "victories", title: "5 victorias", target: 5, reward: 500),
            A5AchievementDef(id: "c3", kind: "chests", title: "Abre 3 cofres", target: 3, reward: 60),
            A5AchievementDef(id: "c15", kind: "chests", title: "Abre 15 cofres", target: 15, reward: 250),
            A5AchievementDef(id: "c40", kind: "chests", title: "Abre 40 cofres", target: 40, reward: 500),
            A5AchievementDef(id: "k5000", kind: "kills", title: "5.000 derrotados", target: 5000, reward: 800),
            A5AchievementDef(id: "carnicero", kind: "carnicero", title: "Derrota a El Carnicero", target: 1, reward: 200),
            A5AchievementDef(id: "quebrantador", kind: "quebrantador", title: "Derrota a El Quebrantador", target: 1, reward: 300),
            A5AchievementDef(id: "llorona", kind: "llorona", title: "Derrota a La Llorona", target: 1, reward: 350),
            A5AchievementDef(id: "caiman", kind: "caiman", title: "Derrota a El Caimán de Borikén", target: 1, reward: 400),
            A5AchievementDef(id: "cocina", kind: "cocina", title: "Gana en la Cocina del Chef", target: 1, reward: 500)
        ]
    }

    // MARK: Persistencia / meta

    /// Migración sin mascotas/compañeros: claves viejas de pet/companion
    /// se ignoran y se borran sin tocar monedas, desbloqueos ni récords;
    /// el historial viejo pierde su segmento de maíz de compañeros.
    /// Pollitos Valientes es un ARMA (no recolecta): no se toca.
    func a5MigrateLegacyPets() {
        let d = UserDefaults.standard
        for key in d.dictionaryRepresentation().keys where key.hasPrefix("cluck.") {
            let lower = key.lowercased()
            if lower.contains("companion") || lower.contains("companero")
                || lower.contains("compañero") || lower.contains(".pet")
                || lower.contains("kuku") {
                d.removeObject(forKey: key)
            }
        }
        if let history = d.stringArray(forKey: "cluck.a5.history") {
            let clean = history.map { entry in
                entry.components(separatedBy: " · ")
                    .filter { !$0.lowercased().contains("compañeros")
                        && !$0.lowercased().contains("companeros") }
                    .joined(separator: " · ")
            }
            if clean != history {
                d.set(clean, forKey: "cluck.a5.history")
            }
        }
    }

    /// Migración sin ataque especial: borra stats/diarias/reclamos de
    /// las misiones y logros viejos, cualquier clave cluck.* de tienda
    /// o ajuste con ese nombre y el segmento del historial. Las monedas
    /// ya ganadas se quedan; el progreso sin reclamar desaparece.
    func a5MigrateLegacySpecials() { // nospecial-smoke
        let d = UserDefaults.standard
        for key in d.dictionaryRepresentation().keys where key.hasPrefix("cluck.") {
            let lower = key.lowercased()
            if lower.contains("special") || lower.contains("especial") // nospecial-smoke
                || (lower.contains("dailyclaim.")
                    && (lower.hasSuffix(".s3") || lower.hasSuffix(".s6")))
                || (lower.contains("achclaim.")
                    && (lower.hasSuffix(".s10") || lower.hasSuffix(".s50"))) {
                d.removeObject(forKey: key)
            }
        }
        if let history = d.stringArray(forKey: "cluck.a5.history") {
            let clean = history.map { entry in
                entry.components(separatedBy: " · ")
                    .filter { !$0.lowercased().contains("especiales") } // nospecial-smoke
                    .joined(separator: " · ")
            }
            if clean != history {
                d.set(clean, forKey: "cluck.a5.history")
            }
        }
    }

    func a5LoadMeta() {
        a5MigrateLegacyPets()
        a5MigrateLegacySpecials() // nospecial-smoke
        let d = UserDefaults.standard
        a5Coins = max(0, d.integer(forKey: "cluck.a5.coins"))
        for def in a5UpgradeDefs {
            a5UpgradeLevels[def.id] = min(def.maxLevel,
                max(0, d.integer(forKey: "cluck.a5.upgrade.\(def.id)")))
            // Equipada por defecto al comprarla; el toggle persiste.
            if d.object(forKey: "cluck.a5.equip.\(def.id)") == nil
                || d.bool(forKey: "cluck.a5.equip.\(def.id)") {
                a5UpgradeEquipped.insert(def.id)
            } else {
                a5UpgradeEquipped.remove(def.id)
            }
        }
        let savedLevel = d.string(forKey: "cluck.a5.level") ?? "granja"
        a5SelectedLevelRaw = A5Level(rawValue: savedLevel) != nil ? savedLevel : "granja"
        if !a5LevelUnlocked(a5SelectedLevel) { a5SelectedLevelRaw = "granja" }
        a5MetaLoaded = true
    }

    func a5SaveCoins() {
        UserDefaults.standard.set(a5Coins, forKey: "cluck.a5.coins")
    }

    @discardableResult
    func a5AddCoins(_ amount: Int, reason: String = "") -> Int {
        if amount == 0 { return a5Coins }
        a5Coins = max(0, a5Coins + amount)
        a5SaveCoins()
        if amount > 0 && state == .playing {
            floatingText("+\(amount) MONEDAS", color: Palette.gold)
            sound.play("coin", minInterval: 0.15, volume: 0.8)
        }
        if !reason.isEmpty { a5Notice = reason }
        return a5Coins
    }

    var a5SelectedLevel: A5Level { A5Level(rawValue: a5SelectedLevelRaw) ?? .granja }
    var a5RunLevel: A5Level { A5Level(rawValue: a5RunLevelRaw) ?? .granja }

    func a5LevelUnlocked(_ level: A5Level) -> Bool {
        lvlUnlocked(level)
    }

    func a5UnlockLevel(_ level: A5Level, announce: Bool = true) {
        let key = "cluck.a5.unlock.\(level.rawValue)"
        if UserDefaults.standard.bool(forKey: key) { return }
        UserDefaults.standard.set(true, forKey: key)
        a5Notice = "¡NIVEL DESBLOQUEADO: \(level.name)!"
        if announce && state == .playing {
            showBanner("¡NIVEL DESBLOQUEADO!", sub: level.name, color: Palette.gold)
            sound.play("unlock", minInterval: 0)
        }
    }

    // MARK: Mejoras permanentes

    func a5UpgradeLevel(_ id: String) -> Int { a5UpgradeLevels[id] ?? 0 }

    /// Nivel que de verdad aplica: comprado Y equipado.
    func a5EquippedLevel(_ id: String) -> Int {
        a5UpgradeEquipped.contains(id) ? a5UpgradeLevel(id) : 0
    }

    func a5UpgradeCost(_ def: A5UpgradeDef) -> Int? {
        let level = a5UpgradeLevel(def.id)
        if level >= def.maxLevel { return nil }
        return def.baseCost * (level + 1) + level * level * 25
    }

    var a5BonusHP: Double { Double(a5EquippedLevel("vida")) * 12.0 }
    var a5SpeedMult: CGFloat { 1.0 + CGFloat(a5EquippedLevel("velocidad")) * 0.03 }
    var a5BonusMagnet: CGFloat { CGFloat(a5EquippedLevel("iman")) * 35.0 }
    var a5BonusCrit: Double { Double(a5EquippedLevel("suerte")) * 0.015 }
    var a5BonusHeart: Double { Double(a5EquippedLevel("suerte")) * 0.004 }
    var a5BonusRerolls: Int { a5EquippedLevel("reroll") }

    @discardableResult
    func a5BuyUpgrade(_ def: A5UpgradeDef) -> Bool {
        guard let cost = a5UpgradeCost(def), a5Coins >= cost else {
            sound.play("ui_back", minInterval: 0, volume: 0.6)
            throttledHaptic(mediumHaptic)
            return false
        }
        a5Coins -= cost
        a5SaveCoins()
        let level = a5UpgradeLevel(def.id) + 1
        a5UpgradeLevels[def.id] = level
        a5UpgradeEquipped.insert(def.id)
        let d = UserDefaults.standard
        d.set(level, forKey: "cluck.a5.upgrade.\(def.id)")
        d.set(true, forKey: "cluck.a5.equip.\(def.id)")
        sound.play("buy", minInterval: 0)
        gatedNotify(.success)
        return true
    }

    func a5ToggleEquip(_ def: A5UpgradeDef) {
        if a5UpgradeLevel(def.id) <= 0 { return }
        if a5UpgradeEquipped.contains(def.id) {
            a5UpgradeEquipped.remove(def.id)
        } else {
            a5UpgradeEquipped.insert(def.id)
        }
        UserDefaults.standard.set(a5UpgradeEquipped.contains(def.id),
                                  forKey: "cluck.a5.equip.\(def.id)")
        sound.play("equip", minInterval: 0)
    }

    // MARK: Skins

    func a5Skins(for character: CharacterID) -> [A5SkinDef] {
        a5SkinDefs.filter { $0.character == nil || $0.character == character }
    }

    func a5SkinOwned(_ skin: A5SkinDef, character: CharacterID) -> Bool {
        if skin.id == "clasico" { return true }
        let d = UserDefaults.standard
        if d.bool(forKey: "cluck.a5.skinOwned.\(character.rawValue).\(skin.id)") {
            return true
        }
        if skin.id == "ceiba" {
            return d.integer(forKey: "cluck.a5.stat.quebrantador") > 0
        }
        if skin.id == "sangre" && loadRecords(.bloodMoon).victories > 0 {
            return true
        }
        return false
    }

    func a5SelectedSkin(for character: CharacterID) -> A5SkinDef {
        let saved = UserDefaults.standard.string(
            forKey: "cluck.a5.skin.\(character.rawValue)") ?? "clasico"
        if let skin = a5Skins(for: character).first(where: { $0.id == saved }),
           a5SkinOwned(skin, character: character) {
            return skin
        }
        return a5SkinDefs[0]
    }

    @discardableResult
    func a5ChooseSkin(_ skin: A5SkinDef, character: CharacterID) -> Bool {
        if !a5SkinOwned(skin, character: character) {
            guard skin.price > 0, a5Coins >= skin.price else {
                sound.play("ui_back", minInterval: 0, volume: 0.6)
                throttledHaptic(mediumHaptic)
                return false
            }
            a5Coins -= skin.price
            a5SaveCoins()
            UserDefaults.standard.set(true,
                forKey: "cluck.a5.skinOwned.\(character.rawValue).\(skin.id)")
            sound.play("unlock", minInterval: 0)
        } else {
            sound.play("equip", minInterval: 0)
        }
        UserDefaults.standard.set(skin.id,
                                  forKey: "cluck.a5.skin.\(character.rawValue)")
        gatedNotify(.success)
        return true
    }

    // MARK: Misiones diarias + logros

    func a5TodayKey() -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    /// 3 misiones deterministas por fecha: mismo día, mismas misiones.
    func a5DailyMissions() -> [A5MissionDef] {
        let pool: [A5MissionDef] = [
            A5MissionDef(id: "k600", kind: "kills", title: "Derrota 600 enemigos", target: 600, reward: 60),
            A5MissionDef(id: "k1200", kind: "kills", title: "Derrota 1.200 enemigos", target: 1200, reward: 110),
            A5MissionDef(id: "t600d", kind: "time", title: "Sobrevive 10:00 en total", target: 600, reward: 50),
            A5MissionDef(id: "t1200d", kind: "time", title: "Sobrevive 20:00 en total", target: 1200, reward: 90),
            A5MissionDef(id: "c1", kind: "chests", title: "Abre 1 cofre", target: 1, reward: 50),
            A5MissionDef(id: "c2", kind: "chests", title: "Abre 2 cofres", target: 2, reward: 90),
            A5MissionDef(id: "cofres3", kind: "chests", title: "Abre 3 cofres", target: 3, reward: 120),
            A5MissionDef(id: "t1800d", kind: "time", title: "Sobrevive 30:00 en total", target: 1800, reward: 140),
            A5MissionDef(id: "v1", kind: "victories", title: "Gana una partida de 30 min", target: 1, reward: 200),
            A5MissionDef(id: "k300d", kind: "kills", title: "Derrota 300 enemigos", target: 300, reward: 40)
        ]
        var seed: UInt64 = 1469598103934665603
        for byte in a5TodayKey().utf8 {
            seed ^= UInt64(byte)
            seed &*= 1099511628211
        }
        let rng = SeededRNG(seed: seed)
        var picked: [A5MissionDef] = []
        var usedKinds: Set<String> = []
        var guardCount = 0
        while picked.count < 3 && guardCount < 80 {
            guardCount += 1
            let candidate = pool[rng.int(0, pool.count - 1)]
            if picked.contains(where: { $0.id == candidate.id }) { continue }
            if usedKinds.contains(candidate.kind) && guardCount < 40 { continue }
            picked.append(candidate)
            usedKinds.insert(candidate.kind)
        }
        return picked
    }

    func a5DailyProgress(_ kind: String) -> Int {
        UserDefaults.standard.integer(
            forKey: "cluck.a5.daily.\(a5TodayKey()).\(kind)")
    }

    func a5Stat(_ kind: String) -> Int {
        UserDefaults.standard.integer(forKey: "cluck.a5.stat.\(kind)")
    }

    /// Único embudo de progreso: kills/tiempo/cofres/victorias
    /// (y jefes). Recompensa automática una sola vez por misión/logro.
    func a5AddProgress(_ kind: String, _ amount: Int) {
        if amount <= 0 { return }
        let d = UserDefaults.standard
        let dailyKey = "cluck.a5.daily.\(a5TodayKey()).\(kind)"
        d.set(d.integer(forKey: dailyKey) + amount, forKey: dailyKey)
        let statKey = "cluck.a5.stat.\(kind)"
        d.set(d.integer(forKey: statKey) + amount, forKey: statKey)

        for mission in a5DailyMissions() where mission.kind == kind {
            let claimKey = "cluck.a5.dailyClaim.\(a5TodayKey()).\(mission.id)"
            if !d.bool(forKey: claimKey)
                && a5DailyProgress(kind) >= mission.target {
                d.set(true, forKey: claimKey)
                a5AddCoins(mission.reward,
                           reason: "Misión diaria: \(mission.title)")
                if state == .playing {
                    showBanner("¡MISIÓN DIARIA!", sub: "\(mission.title) · +\(mission.reward) monedas",
                               color: Palette.gold)
                }
                sound.play("mission", minInterval: 0)
            }
        }
        for achievement in a5AchievementDefs where achievement.kind == kind {
            let claimKey = "cluck.a5.achClaim.\(achievement.id)"
            if !d.bool(forKey: claimKey) && a5Stat(kind) >= achievement.target {
                d.set(true, forKey: claimKey)
                a5AddCoins(achievement.reward,
                           reason: "Logro: \(achievement.title)")
                if state == .playing {
                    showBanner("¡LOGRO!", sub: "\(achievement.title) · +\(achievement.reward) monedas",
                               color: Palette.xpCyan)
                }
                sound.play("achievement", minInterval: 0)
            }
        }
    }
}

extension GameScene {

    // MARK: Menú / pantallas Alpha 5

    /// Hook al final de showMenu(): fila de sistemas + monedas + música.
    func a5MenuHook() {
        if !a5MetaLoaded { a5LoadMeta() } else { a5LoadMeta() }
        a5ShowingScreen = false
        a5CurrentScreenRaw = ""
        a5TintNode.isHidden = true
        a5BossBarNode.isHidden = true
        let w = size.width
        let h = size.height
        let base = -h / 2 + max(safeBottom, 14)

        // Monedas arriba a la izquierda, en píldora.
        let coinIcon = makeSprite(a4Icon("coin", fallback: "goldenegg"), size: 24)
        coinIcon.position = CGPoint(x: -w / 2 + 30, y: h / 2 - max(safeTop, 16) - 20)
        coinIcon.zPosition = 4
        overlayNode.addChild(coinIcon)
        let coins = makeLabel("\(a5Coins)", size: 16, color: Palette.gold,
                              font: Fonts.bold, align: .left)
        place(coins, at: CGPoint(x: -w / 2 + 48, y: coinIcon.position.y))
        coins.zPosition = 4
        overlayNode.addChild(coins)

        let items: [(String, String)] = [
            ("a5MenuUpgrades", "MEJORAS"),
            ("a5MenuSkins", "SKINS"),
            ("a5MenuMissions", "MISIONES"),
            ("a5MenuLevels", "NIVEL: \(a5SelectedLevel.shortName)")
        ]
        let buttonW = (w - 36) / 4
        for (index, item) in items.enumerated() {
            let button = makeButton(id: item.0, text: item.1, width: buttonW,
                                    height: 40, fill: Palette.panelSoft,
                                    fontSize: 13, textColor: Palette.gold)
            button.position = CGPoint(
                x: -w / 2 + 12 + buttonW / 2 + CGFloat(index) * (buttonW + 4),
                y: base + 226)
            button.zPosition = 4
            overlayNode.addChild(button)
        }
        sound.playMusic("menu")
    }

    func a5ScreenShell(title: String, sub: String) -> (top: CGFloat, bottom: CGFloat) {
        state = .menu
        a5ShowingScreen = true
        showingHowTo = false
        a4ShowingSelect = false
        worldNode.isPaused = true
        hudNode.isHidden = true
        endJoystick()
        a4EndJoystick2()
        clearOverlay()
        dimScreen(alpha: 0.92)
        let w = size.width
        let h = size.height
        let top = h / 2 - max(safeTop, 16)
        let bottom = -h / 2 + max(safeBottom, 14)
        let titleLabel = makeLabel(title, size: 30, color: Palette.gold, maxWidth: w - 250)
        place(titleLabel, at: CGPoint(x: 0, y: top - 30))
        titleLabel.zPosition = 2
        overlayNode.addChild(titleLabel)
        let subLabel = makeLabel(sub, size: 15, color: Palette.cream, font: Fonts.demi, maxWidth: w - 36)
        place(subLabel, at: CGPoint(x: 0, y: top - 62))
        subLabel.zPosition = 2
        overlayNode.addChild(subLabel)
        let coinIcon = makeSprite(a4Icon("coin", fallback: "goldenegg"), size: 22)
        coinIcon.position = CGPoint(x: -w / 2 + 28, y: top - 24)
        coinIcon.zPosition = 3
        overlayNode.addChild(coinIcon)
        let coins = makeLabel("\(a5Coins)", size: 15, color: Palette.gold,
                              font: Fonts.bold, align: .left, maxWidth: 76)
        place(coins, at: CGPoint(x: -w / 2 + 44, y: top - 24))
        coins.zPosition = 3
        overlayNode.addChild(coins)
        let back = makeButton(id: "a5Back", text: "VOLVER", width: 170, height: 50,
                              fill: Palette.buttonGreen, fontSize: 17)
        back.position = CGPoint(x: 0, y: bottom + 38)
        back.zPosition = 4
        overlayNode.addChild(back)
        return (top, bottom)
    }

    func a5ShowUpgrades() {
        a5CurrentScreenRaw = "upgrades"
        let shell = a5ScreenShell(title: "MEJORAS",
                                  sub: "Permanentes · compra y equipa con monedas")
        let w = size.width
        let weaponsButton = makeButton(id: "sys51GuideUpgrades",
                                       text: "⚔ ARMAS", width: 118,
                                       height: 42, fill: Palette.wood,
                                       fontSize: 15,
                                       textColor: Palette.gold)
        weaponsButton.position = CGPoint(x: w / 2 - 72, y: shell.top - 24)
        weaponsButton.zPosition = 4
        overlayNode.addChild(weaponsButton)
        // Alpha 5.2: filas + legendarias (7, en rejilla 4+3) caben
        // siempre entre cabecera y VOLVER, también en SE.
        let contentTop = shell.top - 96
        let contentBottom = shell.bottom + 76
        let legendaryReserve: CGFloat = 132
        let rowH = min(82, max(56, (contentTop - contentBottom
                                     - legendaryReserve) / 5))
        var y = contentTop
        for def in a5UpgradeDefs {
            let level = a5UpgradeLevel(def.id)
            let equipped = a5UpgradeEquipped.contains(def.id) && level > 0
            let panel = makePanel(width: w - 28, height: rowH - 8,
                                  fill: equipped ? Palette.panelSoft : Palette.panel,
                                  stroke: equipped ? Palette.gold : Palette.goldDark,
                                  radius: 14, lineWidth: equipped ? 2.5 : 1.6)
            panel.position = CGPoint(x: 0, y: y - rowH / 2)
            panel.zPosition = 1
            overlayNode.addChild(panel)
            let icon = makeSprite(def.icon, size: 42)
            icon.position = CGPoint(x: -w / 2 + 48, y: panel.position.y)
            icon.zPosition = 2
            overlayNode.addChild(icon)
            let pips = String(repeating: "●", count: level)
                + String(repeating: "○", count: max(0, def.maxLevel - level))
            let textLeft = -w / 2 + 80
            let textRight = w / 2 - 112
            let textCenter = (textLeft + textRight) / 2
            let name = makeLabel("\(def.name)  \(pips)", size: 16,
                                 color: Palette.cream,
                                 maxWidth: textRight - textLeft)
            place(name, at: CGPoint(x: textCenter, y: panel.position.y + 15))
            name.zPosition = 2
            overlayNode.addChild(name)
            let detail = makeTextBlock(def.detail, size: 14.5,
                                       color: Palette.dimText,
                                       font: Fonts.demi,
                                       maxWidth: textRight - textLeft,
                                       maxHeight: 28)
            detail.position = CGPoint(x: textCenter,
                                      y: panel.position.y - 14)
            detail.zPosition = 2
            overlayNode.addChild(detail)

            if let cost = a5UpgradeCost(def) {
                let buy = makeButton(id: "a5Buy-\(def.id)", text: "\(cost) ●",
                                     width: 86, height: 36,
                                     fill: a5Coins >= cost ? Palette.buttonGreen : Palette.buttonDark,
                                     fontSize: 15,
                                     textColor: a5Coins >= cost ? Palette.cream : Palette.dimText)
                buy.position = CGPoint(x: w / 2 - 62, y: panel.position.y + 13)
                buy.zPosition = 3
                overlayNode.addChild(buy)
            } else {
                let maxLabel = makeLabel("MAX", size: 15, color: Palette.gold)
                place(maxLabel, at: CGPoint(x: w / 2 - 62, y: panel.position.y + 13))
                maxLabel.zPosition = 3
                overlayNode.addChild(maxLabel)
            }
            let equip = makeButton(id: "a5Equip-\(def.id)",
                                   text: level <= 0 ? "—" : (equipped ? "EQUIPADA" : "EQUIPAR"),
                                   width: 86, height: 26,
                                   fill: equipped ? Palette.wood : Palette.buttonDark,
                                   fontSize: 11,
                                   textColor: level <= 0 ? Palette.dimText : Palette.cream)
            equip.position = CGPoint(x: w / 2 - 62, y: panel.position.y - 18)
            equip.zPosition = 3
            overlayNode.addChild(equip)
            y -= rowH
        }
        // Legendarias por nivel: desbloqueo de jefe final, equipar aquí.
        let legendaryY = y - 14
        let legendaryTitle = makeLabel("LEGENDARIAS (jefe final de cada nivel)",
                                       size: 14, color: Palette.gold, font: Fonts.demi)
        place(legendaryTitle, at: CGPoint(x: 0, y: legendaryY))
        legendaryTitle.zPosition = 2
        overlayNode.addChild(legendaryTitle)
        let legendaryW = (w - 44) / 4
        for (index, def) in a5LegendaryDefs.enumerated() {
            let unlocked = a5LegendaryUnlocked(def.id)
            let equipped = a5EquippedLegendary == def.id
            let button = makeButton(
                id: "a5Legendary-\(def.id)",
                text: unlocked ? (equipped ? "★ \(def.level.shortName)" : def.level.shortName)
                               : "🔒 \(def.level.shortName)",
                width: legendaryW, height: 40,
                fill: equipped ? Palette.buttonGreen : Palette.panelSoft,
                fontSize: 12,
                textColor: unlocked ? Palette.cream : Palette.dimText)
            let col = index % 4
            let row = index / 4
            // Segunda fila centrada (3 botones) bajo la primera (4).
            let rowCount = row == 0 ? 4 : 3
            let rowW = CGFloat(rowCount) * legendaryW
                + CGFloat(rowCount - 1) * 3
            button.position = CGPoint(
                x: -rowW / 2 + legendaryW / 2 + CGFloat(col) * (legendaryW + 3),
                y: legendaryY - 32 - CGFloat(row) * 46)
            button.zPosition = 3
            overlayNode.addChild(button)
            let icon = makeSprite(def.icon, size: 20)
            icon.position = CGPoint(x: button.position.x - legendaryW / 2 + 15,
                                    y: button.position.y)
            icon.zPosition = 3
            if !unlocked { icon.alpha = 0.45 }
            overlayNode.addChild(icon)
        }
    }

    func a5ShowSkins() {
        a5CurrentScreenRaw = "skins"
        let character = a5SkinCharacter
        let shell = a5ScreenShell(title: "SKINS",
                                  sub: "Tinte y aura en partida · por personaje")
        let w = size.width
        let cycle = makeButton(id: "a5SkinNext",
                               text: "◀ \(character.name) ▶",
                               width: min(260, w - 80), height: 46,
                               fill: Palette.wood, fontSize: 16)
        cycle.position = CGPoint(x: 0, y: shell.top - 104)
        cycle.zPosition = 3
        overlayNode.addChild(cycle)

        let selected = a5SelectedSkin(for: character)
        let portrait = makeSprite(a4Icon(character.portrait,
                                         fallback: character.prefix + "1"), size: 92)
        portrait.position = CGPoint(x: 0, y: shell.top - 182)
        portrait.zPosition = 2
        portrait.color = selected.tint
        portrait.colorBlendFactor = selected.blend
        overlayNode.addChild(portrait)
        let aura = fxSprite(softDiscTexture(), width: 150, height: 150,
                            color: selected.aura, alpha: 0.35)
        aura.blendMode = .add
        aura.position = portrait.position
        aura.zPosition = 1
        overlayNode.addChild(aura)
        if !selected.badge.isEmpty {
            let badge = makeLabel(selected.badge, size: 24, color: selected.aura)
            place(badge, at: CGPoint(x: 44, y: shell.top - 140))
            badge.zPosition = 3
            overlayNode.addChild(badge)
        }
        let equippedLabel = makeLabel("Equipada: \(selected.name)", size: 15,
                                      color: Palette.gold, font: Fonts.demi)
        place(equippedLabel, at: CGPoint(x: 0, y: shell.top - 242))
        equippedLabel.zPosition = 2
        overlayNode.addChild(equippedLabel)

        let skins = a5Skins(for: character)
        let cardW = (w - 44) / 3
        let cardH: CGFloat = 118
        let gridTop = shell.top - 272
        for (index, skin) in skins.enumerated() {
            let col = index % 3
            let row = index / 3
            let x = -w / 2 + 16 + cardW / 2 + CGFloat(col) * (cardW + 6)
            let y = gridTop - cardH / 2 - CGFloat(row) * (cardH + 10)
            let owned = a5SkinOwned(skin, character: character)
            let isSelected = selected.id == skin.id
            let panel = makePanel(width: cardW, height: cardH,
                                  fill: isSelected ? Palette.panelSoft : Palette.panel,
                                  stroke: isSelected ? Palette.gold : Palette.goldDark,
                                  radius: 14, lineWidth: isSelected ? 3 : 1.6)
            panel.position = CGPoint(x: x, y: y)
            panel.zPosition = 1
            overlayNode.addChild(panel)
            let sprite = makeSprite(character.prefix + "1", size: 54)
            sprite.position = CGPoint(x: x, y: y + 24)
            sprite.zPosition = 2
            sprite.color = skin.tint
            sprite.colorBlendFactor = owned ? skin.blend : 0.75
            if !owned { sprite.alpha = 0.65 }
            overlayNode.addChild(sprite)
            let name = makeTextBlock(skin.name, size: 13.5,
                                     color: owned ? Palette.cream : Palette.dimText,
                                     font: Fonts.demi, maxWidth: cardW - 10,
                                     maxHeight: 34)
            name.position = CGPoint(x: x, y: y - 22)
            name.zPosition = 2
            overlayNode.addChild(name)
            let statusText = isSelected ? "EQUIPADA"
                : (owned ? "Tocar: equipar"
                   : (skin.price > 0 ? "\(skin.price) monedas" : skin.unlockText))
            let status = makeTextBlock(statusText, size: 12.5,
                                       color: isSelected ? Palette.gold : Palette.dimText,
                                       font: Fonts.demi, maxWidth: cardW - 10,
                                       maxHeight: 30)
            status.position = CGPoint(x: x, y: y - 46)
            status.zPosition = 2
            overlayNode.addChild(status)
            let hit = SKNode()
            hit.addChild(SKSpriteNode(color: .clear,
                                      size: CGSize(width: cardW, height: cardH)))
            hit.position = CGPoint(x: x, y: y)
            hit.zPosition = 4
            overlayNode.addChild(hit)
            buttons.append((id: "a5Skin-\(skin.id)", node: hit))
        }
    }

    func a5ShowMissions() {
        a5CurrentScreenRaw = "missions"
        let shell = a5ScreenShell(title: "MISIONES",
                                  sub: "Diarias de hoy · recompensa automática")
        let w = size.width
        let diaryButton = makeButton(id: "sys51GuideMissions",
                                     text: "📖 DIARIO", width: 118,
                                     height: 42, fill: Palette.wood,
                                     fontSize: 15, textColor: Palette.gold)
        diaryButton.position = CGPoint(x: w / 2 - 72, y: shell.top - 24)
        diaryButton.zPosition = 4
        overlayNode.addChild(diaryButton)
        var y = shell.top - 112
        for mission in a5DailyMissions() {
            let progress = min(mission.target, a5DailyProgress(mission.kind))
            let claimed = UserDefaults.standard.bool(
                forKey: "cluck.a5.dailyClaim.\(a5TodayKey()).\(mission.id)")
            let panel = makePanel(width: w - 28, height: 62,
                                  fill: claimed ? Palette.panelSoft : Palette.panel,
                                  stroke: claimed ? Palette.green : Palette.goldDark,
                                  radius: 14)
            panel.position = CGPoint(x: 0, y: y - 31)
            panel.zPosition = 1
            overlayNode.addChild(panel)
            let title = makeLabel("\(claimed ? "✓ " : "")\(mission.title)",
                                  size: 15, color: Palette.cream,
                                  maxWidth: w - 150)
            place(title, at: CGPoint(x: -30, y: y - 20))
            title.zPosition = 2
            overlayNode.addChild(title)
            let reward = makeLabel("+\(mission.reward) ●", size: 14,
                                   color: Palette.gold, align: .right)
            place(reward, at: CGPoint(x: w / 2 - 30, y: y - 20))
            reward.zPosition = 2
            overlayNode.addChild(reward)
            let barW = w - 92
            let back = SKSpriteNode(color: Palette.barBack,
                                    size: CGSize(width: barW, height: 10))
            back.anchorPoint = CGPoint(x: 0, y: 0.5)
            back.position = CGPoint(x: -w / 2 + 30, y: y - 46)
            back.zPosition = 2
            overlayNode.addChild(back)
            let fraction = mission.target > 0
                ? CGFloat(progress) / CGFloat(mission.target) : 0
            let fill = SKSpriteNode(color: claimed ? Palette.green : Palette.xpCyan,
                                    size: CGSize(width: max(1, barW * fraction), height: 7))
            fill.anchorPoint = CGPoint(x: 0, y: 0.5)
            fill.position = back.position
            fill.zPosition = 3
            overlayNode.addChild(fill)
            let count = makeLabel("\(progress)/\(mission.target)", size: 12,
                                  color: Palette.dimText, font: Fonts.demi, align: .right)
            place(count, at: CGPoint(x: w / 2 - 30, y: y - 46))
            count.zPosition = 2
            overlayNode.addChild(count)
            y -= 74
        }
        let achTitle = makeLabel("LOGROS", size: 20, color: Palette.gold)
        place(achTitle, at: CGPoint(x: 0, y: y - 8))
        achTitle.zPosition = 2
        overlayNode.addChild(achTitle)
        y -= 36
        let rows = a5AchievementDefs
        let rowH = min(30, max(22, (y - (shell.bottom + 76)) / CGFloat(max(1, (rows.count + 1) / 2))))
        for (index, achievement) in rows.enumerated() {
            let col = index % 2
            let row = index / 2
            let claimed = UserDefaults.standard.bool(
                forKey: "cluck.a5.achClaim.\(achievement.id)")
            let progress = min(achievement.target, a5Stat(achievement.kind))
            let text = "\(claimed ? "✓" : "○") \(achievement.title) \(progress)/\(achievement.target) · +\(achievement.reward)"
            let label = makeLabel(text, size: 13,
                                  color: claimed ? Palette.green : Palette.dimText,
                                  font: Fonts.demi, maxWidth: w / 2 - 24)
            place(label, at: CGPoint(x: col == 0 ? -w / 4 : w / 4,
                                     y: y - CGFloat(row) * rowH))
            label.zPosition = 2
            overlayNode.addChild(label)
        }
    }

    func a5ShowLevels() {
        lvlShowLevels()
    }

    func a5RedrawCurrentScreen() {
        switch a5CurrentScreenRaw {
        case "upgrades": a5ShowUpgrades()
        case "skins": a5ShowSkins()
        case "missions": a5ShowMissions()
        case "levels": a5ShowLevels()
        case "settings": a5ShowSettings()
        case "history": a5ShowHistory()
        case "guide": sys51ShowGuide()
        default: showMenu()
        }
    }

    func a5Activate(_ id: String) -> Bool {
        if sys51Activate(id) { return true }   // recetario/diario/combos
        switch id {
        case "a5MenuUpgrades":
            sound.play("ui_open", minInterval: 0); a5ShowUpgrades(); return true
        case "a5MenuSkins":
            a5SkinCharacter = a4P1Character
            sound.play("ui_open", minInterval: 0); a5ShowSkins(); return true
        case "a5Play", "a5Characters":
            a5ShowingScreen = false
            sound.play("cluck", minInterval: 0)
            a4ShowCharacterSelect(); return true
        case "a5MenuSettings":
            sound.play("ui_open", minInterval: 0); a5ShowSettings(); return true
        case "a5SetHow":
            sound.play("ui_open", minInterval: 0)
            a5ShowingScreen = false; showHowTo(); return true
        case "a5ToggleLuna":
            selectedMode = selectedMode == .bloodMoon ? .normal : .bloodMoon
            UserDefaults.standard.set(selectedMode == .bloodMoon,
                                      forKey: "cluck.bloodMode")
            sound.play(selectedMode == .bloodMoon ? "horn" : "tap",
                       minInterval: 0, volume: 0.8)
            if a5CurrentScreenRaw == "settings" { a5ShowSettings() }
            else { showMenu() }
            return true
        case "a5ToggleHaptics":
            hapticsEnabled = !hapticsEnabled
            UserDefaults.standard.set(hapticsEnabled, forKey: "cluck.haptics")
            sound.play("tap", minInterval: 0)
            if hapticsEnabled {
                lastSoftHapticTime = 0
                softHaptic("ajuste", intensity: 0.5)
            }
            if a5CurrentScreenRaw == "settings" { a5ShowSettings() }
            return true
        case "a5ToggleCoop":
            a4Coop = !a4Coop
            if a4Coop { a4SelectPlayer = 1 }
            sound.play("tap", minInterval: 0)
            if a5CurrentScreenRaw == "settings" { a5ShowSettings() }
            else { showMenu() }
            return true
        case "modeNormal", "modeBlood":
            // Ids legacy del menú anterior (smoke A31 los sigue usando).
            let wanted: RunMode = id == "modeBlood" ? .bloodMoon : .normal
            if wanted != selectedMode {
                selectedMode = wanted
                UserDefaults.standard.set(wanted == .bloodMoon,
                                          forKey: "cluck.bloodMode")
                sound.play(wanted == .bloodMoon ? "horn" : "tap",
                           minInterval: 0, volume: 0.8)
            }
            showMenu(); return true
        case "a5MenuMissions":
            sound.play("ui_open", minInterval: 0); a5ShowMissions(); return true
        case "a5MenuLevels":
            sound.play("ui_open", minInterval: 0); a5ShowLevels(); return true
        case "a5History":
            sound.play("ui_open", minInterval: 0); a5ShowHistory(); return true
        case "a5Back":
            sound.play("ui_back", minInterval: 0); showMenu(); return true
        case "a5SkinNext":
            let all = CharacterID.allCases
            let index = all.firstIndex(of: a5SkinCharacter) ?? 0
            a5SkinCharacter = all[(index + 1) % all.count]
            sound.play("tap", minInterval: 0); a5ShowSkins(); return true
        case "a5VolDown":
            sound.setMasterVolume(sound.masterVolume - 0.1)
            sound.play("tap", minInterval: 0); a5RedrawCurrentScreen(); return true
        case "a5VolUp":
            sound.setMasterVolume(sound.masterVolume + 0.1)
            sound.play("tap", minInterval: 0); a5RedrawCurrentScreen(); return true
        case "a5MusicDown":
            sound.setMusicVolume(sound.musicVolume - 0.1)
            a5RedrawCurrentScreen(); return true
        case "a5MusicUp":
            sound.setMusicVolume(sound.musicVolume + 0.1)
            a5RedrawCurrentScreen(); return true
        case "a5Mute":
            sound.setMuted(!sound.muted)
            if !sound.muted { sound.playMusic("menu"); sound.play("tap", minInterval: 0) }
            a5RedrawCurrentScreen(); return true
        default:
            if id.hasPrefix("a5Buy-") {
                let key = String(id.dropFirst(6))
                if let def = a5UpgradeDefs.first(where: { $0.id == key }) {
                    _ = a5BuyUpgrade(def)
                    a5ShowUpgrades()
                    return true
                }
            }
            if id.hasPrefix("a5Equip-") {
                let key = String(id.dropFirst(8))
                if let def = a5UpgradeDefs.first(where: { $0.id == key }) {
                    a5ToggleEquip(def)
                    a5ShowUpgrades()
                    return true
                }
            }
            if id.hasPrefix("a5Skin-") {
                let key = String(id.dropFirst(7))
                if let skin = a5Skins(for: a5SkinCharacter).first(where: { $0.id == key }) {
                    _ = a5ChooseSkin(skin, character: a5SkinCharacter)
                    a5ShowSkins()
                    return true
                }
            }
            if id.hasPrefix("a5Legendary-") {
                let key = String(id.dropFirst(12))
                if a5LegendaryUnlocked(key) {
                    UserDefaults.standard.set(key, forKey: "cluck.a5.legendaryEquipped")
                    sound.play("equip", minInterval: 0)
                } else {
                    sound.play("ui_back", minInterval: 0, volume: 0.6)
                    throttledHaptic(mediumHaptic)
                }
                a5ShowUpgrades()
                return true
            }
            if id.hasPrefix("a5Level-") {
                let key = String(id.dropFirst(8))
                if let level = A5Level(rawValue: key) {
                    if a5LevelUnlocked(level) {
                        a5SelectedLevelRaw = level.rawValue
                        UserDefaults.standard.set(level.rawValue, forKey: "cluck.a5.level")
                        sound.play("equip", minInterval: 0)
                        a5ShowLevels()
                    } else {
                        sound.play("ui_back", minInterval: 0, volume: 0.6)
                        throttledHaptic(mediumHaptic)
                    }
                    return true
                }
            }
            return false
        }
    }
}

extension GameScene {

    // MARK: Ciclo de partida

    func a5StartRun() {
        if !a5MetaLoaded { a5LoadMeta() }
        a5ShowingScreen = false
        a5RunLevelRaw = a5LevelUnlocked(a5SelectedLevel)
            ? a5SelectedLevelRaw : "granja"
        a5RunKillsSeen = 0
        a5RunChests = 0
        a5RunCoinsEarned = 0
        a5EndCommitted = false
        a5PrevChestChoice = false
        a5TimeCarry = 0
        a5ProgressFlushTimer = 0
        a5CrowTimer = 14
        a5HazardTimer = 9
        a5CoquiTimer = 3
        a5MusicTimer = 0
        a5EnvCellKey = ""
        a5EnvNodes = []
        a5CornPool = []
        a5Scarecrows = []
        a5AwakenedCells = []
        a5HeartCellsUsed = []
        a5Hazards = []
        a5BossEnemy = nil
        a5BossKindRaw = ""
        a5BossRewarded = true
        a5BossAttackTimer = 0
        a5BossSummonStage = 0
        a5QuebrantadorDone = false
        a5CarniceroDone = false
        a5ChefPhase = 0
        a5ChefHazardTimer = 0
        a5LegendaryTimer = 1.2
        a5Weather = "despejado"
        a5WeatherTimer = Double.random(in: 35...55)
        a5WeatherTick = 0
        for particle in a5WeatherParticles { particle.removeFromParent() }
        a5WeatherParticles = []
        a5RunDamage = 0
        a5EnemyHPSeen = [:]

        // Mejoras permanentes aplicadas al arrancar (vida llena con bonus,
        // rerolls extra; velocidad/imán/suerte viven en los derivados).
        hp = maxHP
        if a4Coop { a4P2HP = a4P2MaxHP }
        rerollsLeft += a5BonusRerolls

        lvlStartRun()
        a5BuildSkinVisuals()
        a5PlaceLevelChests()
        a5BuildBossBar()
        a5BuildTint()
        a5UpdateEnvironment(dt: 0, force: true)
        sound.playMusic(a5DesiredMusic())
        if a5RunLevel != .granja {
            showBanner(a5RunLevel.name,
                       sub: "\(a5RunLevel.detail) Evento 5:00 · mini 10:00 · final 30:00: \(a5RunLevel.bossName).",
                       color: Palette.gold)
        }
    }

    func a5EndRun(victory: Bool) {
        if a5EndCommitted { return }
        a5EndCommitted = true
        // Progreso que solo se sabe al final.
        if victory { a5AddProgress("victories", 1) }
        a5AddProgress("runs", 1)
        lvlEndUnlocks(victory: victory)
        if victory && a5RunLevel == .cocina {
            a5AddProgress("cocina", 1)
        }
        // Monedas de la corrida: kills/tiempo/cofres/victoria,
        // con multiplicador de nivel. Nunca cero si jugaste de verdad.
        var earned = kills / 4 + Int(elapsed / 30.0)
            + a5RunChests * 15 + miniBossesDefeated * 40
            + (victory ? 180 : 0)
        earned = Int(Double(earned) * a5RunLevel.coinMult
                     * (isBloodRun ? Balance.lunaCoinMult : 1.0))
        if elapsed > 30 { earned = max(earned, 5) }
        a5RunCoinsEarned = earned
        if earned > 0 {
            a5Coins += earned
            a5SaveCoins()
            a5Notice = "+\(earned) monedas de la corrida"
        }
        a5SaveRunHistory(victory: victory)
        if victory { a5UnlockLegendary(for: a5RunLevel) }
        a5TintNode.isHidden = true
        a5BossBarNode.isHidden = true
        sound.playMusic("menu")
    }

    func a5DesiredMusic() -> String {
        if state == .menu || state == .splash || state == .ended {
            return "menu"
        }
        if !a5BossKindRaw.isEmpty, let boss = a5BossEnemy, !boss.dead {
            return lvlBossMusic(a5BossKindRaw)
        }
        if let chef = boss, !chef.dead { return "chef" }
        if let mini = activeMiniBoss, !mini.dead { return "mini" }
        if a5RunLevel != .granja { return a5RunLevel.music }
        if isBloodRun { return "luna" }
        if a4P1Character == .caona { return "caona" }
        return "granja"
    }

    // MARK: Update (desde a4Update)

    func a5Update(dt: Double) {
        // --- Progreso de misiones/logros por polling de contadores ---
        if kills > a5RunKillsSeen {
            a5AddProgress("kills", kills - a5RunKillsSeen)
            a5RunKillsSeen = kills
        }
        a5TimeCarry += dt
        if a5TimeCarry >= 1 {
            let whole = Int(a5TimeCarry)
            a5TimeCarry -= Double(whole)
            a5AddProgress("time", whole)
        }
        if chestChoiceActive && !a5PrevChestChoice {
            a5RunChests += 1
            a5AddProgress("chests", 1)
        }
        a5PrevChestChoice = chestChoiceActive

        // --- Entorno por nivel + peligros + jefes ---
        a5TrackDamage()
        a5UpdateEnvironment(dt: dt, force: false)
        a5UpdateWeather(dt: dt)
        a5UpdateLegendary(dt: dt)
        a5UpdateHazards(dt: dt)
        a5UpdateBoss(dt: dt)
        a5UpdateChefPhases(dt: dt)
        a5MaybeSpawnBosses()

        // --- Música por evento/personaje/nivel (chequeo 1/s) ---
        a5MusicTimer -= dt
        if a5MusicTimer <= 0 {
            a5MusicTimer = 1.0
            sound.playMusic(a5DesiredMusic())
        }
    }

    // MARK: Visuales de skin / tinte / barra de jefe

    func a5BuildSkinVisuals() {
        let skin1 = a5SelectedSkin(for: a4P1Character)
        a5SkinAura1.removeFromParent()
        a5SkinAura1 = fxSprite(softDiscTexture(), width: 150, height: 150,
                               color: skin1.aura, alpha: skin1.id == "clasico" ? 0.10 : 0.34)
        a5SkinAura1.blendMode = .add
        a5SkinAura1.zPosition = -2
        a5SkinAura1.position = CGPoint(x: 0, y: -4)
        playerNode.addChild(a5SkinAura1)
        a5SkinBadge1.removeFromParent()
        a5SkinBadge1 = makeLabel(skin1.badge, size: 22, color: skin1.aura)
        place(a5SkinBadge1, at: CGPoint(x: 30, y: 44))
        a5SkinBadge1.zPosition = 9
        a5SkinBadge1.isHidden = skin1.badge.isEmpty
        playerNode.addChild(a5SkinBadge1)

        a5SkinAura2.removeFromParent()
        a5SkinBadge2.removeFromParent()
        if a4Coop {
            let skin2 = a5SelectedSkin(for: a4P2Character)
            a5SkinAura2 = fxSprite(softDiscTexture(), width: 150, height: 150,
                                   color: skin2.aura, alpha: skin2.id == "clasico" ? 0.10 : 0.34)
            a5SkinAura2.blendMode = .add
            a5SkinAura2.zPosition = -2
            a5SkinAura2.position = CGPoint(x: 0, y: -4)
            a4P2Node.addChild(a5SkinAura2)
            a5SkinBadge2 = makeLabel(skin2.badge, size: 22, color: skin2.aura)
            place(a5SkinBadge2, at: CGPoint(x: 30, y: 44))
            a5SkinBadge2.zPosition = 9
            a5SkinBadge2.isHidden = skin2.badge.isEmpty
            a4P2Node.addChild(a5SkinBadge2)
        }
    }

    func a5BuildTint() {
        a5TintNode.removeFromParent()
        let color: SKColor
        switch a5RunLevel {
        case .maizal: color = SKColor(red: 0.10, green: 0.28, blue: 0.08, alpha: 0.14)
        case .carniceria: color = SKColor(red: 0.30, green: 0.34, blue: 0.38, alpha: 0.16)
        case .ceiba: color = SKColor(red: 0.05, green: 0.30, blue: 0.20, alpha: 0.15)
        case .cementerio: color = SKColor(red: 0.16, green: 0.14, blue: 0.30, alpha: 0.20)
        case .rio: color = SKColor(red: 0.05, green: 0.30, blue: 0.38, alpha: 0.15)
        case .cocina: color = SKColor(red: 0.38, green: 0.20, blue: 0.08, alpha: 0.16)
        case .granja: color = .clear
        }
        a5TintNode = SKSpriteNode(color: color,
                                  size: CGSize(width: size.width + 60,
                                               height: size.height + 60))
        a5TintNode.zPosition = 450
        a5TintNode.isUserInteractionEnabled = false
        a5TintNode.isHidden = a5RunLevel == .granja
        cameraNode.addChild(a5TintNode)
    }

    func a5BuildBossBar() {
        a5BossBarNode.removeFromParent()
        a5BossBarNode = SKNode()
        a5BossBarNode.zPosition = 60
        let bar = makeBar(height: 14, fillColor: Palette.red)
        a5BossBarBack = bar.back
        a5BossBarFill = bar.fill
        a5BossBarNode.addChild(a5BossBarBack)
        a5BossBarNode.addChild(a5BossBarFill)
        a5BossBarLabel = makeLabel("", size: 16, color: Palette.red)
        a5BossBarNode.addChild(a5BossBarLabel)
        a5BossBarNode.isHidden = true
        hudNode.addChild(a5BossBarNode)
    }

    /// Desde a4RefreshHUD (después de updatePlayer): tinte de skin que
    /// sobrevive al reseteo de color del frame + barra del jefe A5.
    func a5RefreshVisuals() {
        let show = state == .playing || state == .paused || state == .levelUp
        if show {
            let skin1 = a5SelectedSkin(for: a4P1Character)
            if playerFlashTimer <= 0 && starTimer <= 0 && !a4P1Down {
                playerSprite.color = skin1.tint
                playerSprite.colorBlendFactor = skin1.blend
            }
            a5SkinAura1.alpha = (skin1.id == "clasico" ? 0.10 : 0.30)
                + CGFloat(sin(elapsed * 3.2)) * 0.06
            if a4Coop && a4P2Flash <= 0 && !a4P2Down {
                let skin2 = a5SelectedSkin(for: a4P2Character)
                a4P2Sprite.color = skin2.tint
                a4P2Sprite.colorBlendFactor = skin2.blend
            }
            if a5TintNode.parent != nil {
                a5TintNode.size = CGSize(width: size.width + 60,
                                         height: size.height + 60)
            }
        }
        if show, let bossEnemy = a5BossEnemy, !bossEnemy.dead, bossEnemy.hp > 0 {
            a5BossBarNode.isHidden = false
            let top = size.height / 2 - max(safeTop, 14)
            let barW = max(80, size.width - 72)
            a5BossBarNode.position = CGPoint(x: 0, y: top - 112)
            setBar(a5BossBarBack, a5BossBarFill, x: -barW / 2, y: 0, width: barW)
            fillBar(a5BossBarFill, width: barW,
                    fraction: bossEnemy.hp / max(1, bossEnemy.maxHP))
            let name = lvlBossDisplayName(a5BossKindRaw)
            if a5BossBarLabel.text != name { a5BossBarLabel.text = name }
            place(a5BossBarLabel, at: CGPoint(x: 0, y: 22))
        } else {
            a5BossBarNode.isHidden = true
        }
    }

    // MARK: Restyle de enemigos (cuervo/espantapájaros/carnicero/sombra/jefes)

    func a5Restyle(_ enemy: Enemy, prefix: String?, tint: SKColor, blend: CGFloat,
                   height: CGFloat, badge: String) {
        if let prefix = prefix, UIImage(named: prefix + "1") != nil {
            enemy.frames = animFrames(prefix)
            if let first = enemy.frames.first { enemy.sprite.texture = first }
        }
        let textureSize = enemy.sprite.texture?.size() ?? CGSize(width: 100, height: 100)
        let width = textureSize.height > 1
            ? height * textureSize.width / textureSize.height : height
        enemy.sprite.size = CGSize(width: width, height: height)
        enemy.baseScaleX = abs(enemy.sprite.xScale)
        enemy.baseScaleY = abs(enemy.sprite.yScale)
        enemy.sprite.color = tint
        enemy.sprite.colorBlendFactor = blend
        enemy.baseColor = tint
        enemy.baseBlend = blend
        sys51TagRestyled(enemy, badge: badge)   // diario de enemigos
        if !badge.isEmpty {
            let label = makeLabel(badge, size: 12, color: Palette.gold)
            place(label, at: CGPoint(x: 0, y: height * 0.58))
            label.zPosition = 6
            enemy.node.addChild(label)
            enemy.crownNode = label
        }
    }

    func a5SpawnCrow(at point: CGPoint) -> Enemy {
        let crow = spawnEnemy(kind: .bat, at: point, allowElite: false)
        a4ArmEnemy(crow, weapon: .crowSpit)   // cuervo armado: escupe
        crow.hp *= 1.25; crow.maxHP = crow.hp
        a5Restyle(crow, prefix: "crow",
                  tint: SKColor(red: 0.16, green: 0.14, blue: 0.30, alpha: 1),
                  blend: UIImage(named: "crow1") != nil ? 0.25 : 0.8,
                  height: 62, badge: "CUERVO")
        sound.play("crow", minInterval: 0.4, volume: 0.7)
        return crow
    }

    func a5SpawnCarniceroRanged(at point: CGPoint) -> Enemy {
        let enemy = spawnEnemy(kind: .fox, at: point, allowElite: false)
        // Arte de carnicero con cuchillo: lanza el cuchillo, no rifle.
        a4ArmEnemy(enemy, weapon: .cleaver)
        enemy.hp *= 1.5; enemy.maxHP = enemy.hp
        enemy.damage *= 1.15
        a5Restyle(enemy, prefix: UIImage(named: "butcher1") != nil ? "butcher" : "chef",
                  tint: SKColor(red: 1, green: 0.88, blue: 0.88, alpha: 1),
                  blend: 0.35, height: 76, badge: "CARNICERO")
        return enemy
    }

    func a5SpawnSombra(at point: CGPoint) -> Enemy {
        let enemy = spawnEnemy(kind: .bat, at: point, allowElite: false)
        a4ArmEnemy(enemy, weapon: .shadowBolt)   // sombra armada: rayo
        enemy.hp *= 1.4; enemy.maxHP = enemy.hp
        a5Restyle(enemy, prefix: nil,
                  tint: SKColor(red: 0.05, green: 0.05, blue: 0.14, alpha: 1),
                  blend: 0.85, height: 72, badge: "SOMBRA")
        enemy.sprite.alpha = 0.78
        return enemy
    }

    // MARK: Peligros telegrafiados (raíces / sierras / sombras)

    func a5SpawnHazard(at point: CGPoint, radius: CGFloat, kind: String,
                       telegraph: Double = 0.85, damage: Double = 20) {
        let node = SKNode()
        node.position = point
        node.zPosition = 58
        let disc = fxSprite(softDiscTexture(), width: radius * 2, height: radius * 2,
                            color: Palette.red, alpha: 0.30)
        node.addChild(disc)
        let ring = fxSprite(ringTexture(), width: radius * 2, height: radius * 2,
                            color: Palette.red, alpha: 0.9)
        ring.zPosition = 1
        node.addChild(ring)
        let iconName: String
        switch kind {
        case "saw": iconName = a4Icon("saw", fallback: "star")
        case "root": iconName = a4Icon("roots", fallback: "weapon_roots")
        case "grave": iconName = a4Icon("lvl_grave_mound", fallback: "hay")
        case "splash": iconName = a4Icon("lvl_river_rock", fallback: "rock")
        case "fire": iconName = a4Icon("lvl_stove", fallback: "star")
        default: iconName = "bat1"
        }
        let icon = makeSprite(iconName, size: radius * 0.9)
        icon.alpha = 0.55
        icon.zPosition = 2
        if kind == "saw" {
            icon.color = SKColor(red: 0.85, green: 0.9, blue: 0.95, alpha: 1)
            icon.colorBlendFactor = 0.7
            icon.run(SKAction.repeatForever(
                SKAction.rotate(byAngle: CGFloat.pi * 2, duration: 0.45)))
        }
        node.addChild(icon)
        worldNode.addChild(node)
        let hazard = A5Hazard(node: node, point: point, radius: radius,
                              kind: kind, timer: telegraph)
        hazard.damage = damage
        a5Hazards.append(hazard)
        let hazardSound: String
        switch kind {
        case "saw": hazardSound = "saw"
        case "grave": hazardSound = "grave"
        case "splash": hazardSound = "splash"
        case "fire": hazardSound = "stove_fire"
        default: hazardSound = "root"
        }
        sound.play(hazardSound, minInterval: 0.25, volume: 0.65)
    }

    func a5UpdateHazards(dt: Double) {
        var anyDone = false
        for hazard in a5Hazards {
            hazard.timer -= dt
            let pulse = 0.85 + CGFloat(sin(elapsed * 18)) * 0.15
            hazard.node.setScale(pulse)
            if hazard.timer <= 0 && !hazard.struck {
                hazard.struck = true
                anyDone = true
                spawnRing(at: hazard.point, radius: hazard.radius,
                          color: hazard.kind == "fire" ? Palette.lantern
                              : (hazard.kind == "saw" || hazard.kind == "splash"
                                 ? Palette.xpCyan : Palette.green),
                          duration: 0.35, lineWidth: 7, fillAlpha: 0.18)
                if !a4P1Down
                    && vDist(playerNode.position, hazard.point) < hazard.radius {
                    hurtPlayer(hazard.damage)
                }
                if a4Coop && !a4P2Down
                    && vDist(a4P2Node.position, hazard.point) < hazard.radius {
                    a4HurtP2(hazard.damage)
                }
                hazard.node.removeFromParent()
            }
        }
        if anyDone { a5Hazards.removeAll { $0.struck } }
    }

    // MARK: Jefes A5 (Carnicero / Quebrantador)

    func a5MaybeSpawnBosses() {
        lvlMaybeSpawnBosses()
    }

    @discardableResult
    func a5SpawnBoss(kind: String) -> Enemy {
        if kind == "llorona" || kind == "caiman" {
            return lvlSpawnBoss(kind: kind)
        }
        let angle = randF(0, CGFloat.pi * 2)
        let point = CGPoint(x: playerNode.position.x + cos(angle) * 430,
                            y: playerNode.position.y + sin(angle) * 430)
        // Kind .raccoon a propósito: .chef cerraría la corrida al caer.
        let bossEnemy = spawnEnemy(kind: .raccoon, at: point, allowElite: false)
        bossEnemy.elite = false
        // Armado según su arte, con cooldown de jefe (ver a4ArmEnemy):
        // Quebrantador = rayo de sombra, Carnicero = cuchillo lanzado.
        a4ArmEnemy(bossEnemy, weapon: kind == "quebrantador" ? .shadowBolt : .cleaver)
        bossEnemy.guardBrokenTimer = 99999   // sin placa: no es un mapache
        bossEnemy.guardNode?.isHidden = true
        let coopMult = (a4Coop ? 1.60 : 1.0)
            * (isBloodRun ? 1.18 : 1.0) * a51Knobs.boss
        if kind == "quebrantador" {
            a5QuebrantadorDone = true
            // Final Ceiba 30:00: 14.200 x perilla nivel; secreto Luna
            // 15:00 (fuera de Ceiba): 8.200, sin perilla de jefe final.
            bossEnemy.hp = a5RunLevel == .ceiba
                ? 14200 * coopMult
                : 8200 * (a4Coop ? 1.60 : 1.0) * 1.12
            bossEnemy.speed = 84
            bossEnemy.damage = isBloodRun ? 36 : 34
            bossEnemy.radius = 48
            bossEnemy.xpValue = 80
            a5Restyle(bossEnemy, prefix: "quebrantador",
                      tint: SKColor(red: 0.35, green: 0.16, blue: 0.55, alpha: 1),
                      blend: UIImage(named: "quebrantador1") != nil ? 0.3 : 0.65,
                      height: 210, badge: "★★★")
            if UIImage(named: "quebrantador1") == nil {
                bossEnemy.frames = Array(repeating: tex(a4Icon("roots", fallback: "tree")),
                                         count: 14)
                bossEnemy.sprite.texture = bossEnemy.frames.first
            }
            showBanner("¡EL QUEBRANTADOR!",
                       sub: "La corrupción de la Ceiba despertó. Esquiva las raíces.",
                       color: Palette.red)
            sound.play("corruption", minInterval: 0)
        } else {
            a5CarniceroDone = true
            bossEnemy.hp = 13800 * coopMult   // final 30:00 x perilla nivel
            bossEnemy.speed = 98
            bossEnemy.damage = isBloodRun ? 36 : 32
            bossEnemy.radius = 44
            bossEnemy.xpValue = 70
            a5Restyle(bossEnemy,
                      prefix: UIImage(named: "butcher1") != nil ? "butcher" : "chef",
                      tint: SKColor(red: 1, green: 0.82, blue: 0.82, alpha: 1),
                      blend: 0.4, height: 190, badge: "★★★")
            showBanner("¡EL CARNICERO!",
                       sub: "Cuidado con las sierras telegrafiadas.",
                       color: Palette.red)
            sound.play("cleaver", minInterval: 0)
        }
        bossEnemy.maxHP = bossEnemy.hp
        bossEnemy.rangedCooldown += 1.2   // primer tiro de jefe, con aviso
        a5BossEnemy = bossEnemy
        a5BossKindRaw = kind
        a5BossRewarded = false
        a5BossAttackTimer = 2.2
        a5BossSummonStage = 0
        sound.play("horn", minInterval: 0)
        sound.playMusic(a5DesiredMusic())
        throttledHaptic(heavyHaptic)
        shake(9)
        return bossEnemy
    }

    func a5UpdateBoss(dt: Double) {
        guard let bossEnemy = a5BossEnemy else { return }
        if bossEnemy.dead || bossEnemy.hp <= 0 {
            if !a5BossRewarded {
                a5BossRewarded = true
                a5RewardBoss(kind: a5BossKindRaw, at: bossEnemy.position)
            }
            a5BossEnemy = nil
            a5BossKindRaw = ""
            sound.playMusic(a5DesiredMusic())
            return
        }
        bossEnemy.guardBrokenTimer = 99999
        bossEnemy.guardNode?.isHidden = true
        // Que no se teletransporte lejos como un común (distancia > 1500).
        let distance = vDist(bossEnemy.position, playerNode.position)
        if distance > 950 {
            let direction = vNorm(vSub(bossEnemy.position, playerNode.position))
            bossEnemy.position = vAdd(playerNode.position, vScale(direction, 900))
        }
        let fraction = bossEnemy.hp / max(1, bossEnemy.maxHP)
        let stage = fraction <= 0.33 ? 2 : (fraction <= 0.66 ? 1 : 0)
        if stage > a5BossSummonStage {
            a5BossSummonStage = stage
            _ = lvlBossPhase(kind: a5BossKindRaw, stage: stage,
                             bossEnemy: bossEnemy)
        }
        a5BossAttackTimer -= dt
        if a5BossAttackTimer <= 0 {
            a5BossAttackTimer = fraction <= 0.33 ? 2.4 : 3.2
            let hazardKind = lvlBossHazardKind(a5BossKindRaw)
            let targets = a4AlivePlayerPositions()
            for target in targets {
                a5SpawnHazard(at: target, radius: 92, kind: hazardKind,
                              telegraph: 0.9, damage: 24 * a51Knobs.damage
                                  * (isBloodRun ? 1.15 : 1.0))
            }
            for _ in 0..<2 {
                let offset = CGPoint(x: randF(-260, 260), y: randF(-260, 260))
                a5SpawnHazard(at: vAdd(playerNode.position, offset),
                              radius: 84, kind: hazardKind,
                              telegraph: 1.05, damage: 22 * a51Knobs.damage
                                  * (isBloodRun ? 1.15 : 1.0))
            }
        }
    }

    func a5RewardBoss(kind: String, at point: CGPoint) {
        if lvlRewardBoss(kind: kind, at: point) { return }
        burstFeathers(at: point, count: 26, spread: 230)
        spawnRing(at: point, radius: 210, color: Palette.gold,
                  duration: 0.7, lineWidth: 10, fillAlpha: 0.16)
        dropPickup(.chest, at: point)
        a5UnlockLegendary(for: kind == "quebrantador" ? .ceiba : .carniceria)
        let lunaReward = isBloodRun ? 1.5 : 1.0
        if kind == "quebrantador" {
            a5AddProgress("quebrantador", 1)
            let coins = Int(250 * lunaReward)
            a5AddCoins(coins, reason: "El Quebrantador cayó")
            a4Unlock(.caona, reason: "¡CAONA DESBLOQUEADA!")
            UserDefaults.standard.set(true,
                forKey: "cluck.a5.skinOwned.caona.ceiba")
            if a5RunLevel == .ceiba {
                a5UnlockLevel(.cementerio, announce: false)
            }
            showBanner("¡QUEBRANTADOR DERROTADO!",
                       sub: a5RunLevel == .ceiba
                           ? "+\(coins) monedas · Nivel 5 Cementerio desbloqueado"
                           : "+\(coins) monedas · Caona y skin Ceiba desbloqueadas",
                       color: Palette.gold)
        } else {
            a5AddProgress("carnicero", 1)
            let coins = Int(200 * lunaReward)
            a5AddCoins(coins, reason: "El Carnicero cayó")
            a5UnlockLevel(.ceiba, announce: false)
            showBanner("¡CARNICERO DERROTADO!",
                       sub: "+\(coins) monedas · Nivel 4 La Ceiba desbloqueado",
                       color: Palette.gold)
        }
        sound.play("unlock", minInterval: 0)
        gatedNotify(.success)
        shake(8)
        lvlBossVictory(kind: kind)
    }
}

extension GameScene {

    // MARK: Entorno por nivel (props reciclados por celda determinista)

    func a5CellHash(_ x: Int, _ y: Int, _ salt: Int) -> UInt64 {
        var h = UInt64(bitPattern: Int64(x) &* 374761393 ^ Int64(y) &* 668265263
                       ^ Int64(salt) &* 2246822519 ^ 0x5DEECE66D)
        h ^= h >> 33
        h &*= 0xff51afd7ed558ccd
        h ^= h >> 33
        return h
    }

    func a5UpdateEnvironment(dt: Double, force: Bool) {
        switch a5RunLevel {
        case .granja:
            lvlTimedEvents()
        case .maizal:
            lvlTimedEvents()
            a5UpdateMaizal(dt: dt)
        case .carniceria:
            lvlTimedEvents()
            a5UpdateInterior(dt: dt, force: force)
            // Sierras ambientales telegrafiadas + carniceros ranged.
            a5HazardTimer -= dt
            if a5HazardTimer <= 0 && !smokeMode {
                a5HazardTimer = Double.random(in: 7...11)
                let offset = CGPoint(x: randF(-240, 240), y: randF(-240, 240))
                a5SpawnHazard(at: vAdd(playerNode.position, offset),
                              radius: 96, kind: "saw", telegraph: 1.0, damage: 18)
            }
            a5CrowTimer -= dt
            if a5CrowTimer <= 0 && !smokeMode {
                a5CrowTimer = Double.random(in: 16...24)
                if enemies.count < Balance.maxEnemies - 4 {
                    _ = a5SpawnCarniceroRanged(at: spawnPosition(margin: 80))
                }
            }
        case .ceiba:
            lvlTimedEvents()
            a5UpdateCeiba(dt: dt, force: force)
            a5CrowTimer -= dt
            if a5CrowTimer <= 0 && !smokeMode {
                a5CrowTimer = Double.random(in: 15...22)
                if enemies.count < Balance.maxEnemies - 4 {
                    _ = a5SpawnSombra(at: spawnPosition(margin: 80))
                }
            }
            a5CoquiTimer -= dt
            if a5CoquiTimer <= 0 {
                a5CoquiTimer = Double.random(in: 3.5...7)
                sound.play("coqui", minInterval: 0, volume: 0.55)
            }
        case .cementerio:
            lvlUpdateCementerio(dt: dt, force: force)
        case .rio:
            lvlUpdateRio(dt: dt, force: force)
        case .cocina:
            lvlUpdateCocina(dt: dt, force: force)
        }
    }

    // --- El Maizal: filas de maíz (visión parcial), espantapájaros, cuervos ---
    func a5UpdateMaizal(dt: Double) {
        let player = playerNode.position
        let spacingX: CGFloat = 96
        let spacingY: CGFloat = 84
        let cols = Int(size.width / spacingX) + 3
        let rows = Int(size.height / spacingY) + 3
        let needed = cols * rows
        while a5CornPool.count < needed {
            let stalk = makeSprite(a4Icon("corn_stalk", fallback: "corn"),
                                   width: 54, height: 150)
            stalk.anchorPoint = CGPoint(x: 0.5, y: 0.08)
            stalk.color = SKColor(red: 0.45, green: 0.85, blue: 0.35, alpha: 1)
            stalk.colorBlendFactor = UIImage(named: "corn_stalk") != nil ? 0.15 : 0.55
            stalk.alpha = 0.94
            worldNode.addChild(stalk)
            a5CornPool.append(stalk)
        }
        let baseCol = Int(floor((player.x - size.width / 2) / spacingX)) - 1
        let baseRow = Int(floor((player.y - size.height / 2) / spacingY)) - 1
        var index = 0
        for row in 0..<rows {
            for col in 0..<cols {
                if index >= a5CornPool.count { break }
                let cellX = baseCol + col
                let cellY = baseRow + row
                let stalk = a5CornPool[index]
                index += 1
                let hash = a5CellHash(cellX, cellY, 7)
                // Huecos deterministas: senderos entre filas.
                if hash % 100 < 20 || (cellX % 5 == 0 && hash % 100 < 55) {
                    stalk.isHidden = true
                    continue
                }
                stalk.isHidden = false
                let jitterX = CGFloat(hash % 37) - 18
                let x = CGFloat(cellX) * spacingX + jitterX
                let y = CGFloat(cellY) * spacingY + CGFloat((hash >> 8) % 29) - 14
                stalk.position = CGPoint(x: x, y: y)
                // Profundidad: el maíz al sur tapa parcialmente al jugador.
                stalk.zPosition = depthZ(forY: y) + 0.4
                stalk.zRotation = CGFloat(sin(elapsed * 1.6
                    + Double(hash % 628) / 100.0)) * 0.045
            }
        }
        for extra in index..<a5CornPool.count {
            a5CornPool[extra].isHidden = true
        }

        // Espantapájaros dormidos por celda grande; despiertan al acercarte.
        let cellSize: CGFloat = 650
        let centerX = Int(floor(player.x / cellSize))
        let centerY = Int(floor(player.y / cellSize))
        for dx in -1...1 {
            for dy in -1...1 {
                let cx = centerX + dx
                let cy = centerY + dy
                let key = "\(cx),\(cy)"
                if a5AwakenedCells.contains(key) { continue }
                if a5Scarecrows.contains(where: { $0.cell == key }) { continue }
                let hash = a5CellHash(cx, cy, 21)
                if hash % 100 >= 62 { continue }
                let point = CGPoint(
                    x: CGFloat(cx) * cellSize + 140 + CGFloat(hash % 370),
                    y: CGFloat(cy) * cellSize + 140 + CGFloat((hash >> 10) % 370))
                if vDist(point, CGPoint.zero) < 360 { continue }
                let node = SKNode()
                node.position = point
                node.zPosition = depthZ(forY: point.y)
                let sprite = makeSprite(a4Icon("scarecrow", fallback: "hay"),
                                        width: 84, height: 118)
                sprite.anchorPoint = CGPoint(x: 0.5, y: 0.1)
                if UIImage(named: "scarecrow") == nil {
                    sprite.color = SKColor(red: 0.9, green: 0.75, blue: 0.4, alpha: 1)
                    sprite.colorBlendFactor = 0.4
                }
                node.addChild(sprite)
                let hat = makeSprite("chef1", size: 40)
                hat.position = CGPoint(x: 0, y: 104)
                hat.alpha = UIImage(named: "scarecrow") != nil ? 0 : 0.9
                node.addChild(hat)
                let prop = lvlRegisterProp(node: node, sprite: sprite,
                                           center: point, radius: 26,
                                           kind: "scarecrow")
                a5Scarecrows.append(A5Scarecrow(node: prop.node, cell: key))
            }
        }
        for scarecrow in a5Scarecrows where !scarecrow.awake {
            let point = scarecrow.node.position
            if vDist(point, player) > 1500 {
                lvlRemoveProp(near: point)
                scarecrow.node.removeFromParent()
                scarecrow.awake = true   // reciclado: la celda puede renacer
                continue
            }
            if vDist(point, player) < 175 && state == .playing && !smokeMode {
                scarecrow.awake = true
                a5AwakenedCells.insert(scarecrow.cell)
                lvlRemoveProp(near: point)
                scarecrow.node.removeFromParent()
                let enemy = spawnEnemy(kind: .raccoon, at: point, allowElite: false)
                a4DisarmEnemy(enemy)   // espantapájaros: sin arma, cuerpo a cuerpo
                enemy.hp *= 2.4; enemy.maxHP = enemy.hp
                enemy.speed = 118
                enemy.damage *= 1.2
                a5Restyle(enemy, prefix: UIImage(named: "scarecrow") != nil ? nil : "chef",
                          tint: SKColor(red: 0.95, green: 0.78, blue: 0.42, alpha: 1),
                          blend: 0.45, height: 104, badge: "ESPANTAPÁJAROS")
                if UIImage(named: "scarecrow") != nil {
                    enemy.frames = Array(repeating: tex("scarecrow"), count: 14)
                    enemy.sprite.texture = tex("scarecrow")
                }
                floatingTextAt(point, "¡DESPERTÓ!")
                sound.play("scarecrow", minInterval: 0)
                throttledHaptic(mediumHaptic)
            }
        }
        a5Scarecrows.removeAll { $0.awake }

        // Cuervos ranged periódicos.
        a5CrowTimer -= dt
        if a5CrowTimer <= 0 && !smokeMode {
            a5CrowTimer = Double.random(in: 13...20)
            if enemies.count < Balance.maxEnemies - 4 {
                _ = a5SpawnCrow(at: spawnPosition(margin: 80))
            }
        }
    }

    // --- La Carnicería: interior con mesas, ganchos y freezers por celda ---
    func a5UpdateInterior(dt: Double, force: Bool) {
        let cellSize: CGFloat = 540
        let player = playerNode.position
        let centerX = Int(floor(player.x / cellSize))
        let centerY = Int(floor(player.y / cellSize))
        let key = "carniceria-\(centerX),\(centerY)"
        if !force && key == a5EnvCellKey { return }
        a5EnvCellKey = key
        lvlClearLevelProps()
        for node in a5EnvNodes { node.removeFromParent() }
        a5EnvNodes = []
        for dx in -1...1 {
            for dy in -1...1 {
                let cx = centerX + dx
                let cy = centerY + dy
                let hash = a5CellHash(cx, cy, 33)
                let origin = CGPoint(x: CGFloat(cx) * cellSize,
                                     y: CGFloat(cy) * cellSize)
                // Mesa de acero con tabla.
                let table = SKNode()
                table.position = CGPoint(
                    x: origin.x + 130 + CGFloat(hash % 280),
                    y: origin.y + 130 + CGFloat((hash >> 9) % 280))
                table.zPosition = depthZ(forY: table.position.y) - 2
                let top = SKSpriteNode(
                    color: SKColor(red: 0.62, green: 0.68, blue: 0.74, alpha: 0.95),
                    size: CGSize(width: 170, height: 74))
                table.addChild(top)
                let board = SKSpriteNode(color: Palette.wood,
                                         size: CGSize(width: 120, height: 48))
                board.position = CGPoint(x: -12, y: 4)
                board.zPosition = 1
                table.addChild(board)
                let meat = makeSprite("heart", size: 34)
                meat.position = CGPoint(x: -12, y: 8)
                meat.zPosition = 2
                meat.color = Palette.red
                meat.colorBlendFactor = 0.35
                table.addChild(meat)
                for legX in [-72.0, 72.0] {
                    let leg = SKSpriteNode(
                        color: SKColor(red: 0.4, green: 0.44, blue: 0.5, alpha: 1),
                        size: CGSize(width: 10, height: 44))
                    leg.position = CGPoint(x: CGFloat(legX), y: -52)
                    table.addChild(leg)
                }
                lvlRegisterProp(
                    node: table, sprite: top, center: table.position,
                    rect: CGRect(x: table.position.x - 82,
                                 y: table.position.y - 34,
                                 width: 164, height: 62),
                    kind: "butcher_table")
                // Freezer con luz fría.
                let freezer = SKNode()
                freezer.position = CGPoint(
                    x: origin.x + 90 + CGFloat((hash >> 17) % 360),
                    y: origin.y + 420 + CGFloat((hash >> 23) % 70))
                freezer.zPosition = depthZ(forY: freezer.position.y) - 2
                let body = SKSpriteNode(
                    color: SKColor(red: 0.82, green: 0.92, blue: 0.97, alpha: 0.96),
                    size: CGSize(width: 104, height: 150))
                freezer.addChild(body)
                let door = SKSpriteNode(
                    color: SKColor(red: 0.55, green: 0.78, blue: 0.9, alpha: 0.85),
                    size: CGSize(width: 84, height: 92))
                door.position = CGPoint(x: 0, y: 18)
                door.zPosition = 1
                freezer.addChild(door)
                let glow = fxSprite(softDiscTexture(), width: 190, height: 190,
                                    color: Palette.xpCyan, alpha: 0.20)
                glow.blendMode = .add
                glow.zPosition = -1
                freezer.addChild(glow)
                let frost = makeLabel("❄", size: 26, color: Palette.xpCyan)
                place(frost, at: CGPoint(x: 0, y: 18))
                frost.zPosition = 2
                freezer.addChild(frost)
                lvlRegisterProp(
                    node: freezer, sprite: body, center: freezer.position,
                    rect: CGRect(x: freezer.position.x - 50,
                                 y: freezer.position.y - 72,
                                 width: 100, height: 62),
                    kind: "freezer")
                // Gancho colgante con cadena.
                let hook = SKNode()
                hook.position = CGPoint(
                    x: origin.x + 70 + CGFloat((hash >> 29) % 400),
                    y: origin.y + 90 + CGFloat((hash >> 37) % 360))
                hook.zPosition = 66
                let chain = SKSpriteNode(
                    color: SKColor(red: 0.55, green: 0.58, blue: 0.64, alpha: 0.9),
                    size: CGSize(width: 5, height: 92))
                chain.position = CGPoint(x: 0, y: 58)
                hook.addChild(chain)
                let hookSprite = makeSprite(
                    a4Icon("hook", fallback: "weapon_horseshoe"), size: 46)
                hookSprite.color = SKColor(red: 0.8, green: 0.84, blue: 0.9, alpha: 1)
                hookSprite.colorBlendFactor = 0.6
                hook.addChild(hookSprite)
                hook.run(SKAction.repeatForever(SKAction.sequence([
                    SKAction.rotate(toAngle: 0.09, duration: 1.4),
                    SKAction.rotate(toAngle: -0.09, duration: 1.4)
                ])))
                worldNode.addChild(hook)
                a5EnvNodes.append(hook)
            }
        }
    }

    // --- La Ceiba: raíces, corazón, coquíes y sombras por celda ---
    func a5UpdateCeiba(dt: Double, force: Bool) {
        let cellSize: CGFloat = 560
        let player = playerNode.position
        let centerX = Int(floor(player.x / cellSize))
        let centerY = Int(floor(player.y / cellSize))
        let key = "ceiba-\(centerX),\(centerY)"
        if force || key != a5EnvCellKey {
            a5EnvCellKey = key
            lvlClearLevelProps()
            for node in a5EnvNodes { node.removeFromParent() }
            a5EnvNodes = []
            for dx in -1...1 {
                for dy in -1...1 {
                    let cx = centerX + dx
                    let cy = centerY + dy
                    let hash = a5CellHash(cx, cy, 51)
                    let origin = CGPoint(x: CGFloat(cx) * cellSize,
                                         y: CGFloat(cy) * cellSize)
                    // Raíces / tronco de ceiba.
                    let roots = makeSprite(a4Icon("roots", fallback: "tree"),
                                           width: 190, height: 170)
                    roots.anchorPoint = CGPoint(x: 0.5, y: 0.08)
                    roots.position = CGPoint(
                        x: origin.x + 120 + CGFloat(hash % 320),
                        y: origin.y + 110 + CGFloat((hash >> 9) % 320))
                    roots.zPosition = depthZ(forY: roots.position.y) - 1
                    roots.color = SKColor(red: 0.4, green: 0.85, blue: 0.55, alpha: 1)
                    roots.colorBlendFactor = UIImage(named: "roots") != nil ? 0.12 : 0.35
                    let rootsNode = SKNode()
                    let rootsCenter = roots.position
                    roots.removeFromParent()
                    roots.position = .zero
                    rootsNode.addChild(roots)
                    lvlRegisterProp(node: rootsNode, sprite: roots,
                                    center: rootsCenter, radius: 52,
                                    kind: "ceiba_roots")
                    // Coquí: ranita verde que salta en su hoja.
                    let coqui = SKNode()
                    coqui.position = CGPoint(
                        x: origin.x + 80 + CGFloat((hash >> 17) % 400),
                        y: origin.y + 80 + CGFloat((hash >> 25) % 400))
                    coqui.zPosition = depthZ(forY: coqui.position.y) + 1
                    let leaf = fxSprite(softDiscTexture(), width: 64, height: 30,
                                        color: Palette.green, alpha: 0.55)
                    coqui.addChild(leaf)
                    let frog = makeSprite(a4Icon("coqui", fallback: "chick1"), size: 34)
                    frog.position = CGPoint(x: 0, y: 12)
                    frog.zPosition = 1
                    frog.color = SKColor(red: 0.45, green: 1, blue: 0.5, alpha: 1)
                    frog.colorBlendFactor = UIImage(named: "coqui") != nil ? 0.1 : 0.65
                    coqui.addChild(frog)
                    frog.run(SKAction.repeatForever(SKAction.sequence([
                        SKAction.moveBy(x: 0, y: 14, duration: 0.28),
                        SKAction.moveBy(x: 0, y: -14, duration: 0.28),
                        SKAction.wait(forDuration: Double(hash % 17) / 10.0 + 0.6)
                    ])))
                    worldNode.addChild(coqui)
                    a5EnvNodes.append(coqui)
                    // Corazón de la Ceiba en celdas alternas: cura una vez.
                    if (cx + cy) % 2 == 0 {
                        let heart = SKNode()
                        heart.name = "a5Heart-\(cx),\(cy)"
                        heart.position = CGPoint(
                            x: origin.x + cellSize / 2,
                            y: origin.y + cellSize / 2)
                        heart.zPosition = depthZ(forY: heart.position.y) + 1
                        let glow = fxSprite(softDiscTexture(), width: 170, height: 170,
                                            color: Palette.green, alpha: 0.32)
                        glow.blendMode = .add
                        heart.addChild(glow)
                        let sprite = makeSprite("heart", size: 66)
                        sprite.zPosition = 1
                        heart.addChild(sprite)
                        sprite.run(SKAction.repeatForever(SKAction.sequence([
                            SKAction.scale(to: 1.16, duration: 0.45),
                            SKAction.scale(to: 1.0, duration: 0.45)
                        ])))
                        worldNode.addChild(heart)
                        a5EnvNodes.append(heart)
                    }
                }
            }
        }
        // Recoger corazón de la Ceiba.
        for node in a5EnvNodes {
            guard let name = node.name, name.hasPrefix("a5Heart-"),
                  !a5HeartCellsUsed.contains(name) else { continue }
            if vDist(node.position, player) < 62 && state == .playing {
                a5HeartCellsUsed.insert(name)
                node.removeFromParent()
                let healed = min(28, max(0, maxHP - hp))
                hp = min(maxHP, hp + 35)
                floatingText(healed > 0.5 ? "CORAZÓN +\(Int(healed.rounded()))"
                                          : "CORAZÓN DE LA CEIBA",
                             color: Palette.green)
                spawnRing(at: node.position, radius: 90, color: Palette.green,
                          duration: 0.45, lineWidth: 6, fillAlpha: 0.16)
                sound.play("heart_tree", minInterval: 0)
            }
        }
    }
}

extension GameScene {

    // MARK: Menú principal Alpha 5 (dark-western premium)
    // Logo, humanoides visibles con nombre, botones grandes, récord/
    // monedas, Luna y co-op. Fondo: intro opción 2 (tex "intro") con
    // velos oscuros; Dynamic Island seguro vía safeTop/safeBottom.

    func a5ShowMainMenu() {
        // Alpha 5.1: menú opción 1 de William (MenuAlpha51.swift). El
        // menú Alpha 5 de abajo queda como respaldo, igual que showMenu()
        // conserva el suyo.
        a51ShowMainMenu()
        return
        sound.setMusicDucked(false)
        a5LoadMeta()
        state = .menu
        showingHowTo = false
        a4ShowingSelect = false
        a5ShowingScreen = false
        a5CurrentScreenRaw = ""
        worldNode.isPaused = true
        hudNode.isHidden = true
        a5TintNode.isHidden = true
        a5BossBarNode.isHidden = true
        endJoystick()
        a4EndJoystick2()
        clearOverlay()
        let w = size.width
        let h = size.height
        let blood = selectedMode == .bloodMoon
        let top = h / 2 - max(safeTop, 16)
        let bottom = -h / 2 + max(safeBottom, 14)

        // Fondo intro opción 2, aspect-fill, teñido según Luna.
        let introTexture = tex("intro")
        let intro = SKSpriteNode(texture: introTexture)
        let tw = max(1, introTexture.size().width)
        let th = max(1, introTexture.size().height)
        let scale = max(w / tw, h / th)
        intro.size = CGSize(width: tw * scale, height: th * scale)
        intro.zPosition = -3
        intro.color = blood ? Palette.blood
            : SKColor(red: 0.32, green: 0.22, blue: 0.14, alpha: 1)
        intro.colorBlendFactor = blood ? 0.42 : 0.30
        overlayNode.addChild(intro)
        // Velo dark-western: oscurece sin tapar el centro.
        let veil = SKSpriteNode(
            color: SKColor(red: 0.05, green: 0.03, blue: 0.02, alpha: 0.34),
            size: CGSize(width: w + 40, height: h + 40))
        veil.zPosition = -2
        overlayNode.addChild(veil)
        let topVeil = fxSprite(gradientTexture(darkAtTop: true),
                               width: w + 40, height: h * 0.30,
                               color: SKColor(red: 0.04, green: 0.02, blue: 0.01, alpha: 1),
                               alpha: 0.62)
        topVeil.position = CGPoint(x: 0, y: h / 2 - h * 0.15)
        topVeil.zPosition = -1
        overlayNode.addChild(topVeil)
        let bottomVeil = fxSprite(gradientTexture(darkAtTop: false),
                                  width: w + 40, height: h * 0.44,
                                  color: SKColor(red: 0.04, green: 0.02, blue: 0.01, alpha: 1),
                                  alpha: 0.66)
        bottomVeil.position = CGPoint(x: 0, y: -h / 2 + h * 0.22)
        bottomVeil.zPosition = -1
        overlayNode.addChild(bottomVeil)

        // Luciérnagas / brasas sutiles por los bordes.
        for i in 0..<8 {
            let side: CGFloat = i % 2 == 0 ? -1 : 1
            let fly = fxSprite(softDiscTexture(), width: 10, height: 10,
                               color: blood ? Palette.red : Palette.lantern,
                               alpha: 0.7)
            fly.blendMode = .add
            fly.zPosition = 0
            fly.position = CGPoint(x: side * (w / 2 - 24 - CGFloat(i % 4) * 16),
                                   y: top - 150 - CGFloat(i / 2) * 110)
            overlayNode.addChild(fly)
            let drift = SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: side * -12, y: 16, duration: 2.4 + Double(i) * 0.25),
                    SKAction.fadeAlpha(to: 0.18, duration: 2.4 + Double(i) * 0.25)
                ]),
                SKAction.group([
                    SKAction.moveBy(x: side * 12, y: -16, duration: 2.4 + Double(i) * 0.25),
                    SKAction.fadeAlpha(to: 0.75, duration: 2.4 + Double(i) * 0.25)
                ])
            ])
            drift.timingMode = .easeInEaseOut
            fly.run(SKAction.repeatForever(drift))
        }

        // Monedas (izquierda) y récord (derecha), bajo la Dynamic Island.
        let coinIcon = makeSprite(a4Icon("coin", fallback: "goldenegg"), size: 24)
        coinIcon.position = CGPoint(x: -w / 2 + 30, y: top - 22)
        coinIcon.zPosition = 4
        overlayNode.addChild(coinIcon)
        let coins = makeLabel("\(a5Coins)", size: 16, color: Palette.gold,
                              font: Fonts.bold, align: .left)
        place(coins, at: CGPoint(x: -w / 2 + 48, y: top - 22))
        coins.zPosition = 4
        overlayNode.addChild(coins)
        let best = loadRecords(selectedMode)
        let recordText = best.time > 0
            ? "\(blood ? "Luna" : "Récord") \(formatTime(best.time)) · \(best.kills)"
            : "Sin récord aún"
        let record = makeLabel(recordText, size: 14, color: Palette.cream,
                               font: Fonts.demi, align: .right)
        place(record, at: CGPoint(x: w / 2 - 18, y: top - 22))
        record.zPosition = 4
        overlayNode.addChild(record)

        // Logo con sombra western y pulso sutil.
        let logoY = top - 82
        let shadow = makeLabel("CLUCK OR DIE", size: 52, color: Palette.darkRed)
        place(shadow, at: CGPoint(x: 3, y: logoY - 4))
        shadow.zPosition = 1
        overlayNode.addChild(shadow)
        let logo = makeLabel("CLUCK OR DIE", size: 52,
                             color: blood ? Palette.red : Palette.cream)
        place(logo, at: CGPoint(x: 0, y: logoY))
        logo.zPosition = 2
        overlayNode.addChild(logo)
        let pulse = SKAction.sequence([
            SKAction.scale(to: 1.025, duration: 1.6),
            SKAction.scale(to: 1.0, duration: 1.6)
        ])
        pulse.timingMode = .easeInEaseOut
        logo.run(SKAction.repeatForever(pulse))
        let tagline = makeLabel(blood ? "☾ LUNA DE SANGRE ☾"
                                      : "La granja entera se defiende",
                                size: 16, color: Palette.lantern, font: Fonts.demi)
        place(tagline, at: CGPoint(x: 0, y: logoY - 42))
        tagline.zPosition = 2
        overlayNode.addChild(tagline)

        // Humanoides visibles con nombre (nunca tapado: bob solo del sprite).
        let heroes: [CharacterID] = [.pollo, .vaca, .caballo, .caona]
        let heroY = logoY - 128
        let heroSpacing = min(96, (w - 36) / 4)
        for (index, character) in heroes.enumerated() {
            let x = (CGFloat(index) - 1.5) * heroSpacing
            let unlocked = a4IsUnlocked(character)
            let isP1 = a4P1Character == character
            if isP1 {
                let ring = SKShapeNode(circleOfRadius: 44)
                ring.fillColor = SKColor(red: 0.98, green: 0.78, blue: 0.3, alpha: 0.14)
                ring.strokeColor = Palette.gold
                ring.lineWidth = 2.5
                ring.position = CGPoint(x: x, y: heroY)
                ring.zPosition = 1
                overlayNode.addChild(ring)
            }
            let sprite = makeSprite(character.prefix + "1", width: 76, height: 88)
            sprite.position = CGPoint(x: x, y: heroY)
            sprite.zPosition = 2
            if unlocked {
                let skin = a5SelectedSkin(for: character)
                sprite.color = skin.tint
                sprite.colorBlendFactor = skin.blend
            } else {
                sprite.color = .black
                sprite.colorBlendFactor = 0.72
                sprite.alpha = 0.75
            }
            overlayNode.addChild(sprite)
            let bob = SKAction.sequence([
                SKAction.wait(forDuration: Double(index) * 0.22),
                SKAction.repeatForever(SKAction.sequence([
                    SKAction.moveBy(x: 0, y: 4, duration: 0.9),
                    SKAction.moveBy(x: 0, y: -4, duration: 0.9)
                ]))
            ])
            sprite.run(bob)
            let name = makeLabel(unlocked ? character.name : "???", size: 13,
                                 color: isP1 ? Palette.gold : Palette.cream)
            place(name, at: CGPoint(x: x, y: heroY - 58))
            name.zPosition = 3
            overlayNode.addChild(name)
        }

        // Botones grandes 2x3 con icono + texto corto.
        let gridTop = heroY - 104 - max(0, (h - 700) * 0.20)
        let buttonW = (w - 44) / 2
        let buttonH: CGFloat = 62
        let items: [(String, String, String)] = [
            ("a5Play", "▶ JUGAR", "chicken1"),
            ("a5Characters", "PERSONAJES", "cow1"),
            ("a5MenuLevels", "NIVELES", "barn"),
            ("a5MenuUpgrades", "MEJORAS", "star"),
            ("a5MenuMissions", "MISIONES", "chest"),
            ("a5MenuSettings", "AJUSTES", "lantern")
        ]
        for (index, item) in items.enumerated() {
            let col = index % 2
            let row = index / 2
            let isPlay = item.0 == "a5Play"
            let button = makeButton(
                id: item.0, text: item.1, width: buttonW, height: buttonH,
                fill: isPlay ? Palette.buttonGreen : Palette.panelSoft,
                fontSize: isPlay ? 21 : 17,
                textColor: isPlay ? Palette.cream : Palette.gold)
            button.position = CGPoint(
                x: col == 0 ? -buttonW / 2 - 6 : buttonW / 2 + 6,
                y: gridTop - buttonH / 2 - CGFloat(row) * (buttonH + 12))
            button.zPosition = 4
            overlayNode.addChild(button)
            let icon = makeSprite(item.2, size: 34)
            icon.position = CGPoint(x: button.position.x - buttonW / 2 + 30,
                                    y: button.position.y)
            icon.zPosition = 5
            icon.isUserInteractionEnabled = false
            overlayNode.addChild(icon)
        }

        // Luna + co-op + nivel actual, fila inferior.
        let rowY = gridTop - 3 * (buttonH + 12) - 26
        let luna = makeButton(id: "a5ToggleLuna",
                              text: blood ? "☾ LUNA: SÍ" : "☾ LUNA: NO",
                              width: buttonW, height: 48,
                              fill: blood ? Palette.blood : Palette.buttonDark,
                              fontSize: 16,
                              textColor: blood ? Palette.cream : Palette.dimText)
        luna.position = CGPoint(x: -buttonW / 2 - 6, y: rowY)
        luna.zPosition = 4
        overlayNode.addChild(luna)
        let coop = makeButton(id: "a5ToggleCoop",
                              text: a4Coop ? "CO-OP: 2P" : "CO-OP: NO",
                              width: buttonW, height: 48,
                              fill: a4Coop ? Palette.buttonGreen : Palette.buttonDark,
                              fontSize: 16,
                              textColor: a4Coop ? Palette.cream : Palette.dimText)
        coop.position = CGPoint(x: buttonW / 2 + 6, y: rowY)
        coop.zPosition = 4
        overlayNode.addChild(coop)

        let levelLabel = makeLabel("Nivel: \(a5SelectedLevel.name) · \(a4P1Character.name)\(a4Coop ? " + " + a4P2Character.name : "")",
                                   size: 14, color: Palette.dimText, font: Fonts.demi)
        place(levelLabel, at: CGPoint(x: 0, y: max(bottom + 34, rowY - 42)))
        levelLabel.zPosition = 3
        overlayNode.addChild(levelLabel)
        let version = makeLabel("Alpha 5.2 · 0.5.2 · Vankonig Studios", size: 12,
                                color: Palette.dimText, font: Fonts.demi)
        place(version, at: CGPoint(x: 0, y: bottom + 12))
        version.zPosition = 3
        overlayNode.addChild(version)
        sound.playMusic("menu")
    }

    func a5ShowSettings() {
        a5CurrentScreenRaw = "settings"
        let shell = a5ScreenShell(title: "AJUSTES", sub: "Audio, vibración y modo de juego")
        let w = size.width
        let rows: [(String, String)] = [
            ("a5Mute", sound.muted ? "SONIDO: NO" : "SONIDO: SÍ"),
            ("a5ToggleHaptics", hapticsEnabled ? "VIBRACIÓN: SÍ" : "VIBRACIÓN: NO"),
            ("a5VolUp", "VOLUMEN +  \(Int(sound.masterVolume * 100))%"),
            ("a5VolDown", "VOLUMEN −"),
            ("a5MusicUp", "MÚSICA +  \(Int(sound.musicVolume * 100))%"),
            ("a5MusicDown", "MÚSICA −"),
            ("a5ToggleLuna", selectedMode == .bloodMoon ? "☾ LUNA DE SANGRE: SÍ" : "☾ LUNA DE SANGRE: NO"),
            ("a5ToggleCoop", a4Coop ? "CO-OP 2P: SÍ" : "CO-OP 2P: NO"),
            ("a5SetHow", "CÓMO JUGAR")
        ]
        // 9 filas: el paso se adapta para que la última nunca pise
        // VOLVER ni en el iPhone más bajo (SE 667).
        let firstY = shell.top - 118
        let lastY = shell.bottom + 92
        let step = min(68, (firstY - lastY) / CGFloat(max(1, rows.count - 1)))
        var y = firstY
        for row in rows {
            let button = makeButton(id: row.0, text: row.1,
                                    width: min(320, w - 56),
                                    height: min(54, step - 10),
                                    fill: Palette.panelSoft, fontSize: 16,
                                    textColor: Palette.cream)
            button.position = CGPoint(x: 0, y: y)
            button.zPosition = 3
            overlayNode.addChild(button)
            y -= step
        }
    }
}

extension GameScene {

    // MARK: Armas legendarias por nivel (drop/desbloqueo de jefe final)

    var a5LegendaryDefs: [(id: String, name: String, level: A5Level, icon: String, detail: String)] {
        [
            ("legendaria_granja", "Guadaña Dorada", .granja, "star",
             "Corta en círculo alrededor tuyo"),
            ("legendaria_maizal", "Corona de Maíz", .maizal, "corn",
             "Lluvia de maíz dorado sobre la horda"),
            ("legendaria_carniceria", "Sierra Legendaria", .carniceria, "weapon_horseshoe",
             "Disco de sierra que persigue enemigos"),
            ("legendaria_ceiba", "Corazón de Ceiba", .ceiba, "heart",
             "Raíces que dañan y te curan"),
            ("legendaria_cementerio", "Campana de los Muertos", .cementerio,
             "weapon_bell", "Campanada que daña y frena a la horda"),
            ("legendaria_rio", "Corriente de Borikén", .rio, "lvl_palm",
             "Ola que empuja y daña a todo lo cercano"),
            ("legendaria_cocina", "Sartén Legendaria", .cocina, "lvl_pot",
             "Golpe de sartén brutal al enemigo más cercano")
        ]
    }

    func a5LegendaryUnlocked(_ id: String) -> Bool {
        UserDefaults.standard.bool(forKey: "cluck.a5.legendary.\(id)")
    }

    var a5EquippedLegendary: String {
        let saved = UserDefaults.standard.string(forKey: "cluck.a5.legendaryEquipped") ?? ""
        return a5LegendaryUnlocked(saved) ? saved : ""
    }

    func a5UnlockLegendary(for level: A5Level) {
        guard let def = a5LegendaryDefs.first(where: { $0.level == level }) else { return }
        let key = "cluck.a5.legendary.\(def.id)"
        if UserDefaults.standard.bool(forKey: key) { return }
        UserDefaults.standard.set(true, forKey: key)
        UserDefaults.standard.set(def.id, forKey: "cluck.a5.legendaryEquipped")
        a5Notice = "¡LEGENDARIA: \(def.name)!"
        if state == .playing {
            showBanner("¡ARMA LEGENDARIA!", sub: "\(def.name) equipada · \(def.detail)",
                       color: Palette.gold)
        }
        sound.play("unlock", minInterval: 0)
    }

    func a5UpdateLegendary(dt: Double) {
        let id = a5EquippedLegendary
        if id.isEmpty { return }
        a5LegendaryTimer -= dt
        if a5LegendaryTimer > 0 { return }
        let origin = playerNode.position
        switch id {
        case "legendaria_granja":
            a5LegendaryTimer = 3.2
            spawnRing(at: origin, radius: 165, color: Palette.gold,
                      duration: 0.4, lineWidth: 8, fillAlpha: 0.10)
            a4AreaDamage(center: origin, radius: 165, damage: 34, knock: 220,
                         source: origin)
            sound.play("macana", minInterval: 0.1, volume: 0.7)
        case "legendaria_maizal":
            a5LegendaryTimer = 4.0
            let targets = nearestEnemies(to: origin, maxDistance: 430, count: 5,
                                         minDistance: 0)
            for target in targets {
                spawnRing(at: target.position, radius: 62, color: Palette.yolk,
                          duration: 0.35, lineWidth: 6, fillAlpha: 0.16)
                a4AreaDamage(center: target.position, radius: 62, damage: 30,
                             knock: 120, source: origin)
            }
            if !targets.isEmpty { sound.play("corn", minInterval: 0.1, volume: 0.8) }
        case "legendaria_carniceria":
            a5LegendaryTimer = 2.8
            if let target = nearestEnemies(to: origin, maxDistance: 460,
                                           count: 1, minDistance: 0).first {
                spawnRing(at: target.position, radius: 78, color: Palette.xpCyan,
                          duration: 0.35, lineWidth: 7, fillAlpha: 0.12)
                a4AreaDamage(center: target.position, radius: 78, damage: 44,
                             knock: 180, source: origin)
                sound.play("saw", minInterval: 0.1, volume: 0.7)
            }
        case "legendaria_ceiba":
            a5LegendaryTimer = 5.0
            spawnRing(at: origin, radius: 190, color: Palette.green,
                      duration: 0.5, lineWidth: 8, fillAlpha: 0.14)
            a4AreaDamage(center: origin, radius: 190, damage: 26, knock: 140,
                         source: origin)
            hp = min(maxHP, hp + 2)
            sound.play("heart_tree", minInterval: 0.1, volume: 0.7)
        default:
            lvlUpdateLegendary(id)
        }
    }

    // MARK: Cofres de nivel (1 explorando + 1 en el evento de las 15:00;
    // mini-jefes 10:00/20:00 traen los suyos: 4 cofres por corrida)

    func a5PlaceLevelChests() {
        a5LevelChestsPlaced = 0
        let offsets = [CGPoint(x: 620, y: 420)]
        for offset in offsets {
            dropPickup(.chest, at: offset)
            a5LevelChestsPlaced += 1
        }
    }

    // MARK: Jefe final de Granja/Maizal: El Chef con fases A5
    // (Carnicería = Carnicero, Ceiba = Quebrantador, arriba.)

    func a5UpdateChefPhases(dt: Double) {
        guard let chef = boss, !chef.dead, chef.hp > 0 else { return }
        let fraction = chef.hp / max(1, chef.maxHP)
        let stage = fraction <= 0.33 ? 2 : (fraction <= 0.66 ? 1 : 0)
        if stage > a5ChefPhase {
            a5ChefPhase = stage
            showBanner(stage == 1 ? "¡EL CHEF SE ENFADA!" : "¡EL CHEF ESTÁ FURIOSO!",
                       sub: stage == 1 ? "Llama refuerzos" : "Cuchillos y refuerzos",
                       color: Palette.red)
            sound.play("chef_phase", minInterval: 0)
            for i in 0..<4 {
                let angle = CGFloat(i) * 1.57 + randF(0, 0.5)
                let point = CGPoint(x: chef.position.x + cos(angle) * 190,
                                    y: chef.position.y + sin(angle) * 190)
                if enemies.count < Balance.maxEnemies - 2 {
                    if a5RunLevel == .cocina {
                        _ = lvlSpawnCook(at: point, sousChef: i == 0 && stage == 2)
                    } else {
                        _ = spawnEnemy(kind: i % 2 == 0 ? .fox : .rat,
                                       at: point, allowElite: false)
                    }
                }
            }
        }
        if stage >= 2 {
            a5ChefHazardTimer -= dt
            if a5ChefHazardTimer <= 0 {
                a5ChefHazardTimer = 3.6
                a5SpawnHazard(at: playerNode.position, radius: 88,
                              kind: a5RunLevel == .cocina ? "fire" : "saw",
                              telegraph: 0.9, damage: 22)
            }
        }
    }

    // MARK: Clima dinámico por nivel

    func a5WeatherName(_ weather: String) -> String {
        switch weather {
        case "lluvia": return "Lluvia"
        case "viento": return "Viento fuerte"
        case "niebla": return "Niebla del maizal"
        case "polvo": return "Polvo de maíz"
        case "frio": return "Frío de freezer"
        case "vapor": return "Vapor de cocina"
        case "hojas": return "Lluvia de hojas"
        case "esporas": return "Esporas de la Ceiba"
        case "bruma": return "Bruma del cementerio"
        case "crecida": return "Crecida del río"
        case "calor": return "Calor de cocina"
        case "humo": return "Humo de la cocina"
        default: return "Despejado"
        }
    }

    func a5WeatherPool() -> [String] {
        switch a5RunLevel {
        case .granja: return ["despejado", "lluvia", "viento"]
        case .maizal: return ["despejado", "niebla", "polvo", "viento"]
        case .carniceria: return ["despejado", "frio", "vapor"]
        case .ceiba: return ["despejado", "hojas", "esporas", "lluvia"]
        case .cementerio: return ["despejado", "niebla", "bruma", "lluvia"]
        case .rio: return ["despejado", "lluvia", "crecida", "viento"]
        case .cocina: return ["despejado", "vapor", "calor", "humo"]
        }
    }

    var a5WeatherSpeedMult: CGFloat {
        a5Weather == "viento" ? 1.06
            : ((a5Weather == "niebla" || a5Weather == "humo"
                || a5Weather == "bruma") ? 0.97 : 1.0)
    }

    func a5UpdateWeather(dt: Double) {
        a5WeatherTimer -= dt
        if a5WeatherTimer <= 0 {
            a5WeatherTimer = Double.random(in: 45...75)
            let pool = a5WeatherPool()
            let next = pool[Int.random(in: 0..<pool.count)]
            if next != a5Weather {
                a5Weather = next
                if elapsed > 20 && !smokeMode {
                    showBanner("CLIMA: \(a5WeatherName(next).uppercased())",
                               sub: "", color: Palette.tealFog)
                }
                sound.play("weather", minInterval: 0, volume: 0.6)
            }
        }
        // Efectos suaves y legibles.
        switch a5Weather {
        case "lluvia", "hojas":
            hp = min(maxHP, hp + dt * 0.18)
        case "frio":
            a5WeatherTick -= dt
            if a5WeatherTick <= 0 {
                a5WeatherTick = 2.0
                for enemy in enemies where !enemy.dead && enemy.miniBoss == nil
                    && enemy.kind != .chef
                    && vDistSq(enemy.position, playerNode.position) < 420 * 420 {
                    enemy.slowTimer = max(enemy.slowTimer, 0.7)
                }
            }
        case "bruma":
            a5WeatherTick -= dt
            if a5WeatherTick <= 0 {
                a5WeatherTick = 2.0
                for enemy in enemies where !enemy.dead && enemy.miniBoss == nil
                    && enemy.kind != .chef
                    && vDistSq(enemy.position, playerNode.position) < 460 * 460 {
                    enemy.slowTimer = max(enemy.slowTimer, 0.8)
                }
            }
        case "calor":
            a5WeatherTick -= dt
            if a5WeatherTick <= 0 {
                a5WeatherTick = 3.0
                for enemy in enemies where !enemy.dead && enemy.miniBoss == nil
                    && enemy.kind != .chef
                    && vDistSq(enemy.position, playerNode.position) < 380 * 380 {
                    applyDamage(enemy, 6, knockback: .zero,
                                source: playerNode.position)
                }
            }
        case "esporas":
            a5WeatherTick -= dt
            if a5WeatherTick <= 0 {
                a5WeatherTick = 3.0
                for drop in drops where drop.kind == .corn && !drop.dead
                    && vDistSq(drop.node.position, playerNode.position) < 520 * 520 {
                    drop.magnetized = true
                }
            }
        default:
            break
        }
        a5UpdateWeatherParticles(dt: dt)
    }

    func a5UpdateWeatherParticles(dt: Double) {
        let active = a5Weather != "despejado"
        if a5WeatherParticles.isEmpty && active {
            for _ in 0..<36 {
                let particle = fxSprite(softDiscTexture(), width: 7, height: 12,
                                        color: Palette.tealFog, alpha: 0.55)
                particle.zPosition = 470
                particle.position = CGPoint(x: randF(-size.width / 2, size.width / 2),
                                            y: randF(-size.height / 2, size.height / 2))
                cameraNode.addChild(particle)
                a5WeatherParticles.append(particle)
            }
        }
        let color: SKColor
        switch a5Weather {
        case "lluvia": color = Palette.xpCyan
        case "hojas", "esporas": color = Palette.green
        case "polvo": color = Palette.yolk
        case "frio": color = SKColor(red: 0.85, green: 0.95, blue: 1, alpha: 1)
        case "vapor", "niebla", "bruma", "humo": color = Palette.dimText
        case "crecida": color = Palette.xpCyan
        case "calor": color = Palette.lantern
        default: color = Palette.tealFog
        }
        for (index, particle) in a5WeatherParticles.enumerated() {
            particle.isHidden = !active
            if !active { continue }
            particle.color = color
            let fall: CGFloat = a5Weather == "lluvia" ? 340 : 90
            let drift: CGFloat = a5Weather == "viento" ? 260
                : CGFloat(sin(elapsed * 2 + Double(index))) * 40
            particle.position.x += drift * CGFloat(dt)
            particle.position.y -= fall * CGFloat(dt)
            if particle.position.y < -size.height / 2 - 20 {
                particle.position.y = size.height / 2 + 20
                particle.position.x = randF(-size.width / 2, size.width / 2)
            }
            if particle.position.x > size.width / 2 + 20 {
                particle.position.x = -size.width / 2 - 20
            }
        }
    }

    // MARK: Estadísticas de corrida + historial

    func a5TrackDamage() {
        // Daño infligido estimado por caída de HP enemiga entre frames.
        var seen: Set<Int> = []
        for enemy in enemies where !enemy.dead {
            seen.insert(enemy.id)
            if let previous = a5EnemyHPSeen[enemy.id], previous > enemy.hp {
                a5RunDamage += previous - enemy.hp
            }
            a5EnemyHPSeen[enemy.id] = enemy.hp
        }
        if a5EnemyHPSeen.count > 220 {
            a5EnemyHPSeen = a5EnemyHPSeen.filter { seen.contains($0.key) }
        }
    }

    func a5RunStatsLine() -> String {
        "\(a5RunLevel.shortName)\(isBloodRun ? " ☾" : "") · \(formatTime(elapsed)) · Nv \(level) · \(kills) derrotados · \(a5RunChests) cofres · +\(a5RunCoinsEarned) monedas · \(sys51RunStatsLine())"
    }

    func a5SaveRunHistory(victory: Bool) {
        let entry = "\(victory ? "★" : "·") \(a5RunStatsLine()) · daño \(Int(a5RunDamage))"
        var history = UserDefaults.standard.stringArray(
            forKey: "cluck.a5.history") ?? []
        history.insert(entry, at: 0)
        UserDefaults.standard.set(Array(history.prefix(10)),
                                  forKey: "cluck.a5.history")
    }

    func a5ShowHistory() {
        a5CurrentScreenRaw = "history"
        let shell = a5ScreenShell(title: "HISTORIAL",
                                  sub: "Últimas 10 corridas")
        let w = size.width
        let history = UserDefaults.standard.stringArray(
            forKey: "cluck.a5.history") ?? []
        if history.isEmpty {
            let empty = makeLabel("Aún no hay corridas registradas",
                                  size: 16, color: Palette.dimText, font: Fonts.demi)
            place(empty, at: CGPoint(x: 0, y: shell.top - 180))
            empty.zPosition = 2
            overlayNode.addChild(empty)
            return
        }
        let historyTop = shell.top - 104
        let historyBottom = shell.bottom + 76
        let step = min(66, (historyTop - historyBottom)
                       / CGFloat(max(1, history.count)))
        var y = historyTop - step / 2
        for entry in history {
            let panel = makePanel(width: w - 28, height: step - 8,
                                  fill: Palette.panel, stroke: Palette.goldDark,
                                  radius: 12)
            panel.position = CGPoint(x: 0, y: y)
            panel.zPosition = 1
            overlayNode.addChild(panel)
            let label = makeTextBlock(entry, size: 14, color: Palette.cream,
                                      font: Fonts.demi, maxWidth: w - 52,
                                      maxHeight: max(20, step - 16))
            label.position = CGPoint(x: 0, y: y)
            label.zPosition = 2
            overlayNode.addChild(label)
            y -= step
        }
    }

    /// Hook en showEndOverlay(): estadísticas A5 + botón historial.
    func a5EndOverlayHook(belowY: CGFloat) {
        let w = size.width
        let stats = makeTextBlock(
            "Daño \(Int(a5RunDamage)) · Cofres \(a5RunChests)\nMonedas +\(a5RunCoinsEarned) · \(sys51RunStatsLine())",
            size: 15, color: Palette.gold, font: Fonts.demi,
            maxWidth: w - 48, maxHeight: 40)
        stats.position = CGPoint(x: 0, y: belowY - 24)
        stats.zPosition = 3
        overlayNode.addChild(stats)
        let history = makeButton(id: "a5History", text: "HISTORIAL",
                                 width: 170, height: 44,
                                 fill: Palette.panelSoft, fontSize: 15,
                                 textColor: Palette.gold)
        let minHistoryY = -size.height / 2 + max(safeBottom, 12) + 26
        history.position = CGPoint(x: 0, y: max(belowY - 72, minHistoryY))
        history.zPosition = 3
        overlayNode.addChild(history)
    }
}

extension GameScene {

    // MARK: Smoke Alpha 5 (CI obligatorio, marcador CLUCK_A5_ok)

    func a5SmokeExercise() {
        var ok = true
        var log: [String] = []
        func check(_ name: String, _ condition: Bool) {
            ok = ok && condition
            log.append("\(name)=\(condition)")
        }
        // Snapshot de defaults A5/audio: el smoke no pisa el save real.
        let defaults = UserDefaults.standard
        var snapshot: [String: Any] = [:]
        for (key, value) in defaults.dictionaryRepresentation()
        where key.hasPrefix("cluck.a5.") || key == "cluck.muted"
            || key == "cluck.volume" || key == "cluck.musicVolume"
            || key == "cluck.bloodMode" || key == "cluck.haptics" {
            snapshot[key] = value
        }
        let savedMode = selectedMode
        let savedCoop = a4Coop
        let savedP1 = a4P1Character
        let savedP2 = a4P2Character
        let savedMaster = sound.masterVolume
        let savedMusic = sound.musicVolume
        let savedMuted = sound.muted
        let savedHaptics = hapticsEnabled
        let wasSmoke = smokeMode
        a4SmokeUnlockOverride = true

        // Menú principal premium + botones.
        selectedMode = .normal
        a4Coop = false
        showMenu()
        let menuIDs = Set(buttons.map { $0.id })
        check("menu", ["a5Play", "a5Characters", "a5MenuLevels",
                       "a5MenuUpgrades", "a5MenuMissions", "a5MenuSettings",
                       "a5ToggleLuna", "a5ToggleCoop"].allSatisfy(menuIDs.contains))
        _ = a5Activate("a5ToggleLuna")
        let lunaToggle = selectedMode == .bloodMoon
        _ = a5Activate("modeNormal")
        check("lunaToggle", lunaToggle && selectedMode == .normal)
        _ = a5Activate("a5ToggleCoop")
        let coopToggle = a4Coop
        _ = a5Activate("a5ToggleCoop")
        check("coopToggle", coopToggle && !a4Coop)

        // Pantallas de sistemas.
        a5ShowUpgrades()
        let upgradesOK = buttons.contains { $0.id == "a5Buy-vida" }
            && buttons.contains { $0.id.hasPrefix("a5Legendary-") }
        a5ShowSkins()
        let skinsOK = buttons.contains { $0.id == "a5Skin-sheriff" }
            || buttons.contains { $0.id.hasPrefix("a5Skin-") }
        a5ShowMissions()
        let missionsScreenOK = a5DailyMissions().count == 3
        a5ShowLevels()
        let levelsOK = ["granja", "maizal", "carniceria", "ceiba",
                        "cementerio", "rio", "cocina"].allSatisfy { raw in
            buttons.contains { $0.id == "a5Level-\(raw)" }
        }
        a5ShowSettings()
        let settingsOK = buttons.contains { $0.id == "a5Mute" }
            && buttons.contains { $0.id == "a5ToggleHaptics" }
        check("screens", upgradesOK && skinsOK && missionsScreenOK
              && levelsOK && settingsOK)

        // Monedas + mejoras compra/equipar + bonos.
        a5Coins = 2000
        a5SaveCoins()
        a5UpgradeLevels = [:]
        a5UpgradeEquipped = []
        let vidaDef = a5UpgradeDefs[0]
        let bought = a5BuyUpgrade(vidaDef)
        let bonusOn = a5BonusHP == 12
        a5ToggleEquip(vidaDef)
        let bonusOff = a5BonusHP == 0
        a5ToggleEquip(vidaDef)
        check("upgrades", bought && bonusOn && bonusOff && a5Coins < 2000)

        // Skins por personaje.
        a4P1Character = .pollo
        if let sheriff = a5SkinDefs.first(where: { $0.id == "sheriff" }) {
            _ = a5ChooseSkin(sheriff, character: .pollo)
        }
        let skinOK = a5SelectedSkin(for: .pollo).id == "sheriff"
            && a5Skins(for: .vaca).contains { $0.id == "goldcow" }
            && a5Skins(for: .caballo).contains { $0.id == "ghosthorse" }
            && a5Skins(for: .caona).contains { $0.id == "ceiba" }
        check("skins", skinOK)

        // Misiones diarias + logros con recompensa una sola vez.
        for key in defaults.dictionaryRepresentation().keys
        where key.hasPrefix("cluck.a5.daily") || key.hasPrefix("cluck.a5.achClaim") {
            defaults.removeObject(forKey: key)
        }
        let coinsBefore = a5Coins
        if let mission = a5DailyMissions().first {
            a5AddProgress(mission.kind, mission.target)
        }
        check("missions", a5Coins > coinsBefore)

        // Niveles: fresh solo Granja abierta; el resto jugando (cadena
        // completa en lvlSmokeExercise, marcador CLUCK_LEVELS_ok).
        defaults.removeObject(forKey: "cluck.a5.unlock.carniceria")
        defaults.removeObject(forKey: "cluck.a5.unlock.ceiba")
        defaults.removeObject(forKey: "cluck.a5.stat.carnicero")
        let freshOK = a5LevelUnlocked(.granja)
        a5UnlockLevel(.carniceria, announce: false)
        check("levels", freshOK && a5LevelUnlocked(.carniceria)
              && !a5LevelUnlocked(.ceiba))

        // Maizal: filas, espantapájaros que despierta, cuervo ranged, cofres.
        a5SelectedLevelRaw = "maizal"
        a4P1Character = .pollo
        startGame()
        // Balance 5.1: 1 cofre explorando (+ mini 10/20 + evento 15).
        let chestsOK = drops.filter { $0.kind == .chest }.count >= 1
        let cornOK = a5CornPool.contains { !$0.isHidden }
        smokeMode = false
        if let scarecrow = a5Scarecrows.first {
            playerNode.position = scarecrow.node.position
            cameraNode.position = playerNode.position
            a5UpdateMaizal(dt: 0.016)
        }
        let scarecrowOK = !a5AwakenedCells.isEmpty
            || enemies.contains { $0.crownNode != nil }
        let crow = a5SpawnCrow(at: CGPoint(x: playerNode.position.x + 220,
                                           y: playerNode.position.y))
        print("SMOKE-APP: maizal detalle cofres=\(chestsOK) maiz=\(cornOK) espantapajaros=\(scarecrowOK) cuervoRanged=\(crow.ranged)")
        check("maizal", chestsOK && cornOK && scarecrowOK && crow.ranged)
        smokeCleanField()

        // Carnicería: interior, sierra telegrafiada, carnicero ranged y jefe.
        a5SelectedLevelRaw = "carniceria"
        startGame()
        smokeCleanField()
        playerNode.position = CGPoint(x: 20000, y: 20000)
        cameraNode.position = playerNode.position
        a5UpdateEnvironment(dt: 0, force: true)
        let interiorOK = a5EnvNodes.count >= 9
        a5SpawnHazard(at: playerNode.position, radius: 90, kind: "saw",
                      telegraph: 0.01, damage: 1)
        let hpBeforeHazard = hp
        invulnTimer = 0
        a5UpdateHazards(dt: 0.05)
        let sawOK = hp < hpBeforeHazard || a5Hazards.isEmpty
        hp = maxHP
        let carniceroRanged = a5SpawnCarniceroRanged(
            at: CGPoint(x: playerNode.position.x + 240, y: playerNode.position.y))
        let carniceroBoss = a5SpawnBoss(kind: "carnicero")
        let bossBarOK = a5BossKindRaw == "carnicero" && carniceroBoss.maxHP > 1000
        carniceroBoss.hp = 0
        carniceroBoss.dead = true
        a5UpdateBoss(dt: 0.016)
        check("carniceria", interiorOK && sawOK && carniceroRanged.ranged
              && bossBarOK && a5LevelUnlocked(.ceiba)
              && a5LegendaryUnlocked("legendaria_carniceria"))
        smokeCleanField()

        // Ceiba: raíces/corazón/coquí, sombra, Quebrantador y recompensa.
        a5SelectedLevelRaw = "ceiba"
        startGame()
        smokeCleanField()
        playerNode.position = CGPoint(x: 20000, y: 20000)
        cameraNode.position = playerNode.position
        a5UpdateEnvironment(dt: 0, force: true)
        let ceibaOK = a5EnvNodes.count >= 9
        let sombra = a5SpawnSombra(at: CGPoint(x: playerNode.position.x + 240,
                                               y: playerNode.position.y))
        let quebrantador = a5SpawnBoss(kind: "quebrantador")
        a5SpawnHazard(at: CGPoint(x: playerNode.position.x + 300,
                                  y: playerNode.position.y),
                      radius: 90, kind: "root", telegraph: 5, damage: 10)
        let rootsOK = a5Hazards.contains { $0.kind == "root" }
        quebrantador.hp = 0
        quebrantador.dead = true
        a5UpdateBoss(dt: 0.016)
        let ceibaSkinOK = a5SkinOwned(
            a5SkinDefs.first { $0.id == "ceiba" } ?? a5SkinDefs[0],
            character: .caona)
        check("ceiba", ceibaOK && sombra.ranged && rootsOK && ceibaSkinOK
              && a5LegendaryUnlocked("legendaria_ceiba"))
        smokeCleanField()

        // Secreto Luna Roja: Quebrantador en el evento de las 15:00.
        selectedMode = .bloodMoon
        a5SelectedLevelRaw = "granja"
        startGame()
        smokeCleanField()
        elapsed = A51Timeline.event2 + 1
        smokeMode = false
        a5MaybeSpawnBosses()
        check("lunaQuebrantador", a5BossKindRaw == "quebrantador")
        smokeMode = wasSmoke
        smokeCleanField()
        selectedMode = .normal

        // Fases del Chef (jefe final Granja/Maizal).
        a5SelectedLevelRaw = "granja"
        startGame()
        smokeCleanField()
        let chef = spawnEnemy(kind: .chef,
                              at: CGPoint(x: playerNode.position.x + 300,
                                          y: playerNode.position.y))
        boss = chef
        chef.hp = chef.maxHP * 0.6
        a5UpdateChefPhases(dt: 0.016)
        let phase1 = a5ChefPhase == 1
        chef.hp = chef.maxHP * 0.3
        a5UpdateChefPhases(dt: 0.016)
        check("chefPhases", phase1 && a5ChefPhase == 2)
        smokeCleanField()

        // Niveles 5-7 + cadena 1-7 (CLUCK_LEVELS_ok).
        check("levels7", lvlSmokeExercise())
        smokeCleanField()

        // Legendaria equipable que pega.
        a5UnlockLegendary(for: .granja)
        defaults.set("legendaria_granja", forKey: "cluck.a5.legendaryEquipped")
        let dummy = spawnEnemy(kind: .rat,
                               at: CGPoint(x: playerNode.position.x + 90,
                                           y: playerNode.position.y))
        dummy.hp = 99999; dummy.maxHP = 99999
        a5LegendaryTimer = 0
        a5UpdateLegendary(dt: 0.016)
        check("legendary", dummy.hp < 99999
              && a5EquippedLegendary == "legendaria_granja")
        smokeCleanField()

        // Clima dinámico + partículas.
        a5Weather = "frio"
        a5WeatherTimer = 999
        a5UpdateWeather(dt: 0.016)
        check("weather", a5WeatherPool().count >= 3
              && !a5WeatherParticles.isEmpty
              && a5WeatherName("niebla").contains("Niebla"))

        // SIN MASCOTAS/COMPAÑEROS: migración de saves viejos, Caona sola
        // en partida (nadie recoge su maíz) y Pollitos como arma orbital.
        defaults.set(7, forKey: "cluck.companionCorn")
        defaults.set(3, forKey: "cluck.a5.petLevel")
        defaults.set(2, forKey: "cluck.kukuLevel")
        defaults.set(123, forKey: "cluck.a5.coins")
        defaults.set(["★ GRANJA · daño 10 · maíz compañeros 5"],
                     forKey: "cluck.a5.history")
        a5MigrateLegacyPets()
        let migrationOK = defaults.object(forKey: "cluck.companionCorn") == nil
            && defaults.object(forKey: "cluck.a5.petLevel") == nil
            && defaults.object(forKey: "cluck.kukuLevel") == nil
            && defaults.integer(forKey: "cluck.a5.coins") == 123
            && !(defaults.stringArray(forKey: "cluck.a5.history")?.first?
                    .contains("compañeros") ?? true)
        selectedMode = .normal; a4Coop = false
        a5SelectedLevelRaw = "granja"; a4P1Character = .caona
        startGame(); smokeCleanField(); elapsed = 0
        dropCorn(at: CGPoint(x: playerNode.position.x + 180,
                             y: playerNode.position.y), value: 3)
        drops.last?.velocity = .zero
        let xpBeforeCorn = xp
        for _ in 0..<30 { updateDrops(dt: 0.016); updateChicks(dt: 0.016) }
        let caonaSoloOK = state == .playing && weaponLevel(.macana) == 1
            && !smokeWorldHasPetNode() && chicks.isEmpty
            && drops.contains { $0.kind == .corn } && xp == xpBeforeCorn
        weapons[.pollitos] = 1
        updateChicks(dt: 0.016)
        let pollitosWeaponOK = chicks.count == 1
            && chicks.first?.node.name == "pollitos-weapon"
        weapons[.pollitos] = nil
        updateChicks(dt: 0.016)
        let noPetOK = migrationOK && caonaSoloOK && pollitosWeaponOK
            && chicks.isEmpty
        check("nopet", noPetOK)
        print("CLUCK_NOPET_\(noPetOK ? "ok" : "FALLO") migracion=\(migrationOK) caonaSola=\(caonaSoloOK) pollitosArma=\(pollitosWeaponOK)")

        // ARMADOS QUE DISPARAN (minuto 0, sin forzar flags): cada arma
        // telegrafía con línea+marca, usa frame de ataque y suelta tiro.
        a4P1Character = .pollo
        startGame(); smokeCleanField(); elapsed = 0
        func armedShot(_ enemy: Enemy, _ weapon: EnemyWeapon) -> Bool {
            let shot = smokeRangedShot(enemy)
            return enemy.ranged && enemy.rangedWeapon == weapon
                && shot.telegraph && shot.mark && shot.fired && shot.attackFrame
        }
        a52SpawnSeenByKind = [:]
        let ratArmed = armedShot(spawnEnemy(
            kind: .rat, at: CGPoint(x: playerNode.position.x,
                                    y: playerNode.position.y + 220)), .slingshot)
        smokeCleanField(); elapsed = 0
        a52SpawnSeenByKind = [:]
        let foxArmed = armedShot(spawnEnemy(
            kind: .fox, at: CGPoint(x: playerNode.position.x,
                                    y: playerNode.position.y + 260)), .rifle)
        smokeCleanField(); elapsed = 0
        a52SpawnSeenByKind = [:]
        let raccoonArmed = armedShot(spawnEnemy(
            kind: .raccoon, at: CGPoint(x: playerNode.position.x,
                                        y: playerNode.position.y + 250)), .bomb)
        smokeCleanField(); elapsed = 0
        let chefArmed = armedShot(spawnEnemy(
            kind: .chef, at: CGPoint(x: playerNode.position.x,
                                     y: playerNode.position.y + 260)), .cleaver)
        smokeCleanField(); elapsed = 0
        let crowArmed = armedShot(a5SpawnCrow(
            at: CGPoint(x: playerNode.position.x,
                        y: playerNode.position.y + 240)), .crowSpit)
        smokeCleanField(); elapsed = 0
        let sombraArmed = armedShot(a5SpawnSombra(
            at: CGPoint(x: playerNode.position.x,
                        y: playerNode.position.y + 250)), .shadowBolt)
        smokeCleanField(); elapsed = 0
        let carniceroArmed = armedShot(a5SpawnCarniceroRanged(
            at: CGPoint(x: playerNode.position.x,
                        y: playerNode.position.y + 240)), .cleaver)
        smokeCleanField(); elapsed = 0
        let bossCarnicero = a5SpawnBoss(kind: "carnicero")
        bossCarnicero.position = CGPoint(x: playerNode.position.x,
                                         y: playerNode.position.y + 260)
        let bossCarniceroArmed = armedShot(bossCarnicero, .cleaver)
        a5BossEnemy = nil; a5BossKindRaw = ""
        smokeCleanField(); elapsed = 0
        let bossQuebrantador = a5SpawnBoss(kind: "quebrantador")
        bossQuebrantador.position = CGPoint(x: playerNode.position.x,
                                            y: playerNode.position.y + 260)
        let bossQuebrantadorArmed = armedShot(bossQuebrantador, .shadowBolt)
        a5BossEnemy = nil; a5BossKindRaw = ""
        // Fuera de pantalla nunca dispara; pegado, mantiene distancia.
        smokeCleanField(); elapsed = 0
        let offscreenFox = spawnEnemy(
            kind: .fox, at: CGPoint(x: playerNode.position.x + 900,
                                    y: playerNode.position.y))
        offscreenFox.rangedCooldown = 0
        for _ in 0..<60 { updateEnemies(dt: 0.016); a4UpdateEnemyShots(dt: 0.016) }
        let offscreenOK = offscreenFox.rangedShotsFired == 0
            && offscreenFox.rangedTelegraph == 0
        smokeCleanField(); elapsed = 0
        a52SpawnSeenByKind = [:]
        // Al este, como la persecución RANGED52: al norte un sólido del
        // chunk de prueba (20000,20000) puede tapar la retirada.
        let closeRat = spawnEnemy(
            kind: .rat, at: CGPoint(x: playerNode.position.x + 110,
                                    y: playerNode.position.y))
        // Forzar arma: este check mide comportamiento ranged, no el
        // patrón de asignación (ese lo cubre RANGED52 con muestra real).
        a4ArmEnemy(closeRat, weapon: .slingshot)
        closeRat.rangedCooldown = 999
        for _ in 0..<60 { updateEnemies(dt: 0.016) }
        // Anti-kiting (William): abre un poco (>115) pero NO huye lejos;
        // queda alcanzable (<150) orbitando/recargando.
        let closeDistance = vDist(closeRat.position, playerNode.position)
        let keepsDistanceOK = closeDistance > 115 && closeDistance < 150
        let rangedArmedOK = ratArmed && foxArmed && raccoonArmed && chefArmed
            && crowArmed && sombraArmed && carniceroArmed
            && bossCarniceroArmed && bossQuebrantadorArmed
            && offscreenOK && keepsDistanceOK
        check("rangedArmed", rangedArmedOK)
        print("CLUCK_RANGED_\(rangedArmedOK ? "ok" : "FALLO") rata=\(ratArmed) zorro=\(foxArmed) mapache=\(raccoonArmed) chef=\(chefArmed) cuervo=\(crowArmed) sombra=\(sombraArmed) carnicero=\(carniceroArmed) jefeCarnicero=\(bossCarniceroArmed) quebrantador=\(bossQuebrantadorArmed) offscreen=\(offscreenOK) distancia=\(keepsDistanceOK) distanciaValor=\(Int(vDist(closeRat.position, playerNode.position))) rataRanged=\(closeRat.ranged)")

        // Estadísticas fin + historial.
        a5RunDamage = 1234
        a5SaveRunHistory(victory: true)
        a5ShowHistory()
        let historyOK = buttons.contains { $0.id == "a5Back" }
            && !(defaults.stringArray(forKey: "cluck.a5.history") ?? []).isEmpty
        endedInVictory = true
        showEndOverlay()
        a5EndOverlayHook(belowY: -180)
        check("stats", historyOK && buttons.contains { $0.id == "a5History" })

        // Audio: nombres, duración, volumen/mute persistentes.
        let report = sound.a5CatalogReport()
        let requiredSFX = ["coin", "buy", "equip", "unlock", "mission",
                           "achievement", "ui_open", "ui_back", "toc", "tump",
                           "leche", "campana", "lazo", "herradura", "macana",
                           "raices", "manzana", "cuerno", "silbato", "lengua", "charco",
                           "chispa", "bobina", "agua", "lanza", "hielo", "nieve",
                           "crow", "scarecrow", "saw",
                           "cleaver", "coqui", "root", "corruption",
                           "chef_phase", "weather", "heart_tree",
                           "ghost", "grave", "splash", "river",
                           "llorona_cry", "caiman_snap", "stove_fire",
                           "pot_boil", "kitchen_clang", "bell_dead"]
        let sfxOK = requiredSFX.allSatisfy { (report.sfx[$0] ?? 0) > 0.03 }
        let requiredMusic = ["menu", "granja", "maizal", "carniceria",
                             "ceiba", "cementerio", "rio", "cocina",
                             "luna", "mini", "chef",
                             "quebrantador", "llorona", "caiman", "caona"]
        let musicOK = requiredMusic.allSatisfy { (report.music[$0] ?? 0) > 3.0 }
        sound.setMasterVolume(0.42)
        sound.setMusicVolume(0.33)
        sound.setMuted(true)
        let volumeOK = abs(defaults.float(forKey: "cluck.volume") - 0.42) < 0.001
            && abs(defaults.float(forKey: "cluck.musicVolume") - 0.33) < 0.001
            && defaults.bool(forKey: "cluck.muted")
        sound.playMusic("menu")
        let muteOK = sound.desiredMusicName == "menu"
        check("audio", sfxOK && musicOK && volumeOK && muteOK)

        // Sin ataque especial: ni botón HUD (solo/co-op/pausa), ni ids, // nospecial-smoke
        // ni misiones/logros/tienda, ni stats, ni sonidos, ni save viejo.
        defaults.set(9, forKey: "cluck.a5.stat.specials") // nospecial-smoke
        defaults.set(2, forKey: "cluck.a5.daily.2000-01-01.specials") // nospecial-smoke
        defaults.set(true, forKey: "cluck.a5.dailyClaim.2000-01-01.s3") // nospecial-smoke
        defaults.set(true, forKey: "cluck.a5.achClaim.s10") // nospecial-smoke
        defaults.set(3, forKey: "cluck.a5.upgrade.especial") // nospecial-smoke
        defaults.set(321, forKey: "cluck.a5.coins")
        defaults.set(["★ GRANJA · 4 cofres · 7 especiales · daño 10"], // nospecial-smoke
                     forKey: "cluck.a5.history")
        a5MigrateLegacySpecials() // nospecial-smoke
        let specialSaveGone = defaults.object(forKey: "cluck.a5.stat.specials") == nil // nospecial-smoke
            && defaults.object(forKey: "cluck.a5.daily.2000-01-01.specials") == nil // nospecial-smoke
            && defaults.object(forKey: "cluck.a5.dailyClaim.2000-01-01.s3") == nil // nospecial-smoke
            && defaults.object(forKey: "cluck.a5.achClaim.s10") == nil // nospecial-smoke
            && defaults.object(forKey: "cluck.a5.upgrade.especial") == nil // nospecial-smoke
            && defaults.integer(forKey: "cluck.a5.coins") == 321
            && !(defaults.stringArray(forKey: "cluck.a5.history")?.first? // nospecial-smoke
                    .lowercased().contains("especiales") ?? true) // nospecial-smoke
        func hudHasSpecialLabel(_ node: SKNode) -> Bool { // nospecial-smoke
            if let label = node as? SKLabelNode,
               (label.text ?? "").uppercased().contains("ESPECIAL") { // nospecial-smoke
                return true
            }
            return node.children.contains(where: hudHasSpecialLabel) // nospecial-smoke
        }
        selectedMode = .normal; a4Coop = false; a4P1Character = .pollo
        a5SelectedLevelRaw = "granja"
        startGame(); smokeCleanField(); elapsed = 0
        a4RefreshHUD(dt: 0.016)
        let soloClean = state == .playing && !hudHasSpecialLabel(hudNode) // nospecial-smoke
            && !a4Activate("a4Special1") && !a4Activate("a4Special2") // nospecial-smoke
            && !a5RunStatsLine().lowercased().contains("especiales") // nospecial-smoke
        showPause()
        let pauseClean = state == .paused && !hudHasSpecialLabel(overlayNode) // nospecial-smoke
        clearOverlay(); worldNode.isPaused = false; state = .playing
        a4Coop = true; a4P2Character = .vaca
        startGame(); smokeCleanField(); elapsed = 0
        a4RefreshHUD(dt: 0.016)
        let coopClean = state == .playing && !hudHasSpecialLabel(hudNode) // nospecial-smoke
            && !a4Activate("a4Special1") && !a4Activate("a4Special2") // nospecial-smoke
        a4Coop = false
        let catalogsClean = a5AchievementDefs.allSatisfy { // nospecial-smoke
                $0.kind != "specials" && !$0.title.lowercased().contains("especiales") } // nospecial-smoke
            && a5DailyMissions().allSatisfy { // nospecial-smoke
                $0.kind != "specials" && !$0.title.lowercased().contains("especiales") } // nospecial-smoke
            && a5UpgradeDefs.allSatisfy { // nospecial-smoke
                !$0.id.lowercased().contains("especial") // nospecial-smoke
                    && !$0.name.lowercased().contains("especial") // nospecial-smoke
                    && !$0.detail.lowercased().contains("especial") } // nospecial-smoke
            && !report.sfx.keys.contains { $0.hasPrefix("special_") } // nospecial-smoke
        let noSpecialOK = specialSaveGone && soloClean && pauseClean // nospecial-smoke
            && coopClean && catalogsClean // nospecial-smoke
        check("nospecial", noSpecialOK) // nospecial-smoke
        print("CLUCK_NOSPECIAL_\(noSpecialOK ? "ok" : "FALLO") save=\(specialSaveGone) solo=\(soloClean) pausa=\(pauseClean) coop=\(coopClean) catalogos=\(catalogsClean)") // nospecial-smoke

        // Vibración suave (Alpha 5.1): daño/cofre/evolución disparan
        // con el ajuste en SÍ y nada vibra con el ajuste en NO.
        hapticsEnabled = true
        softHapticCount = 0
        for kind in ["danio", "cofre", "evolucion"] {
            lastSoftHapticTime = 0
            softHaptic(kind, intensity: 0.5)
        }
        let hapticOnOK = softHapticCount == 3
            && lastSoftHapticKind == "evolucion"
        a5ShowSettings()
        let hapticButtonOK = buttons.contains { $0.id == "a5ToggleHaptics" }
        _ = a5Activate("a5ToggleHaptics")
        let hapticOffSaved = !hapticsEnabled
            && defaults.object(forKey: "cluck.haptics") != nil
            && !defaults.bool(forKey: "cluck.haptics")
        lastSoftHapticTime = 0
        softHaptic("danio", intensity: 0.5)
        throttledHaptic(heavyHaptic)
        gatedNotify(.success)
        let hapticOffOK = softHapticCount == 3
        _ = a5Activate("a5ToggleHaptics")
        let hapticBackOnOK = hapticsEnabled
            && defaults.bool(forKey: "cluck.haptics")
        let hapticOK = hapticOnOK && hapticButtonOK && hapticOffSaved
            && hapticOffOK && hapticBackOnOK
        check("haptics", hapticOK)
        print("CLUCK_HAPTIC_\(hapticOK ? "ok" : "FALLO") on=\(hapticOnOK) boton=\(hapticButtonOK) offGuardado=\(hapticOffSaved) offSinVibrar=\(hapticOffOK) vuelveOn=\(hapticBackOnOK) cuenta=\(softHapticCount)")

        // Restaurar save/estado.
        for key in defaults.dictionaryRepresentation().keys
        where key.hasPrefix("cluck.a5.") || key == "cluck.muted"
            || key == "cluck.volume" || key == "cluck.musicVolume"
            || key == "cluck.bloodMode" || key == "cluck.haptics" {
            defaults.removeObject(forKey: key)
        }
        for (key, value) in snapshot { defaults.set(value, forKey: key) }
        sound.setMasterVolume(savedMaster)
        sound.setMusicVolume(savedMusic)
        sound.setMuted(savedMuted)
        hapticsEnabled = savedHaptics
        selectedMode = savedMode
        a4Coop = savedCoop
        a4P1Character = savedP1
        a4P2Character = savedP2
        smokeMode = wasSmoke
        a4SmokeUnlockOverride = false
        a5LoadMeta()
        showMenu()
        print("CLUCK_A5_\(ok ? "ok" : "FALLO") \(log.joined(separator: " "))")
        print("SMOKE-APP: A5 \(ok ? "ok" : "FALLO") \(log.joined(separator: " "))")
    }
}

extension GameScene {
    func a5UpdateApple() {
        let level = weaponLevel(.manzana)
        guard a4Ready(.manzana, cooldown: max(1.05, 1.75 - Double(level) * 0.14)) else { return }
        let origin = a4OwnerPosition(for: .manzana)
        guard let target = nearestEnemies(to: origin, maxDistance: 300, count: 1).first else { cooldowns[.manzana] = 0.15; return }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.28); a4P2AttackTimer = max(a4P2AttackTimer, 0.28)
        sound.play("egg", minInterval: 0.12, volume: 0.6)
        let node = makeSprite(a4Icon("weapon_apple", fallback: "heart"), size: 28)
        node.position = origin; node.zPosition = 65; worldNode.addChild(node)
        let point = target.position
        node.run(SKAction.sequence([SKAction.move(to: point, duration: 0.34), SKAction.run { [weak self] in
            guard let self = self else { return }
            self.a4AreaDamage(center: point, radius: CGFloat(58 + level * 7), damage: Double(13 + level * 6) * self.a4EvoMult(.manzana), knock: 150, source: origin)
            self.spawnRing(at: point, radius: CGFloat(58 + level * 7), color: Palette.red, duration: 0.3, lineWidth: 5, fillAlpha: 0.14)
        }, SKAction.removeFromParent()]))
    }
    func a5UpdateHorn() {
        let level = weaponLevel(.cuerno)
        guard a4Ready(.cuerno, cooldown: max(0.9, 1.5 - Double(level) * 0.12)) else { return }
        let origin = a4OwnerPosition(for: .cuerno)
        let targets = nearestEnemies(to: origin, maxDistance: 150, count: 2 + level)
        guard !targets.isEmpty else { cooldowns[.cuerno] = 0.12; return }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.3); a4P2AttackTimer = max(a4P2AttackTimer, 0.3)
        sound.play("horn", minInterval: 0.15, volume: 0.65)
        spawnRing(at: origin, radius: 132, color: Palette.gold, duration: 0.32, lineWidth: 6, fillAlpha: 0.10)
        for target in targets {
            if target.miniBoss == nil && target.kind != .chef { target.stunTimer = max(target.stunTimer, 0.30) }
            applyDamage(target, Double(15 + level * 7) * a4EvoMult(.cuerno), knockback: vScale(vNorm(vSub(target.position, origin)), 240), source: origin)
        }
    }
    func a5UpdateWhistle() {
        let level = weaponLevel(.silbato)
        guard a4Ready(.silbato, cooldown: max(1.25, 2.05 - Double(level) * 0.16)) else { return }
        let origin = a4OwnerPosition(for: .silbato)
        let targets = nearestEnemies(to: origin, maxDistance: 285, count: 2 + level)
        guard !targets.isEmpty else { cooldowns[.silbato] = 0.15; return }
        a4P1AttackTimer = max(a4P1AttackTimer, 0.28); a4P2AttackTimer = max(a4P2AttackTimer, 0.28)
        sound.play("horn", minInterval: 0.15, volume: 0.55)
        for target in targets {
            target.slowTimer = max(target.slowTimer, 1.0)
            applyDamage(target, Double(11 + level * 5) * a4EvoMult(.silbato), knockback: vScale(vNorm(vSub(target.position, origin)), 90), source: origin)
            spawnRing(at: target.position, radius: 46, color: Palette.cream, duration: 0.3, lineWidth: 4, fillAlpha: 0.12)
        }
    }
}
