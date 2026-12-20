import SpriteKit
import UIKit

// MARK: - Alpha 5.2: alineamiento global + recetas + ranged justo
//
// William (screenshot Escopeta de Maíz): el texto de la carta vivía a la
// izquierda, la descripción quedaba tapada por la tira de evolución y
// "CAÑÓN DE MAZORCA" se cortaba por la derecha. La causa era triple:
//  1) tag/nombre/descripción se anclaban a un borde izquierdo fijo;
//  2) la descripción no reservaba la banda inferior de la receta;
//  3) la receta era una píldora fija de 232 pt anclada a la derecha,
//     con el nombre metido en 96 pt sin wrap.
// Alpha 5.2 centra ópticamente por tinta cada bloque en su columna o
// panel, reserva bandas que no se pisan, acorta el texto de las cartas,
// pone un botón explícito "📖 Ver receta" en cada carta con receta y en
// pausa, y deja el recetario visual centrado/contenido con vuelta sin
// perder la corrida. Este archivo concentra los helpers de ajuste y el
// smoke CLUCK_LAYOUT52_ok / CLUCK_RANGED52_ok; el resto de pantallas usa
// estos helpers en vez de encoger a mano con frame.width suelto.

extension GameScene {

    /// Encoge una etiqueta hasta que su caja real (tinta + fallback de
    /// emoji/símbolos) cabe en maxWidth/maxHeight. Iterativo porque
    /// frame se recalcula al cambiar fontSize. Nunca agranda.
    func layout52Fit(_ label: SKLabelNode, maxWidth: CGFloat,
                     maxHeight: CGFloat = 0) {
        guard maxWidth > 4 else { return }
        for _ in 0..<8 {
            let frame = label.frame
            var scale: CGFloat = 1
            if frame.width > maxWidth, frame.width > 0 {
                scale = min(scale, maxWidth / frame.width)
            }
            if maxHeight > 0, frame.height > maxHeight, frame.height > 0 {
                scale = min(scale, maxHeight / frame.height)
            }
            if scale >= 0.999 { break }
            label.fontSize = max(6, label.fontSize * scale * 0.995)
        }
    }

    /// Etiqueta centrada por tinta en `point`, ya ajustada a su caja.
    @discardableResult
    func layout52CenteredLabel(_ text: String, size: CGFloat,
                               color: SKColor = Palette.cream,
                               font: String = Fonts.heavy,
                               maxWidth: CGFloat, maxHeight: CGFloat = 0,
                               at point: CGPoint,
                               name: String? = nil) -> SKLabelNode {
        let label = makeLabel(text, size: size, color: color, font: font)
        layout52Fit(label, maxWidth: maxWidth, maxHeight: maxHeight)
        place(label, at: point)
        if let name { label.name = name }
        return label
    }

    /// Rectángulo seguro en coordenadas de cámara (origen = centro).
    func layout52SafeRect(margin: CGFloat = 0) -> CGRect {
        let left = -size.width / 2 + max(safeInsets.left, 0) + margin
        let right = size.width / 2 - max(safeInsets.right, 0) - margin
        let bottom = -size.height / 2 + max(safeBottom, 0) + margin
        let top = size.height / 2 - max(safeTop, 0) - margin
        return CGRect(x: left, y: bottom,
                      width: max(1, right - left),
                      height: max(1, top - bottom))
    }

    /// Frame acumulado convertido a coordenadas de cámara. Imprescindible
    /// para botones anidados (Ver receta dentro de la carta): el frame
    /// acumulado vive en el padre y el toque llega en cámara.
    func layout52FrameInCamera(_ node: SKNode) -> CGRect {
        let frame = node.calculateAccumulatedFrame()
        guard let parent = node.parent else { return frame }
        let center = parent.convert(CGPoint(x: frame.midX, y: frame.midY),
                                    to: cameraNode)
        return CGRect(x: center.x - frame.width / 2,
                      y: center.y - frame.height / 2,
                      width: frame.width, height: frame.height)
    }

    func layout52Collect(_ node: SKNode, into list: inout [SKNode]) {
        list.append(node)
        for child in node.children { layout52Collect(child, into: &list) }
    }

    /// Auditoría de una pantalla ya construida: toda etiqueta visible y
    /// todo botón registrado deben caber en pantalla (etiquetas) y en el
    /// rectángulo seguro (botones), con 1,5 pt de tolerancia de tinta.
    /// Los fondos a pantalla completa no son etiquetas ni botones.
    func layout52AuditScreen(_ screen: String) -> [String] {
        var failures: [String] = []
        let physical = CGRect(x: -size.width / 2 - 1.5,
                              y: -size.height / 2 - 1.5,
                              width: size.width + 3,
                              height: size.height + 3)
        let safe = layout52SafeRect().insetBy(dx: -1.5, dy: -1.5)
        var nodes: [SKNode] = []
        layout52Collect(overlayNode, into: &nodes)
        // Asentar entradas animadas: auditar el estado final visible,
        // no el primer frame transparente/escalado de la carta.
        for node in nodes {
            if node.name?.hasPrefix("layout52-card") == true {
                node.removeAllActions()
                node.alpha = 1
                node.setScale(1)
            }
        }
        for node in nodes {
            guard let label = node as? SKLabelNode,
                  !label.isHidden, label.alpha > 0.04,
                  let text = label.text, !text.isEmpty else { continue }
            if label.name == "layout52-exempt" { continue }
            // Un ancestro oculto o casi transparente no se ve.
            var ancestor: SKNode? = label.parent
            var hidden = false
            while let current = ancestor, current !== overlayNode {
                if current.isHidden || current.alpha <= 0.04 { hidden = true }
                ancestor = current.parent
            }
            if hidden { continue }
            let frame = layout52FrameInCamera(label)
            if frame.width > 0, !physical.contains(frame) {
                failures.append("\(screen):etiqueta '\(text)' \(frame)")
            }
        }
        for button in buttons {
            let frame = layout52FrameInCamera(button.node)
            if frame.width > 0, !safe.contains(frame) {
                failures.append("\(screen):boton \(button.id) \(frame)")
            }
        }
        return failures
    }

    func layout52Node(named name: String) -> SKNode? {
        var nodes: [SKNode] = []
        layout52Collect(overlayNode, into: &nodes)
        return nodes.first { $0.name == name }
    }

    // MARK: Smoke Alpha 5.2 (layout + receta + ranged alcanzable)

    func layout52SmokeExercise() {
        var failures: [String] = []
        var checks: [String] = []
        func check(_ name: String, _ condition: Bool) {
            checks.append("\(name)=\(condition)")
            if !condition { failures.append(name) }
        }

        let savedSize = size
        let savedInsets = safeInsets
        let savedChoices = choices
        let savedWeapons = weapons
        let savedPassives = passives
        let savedElapsed = elapsed
        let savedLevel = level
        let savedPending = pendingLevels
        let savedChest = chestChoiceActive
        let savedCoop = a4Coop
        let savedMode = runMode
        let savedRunLevel = a5RunLevelRaw
        let savedPlayer = playerNode.position
        let savedCamera = cameraNode.position

        // Texto corto de cartas: ninguna descripción larga tapa nada.
        var longestDetail = 0
        for id in WeaponID.allCases {
            for next in 1...5 {
                weapons[id] = next - 1
                longestDetail = max(longestDetail,
                                    weaponChoice(id).detail.count)
            }
            weapons[id] = nil
        }
        for id in PassiveID.allCases {
            for next in 1...5 {
                passives[id] = next - 1
                longestDetail = max(longestDetail,
                                    passiveChoice(id).detail.count)
            }
            passives[id] = nil
        }
        check("textoCorto", longestDetail <= 72)

        // Pantallas clave en SE / Dynamic Island / Pro Max.
        let devices: [(String, CGSize, UIEdgeInsets)] = [
            ("SE", CGSize(width: 375, height: 667), .zero),
            ("Isla", CGSize(width: 393, height: 852),
             UIEdgeInsets(top: 59, left: 0, bottom: 34, right: 0)),
            ("Max", CGSize(width: 440, height: 956),
             UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0))
        ]
        // Cartas peores: receta larga + evolución + pasiva ingrediente.
        weapons = [.escopeta: 4, .herradura: 5]
        passives = [.cascara: 2, .patas: 2]
        let longChoices = [weaponChoice(.escopeta),
                           weaponChoice(.herradura),
                           passiveChoice(.cascara)]
        for device in devices {
            safeInsets = device.2
            size = device.1
            showSplash()
            failures += layout52AuditScreen("\(device.0)-splash")
            showMenu()
            failures += layout52AuditScreen("\(device.0)-menu")
            // SE e Isla auditan todo; Max (el más holgado) audita las
            // pantallas críticas para que el smoke quepa en 90 s.
            if device.0 != "Max" {
                showHowTo()
                failures += layout52AuditScreen("\(device.0)-comoJugar")
                a4ShowCharacterSelect()
                failures += layout52AuditScreen("\(device.0)-personajes")
                a5ShowUpgrades()
                failures += layout52AuditScreen("\(device.0)-mejoras")
                a5ShowSkins()
                failures += layout52AuditScreen("\(device.0)-skins")
                a5ShowMissions()
                failures += layout52AuditScreen("\(device.0)-misiones")
            }
            a5ShowLevels()
            failures += layout52AuditScreen("\(device.0)-niveles")
            if device.0 != "Max" {
                a5ShowSettings()
                failures += layout52AuditScreen("\(device.0)-ajustes")
                a5ShowHistory()
                failures += layout52AuditScreen("\(device.0)-historial")
            }
            for tab in 0...2 {
                sys51OpenGuide(tab: tab, from: "menu")
                failures += layout52AuditScreen("\(device.0)-guia\(tab)")
                if device.0 == "Isla" {
                    _ = sys51Activate("sys51PageNext")
                    failures += layout52AuditScreen("\(device.0)-guia\(tab)p2")
                }
            }
            // Pausa con botón Ver receta contenido.
            state = .paused
            showPause()
            failures += layout52AuditScreen("\(device.0)-pausa")
            check("\(device.0)VerRecetaPausa",
                  buttons.contains { $0.id == "sys51GuidePause" })
            // Cartas: centradas, receta sin tapar descripción ni cortarse.
            choices = longChoices
            chestChoiceActive = false
            pendingLevels = 0
            state = .levelUp
            showLevelUpOverlay()
            failures += layout52AuditScreen("\(device.0)-cartas")
            check("\(device.0)VerRecetaCarta",
                  buttons.contains { $0.id == "sys51CardRecipe0" })
            if let card = layout52Node(named: "layout52-card0"),
               let tag = layout52Node(named: "layout52-cardTag0"),
               let name = layout52Node(named: "layout52-cardName0"),
               let detail = layout52Node(named: "layout52-cardDetail0"),
               let recipe = layout52Node(named: "layout52-cardRecipe0"),
               let button = layout52Node(named: "layout52-cardRecipeButton0") {
                let cardFrame = layout52FrameInCamera(card)
                let detailFrame = layout52FrameInCamera(detail)
                let recipeFrame = layout52FrameInCamera(recipe)
                let buttonFrame = layout52FrameInCamera(button)
                let centers = [tag, name, detail].map {
                    layout52FrameInCamera($0).midX
                }
                let groupMidX = (recipeFrame.minX + buttonFrame.maxX) / 2
                check("\(device.0)CartaCentrada",
                      centers.allSatisfy { abs($0 - centers[0]) < 2.5 }
                      && abs(groupMidX - cardFrame.midX) < 2.5)
                check("\(device.0)RecetaContenida",
                      cardFrame.insetBy(dx: -1, dy: -1).contains(recipeFrame)
                      && cardFrame.insetBy(dx: -1, dy: -1).contains(buttonFrame))
                check("\(device.0)RecetaNoTapa",
                      !detailFrame.intersects(recipeFrame)
                      && !detailFrame.intersects(buttonFrame)
                      && !recipeFrame.intersects(buttonFrame))
            } else {
                check("\(device.0)CartaNodos", false)
            }
            // Resultados.
            endedInVictory = false
            state = .ended
            showEndOverlay()
            failures += layout52AuditScreen("\(device.0)-resultados")
            // HUD: reloj/pausa/slots dentro del seguro.
            hudNode.isHidden = false
            layoutHUD()
            a4BuildHUD()
            let safe = layout52SafeRect().insetBy(dx: -1.5, dy: -1.5)
            let hudOK = [timerPill, pauseButton, weaponIconsNode].allSatisfy {
                safe.contains(layout52FrameInCamera($0))
            }
            check("\(device.0)HUD", hudOK)
        }

        // Ver receta desde carta y desde pausa: volver sin perder corrida.
        safeInsets = devices[1].2
        size = devices[1].1
        weapons = [.escopeta: 4]
        passives = [.cascara: 2]
        choices = longChoices
        elapsed = 321
        level = 12
        state = .levelUp
        showLevelUpOverlay()
        let titlesBefore = choices.map(\.title)
        _ = sys51Activate("sys51CardRecipe0")
        let guideFromCard = sys51GuideOpen && sys51GuideReturn == "cards"
        _ = sys51Activate("sys51GuideBack")
        check("recetaCartaVuelve",
              guideFromCard && !sys51GuideOpen && state == .levelUp
              && choices.map(\.title) == titlesBefore && elapsed == 321)
        state = .paused
        showPause()
        _ = sys51Activate("sys51GuidePause")
        let guideFromPause = sys51GuideOpen && sys51GuideReturn == "pause"
        _ = sys51Activate("sys51GuideBack")
        check("recetaPausaVuelve",
              guideFromPause && !sys51GuideOpen && state == .paused
              && elapsed == 321 && weapons[.escopeta] == 4)

        // Ranged: proporción, caps y alcanzable persiguiendo de verdad.
        let ranged = ranged52SmokeChecks()
        checks += ranged.checks
        failures += ranged.failures
        print("CLUCK_RANGED52_\(ranged.failures.isEmpty ? "ok" : "FALLO") \(ranged.checks.joined(separator: " "))")

        // Restaurar escena/estado para las fases de medición.
        smokeCleanField()
        size = savedSize
        safeInsets = savedInsets
        choices = savedChoices
        weapons = savedWeapons
        passives = savedPassives
        elapsed = savedElapsed
        level = savedLevel
        pendingLevels = savedPending
        chestChoiceActive = savedChest
        a4Coop = savedCoop
        runMode = savedMode
        a5RunLevelRaw = savedRunLevel
        playerNode.position = savedPlayer
        cameraNode.position = savedCamera
        hudNode.isHidden = true
        showMenu()

        let ok = failures.isEmpty
        print("CLUCK_LAYOUT52_\(ok ? "ok" : "FALLO") \(checks.joined(separator: " ")) fallos=\(failures.prefix(12).joined(separator: "|"))")
        print("SMOKE-APP: LAYOUT52 \(ok ? "ok" : "FALLO") pantallas=SE/Isla/Max receta=carta+pausa textoMax=\(longestDetail)")
    }
}
