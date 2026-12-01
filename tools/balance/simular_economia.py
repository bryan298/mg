#!/usr/bin/env python3
# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · simulación de la economía día por día (sin el motor)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  python3 tools/balance/simular_economia.py [dias] [--reglas actuales|arregladas] [--csv]
#
#  Modela la aldea con las constantes del juego (las referencias file:line están al
#  lado de cada número) y una política de jugador razonable: casas antes que nada,
#  leñador y minero, recolector y granja, almacén y granero, faro con carbón,
#  salinas. No reemplaza jugar: sirve para ver DÓNDE se rompe una partida larga
#  (hambre en invierno, madera que no alcanza, parcelas agotadas) y para comparar
#  las reglas antes y después de un arreglo.
#
#  Productividad por trabajador (estimada de los tiempos de acción + caminatas):
#    leñador  6 s por tala (Villager3D.gd:39), 1–3 troncos, entrega en cada acción
#    minero   20 s por 2 piedras (RockManager.gd:50), entrega en cada acción
#    recolector 4 s por 1–3 bayas de un arbusto a ≤ 20 m (ForagerState.gd)
#    granjero 16 parcelas, labrar 3 s, sembrar 2, regar 2, cosechar 3 (FarmerState.gd:40)
# ═══════════════════════════════════════════════════════════════════════════
import math, random, sys

DAYS = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 112
RULES = "arregladas" if "arregladas" in sys.argv else "actuales"
CSV = "--csv" in sys.argv

WORK_S = 220.0               # 07:00–18:00 = 11 h × 20 s (Villager3D.gd:489)
SEASON_DAYS = 7              # GameManager3D.gd:114
WALK = 1.8                   # m/s (Villager3D.gd:34)

def season_of(day):          # 0 primavera … 3 invierno
    return ((day - 1) // SEASON_DAYS) % 4

def trip(action_s, dist_m):
    """Segundos por acción con ida y vuelta a la choza (entregan en cada acción)."""
    return action_s + 2 * dist_m / WALK

# ── Producción diaria por trabajador ───────────────────────────────────────
WOOD_PER_DAY = WORK_S / trip(6.0, 18) * 1.6          # ~1.6 troncos por tala (pino/roble mezclados)
STONE_PER_DAY = WORK_S / trip(20.0, 22) * 2.0
BERRY_PER_DAY = WORK_S / trip(4.0, 14) * 2.0
CHARCOAL_PER_DAY = WORK_S / 15.0 * 0.85               # 15 s por carbón, 15 % en acarreos
SALT_PER_DAY = WORK_S / 25.0 * 0.85                   # 25 s por 2 sales, 5 % cristal
HUNGER_PER_DAY = [39.0, 39.0, 40.0, 45.0]             # base 0.13/s despierto, ×1.15 invierno
MEAL_HOME = 25.0                                      # VillagerFood.gd:54 (plano)
NUTRITION = {"berries": 20, "vegetable": 30, "smoked_meat": 60, "bread": 50, "pumpkin": 40, "wheat": 35, "raw_meat": 40}
SPOIL_DAYS = {"berries": 10, "vegetable": 18, "smoked_meat": 60, "bread": 12, "pumpkin": 30, "wheat": 60, "raw_meat": 8}
SPOIL_SEASON = [1.0, 1.5, 1.2, 0.6]                   # FoodManager3D.gd:33
EATEN_FROM_GRANARY = {"berries", "vegetable", "smoked_meat", "bread", "raw_meat"}   # FoodManager3D.gd:8 (sin calabaza ni trigo)

## Lo que cambió el 2026-12-01 (reglas "arregladas"):
CAPS = {"actuales":   {"lumberjack": 2, "miner": 2, "forager": 2, "farm": 3},
        "arregladas": {"lumberjack": 4, "miner": 3, "forager": 3, "farm": 4}}      # BuildingData3D.gd max_count
BERRY_PATCHES = {"actuales": 2, "arregladas": 6}                                    # WorldPopulator.gd target_patches
SPRING_BERRIES = {"actuales": 0.25, "arregladas": 0.50}                              # BerryPatchManager.SEASON_YIELD
STOCK_CAP = {"actuales": {"charcoal": 500, "salt": 400}, "arregladas": {"charcoal": 60, "salt": 60}}  # CrafterState.STOCK_TARGET

class Sim:
    def __init__(self, rules):
        self.rules = rules
        self.rng = random.Random(7)
        self.day = 1
        self.pop = 8
        self.adults = 8
        self.babies = []                                 # días que les faltan para trabajar
        self.housing = 0
        self.food = {"smoked_meat": 25 + 45 * 0, "bread": 25, "berries": 0, "vegetable": 0, "pumpkin": 0, "wheat": 0, "raw_meat": 0}
        self.wood = 60 + 60
        self.stone = 40 + 40
        self.charcoal = 0
        self.salt = 0
        self.crystals = 0
        self.lighthouse_lit = False
        self.lighthouse_built = False
        self.buildings = {"lumberjack": 0, "miner": 0, "forager": 0, "farm": 0, "storehouse": 0, "granary": 0,
                          "kiln": 0, "saltworks": 0, "hut": 0, "house": 0}
        self.jobs = {}
        self.plots = []                                  # fertilidad de cada parcela
        self.berry_patches = [self.rng.choice([60, 120, 200]) for _ in range(BERRY_PATCHES[rules])]
        self.berry_left = [0] * len(self.berry_patches)
        self.dead = 0
        self.hungry_days = 0
        self.log = []

    # ── Construcción (política del jugador) ──
    def try_build(self, kind, wood, stone):
        if self.wood >= wood and self.stone >= stone:
            self.wood -= wood; self.stone -= stone
            self.buildings[kind] += 1
            return True
        return False

    def player_turn(self):
        b = self.buildings
        # Primero techo para todos (choza 5 madera, 2 lugares; casa 10+5, 4 lugares)
        # Casas nuevas solo con la despensa holgada (un jugador no invita gente a pasar
        # hambre): una semana de comida por cabeza, o el techo que falta a los que ya están.
        food_days = sum(self.food.values()) / max(1, self.pop) / 1.2
        target_housing = self.pop + 2 if (food_days > 7 or self.housing < self.pop) else self.housing
        while self.housing < target_housing:
            if self.try_build("house", 10, 5): self.housing += 4
            elif self.try_build("hut", 5, 0): self.housing += 2
            else: break
        cap = CAPS[self.rules]
        want = {"lumberjack": min(cap["lumberjack"], 1 + self.pop // 8),
                "forager": min(cap["forager"], 1 + self.pop // 12),
                "miner": min(cap["miner"], 1 + self.pop // 14),
                "farm": min(cap["farm"], self.pop // 7)}
        costs = {"lumberjack": (8, 0), "forager": (6, 2), "miner": (10, 5), "farm": (12, 4)}
        for k in ["lumberjack", "forager", "farm", "miner"]:
            if b[k] < want[k] and self.try_build(k, *costs[k]) and k == "farm":
                self.plots += [100.0] * 16
        if b["storehouse"] < 1: self.try_build("storehouse", 18, 8)
        if b["granary"] < 1 and self.pop >= 10: self.try_build("granary", 15, 5)
        if not self.lighthouse_built and b["storehouse"] and self.try_build("storehouse", 0, 0):
            b["storehouse"] -= 1
        if not self.lighthouse_built and self.wood >= 60 and self.stone >= 120 and b["storehouse"]:
            self.wood -= 60; self.stone -= 120; self.lighthouse_built = True
        if self.lighthouse_built and b["kiln"] < 1: self.try_build("kiln", 12, 8)
        if self.lighthouse_built and b["saltworks"] < 1: self.try_build("saltworks", 20, 6)

    def assign_jobs(self):
        b = self.buildings
        free = self.adults - 1                           # uno queda de constructor
        want = [("forager", b["forager"] * 2), ("farm", b["farm"] * 2), ("lumberjack", b["lumberjack"] * 2),
                ("miner", b["miner"]), ("kiln", b["kiln"]), ("saltworks", b["saltworks"])]
        self.jobs = {}
        # Reparto en rondas: uno por oficio hasta acabar
        for rnd in range(3):
            for k, cap in want:
                if free <= 0: break
                if self.jobs.get(k, 0) < cap and self.jobs.get(k, 0) == rnd:
                    self.jobs[k] = self.jobs.get(k, 0) + 1; free -= 1

    # ── Un día ──
    def step(self):
        s = season_of(self.day)
        if (self.day - 1) % SEASON_DAYS == 0:
            mult = [SPRING_BERRIES[self.rules], 1.0, 0.6, 0.0][s]   # BerryPatchManager.gd:18
            self.berry_left = [int(p * mult) for p in self.berry_patches]
        self.player_turn()
        self.assign_jobs()
        j = self.jobs
        # Producción
        self.wood += j.get("lumberjack", 0) * WOOD_PER_DAY
        self.stone += j.get("miner", 0) * STONE_PER_DAY
        want_b = j.get("forager", 0) * BERRY_PER_DAY
        got = 0.0
        for i in range(len(self.berry_left)):
            take = min(self.berry_left[i], want_b - got)
            self.berry_left[i] -= take; got += take
        self.food["berries"] += got
        self._farm(s, j.get("farm", 0))
        if self.lighthouse_built:
            burn = 0 if self.crystals > 0 else 10
            k = j.get("kiln", 0)
            make = min(k * CHARCOAL_PER_DAY, self.wood / 3.0, max(0.0, STOCK_CAP[self.rules]["charcoal"] - self.charcoal + burn))
            self.wood -= make * 3; self.charcoal += make
            if self.crystals == 0:
                self.lighthouse_lit = self.charcoal >= burn
                if self.lighthouse_lit: self.charcoal -= burn
            sw = j.get("saltworks", 0)
            crafts = min(sw * SALT_PER_DAY, self.wood, max(0.0, (STOCK_CAP[self.rules]["salt"] - self.salt) / 2.0))
            self.wood -= crafts; self.salt += crafts * 2
            for _ in range(int(crafts)):
                if self.rng.random() < 0.05: self.crystals += 1
            if self.crystals: self.lighthouse_lit = True
        # Calefacción (solo con las reglas arregladas: la leña de la casa se quema)
        # Calefacción (HeatingSystem): otoño 1, invierno 3 de leña por casa ocupada y día
        if self.rules == "arregladas" and s in (2, 3):
            homes = math.ceil(self.pop / 4)
            need = homes * (1 if s == 2 else 3)
            self.cold_homes = max(0, need - int(self.wood)) // max(1, (1 if s == 2 else 3))
            self.wood = max(0.0, self.wood - need)
        self._eat(s)
        self._spoil(s)
        self._grow()
        self.day += 1

    def _farm(self, s, farmers):
        if farmers == 0 or not self.plots: return
        crop = {0: ("vegetable", 2, 3.0, 5), 1: ("pumpkin", 4, 1.5, 10), 2: ("vegetable", 2, 3.0, 6), 3: None}[s]
        if crop is None: return
        food, days, yld, fert_cost = crop
        if s == 0 and self.food.get("wheat", 0) < 30:
            food, days, yld, fert_cost = ("wheat", 3, 4.0, 8)
        # Un granjero atiende ~10 parcelas por día de punta a punta (labrar, sembrar, regar y cosechar)
        plots = min(len(self.plots), farmers * 10)
        harvested = 0.0
        for i in range(plots):
            f = self.plots[i]
            if f < 15:                                   # agotada: barbecho
                if self.rules == "arregladas": self.plots[i] = f + 2 * days
                continue
            factor = max(0.5, min(1.0, f / 100.0))
            harvested += yld * factor / days
            self.plots[i] = f - fert_cost / days
            if self.rules == "arregladas" and self.plots[i] < 40 and self.rng.random() < 0.25:
                self.plots[i] += 6                       # rotación con barbecho real
        self.food[food] = self.food.get(food, 0) + harvested

    def _eat(self, s):
        need = self.pop * HUNGER_PER_DAY[s]
        edible = EATEN_FROM_GRANARY | ({"pumpkin", "wheat"} if self.rules == "arregladas" else set())
        # La mitad de las comidas en casa (+25 plano) y la mitad del granero (nutrición)
        order = ["raw_meat", "berries", "vegetable", "bread", "pumpkin", "smoked_meat", "wheat"]
        got = 0.0
        for kind in order:
            if kind not in edible: continue
            while got < need and self.food.get(kind, 0) >= 1:
                self.food[kind] -= 1
                got += (MEAL_HOME + NUTRITION[kind]) / 2.0
        if got < need * 0.6:
            self.hungry_days += 1
            if self.hungry_days >= 3 and self.pop > 0:
                lost = max(1, int(self.pop * 0.15))
                self.pop -= lost; self.adults = max(0, self.adults - lost); self.dead += lost
        else:
            self.hungry_days = 0

    def _spoil(self, s):
        salt_ok = self.salt >= math.ceil(sum(self.food.values()) / 20)
        if salt_ok: self.salt -= math.ceil(sum(self.food.values()) / 20)
        for k, v in self.food.items():
            p = (1.0 / SPOIL_DAYS[k]) * SPOIL_SEASON[s] * 0.6 * (0.3 if salt_ok else 1.0)
            self.food[k] = v * (1 - p)

    def _grow(self):
        # Llegadas: 35 % por día de 2 aldeanos si hay 2 lugares libres y están contentos
        food_days = sum(self.food.values()) / max(1, self.pop) / 1.2
        happy = self.hungry_days == 0 and food_days > 2
        if happy and self.housing - self.pop >= 2 and self.rng.random() < 0.35:
            self.pop += 2; self.adults += 2
        # Nacimientos: 0,8 %/día por mujer, embarazo de 30 días, 405 días hasta trabajar
        women = self.pop // 2
        for _ in range(women):
            # Reglas nuevas: lugar en la casa y despensa para 3 días por persona
            room = self.rules == "actuales" or (self.housing > self.pop and food_days >= 3.0)
            if room and self.rng.random() < 0.008 * (1.5 if happy else 1.0):
                self.babies.append(30 + 405)
        nb = []
        for d in self.babies:
            d -= 1
            if d == 405: self.pop += 1
            if d <= 0: self.adults += 1
            else: nb.append(d)
        self.babies = nb

    def snapshot(self):
        f = sum(self.food.values())
        return dict(dia=self.day, est=["prim", "ver", "oto", "inv"][season_of(self.day)], pob=self.pop, adultos=self.adults,
                    casa=self.housing, comida=round(f), dias_de_comida=round(f / max(1, self.pop) / 1.2, 1),
                    madera=round(self.wood), piedra=round(self.stone), carbon=round(self.charcoal),
                    faro="sí" if self.lighthouse_lit else "no", parcelas_vivas=sum(1 for p in self.plots if p >= 15),
                    muertos=self.dead)

def run(rules):
    sim = Sim(rules)
    rows = []
    for _ in range(DAYS):
        sim.step()
        rows.append(sim.snapshot())
    return rows

if __name__ == "__main__":
    rows = run(RULES)
    keys = list(rows[0].keys())
    if CSV:
        print(",".join(keys))
        for r in rows: print(",".join(str(r[k]) for k in keys))
    else:
        print("Reglas:", RULES)
        print("  ".join("%-6s" % k[:6] for k in keys))
        for r in rows:
            if r["dia"] % 7 == 1 or r["dia"] == DAYS + 1:
                print("  ".join("%-6s" % str(r[k])[:6] for k in keys))
