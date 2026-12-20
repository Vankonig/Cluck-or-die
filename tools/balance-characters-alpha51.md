# Cluck or Die — Personajes Alpha 5.1: Sapo Concho + Oveja Eléctrica

Aprobados por William (conceptos 7 y 3): humanoides de 2 patas, sin mascotas.
Roster pasa de 7 a 9 (grid de selección 3×3, P1/P2 co-op igual que el resto).

## Sapo Concho (`sapo`)
- Vida 118 · Vel 222 · Armadura 1 (piel dura) · Tamaño 67.
- Desbloqueo: derrota 600 enemigos (en partida o récord guardado).
- **Lengua del Charco** (inicial): lenguetazo a 1–3 enemigos (alcance 310),
  daño 12+6/nivel, CD 1,45→0,90 s, los trae hacia ti y frena 0,7 s.
  DPS a un objetivo ≈13 (N1) → ≈47 (N5); comparable al Lazo (13→49) con
  menos tirón pero varios objetivos.
- **Charco Venenoso**: zona 78+10/nivel de radio, 11+6/nivel DPS, 3,2 s,
  frena; CD 3,2→2,0 s. Comparable a Raíces Vivas (sin enraizar, dura más).
- Especial **CANTO DEL CHARCO**: 55 de daño + aturde 1,2 s en radio 320,
  deja charco (190, 20 DPS, 4 s) y cura 8 a cada jugador.
- Arsenal: lengua, charco, plumas, cacareo, tornado, lanzahuevos.
- Evoluciones: Lengua Infinita (Imán), Pantano Vivo (Corazón).
- Skin: Rey del Charco (200 monedas).

## Oveja Eléctrica (`oveja`)
- Vida 102 · Vel 240 · Armadura 0 · Tamaño 64.
- Desbloqueo: sobrevive 8:00 (en partida o récord guardado).
- **Chispa de Lana** (inicial): rayo en cadena 2–4 saltos (alcance 300,
  salto 190), daño 13+6/nivel con caída ×0,8, aturde 0,18 s;
  CD 1,3→0,8 s. DPS a un objetivo ≈16 (N1) → ≈54 (N5); comparable a
  Herraduras con menos daño por golpe y aturdimiento breve.
- **Bobina del Corral**: pulso en anillo radio 118+14/nivel,
  daño 15+7/nivel, aturde 0,4+0,08/nivel; CD 2,9→1,7 s. Comparable a la
  Campana (más daño/radio, menos aturdimiento, sin empujón).
- Especial **DESCARGA TOTAL**: cadena a hasta 14 enemigos (alcance 380),
  68 de daño con caída ×0,92 por salto, aturde 0,9 s.
- Arsenal: chispa, bobina, plumas, cacareo, pollitos, minigun.
- Evoluciones: Tormenta de Lana (Trébol), Núcleo del Corral (Cáscara).
- Skin: Nube de Tormenta (200 monedas).

## Arte
- `art-alpha51/`: sheets magenta, `final/` 14 frames por personaje
  (1–12 caminar piernas/brazos, 13 idle, 14 ataque), portraits 256,
  iconos `weapon_lengua/charco/chispa/bobina` 192. GIFs en `gifs/`.
- Auditoría: residuo magenta 0; diff mínimo entre frames walk
  sapo 3,87 / oveja 3,62 (sin duplicados).
- Instalado en `Assets.xcassets` + `AssetsBase64` (34 assets).

## Smoke
- Local: `tools/check-characters-alpha51.py` (estático, sin compilar) +
  `tools/check-no-pets-ranged.sh`.
- CI/simulador: el smoke A4 existente ahora recorre los 9 personajes,
  ejercita lengua/charco/chispa/bobina con daño real, evolución de bobina
  y co-op Sapo+Oveja con revive; A5 exige los SFX nuevos.

## Nutria (`nutria`) — Guardiana del río
- Vida 110 · Vel 246 · Armadura 0 · Tamaño 66. Humanoide de 2 patas,
  sin mascota y SIN ataque especial (como todo el roster en 5.1).
- Desbloqueo: derrota 2.700 enemigos (en partida o récord guardado;
  escala 30 min: Perro 900 / Sapo 1.800 / Nutria 2.700).
- **Cañón de Agua** (inicial): cono de 3–5 gotas a presión (alcance
  245), daño 9+4/nivel por gota, CD 1,09→0,73 s, frena 1,0 s y aparta
  fuerte. DPS por gota ≈12 (N1) → ≈40 (N5).
- **Lanza de Pesca** (segunda exclusiva): atraviesa la fila hasta 340,
  tope 4–8 enemigos, daño 17+8/nivel, CD 1,78→1,10 s, frena 0,9 s.
  DPS a un objetivo ≈14 (N1) → ≈52 (N5).
- Arsenal: agua, lanza, plumas, cacareo, tornado, rifle.
- Evoluciones: Río Bravo (Corazón), Lanza del Caimán (Trébol);
  combo legendario Corriente de la Guardiana (ola radio 215,
  46 de daño, frena 1,2 s, CD 6 s).
- Skin: Guardiana de Luna (200 monedas).
- Arte: hoja magenta 4×4 en `art-alpha51/sheets/`, recorte con
  `tools/make_nutria_art.py` (14 frames 320×256, portrait 256,
  iconos 192; paleta compartida, residuo magenta ~0).
  Instalado en `Assets.xcassets` + `AssetsBase64` (17 assets).
- Smoke: `CLUCK_NUTRIA_ok` (agua+lanza con daño y freno reales,
  evolución de agua, roster 10, sin mascota) exigido en
  `tools/smoke-test.sh`; co-op del smoke A4 ahora Nutria+Oveja.
