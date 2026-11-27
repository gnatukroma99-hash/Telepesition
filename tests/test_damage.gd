extends "res://tests/test_case.gd"
## Damage formula, type effectiveness, STAB / anti-element bonuses, crits and accuracy.


func _f(p: Dictionary) -> Dictionary:
	return BattleRules.make_fighter(p)


func test_formula_matches_spec() -> void:
	var a: Dictionary = _f(with_passives(founder(0)))
	var d: Dictionary = _f(with_passives(founder(1)))
	var lvl: float = float(a["p"]["lvl"])
	var def: float = float(d["st"][2])
	var hoof: Dictionary = skill("hoof")
	var want: float = (
		((2.0 * lvl / 5.0 + 2.0) * float(hoof["pw"]) * float(a["st"][1]) / def) / 48.0 + 3.0
	)
	near(BattleRules.base_damage(a, d, hoof), want, 0.01, "physical formula (Сила), neutral skill")
	var wave: Dictionary = skill("water_hit")
	var want_m: float = (
		((2.0 * lvl / 5.0 + 2.0) * float(wave["pw"]) * float(a["st"][3]) / def) / 48.0 + 3.0
	)
	want_m *= BattleRules.damage_mult(a, d, wave)
	near(BattleRules.base_damage(a, d, wave), want_m, 0.01, "magic formula uses Магия")


func test_type_effectiveness_counts_once() -> void:
	var a: Dictionary = _f(with_passives(founder(0)))
	var fire_hit: Dictionary = skill("fire_hit")
	var leaf: Dictionary = _f(with_passives(founder(2)))
	var water: Dictionary = _f(with_passives(founder(1)))
	near(BattleRules.damage_mult(a, leaf, fire_hit), 2.0, 0.001, "Пламя vs pure Флора = x2")
	near(BattleRules.damage_mult(a, water, fire_hit), 0.5, 0.001, "Пламя vs pure Вода = x0.5")
	var hyb: Dictionary = with_passives(founder(2))
	hyb["e2"] = 4
	near(BattleRules.damage_mult(a, _f(hyb), fire_hit), 4.0, 0.001, "Пламя vs Флора+Лёд = x4")
	near(BattleRules.damage_mult(a, leaf, skill("hoof")), 1.0, 0.001, "neutral skill = x1")


func test_stab_and_vs_bonuses() -> void:
	var leaf: Dictionary = _f(with_passives(founder(2)))
	var water: Dictionary = _f(with_passives(founder(1)))
	var fire_hit: Dictionary = skill("fire_hit")
	var plain: Dictionary = _f(with_passives(founder(0)))
	var stab: Dictionary = _f(with_passives(founder(0), ["s_stab"]))
	var vs: Dictionary = _f(with_passives(founder(0), ["s_vs_leaf"]))
	var both: Dictionary = _f(with_passives(founder(0), ["s_stab", "s_vs_leaf"]))
	var base: float = BattleRules.damage_mult(plain, leaf, fire_hit)
	near(BattleRules.damage_mult(stab, leaf, fire_hit), base * 1.18, 0.001, "s_stab +18%")
	near(BattleRules.damage_mult(vs, leaf, fire_hit), base * 1.25, 0.001, "s_vs_leaf +25%")
	near(BattleRules.damage_mult(both, leaf, fire_hit), base * 1.18 * 1.25, 0.001, "stacking")
	var plain_w: float = BattleRules.damage_mult(plain, water, fire_hit)
	near(BattleRules.damage_mult(vs, water, fire_hit), plain_w, 0.001, "s_vs_leaf vs Вода: none")
	near(BattleRules.damage_mult(stab, leaf, skill("hoof")), 1.0, 0.001, "s_stab: no neutral")
	var ratio: float = (
		BattleRules.base_damage(stab, leaf, fire_hit) / BattleRules.base_damage(plain, leaf, fire_hit)
	)
	near(ratio, 1.18, 0.001, "s_stab reaches the damage")


func test_crit_and_accuracy_numbers() -> void:
	var plain: Dictionary = _f(with_passives(founder(0)))
	var crit: Dictionary = _f(with_passives(founder(0), ["s_crit"]))
	var acc: Dictionary = _f(with_passives(founder(0), ["s_acc"]))
	near(BattleRules.crit_chance(plain), 0.06, 0.0001, "base crit 6%")
	near(BattleRules.crit_chance(crit), 0.20, 0.0001, "s_crit: 6% + 14%")
	near(BattleRules.hit_chance(plain, skill("earth_hit")), 0.90, 0.0001, "acc 90")
	near(BattleRules.hit_chance(plain, skill("star_hit")), 0.88, 0.0001, "acc 88")
	near(BattleRules.hit_chance(acc, skill("star_hit")), 1.0, 0.0001, "s_acc +12%, max 100%")
	near(BattleRules.hit_chance(plain, skill("hoof")), 1.0, 0.0001, "acc 100")


func test_crits_and_misses_in_play() -> void:
	var n: int = 3000
	var crits: int = 0
	var hits: int = 0
	var misses: int = 0
	var crit_sum: float = 0.0
	var norm_sum: float = 0.0
	for i in n:
		var a: Dictionary = _f(with_passives(founder(9)))
		var d: Dictionary = _f(with_passives(founder(6)))
		d["hp"] = 100000
		d["max"] = 100000
		var evs: Array = BattleRules.resolve_skill(a, d, skill("star_hit"), make_rng(1000 + i))
		misses += events_of(evs, "miss").size()
		for ev in events_of(evs, "hit"):
			hits += 1
			if bool(ev["crit"]):
				crits += 1
				crit_sum += float(ev["dmg"])
			else:
				norm_sum += float(ev["dmg"])
	near(float(misses) / float(n), 0.12, 0.025, "«Сверхновая» (acc 88) misses ≈12%")
	near(float(crits) / maxf(1.0, float(hits)), 0.06, 0.02, "crit rate ≈6%")
	if crits > 0 and hits > crits:
		var crit_avg: float = crit_sum / float(crits)
		var norm_avg: float = norm_sum / float(hits - crits)
		near(crit_avg / norm_avg, 1.5, 0.12, "crit deals x1.5")
