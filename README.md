# Cluck or Die 🐔🌙

**Alpha 2 · 0.2.0** — horde survivor nocturno para iPhone, en Swift + SpriteKit
nativo, sin dependencias.

Eres el último pollo de la granja. La noche dura **10 minutos** y cada minuto
aprieta más: ratas en avalancha, zorros rápidos, murciélagos en zigzag y
mapaches tanque. Recoge maíz dorado, sube de nivel, arma tu corral… y a las
**8:30 llega El Chef**. Derróbalo y amanece; si el reloj pasa de 10:00
peleando, la pelea sigue hasta que uno caiga. Nadie pierde por un cronómetro.

## Novedades Alpha 2 (0.2.0)

- **Arte nuevo western oscuro** completo (45 texturas + icono): pollo pistolero,
  enemigos con animación de 2 frames, granja nocturna con granero, tractor,
  pozo, faroles y vallas.
- **Splash Vankonig Studios** e intro con **PRESS START**; fuentes pixel
  Press Start 2P y VT323 (SIL OFL 1.1, licencias en `CluckOrDie/Fonts/`).
- **Colisión con el entorno** por chunks: el granero, las vallas, los árboles
  y compañía ya bloquean de verdad.
- **4 armas de fuego** como habilidades: escopeta, rifle, minigun y lanzagranadas,
  además de las 6 armas de pollo de la Alpha 1.
- **Pajares destructibles** (incluido el dorado) que sueltan **pickups y buffs**:
  corazones, estrella, imán, escudo, chile, café, bomba, huevo dorado y cofres.
- **Dash** para esquivar, **estampidas** a las 2:30 y 6:00 y **luna de sangre**
  de 4:30 a 5:30. 12 sonidos sintetizados nuevos.

## Cómo se juega

- **Joystick flotante**: arrastra el dedo donde quieras; el pollo ataca solo.
- Al subir de nivel el juego pausa y eliges **1 de 3 cartas**.
- Botón de pausa arriba a la derecha. Si la app pasa a segundo plano, pausa sola.

### Las 6 armas (niveles 1–5)

1. **Picotazo Relámpago** — la inicial: pica a los más cercanos sin descansar.
2. **Huevos Explosivos** — explotan en área y rebotan de enemigo en enemigo.
3. **Plumas Boomerang** — atraviesan la manada… y regresan cortando otra vez.
4. **Cacareo Sónico** — ¡CO-CO-RO-CÓ! Onda que daña y empuja a todos.
5. **Pollitos Valientes** — aliados que orbitan contigo y disparan maíz.
6. **Tornado de Plumas** — deambula a tu alrededor, daña continuo y succiona.

### Las 5 pasivas (niveles 1–5)

Patas Ligeras (velocidad) · Corazón de Gallina (vida máxima + curación) ·
Imán de Maíz · Cáscara Dura (armadura) · Trébol del Corral (críticos x2 y
más corazones que curan).

Extras: enemigos élite dorados, oleadas con aviso (nubes de murciélagos,
avalancha de ratas), El Chef con embestida telegrafiada y ratas de cocina,
récords guardados (tiempo, derrotados, victorias, puntos) y sonidos
sintetizados 100 % por código.

## Estructura

```
project.yml                       XcodeGen (iOS 16, solo iPhone, portrait)
.github/workflows/build-ipa.yml   CI: IPA sin firmar + ci-output/
AssetsBase64/*.png.b64            Arte en base64 (se decodifica en CI)
CluckOrDie/
  CluckOrDieApp.swift             SwiftUI App + SKView
  GameScene.swift                 Todo el juego (balance en enum Balance)
  SoundEngine.swift               Sonidos sintetizados (WAV en memoria)
  Fonts/                          Press Start 2P + VT323 (OFL 1.1)
  Assets.xcassets/                45 texturas western + icono (Alpha 2)
```

La escena se diseña en **puntos reales** con `.resizeFill`: en cualquier
iPhone los personajes miden lo mismo y solo cambia cuánto campo se ve. El
mundo es infinito (tiles de hierba recolocados bajo la cámara, props
reciclados en anillo) y hay límites duros de entidades para que el minuto 9
siga fluido.

## Build (GitHub Actions, sin Mac)

Al pushear a `main` (o con *Run workflow*), el workflow decodifica el arte,
genera el proyecto con XcodeGen, compila en Release para `iphoneos` sin
firma y empaqueta el IPA. Además del artifact, deja el resultado commiteado
en **`ci-output/`**:

- **Éxito** — `ci-output/build-status.txt` (run, URL, SHA, tamaño, sha256,
  nº de trozos) y el IPA en base64 partido en trozos de ~180 KB:
  `ci-output/ipa-chunk-000.b64`, `-001`, … Para reconstruirlo:

  ```bash
  cat ci-output/ipa-chunk-*.b64 | base64 -d > CluckOrDie.ipa      # Linux
  cat ci-output/ipa-chunk-*.b64 | base64 -D -o CluckOrDie.ipa     # macOS
  ```

- **Fallo** — `ci-output/build-status.txt` y `ci-output/error-log.txt` con
  las últimas ~300 líneas de XcodeGen/xcodebuild, y el job termina en rojo.

El push de `ci-output/` no re-dispara el workflow (`paths-ignore` + `[skip ci]`).

El IPA va **sin firmar**: se sideload-ea con AltStore/SideStore o similar.
Bundle: `com.vankonig.cluckordie`.
