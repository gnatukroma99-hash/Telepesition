class_name MegaCutin
extends Control
## Pooled Mega-Passive cut-in overlay: dims backdrop to 50%, slides a slanted stripe
## in the passive colour from the owner's side in 0.2 s with supreme art or a big
## portrait + Russian title, holds 0.8 s, and slides out in 0.2 s.
## mouse_filter is IGNORE everywhere; timing runs in _process so pause & time_scale work.

signal finished

const SLIDE_IN_SEC: float = 0.20
const HOLD_SEC: float = 0.80
const SLIDE_OUT_SEC: float = 0.20
const TOTAL_SEC: float = SLIDE_IN_SEC + HOLD_SEC + SLIDE_OUT_SEC
const DIM_ALPHA: float = 0.50

static var _art_cache: Dictionary = {}

var _active: bool = false
var _elapsed: float = 0.0
var _from_side: String = "pl"
var _title: String = ""
var _owner_name: String = ""
var _col: Color = Color("#a855f7")
var _col_accent: Color = Color("#ffd23f")
var _art_tex: Texture2D = null
var _using_art: bool = false
var _streaks: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []

var _portrait_rect: TextureRect = null
var _text_box: VBoxContainer = null
var _badge_row: HBoxContainer = null
var _crown_icon: TextureRect = null
var _sub_lbl: Label = null
var _title_lbl: Label = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false
	_build_ui()


func _ready() -> void:
	set_process(false)


func play(from_side: String, p: Dictionary, title: String, col: Color) -> void:
	_from_side = "en" if from_side == "en" else "pl"
	_title = title.strip_edges()
	_owner_name = GameData.display_name(p) if not p.is_empty() else ""
	_col = col
	_col_accent = col.lerp(Color.WHITE, 0.52)
	_elapsed = 0.0
	_active = true
	visible = true

	_bind_visual(p)
	_sub_lbl.text = _owner_name if not _owner_name.is_empty() else "Мега-пассивка"
	_title_lbl.text = _title
	var align: HorizontalAlignment = (
		HORIZONTAL_ALIGNMENT_LEFT if _from_side == "pl" else HORIZONTAL_ALIGNMENT_RIGHT
	)
	_sub_lbl.horizontal_alignment = align
	_title_lbl.horizontal_alignment = align
	_badge_row.alignment = (
		BoxContainer.ALIGNMENT_BEGIN if _from_side == "pl" else BoxContainer.ALIGNMENT_END
	)

	_seed_accents()
	_layout_children(0.0)
	set_process(true)
	queue_redraw()


func stop() -> void:
	_active = false
	_elapsed = 0.0
	visible = false
	set_process(false)
	queue_redraw()


func is_active() -> bool:
	return _active


func get_from_side() -> String:
	return _from_side


func get_title() -> String:
	return _title


func seek_for_preview(t: float) -> void:
	if not _active:
		return
	_elapsed = clampf(t, 0.0, TOTAL_SEC)
	_layout_children(_elapsed)
	queue_redraw()


func _process(delta: float) -> void:
	if not _active:
		set_process(false)
		return
	_elapsed += delta
	if _elapsed >= TOTAL_SEC:
		stop()
		finished.emit()
		return
	_layout_children(_elapsed)
	queue_redraw()


func _draw() -> void:
	if not _active or size.x < 16.0 or size.y < 16.0:
		return
	var st: Dictionary = _anim_state(_elapsed)
	var dim_v: float = float(st["dim"])
	var slide_x: float = float(st["slide_x"])
	var dir_s: float = 1.0 if _from_side == "pl" else -1.0

	# 1. Dim background to 50 %
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.02, 0.10, DIM_ALPHA * dim_v))

	# 2. Slanted stripe in the passive colour
	var band_h: float = _band_height()
	var cy: float = size.y * 0.46
	var slant: float = clampf(size.y * 0.036, 16.0, 32.0) * dir_s
	var x_pad: float = 80.0
	var top_l := Vector2(-x_pad + slide_x, cy - band_h * 0.5 + slant)
	var top_r := Vector2(size.x + x_pad + slide_x, cy - band_h * 0.5 - slant)
	var bot_r := Vector2(size.x + x_pad + slide_x, cy + band_h * 0.5 - slant)
	var bot_l := Vector2(-x_pad + slide_x, cy + band_h * 0.5 + slant)
	var stripe := PackedVector2Array([top_l, top_r, bot_r, bot_l])

	var c_deep: Color = _col.darkened(0.46)
	var c_mid: Color = _col.darkened(0.14)
	var c_bright: Color = _col.lerp(_col_accent, 0.30)
	c_deep.a = 0.94 * dim_v
	c_mid.a = 0.92 * dim_v
	c_bright.a = 0.90 * dim_v
	var cols := PackedColorArray(
		[c_bright, c_deep, c_mid, c_deep] if dir_s > 0.0 else [c_deep, c_bright, c_deep, c_mid]
	)
	draw_polygon(stripe, cols)

	# 3. Animated speed streaks inside stripe
	var u: float = clampf(_elapsed / TOTAL_SEC, 0.0, 1.0)
	_draw_streaks(cy, band_h, dir_s, dim_v, slide_x, u)

	# 4. Crisp luminous top and bottom rails
	var rail_glow := Color(_col_accent.r, _col_accent.g, _col_accent.b, 0.90 * dim_v)
	var rail_core := Color(1.0, 0.99, 0.95, 0.96 * dim_v)
	draw_line(top_l, top_r, rail_glow, 7.0, true)
	draw_line(top_l, top_r, rail_core, 2.5, true)
	draw_line(bot_l, bot_r, rail_glow, 7.0, true)
	draw_line(bot_l, bot_r, rail_core, 2.5, true)

	# 5. Slanted portrait / supreme art frame
	var rect_p: Rect2 = _portrait_frame_rect(slide_x)
	var shear: float = clampf(rect_p.size.y * 0.14, 16.0, 28.0) * dir_s
	var art_pts := PackedVector2Array([
		Vector2(rect_p.position.x + shear, rect_p.position.y),
		Vector2(rect_p.end.x + shear, rect_p.position.y),
		Vector2(rect_p.end.x - shear, rect_p.end.y),
		Vector2(rect_p.position.x - shear, rect_p.end.y),
	])
	var sh_off := Vector2(8.0 * dir_s, 8.0)
	var sh_pts := PackedVector2Array([
		art_pts[0] + sh_off, art_pts[1] + sh_off, art_pts[2] + sh_off, art_pts[3] + sh_off,
	])
	draw_colored_polygon(sh_pts, Color(0.03, 0.01, 0.09, 0.72 * dim_v))

	var gpad: float = 5.0
	var frame_pts := PackedVector2Array([
		art_pts[0] + Vector2(-gpad, -gpad),
		art_pts[1] + Vector2(gpad, -gpad),
		art_pts[2] + Vector2(gpad, gpad),
		art_pts[3] + Vector2(-gpad, gpad),
	])
	draw_colored_polygon(frame_pts, Color(_col_accent.r, _col_accent.g, _col_accent.b, 0.96 * dim_v))

	var bg_plate: Color = _col.darkened(0.68)
	bg_plate.a = 0.96 * dim_v
	draw_colored_polygon(art_pts, bg_plate)

	if _using_art and _art_tex != null:
		var zoom: float = lerpf(1.0, 1.08, u)
		var aspect: float = maxf(0.5, rect_p.size.x / maxf(rect_p.size.y, 1.0))
		var uv_h: float = clampf(0.64 / (aspect * zoom), 0.32, 0.70)
		var uv_w: float = clampf(uv_h * aspect, 0.48, 0.96)
		var u0: float = clampf(0.5 - uv_w * 0.5, 0.0, 1.0 - uv_w)
		var v0: float = clampf(0.32 - uv_h * 0.5, 0.0, 1.0 - uv_h)
		var uvs := PackedVector2Array([
			Vector2(u0, v0),
			Vector2(u0 + uv_w, v0),
			Vector2(u0 + uv_w, v0 + uv_h),
			Vector2(u0, v0 + uv_h),
		])
		var tint := Color(1.0, 1.0, 1.0, dim_v)
		draw_polygon(art_pts, PackedColorArray([tint, tint, tint, tint]), uvs, _art_tex)
		# Subtle diagonal sheen across supreme art
		var sheen_u: float = clampf((u - 0.14) / 0.56, -0.2, 1.2)
		if sheen_u > 0.0 and sheen_u < 1.0:
			var sx: float = lerpf(rect_p.position.x, rect_p.end.x, sheen_u)
			var sw: float = rect_p.size.x * 0.16
			var sheen := PackedVector2Array([
				Vector2(sx + shear * 0.5, rect_p.position.y),
				Vector2(sx + sw + shear * 0.5, rect_p.position.y),
				Vector2(sx + sw - shear * 0.5, rect_p.end.y),
				Vector2(sx - shear * 0.5, rect_p.end.y),
			])
			draw_colored_polygon(sheen, Color(1.0, 1.0, 1.0, 0.24 * dim_v * sin(sheen_u * PI)))

	# 6. 4-point sparkles
	_draw_sparks(cy, band_h, dim_v, slide_x, u)


func _build_ui() -> void:
	_portrait_rect = TextureRect.new()
	_portrait_rect.name = "PortraitRect"
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.visible = false
	add_child(_portrait_rect)

	_text_box = VBoxContainer.new()
	_text_box.name = "TitleBox"
	_text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_text_box.add_theme_constant_override("separation", 4)
	add_child(_text_box)

	_badge_row = HBoxContainer.new()
	_badge_row.name = "BadgeRow"
	_badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_row.add_theme_constant_override("separation", 8)
	_text_box.add_child(_badge_row)

	_crown_icon = TextureRect.new()
	_crown_icon.name = "CrownIcon"
	_crown_icon.texture = UiIcons.get_icon("crown")
	_crown_icon.custom_minimum_size = Vector2(24.0, 24.0)
	_crown_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crown_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_crown_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_crown_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_row.add_child(_crown_icon)

	_sub_lbl = Label.new()
	_sub_lbl.name = "OwnerLabel"
	_sub_lbl.theme_type_variation = &"OutlinedLabel"
	_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_row.add_child(_sub_lbl)

	_title_lbl = Label.new()
	_title_lbl.name = "PassiveTitleLabel"
	_title_lbl.theme_type_variation = &"TitleLabel"
	_title_lbl.add_theme_color_override("font_color", Color("#ffffff"))
	_title_lbl.add_theme_color_override("font_shadow_color", Color(0.08, 0.03, 0.18, 0.90))
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_box.add_child(_title_lbl)


func _bind_visual(p: Dictionary) -> void:
	_art_tex = null
	_using_art = false
	var art_path: String = str(p.get("art", ""))
	if not art_path.is_empty():
		_art_tex = _load_art(art_path)
		if _art_tex != null:
			_using_art = true
			_portrait_rect.visible = false
			return

	_portrait_rect.visible = true
	if not p.is_empty():
		Portraits.bind_portrait(_portrait_rect, p, 256)
		if _portrait_rect.texture == null:
			_portrait_rect.texture = UiIcons.element(int(p.get("e1", 0)))
			_portrait_rect.self_modulate.a = 1.0
	else:
		_portrait_rect.texture = UiIcons.get_icon("crown")
		_portrait_rect.self_modulate.a = 1.0


func _layout_children(t: float) -> void:
	if size.x < 16.0 or size.y < 16.0:
		return
	var st: Dictionary = _anim_state(t)
	var dim_v: float = float(st["dim"])
	var slide_x: float = float(st["slide_x"])
	var rect_p: Rect2 = _portrait_frame_rect(slide_x)

	_portrait_rect.position = rect_p.position + Vector2(8.0, 6.0)
	_portrait_rect.size = rect_p.size - Vector2(16.0, 12.0)
	_portrait_rect.modulate.a = dim_v

	var band_h: float = _band_height()
	var cy: float = size.y * 0.46
	var gap: float = 34.0
	var tx: float = 0.0
	var tw: float = 0.0
	if _from_side == "pl":
		tx = rect_p.end.x + gap
		tw = maxf(180.0, size.x - (rect_p.end.x - slide_x) - gap - 36.0)
	else:
		tw = maxf(180.0, (rect_p.position.x - slide_x) - gap - 36.0)
		tx = rect_p.position.x - gap - tw
	_text_box.position = Vector2(tx, cy - band_h * 0.42)
	_text_box.size = Vector2(tw, band_h * 0.84)
	_text_box.modulate.a = dim_v


func _band_height() -> float:
	return clampf(size.y * 0.27, 148.0, 224.0)


func _portrait_frame_rect(slide_x: float) -> Rect2:
	var band_h: float = _band_height()
	var cy: float = size.y * 0.46
	var ph: float = band_h * 1.12
	var pw: float = clampf(ph * (1.18 if _using_art else 1.02), 148.0, size.x * 0.34)
	var margin_x: float = clampf(size.x * 0.055, 28.0, 72.0)
	var px: float = (
		margin_x + slide_x if _from_side == "pl" else size.x - margin_x - pw + slide_x
	)
	return Rect2(Vector2(px, cy - ph * 0.5), Vector2(pw, ph))


func _anim_state(t: float) -> Dictionary:
	var dir_s: float = 1.0 if _from_side == "pl" else -1.0
	var off_w: float = maxf(size.x, 800.0) * 1.05
	if t < SLIDE_IN_SEC:
		var u: float = _ease_out_cubic(t / SLIDE_IN_SEC)
		return {"dim": u, "slide_x": -dir_s * off_w * (1.0 - u)}
	if t < SLIDE_IN_SEC + HOLD_SEC:
		var hu: float = (t - SLIDE_IN_SEC) / HOLD_SEC
		var drift: float = dir_s * lerpf(-6.0, 6.0, hu)
		return {"dim": 1.0, "slide_x": drift}
	var ou: float = _ease_in_cubic((t - SLIDE_IN_SEC - HOLD_SEC) / SLIDE_OUT_SEC)
	return {"dim": 1.0 - ou, "slide_x": dir_s * (6.0 + off_w * ou)}


func _seed_accents() -> void:
	_streaks.clear()
	_sparks.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_title + _from_side)
	var n_st: int = GraphicsQuality.particle_count(12)
	for i in range(n_st):
		_streaks.append({
			"y": rng.randf_range(-0.42, 0.42),
			"len": rng.randf_range(0.14, 0.34),
			"spd": rng.randf_range(0.9, 1.8),
			"thick": rng.randf_range(1.5, 4.0),
			"ph": rng.randf(),
			"alpha": rng.randf_range(0.16, 0.44),
		})
	var n_sp: int = GraphicsQuality.particle_count(8)
	for i in range(n_sp):
		_sparks.append({
			"x": rng.randf_range(0.06, 0.94),
			"y": rng.randf_range(-0.48, 0.48),
			"r": rng.randf_range(5.0, 12.0),
			"ph": rng.randf_range(0.0, TAU),
		})


func _draw_streaks(
	cy: float, band_h: float, dir_s: float, dim_v: float, slide_x: float, u: float
) -> void:
	for st: Dictionary in _streaks:
		var y: float = cy + float(st["y"]) * band_h
		var length: float = float(st["len"]) * size.x
		var x_norm: float = fposmod(float(st["ph"]) + u * float(st["spd"]) * dir_s, 1.4) - 0.2
		var x0: float = x_norm * size.x + slide_x * 0.5
		var x1: float = x0 + length * dir_s
		var c: Color = _col_accent
		c.a = float(st["alpha"]) * dim_v
		draw_line(Vector2(x0, y), Vector2(x1, y - length * 0.04 * dir_s), c, float(st["thick"]), true)


func _draw_sparks(
	cy: float, band_h: float, dim_v: float, slide_x: float, u: float
) -> void:
	for sp: Dictionary in _sparks:
		var px: float = float(sp["x"]) * size.x + slide_x * 0.85
		var py: float = cy + float(sp["y"]) * band_h
		var r: float = float(sp["r"]) * (0.65 + 0.38 * sin(u * 12.0 + float(sp["ph"])))
		var c := Color(1.0, 0.98, 0.90, 0.88 * dim_v)
		var p := Vector2(px, py)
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


static func _load_art(path: String) -> Texture2D:
	if _art_cache.has(path):
		return _art_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_art_cache[path] = tex
	return tex


static func _ease_out_cubic(x: float) -> float:
	var inv: float = 1.0 - clampf(x, 0.0, 1.0)
	return 1.0 - inv * inv * inv


static func _ease_in_cubic(x: float) -> float:
	var c: float = clampf(x, 0.0, 1.0)
	return c * c * c
