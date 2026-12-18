#!/usr/bin/env python3
"""
Cluck or Die — modelo de balance Alpha 4 (informe: tools/balance-alpha4.md).

Uso:  python3 tools/balance-alpha4.py [--coop-pol-vaca|coop-area|coop-guns]

Ancla: Alpha 3.1 tal cual esta implementada en GameScene.swift (8120 lineas,
enum Balance) y tools/balance-alpha31.md / balance-model.py. Alpha 4 NO sube
el DPS de pantalla ni devuelve guns fuera de pantalla: slots 4+4 intactos,
escalera de rangos 3.1 intacta, y todo lo nuevo se paga:
  - exclusiva = sidegrade dentro de la banda DPS de las compartidas (no slot extra)
  - especial = cooldown largo, ~3-6 % del DPS total, sin carga por kills
  - evolucion = x1,22-1,38 sobre N5, max 2 por corrida, via cofre de mini-jefe
  - enemigos a distancia REEMPLAZAN mezcla (no se suman al spawn) y no disparan
    desde fuera de pantalla; su proyectil comparte i-frames con el contacto
  - eventos nuevos REEMPLAZAN parte de las oleadas existentes (deuda de spawn)
  - co-op 2P: spawn x1,45 y HP x1,28 (= x1,86 de HP/s que entra) contra un
    DPS combinado efectivo ~x1,78 (solape/sobrekill), no x2,00

Simulacion determinista por pasos de 10 s, misma contabilidad que el modelo
3.1: spawn -> HP de horda -> DPS efectivo -> kills -> maiz -> niveles/cofres.
NO es el juego. Supuestos visibles en SUPUESTOS. Solo stdlib.
"""
import argparse
import math
import sys

SUPUESTOS = dict(
    eficiencia_min=0.40, eficiencia_max=0.68,   # igual que SUPUESTOS_31
    maiz_recogido_base=0.84, pajares_por_min=1.4, hay_xp=2.0,
    foco_jefe=0.52, foco_minijefe=0.62, buffs_dps=1.04,
    # Co-op: el segundo jugador no duplica el DPS util (mismos blancos,
    # areas solapadas, sobrekill, revivir, repartirse la pantalla).
    coop_solape=0.89,          # DPS util = (dps1+dps2) * 0,89  (~x1,78 solo)
    coop_spawn=1.45, coop_hp=1.28, coop_dmg=1.08, coop_vel=1.02,
    coop_xp_req=1.30,          # nivel compartido: curva x1,30, ritmo parecido
    coop_cap=100,              # tope de nodos: 85 solo -> 100 co-op (perf)
    coop_boss_hp=1.80, coop_mini_hp=1.72,
    # Ranged: probabilidad de impacto por proyectil (sin lead, direccion
    # bloqueada 0,25 s antes de disparar, telegrafia 0,5-0,6 s).
    ranged_hit_quieto=0.65, ranged_hit_moviendose=0.045,
    ranged_hit_apretado=0.11,  # moviendose pero encerrado por la horda
    ranged_en_posicion=0.45,   # fraccion de tiradores vivos que puede disparar
)

DT = 10.0
RUN = 600.0
SPAWN = [0.85, 1.30, 1.90, 2.50, 3.15, 3.85, 4.60, 5.35, 5.95, 3.60]  # 3.1

# ---------------------------------------------------------------------------
# PERSONAJES. Presupuesto total parejo: el secreto NO es el mejor, es el de
# techo alto y suelo bajo. dmg = multiplicador global de dano del personaje.
# ---------------------------------------------------------------------------
PERSONAJES = {
    "pollo":   dict(nombre="Pollo",   hp=100, vel=228, radio=18, armadura=0,
                    crit=0.05, iman=95,  dmg=1.00, xp=1.00, iframes=0.60,
                    starter="picotazo", exclusiva="cacareo",
                    especial="Amanecer del Corral", esp_cd=28,
                    esp_dps_horda=13, esp_dps_jefe=2),
    "vaca":    dict(nombre="Vaca",    hp=150, vel=196, radio=23, armadura=2,
                    crit=0.03, iman=85,  dmg=1.00, xp=1.00, iframes=0.60,
                    starter="cabezazo", exclusiva="campana",
                    especial="Mugido Sismico", esp_cd=34,
                    esp_dps_horda=11, esp_dps_jefe=2),
    "caballo": dict(nombre="Caballo", hp=85,  vel=258, radio=19, armadura=0,
                    crit=0.07, iman=105, dmg=1.00, xp=1.00, iframes=0.55,
                    starter="coz", exclusiva="herraduras",
                    especial="Estampida", esp_cd=26,
                    esp_dps_horda=9, esp_dps_jefe=3),
    "caona":   dict(nombre="Caona",   hp=80,  vel=238, radio=16, armadura=0,
                    crit=0.10, iman=110, dmg=0.94, xp=0.85, iframes=0.60,
                    starter="pico_oro", exclusiva="lluvia_dorada",
                    especial="Huevo de Oro", esp_cd=36,
                    esp_dps_horda=16, esp_dps_jefe=3),
}

# ---------------------------------------------------------------------------
# ARMAS: DPS teorico horda/jefe por nivel 1..5.
# Compartidas y exclusivas del Pollo = tablas 3.1 exactas (balance-alpha31.md
# §8). Nuevas = formula desde sus stats (ver balance-alpha4.md §4), con los
# objetivos medios declarados aqui. rango = alcance maximo N5 desde el jugador.
# ---------------------------------------------------------------------------
def _serie(dmg, cd, mult_horda, mult_jefe=1.0):
    h = [d / c * m for d, c, m in zip(dmg, cd, mult_horda)]
    j = [d / c * mult_jefe for d, c in zip(dmg, cd)]
    return h, j

ARMAS = {}
def _arma(nombre, horda, jefe, rango, tipo):
    ARMAS[nombre] = dict(horda=horda, jefe=jefe, rango=rango, tipo=tipo)

# Compartidas (8): tablas 3.1 sin tocar.
_arma("huevos",      [17, 43, 121, 230, 334], [9, 12, 34, 48, 70],    330, "compartida")
_arma("plumas",      [27, 39, 83, 122, 240],  [11, 16, 23, 33, 49],   240, "compartida")
_arma("pollitos",    [9, 28, 41, 94, 146],    [8, 25, 37, 84, 131],   267, "compartida")
_arma("tornado",     [36, 50, 134, 179, 246], [4, 5, 14, 19, 26],     225, "compartida")
_arma("escopeta",    [18, 33, 57, 97, 158],   [19, 34, 59, 99, 162],  160, "compartida")
_arma("rifle",       [30, 64, 93, 153, 226],  [30, 44, 64, 93, 137],  465, "compartida")
_arma("minigun",     [21, 33, 51, 76, 117],   [22, 35, 53, 78, 121],  272, "compartida")
_arma("lanzahuevos", [37, 51, 72, 206, 293],  [8, 11, 16, 45, 64],    400, "compartida")
# Exclusivas Pollo (existentes 3.1; cacareo sale del pool compartido).
_arma("picotazo",    [17, 24, 68, 97, 208],   [17, 24, 34, 48, 69],   114, "excl-pollo")
_arma("cacareo",     [17, 27, 39, 58, 86],    [3, 4, 6, 10, 14],      178, "excl-pollo")
# Exclusivas nuevas: sidegrades en la misma banda (horda N5 86-244, jefe 22-86).
_h, _j = _serie([20, 27, 36, 47, 60], [1.05, .98, .92, .86, .78],
                [1.0, 1.4, 1.9, 2.4, 3.0])            # arco: objetivos medios
_arma("cabezazo", _h, _j, 118, "excl-vaca")
_h, _j = _serie([14, 19, 25, 33, 43], [2.60, 2.45, 2.30, 2.15, 1.95],
                [4.8] * 5)                             # pulso: 4,8 objetivos
_arma("campana", _h, _j, 168, "excl-vaca")
_h, _j = _serie([16, 22, 29, 38, 50], [.85, .80, .75, .70, .64],
                [1.10, 1.32, 1.87, 2.31, 2.86], 1.10)  # x1,10 si viene corriendo
_arma("coz", _h, _j, 122, "excl-caballo")
_h = [d * n * 2 * 1.25 / c for d, n, c in
      zip([13, 18, 24, 32, 42], [2, 2, 3, 3, 4], [2.20, 2.05, 1.90, 1.75, 1.58])]
_j = [d * min(n, 2) * 1.2 / c for d, n, c in
      zip([13, 18, 24, 32, 42], [2, 2, 3, 3, 4], [2.20, 2.05, 1.90, 1.75, 1.58])]
_arma("herraduras", _h, _j, 255, "excl-caballo")
_h, _j = _serie([9, 12, 16, 21, 28], [.58, .55, .52, .49, .45],
                [1.16, 1.16, 2.32, 2.32, 3.48], 1.15)  # crit extra + splash
_arma("pico_oro", _h, _j, 112, "excl-caona")
_h = [d * n * 1.45 / c for d, n, c in
      zip([26, 35, 47, 62, 82], [1, 2, 2, 3, 3], [2.80, 2.65, 2.50, 2.35, 2.15])]
_j = [d * n * 0.65 / c for d, n, c in
      zip([26, 35, 47, 62, 82], [1, 2, 2, 3, 3], [2.80, 2.65, 2.50, 2.35, 2.15])]
_arma("lluvia_dorada", _h, _j, 340, "excl-caona")  # adquiere solo en pantalla

# Evoluciones: multiplicador sobre N5 (horda, jefe) y rango maximo evolucionado.
# Techo duro: ninguna pasa de x1,38 ni rompe la escalera de rangos 3.1.
EVOLUCIONES = {
    "picotazo": (1.30, 1.28, 125), "cacareo": (1.25, 1.30, 195),
    "cabezazo": (1.28, 1.30, 130), "campana": (1.30, 1.35, 185),
    "coz": (1.28, 1.30, 135), "herraduras": (1.30, 1.28, 275),
    "pico_oro": (1.32, 1.34, 122), "lluvia_dorada": (1.30, 1.32, 350),
    "huevos": (1.28, 1.30, 350), "plumas": (1.30, 1.30, 260),
    "pollitos": (1.28, 1.28, 285), "tornado": (1.30, 1.35, 245),
    "escopeta": (1.32, 1.30, 175), "rifle": (1.30, 1.32, 480),
    "minigun": (1.30, 1.30, 295), "lanzahuevos": (1.28, 1.35, 420),
}
RANGO_TECHO = {"escopeta": 180, "minigun": 300, "rifle": 485,
               "lanzahuevos": 425, "huevos": 355}   # auditoria anti-offscreen

# Builds sensatas por personaje (orden de elecciones; p: = pasiva).
BUILDS = {
    "pollo": ["minigun", "huevos", "minigun", "p:suerte", "huevos", "picotazo",
              "lanzahuevos", "minigun", "p:iman", "huevos", "lanzahuevos",
              "p:suerte", "minigun", "picotazo", "p:patas", "huevos",
              "lanzahuevos", "minigun", "p:suerte", "huevos", "lanzahuevos",
              "picotazo", "p:corazon", "lanzahuevos", "p:iman", "picotazo",
              "p:patas", "p:corazon", "p:suerte", "p:iman", "p:patas"],
    "vaca": ["escopeta", "campana", "escopeta", "p:cascara", "cabezazo",
             "huevos", "escopeta", "p:cascara", "campana", "huevos",
             "cabezazo", "escopeta", "p:cascara", "huevos", "campana",
             "cabezazo", "escopeta", "huevos", "p:corazon", "campana",
             "cabezazo", "p:suerte", "huevos", "campana", "cabezazo",
             "p:corazon", "p:cascara", "p:suerte", "p:corazon", "p:cascara"],
    "caballo": ["minigun", "herraduras", "minigun", "p:patas", "coz",
                "plumas", "minigun", "herraduras", "p:patas", "plumas",
                "coz", "minigun", "herraduras", "plumas", "p:patas", "coz",
                "minigun", "herraduras", "plumas", "p:suerte", "coz",
                "herraduras", "plumas", "p:iman", "coz", "p:patas",
                "p:suerte", "p:iman", "p:patas", "p:suerte"],
    "caona": ["rifle", "lluvia_dorada", "rifle", "p:suerte", "pico_oro",
              "huevos", "rifle", "lluvia_dorada", "p:suerte", "huevos",
              "pico_oro", "rifle", "lluvia_dorada", "huevos", "p:iman",
              "pico_oro", "rifle", "lluvia_dorada", "huevos", "p:suerte",
              "pico_oro", "lluvia_dorada", "huevos", "p:corazon", "pico_oro",
              "p:suerte", "p:iman", "p:corazon", "p:suerte", "p:iman"],
}
# Arma que cada build evoluciona (cofre 2 si ya es N5+pasiva>=3; si no, cofre 3).
EVO_DE_BUILD = {"pollo": "huevos", "vaca": "escopeta",
                "caballo": "minigun", "caona": "rifle"}
EVO_PASIVA = {"huevos": "suerte", "escopeta": "cascara",
              "minigun": "patas", "rifle": "suerte"}  # exige N3, no se consume

# ---------------------------------------------------------------------------
# ENEMIGOS. Base 3.1 + 2 ranged que REEMPLAZAN mezcla desde el minuto 2.
# mapache x1,30 = HP efectivo medio por la placa frontal (como en 3.1).
# ---------------------------------------------------------------------------
ENEMIGOS = {
    "rata":     dict(hp=15,  dmg=7,  xp=1, vel=108, radio=15),
    "zorro":    dict(hp=38,  dmg=13, xp=2, vel=160, radio=20),
    "murcielago": dict(hp=22, dmg=10, xp=2, vel=184, radio=17),
    "mapache":  dict(hp=122 * 1.30, dmg=19, xp=3, vel=82, radio=26),
    "honda":    dict(hp=27,  dmg=6,  xp=2, vel=138, radio=16),   # zorro con honda
    "escupidor": dict(hp=36, dmg=9, xp=3, vel=118, radio=18),   # mapache escupidor
}
RANGED_SHARE = [0, 0, .06, .08, .10, .11, .12, .13, .14, .14]  # por minuto
RANGED_CAP = [0, 0, 3, 3, 4, 4, 5, 5, 5, 5]                    # vivos, solo

def mezcla(m):
    if m == 0: base = dict(rata=.72, zorro=.28)
    elif m == 1: base = dict(rata=.52, zorro=.28, murcielago=.20)
    elif m <= 3: base = dict(rata=.44, zorro=.25, murcielago=.20, mapache=.11)
    elif m <= 6: base = dict(rata=.38, zorro=.26, murcielago=.22, mapache=.14)
    else: base = dict(rata=.34, zorro=.27, murcielago=.23, mapache=.16)
    r = RANGED_SHARE[min(m, 9)]
    if r:
        # Sale de rata+murcielago a prorrata; el tanque no se diluye.
        pool = base.get("rata", 0) + base.get("murcielago", 0)
        for k in ("rata", "murcielago"):
            if k in base:
                base[k] -= r * base[k] / pool
        base["honda"] = r * 0.65
        base["escupidor"] = r * 0.35
    return base

def hp_mult(m):   return 1 + m * 0.26 + max(0.0, m - 6) * 0.40     # 3.1
def dmg_mult(m):  return 1 + m * 0.09                              # contacto 3.1
def ranged_dmg_mult(m): return 1 + m * 0.07                        # proyectil: menos

def medias(m):
    mz = mezcla(min(m, 9))
    hp = sum(p * ENEMIGOS[k]["hp"] for k, p in mz.items()) * hp_mult(min(m, 9))
    xp = sum(p * ENEMIGOS[k]["xp"] for k, p in mz.items())
    if m >= 3:   # elites 0,9 % x5 HP / x5 XP (3.1)
        hp *= 1 + 0.009 * 4
        xp *= 1 + 0.009 * 4
    return hp, xp

# Eventos Alpha 4: los de 3.1 con escolta ranged + intro ensenada a la 1:30.
# Cada evento genera DEUDA: el spawn normal se pausa por el 70 % de su tamano.
EVENTOS = [  # (segundo, [(kind, n)], nombre)
    (90,  [("honda", 5)], "Primeros tiradores (intro)"),
    (120, [("murcielago", 14), ("honda", 4)], "Nube de murcielagos + honda"),
    (150, [("zorro", 16)], "Estampida de zorros"),
    (390, [("zorro", 18), ("honda", 4)], "Estampida + escolta honda"),
    (420, [("murcielago", 20), ("escupidor", 6)], "Nube + escupidores"),
]
MINIJEFES = [(195, "Zorro Alfa", 1900, 22), (340, "Mapache Blindado", 4300, 30),
             (455, "Murcielago Mayor", 6400, 26)]
CHEF_HP, CHEF_DMG = 13800, 30

def xp_req(nivel, coop=False):
    k = max(0, nivel - 1)
    base = int(6.0 + 4.8 * k + 0.29 * k * k)     # curva 3.1
    return int(base * SUPUESTOS["coop_xp_req"]) if coop else base

class Build:
    def __init__(self, personaje):
        self.p = PERSONAJES[personaje]
        self.clave = personaje
        self.armas = {self.p["starter"]: 1}
        self.pasivas = {}
        self.orden = list(BUILDS[personaje])
        self.evolucionada = None
        self.elecciones = 0

    def elegir(self):
        self.elecciones += 1
        while self.orden:
            carta = self.orden.pop(0)
            if carta.startswith("p:"):
                pas = carta[2:]
                if self.pasivas.get(pas, 0) >= 5: continue
                if pas not in self.pasivas and len(self.pasivas) >= 4: continue
                self.pasivas[pas] = self.pasivas.get(pas, 0) + 1
                return carta
            if self.armas.get(carta, 0) >= 5: continue
            if carta not in self.armas and len(self.armas) >= 4: continue
            self.armas[carta] = self.armas.get(carta, 0) + 1
            return carta
        return None

    def crit_mult(self):
        crit = min(0.40, self.p["crit"] + 0.06 * self.pasivas.get("suerte", 0))
        return 1 + crit    # critico x2, tope de crit 40 % (auditoria §9)

    def dps(self, modo):
        total = 0.0
        for nombre, nivel in self.armas.items():
            d = ARMAS[nombre][modo][nivel - 1]
            if self.evolucionada == nombre:
                d *= EVOLUCIONES[nombre][0 if modo == "horda" else 1]
            total += d
        total = total * self.crit_mult() * SUPUESTOS["buffs_dps"] * self.p["dmg"]
        # El especial escala con el nivel (40 % a N1 -> 100 % a N20) y arranca
        # en cooldown: no es DPS plano gratis en el minuto 0.
        nivel_ref = 1 + sum(self.armas.values()) + sum(self.pasivas.values())
        escala = min(1.0, 0.40 + 0.03 * nivel_ref)
        total += self.p["esp_dps_horda" if modo == "horda" else "esp_dps_jefe"] * escala
        return total

    def max_hp(self):
        return self.p["hp"] + self.pasivas.get("corazon", 0) * 18

    def armadura(self):
        return min(8.0, self.p["armadura"] + self.pasivas.get("cascara", 0) * 1.5)

    def resumen(self):
        a = " ".join(f"{k[:4]}{v}{'*' if self.evolucionada == k else ''}"
                     for k, v in self.armas.items())
        p = " ".join(f"{k[:4]}{v}" for k, v in self.pasivas.items())
        return f"{a} | {p}"

def eficiencia(vivos):
    s = SUPUESTOS
    return s["eficiencia_min"] + (s["eficiencia_max"] - s["eficiencia_min"]) \
        * min(1.0, vivos / 40.0)

def simular(personajes, coop=False):
    """personajes: lista de claves (1 solo, 2 co-op). Nivel/XP compartidos."""
    builds = [Build(p) for p in personajes]
    cap = SUPUESTOS["coop_cap"] if coop else 85
    vivos = hp_horda = 0.0
    nivel, xp, kills, cofres, bloqueados, deuda = 1, 0.0, 0.0, 0, 0.0, 0.0
    eventos = {t: ev for t, ev, _ in EVENTOS}
    minis = {t: (nom, hp * (SUPUESTOS["coop_mini_hp"] if coop else 1), 18 + i * 6)
             for i, (t, nom, hp, _d) in enumerate(MINIJEFES)}
    mini_activo, minis_muertos, fotos, por_minuto = None, [], {}, []
    acum = dict(spawn=0.0, hp_entra=0.0, dano=0.0, kills=0.0, xp=0.0, vivos_max=0.0)
    t = 0.0
    while t < RUN:
        m = min(int(t // 60), 9)
        hp_medio, xp_medio = medias(m)
        if coop:
            hp_medio *= SUPUESTOS["coop_hp"]
        rate = SPAWN[m] * (SUPUESTOS["coop_spawn"] if coop else 1.0)
        if 270 <= t < 330:
            rate *= 1.40                       # evento Luna 4:30-5:30 (3.1)
        if t >= 510:
            rate = 2.8 * (1.35 if coop else 1.0)   # con El Chef en pie
        nuevos = rate * DT
        for tt in list(eventos):
            if t <= tt < t + DT:
                for kind, n in eventos.pop(tt):
                    n = round(n * 1.5) if coop else n
                    entra = min(n, max(0.0, cap - vivos))
                    hp_ev = entra * ENEMIGOS[kind]["hp"] * hp_mult(m) \
                        * (SUPUESTOS["coop_hp"] if coop else 1.0)
                    vivos += entra; hp_horda += hp_ev; bloqueados += n - entra
                    acum["spawn"] += entra; acum["hp_entra"] += hp_ev
                    deuda += 0.70 * entra      # el evento NO es HP gratis
        if deuda > 0:
            pago = min(deuda, nuevos)
            deuda -= pago; nuevos -= pago
        entra = min(nuevos, max(0.0, cap - vivos))
        bloqueados += nuevos - entra
        vivos += entra; hp_horda += entra * hp_medio
        acum["spawn"] += entra; acum["hp_entra"] += entra * hp_medio
        acum["vivos_max"] = max(acum["vivos_max"], vivos)

        for tt in list(minis):
            if t <= tt < t + DT and mini_activo is None:
                nom, hp, xpv = minis.pop(tt)
                mini_activo = [nom, float(hp), xpv, tt]
        dps_horda = sum(b.dps("horda") for b in builds)
        if coop:
            dps_horda *= SUPUESTOS["coop_solape"]
        dano = dps_horda * eficiencia(vivos) * DT
        if mini_activo:
            dps_jefe = sum(b.dps("jefe") for b in builds)
            if coop:
                dps_jefe *= SUPUESTOS["coop_solape"]
            al_mini = min(mini_activo[1],
                          dps_jefe * SUPUESTOS["foco_minijefe"] * DT)
            mini_activo[1] -= al_mini
            dano = max(0.0, dano - al_mini * 1.6)
            if mini_activo[1] <= 0:
                minis_muertos.append((mini_activo[0], mini_activo[3], t + DT))
                xp += mini_activo[2]; cofres += 1
                for b in builds:
                    # Cofre: evolucion si el arma de la build ya es N5
                    # (max 1 evolucion por jugador en esta simulacion; el
                    #  tope de diseno es 2, la 2a tras el cofre de 7:35).
                    evo = EVO_DE_BUILD[b.clave]
                    if (b.evolucionada is None and b.armas.get(evo, 0) >= 5
                            and b.pasivas.get(EVO_PASIVA[evo], 0) >= 3):
                        b.evolucionada = evo
                    else:
                        b.elegir()
                mini_activo = None
        dano_util = min(dano, hp_horda)
        hp_por_bicho = hp_horda / vivos if vivos > 0 else hp_medio
        muertos = dano_util / hp_por_bicho if hp_por_bicho else 0.0
        vivos -= muertos; hp_horda -= dano_util; kills += muertos
        acum["kills"] += muertos; acum["dano"] += dano
        recogido = min(0.95, SUPUESTOS["maiz_recogido_base"]
                       + 0.035 * max(b.pasivas.get("iman", 0) for b in builds))
        ganado = muertos * xp_medio * recogido \
            * sum(b.p["xp"] for b in builds) / len(builds)
        ganado += SUPUESTOS["pajares_por_min"] * DT / 60 * SUPUESTOS["hay_xp"]
        xp += ganado; acum["xp"] += ganado
        while xp >= xp_req(nivel, coop):
            xp -= xp_req(nivel, coop); nivel += 1
            for b in builds:
                b.elegir()
        t += DT
        if int(t) % 60 == 0:
            por_minuto.append(dict(
                min=int(t // 60), nivel=nivel, vivos=vivos,
                vivos_max=acum["vivos_max"], spawn=acum["spawn"],
                kills=acum["kills"], hp_entra_s=acum["hp_entra"] / 60,
                dps=acum["dano"] / 60, xp=acum["xp"],
                build=" + ".join(b.resumen() for b in builds)))
            acum = dict(spawn=0.0, hp_entra=0.0, dano=0.0, kills=0.0, xp=0.0,
                        vivos_max=vivos)
        for marca in (195, 340, 455, 510):
            if marca not in fotos and t >= marca:
                dps_j = sum(b.dps("jefe") for b in builds)
                dps_h = sum(b.dps("horda") for b in builds)
                if coop:
                    dps_j *= SUPUESTOS["coop_solape"]
                    dps_h *= SUPUESTOS["coop_solape"]
                fotos[marca] = dict(nivel=nivel, dps_jefe=dps_j,
                                    dps_horda=dps_h * eficiencia(max(vivos, 25)),
                                    build=" + ".join(b.resumen() for b in builds))
    return dict(builds=builds, nivel=nivel, kills=kills, cofres=cofres,
                bloqueados=bloqueados, por_minuto=por_minuto, fotos=fotos,
                minis=minis_muertos, mini_vivo=mini_activo, coop=coop)

def mmss(s):
    return f"{int(s)//60}:{int(s)%60:02d}"

def tabla(r, titulo):
    print(f"\n=== {titulo} ===")
    print(" min niv  spawn kills  vivos(max)  HP entra/s  DPS ef.  ratio  XP/min  build")
    for f in r["por_minuto"]:
        ratio = f["dps"] / f["hp_entra_s"] if f["hp_entra_s"] else 0
        print(f"  {f['min']-1}-{f['min']}  {f['nivel']:3d}  {f['spawn']:5.0f} {f['kills']:5.0f}"
              f"   {f['vivos']:4.0f} ({f['vivos_max']:3.0f})    {f['hp_entra_s']:7.0f}"
              f"   {f['dps']:6.0f}   {ratio:4.2f}  {f['xp']:5.0f}  {f['build']}")
    print(f"  TOTAL: nivel {r['nivel']} · kills {r['kills']:.0f} · cofres {r['cofres']}"
          f" · spawn bloqueado por tope {r['bloqueados']:.0f}")
    for nom, t0, t1 in r["minis"]:
        print(f"  mini-jefe {nom}: entra {mmss(t0)}, cae ~{mmss(t1)} ({t1-t0:.0f} s)")
    if r["mini_vivo"]:
        print(f"  !! mini-jefe sin matar: {r['mini_vivo'][0]}")

def jefes(r, titulo):
    coop = r["coop"]
    print(f"\n-- Jefes {titulo} (DPS al llegar, foco incluido)")
    for t, nom, hp, dmg in MINIJEFES:
        hp_s = hp * (SUPUESTOS["coop_mini_hp"] if coop else 1)
        f = r["fotos"].get(t, {})
        dps = f.get("dps_jefe", 0) * SUPUESTOS["foco_minijefe"]
        print(f"   {mmss(t)} {nom:18s} HP {hp_s:6.0f} · nivel ~{f.get('nivel')}"
              f" · DPS al jefe {dps:5.0f} -> {hp_s/dps if dps else 0:4.0f} s")
    hp_s = CHEF_HP * (SUPUESTOS["coop_boss_hp"] if coop else 1)
    f = r["fotos"].get(510, {})
    dps = f.get("dps_jefe", 0) * SUPUESTOS["foco_jefe"]
    print(f"   8:30 El Chef            HP {hp_s:6.0f} · nivel ~{f.get('nivel')}"
          f" · DPS al jefe {dps:5.0f} -> {hp_s/dps if dps else 0:4.0f} s de pelea")

def presion():
    print("\n=== PRESION: contacto rodeado + ranged (por personaje, minuto 7) ===")
    print(" Rodeado = peor atacante (mapache) x factor de atacantes, i-frames")
    print(" propios, armadura con tope 8 y minimo 25 % del bruto. Ranged =")
    print(" tiradores al tope, 45 % en posicion, CD medio 3,8 s, token 0,85/s.")
    for clave, p in PERSONAJES.items():
        b = Build(clave)
        for _ in range(14):
            b.elegir()
        peor = ENEMIGOS["mapache"]["dmg"] * dmg_mult(7)
        factor = min(1.75, 1 + 0.18 * 6)          # 7 atacantes
        golpe = max(0.25 * peor * factor, peor * factor - b.armadura())
        dps_contacto = golpe / p["iframes"]
        # Ranged minuto 7: tope 6, mezcla honda/escupidor 65/35.
        tiros_s = min(0.85, RANGED_CAP[7] * SUPUESTOS["ranged_en_posicion"] / 3.8)
        dmg_tiro = (0.65 * ENEMIGOS["honda"]["dmg"]
                    + 0.35 * ENEMIGOS["escupidor"]["dmg"]) * ranged_dmg_mult(7)
        for etiqueta, prob in (("moviendose", SUPUESTOS["ranged_hit_moviendose"]),
                               ("apretado", SUPUESTOS["ranged_hit_apretado"]),
                               ("quieto", SUPUESTOS["ranged_hit_quieto"])):
            if etiqueta == "moviendose":
                hits = tiros_s * 60 * prob
                print(f" {p['nombre']:8s} HP {b.max_hp():3.0f} vel {p['vel']} arm {b.armadura():.1f}"
                      f" · rodeado {golpe:.0f} cada {p['iframes']} s = {dps_contacto:.0f} DPS"
                      f" -> muere en ~{b.max_hp()/dps_contacto:.1f} s quieto rodeado")
            print(f"          ranged {etiqueta:11s}: {tiros_s*60:.0f} tiros/min,"
                  f" {tiros_s*60*prob:.1f} impactos/min x {dmg_tiro:.0f}"
                  f" = {tiros_s*60*prob*dmg_tiro:.0f} de dano/min si los ignoras")

def auditoria():
    print("\n=== AUDITORIA DE TOPES (asserts) ===")
    fallos = []
    for nombre, a in ARMAS.items():
        techo = RANGO_TECHO.get(nombre, 485)
        if a["rango"] > techo:
            fallos.append(f"{nombre} rango {a['rango']} > techo {techo}")
        if nombre in EVOLUCIONES:
            mh, mj, rango_evo = EVOLUCIONES[nombre]
            if max(mh, mj) > 1.38:
                fallos.append(f"{nombre} evolucion x{max(mh, mj)} > x1,38")
            if rango_evo > techo:
                fallos.append(f"{nombre} evolucion rango {rango_evo} > {techo}")
            if rango_evo > a["rango"] * 1.12 + 5:
                fallos.append(f"{nombre} evolucion alarga el rango >12 %")
    # Banda de exclusivas N5 vs compartidas N5 (sidegrade, no slot gratis).
    comp_h = sorted(ARMAS[n]["horda"][4] for n in ARMAS
                    if ARMAS[n]["tipo"] == "compartida")
    for n, a in ARMAS.items():
        if a["tipo"].startswith("excl") and a["horda"][4] > comp_h[-1]:
            fallos.append(f"{n} horda N5 {a['horda'][4]:.0f} > mejor compartida {comp_h[-1]}")
    # Especial: ni el mejor pasa del 7 % del DPS de horda de una build hecha.
    for clave, p in PERSONAJES.items():
        b = Build(clave)
        for _ in range(20):
            b.elegir()
        share = p["esp_dps_horda"] / b.dps("horda")
        print(f" especial {p['nombre']:8s} {p['especial']:22s} CD {p['esp_cd']} s"
              f" · {share*100:.1f} % del DPS de horda de build hecha")
        if share > 0.07:
            fallos.append(f"especial {clave} = {share*100:.0f} % del DPS")
    print(" rangos N5 (pt, % ancho 390 / % alto 844; borde lateral = 195 pt):")
    for n, a in sorted(ARMAS.items(), key=lambda kv: kv[1]["rango"]):
        print(f"   {n:14s} {a['tipo']:11s} rango {a['rango']:3d}"
              f" ({a['rango']/3.9:3.0f} % ancho, {a['rango']/8.44:3.0f} % alto)"
              f" · DPS N5 horda {a['horda'][4]:5.0f} jefe {a['jefe'][4]:5.0f}"
              f" · evo x{EVOLUCIONES[n][0]:.2f}/x{EVOLUCIONES[n][1]:.2f}"
              f" rango {EVOLUCIONES[n][2]}")
    if fallos:
        print(" FALLOS:")
        for f in fallos:
            print("  !!", f)
        return 1
    print(" OK: ningun rango rompe su techo, ninguna evolucion pasa de x1,38,")
    print("     ninguna exclusiva supera a la mejor compartida, especiales <=7 %.")
    return 0

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--coop", default="pollo+vaca",
                    choices=["pollo+vaca", "vaca+caballo", "caona+pollo",
                             "caballo+caona"])
    args = ap.parse_args()
    print("Cluck or Die — Alpha 4: 4 personajes, exclusivas sidegrade, especiales")
    print("con cooldown, evoluciones con techo, ranged que reemplaza mezcla y")
    print("co-op x1,45 spawn / x1,28 HP. Ancla: Alpha 3.1 sin tocar.")
    print("SUPUESTOS:", ", ".join(f"{k}={v}" for k, v in SUPUESTOS.items()))

    print("\n=== HP QUE ENTRA POR MINUTO (teorico, sin tope de vivos) ===")
    print(" min  spawn/s  HP medio  HP/s entra  HP/min   mezcla ranged  tope ranged")
    for m in range(10):
        hp_medio, _ = medias(m)
        rate = SPAWN[m] * (1.20 if m == 4 else 1.0)   # min 4-5: Luna 4:30-5:30, media
        print(f"  {m}-{m+1}   {rate:5.2f}    {hp_medio:6.0f}    {rate*hp_medio:6.0f}"
              f"     {rate*hp_medio*60:6.0f}      {RANGED_SHARE[m]*100:4.0f} %"
              f"          {RANGED_CAP[m]}")

    corridas = {}
    for clave in PERSONAJES:
        r = simular([clave])
        corridas[clave] = r
        tabla(r, f"SOLO {PERSONAJES[clave]['nombre']}")
        jefes(r, PERSONAJES[clave]["nombre"])

    pareja = args.coop.split("+")
    r_coop = simular(pareja, coop=True)
    tabla(r_coop, f"CO-OP {' + '.join(PERSONAJES[p]['nombre'] for p in pareja)}"
                  " (spawn x1,45, HP x1,28, cap 100)")
    jefes(r_coop, "co-op")

    print("\n=== RESUMEN COMPARADO ===")
    print(" corrida              nivel kills bloqueados DPS horda 8:30 DPS jefe 8:30 Chef(s)")
    for clave, r in list(corridas.items()) + [("coop", r_coop)]:
        f = r["fotos"].get(510, {})
        hp_chef = CHEF_HP * (SUPUESTOS["coop_boss_hp"] if r["coop"] else 1)
        dps_j = f.get("dps_jefe", 0) * SUPUESTOS["foco_jefe"]
        nombre = "CO-OP " + "+".join(pareja) if clave == "coop" \
            else PERSONAJES[clave]["nombre"]
        print(f" {nombre:20s} {r['nivel']:4d}  {r['kills']:5.0f}    {r['bloqueados']:6.0f}"
              f"        {f.get('dps_horda',0):6.0f}        {dps_j:6.0f}"
              f"     {hp_chef/dps_j if dps_j else 0:5.0f}   minis {len(r['minis'])}/3")

    presion()
    return auditoria()

if __name__ == "__main__":
    sys.exit(main())
