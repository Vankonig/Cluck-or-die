# Cluck or Die — balance Alpha 3 (informe + números listos para implementar)

Modelo: `tools/balance-model.py` (`python3 balance-model.py [--build mixta|guns|area]`, solo stdlib).
Simulación determinista en pasos de 10 s: spawn con eventos y tope → HP de horda →
DPS efectivo de la build → kills → maíz recogido → niveles/cofres → más DPS; aparte,
contacto, mini-jefes y El Chef. **No se tocó el Swift.** Líneas citadas = `CluckOrDie/GameScene.swift` Alpha 2.2 (5.364 líneas).

Supuestos visibles en `SUPUESTOS` del script (lo que el código no fija): eficiencia real del
DPS teórico 0,34 con pantalla vacía → 0,52 con horda densa; 2,4 enemigos por explosión de
huevo, 3,2 por granada, 7 por cacareo, 3 por tornado, 1,7 impactos por pluma y trayecto,
78 % de perdigones útiles; maíz recogido 80 % (+3,5 %/nivel de Imán, tope 95 %); 1,8 pajares/min;
fracción del DPS de objetivo único que llega al jefe 0,48 (mini-jefe 0,58). Sensibilidad
probada: con −20 % de eficiencia la mixta cae a N22 y se ahoga (747 spawns bloqueados por el
tope); con maíz al 92 % sube a N28. O sea: los números de abajo son un punto de partida
calibrado, no una profecía — al final hay 3 perillas de ajuste según lo que diga William.

---

## 1. Por qué Alpha 2.2 era trivial (diagnóstico con números)

William tenía razón en todo, pero el culpable principal no era el maíz: **eran los cofres.**

1. **95 cofres por corrida.** Élite = 4,2 % de cada spawn desde el minuto 3 (`spawnEnemy`,
   l.2606), y cada élite suelta *siempre* cofre + corazón (`cleanupDead`, l.3662-3666). Con
   ~2.550 kills eso son ~92 cofres de élite + ~3 de pajar dorado (55 % de cofre, l.4645-4646).
   Cada cofre es una carta gratis (`openChestChoice` → `rollChoices`). Resultado del modelo:
   **126 elecciones para 54 huecos de build** (6 armas ×5 −1 + 5 pasivas ×5); 75 elecciones
   ya no tenían nada que subir. La build está *maxeada entera* hacia el minuto 5-6, y de ahí en
   adelante cada cofre es un sancocho de +50 de vida. "Demasiados cofres" era literalmente el juego.
2. **El DPS borra la pantalla ×4-7.** Con todo al máximo, el DPS efectivo simulado es ~3.900
   contra 500-1.000 HP/s de horda que entra (ratio 7,6 en el min 4, 3,9 en el 8). Nada llega a
   tocarte: por eso "casi ni me movía". El peor ofensor: **Huevos Explosivos N5** = 72 de daño ×
   3 huevos × 5 explosiones (1+4 rebotes) × ~2,4 bichos, cada 0,95 s ≈ **2.728 DPS teóricos de
   horda** él solo — 17× la minigun N5 (157). Picotazo N5 (50×4 objetivos/0,33 s = 606) carrea solo.
3. **El contacto no escala con la horda.** `updateContactDamage` (l.2860-2910): i-frames
   *globales* de 0,70 s y **un solo golpe, el del enemigo que más pega**, te toquen 1 o 40; y el
   golpe empuja a todos los de 120 pt con 190 de knockback (≈27 pt reales con el frenado ×7/s de
   l.2685). Rodeado en el min 7 con Cáscara 5 (−10/golpe) y 180 de vida: 18 de daño cada 0,7 s →
   **~11 s quieto rodeado para morir**, y en la práctica nunca te rodean porque el punto 2 los mata antes.
4. **XP inflada por tres vías, no por el maíz base.** Rata 1 / zorro 2 / murciélago 2 / mapache 4
   (l.2590-2602) es razonable; lo que rompe es élite ×7 XP al 4,2 % (+25 % de XP total), luna de
   sangre con spawn ×1,55 **y** maíz doble (l.187-189, 3677: ×3,1 de XP/min durante un minuto),
   huevo dorado 25 XP y pajares generosos. XP recogido simulado: **6.698** → N32, con N6 al minuto 1
   y N15 al 4. La curva `4 + 3k + 0,5k²` (l.2050-2055) empieza regalada (4, 7, 12…) y la primera
   carta cae a los ~10 s.
5. **El Chef es un trámite.** 7.200 HP (l.100) contra ~810 DPS reales al jefe a las 8:30 =
   **~9 segundos**. Encima velocidad 98 (el pollo va a 215 + dash 880), embestida telegrafiada y
   6 ratas cada 10,5 s que son XP gratis (l.2789-2835). Una bomba le quita 480 (l.183).
6. **Curación infinita.** Corazón +24 (l.5053-5054) al 1,2 % +1,2 %/nivel de Trébol (l.674-676):
   con Trébol 5 y 350 kills/min caen ~25 corazones/min (tope 6 en pie, l.3715), más el de cada
   élite, más sancocho +50 por cofre sobrante. La vida no es un recurso.
7. Detalles que sumaban: `spawnRate` lleva un **×1,08 escondido** (l.2485); tope 110 enemigos
   (l.99) que el DPS nunca dejaba llenar (0 spawns bloqueados en el modelo); cacareo con knockback
   560 N5 que limpia el contacto entero; escopeta con knock 300 por perdigón; estrella/bomba en
   pajar al 6 %/7 % (l.4667-4672) con la bomba matando *todo* lo visible salvo El Chef (l.5100-5125).

Números actuales extraídos (resumen; el script los lleva todos): pollo 100 HP, 215 pt/s, radio 18
(l.103-105); spawn/min ×1,08 = 55/84/123/168/214/266/318/369/408/292 + oleadas 2:00/4:00/7:00
(20 murciélagos/26 ratas/35 murciélagos, l.2539-2554) + estampidas 16 zorros 2:30 y 23 a las 6:00
(l.186, 5264-5292) + luna 4:30-5:30; mezcla por minuto en `pickEnemyKind` (l.2494-2519, mapache
hasta el 22 %); `hpMult = 1 + 0,24m + 0,20·max(0,m−6)`, `damageMult = 1 + 0,08m`, velocidad
+2,2 %/min tope +20 % (l.2560-2562); enemigos base rata 12/6/102, zorro 30/12/148, murciélago
18/8/172, mapache 98/18/77 (HP/daño/vel); élite HP×6, daño×1,4, XP×7, vel×0,92; pasivas (l.653-676):
Patas +8 %/n, Corazón +20 HP y cura 28 al cogerla, Imán 95+52/n pt, Cáscara −2/golpe/n, Trébol
crítico 5 %+6 %/n (×2, l.2936-2940, con variación 0,92-1,10); pajares 1,7/chunk, 50 HP, dorado
8 %/90 HP (l.169-171, 4258-4262); buffs estrella 5 s invulnerable, imán 6 s, picante +30 % vel 8 s,
café +38 % cadencia 8 s, escudo 2 golpes/20 s (l.177-185); dash 880 pt/s, i-frames 0,30, CD 2,2 s
(**se quita en Alpha 3**); topes: 110 enemigos, 90 FX (l.958-961), maíz se fusiona a los ~190 (l.3680-3698).
DPS teórico por arma y nivel: tabla completa en la salida del script (§6).

---

## 2. Objetivos Alpha 3

- Corrida buena: **N25-27** al matar al Chef (excelente con imán/magnetos, N28-29; típica N22-24),
  **28 elecciones para 39 huecos** (4 armas + 4 pasivas): armas casi maxeadas, pasivas con
  identidad, nada maxeado a mitad de noche.
- Presión: ratio DPS/HP-que-entra **0,9-1,05 en los minutos 2-7** (la horda se acumula si no te
  mueves ni eliges sitio), 1,5-1,9 al final (se siente el poder, y El Chef es el examen).
- Quieto rodeado = muerte en **~3,4 s (min 1) / 1,7 s (min 4) / 1,6 s (min 7)** en el peor caso.
- **3 cofres por corrida**, uno por mini-jefe. El Chef: **56-79 s** según build. Tope **85 enemigos**
  (dificultad por aguante y daño, no por nodos; en la mixta simulada el tope bloquea solo 7 spawns
  en toda la noche, en guns más: esa build vive más apretada y lo paga en horda, lo cobra en jefes).

## 3. Tabla antes / después (build mixta simulada)

| | Alpha 2.2 | Alpha 3 |
|---|---|---|
| Maíz rata/zorro/murciélago/mapache | 1/2/2/4, élite ×7 | 1/2/2/**3**, élite **×5** |
| Luna de sangre | spawn ×1,55 y maíz ×2 | spawn **×1,40, maíz normal** |
| `xpRequired(k=nivel−1)` | `4+3k+0,5k²` | **`6+4,8k+0,29k²`** (6/11/16/29… N10=72, N20=201, N25=288) |
| XP recogido / nivel final | 6.698 / N32 | **3.140 / N26** (guns N25, área N26) |
| Nivel al cerrar min 1/3/5/7/9 | 6/12/20/27/31 | **4/10/16/21/25** |
| Cofres / elecciones | 95,3 / 126 (54 huecos) | **3 / 28 (39 huecos)** |
| Slots | 6 armas, 5 pasivas | **4 + 4** |
| Tope enemigos | 110 | **85** |
| DPS ef. vs HP/s (min 4 / 7) | 2.781 vs 367 (×7,6) / 3.877 vs 820 (×4,7) | **297 vs 300 (×0,99) / 860 vs 744 (×1,16)** |
| Rata HP (daño) m0/3/6/9 | 12(6)/21(7,4)/29(8,9)/45(10,3) | **15(7)/27(8,9)/38(10,8)/68(12,7)** |
| Zorro HP (daño) m0/3/6/9 | 30(12)/52(14,9)/73(17,8)/113(20,6) | **38(13)/68(16,5)/97(20)/173(23,5)** |
| Murciélago HP (daño) | 18(8)/31(9,9)/44(11,8)/68(13,8) | **22(10)/39(12,7)/56(15,4)/100(18,1)** |
| Mapache HP (daño) | 98(18)/169(22,3)/239(26,6)/368(31) | **122(19)/217(24,1)/312(29,3)/554(34,4)** |
| Contacto rodeado | 1 golpe/0,70 s, da igual cuántos | **/0,60 s, +18 % por atacante extra (tope ×1,75)** |
| Quieto rodeado min 1/4/7 | 8,7 / 8,6 / 11,2 s (y ni te rodean) | **3,4 / 1,7 / 1,6 s** |
| El Chef | 7.200 HP, ~9 s | **24.000 HP, 61 s mixta / 56 guns / 79 área** |
| Corazón | +24, ~25/min al final | **+18, ~4-6/min potenciales** |
| Kills | 2.549 | **~2.000** |

Nota honesta sobre la curva: **no** se empina la cola, se *aplana* (0,5→0,29) y se sube el arranque.
El modelo manda: al cortar élites/luna/cofres/pajares, el ingreso cae de 6.698 a ~3.140 XP; con la
curva vieja eso daría N~24 con arranque regalado, y empinarla más dejaría la corrida en N19-20 con
la build a medio hacer (probado: primera iteración). Lo que William sentía como "sube muy rápido"
era el arranque (4/7/12 XP) + 95 cartas gratis, y eso es lo que se corta.

---

## 4. Propuesta concreta

### 4.1 XP y economía
- `xpRequired`: `Int(6.0 + 4.8 * k + 0.29 * k * k)`, `k = nivel − 1`. Primera carta a los ~15-20 s
  (6 XP ≈ 5 ratas), no a los 10; N10 cuesta 282 acumulados, N25 2.712, N30 4.347.
- Maíz: rata 1, zorro 2, murciélago 2, **mapache 3** (era 4). Élite **×5** (era ×7). Mini-jefes
  18/24/30. Adds de jefe/mini-jefe: **xpValue 0**.
- Luna de sangre 4:30-5:30: spawn **×1,40** y **sin maíz doble** (más bichos ya es más maíz);
  cambiar el subtítulo del banner (l.5251) a algo como "Vienen más, y vienen con hambre".
- Huevo dorado **14 XP** (era 25). Pajar de maíz: 2 mazorcas de 2 (era 3 de 3). Pajar dorado sin cofre.

### 4.2 Enemigos, spawn y contacto
- `spawnRate` **final, sin el ×1,08** (borrarlo en l.2485): `[0.85, 1.30, 1.90, 2.50, 3.15, 3.85, 4.60, 5.35, 5.95, 3.60]`.
  Con El Chef en pie (desde 8:30): **2,8/s fijos**; prórroga tras 10:00: **2,6** (era 3,6).
- `maxEnemies = 85`.
- Escalado: `hpMult = 1 + 0.26m + 0.40·max(0, m−6)` (m3 1,78, m6 2,56, m9 4,54);
  `damageMult = 1 + 0.09m`; `speedMult = 1 + min(0.24, 0.028m)`.
- Base (HP/daño/velocidad aleatoria/XP): rata **15/7/98-118/1** (masa; el picotazo N1 de 13 ya no
  la mata de un golpe, el N2 sí), zorro **38/13/152-168/2** (el que te obliga a moverte),
  murciélago **22/10/176-192/2** (zigzag, vuela sobre cercas), mapache **122/19/76-88/3** (tanque).
  Radios iguales.
- Mezcla (`pickEnemyKind`): m0 72/28 rata/zorro; m1 52/28/20 +murciélago; m2-3 44/25/20/11;
  m4-6 38/26/22/14; m7+ 34/27/23/16. (El mapache baja del 22 % al 16 %: un tanque de cada cinco
  es una pared, no un rol; suben los rápidos.)
- Élite común: desde min 3, **0,9 %** (era 4,2 %; ~14 por corrida), HP×5, daño×1,5, XP×5, vel×0,92,
  **sin cofre**: maíz grande + corazón siempre.
- **Contacto** (`updateContactDamage`): contar atacantes en contacto; `invulnTimer = 0.60`;
  `factor = min(1.75, 1 + 0.18 * (atacantes − 1))`; `daño = max(1, peor.daño * factor − armadura)`;
  knockback del golpe **95** en 100 pt (era 190 en 120); escudo: i-frames 0,8 y empuje 240 se quedan
  (es un recurso raro, que se note). Cáscara **1,5/nivel** (era 2): con 5 niveles quita 7,5, no anula.
- Oleadas: **fuera la de 4:00** (ahí muerde el Zorro Alfa y viene la luna); 2:00 = 18 murciélagos,
  7:00 = 26 murciélagos. Estampidas: **2:30 (16 zorros) y 6:30 (22)** — la segunda se corre de 6:00
  para no pisar al Mapache Blindado (5:40). Quitar "¡Dash y a un lado!" del banner (l.5289).
- Pollo sin dash: `playerSpeed = 228` (era 215). Zorro min 9 ≈ 198 pt/s, murciélago ≈ 228 pero en
  zigzag (avance real menor); con Patas 2 el pollo va a 264. Escapar en línea recta siempre se
  puede; lo que no se puede es quedarse.

### 4.3 Armas (solo lo que el modelo condena; las guns *suben*)
| Arma | Cambio | DPS horda N5 antes→después |
|---|---|---|
| Picotazo | daño `[13,18,24,32,42]`, CD `[.60,.55,.50,.45,.38]`, objetivos `[1,1,2,2,3]`; rango igual | 606→332 |
| Huevos | daño `[18,24,32,42,54]`, CD `[1.70,1.58,1.45,1.32,1.18]`, rebotes `[1,1,1,2,2]`; cantidad/radio iguales | 2.728→988 |
| Lanzahuevos | daño `[30,40,54,72,96]`, CD `[2.00,1.88,1.75,1.60,1.42]`; cantidad/radio iguales | 883→649 |
| Plumas | daño `[12,16,22,30,40]`, CD `[2.20,2.00,1.85,1.70,1.50]`, cantidad `[2,3,3,4,5]` | 695→453 |
| Tornado | DPS `[16,22,30,42,58]`; cantidad/radio iguales | 648→522 |
| Cacareo | daño `[11,16,23,32,45]`, CD `[3.20,3.00,2.80,2.50,2.15]`, **knock `[240,270,300,340,400]`** (era 320-560) | 202→147 (+utilidad) |
| Escopeta | daño `[8,11,15,20,27]`, perdigones `[5,6,8,9,11]`, CD `[1.15,1.05,.95,.86,.76]`, **knock por perdigón 180** (era 300, l.4822) | 262→305 |
| Rifle | daño `[20,28,38,52,70]`, CD `[.60,.53,.46,.40,.32]`, pierce `[0,1,1,2,3]` | 538→645 |
| Minigun | daño `[4.5,6.5,9,12.5,17]`, CD `[.16,.14,.12,.10,.078]` | 157→201 |
| Pollitos | **sin cambios** | 240 |

En el modelo, 3 guns hacían la mitad de DPS de horda que el área y se ahogaban en el min 5; su
precio debe ser el rango y apuntar de uno en uno, no ser peores en todo. Aun así guns queda como
la build apretada en horda (806 DPS ef. a las 8:30) y la mejor contra jefes (425); área al revés
(1.372 / 303); mixta en medio (1.256 / 396). Cacareo es utilidad defensiva, no DPS: si William lo
coge, que sea por el empujón.

### 4.4 Mini-jefes y cofres (3 cofres, ni uno más)
Línea de la noche: 2:00 murciélagos · 2:30 estampida · **3:15 Zorro Alfa** · 4:30-5:30 luna ·
**5:40 Mapache Blindado** · 6:30 estampida · 7:00 murciélagos · **7:35 Murciélago Mayor** · 8:15 aviso · 8:30 El Chef.

| Mini-jefe | HP | Daño | Vel | Radio | XP | DPS esperado al llegar | Pelea |
|---|---|---|---|---|---|---|---|
| 3:15 **Zorro Alfa** (N~11) | **2.600** | 22 | 178 | 28 | 18 | ~113 | ~23-25 s |
| 5:40 **Mapache Blindado** (N~17) | **6.800** | 30 | 88 | 38 | 24 | ~205 | ~30-33 s |
| 7:35 **Murciélago Mayor** (N~22) | **10.800** | 26 | 196 | 32 | 30 | ~383 | ~25-28 s |

HP **fijo, sin hpMult** (como El Chef). Comportamiento simple, reusando los campos de carga del
Chef (`chargeTimer/telegraphTimer/chargeTimeLeft`, l.316-320) y un `EnemyKind` o flag `miniBoss`:
- **Zorro Alfa**: sprite zorro ×1,7 con aura; cada 6 s, si está a 150-520 pt, telegrafía 0,5 s y
  embiste a 380 pt/s durante 0,55 s. Masa de knockback 0,15.
- **Mapache Blindado**: ×1,8, masa 0,05 (no lo mueve nadie); al bajar del 50 % se enoja: velocidad
  115, daño 34, y cada 8 s pisotón si el pollo está a <220 pt (aviso 0,7 s con anillo, 18 de daño
  si sigues a <170 pt al caer — esquivable andando, que ya no hay dash).
- **Murciélago Mayor**: ×1,9, zigzag amplio como el murciélago, vuela sobre todo; cada 7 s picado
  en línea a 420 pt/s, 0,5 s (telegrafía 0,45); al 66 % y 33 % de vida suelta 4 murciélagos con
  `xpValue 0`.
- Los tres: barra de vida con nombre (reusar la del HUD del Chef o la mini-barra grande), banner al
  entrar, **al caer: 1 cofre + 1 corazón + su maíz**. Si el jugador lo ignora, sigue en pie (sin
  teletransporte por distancia, como El Chef, l.2702) y el siguiente evento llega igual: ignorarlo duele.
- Cofre = carta a elegir como hoy (`openChestChoice`). Ningún otro cofre en el juego: ni élite ni pajar.

### 4.5 El Chef (8:30)
- **HP 24.000**, daño de contacto **30**, velocidad **112**, radio 42. DPS real esperado a las 8:30:
  mixta 396 → **61 s**, guns 425 → 56 s, área 303 → 79 s. Tensa sin ser esponja; si William llega
  flojo (N22), ~85-100 s con la prórroga a 2,6/s, ganable.
- Embistida: se queda (telegrafía 0,65 s, 350→**380 pt/s**, 0,72 s, cada 5-7 s). Sin dash hay que
  dar tiempo de salir andando: no bajar la telegrafía.
- Adds: **5 ratas cada 12 s, `xpValue 0`** (era 6 cada 10,5 con XP), y spawn general a 2,8/s
  mientras viva. Nada de XP gratis en la pelea final.
- Enojo al 35 %: velocidad ×1,3 (≈146, era ×1,25), daño **36**, embistida cada 4-5,5 s, banner corto.
- Bomba: **900** al Chef y a mini-jefes (era 480); a enemigos normales en pantalla **350 de daño**
  en vez de muerte instantánea (l.5115-5122): limpia ratas y zorros, no regala élites ni mapaches tardíos.

### 4.6 Curación, pajares, buffs
- Corazón **+18**; `heartChance = 0.006 + 0.006 * Trébol` (era 0,012+0,012); tope 6 en pie igual.
  Moviéndose bien el modelo estima 27/70/110/141 de daño por minuto en min 1/4/7/9 contra
  ~4-6 corazones potenciales/min (72-108 HP) + élites + mini-jefes: hay que ir a buscarlos, y a
  veces no alcanza. Esa es la idea.
- Pajar 60 HP (era 50), dorado 110 HP y **6 %** (era 8 %). Tabla normal (`breakHay`, l.4654-4676):
  corazón 18 % · maíz 2×2 20 % · imán 10 % · escudo 9 % · picante 11 % · café 11 % · **estrella 4 %**
  · **bomba 3 %** · huevo dorado 6 % · resto 8 % maíz de 3 + paja. Con ~16 pajares/corrida:
  estrella ~0,6 y bomba ~0,5 por corrida — raras de verdad. Dorado: huevo dorado + corazón + maíz 4.
- Buffs sin cambio de duración/efecto (estrella 5 s, café +38 % 8 s, picante +30 % 8 s, imán 6 s,
  escudo 2/20 s): la rareza hace el trabajo.

### 4.7 Slots 4 + 4 y cartas
- `maxWeapons = 4`, nuevo `maxPassives = 4`; en `rollChoices` (l.3805-3869) excluir pasivas nuevas
  si ya hay 4 (mismo patrón que armas, l.3813).
- Garantía de gun: la que ya hay (mientras no lleves gun, una de las 3 cartas es gun, l.3819-3822)
  se queda tal cual; con la primera carta a los ~15-20 s, gun en la mano en el minuto 0-1 si la quiere.
  Ojo: con 4 slots y picotazo fijo, el peso ×2 a guns nuevas hasta tener dos (l.3829) puede empujar
  a builds de 2 guns sin área; bajarlo a peso 5 (de 6) y solo hasta la primera gun extra… en la
  práctica: `if id.isGun && weaponLevel(id) == 0 && gunsOwned < 1 { weight = 6 }` ya lo cubre la
  garantía; propongo **quitar el peso doble** y dejar 3/4 (nueva/propia) para que la identidad la elija él.
- Todo maxeado (raro: 28 elecciones, 39 huecos): sancocho **+35** (era 50), imán total, +1.000 puntos.
- Corazón (pasiva): **+18 HP máx, cura 22** al cogerla. Actualizar textos de `passiveChoice`
  (l.4008-4043): Corazón 18/22, Cáscara 1,5/nivel.

---

## 5. Lista exacta de cambios por constante / función Swift

**`enum Balance` (l.93-198):** `maxEnemies 110→85` · `bossHP 7200→24000` · `playerSpeed 215→228` ·
tablas de armas según §4.3 (picotazo/huevos/plumas/cacareo+tornado/escopeta/rifle/minigun/lanzahuevos;
pollitos intacto) · `maxWeapons 6→4` + `maxPassives = 4` · borrar `dash*` (l.165-168, lo hace el
agente de UI/gameplay) · `hayHP 50→60`, `hayGoldHP 90→110`, `hayGoldChance 0.08→0.06` ·
`bombChefDamage 480→900` (+ `bombDamage = 350`) · `goldenEggXP 25→14` ·
`stampedeAt [150,360]→[150,390]` · `bloodMoonSpawnMult 1.55→1.40` ·
`spawnRate → [0.85,1.30,1.90,2.50,3.15,3.85,4.60,5.35,5.95,3.60]` ·
nuevas: `bossSpawnRate = 2.8`, `overtimeRate = 2.6`, `contactIFrames = 0.60`,
`contactExtraAttacker = 0.18`, `contactFactorCap = 1.75`, `contactKnockback = 95`,
`heartHeal = 18`, mini-jefes `[(195,2600,22,178,28,18),(340,6800,30,88,38,24),(455,10800,26,196,32,30)]`.

**Funciones:**
- `xpRequired` (l.2050): `Int(6.0 + 4.8k + 0.29k²)` + comentario nuevo.
- Estadísticas derivadas (l.653-676): `maxHP` +18/n · `armorPoints` 1,5/n · `heartChance 0.006+0.006n`.
- `updateSpawning` (l.2456-2492): oleadas `[2,7]` · quitar `* 1.08` · `if bossSpawned && boss != nil { rate = 2.8 }` · prórroga 2,6 · disparar mini-jefes a 195/340/455 con banner.
- `pickEnemyKind` (l.2494): mezcla §4.2.
- `surge` (l.2539): 18 murciélagos a las 2:00, 26 a las 7:00 (ya no `14 + minute*3` ni ratas).
- `spawnEnemy` (l.2556-2613): `hpMult/damageMult/speedMult` §4.2 · base por tipo §4.2 (mapache XP 3) ·
  Chef velocidad 112, daño 30 · élite `chance(0.009)`, HP×5, daño×1,5, XP×5 · parámetro o función
  hermana para mini-jefe (HP fijo, sin multiplicadores, sin élite).
- `updateEnemies` (l.2702): mini-jefes tampoco se teletransportan por distancia.
- `updateChef` (l.2789-2835): 5 ratas/12 s con `xpValue = 0` · embistida 380 · enojo <35 %: vel ×1,3, daño 36, carga cada 4-5,5 s.
- `updateContactDamage` (l.2860-2910): contar atacantes, factor §4.2, i-frames 0,60, knock 95/100 pt.
- `applyDamage` (l.2944-2946): masa de mini-jefes (zorro 0,15, mapache 0,05, murciélago 0,15).
- `updateShotgun` (l.4822): `knock: 180`.
- `cleanupDead` (l.3662-3670): élite → corazón, **sin cofre**; mini-jefe → cofre + corazón.
- `dropCorn` (l.3677): borrar el `bloodMoonActive ? value * 2`.
- `collectDrop` (l.5053): corazón 18.
- `breakHay` (l.4634-4676): tabla §4.6, dorado sin cofre.
- `detonateBomb` (l.5100-5125): 350 a normales en pantalla, 900 a Chef/mini-jefes (sin crítico).
- `rollChoices` (l.3805-3869): tope de 4 pasivas, quitar peso doble de guns, sancocho 35.
- `applyChoice` (l.3881-3883): Corazón cura 22. `passiveChoice`: textos.
- `updateEvents`/`foxStampede` (l.5230-5292): estampida 2ª de 22 zorros, banners sin dash ni maíz doble.
- Smoke test (l.5295+): si topa la horda a propósito, que respete 85.

**Perillas si la primera partida dice otra cosa** (una a la vez):
1. *Se ahoga en min 3-5* → `hpMult` 0,26→0,23 por minuto (o Zorro Alfa 2.600→2.200).
2. *Sigue fácil / quieto aguanta* → `contactExtraAttacker` 0,18→0,25 y spawn min 4-7 +0,3/s.
3. *El Chef es esponja o trámite* → `bossHP` ±4.000 por cada ~10 s que sobre o falte.
Y conviene que el juego anote al final (aunque sea en la pantalla de resultados) nivel, kills y
tiempo de muerte del Chef: con dos partidas de William se recalibra la eficiencia del modelo de verdad.

---

## 6. Salida del modelo

```

Cluck or Die — modelo de balance Alpha 2.2 (antes) vs Alpha 3 (propuesta).
SUPUESTOS: eficiencia_min=0.34, eficiencia_max=0.52, huevos_por_explosion=2.4, granada_objetivos=3.2, cacareo_objetivos=7.0, tornado_objetivos=3.0, pluma_impactos=1.7, escopeta_acierto=0.78, rifle_penetracion_util=0.65, maiz_recogido_base=0.8, maiz_quieto=0.22, pajares_por_min=1.8, foco_jefe=0.48, foco_minijefe=0.58, golpes_movil_base=1.5, buffs_dps=1.04

=== ALPHA 2.2 (antes) — build simulada, paso 10 s ===
 min niv  spawn kills  vivos(max)  HP entra/s  DPS ef.  ratio  XP/min cofres  build
  0-1    6     55    55      0 ( 12)         16       40   2.44     65    0.1  pico1 mini2 huev2 | suer1
  1-2    8     84    84      0 ( 14)         32      121   3.78    108    0.2  pico2 mini2 huev2 lanz1 | suer1
  2-3   12    159   159      0 ( 41)        108      224   2.07    247    0.2  pico2 mini3 huev3 lanz2 | suer1 iman1
  3-4   15    168   168      0 ( 28)        168      520   3.09    331    7.4  pico3 mini5 huev5 lanz4 | suer2 iman1 pata1 cora1
  4-5   20    299   299      0 ( 62)        367     2781   7.57   1051   20.0  pico5 mini5 huev5 lanz5 plum2 poll1 | suer5 iman4 pata4 cora4
  5-6   25    339   339      0 ( 69)        498     3685   7.40   1288   34.3  pico5 mini5 huev5 lanz5 plum5 poll5 | suer5 iman4 pata4 cora4 casc5
  6-7   27    341   341      0 ( 76)        546     3877   7.11    808   48.7  pico5 mini5 huev5 lanz5 plum5 poll5 | suer5 iman4 pata4 cora4 casc5
  7-8   29    404   404      0 ( 97)        820     3877   4.73   1025   65.8  pico5 mini5 huev5 lanz5 plum5 poll5 | suer5 iman4 pata4 cora4 casc5
  8-9   31    408   408      0 ( 68)       1006     3877   3.85   1035   83.0  pico5 mini5 huev5 lanz5 plum5 poll5 | suer5 iman4 pata4 cora4 casc5
  9-10   32    292   292      0 ( 49)        814     3877   4.76    741   95.3  pico5 mini5 huev5 lanz5 plum5 poll5 | suer5 iman4 pata4 cora4 casc5
  TOTAL: nivel 32 · kills 2549 · XP recogido 6698 · cofres 95.3 · elecciones 126 (sin nada que subir: 75) · spawn bloqueado por tope 0
  build final: pico5 mini5 huev5 lanz5 plum5 poll5 | suer5 iman4 pata4 cora4 casc5 · vida max 180

=== ALPHA 3 (propuesta) — build simulada, paso 10 s ===
 min niv  spawn kills  vivos(max)  HP entra/s  DPS ef.  ratio  XP/min cofres  build
  0-1    4     51    51      0 ( 17)         18       30   1.64     56    0.0  pico1 mini2 huev1 | 
  1-2    7     78    78      0 ( 13)         37       60   1.61     96    0.0  pico2 mini2 huev2 | suer1
  2-3   10    148   140      8 ( 44)        123      116   0.94    192    0.0  pico2 mini3 huev2 lanz1 | suer1 iman1
  3-4   13    150   135     23 ( 76)        156      140   0.89    199    1.0  pico2 mini4 huev3 lanz2 | suer2 iman1
  4-5   16    227   230     20 ( 59)        300      297   0.99    354    1.0  pico3 mini4 huev4 lanz2 | suer2 iman1 pata1
  5-6   18    277   260     37 ( 75)        413      398   0.96    400    1.0  pico3 mini5 huev4 lanz3 | suer2 iman1 pata1
  6-7   21    291   328      0 ( 85)        482      874   1.81    503    2.0  pico4 mini5 huev5 lanz4 | suer2 iman1 pata1 cora1
  7-8   23    347   335     12 ( 81)        744      860   1.16    536    3.0  pico4 mini5 huev5 lanz5 | suer3 iman2 pata1 cora1
  8-9   25    262   274      0 ( 71)        702     1347   1.92    453    3.0  pico5 mini5 huev5 lanz5 | suer3 iman2 pata2 cora1
  9-10   26    168   168      0 ( 28)        526     1293   2.46    279    3.0  pico5 mini5 huev5 lanz5 | suer3 iman2 pata2 cora2
  TOTAL: nivel 26 · kills 2000 · XP recogido 3140 · cofres 3.0 · elecciones 28 (sin nada que subir: 0) · spawn bloqueado por tope 7
  build final: pico5 mini5 huev5 lanz5 | suer3 iman2 pata2 cora2 · vida max 136
  mini-jefe Zorro Alfa: entra 3:15, cae ~3:40 (25 s de pelea)
  mini-jefe Mapache Blindado: entra 5:40, cae ~6:10 (30 s de pelea)
  mini-jefe Murcielago Mayor: entra 7:35, cae ~8:00 (25 s de pelea)

=== LAS 3 BUILDS (mismo modelo) ===
 config              build  nivel kills cofres  DPS horda 8:30  DPS jefe 8:30  Chef(s)
 ALPHA 2.2 (antes)   mixta    32   2549   95.3        3373           810         9   pico5 mini5 huev5 lanz5 plum5 poll5 | suer5 iman4 pata4 cora4 casc5
 ALPHA 2.2 (antes)   guns     32   2549   95.3        1587           702        10   pico5 esco5 rifl5 mini5 plum5 poll5 | suer5 iman4 pata4 casc5
 ALPHA 2.2 (antes)   area     32   2549   95.3        3685           762         9   pico5 lanz5 huev5 torn5 plum5 poll5 | iman3 cora5 pata4 suer5 casc5
 ALPHA 3 (propuesta) mixta    26   2000    3.0        1256           396        61   pico5 mini5 huev5 lanz5 | suer3 iman2 pata2 cora1
 ALPHA 3 (propuesta) guns     25   1898    3.0         793           425        56   pico4 esco5 rifl5 mini5 | suer3 iman2 pata2 casc1
 ALPHA 3 (propuesta) area     26   2006    3.0        1372           303        79   pico5 lanz5 huev5 torn5 | iman2 cora2 pata2 suer2

=== DPS TEORICO POR ARMA Y NIVEL (horda / objetivo unico) ===
 -- ALPHA 2.2 (antes)
    picotazo      horda 27/84/124/278/606            jefe 27/42/62/92/152
    huevos        horda 60/139/421/868/2728          jefe 17/26/79/122/307
    plumas        horda 40/92/142/289/695            jefe 19/36/56/85/136
    cacareo       horda 28/45/73/115/202             jefe 4/6/10/16/29
    pollitos      horda 10/32/49/109/240             jefe 10/32/49/109/240
    tornado       horda 54/78/216/300/648            jefe 6/9/25/35/76
    escopeta      horda 24/40/69/132/262             jefe 17/28/49/93/185
    rifle         horda 29/45/117/252/538            jefe 29/45/71/110/182
    minigun       horda 23/36/58/92/157              jefe 22/34/54/86/147
    lanzahuevos   horda 57/84/248/371/883            jefe 14/21/62/93/221
 -- ALPHA 3 (propuesta)
    picotazo      horda 22/33/96/142/332             jefe 22/33/48/71/111
    huevos        horda 51/73/212/458/988            jefe 14/21/60/86/185
    plumas        horda 37/82/121/240/453            jefe 17/32/48/71/107
    cacareo       horda 24/37/58/90/147              jefe 3/5/8/13/21
    pollitos      horda 10/32/49/109/240             jefe 10/32/49/109/240
    tornado       horda 48/66/180/252/522            jefe 6/8/21/29/61
    escopeta      horda 27/49/99/163/305             jefe 19/35/69/115/215
    rifle         horda 33/87/136/299/645            jefe 33/53/83/130/219
    minigun       horda 26/43/69/115/201             jefe 24/40/64/108/187
    lanzahuevos   horda 48/68/197/288/649            jefe 12/17/49/72/162

=== ENEMIGOS POR MINUTO: HP (dano de contacto) ===
 -- ALPHA 2.2 (antes)  (hpMult m0=1.00 m3=1.72 m6=2.44 m9=3.76)
    rata        xp1  m0:    12 ( 6.0) v102  m3:    21 ( 7.4) v109  m6:    29 ( 8.9) v115  m9:    45 (10.3) v122
    zorro       xp2  m0:    30 (12.0) v148  m3:    52 (14.9) v158  m6:    73 (17.8) v168  m9:   113 (20.6) v177
    murcielago  xp2  m0:    18 ( 8.0) v172  m3:    31 ( 9.9) v183  m6:    44 (11.8) v195  m9:    68 (13.8) v206
    mapache     xp4  m0:    98 (18.0) v77  m3:   169 (22.3) v82  m6:   239 (26.6) v87  m9:   368 (31.0) v92
 -- ALPHA 3 (propuesta)  (hpMult m0=1.00 m3=1.78 m6=2.56 m9=4.54)
    rata        xp1  m0:    15 ( 7.0) v108  m3:    27 ( 8.9) v117  m6:    38 (10.8) v126  m9:    68 (12.7) v134
    zorro       xp2  m0:    38 (13.0) v160  m3:    68 (16.5) v173  m6:    97 (20.0) v187  m9:   173 (23.5) v198
    murcielago  xp2  m0:    22 (10.0) v184  m3:    39 (12.7) v199  m6:    56 (15.4) v215  m9:   100 (18.1) v228
    mapache     xp3  m0:   122 (19.0) v82  m3:   217 (24.1) v89  m6:   312 (29.3) v96  m9:   554 (34.4) v102

=== XP: curva y ritmo ===
 -- ALPHA 2.2 (antes): xpRequired n1/2/3/5/10/15/20/25/30 = [4, 7, 12, 24, 71, 144, 241, 364, 511]
    XP acumulado para llegar a N10=244, N15=735, N20=1639, N25=3080, N28=4255, N30=5184, N35=8075
 -- ALPHA 3 (propuesta): xpRequired n1/2/3/5/10/15/20/25/30 = [6, 11, 16, 29, 72, 130, 201, 288, 389]
    XP acumulado para llegar a N10=282, N15=752, N20=1539, N25=2712, N28=3633, N30=4347, N35=6516

=== CONTACTO: quieto y rodeado (sin contar que tus armas limpian) ===
 atacantes en contacto: min1=4, min4=6, min7=7 (lo que cabe con la separacion 0.82)
 ALPHA 2.2 (antes)   min 1: peor golpe 13 solo / 13 rodeado cada 0.7 s -> 19 DPS bruto; vida 100 = muere en ~8.7 s quieto
 ALPHA 2.2 (antes)   min 4: peor golpe 24 solo / 24 rodeado cada 0.7 s -> 34 DPS bruto; vida 180 = muere en ~8.6 s quieto
 ALPHA 2.2 (antes)   min 7: peor golpe 18 solo / 18 rodeado cada 0.7 s -> 26 DPS bruto; vida 180 = muere en ~11.2 s quieto
 ALPHA 2.2 (antes)   min 4: DPS efectivo 2781 vs 367 HP/s que entra (x7.57) -> la pantalla se borra sola: quieto ni te tocan
 ALPHA 2.2 (antes)   min 7: DPS efectivo 3877 vs 820 HP/s que entra (x4.73) -> la pantalla se borra sola: quieto ni te tocan
 ALPHA 2.2 (antes)   moviendose bien: ~min1 23 de dano/min, min4 59 de dano/min, min7 91 de dano/min, min9 116 de dano/min
 ALPHA 3 (propuesta) min 1: peor golpe 14 solo / 22 rodeado cada 0.6 s -> 36 DPS bruto; vida 100 = muere en ~3.4 s quieto
 ALPHA 3 (propuesta) min 4: peor golpe 26 solo / 45 rodeado cada 0.6 s -> 75 DPS bruto; vida 100 = muere en ~1.7 s quieto
 ALPHA 3 (propuesta) min 7: peor golpe 31 solo / 54 rodeado cada 0.6 s -> 90 DPS bruto; vida 118 = muere en ~1.6 s quieto
 ALPHA 3 (propuesta) min 4: DPS efectivo 297 vs 300 HP/s que entra (x0.99) -> la horda se acumula y te rodea si no te mueves
 ALPHA 3 (propuesta) min 7: DPS efectivo 860 vs 744 HP/s que entra (x1.16) -> aguantas solo si eliges donde estar
 ALPHA 3 (propuesta) moviendose bien: ~min1 27 de dano/min, min4 70 de dano/min, min7 110 de dano/min, min9 141 de dano/min

=== JEFES con el DPS esperado al llegar (build mixta) ===
 ALPHA 2.2 (antes)   8:30 El Chef            HP   7200 dano 26 vel 98 · nivel ~30 · DPS al jefe 810 -> 9 s de pelea (bomba = 480 HP)
 ALPHA 3 (propuesta) 3:15 Zorro Alfa         HP   2600 dano 22 vel 178 · nivel ~11 · DPS al jefe 113 -> 23 s
 ALPHA 3 (propuesta) 5:40 Mapache Blindado   HP   6800 dano 30 vel 88 · nivel ~18 · DPS al jefe 262 -> 26 s
 ALPHA 3 (propuesta) 7:35 Murcielago Mayor   HP  10800 dano 26 vel 196 · nivel ~23 · DPS al jefe 450 -> 24 s
 ALPHA 3 (propuesta) 8:30 El Chef            HP  24000 dano 30 vel 112 · nivel ~25 · DPS al jefe 396 -> 61 s de pelea (bomba = 900 HP)

=== COFRES Y ELECCIONES POR CORRIDA ===
 ALPHA 2.2 (antes)   cofres 95.3 + niveles 31 = 126 elecciones para 54 huecos de build
 ALPHA 3 (propuesta) cofres 3.0 + niveles 25 = 28 elecciones para 39 huecos de build
```
