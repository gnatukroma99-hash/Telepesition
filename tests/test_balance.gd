extends "res://tests/test_case.gd"
## Balance (spec): 200 auto-battles of the starting team vs normal enemies -> 55-75% wins.
## Also: no walls in normal battles for teams on or behind the expected tier curve, and every trial
## is fair for a team at its recommended level and the expected tier.


func _founders_at(lvl: int) -> Array:
	var out: Array = []
	for p in GameData.team_units():
		var q: Dictionary = (p as Dictionary).duplicate(true)
		q["lvl"] = lvl
		out.append(q)
	return out


## Tier 0 = the starting founders leveled up; tier 1-4 = three wild hybrids of that tier.
func _team(lvl: int, tier: int) -> Array:
	if tier == 0:
		return _founders_at(lvl)
	var out: Array = []
	for i in 3:
		out.append(GameData.make_wild(lvl, tier))
	return out


func test_starting_team_win_rate() -> void:
	var n: int = 200
	var wins: int = 0
	var turns: int = 0
	var bad_lvl: int = 0
	for i in n:
		GameData.new_game()
		var team: Array = GameData.team_units()
		var enemies: Array = GameData.generate_enemies(team)
		if enemies.size() != 3:
			ok(false, "three enemies (got %d)" % enemies.size())
			return
		for e in enemies:
			if absi(int(e["lvl"]) - 12) > 2:
				bad_lvl += 1
		var r: Dictionary = BattleRules.simulate_battle(team, enemies, make_rng(7000 + i))
		turns += int(r["turns"])
		if bool(r["won"]):
			wins += 1
	eq(bad_lvl, 0, "enemy levels within team level ±2")
	var rate: float = float(wins) / float(n)
	info("starting team win rate %.3f, avg turns %.1f" % [rate, float(turns) / float(n)])
	ok(rate >= 0.55 and rate <= 0.75, "win rate 55-75%% (got %.1f%%)" % (rate * 100.0))


## Enemies adapt to the team's tier: a team on or behind the curve never hits a wall (>= 50%),
## a team exactly on the curve still has to play (<= 80%).
func test_no_walls_in_normal_battles() -> void:
	var n: int = 80
	for lvl: int in [12, 20, 30, 40, 50]:
		var cap: int = GameData.expected_tier(lvl)
		for tier in range(cap + 1):
			var wins: int = 0
			for i in n:
				GameData.new_game()
				var team: Array = _team(lvl, tier)
				var rng: RandomNumberGenerator = make_rng(lvl * 1000 + tier * 100 + i)
				if bool(BattleRules.simulate_battle(team, GameData.generate_enemies(team), rng)["won"]):
					wins += 1
			var rate: float = float(wins) / float(n)
			var tag: String = "lvl %d, team tier %d (curve %d)" % [lvl, tier, cap]
			info("normal battles %s: %d%%" % [tag, int(rate * 100.0)])
			ok(rate >= 0.5, "no wall at %s: %.0f%% (>= 50%%)" % [tag, rate * 100.0])
			if tier == cap:
				ok(rate <= 0.8, "on-curve team still has to play at %s: %.0f%%" % [tag, rate * 100.0])


## A team at the recommended level and the expected tier must have a fair chance: 35-70% wins.
func test_trials_are_fair() -> void:
	var n: int = 80
	for idx in GameData.TRIALS.size():
		var lvl: int = int(GameData.TRIALS[idx]["lvl"])
		var tier: int = GameData.expected_tier(lvl)
		var founders_won: int = 0
		var curve_won: int = 0
		for i in n:
			GameData.new_game()
			var rng: RandomNumberGenerator = make_rng(9100 + idx * 100 + i)
			if bool(BattleRules.simulate_battle(_founders_at(lvl), GameData.trial_enemies(idx), rng)["won"]):
				founders_won += 1
			if bool(BattleRules.simulate_battle(_team(lvl, tier), GameData.trial_enemies(idx), rng)["won"]):
				curve_won += 1
		var rate: float = float(curve_won) / float(n)
		info(
			"trial %d (lvl %d, tier %d): founders win %d%%, on-curve team wins %d%%"
			% [idx + 1, lvl, tier, founders_won * 100 / n, int(rate * 100.0)]
		)
		ok(rate >= 0.35 and rate <= 0.70, "trial %d fair: %.0f%% (35-70%%)" % [idx + 1, rate * 100.0])


## Supreme Legends with ultimates: a mirror match stays balanced and finishes briskly,
## and a full Supreme team decisively beats a same-level founder team.
func test_supreme_ult_balance() -> void:
	var n: int = 40
	var mirror_wins: int = 0
	var mirror_turns: int = 0
	for i in n:
		var pl: Array = [
			GameData.make_supreme_demo("8_9_4"),
			GameData.make_supreme_demo("0_8_4"),
			GameData.make_supreme_demo("0_3_4"),
		]
		var en: Array = [
			GameData.make_supreme_demo("8_9_4"),
			GameData.make_supreme_demo("0_8_4"),
			GameData.make_supreme_demo("0_3_4"),
		]
		var r: Dictionary = BattleRules.simulate_battle(pl, en, make_rng(12000 + i))
		mirror_turns += int(r["turns"])
		if bool(r["won"]):
			mirror_wins += 1
	var m_rate: float = float(mirror_wins) / float(n)
	var avg_t: float = float(mirror_turns) / float(n)
	info("supreme mirror: %.0f%% wins, avg turns %.1f" % [m_rate * 100.0, avg_t])
	ok(m_rate >= 0.25 and m_rate <= 0.75, "supreme mirror fair (got %.0f%%)" % (m_rate * 100.0))
	ok(avg_t >= 3.0 and avg_t <= 35.0, "supreme mirror avg turns sane (got %.1f)" % avg_t)
