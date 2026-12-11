# Cluck or Die — balance Alpha 3.1 (nerf de armas, alcances reales, comportamientos y Luna de Sangre)

Modelo: `tools/balance-model.py` (por defecto corre 3.1; `--legacy` = informe Alpha 3 intacto;
`--build mixta|guns|area`). Salida completa en §8. **No se tocó Swift ni GitHub.** Líneas citadas =
`CluckOrDie/GameScene.swift` Alpha 3 (0.3.0), 6.657 líneas.

## 0. Resumen en una frase

Las 10 armas pierden **37-76 % de DPS de horda a N5** y, lo que de verdad se va a notar, **dejan de
matar fuera de pantalla**: escopeta casi encima (122-160 pt), minigun media con dispersión
(225-272), rifle el único largo (405-465) pero lento, lanzahuevos con punto ciego de 165 pt, áreas
a la mitad de superficie, empuje a la mitad. La horda base no se toca; los jefes bajan de HP porque
el DPS cayó a la mitad (Chef 24.000 → **13.800**, que con las armas nuevas es *más* pelea que los
24.000 de antes: ~73 s mixta contra ~48 s reales en 0.3.0).

## 1. Calibración con el dato humano (por qué el modelo Alpha 3 falló)

El único dato de William sobre 0.3.0 es cualitativo — sigue muy fácil, debuff de todas las armas y
limitar el rango de las pistolas — sin telemetría de kills/nivel/tiempos. No se inventan: lo que se
audita es por qué el modelo subestimó el DPS real, y el código lo explica entero:

1. **Ningún cooldown se gasta sin blanco.** Sin objetivo, cada arma reintenta a los 0,07-0,18 s
   (`updatePeck` l.4121, `updateEggs` l.4157, plumas l.4238, cacareo l.4278, escopeta l.5962, rifle
   l.5987, minigun l.6005, lanzahuevos l.6023). La eficiencia 0,34-0,52 del modelo viejo castigaba
   disparos al aire que en el código no existen.
2. **Todo apunta solo y la horda se apelotona.** Autoapuntado al más cercano, huevos y semillas
   homing, áreas que pegan a `radio + enemy.radius` (cacareo: `radio + 30`, l.4273) sobre enemigos
   que convergen con separación de solo 0,82 de radios (l.3773). 2,4 bichos en una explosión de
   118+20 pt era conservador de más; 3,4 sigue siendo prudente.
3. **Se mataba fuera de pantalla.** Pantalla de referencia ~390×844 pt, pollo al centro: borde
   lateral a **195 pt**, borde superior/inferior a **422**, esquina a ~465. Alcances reales 0.3.0
   (las balas nacen 40 pt por delante, `fireBullet` l.5907): rifle adquiere a 640 y la bala viaja
   1020×0,85 = 867 (+40 = **907 pt, 2,3 anchos de pantalla**); minigun 540 / 652; lanzahuevos 580
   sin mínimo; huevos buscan a 540 y rebotan a 400; plumas se disparan con blanco a 480; pollitos
   disparan a 360 desde una órbita de 72 (hasta 432 del pollo). La presión de contacto que el modelo
   suponía no llegaba nunca a formarse: lo que entraba por el borde moría antes de ser horda.
4. **Knockback por todas partes** (cacareo 400, granada 300, escopeta 180/perdigón, huevos 170,
   rifle 150, picotazo 130, más el empuje al recibir golpe): lo poco que llegaba, no se quedaba.

Calibración adoptada (`SUPUESTOS_30_HUMANO`): eficiencia densa 0,52 → **0,74**, objetivos por área
+30-45 % (huevo 3,4, granada 4,6, cacareo 10, tornado 4,2, pluma 2,3/trayecto), foco a jefe 0,48 →
0,60. Con eso, 0.3.0 simulado da ratios DPS/HP-que-entra de **1,9-3,7** desde el minuto 3, 0 spawns
bloqueados y El Chef en ~48 s: exactamente el "sigue muy fácil" de William. Para 3.1 la eficiencia
densa baja solo a 0,68, a propósito: con la horda encima el autoapuntado sigue aterrizando; lo que el
rango corto quita es **seguridad y DPS a distancia**, no DPS rodeado. Si aun así la primera partida
dice otra cosa, las perillas están en §7.

Objetivo 3.1 normal: ratio **0,8-1,1** en los minutos con mini-jefe (la horda se acumula y hay que
elegir sitio), tope de 85 tocado en los picos, corrida buena N23-26, mini-jefes de 20-40 s según
build, Chef de 48 s (guns a bocajarro) a 95 s (área). Difícil de base, matable siempre.

## 2. Alcances: la escalera nueva (pt y fracción de pantalla ~390×844)

Rango = distancia **desde el pollo** (no desde la boca del cañón: ver nota de implementación en §6).
% ancho = pt/390, % alto = pt/844. Recuerda: borde lateral a 195 pt (50 % del ancho), así que todo
lo que pasa de ~200 ya pega fuera de pantalla por los lados; solo el rifle y el lanzahuevos viven ahí.

| Arma | Alcance 0.3.0 (real) | Alcance 3.1 N1→N5 | 3.1 N5 en pantalla | Identidad |
|---|---|---|---|---|
| Picotazo | 132-172 | **84-114** | 29 % ancho · 14 % alto | cuerpo a cuerpo |
| Escopeta | 275-360 (+adquiere a 285-370) | **122-160** | 41 % · 19 % | casi encima, falloff |
| Cacareo (radio) | 168-278 efectivos | **108-178** | 46 % · 21 % | empujón defensivo |
| Tornado (órbita+radio) | hasta ~346 | órbita 75-145 + r 50-80 = **~225** | 58 % · 27 % | barre cerca |
| Plumas | nominal 245-345, real ~203-265* | **170-240** efectivos | 62 % · 28 % | boomerang corto |
| Pollitos | hasta ~432 del pollo | órbita 62 + 205 = **~267** | 68 % · 32 % | patrulla contenida |
| Minigun | 652 | **225-272** | 70 % · 32 % | media, dispersión ±0,13 rad |
| Huevos | busca 540, rebota 400 | busca **270-330**, rebota 190 | 85 % · 39 % | homing contenido |
| Lanzahuevos | 0-580 | **165-335 → 165-400** | 103 % · 47 % | punto ciego cercano |
| Rifle | 907 | **405-465** | 119 % · 55 % | único largo, lento |

\* Las plumas 0.3.0 frenan al 0,8/s durante `range/500` s (l.4535-4538): el alcance real es menor
que el nominal. En 3.1 se propone medir distancia recorrida para que `featherRange` sea el alcance
de verdad (§6).

## 3. Tablas antes / después por arma

DPS teórico con los supuestos de cada config (horda = con áreas y objetivos medios; jefe = objetivo
único grande). Niveles N1/N2/N3/N4/N5. "Knock" en pt/s de velocidad de empuje, como en el código
(frena ×7/s: 100 de knock ≈ 14 pt reales sobre un bicho normal).

### 3.1 Picotazo Relámpago — sigue siendo el ancla, ya no carrea
| | 0.3.0 | 3.1 |
|---|---|---|
| Daño | 13/18/24/32/42 | **12/16/21/28/36** |
| CD | 0,60/0,55/0,50/0,45/0,38 | **0,70/0,66/0,62/0,58/0,52** |
| Objetivos | 1/1/2/2/3 | 1/1/2/2/3 (igual: el nerf es daño/CD/rango) |
| Rango | 132/140/148/158/172 | **84/90/96/104/114** (22-29 % ancho) |
| Knock | 130 | **70** |
| DPS horda | 22/33/96/142/332 | **17/24/68/97/208 (−37 % N5)** |
| DPS jefe | 22/33/48/71/111 | **17/24/34/48/69 (−37 %)** |

84 pt con radio de contacto de 33-44: picas antes de que muerdan, pero ya los tienes en la cara.
La rata de 15 HP sigue siendo 2 picotazos a N1 (12+12) y 1 a N2 con crítico; el arranque no se rompe.

### 3.2 Huevos Explosivos — el peor ofensor, el nerf más grande
| | 0.3.0 | 3.1 |
|---|---|---|
| Daño | 18/24/32/42/54 | **15/20/27/36/48** |
| CD | 1,70/1,58/1,45/1,32/1,18 | **2,00/1,92/1,82/1,72/1,58** |
| Cantidad | 1/1/2/2/3 | **1/1/2/2/2** |
| Rebotes | 1/1/1/2/2, daño entero | **0/1/1/2/2, cada rebote pega el 78 % del anterior** |
| Radio explosión | 76/84/92/102/118 | **54/60/66/74/84** (51 % de superficie a N5) |
| Alcance | busca 540, rebota a 400, re-apunta a 420 | **busca 270/285/300/315/330, rebota a 190, re-apunta a 220** |
| Knock / velocidad / vida | 170 / 430 / 4,5 s | **80 / 400 / 2,8 s** |
| DPS horda | 72/103/300/649/1400 | **17/43/121/230/334 (−76 % N5)** |
| DPS jefe | 14/21/60/86/185 | **9/12/34/48/70 (−62 %)** |

Sigue siendo el mejor DPS de horda del juego a N5 (334): homing + área se paga con CD y decay, no
desaparece. Sin rebote a N1 el primer huevo es una granada pequeña, no una cadena.

### 3.3 Plumas Boomerang — atraviesan, pero no a todo el corral
| | 0.3.0 | 3.1 |
|---|---|---|
| Daño | 12/16/22/30/40 | **11/15/20/27/36** |
| CD | 2,20/2,00/1,85/1,70/1,50 | **2,60/2,45/2,30/2,12/1,92** |
| Cantidad | 2/3/3/4/5 | **2/2/3/3/4** |
| Alcance | nominal 245-345 (real ~203-265), dispara a 480 | **170/185/200/218/240 efectivos, dispara solo con blanco a alcance+20** |
| Penetración | infinita por trayecto | **máx 3/3/4/4/5 impactos por trayecto** (ida y vuelta cuentan aparte) |
| Knock | 90 | **45** |
| DPS horda | 50/110/164/325/613 | **27/39/83/122/240 (−61 % N5)** |
| DPS jefe | 17/32/48/71/107 | **11/16/23/33/49 (−54 %)** |

### 3.4 Cacareo Sónico — utilidad defensiva, no escoba
| | 0.3.0 | 3.1 |
|---|---|---|
| Daño | 11/16/23/32/45 | **11/16/22/30/40** |
| CD | 3,20/3,00/2,80/2,50/2,15 | **3,80/3,60/3,40/3,10/2,80** |
| Radio | 138/158/180/208/248 (+30 en el chequeo) | **108/122/138/156/178 exactos** (+ radio del enemigo) |
| Knock | 240/270/300/340/400 | **150/170/195/225/265** |
| DPS horda | 34/53/82/128/209 | **17/27/39/58/86 (−59 % N5)** |
| DPS jefe | 3/5/8/13/21 | **3/4/6/10/14 (−32 %)** |

265 de knock a N5 ≈ 38 pt reales: te quita el mordisco de encima y te da un segundo, no limpia la
pantalla. Quien lo coja, que sea por eso.

### 3.5 Pollitos Valientes — patrulla contenida
| | 0.3.0 | 3.1 |
|---|---|---|
| Daño | 9/13/18/24/33 | **9/13/18/25/34** (casi igual: el nerf es cantidad/rango/homing) |
| CD | 0,90/0,82/0,74/0,66/0,55 | **1,00/0,94/0,88/0,80/0,70** |
| Cantidad | 1/2/2/3/4 | **1/2/2/3/3** |
| Órbita / alcance | 72 / 360 desde el pollito (432 del pollo) | **62 / 205 desde el pollito (~267 del pollo)** |
| Semilla | homing perfecto, 480 pt/s, 1,6 s | **giro limitado (dt×6, como el huevo), 440 pt/s, 0,65 s** |
| Knock | 0 | 0 |
| DPS horda | 10/32/49/109/240 | **9/28/41/94/146 (−39 % N5)** |
| DPS jefe | 10/32/49/109/240 | **8/25/37/84/131 (−45 %)** |

En 0.3.0 eran el mejor DPS a jefe "gratis" del juego (240, homing perfecto desde 432 pt). Ahora
defienden el círculo del pollo y fallan contra lo que se mueve rápido de lado.

### 3.6 Tornado de Plumas — cerca y con hambre justa
| | 0.3.0 | 3.1 |
|---|---|---|
| DPS por tornado | 16/22/30/42/58 | **13/18/24/32/44** |
| Cantidad | 1/1/2/2/3 | **1/1/2/2/2** |
| Radio | 66/74/82/92/106 | **50/56/62/70/80** (57 % de superficie) |
| Órbita | 165 ± 75 (90-240) | **110 ± 35 (75-145)** |
| Succión | 55 por tick de 0,25 s | **25** |
| DPS horda | 67/92/252/353/731 | **36/50/134/179/246 (−66 % N5)** |
| DPS jefe | 6/8/21/29/61 | **4/5/14/19/26 (−57 %)** |

La succión de 55 cada 0,25 s era una aspiradora que apelotonaba la horda para las demás áreas; 25
sugiere, no recoge.

### 3.7 Escopeta de Maíz — cortísima, casi encima
| | 0.3.0 | 3.1 |
|---|---|---|
| Daño/perdigón | 8/11/15/20/27 | **7/10/14/19/25** |
| CD | 1,15/1,05/0,95/0,86/0,76 | **1,32/1,24/1,16/1,07/0,97** |
| Perdigones | 5/6/8/9/11 | **5/6/7/8/9** |
| Alcance (desde el pollo) | 275-360, adquiere a alcance+50 | **122/130/138/148/160, adquiere solo dentro del alcance** |
| Abanico | 0,58 rad | **0,78 rad** |
| Falloff | no | **100 % hasta el 55 % del alcance → 45 % al final, lineal** |
| Knock/perdigón | 180 | **85** |
| DPS horda | 31/55/111/184/344 | **18/33/57/97/158 (−54 % N5)** |
| DPS jefe | 19/35/69/115/215 | **19/34/59/99/162 (−24 % N5)** |

Nota honesta: el DPS a jefe baja menos porque el modelo ahora le da el 70 % de perdigones al jefe
(antes 55 %): a 160 pt máximo *tienes* que estar cerca, y de cerca entran más. El nerf real de la
escopeta es que ese DPS se cobra a distancia de mordisco, con la mitad de empuje y falloff si te
alejas. Es el trato correcto para una escopeta.

### 3.8 Rifle de Huevos — el único largo, lento y con penetración limitada
| | 0.3.0 | 3.1 |
|---|---|---|
| Daño | 20/28/38/52/70 | **32/43/58/78/104** (sube por tiro: es un rifle de cerrojo) |
| CD | 0,60/0,53/0,46/0,40/0,32 | **1,05/0,97/0,90/0,84/0,76** (2,4× más lento a N5) |
| Pierce | 0/1/1/2/3, daño entero | **0/1/1/2/2, cada atravesado pega el 60 % del anterior** |
| Alcance | adquiere 640, bala 907 | **405/420/435/450/465, y la bala muere ahí** |
| Knock / dispersión | 150 / ±0,012 rad | **90 / ±0,008 rad** (preciso: es su gracia) |
| DPS horda | 33/95/149/317/646 | **30/64/93/153/226 (−65 % N5)** |
| DPS jefe | 33/53/83/130/219 | **30/44/64/93/137 (−37 %)** |

465 pt a N5 = justo la esquina de la pantalla: el único arma que pega a todo lo visible, a cambio
de un tiro cada 0,76 s. Contra mapaches de frente ver §5.3 (el rifle es al que más le duele el
blindaje, y a propósito: hay que flanquear o dejar que el área lo ablande).

### 3.9 Minigun de Plumas — media distancia y con dispersión de verdad
| | 0.3.0 | 3.1 |
|---|---|---|
| Daño | 4,5/6,5/9/12,5/17 | **4,5/6,5/9/12/16** |
| CD | 0,16/0,14/0,12/0,10/0,078 | **0,175/0,16/0,145/0,13/0,112** |
| Alcance | adquiere 540, bala 652 | **225/235/245/258/272, y la bala muere ahí** |
| Dispersión | ±0,07 rad | **±0,13 rad** (±35 pt a 272: a una rata suelta le fallas, a la horda no) |
| Knock | 55 por bala (~700/s acumulados a N5) | **22** |
| DPS horda | 26/43/69/115/201 | **21/33/51/76/117 (−42 % N5)** |
| DPS jefe | 24/40/64/108/187 | **22/35/53/78/121 (−35 %)** |

El knock de la minigun era un muro invisible: 55 × 12,8 balas/s sobre el mismo blanco. 22 × 8,9
empuja, no detiene.

### 3.10 Lanzahuevos — artillería con punto ciego
| | 0.3.0 | 3.1 |
|---|---|---|
| Daño | 30/40/54/72/96 | **28/37/49/65/86** |
| CD | 2,00/1,88/1,75/1,60/1,42 | **2,45/2,32/2,18/2,02/1,88** |
| Cantidad | 1/1/2/2/3 | **1/1/1/2/2** |
| Radio | 105/118/132/148/170 | **78/86/95/106/120** (50 % de superficie) |
| Alcance | 0-580 | **mínimo 165 (punto ciego) · máximo 335/350/365/380/400** |
| Vuelo / knock | 0,72 s / 300 | **0,92 s (+0,10 por granada extra) / 150** |
| DPS horda | 69/98/284/414/933 | **37/51/72/206/293 (−69 % N5)** |
| DPS jefe | 12/17/49/72/162 | **8/11/16/45/64 (−61 %)** |

Regla del punto ciego: solo adquiere objetivos en el anillo 165-máximo; si todo está encima, no
dispara (reintenta a 0,14 s, como hoy). Rodeado, el lanzahuevos calla y te salvan el picotazo, la
escopeta o el cacareo: esa es la identidad. El vuelo de 0,92 s sobre la posición *al disparar*
significa que a lo rápido se le falla el centro y se le pega el borde.

## 4. Que siga matable: pajares, mini-jefes y El Chef

**Pajares: 60 → 45 HP, dorado 110 → 85.** Con alcances cortos, romper un pajar ya cuesta posición y
segundos con la horda viniendo; 60 HP sería castigo doble. Cuentas (salida del modelo, §8): picotazo
N1 4 golpes (~2,8 s pegado), N3 3; escopeta N1 2 descargas de cerca; rifle N2 2 tiros; minigun N2
~1,1 s; lanzahuevos N3 1 granada, pero hay que alejarse fuera del punto ciego. Dorado 85: 5
picotazos N3 o granada N4 + un picotazo. Rompible a propósito, ya no de paso con el área. Ojo con
`aimedPoint`: la regla del pajar (175/340 pt) tiene que respetar el alcance de cada arma — la
escopeta solo apunta al pajar si está a ≤ su alcance, y el lanzahuevos solo si está en su anillo
(≥165). `hayCloseRange` puede quedarse en 175 como techo, pero el alcance del arma manda.

**Mini-jefes** (HP fijo, mismos tiempos, daño/velocidad/radios/XP sin tocar):

| Mini-jefe | HP 0.3.0 → 3.1 | Pelea mixta | guns | área |
|---|---|---|---|---|
| 3:15 Zorro Alfa | 2.600 → **1.900** | ~22 s | ~15 s | ~39 s |
| 5:40 Mapache Blindado | 6.800 → **4.300** | ~33 s | ~16 s | ~35 s |
| 7:35 Murciélago Mayor | 10.800 → **6.400** | ~31 s | ~18 s | ~41 s |

En 0.3.0 real (calibrado) caían en 19/22/20 s con la mixta sin que la horda apretara; ahora duran
más *y* la pelea es cerca, con el tope de 85 tocado en los picos. Guns los funde rápido en el modelo
porque el foco supuesto (0,62) es el mismo para todas las builds; en partida la horda se mete entre
la escopeta y el jefe, así que esos 15-18 s son el suelo optimista, no la promesa.

**El Chef: 24.000 → 13.800 HP.** Con las armas 3.1, 24.000 serían ~127 s de mixta y ~165 s de área:
esponja, no dificultad. 13.800 da **~73 s mixta / ~48 s guns / ~95 s área** (en 0.3.0 calibrado:
48/42/63 con cero presión). Daño 30 (36 enojado), velocidad 112, embestida telegrafiada, adds y
spawn de pelea (2,8/s) sin tocar. La bomba sigue en 900 a jefes: ahora vale un 6,5 % del Chef, que
es lo que una bomba rara debe valer. Si William llega flojo (N20), la pelea se va a ~100-110 s con
la prórroga a 2,6/s: ganable y tensa.

**Horda base intacta**: spawn, mezcla, HP/daño/velocidad por especie, escalado por minuto, élites
0,9 %, contacto (+18 % por atacante extra, tope ×1,75, i-frames 0,60), curación y economía de maíz
no se mueven. El nerf es de armas y alcance, como pidió William; la presión extra viene de pelear
cerca y de §5. Resultado simulado (mixta): N23, 1.471 kills, 3 cofres, 536 spawns bloqueados por el
tope (en 0.3.0: 0), ratios 0,79-0,92 en los minutos 2-7 — esos minutos incluyen mini-jefe, y el
modelo le resta a la horda el DPS que va al jefe, así que el ratio "de horda sola" es algo mejor;
aun así, la pantalla se llena y hay que moverse. Área queda como la build de horda (N26, 1.917
kills, Chef lento) y guns como la de jefes (N22, 1.312 kills, vive apretada): identidad, no trampa.

## 5. Comportamientos enemigos (numérico, justo sin dash)

Principio: el pollo corre a **228 pt/s** (264 con Patas 2) y no hay dash. Todo especial es
telegrafiado ≥0,45 s (≥103 pt de huida), con dirección bloqueada antes de salir, recuperación que
lo deja vendido, y **topes de simultáneos** para que la noche sea dura y no una lotería. Los
especiales no cambian el HP ni el spawn: cambian dónde puedes estar parado.

### 5.0 Topes y ritmo global
- **Máx 4 especiales activos** (telegrafía + ejecución) a la vez en normal: **3 saltos de zorro** y
  **3 picados de murciélago** como subtopes, pero 4 en total. Con mini-jefe en pie: 3. Con El Chef:
  **2**. En Luna: +2 a cada tope (6 total, 4+4, Chef 3).
- **Token global**: un especial nuevo como mucho cada **0,8 s** (Luna 0,55 s), para que las
  telegrafías no nazcan en coro.
- Nada de especiales antes del **2:00** (zorro) / **3:00** (murciélago): la primera carta y la
  segunda arma llegan antes que el primer salto.
- Élite: puede hacer su especial, con el mismo tope (cuenta doble no; cuenta uno).
- Telegrafía legible y la misma para todos: se planta, tiembla, destello/ojos y una marca en el
  suelo en la dirección bloqueada. Sin marca no hay justicia que valga.

### 5.1 Zorro — salto telegrafiado
- Disparo: distancia **170-260 pt**, línea más o menos libre (si hay granero en medio, no salta),
  cooldown personal **5,5-8,0 s** aleatorio, primer salto no antes de 2,5 s de vida.
- Telegrafía **0,55 s** plantado (velocidad 0), agachado y temblando; la dirección se **bloquea a
  los 0,20 s del final** (apunta a donde estás, no a donde vas a estar: moverte de lado lo esquiva).
- Salto: **360 pt/s durante 0,42 s** (~151 pt), en línea recta, sin colisión con cercas/pajares
  (salta por encima; graneros y árboles sí lo paran). Daño de contacto **×1,25 mientras salta**.
- Recuperación **0,65 s** a velocidad ×0,45. Si falló, queda al otro lado y vendido.
- Justicia: 0,55 s de aviso = 125 pt de huida; el salto recorre 151 pt en línea. Quedarte quieto
  duele; dar dos pasos de lado, no.

### 5.2 Murciélago — picado
- Disparo: distancia **220-340 pt**, cooldown personal **7-10 s**, desde el 3:00.
- Telegrafía **0,45 s** en el sitio (hover, alas abiertas, chillido); dirección bloqueada a los
  **0,15 s** del final.
- Picado: **400 pt/s durante 0,48 s** (~192 pt), línea recta, sin zigzag, vuela sobre todo. Daño de
  contacto **×1,2** durante el picado.
- Recuperación **0,8 s** a velocidad ×0,5 y zigzag amplio (se pasa de largo y tarda en volver).
- El murciélago normal sigue en zigzag (onda 0,85, l.3446): el picado es el momento en que por fin
  va recto, y se lee.

### 5.3 Mapache — blindaje frontal que se puede flanquear (y romper)
El riesgo de diseño: con autoapuntado, casi todo le pega de frente, así que un frontal plano sería
"×2,5 HP y a otra cosa". Por eso gira lento y el blindaje se rompe:
- **Orientación propia**: `facingAngle` gira hacia el pollo a máx **1,4 rad/s** (el pollo lo orbita
  a 150 pt a ~1,5 rad/s: flanquearlo de cerca es posible, de lejos no). El arte se voltea como hoy;
  el blindaje se dibuja como placa/franja en el frente.
- **Arco frontal ±55°**: daño directo (balas, picotazo, plumas, semillas) **×0,38**, knock ×0,10;
  área (huevos, granadas, cacareo, tornado) **×0,65** (la explosión le entra por los lados).
- **Flanco** (±55-125°): ×1,0. **Espalda** (>125°): **×1,35**.
- **Rotura**: acumula el daño mitigado; al absorber el **45 % de su HP máximo** en daño frontal, el
  blindaje se rompe **3,0 s** (×1,0 por todas partes, placa caída, sonido) y luego vuelve a la mitad
  de aguante. Nadie se queda atascado contra un mapache: insistir funciona, flanquear funciona antes.
- En el modelo esto vale ~**×1,30 de HP efectivo** medio para el mapache (`hp_factor`), ya incluido
  en todas las corridas 3.1. Su HP en Swift sigue siendo 122.
- El **Mapache Blindado** (mini-jefe) usa la misma regla con arco ±60°, directo ×0,45, área ×0,75,
  rotura al 30 % de su HP máximo y 4 s roto — si no, la build de guns lo pelea de frente para siempre.
  (Su HP de 4.300 ya cuenta con esto en espíritu: en el modelo el mini-jefe no lleva factor, así que
  en partida durará algo más que los 16-35 s simulados si nadie flanquea. Perilla en §7.)

### 5.4 Ratas — manadas
- Mismo ritmo total de spawn, pero las ratas nacen en **manadas de 4-7** (4 en min 0-2, 5 en 3-5,
  6 en 6-7, 7 desde el 8; Luna +2) por el mismo borde, en abanico de ±60 pt, con velocidad de
  manada sincronizada (±4 pt/s entre ellas). Implementación: el acumulador de spawn gasta la manada
  entera de golpe cuando toca rata y cabe; si el tope no deja, nace manada parcial (mín 2) o espera.
- **Flanqueo**: cada rata apunta a un punto desplazado del pollo (offset fijo por rata, **±35-70 pt**
  en el eje perpendicular, que se cierra a 0 al llegar a <90 pt). La manada no llega en fila: llega
  en media luna.
- **Valor de manada**: con ≥4 ratas vivas a <130 pt de ella, **+12 % de velocidad**. Sin bonus de
  daño (el contacto ya escala con atacantes; siete ratas rodeándote ya son el castigo).
- Sin especial activo ni telegrafía: su peligro es el número y la forma, y el área corta las sigue
  barriendo si te quedas a recibirlas en el sitio correcto.

## 6. Modo Luna de Sangre (cruel, corrida entera)

Modo aparte, no el evento de las 4:30. En Luna el evento de luna del minuto 4:30 **no existe** (la
luna es la corrida; nada de multiplicadores apilados) y en su sitio hay una oleada de ratas a las
5:00. Tope de **85 enemigos intacto**: es presupuesto de rendimiento, no de balance; la crueldad
viene de aguante, daño, ritmo de reposición y curación escasa.

| Perilla | Normal 3.1 | Luna de Sangre |
|---|---|---|
| Spawn | tabla 0,85…5,95 | **×1,28** → [1.09, 1.66, 2.43, 3.20, 4.03, 4.93, 5.89, 6.85, 7.62, 4.61] |
| HP enemigo | `hpMult` base | **×1,22** sobre todo el escalado |
| Daño de contacto | base ×(1+0,09m) | **×1,28** |
| Velocidad | base | **×1,09** (zorro min 9 ~216 < 228 del pollo; murciélago ~249 pero en zigzag) |
| Contacto | +18 %/atacante, tope ×1,75, i-frames 0,60 | **+24 %, tope ×2,0, i-frames 0,55** |
| Élites | 0,9 % desde min 3 | **2,2 % desde min 2** |
| Eventos | 2:00 18 murc. · 2:30 16 zorros · 4:30 luna ×1,40 · 6:30 22 zorros · 7:00 26 murc. | **2:00 24 · 2:30 22 · 5:00 30 ratas · 6:30 30 · 7:00 34**, sin evento de luna |
| Mini-jefes | 1.900 / 4.300 / 6.400 | **HP ×1,25** (2.375 / 5.375 / 8.000), **daño ×1,2** (26/36/31), mismos tiempos |
| El Chef | 13.800, daño 30, vel 112 | **16.800 (×1,22), daño 36 (enojado 42), vel 120**, adds 6 ratas/10 s |
| Spawn con Chef / prórroga | 2,8 / 2,6 | **3,4 / 3,2** |
| Especiales (§5) | 4 activos, token 0,8 s | **6 activos (4+4), token 0,55 s, desde 1:30/2:30, cooldowns ×0,8** |
| Curación | corazón 18, chance 0,6 %+0,6 %/Trébol, sancocho 35 | **corazón 11, chance ×0,60, sancocho 20**, pajar: corazón 18 %→10 %, estrella 4 %→2 %, bomba 3 %→2 % |
| Escudo / estrella | 2 cargas / 5 s | **1 carga / 4 s** |
| Maíz | ×1,0 | **×1,20** (ver nota) |
| Puntuación | base | **×2,5 al total**, récord separado por modo |

Nota del maíz ×1,20: sin él, Luna es matemáticamente imposible en el modelo (entra ×1,56 de HP/s y
la build se queda 4 niveles atrás), y "cruel" debe ser "casi nadie lo pasa", no "el spreadsheet dice
que no". Como el maíz es `Int`, hay que acumular la fracción al recoger (`xpCarry: Double`, se suma
`value * 1.20` y se entrega la parte entera), si no la rata de 1 XP no nota nada. Aun con eso, Luna
simulada: mixta N26 con 941 spawns bloqueados y ratios 0,66-0,97 en los minutos 2-5 y 7-8, Chef ~83 s;
guns vive al tope casi toda la noche (1.175 bloqueados); área es la build de Luna (N29, Chef ~110 s).
El contacto rodeado en Luna: 66 de golpe cada 0,55 s en el minuto 4 — rodeado y quieto, muerto en
menos de un segundo y medio. Eso es cruel. Que el juego lo diga antes de empezar.

## 7. Constantes Swift listas para implementar

Nombres existentes de `enum Balance` donde los hay; nuevos marcados con `// NUEVA`. Rangos de guns
**desde el pollo**: como `fireBullet` nace 40 pt por delante, la vida de la bala es
`(range - 40) / speed` (escopeta: `+ randF(-6, 8)` de gracia). La adquisición (`aimedPoint`) usa el
mismo `range`, sin el `+50` de la escopeta actual.

```swift
// Jefes y pajares (Alpha 3.1)
static let bossHP: Double = 13800          // era 24000: el DPS cayó a la mitad
static let hayHP: Double = 45              // era 60
static let hayGoldHP: Double = 85          // era 110
static let miniBosses: [MiniBossSpec] = [
    MiniBossSpec(kind: .zorroAlfa, at: 195, hp: 1900, damage: 22,
                 speed: 178, radius: 28, xp: 18, displayScale: 1.7),
    MiniBossSpec(kind: .mapacheBlindado, at: 340, hp: 4300, damage: 30,
                 speed: 88, radius: 38, xp: 24, displayScale: 1.8),
    MiniBossSpec(kind: .murcielagoMayor, at: 455, hp: 6400, damage: 26,
                 speed: 196, radius: 32, xp: 30, displayScale: 1.9)
]

// 1) Picotazo
static let peckDamage:   [Double] = [12, 16, 21, 28, 36]
static let peckCooldown: [Double] = [0.70, 0.66, 0.62, 0.58, 0.52]
static let peckRange:    [Double] = [84, 90, 96, 104, 114]
static let peckTargets:  [Int]    = [1, 1, 2, 2, 3]
static let peckKnock: CGFloat = 70                       // NUEVA (era 130 en updatePeck)

// 2) Huevos
static let eggDamage:   [Double] = [15, 20, 27, 36, 48]
static let eggCooldown: [Double] = [2.00, 1.92, 1.82, 1.72, 1.58]
static let eggCount:    [Int]    = [1, 1, 2, 2, 2]
static let eggBounces:  [Int]    = [0, 1, 1, 2, 2]
static let eggRadius:   [Double] = [54, 60, 66, 74, 84]
static let eggRange:    [Double] = [270, 285, 300, 315, 330]  // NUEVA (era 540 fijo)
static let eggBounceRange: CGFloat = 190                 // NUEVA (era 400)
static let eggRetargetRange: CGFloat = 220               // NUEVA (era 420)
static let eggBounceDecay: Double = 0.78                 // NUEVA: egg.damage *= esto al rebotar
static let eggKnock: CGFloat = 80                        // NUEVA (era 170)
// + velocidad 400 (era 430), vida 2.8 (era 4.5) en updateEggs

// 3) Plumas (alcance EFECTIVO: medir distancia recorrida, no outTime)
static let featherDamage:   [Double] = [11, 15, 20, 27, 36]
static let featherCooldown: [Double] = [2.60, 2.45, 2.30, 2.12, 1.92]
static let featherCount:    [Int]    = [2, 2, 3, 3, 4]
static let featherRange:    [Double] = [170, 185, 200, 218, 240]
static let featherMaxHits:  [Int]    = [3, 3, 4, 4, 5]  // NUEVA, por trayecto
static let featherKnock: CGFloat = 45                    // NUEVA (era 90)
// + dispara solo con blanco a featherRange + 20 (era 480); velocidad 470, vuelta 560

// 4) Cacareo (chequeo exacto: radio + enemy.radius, fuera el +30)
static let cluckDamage:   [Double] = [11, 16, 22, 30, 40]
static let cluckCooldown: [Double] = [3.80, 3.60, 3.40, 3.10, 2.80]
static let cluckRadius:   [Double] = [108, 122, 138, 156, 178]
static let cluckKnock:    [Double] = [150, 170, 195, 225, 265]

// 5) Pollitos
static let chickDamage:   [Double] = [9, 13, 18, 25, 34]
static let chickCooldown: [Double] = [1.00, 0.94, 0.88, 0.80, 0.70]
static let chickCount:    [Int]    = [1, 2, 2, 3, 3]
static let chickOrbit: CGFloat = 62                      // NUEVA (era 72 en updateChicks)
static let chickRange: CGFloat = 205                     // NUEVA (era 360), desde el pollito
// + semilla: giro limitado dt*6 (como el huevo), velocidad 440, vida 0.65

// 6) Tornado
static let tornadoDPS:    [Double] = [13, 18, 24, 32, 44]
static let tornadoCount:  [Int]    = [1, 1, 2, 2, 2]
static let tornadoRadius: [Double] = [50, 56, 62, 70, 80]
static let tornadoOrbitBase: Double = 110                // NUEVA (era 165)
static let tornadoOrbitAmplitude: Double = 35            // NUEVA (era 75)
static let tornadoSuction: CGFloat = 25                  // NUEVA (era 55/tick)

// 7) Escopeta: casi encima
static let shotgunDamage:   [Double] = [7, 10, 14, 19, 25]
static let shotgunCooldown: [Double] = [1.32, 1.24, 1.16, 1.07, 0.97]
static let shotgunPellets:  [Int]    = [5, 6, 7, 8, 9]
static let shotgunRange:    [Double] = [122, 130, 138, 148, 160]  // desde el pollo
static let shotgunSpread: CGFloat = 0.78                 // NUEVA (era 0.58)
static let shotgunKnock: CGFloat = 85                    // NUEVA (era 180)
static let shotgunFalloffStart: Double = 0.55            // NUEVA: fracción del alcance
static let shotgunFalloffEnd: Double = 0.45              // NUEVA: daño al final
// falloff: guardar en el proyectil distancia al nacer (40) + alcance; al pegar,
// t = clamp((dist - 0.55*range) / (0.45*range), 0, 1); daño *= 1 - 0.55*t

// 8) Rifle: único largo, lento
static let rifleDamage:   [Double] = [32, 43, 58, 78, 104]
static let rifleCooldown: [Double] = [1.05, 0.97, 0.90, 0.84, 0.76]
static let riflePierce:   [Int]    = [0, 1, 1, 2, 2]
static let rifleRange:    [Double] = [405, 420, 435, 450, 465]  // NUEVA (era 640/907)
static let riflePierceDecay: Double = 0.60               // NUEVA: bullet.damage *= esto al atravesar
static let rifleKnock: CGFloat = 90                      // NUEVA (era 150)
// + velocidad 980, dispersión ±0.008, vida (range-40)/980

// 9) Minigun: media con dispersión
static let minigunDamage:   [Double] = [4.5, 6.5, 9, 12, 16]
static let minigunCooldown: [Double] = [0.175, 0.16, 0.145, 0.13, 0.112]
static let minigunRange:    [Double] = [225, 235, 245, 258, 272]  // NUEVA (era 540/652)
static let minigunSpread: CGFloat = 0.13                 // NUEVA (era 0.07)
static let minigunKnock: CGFloat = 22                    // NUEVA (era 55)
// + velocidad 860, vida (range-40)/860

// 10) Lanzahuevos: punto ciego
static let launcherDamage:   [Double] = [28, 37, 49, 65, 86]
static let launcherCooldown: [Double] = [2.45, 2.32, 2.18, 2.02, 1.88]
static let launcherCount:    [Int]    = [1, 1, 1, 2, 2]
static let launcherRadius:   [Double] = [78, 86, 95, 106, 120]
static let launcherMinRange: CGFloat = 165               // NUEVA: punto ciego
static let launcherRange:    [Double] = [335, 350, 365, 380, 400]  // NUEVA (era 580)
static let launcherKnock: CGFloat = 150                  // NUEVA (era 300)
static let launcherFlight: Double = 0.92                 // NUEVA (era 0.72), +0.10 por extra
```

Comportamientos y Luna (nombres nuevos, todos en `Balance`):

```swift
// Especiales (Alpha 3.1): telegrafiados, con topes. Sin dash, todo se esquiva andando.
static let specialMaxActive: Int = 4          // 3 con mini-jefe, 2 con El Chef; Luna +2/+2/+1
static let specialMaxPerKind: Int = 3         // Luna 4
static let specialTokenInterval: Double = 0.8 // Luna 0.55
static let foxLeapFrom: Double = 120          // Luna 90
static let foxLeapMinRange: CGFloat = 170
static let foxLeapMaxRange: CGFloat = 260
static let foxLeapTelegraph: Double = 0.55    // dirección bloqueada a 0.20 del final
static let foxLeapLockAt: Double = 0.20
static let foxLeapSpeed: CGFloat = 360
static let foxLeapTime: Double = 0.42
static let foxLeapDamageMult: Double = 1.25
static let foxLeapRecovery: Double = 0.65     // velocidad x0.45
static let foxLeapCooldown: ClosedRange<Double> = 5.5...8.0
static let batDiveFrom: Double = 180          // Luna 150
static let batDiveMinRange: CGFloat = 220
static let batDiveMaxRange: CGFloat = 340
static let batDiveTelegraph: Double = 0.45
static let batDiveLockAt: Double = 0.15
static let batDiveSpeed: CGFloat = 400
static let batDiveTime: Double = 0.48
static let batDiveDamageMult: Double = 1.2
static let batDiveRecovery: Double = 0.8      // velocidad x0.5
static let batDiveCooldown: ClosedRange<Double> = 7.0...10.0
static let raccoonTurnRate: Double = 1.4      // rad/s hacia el pollo
static let raccoonFrontArc: Double = 55       // grados a cada lado; Blindado 60
static let raccoonFrontDirectMult: Double = 0.38   // Blindado 0.45
static let raccoonFrontAreaMult: Double = 0.65     // Blindado 0.75
static let raccoonBackMult: Double = 1.35     // >125 grados
static let raccoonGuardFraction: Double = 0.45     // del HP máx absorbido de frente; Blindado 0.30
static let raccoonGuardBreakTime: Double = 3.0     // Blindado 4.0
static let ratPackSize: [Int] = [4, 4, 4, 5, 5, 5, 6, 6, 7, 7]  // por minuto; Luna +2
static let ratPackSpeedBonus: Double = 1.12   // con >=4 ratas a <130 pt
static let ratFlankOffset: ClosedRange<CGFloat> = 35...70

// Modo Luna de Sangre (multiplicadores sobre el normal 3.1)
static let lunaSpawnMult: Double = 1.28
static let lunaHPMult: Double = 1.22
static let lunaDamageMult: Double = 1.28
static let lunaSpeedMult: Double = 1.09
static let lunaEliteChance: Double = 0.022    // desde el minuto 2
static let lunaContactExtraAttacker: Double = 0.24
static let lunaContactFactorCap: Double = 2.0
static let lunaContactIFrames: Double = 0.55
static let lunaMiniBossHPMult: Double = 1.25
static let lunaMiniBossDamageMult: Double = 1.2
static let lunaBossHP: Double = 16800
static let lunaBossDamage: Double = 36        // enojado 42
static let lunaBossSpeed: CGFloat = 120
static let lunaBossSpawnRate: Double = 3.4
static let lunaOvertimeRate: Double = 3.2
static let lunaHeartHeal: Double = 11
static let lunaHeartChanceMult: Double = 0.60
static let lunaSancochoHeal: Double = 20
static let lunaXPMult: Double = 1.20          // con acumulador fraccional al recoger
static let lunaScoreMult: Double = 2.5        // al total; récord separado
```

Notas de implementación que el balance necesita (no opcionales):
- `applyDamage` necesita saber **de dónde viene el golpe y si es área** para el mapache: añadir
  `source: CGPoint` y `area: Bool` (balas/plumas/semillas: posición del proyectil al pegar;
  picotazo: el pollo; explosiones/cacareo/tornado: centro del área, `area: true`). Sin esto el
  frontal no existe.
- El daño de contacto ×1,25/×1,2 de salto/picado: el sistema de contacto coge el peor atacante;
  basta un `damageMultNow` por enemigo que `updateContactDamage` multiplique.
- Textos de cartas (`weaponChoice`): actualizar descripciones de alcance/identidad (escopeta
  "de cerca o nada", lanzahuevos "no pega a lo que tiene encima", rifle "el único que llega lejos").
  Si las cartas prometen el alcance viejo, el nerf se siente como bug.
- El smoke test de CI debe seguir matando con estos alcances (si el pollo de CI se queda quieto en
  el centro, la escopeta ya no limpia la pantalla: que el guion se mueva hacia la horda).

**Perillas según la primera partida de William** (una a la vez):
1. *Se ahoga / la pantalla vive al tope y no es divertido* → `hpMultPerMinute 0.26 → 0.235` y
   `hpMultLatePerMinute 0.40 → 0.34` (probado: mixta N24, bloqueados 536→454, sin tocar armas).
2. *Sigue fácil* → no bajar más las armas: `contactExtraAttacker 0.18 → 0.24` y especiales desde
   1:30 con tope 5. El DPS ya está donde tiene que estar; lo siguiente es presión.
3. *Un jefe es esponja o trámite* → Chef ±1.500 HP por cada ~8 s; Mapache Blindado, si el frontal lo
   alarga demasiado en partida, 4.300 → 3.800 antes de tocar el blindaje.
4. *La escopeta se siente inútil* → alcance +15 pt en todos los niveles antes que daño: su problema
   nunca fue el número, es llegar.

Y sigue en pie lo de Alpha 3: que la pantalla de resultados anote nivel, kills, build y tiempo de
muerte del Chef. Con dos partidas reales, la eficiencia del modelo deja de ser una estimación.

## 8. Salida del modelo (`python3 tools/balance-model.py`, build mixta)

```
Cluck or Die — Alpha 3.1: 0.3.0 recalibrado con el dato humano vs 3.1 normal vs Luna de Sangre cruel.
SUPUESTOS ALPHA 3.0 (humano): eficiencia_min=0.5, eficiencia_max=0.74, huevos_por_explosion=3.4, granada_objetivos=4.6, cacareo_objetivos=10.0, tornado_objetivos=4.2, pluma_impactos=2.3, escopeta_acierto=0.88, rifle_penetracion_util=0.8, maiz_recogido_base=0.84, foco_jefe=0.6, foco_minijefe=0.68, buffs_dps=1.05
SUPUESTOS ALPHA 3.1 normal: eficiencia_min=0.4, eficiencia_max=0.68, huevos_por_explosion=2.3, cacareo_objetivos=6.0, tornado_objetivos=2.8, pluma_impactos=1.6, escopeta_acierto=0.8, rifle_penetracion_util=0.75, maiz_recogido_base=0.84, pajares_por_min=1.4, foco_jefe=0.52, foco_minijefe=0.62, huevos_jefe=1.15, granada_jefe=0.7, escopeta_jefe=0.7, tornado_jefe=0.3, minigun_horda=0.82, minigun_jefe=0.85, plumas_jefe_n=2.0, plumas_jefe_cortes=1.3, pollitos_jefe=0.9

=== ALPHA 3.0 (humano) — build simulada, paso 10 s ===
 min niv  spawn kills  vivos(max)  HP entra/s  DPS ef.  ratio  XP/min cofres  build
  0-1    5     51    51      0 ( 11)         18       59   3.23     58    0.0  pico1 mini2 huev1 | suer1
  1-2    7     78    78      0 ( 13)         37      108   2.90    101    0.0  pico2 mini2 huev2 | suer1
  2-3   11    148   148      0 ( 37)        123      191   1.55    213    0.0  pico2 mini3 huev3 lanz1 | suer1 iman1
  3-4   13    150   150      0 ( 27)        156      326   2.08    231    1.0  pico2 mini4 huev3 lanz2 | suer2 iman1
  4-5   16    227   227      0 ( 44)        300      579   1.93    365    1.0  pico3 mini4 huev4 lanz2 | suer2 iman1 pata1
  5-6   19    277   277      0 ( 54)        413      879   2.13    446    1.0  pico3 mini5 huev4 lanz3 | suer2 iman1 pata1 cora1
  6-7   21    298   298      0 ( 68)        493     1764   3.58    479    2.0  pico4 mini5 huev5 lanz4 | suer2 iman1 pata1 cora1
  7-8   24    347   347      0 ( 80)        744     2005   2.70    580    3.0  pico5 mini5 huev5 lanz5 | suer3 iman2 pata1 cora1
  8-9   25    262   262      0 ( 60)        702     2605   3.71    454    3.0  pico5 mini5 huev5 lanz5 | suer3 iman2 pata2 cora1
  9-10   26    168   168      0 ( 28)        526     2472   4.70    292    3.0  pico5 mini5 huev5 lanz5 | suer3 iman2 pata2 cora2
  TOTAL: nivel 26 · kills 2006 · XP recogido 3291 · cofres 3.0 · elecciones 28 (sin nada que subir: 0) · spawn bloqueado por tope 0
  build final: pico5 mini5 huev5 lanz5 | suer3 iman2 pata2 cora2 · vida max 136
  mini-jefe Zorro Alfa: entra 3:15, cae ~3:30 (15 s)
  mini-jefe Mapache Blindado: entra 5:40, cae ~6:10 (30 s)
  mini-jefe Murcielago Mayor: entra 7:35, cae ~8:00 (25 s)

=== ALPHA 3.1 normal — build simulada, paso 10 s ===
 min niv  spawn kills  vivos(max)  HP entra/s  DPS ef.  ratio  XP/min cofres  build
  0-1    5     51    51      0 ( 17)         18       23   1.27     58    0.0  pico1 mini2 huev1 | suer1
  1-2    7     78    78      0 ( 13)         37       49   1.32    100    0.0  pico2 mini2 huev2 | suer1
  2-3   10    148   120     28 ( 54)        135      109   0.80    173    0.0  pico2 mini3 huev2 lanz1 | suer1 iman1
  3-4   12    138   114     52 ( 85)        161      128   0.79    175    1.0  pico2 mini3 huev3 lanz2 | suer2 iman1
  4-5   15    175   171     55 ( 85)        262      240   0.92    276    1.0  pico3 mini4 huev3 lanz2 | suer2 iman1 pata1
  5-6   17    171   157     69 ( 85)        289      254   0.88    253    1.0  pico3 mini4 huev4 lanz3 | suer2 iman1 pata1
  6-7   19    173   194     49 ( 85)        320      347   1.08    312    2.0  pico3 mini5 huev5 lanz3 | suer2 iman1 pata1 cora1
  7-8   20    193   175     67 ( 85)        456      381   0.84    292    2.0  pico3 mini5 huev5 lanz4 | suer2 iman1 pata1 cora1
  8-9   22    177   225     19 ( 85)        543      651   1.20    374    3.0  pico4 mini5 huev5 lanz5 | suer3 iman1 pata1 cora1
  9-10   23    168   187      0 ( 47)        603      676   1.12    318    3.0  pico4 mini5 huev5 lanz5 | suer3 iman2 pata1 cora1
  TOTAL: nivel 23 · kills 1471 · XP recogido 2401 · cofres 3.0 · elecciones 25 (sin nada que subir: 0) · spawn bloqueado por tope 536
  build final: pico4 mini5 huev5 lanz5 | suer3 iman2 pata1 cora1 · vida max 118
  mini-jefe Zorro Alfa: entra 3:15, cae ~3:40 (25 s)
  mini-jefe Mapache Blindado: entra 5:40, cae ~6:20 (40 s)
  mini-jefe Murcielago Mayor: entra 7:35, cae ~8:10 (35 s)

=== ALPHA 3.1 LUNA — build simulada, paso 10 s ===
 min niv  spawn kills  vivos(max)  HP entra/s  DPS ef.  ratio  XP/min cofres  build
  0-1    5     65    62      3 ( 27)         29       27   0.95     83    0.0  pico1 mini2 huev1 | suer1
  1-2    9    100   103      0 ( 24)         58       66   1.14    156    0.0  pico2 mini3 huev2 lanz1 | suer1
  2-3   12    182   122     60 ( 85)        215      142   0.66    233    0.0  pico2 mini3 huev3 lanz2 | suer1 iman1
  3-4   14    104   109     55 ( 85)        155      151   0.97    211    1.0  pico3 mini4 huev3 lanz2 | suer2 iman1
  4-5   17    163   164     54 ( 85)        314      291   0.93    333    1.0  pico3 mini4 huev4 lanz3 | suer2 iman1 pata1
  5-6   19    185   165     74 ( 85)        358      303   0.85    335    1.0  pico3 mini5 huev4 lanz3 | suer2 iman1 pata1 cora1
  6-7   21    173   205     43 ( 85)        405      460   1.14    414    2.0  pico4 mini5 huev5 lanz4 | suer2 iman1 pata1 cora1
  7-8   22    198   171     69 ( 85)        583      464   0.80    358    2.0  pico4 mini5 huev5 lanz4 | suer3 iman1 pata1 cora1
  8-9   24    173   196     47 ( 85)        682      718   1.05    424    3.0  pico5 mini5 huev5 lanz5 | suer3 iman2 pata1 cora1
  9-10   26    194   187     55 ( 85)        894      828   0.93    407    3.0  pico5 mini5 huev5 lanz5 | suer3 iman2 pata2 cora2
  TOTAL: nivel 26 · kills 1483 · XP recogido 3025 · cofres 3.0 · elecciones 28 (sin nada que subir: 0) · spawn bloqueado por tope 941
  build final: pico5 mini5 huev5 lanz5 | suer3 iman2 pata2 cora2 · vida max 136
  mini-jefe Zorro Alfa: entra 3:15, cae ~3:40 (25 s)
  mini-jefe Mapache Blindado: entra 5:40, cae ~6:20 (40 s)
  mini-jefe Murcielago Mayor: entra 7:35, cae ~8:10 (35 s)

=== LAS 3 BUILDS ===
 config              build  nivel kills cofres bloqueados DPS horda 8:30  DPS jefe 8:30  Chef(s)
 ALPHA 3.0 (humano)  mixta    26   2006    3.0         0          2405           500        48   minis 3/3  pico5 mini5 huev5 lanz5 | suer3 iman2 pata2 cora1
 ALPHA 3.0 (humano)  guns     26   1986    3.0        21          1277           567        42   minis 3/3  pico5 esco5 rifl5 mini5 | suer3 iman2 pata2 casc1
 ALPHA 3.0 (humano)  area     26   2006    3.0         0          2712           383        63   minis 3/3  pico5 lanz5 huev5 torn5 | iman2 cora2 pata2 suer2
 ALPHA 3.1 normal    mixta    23   1471    3.0       536           655           189        73   minis 3/3  pico4 mini5 huev5 lanz4 | suer3 iman1 pata1 cora1
 ALPHA 3.1 normal    guns     22   1312    3.0       633           471           288        48   minis 3/3  pico3 esco5 rifl5 mini5 | suer2 iman1 pata2 casc1
 ALPHA 3.1 normal    area     26   1917    3.0        90           848           145        95   minis 3/3  pico5 lanz5 huev5 torn5 | iman2 cora2 pata1 suer2
 ALPHA 3.1 LUNA      mixta    26   1483    3.0       941           731           202        83   minis 3/3  pico4 mini5 huev5 lanz5 | suer3 iman2 pata1 cora1
 ALPHA 3.1 LUNA      guns     24   1239    3.0      1175           495           302        56   minis 3/3  pico3 esco5 rifl5 mini5 | suer3 iman1 pata2 casc1
 ALPHA 3.1 LUNA      area     29   2085    3.0       374           940           153       110   minis 3/3  pico5 lanz5 huev5 torn5 | iman2 cora3 pata2 suer3

=== DPS TEORICO POR ARMA Y NIVEL (horda / objetivo unico), supuestos de cada config ===
 -- ALPHA 3.0 (humano)
    picotazo      horda 22/33/96/142/332               jefe 22/33/48/71/111
    huevos        horda 72/103/300/649/1400            jefe 14/21/60/86/185
    plumas        horda 50/110/164/325/613             jefe 17/32/48/71/107
    cacareo       horda 34/53/82/128/209               jefe 3/5/8/13/21
    pollitos      horda 10/32/49/109/240               jefe 10/32/49/109/240
    tornado       horda 67/92/252/353/731              jefe 6/8/21/29/61
    escopeta      horda 31/55/111/184/344              jefe 19/35/69/115/215
    rifle         horda 33/95/149/317/646              jefe 33/53/83/130/219
    minigun       horda 26/43/69/115/201               jefe 24/40/64/108/187
    lanzahuevos   horda 69/98/284/414/933              jefe 12/17/49/72/162
 -- ALPHA 3.1 normal
    picotazo      horda 17/24/68/97/208                jefe 17/24/34/48/69
    huevos        horda 17/43/121/230/334              jefe 9/12/34/48/70
    plumas        horda 27/39/83/122/240               jefe 11/16/23/33/49
    cacareo       horda 17/27/39/58/86                 jefe 3/4/6/10/14
    pollitos      horda 9/28/41/94/146                 jefe 8/25/37/84/131
    tornado       horda 36/50/134/179/246              jefe 4/5/14/19/26
    escopeta      horda 18/33/57/97/158                jefe 19/34/59/99/162
    rifle         horda 30/64/93/153/226               jefe 30/44/64/93/137
    minigun       horda 21/33/51/76/117                jefe 22/35/53/78/121
    lanzahuevos   horda 37/51/72/206/293               jefe 8/11/16/45/64
 -- nerf N5 (horda / jefe), 0.3.0 humano -> 3.1
    picotazo      horda 332->208 (-37 %)       jefe 111->69 (-37 %)
    huevos        horda 1400->334 (-76 %)      jefe 185->70 (-62 %)
    plumas        horda 613->240 (-61 %)       jefe 107->49 (-54 %)
    cacareo       horda 209->86 (-59 %)        jefe 21->14 (-32 %)
    pollitos      horda 240->146 (-39 %)       jefe 240->131 (-45 %)
    tornado       horda 731->246 (-66 %)       jefe 61->26 (-57 %)
    escopeta      horda 344->158 (-54 %)       jefe 215->162 (-24 %)
    rifle         horda 646->226 (-65 %)       jefe 219->137 (-37 %)
    minigun       horda 201->117 (-42 %)       jefe 187->121 (-35 %)
    lanzahuevos   horda 933->293 (-69 %)       jefe 162->64 (-61 %)

=== JEFES con el DPS esperado al llegar (build mixta) ===
 ALPHA 3.0 (humano)  3:15 Zorro Alfa         HP   2600 dano 22 vel 178 · nivel ~12 · DPS al jefe 138 -> 19 s
 ALPHA 3.0 (humano)  5:40 Mapache Blindado   HP   6800 dano 30 vel 88 · nivel ~18 · DPS al jefe 310 -> 22 s
 ALPHA 3.0 (humano)  7:35 Murcielago Mayor   HP  10800 dano 26 vel 196 · nivel ~23 · DPS al jefe 532 -> 20 s
 ALPHA 3.0 (humano)  8:30 El Chef            HP  24000 dano 30 vel 112 · nivel ~25 · DPS al jefe 500 -> 48 s de pelea
 ALPHA 3.1 normal    3:15 Zorro Alfa         HP   1900 dano 22 vel 178 · nivel ~11 · DPS al jefe 85 -> 22 s
 ALPHA 3.1 normal    5:40 Mapache Blindado   HP   4300 dano 30 vel 88 · nivel ~16 · DPS al jefe 129 -> 33 s
 ALPHA 3.1 normal    7:35 Murcielago Mayor   HP   6400 dano 26 vel 196 · nivel ~20 · DPS al jefe 204 -> 31 s
 ALPHA 3.1 normal    8:30 El Chef            HP  13800 dano 30 vel 112 · nivel ~21 · DPS al jefe 189 -> 73 s de pelea
 ALPHA 3.1 LUNA      3:15 Zorro Alfa         HP   2375 dano 26 vel 178 · nivel ~13 · DPS al jefe 92 -> 26 s
 ALPHA 3.1 LUNA      5:40 Mapache Blindado   HP   5375 dano 36 vel 88 · nivel ~18 · DPS al jefe 165 -> 33 s
 ALPHA 3.1 LUNA      7:35 Murcielago Mayor   HP   8000 dano 31 vel 196 · nivel ~22 · DPS al jefe 226 -> 35 s
 ALPHA 3.1 LUNA      8:30 El Chef            HP  16800 dano 36 vel 120 · nivel ~23 · DPS al jefe 202 -> 83 s de pelea

=== PAJARES 3.1 (45 HP / dorado 85; en 0.3.0 60/110) ===
 picotazo N1 12/golpe: 4 picotazos (~2.8 s pegado al pajar); N3 3 golpes
 escopeta N1 de cerca: 5 perdigones x 7 = 35 si entran todos (2 descargas reales); rifle N2 43/tiro = 2 tiros; minigun N2 41 DPS = ~1.1 s; lanzahuevos N3 49 = 1 granada (desde fuera del punto ciego)
 dorado 85: picotazo N3 5 golpes, o granada N4 (65) + un picotazo. Rompible a proposito, no de paso.

=== CONTACTO (sin cambios de base en 3.1; la presion es el rango) ===
 ALPHA 3.1 normal    min 1: golpe rodeado 22 cada 0.6 s -> 36 DPS bruto; vida 100
 ALPHA 3.1 normal    min 4: golpe rodeado 45 cada 0.6 s -> 75 DPS bruto; vida 100
 ALPHA 3.1 normal    min 7: golpe rodeado 54 cada 0.6 s -> 90 DPS bruto; vida 118
 ALPHA 3.1 LUNA      min 1: golpe rodeado 31 cada 0.55 s -> 57 DPS bruto; vida 100
 ALPHA 3.1 LUNA      min 4: golpe rodeado 66 cada 0.55 s -> 120 DPS bruto; vida 100
 ALPHA 3.1 LUNA      min 7: golpe rodeado 79 cada 0.55 s -> 144 DPS bruto; vida 118
```
