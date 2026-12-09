class_name UltButton
extends Button
## Supreme Legend ultimate button: themed CardButtonR5 container with a dedicated
## portrait/radial-gauge canvas and crisp wrapped title/status labels (zero overlap).

const RING_SEGS: int = 48
const NORMAL_SIZE: Vector2 = Vector2(256.0, 116.0)
const COMPACT_SIZE: Vector2 = Vector2(114.0, 74.0)
const NORMAL_RING_BOX: Vector2 = Vector2(78.0, 78.0)
const COMPACT_RING_BOX: Vector2 = Vector2(38.0, 38.0)

static var _icon_cache: Dictionary = {}

var ratio: float = 0.0
var ready_state: bool = false
var accent_col: Color = Color("#f59e0b")
var portrait_tex: Texture2D = null
var ult_title: String = ""

var _art_path: String = ""
var _pulse_t: float = 0.0
var _compact: bool = false
var _margin: MarginContainer
var _row: HBoxContainer
var _ring_ctrl: Control
var _name_lbl: Label
var _status_lbl: Label
var _badge_lbl: Label


func _ready() -> void:
	theme_type_variation = &"CardButtonR5"
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text = ""

	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)

	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_child(_row)

	_ring_ctrl = Control.new()
	_ring_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring_ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ring_ctrl.draw.connect(_draw_ring)
	_row.add_child(_ring_ctrl)

	var text_vb := VBoxContainer.new()
	text_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_vb.add_theme_constant_override("separation", 2)
	_row.add_child(text_vb)

	_name_lbl = Label.new()
	_name_lbl.theme_type_variation = &"ChipLabel"
	_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_vb.add_child(_name_lbl)

	_status_lbl = Label.new()
	_status_lbl.theme_type_variation = &"DimLabel"
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_vb.add_child(_status_lbl)

	_badge_lbl = Label.new()
	_badge_lbl.theme_type_variation = &"BadgeLabel"
	_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_badge_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_badge_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_badge_lbl.offset_right = -8.0
	_badge_lbl.offset_top = 4.0
	add_child(_badge_lbl)

	_apply_layout()
	_refresh_labels()
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)


func _on_settings_changed(key: String) -> void:
	if key == "quality" and is_instance_valid(_ring_ctrl):
		_ring_ctrl.queue_redraw()


func _process(delta: float) -> void:
	if visible and ready_state and not disabled:
		_pulse_t += delta
		if is_instance_valid(_ring_ctrl):
			_ring_ctrl.queue_redraw()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	if is_node_ready():
		_apply_layout()
		_refresh_labels()
		_ring_ctrl.queue_redraw()


func set_auto_dim(auto_on: bool, queued: bool = false) -> void:
	if is_instance_valid(_margin):
		_margin.modulate.a = 1.0 if (not auto_on or queued) else 0.76


func update_state(
	art_path: String, ult_name: String, p_ratio: float, is_ready: bool, col: Color
) -> void:
	ratio = clampf(p_ratio, 0.0, 1.0)
	ready_state = is_ready
	accent_col = col
	ult_title = ult_name
	if art_path != _art_path:
		_art_path = art_path
		portrait_tex = (
			load(art_path) as Texture2D
			if (art_path != "" and ResourceLoader.exists(art_path))
			else null
		)
	if is_node_ready():
		_refresh_labels()
		_ring_ctrl.queue_redraw()


func _apply_layout() -> void:
	custom_minimum_size = COMPACT_SIZE if _compact else NORMAL_SIZE
	var mx: int = 8 if _compact else 12
	var my: int = 6 if _compact else 10
	_margin.add_theme_constant_override("margin_left", mx)
	_margin.add_theme_constant_override("margin_right", mx)
	_margin.add_theme_constant_override("margin_top", my)
	_margin.add_theme_constant_override("margin_bottom", my)
	_row.add_theme_constant_override("separation", 8 if _compact else 12)
	_ring_ctrl.custom_minimum_size = COMPACT_RING_BOX if _compact else NORMAL_RING_BOX
	if _compact:
		_name_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		_name_lbl.clip_text = true
		_name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_status_lbl.visible = false
	else:
		_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_name_lbl.clip_text = false
		_name_lbl.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		_status_lbl.visible = true


func _refresh_labels() -> void:
	_name_lbl.text = ("Ульта!" if ready_state else "Ульта") if _compact else ult_title
	var pct: int = int(round(ratio * 100.0))
	_status_lbl.text = "Ульта готова!" if ready_state else "Энергия: %d%%" % pct
	_status_lbl.theme_type_variation = &"GoldLabel" if ready_state else &"DimLabel"
	var show_key: bool = not _compact and not Platform.is_phone()
	if ready_state:
		_badge_lbl.text = "Q" if show_key else ""
		_badge_lbl.visible = show_key
	else:
		_badge_lbl.text = "%d%%" % pct
		_badge_lbl.visible = _compact


func _draw_ring() -> void:
	var sz: Vector2 = _ring_ctrl.size
	var c: Vector2 = sz * 0.5
	var pr: float = 14.0 if _compact else 27.0
	var rr: float = 17.5 if _compact else 32.0
	var pulse: float = (0.5 + 0.5 * sin(_pulse_t * 5.0)) if (ready_state and not disabled) else 0.0

	if ready_state and not disabled:
		var g1 := Color(accent_col.r, accent_col.g, accent_col.b, 0.24 + pulse * 0.28)
		var g2 := Color(1.0, 0.9, 0.45, 0.45 + pulse * 0.4)
		_ring_ctrl.draw_arc(c, rr + 2.5 + pulse * 1.8, 0.0, TAU, RING_SEGS, g1, 3.5, true)
		_ring_ctrl.draw_arc(c, rr + 1.2, 0.0, TAU, RING_SEGS, g2, 1.6, true)

	_ring_ctrl.draw_circle(c, pr + 1.0, UiTokens.OUTLINE)
	if portrait_tex != null:
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		pts.resize(RING_SEGS)
		uvs.resize(RING_SEGS)
		for i in RING_SEGS:
			var a: float = TAU * float(i) / float(RING_SEGS)
			var ca: float = cos(a)
			var sa: float = sin(a)
			pts[i] = c + Vector2(ca, sa) * pr
			uvs[i] = Vector2(0.5 + ca * 0.33, 0.34 + sa * 0.33)
		var tint: Color = Color.WHITE if ready_state else Color(0.62, 0.58, 0.72, 1.0)
		_ring_ctrl.draw_polygon(pts, PackedColorArray([tint]), uvs, portrait_tex)
	else:
		_ring_ctrl.draw_circle(c, pr, accent_col.darkened(0.45))

	_ring_ctrl.draw_arc(c, pr, 0.0, TAU, RING_SEGS, UiTokens.OUTLINE, 2.0, true)
	_ring_ctrl.draw_arc(
		c, rr, 0.0, TAU, RING_SEGS, Color(0.08, 0.05, 0.16, 0.85),
		3.6 if _compact else 4.8, true
	)
	if ratio > 0.005:
		var end_a: float = -PI * 0.5 + TAU * ratio
		var segs: int = maxi(8, int(float(RING_SEGS) * ratio))
		var col: Color = accent_col.lerp(UiTokens.GOLD, 0.35) if ready_state else accent_col
		var w_arc: float = 3.2 if _compact else 4.4
		_ring_ctrl.draw_arc(c, rr, -PI * 0.5, end_a, segs, col, w_arc, true)
		_ring_ctrl.draw_arc(c, rr, -PI * 0.5, end_a, segs, col.lightened(0.45), 1.5, true)
		_ring_ctrl.draw_circle(
			c + Vector2(cos(end_a), sin(end_a)) * rr, 2.0 if _compact else 2.8, Color.WHITE
		)

	if ready_state and not disabled and not _compact:
		var spark_n: int = GraphicsQuality.particle_count(4)
		for k in spark_n:
			var sa: float = _pulse_t * 1.4 + float(k) * (TAU / float(spark_n))
			var sp: Vector2 = c + Vector2(cos(sa), sin(sa)) * (rr + 2.2)
			_ring_ctrl.draw_circle(sp, 2.0 + pulse * 0.8, Color(1.0, 0.95, 0.75, 0.88))


static func sized_icon(tex: Texture2D, px: int) -> Texture2D:
	if tex == null:
		return null
	var k: String = "%d_%d" % [tex.get_rid().get_id(), px]
	if _icon_cache.has(k):
		return _icon_cache[k] as Texture2D
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return tex
	if img.is_compressed():
		img.decompress()
	img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	var out: Texture2D = ImageTexture.create_from_image(img)
	_icon_cache[k] = out
	return out
