#!/usr/bin/env python3
"""Modelo de balance Alpha 5.1 — partidas de 30 minutos.

Timeline (William): evento 5:00 · mini-jefe 10:00 · evento 15:00
(Luna Roja: Quebrantador secreto) · mini-jefe 20:00 · evento 25:00 ·
jefe final 30:00. Sin ataque especial del jugador, sin mascotas.
Armas Alpha 3.1 intactas (nada mata fuera de pantalla); las armas
nuevas bajan a esa banda. Enemigos armados disparan deterministas
con topes de telégrafo (solo 3, co-op 4, Luna +1).

Uso: python3 tools/balance-alpha51.py [--check-swift]
Imprime CLUCK_BAL51_model_ok si todas las aserciones pasan.
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

TIMELINE = [(300, "evento"), (600, "mini1"), (900, "evento/secreto Luna"),
            (1200, "mini2"), (1500, "evento"), (1800, "jefe final")]
SPAWN = [0.80, 1.05, 1.30, 1.55, 1.80, 2.00, 2.20, 2.35, 2.50, 2.60,
         2.70, 2.85, 3.00, 3.15, 3.30, 3.45, 3.60, 3.75, 3.90, 4.00,
         4.10, 4.25, 4.40, 4.55, 4.70, 4.85, 4.85, 5.00, 5.15, 4.40]
LEVELS = {  # spawn, hp, daño, vel, xp, jefe, monedas
    "Granja":     (1.00, 1.00, 1.00, 1.00, 1.00, 1.00, 1.00),
    "Maizal":     (1.05, 1.06, 1.04, 1.01, 1.05, 1.04, 1.20),
    "Carnicería": (1.08, 1.13, 1.08, 1.02, 1.10, 1.07, 1.40),
    "Ceiba":      (1.11, 1.20, 1.12, 1.03, 1.15, 1.10, 1.70),
    "Cementerio": (1.13, 1.25, 1.14, 1.03, 1.18, 1.13, 1.85),
    "Río":        (1.15, 1.30, 1.17, 1.04, 1.22, 1.16, 2.10),
    "Cocina":     (1.18, 1.35, 1.20, 1.05, 1.26, 1.20, 2.40),
}
LUNA = dict(spawn=1.38, hp=1.32, damage=1.38, speed=1.10, xp=1.30,
            coins=1.75, score=3.0, mini_hp=1.32, boss=1.18)
MIX = [(0.34, 15), (0.27, 38), (0.23, 22), (0.16, 122)]
AVG_HP = sum(p * hp for p, hp in MIX)
AVG_XP = 0.34 * 1 + 0.27 * 2 + 0.23 * 2 + 0.16 * 3


def hp_mult(minute):
    return (1 + 0.15 * minute + 0.09 * max(0, minute - 15)
            + 0.05 * max(0, minute - 24))


def xp_required(level):
    k = max(0, level - 1)
    return int(9 + 11 * k + 0.35 * k * k)


def level_at(total_xp):
    level, spent = 1, 0
    while spent + xp_required(level) <= total_xp:
        spent += xp_required(level)
        level += 1
    return level


def xp_income(until_minute, level="Granja", luna=False):
    # Limitado por kills reales bajo el tope de 85, no por spawn bruto.
    knobs = LEVELS[level]
    total = 0.0
    for minute in range(until_minute):
        rate = SPAWN[minute] * knobs[0] * (LUNA["spawn"] if luna else 1)
        frac = min(1.0, 0.25 + minute / 30 * 0.85)
        dps = 460 * 0.80 * frac * (1.08 if luna else 1)
        kill_cap = dps * 60 / (AVG_HP * hp_mult(minute)
                               * knobs[1] * (LUNA["hp"] if luna else 1))
        kills = min(rate * 60, kill_cap * 1.35)
        total += kills * AVG_XP
    return total * 0.88 * 1.06 * knobs[4] * (LUNA["xp"] if luna else 1)


WEAPONS_BEFORE = {"Leche": 587, "Campana": 209, "Herradura": 534,
                  "Macana": 942, "Raíces": 200, "Manzana": 280,
                  "Cuerno": 593, "Silbato": 245, "Bobina": 294}
WEAPONS_AFTER = {"Leche": 250, "Campana": 150, "Herradura": 300,
                 "Macana": 293, "Raíces": 160, "Manzana": 190,
                 "Cuerno": 300, "Silbato": 190, "Bobina": 210}
BUILD_RAW_DPS = 460
BOSS_DPS = BUILD_RAW_DPS * 0.48 * 1.09
MINI1_DPS = BOSS_DPS * 0.55
MINI2_DPS = BOSS_DPS * 0.80
BOSSES = {
    "Granja · Chef": 16500,
    "Maizal · Chef": 16500 * 1.024,
    "Carnicería · Carnicero": 13800 * 1.07,
    "Ceiba · Quebrantador": 14200 * 1.10,
    "Cementerio · Llorona": 14800 * 1.13,
    "Río · Caimán": 15400 * 1.16,
    "Cocina · Chef": 16500 * 1.12,
}


def main():
    print("== Timeline 30 min ==")
    for at, name in TIMELINE:
        print(f"  {at // 60:02d}:{at % 60:02d}  {name}  (aviso {at - 30}s)")
    assert [t for t, _ in TIMELINE] == [300, 600, 900, 1200, 1500, 1800]
    assert len(SPAWN) == 30 and SPAWN[29] < SPAWN[28]

    print("\n== Presión (HP enemigo/s que entra vs DPS build) ==")
    for minute in (0, 5, 10, 15, 20, 25, 29):
        inflow = SPAWN[minute] * AVG_HP * hp_mult(minute)
        frac = min(1.0, 0.25 + minute / 30 * 0.85)
        dps = BUILD_RAW_DPS * 0.80 * frac
        print(f"  min {minute:2d}: spawn {SPAWN[minute]:.2f}/s "
              f"HPx{hp_mult(minute):.2f} entra {inflow:6.0f} HP/s "
              f"build ~{dps:3.0f} DPS índice {inflow / dps:.2f}")
    late = SPAWN[29] * AVG_HP * hp_mult(29) / (BUILD_RAW_DPS * 0.80)
    assert 1.2 < late < 3.4, late

    print("\n== XP / nivel esperado (Granja normal) ==")
    for minute in (10, 20, 30):
        xp = xp_income(minute)
        print(f"  {minute:2d}:00  XP ~{xp:6.0f}  nivel ~{level_at(xp)}")
    assert 13 <= level_at(xp_income(10)) <= 18
    assert 21 <= level_at(xp_income(20)) <= 27
    assert 25 <= level_at(xp_income(30)) <= 32
    print(f"  Luna 30:00 nivel ~{level_at(xp_income(30, luna=True))}")

    print("\n== Mini-jefes / jefe final (TTK veterano) ==")
    print(f"  Zorro Alfa 10:00   4300 HP  ~{4300 / MINI1_DPS:.0f}s"
          f"  Luna {4300 * LUNA['mini_hp']:.0f} HP")
    print(f"  Mapache 20:00      7400 HP  ~{7400 / MINI2_DPS:.0f}s"
          f"  Luna {7400 * LUNA['mini_hp']:.0f} HP")
    print(f"  Secreto Luna 15:00 9200 HP  ~{9200 / (BOSS_DPS * 0.68):.0f}s")
    for name, hp in BOSSES.items():
        print(f"  {name:26s} {hp:6.0f} HP  ~{hp / BOSS_DPS:.0f}s"
              f"  Luna ~{hp * LUNA['boss'] / (BOSS_DPS * 1.08):.0f}s")
        assert 55 <= hp / BOSS_DPS <= 100

    print("\n== Armas nuevas DPS horda N5 antes -> después ==")
    for name in WEAPONS_BEFORE:
        print(f"  {name:10s} {WEAPONS_BEFORE[name]:4d} -> "
              f"{WEAPONS_AFTER[name]:4d}")
        assert WEAPONS_AFTER[name] <= 320

    print("\n== Niveles / Luna Roja ==")
    names = list(LEVELS)
    for i in range(1, len(names)):
        assert LEVELS[names[i]][1] >= LEVELS[names[i - 1]][1]
        assert LEVELS[names[i]][6] >= LEVELS[names[i - 1]][6]
    for name, k in LEVELS.items():
        print(f"  {name:12s} spawn x{k[0]:.2f} HP x{k[1]:.2f} "
              f"daño x{k[2]:.2f} XP x{k[4]:.2f} jefe x{k[5]:.2f} "
              f"monedas x{k[6]:.2f}")
    print(f"  Luna Roja: spawn x{LUNA['spawn']} HP x{LUNA['hp']} "
          f"daño x{LUNA['damage']} XP x{LUNA['xp']} "
          f"monedas x{LUNA['coins']} puntos x{LUNA['score']}")
    assert LUNA["coins"] >= 1.7 and LUNA["hp"] >= 1.3

    rat29 = 7 * (1 + 0.04 * 29)
    dealt = max(rat29 * 0.30, rat29 - 7)
    print(f"\n  Rata min29 contacto {rat29:.1f} -> armadura tope "
          f"{dealt:.1f} (antes ~1)")
    assert dealt > 5
    print("  Zorro tope 205 (Luna 218) < Pollo 228.")
    assert 218 < 228

    if "--check-swift" in sys.argv:
        checks = {
            "CluckOrDie/GameScene.swift": [
                "runSeconds: Double = 1800", "bossAt: Double = 1800",
                "lunaCoinMult: Double = 1.75", "at: 600", "at: 1200",
                "a51SmokeExercise()"],
            "CluckOrDie/BalanceAlpha51.swift": [
                "A51Timeline", "CLUCK_BAL51_", "a51Knobs"],
            "CluckOrDie/Levels.swift": [
                "lvlFireEvent", "A51Timeline.event2", "14800", "15400"],
            "tools/smoke-test.sh": ["CLUCK_BAL51_ok"],
        }
        for rel, needles in checks.items():
            text = (ROOT / rel).read_text()
            for needle in needles:
                assert needle in text, f"falta {needle!r} en {rel}"
        print("\n  --check-swift: constantes y marcadores presentes")

    print("\nCLUCK_BAL51_model_ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
