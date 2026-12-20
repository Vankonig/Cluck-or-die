#!/usr/bin/env python3
"""Arte de props de niveles 5-7 (Cementerio / Rio de Boriken / Cocina).

Pixel-art procedural 160x128 -> 320x256 (NEAREST), fondo transparente,
contorno oscuro como el resto del arte. Escribe el PNG en su imageset y
el .b64 (primera linea = ruta destino) que CI decodifica.
Uso: python3 tools/make_level_art.py
"""
import base64
import json
import pathlib

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
W, H = 160, 128
OUT = (24, 18, 28, 255)          # contorno
STONE = (148, 152, 168, 255)
STONE_D = (104, 108, 128, 255)
STONE_L = (190, 194, 208, 255)
MOSS = (86, 150, 84, 255)
WOOD = (122, 82, 48, 255)
WOOD_D = (84, 54, 30, 255)
WOOD_L = (166, 116, 70, 255)
STEEL = (168, 178, 190, 255)
STEEL_D = (104, 114, 130, 255)
BLACK = (34, 32, 42, 255)
FIRE = (248, 140, 40, 255)
FIRE_L = (252, 204, 84, 255)
RED = (196, 52, 44, 255)
GREEN = (58, 150, 70, 255)
GREEN_L = (104, 196, 96, 255)
GREEN_D = (34, 104, 52, 255)
CREAM = (244, 232, 204, 255)
GOLD = (238, 188, 72, 255)


def canvas():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def shadow(d, cx=80, cy=116, rx=46, ry=8):
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=(0, 0, 0, 90))


def tombstone():
    img, d = canvas()
    shadow(d, rx=40)
    d.rounded_rectangle([48, 22, 112, 116], radius=26, fill=STONE, outline=OUT, width=4)
    d.rounded_rectangle([58, 32, 102, 108], radius=18, outline=STONE_D, width=3)
    d.line([80, 44, 80, 72], fill=STONE_D, width=5)
    d.line([66, 56, 94, 56], fill=STONE_D, width=5)
    for x, y in [(56, 96), (66, 104), (98, 100), (90, 88)]:
        d.ellipse([x, y, x + 14, y + 8], fill=MOSS)
    d.line([96, 30, 88, 52, 96, 66], fill=STONE_D, width=3)  # grieta
    d.rectangle([40, 108, 120, 118], fill=STONE_D, outline=OUT, width=3)
    return img


def cross():
    img, d = canvas()
    shadow(d, rx=34)
    d.rectangle([72, 14, 90, 116], fill=WOOD, outline=OUT, width=4)
    d.rectangle([44, 40, 118, 58], fill=WOOD, outline=OUT, width=4)
    d.line([80, 20, 80, 110], fill=WOOD_D, width=3)
    d.line([50, 49, 112, 49], fill=WOOD_D, width=3)
    d.ellipse([72, 42, 90, 58], fill=GOLD, outline=OUT, width=3)
    for x, y in [(52, 104), (96, 108), (64, 112)]:
        d.ellipse([x, y, x + 16, y + 8], fill=MOSS)
    return img


def dead_tree():
    img, d = canvas()
    shadow(d, rx=44)
    d.polygon([(68, 118), (76, 62), (72, 30), (84, 30), (86, 62), (96, 118)],
              fill=(92, 70, 58, 255), outline=OUT)
    branches = [((78, 52), (38, 22)), ((80, 44), (116, 14)), ((79, 64), (30, 52)),
                ((82, 58), (128, 44)), ((38, 22), (26, 34)), ((116, 14), (128, 28))]
    for a, b in branches:
        d.line([a, b], fill=(92, 70, 58, 255), width=9)
        d.line([a, b], fill=OUT, width=2)
    d.ellipse([74, 74, 88, 92], fill=BLACK)  # hueco
    for x in (54, 66, 96, 108):  # raices
        d.line([(80, 112), (x, 120)], fill=(92, 70, 58, 255), width=6)
    return img


def mausoleum():
    img, d = canvas()
    shadow(d, rx=62)
    d.rectangle([26, 44, 134, 116], fill=STONE, outline=OUT, width=4)
    d.polygon([(16, 48), (80, 12), (144, 48)], fill=STONE_D, outline=OUT)
    d.ellipse([70, 26, 90, 44], fill=BLACK, outline=GOLD, width=3)
    for x in (34, 118):  # columnas
        d.rectangle([x, 52, x + 10, 112], fill=STONE_L, outline=OUT, width=3)
    d.rounded_rectangle([60, 58, 100, 116], radius=16, fill=BLACK, outline=OUT, width=4)
    for x in (70, 80, 90):  # rejas
        d.line([x, 62, x, 114], fill=STEEL_D, width=3)
    d.rectangle([20, 110, 140, 120], fill=STONE_D, outline=OUT, width=3)
    for x, y in [(30, 100), (122, 96)]:
        d.ellipse([x, y, x + 16, y + 8], fill=MOSS)
    return img


def palm():
    img, d = canvas()
    shadow(d, rx=40)
    for i in range(6):  # tronco curvo por segmentos
        x = 76 + i * i // 3
        y = 116 - i * 14
        d.rounded_rectangle([x - 7, y - 16, x + 7, y], radius=5,
                            fill=WOOD, outline=OUT, width=3)
    cx, cy = 96, 26
    for dx, dy in [(-58, -6), (-44, -20), (-18, -28), (16, -28), (44, -18), (58, 2)]:
        d.line([(cx, cy), (cx + dx, cy + dy), (cx + dx + (10 if dx > 0 else -10), cy + dy + 18)],
               fill=GREEN, width=8)
        d.line([(cx, cy), (cx + dx, cy + dy)], fill=GREEN_L, width=3)
    for x, y in [(86, 30), (100, 32), (93, 40)]:  # cocos
        d.ellipse([x, y, x + 13, y + 13], fill=WOOD_D, outline=OUT, width=3)
    return img


def river_rock():
    img, d = canvas()
    shadow(d, rx=52)
    d.polygon([(24, 112), (36, 70), (70, 50), (112, 58), (136, 86), (132, 112)],
              fill=(116, 128, 140, 255), outline=OUT)
    d.polygon([(36, 70), (70, 50), (96, 62), (70, 86), (44, 92)],
              fill=(152, 166, 180, 255))
    d.line([70, 86, 96, 62, 112, 84], fill=STEEL_D, width=3)
    for x, y in [(40, 100), (104, 100), (76, 106)]:
        d.ellipse([x, y, x + 18, y + 8], fill=MOSS)
    return img


def bridge():
    img, d = canvas()
    shadow(d, cy=112, rx=70, ry=7)
    for i in range(7):  # tablones
        x = 8 + i * 21
        d.rounded_rectangle([x, 52, x + 18, 104], radius=3,
                            fill=WOOD_L if i % 2 else WOOD, outline=OUT, width=3)
    d.rectangle([4, 62, 156, 70], fill=WOOD_D, outline=OUT, width=3)
    d.rectangle([4, 88, 156, 96], fill=WOOD_D, outline=OUT, width=3)
    for x in (14, 76, 138):  # postes + cuerda
        d.rectangle([x, 30, x + 8, 62], fill=WOOD_D, outline=OUT, width=3)
    d.line([(18, 34), (80, 44), (142, 34)], fill=CREAM, width=4)
    return img


def stove():
    img, d = canvas()
    shadow(d, rx=54)
    d.rectangle([30, 44, 130, 116], fill=STEEL, outline=OUT, width=4)
    d.rectangle([24, 34, 136, 48], fill=BLACK, outline=OUT, width=4)
    for x, y in [(46, 41), (80, 41), (112, 41)]:  # hornillas con fuego
        d.ellipse([x - 13, y - 5, x + 13, y + 5], fill=STEEL_D)
        d.polygon([(x - 7, y), (x, y - 16), (x + 7, y)], fill=FIRE)
        d.polygon([(x - 3, y), (x, y - 9), (x + 3, y)], fill=FIRE_L)
    d.rounded_rectangle([48, 62, 112, 104], radius=6, fill=BLACK, outline=STEEL_D, width=4)
    d.rectangle([54, 68, 106, 80], fill=(70, 40, 30, 255))  # horno encendido
    for x in (44, 64, 84, 104):  # perillas
        d.ellipse([x, 50, x + 10, 60], fill=RED, outline=OUT, width=2)
    return img


def pot():
    img, d = canvas()
    shadow(d, rx=48)
    d.polygon([(36, 58), (124, 58), (116, 112), (44, 112)], fill=STEEL_D, outline=OUT)
    d.ellipse([32, 46, 128, 66], fill=STEEL, outline=OUT, width=4)
    d.ellipse([42, 50, 118, 62], fill=(214, 120, 52, 255))  # sopa
    for x, y in [(58, 53), (82, 55), (102, 52)]:
        d.ellipse([x, y, x + 10, y + 6], fill=FIRE_L)
    for x in (24, 128):  # asas
        d.arc([x, 62, x + 18, 84], 90, 270, fill=BLACK, width=5)
    for x in (58, 80, 102):  # vapor
        d.line([(x, 42), (x - 6, 28), (x + 4, 14)], fill=(230, 238, 244, 200), width=5)
    d.line([44, 84, 116, 84], fill=STEEL, width=4)
    return img


def counter():
    img, d = canvas()
    shadow(d, rx=62)
    d.rectangle([18, 52, 142, 112], fill=WOOD, outline=OUT, width=4)
    d.rectangle([12, 42, 148, 56], fill=STEEL, outline=OUT, width=4)
    for x in (34, 66, 98):  # gavetas
        d.rectangle([x, 64, x + 26, 84], fill=WOOD_L, outline=OUT, width=3)
        d.ellipse([x + 9, 71, x + 17, 79], fill=GOLD, outline=OUT, width=2)
    d.rectangle([34, 92, 126, 104], fill=WOOD_D, outline=OUT, width=3)
    # tabla + cuchillo + tomate encima
    d.rectangle([52, 30, 104, 44], fill=CREAM, outline=OUT, width=3)
    d.ellipse([60, 22, 80, 40], fill=RED, outline=OUT, width=3)
    d.line([70, 22, 70, 16], fill=GREEN_D, width=4)
    d.polygon([(92, 36), (122, 24), (124, 32), (96, 42)], fill=STEEL, outline=OUT)
    d.rectangle([118, 22, 134, 30], fill=BLACK, outline=OUT, width=2)
    return img


def grave_mound():
    img, d = canvas()
    shadow(d, rx=54)
    d.ellipse([22, 66, 138, 118], fill=(96, 66, 44, 255), outline=OUT, width=4)
    d.ellipse([40, 76, 120, 110], fill=(122, 86, 56, 255))
    for x, y in [(48, 86), (76, 94), (100, 84), (64, 102)]:
        d.ellipse([x, y, x + 12, y + 6], fill=(70, 46, 30, 255))
    for x in (34, 52, 108, 124):  # hierba
        d.line([(x, 84), (x - 4, 66)], fill=GREEN, width=4)
        d.line([(x, 84), (x + 5, 68)], fill=GREEN_L, width=4)
    d.ellipse([70, 58, 90, 74], fill=CREAM, outline=OUT, width=3)  # hueso
    d.rectangle([76, 66, 84, 84], fill=CREAM, outline=OUT, width=3)
    return img


ART = {
    "lvl_tombstone": tombstone,
    "lvl_cross": cross,
    "lvl_dead_tree": dead_tree,
    "lvl_mausoleum": mausoleum,
    "lvl_palm": palm,
    "lvl_river_rock": river_rock,
    "lvl_bridge": bridge,
    "lvl_stove": stove,
    "lvl_pot": pot,
    "lvl_counter": counter,
    "lvl_grave_mound": grave_mound,
}


def main():
    for name, fn in ART.items():
        img = fn().resize((320, 256), Image.NEAREST)
        imageset = ROOT / "CluckOrDie" / "Assets.xcassets" / f"{name}.imageset"
        imageset.mkdir(parents=True, exist_ok=True)
        png = imageset / f"{name}.png"
        img.save(png, optimize=True)
        (imageset / "Contents.json").write_text(json.dumps({
            "images": [{"filename": f"{name}.png", "idiom": "universal",
                        "scale": "1x"}],
            "info": {"author": "xcode", "version": 1},
        }, indent=2) + "\n")
        rel = f"CluckOrDie/Assets.xcassets/{name}.imageset/{name}.png"
        b64 = base64.encodebytes(png.read_bytes()).decode()
        (ROOT / "AssetsBase64" / f"{name}.png.b64").write_text(rel + "\n" + b64)
        print(name, png.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
