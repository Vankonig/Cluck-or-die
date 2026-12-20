#!/usr/bin/env python3
"""Nutria (Alpha 5.1): recorta la hoja magenta 4x4 a frames del juego.

Celdas 1-12 caminar (piernas/manos alternan), 13 idle, 14 ataque con
canon de agua (la lanza queda a la espalda en el arte), 16 retrato.
Salida en art-alpha51/final/: nutria1..14 (320x256, pies en y=248 como
Sapo/Oveja), portrait_nutria (256, medallon), weapon_agua/weapon_lanza
(192). Sin mascota: solo la Nutria humanoide de 2 patas.
"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SHEET = os.path.join(ROOT, "art-alpha51/sheets",
                     "media-generation-create-a-game-sprite-sheet-in-0-"
                     "35e57d4d-d878-45e7-8062-ec3f52ffe6fb.webp")
ICONS = os.path.join(ROOT, "art-alpha51/sheets",
                     "media-generation-create-two-game-weapon-icons-i-0-"
                     "b27cafa7-eef7-4cd1-b394-e8578179cdd1.webp")
OUT = os.path.join(ROOT, "art-alpha51/final")
os.makedirs(OUT, exist_ok=True)


def key_magenta(im):
    """Quita el magenta con borde suave y despill (sin halo rosa)."""
    im = im.convert("RGBA")
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, _ = px[x, y]
            # Distancia al magenta puro en el canal que lo delata:
            # r y b altos con g bajo.
            m = min(r, b) - g
            if m > 90:
                px[x, y] = (r, g, b, 0)
            elif m > 35:
                a = int(255 * (90 - m) / 55)
                # Despilla: baja r/b hacia g en el borde semitransparente.
                px[x, y] = (min(r, g + 40), g, min(b, g + 40), a)
    return im


def trimmed(im):
    bbox = im.getchannel("A").getbbox()
    return im.crop(bbox) if bbox else im


def fit_bottom(im, size=(320, 256), height=252, floor=266):
    # Sin recorte por frame: la misma transformacion de celda para
    # todos, asi el cuerpo no salta de lado entre poses.
    scale = height / im.height
    im = im.resize((round(im.width * scale), height), Image.LANCZOS)
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    canvas.alpha_composite(im, ((size[0] - im.width) // 2, floor - height))
    return canvas


def fit_center(im, size=(192, 192), max_side=168):
    im = trimmed(im)
    scale = min(max_side / im.width, max_side / im.height)
    im = im.resize((max(1, round(im.width * scale)),
                    max(1, round(im.height * scale))), Image.LANCZOS)
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    canvas.alpha_composite(im, ((size[0] - im.width) // 2,
                                (size[1] - im.height) // 2))
    return canvas


OUTPUTS = {}


def save_q(im, path):
    OUTPUTS[path] = im


def flush_outputs():
    # Paleta 254 COMPARTIDA + indice 255 transparente, como Sapo/Oveja:
    # mismo look, IPA ligero y sin parpadeo de color entre frames.
    montage = Image.new("RGB", (960, 768), (255, 0, 255))
    for i, im in enumerate(OUTPUTS.values()):
        thumb = im.copy()
        thumb.thumbnail((320, 256))
        montage.paste(thumb, ((i % 3) * 320, (i // 3) * 154), thumb)
    palette = montage.quantize(colors=254, method=Image.FASTOCTREE)
    pal = palette.getpalette()[:254 * 3] + [255, 0, 255] + [0] * 3
    for path, im in OUTPUTS.items():
        rgb = Image.new("RGB", im.size, (255, 0, 255))
        hard = im.getchannel("A").point(lambda a: 255 if a >= 128 else 0)
        rgb.paste(im, (0, 0), hard)
        q = rgb.quantize(palette=palette)
        alpha = im.getchannel("A").point(lambda a: 255 if a < 128 else 0)
        q.paste(255, (0, 0), alpha)
        q.putpalette(pal)
        q.info["transparency"] = 255
        q.save(path, optimize=True, transparency=255)


def main():
    sheet = Image.open(SHEET).convert("RGB")
    cw, ch = sheet.width // 4, sheet.height // 4
    cells = []
    for row in range(4):
        for col in range(4):
            # Inset: fuera fragmentos de la celda vecina en los bordes.
            cell = sheet.crop((col * cw + 14, row * ch + 8,
                               (col + 1) * cw - 14, (row + 1) * ch - 8))
            cells.append(key_magenta(cell))
    # 1-12 caminar, 13 idle, 14 ataque (canon de agua).
    for i in range(14):
        save_q(fit_bottom(cells[i]), os.path.join(OUT, f"nutria{i + 1}.png"))

    # Retrato: busto de la celda 16 en medallon como Sapo/Oveja.
    bust = trimmed(cells[15])
    portrait = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    draw = ImageDraw.Draw(portrait)
    draw.ellipse((8, 8, 248, 248), fill=(24, 30, 44, 255),
                 outline=(201, 162, 75, 255), width=7)
    draw.ellipse((22, 22, 234, 234), outline=(120, 92, 40, 255), width=3)
    scale = 225 / bust.width
    bust = bust.resize((225, round(bust.height * scale)), Image.LANCZOS)
    mask = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(mask).ellipse((16, 16, 240, 240), fill=255)
    layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    layer.alpha_composite(bust, ((256 - bust.width) // 2,
                                 248 - bust.height))
    portrait = Image.composite(layer, portrait, mask)
    draw = ImageDraw.Draw(portrait)
    draw.ellipse((8, 8, 248, 248), outline=(201, 162, 75, 255), width=7)
    save_q(portrait, os.path.join(OUT, "portrait_nutria.png"))

    icons = Image.open(ICONS).convert("RGB")
    iw = icons.width // 2
    agua = key_magenta(icons.crop((0, 0, iw, icons.height)))
    lanza = key_magenta(icons.crop((iw, 0, icons.width, icons.height)))
    save_q(fit_center(agua), os.path.join(OUT, "weapon_agua.png"))
    save_q(fit_center(lanza), os.path.join(OUT, "weapon_lanza.png"))

    flush_outputs()

    # Auditoria: residuo magenta y frames walk todos distintos.
    frames = [Image.open(os.path.join(OUT, f"nutria{i}.png")).convert("RGBA")
              for i in range(1, 15)]
    residue = 0
    for im in frames:
        for r, g, b, a in im.getdata():
            if a > 128 and min(r, b) - g > 90:
                residue += 1
    diffs = []
    for i in range(12):
        a = frames[i].tobytes()
        b = frames[(i + 1) % 12].tobytes()
        diffs.append(sum(1 for j in range(0, len(a), 4)
                         if a[j:j + 4] != b[j:j + 4]) / (320 * 256) * 100)
    print(f"nutria: 14 frames + portrait + 2 iconos; "
          f"residuo magenta={residue}; diff walk min={min(diffs):.2f}% "
          f"max={max(diffs):.2f}%")


if __name__ == "__main__":
    main()
