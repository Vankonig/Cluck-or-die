#!/bin/sh
# Chequeo LOCAL sin compilar (Alpha 5.1 vibración suave): daño/cofre/
# evolución vibran ligero, el ajuste on/off de Ajustes apaga TODO
# (impactos y notificaciones) y persiste. El smoke de simulador
# CLUCK_HAPTIC_ok es la prueba de comportamiento.
set -eu
cd "$(dirname "$0")/.."
fail=0
need() {
  if ! grep -rqF "$1" CluckOrDie/*.swift; then
    echo "FALLO HAPTIC: falta '$1'" >&2; fail=1
  fi
}
for needle in \
  'softHaptic("danio", intensity: 0.45)' \
  'softHaptic("cofre", intensity: 0.55)' \
  'softHaptic("evolucion", intensity: 0.65)' \
  'a5ToggleHaptics' \
  'VIBRACIÓN: SÍ' \
  '"cluck.haptics"' \
  'func softHaptic' \
  'func gatedNotify' \
  'CLUCK_HAPTIC_'; do
  need "$needle"
done
# Daño en los 3 caminos: hurtPlayer, contacto P1 y P2 co-op.
danio=$(grep -rc 'softHaptic("danio"' CluckOrDie/*.swift | awk -F: '{s+=$2} END {print s}')
echo "HAPTIC: caminos de daño=$danio"
[ "$danio" -ge 3 ] || { echo "FALLO HAPTIC: daño < 3 caminos" >&2; fail=1; }
# Ninguna notificación háptica sin pasar por el ajuste (salvo la
# definición de gatedNotify en GameScene).
direct=$(grep -rn 'notifyHaptic.notificationOccurred' CluckOrDie/*.swift \
  | grep -v 'notifyHaptic.notificationOccurred(type)' || true)
if [ -n "$direct" ]; then
  echo "$direct" >&2
  echo "FALLO HAPTIC: notificación sin gate on/off" >&2; fail=1
fi
# El gate existe en los 3 generadores.
for gate in 'func throttledHaptic' 'func softHaptic' 'func gatedNotify'; do
  grep -A2 -F "$gate" CluckOrDie/GameScene.swift | grep -q 'hapticsEnabled' \
    || { echo "FALLO HAPTIC: $gate sin gate" >&2; fail=1; }
done
# Versión 0.5.1 build 9 en proyecto y etiquetas.
grep -q 'MARKETING_VERSION: "0.5.1"' project.yml || { echo "FALLO HAPTIC: MARKETING_VERSION" >&2; fail=1; }
grep -q 'CURRENT_PROJECT_VERSION: "9"' project.yml || { echo "FALLO HAPTIC: build" >&2; fail=1; }
if grep -rn 'Alpha 5 · 0.5.0' CluckOrDie/*.swift; then
  echo "FALLO HAPTIC: etiqueta de versión vieja" >&2; fail=1
fi
grep -q 'CLUCK_HAPTIC_ok' tools/smoke-test.sh \
  || { echo "FALLO HAPTIC: smoke no exige CLUCK_HAPTIC_ok" >&2; fail=1; }
grep -q 'bal51_faltan or bal51_fallos' tools/smoke-test.sh \
  || { echo "FALLO HAPTIC: smoke no tumba por BAL51" >&2; fail=1; }
# Trampa de sintaxis (run 24): llave de trailing closure dentro de un
# comentario, p. ej. once("storm", at: 150) // 2:30 {  -> no compila.
if grep -rnE '\)[[:space:]]+//.*\{[[:space:]]*$' CluckOrDie/*.swift; then
  echo "FALLO HAPTIC: llave dentro de comentario (trailing closure)" >&2; fail=1
fi
if [ "$fail" -ne 0 ]; then
  echo "CHECK HAPTIC: FALLO" >&2; exit 1
fi
echo "CHECK HAPTIC: ok (daño/cofre/evolución suaves, ajuste on/off total, 0.5.1 build 9)"
