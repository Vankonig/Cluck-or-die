import SwiftUI
import SpriteKit
import UIKit

// Cluck or Die — Alpha 2.1 (0.2.1)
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
        skView.ignoresSiblingOrder = false
        skView.isMultipleTouchEnabled = true   // joystick con un dedo, dash con el otro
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
    }

    private func presentGameIfNeeded() {
        if didPresentScene { return }
        guard let skView = view as? SKView else { return }
        let bounds = skView.bounds.size
        if bounds.width < 100 || bounds.height < 100 { return }
        didPresentScene = true
        let scene = GameScene(size: bounds)
        scene.scaleMode = .resizeFill
        skView.presentScene(scene)
    }
}
