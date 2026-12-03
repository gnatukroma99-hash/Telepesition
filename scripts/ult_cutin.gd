class_name UltCutin
extends Control
## 2D ultimate cut-in overlay: a collectible card over a slanted ribbon,
## element speed lines, diagonal energy slashes, specular sheen, and bold Russian title.

const FACE_FOCUS_Y: Dictionary = {
	"8_9_4": 0.34,
	"0_8_4": 0.30,
	"0_3_4": 0.31,
	"2_6_4": 0.33,
	"4_7_4": 0.33,
}

var _active: bool = false
var _elapsed: float = 0.0
var _duration: float = 1.05
var _side: String = "pl"
var _ult_name: String = ""
var _legend_name: String = ""
var _col_main: Color = Color("#7c5cff")
var _col_accent: Color = Color("#00e5ff")
var _streaks: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []

var _art_card: ArtCard
var _title_box: VBoxContainer = null
var _sub_lbl: Label = null
var _title_lbl: Label = null
var _glow_lbl: Label = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false


func _ready() -> void:
	_ensure_labels()
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)


func _on_settings_changed(key: String) -> void:
	if key == "quality" and _active:
		_seed_streaks()
		queue_redraw()


func play(
	ult: Dictionary, legend_key: String, side: String, dur: float = 1.05
) -> void:
	_ensure_labels()
	_side = side
	_duration = maxf(0.35, dur)
	_elapsed = 0.0
	_active = true
	visible = true

	var sup: Dictionary = GameData.SUPREME_LEGENDS.get(legend_key, {})
	_ult_name = str(ult.get("n", "ВЫСШАЯ УЛЬТА")).to_upper()
	_legend_name = str(sup.get("name", "ВЫСШАЯ ЛЕГЕНДА")).to_upper()
	_col_main = Color(str(ult.get("col", sup.get("fur", "#7c5cff"))))
	_col_accent = Color(str(sup.get("eye", sup.get("fur2", "#00e5ff"))))
	var cdiff := Vector3(
		_col_accent.r - _col_main.r, _col_accent.g - _col_main.g, _col_accent.b - _col_main.b
	)
	if cdiff.length() < 0.25:
		_col_accent = _col_main.lerp(Color.WHITE, 0.55)
	var tex: Texture2D = ArtCard.load_art(str(sup.get("art", "")))
	_art_card.visible = tex != null
	if tex != null:
		var face: Dictionary = sup.duplicate()
		var pair: PackedStringArray = legend_key.split("_")
		face["supreme"] = true
		face["e1"] = int(pair[0])
		face["e2"] = int(pair[1])
		_art_card.bind(face, tex)
		_art_card.set_crop_focus(float(FACE_FOCUS_Y.get(legend_key, 0.32)))
		_art_card.rotation_degrees = -6.0 if _side == "pl" else 6.0

	_seed_streaks()
	_apply_label_style()
	_layout_labels(0.0)
	queue_redraw()


func stop() -> void:
	_active = false
	_elapsed = 0.0
	visible = false
	queue_redraw()


func is_active() -> bool:
	return _active


func _process(delta: float) -> void:
	if not _active:
		return
	var scale_safe: float = maxf(Engine.time_scale, 0.05)
	var dt: float = minf(delta / scale_safe, 0.05)
	_elapsed += dt
	var u: float = clampf(_elapsed / _duration, 0.0, 1.0)
	_layout_labels(u)
	queue_redraw()
	if _elapsed >= _duration:
		stop()


func _draw() -> void:
	if not _active or size.x < 16.0 or size.y < 16.0:
		return
	var u: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var enter_t: float = _ease_out_cubic(clampf(u / 0.14, 0.0, 1.0))
	var exit_t: float = _ease_in_cubic(clampf((u - 0.84) / 0.16, 0.0, 1.0))
	var vis: float = enter_t * (1.0 - exit_t)
	var dir_s: float = 1.0 if _side == "pl" else -1.0

	# 1. Cinematic dark backdrop band with subtle element wash
	var bg_col: Color = _col_main.darkened(0.76)
	bg_col.a = 0.68 * vis
	draw_rect(Rect2(Vector2.ZERO, size), bg_col)

	# 2. Wide diagonal hero ribbon spanning full stage width
	var band_h: float = size.y * 0.72
	var cy: float = size.y * 0.50
	var slant: float = size.y * 0.09 * dir_s
	var slide_x: float = (1.0 - enter_t) * (-dir_s * size.x * 0.42) + exit_t * (dir_s * size.x * 0.35)

	var ribbon_pts := PackedVector2Array([
		Vector2(-60.0, cy - band_h * 0.5 + slant * 0.35),
		Vector2(size.x + 60.0, cy - band_h * 0.5 - slant * 0.35),
		Vector2(size.x + 60.0, cy + band_h * 0.5 - slant * 0.35),
		Vector2(-60.0, cy + band_h * 0.5 + slant * 0.35),
	])
	var r_dark: Color = _col_main.darkened(0.58)
	var r_mid: Color = _col_main.darkened(0.28)
	r_dark.a = 0.92 * vis
	r_mid.a = 0.88 * vis
	draw_polygon(
		ribbon_pts,
		PackedColorArray([r_dark, r_mid, r_dark, r_mid])
	)

	# 3. Animated high-speed streaks across the ribbon
	_draw_streaks(vis, dir_s, u)

	# 4. The empty slash still plays if no illustration is available.
	if not _art_card.visible:
		_draw_art_placeholder(ribbon_pts, slide_x, vis, dir_s, u)

	# 5. Crisp twin slashing energy lines framing the ribbon top & bottom
	_draw_slash_rails(ribbon_pts, vis, enter_t, dir_s)

	# 6. Geometric 4-point star sparkles around the cut-in
	_draw_sparks(vis, u)

	# 7. Title accent bar + diamond crest behind typography
	_draw_title_accent(vis, enter_t, dir_s)

	# 8. Entry / exit white slash flash burst
	var entry_flash: float = maxf(0.0, 1.0 - u / 0.11) * 0.52
	var exit_flash: float = clampf((u - 0.86) / 0.14, 0.0, 1.0) * 0.36
	var f_alpha: float = maxf(entry_flash, exit_flash)
	if f_alpha > 0.01:
		var fc: Color = _col_accent.lerp(Color.WHITE, 0.78)
		fc.a = f_alpha
		draw_rect(Rect2(Vector2.ZERO, size), fc)


func _draw_art_placeholder(
	ribbon_pts: PackedVector2Array, slide_x: float, vis: float, dir_s: float, u: float
) -> void:
	var panel_w: float = size.x * 0.42
	var x_left: float = (size.x * 0.035 if _side == "pl" else size.x * 0.545) + slide_x
	var x_right: float = x_left + panel_w
	var shear: float = size.y * 0.16 * dir_s
	var top_l: float = _rail_y(ribbon_pts[0], ribbon_pts[1], x_left + shear) + 4.0
	var top_r: float = _rail_y(ribbon_pts[0], ribbon_pts[1], x_right + shear) + 4.0
	var bot_r: float = _rail_y(ribbon_pts[3], ribbon_pts[2], x_right - shear) - 4.0
	var bot_l: float = _rail_y(ribbon_pts[3], ribbon_pts[2], x_left - shear) - 4.0
	var top_y: float = minf(top_l, top_r)
	var bot_y: float = maxf(bot_l, bot_r)

	var art_pts := PackedVector2Array([
		Vector2(x_left + shear, top_l),
		Vector2(x_right + shear, top_r),
		Vector2(x_right - shear, bot_r),
		Vector2(x_left - shear, bot_l),
	])

	# Drop shadow behind the slanted art slash
	var shadow_off := Vector2(10.0 * dir_s, 10.0)
	var shadow_pts := PackedVector2Array([
		art_pts[0] + shadow_off, art_pts[1] + shadow_off,
		art_pts[2] + shadow_off, art_pts[3] + shadow_off,
	])
	draw_colored_polygon(shadow_pts, Color(0.03, 0.01, 0.08, 0.78 * vis))

	# Outer luminous glow frame
	var glow_pad: float = 7.0
	var frame_pts := PackedVector2Array([
		art_pts[0] + Vector2(-glow_pad, -glow_pad),
		art_pts[1] + Vector2(glow_pad, -glow_pad),
		art_pts[2] + Vector2(glow_pad, glow_pad),
		art_pts[3] + Vector2(-glow_pad, glow_pad),
	])
	var border_col: Color = _col_accent.lerp(Color.WHITE, 0.35)
	border_col.a = 0.95 * vis
	draw_colored_polygon(frame_pts, border_col)

	draw_colored_polygon(art_pts, Color(_col_main.r, _col_main.g, _col_main.b, 0.92 * vis))

	# Specular light glint sweeping diagonally across the art
	var sheen_u: float = clampf((u - 0.10) / 0.58, -0.2, 1.2)
	if sheen_u > 0.0 and sheen_u < 1.0:
		var sx: float = lerpf(x_left - shear, x_right + shear, sheen_u)
		var sw: float = panel_w * 0.14
		var sheen_pts := PackedVector2Array([
			Vector2(sx + shear * 0.4, top_y),
			Vector2(sx + sw + shear * 0.4, top_y),
			Vector2(sx + sw - shear * 0.4, bot_y),
			Vector2(sx - shear * 0.4, bot_y),
		])
		draw_colored_polygon(sheen_pts, Color(1.0, 1.0, 1.0, 0.24 * vis * sin(sheen_u * PI)))

func _draw_streaks(vis: float, dir_s: float, u: float) -> void:
	for st: Dictionary in _streaks:
		var y: float = float(st["y"]) * size.y
		var length: float = float(st["len"]) * size.x
		var spd: float = float(st["spd"])
		var thick: float = float(st["thick"])
		var phase: float = float(st["phase"])
		var x_norm: float = fposmod(phase + u * spd * dir_s, 1.4) - 0.2
		var x0: float = x_norm * size.x
		var x1: float = x0 + length * dir_s
		var slope_y: float = -length * 0.06 * dir_s
		var c: Color = _col_accent if bool(st["bright"]) else _col_main.lerp(Color.WHITE, 0.45)
		c.a = float(st["alpha"]) * vis
		draw_line(Vector2(x0, y), Vector2(x1, y + slope_y), c, thick, true)


func _draw_slash_rails(
	ribbon: PackedVector2Array, vis: float, enter_t: float, dir_s: float
) -> void:
	var c_glow: Color = _col_accent
	c_glow.a = 0.88 * vis
	var c_core := Color(1.0, 0.99, 0.92, 0.96 * vis)
	var c_main: Color = _col_main.lerp(Color.WHITE, 0.25)
	c_main.a = 0.85 * vis

	var top_a: Vector2 = ribbon[0]
	var top_b: Vector2 = ribbon[1]
	var bot_a: Vector2 = ribbon[3]
	var bot_b: Vector2 = ribbon[2]
	draw_line(top_a, top_b, c_glow, 9.0, true)
	draw_line(top_a, top_b, c_core, 3.0, true)
	draw_line(bot_a, bot_b, c_glow, 9.0, true)
	draw_line(bot_a, bot_b, c_core, 3.0, true)

	# Secondary slim parallel speed rails above & below
	var off := Vector2(0.0, 14.0 * enter_t)
	draw_line(top_a - off, top_b - off, c_main, 2.5, true)
	draw_line(bot_a + off, bot_b + off, c_main, 2.5, true)
	if dir_s < 0.0:
		draw_line(top_b - off * 1.7, top_a - off * 1.7, c_glow, 1.5, true)
	else:
		draw_line(top_a - off * 1.7, top_b - off * 1.7, c_glow, 1.5, true)


func _draw_sparks(vis: float, u: float) -> void:
	for sp: Dictionary in _sparks:
		var p := Vector2(float(sp["x"]) * size.x, float(sp["y"]) * size.y)
		var r: float = float(sp["r"]) * (0.65 + 0.45 * sin(u * 14.0 + float(sp["ph"])))
		var c: Color = Color.WHITE.lerp(_col_accent, float(sp["mix"]))
		c.a = 0.90 * vis
		var pts := PackedVector2Array([
			p + Vector2(0.0, -r),
			p + Vector2(r * 0.24, -r * 0.24),
			p + Vector2(r, 0.0),
			p + Vector2(r * 0.24, r * 0.24),
			p + Vector2(0.0, r),
			p + Vector2(-r * 0.24, r * 0.24),
			p + Vector2(-r, 0.0),
			p + Vector2(-r * 0.24, -r * 0.24),
		])
		draw_colored_polygon(pts, c)


func _draw_title_accent(vis: float, enter_t: float, dir_s: float) -> void:
	var tx: float = size.x * 0.57 if _side == "pl" else size.x * 0.04
	var full_w: float = size.x * 0.38
	var tw: float = full_w * enter_t
	var bar_y: float = size.y * 0.385
	var c1: Color = _col_accent.lerp(Color.WHITE, 0.25)
	c1.a = 0.95 * vis
	var c2: Color = _col_main
	c2.a = 0.0
	var x0: float = tx if _side == "pl" else tx + full_w - tw
	var x1: float = x0 + tw
	var bar_pts := PackedVector2Array([
		Vector2(x0, bar_y - 2.0),
		Vector2(x1, bar_y - 2.0),
		Vector2(x1 - 7.0 * dir_s, bar_y + 2.0),
		Vector2(x0 - 7.0 * dir_s, bar_y + 2.0),
	])
	draw_polygon(bar_pts, PackedColorArray([c1, c2, c2, c1]))

	# Crisp diamond crest to the left (pl) or right (en) of the subtitle
	var cx: float = x0 - 16.0 if _side == "pl" else x1 + 16.0
	var cy: float = size.y * 0.335
	var cr: float = 8.0 * enter_t
	var crest := PackedVector2Array([
		Vector2(cx, cy - cr), Vector2(cx + cr, cy),
		Vector2(cx, cy + cr), Vector2(cx - cr, cy),
	])
	draw_colored_polygon(crest, Color(1.0, 0.96, 0.78, 0.95 * vis))


static func _rail_y(a: Vector2, b: Vector2, x: float) -> float:
	var t: float = clampf((x - a.x) / maxf(b.x - a.x, 1.0), 0.0, 1.0)
	return lerpf(a.y, b.y, t)


func _build_labels() -> void:
	_art_card = ArtCard.new()
	_art_card.name = &"ArtCard"
	_art_card.set_interactive(false)
	_art_card.set_compact(true)
	_art_card.hide()
	add_child(_art_card)

	_title_box = VBoxContainer.new()
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.add_theme_constant_override("separation", 18)
	add_child(_title_box)

	_sub_lbl = Label.new()
	_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.add_child(_sub_lbl)

	var title_stack := Control.new()
	title_stack.custom_minimum_size = Vector2(0.0, 96.0)
	title_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.add_child(title_stack)

	_glow_lbl = Label.new()
	_glow_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_stack.add_child(_glow_lbl)

	_title_lbl = Label.new()
	_title_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_stack.add_child(_title_lbl)


func _ensure_labels() -> void:
	if _title_box == null:
		_build_labels()


func _apply_label_style() -> void:
	var align: HorizontalAlignment = (
		HORIZONTAL_ALIGNMENT_LEFT if _side == "pl" else HORIZONTAL_ALIGNMENT_RIGHT
	)
	var big_sz: int = clampi(int(size.x * 0.036), 28, 46)
	var sub_sz: int = clampi(int(size.x * 0.015), 16, 20)

	_sub_lbl.text = "ВЫСШАЯ УЛЬТА" if _art_card.visible else "ВЫСШАЯ УЛЬТА  //  %s" % _legend_name
	_sub_lbl.horizontal_alignment = align
	_sub_lbl.add_theme_font_size_override("font_size", sub_sz)
	_sub_lbl.add_theme_color_override("font_color", _col_accent.lerp(Color.WHITE, 0.45))
	_sub_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.14, 0.95))
	_sub_lbl.add_theme_constant_override("outline_size", 5)

	_glow_lbl.text = _ult_name
	_glow_lbl.horizontal_alignment = align
	_glow_lbl.add_theme_font_size_override("font_size", big_sz)
	_glow_lbl.add_theme_color_override("font_color", _col_main)
	_glow_lbl.add_theme_color_override("font_outline_color", _col_main)
	_glow_lbl.add_theme_constant_override("outline_size", 14)
	_glow_lbl.position = Vector2(3.0, 4.0)

	_title_lbl.text = _ult_name
	_title_lbl.horizontal_alignment = align
	_title_lbl.add_theme_font_size_override("font_size", big_sz)
	_title_lbl.add_theme_color_override("font_color", Color("#fffdf5"))
	_title_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.02, 0.18, 0.98))
	_title_lbl.add_theme_constant_override("outline_size", 8)


func _layout_labels(u: float) -> void:
	if _title_box == null:
		return
	var enter_t: float = _ease_out_cubic(clampf(u / 0.16, 0.0, 1.0))
	var exit_t: float = _ease_in_cubic(clampf((u - 0.84) / 0.16, 0.0, 1.0))
	var vis: float = enter_t * (1.0 - exit_t)
	var dir_s: float = 1.0 if _side == "pl" else -1.0
	var box_w: float = maxf(260.0, size.x * 0.39)
	var base_x: float = size.x * 0.57 if _side == "pl" else size.x * 0.04
	var slide: float = (1.0 - enter_t) * (dir_s * 120.0) + exit_t * (-dir_s * 90.0)
	_title_box.position = Vector2(base_x + slide, size.y * 0.305)
	_title_box.size = Vector2(box_w, size.y * 0.46)
	_title_box.modulate.a = vis
	if _art_card.visible:
		_layout_art(u, exit_t, dir_s)


func _layout_art(u: float, exit_t: float, dir_s: float) -> void:
	var enter_t: float = _ease_out_cubic(clampf(u / 0.14, 0.0, 1.0))
	var slide_x: float = (1.0 - enter_t) * (-dir_s * size.x * 0.42) + exit_t * (dir_s * size.x * 0.35)
	var h: float = minf(size.y * 0.62, size.x * 0.38)
	var extent: Vector2 = Vector2(h * 1.07, h)
	var center := Vector2(size.x * (0.25 if _side == "pl" else 0.75) + slide_x, size.y * 0.50)
	_art_card.position = center - extent * 0.5
	_art_card.size = extent
	_art_card.pivot_offset = extent * 0.5
	_art_card.scale = Vector2.ONE * lerpf(1.0, 1.04, u)
	_art_card.modulate.a = enter_t * (1.0 - exit_t)
	_art_card.set_sweep_time(_elapsed)


func _seed_streaks() -> void:
	_streaks.clear()
	_sparks.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = _ult_name.hash() ^ 0x5A17
	var streak_n: int = GraphicsQuality.particle_count(26)
	var spark_n: int = GraphicsQuality.particle_count(14)
	for _i in streak_n:
		_streaks.append({
			"y": rng.randf_range(0.14, 0.86),
			"len": rng.randf_range(0.16, 0.42),
			"spd": rng.randf_range(1.6, 3.4),
			"thick": rng.randf_range(1.5, 4.8),
			"phase": rng.randf_range(0.0, 1.4),
			"alpha": rng.randf_range(0.28, 0.78),
			"bright": rng.randf() > 0.55,
		})
	for _j in spark_n:
		_sparks.append({
			"x": rng.randf_range(0.06, 0.94),
			"y": rng.randf_range(0.12, 0.88),
			"r": rng.randf_range(5.0, 14.0),
			"ph": rng.randf_range(0.0, TAU),
			"mix": rng.randf_range(0.0, 0.75),
		})


static func _ease_out_cubic(t: float) -> float:
	var inv: float = 1.0 - t
	return 1.0 - inv * inv * inv


static func _ease_in_cubic(t: float) -> float:
	return t * t * t
