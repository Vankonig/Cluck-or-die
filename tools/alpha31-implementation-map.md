# Cluck or Die — Mapa de implementación Alpha 3.1

Auditoría de solo lectura de `CluckOrDie/GameScene.swift` (6.657 líneas, Alpha 3 / 0.3.0)
y `tools/smoke-test.sh` (178 líneas). **No se editó código.** Todas las líneas citadas son
del archivo tal como está hoy; al insertar código se desplazan, así que cada referencia
lleva también el nombre de la función/estructura (buscar por nombre, no por número).

> **Ojo, alcance:** en el repo no hay documento de diseño 3.1 (buscado: `tools/` solo
> tiene balance/perf de Alpha 3). Este mapa dice **dónde y cómo** va cada sistema y qué
> constantes hay que crear, pero los **números finales** (rangos exactos por gun,
> multiplicadores de Luna de Sangre, % de reducción frontal, topes de especiales…)
> tienen que venir del diseño/balance 3.1. Donde doy un número entre paréntesis es el
> valor ACTUAL del código o una sugerencia de arranque marcada como tal, no una decisión.

---

## 0. Anatomía rápida (lo que todo lo demás asume)

| Pieza | Dónde | Nota clave |
|---|---|---|
| `Palette` / `Fonts` / `FontLoader` | L27–86 | `Palette.blood` ya existe (L45). Fuentes: `Fonts.heavy`=Press Start 2P, `Fonts.demi`=VT323 |
| `Balance` (todos los números) | L100–243 | Tablas por nivel 1…5 leídas con `tableValue/tableInt` (L295–303), que clampan el índice |
| `Perf` (topes de nodos) | L251–274 | `projectileCap=90`, `fxCap=60`, `ringCap=14`, capas Z fijas 12/47/48/49 |
| `NumberPolicy`, `PendingSpawn` | L279–292 | `PendingSpawn{kind, position, resolve, xpOverride, allowElite}` |
| Vectores `vAdd/vSub/vScale/vNorm/vDistSq`, `clampD/F`, `randF`, `chance`, `formatTime` | L307–336 | `randF(low,high)` = `CGFloat.random(in: low...high)`: **crashea si low>high** |
| `GameState` `.splash/.menu/.playing/.levelUp/.paused/.ended` | L340–342 | Switches exhaustivos en `relayoutCurrentScreen` (L909) y `stateName` (L2946) |
| `EnemyKind` `.rat/.fox/.bat/.raccoon/.chef`; `MiniBossKind` como flag | L344–394 | Mini-jefes NO son casos de `EnemyKind` a propósito: no romper eso |
| `WeaponID` (10, `isGun`), `PassiveID` (5), `ChoiceKind`, `LevelChoice` | L396–429 | `ChoiceKind` **no** es `Equatable/Hashable` (importa para rerolls, §3) |
| `final class Enemy` | L430–501 | Ver campos reutilizables en §2.0 |
| `final class Projectile` | L503–532 | `Kind{.egg,.feather,.seed,.bullet,.grenade}`; ya tiene `startPosition/endPosition/flightDuration` (granada), `hitIDs/hitHayIDs`, `pierce`, `numbers` |
| `Drop` / `ChickAlly` / `TornadoUnit` / `Prop` | L534–632 | `Drop.Kind` incluye `.chest`; el cofre no caduca (L4817) |
| `final class GameScene` + todo el estado | L636–845 | Estado de corrida L664–688, entidades L690+, buffs/eventos L762–797, ritmo L799–812, entrada L814–820, HUD L822–845 |
| Derivadas: `maxHP/playerSpeed/magnetRadius/hasteMult/armorPoints/critChance/heartChance/score` | L848–891 | `score` L873–876 (punto único para multiplicador de puntos, §5) |
| Safe area real | L877–932 | `safeTop/safeBottom` (computadas), `applySafeAreaInsets`, `relayoutCurrentScreen`, `printSafeAreaReport` |
| `didMove` (setup, args, smoke) | L935–1018 | `hudNode` z=1000 y `overlayNode` z=2000, hijos de `cameraNode`; `ambientOverlay` z=500 en cámara |
| Texturas/atlas | L1041–1288 | `tex()` atlas→suelta; `looseTex` pone `.linear` SOLO a `intro`/`splash_art` (L1053); `fieldAtlasNames` L1089–1100 (58 sprites, intro fuera) |
| FX generadas, `nearScreen`, `claimFX/releaseFX`, `addProjectile`, capas Z, calidad adaptativa | L1289–1509 | `nearScreen(point, margin:)` L1384 mide contra `cameraNode.position` |
| UI helpers | L1510–1707 | Ver §0.1 |
| HUD | L1709–1969 | `buildHUD`, `layoutHUD`, `refreshHUD`, `refreshWeaponIcons`, `showBanner` |
| Pantallas | L1971–2471 | `showSplash` 1987, `showMenu` 2057, `showHowTo` 2164, `showPause` 2210, `showLevelUpOverlay` 2272, `showEndOverlay` 2383 |
| Récords | L2473–2493 | Tupla `(time, kills, victories, score)`; claves en §5.3 |
| Mundo/partida | L2495–2738 | `prepareWorld`, `xpRequired`, `resetRunStats` (2631), `startGame` (2696), `endRun` (2715) |
| Entrada táctil | L2740–2866 | Ver §0.2 |
| Bucle `update` | L2870–2930 | Orden y secciones `measure()` en §0.3 |
| Spawn | L3076–3394 | `updateSpawning`, `drainSpawnQueue` (4/frame), `pickEnemyKind`, `spawnPosition`, `surge`, `spawnEnemy`, `spawnMiniBoss` |
| Enemigos | L3396–3855 | `updateEnemies`, `updateChef`, `updateMiniBoss`, `chargeBehaviour`, `hurtPlayer`, `separateEnemies`, `updateContactDamage` |
| Daño | L3857–4076 | `nearestEnemies` (3859), `knockbackMass` (3883), `applyDamage` (3890), números/anillos |
| Armas clásicas + proyectiles | L4078–4663 | `updateWeapons` 4080 despacha guns primero; `updateProjectiles` 4467 |
| Muertes/drops/niveles/cartas | L4665–5117 | `cleanupDead`, `dropCorn`, `updateDrops`, `gainXP`, `openLevelUp`, `rollChoices` (4879), `applyChoice` (4946), `weaponChoice` (5013) |
| **Extension Alpha 2** (mismo archivo) | L5124–6657 | Chunks/colisión, atmósfera (5594), pajares (5712), **guns (5900–6159)**, pickups/cofre (6161–6340), eventos (6342–6405), smoke (6407–6657) |

**Regla de oro de acceso:** todo lo nuevo va **dentro de `GameScene.swift`** (clase o su
extension de L5124). Casi todo el estado y los helpers son `private`; en Swift, `private`
sí es visible desde una extension del **mismo archivo**, pero un archivo nuevo
(`Alpha31.swift`) no compilaría sin rebajar decenas de `private`. No vale la pena.

### 0.1 UI helpers que hay que reusar (no inventar etiquetas a mano)

- `makeLabel(_:size:color:font:align:)` L1562 — reescala Press Start ×0,68 / VT323 ×1,38
  (`resolvedFontSize` L1530) y **recorta líneas pixel que no caben en pantalla**.
  `verticalAlignmentMode = .baseline` siempre.
- `place(_:at:)` L1548 — coloca por **centro óptico de la tinta**. Toda etiqueta nueva
  se posiciona con `place`, nunca con `label.position =` (si no, sale torcida, que es
  justo el bug que arregló Alpha 2.2). Excepción existente: mover una ya colocada en X
  (`killsIcon`, L1865).
- `makeTextBlock(_:size:color:font:align:maxWidth:maxHeight:topAnchored:)` L1612 — wrap
  propio monoespaciado; si no cabe en `maxHeight` baja la fuente. Para textos largos.
- `makePanel(width:height:fill:stroke:radius:lineWidth:)` L1644 — `SKShapeNode` con
  `max(10, …)` (red anti-crash de tamaños negativos) + marco interior si >70×44.
- `makeButton(id:text:width:height:fill:fontSize:textColor:)` L1667 — **se registra solo**
  en `buttons` (L1682) y encoge la fuente si el texto no cabe. Devuelve el contenedor;
  hay que darle `position`/`zPosition` y añadirlo a `overlayNode`.
- `makeBar/setBar/fillBar` L1686–1707, `setText` L1834 (solo escribe si cambió: cada
  escritura en `SKLabelNode` re-rasteriza), `showBanner(_:sub:color:)` L1943,
  `dimScreen(alpha:)` L1978, `clearOverlay()` L1973 (borra hijos **y** `buttons`).
- Sprites: `makeSprite(name, size:)` / `makeSprite(name, width:height:)` L1365–1373,
  `makeAspectSprite(name, width:/height:)` L5160–5182, `fxSprite(...)` L1355,
  `softDiscTexture()/ringTexture(thin:)` L1315–1341, `makeShadow(width:)` L1375.
- Safe area en pantallas: patrón repetido `h/2 - max(safeTop, 18o20) - X` arriba y
  `-h/2 + max(safeBottom, 16) + X` abajo (menú L2093/2148, cartas L2379, HUD L1793–94).
  Coordenadas de overlay/HUD: origen en el **centro de pantalla** (hijos de cámara,
  `anchorPoint` 0,5/0,5). Nada de insets laterales hoy (`safeInsets.left/right` se
  guardan pero no se usan; en vertical no hace falta).

### 0.2 Entrada táctil y nombres/ids (no hay `node.name` en todo el juego)

Verificado por grep: **ningún `.name =`** en GameScene/App/SoundEngine. El sistema es:

- `buttons: [(id: String, node: SKNode)]` (L808, bloque Entrada). `makeButton`
  registra; las cartas se registran a mano: `buttons.append((id: "card\(index)", node: card))` (L2360).
- `handleButtonTap(at:)` L2821: recorre `buttons.reversed()` (el último añadido manda),
  `calculateAccumulatedFrame().insetBy(dx: -8, dy: -8)` — ojo: el frame acumulado incluye
  hijos y la **escala/alpha de la animación de entrada** de las cartas (0,92→1,0, L2363).
  Un botón nuevo que se solape con una carta y se añada después le roba el toque.
- `activate(_ id: String)` L2832: ids vivos = `"play"`, `"restart"`, `"resume"`, `"menu"`,
  `"how"`, `"back"`, `"mute"` y `default:` con `id.hasPrefix("card") && state == .levelUp`.
  **Ids nuevos propuestos:** `"reroll"`, `"modeNormal"`, `"modeBlood"` (o `"modeToggle"`).
  Que ninguno empiece por `"card"`.
- `touchesBegan` L2742: splash→`finishSplash()`; si `state != .playing`, primero botones
  y, **si ningún botón y estamos en menú sin how-to, cualquier toque es PRESS START**
  (L2752–2755). Esto es lo que hace viable el selector de modo sin tocar el flujo (§5.1),
  y también el riesgo: un selector dibujado pero no registrado en `buttons` empezaría
  la partida al tocarlo.
- En `.playing` no hay botones de overlay: pausa por frame de `pauseButton` (L2760) y
  joystick en el resto. Las flechas offscreen (§4) deben ser **no interactivas** y no
  entrar en `buttons`.

### 0.3 Bucle y dónde enganchar updates nuevos

`update(_:)` L2870: `dt` clampado a 0,05; si `state != .playing` retorna (el overlay de
cartas/pausa congela el mundo vía `worldNode.isPaused = true` **y** este guard).
Orden medido con `measure("…")` (secciones `hud/env/ene/arm/pro/dro` + `act/fin`):
`updateSmoke` → `elapsed += dt` → `updateBuffTimers` (hud) → `updateEvents` (env) →
`updatePlayer` (hud) → `updateSpawning` (env) → `updateEnemies` (ene) → guard estado →
`updateWeapons` (arm) → `updateProjectiles` (pro) → `updateDrops`+`cleanupDead` (dro) →
`updateContactDamage` (dro) → cámara/suelo/`updateEnvironment` (env) → `refreshHUD` (hud)
→ cofre pendiente / niveles pendientes (en smoke se anulan, L2920–2929).

Enganches 3.1: comportamientos dentro de `updateEnemies` (ene); flechas al final de
`refreshHUD` o justo después dentro del mismo `measure("hud")` (la cámara ya se movió ese
frame, importante para que no tiemblen); nada nuevo fuera de un `measure` o el CLUCK_PERF
deja de sumar.

### 0.4 Estado de corrida: el checklist que nadie puede saltarse

Toda variable nueva **de corrida** tiene que resetearse en `resetRunStats()` (L2631–2694)
y, si es un nodo del mundo, limpiarse en `prepareWorld()` (L2497–2577, que hace
`worldNode.removeAllChildren()` y vacía arrays/contadores). `startGame()` = `prepareWorld`
+ `resetRunStats` + overlay/HUD + 3 ratas + banner. `activate("menu")` también hace
`prepareWorld + resetRunStats + showMenu` (L2844–2846): si el modo seleccionado viviera
en `resetRunStats`, salir al menú lo borraría (ver §5.2, separación selección/corrida).

---

## 1. Rangos reales de guns (adquisición, vida, falloff, punto ciego, pajares/jefes)

### 1.1 La mentira actual, medida

Solo la escopeta tiene tabla de rango (`Balance.shotgunRange` L191: 235…320). El resto
son literales en cada `updateX`, y adquisición ≠ alcance del proyectil:

| Gun | Adquisición hoy | Vida × velocidad | Alcance real desde el pollo* |
|---|---|---|---|
| Escopeta `updateShotgun` L5956 | `aimedPoint(range: range + 50)` (285…370) | `life = (range + randF(-30,40))/speed`, speed 720–820 | range−30…+40 **+40 de boca** → dispara a cosas que los perdigones a veces no alcanzan |
| Rifle `updateRifle` L5983 | `aimedPoint(range: 640)` literal | 0,85 s × 1020 = 867 | ~907: la bala vive 267 pt más de lo que el ojo ve (atraviesa y pega fuera de pantalla) |
| Minigun `updateMinigun` L6001 | `aimedPoint(range: 540)` | 0,68 × 900 = 612 | ~652 |
| Lanzahuevos `updateLauncher` L6019 | `aimedPoint(range: 580)` | arco a `endPosition` exacto, `flightDuration` 0,72+0,09·i, `life=2,0` | 580 al objetivo principal; granadas extra pueden caer fuera (ver 1.5) |
| Overlay del arma `updateGunOverlay` L6130 | `aimedPoint(range: 580)` cada 0,08 s | — | El cañón apunta a 580 aunque la gun mostrada sea la escopeta de 235: con rangos reales hay que pasarle el rango de `shown` o se lee mal |

\* `fireBullet` (L5902) nace a **40 pt del pollo** en la dirección del tiro
(`vScale(direction, 40)`, L5907) y `life` cuenta desde ahí. Cualquier "rango R" de diseño
debe definirse **desde el pollo** y la vida salir de `(R - 40) / speed`, o documentar que
R es desde la boca. Recomendado: desde el pollo, que es lo que el jugador percibe y lo que
mide la adquisición.

Otros hechos que condicionan el diseño:

- `updateProjectiles` caso `.bullet` (L4565–4615): subpasos de ≤9 pt, rejilla de enemigos
  radio 70, impacto si `dist ≤ enemy.radius + 9`; luego pajares (`hay.radius + 6`);
  `pierce` se gasta igual con enemigo que con pajar. La muerte por `life` se comprueba
  **antes** de mover (L4470–4474): una bala puede pasarse hasta un frame (~17 pt rifle)
  del rango nominal. Si el rango tiene que ser exacto al punto, no basta `life`: hay que
  cortar por distancia recorrida en el bucle de subpasos (ver 1.3).
- Bloqueadores (L4639–4655): granero/árbol/roca/pozo/tractor paran balas
  (`isInsideProjectileBlocker`, L5562); cercas y faroles no; granada vuela por encima.
  La adquisición **no** comprueba línea de visión: con rangos largos se seguirá
  disparando a un granero si el más cercano está detrás. Fuera de alcance 3.1 salvo que
  el diseño lo pida; si lo pide, el sitio es `aimedPoint` con muestreo de
  `isInsideProjectileBlocker` cada ~40 pt (coste: se llama por gun lista + overlay 12,5/s;
  aceptable, pero no por bala).
- Cooldown de "sin objetivo": 0,10/0,10/0,08/0,14 s (reintento), no el cooldown entero.
  Mantener el patrón: con punto ciego, "solo hay enemigos dentro del punto ciego" =
  sin objetivo = reintento corto, no disparo al aire.
- `updateWeapons` (L4080) baja cooldowns con `hasteMult` (café) y despacha guns en orden
  escopeta/rifle/minigun/lanzahuevos. `ready(_:)` L4096.

### 1.2 Constantes a crear en `Balance` (junto a cada gun, L187–206)

Una sola fuente de verdad por gun. Forma recomendada (tablas por nivel solo si el rango
crece con el nivel; si es fijo, escalar y menos ruido):

```swift
// por gun: rango de adquisición = alcance, falloff y suelo de daño
static let rifleRange: [Double] = [...]        // o Double si no escala
static let rifleFalloffStart: Double = 0.55    // fracción del rango sin pérdida
static let rifleFalloffMin: Double = 0.45      // multiplicador al final del rango
static let minigunRange / minigunFalloffStart / minigunFalloffMin
static let shotgunFalloffStart / shotgunFalloffMin   // shotgunRange ya existe
static let launcherRange: Double = ...
static let launcherMinRange: Double = ...      // punto ciego
static let gunMuzzleOffset: CGFloat = 40      // hoy literal en fireBullet L5907
```

Y un accesor único para no repetir switches (en la extension, cerca de las guns):

```swift
func gunRange(_ id: WeaponID) -> CGFloat          // nivel actual vía weaponLevel
func gunFalloff(_ id: WeaponID) -> (start: CGFloat, minMult: Double)
```

`switch` sobre `WeaponID` tiene 10 casos: usar `default:` para las no-guns o el compilador
exige exhaustividad (riesgo de compile típico, §8). Los textos de carta
(`weaponChoice` L5056–5079, casos `.escopeta/.rifle/.minigun/.lanzahuevos`) deberían leer
estas constantes si mencionan alcance, para que la carta no mienta.

### 1.3 Falloff: estado en `Projectile` y punto de aplicación

Añadir a `Projectile` (L503–532), con defaults que dejen huevos/plumas/semillas intactos:

```swift
var origin: CGPoint = CGPoint.zero        // posición del pollo AL DISPARAR (fija)
var maxRange: CGFloat = 0                 // 0 = sin límite/falloff (clásicas)
var falloffStart: CGFloat = 0             // pt desde origin
var falloffMin: Double = 1.0              // multiplicador en maxRange
var travelled: CGFloat = 0                // solo si se corta por distancia exacta
```

- `fireBullet` (L5902) gana parámetros con default (`range: CGFloat = 0, falloffStart:…,
  falloffMin:…`) para no tocar firmas de otros llamantes (solo la llaman las 3 guns de
  bala, pero el default hace el diff seguro). Dentro: `bullet.origin = playerNode.position`
  (**no** la boca), `life` derivado si `range > 0`: `Double(max(0, range - 40)) / Double(speed)`
  más un frame de gracia si el corte real es por distancia.
- Helper puro junto a las guns:

```swift
func falloffMult(_ p: Projectile, at point: CGPoint) -> Double
// d = vDist(p.origin, point); si maxRange<=0 o d<=falloffStart -> 1
// t = clampD(Double((d - falloffStart) / max(1, maxRange - falloffStart)), 0, 1)
// return 1 + (falloffMin - 1) * t
```

  Ojo tipos: `CGFloat/Double` no se mezclan; convertir explícito (el código ya lo hace en
  todas partes, p. ej. L5974).
- Aplicación: en `.bullet`, L4584 `applyDamage(enemy, projectile.damage * falloffMult(...), …)`
  y L4608 `damageHay(hay, projectile.damage * falloffMult(...))`. Decisión de diseño a
  confirmar: ¿falloff también a pajares? Recomendado sí (una regla, sin excepciones que
  explicar), sabiendo que `damageHay` solo pinta número si `amount >= 7` (L5759): la
  minigun lejana dejará de pintar números en pajares, que está bien.
- **Pierce sale gratis y bien:** cada enemigo atravesado está más lejos del origen, así
  que el falloff por distancia ya castiga el segundo/tercer impacto sin contador extra.
  Si el diseño quiere además pérdida por atravesado, es otro campo
  (`pierceFalloff`) aplicado sobre `hitIDs.count`, pero no lo mezcles sin pedirlo.
- Críticos: `applyDamage` (L3890) aplica varianza 0,92–1,10 y crítico ×2 **después** de
  recibir `amount`, así que el falloff antes de llamar es el orden correcto.
- Corte exacto (opcional pero recomendado si "rango real" va en serio): en el `while` de
  subpasos (L4572), acumular `projectile.travelled += step` y morir si
  `travelled >= maxRange - 40` (con `maxRange > 0`). Coste cero, y la bala muere donde
  dice la tabla aunque el frame sea largo. Escopeta: el `randF(-30, 40)` por perdigón es
  sabor; si se conserva, que sea variación de `maxRange` por perdigón declarada en
  Balance (`shotgunRangeJitter`), no un literal escondido, y que la adquisición use el
  rango nominal (no `+50`).
- Feedback visual barato (si el diseño lo quiere): bajar `node.alpha` de la bala en el
  último tramo de falloff. Es una escritura por bala y frame; con ≤90 proyectiles es
  asumible, pero solo si `maxRange > 0` y solo cuando cambia de tramo… en la práctica,
  escribir alpha cada frame en ≤40 balas no es el cuello de botella; los `SKLabelNode` sí.

### 1.4 Adquisición: `aimedPoint` necesita mínimo y criterio de jefe

`aimedPoint(range:)` (L5734–5747) hoy: enemigo más cercano ≤range (`nearestEnemies`),
pajar más cercano ≤range (`nearestHay` L5714), y la regla de pajares de Alpha 3:
pajar gana si no hay enemigo, si el enemigo está a >`hayEnemyRange` (340), o si el pajar
está a ≤`hayCloseRange` (175) y es lo más cercano. Problemas con rangos reales:

1. **Sin `minRange`** no hay punto ciego posible: el más cercano siempre es el de dentro.
2. `hayEnemyRange = 340` fijo interactúa raro: un rifle de 640 con un zorro a 400 y un
   pajar a 300 dispara al pajar (enemigo >340). Con rangos por gun, ese 340 debería ser
   relativo o al menos revisado por gun.
3. **Jefes sin prioridad:** el objetivo es el más cercano, punto. Un mini-jefe a 350 con
   una rata a 200 no recibe ni un tiro de rifle; y un pajar pegado (≤175) le roba el
   fuego a El Chef a 300. Puede ser diseño válido ("el pollo se defiende primero"), pero
   si 3.1 pide que las guns respeten jefes, hay que decirlo aquí.

Cambios mínimos y compatibles:

- `nearestEnemies(to:maxDistance:count:excludingID:)` (L3859): añadir
  `minDistance: CGFloat = 0` y filtrar `d < minSq` en el bucle (L3869–3871). Default 0 =
  ningún llamante actual cambia (picotazo, huevos, pollitos, overlay, smoke…).
- `nearestHay(to:maxDistance:)` (L5714): mismo `minDistance: CGFloat = 0`.
- `aimedPoint(range:minRange:preferBoss:)` con defaults `minRange: 0, preferBoss: Bool = false`:
  - Si `preferBoss` y hay `boss`/`activeMiniBoss` vivos dentro de `[minRange, range]`,
    devolver su posición antes que pajar (y según diseño, antes que el más cercano o
    solo antes que el pajar: **decisión a confirmar**; recomendado: el jefe gana al
    pajar siempre, y al enemigo común solo en rifle/lanzahuevos, que son las de
    "objetivo gordo"; escopeta/minigun siguen al más cercano).
  - La regla de pajar se evalúa con las distancias ya filtradas por `minRange`.
- Devolver solo `CGPoint?` se queda corto si el llamante necesita saber *qué* es
  (p. ej. lanzahuevos quiere enemigos para las granadas extra, §1.5). Opción limpia sin
  romper llamantes: tipo nuevo `enum AimTarget { case enemy(Enemy), hay(Prop) }` +
  `aimedTarget(...) -> AimTarget?`, y `aimedPoint` queda como envoltorio de 3 líneas.
  Si no se necesita, no lo hagas: menos superficie.

### 1.5 Lanzahuevos: punto ciego de verdad

`updateLauncher` L6019–6068. Tres sitios, no uno:

1. Objetivo principal: `aimedPoint(range: launcherRange, minRange: launcherMinRange, …)`.
   Sin objetivo → `cooldowns[.lanzahuevos] = 0.14` y fuera (patrón actual L6022–6025).
2. Granadas extra (`count` 1…3): hoy `others = nearestEnemies(…, maxDistance: 580, count: count + 2)`
   y `landing = others[i].position` (L6028–6033). Bugs latentes que 3.1 debe arreglar de
   paso: `others[0]` puede no ser el objetivo principal (si el principal era un pajar o
   un jefe preferido, los índices se descuadran y dos granadas pueden caer en el mismo
   bicho), y nadie excluye el punto ciego. Arreglo: pedir
   `nearestEnemies(…, minDistance: launcherMinRange, maxDistance: launcherRange, count: count + 2)`,
   filtrar el ya elegido por `id` si era enemigo, y consumir en orden.
3. Relleno aleatorio (L6035): `target + randF(-110,110)²` puede caer dentro del punto
   ciego, fuera de rango o encima del pollo. Hay que proyectar el punto al anillo
   `[minRange, range]` desde el pollo (clamp de la distancia conservando dirección; si la
   dirección es ~cero, usar la del objetivo principal). Helper reutilizable:
   `clampToAnnulus(_ point: CGPoint, center: CGPoint, min: CGFloat, max: CGFloat) -> CGPoint`.

Semántica a dejar escrita en el código: el punto ciego es de **puntería**, no de daño.
`explodeGrenade` (L6070) daña en `explosionRadius` (105…170) + radio del enemigo: una
granada que cae a `minRange` seguirá pegando a quien esté dentro del punto ciego si el
radio alcanza. Si `minRange` sugerido ≈ 170–200 y el radio N5 es 170, el punto ciego casi
desaparece a nivel alto; que balance lo sepa antes de fijar el número. La diana en el
suelo (L6043–6055, `ringTexture(thin:)`, z=5) ya comunica dónde cae; no hace falta UI nueva.
¿Falloff en granada? Recomendado no: su identidad es área fija donde cae; si el diseño
quiere caída por distancia al centro de la explosión, el sitio es `explodeGrenade`
L6080–6087 (distancia enemigo↔centro), no el proyectil.

### 1.6 Riesgos de esta parte

- Rangos más cortos que 340 (`hayEnemyRange`) o que el spawn: los enemigos nacen fuera de
  pantalla (`spawnPosition` L3201, margen 80 + hasta 130 extra). Una gun de 300 en un
  iPhone alto (mitad de alto ~430 pt) no dispara a lo que se ve arriba/abajo: es correcto
  si es la identidad (escopeta), frustrante si pasa por accidente en rifle/minigun.
- `updateGunOverlay` con rango de la gun mostrada: si la mostrada es escopeta y no hay
  nada a 235, el cañón sigue al movimiento aunque el rifle esté disparando a 600
  (`gunFired` pisa `gunAngle` al disparar, L5923, así que se corrige solo a cada tiro).
- Chunks: el comentario de L5246 asume que `aimedPoint` busca a ≤580 para justificar el
  anillo de chunks cargados. **Si algún rango 3.1 supera ~640, revisar `updateChunks`
  (L5239)**: un pajar a 700 puede no existir aún como `Prop` y la adquisición lo ignora
  (no crashea; simplemente no está). Enemigos no dependen de chunks.

---

## 2. Comportamientos por especie + topes de especiales

### 2.0 El terreno: qué ya existe y qué muerde

`updateEnemies(dt:)` L3398–3542, por enemigo vivo: edad, flash, knockback con frenado,
teletransporte si >1500 pt (no Chef/mini-jefes, L3424), `direction = vNorm(toPlayer)`,
despacho de comportamiento (mini-jefe L3432 / `switch kind` L3437: murciélago ondula,
Chef, `default: break`), `onScreen` (L3453), steering con caché (L3464–3479), movimiento
+ `resolveCollision` si no vuela (L3480–3487), y si está en pantalla: animación por
distancia, facing, Z cuantizada, barra de vida. Al final: `rebuildEnemyGrid()`,
`separateEnemies()`, reproyección de los movidos por separación.

Reutilizable tal cual:

- **Campos de carga en `Enemy`** (L478–483 aprox.): `chargeTimer` (default 5,0),
  `telegraphTimer`, `chargeTimeLeft`, `chargeDirection`, `summonTimer`. Hoy los usan El
  Chef y los mini-jefes; un zorro/murciélago **común** puede usarlos sin colisión porque
  el despacho de L3432 manda a los mini-jefes por otra rama. No crear una máquina de
  estados paralela: el propio código presume de "temporizadores claros, sin máquina de
  estados frágil" (L3603).
- **`chargeBehaviour(_:dt:direction:distance:every:telegraph:chargeSpeed:chargeTime:minRange:maxRange:)`**
  L3699–3727: esperar → temblar (`sprite.position.x = randF(-3,3)`, velocidad 0) →
  línea recta con dirección **bloqueada al final del telégrafo** (L3714: captura
  `direction` de ese frame, o sea que durante el tembleque aún te sigue con la mirada y
  se compromete al salir). Devuelve la velocidad del frame y muta `direction` por `inout`.
  Zorro Alfa: cada 6 s, telégrafo 0,5, 380 pt/s × 0,55 s, 150–520. Murciélago Mayor:
  7 s / 0,45 / 420 × 0,5 / 140–560, con la complicación de L3632–3639 (solo entra si ya
  está cargando o le toca, para poder ondular el resto del tiempo).
- Stats base en `spawnEnemy` L3260–3277: rata HP15 vel 98–118 daño7 r15; zorro 38 /
  152–168 / 13 / r20; murciélago 22 / 176–192 / 10 / r17; mapache 122 / 76–88 / 19 / r26.
  Pollo: 228 pt/s sin dash (L149). **Todo especial tiene que ser esquivable andando**:
  es la regla escrita en L3605–3606 y la razón de los telégrafos de 0,45–0,7 s.

Trampas concretas (todas verificadas en el código):

1. **`onScreen` se calcula DESPUÉS del comportamiento** (L3453 vs L3432–3448). Si un
   especial exige "solo en pantalla", `enemy.onScreen` ahí es el del frame anterior
   (y `true` al nacer, default L466). O se acepta un frame de retraso (invisible) o se
   sube el cálculo de `onScreen` antes del despacho — es un `nearScreen` barato y el
   comentario de L3450 ya dice "se sabe ANTES de gastar"; subirlo es el arreglo limpio.
2. **`chargingStraight` solo cubre mini-jefes** (L3464: `enemy.miniBoss != nil && chargeTimeLeft > 0`).
   Sin extenderlo, un zorro común en salto pasaría por el steering cacheado y la línea
   telegrafiada se curvaría. Extender a `enemy.chargeTimeLeft > 0` a secas (El Chef hoy
   sí hace steering en embestida vía L3466 — ojo: cambiar eso cambia al Chef; si no se
   quiere tocar, la condición es `(enemy.miniBoss != nil || enemy.kind == .fox || enemy.kind == .bat) && …`,
   pero mejor decidirlo a propósito y comentarlo).
3. **Caché de steering rancia al salir del especial:** `steerCached` se recalcula cada
   0,12 s (L3470–3478). Tras 0,5 s de salto en línea recta, `steerTimer` siguió bajando
   solo si entró en la rama… en realidad si `chargingStraight` salta la rama entera,
   `steerTimer` no baja y al volver puede usar una dirección de hace medio segundo
   durante hasta 0,12 s. Arreglo de una línea: al terminar telégrafo/carga,
   `enemy.steerTimer = 0`.
4. **La animación pisa `sprite.position.y` cada frame en pantalla** (murciélago 9,
   terrestres 0; L3495–3504) y `zRotation`. Un salto que escriba `sprite.position.y` en
   el comportamiento **no se verá**: hay que guardar la altura en un campo
   (`enemy.leapHeight`) y sumarla en el bloque de animación. Igual con escala: L3513–3514
   reescribe `xScale/yScale` desde `baseScaleX/Y` cada frame; cualquier squash del
   especial va como factor en un campo o se aplica ahí.
5. **Separación y contacto no saben de especiales:** `separateEnemies` (L3760) empuja a
   todos por igual (salvo jefes, que empujan ellos); un zorro en el aire seguirá siendo
   empujado por la horda y empujándola. `updateContactDamage` (L3788) usa
   `enemy.damage` y radio en el suelo: si el salto debe pegar más (o no pegar hasta
   aterrizar), hay que decirlo ahí o con un multiplicador transitorio en el enemigo.
6. **Colisión con props durante el salto:** terrestres pasan `resolveCollision`
   (L3482–3485). Un zorro que "salta" pero se desliza contra una cerca se lee mal; uno
   que vuela sobre el granero rompe la promesa de usar el campo de escudo (how-to L2183).
   Decisión de diseño: recomendado que el salto **respete sólidos** (como la embestida
   del Zorro Alfa, comentario L3461–3463) y que la altura sea solo visual; si se quiere
   que cruce cercas, `resolveCollision` no distingue tipos de prop hoy (L5492) y habría
   que parametrizarlo — más trabajo del que parece.
7. **Knockback durante telégrafo/carga:** se aplica antes del comportamiento
   (L3413–3416) siempre. Un cacareo puede sacar al zorro de su línea telegrafiada; eso
   es bueno (contra-juego), pero el anillo/marca del telégrafo, si es un nodo en el mundo
   como el `stompRing` del Mapache (L3681–3688), se quedaría atrás. O la marca es hija
   del nodo del enemigo, o se reposiciona cada frame, o no hay marca en el suelo.
8. **Muerte a mitad de especial:** `cleanupDead` ya limpia `stompRing` (L4673). Todo nodo
   de telégrafo nuevo necesita el mismo trato o quedarán anillos huérfanos en el campo.

### 2.1 Estado nuevo (mínimo)

En `Enemy`, además de reusar los campos de carga:

```swift
var leapHeight: CGFloat = 0          // altura visual actual (salto/picado), la suma la animación
var specialCooldown: Double = 0      // si no se reusa chargeTimer tal cual (ver abajo)
var facingVector: CGPoint = CGPoint(x: 1, y: 0)  // hacia dónde mira, 2D (mapache, §2.4)
var packID: Int = 0                  // 0 = sin manada (ratas, §2.5)
var packSlot: Int = 0
var telegraphNode: SKNode? = nil     // marca reutilizable, hija del nodo (o nil si solo tiembla)
```

Recomendación: **reusar `chargeTimer/telegraphTimer/chargeTimeLeft/chargeDirection`** y
no crear `specialCooldown`, para que `chargeBehaviour` sirva tal cual. Solo hay que
inicializar `chargeTimer` al nacer para comunes (hoy default 5,0 para todos; en
`spawnEnemy`, junto al `steerTimer` escalonado por id de L3320: `chargeTimer = base + Double(enemy.id % 7) * 0.35`
o aleatorio en rango, para que la primera oleada no salte al unísono). Los élites:
decidir si hacen especial (recomendado sí, mismo comportamiento; su `knockbackMass` 0,4
y tamaño ya los distinguen) — pero que cuenten para el tope.

En la escena (contadores de especiales, §2.6) y en `Balance` (por especie:
`foxLeapEvery/Telegraph/Speed/Time/MinRange/MaxRange/Height`, `batDive…`,
`raccoonFrontalMult/FrontalCos`, `ratPackSize/PackChance/PackSpread`, topes).

### 2.2 Zorro: salto telegrafiado

- Sitio: `switch enemy.kind` de L3437, caso `.fox` nuevo (hoy cae en `default`).
  Estructura espejo del Murciélago Mayor (L3632): si está en telégrafo/carga o le toca y
  hay hueco en el tope → `chargeBehaviour(...)` con números de zorro común (más flojos
  que el Alfa: telégrafo más largo o salto más corto; sugerencia de arranque, no diseño:
  cada 5–7 s, telégrafo 0,45, ~460 pt/s × 0,38 s ≈ 175 pt de salto, rango 140–340).
  Si no, persecución normal y `chargeTimer -= dt` a mano (ojo con el doble descuento:
  `chargeBehaviour` ya baja `chargeTimer` en su rama final, L3721; el patrón del
  Murciélago Mayor evita llamarlo cuando no toca y descuenta fuera, L3639 — copiar ese
  patrón entero, no mezclar).
- Altura: con `chargeTimeLeft > 0`, `t = 1 - chargeTimeLeft/chargeTime`,
  `leapHeight = sin(t * .pi) * Balance.foxLeapHeight` (parábola como la granada,
  L4627 usa `4t(1-t)`; usar la misma forma por consistencia). En telégrafo, agachada:
  `leapHeight = -4` o factor de escala Y si se añade el campo. Al terminar, 0.
  Para calcular `t` hace falta la duración total: o se lee de Balance (constante por
  especie, suficiente) o se guarda `chargeDuration` al salir. Constante y listo.
- Sombra: `enemy.shadowNode` ya existe (L3322–3325). Encogerla con la altura vende el
  salto; pero su tamaño base no está guardado — guardar `shadowBaseWidth` al nacer o
  escalar con `setScale` relativo (la sombra nace a escala 1: `shadow.setScale(1 - k)`
  funciona si nadie más la escala; verificar que `applyEnemyDepth` solo toca Z, L1434).
- Aterrizaje: si el diseño quiere premio/castigo (pausa de recuperación 0,3 s, polvito),
  la recuperación es otro temporizador o `chargeTimer` corto con velocidad reducida…
  limpio: `var recoverTimer: Double = 0` en `Enemy`, se pone al acabar la carga y el
  comportamiento devuelve `enemy.speed * 0.35` mientras dure. El polvito: `spawnSmoke`
  (L5857) ya pasa por `claimFX` y `nearScreen`; con tope de especiales bajo, es barato.
- Sonido: `chargeBehaviour` toca `"horn"` al salir (L3717) — para un zorro común cada
  pocos segundos y varios a la vez, un cuerno de jefe es demasiado. Parametrizar
  `chargeBehaviour(..., sound: String? = "horn", volume:…)` o un flag `quiet: Bool`.
  Revisar qué sonidos existen en `SoundEngine` antes de inventar nombres (un nombre
  inexistente probablemente no crashea, pero tampoco suena).

### 2.3 Murciélago: picado

- Sitio: caso `.bat` L3438–3442 (hoy solo ondula: perpendicular × `sin(age*6.5+phase)*0.85`).
  Mismo patrón que el Mayor: picado si toca + tope + rango; si no, ondulación actual.
  El murciélago ya vuela sin colisión (L3482) y sin steering (L3465), así que el picado
  es el especial más fácil: línea recta bloqueada, más rápido que su 176–192
  (sugerencia: ~430 × 0,42 s), y `leapHeight` en negativo/positivo según se lea
  (sube en el telégrafo, baja en picado: su `sprite.position.y` base es 9, L3497).
- Que el picado **sobrepase** al pollo es la gracia (dirección bloqueada ya lo hace) y la
  recuperación (giro lento 0,4 s) es la ventana de castigo. Sin recuperación, un
  murciélago que pica cada 6 s es solo un murciélago más rápido.
- Oleadas: `surge` (L3219) mete 18/26 murciélagos en anillo a las 2:00 y 7:00. Con el
  tope de especiales (§2.6) y `chargeTimer` inicial escalonado, la nube no pica a la vez;
  sin tope, esto es una escopeta de murciélagos. El tope no es opcional.

### 2.4 Mapache: reducción frontal — el cambio con más superficie

Hoy **no existe** ni dirección de mirada 2D ni origen del daño:

- `facingSign` es solo X (para voltear el sprite, L3511–3513). Añadir `facingVector` y
  actualizarlo en `updateEnemies` con la dirección de persecución **antes** del steering
  (la de `vNorm(toPlayer)`, L3429: el mapache "mira" al pollo aunque esté rodeando un
  granero; si se usa la dirección steered, el frontal gira con los rodeos y se siente
  injusto). Suavizar el giro (lerp con `dt`) si se quiere que flanquear tenga ventana;
  si mira al pollo al instante y siempre, **todo el daño dirigido del pollo es frontal
  por definición** y la mecánica se reduce a "el mapache tiene más HP contra guns".
  Este es EL punto de diseño a resolver: o el frontal es un cono estrecho con giro lento
  (flanquear andando funciona), o la reducción es solo contra proyectiles directos y el
  área/trasera de explosiones es la respuesta. El mapa soporta ambos; los números no.
- `applyDamage(_:_:knockback:canCrit:numbers:)` (L3890) no sabe de dónde viene el golpe.
  Añadir `from source: CGPoint? = nil` (posición del origen del daño) y, dentro, si
  `enemy.kind == .raccoon && enemy.miniBoss == nil` (¿también el Blindado? decisión:
  recomendado **no** en 3.1 o con su propio multiplicador, porque su HP 6.800 ya está
  calibrado) y hay `source`: `toSource = vNorm(source - enemy.position)`;
  si `dot(toSource, facingVector) > Balance.raccoonFrontalCos` (p. ej. cos 65° ≈ 0,42),
  `amount *= Balance.raccoonFrontalMult`. No hay `vDot` en los helpers: añadirlo junto a
  L307–320.
- Llamantes a actualizar con `from:` (grep `applyDamage(`): bala L4584 (origen =
  `projectile.origin` nuevo o posición de la bala antes del impacto; **el origen del
  disparo** es lo justo para pierce), granada L6084 (centro de explosión), huevo L4210
  (centro), cacareo L4309 (pollo), tornado L4456 (centro del tornado), pluma L4547
  (posición de la pluma), semilla de pollito L4508, picotazo L4145 (pollo), bomba L6277
  (pollo). Con default `nil` = sin reducción, se puede ir arma por arma; pero hay que
  decidir la lista completa a propósito (sugerencia: directos sí —bala, semilla,
  picotazo, pluma—; área no —granada, huevo, cacareo, tornado, bomba—: así el mapache
  enseña a cambiar de herramienta, no solo a caminar en círculo).
- Feedback obligatorio o el jugador creerá que es un bug: chispa (`spawnSpark` L5884,
  ya con `claimFX`) en el punto de impacto y/o número de daño en gris/cian. El número se
  pinta dentro de `applyDamage` (L3923–3930) con color por crítico; un `var wasFrontal`
  local puede cambiar el color sin tocar la política de números. Cuidado con el
  presupuesto: la minigun contra un mapache frontal no debe pintar chispa por bala sin
  pasar por `claimFX` (spawnSpark ya lo hace) ni números fuera de `NumberPolicy`.
- Knockback: `knockbackMass` mapache 0,35 (L3886). Si el frontal también reduce empuje,
  es en el mismo sitio (L3910), pero no lo des por hecho.

### 2.5 Ratas: manadas (packs)

Dos mitades: **nacer juntas** y **moverse como manada**. La primera da el 80 % de la
sensación con el 20 % del riesgo.

- Nacimiento: `updateSpawning` L3141–3148 convierte el acumulador en `PendingSpawn`
  sueltos con `pickEnemyKind()` (L3171, mezcla por minuto). Opción mínima: cuando
  `pickEnemyKind` devuelve `.rat` y `chance(Balance.ratPackChance)` y queda sitio,
  encolar una manada de `ratPackSize` (p. ej. 4–6) alrededor de **un** `spawnPosition`
  (offsets en anillo/arco de 40–90 pt, `resolve: true` para no nacer en un granero),
  cobrando las ratas extra del acumulador (`spawnAccumulator -= Double(extra)`, puede
  quedar negativo y eso está bien: es deuda de spawn) o aceptando que la manada es
  presión extra si balance lo quiere. Respetar el tope en cada inserción
  (`enemies.count + spawnQueue.count < enemyCap`, como L3144/3224/6385) y
  `drainSpawnQueue` ya reparte 4/frame (una manada de 6 nace en 2 frames: perfecto).
  `PendingSpawn` (L286) gana `packID: Int = 0, packSlot: Int = 0`; contador
  `nextPackID` en la escena (resetear en `resetRunStats`); `spawnEnemy` los recibe y los
  copia. Élites en manada: `allowElite: false` para las ratas de pack (una élite ×5 HP
  en mitad de la manada rompe la lectura), salvo que diseño quiera "rata reina".
- Movimiento: **no** calcular centroides por frame con diccionarios si se puede evitar.
  Barato y efectivo: cada rata persigue `player + offset(slot)` donde el offset rota
  despacio o es fijo por slot (abanico de ±70 pt perpendicular a la dirección de
  llegada)… en la práctica, como todas persiguen al mismo pollo y `separateEnemies`
  las aparta (radio 15, minDistance ×0,82), nacer juntas ya las mantiene como grumo
  un buen rato. Si se quiere cohesión real: al principio de `updateEnemies`, un pase
  sobre `enemies` acumulando `[Int: (sum: CGPoint, count: Int)]` solo para `packID != 0`
  (≤85 enemigos, un diccionario pequeño por frame es asumible pero es allocation por
  frame; reutilizar un diccionario de escena con `removeAll(keepingCapacity: true)`),
  y mezclar dirección: `vNorm(toPlayer + (centroid - pos) * cohesion)` con cohesión
  pequeña (0,15–0,3) y solo si la rata está a >120 pt del centroide. La separación
  pelea contra la cohesión si esta es fuerte: probar con números bajos.
- Rupturas conocidas: teletransporte >1500 pt individual (L3424) deshace la manada si
  huyes (aceptable: se reagrupan al llegar, o poner `packID = 0` al teletransportar);
  knockback de cacareo las dispersa (bien, es contra-juego); si quedan <2 vivas, la
  cohesión no hace nada sola (centroide = ella misma).
- Las 3 ratas de bienvenida (`startGame` L2706), las de cocina del Chef (L3564, XP 0) y
  el smoke no pasan por `updateSpawning`: sin manada salvo que se pida. Las de cocina
  como manada sería bonito y es poner el mismo `packID` en sus `PendingSpawn`.

### 2.6 Topes de especiales

Sin tope, minuto 7 = todos los zorros saltando y todos los murciélagos picando en cadena.
Diseño recomendado:

- Contadores **recalculados por frame**, no incrementales (incremental se desincroniza
  con muertes, teletransportes y resets; es el tipo de bug que ya mordió con `cornCount`,
  ver la red de seguridad de L4750): al inicio de `updateEnemies`, contar
  `foxSpecialsActive` / `batSpecialsActive` = comunes de esa especie con
  `telegraphTimer > 0 || chargeTimeLeft > 0`. Un pase de ≤85 con dos comparaciones:
  nada. Variables de escena (no locales) porque el comportamiento las consulta y las
  sube al conceder un especial ese mismo frame.
- Concesión: solo si `active < Balance.foxLeapCap` (sugerencia 2–3; murciélago 3–4) y
  en pantalla (con margen: `nearScreen(pos, margin: 60)`; un telégrafo fuera de pantalla
  es un golpe sin aviso). Si no hay hueco, **no** resetear el cooldown entero: reintento
  en 0,25–0,5 s (`chargeTimer = 0.35`) para que el especial salga cuando se libere hueco
  sin sincronizar a todos en el mismo frame (sumar `Double(enemy.id % 5) * 0.07`).
- Mini-jefes y Chef **fuera** del tope (son uno, y su telégrafo manda). Élites dentro.
- Escalado opcional por minuto (tope +1 desde el minuto 6): si se hace, que sea una
  función `specialCap(_:)` en un sitio, no literales en cada comportamiento.
- Rendimiento: el coste real no es la lógica, son los nodos de telégrafo. Tembleque +
  agachada + sonido suave = cero nodos nuevos. Si hay marca en el suelo, que sea **una
  por enemigo reutilizada** (`telegraphNode`, creada perezosamente, hija del nodo del
  enemigo con Z compensada como la sombra — ojo `applyEnemyDepth` L1434, que reescribe Z
  de sombra/aura/barras/corona: una marca nueva tiene que entrar ahí o quedará en la capa
  de cuerpos rompiendo lotes) y nunca un `SKShapeNode` nuevo por especial (el
  `stompRing` del Mapache se lo puede permitir porque es uno cada 8 s).

---

## 3. Dos rerolls (cartas de nivel y cofre)

### 3.1 Qué hay

Un solo overlay para todo: `showLevelUpOverlay()` L2272 pinta icono/título según
`chestChoiceActive`, 3 cartas de `choices` (registradas `card0/1/2`, L2360) y una línea
de estado pegada al safe area inferior (L2377–2380). Entradas: `openLevelUp()` L4858
(descuenta `pendingLevels`, `choices = rollChoices()`) y `openChestChoice()` L6332
(`chestChoiceActive = true`, mismo `rollChoices()`). Salida: `applyChoice` L4946
(aplica, `chestChoiceActive = false`, encadena `openLevelUp` si quedan niveles o reanuda).
`rollChoices()` L4879: pool 4+4 sin duplicadas, gun garantizada si no llevas ninguna,
pesos 4/3, relleno sancocho/imán/puntos si todo está al máximo. Estado `.levelUp` para
ambos casos; el mundo está en pausa.

**Decisión a confirmar antes de codificar:** ¿2 rerolls **por corrida en total**,
compartidos entre niveles y cofres (recomendado, y es como se lee "2 rerolls
cartas/cofre"), o 2 por pantalla, o 2 de cada? El mapa asume bolsa común por corrida;
si es por pantalla, el contador se repone en `openLevelUp/openChestChoice` y todo lo
demás es igual.

### 3.2 Implementación

- Estado: `private var rerollsLeft: Int = Balance.rerollsPerRun` (2) en el bloque de
  corrida; repuesto en `resetRunStats`. Nada en `UserDefaults` (es de corrida).
- Botón en `showLevelUpOverlay`: `makeButton(id: "reroll", text: "↻ OTRA MANO (\(rerollsLeft))", …)`.
  Ojo glifos: Press Start 2P puede no tener `↻` (verificado en su día: á é í ó ú ñ ¡ ¿ ü,
  L51; `★` se usa en L3335/2419 y funciona). Seguro: texto sin símbolo raro
  (`"OTRA MANO x2"`) o `★`. Si `rerollsLeft == 0`, o no se dibuja o se dibuja apagado
  **sin registrar**… pero `makeButton` registra siempre: para apagado no interactivo,
  dibujar panel+etiqueta a mano o registrar y que `activate` lo ignore con un
  `sound.play("tap"...)` sordo. Recomendado: visible siempre (enseña que existe),
  apagado a 0, `activate` con guard.
- **El problema es el sitio.** Las cartas ocupan desde `h*0.335 - 122` hacia abajo con
  `cardHeight = clampF((h*0.835 - 202)/3, 112, 140)` (L2302) + gaps de 13, y la línea de
  estado vive a `safeBottom + 18`. En un SE eso ya va justo (comentario L2299–2301).
  Hay que **reservar** la franja del botón en la fórmula (p. ej. restar ~64 más en el
  numerador y bajar el suelo de 112 con cuidado: el detalle de carta tiene
  `maxHeight: cardHeight - 68`, L2354, y `makeTextBlock` encoge la fuente antes que
  desbordar) o poner el reroll como botón compacto a la derecha del subtítulo. Probar
  mentalmente en 375×667 (SE) y 430×932 (Max) y dejar los números en el comentario,
  como hace el resto del archivo. Que el botón no se solape con la tercera carta:
  `handleButtonTap` recorre al revés y el botón añadido después ganaría el solape.
- `activate`: caso `"reroll"` con `guard state == .levelUp, rerollsLeft > 0` →
  `rerollsLeft -= 1`, `choices = rollChoices()`, sonido/háptico, `showLevelUpOverlay()`.
  `showLevelUpOverlay` ya hace `clearOverlay()` y repinta todo (incluida la animación de
  entrada escalonada de cartas: se verá como mano nueva, que es lo que se quiere).
  No tocar `pendingLevels`, `choiceLevelShown` ni `chestChoiceActive`: el reroll es de
  la pantalla actual, y el título "quedan N" (L2290–2292) sigue siendo verdad.
- **Anti-repetición (opcional, recomendado suave):** `rollChoices` puede devolver casi
  la misma mano, sobre todo con slots llenos y pool pequeño, y gastar un reroll para eso
  quema. `ChoiceKind` no es `Equatable`: o se declara `: Equatable` (sintetiza solo:
  `WeaponID/PassiveID` son enums con raw `String`, ya `Hashable`) y se comparan
  `Set` de kinds… `Equatable` no da `Set`; declarar `Hashable` directamente también
  sintetiza. O sin tocar tipos: comparar `choices.map { $0.title }.sorted()`.
  Reintentar hasta 4 veces si la mano es idéntica y quedarse con la última (con todo al
  máximo, la mano es siempre sancocho/imán/puntos: ahí el botón debería estar apagado o
  el reroll no cobrarse — detalle de diseño que se agradece).
- HUD/pausa: enseñar rerolls restantes en `showPause` (línea de slots L2240) es una
  línea y ayuda a gastarlos. En el HUD de partida, no: no se pueden usar ahí.

### 3.3 Riesgos

- `relayoutCurrentScreen` en `.levelUp` llama a `showLevelUpOverlay` (L916): como el
  botón se construye desde `rerollsLeft`, un cambio de safe area no lo rompe ni lo cobra.
- Smoke: `smokeExerciseBossAndCards` abre cofre y elige carta (L6534–6538); añadir ahí
  un reroll antes de elegir ejercita el camino entero (§7).
- Doble toque rápido: `activate` es síncrono y repinta; dos toques en frames distintos
  cobran dos rerolls si el dedo sigue ahí… `touchesBegan` solo dispara al bajar el dedo,
  así que es doble tap deliberado. Sin protección extra.

---

## 4. Flechas offscreen (mini-jefes, cofres, El Chef)

### 4.1 Qué hay y qué falta

No existe ningún indicador de borde. Sí existen: `boss: Enemy?` y `activeMiniBoss: Enemy?`
(uno de cada, nunca dos jefes a la vez por la regla de no-apilado L3091–3134), cofres como
`Drop` `.chest` que no caducan (máx. 3 por noche, y pueden coexistir si ignoras uno),
`nearScreen(_:margin:)` L1384, cámara con suavizado `updateCamera` L3057 (lerp `dt*9`,
así que la cámara va un pelo por detrás del pollo) y shake aplicado a `worldNode.position`
(L3065), no a la cámara.

Máximo teórico de flechas: 1 jefe (mini o Chef) + 3 cofres = **4**. Pool fijo de 5 por
si acaso, creado una vez en `buildHUD`, cero allocations por frame.

### 4.2 Implementación

- Nodos: `private var edgeArrows: [SKNode] = []` + referencias a icono/flecha por índice,
  o una `final class EdgeArrow { let node; let icon: SKSpriteNode; let tip: SKSpriteNode }`
  pequeña junto a los tipos. Hijos de `hudNode` (z 1000; dentro, z ~40: sobre barras,
  bajo el banner z=50). Composición por flecha: disco/panel oscuro (`fxSprite(softDiscTexture())`
  o `SKShapeNode(circleOfRadius:)` creado **una vez** en buildHUD — shape nodes estáticos
  en HUD ya se usan: pausa L1750, slots L1917), icono del objetivo (`chest`, `chef1`, o el
  sprite del mini-jefe vía `enemyPrefix(kind) + "1"`, L5134, con su `MiniBossKind.tint`
  L375–382), y punta triangular. **No hay asset de flecha** y los glifos `▶➤` en Press
  Start son una lotería: triángulo con `CGMutablePath` + `SKShapeNode(path:)` una vez, o
  textura generada como las de `fxTexture` (L1300). La punta rota (`zRotation = atan2`),
  el icono no.
- Update: `updateEdgeArrows()` llamado al final de `refreshHUD()` (L1838) o justo después
  en el mismo `measure("hud")` de L2918 — después de `updateCamera`, para que la flecha
  use la cámara de este frame. Coste: ≤4 objetivos, aritmética y escrituras de posición;
  nada de texto (si se quiere distancia, es un `SKLabelNode` que cambia cada frame =
  re-rasterizar; como mucho, actualizarla cuando cambia el metro mostrado, estilo
  `setText`. Recomendado: sin número, pulso de escala si está lejos… o ni eso).
- Objetivos, en orden de prioridad: `boss` vivo, `activeMiniBoss` vivo,
  `drops.filter { $0.kind == .chest && !$0.dead }`. Filtrar `drops` (≤~150) por frame es
  barato pero es allocation; mejor: recorrer `drops` y recoger cofres en un array de
  escena reutilizado, o mantener `chestDrops: [Drop]` al día en `dropPickup`/`updateDrops`
  (más sitios que sincronizar: no vale la pena, el bucle simple sí).
- Geometría (coordenadas de cámara, origen centro):
  - `rel = target - cameraNode.position` (ignorar el shake de `worldNode`: ±10 pt durante
    0,25 s; si se incluye, las flechas tiemblan con el mundo, que igual hasta gusta,
    pero lo simple es ignorarlo).
  - Rectángulo útil: `halfW = size.width/2 - inset`, `halfH = size.height/2 - inset`,
    con inset ~34 y **asimetría por safe area**: arriba hay XP+vida+reloj
    (`top = h/2 - max(safeTop,14)`, filas hasta `top-96` con buffs) y abajo slots y
    barra de jefe (`bottom+24`, barra a `bottom+92`). Una flecha pegada al borde superior
    tapará el reloj si el objetivo está justo arriba. Opciones: inset superior mayor
    (~`max(safeTop,14) + 70`) y asumir que la flecha flota bajo el HUD, o inset pequeño
    y z bajo las barras. Recomendado lo primero en vertical: se lee mejor.
  - Si `|rel.x| <= halfW && |rel.y| <= halfH` (con un margen de histéresis de ~10 pt para
    que no parpadee en el borde) → oculta. Si no, proyectar al borde:
    `s = min(halfW/|rel.x|, halfH/|rel.y|)` protegiendo división por cero
    (`abs(rel.x) < 0.001` → infinito), `pos = rel * s`. Eso da la flecha en el perímetro
    del rectángulo, apuntando bien también en diagonales.
  - Icono/textura solo se escribe si cambia el objetivo asignado a ese slot (guardar una
    clave `String` por flecha: `"chef"`, `"mini-zorroAlfa"`, `"chest"`; comparar antes de
    tocar textura/tinte, mismo espíritu que `setText` y el flash de L3904).
- Visibilidad por estado: el HUD entero se oculta en menú/splash (`hudNode.isHidden`),
  pero en pausa/cartas el HUD sigue visible bajo el dim del overlay (overlay z=2000 >
  HUD 1000: las flechas quedan atenuadas, bien). Al acabar la corrida (`endRun`),
  `refreshHUD` deja de llamarse porque `update` retorna si no es `.playing`: las flechas
  se quedan congeladas bajo el overlay de fin. Ocultarlas en `endRun` y en
  `resetRunStats`/`startGame` explícitamente.
- El cofre recién caído ya tiene banner y anillo (L4701–4709); la flecha es para cuando
  la horda te echó del sitio. Color: cofre dorado (`Palette.gold`), mini-jefe su tinte o
  dorado como su barra (L1879), Chef rojo. Pulso suave con `sin(elapsed * 4)` en escala
  solo en flechas visibles: 4 senos por frame no son nada.

### 4.3 Riesgos

- `layoutHUD` (L1790) se llama en cambios de tamaño/safe area: como las flechas se
  posicionan cada frame desde `size` y safe area, no necesitan layout propio; solo que
  el pool exista antes del primer `refreshHUD` (crearlo en `buildHUD`, oculto).
- Mini-jefe que muere y deja cofre en el mismo sitio: un frame de flecha de jefe y al
  siguiente de cofre. Correcto y hasta comunicativo.
- Objetivos a >1500 pt: los jefes no se teletransportan (L3424) y el cofre no caduca:
  la flecha es exactamente la solución a "¿dónde dejé al Mapache?". Sin tope de distancia.

---

## 5. Modo Luna de Sangre (selector, récords aparte, multiplicadores, tinte, resultados)

### 5.0 La colisión de nombres que hay que desactivar primero

Ya existe un **evento** Luna de Sangre 4:30–5:30 dentro de la noche normal:
`Balance.bloodMoonStart/End/SpawnMult` (L232–234, spawn ×1,40),
`bloodMoonActive/Announced/Ended` (L778–780), `updateEvents` L6357–6373 (banner al
entrar, "LA LUNA SE CALMA" al salir), tinte rojo pulsante en `updateAmbientTint`
L5682–5686 y `if bloodMoonActive { rate *= … }` en `updateSpawning` L3138.

**No reutilizar `bloodMoonActive` para el modo** poniendo `true` toda la corrida: a las
5:30 `updateEvents` lo apagaría con banner, el ×1,40 se apilaría con el multiplicador
del modo sin que nadie lo haya decidido, y el smoke ya manipula esos flags
(L6475–6476). Modo y evento son cosas distintas con nombres distintos:

```swift
enum RunMode { case normal, bloodMoon }   // junto a GameState, L340
```

Y decisión de diseño explícita: en modo Luna de Sangre, ¿el evento de las 4:30 existe
encima (pico dentro del pico), se suprime, o se convierte en otra cosa? Recomendado:
suprimir el evento en el modo (la luna ya está roja; el pico lo dan estampidas y
mini-jefes) o mantenerlo renombrado en el banner ("¡LA LUNA MUERDE!") si balance quiere
ese diente a mitad de noche. Lo que no puede es pasar por accidente.

### 5.1 Selector en el título

`showMenu()` L2057–2162, de arriba abajo: intro a pantalla completa, velos, título a
`h/2 - max(safeTop,20) - 62`, subtítulo, línea de récord a `-h*0.135` (solo si hay
récord), PRESS START parpadeante a `-h*0.205` + hint, botones CÓMO JUGAR / SONIDO a
`-h/2 + max(safeBottom,16) + 72`, versión a `+20`.

- Dos botones segmentados (`"modeNormal"` / `"modeBlood"`) o uno que alterna
  (`"modeToggle"`). Recomendado: **dos, con el activo encendido** (fondo
  `Palette.buttonGreen` vs `Palette.darkRed`/`Palette.blood`, el inactivo
  `Palette.buttonDark` con texto `Palette.dimText`): se ve el estado sin leer, y tocar
  el ya activo no hace nada raro. `makeButton` acepta `fill` y `textColor`, suficiente;
  un marco más grueso para el activo exigiría tocar el helper (el panel es hijo sin
  referencia devuelta) — con color basta.
- Sitio: la franja entre el récord (`-h*0.135`) y PRESS START (`-h*0.205`) es estrecha
  (~0,07·h ≈ 47 pt en SE, 65 en Max) y el récord puede no existir (primera vez). Mejor
  reordenar el bloque inferior con alturas fijas desde el safe area que seguir apilando
  fracciones de `h`: p. ej. versión +20, cómo/sonido +72, selector +132, y PRESS START
  anclado sobre el selector. Es el cambio de layout más delicado de 3.1 junto al reroll:
  calcular en SE (667) y Max (932), con y sin récord, y que el arte nuevo (§6) deje esa
  zona tranquila. Textos cortos: "NOCHE" / "LUNA DE SANGRE" (Press Start es ancha;
  `makeButton` encoge la fuente si no cabe, L1676, pero dos botones de ~168 como los de
  abajo con "LUNA DE SANGRE" a 16 saldrá pequeño: quizá selector a lo ancho en dos
  mitades o texto "SANGRE" con luna… decidir con el arte delante).
- Flujo táctil: ya funciona a favor. `touchesBegan` L2752 prueba botones **antes** que
  PRESS START, así que tocar el selector no empieza la partida. `activate` gana los
  casos: fijar `selectedMode`, guardar preferencia (§5.3), `sound.play("tap")` y
  `showMenu()` entero para repintar (mismo patrón que `"mute"`, L2853–2857). Repintar el
  menú reinicia el parpadeo de PRESS START: invisible en la práctica.
- La línea de récord del menú (L2109–2119) pasa a mostrar el récord **del modo
  seleccionado**, con etiqueta ("Luna de sangre · Récord: …" / "Sin récord aún: la luna
  espera"). Es la mitad de la gracia del selector.
- Extra barato y muy legible: en modo sangre, teñir la intro
  (`intro.color = Palette.blood; intro.colorBlendFactor = 0.35`) y el título en rojo.
  Cero assets, y el jugador sabe en qué modo está antes de tocar nada.
- `showHowTo` (L2164): una línea para el modo (y de paso rerolls/flechas/especiales si
  caben; son 6 filas con `step = min(92, (h-250)/count)`, L2188: añadir filas las
  aprieta en SE — quizá reescribir filas existentes en vez de sumar).

### 5.2 Estado: selección ≠ corrida

```swift
private var selectedMode: RunMode = .normal   // lo que dice el menú; persiste
private var runMode: RunMode = .normal        // la corrida en curso; se fija al empezar
private var isBloodRun: Bool { runMode == .bloodMoon }
```

- `selectedMode` se lee en `didMove` junto a `cluck.muted` (L980) y **no** se toca en
  `resetRunStats` (salir al menú resetea stats, L2845: la selección debe sobrevivir).
- `startGame()` hace `runMode = selectedMode` **antes** de `prepareWorld/resetRunStats`
  si algo de ahí depende del modo (tinte inicial, banner), y el banner de arranque
  (L2711) cambia en sangre ("¡LUNA DE SANGRE!" / sub distinto). Reiniciar desde pausa o
  fin (`"restart"`/`"play"` → `startGame`) conserva el modo porque `selectedMode` no ha
  cambiado: comportamiento esperado, pero que quede a propósito.
- Smoke: fija `selectedMode/runMode` a mano por fase (§7); que `startGame` no le pise el
  modo que la fase quiere medir — si la fase pone `selectedMode` antes de `startGame`,
  todo cuadra solo.

### 5.3 Récords aparte y claves de UserDefaults

Claves vivas hoy (grep completo): `cluck.bestTime` (Double), `cluck.bestKills`,
`cluck.victories`, `cluck.bestScore` (`loadRecords` L2475 / `saveRecords` L2483) y
`cluck.muted` (L980/2855). Nada más persiste.

- `loadRecords(_ mode: RunMode)` con prefijo: normal = `cluck.` (**las claves de siempre,
  intactas**: el récord de William no se mueve ni se pierde), sangre = `cluck.blood.`
  (`cluck.blood.bestTime`, etc.). `saveRecords()` usa `runMode`. Llamantes de
  `loadRecords`: menú L2109 (modo seleccionado), fin L2431 (modo de la corrida),
  `saveRecords` L2485. Si se deja un default `= .normal` en el parámetro, un llamante
  olvidado compila y miente: **sin default**, que el compilador obligue a mirar los tres.
- Preferencia de modo: `cluck.mode` (String `"normal"/"blood"` o Bool `cluck.bloodMode`).
  Bool es lo más simple y a prueba de valores raros.
- `newRecord` (L2486: tiempo o puntos) queda por modo automáticamente al comparar contra
  el récord del modo. Primera corrida de sangre = récord nuevo casi seguro: bien, es un
  caramelo, pero el badge "★ ¡NUEVO RÉCORD! ★" (L2419) debería decir de qué luna.

### 5.4 Multiplicadores: todos los puntos de aplicación

Constantes en `Balance` (un bloque `// Modo Luna de Sangre`): `bloodSpawnMult`,
`bloodEnemyCap` (o `bloodCapBonus`), `bloodHPMult`, `bloodDamageMult`, `bloodSpeedMult`,
`bloodBossHPMult`, `bloodEliteMult`, `bloodXPmult`, `bloodScoreMult`, y lo que diseño
decida de corazones/rerolls. Y accesores en la escena para no esparcir ternarios:

```swift
private var enemyCap: Int { isBloodRun ? Balance.bloodEnemyCap : Balance.maxEnemies }
```

Sitios exactos:

1. **Tope de enemigos.** `Balance.maxEnemies` (85) se lee en: mini-jefe L3100, Chef
   L3123, acumulador L3144, `drainSpawnQueue` L3161, `surge` L3224, adds del Chef L3563
   (`maxEnemies - 5`), adds del Murciélago Mayor L3623, estampida L6385 y smoke L6552.
   Sustituir **todos** por `enemyCap` o el modo tendrá topes distintos según quién spawne.
   ⚠️ Subir el tope es la palanca de rendimiento más cara que hay (Alpha 3 bajó a 85 a
   propósito, comentario L104–108; cada enemigo son ~5 nodos + separación + colisión).
   Si sangre es 85 con más ritmo/HP/velocidad, el perf ya está medido; si es 100+, hay
   que medirlo en el smoke como fase propia (§7) y asumir que la calidad adaptativa
   (L1476) recortará FX antes. Recomendación del mapa: dificultad por stats y ritmo,
   tope igual o +5 como mucho.
2. **Ritmo de spawn.** `updateSpawning` L3136–3140: `rate` de tabla → `×1,40` si evento
   → **sustituido** por `bossSpawnRate` si hay Chef → sustituido por `overtimeRate` en
   prórroga. El multiplicador del modo va **después** de las sustituciones o la pelea
   final y la prórroga lo pierden. Ídem oleadas con nombre si se quieren más grandes:
   `surge` count 18/26 (L3220), `foxStampede` 16/22 (L6379) — literales hoy.
3. **Stats de la horda.** `spawnEnemy` L3242–3246 (`hpMult/damageMult/speedMult` por
   minuto) y aplicación L3304–3309: los comunes reciben multiplicadores, los de
   `fixedStats` (Chef y mini-jefes) no. Sangre: multiplicar los tres `*Mult` para
   comunes en un solo sitio, y para jefes un `bloodBossHPMult` (y daño si se pide)
   aplicado sobre `baseHP/damage` cuando `fixedStats`, antes de crear el `Enemy`.
   Ojo velocidad: `speedMultCap` 0,24 (L118) y zorro tardío ~198 contra pollo 228 —
   un `bloodSpeedMult` de 1,15 pone al zorro en ~228 y **ya no se escapa en línea recta**
   (la promesa de L146–148). Si se rompe, que sea decisión de diseño con las patas
   (+8 %/nivel) en la cabeza, no un accidente. Murciélago 192×1,24 ≈ 238 ya supera al
   pollo hoy al final, pero ondula; picando en recta es otra historia.
4. **Élites.** `chance(Balance.eliteChance)` L3283 (0,9 % desde el minuto 3). Multiplicar
   la probabilidad, no el resultado.
5. **XP.** El punto delicado: `xpValue` es `Int` pequeño (1/2/3, élite ×5, mini-jefes
   18/24/30) y `dropCorn(value:)` / `gainXP(_: Int)` también. Un ×1,5 truncado por
   enemigo convierte la rata 1→1 (nada) y el mapache 3→4. Opciones: (a) multiplicador
   entero o suma fija por especie; (b) acumulador fraccionario de escena
   (`xpCarry: Double`) en `cleanupDead` L4691–4693: se suma `value × mult`, se suelta la
   parte entera y se guarda el resto — exacto y sin tocar tipos; (c) no tocar XP y que la
   recompensa sea puntos. Recomendado (b) si el mult no es entero. No olvidar el maíz de
   pajares (`breakHay` L5795/5807/5824), huevo dorado (L6248) y si entran o no en el mult.
   Y recordar la lección de Alpha 3 (L2621–2626): más bichos ya es más maíz; XP ×1,5
   encima de spawn ×1,4 puede devolver la build terminada en el minuto 6.
6. **Puntos.** `score` computado L873–876: multiplicar el total al final
   (`Int(Double(base) * (isBloodRun ? Balance.bloodScoreMult : 1))`) es un sitio y
   cubre kills/tiempo/nivel/bonus/victoria. La carta de +1.000 (L4964) queda dentro:
   bien.
7. **Corazones/curación** si diseño los toca: `heartChance` L870, `Balance.heartHeal`
   L126, tabla de pajar L5802–5825. **Rerolls** en sangre (¿los mismos 2?): en
   `resetRunStats` según `runMode` — ojo, `runMode` debe estar fijado antes (§5.2).
8. **Tiempos de la noche** (mini-jefes 3:15/5:40/7:35, Chef 8:30, estampidas, surges):
   recomendado no tocarlos en 3.1; si se tocan, están en `Balance.miniBosses` L135,
   `bossAt/bossWarnAt` L102–103, `stampedeAt` L231 y el `[2, 7]` literal de L3086.

### 5.5 Tinte y ambiente

- `updateAmbientTint()` L5681, llamada cada 0,1 s desde `updateEnvironment` (L5674):
  primera rama hoy = evento sangre (rojo 0,20 ± pulso). Añadir rama de modo **antes** de
  la rampa noche→amanecer: rojo sostenido con pulso más lento/profundo, y decidir el
  final: ¿amanece igual hacia el Chef (la rampa L5688–5695 sube a naranja 510–600) o la
  sangre no amanece? Bonito y barato: mezclar el rojo del modo con la rampa según
  `elapsed` en el último minuto. `ambientOverlay` es un sprite de color en cámara
  (z=500, bajo HUD): coste ya pagado, no añadir otro overlay a pantalla completa
  (overdraw @3x; la niebla ya se recortó por eso, L5597–5601).
- Detalles que venden el modo sin nodos nuevos: `playerGlow` más rojizo en
  `prepareWorld` (L2539, según `runMode` — otra razón para fijarlo antes), niebla
  `Palette.tealFog` → tono sangre en `buildAtmosphere` (L5604), luciérnagas igual o
  fuera. Banner de arranque y color del reloj (`refreshHUD` L1858: rojo si hay Chef;
  en sangre quizá rojo siempre y dorado con el Chef, o dejarlo).
- Al salir al menú, `showMenu` ya pone `ambientOverlay.color = .clear` (L2062): sin fuga
  de tinte entre modos. En pausa/cartas el tinte se queda (el mundo está en pausa pero el
  overlay de cámara no): correcto.

### 5.6 Resultados

`showEndOverlay()` L2383: héroe, título, sub, badge de récord, panel de 216 pt con 7
filas a 29 pt (L2425–2457), JUGAR OTRA VEZ y menú. Cambios:

- Identidad del modo bien visible: línea bajo el título o el propio sub
  ("LUNA DE SANGRE · la noche ganó esta vez…"), título en `Palette.blood`/rojo y quizá
  dim rojizo (`dimScreen` solo acepta alpha, L1978: o se parametriza el color con default
  o se añade un sprite; parametrizar con default es seguro).
- Fila "Modo" en el panel = 8 filas: el panel crece ~29 pt y los botones cuelgan de
  `panelY - 138/-204` (L2462–2468) — recalcular en SE, donde `h*0.30 - 262 - 204` ya va
  cerca del safe area. Alternativa sin tocar geometría: el modo va en el subtítulo y la
  fila "Récord" pasa a "Récord sangre"/"Récord" según modo. Recomendada la alternativa.
- `loadRecords(runMode)` en L2431, y si el multiplicador de puntos se aplica en `score`,
  la fila Puntos ya lo trae; enseñar el ×N en la etiqueta ("Puntos (x1,5)") evita que
  parezca un error.
- Pausa (`showPause` L2210): una mención del modo en la línea de stats/slots, gratis.

---

## 6. Intro / nuevo título

Qué hay: `intro` es `CluckOrDie/Assets.xcassets/intro.imageset/intro.jpg` (780×1567,
JPEG progresivo), cargada en `showMenu` L2069–2080 con **aspect-fill centrado**
(`scale = max(w/tw, h/th)`): en pantallas más altas que el arte se recorta por los lados,
en más anchas por arriba/abajo, siempre desde el centro. Encima: velo inferior
(0,58 alfa, mitad baja) y superior (0,38), título "CLUCK OR DIE" en dos etiquetas
(sombra `darkRed` + crema, Press Start 56 con recorte automático a pantalla), subtítulo
VT323, y todo el bloque inferior de §5.1. El splash es otra cosa (`splash_art`, Vankonig
Studios, L1987) y no se toca salvo que se pida.

Según qué signifique "nuevo título", tres caminos:

1. **Arte nuevo, mismo nombre y mismo layout (lo probable):** sustituir el JPG y ya —
   pero con tres cuidados. (a) Mismo nombre de asset `intro`: `looseTex` le da `.linear`
   por nombre (L1053) y está fuera del atlas (L1073); un nombre nuevo (`intro31`) exige
   añadirlo a esa condición o saldrá pixelado con `.nearest` + mipmaps. (b) Composición
   con zonas tranquilas donde va la UI: título arriba bajo el safe area, bloque
   selector/PRESS START/botones en el tercio inferior; el sujeto, al centro y con aire
   lateral para el recorte aspect-fill (en un Max 430×932, un arte 780×1567 se recorta
   poco; en SE 375×667 sobra alto y se recorta arriba/abajo). (c) El repo lleva los
   assets también en `AssetsBase64/*.b64` para el CI: el arte nuevo tiene que entrar por
   el mismo pipeline que el resto (fuera de este mapa, pero que no se olvide o el IPA
   saldrá con la intro vieja o sin intro). Si el arte no carga, `tex` devuelve textura
   vacía y L2073–2078 la estira a `size`: no crashea, se ve el fondo noche con la UI.
2. **Arte con el logo ya pintado:** quitar/condicionar las etiquetas de título y
   subtítulo (L2093–2107) y probablemente el velo superior; el resto del layout se
   reancla a lo que el arte deje libre. Riesgo: el logo pintado se recorta con el
   aspect-fill en SE/Max de forma distinta — si el logo va en el arte, que vaya en la
   zona central segura o el título se queda en código (recomendado: en código, que para
   eso está `place` y el recorte de fuente).
3. **Nombre nuevo del juego:** además de L2094/2097, buscar el nombre en banners,
   `showHowTo`, README, `project.yml` (display name) y el smoke (`bundle` es
   `com.vankonig.cluckordie`, eso **no** se toca o se pierde la app instalada y sus
   UserDefaults). No parece el caso; queda anotado.

Siempre: línea de versión L2158 ("Alpha 3 · 0.3.0 · Vankonig Studios") y, fuera de
GameScene, `project.yml` `MARKETING_VERSION 0.3.0 / CURRENT_PROJECT_VERSION 5`
(L36–37). Y `preloadTextures` (L1261) **no** precarga `intro` (se decodifica al primer
`showMenu`, tras el splash de 1,6 s): con un JPG más pesado puede notarse un tirón al
salir del splash; añadir `_ = tex("intro")` en preload es una línea y el splash lo tapa.

---

## 7. Smoke test: ejercicios 3.1 y rendimiento

### 7.1 Hooks existentes (exactos)

- Argumentos: `--cluck-smoke` (L995) y `--cluck-quality=1|2` (L950–956). No hay más.
  Con smoke: splash 0,3 s → `startSmokeRun()` (L6432: imprime `CLUCK_ATLAS` y
  `CLUCK_SAFE`) → fase A legacy → fase B alpha3, 2 s de calentamiento + 12 s medidos
  cada una con reloj real (`smokePhaseTime >= 14`, L6577), `printPerfSummary` entre fases.
- `beginSmokePhase(legacy:)` L6439: resetea perf/sonido, `startGame()`, build 4+4 a
  nivel 3, `elapsed = 425`, eventos marcados como hechos, `smokeExerciseBossAndCards()`,
  build al 5 (picotazo/huevos/tornado/minigun + patas/corazón/imán/suerte), Mapache
  Blindado enojado con HP ×3, horda al tope (`topUpSmokeHorde`, mezcla fija
  rata/zorro/murciélago/mapache, HP ×3, anillo de 250–538 pt), 140 maíces pre-sembrados.
- `smokeExerciseBossAndCards()` L6513: cartas con slots llenos, Murciélago Mayor que
  suelta adds, muere, deja cofre, cofre abierto y carta elegida. Imprime `SMOKE-APP:`.
- `updateSmoke` L6566: pollo inmortal (`hp = maxHP`), café permanente, `elapsed` se
  rebobina 490→460 (ni Chef ni fin), joystick en círculo, reposición ≤3/frame.
  En smoke, `updateSpawning` retorna al instante (L3083) y `update` anula
  `pendingLevels/chestPending` (L2920–2923).
- Salida: `CLUCK_PERF` cada 2 s y `CLUCK_PERF_RESUMEN` por fase (`perfLine` L6626: fps,
  p50/p95/peor, slow20/33, secciones ene/arm/pro/dro/env/hud/act/fin, conteos, nodos
  recursivos, calidad, snd*, `estado=`), `CLUCK_ATLAS`, `CLUCK_SAFE`, `SMOKE-APP:`.
- `tools/smoke-test.sh`: compila simulador Release, lanza con `--cluck-smoke`, timeout
  **90 s** desde el lanzamiento (la medición actual son ~28 s de app), filtra líneas con
  `CLUCK_PERF/CLUCK_ATLAS/CLUCK_SAFE/SMOKE-APP`, avisos si falta `CLUCK_ATLAS ok`,
  `CLUCK_PERF_RESUMEN fase=A`, `fase=B` o si `CLUCK_SAFE` dice FALLO, escribe
  `ci-output/cluck-perf.txt` (cabecera dice "Alpha 3": actualizar), y falla el build si
  hay crash report reciente o la app sale sola. **Los avisos no tumban el build**; el
  crash sí. Ojo: `perfLine` imprime `fase=A-legacy`/`B-alpha3` (L6645) y el script busca
  `fase=A`/`fase=B` como subcadena: si se renombran fases, mantener el prefijo o
  actualizar el script a la vez.

### 7.2 Huecos que 3.1 debería tapar (algunos ya existían)

- **El menú nunca se ejercita**: splash 0,3 s → `startSmokeRun` → `startGame`. Selector
  de modo, intro nueva, récord en menú y how-to no pasan por CI. Ejercicio nuevo antes
  de la primera fase: `showMenu()` en normal y en sangre, `showHowTo()`, `showPause()`,
  `showEndOverlay()` en ambos modos (con stats de mentira), y a empezar. Todo síncrono,
  milisegundos, y caza el crash clásico de layout (tamaños negativos, §8) en el tamaño
  del simulador. No caza el SE: el simulador es el iPhone más nuevo del runner
  (script, paso 1), así que los layouts justos siguen necesitando aritmética a mano.
- **Guns**: la build medida lleva minigun pero no escopeta/rifle/lanzahuevos. Ejercicio
  síncrono `smokeExerciseAlpha31()` (hermano de `smokeExerciseBossAndCards`, llamado en
  el mismo sitio, L6479, o solo en la primera fase para no repetir prints):
  - Dar las 4 guns por turnos (o build temporal escopeta/rifle/lanzahuevos/picotazo),
    sembrar enemigos a distancias conocidas (dentro del punto ciego, a media distancia,
    al borde del rango, fuera), un pajar forzado no es fácil (los props salen de chunks
    deterministas: buscar un `Prop` pajar cargado y teletransportar al pollo cerca, o
    saltarse el pajar en CI y decirlo), poner cooldowns a 0 y llamar a
    `updateWeapons(dt:)` + varios `updateProjectiles(dt: 0.016)` en bucle. Imprimir
    `SMOKE-APP: A31 guns proy=N granadas=N` y comprobar a ojo en el log que con solo
    enemigos en el punto ciego el lanzahuevos **no** dispara (contador de proyectiles
    antes/después). Falloff: llamar `falloffMult` directo con un proyectil de mentira a
    0/mitad/borde e imprimir los tres números: regresión gratis.
  - Especiales: zorro y murciélago a rango con `chargeTimer = 0`, correr
    `updateEnemies(dt: 0.016)` ~90 veces (telégrafo+salto+recuperación) e imprimir
    posición/altura máxima; 8 zorros a la vez con `chargeTimer = 0` y comprobar que los
    activos no pasan del tope (imprimir el máximo observado). Mapache: `facingVector`
    fijo, `applyDamage` desde delante y desde detrás con `canCrit: false`… ojo, la
    varianza 0,92–1,10 sigue ahí (L3894): comparar con tolerancia o imprimir ambos HP y
    mirar el log, no un assert frágil. Ratas: encolar una manada a mano, drenar, contar
    `packID` iguales.
  - Rerolls: en el ejercicio de cartas existente, antes de elegir: `activate("reroll")`
    dos veces y una tercera (debe ignorarse), imprimir `rerollsLeft` y títulos. Como
    `activate` es `private` de la clase y el smoke vive en la extension del mismo
    archivo, se puede llamar.
  - Flechas: mini-jefe y cofre a 900 pt, `updateEdgeArrows()`, imprimir cuántas visibles
    y sus posiciones; luego encima del pollo y comprobar que se ocultan.
  - Modo sangre: `selectedMode = .bloodMoon; startGame()` en el ejercicio, spawnear uno
    de cada especie + un mini-jefe e imprimir HP/velocidad/daño contra los de normal;
    `saveRecords` **no** debe correr en CI sobre claves reales… en el simulador da igual
    (app recién instalada), pero si se ejercita, que sea sabiendo que escribe
    `cluck.blood.*` en el simulador y nada más.
  - **Y después, restaurar**: el ejercicio actual deja adds, maíz y un cofre abierto y la
    fase sigue encima (L6479–6496) porque era igual en A y B. Los ejercicios 3.1 mueven
    al pollo y cambian de modo: o se hacen **antes** de `beginSmokePhase` y luego la fase
    hace su `startGame()` limpio (recomendado), o se restaura todo a mano (frágil).
- Marcadores para el script: que cada ejercicio imprima `SMOKE-APP: A31 …ok` al final y
  añadir a `smoke-test.sh` avisos estilo los de `CLUCK_ATLAS` si falta alguna línea A31.
  Sin eso, un ejercicio que deja de correr no se nota.

### 7.3 Rendimiento: qué medir en 3.1

- La fase A legacy (sin atlas, capas de 2.2) ya dio su respuesta en Alpha 3; en 3.1
  ocupa 14 s y obliga a que todo lo nuevo funcione también en `legacyPerfMode` (las
  flechas con texturas sueltas, telégrafos sin atlas… funciona, pero es superficie).
  Opciones: (a) dejar A/B y añadir **fase C sangre** (14 s más; total ~43 s de app,
  dentro de los 90 del script con margen para arranque en frío); (b) jubilar legacy y
  que A = normal 3.1, B = sangre 3.1. Recomendado (b) si ya no se va a volver atrás con
  el atlas, manteniendo los prefijos `fase=A`/`fase=B` que busca el script y
  actualizando comentarios/cabecera de `cluck-perf.txt`; (a) si se quiere conservar la
  comparación histórica una versión más. Decisión del que implemente con William, pero
  **la horda de sangre tiene que medirse**: si el tope sube o los especiales meten nodos,
  es ahí donde se ve.
- Build medida: los especiales ya entran solos (la horda del smoke tiene zorros y
  murciélagos a 250–538 pt, en rango de salto/picado, con el pollo corriendo en
  círculos). Bien: `ene` de CLUCK_PERF dirá lo que cuestan. Para las guns nuevas,
  considerar cambiar la build medida a algo con escopeta+lanzahuevos (perdigones con
  subpasos + explosiones) en una de las fases, sabiendo que eso rompe la comparabilidad
  con los números de Alpha 3: si se cambia, decirlo en la cabecera del informe.
- `topUpSmokeHorde` usa `Balance.maxEnemies` (L6552): pasar a `enemyCap` o la fase de
  sangre medirá 85 aunque el modo permita más. Ídem `elapsed = 425` y la rebobina
  490→460: en sangre, con los multiplicadores, la horda ×3 HP puede derretirse menos o
  más; mirar `enemigos=` y `maiz=` en las líneas antes de fiarse del p95.
- Calidad adaptativa apagada en smoke (salvo `--cluck-quality`): lo medido es el peor
  caso sin recortes, como debe ser.

---

## 8. Riesgos de compilación Swift (los que este archivo ya ha sufrido o roza)

1. **`private` + archivo nuevo**: todo en `GameScene.swift` (§0). En la extension de
   L5124 no se pueden declarar propiedades almacenadas: el estado nuevo va en la clase
   (L636–845), las funciones donde toque.
2. **CGFloat vs Double**: `Balance` mezcla ambos a propósito (rangos de tabla `Double`,
   `chunkSize CGFloat`…). `tableValue` devuelve `Double`; `vDist` devuelve `CGFloat`;
   `dt` es `Double`. Cada fórmula nueva de falloff/salto necesita sus `CGFloat(...)`/
   `Double(...)` explícitos; `min/max` con tipos mezclados no compila (o peor, resuelve
   a un overload raro). `clampD`/`clampF` ya existen para eso.
3. **Switches exhaustivos**: `EnemyKind` en `spawnEnemy` L3260 y `enemyPrefix` L5134;
   `GameState` en L909/2946; `WeaponID` en `weaponIcon` L4988/`weaponChoice` L5013;
   `Drop.Kind` en `collectDrop` L6208; `Projectile.Kind` en L4476/4641. 3.1 no debería
   añadir casos a ninguno (el modo es enum nuevo, los especiales son flags): si alguien
   añade `.bloodFox` o similar, que sepa que toca todos esos sitios.
4. **`inout direction`** en `chargeBehaviour`/`updateMiniBoss`/`updateChef`: no se puede
   capturar en closures (`forEachEnemy { … }`) ni pasar `enemy.algo` donde se espera una
   variable local si hay exclusividad de por medio. El patrón actual (local `direction`
   en `updateEnemies`) es el seguro.
5. **Closures de rejilla**: `forEachEnemy/forEachProp(near:radius:_:)` (L5194/5219)
   esperan `(T) -> Bool` (true = seguir). Olvidar el `return true` o devolver `Void` es
   el error tonto más probable al tocar impactos/cohesión. Y no mutar el array que se
   recorre: recoger primero, dañar después (patrón de `damageHayInRadius` L5768).
6. **Opcionales y tuplas**: `loadRecords` devuelve tupla con etiquetas; cambiar su firma
   toca 3 sitios (§5.3). `boss`/`activeMiniBoss` son opcionales con `dead` posible:
   `if let chef = boss, !chef.dead` (patrón de L1870) en flechas y adquisición.
7. **`String(format:)` de `perfLine`** (L6643): `%ld` para `Int`, `%.2f` para `Double`,
   `%@` para String. Añadir campos (modo, especiales activos) exige tocar formato y
   argumentos en el mismo orden; un desajuste no siempre es error de compile, a veces es
   basura en el log o crash.
8. **Crashes de runtime que compilan**: `randF(a, b)` con a>b; `Int.random(in:)` vacío;
   índices (`others[i]`, §1.5; `choices[index]` ya protegido L2861); división por cero en
   proyección de flechas y `falloffMult` (`max(1, …)`); tamaños negativos en
   `SKSpriteNode`/`SKShapeNode` (el crash de Alpha 2: `makePanel` clampa a 10, pero un
   `CGSize` a mano con `w - X` en SE puede salir negativo si X crece); `SKAction` con
   duración negativa. Regla del archivo: `max(40, …)`, `clampF` y guardas antes que fe.
9. **Nombres que chocan**: `score`, `level`, `size` (de `SKScene`), `speed`… una variable
   local `range` sombrea sin avisar; `enemyCap`, `runMode`, `rerollsLeft`, `edgeArrows`
   están libres (verificado por grep en esta auditoría: no existen aún). `bloodMoon*`
   está ocupado por el evento (§5.0): prefijo del modo, `blood` a secas o `mode`, pero
   consistente.
10. **Sonidos y texturas por String**: `sound.play("…")` y `tex("…")` no comprueban en
    compile. Nombres de sonido vivos: horn, cluck, tap, escopeta, rifle, minigun,
    granada, explosion, pop, hurt, crit, corn, heart, pickup, escudo, cofre, bomba,
    levelup, victory, defeat, gallo, pajar, egg, feather, peck (y los que use `SoundEngine` por dentro).
    Un especial silencioso por typo no se ve en CI si nadie escucha el simulador.

## 9. Rendimiento: presupuesto de 3.1 en una página

- **Cero nodos por frame.** Flechas: pool de 5. Telégrafos: tembleque/altura o nodo
  reutilizado por enemigo. Manadas: cero nodos. Reroll/selector: pantallas en pausa.
- **Cero etiquetas por frame.** Números de daño ya tienen presupuesto (token bucket
  L2881, topes L3938); el frontal del mapache cambia color, no añade etiquetas. Flechas
  sin texto o con `setText`.
- **Pases sobre `enemies`**: hoy ya hay varios por frame (update, rejilla, separación,
  contacto). 3.1 añade como mucho dos baratos (contadores de especiales + centroides de
  manada si hay cohesión) y se pueden fundir en uno al inicio de `updateEnemies`.
  `nearestEnemies` es lineal ≤85 y se llama 30–40 veces/s (comentario L3861): el
  `minDistance` no lo encarece; una comprobación de línea de visión por adquisición sí
  lo haría un poco (aceptable, pero no por bala).
- **Subpasos de bala**: rangos más cortos = balas que viven menos = menos subpasos. El
  falloff es una raíz cuadrada por impacto, no por subpaso (calcularlo al impactar, no
  en el bucle). El corte por `travelled` es una suma por subpaso.
- **Capas Z y lotes**: cualquier nodo nuevo en el campo (marca de telégrafo, sombra de
  salto) tiene que respetar las capas fijas de `Perf` (sombra 12, halo 47, barras 48)
  y entrar en `applyEnemyDepth` (L1434) si cuelga de un enemigo, o romperá lotes de
  dibujo como en 2.2. Las flechas van en HUD: no tocan el campo.
- **Overdraw**: el tinte de sangre reusa `ambientOverlay`; nada de segundo velo a
  pantalla completa ni discos grandes por especial (`spawnRing` ya tiene tope y recorte
  por calidad, L4010).
- **El riesgo grande es el tope de enemigos en sangre** (§5.4.1) y, en segundo lugar,
  especiales sin tope en la nube de murciélagos (§2.3). Todo lo demás es ruido si se
  siguen los patrones del archivo.

## 10. Orden de implementación sugerido (cada paso compila y se puede probar solo)

1. **Rangos de guns** (§1): constantes, `minDistance`, falloff, punto ciego. Sin UI nueva.
2. **Rerolls** (§3): pequeño, aislado, y el ejercicio de cartas del smoke lo cubre.
3. **Flechas** (§4): pool + update en HUD; no toca gameplay.
4. **Especiales** (§2): zorro y murciélago con topes primero; mapache frontal después
   (es el que toca `applyDamage` y sus 9 llamantes); manadas al final (nacimiento antes
   que cohesión, y quizá cohesión ni haga falta).
5. **Modo Luna de Sangre** (§5): enum + estado + récords, luego multiplicadores sitio a
   sitio, luego selector y resultados. El selector al final: hasta que el modo no existe,
   el botón no tiene nada que encender.
6. **Intro** (§6) cuando esté el arte, con el layout del selector ya decidido.
7. **Smoke** (§7) en el mismo cambio que cada sistema, no al final: ejercicio por
   sistema y fase de sangre cuando el modo exista.

### Decisiones que este mapa deja abiertas (para diseño/William, no para el código)

- Números: rangos/falloff por gun, punto ciego, stats de especiales y topes, % y cono
  frontal, tamaño/frecuencia de manada, multiplicadores de sangre.
- ¿Jefe gana al enemigo común en la puntería, o solo al pajar? (§1.4)
- ¿Falloff a pajares sí/no? ¿Granada con caída por distancia al centro? (§1.3/1.5)
- ¿El salto del zorro respeta cercas? ¿Pega más al aterrizar? (§2.0/2.2)
- Frontal del mapache: ¿cono con giro lento o solo anti-proyectil directo? ¿También el
  Blindado? (§2.4)
- ¿2 rerolls por corrida compartidos, por pantalla o por tipo? (§3.1)
- En modo sangre: ¿evento de las 4:30 suprimido o pico extra? ¿Tope de enemigos igual?
  ¿XP multiplicada o solo puntos? ¿Amanece? (§5)
- Smoke: ¿jubilar la fase legacy o añadir fase C? (§7.3)
