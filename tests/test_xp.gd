extends "res://tests/test_case.gd"
## Experience curve, level-ups (signal), cap 60, battle rewards and the trials ladder.

var _ups: Array = []


func _on_up(uid: int, lvl: int) -> void:
	_ups.append([uid, lvl])


func _team_uids() -> Array:
	var out: Array = []
	for p in GameData.team_units():
		out.append(int(p["uid"]))
	return out


func test_curve() -> void:
	eq(GameData.MAX_LVL, 60, "cap is 60")
	eq(GameData.xp_to_next(1), 22, "lvl 1: 20 + 1*1*2")
	eq(GameData.xp_to_next(12), 308, "lvl 12: 20 + 12*12*2")
	eq(GameData.xp_to_next(59), 20 + 59 * 59 * 2, "lvl 59")
	eq(GameData.xp_to_next(60), 0, "nothing to gain at the cap")


func test_add_xp_levels_up_with_signal() -> void:
	var p: Dictionary = GameData.roster[0]
	p["lvl"] = 12
	p["xp"] = 0
	_ups.clear()
	GameData.creature_leveled_up.connect(_on_up)
	eq(GameData.add_xp(p, 307), 0, "307 XP at lvl 12: no level")
	eq(int(p["xp"]), 307, "XP stored")
	eq(GameData.add_xp(p, 1), 1, "308th XP levels up")
	eq(int(p["lvl"]), 13, "lvl 13")
	eq(int(p["xp"]), 0, "exact carry")
	eq(GameData.add_xp(p, GameData.xp_to_next(13) + GameData.xp_to_next(14) + 5), 2, "two levels")
	eq(int(p["lvl"]), 15, "lvl 15")
	eq(int(p["xp"]), 5, "remainder kept")
	eq(_ups.size(), 3, "one signal per level")
	if _ups.size() == 3:
		eq(int(_ups[2][0]), int(p["uid"]), "signal carries the uid")
		eq(int(_ups[2][1]), 15, "signal carries the new level")
	GameData.creature_leveled_up.disconnect(_on_up)


func test_level_cap() -> void:
	var p: Dictionary = GameData.roster[1]
	p["lvl"] = 59
	p["xp"] = 0
	eq(GameData.add_xp(p, 1000000), 1, "only one level left")
	eq(int(p["lvl"]), 60, "capped at 60")
	eq(int(p["xp"]), 0, "no XP stored at the cap")
	eq(GameData.add_xp(p, 500), 0, "no levels past the cap")
	eq(int(p["lvl"]), 60, "still 60")


func test_battle_rewards() -> void:
	var win: Dictionary = GameData.battle_rewards(true, [12, 12, 12])
	var loss: Dictionary = GameData.battle_rewards(false, [12, 12, 12])
	ok(int(win["xp"]) > 0 and int(win["custard"]) > 0, "a win pays XP and custard")
	var want_loss: int = int(round(float(win["xp"]) * 0.3))
	ok(absi(int(loss["xp"]) - want_loss) <= 1, "loss XP = 30%% (%s / %s)" % [loss, win])
	ok(int(win["custard"]) >= 70 and int(win["custard"]) <= 125, "win ≈95 at lvl 12 (%s)" % win)
	var ratio: float = float(loss["custard"]) / float(win["custard"])
	ok(ratio >= 0.14 and ratio <= 0.26, "loss custard 15-25%% of a win (%.2f)" % ratio)
	var win30: Dictionary = GameData.battle_rewards(true, [30, 30, 30])
	ok(int(win30["xp"]) > int(win["xp"]), "XP grows with enemy level")
	ok(int(win30["custard"]) > int(win["custard"]), "custard grows with enemy level")
	var per12: float = float(GameData.xp_to_next(12)) / float(win["xp"])
	var win50: Dictionary = GameData.battle_rewards(true, [50, 50, 50])
	var per50: float = float(GameData.xp_to_next(50)) / float(win50["xp"])
	info("wins per level: lvl 12 -> %.1f, lvl 50 -> %.1f" % [per12, per50])
	ok(per12 >= 0.8 and per12 <= 2.5, "≈1-2 wins per level at 12 (%.1f)" % per12)
	ok(per50 >= 3.0 and per50 <= 7.0, "≈4-6 wins per level at 50 (%.1f)" % per50)


func test_apply_battle_result() -> void:
	without_achievement_rewards()
	var uids: Array = _team_uids()
	var before: Array = []
	for u in uids:
		var p: Dictionary = GameData.get_by_uid(int(u))
		before.append(int(p["lvl"]) * 100000 + int(p["xp"]))
	var c0: int = GameData.custard
	var w0: int = GameData.wins
	var want: Dictionary = GameData.battle_rewards(true, [12, 12, 12])
	var res: Dictionary = GameData.apply_battle_result(true, uids, [12, 12, 12])
	eq(GameData.custard, c0 + int(want["custard"]), "win custard paid")
	eq(GameData.wins, w0 + 1, "win counted")
	eq(int(res["custard"]), int(want["custard"]), "result.custard")
	eq(int(res["xp"]), int(want["xp"]), "result.xp")
	ok(res.has("level_ups") and res.has("trial_passed") and res.has("first_clear"), "result keys")
	for i in uids.size():
		var p: Dictionary = GameData.get_by_uid(int(uids[i]))
		ok(int(p["lvl"]) * 100000 + int(p["xp"]) > int(before[i]), "participant %d got XP" % i)
	var c1: int = GameData.custard
	GameData.apply_battle_result(false, uids, [12, 12, 12])
	eq(GameData.wins, w0 + 1, "a loss is not a win")
	var loss_c: int = int(GameData.battle_rewards(false, [12, 12, 12])["custard"])
	eq(GameData.custard, c1 + loss_c, "loss pays the loss amount")


func test_trials_ladder() -> void:
	eq(GameData.TRIALS.size(), 5, "five trials")
	var levels: Array = []
	for t in GameData.TRIALS:
		levels.append(int(t["lvl"]))
		ok(GameData.SUPREME_LEGENDS.has(str(t["key"])), "boss is a Высшая лега: %s" % t["key"])
	eq(levels, [20, 28, 35, 42, 50], "trial levels")
	ok(GameData.trial_unlocked(0), "first trial open")
	ok(not GameData.trial_unlocked(1), "second trial locked")
	var en: Array = GameData.trial_enemies(0)
	ok(not en.is_empty(), "trial has enemies")
	if not en.is_empty():
		var boss: Dictionary = en[en.size() - 1]
		ok(bool(boss.get("supreme", false)), "the boss fights last")
		eq(int(boss["lvl"]), 20, "boss at the trial level")
	var uids: Array = _team_uids()
	var c0: int = GameData.custard
	var r1: Dictionary = GameData.apply_battle_result(true, uids, [20, 20, 20], 0)
	ok(bool(r1["trial_passed"]) and bool(r1["first_clear"]), "first clear")
	ok(0 in GameData.trials_done, "trial marked as passed")
	ok(GameData.trial_unlocked(1), "next trial unlocked")
	var first_gain: int = GameData.custard - c0
	ok(first_gain >= int(GameData.TRIALS[0]["reward"]), "big first-clear reward (%d)" % first_gain)
	var c1: int = GameData.custard
	var r2: Dictionary = GameData.apply_battle_result(true, uids, [20, 20, 20], 0)
	ok(not bool(r2["first_clear"]), "replay is not a first clear")
	ok(GameData.custard - c1 < first_gain, "replay pays less")
	var r3: Dictionary = GameData.apply_battle_result(false, uids, [28, 28, 28], 1)
	ok(not bool(r3["trial_passed"]), "a lost trial is not passed")
	ok(not (1 in GameData.trials_done), "a lost trial is not marked")
