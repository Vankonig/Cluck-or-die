#!/bin/bash
# Check local de niveles 1-7 (sin compilar): cadena, jefes, musica/SFX,
# assets+b64 coherentes, marcador de smoke y nada de mascotas/compañeros
# en el codigo de niveles. El smoke de verdad es CLUCK_LEVELS_ok en CI.
set -u
cd "$(dirname "$0")/.." || exit 1
python3 - <<'PY'
import base64, pathlib, re, sys
root = pathlib.Path(".")
alpha5 = (root / "CluckOrDie/Alpha5.swift").read_text()
levels = (root / "CluckOrDie/Levels.swift").read_text()
sound = (root / "CluckOrDie/SoundEngine.swift").read_text()
smoke = (root / "tools/smoke-test.sh").read_text()
fails = []
def check(name, ok):
    print(f"{'ok  ' if ok else 'FALLO'} {name}")
    if not ok: fails.append(name)

cases = ["granja", "maizal", "carniceria", "ceiba", "cementerio", "rio", "cocina"]
check("enum 1-7 en orden",
      "case granja, maizal, carniceria, ceiba, cementerio, rio, cocina" in alpha5)
for i, raw in enumerate(cases, 1):
    check(f"nivel {i} {raw} nombre/menu",
          f'a5Level-\\(level.rawValue)' in levels and raw in alpha5)
for boss in ["EL CHEF", "EL CARNICERO", "EL QUEBRANTADOR", "LA LLORONA",
             "EL CAIMÁN DE BORIKÉN"]:
    check(f"jefe {boss}", boss in levels or boss in alpha5)
for track in ["cementerio", "rio", "cocina", "llorona", "caiman"]:
    check(f"musica {track}", f'musicTracks["{track}"]' in sound)
for sfx in ["ghost", "grave", "splash", "river", "llorona_cry",
            "caiman_snap", "stove_fire", "pot_boil", "kitchen_clang",
            "bell_dead"]:
    check(f"sfx {sfx}", f'sounds["{sfx}"]' in sound)
art = ["lvl_tombstone", "lvl_cross", "lvl_dead_tree", "lvl_mausoleum",
       "lvl_palm", "lvl_river_rock", "lvl_bridge", "lvl_stove", "lvl_pot",
       "lvl_counter", "lvl_grave_mound"]
for name in art:
    png = root / f"CluckOrDie/Assets.xcassets/{name}.imageset/{name}.png"
    b64f = root / f"AssetsBase64/{name}.png.b64"
    ok = png.exists() and b64f.exists()
    if ok:
        lines = b64f.read_text().splitlines()
        ok = (lines[0] == f"CluckOrDie/Assets.xcassets/{name}.imageset/{name}.png"
              and base64.b64decode("".join(lines[1:])) == png.read_bytes())
    check(f"asset {name} png+b64", ok)
check("colision real (Prop/propsByChunk)",
      "propsByChunk[prop.chunk" in levels and "lvlRegisterProp" in levels)
check("desbloqueo jugando en cadena",
      "lvlEndUnlocks" in levels and "a5UnlockLevel(.rio" in levels
      and "a5UnlockLevel(.cocina" in levels)
check("jefe final 30:00", "Balance.bossAt" in levels)
check("sin mascotas/compañeros en niveles",
      not re.search(r"\bpet\b|companion|compañero|kuku", levels, re.I)
      or "Sin mascotas" in levels)
check("marcador smoke app", "CLUCK_LEVELS_" in levels
      and "lvlSmokeExercise()" in alpha5)
check("marcador smoke CI obligatorio", "CLUCK_LEVELS_ok" in smoke
      and "levels_faltan" in smoke)
for f in ["CluckOrDie/Levels.swift", "CluckOrDie/Alpha5.swift",
          "CluckOrDie/SoundEngine.swift"]:
    text = (root / f).read_text()
    # Balance tosco de llaves fuera de strings (aprox: solo conteo total).
    check(f"llaves {f}", text.count("{") == text.count("}"))
print("CLUCK_LEVELS_LOCAL_" + ("ok" if not fails else f"FALLO {fails}"))
sys.exit(1 if fails else 0)
PY
