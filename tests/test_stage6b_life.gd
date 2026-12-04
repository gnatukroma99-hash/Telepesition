extends "res://tests/test_case.gd"
## Stage 6Б shared rules (orchestrator): HomeLife time of day, petting XP and offline custard.


func test_day_phase_boundaries() -> void:
	var want: Dictionary = {
		0: "night", 6: "night", 7: "day", 12: "day", 17: "day", 18: "evening", 21: "evening",
		22: "night", 23: "night", 24: "night", -1: "night", 31: "day",
	}
	for h: int in want:
		eq(HomeLife.day_phase(h), want[h], "hour %d" % h)
	ok(HomeLife.PHASES.has(HomeLife.phase_now()), "phase_now is a known phase")
	ok(not HomeLife.is_dark("day"), "day is light")
	ok(HomeLife.is_dark("evening") and HomeLife.is_dark("night"), "evening and night are dark")
	for ph: String in HomeLife.PHASES:
		ok(HomeLife.SLEEP_WEIGHT.has(ph), "sleep weight for " + ph)
	ok(
		float(HomeLife.SLEEP_WEIGHT["night"]) > float(HomeLife.SLEEP_WEIGHT["day"]),
		"creatures sleep more at night"
	)


func test_offline_custard() -> void:
	eq(HomeLife.offline_custard(HomeLife.OFFLINE_MIN_SEC - 1, 20.0), 0, "short absence: nothing")
	eq(HomeLife.offline_custard(-500, 20.0), 0, "clock moved back: nothing")
	eq(HomeLife.offline_custard(3600, 20.0), 14, "1 h at level 20: 4 + 10 per hour")
	eq(HomeLife.offline_custard(8 * 3600, 20.0), 112, "8 h at level 20")
	eq(
		HomeLife.offline_custard(30 * 3600, 20.0), HomeLife.offline_custard(8 * 3600, 20.0),
		"never more than 8 hours"
	)
	eq(HomeLife.offline_custard(3600, 0.0), 4, "empty team counts as level 1")
	var win_lvl20: int = GameData.battle_rewards(true, [20, 20, 20])["custard"]
	var night: int = HomeLife.offline_custard(HomeLife.OFFLINE_CAP_SEC, 20.0)
	ok(
		night <= win_lvl20 and night * 3 >= win_lvl20,
		"8 h away is about one won battle (%d vs %d)" % [night, win_lvl20]
	)


func test_pet_xp_and_day_key() -> void:
	eq(HomeLife.pet_xp(0), HomeLife.PET_XP_MIN, "no XP needed: the minimum")
	eq(HomeLife.pet_xp(20), HomeLife.PET_XP_MIN, "tiny need: the minimum")
	eq(HomeLife.pet_xp(GameData.xp_to_next(20)), 41, "level 20: 5 % of 820")
	eq(HomeLife.day_key_of({"year": 2026, "month": 1, "day": 5}), "2026-01-05", "zero padded key")
	eq(HomeLife.today_key().length(), 10, "today's key has the date format")
