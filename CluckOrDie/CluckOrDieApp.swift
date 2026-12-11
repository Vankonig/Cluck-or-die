import SwiftUI
import SpriteKit
import UIKit

// Cluck or Die — Alpha 3 (0.3.0)
// Horde survivor nocturno: eres el último pollo de la granja.
//
// La app es SwiftUI, pero la vista del juego se monta una sola vez con un
// UIViewControllerRepresentable + SKView clásico. Es el camino más simple y
// robusto: la escena se crea una vez, no se recrea con re-renders de SwiftUI,
// y no dependemos de los detalles de SpriteView.

@main
struct CluckOrDieApp: App {
    var body: some Scene {
        WindowGroup {
            GameContainerView()
                .ignoresSafeArea()
                .statusBarHidden(true)
        }
    }
}

struct GameContainerView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> GameViewController {
        return GameViewController()
    }

    func updateUIViewController(_ uiViewController: GameViewController, context: Context) {
        // Nada que actualizar: el juego se maneja solo dentro de SpriteKit.
    }
}

final class GameViewController: UIViewController {

    private var didPresentScene = false
    private weak var gameScene: GameScene?

    override func loadView() {
        // OJO (crash de Alpha 2): un SKView sin frame nace con bounds CERO, y
        // con .resizeFill SpriteKit encoge la escena a 0x0 al presentarla.
        // El splash calculaba min(240, 0 - 90) = -90 y SKSpriteNode lanzaba
        // NSInvalidArgumentException 'Invalid size specified: {-90, 3}':
        // la app se cerraba al instante. La vista nace ya con tamaño real y
        // la escena solo se presenta cuando hay bounds de verdad.
        view = SKView(frame: UIScreen.main.bounds)
    }

    override var prefersStatusBarHidden: Bool {
        return true
    }

    override var prefersHomeIndicatorAutoHidden: Bool {
        return true
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .portrait
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.05, green: 0.07, blue: 0.14, alpha: 1.0)
        guard let skView = view as? SKView else { return }
        // Alpha 2.2, rendimiento: con ignoresSiblingOrder en false SpriteKit
        // respeta el orden de inserción y NO puede agrupar sprites de la
        // misma textura en lotes; cada sombra, maíz y bala era su propio draw
        // call. Auditadas todas las zPosition (suelo -100, botín 5-8,
        // profundidad del campo 14-46, proyectiles 58-70, efectos 60-84,
        // tinte 500, joystick 900, HUD 1000, pantallas 2000; y en Alpha 3
        // sombras 12 / halos 47 / barras 48 en capas fijas): manda
        // la Z, no el orden de los hermanos.
        skView.ignoresSiblingOrder = true
        skView.preferredFramesPerSecond = 60
        skView.isMultipleTouchEnabled = true   // joystick con un dedo, pausa con el otro
        skView.allowsTransparency = false
        skView.isOpaque = true
        skView.shouldCullNonVisibleNodes = true

        // La escena se diseña en PUNTOS reales de la pantalla y usa
        // .resizeFill: así en cualquier iPhone se ve la misma escala de
        // personajes (un pollo de 60 pt es 60 pt en un mini y en un Max),
        // solo cambia cuánto campo se ve alrededor. La escena recoloca el
        // HUD y los menús en didChangeSize, respetando las safe areas.
        presentGameIfNeeded()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        presentGameIfNeeded()
        gameScene?.applySafeAreaInsets(effectiveSafeAreaInsets())   // idempotente
    }

    // Alpha 3, el reloj bajo la Dynamic Island: la escena se presenta en
    // viewDidLoad, ANTES de que la vista esté en una ventana, así que su
    // safeAreaInsets valía cero y nada remaquetaba cuando el de verdad
    // (~59 pt de isla, ~47 de notch) aparecía. Ahora el controlador avisa
    // en cuanto cambia, y mira también la ventana por si el
    // .ignoresSafeArea() de SwiftUI deja los insets de la vista a cero.
    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        gameScene?.applySafeAreaInsets(effectiveSafeAreaInsets())
    }

    private func effectiveSafeAreaInsets() -> UIEdgeInsets {
        let v = view.safeAreaInsets
        let w = view.window?.safeAreaInsets ?? .zero
        return UIEdgeInsets(top: max(v.top, w.top), left: max(v.left, w.left),
                            bottom: max(v.bottom, w.bottom),
                            right: max(v.right, w.right))
    }

    private func presentGameIfNeeded() {
        if didPresentScene { return }
        guard let skView = view as? SKView else { return }
        let bounds = skView.bounds.size
        if bounds.width < 100 || bounds.height < 100 { return }
        didPresentScene = true
        let scene = GameScene(size: bounds)
        scene.scaleMode = .resizeFill
        gameScene = scene
        skView.presentScene(scene)
        // Y si la ventana ya existía, insets reales desde el primer frame.
        scene.applySafeAreaInsets(effectiveSafeAreaInsets())
    }
}
