class_name Season
extends RefCounted
## Seasonal events from the device calendar. October = Хэллоуин: breeding gives the Halloween
## colour and the Pumpkin spirit more often. December = winter: snow falls on the sky and
## breeding/mutating gives the Ice spikes more often. Wild enemies never change with the season.

const NONE: String = ""
const HALLOWEEN: String = "halloween"
const WINTER: String = "winter"
## A month without an event: tests and smoke scenes pin it so nothing depends on the date.
const NEUTRAL_MONTH: int = 6
const HALLOWEEN_VARIANT: int = 3
const HALLOWEEN_VARIANT_BONUS: int = 20
## Weight of the season's mutation in a random pick (every other mutation weighs 1).
const MUTATION_WEIGHT: int = 4
const MUTATIONS: Dictionary = {HALLOWEEN: "pumpkin", WINTER: "crystal_spikes"}
const TITLES: Dictionary = {HALLOWEEN: "Хэллоуин", WINTER: "Зимние чудеса"}
const HINTS: Dictionary = {
	HALLOWEEN: "Чаще выпадают Хэллоуинский окрас и Тыквенный дух",
	WINTER: "Чаще выпадают Ледяные шипы",
}

## 1-12 forces a month (tests, screenshots); 0 = the device calendar.
static var month_override: int = 0


static func month() -> int:
	if month_override >= 1 and month_override <= 12:
		return month_override
	return int(Time.get_date_dict_from_system().get("month", NEUTRAL_MONTH))


static func of_month(m: int) -> String:
	if m == 10:
		return HALLOWEEN
	if m == 12:
		return WINTER
	return NONE


static func current() -> String:
	return of_month(month())


static func title(season: String) -> String:
	return str(TITLES.get(season, ""))


static func hint(season: String) -> String:
	return str(HINTS.get(season, ""))


## The mutation id the season favours ("" outside the events).
static func featured_mutation(season: String) -> String:
	return str(MUTATIONS.get(season, ""))


## Colour weights of new pets (GameData._variant_weights) with the season bonus applied.
static func variant_weights(base: Array, season: String) -> Array:
	var out: Array = base.duplicate()
	if season == HALLOWEEN and out.size() > HALLOWEEN_VARIANT:
		out[HALLOWEEN_VARIANT] = int(out[HALLOWEEN_VARIANT]) + HALLOWEEN_VARIANT_BONUS
	return out


## Weights for a random pick among mutation ids (all 1 outside the events).
static func mutation_weights(ids: Array, season: String) -> Array:
	var featured: String = featured_mutation(season)
	var out: Array = []
	for mid in ids:
		out.append(MUTATION_WEIGHT if featured != "" and str(mid) == featured else 1)
	return out


## 1.0 while snow falls on the sky (December), else 0.0. Sky shaders take it as "snow".
static func snow_amount(season: String) -> float:
	return 1.0 if season == WINTER else 0.0
