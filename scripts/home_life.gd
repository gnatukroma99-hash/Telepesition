class_name HomeLife
extends RefCounted
## Stage 6Б shared rules (orchestrator): time of day, the first petting of the day and the
## custard the Superdome gathers while the player is away. Pure functions, no state.

## Device local clock: day 07:00-17:59, evening 18:00-21:59, night 22:00-06:59.
const DAY_START_HOUR: int = 7
const EVENING_START_HOUR: int = 18
const NIGHT_START_HOUR: int = 22
const PHASES: Array[String] = ["day", "evening", "night"]
## Yard: how much more often creatures fall asleep in each phase (night: much more).
const SLEEP_WEIGHT: Dictionary = {"day": 1.0, "evening": 2.0, "night": 4.0}
## Away time: under 10 minutes gives nothing, more than 8 hours is not counted.
const OFFLINE_MIN_SEC: int = 600
const OFFLINE_CAP_SEC: int = 8 * 3600
## Custard per hour away = base + per level * average team level (8 h ~ one won battle).
const OFFLINE_BASE_PER_HOUR: float = 4.0
const OFFLINE_PER_LEVEL: float = 0.5
## First petting of a creature per day: this share of its current level's XP (xp_to_next), at least
## PET_XP_MIN; nothing at the max level (GameData.add_xp ignores it there).
const PET_XP_SHARE: float = 0.05
const PET_XP_MIN: int = 3


## "day" | "evening" | "night" for a clock hour (0-23, wraps).
static func day_phase(hour: int) -> String:
	var h: int = posmod(hour, 24)
	if h >= NIGHT_START_HOUR or h < DAY_START_HOUR:
		return "night"
	if h >= EVENING_START_HOUR:
		return "evening"
	return "day"


## The phase of the device clock right now.
static func phase_now() -> String:
	return day_phase(int(Time.get_time_dict_from_system()["hour"]))


## Evening and night use the dark theme; only the day is light.
static func is_dark(phase: String) -> bool:
	return phase != "day"


## Custard gathered over `elapsed_sec` away with this average team level.
static func offline_custard(elapsed_sec: int, team_avg_lvl: float) -> int:
	if elapsed_sec < OFFLINE_MIN_SEC:
		return 0
	var sec: int = mini(elapsed_sec, OFFLINE_CAP_SEC)
	var per_hour: float = OFFLINE_BASE_PER_HOUR + OFFLINE_PER_LEVEL * maxf(team_avg_lvl, 1.0)
	return int(floor(per_hour * float(sec) / 3600.0))


## XP for the first petting of the day, from GameData.xp_to_next(level) of the creature.
static func pet_xp(level_xp: int) -> int:
	return maxi(PET_XP_MIN, int(round(float(maxi(level_xp, 0)) * PET_XP_SHARE)))


## Calendar day key ("2026-12-04") from a date dictionary (year, month, day).
static func day_key_of(date: Dictionary) -> String:
	return "%04d-%02d-%02d" % [int(date["year"]), int(date["month"]), int(date["day"])]


## Today's key on the device's local calendar: the unit of «первое поглаживание за день».
static func today_key() -> String:
	return day_key_of(Time.get_date_dict_from_system())
