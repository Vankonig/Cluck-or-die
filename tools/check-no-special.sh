#!/bin/sh
# Chequeo LOCAL sin compilar: falla si vuelve el ataque especial del
# jugador (botón, carga, especiales por personaje, misiones/logros/
# tienda/stats o sonidos). El smoke de simulador (CLUCK_NOSPECIAL_ok)
# es la prueba de comportamiento; esto es el guardarraíl de código.
# Permitido: migración de saves viejos y su smoke (líneas marcadas
# nospecial-smoke) y los especiales ENEMIGOS telegrafiados
# (commonSpecial, specialMaxActive, token, placa, salto, picado).
set -eu
cd "$(dirname "$0")/.."
fail=0

hits=$(grep -rn -E "a4P1Special|a4P2Special|a4Special|a4UseSpecial|specialName|a5RunSpecials|a5PrevSpecial|\"specials\"|special_(pollo|vaca|caballo|caona|cerdo|cabra|perro|sapo|oveja|nutria|pinguino)|Usa [0-9]+ especiales|ESPECIAL|botón ★ se carga|LLUVIA DE HUEVOS|EMBESTIDA SÍSMICA|RAÍCES DE LA CEIBA|LLUVIA DE MANZANAS|CABEZAZO SÍSMICO|ESTAMPIDA DE OVEJAS|CANTO DEL CHARCO|DESCARGA TOTAL" \
  CluckOrDie/*.swift README.md | grep -v 'nospecial-smoke' || true)
if [ -n "$hits" ]; then
  echo "$hits" >&2
  echo "FALLO NOSPECIAL: ataque especial del jugador de vuelta en código" >&2
  fail=1
fi

# El marcador de comportamiento tiene que seguir existiendo y exigido.
for needle in "CLUCK_NOSPECIAL_" "a5MigrateLegacySpecials"; do
  if ! grep -rqF "$needle" CluckOrDie/*.swift; then
    echo "FALLO NOSPECIAL: falta '$needle' en el juego" >&2
    fail=1
  fi
done
if ! grep -qF "CLUCK_NOSPECIAL_ok" tools/smoke-test.sh; then
  echo "FALLO NOSPECIAL: smoke-test.sh ya no exige CLUCK_NOSPECIAL_ok" >&2
  fail=1
fi

if [ "$fail" -ne 0 ]; then
  echo "CHECK NOSPECIAL: FALLO" >&2
  exit 1
fi
echo "CHECK NOSPECIAL: ok (sin botón/carga/especiales del jugador; enemigos intactos)"
