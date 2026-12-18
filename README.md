# Cluck or Die 🐔🌙

**Alpha 4 · 0.4.0** — horde survivor nocturno para iPhone, en Swift + SpriteKit
nativo, sin dependencias.

La granja entera se defiende: pollo, vaca y caballo humanoides, y una guardiana secreta con Kukú. La noche dura **10 minutos** y cada minuto
aprieta más: ratas en avalancha, zorros rápidos, murciélagos en zigzag y
mapaches tanque. Recoge maíz dorado, sube de nivel, arma tu corral… y a las
**8:30 llega El Chef**. Derróbalo y amanece; si el reloj pasa de 10:00
peleando, la pelea sigue hasta que uno caiga. Nadie pierde por un cronómetro.

## Novedades Alpha 4 (0.4.0)

- Roster híbrido granja + Caona secreta, selección P1/P2, co-op local 2P
  mismo iPhone con revive, especiales por personaje y desbloqueos jugando.
- Armas exclusivas + compartidas, 6 armas nuevas, evoluciones, enemigos
  humanoides y ranged telegrafiados, brújula y eventos de granja.
- Personajes/enemigos más pequeños, ciclos 1-6 caminar, 7 idle, 8 ataque.
- Balance y smoke: `tools/balance-alpha4.md`, marcadores `CLUCK_A4_ok`.

## Novedades Alpha 3.1 (0.3.1)

- **Debuff de las 10 armas y rangos reales** (`tools/balance-alpha31.md`):
  nada muere fuera de pantalla. Escopeta casi encima (122-160, con falloff),
  minigun media con dispersión (225-272), rifle el único largo (405-465)
  pero lento, lanzahuevos con punto ciego de 165. Pajares 45/85, mini-jefes
  1.900/4.300/6.400 y El Chef 13.800 (más pelea que los 24.000 de antes,
  porque el DPS cayó a la mitad).
- **Comportamientos**: zorro que salta telegrafiado, murciélago que pica en
  recta, mapache con placa frontal que se flanquea y se rompe, ratas en
  manada en media luna. Topes de especiales y todo esquivable andando.
- **Otra mano x2** por corrida (niveles y cofres), **flechas de borde** para
  jefes y cofres, y **modo Luna de Sangre** entero: spawn x1,28, más aguante
  y daño, menos cura, maíz x1,20, puntos x2,5 y récord aparte.
- **Intro nueva** (pollo en el pajar, luna gigante) sin velos de borde duro,
  selector de modo y récord del modo en píldora.

## Novedades Alpha 3 (0.3.0)

- **Rebalanceo de verdad** (`tools/balance-alpha3.md`): en 2.2 los élites
  soltaban ~95 cofres por corrida y el DPS borraba la pantalla. Ahora el
  contacto escala con la horda (+18 % por atacante extra), el área baja, las
  guns suben, tope de 85 enemigos, corazones más raros y El Chef pasa de
  7.200 a 24.000 HP (~60 s de pelea, con enojo al 35 %).
- **3 mini-jefes, 3 cofres** (los únicos del juego): Zorro Alfa 3:15
  (embistida telegrafiada), Mapache Blindado 5:40 (blindado, se enoja y
  pisotea) y Murciélago Mayor 7:35 (picado y adds). Uno a la vez: si queda
  uno en pie, el siguiente —y El Chef— esperan a que caiga.
- **Slots 4 armas + 4 pasivas**, visibles en el HUD; las cartas los respetan.
- **Sin dash** (se esquiva andando, pollo a 228 pt/s), estampidas 2:30 y
  6:30, luna de sangre sin maíz doble, y rendimiento: atlas en runtime,
  capas Z fijas, topes de nodos, colas de spawn y calidad adaptativa.
- Resultados con nivel, kills, mini-jefes y cuándo cayó El Chef, para
  recalibrar con partidas reales.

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
- **Dash** para esquivar (quitado en Alpha 3), **estampidas** y **luna de
  sangre** de 4:30 a 5:30. 12 sonidos sintetizados nuevos.

## Cómo se juega

- **Joystick flotante**: arrastra el dedo donde quieras; el pollo ataca solo.
- Al subir de nivel el juego pausa y eliges **1 de 3 cartas** (4 armas +
  4 pasivas como máximo; los cofres solo los dejan los mini-jefes).
- Botón de pausa arriba a la derecha. Si la app pasa a segundo plano, pausa sola.

### Las armas de pollo (niveles 1–5; más las 4 guns, 4 slots en total)

1. **Picotazo Relámpago** — la inicial: pica a los más cercanos sin descansar.
2. **Huevos Explosivos** — explotan en área y rebotan de enemigo en enemigo.
3. **Plumas Boomerang** — atraviesan la manada… y regresan cortando otra vez.
4. **Cacareo Sónico** — ¡CO-CO-RO-CÓ! Onda que daña y empuja a todos.
5. **Pollitos Valientes** — aliados que orbitan contigo y disparan maíz.
6. **Tornado de Plumas** — deambula a tu alrededor, daña continuo y succiona.

### Las 5 pasivas (niveles 1–5; 4 slots)

Patas Ligeras (velocidad) · Corazón de Gallina (vida máxima + curación) ·
Imán de Maíz · Cáscara Dura (armadura) · Trébol del Corral (críticos x2 y
más corazones que curan).

Extras: enemigos élite dorados (maíz grande y corazón, sin cofre), nubes de
murciélagos a las 2:00 y 7:00, El Chef con embestida telegrafiada, ratas de
cocina sin XP y enojo al 35 %,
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
