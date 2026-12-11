#!/bin/bash
# Smoke test de arranque en el simulador de iOS (solo CI).
# Alpha 2 compilaba en verde pero se cerraba al instante en el iPhone de
# William: compilar no basta, hay que ABRIR la app. Este script corre como
# postBuildScript del build de iphoneos, compila una copia para simulador,
# la instala, la lanza con consola y comprueba que sigue viva a los 18 s
# (splash + titulo + partida CARGADA de ~15 s: minuto 7, ~95 enemigos,
# guns, pollitos y tornado). La app imprime lineas CLUCK_PERF cada 2 s
# (fps, peor frame, tiempo de update, entidades) y este script las saca
# aparte para que se vean en el log de CI aunque la consola se recorte.
# Si se cae, imprime la consola y el crash report
# y falla el build a propósito: así el log llega a ci-output/error-log.txt.
if [ "$CLUCK_SMOKE_INNER" = "1" ]; then exit 0; fi
if [ "$PLATFORM_NAME" != "iphoneos" ]; then exit 0; fi
if [ "$CLUCK_SMOKE" = "0" ]; then echo "SMOKE: desactivado"; exit 0; fi

cd "$SRCROOT" || exit 1
echo "===== SMOKE TEST CLUCK OR DIE ====="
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

# 4) Lanzar con consola. Si el proceso sale solo antes de 18 s, es el crash.
bundle = "com.vankonig.cluckordie"
print("SMOKE: lanzando la app...")
started = time.time()
proc = subprocess.Popen(
    ["xcrun", "simctl", "launch", "--console-pty", udid, bundle, "--cluck-smoke"],
    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
crashed = False
console = ""
try:
    console, _ = proc.communicate(timeout=18)
    crashed = True
    print(f"SMOKE: la app SALIO sola a los {time.time()-started:.1f} s (rc {proc.returncode})")
except subprocess.TimeoutExpired:
    proc.kill()
    try:
        console, _ = proc.communicate(timeout=10)
    except Exception:
        console = ""
    print("SMOKE: la app seguia viva a los 18 s")

print("----- CONSOLA DE LA APP -----")
print((console or "(sin salida)")[-5000:])
print("----- FIN CONSOLA -----")
perf = [l for l in (console or "").splitlines() if "CLUCK_PERF" in l or "SMOKE-APP" in l]
print("----- RENDIMIENTO (CLUCK_PERF, simulador: regresion, no el iPhone) -----")
print("\n".join(perf) if perf else "(sin lineas CLUCK_PERF: la partida cargada no llego a medir)")
print("----- FIN RENDIMIENTO -----")
# El workflow no publica build.log en exito: dejar las lineas CLUCK_PERF en
# ci-output/ para que el paso de publicacion las commitee con el IPA.
try:
    os.makedirs("ci-output", exist_ok=True)
    with open("ci-output/cluck-perf.txt", "w") as f:
        f.write("smoke test Alpha 2.2: simulador, partida cargada (regresion, no el iPhone)\n")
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

if crashed:
    log = run(["xcrun", "simctl", "spawn", udid, "log", "show", "--last", "3m",
               "--style", "compact", "--predicate",
               'process == "CluckOrDie" OR eventMessage CONTAINS "CluckOrDie"'],
              timeout=180)
    print("----- LOG DEL SISTEMA (ultimas lineas) -----")
    print("\n".join((log.stdout or "").splitlines()[-70:]))
    print("SMOKE RESULTADO: CRASH EN EL ARRANQUE")
    sys.exit(1)

alive = run(["xcrun", "simctl", "spawn", udid, "launchctl", "list"], timeout=60)
line = [l for l in alive.stdout.splitlines() if bundle in l]
print("SMOKE: launchctl ->", line)
run(["xcrun", "simctl", "terminate", udid, bundle], timeout=60)
if not line:
    print("SMOKE RESULTADO: la app no aparece viva tras el arranque")
    sys.exit(1)
print("SMOKE RESULTADO: OK, la app arranca y sigue viva")
PY
