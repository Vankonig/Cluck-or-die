# Balance Alpha 5.1 — partidas de 30 minutos

Local, sin push/compile/IPA/Space. Modelo: `tools/balance-alpha51.py`
(`CLUCK_BAL51_model_ok`, `--check-swift`). Smoke en app:
`CLUCK_BAL51_ok` (obligatorio en `tools/smoke-test.sh`).
Perillas: `Balance` (GameScene), `A51Timeline`/`A51LevelKnobs`
(BalanceAlpha51.swift), eventos en `Levels.lvlFireEvent`.

## Timeline (William, sin solapes, aviso 30 s antes)

| Hora | Hito | Recompensa |
|---|---|---|
| 5:00 | Evento del nivel | corazón + imán + 30 monedas |
| 10:00 | Mini-jefe 1 · Zorro Alfa | cofre + corazón |
| 15:00 | Evento del nivel (Luna Roja: Quebrantador secreto) | cofre custodiado |
| 20:00 | Mini-jefe 2 · Mapache Blindado | cofre + corazón |
| 25:00 | Evento del nivel | escudo + corazón + 60 monedas |
| 30:00 | Jefe final del nivel | victoria + legendaria |

Reglas: un jefe a la vez (si un mini sigue en pie, el siguiente jefe
espera + 20 s de respiro); el evento espera si hay jefe en pie; tras
30:00 hay prórroga, nadie pierde por el reloj. HUD: reloj + próximo
hito (`EVENTO 5:00`, `MINI-JEFE 10:00`, `SECRETO LUNA 15:00`,
`JEFE FINAL 30:00`), dorado en los 30 s previos.
Entre hitos: tormenta 2:30, nube de murciélagos 4/14/24, estampida
7/17/27, fuego 7:30, Luna de Sangre (solo noche normal) 13:00-14:00,
marea de ratas Luna 12:30, toros 17:30, luna llena 22:30.
Cofres por corrida: 1 explorando + mini 10 + evento/secreto 15 +
mini 20 = 4 (antes 2 al inicio + 3 minis).

Eventos por nivel (riesgo del nivel, recompensa arriba):
Granja zorros/corral/granja entera · Maizal cuervada/espantapájaros/
cuervada mayor · Carnicería freezer/carniceros/sierras · Ceiba
coquíes/sombras/raíces · Cementerio tumbas/llanto/noche de muertos ·
Río crecida/cangrejada/río rebelde · Cocina ollas/a la orden/sous-chef.
En Luna Roja, 5:00 y 25:00 añaden manada de ratas.

## Antes → después (núcleo)

| Sistema | Antes (10 min) | Después (30 min) |
|---|---|---|
| Partida / final | 10:00 / Chef 8:30 | 30:00 / final 30:00 |
| Mini-jefes | 3:15, 5:40, 7:35 | 10:00 Zorro Alfa, 20:00 Mapache |
| Spawn/min | 0,85→5,95 (min 8) | 0,80→5,15 (min 28), 4,40 min 29 |
| HP enemigo | x1+0,26m+0,40(m-6) | x1+0,15m+0,09(m-15)+0,05(m-24): x2,5/x4,45/x6,86 |
| Daño enemigo | x1+0,09m | x1+0,04m (x2,16 min 29) |
| Velocidad | x1+0,028m tope +24% | x1+0,012m tope +22%, zorro ≤205 (Luna 218 < Pollo 228) |
| Élites | 0,9% fijo min 3 | 0,7%+0,04%/min tope 1,8% + nivel |
| Contacto | +18%/atacante, tope x1,75 | +20%, tope x1,85, i-frames 0,60 |
| XP | 6+4,8k+0,29k² | 9+11k+0,35k² → Nv ~16/24/28 a 10/20/30 |
| Evolución | cadencia x1,30, +4% daño global | x1,22, +3% |
| Armadura | sin tope (rata tardía pegaba 1) | tope 7, suelo 30% del daño |
| Velocidad jugador | sin tope (>425 Caballo) | tope 330 (chili 385), P1 y P2 |
| Crítico / imán | sin tope | 38% / 420 (imán pickup 1100) |
| Bomba / pajar | 350/900 · 45/85 HP | 320/850 · 50/95 HP |
| Co-op | spawn x1,42, HP x1,30, jefe x1,65 | x1,48, x1,34, x1,72 (A5 x1,60) |

## Jefes (HP normal; Luna final x1,18, mini x1,32)

Zorro Alfa 1.900→4.300 (daño 26) · Mapache 4.300→7.400 (34) ·
Secreto Luna 8.500→9.200 a las 15:00 · Chef 13.800→16.500 (34/40) ·
Carnicero 9.800→13.800 x1,07 · Quebrantador 12.500→14.200 x1,10 ·
Llorona 13.500→14.800 x1,13 · Caimán 15.000→15.400 x1,16 ·
Cocina Chef: fuera el x1,45 doble, perilla suavizada x1,12 = 18.480,
daño +4. TTK veterano modelo: mini ~32/38 s, final 61-77 s.

## Niveles (antes solo monedas; ahora dificultad+recompensa)

Spawn/HP/daño/vel/XP/jefe/monedas: Granja 1,00 todo · Maizal
1,05/1,06/1,04/1,01/1,05/1,04/1,20 · Carnicería
1,08/1,13/1,08/1,02/1,10/1,07/1,40 · Ceiba
1,11/1,20/1,12/1,03/1,15/1,10/1,70 · Cementerio
1,13/1,25/1,14/1,03/1,18/1,13/1,85 · Río
1,15/1,30/1,17/1,04/1,22/1,16/2,10 · Cocina
1,18/1,35/1,20/1,05/1,26/1,20/2,40.
Variantes suavizadas (la perilla ya escala): fantasma 1,35→1,25,
tumba 1,50→1,35, cangrejo 1,90→1,55, pez vel 1,12→1,08,
cocinero 1,45→1,30, sous-chef 2,40→2,00. Peligros de jefe/evento
escalan con daño de nivel y Luna. Corazón Ceiba 35→28, coquíes
18→14, clima cura 0,25→0,18/s.

## Luna Roja (más dura + recompensa clara)

Spawn x1,28→x1,38 · HP x1,22→x1,32 · daño x1,28→x1,38 · vel x1,10 ·
élites base 1,6%+rampa tope 3,0% · contacto +27% tope x2,10 ·
mini HP x1,32 daño x1,28 · Chef 16.800→19.800 (40/46) · spawn jefe
3,2/s, prórroga 3,0/s · corazón 12, sancocho 22 · XP x1,20→x1,30 ·
**monedas x1,00→x1,75**, recompensa de jefe x1,5 · puntos x2,5→x3,0.
Ranged Luna: cooldown x0,86, daño x1,18, telégrafo x0,90 (≥0,54 s),
topes de telégrafo intactos (4 solo / 5 co-op).

## Personajes (HP/vel/armadura) y armas

Vaca 155/196/3→145/196/2 · Caballo 92/264→88/258 · Caona 112→104 ·
Cerdo 128/208→122/206 · Cabra 98/252→94/248 · Perro 106/244→102/240 ·
Pollo 100/228, Sapo 118/222/1 y Oveja 102/240 sin cambio.
Armas Alpha 3.1 intactas (sin matar fuera de pantalla). Nuevas a la
banda 3.1 (DPS horda N5): Macana 942→293, Leche 587→250,
Cuerno 593→300, Herradura 534→300, Bobina 294→210, Manzana 280→190,
Silbato 245→190, Raíces 200→160, Campana 209→150; Lazo sube leve
(identidad un objetivo). Lengua/Charco/Chispa de Sapo/Oveja bajan leve.
Legendarias de nivel y combos Systems51: -20/25% daño, +0,6-1,0 s
cooldown, Destino Certero alcance 520→470 (no offscreen). Élites con
nombre: BLINDADO HP x1,45→x1,30, FURIOSO daño x1,35→x1,25, VELOZ con
tope de velocidad. Ranged: cooldowns -8%, daño escala con tope al
minuto 18, asignación determinista y caps sin cambio.

## Desbloqueos, misiones, récords

Puertas a escala 30 min con migración única (nadie pierde lo ganado):
Cabra 10:00, Caballo 15:00, Oveja 20:00, Perro 900 kills, Sapo 1.800;
Maizal sobrevivir 10:00, Carnicería 15:00. Misiones diarias
600/1.200 kills, 10/20/30 min, victoria 30 min. Logros de tiempo
30 min / 2 h total (mismos ids, reclamos conservados). Puntos:
victoria 5.000→10.000, +1.500 por mini-jefe; récords normal/Luna
separados, sin borrar los viejos (los de 30 min los superan solos).
Monedas de corrida: +40 por mini-jefe, victoria 120→180, x nivel,
x1,75 en Luna Roja.
