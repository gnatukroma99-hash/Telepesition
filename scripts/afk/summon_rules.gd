class_name SummonRules
extends RefCounted
## AFK-1 shared rules (orchestrator): the summon (instead of breeding). Rates per rarity
## (1 Обычная … 5 Высш. лега), the x10 guarantee, the pity counters, the price and what a rarity
## brings: tier = rarity for 1..4 (a random element pair, never a Supreme pair), one of the five
## Supreme Legends for 5. Pure functions over a RandomNumberGenerator; GameData builds the pets and
## keeps the counters (AfkState.pity).

const KINDS: Array[String] = ["normal", "star"]
const KIND_NAMES: Dictionary = {"normal": "Обычный призыв", "star": "Звёздный призыв"}
## Percent per rarity 1..5.
const RATES: Dictionary = {
	"normal": [50.0, 32.0, 14.0, 3.5, 0.5],
	"star": [0.0, 0.0, 60.0, 36.0, 4.0],
}
## The PITY-th summon since the last PITY_RARITY-or-better is at least PITY_RARITY.
const PITY: Dictionary = {"normal": 30, "star": 50}
const PITY_RARITY: Dictionary = {"normal": 4, "star": 5}
## A x10 always has at least one pet of this rarity.
const TEN_MIN_RARITY: int = 3
const COUNTS: Array[int] = [1, 10]
const CURRENCY: Dictionary = {"normal": "scroll", "star": "star_scroll"}
## Gene range by rarity 1..5.
const GENES: Array = [[12, 22], [16, 26], [21, 30], [24, 31], [26, 31]]
## Chance of a random mutation by rarity 1..4 (Supremes bring their own).
const MUT_CHANCE: Array[float] = [0.15, 0.3, 0.5, 0.75]


static func is_kind(kind: String) -> bool:
	return kind in KINDS


## {"scroll": n} or {"star_scroll": n}; {} for an unknown kind or count.
static func cost(kind: String, count: int) -> Dictionary:
	if not is_kind(kind) or not count in COUNTS:
		return {}
	return {str(CURRENCY[kind]): count}


## Summons left until the guarantee (1 = the next summon is guaranteed).
static func pity_left(kind: String, pity: int) -> int:
	return maxi(1, int(PITY.get(kind, 1)) - maxi(0, pity))


## Rolls `count` rarities. Returns {"rars": Array[int], "pity": the counter afterwards}.
static func roll(kind: String, count: int, pity: int, rng: RandomNumberGenerator) -> Dictionary:
	var rars: Array[int] = []
	var p: int = maxi(0, pity)
	var limit: int = int(PITY.get(kind, 1))
	var pity_rar: int = int(PITY_RARITY.get(kind, 5))
	var best: int = 0
	for i in count:
		var min_rar: int = 1
		if count >= 10 and i == count - 1 and best < TEN_MIN_RARITY:
			min_rar = TEN_MIN_RARITY
		if p >= limit - 1:
			min_rar = maxi(min_rar, pity_rar)
		var r: int = pick_rarity(kind, rng, min_rar)
		p = 0 if r >= pity_rar else p + 1
		best = maxi(best, r)
		rars.append(r)
	return {"rars": rars, "pity": p}


## One rarity by the kind's rates, limited to min_rar and above (renormalised).
static func pick_rarity(kind: String, rng: RandomNumberGenerator, min_rar: int = 1) -> int:
	var rates: Array = RATES.get(kind, RATES["normal"])
	var lo: int = clampi(min_rar, 1, rates.size())
	var total: float = 0.0
	for r in range(lo, rates.size() + 1):
		total += float(rates[r - 1])
	if total <= 0.0:
		return rates.size()
	var x: float = rng.randf() * total
	for r in range(lo, rates.size() + 1):
		x -= float(rates[r - 1])
		if x < 0.0:
			return r
	return rates.size()


## Element pair [lo, hi] for a hybrid of rarity 1..4: uniform over the 55 pairs, never a Supreme
## pair at rarity 4 (those are the Supreme Legends).
static func pick_pair(rar: int, rng: RandomNumberGenerator) -> Array[int]:
	var pairs: Array = []
	for a in GameData.ELEMENTS.size():
		for b in range(a, GameData.ELEMENTS.size()):
			if rar >= 4 and GameData.SUPREME_LEGENDS.has("%d_%d_4" % [a, b]):
				continue
			pairs.append([a, b])
	var pick: Array = pairs[rng.randi_range(0, pairs.size() - 1)]
	return [int(pick[0]), int(pick[1])]


## A Supreme Legend key ("lo_hi_4"), uniform over the five.
static func pick_supreme(rng: RandomNumberGenerator) -> String:
	var keys: Array = GameData.SUPREME_LEGENDS.keys()
	keys.sort()
	return str(keys[rng.randi_range(0, keys.size() - 1)])


static func genes(rar: int, rng: RandomNumberGenerator) -> Array[int]:
	var g: Array = GENES[clampi(rar, 1, 5) - 1]
	var out: Array[int] = []
	for _k in 5:
		out.append(rng.randi_range(int(g[0]), int(g[1])))
	return out


static func mutation_chance(rar: int) -> float:
	return MUT_CHANCE[clampi(rar, 1, 4) - 1]


## Lines for the «Шансы» window: [{"rar", "name", "pct"}] for the rarities this kind can give.
static func rate_lines(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rates: Array = RATES.get(kind, RATES["normal"])
	for r in range(1, rates.size() + 1):
		if float(rates[r - 1]) > 0.0:
			out.append({
				"rar": r, "name": str(GameData.RARITIES[r]["n"]), "pct": float(rates[r - 1]),
			})
	return out
