# Cluck or Die 🐔🌙

**Alpha 5.2 · 0.5.2 (build 10)** — horde survivor nocturno para iPhone, en Swift + SpriteKit
nativo, sin dependencias.

11 defensores humanoides de 2 patas (pollo, vaca, caballo, cerdo, cabra,
perro pastor, sapo, oveja, nutria, pingüino y Caona secreta de blanco, sin
mascotas y **sin ataque especial**: solo joystick y armas automáticas).
Solo **algunos** enemigos llevan arma (rombo rojo = tirador; la mayoría
pelea cuerpo a cuerpo): zorro con rifle, rata con honda, mapache con
bomba, Chef/Carnicero con cuchillo, cuervo y sombra a distancia, todo
telegrafiado y esquivable. Los tiradores mantienen distancia razonable,
retroceden mucho más lento que el jugador, tienen presupuesto de huida
y pausa al disparar/recargar: persiguiéndolos siempre se les alcanza.
Caps de tiradores vivos por nivel/minuto/co-op/Luna Roja. La partida dura **30 minutos**:
evento cada 5:00, mini-jefe con cofre a las 10:00 y 20:00 y jefe final a
las **30:00**. **Luna Roja**: más dura, más monedas y un secreto a las
15:00. **Vibración suave** al recibir daño, abrir cofre y evolucionar,
con ajuste **VIBRACIÓN: SÍ/NO** en Ajustes (apaga toda vibración).

## Alpha 5.2: alineamiento y recetas

Todo el texto va **centrado ópticamente por tinta** y contenido en su
columna/panel (cartas de nivel/cofre, menús, HUD, pausa, recetario,
diario, resultados, splash/intro), con wrap/shrink en SE, Dynamic
Island y Pro Max: nada tapa la descripción ni se corta (el caso
Escopeta de Maíz → CAÑÓN DE MAZORCA). Cartas con **menos texto** y
botón explícito **📖 Ver receta** en cada carta con receta y **📖 Ver
recetas** en pausa; el recetario abre en la receta tocada y volver no
pierde la corrida ni las cartas. Smoke `CLUCK_LAYOUT52_ok` +
`CLUCK_RANGED52_ok`, check local `tools/check-layout52.sh`, previews
mock en `previews/alpha52-*.png`.

## Niveles 1-7 (Alpha 5.1)

Cadena que se desbloquea **jugando** (menú NIVELES, 7 tarjetas): cada
nivel tiene arte/props con colisión, enemigos propios, eventos con nombre
cada 5:00, clima, música y sonidos propios, legendaria y jefe final a las
**30:00** cuya derrota gana la noche y abre el siguiente.

1. **La Granja** — desde el inicio. Jefe: El Chef.
2. **El Maizal** — sobrevive 10:00 o gana en La Granja. Jefe: El Chef.
3. **La Carnicería** — sobrevive 15:00 o gana en El Maizal. Jefe: El Carnicero.
4. **La Ceiba** — derrota a El Carnicero. Jefe: El Quebrantador.
5. **Cementerio de la Granja** — derrota a El Quebrantador. Tumbas que
   despiertan, espíritus, ratas fantasma. Jefa: La Llorona.
6. **Río de Borikén** — derrota a La Llorona. Corriente que empuja,
   puentes, cangrejos y peces voladores. Jefe: El Caimán de Borikén.
7. **Cocina del Chef** — derrota a El Caimán. Estufas, ollas y cocineros
   armados. Jefe: El Chef potenciado en su cocina.

Sin mascotas ni compañeros. Código en `CluckOrDie/Levels.swift`, arte en
`tools/make_level_art.py`, preview en `previews/niveles-1-7-preview.png`,
check local `tools/check-levels.sh` y marcador de smoke `CLUCK_LEVELS_ok`.

## Sistemas 5.1

- **Recetario visual ⚔ ARMAS** (`CluckOrDie/Systems51.swift`): iconos
  grandes y poco texto en menú principal, pausa (📖 RECETAS), cartas
  (botón 📖 + tira [ingrediente]+[ingrediente]→[resultado] en la carta)
  y Mejoras/Misiones. Pestañas Evoluciones / Combos / Diario; lo que
  ya tienes brilla ✓, lo que falta se apaga ✗, y las recetas con un
  ingrediente en mano suben arriba con pista.
- **Evoluciones visuales**: al evolucionar cambian icono HUD/carta,
  arma en las alas, insignia sobre el jugador y textura/tinte/tamaño
  del proyectil (las 27 armas, incluidas las de la Nutria y el Pingüino).
- **Élites con nombre**: placa ♛ con nombre propio y rasgo real
  (VELOZ/BLINDADO/FURIOSO/DORADO), recompensa en monedas al caer.
- **8 legendarias combinadas**: 2 armas evolucionadas en la misma
  noche desbloquean el combo para siempre (se equipa en el recetario;
  pega solo si esa noche tienes las dos evoluciones).
- **Diario de enemigos**: 23 entradas con foto, vistos/caídos, consejo
  corto y colección de nombres de élites. Sin mascotas ni final secreto.
- **Vibración suave**: daño (P1/contacto/P2), cofre y evolución con
  impacto ligero; ajuste **VIBRACIÓN: SÍ/NO** en Ajustes que apaga toda
  vibración y se guarda. Smoke `CLUCK_HAPTIC_ok`, check local
  `tools/check-haptics.sh`.
- Smoke: `CLUCK_SYS51_ok` en simulador (obligatorio en CI) y chequeo
  local `tools/check-systems51.sh`. Previews en `previews/recetario-*.png`
  y `previews/diario-enemigos-preview.png`.
- **Nutria, Guardiana del río** (10ª defensora, humanoide de 2 patas,
  sin mascota y **sin ataque especial**): vida 110, vel 246, se
  desbloquea derrotando 2.700 enemigos. **Cañón de Agua** inicial
  (cono que empapa, frena y aparta; evoluciona a **RÍO BRAVO** con
  Corazón N2) y **Lanza de Pesca** segunda exclusiva (atraviesa la
  fila; evoluciona a **LANZA DEL CAIMÁN** con Trébol N2). Ambas
  evolucionadas desbloquean la legendaria **CORRIENTE DE LA
  GUARDIANA**. Selección 3×4 con la Nutria centrada en la última
  fila, co-op P1/P2 como el resto, skin Guardiana de Luna (200).
  Arte `tools/make_nutria_art.py`, preview
  `previews/nutria-select-preview.png`, smoke `CLUCK_NUTRIA_ok`.
- **Pingüino, El errante del hielo** (11º defensor, humanoide de
  2 patas con bufanda roja y gafas de latón, sin mascota y sin ataque
  especial): vida 110, vel 232, armadura 1, se desbloquea
  sobreviviendo 25:00. **Cañón de Hielo** inicial en las aletas
  (esquirlas que perforan y frenan; evoluciona a **GLACIAR ERRANTE**
  con Cáscara N2 y congela un instante) y **Lanzabolas de Nieve**
  segunda exclusiva (salva que salpica, aparta y frena; evoluciona a
  **VENTISCA DEL CORRAL** con Imán N2 y deja zona de nieve). Ambas
  evolucionadas desbloquean la legendaria **VENTISCA GLACIAL**.
  Caminar 1-12 con patas y aletas alternando, retrato en medallón,
  selección y co-op P1/P2 como el resto, skin Glaciar Errante (200).
  Arte `tools/make_pinguino_art.py`, preview
  `previews/pinguino-preview.png`, check
  `tools/check-pinguino-alpha51.py`, smoke `CLUCK_PINGUINO_ok`.
- **Caona con vestimenta blanca** como antes (top + falda blancos con
  dorado, likeness establecida): sprites 1–14 con piernas/manos,
  retrato de selección e intro actualizados; el Diario es de enemigos
  y no aplica. Sin especial ni mascota, sin cambios de código. Arte
  `art-alpha51/caona-blanca/`, preview
  `previews/caona-blanca-alpha51-preview.png`.

## Novedades Alpha 4 (0.4.0)

- Roster híbrido granja + Caona secreta, selección P1/P2, co-op local 2P
  mismo iPhone con revive y desbloqueos jugando. Sin botón de ataque
  especial: solo joystick y armas automáticas.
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
  manada en media luna. Topes de especiales enemigos y todo esquivable andando.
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
5. **Pollitos Valientes** — arma orbital: pollitos que orbitan contigo y disparan maíz (no recogen, no son mascotas).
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
