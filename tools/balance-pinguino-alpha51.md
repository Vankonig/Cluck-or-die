# Cluck or Die — Pingüino (Alpha 5.1, local)

Referencia: `concepts/personajes-alpha51/media-generation-vertical-character-showcase-of-0-7aa69065-7542-4e4d-a8aa-c31c4b6d23ab.webp`
— humanoide de 2 patas, bufanda roja, gafas de latón, abrigo azul,
cinturón de cuero, cañón de hielo y lanzabolas a la espalda.
Arte procedural en `tools/make_pinguino_art.py` (perfil lateral como
Sapo/Oveja/Nutria): caminar 1-12 con patas naranjas y aletas
alternando + bufanda ondeando, 13 idle, 14 ataque con el cañón en
las dos aletas (proporcional). Sin mascota ni ataque especial.

## Pingüino (`pinguino`) — «El errante del hielo»

- Vida 110 · velocidad 232 · armadura innata 1 (bufanda roja).
- Desbloqueo jugando: **sobrevive 25:00** (en partida o récord previo).
- Pool: Cañón de Hielo, Lanzabolas de Nieve, Plumas, Cacareo,
  Tornado, Minigun. Seleccionable en solo y co-op (P1/P2); sus armas
  pegan desde el dueño en co-op (`a4OwnerPosition`).

## Armas exclusivas

- **Cañón de Hielo** (inicial, se ve en las aletas como las guns):
  esquirlas que perforan (1 + N/2 enemigos extra, daño x0,8 por
  perforación) y frenan 1,6 s. Daño 16 + 6N, cd máx(0,95; 1,5 − 0,11N),
  alcance 340, 2 esquirlas desde N3. DPS a un objetivo N1 15,8 / N5 48,4.
  Evolución con Cáscara Dura N2 → **GLACIAR ERRANTE**: +1 esquirla,
  +1 perforación, congela 0,35 s (no jefes/mini-jefes), icono y
  proyectil evolucionados en recetario/HUD.
- **Lanzabolas de Nieve** (segunda): salva de 2 + N bolas que
  salpican (radio 58 + 7N, vecinos 55 % de daño), apartan y frenan
  1,3 s. Daño 9 + 4N por bola, cd máx(1,6; 2,6 − 0,2N), alcance 320.
  Evolución con Imán de Maíz N2 → **VENTISCA DEL CORRAL**: salpicadura
  x1,25 y deja zona de nieve que frena y daña 6/s durante 1,6 s.
- **Legendaria combinada**: hielo + nieve evolucionados →
  **VENTISCA GLACIAL** en el recetario (nova 215 que frena 1,6 s,
  congela 0,4 s, daño 40, cd 6,5 s).

## Verificación local

- `python3 tools/check-pinguino-alpha51.py` — switches, recetas,
  combo, assets imageset + base64 idénticos, animación y DPS.
- Smoke de simulador obligatorio en CI: `CLUCK_PINGUINO_ok`
  (solo + evolución + co-op P2 pegando, sin mascota).
- Preview: `previews/pinguino-preview.png`.
