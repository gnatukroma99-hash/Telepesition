class_name CollectionBook
extends RefCounted
## Stage 6В shared rules (orchestrator), AFK-2: the Пузипедия. 60 species - 55 element
## combinations (10 pure + 45 pairs) and the 5 Supreme Legends - plus 10 mutations and 7 colour
## variants = 77 entries. An entry is discovered once the player owns a creature that has it
## (founders count; wild enemies and Supreme demos do not). A Supreme Legend is its own species
## ("s:lo_hi_4"); it does not open the hybrid of its pair. For every combination the book also
## remembers the highest hybrid tier owned and whether its Supreme Legend was obtained. Every 10
## discoveries unlock a reward. Pure functions, no state.

const ELEMENT_COUNT: int = 10
const COMBO_COUNT: int = 55
const SUPREME_COUNT: int = 5
const SPECIES_COUNT: int = 60
const MUTATION_COUNT: int = 10
const VARIANT_COUNT: int = 7
const TOTAL: int = 77
const MILESTONE_EVERY: int = 10
const MILESTONE_COUNT: int = 7
## Milestone i (1-7, at 10, 20 ... 70 discoveries): crystals i * this (see milestone_reward).
const MILESTONE_CRYSTAL_STEP: int = 40
const MAX_TIER: int = 4


## "lo_hi" with lo <= hi, e.g. combo_key(5, 2) -> "2_5".
static func combo_key(a: int, b: int) -> String:
	return "%d_%d" % [mini(a, b), maxi(a, b)]


## All 55 combination keys in table order: lo 0..9, hi lo..9.
static func combo_keys() -> Array[String]:
	var out: Array[String] = []
	for lo in ELEMENT_COUNT:
		for hi in range(lo, ELEMENT_COUNT):
			out.append(combo_key(lo, hi))
	return out


## [lo, hi] of a combination key.
static func combo_elements(key: String) -> Array[int]:
	var parts: PackedStringArray = key.split("_")
	if parts.size() != 2:
		return [0, 0]
	return [int(parts[0]), int(parts[1])]


static func combo_entry(key: String) -> String:
	return "c:" + key


static func mutation_entry(mut_id: String) -> String:
	return "m:" + mut_id


static func variant_entry(v: int) -> String:
	return "v:%d" % v


## `sup_key`: a SUPREME_LEGENDS key ("lo_hi_4").
static func supreme_entry(sup_key: String) -> String:
	return "s:" + sup_key


## The 5 Supreme Legend keys in the order the Поход meets them (chapters 4, 6, 8, 10, 12).
static func supreme_keys() -> Array[String]:
	var out: Array[String] = []
	for c in range(1, CampaignRules.CHAPTERS + 1):
		var sup: String = str(CampaignRules.chapter_info(c).get("sup", ""))
		if sup != "" and GameData.SUPREME_LEGENDS.has(sup) and not sup in out:
			out.append(sup)
	return out


## The species entry of a creature: "s:lo_hi_4" for a Supreme Legend, else "c:lo_hi".
static func species_entry(p: Dictionary) -> String:
	var key: String = combo_key(int(p.get("e1", 0)), int(p.get("e2", 0)))
	if bool(p.get("supreme", false)) and has_supreme(key):
		return supreme_entry(key + "_4")
	return combo_entry(key)


## Every entry key of the book in display order: 55 combinations, 5 Supreme Legends,
## 10 mutations, 7 variants.
static func all_entries() -> Array[String]:
	var out: Array[String] = []
	for key in combo_keys():
		out.append(combo_entry(key))
	for sup in supreme_keys():
		out.append(supreme_entry(sup))
	for m: Dictionary in GameData.MUTATIONS:
		out.append(mutation_entry(str(m["id"])))
	for v in VARIANT_COUNT:
		out.append(variant_entry(v))
	return out


## Entry keys a creature brings: its species, each mutation it has, its colour variant.
static func entries_of(p: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if p.is_empty():
		return out
	out.append(species_entry(p))
	for m in p.get("muts", []):
		var e: String = mutation_entry(str(m))
		if not e in out:
			out.append(e)
	out.append(variant_entry(clampi(int(p.get("v", 0)), 0, VARIANT_COUNT - 1)))
	return out


static func tier_of(p: Dictionary) -> int:
	return clampi(int(p.get("tier", 0)), 0, MAX_TIER)


## A Supreme Legend exists for this combination (SUPREME_LEGENDS key "lo_hi_4").
static func has_supreme(key: String) -> bool:
	return GameData.SUPREME_LEGENDS.has(key + "_4")


static func percent(discovered: int) -> int:
	return clampi(floori(100.0 * float(discovered) / float(TOTAL)), 0, 100)


## How many milestones the number of discoveries has reached (0-7).
static func milestones_reached(discovered: int) -> int:
	return clampi(floori(float(discovered) / float(MILESTONE_EVERY)), 0, MILESTONE_COUNT)


## Raw reward of milestone i (1-7) + "at" (discoveries needed): crystals growing with i, a summon
## scroll on even milestones, a star scroll for the last one (AfkRules.resolve drops "at").
static func milestone_reward(i: int) -> Dictionary:
	var n: int = clampi(i, 1, MILESTONE_COUNT)
	var out: Dictionary = {"crystal": MILESTONE_CRYSTAL_STEP * n, "at": MILESTONE_EVERY * n}
	if n % 2 == 0:
		out["scroll"] = 1
	if n == MILESTONE_COUNT:
		out["star_scroll"] = 1
	return out
