#!/bin/bash
# Smoke test de arranque en el simulador de iOS (solo CI).
# Alpha 2 compilaba en verde pero se cerraba al instante en el iPhone de
# William: compilar no basta, hay que ABRIR la app. Este script corre como
# postBuildScript del build de iphoneos, compila una copia para simulador,
# la instala, la lanza con consola y comprueba que sigue viva a los 90 s.
# Alpha 3.1: ejercicios A31 (menu/intro/selector, rangos cerca si y
# lejos no en las 4 guns + punto ciego + bala que muere en la tabla,
# especiales/topes/placa/manada, reroll, flechas y configuracion Luna)
# ANTES de medir, y el build FALLA si falta un marcador ok o hay FALLO.
# Fase A legacy normal, fase B LUNA DE SANGRE al tope de 85 (peor caso),
# mismas 2+12 s por fase: el timeout de 90 s no se mueve.
# Alpha 3: arranque rapido (0,3 s de splash) y medicion A/B en la MISMA
# corrida -- fase A legacy (sin atlas, capas/numeros de 2.2, niebla 6,
# chunks +-2) y fase B alpha3, 2 s de calentamiento + 12 s medidos cada
# una, build 4+4 al maximo, horda al tope de 85 con maiz pre-sembrado y
# Mapache Blindado enojado dentro de la ventana en AMBAS fases; antes de
# medir, cada fase ejercita mini-jefe+adds+muerte+cofre+cartas con slots
# llenos (lineas SMOKE-APP). 28 s de app + el
# arranque en frio del simulador NO cupieron en 45 (run 12: la fase B se
# corto en t=6,1 sin resumen), asi que el timeout es 90; la compilacion domina el CI,
# asi que medir de verdad sale casi gratis. La app imprime CLUCK_PERF por
# ventana de 2 s (p50/p95/peor/slow, tiempos por seccion, nodos recursivos,
# estado), CLUCK_PERF_RESUMEN por fase, CLUCK_ATLAS y CLUCK_SAFE, y este
# script las saca
# aparte para que se vean en el log de CI aunque la consola se recorte.
# Si se cae, imprime la consola y el crash report
# y falla el build a propósito: así el log llega a ci-output/error-log.txt.
if [ "$CLUCK_SMOKE_INNER" = "1" ]; then exit 0; fi
if [ "$PLATFORM_NAME" != "iphoneos" ]; then exit 0; fi
if [ "$CLUCK_SMOKE" = "0" ]; then echo "SMOKE: desactivado"; exit 0; fi

cd "$SRCROOT" || exit 1
echo "===== SMOKE TEST CLUCK OR DIE ====="
# Sin ataque especial del jugador: guardarraíl de código antes de compilar.
sh tools/check-no-special.sh || exit 1
xcodebuild -version | head -2

python3 - <<'PY'
import json, os, subprocess, sys, time, glob

def run(cmd, timeout=600):
    return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)

# 1) Elegir un iPhone de simulador disponible (runtime mas nuevo primero).
out = run(["xcrun", "simctl", "list", "devices", "available", "-j"])
try:
    devices = json.loads(out.stdout)["devices"]
except Exception:
    print("SMOKE FALLO: simctl no devolvio dispositivos")
    print(out.stdout[-1500:], out.stderr[-1500:])
    sys.exit(1)
candidates = []
for runtime, devs in devices.items():
    if "iOS" not in runtime:
        continue
    for d in devs:
        if d.get("isAvailable") and "iPhone" in d.get("name", ""):
            candidates.append((runtime, d["name"], d["udid"]))
if not candidates:
    print("SMOKE FALLO: no hay simulador de iPhone disponible en el runner")
    print(run(["xcrun", "simctl", "list", "runtimes"]).stdout[-2000:])
    sys.exit(1)
candidates.sort(reverse=True)
runtime, name, udid = candidates[0]
print(f"SMOKE: simulador {name} ({runtime}) {udid}")

# 2) Compilar para simulador (Release, como el IPA). CLUCK_SMOKE_INNER evita
#    que este build vuelva a disparar el smoke test.
print("SMOKE: compilando para simulador...")
build = run([
    "xcodebuild", "-project", "CluckOrDie.xcodeproj", "-scheme", "CluckOrDie",
    "-configuration", "Release", "-destination", f"id={udid}",
    "-derivedDataPath", "build-sim",
    "CLUCK_SMOKE_INNER=1", "CODE_SIGNING_ALLOWED=YES",
    "CODE_SIGNING_REQUIRED=NO", "CODE_SIGN_IDENTITY=-", "DEVELOPMENT_TEAM=",
    "build",
], timeout=1200)
if build.returncode != 0:
    print("SMOKE FALLO: el build de simulador no compilo")
    print((build.stdout + build.stderr)[-6000:])
    sys.exit(1)
app = "build-sim/Build/Products/Release-iphonesimulator/CluckOrDie.app"
if not os.path.isdir(app):
    found = glob.glob("build-sim/Build/Products/*/*.app")
    print("SMOKE: apps encontradas", found)
    if not found:
        sys.exit(1)
    app = found[0]
print("SMOKE: app", app)

# 3) Arrancar el simulador e instalar.
run(["xcrun", "simctl", "boot", udid], timeout=180)
boot = run(["xcrun", "simctl", "bootstatus", udid, "-b"], timeout=420)
print("SMOKE: bootstatus rc", boot.returncode)
inst = run(["xcrun", "simctl", "install", udid, app], timeout=300)
if inst.returncode != 0:
    print("SMOKE FALLO: no se pudo instalar")
    print(inst.stdout[-2000:], inst.stderr[-2000:])
    sys.exit(1)

# 4) Lanzar con consola. Si el proceso sale solo antes de 90 s, es el crash.
bundle = "com.vankonig.cluckordie"
print("SMOKE: lanzando la app...")
started = time.time()
proc = subprocess.Popen(
    ["xcrun", "simctl", "launch", "--console-pty", udid, bundle, "--cluck-smoke"],
    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
crashed = False
console = ""
try:
    console, _ = proc.communicate(timeout=90)
    crashed = True
    print(f"SMOKE: la app SALIO sola a los {time.time()-started:.1f} s (rc {proc.returncode})")
except subprocess.TimeoutExpired:
    proc.kill()
    try:
        console, _ = proc.communicate(timeout=10)
    except Exception:
        console = ""
    print("SMOKE: la app seguia viva a los 90 s")

print("----- CONSOLA DE LA APP -----")
print((console or "(sin salida)")[-5000:])
print("----- FIN CONSOLA -----")
perf = [l for l in (console or "").splitlines()
        if any(k in l for k in ("CLUCK_PERF", "CLUCK_ATLAS", "CLUCK_SAFE", "SMOKE-APP", "CLUCK_A4", "CLUCK_A5", "CLUCK_NOPET", "CLUCK_RANGED", "CLUCK_LEVELS", "CLUCK_NOSPECIAL", "CLUCK_SYS51", "CLUCK_NUTRIA", "CLUCK_PINGUINO", "CLUCK_BAL51", "CLUCK_HAPTIC", "CLUCK_LAYOUT52", "CLUCK_RANGED52"))]
perf.insert(0, f"simulador: {name} ({runtime})")
# Avisos que no tumban el build pero hay que ver en el informe: atlas caido
# a texturas sueltas, reloj bajo la isla, o una fase que no llego a medir.
for aviso, marca in (("ATLAS NO OK", "CLUCK_ATLAS ok"),
                     ("SIN RESUMEN A", "CLUCK_PERF_RESUMEN fase=A"),
                     ("SIN RESUMEN B", "CLUCK_PERF_RESUMEN fase=B")):
    if not any(marca in l for l in perf):
        perf.append(f"SMOKE AVISO: {aviso} (falta '{marca}')")
if any("CLUCK_SAFE" in l and "FALLO" in l for l in perf):
    perf.append("SMOKE AVISO: CLUCK_SAFE FALLO (la pill del reloj pisa el safe area)")
# Alpha 3.1: estos SI tumban el build. Un sistema nuevo que deja de
# ejercitarse en silencio, o un rango que vuelve a mentir, no sale en IPA.
a31_faltan = [m for m in ("A31 menu ok", "A31 rangos ok", "A31 especiales ok",
                          "A31 reroll ok", "A31 flechas ok", "A31 luna ok")
              if not any(m in l for l in perf)]
a31_fallos = [l for l in perf if "A31" in l and "FALLO" in l]
a4_faltan = [] if any("CLUCK_A4_ok" in l for l in perf) else ["CLUCK_A4_ok"]
a4_fallos = [l for l in perf if "CLUCK_A4" in l and "FALLO" in l]
a5_faltan = [] if any("CLUCK_A5_ok" in l for l in perf) else ["CLUCK_A5_ok"]
a5_fallos = [l for l in perf if "CLUCK_A5" in l and "FALLO" in l]
# Sin mascotas/compañeros y armados que disparan de verdad (minuto 0,
# sin forzar flags en el smoke): si falta el ok o aparece FALLO, no sale.
nopet_faltan = [] if any("CLUCK_NOPET_ok" in l for l in perf) else ["CLUCK_NOPET_ok"]
nopet_fallos = [l for l in perf if "CLUCK_NOPET" in l and "FALLO" in l]
ranged_faltan = [] if any("CLUCK_RANGED_ok" in l for l in perf) else ["CLUCK_RANGED_ok"]
ranged_fallos = [l for l in perf if "CLUCK_RANGED" in l and "FALLO" in l]
# Niveles 1-7: cadena de desbloqueo, entorno/colision, jefes con fases.
levels_faltan = [] if any("CLUCK_LEVELS_ok" in l for l in perf) else ["CLUCK_LEVELS_ok"]
levels_fallos = [l for l in perf if "CLUCK_LEVELS" in l and "FALLO" in l]
# Sin ataque especial del jugador (boton/carga/misiones/tienda/stats/save).
nospecial_faltan = [] if any("CLUCK_NOSPECIAL_ok" in l for l in perf) else ["CLUCK_NOSPECIAL_ok"]
nospecial_fallos = [l for l in perf if "CLUCK_NOSPECIAL" in l and "FALLO" in l]
# Sistemas 5.1: evoluciones visuales, elites con nombre, combos, diario/recetario.
sys51_faltan = [] if any("CLUCK_SYS51_ok" in l for l in perf) else ["CLUCK_SYS51_ok"]
sys51_fallos = [l for l in perf if "CLUCK_SYS51" in l and "FALLO" in l]
# Nutria (Alpha 5.1): canon de agua + lanza pegan, evolucion y roster 10.
nutria_faltan = [] if any("CLUCK_NUTRIA_ok" in l for l in perf) else ["CLUCK_NUTRIA_ok"]
nutria_fallos = [l for l in perf if "CLUCK_NUTRIA" in l and "FALLO" in l]
# Pinguino (Alpha 5.1): hielo perfora/frena, nieve salpica, evo y co-op P2.
pinguino_faltan = [] if any("CLUCK_PINGUINO_ok" in l for l in perf) else ["CLUCK_PINGUINO_ok"]
pinguino_fallos = [l for l in perf if "CLUCK_PINGUINO" in l and "FALLO" in l]
# Balance 5.1: partidas 30 min, evento 5/15/25, mini 10/20, final 30.
bal51_faltan = [] if any("CLUCK_BAL51_ok" in l for l in perf) else ["CLUCK_BAL51_ok"]
bal51_fallos = [l for l in perf if "CLUCK_BAL51" in l and "FALLO" in l]
# Vibracion suave 5.1: danio/cofre/evolucion + ajuste on/off.
haptic_faltan = [] if any("CLUCK_HAPTIC_ok" in l for l in perf) else ["CLUCK_HAPTIC_ok"]
haptic_fallos = [l for l in perf if "CLUCK_HAPTIC" in l and "FALLO" in l]
# Layout 5.2: bounds SE/Isla/Max, Ver receta carta+pausa, ranged justo.
layout52_faltan = [] if any("CLUCK_LAYOUT52_ok" in l for l in perf) else ["CLUCK_LAYOUT52_ok"]
layout52_fallos = [l for l in perf if "CLUCK_LAYOUT52" in l and "FALLO" in l]
ranged52_faltan = [] if any("CLUCK_RANGED52_ok" in l for l in perf) else ["CLUCK_RANGED52_ok"]
ranged52_fallos = [l for l in perf if "CLUCK_RANGED52" in l and "FALLO" in l]
for m in a4_faltan:
    perf.append(f"SMOKE FALLO A4: falta el marcador '{m}'")
for l in a4_fallos:
    perf.append(f"SMOKE FALLO A4: {l}")
for m in a5_faltan:
    perf.append(f"SMOKE FALLO A5: falta el marcador '{m}'")
for l in a5_fallos:
    perf.append(f"SMOKE FALLO A5: {l}")
for m in nopet_faltan:
    perf.append(f"SMOKE FALLO NOPET: falta el marcador '{m}'")
for l in nopet_fallos:
    perf.append(f"SMOKE FALLO NOPET: {l}")
for m in ranged_faltan:
    perf.append(f"SMOKE FALLO RANGED: falta el marcador '{m}'")
for l in ranged_fallos:
    perf.append(f"SMOKE FALLO RANGED: {l}")
for m in levels_faltan:
    perf.append(f"SMOKE FALLO LEVELS: falta el marcador '{m}'")
for l in levels_fallos:
    perf.append(f"SMOKE FALLO LEVELS: {l}")
for m in nospecial_faltan:
    perf.append(f"SMOKE FALLO NOSPECIAL: falta el marcador '{m}'")
for l in nospecial_fallos:
    perf.append(f"SMOKE FALLO NOSPECIAL: {l}")
for m in sys51_faltan:
    perf.append(f"SMOKE FALLO SYS51: falta el marcador '{m}'")
for l in sys51_fallos:
    perf.append(f"SMOKE FALLO SYS51: {l}")
for m in nutria_faltan:
    perf.append(f"SMOKE FALLO NUTRIA: falta el marcador '{m}'")
for l in nutria_fallos:
    perf.append(f"SMOKE FALLO NUTRIA: {l}")
for m in pinguino_faltan:
    perf.append(f"SMOKE FALLO PINGUINO: falta el marcador '{m}'")
for l in pinguino_fallos:
    perf.append(f"SMOKE FALLO PINGUINO: {l}")
for m in bal51_faltan:
    perf.append(f"SMOKE FALLO BAL51: falta el marcador '{m}'")
for l in bal51_fallos:
    perf.append(f"SMOKE FALLO BAL51: {l}")
for m in haptic_faltan:
    perf.append(f"SMOKE FALLO HAPTIC: falta el marcador '{m}'")
for l in haptic_fallos:
    perf.append(f"SMOKE FALLO HAPTIC: {l}")
for m in layout52_faltan:
    perf.append(f"SMOKE FALLO LAYOUT52: falta el marcador '{m}'")
for l in layout52_fallos:
    perf.append(f"SMOKE FALLO LAYOUT52: {l}")
for m in ranged52_faltan:
    perf.append(f"SMOKE FALLO RANGED52: falta el marcador '{m}'")
for l in ranged52_fallos:
    perf.append(f"SMOKE FALLO RANGED52: {l}")
for m in a31_faltan:
    perf.append(f"SMOKE FALLO A31: falta el marcador '{m}'")
for l in a31_fallos:
    perf.append(f"SMOKE FALLO A31: {l}")
print("----- RENDIMIENTO (CLUCK_PERF, simulador: regresion, no el iPhone) -----")
print("\n".join(perf) if perf else "(sin lineas CLUCK_PERF: la partida cargada no llego a medir)")
print("----- FIN RENDIMIENTO -----")
# El workflow no publica build.log en exito: dejar las lineas CLUCK_PERF en
# ci-output/ para que el paso de publicacion las commitee con el IPA.
try:
    os.makedirs("ci-output", exist_ok=True)
    with open("ci-output/cluck-perf.txt", "w") as f:
        f.write("smoke test Alpha 4: simulador, A legacy normal vs B LUNA DE SANGRE al tope (peor caso; no es un A/B limpio de rendimiento) (regresion relativa, no el iPhone; la CPU no conmutable va en ambas fases, el A/B subestima la mejora)\n")
        f.write("\n".join(perf) if perf else "(sin lineas CLUCK_PERF)")
        f.write("\n")
except Exception as e:
    print("SMOKE: no se pudo escribir ci-output/cluck-perf.txt:", e)

# 5) Crash reports recientes y log del sistema si se cayo.
reports = sorted(
    glob.glob(os.path.expanduser("~/Library/Logs/DiagnosticReports/CluckOrDie*")),
    key=os.path.getmtime, reverse=True)
recent = [r for r in reports if time.time() - os.path.getmtime(r) < 900]
if recent:
    crashed = True
    for r in recent[:2]:
        print(f"----- CRASH REPORT {r} -----")
        try:
            text = open(r, errors="replace").read()
            print(text[:9000])
        except Exception as e:
            print("no se pudo leer:", e)
        print("----- FIN CRASH REPORT -----")

if a31_faltan or a31_fallos or a4_faltan or a4_fallos or a5_faltan or a5_fallos or nopet_faltan or nopet_fallos or ranged_faltan or ranged_fallos or levels_faltan or levels_fallos or sys51_faltan or sys51_fallos or nospecial_faltan or nospecial_fallos or nutria_faltan or nutria_fallos or pinguino_faltan or pinguino_fallos or bal51_faltan or bal51_fallos or haptic_faltan or haptic_fallos or layout52_faltan or layout52_fallos or ranged52_faltan or ranged52_fallos:
    print("SMOKE RESULTADO: FALLO ALPHA 5.2 (marcadores, ver arriba)")
    sys.exit(1)

if crashed:
    log = run(["xcrun", "simctl", "spawn", udid, "log", "show", "--last", "3m",
               "--style", "compact", "--predicate",
               'process == "CluckOrDie" OR eventMessage CONTAINS "CluckOrDie"'],
              timeout=180)
    print("----- LOG DEL SISTEMA (ultimas lineas) -----")
    print("\n".join((log.stdout or "").splitlines()[-70:]))
    print("SMOKE RESULTADO: CRASH EN EL ARRANQUE")
    sys.exit(1)

# launchctl puede colgarse en el runner (run 34: timeout 60 s con todos
# los marcadores OK). Reintentar una vez; si sigue colgado, la app ya
# demostro estar viva a los 90 s y con marcadores completos.
line = []
for intento in range(2):
    try:
        alive = run(["xcrun", "simctl", "spawn", udid, "launchctl", "list"], timeout=45)
        line = [l for l in alive.stdout.splitlines() if bundle in l]
        break
    except subprocess.TimeoutExpired:
        print(f"SMOKE AVISO: launchctl timeout intento {intento + 1}")
        line = ["(launchctl timeout; viva a los 90 s)"]
print("SMOKE: launchctl ->", line)
try:
    run(["xcrun", "simctl", "terminate", udid, bundle], timeout=45)
except subprocess.TimeoutExpired:
    print("SMOKE AVISO: terminate timeout")
if not line:
    print("SMOKE RESULTADO: la app no aparece viva tras el arranque")
    sys.exit(1)
print("SMOKE RESULTADO: OK, la app arranca y sigue viva")
PY
