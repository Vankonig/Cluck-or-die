#!/usr/bin/env python3
"""Chequeo LOCAL (sin compilar) de Sapo + Oveja + Nutria (Alpha 5.1).
Falla si falta un caso en un switch exhaustivo, un asset, o si el
base64 no coincide con el PNG del imageset."""
import base64, json, os, sys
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
all_swift = "\n".join(swift.values())
a4, gs, se, a5 = (swift["Alpha4.swift"], swift["GameScene.swift"],
                  swift["SoundEngine.swift"], swift["Alpha5.swift"])
sys51 = swift["Systems51.swift"]

check("case pollo, vaca, caballo, caona, cerdo, cabra, perro, sapo, oveja, nutria" in a4,
      "roster 10 personajes")
for needle in ['"SAPO CONCHO"', '"OVEJA ELÉCTRICA"', '"sapo"', '"oveja"',
               '"portrait_sapo"', '"portrait_oveja"', ".lengua", ".chispa",
               '"Derrota 1.800 enemigos"', '"Sobrevive 20:00"',
               "normal.kills >= 1800", "normal.time >= 1200",
               "a4Unlock(.sapo", "a4Unlock(.oveja",
               "case .sapo:", "case .oveja:",
               "func a4UpdateTongue()", "func a4UpdatePuddle()",
               "func a4UpdateSpark()", "func a4UpdateCoil()",
               '"LENGUA INFINITA"', '"PANTANO VIVO"',
               '"TORMENTA DE LANA"', '"NÚCLEO DEL CORRAL"',
               "sapoOvejaOK",
               # Nutria: humanoide 2 patas, agua+lanza, SIN especial.
               '"NUTRIA"', '"Guardiana del río"', '"nutria"',
               '"portrait_nutria"', ".agua", ".lanza",
               '"Cañón de Agua"', '"Lanza de Pesca"',
               '"Derrota 2.700 enemigos"', "normal.kills >= 2700",
               "a4Unlock(.nutria", "case .nutria:",
               "func a4UpdateWaterCannon()", "func a4UpdateSpear()",
               '"RÍO BRAVO"', '"LANZA DEL CAIMÁN"', "CLUCK_NUTRIA_",
               "CharacterID.allCases.count >= 11"]:
    check(needle in a4, f"Alpha4 contiene {needle}")
for needle in ["case lengua, charco, chispa, bobina",
               "case agua, lanza",
               ".agua, .lanza, .nieve: return false",
               '"weapon_lengua"', '"weapon_charco"',
               '"weapon_chispa"', '"weapon_bobina"',
               '"weapon_agua"', '"weapon_lanza"',
               '"sapo", "oveja", "nutria"']:
    check(needle in gs, f"GameScene contiene {needle}")
for needle in ['sounds["lengua"]', 'sounds["charco"]', 'sounds["chispa"]',
               'sounds["bobina"]', 'sounds["agua"]', 'sounds["lanza"]']:
    check(needle in se, f"SoundEngine contiene {needle}")
for needle in ['character: .sapo', 'character: .oveja',
               'character: .nutria', '"agua", "lanza"']:
    check(needle in a5, f"Alpha5 contiene {needle}")
check("companion" not in a4.lower().split("sapo")[0][-200:],
      "sin sistema de mascota nuevo")
for needle in ['"agua":', '"lanza":', '"corriente_guardiana"',
               "CORRIENTE DE LA GUARDIANA"]:
    check(needle in sys51, f"Systems51/recetario contiene {needle}")
a4_clean = "\n".join(l for l in a4.splitlines()
                      if "nospecial-smoke" not in l)
check("special_nutria" not in all_swift and "a4Special" not in a4_clean,
      "Nutria sin ataque especial")

names = ([f"sapo{i}" for i in range(1, 15)]
         + [f"oveja{i}" for i in range(1, 15)]
         + [f"nutria{i}" for i in range(1, 15)]
         + ["portrait_sapo", "portrait_oveja", "portrait_nutria",
            "weapon_lengua", "weapon_charco", "weapon_chispa",
            "weapon_bobina", "weapon_agua", "weapon_lanza"])
for name in names:
    png = f"CluckOrDie/Assets.xcassets/{name}.imageset/{name}.png"
    contents = f"CluckOrDie/Assets.xcassets/{name}.imageset/Contents.json"
    b64 = f"AssetsBase64/{name}.png.b64"
    ok = all(os.path.exists(p) for p in (png, contents, b64))
    if ok:
        lines = open(b64).read().splitlines()
        ok = (lines[0].strip() == png
              and base64.b64decode("".join(lines[1:])) == open(png, "rb").read()
              and json.load(open(contents))["images"][0]["filename"] == f"{name}.png")
        size = Image.open(png).size
        want = (320, 256) if name[-1].isdigit() else \
            (256, 256) if name.startswith("portrait") else (192, 192)
        ok = ok and size == want
    check(ok, f"asset {name} imageset+base64+tamano")

for f, text in swift.items():
    check(text.count("{") == text.count("}"), f"llaves balanceadas {f}")

# Balance rapido: DPS a un objetivo N1/N5 en rango del roster existente.
def dps(dmg, cd):
    return dmg / cd
print(f"DPS lengua N1={dps(16,1.34):.1f} N5={dps(36,0.9):.1f}")
print(f"DPS chispa N1={dps(19,1.2):.1f} N5={dps(43,0.8):.1f}")
print(f"DPS agua/gota N1={dps(13,1.09):.1f} N5={dps(29,0.73):.1f} "
      f"(3-5 gotas en cono, frena y aparta)")
print(f"DPS lanza N1={dps(25,1.78):.1f} N5={dps(57,1.1):.1f} "
      f"(atraviesa fila, tope 4-8)")
check(10 < dps(13, 1.09) < 20 and 10 < dps(25, 1.78) < 22,
      "DPS inicial Nutria en rango")

if fail:
    print(f"CHECK PERSONAJES: FALLO ({len(fail)})")
    sys.exit(1)
print("CHECK PERSONAJES: ok (Sapo + Oveja + Nutria, roster 10)")
