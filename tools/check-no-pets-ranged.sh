#!/bin/sh
# Chequeo LOCAL sin compilar: falla si vuelve una mascota/compañero de
# gameplay o si el ranged vuelve a ser variante aleatoria/tardía.
# El smoke de simulador (CLUCK_NOPET_ok / CLUCK_RANGED_ok) es la prueba
# de comportamiento; esto es el guardarraíl rápido de código fuente.
set -eu
cd "$(dirname "$0")/.."
fail=0

# 1) Ningún sistema de pet/compañero en código de juego.
#    Permitido: migración de claves viejas (a5MigrateLegacyPets) y el
#    portrait/lore de Kukú en la carta de Caona (kuku-portrait-lore).
pet_hits=$(grep -rn -E "a5Companion|a4Kuku|a4UpdateKuku|BuildCompanions|UpdateCompanions|companionCorn|CompanionCorn" CluckOrDie/*.swift \
  | grep -v 'forKey: "cluck.companionCorn"' || true)
if [ -n "$pet_hits" ]; then
  echo "$pet_hits" >&2
  echo "FALLO NOPET: sistema de mascota/compañero en código" >&2
  fail=1
fi
# Kukú solo puede aparecer como portrait/lore o en la migración de saves.
kuku_hits=$(grep -rn -i "kuku" CluckOrDie/*.swift \
  | grep -v -E "kuku-portrait-lore|kukuPortrait|contains\(\"kuku\"\)|cluck\.kukuLevel" || true)
if [ -n "$kuku_hits" ]; then
  echo "FALLO NOPET: Kukú fuera de portrait/migración:" >&2
  echo "$kuku_hits" >&2
  fail=1
fi

# 2) Ranged determinista por arma: asignación sin azar ni minuto, y
#    cada armado con su arma (zorro rifle, rata honda, mapache bomba,
#    Chef/Carnicero cuchillo, cuervo escupitajo, sombra rayo).
for needle in \
  "case .rat: a4ArmEnemy(enemy, weapon: .slingshot)" \
  "case .fox: a4ArmEnemy(enemy, weapon: .rifle)" \
  "case .raccoon: a4ArmEnemy(enemy, weapon: .bomb)" \
  "case .chef: a4ArmEnemy(enemy, weapon: .cleaver)" \
  "a4ArmEnemy(crow, weapon: .crowSpit)" \
  "a4ArmEnemy(enemy, weapon: .shadowBolt)" \
  "a4ArmEnemy(enemy, weapon: .cleaver)" \
  "CLUCK_NOPET_" \
  "CLUCK_RANGED_"; do
  if ! grep -rqF "$needle" CluckOrDie/*.swift; then
    echo "FALLO RANGED: falta '$needle'" >&2
    fail=1
  fi
done
# La asignación vieja (chance por minuto) no puede volver.
if grep -rn -E "chanceByKind|minute >= [0-9] \? 0\." CluckOrDie/Alpha4.swift; then
  echo "FALLO RANGED: asignación ranged aleatoria/tardía de vuelta" >&2
  fail=1
fi
# El smoke no puede forzar el flag: tiene que nacer armado del spawn.
forced_hits=$(grep -rn -E "\.ranged = true" CluckOrDie/*.swift \
  | grep -v -E ":[[:space:]]*//" || true)
if [ -n "$forced_hits" ]; then
  echo "$forced_hits" >&2
  echo "FALLO RANGED: alguien fuerza ranged=true (¿smoke enmascarando?)" >&2
  fail=1
fi

if [ "$fail" -ne 0 ]; then
  echo "CHECK NOPET/RANGED: FALLO" >&2
  exit 1
fi
echo "CHECK NOPET/RANGED: ok (sin mascotas de gameplay; armados deterministas)"
