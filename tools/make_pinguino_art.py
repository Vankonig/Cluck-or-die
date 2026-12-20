#!/usr/bin/env python3
"""Pinguino (Alpha 5.1): arte procedural desde la referencia showcase
(concepts/personajes-alpha51/...7aa69065...webp): humanoide de 2 patas,
bufanda roja, gafas de laton, abrigo azul, cinturon de cuero, canon de
hielo + lanzabolas a la espalda. Sin mascota ni especial.

Salida en art-alpha51/final/: pinguino1..12 caminar (patas naranjas y
aletas alternan, bufanda ondea), 13 idle, 14 ataque con canon de hielo
proporcional en las aletas (320x256, pies en y=248 como Sapo/Oveja),
portrait_pinguino (256 medallon frontal), weapon_hielo/weapon_nieve
(192). Preview en previews/pinguino-preview.png.
"""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "art-alpha51/final")
os.makedirs(OUT, exist_ok=True)
SS = 3  # supersampling

NAVY = (22, 40, 63, 255)
NAVY_D = (13, 24, 40, 255)
COAT = (44, 74, 102, 255)
COAT_D = (30, 52, 74, 255)
WHITE = (242, 245, 247, 255)
SHADE = (201, 214, 226, 255)
ORANGE = (240, 138, 29, 255)
ORANGE_D = (196, 102, 16, 255)
RED = (184, 50, 38, 255)
RED_D = (126, 31, 24, 255)
BRASS = (184, 134, 47, 255)
BRASS_D = (128, 90, 32, 255)
LEATHER = (107, 68, 35, 255)
LEATHER_D = (74, 46, 24, 255)
ICE = (127, 212, 242, 255)
ICE_D = (46, 159, 216, 255)
INK = (10, 16, 26, 255)


def canvas(w, h):
    return Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))


def finish(im, w, h):
    return im.resize((w, h), Image.LANCZOS)


class Pen:
    """Dibuja en coordenadas finales sobre el lienzo supersampleado."""

    def __init__(self, im):
        self.d = ImageDraw.Draw(im)

    def _p(self, pts):
        return [(x * SS, y * SS) for x, y in pts]

    def poly(self, pts, fill, outline=INK, width=2.2):
        self.d.polygon(self._p(pts), fill=fill)
        if outline:
            self.d.line(self._p(pts + [pts[0]]), fill=outline,
                        width=max(1, round(width * SS)), joint="curve")

    def ellipse(self, box, fill, outline=INK, width=2.2):
        b = [v * SS for v in box]
        self.d.ellipse(b, fill=fill, outline=outline,
                       width=max(1, round(width * SS)) if outline else 1)

    def line(self, pts, fill, width=3):
        self.d.line(self._p(pts), fill=fill,
                    width=max(1, round(width * SS)), joint="curve")

    def rrect(self, box, radius, fill, outline=INK, width=2.2):
        b = [v * SS for v in box]
        self.d.rounded_rectangle(b, radius=radius * SS, fill=fill,
                                 outline=outline,
                                 width=max(1, round(width * SS)))


def foot(pen, cx, floor, lift, forward):
    """Pata naranja palmeada: dedos hacia adelante (+x)."""
    y = floor - lift
    toe = 34 if forward else 27
    pen.poly([(cx - 12, y - 9), (cx + toe - 8, y - 8), (cx + toe, y - 2),
              (cx + toe - 9, y), (cx + 8, y - 3), (cx + 4, y),
              (cx - 6, y - 3), (cx - 12, y)], ORANGE)
    pen.line([(cx + toe - 16, y - 6), (cx + toe - 4, y - 2)], ORANGE_D, 2)
    pen.line([(cx + 2, y - 6), (cx + 6, y - 2)], ORANGE_D, 2)


def leg(pen, hip_x, hip_y, foot_x, floor, lift, front):
    """Pierna corta blanca con venda de cuero en el tobillo."""
    ankle_y = floor - lift - 8
    knee_x = (hip_x + foot_x) / 2 + (7 if front else -5)
    knee_y = (hip_y + ankle_y) / 2
    pen.line([(hip_x, hip_y), (knee_x, knee_y), (foot_x, ankle_y)],
             WHITE if front else SHADE, 17)
    pen.line([(hip_x, hip_y), (knee_x, knee_y), (foot_x, ankle_y)],
             INK, 19) if False else None
    # Venda de cuero + hebilla.
    pen.line([(foot_x - 2, ankle_y - 7), (foot_x + 1, ankle_y + 1)],
             LEATHER, 15)
    pen.line([(foot_x - 2, ankle_y - 7), (foot_x + 1, ankle_y + 1)],
             BRASS, 3)


def flipper(pen, sx, sy, angle, length=74, front=True):
    """Aleta-brazo: pala oscura que gira desde el hombro."""
    ex = sx + math.sin(angle) * length
    ey = sy + math.cos(angle) * length
    mx = sx + math.sin(angle) * length * 0.45 + 6
    my = sy + math.cos(angle) * length * 0.45
    w = 15 if front else 13
    pen.poly([(sx - w, sy - 6), (sx + w, sy - 4),
              (mx + w * 0.72, my), (ex + 5, ey), (ex - 7, ey + 3),
              (mx - w * 0.72, my)], COAT if front else NAVY_D)
    pen.line([(sx + 3, sy + 8), (mx + 2, my), (ex - 1, ey - 6)],
             COAT_D if front else NAVY, 4)
    return ex, ey


def snow_tube_back(pen, bob):
    """Lanzabolas a la espalda: tubo de laton con bolas de nieve."""
    pen.poly([(96, 128 + bob), (74, 62 + bob), (98, 50 + bob),
              (122, 116 + bob)], LEATHER)
    pen.poly([(74, 62 + bob), (98, 50 + bob), (104, 64 + bob),
              (80, 76 + bob)], BRASS)
    pen.line([(88, 92 + bob), (112, 80 + bob)], BRASS_D, 6)
    pen.line([(98, 116 + bob), (122, 104 + bob)], BRASS_D, 6)
    for cx, cy, r in [(82, 52, 11), (97, 44, 12), (108, 54, 10)]:
        pen.ellipse([cx - r, cy - r + bob, cx + r, cy + r + bob], WHITE)
        pen.ellipse([cx - r * 0.4, cy - r * 0.55 + bob,
                     cx + r * 0.25, cy + bob], (255, 255, 255, 255),
                    outline=None)


def ice_cannon(pen, x, y, scale=1.0, muzzle_fx=True):
    """Canon de hielo proporcional: anillos de laton + barril de hielo."""
    s = scale
    # Cuerpo trasero de laton/cuero.
    pen.rrect([x, y - 17 * s, x + 52 * s, y + 17 * s], 9 * s, BRASS_D)
    pen.rrect([x + 6 * s, y - 13 * s, x + 30 * s, y + 13 * s], 7 * s, LEATHER)
    for i in range(3):
        rx = x + (34 + i * 13) * s
        pen.rrect([rx, y - 19 * s, rx + 9 * s, y + 19 * s], 4 * s, BRASS)
    # Barril de hielo translucido con facetas.
    pen.poly([(x + 70 * s, y - 15 * s), (x + 128 * s, y - 20 * s),
              (x + 140 * s, y - 8 * s), (x + 140 * s, y + 10 * s),
              (x + 126 * s, y + 20 * s), (x + 70 * s, y + 15 * s)], ICE)
    pen.poly([(x + 70 * s, y - 15 * s), (x + 128 * s, y - 20 * s),
              (x + 104 * s, y), (x + 70 * s, y + 4 * s)],
             (190, 238, 252, 255), outline=None)
    pen.line([(x + 86 * s, y - 14 * s), (x + 92 * s, y + 14 * s)], ICE_D, 3 * s)
    pen.line([(x + 108 * s, y - 17 * s), (x + 112 * s, y + 16 * s)], ICE_D, 3 * s)
    # Boca cristalina.
    pen.ellipse([x + 128 * s, y - 17 * s, x + 146 * s, y + 17 * s], ICE_D)
    pen.ellipse([x + 134 * s, y - 11 * s, x + 146 * s, y + 11 * s],
                (16, 60, 92, 255))
    for dx, dy in [(132, -22), (142, -14), (144, 14), (134, 22)]:
        pen.poly([(x + dx * s, y + dy * s),
                  (x + (dx + 12) * s, y + (dy - 4) * s),
                  (x + (dx + 4) * s, y + (dy + 7) * s)], ICE)
    if muzzle_fx:
        for dx, dy, r in [(162, -14, 5), (176, 2, 7), (164, 16, 4),
                          (190, -8, 4)]:
            pen.poly([(x + (dx - r) * s, y + dy * s),
                      (x + dx * s, y + (dy - r) * s),
                      (x + (dx + r) * s, y + dy * s),
                      (x + dx * s, y + (dy + r) * s)], ICE, outline=None)
    # Asa superior.
    pen.line([(x + 18 * s, y - 17 * s), (x + 26 * s, y - 30 * s),
              (x + 48 * s, y - 30 * s), (x + 54 * s, y - 17 * s)],
             LEATHER_D, 6 * s)


def penguin(pose):
    """pose: ('walk', i) | ('idle',) | ('attack',) -> 320x256 RGBA."""
    im = canvas(320, 256)
    pen = Pen(im)
    floor = 248
    if pose[0] == "walk":
        ph = 2 * math.pi * pose[1] / 12.0
        swing = math.sin(ph)
        bob = -abs(math.cos(ph)) * 2.5
        tilt = math.sin(ph) * 1.5
        f_foot = (176 + 30 * swing, max(0.0, math.cos(ph)) * 13)
        b_foot = (140 - 30 * swing, max(0.0, -math.cos(ph)) * 13)
        flip_f = 0.55 * swing
        flip_b = -0.55 * swing
        scarf_wave = math.sin(ph * 2) * 6
    elif pose[0] == "attack":
        bob, tilt, scarf_wave = 2, 4, 4
        f_foot, b_foot = (192, 0), (128, 0)
        flip_f = flip_b = None
    else:  # idle
        bob, tilt, scarf_wave = 0, 0, 0
        f_foot, b_foot = (172, 0), (142, 0)
        flip_f, flip_b = 0.10, -0.08

    cx = 160 + tilt
    # Aleta trasera + pierna trasera (detras del cuerpo).
    if flip_b is not None:
        flipper(pen, cx - 44, 118 + bob, flip_b - 0.25, 68, front=False)
    leg(pen, cx - 16, 190 + bob, b_foot[0], floor, b_foot[1], front=False)
    foot(pen, b_foot[0], floor, b_foot[1], forward=False)
    snow_tube_back(pen, bob)

    # Cuerpo: abrigo azul + panza blanca.
    pen.ellipse([cx - 58, 74 + bob, cx + 58, 208 + bob], COAT)
    pen.ellipse([cx - 58, 74 + bob, cx + 20, 208 + bob], COAT_D,
                outline=None)
    pen.ellipse([cx - 30, 104 + bob, cx + 52, 206 + bob], WHITE)
    pen.ellipse([cx + 8, 116 + bob, cx + 52, 206 + bob], SHADE,
                outline=None)
    pen.ellipse([cx - 24, 110 + bob, cx + 30, 196 + bob], WHITE,
                outline=None)
    # Parche del abrigo.
    pen.rrect([cx - 52, 128 + bob, cx - 30, 150 + bob], 3,
              (146, 110, 72, 255), outline=LEATHER_D, width=1.6)
    # Correa cruzada + brujula.
    pen.line([(cx - 40, 104 + bob), (cx + 34, 168 + bob)], LEATHER, 10)
    pen.ellipse([cx + 2, 128 + bob, cx + 34, 160 + bob], BRASS)
    pen.ellipse([cx + 8, 134 + bob, cx + 28, 154 + bob],
                (238, 228, 196, 255), outline=BRASS_D, width=1.6)
    pen.line([(cx + 18, 138 + bob), (cx + 24, 148 + bob)], RED, 3)
    pen.line([(cx + 18, 138 + bob), (cx + 12, 146 + bob)], NAVY, 3)
    # Cinturon + bolsa.
    pen.rrect([cx - 46, 170 + bob, cx + 48, 188 + bob], 6, LEATHER)
    pen.rrect([cx + 8, 172 + bob, cx + 30, 186 + bob], 3, BRASS)
    pen.rrect([cx - 44, 182 + bob, cx - 16, 206 + bob], 5, LEATHER_D)
    pen.line([(cx - 44, 192 + bob), (cx - 16, 192 + bob)], BRASS_D, 3)

    # Cabeza: cara blanca, pico naranja, ojo decidido.
    hy = 66 + bob
    pen.ellipse([cx - 42, hy - 40, cx + 46, hy + 42], NAVY)
    pen.ellipse([cx - 16, hy - 30, cx + 44, hy + 38], WHITE, outline=None)
    pen.ellipse([cx + 16, hy - 24, cx + 44, hy + 34], SHADE, outline=None)
    pen.ellipse([cx - 12, hy - 28, cx + 34, hy + 34], WHITE, outline=None)
    # Pico.
    pen.poly([(cx + 30, hy + 2), (cx + 62, hy + 10), (cx + 34, hy + 20)],
             ORANGE)
    pen.line([(cx + 34, hy + 12), (cx + 56, hy + 11)], ORANGE_D, 2.5)
    # Ojo + ceja.
    pen.ellipse([cx + 8, hy - 14, cx + 30, hy + 8], WHITE)
    pen.ellipse([cx + 15, hy - 9, cx + 27, hy + 5], INK, outline=None)
    pen.ellipse([cx + 18, hy - 7, cx + 23, hy - 2],
                (255, 255, 255, 255), outline=None)
    pen.line([(cx + 6, hy - 18), (cx + 30, hy - 13)], NAVY_D, 5)
    # Pluma en la cabeza.
    pen.poly([(cx - 18, hy - 38), (cx - 44, hy - 58), (cx - 30, hy - 34),
              (cx - 8, hy - 30)], (150, 96, 60, 255))
    # Gafas de laton en la frente.
    pen.line([(cx - 40, hy - 26), (cx + 40, hy - 34)], LEATHER_D, 7)
    for gx in (cx - 6, cx + 26):
        pen.ellipse([gx - 15, hy - 52, gx + 15, hy - 22], BRASS)
        pen.ellipse([gx - 10, hy - 47, gx + 10, hy - 27], ICE_D,
                    outline=BRASS_D, width=1.6)
        pen.line([(gx - 6, hy - 44), (gx + 4, hy - 32)],
                 (220, 246, 255, 255), 4)

    # Bufanda roja: cola ondeando + vuelta al cuello.
    tail_y = 96 + bob + scarf_wave
    pen.poly([(cx - 34, 92 + bob), (cx - 92, tail_y - 12),
              (cx - 104, tail_y + 2), (cx - 88, tail_y + 4),
              (cx - 98, tail_y + 16), (cx - 36, 112 + bob)], RED)
    pen.line([(cx - 40, 100 + bob), (cx - 92, tail_y + 2)], RED_D, 4)
    pen.rrect([cx - 40, 92 + bob, cx + 42, 114 + bob], 10, RED)
    pen.line([(cx - 36, 103 + bob), (cx + 38, 103 + bob)], RED_D, 4)
    pen.poly([(cx + 18, 112 + bob), (cx + 36, 112 + bob),
              (cx + 30, 140 + bob), (cx + 14, 134 + bob)], RED_D)

    # Pierna delantera.
    leg(pen, cx + 18, 190 + bob, f_foot[0], floor, f_foot[1], front=True)
    foot(pen, f_foot[0], floor, f_foot[1], forward=True)

    if pose[0] == "attack":
        # Canon en las dos aletas, proporcional al cuerpo.
        ice_cannon(pen, cx + 34, 150 + bob, scale=0.92)
        flipper(pen, cx + 40, 122 + bob, 0.95, 52, front=True)
        flipper(pen, cx - 6, 128 + bob, 1.25, 58, front=False)
    else:
        flipper(pen, cx + 44, 118 + bob, flip_f + 0.22, 74, front=True)

    return finish(im, 320, 256)


def portrait():
    im = canvas(256, 256)
    pen = Pen(im)
    pen.ellipse([8, 8, 248, 248], (18, 34, 54, 255), outline=BRASS, width=7)
    pen.ellipse([22, 22, 234, 234], (24, 48, 72, 255), outline=BRASS_D,
                width=3)
    # Nieve de fondo.
    rng = random.Random(11)
    for _ in range(46):
        x, y = rng.uniform(34, 222), rng.uniform(34, 210)
        r = rng.uniform(1.4, 3.2)
        pen.ellipse([x - r, y - r, x + r, y + r],
                    (200, 232, 248, 200), outline=None)
    cx = 128
    # Cabeza frontal.
    pen.ellipse([cx - 72, 42, cx + 72, 196], NAVY)
    pen.ellipse([cx - 52, 74, cx + 52, 196], WHITE, outline=None)
    pen.ellipse([cx - 52, 74, cx - 6, 150], WHITE, outline=None)
    pen.ellipse([cx + 6, 74, cx + 52, 150], WHITE, outline=None)
    pen.ellipse([cx - 30, 60, cx + 30, 120], NAVY, outline=None)
    # Ojos decididos.
    for ex in (cx - 30, cx + 30):
        pen.ellipse([ex - 15, 104, ex + 15, 134], WHITE)
        pen.ellipse([ex - 7, 110, ex + 7, 128], INK, outline=None)
        pen.ellipse([ex - 3, 112, ex + 2, 118], (255, 255, 255, 255),
                    outline=None)
    pen.line([(cx - 46, 100), (cx - 16, 106)], NAVY_D, 6)
    pen.line([(cx + 46, 100), (cx + 16, 106)], NAVY_D, 6)
    # Pico.
    pen.poly([(cx - 17, 136), (cx + 17, 136), (cx, 160)], ORANGE)
    pen.line([(cx - 12, 143), (cx + 12, 143)], ORANGE_D, 3)
    # Gafas en la frente.
    pen.line([(cx - 68, 66), (cx + 68, 60)], LEATHER_D, 9)
    for gx in (cx - 30, cx + 30):
        pen.ellipse([gx - 24, 34, gx + 24, 82], BRASS)
        pen.ellipse([gx - 17, 41, gx + 17, 75], ICE_D, outline=BRASS_D,
                    width=2)
        pen.line([(gx - 10, 70), (gx + 8, 48)], (220, 246, 255, 255), 6)
    # Pluma.
    pen.poly([(cx - 40, 48), (cx - 78, 22), (cx - 52, 58), (cx - 24, 62)],
             (150, 96, 60, 255))
    # Bufanda.
    pen.rrect([cx - 66, 182, cx + 66, 222], 16, RED)
    pen.line([(cx - 60, 202), (cx + 60, 202)], RED_D, 6)
    pen.poly([(cx + 30, 214), (cx + 56, 214), (cx + 48, 244),
              (cx + 26, 236)], RED_D)
    out = finish(im, 256, 256)
    # Recorte circular del medallon.
    mask = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(mask).ellipse([8, 8, 248, 248], fill=255)
    base = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    base.paste(out, (0, 0), mask)
    d = ImageDraw.Draw(base)
    d.ellipse([8, 8, 248, 248], outline=BRASS, width=7)
    return base


def weapon_hielo():
    im = canvas(192, 192)
    pen = Pen(im)
    ice_cannon(pen, 14, 104, scale=1.12)
    # Copo de nieve.
    cx, cy = 52, 44
    for ang in range(0, 180, 60):
        dx, dy = math.cos(math.radians(ang)) * 17, math.sin(math.radians(ang)) * 17
        pen.line([(cx - dx, cy - dy), (cx + dx, cy + dy)], ICE, 5)
    return finish(im, 192, 192)


def weapon_nieve():
    im = canvas(192, 192)
    pen = Pen(im)
    # Tubo lanzabolas inclinado con tolva de bolas.
    pen.poly([(34, 142), (118, 66), (146, 92), (66, 166)], BRASS_D)
    pen.poly([(44, 132), (118, 66), (132, 80), (60, 146)], LEATHER,
             outline=None)
    pen.ellipse([112, 52, 156, 96], BRASS)
    pen.ellipse([122, 62, 146, 86], (16, 60, 92, 255), outline=BRASS_D)
    for rx, ry in [(62, 122), (84, 102), (104, 84)]:
        pen.line([(rx - 12, ry + 12), (rx + 12, ry - 12)], BRASS, 9)
    # Tolva con bolas de nieve.
    pen.poly([(52, 96), (104, 44), (126, 64), (78, 114)], LEATHER)
    for cx, cy, r in [(76, 62, 17), (98, 48, 18), (112, 66, 15),
                      (88, 80, 15)]:
        pen.ellipse([cx - r, cy - r, cx + r, cy + r], WHITE)
        pen.ellipse([cx - r * 0.45, cy - r * 0.6, cx + r * 0.2, cy],
                    (255, 255, 255, 255), outline=None)
    # Empunadura y gatillo.
    pen.poly([(58, 150), (82, 150), (76, 180), (52, 178)], LEATHER_D)
    pen.line([(92, 146), (104, 160), (94, 168)], BRASS_D, 6)
    # Bola saliendo.
    pen.ellipse([146, 30, 178, 62], WHITE)
    pen.line([(128, 66), (148, 50)], ICE, 5)
    pen.line([(120, 84), (144, 66)], ICE, 4)
    return finish(im, 192, 192)


OUTPUTS = {}


def save_q(im, path):
    OUTPUTS[path] = im


def flush_outputs():
    # Paleta 254 COMPARTIDA + indice 255 transparente, como Sapo/Oveja.
    montage = Image.new("RGB", (960, 768), (255, 0, 255))
    for i, im in enumerate(OUTPUTS.values()):
        thumb = im.copy()
        thumb.thumbnail((320, 256))
        montage.paste(thumb, ((i % 3) * 320, (i // 3) * 154), thumb)
    palette = montage.quantize(colors=254, method=Image.FASTOCTREE)
    pal = palette.getpalette()[:254 * 3] + [255, 0, 255] + [0] * 3
    for path, im in OUTPUTS.items():
        rgb = Image.new("RGB", im.size, (255, 0, 255))
        rgb.paste(im, (0, 0), im)
        q = rgb.quantize(palette=palette)
        alpha = im.getchannel("A").point(lambda a: 255 if a < 128 else 0)
        q.paste(255, (0, 0), alpha)
        q.putpalette(pal)
        q.info["transparency"] = 255
        q.save(path, optimize=True, transparency=255)


def preview(frames):
    """Tarjeta de seleccion + ciclo + armas, como se vera en el juego."""
    W, H = 1280, 920
    im = Image.new("RGBA", (W, H), (14, 24, 40, 255))
    d = ImageDraw.Draw(im)
    for y in range(H):  # cielo nocturno nevado
        t = y / H
        d.line([(0, y), (W, y)],
               fill=(int(14 + 16 * t), int(24 + 22 * t), int(40 + 30 * t), 255))
    rng = random.Random(5)
    for _ in range(220):
        x, y, r = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(1, 3)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(210, 235, 250, 190))
    d.rectangle([0, H - 92, W, H], fill=(196, 220, 238, 255))
    font_big = ImageFont.truetype(
        os.path.join(ROOT, "CluckOrDie/Fonts/PressStart2P-Regular.ttf"), 44)
    font_mid = ImageFont.truetype(
        os.path.join(ROOT, "CluckOrDie/Fonts/PressStart2P-Regular.ttf"), 19)
    font_txt = ImageFont.truetype(
        os.path.join(ROOT, "CluckOrDie/Fonts/VT323-Regular.ttf"), 30)
    d.text((48, 36), "PINGÜINO", font=font_big, fill=(240, 248, 255, 255))
    d.text((50, 96), "EL ERRANTE DEL HIELO · 2 patas · sin mascota",
           font=font_txt, fill=(150, 210, 240, 255))
    # Retrato + tarjeta select.
    card = Image.new("RGBA", (300, 400), (0, 0, 0, 0))
    cd = ImageDraw.Draw(card)
    cd.rounded_rectangle([4, 4, 296, 396], radius=22,
                         fill=(22, 42, 34, 245), outline=(232, 184, 75, 255),
                         width=5)
    por = Image.open(os.path.join(OUT, "portrait_pinguino.png")).convert("RGBA")
    por.thumbnail((190, 190))
    card.alpha_composite(por, ((300 - por.width) // 2, 26))
    cd.text((150, 238), "PINGÜINO", font=font_mid, anchor="mm",
            fill=(245, 240, 220, 255))
    cd.text((150, 282), "Vida 110 · Vel 232", font=font_txt, anchor="mm",
            fill=(190, 205, 220, 255))
    cd.text((150, 318), "Cañón de Hielo", font=font_txt, anchor="mm",
            fill=(150, 210, 240, 255))
    cd.text((150, 356), "🔒 Sobrevive 25:00", font=font_txt, anchor="mm",
            fill=(232, 184, 75, 255))
    im.alpha_composite(card, (48, 150))
    # Idle + ataque grandes con etiquetas P1/P2 (co-op).
    for i, (idx, tag) in enumerate([(12, "P1 · IDLE"), (13, "P2 · ATAQUE")]):
        fr = frames[idx].copy()
        fr = fr.resize((400, 320), Image.LANCZOS)
        x = 390 + i * 430
        im.alpha_composite(fr, (x, 150))
        d.text((x + 200, 492), tag, font=font_mid, anchor="mm",
               fill=(140, 220, 250, 255))
    # Ciclo de caminar 1-12.
    d.text((48, 700), "CAMINAR 1-12 (patas + aletas alternan)",
           font=font_mid, fill=(245, 240, 220, 255))
    for i in range(12):
        fr = frames[i].resize((96, 77), Image.LANCZOS)
        im.alpha_composite(fr, (48 + i * 100, 738))
    # Armas + evoluciones.
    for i, (name, label, evo) in enumerate([
            ("weapon_hielo", "Cañón de Hielo", "→ GLACIAR ERRANTE"),
            ("weapon_nieve", "Lanzabolas de Nieve", "→ VENTISCA DEL CORRAL")]):
        icon = Image.open(os.path.join(OUT, name + ".png")).convert("RGBA")
        icon = icon.resize((118, 118), Image.LANCZOS)
        x = 390 + i * 430
        im.alpha_composite(icon, (x, 532))
        d.text((x + 128, 556), label, font=font_txt,
               fill=(220, 240, 250, 255))
        d.text((x + 128, 592), evo, font=font_txt,
               fill=(150, 210, 240, 255))
    path = os.path.join(ROOT, "previews/pinguino-preview.png")
    im.convert("RGB").save(path, optimize=True)
    return path


def main():
    frames = [penguin(("walk", i)) for i in range(12)]
    frames.append(penguin(("idle",)))
    frames.append(penguin(("attack",)))
    for i, fr in enumerate(frames):
        save_q(fr, os.path.join(OUT, f"pinguino{i + 1}.png"))
    save_q(portrait(), os.path.join(OUT, "portrait_pinguino.png"))
    save_q(weapon_hielo(), os.path.join(OUT, "weapon_hielo.png"))
    save_q(weapon_nieve(), os.path.join(OUT, "weapon_nieve.png"))
    flush_outputs()
    # Auditoria: frames walk distintos, pies en el suelo, sin magenta.
    loaded = [Image.open(os.path.join(OUT, f"pinguino{i}.png")).convert("RGBA")
              for i in range(1, 15)]
    diffs = []
    for i in range(12):
        a, b = loaded[i].tobytes(), loaded[(i + 1) % 12].tobytes()
        diffs.append(sum(1 for j in range(0, len(a), 4)
                         if a[j:j + 4] != b[j:j + 4]) / (320 * 256) * 100)
    boxes = [im.getchannel("A").getbbox() for im in loaded]
    print(f"pinguino: 14 frames + portrait + 2 iconos; "
          f"diff walk min={min(diffs):.2f}% max={max(diffs):.2f}%; "
          f"pies y={[b[3] for b in boxes]}")
    print("preview:", preview(loaded))


if __name__ == "__main__":
    main()
