#!/bin/sh
# Chequeo LOCAL Alpha 5.2: alineamiento global, Ver receta en carta y
# pausa, texto corto y ranged minoritario/alcanzable. El smoke de
# simulador (CLUCK_LAYOUT52_ok / CLUCK_RANGED52_ok) prueba bounds reales
# en SE/Dynamic Island/Pro Max; esto es el guardarraíl rápido.
set -eu
cd "$(dirname "$0")/.."
fail=0
need() {
  if ! grep -rqF "$1" CluckOrDie/*.swift; then
    echo "FALLO LAYOUT52: falta '$1'" >&2; fail=1
  fi
}
for needle in \
  "layout52CenteredLabel" "layout52AuditScreen" "layout52FrameInCamera" \
  "sys51CardRecipe" "📖 Ver receta" "📖 Ver recetas" \
  "sys51GuideFocusWeaponRaw" "a52ShouldArm" "a52RangedAliveCap" \
  "a52RetreatSpeed" "rangedReloadPause" "a52-ranged-marker" \
  "CLUCK_LAYOUT52_" "CLUCK_RANGED52_"; do
  need "$needle"
done
# La píldora fija de 232 pt que cortaba CAÑÓN DE MAZORCA no vuelve.
if grep -n "width: 232, height: 40" CluckOrDie/Systems51.swift; then
  echo "FALLO LAYOUT52: receta fija 232" >&2; fail=1
fi
grep -q 'MARKETING_VERSION: "0.5.2"' project.yml || { echo "FALLO: version" >&2; fail=1; }
grep -q 'CURRENT_PROJECT_VERSION: "10"' project.yml || { echo "FALLO: build" >&2; fail=1; }
[ "$fail" -eq 0 ] && echo "LAYOUT52: chequeo local ok"
exit "$fail"
