class_name SpeciesInfo
extends RefCounted
## Pure lookup & formatting helpers for the 60-species Пузипедия (55 combinations + 5 Supremes).

const SUFFIXES: Array[String] = ["", "пуз", "пузик", "тубби", "прайм"]

static var _art_cache: Dictionary = {}


static func is_supreme(entry_id: String) -> bool:
	return entry_id.begins_with("s:")


static func combo_key_of(entry_id: String) -> String:
	if entry_id.begins_with("s:"):
		var raw: String = entry_id.trim_prefix("s:")
		var parts: PackedStringArray = raw.split("_")
		if parts.size() >= 2:
			return "%d_%d" % [int(parts[0]), int(parts[1])]
	return entry_id.trim_prefix("c:")


static func supreme_key_of(entry_id: String) -> String:
	return entry_id.trim_prefix("s:") if entry_id.begins_with("s:") else ""


static func elements_of(entry_id: String) -> Array[int]:
	return CollectionBook.combo_elements(combo_key_of(entry_id))


## Display name as the game names that species: Supreme name, founder name (pure tier 0), or
## hybrid stem + tier suffix (e.g. «Пиро-акватубби»).
static func species_name(entry_id: String, best_tier: int = 1) -> String:
	if is_supreme(entry_id):
		var sk: String = supreme_key_of(entry_id)
		var sup_cfg: Dictionary = GameData.SUPREME_LEGENDS.get(sk, {})
		return str(sup_cfg.get("name", sk))
	var e: Array[int] = elements_of(entry_id)
	var lo: int = clampi(e[0], 0, GameData.ELEMENTS.size() - 1)
	var hi: int = clampi(e[1], 0, GameData.ELEMENTS.size() - 1)
	if lo == hi and best_tier <= 0:
		return str(GameData.FOUNDERS[lo]["name"])
	var t: int = clampi(best_tier if best_tier >= 1 else 1, 1, SUFFIXES.size() - 1)
	return (
		str(GameData.ELEMENTS[lo]["head"]) + "-"
		+ str(GameData.ELEMENTS[hi]["mid"]) + SUFFIXES[t]
	)


## Chapter number (1..12) where this Supreme Legend is the final boss, or 0 if none.
static func supreme_chapter(sup_key: String) -> int:
	if sup_key.is_empty():
		return 0
	for ch in range(1, CampaignRules.CHAPTERS + 1):
		if str(CampaignRules.chapter_info(ch).get("sup", "")) == sup_key:
			return ch
	return 0


## «Где найти» lines for the species detail card.
static func where_to_find(entry_id: String) -> Array[String]:
	if is_supreme(entry_id):
		var lines: Array[String] = [
			"Звёздный призыв — 4 %",
			"Обычный призыв — 0,5 %",
		]
		var ch: int = supreme_chapter(supreme_key_of(entry_id))
		if ch > 0:
			lines.append("Босс главы %d Похода · %s" % [ch, CampaignRules.chapter_name(ch)])
		return lines
	return [
		"Обычный призыв",
		"Звёздный призыв (Эпическая и выше)",
	]


## Number of pets of this exact species currently in GameData.roster.
static func owned_count(entry_id: String) -> int:
	var n: int = 0
	for p_v in GameData.roster:
		var p: Dictionary = p_v
		if CollectionBook.species_entry(p) == entry_id:
			n += 1
	return n


## Counts discovered per Пузипедия category: species (0..60), mutations (0..10), variants (0..7).
static func category_counts() -> Dictionary:
	var sp: int = 0
	for k: String in CollectionBook.combo_keys():
		if GameData.collection_has(CollectionBook.combo_entry(k)):
			sp += 1
	for sk: String in CollectionBook.supreme_keys():
		if GameData.collection_has(CollectionBook.supreme_entry(sk)):
			sp += 1
	var muts: int = 0
	for m: Dictionary in GameData.MUTATIONS:
		if GameData.collection_has(CollectionBook.mutation_entry(str(m["id"]))):
			muts += 1
	var vars: int = 0
	for v in range(CollectionBook.VARIANT_COUNT):
		if GameData.collection_has(CollectionBook.variant_entry(v)):
			vars += 1
	return {
		"species": sp,
		"mutations": muts,
		"variants": vars,
		"total": GameData.collection_count(),
	}


static func supreme_art(sup_key: String) -> Texture2D:
	if sup_key.is_empty():
		return null
	if _art_cache.has(sup_key):
		return _art_cache[sup_key] as Texture2D
	var cfg: Dictionary = GameData.SUPREME_LEGENDS.get(sup_key, {})
	var path: String = str(cfg.get("art", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_art_cache[sup_key] = tex
	return tex
