class_name BattleRules
extends RefCounted
## Pure battle rules: no nodes, no awaits, no GameData writes;
## all randomness goes through the rng argument.
##
## Event dictionaries returned by resolve_skill / end_of_turn / resolve_turn:
## Every event contains "type" (String) and "text" (Russian log line) plus fields:
## - "skip":       {who: "a"|"d", reason: "freeze"|"stun"}
## - "miss":       {who: "a"}
## - "dodge":      {who: "d"}
## - "hit":        {dmg: int, crit: bool, mult: float, skill_e: int}
## - "heal":       {who: "a"|"d", amount: int}
## - "thorns":     {dmg: int} (returned to attacker on physical hits)
## - "drain":      {amount: int} (healed by attacker from skill drain)
## - "status":     {who: "a"|"d", status: String, turns: int}
## - "status_end": {who: "self"|"other", status: String}
## - "cleanse":    {who: "self"|"other", status: String}
## - "dot":        {who: "self"|"other", dmg: int}
## - "regen":      {who: "self"|"other", amount: int}
## - "break":      {who: "d", def_mod: float}
## - "mega":       {id: String, text: String} (+ optional who/dmg/amount)
## - "revive":     {who: "d"}
## - "swap":       {side: "pl"|"en"} (from check_faints)
## - "ult":        {id: String, name: String, who: "a"} (a Supreme Legend's ultimate starts;
##                 its hits follow as "hit" events with "ult": true, "hit_index": int)
## In resolve_turn events are additionally tagged with "phase" ("skill"|"eot"),
## "actor" ("pl"|"en") and "target" ("en"|"pl") so BattleArena can replay them.

const CRIT_BASE: float = 0.06
const CRIT_PASSIVE: float = 0.14
const CRIT_MULT: float = 1.5
const THORNS_PCT: float = 0.18
const CLEANSE_CH: float = 0.45
const BREAK_CH: float = 0.30
const STAB_BONUS: float = 0.18
const VS_BONUS: float = 0.25
const ACC_BONUS: float = 0.12

const FREEZE_SKIP_CH: float = 0.55
const STUN_SKIP_CH: float = 0.35
const DODGE_CH: float = 0.16
const BREAK_STEP: float = 0.80
const DEF_MOD_MIN: float = 0.40
const TIME_LOOP_MOD: float = 0.65
const STATUS_TURNS_MIN: int = 2
const STATUS_TURNS_MAX: int = 3

## Ultimates (Supreme Legends only): pass ULT_ACTION as the skill index when ult_ready().
const ULT_ACTION: int = 100
const ENERGY_MAX: int = 100
const ENERGY_START: int = 50
const ENERGY_PER_ACTION: int = 20
const ENERGY_PER_HIT_TAKEN: int = 10


static func make_fighter(p: Dictionary, practice: bool = false) -> Dictionary:
	var st: Array = GameData.calc_stats(p)
	var ps: Dictionary = p.get("pass", {})
	var u: Array = ps.get("u", [])
	var m: String = str(ps.get("m", ""))
	var ult: Dictionary = GameData.ULTS.get(GameData.supreme_key(p), {})
	var start_en: int = 0
	if not ult.is_empty():
		if practice:
			start_en = ENERGY_MAX
		elif bool(p.get("boss", false)):
			start_en = 0
		else:
			start_en = ENERGY_START
	return {
		"ult": ult,
		"energy": start_en,
		"p": p,
		"st": st,
		"max": int(st[0]),
		"hp": int(st[0]),
		"status": "",
		"status_turns": 0,
		"skills": GameData.get_skills_for(p),
		"locked": -1,
		"barrier": "u_barrier" in u,
		"first": "u_first" in u,
		"rev": m == "m_immortal",
		"time_loop": m == "m_time",
		"def_mod": 1.0,
		"mag_mod": 1.0,
	}


## Skill dictionary for an action index: the ultimate for ULT_ACTION when ready, otherwise a skill
## (ULT_ACTION without energy falls back to skill 0).
static func action_skill(f: Dictionary, idx: int) -> Dictionary:
	if idx == ULT_ACTION and ult_ready(f):
		return ult_skill(f)
	var skills: Array = f["skills"]
	if idx == ULT_ACTION or idx < 0 or idx >= skills.size():
		return skills[0]
	return skills[idx]


static func ult_ready(f: Dictionary) -> bool:
	var ult: Dictionary = f.get("ult", {})
	return not ult.is_empty() and int(f.get("energy", 0)) >= ENERGY_MAX


## The ultimate as a skill dictionary (k/pw/e of the ULTS entry; "ult": true marks it).
static func ult_skill(f: Dictionary) -> Dictionary:
	var ult: Dictionary = f.get("ult", {})
	var els: Array = ult.get("els", [-1])
	var el0: int = int(els[0]) if not els.is_empty() else -1
	return {
		"id": str(ult.get("id", "")), "n": str(ult.get("n", "")), "e": el0,
		"k": str(ult.get("k", "m")), "pw": int(ult.get("pw", 100)) * int(ult.get("hits", 1)),
		"acc": 100, "pri": 3, "ult": true,
	}


static func has_passive(f: Dictionary, id: String) -> bool:
	var ps: Dictionary = f["p"].get("pass", {})
	return (
		str(ps.get("m", "")) == id
		or (id in ps.get("u", []))
		or (id in ps.get("st", []))
	)


static func apply_oath_locks(a: Dictionary, b: Dictionary) -> void:
	a["locked"] = -1
	b["locked"] = -1
	for pair: Array in [[a, b], [b, a]]:
		if has_passive(pair[0], "m_oath"):
			var bi: int = -1
			var bp: int = -1
			var skills: Array = pair[1]["skills"]
			for i in range(skills.size()):
				var pw: int = int(skills[i]["pw"])
				if pw > bp:
					bp = pw
					bi = i
			pair[1]["locked"] = bi


static func hit_chance(a: Dictionary, sk: Dictionary) -> float:
	var base: float = float(sk.get("acc", 100)) / 100.0
	if has_passive(a, "s_acc"):
		base += ACC_BONUS
	return clampf(base, 0.0, 1.0)


static func crit_chance(a: Dictionary) -> float:
	var ch: float = CRIT_BASE
	if has_passive(a, "s_crit"):
		ch += CRIT_PASSIVE
	return clampf(ch, 0.0, 1.0)


static func type_eff(d: Dictionary, sk: Dictionary) -> float:
	return _element_eff(d, int(sk.get("e", -1)))


static func damage_mult(a: Dictionary, d: Dictionary, sk: Dictionary) -> float:
	var sk_e: int = int(sk.get("e", -1))
	var mult: float = type_eff(d, sk)
	if sk_e >= 0 and has_passive(a, "s_stab"):
		var a_e1: int = int(a["p"]["e1"])
		var a_e2: int = int(a["p"]["e2"])
		if sk_e == a_e1 or sk_e == a_e2:
			mult *= 1.0 + STAB_BONUS
	var d_e1: int = int(d["p"]["e1"])
	var d_e2: int = int(d["p"]["e2"])
	for sp: Dictionary in GameData.PASS_STAT:
		if sp.has("vs") and has_passive(a, str(sp["id"])):
			var vs_e: int = int(sp["vs"])
			if vs_e == d_e1 or vs_e == d_e2:
				mult *= 1.0 + VS_BONUS
	return mult


static func base_damage(a: Dictionary, d: Dictionary, sk: Dictionary) -> float:
	if str(sk.get("k", "p")) == "s" or int(sk.get("pw", 0)) <= 0:
		return 0.0
	var is_ult: bool = bool(sk.get("ult", false))
	var sk_e: int = int(sk.get("e", -1))
	var eff: float = type_eff(d, sk)
	if not is_ult and has_passive(d, "m_eclipse") and sk_e >= 0 and eff < 1.0:
		return 0.0
	var mult: float = _effective_mult(a, d, sk, eff)
	var atk_v: float = float(a["st"][1])
	if str(sk.get("k", "p")) != "p":
		atk_v = maxf(1.0, float(a["st"][3]) * float(a.get("mag_mod", 1.0)))
	var def_v: float = maxf(1.0, float(d["st"][2]) * float(d.get("def_mod", 1.0)))
	var lvl: float = float(a["p"]["lvl"])
	var pw: float = float(sk["pw"])
	var dmg: float = (((2.0 * lvl / 5.0 + 2.0) * pw * atk_v / def_v) / 48.0 + 3.0) * mult
	if has_passive(d, "s_res"):
		dmg *= 0.88
	if has_passive(a, "u_exec") and float(d["hp"]) / maxf(1.0, float(d["max"])) < 0.35:
		dmg *= 1.35
	if has_passive(a, "u_berserk"):
		dmg *= 1.0 + (1.0 - float(a["hp"]) / maxf(1.0, float(a["max"]))) * 0.4
	if has_passive(d, "m_immortal"):
		dmg *= 0.4
	if not is_ult and has_passive(d, "m_oath") and (int(sk["pw"]) <= 55 or int(sk.get("pri", 0)) > 0):
		dmg *= 1.7
	if has_passive(d, "m_summon") and str(d["status"]) in ["stun", "freeze"]:
		dmg *= 1.3
	return dmg


static func choose_ai_skill(me: Dictionary, foe: Dictionary, rng: RandomNumberGenerator) -> int:
	if ult_ready(me):
		return ULT_ACTION
	var skills: Array = me["skills"]
	var locked: int = int(me.get("locked", -1))
	var usable: Array = []
	for i in range(skills.size()):
		if i != locked:
			usable.append(i)
	if usable.is_empty():
		return 0
	var hp_ratio: float = float(me["hp"]) / maxf(1.0, float(me["max"]))
	var weights: Array = []
	var atk_total: float = 0.0
	var heal_indices: Array = []
	for idx_v in usable:
		var idx: int = int(idx_v)
		var sk: Dictionary = skills[idx]
		if str(sk.get("k", "p")) == "s":
			weights.append(0.0)
			heal_indices.append(weights.size() - 1)
		else:
			var exp_dmg: float = base_damage(me, foe, sk) * hit_chance(me, sk)
			if exp_dmg > 0.0:
				if sk.has("drain") and hp_ratio < 0.85:
					exp_dmg *= 1.15
				if sk.has("st") and str(foe["status"]) == "":
					exp_dmg *= 1.0 + float(sk.get("ch", 0.2)) * 0.5
				if exp_dmg >= float(foe["hp"]):
					exp_dmg *= 2.0
			var w: float = exp_dmg * exp_dmg if exp_dmg > 0.0 else 0.01
			weights.append(w)
			atk_total += w
	if int(me["hp"]) < int(me["max"]) and not heal_indices.is_empty():
		var heal_w: float = 0.0
		if hp_ratio < 0.35:
			heal_w = maxf(atk_total * 4.0, 100.0)
		elif hp_ratio < 0.55 and not has_passive(foe, "m_oath"):
			heal_w = atk_total * 0.2
		for hi_v in heal_indices:
			weights[int(hi_v)] = heal_w
	var total: float = 0.0
	for w_v in weights:
		total += float(w_v)
	if total <= 0.0:
		return int(usable[0])
	var roll: float = rng.randf() * total
	for i in range(usable.size()):
		roll -= float(weights[i])
		if roll <= 0.0:
			return int(usable[i])
	return int(usable[usable.size() - 1])


static func a_moves_first(
	a: Dictionary, b: Dictionary, sk_a: Dictionary, sk_b: Dictionary,
	rng: RandomNumberGenerator
) -> bool:
	var ult_a: bool = bool(sk_a.get("ult", false))
	var ult_b: bool = bool(sk_b.get("ult", false))
	if ult_a != ult_b:
		return ult_a
	var pri_a: int = int(sk_a.get("pri", 0)) + (1 if bool(a["first"]) else 0)
	var pri_b: int = int(sk_b.get("pri", 0)) + (1 if bool(b["first"]) else 0)
	if pri_a != pri_b:
		return pri_a > pri_b
	var spd_a: int = int(a["st"][4])
	var spd_b: int = int(b["st"][4])
	if spd_a != spd_b:
		return spd_a > spd_b
	return rng.randf() < 0.5


static func resolve_skill(
	a: Dictionary, d: Dictionary, sk: Dictionary, rng: RandomNumberGenerator
) -> Array:
	var events: Array = []
	if int(a["hp"]) <= 0 or int(d["hp"]) <= 0:
		return events
	var skip_ev: Dictionary = _check_skip(a, rng)
	if not skip_ev.is_empty():
		events.append(skip_ev)
		return events
	if bool(sk.get("ult", false)):
		_resolve_ult(a, d, sk, rng, events)
		return events
	if str(sk.get("k", "p")) == "s":
		_resolve_heal(a, d, sk, events)
		if int(a["hp"]) > 0:
			_add_energy(a, ENERGY_PER_ACTION)
		return events
	if _check_avoid(a, d, sk, rng, events):
		if int(a["hp"]) > 0:
			_add_energy(a, ENERGY_PER_ACTION)
		return events
	_resolve_attack(a, d, sk, rng, events)
	if int(a["hp"]) > 0:
		_add_energy(a, ENERGY_PER_ACTION)
	return events


static func end_of_turn(
	f: Dictionary, other: Dictionary, rng: RandomNumberGenerator
) -> Array:
	var events: Array = []
	if int(f["hp"]) <= 0:
		return events
	var st_id: String = str(f["status"])
	if st_id == "burn" or st_id == "curse":
		var dm: int = maxi(1, int(round(float(f["max"]) * 0.1)))
		if has_passive(f, "m_immortal"):
			dm = int(round(float(dm) * 2.5))
		f["hp"] = maxi(0, int(f["hp"]) - dm)
		var st_n: String = str(GameData.STATUS_NAMES.get(st_id, st_id))
		events.append({
			"type": "dot", "who": "self", "dmg": dm,
			"text": "%s теряет %d HP от «%s»!" % [f["p"]["name"], dm, st_n],
		})
	if int(f["hp"]) > 0 and has_passive(f, "u_regen"):
		var rg: int = maxi(1, int(round(float(f["max"]) * 0.08)))
		f["hp"] = mini(int(f["max"]), int(f["hp"]) + rg)
		events.append({
			"type": "regen", "who": "self", "amount": rg,
			"text": "%s восстанавливает +%d HP!" % [f["p"]["name"], rg],
		})
	var can_summon: bool = (
		int(f["hp"]) > 0 and int(other["hp"]) > 0
		and has_passive(f, "m_summon")
		and not (str(f["status"]) in ["stun", "freeze"])
	)
	if can_summon:
		var md: int = maxi(1, int(round(float(other["max"]) * 0.12)))
		other["hp"] = maxi(0, int(other["hp"]) - md)
		events.append({
			"type": "mega", "id": "m_summon", "who": "other", "dmg": md,
			"text": "Приспешники Ну-Ну атакуют на %d урона!" % md,
		})
	_tick_ailment(f, rng, events)
	return events


static func resolve_turn(
	pl: Dictionary, en: Dictionary, pl_skill_idx: int, en_skill_idx: int,
	rng: RandomNumberGenerator
) -> Array:
	var events: Array = []
	var p_sk: Dictionary = action_skill(pl, pl_skill_idx)
	var e_sk: Dictionary = action_skill(en, en_skill_idx)
	var pl_first: bool = a_moves_first(pl, en, p_sk, e_sk, rng)
	if pl_first:
		_tag_events(events, resolve_skill(pl, en, p_sk, rng), "skill", "pl", "en")
		if int(en["hp"]) > 0:
			_tag_events(events, resolve_skill(en, pl, e_sk, rng), "skill", "en", "pl")
	else:
		_tag_events(events, resolve_skill(en, pl, e_sk, rng), "skill", "en", "pl")
		if int(pl["hp"]) > 0:
			_tag_events(events, resolve_skill(pl, en, p_sk, rng), "skill", "pl", "en")
	_tag_events(events, end_of_turn(pl, en, rng), "eot", "pl", "en")
	_tag_events(events, end_of_turn(en, pl, rng), "eot", "en", "pl")
	return events


static func check_faints(
	pl_team: Array, en_team: Array, pi: int, ei: int
) -> Dictionary:
	var over: bool = false
	var won: bool = false
	var events: Array = []
	if int(en_team[ei]["hp"]) <= 0:
		if ei + 1 < en_team.size():
			ei += 1
			events.append({
				"type": "swap", "side": "en",
				"text": "Соперник выпускает %s!" % en_team[ei]["p"]["name"],
			})
		else:
			over = true
			won = true
	if not over and int(pl_team[pi]["hp"]) <= 0:
		if pi + 1 < pl_team.size():
			pi += 1
			events.append({
				"type": "swap", "side": "pl",
				"text": "Твой выход, %s!" % pl_team[pi]["p"]["name"],
			})
		else:
			over = true
			won = false
	return {"pi": pi, "ei": ei, "over": over, "won": won, "events": events}


static func simulate_battle(
	pl_units: Array, en_units: Array, rng: RandomNumberGenerator,
	max_turns: int = 300
) -> Dictionary:
	var pl_team: Array = []
	var en_team: Array = []
	for u in pl_units:
		pl_team.append(make_fighter(u))
	for u in en_units:
		en_team.append(make_fighter(u))
	if pl_team.is_empty() or en_team.is_empty():
		return {
			"won": en_team.is_empty() and not pl_team.is_empty(),
			"turns": 0,
			"pl_alive": _count_alive(pl_team),
			"en_alive": _count_alive(en_team),
		}
	var pi: int = 0
	var ei: int = 0
	var turns: int = 0
	var over: bool = false
	var won: bool = false
	apply_oath_locks(pl_team[pi], en_team[ei])
	while not over and turns < max_turns:
		turns += 1
		var pl: Dictionary = pl_team[pi]
		var en: Dictionary = en_team[ei]
		var p_idx: int = choose_ai_skill(pl, en, rng)
		var e_idx: int = choose_ai_skill(en, pl, rng)
		resolve_turn(pl, en, p_idx, e_idx, rng)
		var f_res: Dictionary = check_faints(pl_team, en_team, pi, ei)
		pi = int(f_res["pi"])
		ei = int(f_res["ei"])
		over = bool(f_res["over"])
		won = bool(f_res["won"])
		if not over:
			apply_oath_locks(pl_team[pi], en_team[ei])
	return {
		"won": won,
		"turns": turns,
		"pl_alive": _count_alive(pl_team),
		"en_alive": _count_alive(en_team),
	}


static func _effective_mult(
	a: Dictionary, d: Dictionary, sk: Dictionary, eff: float
) -> float:
	var sk_e: int = int(sk.get("e", -1))
	var mult: float = damage_mult(a, d, sk)
	if has_passive(a, "m_eclipse") and eff < 1.5:
		mult = mult / eff * 1.5
	if has_passive(d, "m_eclipse") and sk_e < 0:
		mult *= 2.0
	return mult


static func _check_skip(a: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var st_id: String = str(a["status"])
	if st_id == "freeze" and rng.randf() < FREEZE_SKIP_CH:
		return {
			"type": "skip", "who": "a", "reason": "freeze",
			"text": "%s заморожен и пропускает ход!" % a["p"]["name"],
		}
	if st_id == "stun" and rng.randf() < STUN_SKIP_CH:
		return {
			"type": "skip", "who": "a", "reason": "stun",
			"text": "%s оглушён и пропускает ход!" % a["p"]["name"],
		}
	return {}


static func _resolve_heal(
	a: Dictionary, d: Dictionary, sk: Dictionary, events: Array
) -> void:
	var h: int = maxi(1, int(round(float(a["max"]) * float(sk.get("heal", 0.35)))))
	a["hp"] = mini(int(a["max"]), int(a["hp"]) + h)
	events.append({
		"type": "heal", "who": "a", "amount": h,
		"text": "%s использует «%s» (+%d HP)!" % [a["p"]["name"], sk["n"], h],
	})
	if has_passive(d, "m_oath"):
		var pen: int = maxi(1, int(round(float(a["max"]) * 0.1)))
		a["hp"] = maxi(0, int(a["hp"]) - pen)
		events.append({
			"type": "mega", "id": "m_oath", "who": "a", "dmg": pen,
			"text": "Клятвенная Печать карает %s на %d урона!" % [a["p"]["name"], pen],
		})


static func _check_avoid(
	a: Dictionary, d: Dictionary, sk: Dictionary,
	rng: RandomNumberGenerator, events: Array
) -> bool:
	var hc: float = hit_chance(a, sk)
	if hc < 1.0 and rng.randf() >= hc:
		a["first"] = false
		events.append({
			"type": "miss", "who": "a",
			"text": "%s промахивается навыком «%s»!" % [a["p"]["name"], sk["n"]],
		})
		return true
	if has_passive(d, "u_dodge") and rng.randf() < DODGE_CH:
		a["first"] = false
		events.append({
			"type": "dodge", "who": "d",
			"text": "%s мерцает и уклоняется!" % d["p"]["name"],
		})
		return true
	var sk_e: int = int(sk.get("e", -1))
	var eff: float = type_eff(d, sk)
	if has_passive(d, "m_eclipse") and sk_e >= 0 and eff < 1.0:
		var eh: int = maxi(1, int(round(float(d["max"]) * 0.18)))
		d["hp"] = mini(int(d["max"]), int(d["hp"]) + eh)
		a["first"] = false
		events.append({
			"type": "mega", "id": "m_eclipse", "who": "d",
			"text": "Затмение Экрана поглощает удар!",
		})
		events.append({
			"type": "heal", "who": "d", "amount": eh,
			"text": "%s поглощает энергию (+%d HP)!" % [d["p"]["name"], eh],
		})
		return true
	return false


static func _resolve_attack(
	a: Dictionary, d: Dictionary, sk: Dictionary,
	rng: RandomNumberGenerator, events: Array
) -> void:
	var sk_e: int = int(sk.get("e", -1))
	var eff: float = type_eff(d, sk)
	var disp_mult: float = _effective_mult(a, d, sk, eff)
	var dmg: float = base_damage(a, d, sk) * rng.randf_range(0.88, 1.12)
	if bool(a["first"]):
		dmg *= 1.2
	if bool(d["barrier"]):
		dmg *= 0.5
		d["barrier"] = false
	var is_crit: bool = rng.randf() < crit_chance(a)
	if is_crit:
		dmg *= CRIT_MULT
	var idmg: int = maxi(1, int(round(dmg)))
	a["first"] = false

	var crit_txt: String = " КРИТ!" if is_crit else ""
	events.append({
		"type": "hit", "dmg": idmg, "crit": is_crit, "mult": disp_mult, "skill_e": sk_e,
		"text": "%s бьёт «%s» на %d урона!%s" % [a["p"]["name"], sk["n"], idmg, crit_txt],
	})
	if int(d["hp"]) - idmg <= 0 and bool(d["rev"]):
		d["rev"] = false
		d["hp"] = 1
		events.append({
			"type": "mega", "id": "m_immortal", "who": "d",
			"text": "Бессмертный Кошмар: выжил с 1 HP!",
		})
		events.append({
			"type": "revive", "who": "d",
			"text": "%s выжил с 1 HP! (Уязвим к Ожогу/Проклятию ×2.5)" % d["p"]["name"],
		})
	else:
		d["hp"] = maxi(0, int(d["hp"]) - idmg)

	if int(d["hp"]) > 0:
		_add_energy(d, ENERGY_PER_HIT_TAKEN)
	_apply_on_hit(a, d, sk, idmg, rng, events)


static func _add_energy(f: Dictionary, amount: int) -> void:
	var ult: Dictionary = f.get("ult", {})
	if ult.is_empty() or amount <= 0:
		return
	f["energy"] = mini(ENERGY_MAX, int(f.get("energy", 0)) + amount)


static func _element_eff(d: Dictionary, el: int) -> float:
	var d_e1: int = int(d["p"]["e1"])
	var d_e2: int = int(d["p"]["e2"])
	var dels: Array = [d_e1]
	if d_e2 != d_e1:
		dels.append(d_e2)
	return GameData.eff_of(el, dels)


static func _best_ult_element(d: Dictionary, ult: Dictionary) -> int:
	var els: Array = ult.get("els", [-1])
	if els.is_empty():
		return -1
	var best_e: int = int(els[0])
	var best_eff: float = _element_eff(d, best_e)
	for i in range(1, els.size()):
		var e: int = int(els[i])
		var eff: float = _element_eff(d, e)
		if eff > best_eff:
			best_eff = eff
			best_e = e
	return best_e


static func _resolve_ult(
	a: Dictionary, d: Dictionary, sk: Dictionary,
	rng: RandomNumberGenerator, events: Array
) -> void:
	var ult: Dictionary = a.get("ult", {})
	var ult_id: String = str(ult.get("id", sk.get("id", "")))
	var ult_name: String = str(ult.get("n", sk.get("n", "")))
	var hits: int = maxi(1, int(ult.get("hits", 1)))
	var best_e: int = _best_ult_element(d, ult)
	var hit_pw: int = int(ult.get("pw", sk.get("pw", 100)))
	var hit_k: String = str(ult.get("k", sk.get("k", "m")))
	var hit_sk: Dictionary = {
		"id": ult_id, "n": ult_name, "e": best_e, "k": hit_k,
		"pw": hit_pw, "acc": 100, "pri": 3, "ult": true,
	}
	if ult.has("st") and str(ult["st"]) != "":
		hit_sk["st"] = str(ult["st"])
		hit_sk["ch"] = 1.0

	a["energy"] = 0
	events.append({
		"type": "ult", "id": ult_id, "name": ult_name, "who": "a",
		"text": "%s: «%s»!" % [a["p"]["name"], ult_name],
	})

	var eff: float = _element_eff(d, best_e)
	var disp_mult: float = _effective_mult(a, d, hit_sk, eff)
	var total_dmg: int = 0
	var revived: bool = false
	for hi in range(hits):
		var dmg: float = base_damage(a, d, hit_sk) * rng.randf_range(0.88, 1.12)
		if bool(a["first"]):
			dmg *= 1.2
			a["first"] = false
		if bool(d["barrier"]):
			dmg *= 0.5
			d["barrier"] = false
		var is_crit: bool = rng.randf() < crit_chance(a)
		if is_crit:
			dmg *= CRIT_MULT
		var idmg: int = maxi(1, int(round(dmg)))
		total_dmg += idmg
		var crit_txt: String = " КРИТ!" if is_crit else ""
		events.append({
			"type": "hit", "dmg": idmg, "crit": is_crit, "mult": disp_mult,
			"skill_e": best_e, "ult": true, "hit_index": hi,
			"text": "%s бьёт «%s» на %d урона!%s" % [a["p"]["name"], ult_name, idmg, crit_txt],
		})
		if int(d["hp"]) > 0 and int(d["hp"]) - idmg <= 0 and bool(d["rev"]):
			d["rev"] = false
			d["hp"] = 1
			revived = true
		else:
			d["hp"] = maxi(0, int(d["hp"]) - idmg)

	if revived:
		events.append({
			"type": "mega", "id": "m_immortal", "who": "d",
			"text": "Бессмертный Кошмар: выжил с 1 HP!",
		})
		events.append({
			"type": "revive", "who": "d",
			"text": "%s выжил с 1 HP! (Уязвим к Ожогу/Проклятию ×2.5)" % d["p"]["name"],
		})
	if total_dmg > 0 and int(d["hp"]) > 0:
		_add_energy(d, ENERGY_PER_HIT_TAKEN)

	_apply_ult_followups(a, d, hit_sk, total_dmg, rng, events)


static func _apply_ult_followups(
	a: Dictionary, d: Dictionary, hit_sk: Dictionary, total_dmg: int,
	rng: RandomNumberGenerator, events: Array
) -> void:
	var ult: Dictionary = a.get("ult", {})
	_try_apply_status(a, d, hit_sk, rng, events)
	var heal_pct: float = float(ult.get("heal", 0.0))
	if heal_pct > 0.0 and int(a["hp"]) > 0:
		var h: int = maxi(1, int(round(float(a["max"]) * heal_pct)))
		a["hp"] = mini(int(a["max"]), int(a["hp"]) + h)
		events.append({
			"type": "heal", "who": "a", "amount": h,
			"text": "%s восстанавливает +%d HP!" % [a["p"]["name"], h],
		})
	var ult_brk: bool = bool(ult.get("brk", false))
	if ult_brk and int(d["hp"]) > 0:
		d["def_mod"] = maxf(DEF_MOD_MIN, float(d["def_mod"]) * BREAK_STEP)
		events.append({
			"type": "break", "who": "d", "def_mod": d["def_mod"],
			"text": "Пролом защиты снижает Защиту %s!" % d["p"]["name"],
		})
	if has_passive(a, "u_vamp") and int(a["hp"]) > 0:
		var vh: int = maxi(1, int(round(float(total_dmg) * 0.18)))
		a["hp"] = mini(int(a["max"]), int(a["hp"]) + vh)
		events.append({
			"type": "heal", "who": "a", "amount": vh,
			"text": "Сладкий пузи-крем лечит %s (+%d HP)!" % [a["p"]["name"], vh],
		})
	if str(hit_sk.get("k", "p")) == "p" and has_passive(d, "u_thorns") and int(a["hp"]) > 0:
		var tdmg: int = maxi(1, int(round(float(total_dmg) * THORNS_PCT)))
		a["hp"] = maxi(0, int(a["hp"]) - tdmg)
		events.append({
			"type": "thorns", "dmg": tdmg,
			"text": "Шипы Кейва возвращают %d урона %s!" % [tdmg, a["p"]["name"]],
		})
	if not ult_brk and int(d["hp"]) > 0 and has_passive(a, "u_break") and rng.randf() < BREAK_CH:
		d["def_mod"] = maxf(DEF_MOD_MIN, float(d["def_mod"]) * BREAK_STEP)
		events.append({
			"type": "break", "who": "d", "def_mod": d["def_mod"],
			"text": "Пролом защиты снижает Защиту %s!" % d["p"]["name"],
		})
	_apply_defensive_megas(a, d, total_dmg, rng, events)


static func _apply_on_hit(
	a: Dictionary, d: Dictionary, sk: Dictionary, idmg: int,
	rng: RandomNumberGenerator, events: Array
) -> void:
	if sk.has("drain") and float(sk["drain"]) > 0.0 and int(a["hp"]) > 0:
		var drain_amt: int = maxi(1, int(round(float(idmg) * float(sk["drain"]))))
		a["hp"] = mini(int(a["max"]), int(a["hp"]) + drain_amt)
		events.append({
			"type": "drain", "amount": drain_amt,
			"text": "%s вытягивает +%d HP!" % [a["p"]["name"], drain_amt],
		})
	if has_passive(a, "u_vamp") and int(a["hp"]) > 0:
		var vh: int = maxi(1, int(round(float(idmg) * 0.18)))
		a["hp"] = mini(int(a["max"]), int(a["hp"]) + vh)
		events.append({
			"type": "heal", "who": "a", "amount": vh,
			"text": "Сладкий пузи-крем лечит %s (+%d HP)!" % [a["p"]["name"], vh],
		})
	if str(sk.get("k", "p")) == "p" and has_passive(d, "u_thorns") and int(a["hp"]) > 0:
		var tdmg: int = maxi(1, int(round(float(idmg) * THORNS_PCT)))
		a["hp"] = maxi(0, int(a["hp"]) - tdmg)
		events.append({
			"type": "thorns", "dmg": tdmg,
			"text": "Шипы Кейва возвращают %d урона %s!" % [tdmg, a["p"]["name"]],
		})
	if int(d["hp"]) > 0 and has_passive(a, "u_break") and rng.randf() < BREAK_CH:
		d["def_mod"] = maxf(DEF_MOD_MIN, float(d["def_mod"]) * BREAK_STEP)
		events.append({
			"type": "break", "who": "d", "def_mod": d["def_mod"],
			"text": "Пролом защиты снижает Защиту %s!" % d["p"]["name"],
		})
	_try_apply_status(a, d, sk, rng, events)
	_apply_defensive_megas(a, d, idmg, rng, events)


static func _try_apply_status(
	a: Dictionary, d: Dictionary, sk: Dictionary,
	rng: RandomNumberGenerator, events: Array
) -> void:
	if int(d["hp"]) <= 0 or str(d["status"]) != "":
		return
	var new_st: String = ""
	var sk_ch: float = float(sk.get("ch", 0.2))
	if sk.has("st") and (sk_ch >= 1.0 or rng.randf() < sk_ch):
		new_st = str(sk["st"])
	elif has_passive(a, "u_burn") and rng.randf() < 0.3:
		new_st = "burn"
	elif has_passive(a, "u_curse") and rng.randf() < 0.3:
		new_st = "curse"
	elif has_passive(a, "u_stun") and rng.randf() < 0.25:
		new_st = "stun"
	elif has_passive(a, "u_freeze") and rng.randf() < 0.22:
		new_st = "freeze"
	if new_st != "":
		var turns: int = rng.randi_range(STATUS_TURNS_MIN, STATUS_TURNS_MAX)
		d["status"] = new_st
		d["status_turns"] = turns
		var st_n: String = str(GameData.STATUS_NAMES.get(new_st, new_st))
		events.append({
			"type": "status", "who": "d", "status": new_st, "turns": turns,
			"text": "%s получает недуг «%s»!" % [d["p"]["name"], st_n],
		})


static func _apply_defensive_megas(
	a: Dictionary, d: Dictionary, idmg: int,
	rng: RandomNumberGenerator, events: Array
) -> void:
	var can_mirror: bool = (
		int(d["hp"]) > 0 and int(a["hp"]) > 0
		and has_passive(d, "m_mirror") and rng.randf() < 0.4
	)
	if can_mirror:
		var rf: int = maxi(1, int(round(float(idmg) * 0.5)))
		a["hp"] = maxi(0, int(a["hp"]) - rf)
		d["hp"] = maxi(1, int(d["hp"]) - int(round(float(d["max"]) * 0.08)))
		events.append({
			"type": "mega", "id": "m_mirror", "who": "a", "dmg": rf,
			"text": "Зеркальный Глитч отражает %d!" % rf,
		})
	var hp_frac: float = float(d["hp"]) / maxf(1.0, float(d["max"]))
	if int(d["hp"]) > 0 and bool(d["time_loop"]) and hp_frac < 0.25:
		d["time_loop"] = false
		d["status"] = ""
		d["status_turns"] = 0
		var th: int = int(round(float(d["max"]) * 0.55))
		d["hp"] = mini(int(d["max"]), int(d["hp"]) + th)
		d["def_mod"] = maxf(DEF_MOD_MIN, float(d["def_mod"]) * TIME_LOOP_MOD)
		d["mag_mod"] = maxf(DEF_MOD_MIN, float(d["mag_mod"]) * TIME_LOOP_MOD)
		events.append({
			"type": "mega", "id": "m_time", "who": "d", "amount": th,
			"text": "Хроно-Петля Супердома! +55% HP",
		})
		events.append({
			"type": "heal", "who": "d", "amount": th,
			"text": "%s перематывает время (+%d HP)!" % [d["p"]["name"], th],
		})


static func _tick_ailment(
	f: Dictionary, rng: RandomNumberGenerator, events: Array
) -> void:
	if int(f["hp"]) <= 0 or str(f["status"]) == "":
		return
	if has_passive(f, "u_cleanse") and rng.randf() < CLEANSE_CH:
		var old_st: String = str(f["status"])
		var old_n: String = str(GameData.STATUS_NAMES.get(old_st, old_st))
		f["status"] = ""
		f["status_turns"] = 0
		events.append({
			"type": "cleanse", "who": "self", "status": old_st,
			"text": "Чистый сигнал снимает «%s» с %s!" % [old_n, f["p"]["name"]],
		})
		return
	var left: int = int(f.get("status_turns", 0)) - 1
	if left <= 0:
		var exp_st: String = str(f["status"])
		var exp_n: String = str(GameData.STATUS_NAMES.get(exp_st, exp_st))
		f["status"] = ""
		f["status_turns"] = 0
		events.append({
			"type": "status_end", "who": "self", "status": exp_st,
			"text": "Недуг «%s» прошёл у %s." % [exp_n, f["p"]["name"]],
		})
	else:
		f["status_turns"] = left


static func _tag_events(
	out: Array, batch: Array, phase: String, actor: String, target: String
) -> void:
	for ev_v in batch:
		var ev: Dictionary = ev_v
		ev["phase"] = phase
		ev["actor"] = actor
		ev["target"] = target
		out.append(ev)


static func _count_alive(team: Array) -> int:
	var n: int = 0
	for f_v in team:
		var f: Dictionary = f_v
		if int(f["hp"]) > 0:
			n += 1
	return n
