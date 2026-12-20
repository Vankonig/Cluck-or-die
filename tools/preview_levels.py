#!/usr/bin/env python3
"""Preview de los 7 niveles con el arte real del juego + panel de menú.

Salida: previews/niveles-1-7-preview.png (contact sheet 4x2).
Uso: python3 tools/preview_levels.py
"""
import pathlib

from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
ASSETS = ROOT / "CluckOrDie" / "Assets.xcassets"


def asset(name, w, h=None):
    p = ASSETS / f"{name}.imageset" / f"{name}.png"
    im = Image.open(p).convert("RGBA")
    h = h or int(w * im.height / im.width)
    return im.resize((w, h), Image.NEAREST)


def font(size, bold=False):
    for path in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold
                 else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",):
        try:
            return ImageFont.truetype(path, size)
        except OSError:
            pass
    return ImageFont.load_default()


# nombre, fondo, props [(asset, x, y, ancho)], enemigos, jefe, desbloqueo
LEVELS = [
    ("1 · LA GRANJA", (26, 58, 44),
     [("barn", 30, 90, 210), ("fence_h", 240, 300, 150), ("hay", 300, 190, 90),
      ("lantern", 60, 320, 60), ("tractor", 250, 380, 130)],
     [("chicken1", 170, 330, 92), ("rat1", 300, 320, 70), ("fox1", 70, 430, 84)],
     "Jefe final 8:30: EL CHEF", "Desde el inicio"),
    ("2 · EL MAIZAL", (34, 72, 36),
     [("corn_stalk", 20, 120, 90), ("corn_stalk", 120, 90, 90),
      ("corn_stalk", 300, 110, 90), ("scarecrow", 210, 210, 110),
      ("corn_stalk", 60, 330, 90), ("corn_stalk", 320, 340, 90)],
     [("chicken1", 170, 360, 92), ("crow1", 300, 300, 76)],
     "Jefe final 8:30: EL CHEF", "Sobrevive 4:00 en La Granja"),
    ("3 · LA CARNICERÍA", (44, 52, 62),
     [("butcher_table", 30, 220, 190), ("freezer", 250, 130, 140),
      ("hook", 90, 90, 80), ("saw", 300, 330, 90)],
     [("chicken1", 170, 360, 92), ("butcher1", 270, 360, 130)],
     "Jefe final 8:30: EL CARNICERO", "Sobrevive 6:00 en El Maizal"),
    ("4 · LA CEIBA", (18, 62, 52),
     [("ceiba_tree", 90, 60, 260), ("roots", 40, 330, 150),
      ("heart", 300, 300, 64)],
     [("chicken1", 170, 380, 92), ("shadow1", 290, 390, 88),
      ("quebrantador1", 30, 400, 140)],
     "Jefe final 8:30: EL QUEBRANTADOR", "Derrota a El Carnicero"),
    ("5 · CEMENTERIO DE LA GRANJA", (34, 34, 58),
     [("lvl_mausoleum", 110, 80, 230), ("lvl_tombstone", 30, 300, 100),
      ("lvl_cross", 320, 290, 84), ("lvl_dead_tree", 250, 150, 130),
      ("lvl_grave_mound", 130, 400, 140)],
     [("chicken1", 170, 360, 92), ("shadow1", 300, 400, 88)],
     "Jefe final 8:30: LA LLORONA", "Derrota a El Quebrantador"),
    ("6 · RÍO DE BORIKÉN", (22, 66, 66),
     [("lvl_palm", 20, 90, 130), ("lvl_palm", 310, 80, 130),
      ("lvl_bridge", 150, 250, 150), ("lvl_river_rock", 40, 380, 130),
      ("lvl_river_rock", 300, 400, 110)],
     [("chicken1", 180, 360, 92), ("raccoon1", 300, 320, 84)],
     "Jefe final 8:30: EL CAIMÁN", "Derrota a La Llorona"),
    ("7 · COCINA DEL CHEF", (66, 42, 30),
     [("lvl_stove", 30, 180, 170), ("lvl_counter", 220, 300, 190),
      ("lvl_pot", 280, 130, 130), ("hook", 80, 70, 76)],
     [("chicken1", 160, 380, 92), ("chef1", 290, 400, 104)],
     "Jefe final 8:30: EL CHEF ★", "Derrota a El Caimán"),
]

PW, PH = 440, 640


def panel(level):
    name, bg, props, enemies, boss, unlock = level
    im = Image.new("RGBA", (PW, PH), bg + (255,))
    d = ImageDraw.Draw(im)
    # suelo con motas deterministas
    for i in range(90):
        x = (i * 67) % PW
        y = 70 + (i * 113) % (PH - 170)
        d.ellipse([x, y, x + 7, y + 4], fill=tuple(min(255, c + 26) for c in bg) + (255,))
    if "RÍO" in name:  # banda del río
        d.rectangle([0, 285, PW, 430], fill=(20, 96, 140, 255))
        for i in range(7):
            y = 300 + i * 18
            d.line([(0, y), (PW, y - 14)], fill=(110, 200, 225, 160), width=4)
    for asset_name, x, y, w in props:
        try:
            spr = asset(asset_name, w)
            if asset_name == "lvl_bridge":
                spr = spr.rotate(90, expand=True)
            im.alpha_composite(spr, (x, y))
        except FileNotFoundError:
            pass
    for asset_name, x, y, w in enemies:
        try:
            im.alpha_composite(asset(asset_name, w), (x, y))
        except FileNotFoundError:
            pass
    d.rectangle([0, 0, PW, 62], fill=(10, 16, 20, 235))
    d.text((16, 14), name, font=font(21 if len(name) > 24 else 25, bold=True), fill=(250, 205, 90, 255))
    d.rectangle([0, PH - 92, PW, PH], fill=(10, 16, 20, 235))
    d.text((16, PH - 82), boss, font=font(21, bold=True), fill=(255, 120, 105, 255))
    d.text((16, PH - 48), "Desbloqueo: " + unlock, font=font(19), fill=(220, 230, 240, 255))
    d.rectangle([0, 0, PW - 1, PH - 1], outline=(190, 150, 70, 255), width=3)
    return im


def menu_panel():
    im = Image.new("RGBA", (PW, PH), (14, 26, 30, 255))
    d = ImageDraw.Draw(im)
    d.text((PW // 2, 26), "NIVELES", font=font(34, bold=True),
           fill=(250, 205, 90, 255), anchor="ma")
    d.text((PW // 2, 70), "Desbloqueados 1/7 · gana para abrir el siguiente",
           font=font(16), fill=(220, 230, 240, 255), anchor="ma")
    icons = ["barn", "corn_stalk", "butcher_table", "ceiba_tree",
             "lvl_tombstone", "lvl_palm", "lvl_stove"]
    y = 108
    for i, (level, icon) in enumerate(zip(LEVELS, icons)):
        locked = i > 0
        fill = (24, 44, 48, 255) if i == 0 else (18, 34, 38, 255)
        d.rounded_rectangle([14, y, PW - 14, y + 62], radius=12, fill=fill,
                            outline=(250, 205, 90, 255) if i == 0
                            else (140, 110, 55, 255), width=3 if i == 0 else 2)
        try:
            ic = asset(icon, 52, 52)
            if locked:
                ic = Image.blend(ic, Image.new("RGBA", ic.size, (0, 0, 0, 255)), 0.55)
            im.alpha_composite(ic, (26, y + 5))
        except FileNotFoundError:
            pass
        d.text((92, y + 8), ("[x] " if locked else "") + level[0],
               font=font(16 if len(level[0]) > 24 else 19, bold=True),
               fill=(170, 180, 195, 255) if locked else (255, 244, 220, 255))
        d.text((92, y + 34), level[5] if locked else level[4],
               font=font(15), fill=(250, 205, 90, 255) if locked
               else (200, 212, 225, 255))
        if i == 0:
            d.text((PW - 26, y + 8), "ELEGIDO", font=font(15, bold=True),
                   fill=(250, 205, 90, 255), anchor="ra")
        y += 70
    d.rounded_rectangle([PW // 2 - 85, PH - 56, PW // 2 + 85, PH - 12],
                        radius=16, fill=(36, 110, 58, 255),
                        outline=(250, 205, 90, 255), width=2)
    d.text((PW // 2, PH - 46), "VOLVER", font=font(20, bold=True),
           fill=(255, 255, 255, 255), anchor="ma")
    d.rectangle([0, 0, PW - 1, PH - 1], outline=(190, 150, 70, 255), width=3)
    return im


def main():
    panels = [panel(level) for level in LEVELS] + [menu_panel()]
    sheet = Image.new("RGBA", (PW * 4 + 30, PH * 2 + 20), (8, 12, 14, 255))
    for i, p in enumerate(panels):
        sheet.alpha_composite(p, (10 + (i % 4) * (PW + 3), 10 + (i // 4) * (PH + 3)))
    out = ROOT / "previews" / "niveles-1-7-preview.png"
    out.parent.mkdir(exist_ok=True)
    sheet.convert("RGB").save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main()
