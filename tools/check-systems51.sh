#!/bin/sh
# Chequeo LOCAL sin compilar (Alpha 5.1 sistemas): evoluciones visuales,
# élites con nombre, legendarias combinadas, diario y recetario visual
# en pausa/cartas/menú Armas. El smoke de simulador CLUCK_SYS51_ok es la
# prueba de comportamiento; esto es el guardarraíl rápido de código.
set -eu
cd "$(dirname "$0")/.."
fail=0
need() {
  if ! grep -rqF "$1" CluckOrDie/*.swift; then
    echo "FALLO SYS51: falta '$1'" >&2; fail=1
  fi
}
# Recetario en los 3 sitios + pestañas + pista en carta.
for needle in \
  "sys51MenuWeapons" "sys51GuidePause" "sys51GuideCards" \
  "sys51GuideUpgrades" "sys51GuideMissions" \
  "sys51CardHintNode" "sys51IngredientHint" \
  "★ EVOLUCIONES" "⚔ COMBOS" "📖 DIARIO" \
  "¡Ya tienes un ingrediente!" "¡LISTO! Sube de nivel" \
  "sys51EvolutionIcon" "sys51StyleProjectile" \
  "sys51-elite-nameplate" "sys51ComboUnlocked" "sys51DiaryKills" \
  "CLUCK_SYS51_"; do
  need "$needle"
done
# 8 combos (incl. Nutria agua+lanza y Pinguino hielo+nieve) y diario amplio, contados en el catálogo.
combos=$(grep -c "Sys51ComboDef(id:" CluckOrDie/Systems51.swift)
diary=$(grep -c "Sys51DiaryDef(id:" CluckOrDie/Systems51.swift)
echo "SYS51: combos=$combos diario=$diary"
[ "$combos" -eq 8 ] || { echo "FALLO SYS51: combos != 8" >&2; fail=1; }
[ "$diary" -ge 20 ] || { echo "FALLO SYS51: diario < 20" >&2; fail=1; }
# Cada arma del enum tiene visual evolucionado en el catálogo.
python3 - <<'PY' || fail=1
import re, sys
game = open("CluckOrDie/GameScene.swift").read()
sys51 = open("CluckOrDie/Systems51.swift").read()
m = re.search(r"enum WeaponID[^{]*\{(.*?)\n\}", game, re.S)
weapons = []
for line in m.group(1).splitlines():
    line = line.strip()
    if line.startswith("case "):
        weapons += [w.strip() for w in line[5:].split(",") if w.strip()]
missing = [w for w in weapons if f'"{w}":' not in sys51]
print(f"SYS51: armas={len(weapons)} sin visual evolucionado={missing}")
sys.exit(1 if missing else 0)
PY
# Sin mascotas/compañeros ni final secreto en lo nuevo.
if grep -n -i -E "companion|mascota|final secreto|secretFinal" \
     CluckOrDie/Systems51.swift | grep -v -E "Sin mascotas|no es mascota"; then
  echo "FALLO SYS51: mascota/final secreto en Systems51" >&2; fail=1
fi
# Llaves balanceadas por archivo tocado (aprox. sin strings).
python3 - <<'PY' || fail=1
import sys
bad = []
for path in ["CluckOrDie/Systems51.swift", "CluckOrDie/GameScene.swift",
             "CluckOrDie/Alpha4.swift", "CluckOrDie/Alpha5.swift",
             "CluckOrDie/MenuAlpha51.swift"]:
    text = open(path).read()
    if text.count("{") != text.count("}"):
        bad.append((path, text.count("{"), text.count("}")))
print("SYS51: llaves", bad or "ok")
sys.exit(1 if bad else 0)
PY
if [ "$fail" -ne 0 ]; then
  echo "CHECK SYS51: FALLO" >&2; exit 1
fi
echo "CHECK SYS51: ok (recetario pausa/cartas/menú, evoluciones, élites, combos, diario)"
