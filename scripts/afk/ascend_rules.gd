class_name AscendRules
extends RefCounted
## AFK-2 shared rules (orchestrator): stars by ascension, like AFK Arena (user's choice). Every
## star costs «Материал» - pets of the same species, i.e. the same element pair, of the target's
## rarity or lower (a Supreme Legend is the top form of its pair, so any pet of that pair feeds
## it; a Supreme never feeds a hybrid) - and «Корм»: pets of the target's rarity or higher
## (Legendary or higher for a Supreme); a Supreme Legend is never Корм. The target itself, team
## members and favourites are never used. A used pet gives back what its levels cost, like a
## release. Pure functions; GameData applies them (GameData.ascend*).

## Material and fodder for the star a pet reaches (index = the new star count - 1).
const MATERIAL_FOR_STAR: Array[int] = [0, 1, 1, 1, 1, 1, 1]
const FODDER_FOR_STAR: Array[int] = [0, 1, 1, 1, 1, 1, 1]
## Корм for a Supreme Legend: this rarity or higher (a Supreme cannot wait for five other Supremes).
const SUPREME_FODDER_RARITY: int = 4


## The species a material must share: the element pair "lo_hi" (a Supreme counts as its pair).
static func species_key(p: Dictionary) -> String:
	return CollectionBook.combo_key(int(p.get("e1", 0)), int(p.get("e2", 0)))


static func can_gain_star(p: Dictionary) -> bool:
	return AfkRules.stars_of(p) < AfkRules.max_stars(AfkRules.rarity_of(p))


## {"material": m, "fodder": f} for the next star; {} at the pet's highest star.
static func next_cost(p: Dictionary) -> Dictionary:
	if not can_gain_star(p):
		return {}
	var i: int = AfkRules.stars_of(p)
	return {"material": MATERIAL_FOR_STAR[i], "fodder": FODDER_FOR_STAR[i]}


static func fodder_min_rarity(target: Dictionary) -> int:
	return mini(AfkRules.rarity_of(target), SUPREME_FODDER_RARITY)


static func is_material(target: Dictionary, cand: Dictionary) -> bool:
	if _uid(cand) == _uid(target) or species_key(cand) != species_key(target):
		return false
	return AfkRules.rarity_of(cand) <= AfkRules.rarity_of(target)


static func is_fodder(target: Dictionary, cand: Dictionary) -> bool:
	if _uid(cand) == _uid(target) or bool(cand.get("supreme", false)):
		return false
	return AfkRules.rarity_of(cand) >= fodder_min_rarity(target)


## Material and fodder candidates among `roster` (pets whose uid is in `blocked` - the team and the
## favourites - are skipped), cheapest first: {"material": Array, "fodder": Array}. A pet may be in
## both lists; a pick uses it once.
static func candidates(target: Dictionary, roster: Array, blocked: Array) -> Dictionary:
	var mats: Array = []
	var feed: Array = []
	for p: Dictionary in roster:
		if _uid(p) == _uid(target) or _uid(p) in blocked:
			continue
		if is_material(target, p):
			mats.append(p)
		if is_fodder(target, p):
			feed.append(p)
	mats.sort_custom(cheaper)
	feed.sort_custom(cheaper)
	return {"material": mats, "fodder": feed}


## The cheapest full pick for the next star: {"material": Array[int], "fodder": Array[int]} (uids);
## {} when the pet is at its highest star or the roster does not have enough.
static func auto_pick(target: Dictionary, roster: Array, blocked: Array) -> Dictionary:
	var cost: Dictionary = next_cost(target)
	if cost.is_empty():
		return {}
	var cands: Dictionary = candidates(target, roster, blocked)
	var mat: Array[int] = []
	for p: Dictionary in cands["material"]:
		if mat.size() < int(cost["material"]):
			mat.append(_uid(p))
	var feed: Array[int] = []
	for p: Dictionary in cands["fodder"]:
		if feed.size() < int(cost["fodder"]) and not _uid(p) in mat:
			feed.append(_uid(p))
	if mat.size() < int(cost["material"]) or feed.size() < int(cost["fodder"]):
		return {}
	return {"material": mat, "fodder": feed}


## True when the uids form a valid pick for the next star (right counts, every pet in the roster,
## suitable, not blocked, no pet twice).
static func is_valid_pick(
	target: Dictionary, material: Array, fodder: Array, roster: Array, blocked: Array
) -> bool:
	var cost: Dictionary = next_cost(target)
	if cost.is_empty() or material.size() != int(cost["material"]):
		return false
	if fodder.size() != int(cost["fodder"]):
		return false
	var used: Array = []
	for uid in material + fodder:
		if int(uid) in used or int(uid) in blocked or int(uid) == _uid(target):
			return false
		used.append(int(uid))
	for uid in material:
		var m: Dictionary = _find(roster, int(uid))
		if m.is_empty() or not is_material(target, m):
			return false
	for uid in fodder:
		var f: Dictionary = _find(roster, int(uid))
		if f.is_empty() or not is_fodder(target, f):
			return false
	return true


## What the used pets give back together (AfkRules.release_refund of each).
static func refund_of(pets: Array) -> Dictionary:
	var out: Dictionary = {}
	for p: Dictionary in pets:
		var r: Dictionary = AfkRules.release_refund(p)
		for id in r:
			out[id] = int(out.get(id, 0)) + int(r[id])
	return out


## The next star in numbers: {"stars", "cap", "cap_before", "bonus_pct"} ({} at the highest star).
static func preview(p: Dictionary) -> Dictionary:
	if not can_gain_star(p):
		return {}
	var s: int = AfkRules.stars_of(p)
	return {
		"stars": s + 1, "cap": AfkRules.cap_for_stars(s + 1),
		"cap_before": AfkRules.cap_for_stars(s), "bonus_pct": roundi(AfkRules.STAR_BONUS * 100.0),
	}


## Sort order of material/fodder, cheapest first: lower rarity, fewer stars, lower level, fewer
## mutations, older.
static func cheaper(a: Dictionary, b: Dictionary) -> bool:
	var ka: Array = _worth(a)
	var kb: Array = _worth(b)
	for i in ka.size():
		if ka[i] != kb[i]:
			return ka[i] < kb[i]
	return false


static func _worth(p: Dictionary) -> Array:
	return [
		AfkRules.rarity_of(p), AfkRules.stars_of(p), int(p.get("lvl", 1)),
		(p.get("muts", []) as Array).size(), _uid(p),
	]


static func _uid(p: Dictionary) -> int:
	return int(p.get("uid", 0))


static func _find(roster: Array, uid: int) -> Dictionary:
	for p: Dictionary in roster:
		if _uid(p) == uid:
			return p
	return {}
