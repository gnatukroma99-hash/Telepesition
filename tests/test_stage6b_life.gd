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


func test_pet_xp_and_day_key() -> void:
	eq(HomeLife.pet_xp(0), HomeLife.PET_XP_MIN, "no exp cost: the minimum")
	eq(HomeLife.pet_xp(20), HomeLife.PET_XP_MIN, "tiny cost: the minimum")
	eq(AfkRules.exp_cost(20), 650, "the exp cost of level 20")
	eq(HomeLife.pet_xp(AfkRules.exp_cost(20)), 33, "level 20: 5 % of 650 exp, rounded")
	eq(HomeLife.day_key_of({"year": 2026, "month": 1, "day": 5}), "2026-01-05", "zero padded key")
	eq(HomeLife.today_key().length(), 10, "today's key has the date format")
