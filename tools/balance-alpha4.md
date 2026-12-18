# Cluck or Die — balance Alpha 4 (4 personajes, exclusivas, especiales, evoluciones, ranged, eventos y co-op)

Modelo: `tools/balance-alpha4.py` (`--coop pollo+vaca|vaca+caballo|caona+pollo|caballo+caona`).
Salida en §14. **No se tocó Swift ni GitHub.** Ancla auditada: `CluckOrDie/GameScene.swift`
Alpha 3.1 implementada (8.120 líneas, `enum Balance` l.108-356), `tools/balance-alpha31.md` y
`tools/balance-model.py`. En el repo no hay spec de Alpha 4: los nombres de armas/especiales
nuevos son propuesta de balance, los números son el contrato.

## 0. Resumen y reglas duras

Alpha 3.1 respondió a "muy fácil" quitando DPS de pantalla y guns fuera de pantalla. Alpha 4
añade **cuatro fuentes de poder nuevas** (personaje, exclusiva, especial, evolución) y dos de
presión (ranged, co-op). Si se suman sin pagar, vuelve el problema. Las reglas que lo impiden:

1. **Slots 4 armas + 4 pasivas intactos.** La exclusiva ocupa slot como cualquier arma.
2. **Escalera de rangos 3.1 intacta**, con techos duros también evolucionada (§5, §11):
   escopeta ≤175, minigun ≤295, rifle ≤480 (el único largo), lanzahuevos 165-420 con punto
   ciego, huevos buscan ≤350. Ninguna exclusiva nueva pasa de 340 y esa solo adquiere en pantalla.
3. **Exclusiva = sidegrade**, no arma gratis: su DPS N5 vive dentro de la banda de las
   compartidas (horda 86-334, jefe 14-162). El modelo lo verifica con asserts.
4. **Especial = cooldown largo** (26-36 s), escala con nivel, arranca en cooldown, no carga por
   kills, el café no lo acelera. Vale ~1,5-1,9 % del DPS de horda de una build hecha: es un
   botón de rescate/identidad, no una quinta arma.
5. **Evolución = ×1,25-1,35 sobre N5**, máximo 2 por corrida, solo vía cofre de mini-jefe desde
   el segundo (5:40), exige arma N5 + pasiva emparejada N3. No da slot ni consume la pasiva.
6. **Ranged reemplaza mezcla, no se suma al spawn** (6 % min 2 → 14 % min 8, sale de
   rata/murciélago), **no dispara desde fuera de pantalla**, telegrafía ≥0,5 s, dirección
   bloqueada sin lead, y su proyectil **comparte i-frames y escudo con el contacto**.
7. **Eventos nuevos reemplazan oleadas** y generan deuda de spawn (el spawn normal se pausa por
   el 70 % de su tamaño). Un evento es forma, no HP gratis por minuto.
8. **Co-op 2P no trivializa**: spawn ×1,45 y HP enemigo ×1,28 = ×1,86 de HP/s que entra, contra
   un DPS combinado útil estimado ×1,78 (solape de áreas, sobrekill, revivir). Chef HP ×1,80.
   Resultado simulado: Chef co-op 58-70 s según pareja, contra 60-76 s solo. Parejo, no paseo.

Objetivo Alpha 4 normal solo: ratio DPS/HP-que-entra 0,7-1,15 en minutos con mini-jefe,
corrida buena N21-24, mini-jefes 22-36 s, Chef 60-76 s según personaje. El Pollo sigue siendo
la referencia (N24, 1.514 kills, Chef ~68 s en el modelo, casi la corrida 3.1: N23/1.471/~73 s).

## 1. Lo que no se toca (auditoría 3.1)

| Sistema | Valor 3.1 que se hereda |
|---|---|
| Noche / Chef | 600 s, Chef 8:30, HP 13.800, daño 30/36, vel 112, spawn en pelea 2,8/s, prórroga 2,6/s |
| Mini-jefes | 3:15 Zorro Alfa 1.900 · 5:40 Mapache Blindado 4.300 · 7:35 Murciélago Mayor 6.400; uno a la vez, respiro 8 s, únicos cofres |
| Spawn/min | [0,85, 1,30, 1,90, 2,50, 3,15, 3,85, 4,60, 5,35, 5,95, 3,60], tope 85 vivos |
| Escalado | HP ×(1+0,26m+0,40·max(0,m-6)), daño contacto ×(1+0,09m), velocidad ×(1+min(0,24, 0,028m)) |
| Enemigos base | rata 15/7/1 · zorro 38/13/2 · murciélago 22/10/2 · mapache 122/19/3 (HP/daño/XP), élite 0,9 % desde min 3, ×5 HP |
| Contacto | i-frames 0,60 s, +18 % por atacante extra, tope ×1,75, knock 95 en 100 pt |
| Especiales enemigos | máx 4 activos (3 mini-jefe, 2 Chef), token 0,8 s, salto zorro/picado murciélago/placa mapache/manada ratas |
| Economía | curva XP 3.1, corazón 18, sancocho 35, bomba 350 / 900 a jefes, pajares 45/85, otra mano ×2 |
| Pasivas | Patas +8 %/N · Corazón +18 HP y cura 22 · Imán 95+52/N · Cáscara 1,5/N · Trébol +6 % crit/N, crit ×2 |
| Luna de Sangre | multiplicadores 3.1 intactos; interacción con ranged/co-op en §6.4 y §10.4 |

Dos avisos de la auditoría que Alpha 4 debe respetar al implementar:

- **Autoapuntado al más cercano**: un tirador a 235 pt detrás de la horda es inalcanzable para
  escopeta/picotazo y casi nunca es el blanco de rifle/minigun. Sin una regla de prioridad, el
  ranged se siente injusto ("me dispara y no puedo pegarle"). Regla recomendada en §6.3.
- **La placa del mapache en co-op**: con dos jugadores, uno siempre pega por la espalda (×1,35).
  Su HP efectivo cae de ~×1,30 a ~×1,05; se compensa en §10.3, no subiendo su HP base.

## 2. Personajes

Pantalla de referencia ~390×844 pt, jugador al centro: borde lateral a **195 pt**, superior/
inferior a 422, esquina ~465. Velocidades contra zorro tardío ~198 pt/s y murciélago ~228 en
zigzag: escapar en línea recta sigue siendo posible para todos menos la Vaca, y eso es su precio.

| Stat | Pollo (balance) | Vaca (tanque) | Caballo (rápido) | Caona (secreta) |
|---|---|---|---|---|
| HP | 100 | **150** | 85 | 80 |
| Velocidad | 228 | 196 (−14 %) | **258 (+13 %)** | 238 |
| Radio de colisión | 18 | 23 | 19 | 16 |
| Armadura base | 0 | **2** | 0 | 0 |
| Crit base | 5 % | 3 % | 7 % | **10 %** |
| Imán base | 95 | 85 | 105 | 110 |
| Multiplicador de daño | ×1,00 | ×1,00 | ×1,00 | ×0,94 |
| XP | ×1,00 | ×1,00 | ×1,00 | **×0,85** |
| i-frames de contacto | 0,60 | 0,60 | **0,55** | 0,60 |
| Knock que hace / recibe | ×1,0 / ×1,0 | ×1,35 / ×0,5 | ×1,15 / ×1,0 | ×0,9 / ×1,0 |
| Arma inicial (exclusiva) | Picotazo Relámpago | Cabezazo | Coz | Pico de Oro |
| Exclusiva del pool | Cacareo Sónico | Campana del Corral | Herraduras | Lluvia Dorada |
| Especial | Amanecer del Corral | Mugido Sísmico | Estampida | Huevo de Oro |
| Corrida simulada | N24 · 1.514 kills · Chef 68 s | N21 · 1.159 · Chef 75 s | N21 · 1.157 · Chef 76 s | N22 · 1.477 · Chef 60 s |

Notas por personaje:

- **Pollo**: la referencia 3.1 sin tocar. Si Alpha 4 se siente distinta con el Pollo, algo se
  rompió: su corrida debe parecerse a la de 3.1 (la evolución y el especial se pagan con el
  ranged y la deuda de eventos).
- **Vaca**: aguanta rodeada ~1,9 s en el minuto 7 contra ~1,1 s del Pollo (modelo §14), pero a
  196 pt/s no escapa del zorro tardío ni alcanza a un tirador que retrocede a 150 pt/s sin
  comerse la horda: su juego es plantar sitio, no perseguir. Su DPS de horda simulado es el más
  bajo (build de cerca); si se siente ahogada, la perilla es Campana/Cabezazo, no las compartidas.
- **Caballo**: la velocidad trivializa contacto y proyectiles si no paga: 85 HP, i-frames 0,55
  (rodeado muere en ~0,9 s) y tope de velocidad global (§11) para que Patas 5 + chile no lo
  ponga a 469 pt/s. Su Coz pega más corriendo: quieto es el peor starter, en movimiento empata.
- **Caona**: secreta ≠ mejor. Techo alto (crit, imán, radio pequeño, Chef simulado 60 s) y suelo
  bajo (80 HP, XP ×0,85 = llega un nivel tarde si la corrida va mal, daño ×0,94). Desbloqueo
  sugerido: derrotar a El Chef una vez en normal. Nada de grind ni pago: es un premio, no una
  tienda. Si en partida real gana siempre, la primera perilla es XP ×0,85 → ×0,80, no su daño.

Topes de pasiva que Alpha 4 necesita sí o sí (antes no hacían falta porque había un personaje):
armadura total ≤8 con mínimo de daño recibido = 25 % del bruto (Cáscara 5 + Vaca = 9,5 sin
tope: la rata tardía pegaría 1), velocidad total ≤320 pt/s (chile puede pasar a 360), crit ≤40 %
(Caona + Trébol 5 = 40 % justo), imán ≤360.

## 3. Especiales (botón activo)

Reglas comunes: arranca en cooldown al 50 %, escala daño `base × (0,6 + 0,04·(nivel−1))` con
tope ×1,4, no lo acelera el café, no carga por kills, se pausa en cartas/cofre, en co-op el
cooldown es por jugador y el de un caído se pausa. Sin daño a pajares (no es una herramienta de
farmeo) salvo que el área los toque de paso con daño ×0,5.

| Especial | CD | Efecto | Daño base | Radio/alcance | Para qué |
|---|---|---|---|---|---|
| Amanecer del Corral (Pollo) | 28 s | Onda que empuja (knock 320) y **limpia proyectiles enemigos** en el radio | 55 | 195 pt (justo el borde lateral) | Salir de un cerco; respuesta al ranged |
| Mugido Sísmico (Vaca) | 34 s | Pisotón: knock 380, slow 30 % 1,2 s (jefes 10 %), escudo propio 25+1,5/nivel (tope 55) 6 s | 70 | 160 pt | Plantarse y aguantar la oleada |
| Estampida (Caballo) | 26 s | 2,2 s a +55 % velocidad (tope 360), atropella 1 vez por enemigo, contacto recibido ×0,5, **sin invulnerabilidad** | 34 | trayectoria, radio 34 | Cruzar la horda / llegar al tirador / revivir |
| Huevo de Oro (Caona) | 36 s | Marca en el suelo (telegrafía 0,8 s) y cae un huevo que crita garantizado; +10 pp crit 3 s después | 130 | 135 pt, se apunta al grupo más denso a ≤300 pt en pantalla | Burst con puntería de posición, no botón de borrar |

Riesgo a decidir con William: Estampida es prima del dash que quitó en Alpha 3. Aquí no da
invulnerabilidad ni esquiva proyectiles por sí misma (solo velocidad y mitad de contacto); si la
regla "sin dash" es absoluta, se queda en +55 % velocidad y atropello, sin el ×0,5 de contacto,
y el Caballo lo compensa con CD 24 s. Lo que no debe ser: i-frames gratis cada 26 s.

## 4. Armas: exclusivas nuevas + compartidas

Pool Alpha 4: **8 compartidas** (huevos, plumas, pollitos, tornado, escopeta, rifle, minigun,
lanzahuevos — tablas 3.1 exactas, sin tocar un número) + **2 exclusivas por personaje** (la
inicial y una en el pool de cartas, solo para ese personaje). El Cacareo sale del pool compartido
y pasa a ser la segunda exclusiva del Pollo: los demás pierden el empujón defensivo genérico y
cada uno tiene el suyo (Campana, velocidad/Estampida, Amanecer no — Caona no tiene pánico, es su
precio). La garantía de gun en las cartas (`rollChoices`) se mantiene sobre las compartidas.

### 4.1 Exclusivas: stats implementables N1→N5

| Arma | Daño | CD | Cantidad/objetivos | Alcance (desde el jugador) | Knock | DPS horda / jefe N5 |
|---|---|---|---|---|---|---|
| Picotazo (Pollo, 3.1) | 12/16/21/28/36 | 0,70→0,52 | 1/1/2/2/3 | 84→114 | 70 | 208 / 69 |
| Cacareo (Pollo, 3.1) | 11/16/22/30/40 | 3,80→2,80 | radio | 108→178 | 150→265 | 86 / 14 |
| **Cabezazo (Vaca)** | 20/27/36/47/60 | 1,05/0,98/0,92/0,86/0,78 | arco 100°, 1/2/2/3/3 (medios 1/1,4/1,9/2,4/3,0) | 92/98/104/111/118 | 170 | 231 / 77 |
| **Campana (Vaca)** | 14/19/25/33/43 | 2,60/2,45/2,30/2,15/1,95 | pulso, slow 20 % 0,8 s (jefes 5 %) | radio 105/118/132/148/168 | 190 | 106 / 22 |
| **Coz (Caballo)** | 16/22/29/38/50 | 0,85/0,80/0,75/0,70/0,64 | 1/1/2/2/3, el 2º+ al 60 %; **+10 % si vel >200** | 96/102/109/116/122 | 200 | 223 / 86 (corriendo) |
| **Herraduras (Caballo)** | 13/18/24/32/42 | 2,20/2,05/1,90/1,75/1,58 | 2/2/3/3/4, máx impactos/trayecto 3/3/4/4/5 | 185/202/220/238/255 | 60 | 266 / 64 |
| **Pico de Oro (Caona)** | 9/12/16/21/28 | 0,58/0,55/0,52/0,49/0,45 | 1/1/2/2/3; +18 pp crit solo esta arma; crit salpica 40 % en 55 pt | 88/94/100/106/112 | 60 | 217 / 72 |
| **Lluvia Dorada (Caona)** | 26/35/47/62/82 | 2,80/2,65/2,50/2,35/2,15 | 1/2/2/3/3 golpes, radio 68/74/80/87/95, telegrafía 0,55 s | adquiere 300→340, **solo enemigos en pantalla** | 90 | 166 / 74 |

DPS teórico completo por nivel de las nuevas (horda/jefe, supuestos del modelo):
Cabezazo 19/28/74/131/231 · 19/28/39/55/77 — Campana 26/37/52/74/106 · 5/8/11/15/22 —
Coz 21/36/72/125/223 · 21/30/43/60/86 — Herraduras 30/44/95/137/266 · 14/21/30/44/64 —
Pico de Oro 18/25/71/99/217 · 18/25/35/49/72 — Lluvia 13/38/55/115/166 · 6/17/24/51/74.

Lectura: ningún starter supera al Picotazo en todo (Cabezazo/Coz pegan más a jefe y menos a
horda o exigen correr; Pico de Oro empata con varianza). Ninguna exclusiva 2 supera a Huevos
(334) en horda ni a Escopeta/Rifle en jefe. Herraduras es la exclusiva de horda más fuerte
(266, como Plumas 240/Tornado 246): si se pasa, se le quita un impacto por trayecto, no daño.

### 4.2 Compartidas: recordatorio de la escalera (3.1, sin cambios)

| Arma | Alcance N5 | % ancho/alto | DPS N5 horda/jefe | Identidad que Alpha 4 no debe romper |
|---|---|---|---|---|
| Escopeta | 160 | 41 % / 19 % | 158 / 162 | Casi encima, falloff a 45 % |
| Tornado | ~225 | 58 % / 27 % | 246 / 26 | Barre cerca, succión suave |
| Plumas | 240 | 62 % / 28 % | 240 / 49 | Boomerang corto, impactos con tope |
| Pollitos | ~267 | 68 % / 32 % | 146 / 131 | Patrulla contenida, semilla con giro limitado |
| Minigun | 272 | 70 % / 32 % | 117 / 121 | Media con dispersión ±0,13 rad |
| Huevos | busca 330 | 85 % / 39 % | 334 / 70 | Homing contenido, rebote con decay 0,78 |
| Lanzahuevos | 165-400 | 103 % / 47 % | 293 / 64 | Punto ciego cercano |
| Rifle | 465 | 119 % / 55 % | 226 / 137 | Único largo, lento, pierce con decay 0,60 |

## 5. Evoluciones

Reglas: arma N5 + pasiva emparejada N3 (no se consume) → la evolución aparece como carta
garantizada en el cofre de mini-jefe (desde el de 5:40; en el de 3:15 no, para no snowballear),
consume la elección del cofre, **máx 2 por corrida y 1 por cofre** (la segunda solo puede salir
en el cofre de 7:35). En co-op cada jugador evoluciona lo suyo con su elección de cofre.
Multiplicador total ×1,25-1,35 y alcance +≤12 % con techos duros. El giro mecánico es identidad,
no otro multiplicador escondido: si el giro añade objetivos, el multiplicador ya lo cuenta.

| Arma → Evolución | Pasiva | Giro | ×horda/×jefe | Alcance evo |
|---|---|---|---|---|
| Picotazo → Picotazo de Amanecer | Patas | +1 objetivo, knock 90 | ×1,30/×1,28 | 125 |
| Cacareo → Coro del Alba | Corazón | Limpia proyectiles enemigos, knock 300 | ×1,25/×1,30 | 195 |
| Cabezazo → Embestida de Hierro | Cáscara | Arco 130°, daño a la placa del mapache ×2 (la rompe antes) | ×1,28/×1,30 | 130 |
| Campana → Campana Mayor | Corazón | Slow 35 %, pulso da escudo 5 (tope, CD interno 6 s, no apila) | ×1,30/×1,35 | 185 |
| Coz → Coz de Trueno | Patas | 2º+ objetivo al 100 %, knock 240 | ×1,28/×1,30 | 135 |
| Herraduras → Herraduras de Plata | Trébol | +1 herradura, +1 impacto/trayecto | ×1,30/×1,28 | 275 |
| Pico de Oro → Pico de Caona | Trébol | +25 pp crit, splash 60 % | ×1,32/×1,34 | 122 |
| Lluvia Dorada → Diluvio Dorado | Imán | +1 golpe, radio +10 | ×1,30/×1,32 | 350 |
| Huevos → Huevos de Pascua | Trébol | +1 rebote, decay 0,65 | ×1,28/×1,30 | busca 350 |
| Plumas → Plumas del Quetzal | Patas | +1 pluma, +1 impacto/trayecto | ×1,30/×1,30 | 260 |
| Pollitos → Escuadrón Pollito | Corazón | +1 pollito, giro de semilla dt×7,5 | ×1,28/×1,28 | ~285 |
| Tornado → Huracán del Corral | Imán | Radio +12, succión 35 (tope) | ×1,30/×1,35 | ~245 |
| Escopeta → Escopeta de Maíz Tostado | Cáscara | +2 perdigones, falloff final 55 % | ×1,32/×1,30 | 175 |
| Rifle → Rifle de Plata | Trébol | Pierce +1, decay 0,50 | ×1,30/×1,32 | 480 |
| Minigun → Minigun de Maíz Dulce | Patas | Tras 1,5 s disparando CD ×0,85, dispersión ±0,11 | ×1,30/×1,30 | 295 |
| Lanzahuevos → Mortero de Huevos | Imán | Radio +14, vuelo 0,82 s, **punto ciego 165 intacto** | ×1,28/×1,35 | 165-420 |

En el modelo cada build evoluciona un arma en el cofre de 7:35 (antes no cumple N5+pasiva N3
sin forzar): es un pico de poder para El Chef, no para borrar el minuto 5. Quien fuerce la
evolución en el cofre de 5:40 paga con elecciones (arma y pasiva a fuego) y se queda flojo en
otra cosa: ese es el trato correcto.

## 6. Enemigos a distancia (justos sin dash)

### 6.1 Los dos tiradores

| Stat | Zorro con Honda | Mapache Escupidor |
|---|---|---|
| HP / daño proyectil / XP | 27 / 6 / 2 | 36 / 9 / 3 |
| Velocidad / radio | 138 / 16 | 118 / 18 |
| Distancia preferida | 235 pt, retrocede si <165 (vel máx 150) | 215 pt, retrocede si <150 (vel máx 132) |
| Telegrafía / bloqueo de dirección | 0,60 s / a 0,25 s del final | 0,50 s / a 0,25 s del final |
| Proyectil | piedra 305 pt/s, radio 7, muere a 360 pt del tirador, dispersión ±0,05 rad | escupitajo 235 pt/s, radio 9, muere a 320 pt, ±0,04 rad, sin charco |
| Cooldown personal | 3,6-4,2 s | 4,0-4,6 s |
| Escalado | HP con `hpMult` normal; daño proyectil ×(1+0,07m) (menos que contacto) | igual |
| Mezcla | 65 % del share ranged | 35 % del share ranged |

Share ranged por minuto: 0/0/6/8/10/11/12/13/14/14 %, sale de rata+murciélago a prorrata (el
tanque no se diluye). Sin élites ranged en Alpha 4 (un élite ×5 HP disparando es ilegible).
Knock fuerte (>120: Cacareo, Campana, Amanecer, Mugido) interrumpe la telegrafía y le pone el
CD a 1,2 s: hay contrajuego de cerca. El proyectil lo bloquean granero/árbol/cerca (el
escupitajo vuela sobre la cerca, no sobre el granero). Comparte i-frames, escudo y estrella con
el contacto: nunca hay doble golpe contacto+proyectil en el mismo instante.

### 6.2 Justicia geométrica (la parte que suele romperse)

- **Nunca dispara desde fuera de pantalla**: condición de disparo = dentro del rect visible con
  margen (|dx| ≤175, |dy| ≤390 respecto al jugador), distancia 150-330, visible ≥0,4 s. Un
  tirador lateral a su distancia preferida de 235 pt estaría fuera (borde 195): tiene que
  acercarse a ~175 pt por el lado, donde la escopeta ya le llega. Por arriba/abajo sí puede
  disparar desde 235-330 pt, y se le ve.
- **Sin lead y con bloqueo**: apunta a tu posición 0,25 s antes de soltar. A 235 pt la piedra
  tarda ~0,77 s: andando de lado te desplazas ~175 pt, el proyectil pasa de largo. Solo pega si
  corres hacia él, te encierras o te quedas quieto. Probabilidades supuestas del modelo:
  moviéndote 4,5 %, apretado por la horda 11 %, quieto 65 %.
- **Topes**: tiradores vivos máx 3/3/4/4/5/5/5 (min 2→8), token global 0,85 disparos/s,
  proyectiles enemigos vivos máx 12. Con mini-jefe en pie el token baja a 0,65/s; con El Chef,
  0,60/s y tope de tiradores −1. La presión se lee: ~36 tiros/min en el minuto 7 si ignoras a
  los 5 tiradores, ~1,6 impactos/min moviéndote (~17 de daño/min), ~3,9 apretado (~41/min).
  Es presión para priorizar, no una lluvia. Quieto te mata, como todo en este juego.
- **No nace disparando**: primer disparo a ≥2,0 s de vida y tras entrar en pantalla; los de
  evento entran por un borde con banner, en arco, nunca en círculo completo alrededor.

### 6.3 Prioridad de autoapuntado (imprescindible)

Las guns y Lluvia/Huevos apuntan al tirador más cercano **si está dentro de su alcance y no hay
enemigo a <90 pt del jugador**. Sin esto, el rifle (el único que llega) se gasta en la rata de
delante y el tirador es intocable detrás de la horda. Con esto, llevar rifle/minigun tiene un
trabajo nuevo y la escopeta sigue teniendo que acercarse: identidad, no frustración. El pajar
sigue perdiendo contra cualquier enemigo, como hoy.

### 6.4 Luna de Sangre + ranged

Share ranged igual, tope de tiradores +1, token ×1,15, daño proyectil con el ×1,28 de Luna ya
incluido en su multiplicador (no apilar otro). Si Luna se pasa de cruel, la perilla es el token
(0,85→0,75 en Luna), no el daño.

## 7. Eventos

La noche ya está llena (mini-jefes 3:15/5:40/7:35, Chef 8:30): Alpha 4 **no añade eventos
encima**, tiñe los existentes y añade solo la intro enseñada. Cada evento genera deuda de spawn
del 70 % de su tamaño (el spawn normal se pausa hasta pagarla), avisa 2,6 s antes, y si hay
mini-jefe/Chef en pie se retrasa hasta 20 s y luego se cancela (nunca se apila con un jefe).

| Hora | Evento | Composición | Nota |
|---|---|---|---|
| 1:30 | Primeros tiradores | 5 honda en arco por un borde | Intro con banner: "¡Traen hondas! No te quedes quieto" |
| 2:00 | Nube de murciélagos | 14 murciélagos + 4 honda | Era 18 murciélagos |
| 2:30 | Estampida | 16 zorros | Sin cambio |
| 4:30-5:30 | Luna de Sangre (evento) | spawn ×1,40 | Sin cambio; en modo Luna no existe |
| 6:30 | Estampida con escolta | 18 zorros + 4 honda | Era 22 zorros |
| 7:00 | Nube + escupidores | 20 murciélagos + 6 escupidores | Era 26 murciélagos |
| 8:00 | — | Respiro a propósito | Nada nuevo antes del aviso del Chef (8:15) |

En co-op los eventos son ×1,5 (redondeado) con la misma deuda. En Luna, las composiciones 3.1
de Luna (24/22/30 ratas 5:00/30/34) se tiñen igual: un tercio de la escolta pasa a ranged sin
subir el total.

## 8. DPS contra HP que entra, por minuto

HP teórico que entra (spawn × HP medio de la mezcla Alpha 4, élites incluidos, sin tope de
vivos; el tope de 85 recorta lo real en los picos, como en 3.1):

| Min | Spawn/s | HP medio | HP/s que entra | HP/min | Share ranged |
|---|---|---|---|---|---|
| 0-1 | 0,85 | 21 | 18 | 1.093 | 0 % |
| 1-2 | 1,30 | 29 | 37 | 2.245 | 0 % |
| 2-3 | 1,90 | 59 | 112 | 6.710 | 6 % |
| 3-4 | 2,50 | 72 | 180 | 10.783 | 8 % |
| 4-5 | 3,78* | 93 | 351 | 21.034 | 10 % |
| 5-6 | 3,85 | 105 | 404 | 24.223 | 11 % |
| 6-7 | 4,60 | 117 | 538 | 32.306 | 12 % |
| 7-8 | 5,35 | 158 | 846 | 50.756 | 13 % |
| 8-9 | 5,95 | 191 | 1.137 | 68.195 | 14 % |
| 9-10 | 3,60 | 224 | 805 | 48.279 | 14 % |

\* Media del minuto con el evento Luna 4:30-5:30. La mezcla con ranged sube el HP medio un
~3-5 % contra 3.1 (el tirador tiene más HP que la rata que reemplaza): ese es el precio que
paga la evolución, y está contado.

Ratios simulados DPS efectivo / HP que entra (real, con tope y deuda de eventos), minutos 2-8:
Pollo 0,90/0,74/0,90/0,88/1,13/0,84 — Vaca 0,84/0,59/0,90/0,82/1,20/0,73 —
Caballo 0,90/0,58/0,95/0,79/1,15/0,72 — Caona 0,93/0,68/0,92/0,85/1,13/0,82 —
Co-op Pollo+Vaca 0,94/0,75/0,94/0,86/1,13/0,86. El valle de 3-4 es el Zorro Alfa comiéndose
foco (como en 3.1); el pico de 6-7 es build cerrada antes del Murciélago Mayor. Ningún
personaje vive por encima de 1,2 sostenido: la pantalla se llena, hay que moverse y elegir
sitio. Vaca/Caballo bloquean más spawn por tope (732/738 contra 436 del Pollo): viven más
apretados a cambio de tanque/velocidad. Si en partida real se siente ahogo y no presión, la
perilla 3.1 sigue valiendo (`hpMultPerMinute` 0,26→0,235) antes de tocar armas.

## 9. Mini-jefes y El Chef: tiempos

HP solo sin cambio (1.900/4.300/6.400/13.800). Tiempos del modelo con el DPS al llegar
(foco 0,62 mini-jefe / 0,52 Chef, horda entrando):

| Pelea | Pollo | Vaca | Caballo | Caona | Co-op Pollo+Vaca |
|---|---|---|---|---|---|
| 3:15 Zorro Alfa | 22 s | 27 s | 23 s | 22 s | 23 s (HP 3.268) |
| 5:40 Mapache Blindado | 32 s | 35 s | 35 s | 31 s | 27 s (HP 7.396) |
| 7:35 Murciélago Mayor | 28 s | 35 s | 36 s | 29 s | 27 s (HP 11.008) |
| 8:30 El Chef | 68 s | 75 s | 76 s | 60 s | 66 s (HP 24.840) |

En simulación completa los mini-jefes caen en 25-40 s (la horda roba foco de verdad). Banda
sana: mini-jefe 20-40 s, Chef 55-85 s. La Caona es la más rápida a jefes (rifle + crit) y la
que menos aguanta un error: correcto para una secreta. La bomba sigue valiendo 900 (6,5 % del
Chef solo; en co-op 1.300 = 5,2 % del Chef co-op).

## 10. Co-op 2 jugadores

### 10.1 Escalado (la tabla que evita trivializar)

| Perilla | Solo | Co-op 2P | Por qué |
|---|---|---|---|
| Spawn | tabla 3.1 | **×1,45** | Dos DPS no deben vaciar la pantalla |
| HP enemigo | base | **×1,28** | Spawn solo = más maíz y más nivel; HP solo = esponja. Mezcla: ×1,86 HP/s |
| Daño contacto/proyectil | base | ×1,08 | El castigo por error sube un poco, no el doble |
| Velocidad enemiga | base | ×1,02 | Casi nada: la justicia de esquivar no se toca |
| Tope de vivos | 85 | **100** | Presupuesto de rendimiento; medir antes de subir más |
| Élites | 0,9 % | 1,2 % | Más blancos, un poco más de premio |
| Tiradores vivos / token | 5 / 0,85 s⁻¹ | **7 / 1,30 s⁻¹** | No ×2: el crossfire escala peor que lineal |
| Proyectiles enemigos vivos | 12 | 18 | Legibilidad |
| Especiales enemigos activos | 4 (3 mini, 2 Chef) | 6 (5 mini, 3 Chef), token 0,65 s | Dos jugadores esquivan más |
| Mini-jefes HP / daño | 1.900/4.300/6.400 | **×1,72 / ×1,10** | |
| El Chef HP / daño / vel | 13.800/30/112 | **×1,80 (24.840) / ×1,10 / ×1,03** | Adds: 7 ratas cada 11 s (solo 5/12 s) |
| Spawn con Chef / prórroga | 2,8 / 2,6 | 3,8 / 3,5 | |
| Eventos | §7 | ×1,5, misma deuda | |
| XP | curva 3.1 | **nivel compartido, curva ×1,30** | Ver §10.2 |
| Otra mano | 2 | bolsa compartida de 3 | |
| Bomba a jefes | 900 | 1.300 | |
| Récord | por modo | récord co-op aparte | No mezclar con solo |

DPS combinado útil supuesto: (DPS1+DPS2) × 0,89 de solape. Si en partida real el solape es
menor (dos jugadores coordinados repartiéndose lados), el co-op se sentirá ~10 % más fácil que
solo: la perilla es spawn ×1,45→×1,55 antes que HP (más bichos se lee mejor que más esponja).

### 10.2 Nivel, cartas, maíz, corazones

- **Nivel y XP compartidos**: el maíz lo recoge quien pase; al subir, cada jugador elige carta
  por turno (orden alterno), con el juego en pausa. XP individual partiría la build en dos
  medias builds y castigaría al que tanquea/revive. La curva ×1,30 compensa que entre más maíz.
  En el modelo co-op llega a N25 contra N21-24 solo: un nivel de ventaja, no tres.
- Cofre: cada jugador elige su carta/evolución. Corazón: cura a quien lo coge (drop chance
  ×1,25 para que haya para dos); sancocho de carta cura solo a quien lo elige.
- Personajes duplicados permitidos (dos Vacas, dos Caonas): los escudos de especial son propios,
  el slow de Campana tiene tope global 35 % y el knock de Cacareo/Amanecer no apila velocidad
  sobre el tope de knock (§11). Sin buffs de equipo de daño: es la vía rápida a trivializar.

### 10.3 Caído, revivir, targeting

- Al caer: 12 s de sangrado, armas y especial apagados, la horda deja de perseguirle (persigue
  al de pie). Revivir: canal de 3 s a ≤70 pt, se corta si el que revive recibe daño; revive al
  35 % HP con 2 s de invulnerabilidad. Si caen los dos, fin. Mientras uno está caído el spawn
  baja a ×0,85 del ritmo co-op (espiral de muerte evitable, no gratis: el de pie pelea solo
  contra HP ×1,28).
- Targeting enemigo: al jugador vivo más cercano, reevaluado con el steering cacheado existente.
  El mapache mira al que más daño le ha hecho en los últimos 2 s (si no, al más cercano) y su
  placa aguanta más en co-op: rotura al 50 % del HP máx (normal) / 36 % (Blindado), contra
  45 %/30 % solo. Sin esto, flanquear entre dos borra su identidad.
- Contacto: factor de atacantes e i-frames por jugador, sin cambios. Dos jugadores rodeados por
  la misma manada se reparten atacantes: es la ventaja natural del co-op y ya está pagada en el
  spawn.

### 10.4 Luna + co-op (no apilar a ciegas)

Multiplicadores combinados con techo: spawn total ≤×1,75 (1,45×1,28=1,86 sin techo), HP ≤×1,50,
daño ≤×1,35, tope de vivos 100, tiradores ≤8, token ranged 1,45/s. Recomendación: lanzar co-op
normal primero y Luna co-op tras una partida real de cada uno; es la combinación con más riesgo
de "matemáticamente imposible" disfrazado de cruel.

## 11. Topes y cooldowns (tabla maestra)

| Tope | Valor | Motivo |
|---|---|---|
| Enemigos vivos | 85 solo / 100 co-op | Rendimiento (presupuesto 3.1) |
| Tiradores vivos | 5 solo / 7 co-op / 8 Luna co-op | Crossfire legible |
| Disparos ranged | token 0,85/s solo, 1,30 co-op; CD personal 3,6-4,6 s | Presión, no lluvia |
| Proyectiles enemigos vivos | 12 / 18 co-op | Legibilidad + nodos |
| Especiales enemigos activos | 4 (3 mini, 2 Chef) / 6 co-op (5, 3), token 0,8/0,65 s | Justicia sin dash |
| Armas / pasivas por jugador | 4 + 4 | Slots 3.1 |
| Evoluciones | 2 por corrida, 1 por cofre, desde cofre 2 | Pico de poder pagado |
| Especial de jugador | CD 26-36 s, sin carga por kills, café no acelera | No es quinta arma |
| Armadura total | ≤8, daño mínimo recibido 25 % del bruto | Vaca + Cáscara no anula ratas |
| Velocidad jugador | ≤320 pt/s (chile ≤360) | Caballo + Patas 5 |
| Crit | ≤40 %, daño crit ×2 | Caona + Trébol 5 |
| Imán | ≤360 pt | Ya era 355 a N5 |
| Slow enemigo | ≤35 % (jefes ≤10 %) | Campana ×2 en co-op |
| Knock aplicado | velocidad de empuje ≤520 pt/s | Cacareo + Campana + contacto |
| Escudo total | pickup 2 cargas; escudo de especial ≤55, pool total ≤60 | Mugido + pickup no apila infinito |
| Haste café | ×1,38, no apila consigo mismo ni acelera especiales | Stacking auditado: evo ×1,3 · crit ~×1,3 · café ×1,38 = ×2,3 de burst 8 s, aceptable por rareza |
| Proyectiles jugador | 90 solo (existente) / 110 co-op | Rendimiento; medir |

## 12. Constantes Swift listas para implementar

Nombres nuevos en `enum Balance` (no se ha tocado el código; esto es la propuesta):

```swift
// Personajes Alpha 4: hp, velocidad, radio, armadura, crit, iman, dmg, xp, iFrames
// Pollo 100/228/18/0/0.05/95/1.00/1.00/0.60 · Vaca 150/196/23/2/0.03/85/1.00/1.00/0.60
// Caballo 85/258/19/0/0.07/105/1.00/1.00/0.55 · Caona 80/238/16/0/0.10/110/0.94/0.85/0.60
static let armorCap: Double = 8
static let minDamageTakenFraction: Double = 0.25
static let playerSpeedCap: CGFloat = 320        // chile: 360
static let critCap: Double = 0.40

// Exclusivas nuevas (daño/CD/alcance por nivel 1...5)
static let headbuttDamage: [Double] = [20, 27, 36, 47, 60]
static let headbuttCooldown: [Double] = [1.05, 0.98, 0.92, 0.86, 0.78]
static let headbuttRange: [Double] = [92, 98, 104, 111, 118]   // arco 100, knock 170
static let bellDamage: [Double] = [14, 19, 25, 33, 43]
static let bellCooldown: [Double] = [2.60, 2.45, 2.30, 2.15, 1.95]
static let bellRadius: [Double] = [105, 118, 132, 148, 168]    // slow 0.20/0.8s, knock 190
static let kickDamage: [Double] = [16, 22, 29, 38, 50]
static let kickCooldown: [Double] = [0.85, 0.80, 0.75, 0.70, 0.64]
static let kickRange: [Double] = [96, 102, 109, 116, 122]      // +10% si vel>200, knock 200
static let shoeDamage: [Double] = [13, 18, 24, 32, 42]
static let shoeCooldown: [Double] = [2.20, 2.05, 1.90, 1.75, 1.58]
static let shoeCount: [Int] = [2, 2, 3, 3, 4]
static let shoeRange: [Double] = [185, 202, 220, 238, 255]
static let shoeMaxHits: [Int] = [3, 3, 4, 4, 5]
static let goldPeckDamage: [Double] = [9, 12, 16, 21, 28]
static let goldPeckCooldown: [Double] = [0.58, 0.55, 0.52, 0.49, 0.45]
static let goldPeckRange: [Double] = [88, 94, 100, 106, 112]   // +18pp crit, splash 40%/55pt
static let goldRainDamage: [Double] = [26, 35, 47, 62, 82]
static let goldRainCooldown: [Double] = [2.80, 2.65, 2.50, 2.35, 2.15]
static let goldRainCount: [Int] = [1, 2, 2, 3, 3]
static let goldRainRange: [Double] = [300, 310, 320, 330, 340] // solo en pantalla, tele 0.55

// Especiales: CD 28/34/26/36, dano base 55/70/34/130, escala (0.6+0.04*(nivel-1)) tope 1.4
static let specialCooldowns: [Double] = [28, 34, 26, 36]       // pollo/vaca/caballo/caona

// Ranged: share por minuto, topes, token, condicion de disparo en pantalla
static let rangedShare: [Double] = [0, 0, 0.06, 0.08, 0.10, 0.11, 0.12, 0.13, 0.14, 0.14]
static let rangedCap: [Int] = [0, 0, 3, 3, 4, 4, 5, 5, 5, 5]   // co-op +2, Luna +1
static let rangedTokenInterval: Double = 1.18                  // 0,85 disparos/s; co-op 0,77
static let rangedFireMaxDX: CGFloat = 175                      // nunca fuera de pantalla
static let rangedFireMaxDY: CGFloat = 390
static let rangedFireMinRange: CGFloat = 150
static let rangedFireMaxRange: CGFloat = 330
// Honda: hp27 dmg6 xp2 vel138 pref235 tele0.60 proj305 r7 vida360 cd3.6...4.2
// Escupidor: hp36 dmg9 xp3 vel118 pref215 tele0.50 proj235 r9 vida320 cd4.0...4.6
static let rangedDamageMultPerMinute: Double = 0.07

// Evoluciones: multiplicador y alcance por arma en balance-alpha4.md §5; reglas:
static let evolutionMaxPerRun: Int = 2
static let evolutionFirstChest: Int = 2        // indice de cofre (0=Zorro Alfa: no)
static let evolutionPassiveRequired: Int = 3

// Co-op 2P
static let coopSpawnMult: Double = 1.45
static let coopHPMult: Double = 1.28
static let coopDamageMult: Double = 1.08
static let coopSpeedMult: Double = 1.02
static let coopMaxEnemies: Int = 100
static let coopEliteChance: Double = 0.012
static let coopMiniBossHPMult: Double = 1.72
static let coopBossHP: Double = 24840          // 13800 x 1.80
static let coopBossSpawnRate: Double = 3.8
static let coopOvertimeRate: Double = 3.5
static let coopXPReqMult: Double = 1.30
static let coopRerolls: Int = 3
static let coopBombChefDamage: Double = 1300
static let coopBleedout: Double = 12
static let coopReviveChannel: Double = 3.0
static let coopReviveRange: CGFloat = 70
static let coopReviveHPFraction: Double = 0.35
```

## 13. Riesgos, orden de implementación y perillas

**Alcance**: 6 armas nuevas + 16 giros de evolución + 2 ranged + especiales + co-op es demasiado
para una alpha si se hace todo a la vez. Línea de corte que no rompe el balance: las exclusivas 2
(Campana/Herraduras/Lluvia; Cacareo ya existe) pueden esperar — el pool compartido cubre el slot
con el mismo DPS — y las evoluciones pueden nacer solo con multiplicador+alcance, giros después.
Lo que no puede esperar si entra el ranged: la prioridad de autoapuntado (§6.3) y la condición de
disparo en pantalla (§6.2). Lo que no puede esperar si entra co-op: nivel compartido y revivir.

**Riesgos principales**:
1. *Co-op trivial por coordinación real* (solape <0,89 supuesto): perilla spawn ×1,55.
2. *Vaca/Caballo ahogados* (bloquean ~730 spawns contra 436 del Pollo): perilla en su exclusiva,
   no en compartidas; si aun así, `hpMultPerMinute` 0,26→0,235 para todos.
3. *Caona secreta = mejor*: XP ×0,85→×0,80 primero; su Chef de 60 s es techo, no media.
4. *Ranged frustrante* si el autoapuntado no lo prioriza o dispara desde el borde lateral:
   es un bug de justicia, no de números; no se arregla bajando daño.
5. *Rendimiento co-op*: tope 100 + proyectiles 110/18 + dos especiales. Medir con el smoke de
   sangre antes de prometer el tope; si cae, tope 92 y spawn ×1,38 (mismo HP/s aprox).
6. *Estampida contra la regla sin dash*: decidir con William (§3).
7. *Evolución que nunca llega* (N5+pasiva N3+cofre): si en partida real nadie evoluciona antes
   del Chef, bajar pasiva a N2 antes que subir el multiplicador.

**Telemetría mínima para recalibrar** (resultados por corrida): personaje, nivel, kills, tiempo
y causa de muerte, impactos ranged recibidos, usos de especial, minuto de evolución, y en co-op
caídas/revividas por jugador. Sin eso, la próxima calibración vuelve a ser cualitativa.

**Perillas según la primera partida** (una a la vez):
1. *Sigue fácil* → no bajar armas: share ranged +2 pp desde min 4 y token ranged 0,85→0,95/s.
   La presión nueva es de posición, como en 3.1.
2. *Se ahoga* → `hpMultPerMinute` 0,26→0,235 (perilla 3.1, probada).
3. *Un personaje manda* → su XP o su exclusiva, nunca las compartidas (rompe a los otros tres).
4. *Co-op paseo* → spawn ×1,45→×1,55. *Co-op imposible* → HP ×1,28→×1,20 antes que spawn.
5. *Chef esponja/trámite* → ±1.500 HP solo / ±2.700 co-op por cada ~8 s, como en 3.1.

## 14. Salida del modelo (`python3 tools/balance-alpha4.py`, extracto)

```
=== RESUMEN COMPARADO ===
 corrida              nivel kills bloqueados DPS horda 8:30 DPS jefe 8:30 Chef(s)
 Pollo                  24   1514       436           746           204        68   minis 3/3
 Vaca                   21   1159       732           476           184        75   minis 3/3
 Caballo                21   1157       738           435           181        76   minis 3/3
 Caona                  22   1477       473           738           231        60   minis 3/3
 CO-OP pollo+vaca       25   2064       740          1252           378        66   minis 3/3
 (variantes: co-op caballo+caona Chef 58 s · vaca+caballo Chef 67 s)

=== PRESION minuto 7 (rodeado / ranged ignorado) ===
 Pollo   HP100 vel228 · rodeado 54 cada 0.6s -> muere ~1.1s quieto
 Vaca    HP150 vel196 arm6.5(build) · rodeado 48 cada 0.6s -> muere ~1.9s
 Caballo HP85  vel258 · rodeado 54 cada 0.55s -> muere ~0.9s
 Caona   HP80  vel238 · rodeado 54 cada 0.6s -> muere ~0.9s
 ranged: 36 tiros/min · moviendose 1.6 impactos/min = 17 dano/min
         apretado 3.9 impactos/min = 41 dano/min · quieto 23.1 = 243 dano/min

=== AUDITORIA DE TOPES ===
 especial Pollo/Vaca/Caballo/Caona = 1.7/1.7/1.5/1.9 % del DPS de horda de build hecha
 OK: ningun rango rompe su techo, ninguna evolucion pasa de x1,38,
     ninguna exclusiva supera a la mejor compartida, especiales <=7 %.
```

La salida completa incluye la tabla por minuto de cada personaje y del co-op (spawn, kills,
vivos, HP que entra/s, DPS efectivo, ratio, XP/min, build) y la escalera de rangos N5 con
% de ancho/alto de pantalla. Correr el modelo tras cambiar cualquier número de este informe:
si un assert de topes falla, el número está mal, no el assert.
