# Intro Alpha 3.1 — asset «pollo en el pajar, luna gigante» (opción 1)

Preparado el 2026-12-11. Solo asset: sin tocar Swift ni GitHub.

## Qué quedó

| | Antes | Ahora |
|---|---|---|
| Arte | intro Alpha 2 | `concepts/intro-alpha31/media-generation-vertical-9-19-5-iphone-game-ti-0-0e1478a5-6d81-405d-9daa-9038ff53c132.webp` (1008×2128, 505.812 B) |
| `CluckOrDie/Assets.xcassets/intro.imageset/intro.jpg` | 780×1567, 237.199 B | **780×1647, 256.818 B** (+19.619 B, +8,3 %) |
| `AssetsBase64/intro.jpg.b64` | 320.482 B | **346.982 B** (+26.500 B) |
| sha256 del JPG | `588e7676…de1ed1` | `32872e2582b3ee70dd607158616006ddba772885409fa6e47774fada1711188e` |

- **Sin recorte y sin estirado**: el original es 1008×2128 (alto/ancho 2,111) y
  780×1647 conserva esa proporción. No se hizo 780×1688 a propósito: eso
  pre-recortaría los lados (o deformaría) para una sola pantalla, y
  `showMenu()` ya hace aspect-fill con el tamaño real de la textura. El arte
  completo sirve mejor a todas las pantallas.
- JPEG progresivo, calidad 88, croma 4:2:2, Lanczos. El 4:2:2 importa aquí:
  con 4:2:0 el pañuelo rojo y el maíz de la escopeta se emborronan. PSNR
  39,05 dB contra el redimensionado sin pérdida; q90/4:2:0 pesaba casi igual
  (258.124 B) y rendía peor (38,70 dB). Subir a 864×1824 q88/4:2:2 costaba
  302.608 B y el original 1008, 389.837 B: no compensa para una ilustración
  que se dibuja con filtro `.linear` (ya puesto en `tex()`, GameScene:1053).
  780 px son ~1,9 px/pt en un iPhone de 393 pt.
- Impacto en el IPA: ~+20 KB.

## Pipeline (y una trampa)

- El workflow **real** es `.github/workflows/build-ipa.yml`: recorre
  `sorted(AssetsBase64/*.b64)`, la **primera línea es la ruta destino** y el
  resto es base64. El `.b64` nuevo sigue ese formato exacto (destino
  `CluckOrDie/Assets.xcassets/intro.imageset/intro.jpg`, líneas de 76
  caracteres, salto final).
- ⚠️ `workflow-build-ipa.yml.txt` está **obsoleto** (Alpha 1): decodifica el
  archivo entero como base64 sin línea de destino y deriva el nombre del
  `.b64`. Si alguien lo usa para recrear el workflow en la web de GitHub,
  rompe todos los assets. No tocarlo como referencia.
- `AssetsBase64/intro.png.b64` **ya estaba neutralizado y se dejó intacto**:
  su destino es `AssetsBase64/obsolete-intro.png.txt` (152 B de texto), no el
  imageset. Como los pushes por snapshot no borran, hay que **conservarlo**:
  borrarlo en local no lo quita del repo y perderíamos el neutralizador.
  En CI se procesa después de `intro.jpg.b64` y no pisa nada.
- `intro.imageset/Contents.json` no cambió: ya referenciaba `intro.jpg`,
  universal 1x. Si en el repo quedara un `intro.png` rancio dentro del
  imageset, no está referenciado y actool lo ignora (los builds de Alpha 2/3
  ya salieron así).

### Verificación hecha

Simulación exacta del paso «Decode image assets» en un repo temporal, con
copia de los 70 `.b64`, un `intro.jpg` viejo y un `intro.png` rancio
sembrados en el imageset: el `intro.jpg` resultante es **idéntico byte a
byte** al local (256.818 B, mismo sha256), JPEG válido 780×1647 RGB
progresivo, y el neutralizador escribió solo su `.txt`. Imagen final
inspeccionada a ojo, y también en montaje a 393×852 con las posiciones
actuales del menú.

**Para el push basta `AssetsBase64/intro.jpg.b64`** (más esta nota si se
quiere). El JPG local del imageset es para previsualizar; en CI lo regenera
la decodificación. `Contents.json` e `intro.png.b64` no necesitan viajar
(no cambiaron), pero incluirlos no hace daño.

## Recorte aspect-fill por pantalla

Código actual (`showMenu()`, GameScene:2069): `scale = max(w/tw, h/th)`,
sprite centrado. **Recomendación: dejarlo centrado, sin desplazar el ancla.**

| Pantalla | alto/ancho | Se recorta |
|---|---|---|
| 393×852 (14/15/16) | 2,168 | 1,3 % por lado, nada arriba/abajo |
| 402×874 (16 Pro) | 2,174 | 1,4 % por lado |
| 390×844 / 430×932 / 375×812 | ~2,165 | 1,2–1,3 % por lado |
| 375×667 (SE) / 414×736 | 1,779 | 7,9 % arriba y 7,9 % abajo, nada a los lados |

En los iPhone modernos el recorte lateral es despreciable (el granero y el
árbol ya sangran por el borde a propósito) y se ve el alto entero, así que
las zonas de abajo valen tal cual. En SE se pierde cielo y suelo a partes
iguales: el subtítulo puede rozar lo alto de la luna. Desplazar el sprite
para recuperar cielo empeora el otro extremo (PRESS START caería sobre el
pajar brillante), así que mejor centrado + sombra/panel en el texto.

## Zonas del arte (% del alto, desde arriba) y menú recomendado

Luminancia media medida por franjas: cielo 24–35 (0–20 %), luna 86–123
(25–50 %), pajar 71–89 (55–65 %), suelo 16–33 (70–100 %). Es decir: el arte
ya trae sus zonas de texto oscuras arriba y abajo.

- **0–8 %** cielo con estrellas: libre para Dynamic Island / notch.
- **8–18 % logo/título**: el centro actual de «CLUCK OR DIE» (14,2 % en
  393×852 con safeTop 59) cae perfecto en cielo oscuro. No mover.
- **19–24 % subtítulo**: el actual (21,7 %) queda justo encima de la luna
  (lo brillante empieza ~25 %, filas con >25 % de píxeles brillantes desde
  27,6 %). Mantener y no bajarlo; sombra oscura detrás si se puede.
- **25–68 % zona del héroe, sin texto ni velos**: luna ~25–50 %, pollo
  ~38–57 %, pajar ~56–68 %.
- **70–76 % PRESS START + hint**: las posiciones actuales (70,5 % y 74,5 %)
  caen sobre el carro oscuro y la maleza; en el montaje se leen bien en
  dorado con su sombra roja. Como mucho, bajar PRESS START a ~72 %.
- **Récord: hay que moverlo.** Hoy va al 63,5 %, encima del pajar naranja
  brillante — es lo único que no se lee sin velo. Sugerencia: ~79–80 %
  (entre el hint y los botones, suelo oscuro con los ojos de los zorros), o
  dejarlo donde está pero sobre una píldora/panel oscuro translúcido.
- **85–100 % botones y versión**: actuales 87,6 % y 93,7 %, sobre el suelo
  más oscuro de la imagen. Perfectos.

### ⚠️ Los dos velos actuales estropean este arte (esto es Swift, no asset)

En `showMenu()` hay dos rectángulos con borde duro:

- `topVeil` alpha 0,38 de 0 % a **26 %**: el borde corta la parte alta de la
  luna y las nubes — se ve una raya horizontal clarísima.
- `veil` alpha 0,58 de **52 %** a 100 %: el borde parte al pollo por las
  patas/escopeta y apaga el pajar entero, que es el foco de luz de la
  ilustración.

Con el arte anterior podían pasar; con este, no. Recomendado, en orden:

1. **Quitar ambos velos** y confiar en las zonas oscuras del propio arte +
   sombras de texto (título y PRESS START ya las tienen) + mover el récord.
   En el montaje sin velos todo se lee salvo el récord en su sitio viejo.
2. Si se quiere un poco más de contraste, velos en **degradado** (textura de
   gradiente generada, no rectángulo sólido): arriba 0,35→0 entre 0 % y
   22 %; abajo 0→0,45 entre 68 % y 100 %. Nunca un borde duro entre 22 % y
   68 %.
3. O paneles oscuros pequeños solo detrás de récord / PRESS START.

## Archivos cambiados

- `CluckOrDie/Assets.xcassets/intro.imageset/intro.jpg` — arte nuevo 780×1647.
- `AssetsBase64/intro.jpg.b64` — mismo JPG en el formato del workflow real.
- `tools/intro-alpha31.md` — esta nota.

Sin cambios: `Contents.json`, `AssetsBase64/intro.png.b64` (neutralizador),
Swift, workflows, `splash_art` (el splash de Vankonig sigue con su arte).
