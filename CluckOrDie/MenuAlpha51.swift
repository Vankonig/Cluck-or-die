import SpriteKit
import UIKit

// MARK: - Menú principal Alpha 5.1 (opción 1 escogida por William)
//
// Concepto: concepts/menu-alpha51b (arriba-izquierda). JUGAR grande en
// placa de madera, tarjetas Personajes/Niveles/Mejoras/Misiones en fila,
// ajustes en la esquina, sin animales arriba. Icono de Personajes: el
// pollo con bandana roja (portrait_chicken), nunca un cowboy humano.
// Luna y co-op viven como chips pequeños bajo las tarjetas: integrados
// sin cargar la pantalla. Monedas y récord en píldoras legibles arriba.
//
// Fondo: asset "menu_bg" (granja nocturna sin animales ni texto, mismo
// estilo que intro). Iconos de Niveles/Mejoras/Misiones/ajustes/trofeo/
// luna/co-op se dibujan con SKShapeNode: nítidos a cualquier tamaño y
// sin assets nuevos que mantener.
//
// Layout en puntos reales con safeTop/safeBottom (Dynamic Island, notch
// y SE sin notch). Todo escala con k según la altura útil: en SE se
// compacta sin solapar y el tercio inferior deja ver el camino/caja/
// farol del fondo, como en el concepto.
//
// Los ids de botón son los mismos de Alpha 5 (a5Play, a5Characters,
// a5MenuLevels, a5MenuUpgrades, a5MenuMissions, a5MenuSettings,
// a5ToggleLuna, a5ToggleCoop): el smoke y a5Activate no cambian. La
// píldora de monedas lleva el "+" del concepto y abre Mejoras, que es
// donde se gastan.

private enum Menu51 {
    static let navy      = SKColor(red: 0.05, green: 0.09, blue: 0.17, alpha: 0.94)
    static let navySoft  = SKColor(red: 0.08, green: 0.13, blue: 0.23, alpha: 0.94)
    static let pillFill  = SKColor(red: 0.04, green: 0.07, blue: 0.13, alpha: 0.88)
    static let woodLight = SKColor(red: 0.62, green: 0.40, blue: 0.18, alpha: 1)
    static let wood      = SKColor(red: 0.50, green: 0.31, blue: 0.13, alpha: 1)
    static let woodDark  = SKColor(red: 0.34, green: 0.20, blue: 0.09, alpha: 1)
    static let parchment = SKColor(red: 0.93, green: 0.83, blue: 0.59, alpha: 1)
    static let parchmentDark = SKColor(red: 0.78, green: 0.64, blue: 0.40, alpha: 1)
    static let steel     = SKColor(red: 0.72, green: 0.76, blue: 0.82, alpha: 1)
    static let steelDark = SKColor(red: 0.42, green: 0.47, blue: 0.55, alpha: 1)
    static let titleRed  = SKColor(red: 0.88, green: 0.30, blue: 0.16, alpha: 1)
    static let outline   = SKColor(red: 0.16, green: 0.08, blue: 0.03, alpha: 1)
}

extension GameScene {

    func a51ShowMainMenu() {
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
        let top = h / 2 - max(safeTop, 14)
        let bottom = -h / 2 + max(safeBottom, 12)
        // Escala vertical: 1.0 en 393x852; SE (375x667) baja a ~0.84 y
        // los Pro Max suben un poco sin estirar de más.
        let k = min(1.05, max(0.80, (top - bottom) / 759))

        // ---- Fondo: granja nocturna sin animales, aspect-fill. ----
        let bgTexture = tex("menu_bg")
        let bg = SKSpriteNode(texture: bgTexture)
        let tw = max(1, bgTexture.size().width)
        let th = max(1, bgTexture.size().height)
        let bgScale = max(w / tw, h / th)
        bg.size = CGSize(width: tw * bgScale, height: th * bgScale)
        bg.zPosition = -3
        if blood {
            bg.color = Palette.blood
            bg.colorBlendFactor = 0.38
        }
        overlayNode.addChild(bg)
        // Velos: el título y las tarjetas se leen sobre la luna y el
        // camino sin apagar la escena.
        let veil = SKSpriteNode(
            color: SKColor(red: 0.02, green: 0.04, blue: 0.09, alpha: 0.20),
            size: CGSize(width: w + 40, height: h + 40))
        veil.zPosition = -2
        overlayNode.addChild(veil)
        let topVeil = fxSprite(gradientTexture(darkAtTop: true),
                               width: w + 40, height: h * 0.36,
                               color: SKColor(red: 0.02, green: 0.04, blue: 0.09, alpha: 1),
                               alpha: 0.52)
        topVeil.position = CGPoint(x: 0, y: h / 2 - h * 0.18)
        topVeil.zPosition = -1
        overlayNode.addChild(topVeil)
        let bottomVeil = fxSprite(gradientTexture(darkAtTop: false),
                                  width: w + 40, height: h * 0.30,
                                  color: SKColor(red: 0.02, green: 0.03, blue: 0.06, alpha: 1),
                                  alpha: 0.42)
        bottomVeil.position = CGPoint(x: 0, y: -h / 2 + h * 0.15)
        bottomVeil.zPosition = -1
        overlayNode.addChild(bottomVeil)

        // Luciérnagas sutiles por los bordes (nunca sobre los botones).
        for i in 0..<6 {
            let side: CGFloat = i % 2 == 0 ? -1 : 1
            let fly = fxSprite(softDiscTexture(), width: 9, height: 9,
                               color: blood ? Palette.red : Palette.lantern,
                               alpha: 0.65)
            fly.blendMode = .add
            fly.zPosition = 0
            fly.position = CGPoint(x: side * (w / 2 - 20 - CGFloat(i % 3) * 14),
                                   y: top - 210 * k - CGFloat(i / 2) * 150 * k)
            overlayNode.addChild(fly)
            let drift = SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: side * -10, y: 14, duration: 2.6 + Double(i) * 0.3),
                    SKAction.fadeAlpha(to: 0.15, duration: 2.6 + Double(i) * 0.3)
                ]),
                SKAction.group([
                    SKAction.moveBy(x: side * 10, y: -14, duration: 2.6 + Double(i) * 0.3),
                    SKAction.fadeAlpha(to: 0.7, duration: 2.6 + Double(i) * 0.3)
                ])
            ])
            drift.timingMode = .easeInEaseOut
            fly.run(SKAction.repeatForever(drift))
        }

        // ---- Barra superior: monedas | récord | ajustes (esquina). ----
        let barY = top - 25
        let gearSize: CGFloat = 44
        let gear = SKNode()
        let gearBody = makePanel(width: gearSize, height: gearSize,
                                 fill: Menu51.navy, stroke: Palette.goldDark,
                                 radius: 12, lineWidth: 2)
        gear.addChild(gearBody)
        let gearIcon = a51GearIcon(size: 27, color: Palette.gold, hole: Menu51.navy)
        gearIcon.zPosition = 1
        gear.addChild(gearIcon)
        gear.position = CGPoint(x: w / 2 - 14 - gearSize / 2, y: barY)
        gear.zPosition = 5
        overlayNode.addChild(gear)
        buttons.append((id: "a5MenuSettings", node: gear))

        // Monedas: píldora con icono real + cantidad + "+" (abre Mejoras).
        let coinText = "\(a5Coins)"
        let coinLabel = makeLabel(coinText, size: 23, color: Palette.cream,
                                  font: Fonts.demi, align: .left)
        let coinTextW = max(20, coinLabel.frame.width)
        let coinPillW = 12 + 27 + 6 + coinTextW + 20 + 10
        let coinPill = SKNode()
        coinPill.addChild(makePanel(width: coinPillW, height: 40,
                                    fill: Menu51.pillFill, stroke: Palette.goldDark,
                                    radius: 20, lineWidth: 1.8))
        // El arte de la moneda ocupa ~53% del ancho del asset (márgenes
        // transparentes): se pide más grande para que la moneda se vea
        // de ~26 pt sin salirse de la píldora.
        let coinIcon = makeSprite(a4Icon("coin", fallback: "goldenegg"),
                                  width: 49, height: 39)
        coinIcon.position = CGPoint(x: -coinPillW / 2 + 12 + 13.5, y: 0)
        coinIcon.zPosition = 1
        coinPill.addChild(coinIcon)
        place(coinLabel, at: CGPoint(x: -coinPillW / 2 + 45, y: 0))
        coinLabel.zPosition = 1
        coinPill.addChild(coinLabel)
        let plus = makeLabel("+", size: 20, color: Palette.green, font: Fonts.heavy)
        place(plus, at: CGPoint(x: coinPillW / 2 - 15, y: 0))
        plus.zPosition = 1
        coinPill.addChild(plus)
        coinPill.position = CGPoint(x: -w / 2 + 14 + coinPillW / 2, y: barY)
        coinPill.zPosition = 5
        overlayNode.addChild(coinPill)
        buttons.append((id: "a5MenuUpgrades", node: coinPill))

        // Récord: píldora de dos líneas con trofeo, centrada en el hueco
        // entre monedas y ajustes (nunca bajo la Dynamic Island).
        let best = loadRecords(selectedMode)
        let recordTitle = blood ? "LUNA" : "RÉCORD"
        let recordValue = best.time > 0
            ? "\(formatTime(best.time)) · \(best.kills)" : "—"
        let recordLabel = makeLabel(recordValue, size: 20,
                                    color: blood ? Palette.red : Palette.cream,
                                    font: Fonts.demi)
        let recordPillW = max(96, 34 + recordLabel.frame.width + 14)
        let recordPill = SKNode()
        recordPill.addChild(makePanel(width: recordPillW, height: 40,
                                      fill: Menu51.pillFill, stroke: Palette.goldDark,
                                      radius: 20, lineWidth: 1.8))
        let trophy = a51TrophyIcon(size: 22)
        trophy.position = CGPoint(x: -recordPillW / 2 + 20, y: 0)
        trophy.zPosition = 1
        recordPill.addChild(trophy)
        let recordCaption = makeLabel(recordTitle, size: 12,
                                      color: Palette.gold, font: Fonts.demi)
        place(recordCaption, at: CGPoint(x: 12, y: 9))
        recordCaption.zPosition = 1
        recordPill.addChild(recordCaption)
        place(recordLabel, at: CGPoint(x: 12, y: -8))
        recordLabel.zPosition = 1
        recordPill.addChild(recordLabel)
        let gapLeft = -w / 2 + 14 + coinPillW
        let gapRight = w / 2 - 14 - gearSize
        recordPill.position = CGPoint(x: (gapLeft + gapRight) / 2, y: barY)
        recordPill.zPosition = 5
        overlayNode.addChild(recordPill)

        // ---- Logo: CLUCK (crema) / OR DIE (rojo) con contorno oscuro
        // para leerse sobre la luna, y florituras laterales. ----
        let cluckY = top - 112 * k
        a51TitleLabel("CLUCK", size: 68 * k,
                      color: blood ? SKColor(red: 1, green: 0.88, blue: 0.80, alpha: 1)
                                   : Palette.cream,
                      at: CGPoint(x: 0, y: cluckY))
        let orDieY = cluckY - 56 * k
        a51TitleLabel("OR DIE", size: 42 * k,
                      color: blood ? Palette.red : Menu51.titleRed,
                      at: CGPoint(x: 0, y: orDieY))
        for side: CGFloat in [-1, 1] {
            let flourish = SKNode()
            let line = SKShapeNode(rectOf: CGSize(width: 44 * k, height: 3),
                                   cornerRadius: 1.5)
            line.fillColor = Menu51.titleRed
            line.strokeColor = .clear
            flourish.addChild(line)
            let diamond = a51Diamond(size: 9 * k, color: Palette.gold)
            diamond.position = CGPoint(x: side * 30 * k, y: 0)
            flourish.addChild(diamond)
            flourish.position = CGPoint(x: side * (86 * k + 26 * k), y: orDieY)
            flourish.zPosition = 2
            overlayNode.addChild(flourish)
        }
        if blood {
            let tagline = makeLabel("☾ LUNA DE SANGRE ☾", size: 17,
                                    color: Palette.red, font: Fonts.demi)
            place(tagline, at: CGPoint(x: 0, y: orDieY - 36 * k))
            tagline.zPosition = 2
            overlayNode.addChild(tagline)
        }

        // ---- JUGAR: placa de madera grande, centrada y contenida. ----
        let playW = min(w - 52, 336)
        let playH = 92 * k
        let play = SKNode()
        let playShadow = makePanel(width: playW, height: playH,
                                   fill: SKColor(red: 0, green: 0, blue: 0, alpha: 0.45),
                                   stroke: .clear, radius: 16, lineWidth: 0)
        playShadow.position = CGPoint(x: 0, y: -5)
        play.addChild(playShadow)
        let plaque = makePanel(width: playW, height: playH,
                               fill: Menu51.wood, stroke: Palette.gold,
                               radius: 16, lineWidth: 3)
        plaque.zPosition = 1
        play.addChild(plaque)
        // Tablones: líneas horizontales suaves dentro de la placa.
        for i in 1...2 {
            let plank = SKSpriteNode(
                color: Menu51.woodDark.withAlphaComponent(0.32),
                size: CGSize(width: playW - 18, height: 2))
            plank.position = CGPoint(x: 0, y: playH / 2 - playH * CGFloat(i) / 3)
            plank.zPosition = 1.2
            play.addChild(plank)
        }
        let plaqueInner = SKShapeNode(
            rectOf: CGSize(width: playW - 14, height: playH - 14), cornerRadius: 11)
        plaqueInner.fillColor = .clear
        plaqueInner.strokeColor = Menu51.woodLight.withAlphaComponent(0.8)
        plaqueInner.lineWidth = 1.6
        plaqueInner.zPosition = 1.3
        play.addChild(plaqueInner)
        // Remaches en las esquinas.
        for sx: CGFloat in [-1, 1] {
            for sy: CGFloat in [-1, 1] {
                let rivet = SKShapeNode(circleOfRadius: 4.5)
                rivet.fillColor = Palette.goldDark
                rivet.strokeColor = Menu51.outline
                rivet.lineWidth = 1
                rivet.position = CGPoint(x: sx * (playW / 2 - 15),
                                         y: sy * (playH / 2 - 15))
                rivet.zPosition = 1.4
                play.addChild(rivet)
            }
        }
        // Grupo triángulo + texto, centrado como un solo bloque.
        let playLabel = makeLabel("JUGAR", size: 54 * k, color: Palette.cream)
        let playTextW = playLabel.frame.width
        let triangleSize = 38 * k
        let groupW = triangleSize + 18 + playTextW
        let triangleShadow = a51PlayTriangle(size: triangleSize, color: Menu51.outline)
        triangleShadow.position = CGPoint(x: -groupW / 2 + triangleSize / 2 + 2, y: -3)
        triangleShadow.zPosition = 1.5
        play.addChild(triangleShadow)
        let triangle = a51PlayTriangle(size: triangleSize, color: Palette.cream)
        triangle.position = CGPoint(x: -groupW / 2 + triangleSize / 2, y: 0)
        triangle.zPosition = 1.6
        play.addChild(triangle)
        let playLabelShadow = makeLabel("JUGAR", size: 54 * k, color: Menu51.outline)
        place(playLabelShadow,
              at: CGPoint(x: -groupW / 2 + triangleSize + 18 + playTextW / 2 + 2, y: -3))
        playLabelShadow.zPosition = 1.5
        play.addChild(playLabelShadow)
        place(playLabel,
              at: CGPoint(x: -groupW / 2 + triangleSize + 18 + playTextW / 2, y: 0))
        playLabel.zPosition = 1.6
        play.addChild(playLabel)
        play.position = CGPoint(x: 0, y: top - 262 * k)
        play.zPosition = 4
        overlayNode.addChild(play)
        buttons.append((id: "a5Play", node: play))
        let pulse = SKAction.sequence([
            SKAction.scale(to: 1.02, duration: 1.5),
            SKAction.scale(to: 1.0, duration: 1.5)
        ])
        pulse.timingMode = .easeInEaseOut
        play.run(SKAction.repeatForever(pulse))

        // ---- Tarjetas: Personajes / Niveles / Mejoras / Misiones. ----
        let cardGap: CGFloat = 8
        let cardW = (w - 28 - cardGap * 3) / 4
        let cardH = 118 * k
        let cardsY = top - 398 * k
        let cards: [(id: String, label: String, icon: SKNode)] = [
            ("a5Characters", "Personajes",
             a51SpriteIcon("portrait_chicken", size: min(cardW - 16, 66 * k))),
            ("a5MenuLevels", "Niveles", a51MapIcon(size: 56 * k)),
            ("a5MenuUpgrades", "Mejoras", a51HammerGearIcon(size: 56 * k)),
            ("a5MenuMissions", "Misiones", a51ScrollIcon(size: 56 * k))
        ]
        for (index, card) in cards.enumerated() {
            let node = SKNode()
            node.addChild(makePanel(width: cardW, height: cardH,
                                    fill: Menu51.navy, stroke: Palette.goldDark,
                                    radius: 14, lineWidth: 2))
            card.icon.position = CGPoint(x: 0, y: cardH * 0.15)
            card.icon.zPosition = 1
            node.addChild(card.icon)
            let label = makeLabel(card.label, size: 14.5, color: Palette.cream,
                                  font: Fonts.demi)
            if label.frame.width > cardW - 10 && label.frame.width > 0 {
                label.fontSize *= (cardW - 10) / label.frame.width
            }
            place(label, at: CGPoint(x: 0, y: -cardH * 0.34))
            label.zPosition = 1
            node.addChild(label)
            node.position = CGPoint(
                x: -w / 2 + 14 + cardW / 2 + CGFloat(index) * (cardW + cardGap),
                y: cardsY)
            node.zPosition = 4
            overlayNode.addChild(node)
            buttons.append((id: card.id, node: node))
        }

        // ---- Chips Luna + Co-op: pequeños, claros, sin cargar. ----
        let chipW = (w - 28 - 10) / 2
        let chipH = 44 * k
        let chipsY = top - 492 * k
        let lunaFill = blood ? Palette.blood : Menu51.navy
        let luna = a51Chip(width: chipW, height: chipH, fill: lunaFill,
                           icon: a51MoonIcon(size: 22 * k,
                                             color: blood ? Palette.cream : Palette.gold,
                                             cut: lunaFill),
                           text: "LUNA DE SANGRE",
                           textColor: blood ? Palette.cream : Palette.dimText,
                           active: blood)
        luna.position = CGPoint(x: -chipW / 2 - 5, y: chipsY)
        luna.zPosition = 4
        overlayNode.addChild(luna)
        buttons.append((id: "a5ToggleLuna", node: luna))

        let coopFill = a4Coop ? Palette.buttonGreen : Menu51.navy
        let coop = a51Chip(width: chipW, height: chipH, fill: coopFill,
                           icon: a51CoopIcon(size: 24 * k,
                                             front: a4Coop ? Palette.cream : Palette.gold,
                                             back: a4Coop ? Palette.gold : Palette.dimText),
                           text: a4Coop ? "CO-OP 2P: SÍ" : "CO-OP 2P: NO",
                           textColor: a4Coop ? Palette.cream : Palette.dimText,
                           active: a4Coop)
        coop.position = CGPoint(x: chipW / 2 + 5, y: chipsY)
        coop.zPosition = 4
        overlayNode.addChild(coop)
        buttons.append((id: "a5ToggleCoop", node: coop))

        // Nivel + personaje actual, y versión pegada al safe area.
        let levelLine = makeLabel(
            "Nivel: \(a5SelectedLevel.name) · \(a4P1Character.name)"
                + (a4Coop ? " + \(a4P2Character.name)" : ""),
            size: 16, color: Palette.cream, font: Fonts.demi)
        place(levelLine, at: CGPoint(x: 0, y: top - 534 * k))
        levelLine.zPosition = 3
        overlayNode.addChild(levelLine)
        // Menú Armas: recetario visual evoluciones/combos/diario.
        let weapons = makeButton(id: "sys51MenuWeapons",
                                 text: "⚔ ARMAS · RECETAS",
                                 width: min(280, w - 72), height: 46 * k,
                                 fill: Menu51.wood, fontSize: 16,
                                 textColor: Palette.gold)
        weapons.position = CGPoint(x: 0, y: top - 580 * k)
        weapons.zPosition = 4
        overlayNode.addChild(weapons)
        let version = makeLabel("Alpha 5.1 · 0.5.1 · Vankonig Studios", size: 13,
                                color: Palette.dimText, font: Fonts.demi)
        place(version, at: CGPoint(x: 0, y: bottom + 14))
        version.zPosition = 3
        overlayNode.addChild(version)

        sound.playMusic("menu")
    }

    // MARK: Piezas del menú 5.1

    /// Título con contorno: copias oscuras desplazadas + cara de color.
    private func a51TitleLabel(_ text: String, size: CGFloat,
                               color: SKColor, at point: CGPoint) {
        for offset in [CGPoint(x: 0, y: -3), CGPoint(x: 3, y: 0),
                       CGPoint(x: -3, y: 0), CGPoint(x: 0, y: 3),
                       CGPoint(x: 2, y: -2), CGPoint(x: -2, y: -2)] {
            let shadow = makeLabel(text, size: size, color: Menu51.outline)
            place(shadow, at: CGPoint(x: point.x + offset.x, y: point.y + offset.y))
            shadow.zPosition = 1
            overlayNode.addChild(shadow)
        }
        let label = makeLabel(text, size: size, color: color)
        place(label, at: point)
        label.zPosition = 2
        overlayNode.addChild(label)
    }

    /// Chip de modo (Luna/Co-op): icono + texto, estado por relleno.
    private func a51Chip(width: CGFloat, height: CGFloat, fill: SKColor,
                         icon: SKNode, text: String, textColor: SKColor,
                         active: Bool) -> SKNode {
        let node = SKNode()
        node.addChild(makePanel(width: width, height: height, fill: fill,
                                stroke: active ? Palette.gold : Palette.goldDark,
                                radius: height / 2, lineWidth: active ? 2.2 : 1.6))
        let label = makeLabel(text, size: 16, color: textColor, font: Fonts.demi)
        if label.frame.width > width - 58 && label.frame.width > 0 {
            label.fontSize *= (width - 58) / label.frame.width
        }
        let groupW = 26 + 8 + label.frame.width
        icon.position = CGPoint(x: -groupW / 2 + 13, y: 0)
        icon.zPosition = 1
        node.addChild(icon)
        place(label, at: CGPoint(x: -groupW / 2 + 34 + label.frame.width / 2, y: 0))
        label.zPosition = 1
        node.addChild(label)
        // Sin punto de estado: tapaba la última letra en SE. El estado
        // se lee en el relleno + borde dorado (y en Co-op, en el SÍ/NO).
        return node
    }

    private func a51SpriteIcon(_ name: String, size: CGFloat) -> SKNode {
        let node = SKNode()
        node.addChild(makeSprite(name, size: size))
        return node
    }

    private func a51Diamond(size: CGFloat, color: SKColor) -> SKShapeNode {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: size / 2))
        path.addLine(to: CGPoint(x: size / 2, y: 0))
        path.addLine(to: CGPoint(x: 0, y: -size / 2))
        path.addLine(to: CGPoint(x: -size / 2, y: 0))
        path.closeSubpath()
        let node = SKShapeNode(path: path)
        node.fillColor = color
        node.strokeColor = .clear
        return node
    }

    private func a51PlayTriangle(size: CGFloat, color: SKColor) -> SKShapeNode {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -size * 0.34, y: size * 0.5))
        path.addLine(to: CGPoint(x: size * 0.52, y: 0))
        path.addLine(to: CGPoint(x: -size * 0.34, y: -size * 0.5))
        path.closeSubpath()
        let node = SKShapeNode(path: path)
        node.fillColor = color
        node.strokeColor = .clear
        node.lineJoin = .round
        return node
    }

    private func a51StarPath(radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        for i in 0..<10 {
            let r = i % 2 == 0 ? radius : radius * 0.45
            let angle = CGFloat.pi / 2 + CGFloat(i) * CGFloat.pi / 5
            let point = CGPoint(x: cos(angle) * r, y: sin(angle) * r)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    /// Engranaje de ajustes/mejoras: dientes + aro + hueco central.
    private func a51GearIcon(size: CGFloat, color: SKColor, hole: SKColor) -> SKNode {
        let node = SKNode()
        for i in 0..<8 {
            let angle = CGFloat(i) * CGFloat.pi / 4
            let tooth = SKShapeNode(
                rectOf: CGSize(width: size * 0.22, height: size * 0.30),
                cornerRadius: size * 0.05)
            tooth.fillColor = color
            tooth.strokeColor = .clear
            tooth.position = CGPoint(x: sin(angle) * size * 0.36,
                                     y: cos(angle) * size * 0.36)
            tooth.zRotation = -angle
            node.addChild(tooth)
        }
        let ring = SKShapeNode(circleOfRadius: size * 0.38)
        ring.fillColor = color
        ring.strokeColor = .clear
        ring.zPosition = 0.1
        node.addChild(ring)
        let center = SKShapeNode(circleOfRadius: size * 0.17)
        center.fillColor = hole
        center.strokeColor = .clear
        center.zPosition = 0.2
        node.addChild(center)
        return node
    }

    private func a51TrophyIcon(size: CGFloat) -> SKNode {
        let node = SKNode()
        let s = size
        // Asas.
        for side: CGFloat in [-1, 1] {
            let handlePath = CGMutablePath()
            handlePath.addArc(center: CGPoint(x: side * s * 0.34, y: s * 0.18),
                              radius: s * 0.20,
                              startAngle: side > 0 ? -CGFloat.pi / 2 : CGFloat.pi / 2,
                              endAngle: side > 0 ? CGFloat.pi / 2 : 3 * CGFloat.pi / 2,
                              clockwise: side < 0)
            let handle = SKShapeNode(path: handlePath)
            handle.fillColor = .clear
            handle.strokeColor = Palette.gold
            handle.lineWidth = s * 0.11
            handle.lineCap = .round
            node.addChild(handle)
        }
        // Copa.
        let cupPath = CGMutablePath()
        cupPath.move(to: CGPoint(x: -s * 0.36, y: s * 0.48))
        cupPath.addLine(to: CGPoint(x: s * 0.36, y: s * 0.48))
        cupPath.addLine(to: CGPoint(x: s * 0.26, y: -s * 0.08))
        cupPath.addQuadCurve(to: CGPoint(x: -s * 0.26, y: -s * 0.08),
                             control: CGPoint(x: 0, y: -s * 0.30))
        cupPath.closeSubpath()
        let cup = SKShapeNode(path: cupPath)
        cup.fillColor = Palette.gold
        cup.strokeColor = Palette.goldDark
        cup.lineWidth = 1.2
        cup.zPosition = 0.1
        node.addChild(cup)
        let stem = SKShapeNode(rectOf: CGSize(width: s * 0.16, height: s * 0.24))
        stem.fillColor = Palette.goldDark
        stem.strokeColor = .clear
        stem.position = CGPoint(x: 0, y: -s * 0.28)
        node.addChild(stem)
        let base = SKShapeNode(rectOf: CGSize(width: s * 0.52, height: s * 0.13),
                               cornerRadius: s * 0.04)
        base.fillColor = Palette.gold
        base.strokeColor = .clear
        base.position = CGPoint(x: 0, y: -s * 0.45)
        node.addChild(base)
        return node
    }

    private func a51MoonIcon(size: CGFloat, color: SKColor, cut: SKColor) -> SKNode {
        let node = SKNode()
        let moon = SKShapeNode(circleOfRadius: size * 0.5)
        moon.fillColor = color
        moon.strokeColor = .clear
        node.addChild(moon)
        let bite = SKShapeNode(circleOfRadius: size * 0.42)
        bite.fillColor = cut
        bite.strokeColor = .clear
        bite.position = CGPoint(x: size * 0.28, y: size * 0.16)
        bite.zPosition = 0.1
        node.addChild(bite)
        return node
    }

    /// Dos siluetas: co-op 2P sin necesidad de texto largo.
    private func a51CoopIcon(size: CGFloat, front: SKColor, back: SKColor) -> SKNode {
        let node = SKNode()
        func person(color: SKColor, scale: CGFloat) -> SKNode {
            let p = SKNode()
            let head = SKShapeNode(circleOfRadius: size * 0.17 * scale)
            head.fillColor = color
            head.strokeColor = .clear
            head.position = CGPoint(x: 0, y: size * 0.20 * scale)
            p.addChild(head)
            let shouldersPath = CGMutablePath()
            shouldersPath.addArc(center: CGPoint(x: 0, y: -size * 0.30 * scale),
                                 radius: size * 0.30 * scale,
                                 startAngle: 0, endAngle: CGFloat.pi,
                                 clockwise: false)
            shouldersPath.closeSubpath()
            let shoulders = SKShapeNode(path: shouldersPath)
            shoulders.fillColor = color
            shoulders.strokeColor = .clear
            p.addChild(shoulders)
            return p
        }
        let backPerson = person(color: back, scale: 0.85)
        backPerson.position = CGPoint(x: -size * 0.24, y: size * 0.04)
        node.addChild(backPerson)
        let frontPerson = person(color: front, scale: 1)
        frontPerson.position = CGPoint(x: size * 0.20, y: -size * 0.02)
        frontPerson.zPosition = 0.1
        node.addChild(frontPerson)
        return node
    }

    /// Mapa plegado con ruta punteada y bandera roja: Niveles.
    private func a51MapIcon(size: CGFloat) -> SKNode {
        let node = SKNode()
        let w = size
        let h = size * 0.80
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -w / 2, y: h * 0.34))
        path.addLine(to: CGPoint(x: -w / 6, y: h / 2))
        path.addLine(to: CGPoint(x: w / 6, y: h * 0.34))
        path.addLine(to: CGPoint(x: w / 2, y: h / 2))
        path.addLine(to: CGPoint(x: w / 2, y: -h * 0.34))
        path.addLine(to: CGPoint(x: w / 6, y: -h / 2))
        path.addLine(to: CGPoint(x: -w / 6, y: -h * 0.34))
        path.addLine(to: CGPoint(x: -w / 2, y: -h / 2))
        path.closeSubpath()
        let map = SKShapeNode(path: path)
        map.fillColor = Menu51.parchment
        map.strokeColor = Menu51.parchmentDark
        map.lineWidth = 2
        map.lineJoin = .round
        node.addChild(map)
        for x in [-w / 6, w / 6] {
            let fold = SKSpriteNode(color: Menu51.parchmentDark.withAlphaComponent(0.7),
                                    size: CGSize(width: 2, height: h * 0.84))
            fold.position = CGPoint(x: x, y: 0)
            fold.zPosition = 0.1
            node.addChild(fold)
        }
        // Ruta punteada hacia la bandera.
        let route: [CGPoint] = [
            CGPoint(x: -w * 0.34, y: -h * 0.26),
            CGPoint(x: -w * 0.16, y: -h * 0.06),
            CGPoint(x: 0, y: -h * 0.18),
            CGPoint(x: w * 0.14, y: h * 0.02)
        ]
        for point in route {
            let dot = SKShapeNode(circleOfRadius: size * 0.045)
            dot.fillColor = Menu51.titleRed
            dot.strokeColor = .clear
            dot.position = point
            dot.zPosition = 0.2
            node.addChild(dot)
        }
        let pole = SKSpriteNode(color: Menu51.woodDark,
                                size: CGSize(width: 3, height: size * 0.42))
        pole.position = CGPoint(x: w * 0.22, y: h * 0.22)
        pole.zPosition = 0.3
        node.addChild(pole)
        let flagPath = CGMutablePath()
        flagPath.move(to: CGPoint(x: 0, y: 0))
        flagPath.addLine(to: CGPoint(x: size * 0.30, y: -size * 0.10))
        flagPath.addLine(to: CGPoint(x: 0, y: -size * 0.22))
        flagPath.closeSubpath()
        let flag = SKShapeNode(path: flagPath)
        flag.fillColor = Palette.red
        flag.strokeColor = .clear
        flag.position = CGPoint(x: w * 0.22 + 1.5, y: h * 0.22 + size * 0.21)
        flag.zPosition = 0.3
        node.addChild(flag)
        return node
    }

    /// Martillo cruzado con engranaje: Mejoras.
    private func a51HammerGearIcon(size: CGFloat) -> SKNode {
        let node = SKNode()
        let hammer = SKNode()
        let handle = SKShapeNode(
            rectOf: CGSize(width: size * 0.16, height: size * 0.78),
            cornerRadius: size * 0.06)
        handle.fillColor = Menu51.woodLight
        handle.strokeColor = Menu51.woodDark
        handle.lineWidth = 1.5
        handle.position = CGPoint(x: 0, y: -size * 0.08)
        hammer.addChild(handle)
        let head = SKShapeNode(
            rectOf: CGSize(width: size * 0.62, height: size * 0.26),
            cornerRadius: size * 0.06)
        head.fillColor = Menu51.steel
        head.strokeColor = Menu51.steelDark
        head.lineWidth = 1.5
        head.position = CGPoint(x: -size * 0.05, y: size * 0.34)
        head.zPosition = 0.1
        hammer.addChild(head)
        let claw = SKShapeNode(
            rectOf: CGSize(width: size * 0.20, height: size * 0.20),
            cornerRadius: size * 0.05)
        claw.fillColor = Menu51.steelDark
        claw.strokeColor = .clear
        claw.position = CGPoint(x: size * 0.30, y: size * 0.30)
        claw.zRotation = -0.5
        claw.zPosition = 0.1
        hammer.addChild(claw)
        hammer.zRotation = 0.62
        hammer.position = CGPoint(x: -size * 0.10, y: size * 0.04)
        node.addChild(hammer)
        let gear = a51GearIcon(size: size * 0.52, color: Palette.gold,
                               hole: Menu51.navy)
        gear.position = CGPoint(x: size * 0.26, y: -size * 0.26)
        gear.zPosition = 0.2
        node.addChild(gear)
        return node
    }

    /// Pergamino con estrella roja: Misiones.
    private func a51ScrollIcon(size: CGFloat) -> SKNode {
        let node = SKNode()
        let w = size * 0.82
        let h = size * 0.78
        let body = SKShapeNode(rectOf: CGSize(width: w, height: h),
                               cornerRadius: size * 0.06)
        body.fillColor = Menu51.parchment
        body.strokeColor = Menu51.parchmentDark
        body.lineWidth = 2
        node.addChild(body)
        for sy: CGFloat in [-1, 1] {
            let roll = SKShapeNode(
                rectOf: CGSize(width: w + size * 0.14, height: size * 0.17),
                cornerRadius: size * 0.085)
            roll.fillColor = Menu51.parchmentDark
            roll.strokeColor = Menu51.woodDark
            roll.lineWidth = 1.2
            roll.position = CGPoint(x: 0, y: sy * h / 2)
            roll.zPosition = 0.1
            node.addChild(roll)
        }
        let star = SKShapeNode(path: a51StarPath(radius: size * 0.24))
        star.fillColor = Palette.red
        star.strokeColor = Palette.darkRed
        star.lineWidth = 1.2
        star.lineJoin = .round
        star.zPosition = 0.2
        node.addChild(star)
        return node
    }
}
