#!/usr/bin/env python3
"""
Cluck or Die — modelo de balance. Por defecto Alpha 3.1: Alpha 3 (0.3.0)
recalibrado con el dato humano (William: "sigue muy facil") vs Alpha 3.1
normal vs modo Luna de Sangre cruel. Informe: tools/balance-alpha31.md.

Uso:  python3 balance-model.py [--build mixta|guns|area] [--legacy]
      --legacy = el informe viejo Alpha 2.2 vs Alpha 3, intacto.

Simulacion determinista por pasos de 10 s de una corrida de 10 min:
  spawn (tabla + eventos + tope) -> HP de horda -> DPS efectivo de la build
  -> kills -> maiz recogido -> niveles/cofres -> mas DPS.  Y, aparte, el
  dano de contacto (quieto rodeado / moviendose), mini-jefes y El Chef.

NO es el juego: es contabilidad de HP/XP/DPS. Todo lo que el codigo no dice
(cuantos enemigos pilla una explosion, cuanto maiz se recoge, que fraccion
del DPS teorico aterriza de verdad) esta en SUPUESTOS, visible y editable.
Los numeros "antes" estan extraidos de CluckOrDie/GameScene.swift (Alpha 2.2);
las lineas se citan en balance-alpha3.md. Sin dependencias: solo stdlib.
"""
import argparse
import math
import sys

# --------------------------------------------------------------------------
# SUPUESTOS (lo que el codigo NO fija; cambiar aqui y re-correr)
# --------------------------------------------------------------------------
SUPUESTOS = dict(
    # Fraccion del DPS teorico de horda que aterriza: viajes de proyectil,
    # overkill, objetivos fuera de rango, armas pegando a pajares, cadencias
    # que se gastan sin blanco bueno. Sube con la densidad (mas bichos =
    # menos disparos al aire) entre estos dos extremos.
    eficiencia_min=0.34,          # pantalla casi vacia
    eficiencia_max=0.52,          # horda densa (40+ vivos)
    # Objetivos medios que pilla cada area cuando hay horda:
    huevos_por_explosion=2.4,     # radio 76-118 pt, rebota al mas cercano
    granada_objetivos=3.2,        # radio 105-170 pt sobre el grupo cercano
    cacareo_objetivos=7.0,        # todo lo que hay a 138-248 pt del pollo
    tornado_objetivos=3.0,        # por tornado, en su orbita de 90-240 pt
    pluma_impactos=1.7,           # por pluma y trayecto (ida y vuelta cortan)
    escopeta_acierto=0.78,        # fraccion de perdigones que dan a alguien
    rifle_penetracion_util=0.65,  # cada pierce extra da el 65 % de las veces
    # Maiz: un jugador que se mueve bien pasa por casi todo; el iman ayuda.
    maiz_recogido_base=0.80,      # +0.035 por nivel de Iman, tope 0.95
    maiz_quieto=0.22,             # quieto: solo lo que cae dentro del iman
    # Pajares rotos por minuto jugando en movimiento (1.7/chunk de 560 pt,
    # area que los rompe de paso). Quieto: casi ninguno.
    pajares_por_min=1.8,
    # Jefe/mini-jefe: fraccion del DPS de objetivo unico que de verdad va a
    # el (el resto se lo come la horda que sigue entrando, esquivar, rango).
    foco_jefe=0.48,   # con la horda del Chef entrando
    foco_minijefe=0.58,
    # Contacto moviendose: rozones de un jugador bueno, no abrazos.
    golpes_movil_base=1.5,        # golpes recibidos/min moviendose bien, +0.25/minuto de noche
    # Buffs de pajar (cafe +38 % cadencia 8 s, estrella, bomba...): empujon
    # medio al DPS, ya descontado que no siempre caen cuando hacen falta.
    buffs_dps=1.04,
    # Factores de objetivo unico / utilidades (Alpha 3.1 los mueve por config):
    huevos_jefe=1.35, granada_jefe=0.80, escopeta_jefe=0.55,
    tornado_jefe=0.35, minigun_horda=0.92, minigun_jefe=0.86,
    plumas_jefe_n=2.5, plumas_jefe_cortes=1.6, pollitos_jefe=1.0,
)

# --------------------------------------------------------------------------
# RECALIBRACION HUMANA Alpha 3.1. El unico dato de William sobre 0.3.0 es
# cualitativo ("sigue muy facil; debuff de TODAS las armas y limitar el
# rango de las pistolas"), sin telemetria: NO se inventan kills ni tiempos.
# Lo que si se puede auditar es por que el modelo Alpha 3 subestimo el DPS
# real, leyendo GameScene.swift 0.3.0:
#  1) Ningun cooldown se gasta sin blanco: sin objetivo reintentan a los
#     0,07-0,18 s (updatePeck/Eggs/Feathers/Cluck/Shotgun/Rifle/Minigun/
#     Launcher). El 0,34-0,52 de eficiencia castigaba disparos al aire
#     que en el codigo no existen.
#  2) Todo apunta solo al mas cercano y huevos/semillas son homing; las
#     areas pegan a radio+radio del enemigo (cacareo: radio+30) sobre una
#     horda que converge y se apelotona (separacion solo 0,82 de radios).
#     2,4 bichos en una explosion de 118+20 pt era conservador de mas.
#  3) Alcances reales 0.3.0 (pantalla ~390x844, semiancho 195, semialto
#     422): rifle adquiere a 640 y la bala viaja 1020*0,85=867 pt (+40 de
#     boca); minigun 540 / 612; lanzahuevos 580 sin minimo; huevos buscan
#     a 540 y rebotan a 400; plumas se disparan a 480; pollitos a 360 desde
#     una orbita de 72. Se mataba fuera de pantalla: la presion de contacto
#     que el modelo suponia no llegaba nunca a formarse.
#  4) Knockback por todas partes (cacareo 400, granada 300, huevos 170,
#     picotazo 130, rifle 150) + empuje al recibir golpe: lo que llegaba,
#     no se quedaba.
# Calibracion adoptada: eficiencia densa 0,52->0,74 y areas +30-45 % de
# objetivos para 0.3.0. Para 3.1 la eficiencia densa baja solo a 0,68 (con
# la horda encima el autoapuntado sigue aterrizando; lo que el rango corto
# quita es SEGURIDAD y DPS a distancia, no DPS rodeado) y los objetivos por
# area caen con los radios nuevos.
SUPUESTOS_30_HUMANO = dict(
    SUPUESTOS, eficiencia_min=0.50, eficiencia_max=0.74,
    huevos_por_explosion=3.4, granada_objetivos=4.6, cacareo_objetivos=10.0,
    tornado_objetivos=4.2, pluma_impactos=2.3, escopeta_acierto=0.88,
    rifle_penetracion_util=0.80, maiz_recogido_base=0.84,
    pajares_por_min=1.8, foco_jefe=0.60, foco_minijefe=0.68, buffs_dps=1.05,
)
SUPUESTOS_31 = dict(
    SUPUESTOS_30_HUMANO, eficiencia_min=0.40, eficiencia_max=0.68,
    huevos_por_explosion=2.3, granada_objetivos=3.2, cacareo_objetivos=6.0,
    tornado_objetivos=2.8, pluma_impactos=1.6, escopeta_acierto=0.80,
    rifle_penetracion_util=0.75, pajares_por_min=1.4,
    # Rangos cortos = el jefe se pelea cerca, con la horda metiendose en
    # medio del autoapuntado: menos foco que en 0.3.0, mas que el modelo viejo.
    foco_jefe=0.52, foco_minijefe=0.62, buffs_dps=1.04,
    huevos_jefe=1.15, granada_jefe=0.70, escopeta_jefe=0.70,
    tornado_jefe=0.30, minigun_horda=0.82, minigun_jefe=0.85,
    plumas_jefe_n=2.0, plumas_jefe_cortes=1.3, pollitos_jefe=0.90,
)

def sup(cfg):
    return cfg.get("supuestos", SUPUESTOS)

DT = 10.0            # paso de simulacion (s)
RUN = 600.0          # 10:00

# --------------------------------------------------------------------------
# ARMAS: tablas por nivel 1..5, tal cual estan en enum Balance (l.108-161)
# --------------------------------------------------------------------------
def armas_22():
    return {
        "picotazo":    dict(dmg=[15, 21, 28, 37, 50], cd=[.55, .50, .45, .40, .33],
                            n=[1, 2, 2, 3, 4]),
        "huevos":      dict(dmg=[20, 28, 38, 52, 72], cd=[1.60, 1.45, 1.30, 1.15, .95],
                            n=[1, 1, 2, 2, 3], rebotes=[1, 2, 2, 3, 4]),
        "plumas":      dict(dmg=[13, 18, 25, 34, 46], cd=[2.20, 2.00, 1.80, 1.60, 1.35],
                            n=[2, 3, 3, 4, 6]),
        "cacareo":     dict(dmg=[12, 18, 26, 36, 52], cd=[3.00, 2.80, 2.50, 2.20, 1.80]),
        "pollitos":    dict(dmg=[9, 13, 18, 24, 33], cd=[.90, .82, .74, .66, .55],
                            n=[1, 2, 2, 3, 4]),
        "tornado":     dict(dps=[18, 26, 36, 50, 72], n=[1, 1, 2, 2, 3]),
        "escopeta":    dict(dmg=[7, 9, 12, 16, 22], cd=[1.15, 1.05, .95, .85, .72],
                            n=[5, 6, 7, 9, 11]),
        "rifle":       dict(dmg=[18, 25, 34, 46, 62], cd=[.62, .55, .48, .42, .34],
                            pierce=[0, 0, 1, 2, 3]),
        "minigun":     dict(dmg=[4, 5.5, 7.5, 10, 14], cd=[.16, .14, .12, .10, .082]),
        "lanzahuevos": dict(dmg=[34, 46, 62, 84, 115], cd=[1.90, 1.75, 1.60, 1.45, 1.25],
                            n=[1, 1, 2, 2, 3]),
    }

def armas_30():
    """Alpha 3: se baja SOLO el area que borraba pantalla y el picotazo que
    carrea solo. Rifle/minigun/pollitos (objetivo unico) quedan intactos:
    el aguante enemigo ya los pone en su sitio, y son la respuesta a jefes."""
    a = armas_22()
    a["picotazo"]    = dict(dmg=[13, 18, 24, 32, 42], cd=[.60, .55, .50, .45, .38],
                            n=[1, 1, 2, 2, 3])
    a["huevos"]      = dict(dmg=[18, 24, 32, 42, 54], cd=[1.70, 1.58, 1.45, 1.32, 1.18],
                            n=[1, 1, 2, 2, 3], rebotes=[1, 1, 1, 2, 2])
    a["plumas"]      = dict(dmg=[12, 16, 22, 30, 40], cd=[2.20, 2.00, 1.85, 1.70, 1.50],
                            n=[2, 3, 3, 4, 5])
    a["cacareo"]     = dict(dmg=[11, 16, 23, 32, 45], cd=[3.20, 3.00, 2.80, 2.50, 2.15])
    a["tornado"]     = dict(dps=[16, 22, 30, 42, 58], n=[1, 1, 2, 2, 3])
    # Guns SUBEN: en el modelo una build de 3 guns hacia la mitad de DPS de
    # horda que el area y se ahogaba en el minuto 5. Su precio es el rango
    # y apuntar de uno en uno, no ser peores en todo.
    a["escopeta"]    = dict(dmg=[8, 11, 15, 20, 27], cd=[1.15, 1.05, .95, .86, .76],
                            n=[5, 6, 8, 9, 11])
    a["rifle"]       = dict(dmg=[20, 28, 38, 52, 70], cd=[.60, .53, .46, .40, .32],
                            pierce=[0, 1, 1, 2, 3])
    a["minigun"]     = dict(dmg=[4.5, 6.5, 9, 12.5, 17], cd=[.16, .14, .12, .10, .078])
    a["lanzahuevos"] = dict(dmg=[30, 40, 54, 72, 96], cd=[2.00, 1.88, 1.75, 1.60, 1.42],
                            n=[1, 1, 2, 2, 3])
    return a

def armas_31():
    """Alpha 3.1: nerf serio de las 10 + alcances reales (tablas completas,
    rangos y constantes Swift en balance-alpha31.md). Resumen de identidad:
    escopeta casi encima (122-160 pt, falloff), minigun media con dispersion
    (225-272), rifle UNICO largo (405-465) pero lento y pierce con decay,
    lanzahuevos con punto ciego de 165 pt, areas/empuje/rebotes contenidos,
    pollitos en patrulla corta. Aqui solo lo que el DPS necesita."""
    return {
        "picotazo":    dict(dmg=[12, 16, 21, 28, 36], cd=[.70, .66, .62, .58, .52],
                            n=[1, 1, 2, 2, 3]),
        "huevos":      dict(dmg=[15, 20, 27, 36, 48], cd=[2.00, 1.92, 1.82, 1.72, 1.58],
                            n=[1, 1, 2, 2, 2], rebotes=[0, 1, 1, 2, 2], decay_rebote=0.78),
        "plumas":      dict(dmg=[11, 15, 20, 27, 36], cd=[2.60, 2.45, 2.30, 2.12, 1.92],
                            n=[2, 2, 3, 3, 4]),
        "cacareo":     dict(dmg=[11, 16, 22, 30, 40], cd=[3.80, 3.60, 3.40, 3.10, 2.80]),
        "pollitos":    dict(dmg=[9, 13, 18, 25, 34], cd=[1.00, .94, .88, .80, .70],
                            n=[1, 2, 2, 3, 3]),
        "tornado":     dict(dps=[13, 18, 24, 32, 44], n=[1, 1, 2, 2, 2]),
        "escopeta":    dict(dmg=[7, 10, 14, 19, 25], cd=[1.32, 1.24, 1.16, 1.07, .97],
                            n=[5, 6, 7, 8, 9], falloff_medio=0.85),
        "rifle":       dict(dmg=[32, 43, 58, 78, 104], cd=[1.05, .97, .90, .84, .76],
                            pierce=[0, 1, 1, 2, 2], decay_pierce=0.60),
        "minigun":     dict(dmg=[4.5, 6.5, 9, 12, 16], cd=[.175, .16, .145, .13, .112]),
        "lanzahuevos": dict(dmg=[28, 37, 49, 65, 86], cd=[2.45, 2.32, 2.18, 2.02, 1.88],
                            n=[1, 1, 1, 2, 2]),
    }

def dps_arma(tablas, nombre, nivel, modo, s=None):
    """DPS teorico. modo='horda' cuenta areas; 'jefe' = objetivo unico grande
    (la escopeta le mete ~55 % de perdigones, el tornado lo roza 35 % del
    tiempo, los huevos rebotan a la horda y solo a veces vuelven, etc.)."""
    if nivel <= 0:
        return 0.0
    t, i = tablas[nombre], nivel - 1
    s = s or SUPUESTOS
    horda = modo == "horda"
    if nombre == "picotazo":
        return t["dmg"][i] * (t["n"][i] if horda else 1) / t["cd"][i]
    if nombre == "huevos":
        d = t.get("decay_rebote", 1.0)   # 3.1: cada rebote pega el 78 % del anterior
        expl = sum(d ** k for k in range(1 + t["rebotes"][i]))
        if horda:
            return t["dmg"][i] * t["n"][i] * expl * s["huevos_por_explosion"] / t["cd"][i]
        return t["dmg"][i] * t["n"][i] * s["huevos_jefe"] / t["cd"][i]
    if nombre == "plumas":
        if horda:
            return t["dmg"][i] * t["n"][i] * 2 * s["pluma_impactos"] / t["cd"][i]
        return t["dmg"][i] * min(t["n"][i], s["plumas_jefe_n"]) * s["plumas_jefe_cortes"] / t["cd"][i]
    if nombre == "cacareo":
        return t["dmg"][i] * (s["cacareo_objetivos"] if horda else 1) / t["cd"][i]
    if nombre == "pollitos":
        return t["dmg"][i] * t["n"][i] / t["cd"][i] * (1.0 if horda else s["pollitos_jefe"])
    if nombre == "tornado":
        return t["dps"][i] * t["n"][i] * (s["tornado_objetivos"] if horda else s["tornado_jefe"])
    if nombre == "escopeta":
        # 3.1: falloff de perdigon (100 % hasta el 55 % del alcance, 45 % al
        # final) promedia ~0,85 en horda; al jefe se le dispara de cerca.
        return (t["dmg"][i] * t["n"][i] / t["cd"][i]
                * (s["escopeta_acierto"] * t.get("falloff_medio", 1.0) if horda
                   else s["escopeta_jefe"]))
    if nombre == "rifle":
        d = t.get("decay_pierce", 1.0)   # 3.1: atraviesa pegando el 60 % cada vez
        extra = (1 + sum(s["rifle_penetracion_util"] ** k * d ** k
                         for k in range(1, t["pierce"][i] + 1))) if horda else 1
        return t["dmg"][i] * extra / t["cd"][i]
    if nombre == "minigun":
        return t["dmg"][i] / t["cd"][i] * (s["minigun_horda"] if horda else s["minigun_jefe"])
    if nombre == "lanzahuevos":
        if horda:
            return t["dmg"][i] * t["n"][i] * s["granada_objetivos"] / t["cd"][i]
        return t["dmg"][i] * t["n"][i] * s["granada_jefe"] / t["cd"][i]
    raise KeyError(nombre)

# --------------------------------------------------------------------------
# CONFIGURACIONES: antes (2.2, del codigo) y despues (3.0, propuesta)
# --------------------------------------------------------------------------
# enemigo: hp, dano de contacto, xp, velocidad media (pt/s), radio
ENEMIGOS_22 = {   # spawnEnemy, l.2590-2602
    "rata":    dict(hp=12, dmg=6,  xp=1, vel=102, radio=15),
    "zorro":   dict(hp=30, dmg=12, xp=2, vel=148, radio=20),
    "murcielago": dict(hp=18, dmg=8, xp=2, vel=172, radio=17),
    "mapache": dict(hp=98, dmg=18, xp=4, vel=77,  radio=26),
}
ENEMIGOS_30 = {
    "rata":    dict(hp=15,  dmg=7,  xp=1, vel=108, radio=15),
    "zorro":   dict(hp=38,  dmg=13, xp=2, vel=160, radio=20),
    "murcielago": dict(hp=22, dmg=10, xp=2, vel=184, radio=17),
    "mapache": dict(hp=122, dmg=19, xp=3, vel=82,  radio=26),
}

def mezcla_22(m):
    """pickEnemyKind, l.2494-2519."""
    if m == 0: return dict(rata=.68, zorro=.32)
    if m == 1: return dict(rata=.50, zorro=.28, murcielago=.22)
    if m <= 3: return dict(rata=.42, zorro=.24, murcielago=.21, mapache=.13)
    if m <= 6: return dict(rata=.36, zorro=.24, murcielago=.22, mapache=.18)
    return dict(rata=.30, zorro=.25, murcielago=.23, mapache=.22)

def mezcla_30(m):
    """Roles mas marcados: la rata sigue siendo la masa (y el maiz), el
    mapache deja de ser el 22 % de la noche — un tanque cada cinco bichos
    es una pared, no un rol — y suben los rapidos que obligan a moverse."""
    if m == 0: return dict(rata=.72, zorro=.28)
    if m == 1: return dict(rata=.52, zorro=.28, murcielago=.20)
    if m <= 3: return dict(rata=.44, zorro=.25, murcielago=.20, mapache=.11)
    if m <= 6: return dict(rata=.38, zorro=.26, murcielago=.22, mapache=.14)
    return dict(rata=.34, zorro=.27, murcielago=.23, mapache=.16)

ANTES = dict(
    nombre="ALPHA 2.2 (antes)", armas=armas_22(), enemigos=ENEMIGOS_22, mezcla=mezcla_22,
    spawn=[0.85, 1.30, 1.90, 2.60, 3.30, 4.10, 4.90, 5.70, 6.30, 4.50],
    spawn_oculto=1.08,                       # l.2485: rate * 1.08
    max_enemigos=110,                        # l.99
    hp_mult=lambda m: 1 + m * 0.24 + max(0.0, m - 6) * 0.20,     # l.2560
    dmg_mult=lambda m: 1 + m * 0.08,                             # l.2561
    vel_mult=lambda m: 1 + min(0.20, m * 0.022),                 # l.2562
    elite_desde=3, elite_p=0.042, elite_hp=6.0, elite_xp=7, elite_dmg=1.4,  # l.2606-2613
    elite_cofre=True,                        # l.3662-3666: SIEMPRE cofre + corazon
    xp_req=lambda nivel: int(4 + 3 * (nivel - 1) + 0.5 * (nivel - 1) ** 2),  # l.2050
    luna=(270, 330), luna_spawn=1.55, luna_xp=2.0,   # l.187-189 y 3677 (maiz doble)
    estampidas=[(150, 16), (360, 23)],       # l.186, 5265 (zorros)
    oleadas=[(120, "murcielago", 20), (240, "rata", 26), (420, "murcielago", 35)],  # l.2539
    iframes=0.70, contacto_extra=0.0, contacto_tope=1.0, knock_golpe=190,  # l.2860-2910
    armor_por_nivel=2.0, corazon_hp=20, corazon_cura=24,
    huevo_dorado_xp=25, hay_xp_esperado=3.6, hay_cofre_p=0.08 * 0.55,  # l.4634-4676
    max_armas=6, max_pasivas=5, chef_hp=7200, chef_dmg=26, chef_vel=98,
    player_hp=100, player_vel=215, minijefes=[],
    prorroga_rate=3.6, boss_rate=None,
)

DESPUES = dict(
    nombre="ALPHA 3 (propuesta)", armas=armas_30(), enemigos=ENEMIGOS_30, mezcla=mezcla_30,
    # Tabla FINAL, sin el *1.08 escondido. Menos nodos, mas aguante por nodo.
    spawn=[0.85, 1.30, 1.90, 2.50, 3.15, 3.85, 4.60, 5.35, 5.95, 3.60],
    spawn_oculto=1.0,
    max_enemigos=85,
    hp_mult=lambda m: 1 + m * 0.26 + max(0.0, m - 6) * 0.40,
    dmg_mult=lambda m: 1 + m * 0.09,
    vel_mult=lambda m: 1 + min(0.24, m * 0.028),
    elite_desde=3, elite_p=0.009, elite_hp=5.0, elite_xp=5, elite_dmg=1.5,
    elite_cofre=False,                       # elite comun: maiz grande + corazon
    xp_req=lambda nivel: int(6 + 4.8 * (nivel - 1) + 0.29 * (nivel - 1) ** 2),
    luna=(270, 330), luna_spawn=1.40, luna_xp=1.0,   # mas bichos YA es mas maiz
    estampidas=[(150, 16), (390, 22)],       # la 2a se corre a 6:30 (mini-jefe a 5:40)
    oleadas=[(120, "murcielago", 18), (420, "murcielago", 26)],  # fuera la de 4:00: ahi ya muerde el Zorro Alfa y viene la luna
    iframes=0.60, contacto_extra=0.18, contacto_tope=1.75, knock_golpe=95,
    armor_por_nivel=1.5, corazon_hp=18, corazon_cura=18,
    huevo_dorado_xp=14, hay_xp_esperado=2.0, hay_cofre_p=0.0,
    max_armas=4, max_pasivas=4, chef_hp=24000, chef_dmg=30, chef_vel=112,
    player_hp=100, player_vel=228,
    minijefes=[   # (segundo, nombre, hp, dano, vel, xp)
        (195, "Zorro Alfa",       2600, 22, 178, 18),   # 3:15
        (340, "Mapache Blindado", 6800, 30,  88, 24),   # 5:40
        (455, "Murcielago Mayor", 10800, 26, 196, 30),   # 7:35
    ],
    prorroga_rate=2.6, boss_rate=2.8,   # con El Chef en pie: pelea, no avalancha
)

# --------------------------------------------------------------------------
# ALPHA 3.1: 0.3.0 recalibrado, normal y Luna de Sangre cruel.
# Enemigos base SIN tocar (el nerf es de armas/alcance; la presion nueva
# viene de pelear cerca y de los comportamientos). Unico factor de HP: el
# blindaje frontal del mapache vale ~x1,30 de HP efectivo medio en el
# modelo (en Swift su HP sigue siendo 122; ver balance-alpha31.md §5).
# Jefes a la baja porque el DPS cae a la mitad: 24.000 con las armas 3.1
# seria una esponja de 2+ minutos, no dificultad.
# --------------------------------------------------------------------------
A30_HUMANO = dict(DESPUES, nombre="ALPHA 3.0 (humano)", supuestos=SUPUESTOS_30_HUMANO)

A31 = dict(
    DESPUES, nombre="ALPHA 3.1 normal", armas=armas_31(), supuestos=SUPUESTOS_31,
    hp_factor={"mapache": 1.30},
    chef_hp=13800,
    minijefes=[
        (195, "Zorro Alfa",       1900, 22, 178, 18),
        (340, "Mapache Blindado", 4300, 30,  88, 24),
        (455, "Murcielago Mayor", 6400, 26, 196, 30),
    ],
)

def _luna():
    """Modo Luna de Sangre (corrida entera, cruel): spawn x1,28, HP x1,22,
    dano x1,28, velocidad x1,09, elites 2,2 %, eventos mas gordos y uno
    extra, jefes +22-25 %, curacion -40 %, maiz +20 % (sin eso es
    matematicamente imposible, no cruel), puntuacion x2,5 (fuera del modelo).
    Tope 85 intacto: es presupuesto de rendimiento, no de balance."""
    c = dict(A31, nombre="ALPHA 3.1 LUNA")
    c["spawn"] = [round(r * 1.28, 2) for r in A31["spawn"]]
    base_hp = A31["hp_mult"]
    c["hp_mult"] = lambda m: base_hp(m) * 1.22
    c["enemigos"] = {k: dict(e, dmg=round(e["dmg"] * 1.28, 1),
                             vel=round(e["vel"] * 1.09))
                     for k, e in A31["enemigos"].items()}
    c["elite_p"], c["elite_desde"] = 0.022, 2
    c["xp_mult"] = 1.20
    c["luna"] = (0, 0)            # la luna ES la corrida; sin doble multiplicador
    c["estampidas"] = [(150, 22), (390, 30)]
    c["oleadas"] = [(120, "murcielago", 24), (300, "rata", 30), (420, "murcielago", 34)]
    c["contacto_extra"], c["contacto_tope"], c["iframes"] = 0.24, 2.0, 0.55
    c["corazon_cura"] = 11
    c["boss_rate"], c["prorroga_rate"] = 3.4, 3.2
    c["chef_hp"], c["chef_dmg"], c["chef_vel"] = 16800, 36, 120
    c["minijefes"] = [(t, n, round(hp * 1.25), round(d * 1.2), v, xp)
                      for t, n, hp, d, v, xp in A31["minijefes"]]
    return c

LUNA = _luna()

# --------------------------------------------------------------------------
# BUILDS: orden de elecciones sensatas (la 1a carta util, subir lo tuyo,
# gun garantizada temprano como ya hace rollChoices). 'p:' = pasiva.
# --------------------------------------------------------------------------
BUILDS = {
    "mixta": ["minigun", "huevos", "minigun", "p:suerte", "huevos", "picotazo",
              "lanzahuevos", "minigun", "p:iman", "huevos", "lanzahuevos",
              "p:suerte", "minigun", "picotazo", "p:patas", "huevos",
              "lanzahuevos", "minigun", "p:corazon", "huevos", "lanzahuevos",
              "picotazo", "p:suerte", "lanzahuevos", "p:iman", "picotazo",
              "p:patas", "p:corazon", "p:suerte", "p:iman", "p:patas",
              "p:corazon", "p:suerte", "p:patas", "p:iman", "p:corazon"],
    "guns": ["escopeta", "rifle", "escopeta", "p:suerte", "rifle", "minigun",
             "escopeta", "p:iman", "minigun", "rifle", "escopeta", "p:patas",
             "minigun", "rifle", "p:suerte", "escopeta", "minigun", "rifle",
             "p:cascara", "minigun", "picotazo", "p:patas", "picotazo",
             "p:suerte", "picotazo", "p:iman", "picotazo", "p:cascara",
             "p:patas", "p:suerte", "p:cascara", "p:iman", "p:patas",
             "p:suerte", "p:cascara", "p:iman"],
    "area": ["lanzahuevos", "huevos", "lanzahuevos", "p:iman", "tornado",
             "huevos", "lanzahuevos", "p:corazon", "tornado", "huevos",
             "lanzahuevos", "p:patas", "tornado", "huevos", "lanzahuevos",
             "p:suerte", "tornado", "huevos", "tornado", "picotazo",
             "p:corazon", "picotazo", "p:suerte", "picotazo", "p:iman",
             "picotazo", "p:patas", "p:corazon", "p:suerte", "p:patas",
             "p:iman", "p:corazon", "p:suerte", "p:patas", "p:suerte",
             "p:corazon"],
}
# En 2.2 cabian 6 armas y 5 pasivas y sobraban cofres: tras la lista, todo
# lo demas se maxea tambien (es justo lo que pasaba en partida).
EXTRA_22 = ["plumas", "pollitos", "plumas", "pollitos", "tornado", "cacareo",
            "plumas", "pollitos", "tornado", "cacareo", "plumas", "pollitos",
            "tornado", "cacareo", "plumas", "pollitos", "tornado", "cacareo",
            "rifle", "escopeta", "rifle", "escopeta", "p:cascara", "p:cascara",
            "p:cascara", "p:cascara", "p:cascara"]

class Build:
    def __init__(self, cfg, nombre):
        self.cfg, self.armas, self.pasivas = cfg, {"picotazo": 1}, {}
        self.orden = list(BUILDS[nombre]) + (EXTRA_22 if cfg is ANTES else [])
        self.elecciones = 0
        self.desperdiciadas = 0        # elecciones con todo al maximo (sancocho)

    def elegir(self):
        self.elecciones += 1
        while self.orden:
            carta = self.orden.pop(0)
            if carta.startswith("p:"):
                p = carta[2:]
                if self.pasivas.get(p, 0) >= 5: continue
                if p not in self.pasivas and len(self.pasivas) >= self.cfg["max_pasivas"]: continue
                self.pasivas[p] = self.pasivas.get(p, 0) + 1
                return carta
            if self.armas.get(carta, 0) >= 5: continue
            if carta not in self.armas and len(self.armas) >= self.cfg["max_armas"]: continue
            self.armas[carta] = self.armas.get(carta, 0) + 1
            return carta
        self.desperdiciadas += 1
        return None

    def crit(self):   # 5 % + 6 %/nivel de Trebol, critico x2 (l.671, 2936)
        return 1 + 0.05 + 0.06 * self.pasivas.get("suerte", 0)

    def dps(self, modo):
        base = sum(dps_arma(self.cfg["armas"], a, n, modo, sup(self.cfg)) for a, n in self.armas.items())
        return base * self.crit() * sup(self.cfg)["buffs_dps"]

    def max_hp(self):
        return self.cfg["player_hp"] + self.pasivas.get("corazon", 0) * self.cfg["corazon_hp"]

    def armadura(self):
        return self.pasivas.get("cascara", 0) * self.cfg["armor_por_nivel"]

    def resumen(self):
        a = " ".join(f"{k[:4]}{v}" for k, v in self.armas.items())
        p = " ".join(f"{k[:4]}{v}" for k, v in self.pasivas.items())
        return f"{a} | {p}"

# --------------------------------------------------------------------------
# HORDA
# --------------------------------------------------------------------------
def medias(cfg, minuto):
    """(hp medio, xp medio, dano peor tipico) de un spawn de ese minuto,
    elites incluidos en la media."""
    m = min(minuto, 9)
    mezcla = cfg["mezcla"](m)
    hp = sum(p * cfg["enemigos"][k]["hp"] * cfg.get("hp_factor", {}).get(k, 1.0)
             for k, p in mezcla.items()) * cfg["hp_mult"](m)
    xp = sum(p * cfg["enemigos"][k]["xp"] for k, p in mezcla.items()) * cfg.get("xp_mult", 1.0)
    if m >= cfg["elite_desde"]:
        e = cfg["elite_p"]
        hp *= 1 + e * (cfg["elite_hp"] - 1)
        xp *= 1 + e * (cfg["elite_xp"] - 1)
    return hp, xp

def eficiencia(vivos, s=None):
    s = s or SUPUESTOS
    return s["eficiencia_min"] + (s["eficiencia_max"] - s["eficiencia_min"]) * min(1.0, vivos / 40.0)

def simular(cfg, build_nombre="mixta", quieto=False, hasta=RUN):
    b = Build(cfg, build_nombre)
    vivos = hp_horda = 0.0
    nivel, xp, xp_total, kills, cofres, spawns, bloqueados = 1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0
    hp_jugador = cfg["player_hp"]
    eventos = {}
    for t, n in cfg["estampidas"]: eventos.setdefault(t, []).append(("zorro", n))
    for t, k, n in cfg["oleadas"]: eventos.setdefault(t, []).append((k, n))
    minis = {t: (nom, hp, xp_) for t, nom, hp, _d, _v, xp_ in cfg["minijefes"]}
    mini_pendiente = None          # [nombre, hp_restante, xp, t_inicio]
    minis_muertos, fotos, por_minuto = [], {}, []
    acum = dict(spawn=0.0, hp_entra=0.0, dano=0.0, kills=0.0, xp=0.0, vivos_max=0.0)
    t = 0.0
    muerte = None
    while t < hasta:
        m = min(int(t // 60), 9)
        hp_medio, xp_medio = medias(cfg, m)
        # --- spawn (el acumulador se gasta aunque el tope bloquee, l.2487)
        rate = cfg["spawn"][m] * cfg["spawn_oculto"]
        luna = cfg["luna"][0] <= t < cfg["luna"][1]
        if luna: rate *= cfg["luna_spawn"]
        if cfg["boss_rate"] and t >= 510: rate = cfg["boss_rate"]
        if t >= RUN: rate = cfg["prorroga_rate"]
        nuevos = rate * DT
        for tt in list(eventos):
            if t <= tt < t + DT:
                for kind, n in eventos.pop(tt):
                    entra = min(n, max(0.0, cfg["max_enemigos"] - vivos))
                    vivos += entra; spawns += entra; bloqueados += n - entra
                    hp_horda += entra * cfg["enemigos"][kind]["hp"] * cfg["hp_mult"](m)
                    acum["spawn"] += entra
                    acum["hp_entra"] += entra * cfg["enemigos"][kind]["hp"] * cfg["hp_mult"](m)
        entra = min(nuevos, max(0.0, cfg["max_enemigos"] - vivos))
        bloqueados += nuevos - entra
        vivos += entra; spawns += entra; hp_horda += entra * hp_medio
        acum["spawn"] += entra; acum["hp_entra"] += entra * hp_medio
        acum["vivos_max"] = max(acum["vivos_max"], vivos)
        # --- mini-jefe en pie: se lleva su fraccion del DPS
        for tt in list(minis):
            if t <= tt < t + DT and mini_pendiente is None:
                nom, hp, xpv = minis.pop(tt)
                mini_pendiente = [nom, float(hp), xpv, tt]
        dps_horda = b.dps("horda") * eficiencia(vivos, sup(cfg))
        dano = dps_horda * DT
        if mini_pendiente:
            al_mini = min(mini_pendiente[1],
                          b.dps("jefe") * sup(cfg)["foco_minijefe"] * DT)
            mini_pendiente[1] -= al_mini
            dano = max(0.0, dano - al_mini * 1.6)   # enfocarlo cuesta horda
            if mini_pendiente[1] <= 0:
                minis_muertos.append((mini_pendiente[0], mini_pendiente[3], t + DT))
                xp += mini_pendiente[2]; xp_total += mini_pendiente[2]
                cofres += 1; b.elegir()             # EL cofre de la corrida
                mini_pendiente = None
        # --- kills: el dano se reparte; no se mata lo que no ha entrado
        dano_util = min(dano, hp_horda)
        hp_por_bicho = hp_horda / vivos if vivos > 0 else hp_medio
        muertos = dano_util / hp_por_bicho if hp_por_bicho else 0.0
        vivos -= muertos; hp_horda -= dano_util; kills += muertos
        acum["kills"] += muertos; acum["dano"] += dano
        # --- cofres de elite (2.2) y de pajar dorado
        if cfg["elite_cofre"] and m >= cfg["elite_desde"]:
            nuevos_cofres = muertos * cfg["elite_p"]
            cofres += nuevos_cofres
            for _ in range(int(cofres) - int(cofres - nuevos_cofres)):
                b.elegir()
        # --- XP
        recogido = (sup(cfg)["maiz_quieto"] if quieto else
                    min(0.95, sup(cfg)["maiz_recogido_base"]
                        + 0.035 * b.pasivas.get("iman", 0)))
        ganado = muertos * xp_medio * (cfg["luna_xp"] if luna else 1.0) * recogido
        if not quieto:
            pajares = sup(cfg)["pajares_por_min"] * DT / 60
            ganado += pajares * cfg["hay_xp_esperado"]
            cofres_hay = pajares * cfg["hay_cofre_p"]
            if cofres_hay:
                antes_c = int(cofres); cofres += cofres_hay
                for _ in range(int(cofres) - antes_c): b.elegir()
        xp += ganado; xp_total += ganado; acum["xp"] += ganado
        while xp >= cfg["xp_req"](nivel):
            xp -= cfg["xp_req"](nivel); nivel += 1; b.elegir()
        # --- dano recibido (solo se persigue en modo quieto / estimacion)
        if quieto:
            atacantes = min(7.0, max(0.0, vivos - 3.0) * 0.40) if t >= 10 else 0.0  # llegan del borde, y las armas dirigidas matan primero al que toca
            if atacantes >= 1:
                hp_jugador -= dps_contacto(cfg, m, atacantes, b.armadura()) * DT * 0.72
            if hp_jugador <= 0 and muerte is None:
                muerte = t + DT
                break
        t += DT
        if int(t) % 60 == 0:
            por_minuto.append(dict(
                min=int(t // 60), nivel=nivel, vivos=vivos, vivos_max=acum["vivos_max"],
                spawn=acum["spawn"], kills=acum["kills"], xp=acum["xp"],
                hp_entra_s=acum["hp_entra"] / 60, dps=acum["dano"] / 60,
                dps_jefe=b.dps("jefe") * sup(cfg)["foco_jefe"], cofres=cofres,
                build=b.resumen(), max_hp=b.max_hp(), armadura=b.armadura()))
            acum = dict(spawn=0.0, hp_entra=0.0, dano=0.0, kills=0.0, xp=0.0, vivos_max=vivos)
        for marca in (195, 340, 455, 510):
            if marca not in fotos and t >= marca:
                fotos[marca] = dict(nivel=nivel, dps_jefe=b.dps("jefe"),
                                    dps_horda=b.dps("horda") * eficiencia(max(vivos, 25), sup(cfg)),
                                    build=b.resumen(), max_hp=b.max_hp(),
                                    armadura=b.armadura(), vivos=vivos)
    return dict(cfg=cfg, build=b, nivel=nivel, xp_total=xp_total, kills=kills,
                cofres=cofres, spawns=spawns, bloqueados=bloqueados, vivos=vivos,
                por_minuto=por_minuto, fotos=fotos, minis=minis_muertos,
                muerte=muerte, mini_vivo=mini_pendiente)

# --------------------------------------------------------------------------
# CONTACTO
# --------------------------------------------------------------------------
def dps_contacto(cfg, minuto, atacantes, armadura=0.0, peor=None):
    """Dano/s de un pollo rodeado. 2.2 (l.2860-2910): UN solo golpe global
    —el del enemigo que mas pega de los que tocan— cada 0.70 s de i-frames,
    de 1 bicho o de 40, y encima el golpe empuja a todos los de 120 pt con
    190 de knockback. 3.0: i-frames 0.60 s y cada atacante extra suma
    +18 % (tope x1.75): rodearte tiene que doler mas que rozarte."""
    m = min(minuto, 9)
    if peor is None:
        kinds = cfg["mezcla"](m)
        peor = max(cfg["enemigos"][k]["dmg"] for k in kinds) * cfg["dmg_mult"](m)
    factor = min(cfg["contacto_tope"], 1 + cfg["contacto_extra"] * max(0.0, atacantes - 1))
    golpe = max(1.0, peor * factor - armadura)
    return golpe / cfg["iframes"]

def segundos_quieto(cfg, minuto, atacantes, hp, armadura=0.0):
    """Con el descuento honesto: el knockback del golpe aparta a los que
    muerden y tardan en volver, asi que el contacto no es el 100 % del
    tiempo (2.2 empuja 190 -> ~27 pt y limpia 120 pt; 3.0 empuja 95)."""
    uptime = 0.62 if cfg is ANTES else 0.80
    return hp / (dps_contacto(cfg, minuto, atacantes, armadura) * uptime)

# --------------------------------------------------------------------------
# INFORME
# --------------------------------------------------------------------------
def mmss(s):
    return f"{int(s)//60}:{int(s)%60:02d}"

def tabla_corrida(r):
    cfg = r["cfg"]
    print(f"\n=== {cfg['nombre']} — build simulada, paso 10 s ===")
    print(" min niv  spawn kills  vivos(max)  HP entra/s  DPS ef.  ratio  XP/min cofres  build")
    for f in r["por_minuto"]:
        ratio = f["dps"] / f["hp_entra_s"] if f["hp_entra_s"] else 0
        print(f"  {f['min']-1}-{f['min']}  {f['nivel']:3d}  {f['spawn']:5.0f} {f['kills']:5.0f}"
              f"   {f['vivos']:4.0f} ({f['vivos_max']:3.0f})    {f['hp_entra_s']:7.0f}"
              f"   {f['dps']:6.0f}   {ratio:4.2f}  {f['xp']:5.0f}  {f['cofres']:5.1f}  {f['build']}")
    b = r["build"]
    print(f"  TOTAL: nivel {r['nivel']} · kills {r['kills']:.0f} · XP recogido {r['xp_total']:.0f}"
          f" · cofres {r['cofres']:.1f} · elecciones {b.elecciones}"
          f" (sin nada que subir: {b.desperdiciadas}) · spawn bloqueado por tope {r['bloqueados']:.0f}")
    print(f"  build final: {b.resumen()} · vida max {b.max_hp():.0f}")

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--build", default="mixta", choices=list(BUILDS))
    args = ap.parse_args()
    print(__doc__.split("\n\n")[0])
    print("SUPUESTOS:", ", ".join(f"{k}={v}" for k, v in SUPUESTOS.items()))

    corridas = {}
    for cfg in (ANTES, DESPUES):
        r = simular(cfg, args.build)
        corridas[cfg["nombre"]] = r
        tabla_corrida(r)
        if r["minis"]:
            for nom, t0, t1 in r["minis"]:
                print(f"  mini-jefe {nom}: entra {mmss(t0)}, cae ~{mmss(t1)} ({t1-t0:.0f} s de pelea)")
        if r["mini_vivo"]:
            print(f"  !! mini-jefe sin matar al final: {r['mini_vivo']}")

    print("\n=== LAS 3 BUILDS (mismo modelo) ===")
    print(" config              build  nivel kills cofres  DPS horda 8:30  DPS jefe 8:30  Chef(s)")
    for cfg in (ANTES, DESPUES):
        for nombre in BUILDS:
            r = simular(cfg, nombre)
            f = r["fotos"].get(510, {})
            dps_j = f.get("dps_jefe", 0) * SUPUESTOS["foco_jefe"]
            print(f" {cfg['nombre']:19s} {nombre:6s} {r['nivel']:4d}  {r['kills']:5.0f}"
                  f"  {r['cofres']:5.1f}      {f.get('dps_horda',0):6.0f}        {dps_j:6.0f}"
                  f"     {cfg['chef_hp']/dps_j if dps_j else 0:5.0f}   {f.get('build','')}")

    print("\n=== DPS TEORICO POR ARMA Y NIVEL (horda / objetivo unico) ===")
    for cfg in (ANTES, DESPUES):
        print(f" -- {cfg['nombre']}")
        for a in cfg["armas"]:
            h = "/".join(f"{dps_arma(cfg['armas'], a, n, 'horda'):.0f}" for n in range(1, 6))
            j = "/".join(f"{dps_arma(cfg['armas'], a, n, 'jefe'):.0f}" for n in range(1, 6))
            print(f"    {a:13s} horda {h:28s} jefe {j}")

    print("\n=== ENEMIGOS POR MINUTO: HP (dano de contacto) ===")
    for cfg in (ANTES, DESPUES):
        print(f" -- {cfg['nombre']}  (hpMult " +
              " ".join(f"m{m}={cfg['hp_mult'](m):.2f}" for m in (0, 3, 6, 9)) + ")")
        for k, e in cfg["enemigos"].items():
            celdas = "  ".join(
                f"m{m}: {e['hp']*cfg['hp_mult'](m):5.0f} ({e['dmg']*cfg['dmg_mult'](m):4.1f})"
                f" v{e['vel']*cfg['vel_mult'](m):.0f}" for m in (0, 3, 6, 9))
            print(f"    {k:11s} xp{e['xp']}  {celdas}")

    print("\n=== XP: curva y ritmo ===")
    for cfg in (ANTES, DESPUES):
        req = [cfg["xp_req"](n) for n in (1, 2, 3, 5, 10, 15, 20, 25, 30)]
        acum = {L: sum(cfg["xp_req"](n) for n in range(1, L)) for L in (10, 15, 20, 25, 28, 30, 35)}
        print(f" -- {cfg['nombre']}: xpRequired n1/2/3/5/10/15/20/25/30 = {req}")
        print(f"    XP acumulado para llegar a " +
              ", ".join(f"N{L}={v}" for L, v in acum.items()))

    print("\n=== CONTACTO: quieto y rodeado (sin contar que tus armas limpian) ===")
    print(" atacantes en contacto: min1=4, min4=6, min7=7 (lo que cabe con la separacion 0.82)")
    for cfg, r in ((ANTES, corridas[ANTES["nombre"]]), (DESPUES, corridas[DESPUES["nombre"]])):
        for m, at in ((1, 4), (4, 6), (7, 7)):
            fila = r["por_minuto"][min(m, len(r["por_minuto"]) - 1)]
            hp, arm = fila["max_hp"], fila["armadura"]
            print(f" {cfg['nombre']:19s} min {m}: peor golpe "
                  f"{dps_contacto(cfg, m, 1, arm)*cfg['iframes']:.0f} solo / "
                  f"{dps_contacto(cfg, m, at, arm)*cfg['iframes']:.0f} rodeado cada {cfg['iframes']} s"
                  f" -> {dps_contacto(cfg, m, at, arm):.0f} DPS bruto;"
                  f" vida {hp:.0f} = muere en ~{segundos_quieto(cfg, m, at, hp, arm):.1f} s quieto")
        for m in (4, 7):
            f = r["por_minuto"][m]
            ratio = f["dps"] / f["hp_entra_s"]
            print(f" {cfg['nombre']:19s} min {m}: DPS efectivo {f['dps']:.0f} vs "
                  f"{f['hp_entra_s']:.0f} HP/s que entra (x{ratio:.2f}) -> " +
                  ("la pantalla se borra sola: quieto ni te tocan"
                   if ratio > 1.6 else
                   "la horda se acumula y te rodea si no te mueves"
                   if ratio < 1.15 else "aguantas solo si eliges donde estar"))
        print(f" {cfg['nombre']:19s} moviendose bien: ~"
              + ", ".join(f"min{m} {dps_contacto(cfg, m, 1.5, 0)*cfg['iframes']*(SUPUESTOS['golpes_movil_base']+m*0.25):.0f} de dano/min"
                          for m in (1, 4, 7, 9)))

    print("\n=== JEFES con el DPS esperado al llegar (build " + args.build + ") ===")
    for cfg in (ANTES, DESPUES):
        r = corridas[cfg["nombre"]]
        for t, nom, hp, dmg, vel, _xp in cfg["minijefes"]:
            f = r["fotos"].get(t, {})
            dps = f.get("dps_jefe", 0) * SUPUESTOS["foco_minijefe"]
            print(f" {cfg['nombre']:19s} {mmss(t)} {nom:18s} HP {hp:6d} dano {dmg} vel {vel}"
                  f" · nivel ~{f.get('nivel')} · DPS al jefe {dps:.0f} -> {hp/dps if dps else 0:.0f} s")
        f = r["fotos"].get(510, {})
        dps = f.get("dps_jefe", 0) * SUPUESTOS["foco_jefe"]
        print(f" {cfg['nombre']:19s} 8:30 El Chef            HP {cfg['chef_hp']:6d}"
              f" dano {cfg['chef_dmg']} vel {cfg['chef_vel']} · nivel ~{f.get('nivel')}"
              f" · DPS al jefe {dps:.0f} -> {cfg['chef_hp']/dps if dps else 0:.0f} s de pelea"
              f" (bomba = {480 if cfg is ANTES else 900} HP)")

    print("\n=== COFRES Y ELECCIONES POR CORRIDA ===")
    for cfg in (ANTES, DESPUES):
        r = corridas[cfg["nombre"]]
        huecos = cfg["max_armas"] * 5 - 1 + cfg["max_pasivas"] * 5
        print(f" {cfg['nombre']:19s} cofres {r['cofres']:.1f} + niveles {r['nivel']-1}"
              f" = {r['build'].elecciones} elecciones para {huecos} huecos de build")
    return 0


# --------------------------------------------------------------------------
# INFORME ALPHA 3.1 (por defecto; --legacy corre el de Alpha 3)
# --------------------------------------------------------------------------
def main31(build_nombre):
    print("Cluck or Die — Alpha 3.1: 0.3.0 recalibrado con el dato humano"
          " vs 3.1 normal vs Luna de Sangre cruel.")
    for cfg in (A30_HUMANO, A31):
        print(f"SUPUESTOS {cfg['nombre']}: " +
              ", ".join(f"{k}={v}" for k, v in sup(cfg).items()
                        if SUPUESTOS.get(k) != v))
    corridas = {}
    for cfg in (A30_HUMANO, A31, LUNA):
        r = simular(cfg, build_nombre)
        corridas[cfg["nombre"]] = r
        tabla_corrida(r)
        for nom, t0, t1 in r["minis"]:
            print(f"  mini-jefe {nom}: entra {mmss(t0)}, cae ~{mmss(t1)} ({t1-t0:.0f} s)")
        if r["mini_vivo"]:
            print(f"  !! mini-jefe sin matar: {r['mini_vivo'][0]}"
                  f" (le quedan {r['mini_vivo'][1]:.0f} HP)")

    print("\n=== LAS 3 BUILDS ===")
    print(" config              build  nivel kills cofres bloqueados DPS horda 8:30  DPS jefe 8:30  Chef(s)")
    for cfg in (A30_HUMANO, A31, LUNA):
        for nombre in BUILDS:
            r = simular(cfg, nombre)
            f = r["fotos"].get(510, {})
            dps_j = f.get("dps_jefe", 0) * sup(cfg)["foco_jefe"]
            print(f" {cfg['nombre']:19s} {nombre:6s} {r['nivel']:4d}  {r['kills']:5.0f}"
                  f"  {r['cofres']:5.1f}    {r['bloqueados']:6.0f}        {f.get('dps_horda',0):6.0f}"
                  f"        {dps_j:6.0f}     {cfg['chef_hp']/dps_j if dps_j else 0:5.0f}"
                  f"   minis {len(r['minis'])}/3  {f.get('build','')}")

    print("\n=== DPS TEORICO POR ARMA Y NIVEL (horda / objetivo unico),"
          " supuestos de cada config ===")
    for cfg in (A30_HUMANO, A31):
        print(f" -- {cfg['nombre']}")
        for a in cfg["armas"]:
            h = "/".join(f"{dps_arma(cfg['armas'], a, n, 'horda', sup(cfg)):.0f}" for n in range(1, 6))
            j = "/".join(f"{dps_arma(cfg['armas'], a, n, 'jefe', sup(cfg)):.0f}" for n in range(1, 6))
            print(f"    {a:13s} horda {h:30s} jefe {j}")
    print(" -- nerf N5 (horda / jefe), 0.3.0 humano -> 3.1")
    for a in A31["armas"]:
        vals = []
        for modo in ("horda", "jefe"):
            o = dps_arma(A30_HUMANO["armas"], a, 5, modo, sup(A30_HUMANO))
            n = dps_arma(A31["armas"], a, 5, modo, sup(A31))
            vals.append(f"{o:.0f}->{n:.0f} ({100*(n/o-1):+.0f} %)")
        print(f"    {a:13s} horda {vals[0]:22s} jefe {vals[1]}")

    print(f"\n=== JEFES con el DPS esperado al llegar (build {build_nombre}) ===")
    for cfg in (A30_HUMANO, A31, LUNA):
        r = corridas[cfg["nombre"]]
        for t, nom, hp, dmg, vel, _xp in cfg["minijefes"]:
            f = r["fotos"].get(t, {})
            dps = f.get("dps_jefe", 0) * sup(cfg)["foco_minijefe"]
            print(f" {cfg['nombre']:19s} {mmss(t)} {nom:18s} HP {hp:6.0f} dano {dmg} vel {vel}"
                  f" · nivel ~{f.get('nivel')} · DPS al jefe {dps:.0f} -> {hp/dps if dps else 0:.0f} s")
        f = r["fotos"].get(510, {})
        dps = f.get("dps_jefe", 0) * sup(cfg)["foco_jefe"]
        print(f" {cfg['nombre']:19s} 8:30 El Chef            HP {cfg['chef_hp']:6.0f}"
              f" dano {cfg['chef_dmg']} vel {cfg['chef_vel']} · nivel ~{f.get('nivel')}"
              f" · DPS al jefe {dps:.0f} -> {cfg['chef_hp']/dps if dps else 0:.0f} s de pelea")

    print("\n=== PAJARES 3.1 (45 HP / dorado 85; en 0.3.0 60/110) ===")
    a = A31["armas"]
    print(f" picotazo N1 {a['picotazo']['dmg'][0]:.0f}/golpe: {math.ceil(45/a['picotazo']['dmg'][0])} picotazos"
          f" (~{math.ceil(45/a['picotazo']['dmg'][0])*a['picotazo']['cd'][0]:.1f} s pegado al pajar);"
          f" N3 {math.ceil(45/a['picotazo']['dmg'][2])} golpes")
    print(f" escopeta N1 de cerca: {a['escopeta']['n'][0]} perdigones x {a['escopeta']['dmg'][0]:.0f}"
          f" = {a['escopeta']['n'][0]*a['escopeta']['dmg'][0]:.0f} si entran todos (2 descargas reales);"
          f" rifle N2 {a['rifle']['dmg'][1]:.0f}/tiro = 2 tiros; minigun N2"
          f" {a['minigun']['dmg'][1]/a['minigun']['cd'][1]:.0f} DPS = ~{45/(a['minigun']['dmg'][1]/a['minigun']['cd'][1]):.1f} s;"
          f" lanzahuevos N3 {a['lanzahuevos']['dmg'][2]:.0f} = 1 granada (desde fuera del punto ciego)")
    print(f" dorado 85: picotazo N3 {math.ceil(85/a['picotazo']['dmg'][2])} golpes, o granada N4"
          f" ({a['lanzahuevos']['dmg'][3]:.0f}) + un picotazo. Rompible a proposito, no de paso.")

    print("\n=== CONTACTO (sin cambios de base en 3.1; la presion es el rango) ===")
    for cfg in (A31, LUNA):
        r = corridas[cfg["nombre"]]
        for m, at in ((1, 4), (4, 6), (7, 7)):
            fila = r["por_minuto"][min(m, len(r["por_minuto"]) - 1)]
            hp, arm = fila["max_hp"], fila["armadura"]
            print(f" {cfg['nombre']:19s} min {m}: golpe rodeado "
                  f"{dps_contacto(cfg, m, at, arm)*cfg['iframes']:.0f} cada {cfg['iframes']} s"
                  f" -> {dps_contacto(cfg, m, at, arm):.0f} DPS bruto; vida {hp:.0f}")
    return 0

if __name__ == "__main__":
    if "--legacy" in sys.argv:
        sys.argv.remove("--legacy")
        sys.exit(main())
    _ap = argparse.ArgumentParser()
    _ap.add_argument("--build", default="mixta", choices=list(BUILDS))
    sys.exit(main31(_ap.parse_args().build))
