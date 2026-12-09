class_name AfkRules
extends RefCounted
## AFK-1 shared rules (orchestrator): currencies, stars and level caps, level costs, the idle chest
## rates, fast loot, release refunds, team power and reward resolution. A reward may carry
## "loot_min": that many minutes of chest loot (custard + exp) at the current rates, so quest and
## gift rewards keep pace with the Поход. Pure functions; the state lives in AfkState and GameData.

const CURRENCIES: Array[String] = ["custard", "exp", "scroll", "star_scroll", "crystal"]
const NAMES: Dictionary = {
	"custard": "Пузи-крем", "exp": "Опыт", "scroll": "Свиток призыва",
	"star_scroll": "Звёздный свиток", "crystal": "Кристаллы",
}
## UiIcons ids per currency.
const ICONS: Dictionary = {
	"custard": "custard", "exp": "exp", "scroll": "scroll",
	"star_scroll": "star_scroll", "crystal": "crystal",
}
const MAX_LVL: int = 200
const MAX_STARS: int = 7
## Level cap by stars (index = stars - 1).
const LEVEL_CAPS: Array[int] = [20, 40, 60, 80, 120, 160, 200]
## Stars a pet starts with by rarity 1..5 (Обычная 1★ … Высш. лега 5★); it can gain STAR_STEPS more.
const START_STARS: Array[int] = [1, 2, 3, 4, 5]
const STAR_STEPS: int = 3
## Every star above the start adds this share to all stats.
const STAR_BONUS: float = 0.12
## Level L -> L + 1 costs A + B * L + C * L^2 of each currency (rounded).
const EXP_COST: Array[float] = [10.0, 2.0, 1.5]
const CUSTARD_COST: Array[float] = [8.0, 1.5, 1.1]
## Chest loot per minute: A + B * L + C * L^2, L = level of the last cleared stage (custard, exp).
## The square term (AFK-2 simulation) keeps the late Поход from slowing down: level costs grow as
## L^2 too, so late levels take about as long as the middle ones (+4 % at L 20, +40 % at L 190).
const CHEST_CUSTARD: Array[float] = [2.0, 0.45, 0.0011]
const CHEST_EXP: Array[float] = [2.0, 0.5, 0.0012]
## Minutes per summon scroll in the chest; faster from CHEST_SCROLL_FAST_AT cleared stages.
const CHEST_SCROLL_MIN: Array[int] = [360, 240]
const CHEST_SCROLL_FAST_AT: int = 100
const CHEST_CRYSTAL_PER_MIN: float = 0.1
## The chest stops filling after 12 hours.
const CHEST_CAP_MIN: int = 720
## A new game starts with this much in the chest (so the tutorial has something to claim).
const START_CHEST_MIN: int = 60
## «Быстрый поход»: 2 hours of chest loot at once; one free a day, then crystals.
const FAST_LOOT_MIN: int = 120
const FAST_FREE_PER_DAY: int = 1
const FAST_PAID_COSTS: Array[int] = [50, 100]
const CRYSTALS_PER_SCROLL: int = 300
const START_WALLET: Dictionary = {
	"custard": 2000, "exp": 2500, "scroll": 10, "star_scroll": 0, "crystal": 100,
}
## Releasing a pet returns everything spent on its levels plus these crystals by rarity 1..5.
const RELEASE_CRYSTALS: Array[int] = [2, 5, 15, 40, 100]
const POWER_SCALE: int = 10


static func is_currency(id: String) -> bool:
	return id in CURRENCIES


static func currency_name(id: String) -> String:
	return str(NAMES.get(id, ""))


static func start_stars(rar: int) -> int:
	return START_STARS[clampi(rar, 1, START_STARS.size()) - 1]


static func max_stars(rar: int) -> int:
	return mini(MAX_STARS, start_stars(rar) + STAR_STEPS)


## A pet's stars ("stars" key; old or missing values fall back to the start by rarity).
static func stars_of(p: Dictionary) -> int:
	var rar: int = rarity_of(p)
	return clampi(int(p.get("stars", start_stars(rar))), start_stars(rar), max_stars(rar))


## Rarity 1..5; a Supreme Legend is always 5.
static func rarity_of(p: Dictionary) -> int:
	if bool(p.get("supreme", false)):
		return 5
	return clampi(int(p.get("rar", 1)), 1, 5)


static func cap_for_stars(stars: int) -> int:
	return LEVEL_CAPS[clampi(stars, 1, MAX_STARS) - 1]


static func level_cap(p: Dictionary) -> int:
	return cap_for_stars(stars_of(p))


## Stat multiplier from stars above the start (1.0 for a pet that never ascended).
static func star_mult(p: Dictionary) -> float:
	return 1.0 + STAR_BONUS * float(stars_of(p) - start_stars(rarity_of(p)))


static func exp_cost(lvl: int) -> int:
	return _poly(EXP_COST, lvl)


static func custard_cost(lvl: int) -> int:
	return _poly(CUSTARD_COST, lvl)


## Cost of the single step lvl -> lvl + 1.
static func level_cost(lvl: int) -> Dictionary:
	return {"exp": exp_cost(lvl), "custard": custard_cost(lvl)}


## Total cost of the steps from_lvl -> to_lvl ({"exp": 0, "custard": 0} when to_lvl <= from_lvl).
static func cost_range(from_lvl: int, to_lvl: int) -> Dictionary:
	var out: Dictionary = {"exp": 0, "custard": 0}
	for lvl in range(maxi(1, from_lvl), mini(to_lvl, MAX_LVL)):
		out["exp"] += exp_cost(lvl)
		out["custard"] += custard_cost(lvl)
	return out


## What releasing a pet gives back: all level costs from 1 to its level plus crystals by rarity.
static func release_refund(p: Dictionary) -> Dictionary:
	var out: Dictionary = cost_range(1, clampi(int(p.get("lvl", 1)), 1, MAX_LVL))
	out["crystal"] = RELEASE_CRYSTALS[rarity_of(p) - 1]
	return out


## Chest loot per minute after `cleared` stages: floats for custard, exp, scroll and crystal.
static func loot_per_min(cleared: int) -> Dictionary:
	var lvl: float = float(CampaignRules.loot_level(cleared))
	var scroll_min: int = CHEST_SCROLL_MIN[1 if cleared >= CHEST_SCROLL_FAST_AT else 0]
	return {
		"custard": CHEST_CUSTARD[0] + CHEST_CUSTARD[1] * lvl + CHEST_CUSTARD[2] * lvl * lvl,
		"exp": CHEST_EXP[0] + CHEST_EXP[1] * lvl + CHEST_EXP[2] * lvl * lvl,
		"scroll": 1.0 / float(scroll_min),
		"crystal": CHEST_CRYSTAL_PER_MIN,
	}


## Rates for the chest window: custard, exp and crystals per hour, minutes per scroll.
static func rates_per_hour(cleared: int) -> Dictionary:
	var per_min: Dictionary = loot_per_min(cleared)
	return {
		"custard": int(round(float(per_min["custard"]) * 60.0)),
		"exp": int(round(float(per_min["exp"]) * 60.0)),
		"crystal": int(round(float(per_min["crystal"]) * 60.0)),
		"scroll_minutes": CHEST_SCROLL_MIN[1 if cleared >= CHEST_SCROLL_FAST_AT else 0],
	}


## Custard and exp of `minutes` of chest loot (whole numbers, rounded down).
static func loot(cleared: int, minutes: float) -> Dictionary:
	var per_min: Dictionary = loot_per_min(cleared)
	var m: float = maxf(0.0, minutes)
	return {
		"custard": floori(float(per_min["custard"]) * m),
		"exp": floori(float(per_min["exp"]) * m),
	}


## Crystal price of the next fast loot today: 0 = free, -1 = none left.
static func fast_cost(used_today: int) -> int:
	var used: int = maxi(0, used_today)
	if used < FAST_FREE_PER_DAY:
		return 0
	var paid: int = used - FAST_FREE_PER_DAY
	return FAST_PAID_COSTS[paid] if paid < FAST_PAID_COSTS.size() else -1


static func fast_per_day() -> int:
	return FAST_FREE_PER_DAY + FAST_PAID_COSTS.size()


## A raw reward ({"loot_min": m, "crystal": n, ...}) as whole currencies: "loot_min" becomes custard
## and exp at the rates after `cleared` stages; unknown keys and zeros are dropped.
static func resolve(raw: Dictionary, cleared: int) -> Dictionary:
	var out: Dictionary = {}
	var minutes: float = float(raw.get("loot_min", 0))
	if minutes > 0.0:
		var l: Dictionary = loot(cleared, minutes)
		out["custard"] = int(l["custard"])
		out["exp"] = int(l["exp"])
	for id in CURRENCIES:
		var v: int = maxi(0, int(raw.get(id, 0)))
		if v > 0:
			out[id] = int(out.get(id, 0)) + v
	return out


## Team power of one pet from its stats (the number shown as «Сила»).
static func power_of_stats(stats: Array) -> int:
	var total: int = 0
	for v in stats:
		total += int(v)
	return total * POWER_SCALE


static func _poly(k: Array[float], lvl: int) -> int:
	var l: float = float(clampi(lvl, 1, MAX_LVL))
	return int(round(k[0] + k[1] * l + k[2] * l * l))
