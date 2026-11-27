extends "res://tests/test_case.gd"
## Balance (spec): 200 auto-battles of the starting team vs normal enemies -> 55-75% wins.
## Also: every trial must be fair for a team at its recommended level.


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


## A team at the recommended level (level-matched hybrids) must have a fair chance: 35-70% wins.
func test_trials_are_fair() -> void:
	var n: int = 80
	for idx in GameData.TRIALS.size():
		var lvl: int = int(GameData.TRIALS[idx]["lvl"])
		var founders_won: int = 0
		var hybrids_won: int = 0
		for i in n:
			GameData.new_game()
			var team: Array = []
			for p in GameData.team_units():
				var q: Dictionary = (p as Dictionary).duplicate(true)
				q["lvl"] = lvl
				team.append(q)
			var rng: RandomNumberGenerator = make_rng(9100 + idx * 100 + i)
			if bool(BattleRules.simulate_battle(team, GameData.trial_enemies(idx), rng)["won"]):
				founders_won += 1
			var hybrids: Array = GameData.generate_enemies(team)
			if bool(BattleRules.simulate_battle(hybrids, GameData.trial_enemies(idx), rng)["won"]):
				hybrids_won += 1
		var rate: float = float(hybrids_won) / float(n)
		info(
			"trial %d (lvl %d): founders win %d%%, level-matched hybrids win %d%%"
			% [idx + 1, lvl, founders_won * 100 / n, int(rate * 100.0)]
		)
		ok(rate >= 0.35 and rate <= 0.70, "trial %d fair: %.0f%% (35-70%%)" % [idx + 1, rate * 100.0])
