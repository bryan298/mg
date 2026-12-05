class_name Fight
extends RefCounted
## La pelea con los lobos (paso 12c; docs/ALDEANOS.md 5.21; investigación en
## docs/investigacion/amenazas_salud.md). Puro, con su semilla y una prueba de distribución.
##
## Lo que tiene que salir (decidido en 5.21): un lobo contra un desarmado lo deja herido o caído, casi
## nunca muerto en el acto; un jabalí no mata a cinco; lo letal es quedar caído sin que nadie lo levante.
## No sale de un azar suelto sino de la aritmética:
##   - el lobo corre mucho más que un aldeano (5,5 contra 1,5 m/s): huyendo no se le escapa nadie. Lo que
##     salva es que primero ACECHA despacio (da tiempo a ver y correr a una casa si se lo ve a tiempo) y que
##     no persigue más allá de su territorio (LEASH);
##   - muerde cada BITE_S s con una chance de acertar y un daño chico;
##   - SUELTA AL CAÍDO: con la vida en FALLEN o menos, la presa ya no se defiende y la manada se vuelve.
##     Por eso casi nadie muere en el acto: queda caído, y muere solo si nadie lo levanta (PeopleSim).
## El que tiene el hacha (o el pico, o la pala) en la mano se defiende a golpes; el lobo que queda con poca
## vida (WOLF_FLEE) huye a su guarida. Los números son PROPUESTOS y se miden con el año emulado.

const WOLF_HP: float = 50.0
const WOLF_FLEE: float = 18.0      ## con tanta vida o menos, el lobo huye a su guarida
const BITE_S: float = 1.3          ## s de juego entre mordida y mordida
const BITE_HIT: float = 0.72
const BITE_HIT_RUN: float = 0.5    ## al que corre le cuesta más morder (la presa que se mueve)
const BITE_MIN: float = 8.0
const BITE_MAX: float = 13.0
const SWING_S: float = 1.6         ## s entre hachazo y hachazo
const SWING_HIT: float = 0.55
const SWING_MIN: float = 13.0
const SWING_MAX: float = 19.0
const ARROW_DMG: float = 30.0      ## una flecha del cazador (dos voltean a un lobo)
const FALLEN: float = 22.0         ## con tanta vida o menos, cae: no puede más (y los lobos lo sueltan)
const REACH: float = 1.4           ## m: a esta distancia muerde (y lo alcanzan los golpes)

## Una mordida (pura con su azar): el daño, 0 si erró.
static func bite(rng: RandomNumberGenerator, running: bool = false) -> float:
	if rng.randf() >= (BITE_HIT_RUN if running else BITE_HIT): return 0.0
	return rng.randf_range(BITE_MIN, BITE_MAX)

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
		"pelear": return true
	return false

## Una pelea entera de `wolves` lobos con una persona (pura con su azar), para la prueba de distribución.
## `armed`: si se defiende; `chase_s`: cuántos s la persiguen antes de llegar a donde la sueltan (el borde
## del territorio o la puerta de una casa) si huye. Devuelve {vida, caido, lobos_heridos, lobos_muertos, s}.
static func simulate(wolves: int, armed: bool, chase_s: float, rng: RandomNumberGenerator, health := 100.0) -> Dictionary:
	var hp: Array = []
	for i in wolves: hp.append(WOLF_HP)
	var next_bite: Array = []
	for i in wolves: next_bite.append(rng.randf_range(0.0, BITE_S))   # no muerden todos a la vez
	var next_swing := SWING_S * 0.5
	var t := 0.0
	var dt := 0.1
	var limit: float = INF if armed else chase_s
	while t < 120.0 and t < limit:
		t += dt
		var active := 0
		for i in wolves:
			if float(hp[i]) <= WOLF_FLEE: continue   # huyó
			active += 1
			if t >= float(next_bite[i]):
				next_bite[i] = float(next_bite[i]) + BITE_S
				health -= bite(rng, not armed)   # el desarmado corre: le cuesta más morder
				if health <= FALLEN: return {"vida": maxf(health, 0.0), "caido": true, "lobos_heridos": hp.filter(func(h): return float(h) < WOLF_HP).size(), "lobos_muertos": hp.filter(func(h): return float(h) <= 0.0).size(), "s": t}
		if active == 0: break
		if armed and t >= next_swing:
			next_swing += SWING_S
			# Le pega al lobo que está más entero de los que siguen peleando
			var best := -1
			for i in wolves:
				if float(hp[i]) > WOLF_FLEE and (best < 0 or float(hp[i]) > float(hp[best])): best = i
			if best >= 0: hp[best] = float(hp[best]) - swing(rng)
	return {"vida": health, "caido": health <= FALLEN, "lobos_heridos": hp.filter(func(h): return float(h) < WOLF_HP).size(), "lobos_muertos": hp.filter(func(h): return float(h) <= 0.0).size(), "s": t}
