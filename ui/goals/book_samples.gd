class_name BookSamples
extends RefCounted
## Deterministic display-only creatures: no new uids, RNG calls or roster changes.

const ROMAN: Array[String] = ["0", "I", "II", "III", "IV"]


static func creature(key: String, tier: int, supreme: bool = false, variant: int = 0) -> Dictionary:
	var elements: Array[int] = CollectionBook.combo_elements(key)
	var lo: int = elements[0]
	var hi: int = elements[1]
	var founder: Dictionary = GameData.FOUNDERS[lo]
	var p: Dictionary = {
		"uid": -50000 - lo * 100 - hi * 7 - variant - (10000 if supreme else 0),
		"name": pair_name(key),
		"e1": lo, "e2": hi, "tier": maxi(0, tier), "v": variant, "rar": 2,
		"lvl": 12, "xp": 0, "genes": [18, 18, 18, 18, 18],
		"ant": founder["ant"], "hat": founder["hat"], "spooky": lo == 8 or hi == 8,
		"tv": "classic", "wings": "none", "ear_type": 0, "pat": 0,
		"art": "", "supreme": false, "muts": [], "pass": {"st": [], "u": [], "m": ""},
	}
	p.merge(HybridPalette.palette(lo, hi, variant), true)
	if variant in [3, 5]:
		p["spooky"] = true
	if variant in [5, 6]:
		p["tv"] = "cracked_red" if variant == 5 else "aurora"
	if lo == hi and tier <= 0 and variant == 0:
		for field: String in ["fur", "fur2", "hair", "eye", "skin"]:
			p[field] = founder[field]
		p["fur_b"] = founder["fur"]
		p["name"] = founder["name"]
	if supreme and CollectionBook.has_supreme(key):
		var demo: Dictionary = GameData.SUPREME_LEGENDS[key + "_4"]
		for field: String in [
			"name", "fur", "fur2", "hair", "eye", "skin", "ant", "hat", "spooky", "tv",
			"wings", "art",
		]:
			p[field] = demo[field]
		p.merge({"supreme": true, "tier": 4, "rar": 5, "v": 6, "ear_type": 2, "pat": 4}, true)
		p["fur_b"] = demo["fur2"]
		p["muts"] = demo["default_muts"].duplicate()
	return p


static func supreme_creature(sup_key: String) -> Dictionary:
	var key: String = SpeciesInfo.combo_key_of("s:" + sup_key)
	return creature(key, 4, true)


static func pair_name(key: String) -> String:
	var e: Array[int] = CollectionBook.combo_elements(key)
	if e[0] == e[1]:
		return str(GameData.ELEMENTS[e[0]]["n"])
	return "%s + %s" % [GameData.ELEMENTS[e[0]]["n"], GameData.ELEMENTS[e[1]]["n"]]


static func recipe(key: String) -> String:
	var e: Array[int] = CollectionBook.combo_elements(key)
	if e[0] == e[1]:
		return "Обычный и звёздный призыв (%s)" % GameData.ELEMENTS[e[0]]["n"]
	return "Обычный и звёздный призыв (%s и %s)" % [
		GameData.ELEMENTS[e[0]]["n"], GameData.ELEMENTS[e[1]]["n"],
	]
