class_name UiIcons
extends RefCounted
## Central catalogue and loader for all hand-crafted UI SVG icons.

const ICON_DIR: String = "res://assets/icons"

const ELEMENT_IDS: Array[String] = [
	"fire", "water", "leaf", "bolt", "ice",
	"wind", "earth", "light", "shadow", "star",
]

const STAT_IDS: Array[String] = [
	"stat_hp", "stat_atk", "stat_def", "stat_mag", "stat_spd",
]

const IDS: Array[String] = [
	"custard",
	"tab_home", "tab_lab", "tab_arena", "tab_legends", "tab_goals",
	"el_fire", "el_water", "el_leaf", "el_bolt", "el_ice",
	"el_wind", "el_earth", "el_light", "el_shadow", "el_star",
	"rar_1", "rar_2", "rar_3", "rar_4", "rar_5",
	"st_burn", "st_stun", "st_freeze", "st_curse",
	"mutation", "crown", "lock", "day", "night", "settings",
	"star", "star_empty",
	"stat_hp", "stat_atk", "stat_def", "stat_mag", "stat_spd",
	"arrow_left", "arrow_right", "close", "check", "team",
	"release", "art", "model", "sound", "music",
	"fullscreen", "vibration", "shake", "speed", "battery", "reset",
	"trophy", "swords", "heal", "mutagen", "breed",
	"xp", "passive", "ult", "info", "warning",
	"rename", "sort", "filter", "flag", "dna",
	"capsule", "heart", "unlock", "eye", "retry",
	"target", "recipe", "hourglass",
	"finger", "heart_outline", "postcard", "pumpkin",
	"exp", "scroll", "star_scroll", "crystal", "chest", "auto",
]

const KIT_ICONS: Dictionary = {
	"custard": "icon_custard",
	"exp": "icon_exp",
	"scroll": "icon_scroll",
	"star_scroll": "icon_star_scroll",
	"crystal": "icon_crystal",
	"star": "star_full",
	"star_empty": "star_empty",
	"tab_goals": "icon_scroll",
}

static var _cache: Dictionary = {}


static func get_icon(id: String) -> Texture2D:
	if id.is_empty():
		return null
	if _cache.has(id):
		return _cache[id] as Texture2D
	if KIT_ICONS.has(id):
		var kit_tex: Texture2D = UiKit.tex(str(KIT_ICONS[id]))
		if kit_tex != null:
			_cache[id] = kit_tex
			return kit_tex
	var path: String = "%s/%s.svg" % [ICON_DIR, id]
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_cache[id] = tex
	return tex


static func element(el: int) -> Texture2D:
	if el < 0 or el >= ELEMENT_IDS.size():
		return null
	return get_icon("el_" + ELEMENT_IDS[el])


static func rarity(rar: int) -> Texture2D:
	if rar < 1 or rar > 5:
		return null
	return get_icon("rar_%d" % rar)


static func status(st_id: String) -> Texture2D:
	if st_id.is_empty():
		return null
	return get_icon("st_" + st_id)


static func stat(i: int) -> Texture2D:
	if i < 0 or i >= STAT_IDS.size():
		return null
	return get_icon(STAT_IDS[i])
