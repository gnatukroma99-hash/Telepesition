extends "res://tests/test_case.gd"
## Stage 6В shared rules (orchestrator): battle stars and the battle tally, the Пузипедия book,
## daily quests with the login streak, achievements and Russian plurals.


## Typed and untyped arrays with the same items count as equal here.
func same(got: Array, want: Array, msg: String) -> void:
	eq(str(got), str(want), msg)


func test_plurals() -> void:
	var want: Dictionary = {
		1: "ход", 2: "хода", 4: "хода", 5: "ходов", 10: "ходов", 11: "ходов", 14: "ходов",
		21: "ход", 22: "хода", 25: "ходов", 101: "ход", 111: "ходов", 0: "ходов",
	}
	for n: int in want:
		eq(RuPlural.pick(n, "ход", "хода", "ходов"), want[n], "plural of %d" % n)
	eq(RuPlural.count(3, "день", "дня", "дней"), "3 дня", "count text")


func test_battle_stars() -> void:
	eq(BattleStars.turn_limit(3), 10, "three enemies: 10 turns")
	eq(BattleStars.turn_limit(1), 4, "a lone boss: 4 turns")
	eq(BattleStars.turn_limit(0), 4, "never below one enemy")
	var base: Dictionary = {"won": true, "turns": 12, "pl_lost": 1, "en_count": 3}
	eq(BattleStars.count({"won": false, "turns": 5, "pl_lost": 3, "en_count": 3}), 0, "loss: 0")
	eq(BattleStars.count(base), 1, "slow win with losses: 1")
	var clean: Dictionary = base.duplicate()
	clean["pl_lost"] = 0
	eq(BattleStars.count(clean), 2, "slow win without losses: 2")
	var fast: Dictionary = base.duplicate()
	fast["turns"] = 10
	eq(BattleStars.count(fast), 2, "fast win with losses: 2")
	same(BattleStars.flags(fast), [true, false, true], "flags won / losses / fast")
	fast["pl_lost"] = 0
	eq(BattleStars.count(fast), 3, "fast win without losses: 3")
	same(BattleStars.labels(3), ["Победа", "Без потерь", "За 10 ходов"], "labels")
	eq(BattleStars.labels(1)[2], "За 4 хода", "label for a lone boss")


func test_battle_tally() -> void:
	var t := BattleTally.new()
	t.begin(1, 3)
	t.note_turn([
		{"type": "hit", "actor": "en", "target": "pl", "crit": true, "skill_e": 2},
		{"type": "hit", "actor": "pl", "target": "en", "crit": true, "skill_e": 8},
	], 0)
	t.note_turn([{"type": "ult", "actor": "pl"}, {"type": "hit", "actor": "pl", "skill_e": 4}], 30)
	t.note_turn([{"type": "hit", "actor": "pl", "crit": false, "skill_e": -1}], 0)
	var s: Dictionary = t.summary(true, [{"hp": 0}, {"hp": 12}])
	eq(int(s["turns"]), 3, "three turns")
	eq(int(s["crits"]), 1, "only the player's crits")
	eq(int(s["ults"]), 1, "the player's ult")
	same(s["ko_elements"], [8], "a KO by a Shadow skill; generic skills not listed")
	eq(int(s["pl_lost"]), 1, "one fighter fainted")
	eq(int(s["pl_count"]), 1, "player count")
	eq(int(s["en_count"]), 3, "enemy count")
	t.begin(3, 3)
	eq(int(t.summary(false, [])["turns"]), 0, "begin resets")


func test_tally_on_real_turns() -> void:
	var pl: Dictionary = BattleRules.make_fighter(founder(8))
	var en: Dictionary = BattleRules.make_fighter(founder(7))
	en["hp"] = 1
	var t := BattleTally.new()
	t.begin(1, 1)
	var events: Array = BattleRules.resolve_turn(pl, en, 0, 0, make_rng(5))
	t.note_turn(events, int(en["hp"]))
	var s: Dictionary = t.summary(true, [pl])
	eq(int(s["turns"]), 1, "one real turn")
	var pl_hits: Array = events.filter(
		func(ev: Dictionary) -> bool: return str(ev["type"]) == "hit" and str(ev["actor"]) == "pl"
	)
	if int(en["hp"]) <= 0 and not pl_hits.is_empty():
		var e: int = int(pl_hits[-1]["skill_e"])
		same(s["ko_elements"], ([e] if e >= 0 else []), "KO element from the real hit")


func test_collection_book() -> void:
	var keys: Array[String] = CollectionBook.combo_keys()
	eq(keys.size(), 55, "55 combinations")
	eq(keys[0], "0_0", "first combination")
	eq(keys[-1], "9_9", "last combination")
	var uniq: Dictionary = {}
	for k in keys:
		uniq[k] = true
	eq(uniq.size(), 55, "combinations are unique")
	eq(CollectionBook.combo_key(5, 2), "2_5", "key is ordered")
	same(CollectionBook.combo_elements("2_5"), [2, 5], "elements of a key")
	eq(CollectionBook.ELEMENT_COUNT, GameData.ELEMENTS.size(), "element count")
	eq(CollectionBook.MUTATION_COUNT, GameData.MUTATIONS.size(), "mutation count")
	eq(CollectionBook.VARIANT_COUNT, GameData.VARIANTS.size(), "variant count")
	eq(CollectionBook.all_entries().size(), CollectionBook.TOTAL, "72 entries")
	same(CollectionBook.entries_of(founder(3)), ["c:3_3", "v:0"], "founder entries")
	var h: Dictionary = {"e1": 6, "e2": 1, "tier": 3, "v": 4, "muts": ["horns", "pumpkin"]}
	same(
		CollectionBook.entries_of(h), ["c:1_6", "m:horns", "m:pumpkin", "v:4"],
		"hybrid entries"
	)
	eq(CollectionBook.tier_of(h), 3, "tier")
	for t: Dictionary in GameData.TRIALS:
		var k: String = str(t["key"]).trim_suffix("_4")
		ok(CollectionBook.has_supreme(k), "supreme combination " + k)
	ok(not CollectionBook.has_supreme("0_0"), "no supreme for a pure combination")
	eq(CollectionBook.percent(0), 0, "0 %")
	eq(CollectionBook.percent(36), 50, "50 %")
	eq(CollectionBook.percent(72), 100, "100 %")
	eq(CollectionBook.milestones_reached(9), 0, "9 discoveries: no milestone")
	eq(CollectionBook.milestones_reached(10), 1, "10: first milestone")
	eq(CollectionBook.milestones_reached(72), 7, "72: all seven")
	eq(CollectionBook.milestone_reward(1), {"custard": 60, "mutagen": 1, "at": 10}, "first reward")
	eq(CollectionBook.milestone_reward(4)["mutagen"], 2, "two doses from the 4th")


func test_daily_quest_generation() -> void:
	var team_el: Array[int] = [8, 2]
	var a: Array[Dictionary] = DailyQuests.generate("2026-12-04", team_el)
	eq(a, DailyQuests.generate("2026-12-04", team_el), "same day, same quests")
	var sets: Dictionary = {}
	var seen_kinds: Dictionary = {}
	for d in 60:
		var day: String = HomeLife.day_key_of(Time.get_date_dict_from_unix_time(1790000000 + d * 86400))
		var qs: Array[Dictionary] = DailyQuests.generate(day, team_el)
		eq(qs.size(), DailyQuests.PER_DAY, "three quests on " + day)
		var kinds: Array[String] = []
		var groups: Dictionary = {}
		for q in qs:
			var kind: String = str(q["kind"])
			ok(DailyQuests.POOL.has(kind), "known kind " + kind)
			ok(not kind in kinds, "distinct kinds on " + day)
			kinds.append(kind)
			seen_kinds[kind] = true
			var g: String = str(DailyQuests.POOL[kind]["group"])
			groups[g] = int(groups.get(g, 0)) + 1
			ok(int(groups[g]) <= DailyQuests.MAX_PER_GROUP, "at most two of a group on " + day)
			eq(int(q["progress"]), 0, "starts at 0")
			ok(not bool(q["claimed"]), "not claimed")
			if kind == "win_element":
				ok(int(q["el"]) in team_el, "the element is one the team has")
		kinds.sort()
		sets[",".join(kinds)] = true
	ok(sets.size() >= 10, "days differ (%d distinct sets in 60 days)" % sets.size())
	eq(seen_kinds.size(), DailyQuests.KINDS.size(), "every kind shows up within 60 days")


func test_daily_quest_progress_and_texts() -> void:
	var qs: Array = [
		{"kind": "win", "el": -1, "goal": 3, "progress": 2, "claimed": false},
		{"kind": "win_element", "el": 8, "goal": 1, "progress": 0, "claimed": false},
		{"kind": "crit", "el": -1, "goal": 3, "progress": 0, "claimed": false},
	]
	var battle: Dictionary = {"won": true, "pl_lost": 1, "crits": 5, "ko_elements": [2, 8], "stars": 2}
	same(DailyQuests.add_event(qs, "battle", battle), [0, 1, 2], "all three complete")
	eq(int(qs[2]["progress"]), 3, "progress is capped at the goal")
	same(DailyQuests.add_event(qs, "battle", battle), [], "complete only once")
	ok(DailyQuests.can_claim(qs[0]), "claimable")
	qs[0]["claimed"] = true
	ok(not DailyQuests.can_claim(qs[0]), "claimed once")
	var lab: Array = [
		{"kind": "breed", "el": -1, "goal": 2, "progress": 0, "claimed": false},
		{"kind": "breed_mutagen", "el": -1, "goal": 1, "progress": 0, "claimed": false},
	]
	same(DailyQuests.add_event(lab, "breed", {"mutagen": false}), [], "plain breed")
	eq(int(lab[1]["progress"]), 0, "plain breed is not a mutagen breed")
	same(DailyQuests.add_event(lab, "breed", {"mutagen": true}), [0, 1], "mutagen breed")
	var lost: Array = [{"kind": "win", "el": -1, "goal": 1, "progress": 0, "claimed": false}]
	same(DailyQuests.add_event(lost, "battle", {"won": false}), [], "a loss is no win")
	var want: Dictionary = {
		"win": "Победи в 3 боях", "breed": "Выведи 2 гибрида", "crit": "Нанеси 3 крита",
		"pet": "Погладь питомцев 5 раз", "stars": "Собери в боях 6 звёзд",
	}
	for kind: String in DailyQuests.KINDS:
		var q: Dictionary = {"kind": kind, "el": 8, "goal": int(DailyQuests.POOL[kind]["goal"])}
		var line: String = DailyQuests.text(q)
		ok(not line.is_empty() and not "%" in line, "text for " + kind)
		if want.has(kind):
			eq(line, want[kind], "text of " + kind)
		var r: Dictionary = DailyQuests.reward(q)
		ok(int(r["custard"]) > 0, "custard reward for " + kind)
	var shadow: Dictionary = {"kind": "win_element", "el": 8, "goal": 1}
	eq(DailyQuests.text(shadow), "Победи соперника навыком Тени", "the spec example")


func test_login_streak() -> void:
	eq(DailyQuests.next_streak("", "2026-12-04", 0), 1, "first login")
	eq(DailyQuests.next_streak("2026-12-03", "2026-12-04", 3), 4, "next day")
	eq(DailyQuests.next_streak("2026-12-04", "2026-12-04", 3), 3, "same day")
	eq(DailyQuests.next_streak("2026-12-05", "2026-12-04", 3), 3, "clock moved back")
	eq(DailyQuests.next_streak("2026-12-01", "2026-12-04", 5), 1, "a missed day resets")
	eq(DailyQuests.next_streak("2026-11-30", "2026-12-01", 2), 3, "month boundary")
	eq(DailyQuests.next_streak("2026-12-31", "2027-01-01", 6), 7, "year boundary")
	eq(DailyQuests.previous_day("2028-03-01"), "2028-02-29", "leap year")
	eq(DailyQuests.previous_day("2027-03-01"), "2027-02-28", "common year")
	eq(DailyQuests.gift_for(1), {"custard": 30, "mutagen": 0}, "day 1 gift")
	eq(DailyQuests.gift_for(7), {"custard": 150, "mutagen": 2}, "day 7 gift")
	eq(DailyQuests.gift_for(8), DailyQuests.gift_for(1), "the week repeats")
	var week: int = 0
	for d in range(1, 8):
		week += int(DailyQuests.gift_for(d)["custard"])
		if d > 1:
			ok(
				int(DailyQuests.gift_for(d)["custard"]) > int(DailyQuests.gift_for(d - 1)["custard"]),
				"the gift grows on day %d" % d
			)
	var win_lvl20: int = GameData.battle_rewards(true, [20, 20, 20])["custard"]
	ok(week <= win_lvl20 * 5, "a week of gifts is a bonus, not an income (%d)" % week)


func test_achievements_catalogue() -> void:
	var n: int = Achievements.LIST.size()
	ok(n >= 20 and n <= 30, "20-30 achievements (%d)" % n)
	var ids: Dictionary = {}
	for a: Dictionary in Achievements.LIST:
		var id: String = str(a["id"])
		ok(not ids.has(id), "unique id " + id)
		ids[id] = true
		ok(str(a["stat"]) in Achievements.STAT_KEYS, "known stat for " + id)
		ok(str(a["icon"]) in UiIcons.IDS, "known icon for " + id)
		ok(not str(a["n"]).is_empty() and not str(a["d"]).is_empty(), "texts for " + id)
		ok(int(a["goal"]) > 0 and int(a["custard"]) > 0, "goal and reward for " + id)
	for id: String in ["first_legend", "streak_10", "all_muts", "solo_vs_three"]:
		ok(ids.has(id), "spec example " + id)
	same(Achievements.newly_unlocked({"wins": 1}, []), ["first_win"], "first win")
	same(Achievements.newly_unlocked({"wins": 1}, ["first_win"]), [], "only once")
	var a50: Dictionary = Achievements.by_id("wins_50")
	same(Achievements.progress(a50, {"wins": 70}), [50, 50], "progress is capped")
	same(Achievements.progress(a50, {}), [0, 50], "missing stat is 0")
	eq(Achievements.by_id("nope"), {}, "unknown id")
