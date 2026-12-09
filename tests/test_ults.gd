extends "res://tests/test_case.gd"
## Stage 3D-3 ultimates: energy gauge, readiness, priority, unmissable multi-hits,
## element choice, follow-ups, passives, AI and full simulations with Supreme Legends.


func _f(p: Dictionary, practice: bool = false) -> Dictionary:
	return BattleRules.make_fighter(p, practice)


func _supreme(key: String, st: Array = [], u: Array = [], m: String = "") -> Dictionary:
	var p: Dictionary = GameData.make_supreme_demo(key)
	return _f(with_passives(p, st, u, m))


func _tank(e1: int, e2: int = -1, u: Array = [], m: String = "") -> Dictionary:
	var p: Dictionary = with_passives(founder(e1), [], u, m)
	p["e2"] = e1 if e2 < 0 else e2
	p["lvl"] = 45
	var f: Dictionary = _f(p)
	f["hp"] = 100000
	f["max"] = 100000
	return f


func test_supreme_and_ordinary_init() -> void:
	for key_v in GameData.SUPREME_LEGENDS.keys():
		var key: String = str(key_v)
		var f: Dictionary = _f(GameData.make_supreme_demo(key))
		var ult: Dictionary = f.get("ult", {})
		ok(not ult.is_empty(), "%s has an ult" % key)
		eq(str(ult.get("id", "")), str(GameData.ULTS[key]["id"]), "%s ult id matches" % key)
		eq(int(f["energy"]), BattleRules.ENERGY_START, "%s starts at 50 energy" % key)
		ok(not BattleRules.ult_ready(f), "%s not ready at start" % key)
		var fp: Dictionary = _f(GameData.make_supreme_demo(key), true)
		eq(int(fp["energy"]), BattleRules.ENERGY_MAX, "%s practice starts at 100 energy" % key)
		ok(BattleRules.ult_ready(fp), "%s ready in practice" % key)

	var f0: Dictionary = _f(founder(0))
	ok((f0.get("ult", {}) as Dictionary).is_empty(), "founder has no ult")
	eq(int(f0["energy"]), 0, "founder has 0 energy")
	ok(not BattleRules.ult_ready(f0), "founder ult never ready")
	var fp0: Dictionary = _f(founder(0), true)
	eq(int(fp0["energy"]), 0, "founder practice still 0 energy")
	var wild: Dictionary = _f(GameData.make_wild(40, 3))
	ok((wild.get("ult", {}) as Dictionary).is_empty(), "wild has no ult")
	eq(int(wild["energy"]), 0, "wild has 0 energy")

	for chapter in [4, 6, 8, 10, 12]:
		var stage: int = CampaignRules.first_stage_of(chapter) + CampaignRules.FINAL_INDEX
		var enemies: Array = GameData.campaign_enemies(stage)
		var boss_p: Dictionary = enemies[enemies.size() - 1]
		ok(bool(boss_p.get("boss", false)), "chapter %d boss marked boss=true" % chapter)
		var boss_f: Dictionary = _f(boss_p)
		ok(not (boss_f.get("ult", {}) as Dictionary).is_empty(), "chapter %d boss has ult" % chapter)
		eq(int(boss_f["energy"]), 0, "chapter %d boss starts at 0 energy" % chapter)
		ok(not BattleRules.ult_ready(boss_f), "chapter %d boss not ready at start" % chapter)


func test_ult_total_power_at_least_1_5x_best_skill() -> void:
	for key_v in GameData.SUPREME_LEGENDS.keys():
		var key: String = str(key_v)
		var demo: Dictionary = GameData.make_supreme_demo(key)
		var skills: Array = GameData.get_skills_for(demo)
		var best_pw: int = 0
		for sk_v in skills:
			var sk: Dictionary = sk_v
			best_pw = maxi(best_pw, int(sk.get("pw", 0)))
		var ult: Dictionary = GameData.ULTS[key]
		var total_pw: int = int(ult["pw"]) * int(ult["hits"])
		ok(
			float(total_pw) >= float(best_pw) * 1.5,
			"%s ult total pw %d >= 1.5x best skill %d" % [key, total_pw, best_pw]
		)


func test_energy_gains_and_cap() -> void:
	var sup: Dictionary = _supreme("8_9_4")
	var foe: Dictionary = _tank(1)
	var e_start: int = BattleRules.ENERGY_START
	var e_act: int = BattleRules.ENERGY_PER_ACTION
	var e_hit: int = BattleRules.ENERGY_PER_HIT_TAKEN
	eq(int(sup["energy"]), e_start, "starts at ENERGY_START")
	BattleRules.resolve_skill(sup, foe, skill("hoof"), make_rng(1))
	eq(int(sup["energy"]), e_start + e_act, "+ENERGY_PER_ACTION after own action")
	BattleRules.resolve_skill(foe, sup, skill("hoof"), make_rng(2))
	eq(
		int(sup["energy"]), e_start + e_act + e_hit,
		"+ENERGY_PER_HIT_TAKEN when damaged by an attack"
	)
	ok(not BattleRules.ult_ready(sup), "not ready below 100")
	sup["energy"] = 99
	ok(not BattleRules.ult_ready(sup), "not ready at 99")
	BattleRules.resolve_skill(sup, foe, skill("hoof"), make_rng(3))
	eq(int(sup["energy"]), BattleRules.ENERGY_MAX, "capped at 100")
	ok(BattleRules.ult_ready(sup), "ready at 100")
	BattleRules.resolve_skill(foe, sup, skill("hoof"), make_rng(4))
	eq(int(sup["energy"]), BattleRules.ENERGY_MAX, "stays capped at 100 when hit")

	var ord_f: Dictionary = _f(with_passives(founder(0)))
	BattleRules.resolve_skill(ord_f, foe, skill("hoof"), make_rng(5))
	BattleRules.resolve_skill(foe, ord_f, skill("hoof"), make_rng(6))
	eq(int(ord_f["energy"]), 0, "ordinary fighter gains no energy")


func test_ult_action_not_ready_behaves_as_skill_0() -> void:
	var sup: Dictionary = _supreme("0_3_4")
	var foe: Dictionary = _tank(1)
	sup["energy"] = 99
	var sk_fallback: Dictionary = BattleRules.action_skill(sup, BattleRules.ULT_ACTION)
	eq(sk_fallback["id"], sup["skills"][0]["id"], "not ready falls back to skill 0")
	ok(not bool(sk_fallback.get("ult", false)), "fallback is not marked ult")
	var evs: Array = BattleRules.resolve_turn(
		sup, foe, BattleRules.ULT_ACTION, 0, make_rng(11)
	)
	ok(events_of(evs, "ult").is_empty(), "no ult event when not ready")
	eq(int(sup["energy"]), 100, "fallback skill still grants energy")

	var ord_f: Dictionary = _f(founder(0))
	var ord_sk: Dictionary = BattleRules.action_skill(ord_f, BattleRules.ULT_ACTION)
	eq(ord_sk["id"], ord_f["skills"][0]["id"], "ordinary ULT_ACTION falls back to skill 0")


func test_ult_priority_beats_any_skill() -> void:
	var sup: Dictionary = _supreme("2_6_4")
	sup["energy"] = BattleRules.ENERGY_MAX
	sup["st"][4] = 1
	var fast: Dictionary = _f(with_passives(founder(5), [], ["u_first"]))
	fast["st"][4] = 999
	var u_sk: Dictionary = BattleRules.action_skill(sup, BattleRules.ULT_ACTION)
	var d_sk: Dictionary = skill("dash")
	var first_cnt: int = 0
	for i in 30:
		if BattleRules.a_moves_first(sup, fast, u_sk, d_sk, make_rng(i)):
			first_cnt += 1
	eq(first_cnt, 30, "ult acts before u_first + prio skill of faster foe")


func test_ult_events_hits_and_energy_reset_all_legends() -> void:
	for key_v in GameData.SUPREME_LEGENDS.keys():
		var key: String = str(key_v)
		var sup: Dictionary = _supreme(key)
		sup["energy"] = BattleRules.ENERGY_MAX
		var foe: Dictionary = _supreme("4_7_4")
		foe["hp"] = 100000
		foe["max"] = 100000
		foe["energy"] = 50
		var ult_cfg: Dictionary = GameData.ULTS[key]
		var want_hits: int = int(ult_cfg["hits"])
		var evs: Array = BattleRules.resolve_skill(
			sup, foe, BattleRules.action_skill(sup, BattleRules.ULT_ACTION), make_rng(42)
		)
		ok(evs.size() >= 1 + want_hits, "%s emits ult + hits" % key)
		if evs.is_empty():
			continue
		var first: Dictionary = evs[0]
		eq(str(first["type"]), "ult", "%s first event is ult" % key)
		eq(str(first["id"]), str(ult_cfg["id"]), "%s ult event id" % key)
		eq(str(first["name"]), str(ult_cfg["n"]), "%s ult event name" % key)
		eq(str(first["who"]), "a", "%s ult event who == a" % key)
		ok(str(first.get("text", "")).length() > 0, "%s ult event text" % key)
		var hit_evs: Array = events_of(evs, "hit")
		eq(hit_evs.size(), want_hits, "%s emits exactly ULTS.hits hit events" % key)
		for hi in range(want_hits):
			var hev: Dictionary = evs[1 + hi]
			eq(str(hev["type"]), "hit", "%s event %d is hit" % [key, hi + 1])
			ok(bool(hev.get("ult", false)), "%s hit %d has ult=true" % [key, hi])
			eq(int(hev.get("hit_index", -1)), hi, "%s hit %d index" % [key, hi])
			ok(hev.has("skill_e"), "%s hit %d has skill_e" % [key, hi])
			ok(int(hev["dmg"]) > 0, "%s hit %d dmg > 0" % [key, hi])
		eq(int(sup["energy"]), 0, "%s energy is 0 after ult" % key)
		eq(
			int(foe["energy"]), 50 + BattleRules.ENERGY_PER_HIT_TAKEN,
			"%s target gains +ENERGY_PER_HIT_TAKEN once" % key
		)


func test_ult_never_misses_dodges_or_absorbs_300_seeds() -> void:
	var misses: int = 0
	var dodges: int = 0
	var absorbs: int = 0
	var bad_hits: int = 0
	for i in 300:
		var sup: Dictionary = _supreme("0_3_4")
		sup["energy"] = BattleRules.ENERGY_MAX
		# Earth resists both Fire (0) and Bolt (3), and defender has u_dodge + m_eclipse.
		var foe: Dictionary = _tank(6, 6, ["u_dodge"], "m_eclipse")
		var evs: Array = BattleRules.resolve_skill(
			sup, foe, BattleRules.action_skill(sup, BattleRules.ULT_ACTION), make_rng(1000 + i)
		)
		misses += events_of(evs, "miss").size()
		dodges += events_of(evs, "dodge").size()
		for mev in events_of(evs, "mega"):
			if str(mev["id"]) == "m_eclipse":
				absorbs += 1
		var hits: Array = events_of(evs, "hit")
		if hits.size() != int(GameData.ULTS["0_3_4"]["hits"]) or int(hits[0]["dmg"]) <= 1:
			bad_hits += 1
	eq(misses, 0, "ult never misses over 300 seeds")
	eq(dodges, 0, "ult never dodged over 300 seeds")
	eq(absorbs, 0, "ult never absorbed by m_eclipse over 300 seeds")
	eq(bad_hits, 0, "ult always deals normal damage over 300 seeds")


func test_ult_chooses_more_effective_element() -> void:
	# Solar-Po els = [0 (fire), 3 (bolt)].
	var s1: Dictionary = _supreme("0_3_4")
	s1["energy"] = 100
	var vs_leaf: Dictionary = _tank(2)
	var evs_leaf: Array = BattleRules.resolve_skill(
		s1, vs_leaf, BattleRules.action_skill(s1, BattleRules.ULT_ACTION), make_rng(1)
	)
	eq(int(events_of(evs_leaf, "hit")[0]["skill_e"]), 0, "fire (x2) beats bolt (x0.5) vs leaf")

	var s2: Dictionary = _supreme("0_3_4")
	s2["energy"] = 100
	var vs_water: Dictionary = _tank(1)
	var evs_water: Array = BattleRules.resolve_skill(
		s2, vs_water, BattleRules.action_skill(s2, BattleRules.ULT_ACTION), make_rng(2)
	)
	eq(int(events_of(evs_water, "hit")[0]["skill_e"]), 3, "bolt (x2) beats fire (x0.5) vs water")

	var s3: Dictionary = _supreme("0_3_4")
	s3["energy"] = 100
	var vs_shadow: Dictionary = _tank(8)
	var evs_tie: Array = BattleRules.resolve_skill(
		s3, vs_shadow, BattleRules.action_skill(s3, BattleRules.ULT_ACTION), make_rng(3)
	)
	eq(int(events_of(evs_tie, "hit")[0]["skill_e"]), 0, "tie (x1 vs x1) picks first element")

	# Astral-Winky els = [8 (shadow), 9 (star)].
	var s4: Dictionary = _supreme("8_9_4")
	s4["energy"] = 100
	var vs_earth: Dictionary = _tank(6)
	var evs_earth: Array = BattleRules.resolve_skill(
		s4, vs_earth, BattleRules.action_skill(s4, BattleRules.ULT_ACTION), make_rng(4)
	)
	eq(int(events_of(evs_earth, "hit")[0]["skill_e"]), 9, "star (x2) beats shadow (x1) vs earth")


func test_ult_followups_status_heal_break() -> void:
	# 100% status for u_eclipse (curse), u_carnival (burn), u_chrono (freeze).
	var status_cases: Dictionary = {
		"8_9_4": "curse",
		"0_8_4": "burn",
		"4_7_4": "freeze",
	}
	for key_v in status_cases.keys():
		var key: String = str(key_v)
		var want_st: String = str(status_cases[key])
		var applied: int = 0
		for i in 30:
			var sup: Dictionary = _supreme(key)
			sup["energy"] = 100
			var foe: Dictionary = _tank(1)
			var evs: Array = BattleRules.resolve_skill(
				sup, foe, BattleRules.action_skill(sup, BattleRules.ULT_ACTION), make_rng(200 + i)
			)
			var st_evs: Array = events_of(evs, "status")
			if st_evs.size() == 1 and str(st_evs[0]["status"]) == want_st:
				var turns: int = int(st_evs[0]["turns"])
				if turns >= BattleRules.STATUS_TURNS_MIN and turns <= BattleRules.STATUS_TURNS_MAX:
					applied += 1
		eq(applied, 30, "%s applies %s 100%% with normal duration" % [key, want_st])

	# Heal % for u_supernova and u_chrono.
	for key: String in ["0_3_4", "4_7_4"]:
		var sup: Dictionary = _supreme(key)
		sup["energy"] = 100
		sup["hp"] = 10
		var foe: Dictionary = _tank(1)
		var evs: Array = BattleRules.resolve_skill(
			sup, foe, BattleRules.action_skill(sup, BattleRules.ULT_ACTION), make_rng(300)
		)
		var heals: Array = events_of(evs, "heal")
		eq(heals.size(), 1, "%s emits heal event" % key)
		if heals.size() == 1:
			var want_h: int = maxi(
				1, int(round(float(sup["max"]) * float(GameData.ULTS[key]["heal"])))
			)
			eq(str(heals[0]["who"]), "a", "%s heal who == a" % key)
			eq(int(heals[0]["amount"]), want_h, "%s heal amount" % key)
			eq(int(sup["hp"]), mini(int(sup["max"]), 10 + want_h), "%s hp restored" % key)

	# Defence break for u_army (step + min clamp).
	var tank: Dictionary = _tank(1)
	for step in 6:
		var sup: Dictionary = _supreme("2_6_4")
		sup["energy"] = 100
		var prev_def: float = float(tank["def_mod"])
		var evs: Array = BattleRules.resolve_skill(
			sup, tank, BattleRules.action_skill(sup, BattleRules.ULT_ACTION), make_rng(400 + step)
		)
		var brks: Array = events_of(evs, "break")
		eq(brks.size(), 1, "u_army step %d emits break" % step)
		var want_def: float = maxf(BattleRules.DEF_MOD_MIN, prev_def * BattleRules.BREAK_STEP)
		near(float(tank["def_mod"]), want_def, 0.0001, "u_army step %d def_mod" % step)


func test_ult_barrier_immortal_and_skip_keep_energy() -> void:
	# Barrier halves ONLY the first hit of a multi-hit ult.
	var a_bar: Dictionary = _supreme("2_6_4")
	a_bar["energy"] = 100
	var d_bar: Dictionary = _tank(1, 1, ["u_barrier"])
	var evs_bar: Array = BattleRules.resolve_skill(
		a_bar, d_bar, BattleRules.action_skill(a_bar, BattleRules.ULT_ACTION), make_rng(777)
	)
	var a_raw: Dictionary = _supreme("2_6_4")
	a_raw["energy"] = 100
	var d_raw: Dictionary = _tank(1)
	var evs_raw: Array = BattleRules.resolve_skill(
		a_raw, d_raw, BattleRules.action_skill(a_raw, BattleRules.ULT_ACTION), make_rng(777)
	)
	var h_bar: Array = events_of(evs_bar, "hit")
	var h_raw: Array = events_of(evs_raw, "hit")
	ok(not bool(d_bar["barrier"]), "barrier consumed")
	ok(absi(int(h_bar[0]["dmg"]) - int(round(float(h_raw[0]["dmg"]) * 0.5))) <= 1, "hit 0 halved")
	for hi in range(1, h_raw.size()):
		eq(int(h_bar[hi]["dmg"]), int(h_raw[hi]["dmg"]), "hit %d unaffected by barrier" % hi)

	# m_immortal / revive still applies.
	var a_imm: Dictionary = _supreme("8_9_4")
	a_imm["energy"] = 100
	var d_imm: Dictionary = _f(with_passives(founder(1), [], [], "m_immortal"))
	d_imm["hp"] = 5
	var evs_imm: Array = BattleRules.resolve_skill(
		a_imm, d_imm, BattleRules.action_skill(a_imm, BattleRules.ULT_ACTION), make_rng(88)
	)
	eq(int(d_imm["hp"]), 1, "m_immortal survives ult at 1 HP")
	ok(not bool(d_imm["rev"]), "m_immortal revive consumed")
	eq(events_of(evs_imm, "revive").size(), 1, "revive event emitted")

	# Frozen legend may lose turn and keeps energy.
	var skipped: bool = false
	for i in 50:
		var a_frz: Dictionary = _supreme("4_7_4")
		a_frz["energy"] = 100
		a_frz["status"] = "freeze"
		a_frz["status_turns"] = 2
		var foe: Dictionary = _tank(1)
		var evs_frz: Array = BattleRules.resolve_skill(
			a_frz, foe, BattleRules.action_skill(a_frz, BattleRules.ULT_ACTION), make_rng(500 + i)
		)
		if not events_of(evs_frz, "skip").is_empty():
			skipped = true
			eq(int(a_frz["energy"]), 100, "energy kept when frozen skip occurs")
			ok(events_of(evs_frz, "ult").is_empty(), "no ult event on skip")
			break
	ok(skipped, "frozen legend can skip turn")


func test_ai_and_simulate_battle_with_legends() -> void:
	for key_v in GameData.SUPREME_LEGENDS.keys():
		var key: String = str(key_v)
		var sup: Dictionary = _supreme(key)
		var foe: Dictionary = _tank(1)
		sup["energy"] = 99
		ok(
			BattleRules.choose_ai_skill(sup, foe, make_rng(1)) != BattleRules.ULT_ACTION,
			"%s AI does not pick ult below 100" % key
		)
		sup["energy"] = 100
		eq(
			BattleRules.choose_ai_skill(sup, foe, make_rng(2)), BattleRules.ULT_ACTION,
			"%s AI picks ult when ready" % key
		)

	for i in 12:
		var pl: Array = [
			GameData.make_supreme_demo("8_9_4"),
			GameData.make_supreme_demo("0_8_4"),
			GameData.make_supreme_demo("0_3_4"),
		]
		var en: Array = [
			GameData.make_supreme_demo("2_6_4"),
			GameData.make_supreme_demo("4_7_4"),
			GameData.make_supreme_demo("8_9_4"),
		]
		var r: Dictionary = BattleRules.simulate_battle(pl, en, make_rng(900 + i))
		ok(int(r["turns"]) > 0 and int(r["turns"]) <= 300, "legend battle %d finishes" % i)
		ok(
			int(r["pl_alive"]) == 0 or int(r["en_alive"]) == 0,
			"at least one side fainted (%d/%d)" % [int(r["pl_alive"]), int(r["en_alive"])]
		)
		eq(bool(r["won"]), int(r["en_alive"]) == 0, "won <=> enemies fainted")
