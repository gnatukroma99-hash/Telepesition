class_name CampaignRules
extends RefCounted
## AFK-1 shared rules (orchestrator): the Поход. 12 chapters x 20 stages; stage s (0-based) is
## chapter s / 20 + 1, number s % 20 + 1 (label «3-12»). Enemy levels rise smoothly from LEVEL_FIRST
## to LEVEL_LAST; stage 10 of a chapter has a guard boss, stage 20 a final boss (a Supreme Legend in
## chapters 4, 6, 8, 10 and 12). Enemy teams are deterministic per stage: a retry meets the same
## team. Pure functions; the progress (the number of cleared stages) lives in AfkState.

const CHAPTERS: int = 12
const PER_CHAPTER: int = 20
const TOTAL: int = CHAPTERS * PER_CHAPTER
const GUARD_INDEX: int = 9
const FINAL_INDEX: int = 19
const ENEMY_COUNT: int = 3
const LEVEL_FIRST: float = 1.0
const LEVEL_LAST: float = 200.0
const LEVEL_CURVE: float = 1.15
## Boss strength over a normal enemy of the stage (guard, final hybrid, final Supreme). A boss is
## one tier higher (a Supreme is tier 4 with the 1.55 multiplier); its level is set so that
## level x tier multiplier is this much above the stage's: a fair spike, never a wall.
const BOSS_POWER: Dictionary = {"guard": 0.10, "final": 0.15, "supreme": -0.20}
## Stat multiplier by tier 0..4 and for a Supreme (index 5), as in GameData.calc_stats.
const TIER_MULT: Array[float] = [1.0, 1.04, 1.14, 1.26, 1.42, 1.55]
## Gene ranges by enemy tier (bosses roll in the upper half).
const GENES: Array = [[5, 13], [12, 22], [16, 26], [21, 30], [24, 31]]
const MUT_CHANCE: Array[float] = [0.0, 0.15, 0.35, 0.62, 0.85]
## Colour variants an enemy of a tier may have (index into GameData.VARIANTS) and their weights.
const VARIANT_CAP: Array[int] = [0, 3, 4, 5, 6]
const VARIANT_WEIGHTS: Array[int] = [42, 20, 14, 10, 5, 5, 4]
## Name, element pool (GameData.ELEMENTS ids), base enemy tier, final Supreme key, backdrop.
const CHAPTER_LIST: Array[Dictionary] = [
	{"n": "Холмы Телепузиков", "els": [2, 1, 5, 9], "tier": 1, "rar": 1, "sup": "",
		"bg": "res://assets/afk/chapters/ch01.jpg"},
	{"n": "Цветочный лес", "els": [2, 1, 5], "tier": 1, "rar": 2, "sup": "",
		"bg": "res://assets/afk/chapters/ch02.jpg"},
	{"n": "Пузи-фабрика", "els": [3, 6, 0], "tier": 2, "rar": 2, "sup": "",
		"bg": "res://assets/afk/chapters/ch03.jpg"},
	{"n": "Огненные пещеры", "els": [0, 6, 8], "tier": 2, "rar": 3, "sup": "2_6_4",
		"bg": "res://assets/afk/chapters/ch04.jpg"},
	{"n": "Ледяные горы", "els": [4, 1, 5], "tier": 3, "rar": 3, "sup": "",
		"bg": "res://assets/afk/chapters/ch05.jpg"},
	{"n": "Грозовое плато", "els": [3, 5, 0], "tier": 3, "rar": 3, "sup": "0_3_4",
		"bg": "res://assets/afk/chapters/ch06.jpg"},
	{"n": "Песчаные дюны", "els": [6, 0, 5], "tier": 3, "rar": 4, "sup": "",
		"bg": "res://assets/afk/chapters/ch07.jpg"},
	{"n": "Сияющая долина", "els": [7, 4, 2], "tier": 4, "rar": 4, "sup": "4_7_4",
		"bg": "res://assets/afk/chapters/ch08.jpg"},
	{"n": "Тёмная чаща", "els": [8, 2, 6], "tier": 4, "rar": 4, "sup": "", "bg": ""},
	{"n": "Звёздный берег", "els": [9, 1, 7], "tier": 4, "rar": 4, "sup": "0_8_4", "bg": ""},
	{"n": "Сумеречный замок", "els": [8, 9, 3], "tier": 4, "rar": 4, "sup": "", "bg": ""},
	{"n": "Небесный Супердом", "els": [9, 7, 8, 0, 1, 2, 3, 4, 5, 6], "tier": 4, "rar": 4,
		"sup": "8_9_4", "bg": ""},
]
## First clear: [loot minutes, crystals] for a normal stage, the guard and the final.
const FIRST_CLEAR: Dictionary = {"normal": [10, 5], "guard": [30, 20], "final": [60, 40]}
## Every SCROLL_EVERY-th stage of a chapter gives a summon scroll; the final also a star scroll.
const SCROLL_EVERY: int = 10
## Battle speed x3 opens after this many cleared stages (chapter 2).
const SPEED3_AT: int = 40


static func clamp_stage(s: int) -> int:
	return clampi(s, 0, TOTAL - 1)


## Chapter 1..12 of a stage.
static func chapter_of(s: int) -> int:
	return clamp_stage(s) / PER_CHAPTER + 1


## Stage number inside its chapter, 0..19.
static func index_in_chapter(s: int) -> int:
	return clamp_stage(s) % PER_CHAPTER


## «3-12».
static func label(s: int) -> String:
	return "%d-%d" % [chapter_of(s), index_in_chapter(s) + 1]


static func first_stage_of(chapter: int) -> int:
	return (clampi(chapter, 1, CHAPTERS) - 1) * PER_CHAPTER


static func chapter_info(chapter: int) -> Dictionary:
	return CHAPTER_LIST[clampi(chapter, 1, CHAPTERS) - 1]


static func chapter_name(chapter: int) -> String:
	return str(chapter_info(chapter)["n"])


## Backdrop picture of a chapter ("" while it has none: show the sky).
static func chapter_backdrop(chapter: int) -> String:
	return str(chapter_info(chapter)["bg"])


## "" for a normal stage, "guard" (stage 10), "final" (stage 20) or "supreme" (stage 20 with a
## Supreme Legend boss).
static func boss_kind(s: int) -> String:
	var idx: int = index_in_chapter(s)
	if idx == GUARD_INDEX:
		return "guard"
	if idx == FINAL_INDEX:
		return "supreme" if str(chapter_info(chapter_of(s))["sup"]) != "" else "final"
	return ""


## The stage's enemy level (the boss gets BOSS_LVL on top).
static func stage_level(s: int) -> int:
	var t: float = float(clamp_stage(s)) / float(TOTAL - 1)
	var lvl: float = LEVEL_FIRST + (LEVEL_LAST - LEVEL_FIRST) * pow(t, LEVEL_CURVE)
	return clampi(int(round(lvl)), 1, AfkRules.MAX_LVL)


## Level the chest rates follow after `cleared` stages: the last cleared stage (the first stage's
## level before any clear).
static func loot_level(cleared: int) -> int:
	return stage_level(maxi(0, cleared - 1))


## Enemy specs of a stage (boss last): {"lvl", "tier", "rar", "e1", "e2", "genes", "v", "muts",
## "boss": bool, "sup": Supreme key or "", "seed": int for the looks}. Same stage = same specs.
static func enemy_specs(s: int) -> Array[Dictionary]:
	var st: int = clamp_stage(s)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("afk_stage_%d" % st)
	var info: Dictionary = chapter_info(chapter_of(st))
	var base_tier: int = int(info["tier"])
	var lvl: int = stage_level(st)
	var kind: String = boss_kind(st)
	var out: Array[Dictionary] = []
	var lead: int = rng.randi_range(0, (info["els"] as Array).size() - 1)
	for i in ENEMY_COUNT:
		var is_boss: bool = kind != "" and i == ENEMY_COUNT - 1
		var spec: Dictionary = {
			"lvl": maxi(1, lvl - 1 if i == 0 else lvl), "tier": base_tier, "boss": is_boss,
			"rar": int(info["rar"]), "sup": "", "seed": rng.randi(),
		}
		if is_boss:
			spec["tier"] = mini(4, base_tier + 1)
			var mult_idx: int = 5 if kind == "supreme" else int(spec["tier"])
			spec["lvl"] = boss_level(lvl, base_tier, mult_idx, kind)
			if kind == "supreme":
				spec["sup"] = str(info["sup"])
		_fill_spec(spec, info["els"], lead + i, rng)
		out.append(spec)
	return out


## Level of a boss with tier multiplier index `mult_idx` on a stage of level `lvl` and base tier.
static func boss_level(lvl: int, base_tier: int, mult_idx: int, kind: String) -> int:
	var power: float = float(lvl) * (1.0 + float(BOSS_POWER.get(kind, 0.0)))
	var lv: float = power * TIER_MULT[clampi(base_tier, 0, 4)] / TIER_MULT[clampi(mult_idx, 0, 5)]
	return clampi(int(round(lv)), 1, AfkRules.MAX_LVL)


## First-clear reward of a stage (raw: "loot_min" is resolved by AfkRules.resolve).
static func first_clear_reward(s: int) -> Dictionary:
	var kind: String = boss_kind(s)
	var key: String = "normal" if kind == "" else ("guard" if kind == "guard" else "final")
	var pair: Array = FIRST_CLEAR[key]
	var out: Dictionary = {"loot_min": int(pair[0]), "crystal": int(pair[1])}
	var idx: int = index_in_chapter(s)
	if (idx + 1) % SCROLL_EVERY == 0:
		out["scroll"] = 1
	if idx == FINAL_INDEX:
		out["star_scroll"] = 1
	return out


static func speed_unlocked(speed: int, cleared: int) -> bool:
	return speed <= 2 or cleared >= SPEED3_AT


## `lead`: this enemy's own chapter element (index into els, wrapped): the three enemies of a stage
## lead with different elements, so no stage fields one pair three times (a hard wall for a team
## that this pair resists).
static func _fill_spec(spec: Dictionary, els: Array, lead: int, rng: RandomNumberGenerator) -> void:
	var tier: int = int(spec["tier"])
	var e1: int = int(els[posmod(lead, els.size())])
	var e2: int = int(els[rng.randi_range(0, els.size() - 1)])
	if spec["sup"] != "":
		var parts: PackedStringArray = str(spec["sup"]).split("_")
		e1 = int(parts[0])
		e2 = int(parts[1])
	spec["e1"] = mini(e1, e2)
	spec["e2"] = maxi(e1, e2)
	if spec["sup"] != "":
		spec["rar"] = 5
	var g: Array = GENES[tier]
	var genes: Array[int] = []
	for _k in 5:
		genes.append(rng.randi_range(int(g[0]), int(g[1])))
	spec["genes"] = genes
	var total: int = 0
	for i in VARIANT_CAP[tier] + 1:
		total += VARIANT_WEIGHTS[i]
	var roll: int = rng.randi_range(0, total - 1)
	var v: int = 0
	while roll >= VARIANT_WEIGHTS[v]:
		roll -= VARIANT_WEIGHTS[v]
		v += 1
	spec["v"] = v
	var muts: Array[String] = []
	if rng.randf() < MUT_CHANCE[tier]:
		var ids: Array = GameData.MUTATIONS.map(func(m: Dictionary) -> String: return str(m["id"]))
		muts.append(str(ids[rng.randi_range(0, ids.size() - 1)]))
	spec["muts"] = muts
