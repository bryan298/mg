class_name Fight
extends RefCounted
## La pelea con los lobos (paso 12c; docs/ALDEANOS.md 5.21; investigación en
## docs/investigacion/amenazas_salud.md). Puro, con su semilla y una prueba de distribución.
##
## Lo que tiene que salir (5.21, y 5.24 desde el 6-dic): un lobo contra un desarmado lo deja herido o
## caído, y alguna vez muerto; una manada de tres que lo voltea lo mata la mitad de las veces; un jabalí
## no mata a cinco; el caído que sueltan muere si nadie lo levanta.
## No sale de un azar suelto sino de la aritmética:
##   - el lobo corre mucho más que un aldeano (5,5 contra 1,5 m/s): huyendo no se le escapa nadie. Lo que
##     salva es que primero ACECHA despacio (da tiempo a ver y correr a una casa si se lo ve a tiempo) y que
##     no persigue más allá de su territorio (LEASH);
##   - muerde cada BITE_S s con una chance de acertar y un daño chico;
##   - con la vida en FALLEN o menos, la presa cae. Hasta el 6-dic la manada la soltaba siempre (nadie
##     moría en el acto). El usuario la quiso letal: ahora la REMATA con una chance que crece con los
##     lobos que la atacan (FINISH: 10, 25 y 50 %) y, si no, la deja a punto de morir (NEAR_DEATH): muere si
##     nadie la levanta en unas horas (PeopleSim). Al que pelea con la herramienta no lo rematan nunca.
## El que tiene el hacha (o el pico, o la pala) en la mano se defiende a golpes; el lobo que queda con poca
## vida (WOLF_FLEE) huye a su guarida. Los números son PROPUESTOS y se miden con el año emulado.
##
## El jabalí (12c-2): casi el doble de vida que un lobo y un colmillazo más fuerte y más lento (Farthest
## Frontier: 210 de vida y 45 cada 0,8 s, contra 80–135 y 28 cada 0,6 s del lobo; acá, escalado como el
## lobo). No ataca de entrada: GRUÑE primero (GRUNT_M) y carga solo si el otro se le sigue acercando
## (CHARGE_M) o no se va (GRUNT_S); no persigue más allá de su territorio y suelta al caído. Contra un
## jabalí nadie se planta con el hacha: se aleja (la prueba de distribución, test_jabali: plantado, cae la mitad de las veces);
## pelearlo es cosa del cazador, con el arco desde lejos y, si lo alcanza, de cerca retrocediendo (Hunting.CLOSE_*).

const WOLF_HP: float = 50.0
const WOLF_FLEE: float = 18.0      ## con tanta vida o menos, el lobo huye a su guarida
const BITE_S: float = 1.15         ## s de juego entre mordida y mordida (1,3 hasta el 6-dic: el usuario los quiso más peligrosos, en un punto intermedio)
const BITE_HIT: float = 0.72
const BITE_HIT_RUN: float = 0.5    ## al que corre le cuesta más morder (la presa que se mueve)
const BITE_MIN: float = 8.0
const BITE_MAX: float = 13.0
const SWING_S: float = 1.6         ## s entre hachazo y hachazo
const SWING_HIT: float = 0.55
const SWING_MIN: float = 13.0
const SWING_MAX: float = 19.0
const ARROW_DMG: float = 30.0      ## una flecha del cazador (dos voltean a un lobo)
const FALLEN: float = 22.0         ## con tanta vida o menos, cae: no puede más (y los lobos lo rematan o lo sueltan)
## Rematar al caído (decisión del usuario, 6-dic): la manada que voltea a un desarmado lo mata con una
## chance que crece con los lobos que lo atacan (1, 2, 3 o más); al que pelea con la herramienta no lo
## rematan nunca. Al que sueltan lo dejan a punto de morir (NEAR_DEATH): unas 5 horas para levantarlo.
const FINISH := [0.0, 0.10, 0.25, 0.50]
const NEAR_DEATH: float = 10.0
const REACH: float = 1.4           ## m: a esta distancia muerde (y lo alcanzan los golpes)
const LUNGE: float = 1.8           ## m: a la presa que huye la alcanza de un salto. Sin esto, el lobo que la
                                   ## perseguía apuntaba a donde estaba hace un momento y se quedaba a 1,5 m:
                                   ## al que corría no lo mordían NUNCA (sonda_lobos, 6-dic; Fight.simulate sí)

const BOAR_HP: float = 90.0
const BOAR_FLEE: float = 20.0      ## con tanta vida o menos, el jabalí huye a su guarida
const TUSK_S: float = 1.8          ## s entre colmillazo y colmillazo
const TUSK_HIT: float = 0.65
const TUSK_HIT_RUN: float = 0.5
const TUSK_MIN: float = 14.0
const TUSK_MAX: float = 20.0
const GRUNT_M: float = 12.0        ## a esta distancia gruñe al que se acerca (la advertencia)
const CHARGE_M: float = 6.0        ## más cerca que esto, carga
const GRUNT_S: float = 6.0         ## gruñendo tanto sin que el otro se vaya, carga

## La vida de cada especie que pelea, y con cuánta huye (puro).
static func hp_of(especie: String) -> float:
	return BOAR_HP if especie == "jabali" else WOLF_HP
static func flee_hp(especie: String) -> float:
	return BOAR_FLEE if especie == "jabali" else WOLF_FLEE

## Un colmillazo (puro con su azar): el daño, 0 si erró.
static func tusk(rng: RandomNumberGenerator, running: bool = false) -> float:
	if rng.randf() >= (TUSK_HIT_RUN if running else TUSK_HIT): return 0.0
	return rng.randf_range(TUSK_MIN, TUSK_MAX)

## Una mordida (pura con su azar): el daño, 0 si erró.
static func bite(rng: RandomNumberGenerator, running: bool = false) -> float:
	if rng.randf() >= (BITE_HIT_RUN if running else BITE_HIT): return 0.0
	return rng.randf_range(BITE_MIN, BITE_MAX)

## La chance de que la manada remate al que cayó (pura): `pack`, los lobos que lo atacan; `armed`, si
## peleaba con la herramienta (a ése no).
static func finish_chance(pack: int, armed: bool) -> float:
	if armed or pack <= 0: return 0.0
	return float(FINISH[mini(pack, FINISH.size() - 1)])

## ¿Lo rematan? (pura con su azar; sin chance no gasta el azar).
static func finishes(rng: RandomNumberGenerator, pack: int, armed: bool) -> bool:
	var c := finish_chance(pack, armed)
	return c > 0.0 and rng.randf() < c

## Un golpe con la herramienta (puro con su azar): el daño, 0 si erró.
static func swing(rng: RandomNumberGenerator) -> float:
	if rng.randf() >= SWING_HIT: return 0.0
	return rng.randf_range(SWING_MIN, SWING_MAX)

## ¿Puede defenderse? (pura): adulto, sin estar caído, con el hacha, el pico, la pala o el martillo en la
## mano (lo que está haciendo ahora). Los demás huyen a una casa.
static func armed_step(st: Dictionary) -> bool:
	match String(st.get("k", "")):
		"trabajar": return String(st.get("anim", "")) == "talar"   # talar o picar: el hacha o el pico
		"partir", "construir": return true
		"enterrar": return int(st.get("lugar", -1)) >= 0           # la pala
		"apisonar": return true                                     # la pala del camino (13a)
		"pelear": return true
	return false

## Una pelea entera de `wolves` lobos (o jabalíes, con `especie`) con una persona (pura con su azar), para
## la prueba de distribución. `armed`: si se defiende; `chase_s`: cuántos s la persiguen antes de llegar a
## donde la sueltan (el borde del territorio o la puerta de una casa) si huye. Devuelve {vida, caido,
## muerto (lo remataron, 6-dic), lobos_heridos, lobos_muertos, s} (los "lobos" son los animales, de la especie que sean).
static func simulate(wolves: int, armed: bool, chase_s: float, rng: RandomNumberGenerator, health := 100.0, especie := "lobo") -> Dictionary:
	var boar := especie == "jabali"
	var full := hp_of(especie)
	var flee := flee_hp(especie)
	var every := TUSK_S if boar else BITE_S
	var hp: Array = []
	for i in wolves: hp.append(full)
	var next_bite: Array = []
	for i in wolves: next_bite.append(rng.randf_range(0.0, every))   # no muerden todos a la vez
	var next_swing := SWING_S * 0.5
	var t := 0.0
	var dt := 0.1
	var limit: float = INF if armed else chase_s
	while t < 120.0 and t < limit:
		t += dt
		var active := 0
		for i in wolves:
			if float(hp[i]) <= flee: continue   # huyó
			active += 1
			if t >= float(next_bite[i]):
				next_bite[i] = float(next_bite[i]) + every
				health -= tusk(rng, not armed) if boar else bite(rng, not armed)   # el desarmado corre: le cuesta más morder
				if health <= FALLEN:
					var dead := not boar and finishes(rng, hp.filter(func(h): return float(h) > flee).size(), armed)   # la manada entera (los que no huyeron) lo remata (6-dic); el jabalí suelta siempre
					if not boar and not dead: health = minf(health, NEAR_DEATH)   # o lo deja a punto de morir
					return {"vida": 0.0 if dead else maxf(health, 0.0), "caido": true, "muerto": dead, "lobos_heridos": hp.filter(func(h): return float(h) < full).size(), "lobos_muertos": hp.filter(func(h): return float(h) <= 0.0).size(), "s": t}
		if active == 0: break
		if armed and t >= next_swing:
			next_swing += SWING_S
			# Le pega al lobo que está más entero de los que siguen peleando
			var best := -1
			for i in wolves:
				if float(hp[i]) > flee and (best < 0 or float(hp[i]) > float(hp[best])): best = i
			if best >= 0: hp[best] = float(hp[best]) - swing(rng)
	return {"vida": health, "caido": health <= FALLEN, "muerto": false, "lobos_heridos": hp.filter(func(h): return float(h) < full).size(), "lobos_muertos": hp.filter(func(h): return float(h) <= 0.0).size(), "s": t}
