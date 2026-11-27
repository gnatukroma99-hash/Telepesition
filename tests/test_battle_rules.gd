extends "res://tests/test_case.gd"
## Stage 1 mechanics: thorns, drain, ailment duration, cleanse, break, chrono loop, AI, turn order.


func _f(p: Dictionary) -> Dictionary:
	return BattleRules.make_fighter(p)


func _tank(p: Dictionary) -> Dictionary:
	var f: Dictionary = _f(p)
	f["hp"] = 100000
	f["max"] = 100000
	return f


func test_thorns_return_18_percent_of_physical() -> void:
	var checked: bool = false
	for i in 50:
		var a: Dictionary = _f(with_passives(founder(0)))
		var d: Dictionary = _f(with_passives(founder(1), [], ["u_thorns"]))
		var hp0: int = int(a["hp"])
		var evs: Array = BattleRules.resolve_skill(a, d, skill("hoof"), make_rng(i))
		var hit: Array = events_of(evs, "hit")
		if hit.is_empty():
			continue
		var th: Array = events_of(evs, "thorns")
		eq(th.size(), 1, "thorns after a physical hit")
		if th.size() == 1:
			var want: int = maxi(1, int(round(float(hit[0]["dmg"]) * 0.18)))
			ok(absi(int(th[0]["dmg"]) - want) <= 1, "thorns = 18%% (%s)" % str(th[0]))
			eq(int(a["hp"]), hp0 - int(th[0]["dmg"]), "thorns hurt the attacker")
		checked = true
		break
	ok(checked, "a physical hit landed")
	var a2: Dictionary = _f(with_passives(founder(0)))
	var d2: Dictionary = _f(with_passives(founder(1), [], ["u_thorns"]))
	var evs2: Array = BattleRules.resolve_skill(a2, d2, skill("water_hit"), make_rng(7))
	ok(events_of(evs2, "thorns").is_empty(), "no thorns against magic")


func test_drain_heals_35_percent() -> void:
	var a: Dictionary = _f(with_passives(founder(2)))
	var d: Dictionary = _f(with_passives(founder(1)))
	a["hp"] = 1
	var evs: Array = BattleRules.resolve_skill(a, d, skill("leaf_hit"), make_rng(3))
	var hit: Array = events_of(evs, "hit")
	var dr: Array = events_of(evs, "drain")
	ok(hit.size() == 1 and dr.size() == 1, "«Вихрь клевера» drains (%s)" % str(evs))
	if hit.size() == 1 and dr.size() == 1:
		var want: int = int(round(float(hit[0]["dmg"]) * 0.35))
		ok(absi(int(dr[0]["amount"]) - want) <= 1, "drain = 35%% of damage")
		eq(int(a["hp"]), mini(int(a["max"]), 1 + int(dr[0]["amount"])), "drain heals")


func test_ailments_last_two_or_three_turns() -> void:
	var found: bool = false
	for i in 400:
		var a: Dictionary = _f(with_passives(founder(0)))
		var d: Dictionary = _tank(with_passives(founder(6)))
		var evs: Array = BattleRules.resolve_skill(a, d, skill("fire_hit"), make_rng(i))
		var st: Array = events_of(evs, "status")
		if st.is_empty():
			continue
		found = true
		var turns: int = int(st[0]["turns"])
		ok(turns >= 2 and turns <= 3, "ailment lasts 2-3 turns (got %d)" % turns)
		eq(str(d["status"]), "burn", "«Огненный самокат» sets Ожог")
		var cleared_after: int = -1
		for t in 5:
			BattleRules.end_of_turn(d, a, make_rng(9000 + t))
			if str(d["status"]) == "":
				cleared_after = t + 1
				break
		ok(cleared_after >= 1 and cleared_after <= turns, "wears off in time (%d)" % cleared_after)
		break
	ok(found, "an ailment was applied")


func test_cleanse_45_percent() -> void:
	var n: int = 2000
	var removed: int = 0
	for i in n:
		var f: Dictionary = _tank(with_passives(founder(1), [], ["u_cleanse"]))
		var o: Dictionary = _f(with_passives(founder(0)))
		f["status"] = "stun"
		f["status_turns"] = 3
		BattleRules.end_of_turn(f, o, make_rng(i))
		if str(f["status"]) == "":
			removed += 1
	near(float(removed) / float(n), 0.45, 0.04, "u_cleanse ≈45% per turn")


func test_break_lowers_defence_30_percent() -> void:
	var hits: int = 0
	var broke: int = 0
	for i in 2000:
		var a: Dictionary = _f(with_passives(founder(0), [], ["u_break"]))
		var d: Dictionary = _tank(with_passives(founder(1)))
		var evs: Array = BattleRules.resolve_skill(a, d, skill("hoof"), make_rng(i))
		if events_of(evs, "hit").is_empty():
			continue
		hits += 1
		if float(d["def_mod"]) < 1.0:
			broke += 1
	near(float(broke) / float(maxi(1, hits)), 0.30, 0.04, "u_break on ≈30% of hits")


func test_chrono_loop_lowers_defence_and_magic() -> void:
	var triggered: bool = false
	for i in 100:
		var a: Dictionary = _f(with_passives(founder(0)))
		a["p"]["lvl"] = 1
		var d: Dictionary = _f(with_passives(founder(1), [], [], "m_time"))
		d["hp"] = int(float(d["max"]) * 0.3)
		BattleRules.resolve_skill(a, d, skill("hoof"), make_rng(i))
		BattleRules.end_of_turn(d, a, make_rng(500 + i))
		if bool(d["time_loop"]):
			continue
		triggered = true
		ok(float(d["def_mod"]) < 1.0, "Хроно-Петля lowers Защита")
		ok(float(d["mag_mod"]) < 1.0, "Хроно-Петля lowers Магия")
		ok(int(d["hp"]) > int(float(d["max"]) * 0.3), "Хроно-Петля restores HP")
		break
	ok(triggered, "Хроно-Петля triggers below 25% HP")


func test_ai_heals_when_low_never_at_full() -> void:
	var me: Dictionary = _f(with_passives(founder(0)))
	var foe: Dictionary = _f(with_passives(founder(5)))
	var heal_idx: int = -1
	for i in (me["skills"] as Array).size():
		if str(me["skills"][i]["k"]) == "s":
			heal_idx = i
	ok(heal_idx >= 0, "founder has «Пузи-крем»")
	if heal_idx < 0:
		return
	var at_full: int = 0
	var at_low: int = 0
	for i in 300:
		me["hp"] = me["max"]
		if BattleRules.choose_ai_skill(me, foe, make_rng(i)) == heal_idx:
			at_full += 1
		me["hp"] = int(float(me["max"]) * 0.2)
		if BattleRules.choose_ai_skill(me, foe, make_rng(i)) == heal_idx:
			at_low += 1
	eq(at_full, 0, "AI never heals at full HP")
	ok(at_low >= 210, "AI heals below 35%% HP (%d/300)" % at_low)


func test_ai_prefers_effective_never_locked() -> void:
	var me: Dictionary = _f(with_passives(founder(0)))
	var foe: Dictionary = _f(with_passives(founder(2)))
	var fire_idx: int = -1
	for i in (me["skills"] as Array).size():
		if str(me["skills"][i]["id"]) == "fire_hit":
			fire_idx = i
	var used: int = 0
	for i in 400:
		if BattleRules.choose_ai_skill(me, foe, make_rng(i)) == fire_idx:
			used += 1
	ok(used >= 200, "AI mostly uses the x2 skill (%d/400)" % used)
	me["locked"] = fire_idx
	var locked_used: int = 0
	for i in 200:
		if BattleRules.choose_ai_skill(me, foe, make_rng(i)) == fire_idx:
			locked_used += 1
	eq(locked_used, 0, "AI never uses a locked skill")


func test_priority_beats_speed() -> void:
	var slow: Dictionary = {}
	var fast: Dictionary = {}
	for e in 10:
		var f: Dictionary = _f(with_passives(founder(e)))
		if slow.is_empty() or int(f["st"][4]) < int(slow["st"][4]):
			slow = f
		if fast.is_empty() or int(f["st"][4]) > int(fast["st"][4]):
			fast = f
	ok(int(slow["st"][4]) < int(fast["st"][4]), "founders differ in Скорость")
	var dash: Dictionary = skill("dash")
	var hoof: Dictionary = skill("hoof")
	var prio_first: int = 0
	var speed_first: int = 0
	for i in 20:
		if BattleRules.a_moves_first(slow, fast, dash, hoof, make_rng(i)):
			prio_first += 1
		if not BattleRules.a_moves_first(slow, fast, hoof, hoof, make_rng(i)):
			speed_first += 1
	eq(prio_first, 20, "priority skill of the slower fighter goes first")
	eq(speed_first, 20, "equal priority: the faster fighter goes first")


func test_simulated_battles_finish() -> void:
	for i in 30:
		var pl: Array = [founder(0), founder(1), founder(2)]
		var en: Array = [founder(3), founder(4), founder(5)]
		var r: Dictionary = BattleRules.simulate_battle(pl, en, make_rng(i))
		var keys_ok: bool = r.has("won") and r.has("turns") and r.has("pl_alive") and r.has("en_alive")
		ok(keys_ok, "result keys")
		if not keys_ok:
			return
		ok(int(r["turns"]) > 0 and int(r["turns"]) <= 300, "ends within 300 turns")
		ok((int(r["pl_alive"]) == 0) != (int(r["en_alive"]) == 0), "exactly one side is out")
		eq(bool(r["won"]), int(r["en_alive"]) == 0, "won <=> enemies are out")
		if not fails.is_empty():
			return
