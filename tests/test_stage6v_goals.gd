extends "res://tests/test_case.gd"
## Integration of the shared goals rules with real rewards, saves and gameplay hooks.

var _today: String = "2026-12-04"


func _clock(day: String = "2026-12-04") -> void:
	_today = day
	GameData.goals_state.read_day = func() -> String: return _today


func _quest(kind: String, progress: int = 0) -> Dictionary:
	return {
		"kind": kind, "el": 8, "goal": int(DailyQuests.POOL[kind]["goal"]),
		"progress": progress, "claimed": false,
	}


func _summary(won: bool = true, turns: int = 3, lost: int = 0) -> Dictionary:
	return {
		"won": won, "turns": turns, "pl_lost": lost, "pl_count": 1, "en_count": 3,
		"crits": 3, "ults": 1, "ko_elements": [8],
	}


func _saved() -> Dictionary:
	GameData.save_game()
	return JSON.parse_string(FileAccess.get_file_as_string(GameData.save_path))


func _load(data: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(GameData.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	GameData.load_game()
	_clock()


func test_founders_and_real_breed_discovery() -> void:
	eq(GameData.collection_count(), 11, "ten combinations and the original colour")
	eq(GameData.milestones_ready(), 1, "founders unlock the first milestone")
	for element in CollectionBook.ELEMENT_COUNT:
		eq(GameData.combo_tier("%d_%d" % [element, element]), 0, "founder tier")
	var child: Dictionary = GameData.breed(GameData.roster[0], GameData.roster[1], false)
	var key: String = CollectionBook.combo_key(int(child["e1"]), int(child["e2"]))
	ok(GameData.collection_has(CollectionBook.combo_entry(key)), "real breed recorded")
	eq(GameData.combo_tier(key), int(child["tier"]), "best tier recorded")
	var discovery: Dictionary = GameData.discovery_of(int(child["uid"]))
	ok(not discovery.is_empty(), "first child brings a combination or tier")
	eq(bool(discovery["combo"]), int(child["e1"]) != int(child["e2"]), "new pair flag")
	eq(GameData.discovery_of(int(GameData.roster[0]["uid"])), {}, "only latest child has reveal")
	discovery.clear()
	ok(not GameData.discovery_of(int(child["uid"])).is_empty(), "reveal returns a copy")


func test_discovery_tiers_mutations_and_supreme() -> void:
	var book: GoalsBook = GameData.goals_state.book
	var p: Dictionary = founder(0)
	p.merge({"uid": 500, "e2": 8, "tier": 1, "v": 2, "muts": ["horns"]}, true)
	book.record(p, true)
	var first: Dictionary = book.discovery_of(500)
	ok(bool(first["combo"]) and not bool(first["tier"]), "new combination only")
	eq(str(first["muts"]), str(["horns"]), "new mutation")
	ok(bool(first["variant"]), "new colour")
	p["tier"] = 3
	book.record(p, true)
	var higher: Dictionary = book.discovery_of(500)
	ok(bool(higher["tier"]) and not bool(higher["combo"]), "new best tier")
	book.record(p, true)
	eq(book.discovery_of(500), {}, "no repeated discovery")
	var supreme: Dictionary = GameData.make_supreme_demo(str(GameData.TRIALS[0]["key"]))
	book.record(supreme)
	var key: String = CollectionBook.combo_key(int(supreme["e1"]), int(supreme["e2"]))
	ok(GameData.combo_supreme(key), "obtained Supreme recorded")
	eq(GameData.combo_tier(key), CollectionBook.MAX_TIER, "Supreme tier")


func test_mutate_and_pet_hooks() -> void:
	_clock()
	GameData.refresh_day()
	GameData.goals_state.daily.quests = [_quest("mutate"), _quest("pet"), _quest("level_up")]
	var p: Dictionary = GameData.roster[0]
	ok(not GameData.mutate_existing(p).is_empty(), "mutation succeeds")
	for id: String in p["muts"]:
		ok(GameData.collection_has(CollectionBook.mutation_entry(id)), "mutation in book")
	p["xp"] = GameData.xp_to_next(int(p["lvl"])) - 1
	for index in 5:
		GameData.pet(int(p["uid"]))
	eq(int(GameData.achievement_stats()["pets"]), 5, "every valid pet call counts")
	for q in GameData.daily_quests():
		ok(bool(q["done"]), "mutate, pet and level-up events complete their quests")
	eq(GameData.goals_state.counters["quests_done"], 3, "completion counted once")
	GameData.pet(int(p["uid"]))
	eq(GameData.goals_state.counters["quests_done"], 3, "no duplicate completion")


func test_daily_generation_streak_and_clock_back() -> void:
	_clock()
	ok(GameData.refresh_day(), "first refresh makes gift ready")
	eq(GameData.login_streak(), 1, "first login starts streak")
	var quests: Array[Dictionary] = GameData.daily_quests()
	eq(quests.size(), DailyQuests.PER_DAY, "three daily quests")
	GameData.team.reverse()
	ok(not GameData.refresh_day(), "same day is idempotent")
	eq(GameData.daily_quests(), quests, "team changes do not reroll quests")
	var changed: Array[int] = [0]
	var on_change := func() -> void: changed[0] += 1
	GameData.goals_changed.connect(on_change)
	for minute in 100:
		GameData.refresh_day()
	eq(changed[0], 0, "minute refresh does not emit or rebuild unchanged goals")
	GameData.goals_changed.disconnect(on_change)
	quests[0]["progress"] = 999
	ok(int(GameData.daily_quests()[0]["progress"]) == 0, "UI receives independent copies")
	_today = "2026-12-05"
	ok(GameData.refresh_day(), "next day makes new gift ready")
	eq(GameData.login_streak(), 2, "next day increments streak")
	GameData.claim_daily_gift()
	_today = "2026-12-04"
	ok(not GameData.refresh_day(), "backward clock never rerolls")
	eq(GameData.login_streak(), 2, "backward clock keeps streak")
	ok(not GameData.daily_gift_ready(), "backward clock cannot replay a gift")
	_today = "2026-12-08"
	GameData.refresh_day()
	eq(GameData.login_streak(), 1, "missed day resets current streak")
	eq(GameData.achievement_stats()["best_login_streak"], 2, "best streak remains")


func test_gifts_quests_milestones_claim_once() -> void:
	_clock()
	GameData.refresh_day()
	var before: int = GameData.custard
	var reward: Dictionary = GameData.claim_daily_gift()
	eq(reward, {"custard": 30, "mutagen": 0, "day": 1}, "configured first gift")
	eq(GameData.custard, before + int(reward["custard"]), "gift credited")
	eq(GameData.claim_daily_gift(), {}, "gift claimed only once")
	GameData.goals_state.daily.quests = [_quest("breed", 2), _quest("pet"), _quest("crit")]
	before = GameData.custard
	reward = GameData.claim_quest(0)
	eq(GameData.custard, before + int(reward["custard"]), "quest credited")
	eq(GameData.mutagen_doses, int(reward["mutagen"]), "quest dose credited")
	eq(GameData.claim_quest(0), {}, "quest claimed once")
	eq(GameData.claim_quest(1), {}, "incomplete quest cannot be claimed")
	eq(GameData.claim_quest(-1), {}, "invalid quest cannot be claimed")
	before = GameData.custard
	eq(GameData.claim_milestone(), CollectionBook.milestone_reward(1), "milestone reward")
	eq(GameData.custard, before + 60, "milestone credited")
	eq(GameData.milestones_claimed(), 1, "one claimed milestone")
	eq(GameData.claim_milestone(), {}, "milestone claimed once")
	eq(GameData.claimable_count(), 0, "all available rewards claimed")


func test_every_event_progress_and_daily_reset() -> void:
	_clock()
	GameData.refresh_day()
	var state: GoalsState = GameData.goals_state
	for kind in DailyQuests.KINDS:
		state.daily.quests = [_quest(kind)]
		var event: String = "battle"
		var data: Dictionary = _summary()
		data["stars"] = 3
		if kind in ["breed", "breed_mutagen"]:
			event = "breed"
			data = {"mutagen": true}
		elif kind in ["mutate", "pet", "level_up"]:
			event = kind
			data = {"levels": 1}
		for index in int(DailyQuests.POOL[kind]["goal"]):
			state.record(GameData, event, data)
		ok(bool(GameData.daily_quests()[0]["done"]), "event completes " + kind)
	_today = "2026-12-05"
	GameData.refresh_day()
	for q in GameData.daily_quests():
		eq(int(q["progress"]), 0, "new day clears progress")
		ok(not bool(q["claimed"]), "new quests are not claimed")


func test_achievement_rewards_signal_once_and_retro_grant() -> void:
	var old: Dictionary = _saved()
	old.erase("goals")
	old["bred"] = 1
	old["wins"] = 1
	_load(old)
	var received: Array[String] = []
	var balances: Array[int] = []
	var on_unlock := func(id: String) -> void:
		received.append(id)
		balances.append(GameData.custard)
	GameData.achievement_unlocked.connect(on_unlock)
	var before: int = GameData.custard
	eq(GameData.unlocked_achievements().size(), 0, "load defers retro grants until UI subscribes")
	GameData.refresh_day()
	eq(str(received), str(["first_hybrid", "first_win"]), "retro signals in catalogue order")
	eq(str(balances), str([before + 30, before + 50]), "credit precedes each signal")
	GameData.refresh_day()
	GameData.load_game()
	_clock()
	GameData.refresh_day()
	eq(received.size(), 2, "no repeated signals after refresh or restart")
	GameData.achievement_unlocked.disconnect(on_unlock)


func test_stars_trial_best_solo_and_streak_loss() -> void:
	_clock()
	var first: Dictionary = GameData.apply_battle_result(true, [], [12, 12, 12], 0, _summary())
	eq(first["stars"], 3, "three stars for fast flawless win")
	eq(first["best_stars"], 3, "trial best updated")
	ok(bool(first["new_best"]), "first result is a new best")
	eq(GameData.achievement_stats()["solo_wins"], 1, "one against three")
	var replay: Dictionary = GameData.apply_battle_result(
		true, [], [12, 12, 12], 0, _summary(true, 20, 1)
	)
	eq(replay["stars"], 1, "slow win with a loss")
	eq(replay["best_stars"], 3, "replay cannot lower best")
	ok(not bool(replay["new_best"]), "lower result is not new best")
	var loss: Dictionary = GameData.apply_battle_result(false, [], [12], -1, _summary(false))
	eq(loss["stars"], 0, "loss earns zero")
	eq(loss["best_stars"], -1, "outside trials")
	eq(GameData.goals_state.counters["win_streak"], 0, "loss resets streak")
	eq(GameData.achievement_stats()["best_win_streak"], 2, "best streak preserved")
	eq(GameData.achievement_stats()["crits"], 9, "crits also count in a loss")
	eq(GameData.achievement_stats()["ults"], 3, "ults count once per use")
	eq(GameData.trial_stars(-1), 0, "invalid trial has no stars")


func test_legacy_battle_only_counts_win() -> void:
	_clock()
	GameData.refresh_day()
	GameData.goals_state.daily.quests = [_quest("win"), _quest("flawless"), _quest("stars")]
	var result: Dictionary = GameData.apply_battle_result(true, [], [12, 12, 12])
	eq(result["stars"], 1, "summary-less win receives one star")
	eq(str(result["star_flags"]), str([true, false, false]), "only victory flag")
	var quests: Array[Dictionary] = GameData.daily_quests()
	eq(int(quests[0]["progress"]), 1, "win quest progressed")
	eq(int(quests[1]["progress"]), 0, "no inferred flawless win")
	eq(int(quests[2]["progress"]), 0, "no inferred quest stars")
	eq(GameData.achievement_stats()["flawless_wins"], 0, "no inferred flawless achievement")
	eq(GameData.achievement_stats()["solo_wins"], 0, "no inferred solo victory")


func test_mutagen_dose_spent_before_custard() -> void:
	GameData.claim_milestone()
	GameData.goals_state.unlocked.assign(Achievements.LIST.map(
		func(a: Dictionary) -> String: return str(a["id"])
	))
	GameData.custard = GameData.BREED_COST
	eq(GameData.breed_cost(true), GameData.BREED_COST, "dose removes only mutagen surcharge")
	var child: Dictionary = GameData.breed(GameData.roster[0], GameData.roster[1], true)
	ok(not child.is_empty(), "breeds with only base cost")
	eq(GameData.mutagen_doses, 0, "one dose consumed")
	eq(GameData.custard, 0, "base cost charged")
	eq(GameData.breed_cost(true), GameData.BREED_COST + GameData.MUTAGEN_COST, "paid fallback")
	GameData.goals_state.mutagen_doses = 1
	eq(GameData.breed(GameData.roster[0], GameData.roster[1], true), {}, "insufficient base cost")
	eq(GameData.mutagen_doses, 1, "failed breed preserves dose")
	GameData.custard = GameData.BREED_COST
	GameData.breed(GameData.roster[0], GameData.roster[1], false)
	eq(GameData.mutagen_doses, 1, "plain breeding preserves dose")


func test_save_round_trip_and_optional_goals_key() -> void:
	_clock()
	GameData.refresh_day()
	GameData.claim_milestone()
	GameData.claim_daily_gift()
	GameData.breed(GameData.roster[0], GameData.roster[1], true)
	GameData.apply_battle_result(true, [], [12, 12, 12], 2, _summary())
	var before: Dictionary = GameData.goals_state.to_dict()
	var money: int = GameData.custard
	var saved: Dictionary = _saved()
	eq(int(saved["version"]), 3, "version stays compatible")
	_load(saved)
	eq(GameData.goals_state.to_dict(), before, "all goals survive JSON round trip")
	eq(GameData.custard, money, "load pays nothing twice")
	eq(GameData.discovery_of(int(GameData.roster[-1]["uid"])), {}, "reveal is session-only")
	var old_fields: Dictionary = saved.duplicate(true)
	old_fields.erase("goals")
	_load(old_fields)
	ok(GameData.collection_count() >= 11, "old roster reconstructs book")
	eq(GameData.milestones_claimed(), 0, "old save has no claimed milestones")
	ok(GameData.milestones_ready() > 0, "old save first milestone ready")
	eq(GameData.achievement_stats()["bred"], saved["bred"], "known breeding counter restored")
	var migrated: Dictionary = GameData._migrate_save(saved)
	migrated.erase("goals")
	eq(migrated, GameData._migrate_save(old_fields), "unknown goals key cannot change old fields")


func test_garbage_goals_normalized_and_reset() -> void:
	var saved: Dictionary = _saved()
	saved["goals"] = {
		"mutagen_doses": [], "book": {"seen": ["c:99_99", null], "tiers": false, "claimed": -8},
		"daily": {"day": "2026-02-31", "quests": [null, {"kind": "bad"}], "streak": {}},
		"counters": {"pets": [], "crits": -1}, "unlocked": ["bad", {}, "first_win", "first_win"],
		"trial_stars": [99, -5, {}, "2", null],
	}
	_load(saved)
	eq(GameData.collection_count(), 11, "garbage entries dropped, current roster recovered")
	eq(GameData.mutagen_doses, 0, "invalid doses normalized")
	eq(GameData.trial_stars(0), BattleStars.MAX_STARS, "stars capped")
	eq(GameData.trial_stars(1), 0, "negative stars normalized")
	eq(GameData.trial_stars(2), 0, "wrong star type normalized")
	eq(str(GameData.unlocked_achievements()), str(["first_win"]), "unlocks filtered and deduplicated")
	ok(GameData.refresh_day(), "invalid day replaced on first refresh")
	GameData.reset_progress()
	eq(GameData.mutagen_doses, 0, "reset clears doses")
	eq(GameData.collection_count(), 11, "reset restores only founders")
	eq(GameData.unlocked_achievements().size(), 0, "reset clears achievements")
	eq(GameData.trial_stars(0), 0, "reset clears trial stars")
	eq(GameData.login_streak(), 0, "next startup initializes streak")
	eq(GameData.life_state.last_seen, 0, "new game is a first launch for the shell gift flow")


func test_practice_arena_never_counts() -> void:
	var graphics: bool = Settings.graphics_3d
	Settings.set_graphics_3d(false)
	var fx: FXManager = FXManager.new()
	add_child(fx)
	var arena: BattleArena = BattleArena.new()
	add_child(arena)
	arena.init_arena(fx)
	arena.start_battle([GameData.roster[0]], [GameData.roster[1]], true)
	var before: Dictionary = GameData.goals_state.to_dict()
	var money: int = GameData.custard
	await arena._finish_battle(true)
	eq(arena.last_result, {}, "practice does not make a rewarded result")
	eq(GameData.goals_state.to_dict(), before, "practice changes no goals")
	eq(GameData.custard, money, "practice pays no currency")
	ok(arena._tally == null, "practice has no tally")
	arena.queue_free()
	fx.queue_free()
	await get_tree().process_frame
	Settings.set_graphics_3d(graphics)


func test_week_of_gifts_and_login_achievement() -> void:
	_clock("2026-12-01")
	var earned: int = 0
	var doses: int = 0
	var before: int = GameData.custard
	for day in range(1, 8):
		_today = "2026-12-%02d" % day
		ok(GameData.refresh_day(), "gift becomes ready each day")
		var expected: Dictionary = DailyQuests.gift_for(day)
		eq(GameData.daily_gift()["day"], day, "cycle day")
		earned += int(expected["custard"])
		doses += int(expected["mutagen"])
		GameData.claim_daily_gift()
		eq(GameData.claim_daily_gift(), {}, "no repeated daily gift")
	eq(GameData.login_streak(), 7, "whole week streak")
	ok("login_week" in GameData.unlocked_achievements(), "week achievement paid automatically")
	eq(
		GameData.custard, before + earned + int(Achievements.by_id("login_week")["custard"]),
		"week gifts and achievement paid exactly once"
	)
	eq(GameData.mutagen_doses, doses, "all free doses accumulated")
	_today = "2026-12-08"
	GameData.refresh_day()
	eq(GameData.daily_gift()["day"], 1, "gift cycle starts over without resetting streak")
	eq(GameData.login_streak(), 8, "streak continues beyond gift cycle")


func test_custard_achievement_through_existing_setter() -> void:
	var threshold: int = int(Achievements.by_id("custard_rich")["goal"])
	var reward: int = int(Achievements.by_id("custard_rich")["custard"])
	var events: Array[String] = []
	var on_unlock := func(id: String) -> void: events.append(id)
	GameData.achievement_unlocked.connect(on_unlock)
	GameData.custard = threshold
	eq(GameData.custard, threshold + reward, "any custard source unlocks the wealth achievement")
	eq(str(events), str(["custard_rich"]), "wealth signal emitted once")
	GameData.custard = threshold + 1
	eq(events.size(), 1, "later deposits cannot repeat achievement")
	GameData.achievement_unlocked.disconnect(on_unlock)


func test_midnight_action_keeps_gift_notice_for_shell() -> void:
	_clock()
	GameData.refresh_day()
	GameData.claim_daily_gift()
	_today = "2026-12-05"
	GameData.pet(int(GameData.roster[0]["uid"]))
	eq(GameData.login_streak(), 2, "midnight action rolls the day before recording progress")
	GameData.load_game()
	_clock("2026-12-05")
	ok(GameData.refresh_day(), "minute clock still hears about the newly ready gift")
	ok(not GameData.refresh_day(), "shell notification is returned only once")
	GameData.load_game()
	_clock("2026-12-05")
	ok(not GameData.refresh_day(), "delivered notification stays consumed after a restart")
	_today = "2026-12-06"
	GameData.pet(int(GameData.roster[0]["uid"]))
	GameData.claim_daily_gift()
	ok(not GameData.refresh_day(), "claiming in the goals tab cancels the pending notice")
