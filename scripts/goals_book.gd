class_name GoalsBook
extends RefCounted
## Permanent discoveries survive releasing or changing a creature.

var seen: Dictionary = {}
var tiers: Dictionary = {}
var supremes: Dictionary = {}
var claimed: int = 0
## uid -> discovery of the pets revealed since the last begin_reveal() (one breed or one summon).
var _discoveries: Dictionary = {}


## Starts a new reveal (a summon of 1 or 10): earlier discoveries are forgotten.
func begin_reveal() -> void:
	_discoveries.clear()


func record(p: Dictionary, reveal: bool = false) -> void:
	if p.is_empty():
		return
	var key: String = CollectionBook.combo_key(int(p.get("e1", 0)), int(p.get("e2", 0)))
	var species: String = CollectionBook.species_entry(p)
	var sup: bool = species.begins_with("s:")
	var new_species: bool = not seen.has(species)
	var before: int = int(tiers.get(key, -1))
	var tier: int = CollectionBook.tier_of(p)
	var muts: Array[String] = []
	var variant: bool = false
	var allowed: Array[String] = CollectionBook.all_entries()
	for entry in CollectionBook.entries_of(p):
		if not entry in allowed or seen.has(entry):
			continue
		seen[entry] = true
		if entry.begins_with("m:"):
			muts.append(entry.trim_prefix("m:"))
		elif entry.begins_with("v:"):
			variant = true
	if sup:
		supremes[key] = true
	elif key in CollectionBook.combo_keys():
		tiers[key] = maxi(before, tier)
	var tier_up: bool = not sup and before >= 0 and tier > before
	if reveal and (new_species or tier_up or not muts.is_empty() or variant):
		_discoveries[int(p.get("uid", 0))] = {
			"combo": new_species, "tier": tier_up, "muts": muts, "variant": variant,
		}


## What a pet of the latest reveal discovered ({} = nothing new or not in the latest reveal).
func discovery_of(uid: int) -> Dictionary:
	if uid <= 0:
		return {}
	return (_discoveries.get(uid, {}) as Dictionary).duplicate(true)


func ready() -> int:
	return maxi(0, CollectionBook.milestones_reached(seen.size()) - claimed)


func claim() -> Dictionary:
	if ready() <= 0:
		return {}
	claimed += 1
	return CollectionBook.milestone_reward(claimed)


func stats() -> Dictionary:
	var out: Dictionary = {"discovered": seen.size(), "muts_found": 0, "vars_found": 0, "top_tier": 0}
	for entry: String in seen:
		if entry.begins_with("m:"):
			out["muts_found"] += 1
		elif entry.begins_with("v:"):
			out["vars_found"] += 1
	for tier: int in tiers.values():
		out["top_tier"] = maxi(int(out["top_tier"]), tier)
	return out


func to_dict() -> Dictionary:
	var supreme_keys: Array = supremes.keys()
	supreme_keys.sort()
	return {
		"seen": seen.keys(), "tiers": tiers.duplicate(),
		"supremes": supreme_keys, "claimed": claimed,
	}


func from_dict(raw: Dictionary) -> void:
	seen.clear()
	tiers.clear()
	supremes.clear()
	_discoveries.clear()
	var allowed: Array[String] = CollectionBook.all_entries()
	for entry in GoalsCodec.array(raw.get("seen")):
		if entry is String and entry in allowed:
			seen[entry] = true
	var saved_tiers: Dictionary = GoalsCodec.object(raw.get("tiers"))
	var saved_supremes: Array = GoalsCodec.array(raw.get("supremes"))
	for key in CollectionBook.combo_keys():
		if seen.has(CollectionBook.combo_entry(key)):
			tiers[key] = mini(CollectionBook.MAX_TIER, GoalsCodec.number(saved_tiers.get(key)))
		var sup_seen: bool = seen.has(CollectionBook.supreme_entry(key + "_4"))
		if CollectionBook.has_supreme(key) and (key in saved_supremes or sup_seen):
			supremes[key] = true
	claimed = mini(
		CollectionBook.milestones_reached(seen.size()), GoalsCodec.number(raw.get("claimed"))
	)
