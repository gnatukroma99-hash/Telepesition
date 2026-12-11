class_name SummonBannerCard
extends PanelContainer
## R02-inspired ornate gold-framed banner showcase card for the Summon screen:
## double gold trim, corner diamond gems, and a baked featured pet medallion on desktop.
## Compact/phone hides the medallion so «Призыв ×10» stays above the fold with SeasonBanner.

const GOLD_BRIGHT: Color = Color("#ffe787")
const GOLD_RICH: Color = Color("#e5a530")
const STAR_ACCENT: Color = Color("#d8b4fe")
const PORTRAIT_PX: int = 128

var _kind: String = "normal"
var _season: String = ""
var _compact: bool = false
var _shown_key: String = ""

var _sb_outer: StyleBoxFlat = StyleBoxFlat.new()
var _sb_inner: StyleBoxFlat = StyleBoxFlat.new()
var _gem_pts: PackedVector2Array = PackedVector2Array()
var _gem_line: PackedVector2Array = PackedVector2Array()
var _hero_kit_frame: TextureRect = null
var _corner_bl: Texture2D = null
var _corner_br: Texture2D = null

@onready var _hero_wrap: CenterContainer = $InfoVBox/HeroWrap
@onready var _hero_frame: PanelContainer = $InfoVBox/HeroWrap/HeroFrame
@onready var _hero_portrait: TextureRect = $InfoVBox/HeroWrap/HeroFrame/Portrait


func _ready() -> void:
	_sb_outer.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_sb_outer.set_border_width_all(2)
	_sb_outer.set_corner_radius_all(18)
	_sb_inner.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_sb_inner.set_border_width_all(1)
	_sb_inner.set_corner_radius_all(14)
	_gem_pts.resize(4)
	_gem_line.resize(5)
	_corner_bl = UiKit.tex("corner_bl")
	_corner_br = UiKit.tex("corner_br")
	if is_instance_valid(_hero_frame):
		_hero_kit_frame = TextureRect.new()
		_hero_kit_frame.texture = UiKit.tex("frame_legendary")
		_hero_kit_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_hero_kit_frame.stretch_mode = TextureRect.STRETCH_SCALE
		_hero_kit_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hero_kit_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		_hero_frame.add_child(_hero_kit_frame)
	_apply_vis()


func set_banner(kind: String, season: String) -> void:
	_kind = kind
	_season = season
	if is_node_ready():
		_refresh_featured()
		queue_redraw()


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply_vis()
		queue_redraw()


func _apply_vis() -> void:
	if is_instance_valid(_hero_wrap):
		_hero_wrap.visible = not _compact
	_refresh_featured()


func _refresh_featured() -> void:
	if _compact or not is_instance_valid(_hero_portrait):
		return
	var sup_key: String = "8_9_4" if _kind == "star" else _normal_featured_key()
	if _shown_key == sup_key:
		return
	_shown_key = sup_key
	var demo: Dictionary = GameData.make_supreme_demo(sup_key)
	Portraits.bind_portrait(_hero_portrait, demo, PORTRAIT_PX)
	if is_instance_valid(_hero_frame):
		_hero_frame.theme_type_variation = (
			&"CardPanelR5" if _kind == "star" else &"CardPanelR4"
		)
	if is_instance_valid(_hero_kit_frame):
		_hero_kit_frame.texture = UiKit.tex("frame_supreme" if _kind == "star" else "frame_legendary")


func _normal_featured_key() -> String:
	if _season == Season.HALLOWEEN:
		return "0_8_4"
	if _season == Season.WINTER:
		return "4_7_4"
	return "0_3_4"


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if r.size.x <= 24.0 or r.size.y <= 24.0:
		return
	var is_star: bool = _kind == "star"
	var trim: Color = STAR_ACCENT if is_star else GOLD_BRIGHT
	if not is_star and _season == Season.HALLOWEEN:
		trim = Color("#fb923c")
	elif not is_star and _season == Season.WINTER:
		trim = Color("#7dd3fc")

	_sb_outer.border_color = trim
	draw_style_box(_sb_outer, r.grow(-0.5))

	_sb_inner.border_color = Color(GOLD_RICH.r, GOLD_RICH.g, GOLD_RICH.b, 0.50)
	draw_style_box(_sb_inner, r.grow(-4.0))

	var gem_col: Color = Color("#e879f9") if is_star else trim
	var inset: float = 9.0
	var rad: float = 4.5 if _compact else 5.5
	var corners: Array[Vector2] = [
		Vector2(inset, inset),
		Vector2(r.size.x - inset, inset),
	]
	for c: Vector2 in corners:
		_draw_gem(c, rad, gem_col)
	var c_sz: float = 22.0 if _compact else 28.0
	if _corner_bl != null:
		draw_texture_rect(_corner_bl, Rect2(3.0, r.size.y - c_sz - 3.0, c_sz, c_sz), false)
	if _corner_br != null:
		draw_texture_rect(
			_corner_br, Rect2(r.size.x - c_sz - 3.0, r.size.y - c_sz - 3.0, c_sz, c_sz), false
		)


func _draw_gem(c: Vector2, rad: float, col: Color) -> void:
	_gem_pts[0] = c + Vector2(0.0, -rad)
	_gem_pts[1] = c + Vector2(rad, 0.0)
	_gem_pts[2] = c + Vector2(0.0, rad)
	_gem_pts[3] = c + Vector2(-rad, 0.0)
	for i in 4:
		_gem_line[i] = _gem_pts[i]
	_gem_line[4] = _gem_pts[0]
	draw_colored_polygon(_gem_pts, col)
	draw_polyline(_gem_line, UiTokens.OUTLINE, 1.4, true)
