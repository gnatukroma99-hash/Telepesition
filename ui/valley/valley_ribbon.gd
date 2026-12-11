class_name ValleyRibbon
extends Control
## Painted R16 kit ribbon label for a Valley building (R01):
## UiKit.nine("ribbon") scroll banner, dark-brown bold text readable on parchment,
## softly pulsing red notification dot (dot_red) from GameData.valley_badges(), and bounce feedback.

const FONT_EXTRABOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")
const INK_COLOR: Color = Color("#3a1e0a")
const INK_OUTLINE: Color = Color("#fff4d6")
const DOT_PX: float = 24.0

var _bg: NinePatchRect
var _label: Label
var _dot: TextureRect
var _ls: LabelSettings
var _compact: bool = false
var _badge_on: bool = false
var _hovered: bool = false
var _bounce_t: float = 0.0
var _pulse_t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = UiKit.nine("ribbon", 0.24)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_ls = LabelSettings.new()
	_ls.font = FONT_EXTRABOLD
	_ls.font_size = 17
	_ls.font_color = INK_COLOR
	_ls.outline_size = 3
	_ls.outline_color = INK_OUTLINE

	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.label_settings = _ls
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)

	_dot = UiKit.icon_rect("dot_red", DOT_PX)
	_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_dot.offset_left = -DOT_PX * 0.72
	_dot.offset_right = DOT_PX * 0.28
	_dot.offset_top = -DOT_PX * 0.25
	_dot.offset_bottom = DOT_PX * 0.75
	_dot.pivot_offset = Vector2(DOT_PX * 0.5, DOT_PX * 0.5)
	_dot.visible = false
	add_child(_dot)
	_apply_compact()


func set_title(txt: String) -> void:
	if is_instance_valid(_label):
		_label.text = txt
		_sync_min_size()


func set_badge(on: bool) -> void:
	_badge_on = on
	if is_instance_valid(_dot):
		_dot.visible = on


func has_badge() -> bool:
	return _badge_on


func set_hovered(on: bool) -> void:
	if _hovered == on:
		return
	_hovered = on
	modulate = Color(1.12, 1.08, 0.98, 1.0) if on else Color.WHITE


func trigger_bounce() -> void:
	_bounce_t = 1.0


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply_compact()


func step_anim(dt: float) -> void:
	_pulse_t += dt
	if _badge_on and is_instance_valid(_dot):
		var sc: float = 1.0 + 0.12 * sin(_pulse_t * 4.2)
		_dot.scale = Vector2(sc, sc)
	if _bounce_t > 0.001:
		_bounce_t = maxf(0.0, _bounce_t - dt * 5.0)
		pivot_offset = size * 0.5
		var b: float = 1.0 + 0.14 * sin(_bounce_t * PI)
		scale = Vector2(b, b)
	elif scale != Vector2.ONE:
		scale = Vector2.ONE


func _apply_compact() -> void:
	_ls.font_size = 16 if _compact else 18
	_label.offset_top = 4.0 if _compact else 5.0
	_label.offset_bottom = -2.0
	_sync_min_size()


func _sync_min_size() -> void:
	if not is_instance_valid(_label):
		return
	var tw: float = _label.get_combined_minimum_size().x
	var pad_x: float = 64.0 if _compact else 78.0
	var h: float = 48.0 if _compact else 54.0
	custom_minimum_size = Vector2(maxf(124.0, tw + pad_x), h)
