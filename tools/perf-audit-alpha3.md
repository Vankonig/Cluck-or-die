# Cluck or Die — Auditoría de rendimiento para Alpha 3

Fecha: 2026-12-11. Código auditado: `GameScene.swift` (5.364 líneas, Alpha 2.2),
`SoundEngine.swift`, `CluckOrDieApp.swift`, `tools/smoke-test.sh`, assets y
`ci-retrieval-alpha22/cluck-perf.txt`. **No se editó código Swift.** Las líneas
son las de Alpha 2.2; si otro agente ya movió código, buscar por nombre de función.

Referencia de cálculo: iPhone con Dynamic Island tipo 393×852 pt @3x
(1.179×2.556 px ≈ 3,0 Mpx; pantalla = 334.836 pt²), horda tardía de 95-110
enemigos. Los draw calls son **estimaciones razonadas**, no medidas: SpriteKit
no expone el contador por API pública (`showsDrawCount` solo lo pinta).

## 0. Resumen ejecutivo

Alpha 2.2 arregló las causas obvias, pero dejó intacta la estructura que impide
el batching y una cantidad de nodos muy alta para SpriteKit:

- **~1.000-1.300 nodos recursivos** en horda tardía (el smoke solo contaba 284-316
  hijos directos de `worldNode`): 110 enemigos × 5 nodos = 550, **96 props
  cargados × 3 = 288** (medido en CI: `props=96`), 40 tiles de suelo, hasta
  ~190 maíces, 90 FX, 38 etiquetas de daño, HUD con ~25 `SKShapeNode`.
  SpriteKit recorre, hace culling y ordena por Z ese árbol **cada frame**.
- **El batching de la capa de campo es casi nulo** (§1.1): 16 texturas sueltas de
  enemigo + ~10 de props, entrelazadas con sombras y barras de vida en ~38
  bandas de Z. Estimación: **280-420 draw calls/frame** en horda tardía.
- El `update` medido en simulador (6,7-7,2 ms de media, picos 41-68 ms de update,
  frames de 50-74 ms) ya consume ~40 % del presupuesto de 16,7 ms **antes** de
  acciones SKAction, ordenación y render. En el iPhone el CPU es más rápido que
  el runner, pero la pantalla @3x y el árbol de nodos son los mismos.
- El lag que se *siente* probablemente son los picos: explosiones que crean
  15-25 etiquetas de daño en un frame, oleadas de 23-35 enemigos en un frame,
  5-9 chunks generados al cruzar una frontera, y el goteo constante de
  re-rasterizaciones de `SKLabelNode`.

Orden de trabajo recomendado (impacto/riesgo): **(1)** aplanar sombras/barras/
halos a capas Z fijas + recortar chunks cargados + números de daño con
presupuesto; **(2)** atlas de campo (la gran palanca de draw calls, con flag de
vuelta atrás); **(3)** CPU de colisión/steering; **(4)** repartir spawns y
chunks entre frames; **(5)** calidad adaptativa como red de seguridad.
Y medición A/B en el mismo CI (§2) para no volar a ciegas otra vez.

---

## 1. Sospechosos ordenados por impacto probable en iPhone real

### 1.1 🔴 Batching roto en la capa de campo: texturas sueltas × bandas de Z × hijos entrelazados

**Evidencia.**

- No hay atlas: 58+ `.imageset` sueltos en `Assets.xcassets`, sin `.spriteatlas`
  ni `SKTextureAtlas` en el código; `tex()` (L785) hace `SKTexture(imageNamed:)`
  por imagen. Cada frame de animación es una textura GPU distinta:
  rata/zorro/murciélago/mapache × 4 = **16 texturas de enemigo**, más chef×4,
  pollo×4, pollito×4 y ~11 de props.
- `depthZ(forY:)` (L4054-4056): `30 + clamp((playerY − y) * 0.022, −16, 16)`,
  cuantizada a 0,5 en L2762 (enemigos) y L4488 (props). 0,5 de Z = **22,7 pt de
  Y** → en 852 pt de pantalla hay **~38 bandas de Z vivas** (65 valores posibles,
  14…46). Ya está cuantizada; el problema no es "Z único por entidad", es que
  38 bandas siguen siendo demasiadas y encima cada entidad mete hijos en bandas
  ajenas.
- Hijos con Z relativa (la Z efectiva en SpriteKit es la suma con la del padre):
  sombra −2 (L946), aura de élite −1 (L2636), cuerpo 0, corona +3 (L2629),
  barra de vida +4/+5 (L2648/2654); props: sombra −2, halo de farol **+2**
  (L4334), halo dorado −1. Resultado: la sombra de un enemigo se dibuja en la
  banda de los cuerpos que están ~91 pt más al norte, su barra de vida en la de
  los que están ~182-227 pt más al sur, y el halo del farol parte la secuencia
  de cuerpos. **Aunque todos los cuerpos compartieran textura, sombras/barras/
  halos entrelazados romperían el lote cada pocas entidades.** Y no la comparten:
  en una banda típica hay 2-4 enemigos de especies y frames aleatorios.
- `ignoresSiblingOrder = true` (App L72) solo permite reordenar dentro de la
  misma Z efectiva; no puede violar el orden de Z. Por eso Alpha 2.2 ganó menos
  de lo esperado: agrupó suelo (Z −100), maíz (Z 6) y poco más.
- Extra: la Z es **relativa al jugador**, así que corriendo en vertical a
  215 pt/s todas las entidades cambian de banda ~9 veces/s → la ordenación de
  la escena se invalida constantemente aunque la horda no se mueva respecto a sí.

**Draw calls estimados, horda tardía (visible en pantalla):**

| Capa | Hoy | Tras el arreglo |
|---|---|---|
| Suelo (18 tiles visibles, misma textura/Z) | 1 | 1 |
| Maíz (~190, Z 6, 1 textura; el dorado tiñe) | 1-3 | 1-2 |
| Sombras (~100, repartidas en ~35 bandas) | ~30-38 | **1** |
| Cuerpos enemigos+props+pollo (~100 visibles, 27 texturas) | **~90-110** | **1-5** (atlas) |
| Barras de vida (~60 visibles × 2, en bandas ajenas) | ~30-60 | **2** |
| Halos/auras/glows aditivos sueltos | ~8-15 | 2-3 |
| Proyectiles (Z 58-70, pocas texturas) | ~6-10 | 6-10 |
| FX: humo/plumas/anillos/casquillos (Z 60-84) | ~10-25 | ~8-15 |
| Números de daño (cada etiqueta = su textura) | **24-38** | 8-14 |
| Niebla + luciérnagas + tinte fullscreen | 3 | 3 |
| HUD: ~25 SKShapeNode + etiquetas + sprites | **~45-60** | ~30-40 |
| **Total** | **~280-420** | **~75-120** |

**Parche conceptual, en dos pasos independientes:**

*Paso A (barato, sin riesgo visual — hacerlo sí o sí): capas fijas por Z compensada.*
No hay que reestructurar la jerarquía: cuando una entidad cambia de banda,
ajustar la Z de sus hijos para que la efectiva sea fija.

```swift
// Enemy gana: var shadowNode: SKSpriteNode?  (y Prop igual)
// En updateEnemies, donde hoy se asigna z (L2762-2763), solo si cambió:
enemy.node.zPosition = z
enemy.shadowNode?.zPosition = 12 - z      // todas las sombras: Z efectiva 12
enemy.hpBack?.zPosition  = 48 - z         // barras sobre el campo (14...46)
enemy.hpFill?.zPosition  = 48.5 - z
// Props (L4488-4489): sombra 12 - z; halo de farol/dorado 49 - z (luz sobre
// el campo, bajo proyectiles 58+); aura de élite 49 - z también.
```

Esto además *corrige* el dibujo: hoy una sombra puede pintarse encima del cuerpo
de un enemigo del norte y una barra de vida quedar tapada por un granero del sur.
La corona de élite (etiqueta ★) puede quedarse: son 2-4.

*Paso B (la palanca grande): un atlas de campo.* Con las capas aplanadas, los
cuerpos quedan como secuencia contigua en orden de Z; si comparten página de
textura, SpriteKit los puede dibujar en 1-pocos lotes **sin tocar la
cuantización de Z ni el orden visual** (el orden de vértices dentro del lote
respeta la Z). Cuantizar más grueso (p. ej. Z de 2,0 = bandas de 91 pt) NO es
la solución: sin atlas sigue habiendo ~27 texturas por banda, y con sprites de
76-92 pt los errores de solape se verían.

Cómo hacerlo en este proyecto sin pelear con el pipeline de CI (el workflow
decodifica `AssetsBase64` a `.imageset` sueltos y editar el workflow exige a
William): **atlas generado en runtime, solo Swift**, en `preloadTextures()`:

- Empaquetar por estanterías (shelf packing, ordenado por alto) los ~40 sprites
  de campo (rat/fox/bat/raccoon/chef/chicken/chick ×4 + barn, tree, rock,
  fence_h/v, lantern, well, tractor, hay×3 + las 4 guns y `star`, que viven
  como hijos del pollo en plena capa de campo). Medido sobre los PNG reales:
  3,2 Mpx; con 16 px de padding cabe en **4096×1408** (o 2048×2304).
  Memoria ≈ 23 MB + mipmaps ≈ 30 MB; a cambio se pueden soltar las texturas
  sueltas de campo de la caché.
- Dibujar cada `UIImage(named:)` en un `UIGraphicsImageRenderer` con
  `scale = 1`, padding 16 px y **extrusión de bordes** (repetir el píxel del
  borde unos px) para que los mipmaps no sangren al vecino; crear
  `SKTexture(rect:in:)` por sprite (ojo: rect normalizado con origen abajo a la
  izquierda) y guardarlas en `textureCache` con el mismo nombre. `tex()`,
  `animFrames()`, `makeAspectSprite()` (usa `texture.size()`, que en una
  subtextura devuelve el tamaño del rect) no cambian.
- `filteringMode = .nearest` y `usesMipmaps = true` en la página, como hoy.
  Fuera del atlas: `ground` (ya es 1 lote), intro/splash, FX generadas, y los
  items de capas propias (corn/heart/bullet/egg/feather/grenade/pickups) pueden
  quedarse sueltos o ir a un segundo atlas pequeño; no es donde duele.
- **Flag de vuelta atrás** `static let useFieldAtlas = true` y, si algo falla al
  construir (imagen ausente, etc.), caer en silencio a las texturas sueltas.
  El smoke debe imprimir `CLUCK_ATLAS ok sprites=45 size=4096x1408` y fallar el
  *informe* (no el build) si falta algún rect. Riesgo principal: un rect mal
  calculado se ve como arte cortado — por eso el A/B del §2 y que William lo
  vea en la primera build es suficiente red; no es un riesgo de crash.

Si el equipo no quiere el atlas en Alpha 3, el Paso A + §1.2-1.4 ya debería
notarse, pero hay que decirlo claro: **sin atlas, los ~100 cuerpos seguirán
siendo ~100 draw calls** y el techo de mejora es mucho más bajo.

### 1.2 🔴 Demasiados nodos vivos: 25 chunks cargados para una pantalla

`updateChunks()` (L4163-4186) carga ±2 chunks en ambos ejes = **25 chunks de
560 pt = 2.800×2.800 pt** para una vista de 393×852. CI lo confirma: `props=96`
(~3,8/chunk), de los que se ven ~8-12. Cada prop son 3 nodos (nodo+sombra+sprite,
+halo a veces) ≈ **288 nodos**, y `updateEnvironment` (L4483) recorre los 96
cada frame (con early-continue por distancia, pero recorre). `shouldCullNonVisibleNodes`
evita dibujarlos, no recorrerlos ni ordenarlos.

Parche: calcular los chunks que intersectan el rect de vista + margen, en vez
de ±2 fijos. Margen necesario: el arte más alto es el granero (305 pt, anchor
abajo: su centro puede estar ~305 pt bajo el borde inferior y aún asomar) y el
árbol (230). Con margen asimétrico (x: 200, arriba: 120, abajo: 340) salen
**3 columnas × 3-4 filas = 9-12 chunks (~40 props, ~120 nodos)** y los cruces
de frontera generan 3-4 chunks en vez de 5-9 (§1.6). Cuidado: la colisión y el
spawn miran hasta ~340 pt (§1.4) y `spawnPosition` prueba puntos hasta
`halfH + 130`; el margen de carga debe cubrir eso o un enemigo puede nacer
donde aún no hay props cargados y quedar dentro de un granero al cargarse
(hoy con ±2 no pasa). Margen seguro y simple: vista + 420 pt en todo → sigue
siendo 3×4 = 12 chunks en el peor caso. Verificar que `nearestHay(range: 580)`
y `damageHayInRadius` no echan de menos pajares: 580 > medio ancho (196)+420,
así que en X un pajar a 580 podría no estar cargado… hoy tampoco está
garantizado en el borde del chunk ±2 si el jugador está en la frontera
(1.120 pt de cobertura mínima, eso sí cubre). Si se quiere exactitud, margen
600: 3-4 × 4 = 12-16 chunks, aún mucho mejor que 25. Recomendado: **margen 560
(un chunk) sobre el rect de vista** y no pensar más.

Mismo tema, menor: suelo 5×8 = **40 tiles** de 170 pt (L2016-2017, `+2` en cada
eje) para cubrir 393×852; visibles ~18. Con `+1` y base bien calculada bastan
4×7=28. Es 1 draw call igual; solo ahorra nodos. Prioridad baja, gratis de hacer.

Enemigos: 5 nodos cada uno aunque la barra de vida esté oculta (L2642-2660 se
crea siempre). Crear la barra perezosamente al primer golpe ahorra ~2 nodos ×
los no golpeados y algo de spawn; con horda tardía casi todos acaban golpeados,
así que es un ahorro menor. No tocar si complica.

### 1.3 🔴 Números de daño: re-rasterización de texto a ritmo de ametralladora

`applyDamage` (L2951-2956) pide un número por **cada impacto**, sin excepción.
Ritmo de impactos en build tardía Alpha 2.2 (6 armas): tornado 3 unidades ×
tick cada 0,25 s (L3422) × ~6-10 enemigos = **72-120 impactos/s solo el
tornado**, minigun ~12/s, escopeta 11 perdigones/0,72 s, huevos/granadas en
área 10-25 por explosión, cacareo 20-35 de golpe, plumas, pollitos, picotazo.
El tope (L2969-2970: 24 normales / 38 totales, vida 0,62 s) limita los vivos,
pero permite **~39 nacimientos/s sostenidos + ráfagas**, y cada nacimiento
cambia `text`, `fontSize` y `fontColor` de una etiqueta reciclada (L2976-2978):
el pool ahorra el objeto, **no la rasterización** — `SKLabelNode` vuelve a
dibujar su textura (CoreText + subida a GPU de una textura nueva) en la fase de
render, fuera del `update` medido. Una explosión que golpea a 20 crea hasta
~20 rasterizaciones + 20 texturas nuevas en el mismo frame: ese es un pico de
frame clásico, y en Alpha 3 los enemigos aguantan más → más impactos por enemigo
→ el goteo no baja solo.

Parche (sin perder el gusto; en Vampire Survivors el número por tick de DoT
tampoco existe):

- `applyDamage(..., numbers: NumberPolicy = .normal)` con `.never / .critOnly / .normal`:
  tornado `.never` (o acumular y mostrar 1/s por enemigo, más código: no),
  minigun `.critOnly`, resto `.normal`. Daño a pajares (L4611) igual que hoy.
- Presupuesto global con token bucket: **máx ~16 nacimientos normales/s** y
  topes vivos **12 normales / 20 totales**. Críticos, mini-jefes, El Chef y
  textos de pickup (`big`) saltan el bucket pero no el tope duro de 20.
- No cambiar `fontSize` si ya es el pedido (evita invalidar de más), y dos pools
  separados (normal/grande) para que el tamaño casi nunca cambie.
- Atlas de dígitos: **no merece la pena** en Alpha 3 si se aplica lo anterior
  (8-14 etiquetas vivas, ~10 rasterizaciones/s). Solo si la medición dice que
  las etiquetas siguen mandando.

### 1.4 🟠 CPU por frame: colisión y steering con radio de búsqueda exagerado

El trabajo de `updateEnemies` (L2669-2785) por enemigo terrestre y frame:

1. `steeredDirection` (L4432): 1-3 × `isInsideSolid` → `forEachProp(radius: 340)`.
2. `resolveCollision` al mover (L2725): **2 pasadas siempre** (L4357), cada una
   `forEachProp(radius: 340)`.
3. `separateEnemies` (L2837): `forEachEnemy(radius: 80)` = hasta 9 lookups de
   diccionario.
4. `resolveCollision` otra vez tras separar (L2782-2784), para **todos** los
   terrestres en pantalla, se hayan movido al separar o no: otras 2 pasadas.

`forEachProp(radius: 340)` con chunks de 560 pt toca **4-9 chunks** (un intervalo
de 680 pt puede cruzar 3 fronteras por eje) → 4-9 lookups de `Dictionary` con
clave `ChunkKey` + recorrer ~15-35 props, y el radio 340 es innecesario: lo más
ancho es el granero (rect de 256, semiancho 128 desde su centro, L4292); con
radio de entidad ≤42 basta **190** para colisión, ~175 para `isInsideSolid` con
padding, ~150 para `isInsideProjectileBlocker` (L4418, padding 2). Estimación
hoy con 100 enemigos: **~5.000-7.000 lookups de diccionario y ~20.000 chequeos
de prop por frame** solo en enemigos, más closures no-escapantes y accesos a
`node.position` de `SKNode` (puente ObjC) decenas de veces por enemigo
(`enemy.position` es getter/setter sobre el nodo, L339-342 aprox.). En Swift
Release esto no son 7 ms por sí solo en un iPhone moderno, pero en el simulador
del runner sí explica buena parte del `updateMean` y en el iPhone compite con
render en el mismo hilo.

Parches concretos, todos de bajo riesgo:

- Radios: colisión 190, sólido 180, bloqueador de proyectiles 150. (Dejar
  comentario con el porqué: 128 del granero + 42 del Chef + margen.)
- `resolveCollision`: si la primera pasada no movió el punto, saltar la segunda.
- Re-proyección tras separación solo si la separación movió a ese enemigo
  (flag `movedBySeparation` puesto en `separateEnemies`).
- Steering cacheado y escalonado: recalcular cada 0,12 s por enemigo,
  desfasado por `id` (`(frameCount + enemy.id) % 7 == 0` o temporizador propio),
  guardando la dirección desviada. El rodeo no necesita 60 Hz.
- Fuera de pantalla (`onScreen == false`, margen 150): sin steering y colisión
  en 1 pasada; ya no se animan (L2733), pero hoy pagan todo lo demás.
- Cachear `var pos = enemy.position` al principio del bucle y escribir el nodo
  una vez al final (hoy hay ~10-15 accesos al nodo por enemigo y frame).
- `rebuildEnemyGrid` (L4134): `removeAll(keepingCapacity: true)` está bien;
  las listas por celda se reasignan cada frame (~60-100 arrays pequeños/frame).
  Aceptable; solo tocar si la medición por secciones lo señala (alternativa:
  clave `Int64` empaquetada en vez de `ChunkKey`, micro-optimización).

**Búsqueda de objetivos**: `nearestEnemies` (L2919-2930) recorre toda la horda,
asigna un array y **ordena** los que están en rango, aunque se pida `count: 1`.
Llamadas: `aimedPoint` desde minigun cada 0,082 s, overlay del arma cada 0,08 s
(L4968), escopeta/rifle/lanzahuevos/picoteo/huevos/plumas/pollitos en sus
cooldowns, rebotes de huevo. Son ~30-40 ordenaciones/s de hasta ~80 elementos:
no es el asesino, pero es gratis de arreglar — si `count == 1`, mínimo lineal
sin array; si `count` es pequeño, selección parcial. Y `aimedPoint` además hace
`nearestHay(radius: range)` con range 540-640 (9+ chunks) en cada llamada.

**Proyectiles** (L3440-3633): razonables. Balas en subpasos de 9 pt (rifle a
1.020 pt/s = 2 subpasos/frame), cada subpaso `forEachEnemy(70)` +
`forEachProp(80)`, y al final de cada proyectil `isInsideProjectileBlocker`
con radio 340 (arreglar a 150, arriba). Con ~40-60 proyectiles son ~1.000
lookups/frame: secundario. `hitIDs: Set<Int>` por proyectil está bien.

**Allocations en el loop, menores pero gratis:**

- `WeaponID.allCases` se materializa cada frame en `updateWeapons` (L3065) y
  `updateGunOverlay` hace `.filter` + `.max` cada frame (L4943-4945) aunque las
  armas no cambien: cachear `ownedGuns` y recalcular solo en `applyChoice`.
- `cooldowns: [WeaponID: Double]` con 10 lookups+escrituras/frame: bien, no tocar.
- `refreshHUD` (L1318) interpola 3 strings/frame (`"\(hp) / \(max)"`, `"Nv \(level)"`,
  `"\(kills)"`) aunque `setText` evite re-rasterizar: cachear los enteros y
  formatear solo si cambian. `fillBar` escribe `size` cada frame: inofensivo.
- `drops.removeAll`, `projectiles.removeAll`, `enemies.removeAll` cada frame:
  escaneos O(n) correctos, no tocar.
- `updateDrops`: `magnetRadius` es propiedad calculada con lookup de pasivas y
  se evalúa por drop (L3734); sacarla a un `let` antes del bucle. Igual
  `critChance` en `applyDamage` por impacto.

**Animación**: correcta. El frame solo cambia si toca (L2751), ~8-10 cambios/s
por enemigo ≈ 15 cambios de textura/frame en toda la horda; `animFrames(prefix)`
hace lookup por `String` y copia el array (COW) en cada cambio — guardar
`enemy.frames` al nacer es un parche de 3 líneas. `texture.size()` solo se usa
al crear props/balas (`makeAspectSprite`), no en el loop de entidades; en
`fireBullet` (L4754) sí, ~25 veces/s: irrelevante.

### 1.5 🟠 Overdraw: tinte fullscreen + niebla + halos, todo con blending @3x

Ninguna capa sola mata a una GPU de iPhone moderno, pero suman ~4-6× de overdraw
(12-18 Mpx/frame con blending, 0,7-1,1 Gpx/s a 60 fps) y la mayor parte es
transparencia suave de baja alfa, que es justo lo que más cuesta por píxel:

| Capa | Evidencia | Área aprox. |
|---|---|---|
| Suelo | tiles 171 pt con solape de 1 | 1,0× pantalla |
| Tinte ambiental | `ambientOverlay` Z 500, tamaño pantalla+60, alfa 0,12-0,20 **siempre** (L558, L724, L1309, L4533) | **1,0×, 1 draw** |
| Niebla | 6 sprites de 300-440 × 80-120, alfa 0,10-0,15, Z 82 (L4455-4463); reciclados a ±520/640 del jugador, suelen verse 3-5 | 0,3-0,66× |
| Cuerpos | ~70-110 sprites **cuadrados** de 60-92 pt (el arte es apaisado, p. ej. rata 252×134 forzada a 60×60: mucho píxel transparente) | 1,2-1,9× |
| Sombras | ~100 elipses suaves | ~0,3× |
| Maíz | hasta ~190 de 20-32 pt | ~0,3× |
| Halos aditivos | farol 215×215 (L4329, 0,14× **cada uno**), glow del pollo 190×190 (L1975), dorados 150, élites, pickups 70-92 | 0,2-0,5× |
| Tornados | cono ~170×223 alfa 0,30 ×3 (L3382) + 9 plumas cada uno | ~0,34× |
| Anillos con relleno | `spawnRing` con `fillAlpha`: disco suave del diámetro entero (explosiones 210-340 pt, cacareo ~500, bomba ~1.225 pt) | picos |
| Humo FX | hasta 90 sprites suaves que crecen ×1,7 | variable |

Parches: niebla 6→4 y algo más pequeña (se nota poco, alfa 0,10); halo de farol
215→170; `fillAlpha` de anillos grandes a la mitad o disco solo en explosiones
pequeñas; el tinte se queda (es la identidad de la noche y 1 draw), pero es el
primer candidato a apagarse en calidad adaptativa (§3) junto a la niebla.
Viñeta: no hay. Luciérnagas: 12 sprites de 9-14 pt, gratis.

Nota de arte para más adelante (no Alpha 3): los sprites cuadrados con arte
apaisado desperdician ~40 % de píxeles transparentes y deforman; recortar
canvas o usar `makeAspectSprite` en enemigos bajaría overdraw, pero toca
tamaños/radios visuales y hay que verlo con William.

### 1.6 🟠 Picos (hitch), que es lo que William llama lag

Los frames de 50-74 ms del smoke no salen del trabajo medio: salen de eventos
que caen enteros en un frame. En partida real:

1. **Explosión en horda** (huevo L3164, granada L4917, cacareo L3247): 10-35
   `applyDamage` → hasta ~20 etiquetas nuevas (rasterización en render) +
   anillos con disco + humo + sonido + háptico + shake, y en `cleanupDead`
   (L3637) cada muerte crea maíz + 2 de humo + 35 % plumas. Una bomba
   (`detonateBomb` L5100) mata a todo lo visible: 60-90 muertes con sus drops
   y FX en un frame (los topes de FX cortan parte, el maíz no).
2. **Oleadas en un frame**: `surge` (L2539) crea 20/26/35 enemigos de golpe
   (minutos 2/4/7), `foxStampede` (L5264) 16/23 con `resolveCollision` cada
   uno, El Chef invoca 6. Cada `spawnEnemy` son 5 nodos + sombra + barras
   (+ etiqueta ★ y aura si élite). Parche: **cola de spawn** — los eventos
   encolan (tipo, posición) y el bucle materializa máx **4 enemigos/frame**;
   una estampida de 23 tarda 6 frames (0,1 s) en aparecer entera y nadie lo nota.
3. **Cruce de chunk** cada 0,35 s de chequeo (L4477): al cruzar frontera se
   generan 5 chunks (9 en diagonal) y se descargan otros tantos, con
   `props.removeAll` y `Array(propsByChunk.keys)`. Con la carga por rect (§1.2)
   bajan a 3-4; además, generar **máx 1-2 chunks/frame** desde una cola
   ordenada por cercanía (los lejanos pueden esperar 2 frames).
4. **Primeras veces**: `preloadTextures` (L841) precalienta arte, pero las
   texturas FX `ring`/`ringThin`/`slash` se generan perezosamente (el primer
   picotazo paga `UIGraphicsImageRenderer` de 128 y la primera explosión el de
   256), el primer `AVAudioPlayer` de cada sonido decodifica su WAV en el hilo
   principal (SoundEngine L63), y las primeras ~40 etiquetas de daño nacen sin
   pool. Parche: en el splash, forzar `softDiscTexture()/ringTexture()/ringTexture(thin:true)/slashTexture()`,
   pre-crear 1 reproductor por sonido y pre-llenar el pool de etiquetas.
5. **Subida de nivel / cofre**: `showLevelUpOverlay` construye paneles, cartas
   con `SKShapeNode` y muchas etiquetas de golpe; `applyChoice` →
   `refreshWeaponIcons` destruye y recrea ~32 nodos con 16 shapes. Pasa con el
   juego pausado: se siente como "la carta tarda un pelo", no como lag de
   gameplay. Prioridad baja; no optimizar salvo que sobre tiempo.
6. **Guardado**: `UserDefaults` solo al final y al silenciar. Inocente.
7. `topUpSmokeHorde` en CI mete decenas de enemigos de golpe cada 1,5 s: parte
   de los picos del smoke son artefacto del propio smoke (§2).

### 1.7 🟡 Maíz: ya hay fusión, pero el techo es alto y el update es de todos

Corrección a la sospecha inicial: **sí hay consolidación** (L3676-3696) y **no
hay sombra por grano** (un solo sprite, Z 6, misma textura → 1-2 lotes). Al
pasar de ~190 maíces se fusionan los 28 más viejos en una mazorca dorada. Lo
que queda:

- El techo efectivo (~190) es alto: 190 nodos en el árbol + `updateDrops`
  (L3728) los recorre todos cada frame, con `sin()` de balanceo para los que
  están a <650 pt (L3748-3750) y doble `vDistSq`. No es CPU seria (~190
  iteraciones), es árbol de nodos y overdraw (~0,3× pantalla).
- La fusión solo se evalúa si `drops.count > 200` y hace `filter` de todos los
  drops **en cada muerte** mientras se esté por encima; y fusiona los más
  viejos estén donde estén (la mazorca puede quedar lejos de donde miras).
- En Alpha 3, con menos XP por enemigo y enemigos más duros, habrá menos maíz
  de forma natural; aun así, diseño recomendado estilo VS:
  - Tope duro **120 maíces**; contador `cornCount` mantenido a mano (sin `filter`).
  - Al llegar al tope, el maíz nuevo **no nace**: su valor se suma a una única
    "mazorca madre" (la más antigua, o la más cercana al jugador si se quiere
    amable), que crece por tramos (32/40/48 pt) y se tiñe dorada. Cero nodos
    nuevos en el peor caso, cero XP perdida.
  - Balanceo `sin()` solo a <480 pt y en frames alternos por `id`… o quitarlo:
    a 20 pt y con horda encima nadie ve mecerse el maíz. Recomendado: quitar.
  - Drops a >900 pt del jugador: saltar su update salvo 1 de cada 10 frames
    (solo importa si vuelves; el imán total los magnetiza a todos y entonces
    sí se mueven cada frame, que es un momento corto y divertido).

Pickups: tope 14 + cofres (L5019), corazones 6 (L3715), cada uno con halo
aditivo y `SKAction.repeatForever`. Bien.

### 1.8 🟡 SKAction masivas y sonido

- Acciones vivas en horda: hasta 90 FX con secuencias/grupos de 3-5 acciones,
  38 etiquetas, anillos y arcos **sin tope** (`spawnRing` L3005 y el slash de
  picotazo L3116 no pasan por `claimFX`), corazones/pickups en `repeatForever`,
  marcadores de granada. Estimación: 150-220 nodos con acciones evaluándose
  cada frame fuera del `update` (la fase `didEvaluateActions` no se midió en
  2.2). Parche: anillos y slashes también con presupuesto (tope propio de
  ~14 anillos vivos; el slash es 1 por objetivo de picotazo, ≤4 cada 0,33 s,
  inofensivo), y bajar FX de 90 a 60 (§4). No hace falta un sistema de
  partículas propio en Alpha 3.
- `SoundEngine.play` (L45-77): bien de concepto (pool por sonido, tope 16
  voces, `minInterval`), con tres peros: `players.filter { $0.isPlaying }` en
  **cada** llamada que pasa el intervalo; `prepareToPlay()` también en
  reproductores reciclados; y `varyPitch` activa `enableRate` (procesado de
  pitch de AVAudioPlayer) en sonidos de alta frecuencia (maíz hasta ~18/s,
  minigun, picotazos, pops). Parche: tope de voces 16→10, `prepareToPlay` solo
  al crear, limpiar `players` solo si `count >= 10`, y `varyPitch` fuera de
  maíz/minigun (o intervalo mínimo del maíz 0,055→0,08). Impacto: pequeño pero
  es hilo principal y gratis.
- Hápticos: escopeta cada 0,72 s, granadas, cacareo, daño. Frecuencia sana;
  solo vigilar que una explosión múltiple no dispare 3 en el mismo frame
  (granada L4926 no tiene throttle: 3 granadas = 3 hápticos casi juntos).
  Throttle global de hápticos a 1 cada 0,09 s, 5 líneas.

### 1.9 🟢 SKView/escena: casi todo bien

`CluckOrDieApp.swift` L72-75: `ignoresSiblingOrder = true`,
`preferredFramesPerSecond = 60` (correcto aunque el iPhone sea de 120 Hz: el
juego no va a sostener 120 y 60 estables se sienten mejor que 120 con tirones),
`shouldCullNonVisibleNodes = true`. **No hay física**: ni un `SKPhysicsBody` en
el proyecto; el `physicsWorld` por defecto sin cuerpos cuesta ~nada (se puede
poner `physicsWorld.speed = 0` por higiene, sin esperar nada). Añadir por
explicitud: `skView.allowsTransparency = false`, `skView.isOpaque = true`.
Escala: `.resizeFill` en puntos reales, render a resolución nativa @3x.
Bajar la resolución interna (p. ej. `contentScaleFactor = 2`) es la palanca
bruta de GPU, pero en SpriteKit el comportamiento hay que verificarlo en
dispositivo y el pixel art con `.nearest` puede salir irregular: **no en
Alpha 3** salvo que la medición diga que manda la GPU y William lo vea y apruebe.

HUD: ~25 `SKShapeNode` estáticos (anillos y badges de iconos L1351-1391, pill
del reloj, pausa, joystick, buffs) que SpriteKit dibuja uno a uno cada frame.
Con slots 4+4 serán ~16 solo de iconos. Si sobra tiempo: generar una textura
de "anillo" y otra de "badge" como las FX y usar sprites; si no, es un coste
fijo y conocido (~25 draws), no el que crece con la horda.

---

## 2. Plan de medición en el smoke (para implementar)

### 2.1 Qué está mal en la medición actual

- **La subida de nivel NO pausa el smoke en el código actual**: L2326-2329 pone
  `pendingLevels = 0` y `chestPending = false` cada frame en `smokeMode`, y
  `updateSmoke` rellena la vida. Si la corrida de CI solo midió ~4 s de partida
  (2 líneas CLUCK_PERF, t=2,0 y t=4,0), la causa probable es el reloj del
  script: 18 s totales desde `simctl launch` (smoke-test.sh L94), menos
  arranque en frío del simulador, síntesis de sonidos, precarga y los 2,4 s de
  espera al splash (L743) — y `smokeClock` suma `dt` **clampado a 0,05**, así
  que con frames lentos el tiempo de juego va por detrás del real. Hay que
  verificarlo con logs, no asumirlo: imprimir `SMOKE-APP` con timestamp al
  arrancar, al empezar la partida y el `state` en cada CLUCK_PERF.
- Los contadores de `recordPerf` (L5342-5363) son **acumulativos desde el
  inicio** (solo se resetea `perfReportTimer`): el fps de t=4,0 incluye el
  arranque y el `frameWorst` es el peor histórico. Ventanas, no acumulados.
- La escena no es el peor caso: armas a nivel 1-3, sin maíz en el suelo
  (drops=12-20), sin café, proyectiles 0-1 en el instante del informe, y
  `topUpSmokeHorde` cada 1,5 s mete picos artificiales de spawn dentro de la
  medición. Tampoco hay tiempos por sección ni conteo recursivo de nodos.

### 2.2 Escenario cargado, sostenido y reproducible

Solo bajo `--cluck-smoke`, sin tocar gameplay normal:

- **Arranque rápido**: en smoke, saltar splash/título (espera de 0,3 s en vez
  de 2,4) y subir el timeout del script a ~45 s. La compilación del simulador
  domina el CI; 25 s más de partida es gratis.
- **Build peor caso** (adaptar a slots 4+4 de Alpha 3; la idea es cadencia +
  área + ticks): picotazo 5, minigun 5, tornado 5, huevos 5 (o escopeta 5 si
  el slot lo permite), pasivas a 3-5, `coffeeTimer` renovado, nivel ~18.
- **Horda sostenida sin picos artificiales**: objetivo 100 enemigos (o el nuevo
  tope), reposición **máx 3 por frame** en anillo de 320-560 pt con mezcla fija
  de especies y 3 élites forzados; un mini-jefe presente si Alpha 3 los tiene.
  Enemigos con HP ×3 en smoke para que la horda no se derrita (pero que mueran:
  queremos muertes, maíz y FX reales).
- **Maíz pre-sembrado**: 140 maíces repartidos en 700 pt al empezar cada fase
  (y el tope nuevo hará lo suyo). Jugador corriendo en círculo amplio como hoy
  (chunks, cámara y suelo trabajan), vida rellena, `pendingLevels/chestPending`
  a cero como hoy — **no hace falta auto-elegir cartas** si las armas ya van al
  máximo; si se quiere ejercitar `applyChoice`, hacerlo una vez antes de medir.
- **Reloj congelado en zona caliente**: `elapsed` se mantiene en ~460 s
  (si pasa de 490, volver a 460 y rearmar flags de eventos) para que ni El Chef
  ni el fin de la noche corten la fase; spawner normal desactivado en smoke
  (la reposición controlada manda).
- Fases de **12 s de medición tras 2 s de calentamiento** descartados.

### 2.3 Qué medir

- **Tiempos por sección** con `CACurrentMediaTime()` acumulado por ventana,
  solo si `smokeMode` (un `if` por sección y frame; coste despreciable y fuera
  de smoke ni se leen relojes): `enemies` (updateEnemies+separación),
  `weapons` (updateWeapons), `projectiles`, `drops+cleanup`, `env`
  (cámara+suelo+entorno+chunks), `hud+buffs+player`, `update` total.
- **Fases de SpriteKit**: sellos en `update` (fin), `didEvaluateActions` y
  `didFinishUpdate` → coste de SKActions y del resto del frame de escena. El
  render en sí no es medible por API pública; se infiere de
  `frame − (didFinishUpdate − inicio de update)`, sabiendo que el vsync
  cuantiza: por eso importan p95 y conteos de frames lentos, no solo la media.
- **Distribución de frames**: guardar los `raw` de la ventana en un array
  (≤ ~900 doubles) y al informar: media, **p50, p95, peor**, `slow20`,
  `slow33`, fps. Ordenar 900 doubles cada 2 s en smoke es nada.
- **Conteos**: enemigos, props, chunks, proyectiles, drops (maíz aparte), FX,
  etiquetas vivas, y **nodos recursivos** (recorrido completo solo al informar,
  cada 2 s) + hijos directos. Y `state`, para cazar pausas tontas.
- Salida: una línea `CLUCK_PERF` cada 2 s **por ventana** (contadores a cero
  tras imprimir) y un `CLUCK_PERF_RESUMEN` por fase con medias de la fase.
  Mantener el formato `clave=valor` en una línea: el script ya filtra por
  `CLUCK_PERF` y lo deja en `ci-output/cluck-perf.txt`.

Ejemplo de línea objetivo:

```
CLUCK_PERF fase=B t=6.0 fps=57.3 frameMed=17.4 p50=16.7 p95=24.1 peor=38.2 slow20=14 slow33=2 upd=3.1 ene=1.4 arm=0.5 pro=0.6 dro=0.2 env=0.3 hud=0.1 act=0.8 enemigos=100 props=41 chunks=12 proy=38 maiz=118 fx=57 etiq=11 nodos=742 estado=playing
```

### 2.4 Antes/después sin gastar aprobaciones

Cada push necesita aprobación de William y el CI tarda: **no** recomiendo un
push solo de medición sobre 2.2. Lo práctico es **A/B dentro del mismo build y
la misma corrida**, con flags solo para lo que se puede conmutar:

- Fase A ("legacy"): atlas OFF, capas Z como en 2.2, números de daño con topes
  viejos y sin políticas, niebla 6, chunks ±2 si el flag es fácil.
- Fase B ("alpha3"): todo lo nuevo.
- Mismo escenario, reset completo entre fases (`prepareWorld` + re-sembrar),
  2 s de calentamiento por fase. Total ~30 s de app.

Las optimizaciones de CPU que no se pueden conmutar sin ensuciar el código
(radios de colisión, steering cacheado, colas de spawn) irán en ambas fases:
el A/B **subestimará** la mejora total, y hay que decirlo en el informe. Aun
así responde la pregunta que importa —¿el atlas+capas+números mueven la aguja
en este hardware?— en una sola aprobación. Si los flags complican demasiado la
implementación, alternativa aceptable: una sola fase con todo lo nuevo y
comparar contra los números de 2.2 sabiendo que el escenario es más duro
(mejora a pesar de escenario peor = señal fuerte; empeorar no probaría nada).

Avisos honestos: el simulador en el runner no es el iPhone (CPU compartida,
GPU distinta, sin @3x real de bolsillo ni térmicas). Sirve para regresiones y
para el A/B relativo; la verdad final la dice William jugando. Por eso el
resumen debe guardar también modelo de simulador y tamaño de escena.

Extra opcional, barato: en smoke activar `showsDrawCount`/`showsNodeCount` y
que el script haga `simctl io <udid> screenshot` al final de cada fase a
`ci-output/`. No se puede leer el número por código, pero una captura que un
humano/agente puede mirar vale más que mi estimación de draw calls — si el
workflow publica ese PNG; si no, saltarlo sin drama.

---

## 3. Calidad adaptativa (simple, honesta, sin tocar gameplay)

Un solo controlador con histéresis, evaluado 2 veces/s, basado en la media móvil
del tiempo de frame **real** (el `raw` sin clampar, que `update` ya calcula):

- Señal: EMA con alfa ~0,05 por frame, ignorando frames >250 ms (vuelta de
  segundo plano, cartas) y solo en estado `.playing`.
- Niveles: `0 = completo`, `1 = ligero`, `2 = mínimo`.
  - Subir de nivel (recortar) si EMA > **19 ms** sostenido **2 s**; bajar
    (recuperar) solo si EMA < **15 ms** sostenido **6 s**. Un nivel por vez,
    mínimo 4 s entre cambios. Nada de oscilar en mitad de una oleada.
- Qué recorta cada nivel (solo presentación, jamás enemigos/daño/velocidades):
  - **Nivel 1**: FX 60→34, niebla oculta, luciérnagas ocultas, números de daño
    solo críticos/jefes, humo de muerte 2→1, casquillos fuera.
  - **Nivel 2**: además tinte ambiental oculto, halos de farol/dorado ocultos
    (o alfa a la mitad si ocultar se ve raro), FX 34→18, anillos sin disco de
    relleno, sombra del pollo se queda (es lectura de posición).
- Implementación: los topes dejan de ser constantes y leen
  `quality.fxCap` etc.; niebla/tinte/halos se apagan con `isHidden` (los halos
  de prop necesitan referencia guardada o un registro de nodos "glow" vivos).
- Honestidad: sin avisos en pantalla ni opciones nuevas en Alpha 3; si William
  pregunta, se le cuenta. En smoke, la calidad adaptativa va **desactivada**
  (o forzada a 0) para que el A/B mida el código, no al controlador; una fase
  corta opcional puede verificar que el controlador baja de nivel si se le
  inyecta carga falsa… solo si sobra tiempo, es lo primero que yo recortaría.

Esto es una red de seguridad para el minuto 9 con El Chef y la pantalla llena,
no un sustituto de §1: si el juego necesita el nivel 2 para ir bien en horda
normal, el arreglo de fondo no ha funcionado y hay que decirlo.

---

## 4. Presupuesto de entidades recomendado y qué NO tocar

| Entidad | Hoy (2.2) | Alpha 3 | Porqué |
|---|---|---|---|
| Enemigos vivos | 110 | **90** (mini-jefes y El Chef cuentan) | Alpha 3 da presión con HP/daño/mini-jefes, no con nodos. 90×5=450 nodos ya es mucho árbol. Si el balance necesita "más", que sea velocidad y élites. |
| Maíz en el suelo | ~190 + fusión | **120 duro**, mazorca madre | §1.7 |
| Pickups / corazones | 14 / 6 | igual | Bien. |
| Proyectiles | sin tope (natural ~40-70) | tope de seguridad **90** | Con 4 armas no debería tocarse nunca; es un fusible, no balance. Si se toca, que el disparo más viejo muera, no que el nuevo no nazca. |
| FX sueltas (`claimFX`) | 90 | **60** (34/18 adaptativo) | Humo y plumas a 90 no se leen; se pisan. |
| Anillos vivos | sin tope | **14** | §1.8 |
| Números de daño | 24/38, sin ritmo | **12/20 + ~16/s** | §1.3 |
| Niebla / luciérnagas | 6 / 12 | **4 / 10** | Overdraw gratis de recortar. |
| Chunks cargados | 25 (~96 props) | **9-16 por rect** (~40-55 props) | §1.2 |
| Spawns materializados | todos de golpe | **≤4/frame** | §1.6 |
| Chunks generados | 5-9 de golpe | **≤2/frame** | §1.6 |
| Voces de audio | 16 | **10** | §1.8 |
| Tornados/pollitos | 3 / 4 | igual | Sus nodos son pocos; el coste era los números de daño del tornado. |

**Qué NO tocar:**

- El orden visual por Y ni la cuantización de 0,5 de Z (con atlas no hace falta;
  sin atlas, engrosarla apenas agrupa y sí rompe solapes).
- Radios de colisión, velocidades, `dt` clampado a 0,05, 60 fps preferidos,
  `shouldCullNonVisibleNodes`, mipmaps, `.nearest`.
- La rejilla de enemigos de 110 pt y props por chunk: el diseño está bien, solo
  sobran radios de búsqueda y pasadas.
- Nada de `SKEmitterNode` ni sistema de partículas propio en esta alpha.
- Nada de bajar resolución interna ni quitar el tinte por defecto sin que
  William lo vea.
- El balance no se "arregla" desde rendimiento más allá del tope de 90: si el
  agente de balance quiere 100, que lo pague quitando nodos por enemigo
  (barra perezosa) y lo demuestre en el smoke.

---

## 5. Reloj / Dynamic Island y dash: sitios exactos

### 5.1 Por qué el reloj queda bajo la isla (causa raíz probable)

El código *ya* intenta respetar el safe area: `safeTop`/`safeBottom` leen
`view?.safeAreaInsets` (L679-680) y `layoutHUD()` pone
`top = h/2 − max(safeTop, 14)` (L1274), con la pill del reloj centrada en
`top − 35` y 40 pt de alto (L1191-1198, L1290-1291). El fallo es de **timing**:

1. `GameViewController.loadView()` crea el `SKView` con `UIScreen.main.bounds`
   (App L45) y `viewDidLoad()` llama a `presentGameIfNeeded()` (App L82), que
   presenta la escena **antes de que la vista esté en una ventana**. En ese
   momento `safeAreaInsets` es **cero**.
2. `didMove(to:)` construye y llama a `layoutHUD()` con `safeTop = 0` →
   `top = h/2 − 14`, pill centrada a 49 pt del borde superior, su borde
   superior a 29 pt: justo donde vive la Dynamic Island.
3. Cuando la vista entra en la ventana y el safe area real aparece (~59 pt en
   isla, ~47 en notch), **nada vuelve a maquetar**: `viewDidLayoutSubviews`
   (App L85-88) solo llama a `presentGameIfNeeded()`, que ya no hace nada, y
   `didChangeSize` (L763) no se dispara porque el tamaño no cambió (nació a
   pantalla completa). El `.ignoresSafeArea()` de SwiftUI (App L18) puede
   además dejar los insets de la vista a cero según cómo monte el hosting;
   por eso el arreglo debe mirar también la ventana.

### 5.2 Arreglo en esta arquitectura

- El view controller guarda referencia a la escena y avisa cuando cambia el
  safe area de verdad:

```swift
// GameViewController
private weak var gameScene: GameScene?
override func viewSafeAreaInsetsDidChange() {
    super.viewSafeAreaInsetsDidChange()
    gameScene?.applySafeAreaInsets(effectiveSafeAreaInsets())
}
override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    presentGameIfNeeded()
    gameScene?.applySafeAreaInsets(effectiveSafeAreaInsets())  // idempotente
}
private func effectiveSafeAreaInsets() -> UIEdgeInsets {
    let v = view.safeAreaInsets
    let w = view.window?.safeAreaInsets ?? .zero
    return UIEdgeInsets(top: max(v.top, w.top), left: max(v.left, w.left),
                        bottom: max(v.bottom, w.bottom), right: max(v.right, w.right))
}
```

- La escena guarda `private var safeInsets: UIEdgeInsets = .zero`;
  `safeTop/safeBottom` leen de ahí (con el `view?.safeAreaInsets` actual como
  respaldo si aún es cero). `applySafeAreaInsets` solo actúa si cambió >0,5 pt:
  actualiza, llama a `layoutHUD()` y re-dibuja la pantalla actual con el mismo
  `switch state` que ya tiene `didChangeSize` (L772-780) — extraer eso a
  `relayoutCurrentScreen()` y usarlo en ambos sitios.
- Con insets reales la maqueta actual ya es correcta: isla (59) → pill centrada
  a 94 pt del borde, borde superior a 74, libre de la isla (~59) con aire;
  notch (47) → 82/62; sin notch (0-20) → manda el mínimo de 14 y queda como
  hoy, que en esos iPhone se ve bien. Revisar de paso todo lo que usa
  `safeTop/safeBottom` y heredará el arreglo: HUD (L1274-1275), título
  (L1550, L1605-1617), cómo jugar (L1632, L1645, L1663), pista de cartas
  (L1829). Ojo a la barra de XP (L1278, `top − 6`): con isla quedará bajo ella,
  a todo el ancho; es lo deseable, pero que William lo vea — alternativa de
  diseño si no le gusta: XP pegada al borde físico y solo el resto bajo el safe
  area. Decisión visual suya, no de rendimiento.
- **Verificación**: en smoke imprimir
  `CLUCK_SAFE size=393x852 insets t=59 b=34 pillTopDesdeBorde=74` y una
  aserción blanda (si `safeTop > 30` y el borde superior de la pill queda a
  menos de `safeTop + 4` del borde, imprimir `CLUCK_SAFE FALLO`). El simulador
  que elige el script (iPhone más nuevo) casi seguro tiene isla; para notch y
  sin notch basta la aritmética de arriba + que el mínimo de 14 no cambia.
  Si en CI los insets salen a cero incluso tras entrar en ventana, eso delata
  al `.ignoresSafeArea()` de SwiftUI y el `max` con la ventana es el que manda.

### 5.3 Dash: inventario completo para borrar

`GameScene.swift`:

| Sitio | Qué es |
|---|---|
| L163, L165-168 | `Balance.dashCooldown/dashTime/dashSpeed/dashIFrames` y comentario |
| L560, L571-574 | Estado: `dashTimer`, `dashCooldownTimer`, `dashDirection`, `dashTrailTimer` |
| L592-594 | Nodos: `dashButton`, `dashFill`, `dashIcon` |
| L1246-1268 | Construcción del botón en `buildHUD()` (círculo, relleno, pluma, texto "DASH") |
| L1299 | Comentario "sobre el dash, sin taparlo" de la barra de El Chef — al quitar el botón, la barra puede bajar (decisión de HUD: `bottom + 156` → ~`bottom + 92`, mirando iconos de armas) |
| L1308 | `dashButton.position` en `layoutHUD()` |
| L1638 | Línea del tutorial en `showHowTo()` ("Botón DASH: …") — quitar la fila; `step` se recalcula solo |
| L2087-2088 | Reset de timers en `resetRunStats()` |
| L2174-2178 | Toque: el dash manda sobre el joystick en `touchesBegan` (al borrarlo, el joystick puede nacer en toda la pantalla) |
| L2342-2360 | Rama de dash en `updatePlayer` (subpasos, estela); dejar solo la rama de movimiento normal |
| L2372 (comentario), L2381 | `dashTimer <= 0` en la condición de idle |
| L2391 | Squash especial de dash |
| L2423 | Parpadeo de invulnerabilidad condicionado a `dashTimer <= 0` |
| L4042 | Comentario MARK de la extensión |
| L5136-5142 | Cooldown y relleno del botón en `updateBuffTimers()` |
| L5193-5226 | `tryDash()` (incluye los i-frames L5203) y `spawnDashFeather()` enteros |
| L5285 | Banner de la segunda estampida: "¡Dash y a un lado!" → reescribir (p. ej. "Vuelven, y son más. ¡A un lado!") |

Otros archivos: `SoundEngine.swift` L206-210 (sonido `"dash"`, se puede borrar o
dejar inofensivo; mejor borrar para que no resucite), `CluckOrDieApp.swift` L74
(comentario del multitouch; `isMultipleTouchEnabled = true` **se queda**, la
pausa con el otro dedo lo agradece).

Lo que **no** se va con el dash: `invulnTimer` (lo usan daño por contacto y
escudo), `lastMoveDirection` (inclinación del pollo L2405 y puntería del arma
L4982), `claimFX/releaseFX`. Y aviso de balance para quien implemente Alpha 3:
quitar el dash quita también 0,30 s de i-frames cada 2,2 s y la herramienta de
escape de estampidas/embestida de El Chef — si además los enemigos aguantan más,
la dificultad sube por dos sitios a la vez; que el agente de balance lo tenga
en cuenta (esto es observación, no mi decisión).

---

## 6. Orden de implementación sugerido (para el agente que lo haga)

1. Safe area (§5.2) + borrado del dash (§5.3) — independientes, verificables.
2. Medición nueva (§2.2-2.3) con flags A/B preparados aunque B aún sea igual a A.
3. Capas Z fijas (§1.1 Paso A), chunks por rect (§1.2), números de daño (§1.3),
   maíz (§1.7), topes (§4).
4. Atlas de campo con flag (§1.1 Paso B).
5. CPU: radios, pasadas, steering cacheado, `nearestEnemies` sin ordenar (§1.4).
6. Picos: colas de spawn/chunks, precalentado de FX/sonidos/etiquetas (§1.6).
7. Calidad adaptativa (§3), desactivada en smoke.
8. Una sola build de CI con A/B; comparar p95 y `slow33` antes que la media, y
   contarle a William qué se midió en simulador y qué solo puede confirmar él.
