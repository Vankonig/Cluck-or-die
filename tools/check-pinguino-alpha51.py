#!/usr/bin/env python3
"""Chequeo LOCAL (sin compilar) del Pinguino (Alpha 5.1).

Falla si falta el personaje en un switch, un arma/evolucion/receta,
el combo del recetario, un asset (imageset + base64 identico), o si
aparece mascota/especial para el Pinguino. El smoke de simulador
CLUCK_PINGUINO_ok es la prueba de comportamiento.
"""
import base64
import json
import os
import sys
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
os.chdir(ROOT)
fail = []


def check(cond, msg):
    print(("ok  " if cond else "FALLO ") + msg)
    if not cond:
        fail.append(msg)


swift = {f: open(f"CluckOrDie/{f}").read()
         for f in os.listdir("CluckOrDie") if f.endswith(".swift")}
a4, gs, se, a5, sys51 = (swift["Alpha4.swift"], swift["GameScene.swift"],
                         swift["SoundEngine.swift"], swift["Alpha5.swift"],
                         swift["Systems51.swift"])

for needle in ['"PINGÜINO"', '"El errante del hielo"', '"pinguino"',
               '"portrait_pinguino"', "case .pinguino: return .hielo",
               '"Bufanda roja · -1 daño"', '"Sobrevive 25:00"',
               "normal.time >= 1500", "a4Unlock(.pinguino",
               "[.hielo, .nieve, .plumas, .cacareo, .tornado, .minigun]",
               '"Cañón de Hielo"', '"Lanzabolas de Nieve"',
               '"GLACIAR ERRANTE"', '"VENTISCA DEL CORRAL"',
               "func a4UpdateIceCannon()", "func a4UpdateSnowballs()",
               "shot.pierce", "shot.splash", 'kind: "nieve"',
               "CLUCK_PINGUINO_", "a4P2Character = .pinguino"]:
    check(needle in a4, f"Alpha4 contiene {needle}")
for needle in ["case hielo, nieve", ".lanzahuevos, .hielo: return true",
               '"weapon_hielo"', '"weapon_nieve"', '"pinguino", "chick"',
               "case .hielo: return 340"]:
    check(needle in gs, f"GameScene contiene {needle}")
for needle in ['sounds["hielo"]', 'sounds["nieve"]']:
    check(needle in se, f"SoundEngine contiene {needle}")
for needle in ['"hielo":', '"nieve":', '"ventisca_glacial"',
               'case "ventisca_glacial":']:
    check(needle in sys51, f"Systems51 (recetario/combo) contiene {needle}")
for needle in ["character: .pinguino", '"hielo", "nieve",']:
    check(needle in a5, f"Alpha5 contiene {needle}")
check("CLUCK_PINGUINO_ok" in open("tools/smoke-test.sh").read(),
      "smoke-test exige CLUCK_PINGUINO_ok")
check("special_pinguino" not in a4 and "special_pinguino" not in a5,
      "sin especial del Pinguino")

names = ([f"pinguino{i}" for i in range(1, 15)]
         + ["portrait_pinguino", "weapon_hielo", "weapon_nieve"])
for name in names:
    png = f"CluckOrDie/Assets.xcassets/{name}.imageset/{name}.png"
    contents = f"CluckOrDie/Assets.xcassets/{name}.imageset/Contents.json"
    b64 = f"AssetsBase64/{name}.png.b64"
    final = f"art-alpha51/final/{name}.png"
    ok = all(os.path.exists(p) for p in (png, contents, b64, final))
    if ok:
        lines = open(b64).read().splitlines()
        ok = (lines[0].strip() == png
              and base64.b64decode("".join(lines[1:]))
              == open(png, "rb").read() == open(final, "rb").read()
              and json.load(open(contents))["images"][0]["filename"]
              == f"{name}.png")
        size = Image.open(png).size
        want = (320, 256) if name[-1].isdigit() else \
            (256, 256) if name.startswith("portrait") else (192, 192)
        ok = ok and size == want
    check(ok, f"asset {name} imageset+base64+tamano")

# Animacion: 12 frames de caminar distintos, pies en el suelo.
frames = [Image.open(f"art-alpha51/final/pinguino{i}.png").convert("RGBA")
          for i in range(1, 15)]
diffs = []
for i in range(12):
    a, b = frames[i].tobytes(), frames[(i + 1) % 12].tobytes()
    diffs.append(sum(1 for j in range(0, len(a), 4)
                     if a[j:j + 4] != b[j:j + 4]) / (320 * 256) * 100)
check(min(diffs) > 1.0, f"walk 1-12 distintos (min {min(diffs):.2f}%)")
check(all(im.getchannel("A").getbbox()[3] >= 248 for im in frames),
      "pies en y>=248 en los 14 frames")
check(frames[12].tobytes() != frames[13].tobytes(),
      "idle (13) distinto de ataque (14)")

for f, text in swift.items():
    check(text.count("{") == text.count("}"), f"llaves balanceadas {f}")

# Balance rapido: DPS a un objetivo en rango del roster.
def dps(dmg, cd):
    return dmg / cd


print(f"DPS hielo N1={dps(22, 1.39):.1f} N5={dps(46, 0.95):.1f} "
      f"(+perfora 2-4, frena 1,6 s)")
print(f"DPS nieve N1={dps(13 * 3, 2.4):.1f} repartido "
      f"N5={dps(29 * 7, 1.6):.1f} repartido (salpica)")
check(10 < dps(22, 1.39) < 22, "DPS inicial hielo en rango")

if fail:
    print(f"CHECK PINGUINO: FALLO ({len(fail)})")
    sys.exit(1)
print("CHECK PINGUINO: ok (Pinguino integrado, sin especial ni mascota)")
