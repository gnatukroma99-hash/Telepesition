extends "res://tests/test_case.gd"
## Integration of the shared goals rules with real rewards, saves and gameplay hooks (AFK-1:
## rewards go to the wallet, summons record discoveries, Поход battles count won or lost).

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


func test_founders_and_summon_discovery() -> void:
	eq(GameData.collection_count(), 4, "three founder combinations and the original colour")
	eq(GameData.milestones_ready(), 0, "no milestone yet")
	for e in GameData.START_FOUNDERS:
		eq(GameData.combo_tier("%d_%d" % [e, e]), 0, "founder tier")
	var pets: Array[Dictionary] = GameData.summon("normal", 10)
	var found: int = -1
	for p in pets:
		var key: String = CollectionBook.combo_key(int(p["e1"]), int(p["e2"]))
		# A Supreme Legend (0.5 % per summon) is its own species and has no hybrid tier.
		ok(GameData.collection_has(CollectionBook.species_entry(p)), "summon recorded")
		if not bool(p.get("supreme", false)):
			ok(GameData.combo_tier(key) >= int(p["tier"]), "best tier recorded")
		if found < 0 and not GameData.discovery_of(int(p["uid"])).is_empty():
			found = int(p["uid"])
	ok(found > 0, "a first x10 discovers something")
	eq(GameData.discovery_of(int(GameData.roster[0]["uid"])), {}, "founders have no reveal")
	var copy: Dictionary = GameData.discovery_of(found)
	copy.clear()
	ok(not GameData.discovery_of(found).is_empty(), "reveal returns a copy")


func test_discovery_tiers_mutations_and_supreme() -> void:
	var book: GoalsBook = GameData.goals_state.book
	var p: Dictionary = founder(0)
	p.merge({"uid": 500, "e2": 8, "tier": 1, "v": 2, "muts": ["horns"]}, true)
	book.begin_reveal()
	book.record(p, true)
	var first: Dictionary = book.discovery_of(500)
	ok(bool(first["combo"]) and not bool(first["tier"]), "new combination only")
	eq(str(first["muts"]), str(["horns"]), "new mutation")
	ok(bool(first["variant"]), "new colour")
	p["tier"] = 3
	book.begin_reveal()
	book.record(p, true)
	var higher: Dictionary = book.discovery_of(500)
	ok(bool(higher["tier"]) and not bool(higher["combo"]), "new best tier")
	book.begin_reveal()
	book.record(p, true)
	eq(book.discovery_of(500), {}, "no repeated discovery")
	var supreme: Dictionary = GameData.make_supreme_demo("2_6_4")
	book.record(supreme)
	var key: String = CollectionBook.combo_key(int(supreme["e1"]), int(supreme["e2"]))
	ok(GameData.combo_supreme(key), "obtained Supreme recorded")
	ok(book.seen.has(CollectionBook.supreme_entry("2_6_4")), "the Supreme is its own species")
	eq(GameData.combo_tier(key), -1, "a Supreme does not open the hybrid tiers of its pair (AFK-2)")


func test_pet_level_chest_hooks() -> void:
	_clock()
	GameData.refresh_day()
	GameData.goals_state.daily.quests = [_quest("pet"), _quest("level_up"), _quest("chest")]
	var p: Dictionary = GameData.roster[0]
	GameData.grant({"crystal": GameData.MUTATE_COST})
	ok(not GameData.mutate_existing(p).is_empty(), "mutation succeeds")
	for id: String in p["muts"]:
		ok(GameData.collection_has(CollectionBook.mutation_entry(id)), "mutation in book")
	for index in 3:
		GameData.pet(int(p["uid"]))
	eq(int(GameData.achievement_stats()["pets"]), 3, "every valid pet call counts")
	GameData.grant({"exp": 9000, "custard": 9000})
	eq(GameData.level_up(int(p["uid"]), 5), 5, "five levels")
	GameData.claim_chest()
	for q in GameData.daily_quests():
		ok(bool(q["done"]), "pet, level-up and chest events complete their quests")
	eq(GameData.goals_state.counters["quests_done"], 3, "completion counted once")
	GameData.pet(int(p["uid"]))
	eq(GameData.goals_state.counters["quests_done"], 3, "no duplicate completion")
	eq(int(GameData.achievement_stats()["chests"]), 1, "chest counter")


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
	var before: int = GameData.currency("crystal")
	var reward: Dictionary = GameData.claim_daily_gift()
	eq(reward, {"crystal": 50, "day": 1}, "configured first gift")
	eq(GameData.currency("crystal"), before + 50, "gift credited")
	eq(GameData.claim_daily_gift(), {}, "gift claimed only once")
	GameData.goals_state.daily.quests = [_quest("battle", 3), _quest("pet"), _quest("crit")]
	var exp0: int = GameData.currency("exp")
	var c0: int = GameData.currency("crystal")
	reward = GameData.claim_quest(0)
	eq(GameData.currency("exp"), exp0 + int(reward["exp"]), "quest exp credited")
	eq(GameData.currency("crystal"), c0 + int(reward["crystal"]), "quest crystals credited")
	eq(GameData.claim_quest(0), {}, "quest claimed once")
	eq(GameData.claim_quest(1), {}, "incomplete quest cannot be claimed")
	eq(GameData.claim_quest(-1), {}, "invalid quest cannot be claimed")
	GameData.summon("normal", 10)
	ok(GameData.milestones_ready() > 0, "ten summons reach a milestone")
	c0 = GameData.currency("crystal")
	eq(GameData.claim_milestone(), {"crystal": 40}, "milestone reward")
	eq(GameData.currency("crystal"), c0 + 40, "milestone credited")
	eq(GameData.milestones_claimed(), 1, "one claimed milestone")


func test_every_event_progress_and_daily_reset() -> void:
	_clock()
	GameData.refresh_day()
	var state: GoalsState = GameData.goals_state
	for kind in DailyQuests.KINDS:
		state.daily.quests = [_quest(kind)]
		var event: String = "battle"
		var data: Dictionary = _summary(false)
		if kind in ["chest", "fast", "pet"]:
			event = kind
			data = {}
		elif kind == "summon":
			event = "summon"
			data = {"count": 1}
		elif kind == "level_up":
			event = "level_up"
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
	old["afk"]["cleared"] = 1
	old["afk"]["summons"] = 1
	_load(old)
	var received: Array[String] = []
	var balances: Array[int] = []
	var on_unlock := func(id: String) -> void:
		received.append(id)
		balances.append(GameData.currency("crystal"))
	GameData.achievement_unlocked.connect(on_unlock)
	var before: int = GameData.currency("crystal")
	eq(GameData.unlocked_achievements().size(), 0, "load defers retro grants until UI subscribes")
	GameData.refresh_day()
	eq(str(received), str(["first_summon", "first_win"]), "retro signals in catalogue order")
	eq(str(balances), str([before + 30, before + 50]), "credit precedes each signal")
	GameData.refresh_day()
	GameData.load_game()
	_clock()
	GameData.refresh_day()
	eq(received.size(), 2, "no repeated signals after refresh or restart")
	GameData.achievement_unlocked.disconnect(on_unlock)


func test_stage_stars_and_streak_loss() -> void:
	_clock()
	var first: Dictionary = GameData.apply_stage_result(true, _summary())
	eq(first["stars"], 3, "three stars for fast flawless win")
	var second: Dictionary = GameData.apply_stage_result(true, _summary(true, 20, 1))
	eq(second["stars"], 1, "slow win with a loss")
	var loss: Dictionary = GameData.apply_stage_result(false, _summary(false))
	eq(loss["stars"], 0, "loss earns zero")
	eq(GameData.goals_state.counters["win_streak"], 0, "loss resets streak")
	eq(GameData.achievement_stats()["best_win_streak"], 2, "best streak preserved")
	eq(GameData.achievement_stats()["crits"], 9, "crits also count in a loss")
	eq(GameData.achievement_stats()["ults"], 3, "ults count once per use")
	eq(GameData.achievement_stats()["stages"], 2, "two stages cleared")


func test_summary_less_battle_counts() -> void:
	_clock()
	GameData.refresh_day()
	GameData.goals_state.daily.quests = [_quest("battle"), _quest("crit"), _quest("pet")]
	var result: Dictionary = GameData.apply_stage_result(true, {})
	eq(result["stars"], 1, "summary-less win receives one star")
	eq(str(result["star_flags"]), str([true, false, false]), "only victory flag")
	var quests: Array[Dictionary] = GameData.daily_quests()
	eq(int(quests[0]["progress"]), 1, "battle quest progressed")
	eq(int(quests[1]["progress"]), 0, "no inferred crits")
	eq(GameData.achievement_stats()["flawless_wins"], 0, "no inferred flawless achievement")


func test_save_round_trip_and_optional_goals_key() -> void:
	_clock()
	GameData.refresh_day()
	GameData.claim_daily_gift()
	GameData.summon("normal", 10)
	GameData.claim_milestone()
	GameData.apply_stage_result(true, _summary())
	var before: Dictionary = GameData.goals_state.to_dict()
	var money: int = GameData.currency("crystal")
	var saved: Dictionary = _saved()
	eq(int(saved["version"]), 3, "version stays compatible")
	_load(saved)
	eq(GameData.goals_state.to_dict(), before, "all goals survive JSON round trip")
	eq(GameData.currency("crystal"), money, "load pays nothing twice")
	eq(GameData.discovery_of(int(GameData.roster[-1]["uid"])), {}, "reveal is session-only")
	var old_fields: Dictionary = saved.duplicate(true)
	old_fields.erase("goals")
	_load(old_fields)
	ok(GameData.collection_count() >= 4, "roster reconstructs the book")
	eq(GameData.milestones_claimed(), 0, "no claimed milestones without the goals key")
	var migrated: Dictionary = GameData._migrate_save(saved)
	migrated.erase("goals")
	eq(migrated, GameData._migrate_save(old_fields), "unknown goals key cannot change old fields")


func test_garbage_goals_normalized_and_reset() -> void:
	var saved: Dictionary = _saved()
	saved["goals"] = {
		"book": {"seen": ["c:99_99", null], "tiers": false, "claimed": -8},
		"daily": {"day": "2026-02-31", "quests": [null, {"kind": "bad"}], "streak": {}},
		"counters": {"pets": [], "crits": -1}, "unlocked": ["bad", {}, "first_win", "first_win"],
	}
	_load(saved)
	eq(GameData.collection_count(), 4, "garbage entries dropped, current roster recovered")
	eq(str(GameData.unlocked_achievements()), str(["first_win"]), "unlocks filtered and deduplicated")
	ok(GameData.refresh_day(), "invalid day replaced on first refresh")
	GameData.reset_progress()
	eq(GameData.collection_count(), 4, "reset restores only founders")
	eq(GameData.unlocked_achievements().size(), 0, "reset clears achievements")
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
	var scrolls: int = 0
	var before: int = GameData.currency("scroll")
	for day in range(1, 8):
		_today = "2026-12-%02d" % day
		ok(GameData.refresh_day(), "gift becomes ready each day")
		eq(GameData.daily_gift()["day"], day, "cycle day")
		scrolls += int(DailyQuests.gift_for(day).get("scroll", 0))
		GameData.claim_daily_gift()
		eq(GameData.claim_daily_gift(), {}, "no repeated daily gift")
	eq(GameData.login_streak(), 7, "whole week streak")
	ok("login_week" in GameData.unlocked_achievements(), "week achievement paid automatically")
	var bonus: int = int(Achievements.reward("login_week").get("scroll", 0))
	eq(GameData.currency("scroll"), before + scrolls + bonus, "gifts and achievement paid once")
	_today = "2026-12-08"
	GameData.refresh_day()
	eq(GameData.daily_gift()["day"], 1, "gift cycle starts over without resetting streak")
	eq(GameData.login_streak(), 8, "streak continues beyond gift cycle")


func test_custard_achievement_through_existing_setter() -> void:
	var threshold: int = int(Achievements.by_id("custard_rich")["goal"])
	var reward: int = int(Achievements.reward("custard_rich")["crystal"])
	var events: Array[String] = []
	var on_unlock := func(id: String) -> void: events.append(id)
	GameData.achievement_unlocked.connect(on_unlock)
	var c0: int = GameData.currency("crystal")
	GameData.custard = threshold
	eq(GameData.currency("crystal"), c0 + reward, "any custard source unlocks the wealth achievement")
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
