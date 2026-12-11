class_name UiTokens
extends RefCounted
## Single source of truth for UI colours, spacing, radii, typography, and motion tokens.
## Style: "коллекционные карточки в ночном небе" (night default + light day counterpart).

const SP_1: int = 8
const SP_2: int = 16
const SP_3: int = 24
const SP_4: int = 32

const R_S: int = 12
const R_M: int = 20
const R_L: int = 28

const FS_BADGE: int = 14
const FS_BODY: int = 16
const FS_SUB: int = 20
const FS_TITLE: int = 26
const FS_HEAD: int = 34

const TOUCH_MIN: int = 48
const TOUCH_MIN_COMPACT: int = 56

const HOVER_SCALE: float = 1.03
const PRESS_SCALE: float = 0.96
const T_PRESS: float = 0.08
const T_HOVER: float = 0.12
const T_SCREEN: float = 0.18
const LONG_PRESS_SEC: float = 0.4

const GOLD: Color = Color("#ffd23f")
const OUTLINE: Color = Color("#231338")

const FONT_PATHS: Dictionary = {
	"regular": "res://assets/fonts/Nunito-Regular.ttf",
	"semibold": "res://assets/fonts/Nunito-SemiBold.ttf",
	"extrabold": "res://assets/fonts/Nunito-ExtraBold.ttf",
}

const NIGHT: Dictionary = {
	"sky_top": Color("#140b2e"),
	"sky_bottom": Color("#3a1f68"),
	"bg": Color("#160d28"),
	"surface": Color("#23153c"),
	"surface_2": Color("#301e52"),
	"surface_3": Color("#40286b"),
	"border": Color("#8c6838"),
	"border_strong": Color("#d9aa4e"),
	"text": Color("#fbf3e4"),
	"text_dim": Color("#d5c3e6"),
	"text_faint": Color("#a18cba"),
	"accent": Color("#8b46f5"),
	"accent_hover": Color("#a363ff"),
	"accent_pressed": Color("#6d2bd4"),
	"on_accent": Color("#ffffff"),
	"focus": Color("#ffe066"),
	"success": Color("#34d399"),
	"danger": Color("#ff5c7c"),
	"warning": Color("#fb923c"),
	"info": Color("#38bdf8"),
	"overlay": Color(0.05, 0.03, 0.12, 0.74),
	"shadow": Color(0.04, 0.02, 0.10, 0.58),
}

const DAY: Dictionary = {
	"sky_top": Color("#5bc8ff"),
	"sky_bottom": Color("#c4f2be"),
	"bg": Color("#f3e7d0"),
	"surface": Color("#f7ecd4"),
	"surface_2": Color("#ecdab8"),
	"surface_3": Color("#dfc79a"),
	"border": Color("#c29644"),
	"border_strong": Color("#94631a"),
	"text": Color("#2b170e"),
	"text_dim": Color("#452b19"),
	"text_faint": Color("#694a33"),
	"accent": Color("#7c3aed"),
	"accent_hover": Color("#6d28d9"),
	"accent_pressed": Color("#5b21b6"),
	"on_accent": Color("#ffffff"),
	"focus": Color("#b45309"),
	"success": Color("#047857"),
	"danger": Color("#c8193a"),
	"warning": Color("#b45309"),
	"info": Color("#0369a1"),
	"overlay": Color(0.12, 0.07, 0.20, 0.54),
	"shadow": Color(0.24, 0.13, 0.06, 0.24),
}

const GAME_DATA_SCRIPT: GDScript = preload("res://scripts/game_data.gd")


static func col(key: String, night: bool = true) -> Color:
	var pal: Dictionary = NIGHT if night else DAY
	return pal.get(key, Color.MAGENTA)


static func rarity_color(rar: int) -> Color:
	var rars: Dictionary = GAME_DATA_SCRIPT.RARITIES
	var cfg: Dictionary = rars.get(rar, rars[1])
	return Color(str(cfg["c"]))


static func element_color(el: int) -> Color:
	var els: Array = GAME_DATA_SCRIPT.ELEMENTS
	if el < 0 or el >= els.size():
		return col("accent")
	var cfg: Dictionary = els[el]
	return Color(str(cfg["c"]))


static func element_id(el: int) -> String:
	var els: Array = GAME_DATA_SCRIPT.ELEMENTS
	if el < 0 or el >= els.size():
		return ""
	var cfg: Dictionary = els[el]
	return str(cfg["id"])


static func font(kind: String) -> Font:
	var path: String = str(FONT_PATHS.get(kind, FONT_PATHS["regular"]))
	if ResourceLoader.exists(path):
		var loaded: Resource = ResourceLoader.load(path)
		if loaded is Font:
			return loaded as Font
	return ThemeDB.fallback_font
