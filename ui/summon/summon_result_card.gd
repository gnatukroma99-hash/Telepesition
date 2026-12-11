class_name SummonResultCard
extends Button
## Single collectible card inside the 2x5 SummonResults grid (R05):
## starts face down with an ornate Teletubby medallion back glowing in the pet's rarity colour;
## tapping flips it open (bigger flash for Legendary/Supreme); tapping a flipped card inspects it.

signal pet_chosen(pet: Dictionary)
signal card_flipped(card: SummonResultCard)

const PORTRAIT_PX: int = 128
const FLIP_DUR: float = 0.22
const RARITY_STARS_SCENE: PackedScene = preload("res://ui/rarity_stars.tscn")
const GOLD_TRIM: Color = Color("#f5c451")
const BACK_BG: Color = Color("#241c4a")

static var _halo_tex: GradientTexture2D = null

var _pet: Dictionary = {}
var _rar: int = 1
var _rar_col: Color = Color("#64748b")
var _is_new: bool = false
var _compact: bool = false
var _glow_phase: float = 0.0
var _face_up: bool = true
var _flipping: bool = false
var _flip_t: float = 0.0
var _flip_flash: float = 0.0

var _margin: MarginContainer
var _vbox: VBoxContainer
var _portrait_box: Control
var _portrait: TextureRect
var _stars: RarityStars
var _name_lbl: Label
var _new_plate: PanelContainer
var _new_lbl: Label
var _kit_frame: TextureRect

var _sb_bg: StyleBoxFlat = StyleBoxFlat.new()
var _sb_glow: StyleBoxFlat = StyleBoxFlat.new()
var _sb_inner: StyleBoxFlat = StyleBoxFlat.new()
var _sb_flash: StyleBoxFlat = StyleBoxFlat.new()
var _sb_focus: StyleBoxFlat = StyleBoxFlat.new()
var _star_pts: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	text = ""
	theme_type_variation = &"CardButtonR1"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_init_styles()
	_build_ui()
	pressed.connect(_on_pressed)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_apply_compact()


func bind_pet(pet: Dictionary, is_new: bool, face_up: bool = false) -> void:
	_pet = pet
	_is_new = is_new
	_rar = AfkRules.rarity_of(pet)
	_rar_col = SummonCeremony.rarity_color(_rar)
	_face_up = face_up
	_flipping = false
	_flip_t = 1.0 if face_up else 0.0
	_flip_flash = 0.0
	scale = Vector2.ONE
	theme_type_variation = StringName("CardButtonR%d" % _rar)
	if is_node_ready():
		_apply_pet()


func flip_open(instant: bool = false) -> void:
	if _face_up and not _flipping:
		return
	if instant:
		_face_up = true
		_flipping = false
		_flip_t = 1.0
		_flip_flash = 0.0
		scale = Vector2.ONE
		_sync_face_vis()
		queue_redraw()
		card_flipped.emit(self)
		return
	if _flipping:
		return
	_flipping = true
	_flip_t = 0.0
	Sfx.play("card_flip", {"pitch": 0.94 + float(_rar) * 0.04})


func set_face_down() -> void:
	_face_up = false
	_flipping = false
	_flip_t = 0.0
	_flip_flash = 0.0
	scale = Vector2.ONE
	_sync_face_vis()
	queue_redraw()


func step_flip(dt: float) -> bool:
	var active: bool = false
	if _flipping:
		active = true
		_flip_t = minf(1.0, _flip_t + dt / FLIP_DUR)
		pivot_offset = size * 0.5
		if _flip_t < 0.5:
			scale = Vector2(maxf(0.05, 1.0 - _flip_t * 2.0), 1.0)
		else:
			if not _face_up:
				_face_up = true
				_sync_face_vis()
				_flip_flash = 1.0 if _rar >= 4 else 0.48
				if _rar >= 4:
					Sfx.play("reveal_%d" % _rar)
				card_flipped.emit(self)
			scale = Vector2(clampf((_flip_t - 0.5) * 2.0, 0.05, 1.0), 1.0)
		if _flip_t >= 1.0:
			_flipping = false
			scale = Vector2.ONE
		queue_redraw()
	if _flip_flash > 0.005:
		active = true
		_flip_flash = maxf(0.0, _flip_flash - dt * 3.0)
		queue_redraw()
	return active


func is_face_up() -> bool:
	return _face_up and not _flipping


func is_flipping() -> bool:
	return _flipping


func get_pet() -> Dictionary:
	return _pet


func is_high_rarity() -> bool:
	return _rar >= 4


func set_glow_phase(t: float) -> void:
	_glow_phase = t
	if visible and (not _face_up or _rar >= 4):
		queue_redraw()


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply_compact()


func _init_styles() -> void:
	_sb_glow.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_sb_glow.set_border_width_all(4)
	_sb_glow.set_corner_radius_all(16)
	_sb_bg.set_border_width_all(3)
	_sb_bg.set_corner_radius_all(14)
	_sb_inner.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_sb_inner.set_border_width_all(1)
	_sb_inner.set_corner_radius_all(10)
	_sb_flash.set_corner_radius_all(14)
	_sb_focus.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_sb_focus.border_color = Color("#67e8f9")
	_sb_focus.set_border_width_all(3)
	_sb_focus.set_corner_radius_all(16)
	_star_pts.resize(16)


func _build_ui() -> void:
	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)

	_vbox = VBoxContainer.new()
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_theme_constant_override("separation", 3)
	_margin.add_child(_vbox)

	_portrait_box = Control.new()
	_portrait_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_portrait_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_child(_portrait_box)

	_portrait = TextureRect.new()
	_portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_box.add_child(_portrait)

	_stars = RARITY_STARS_SCENE.instantiate() as RarityStars
	_stars.alignment = BoxContainer.ALIGNMENT_CENTER
	_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_child(_stars)

	_name_lbl = Label.new()
	_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_lbl.clip_text = true
	_name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_lbl.theme_type_variation = &"NameLabelR1"
	_vbox.add_child(_name_lbl)

	_new_plate = PanelContainer.new()
	_new_plate.name = "NewBadge"
	_new_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_new_plate.theme_type_variation = &"RarityPlateR4"
	_new_plate.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_new_plate.position = Vector2(6.0, 6.0)
	_new_plate.visible = false
	add_child(_new_plate)

	_new_lbl = Label.new()
	_new_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_new_lbl.theme_type_variation = &"BadgeLabel"
	_new_lbl.text = "Новое!"
	_new_plate.add_child(_new_lbl)

	_kit_frame = TextureRect.new()
	_kit_frame.name = "RarityKitFrame"
	_kit_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_kit_frame.stretch_mode = TextureRect.STRETCH_SCALE
	_kit_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kit_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_kit_frame.visible = false
	add_child(_kit_frame)
	move_child(_kit_frame, 0)

	if not _pet.is_empty():
		_apply_pet()


func _apply_pet() -> void:
	Portraits.bind_portrait(_portrait, _pet, PORTRAIT_PX)
	_stars.set_rarity(AfkRules.stars_of(_pet))
	_name_lbl.theme_type_variation = StringName("NameLabelR%d" % _rar)
	_name_lbl.text = GameData.display_name(_pet)
	_apply_kit_frame()
	_sync_face_vis()
	queue_redraw()


func _apply_kit_frame() -> void:
	if is_instance_valid(_kit_frame):
		_kit_frame.texture = UiKit.rarity_frame(_rar)


func _sync_face_vis() -> void:
	if not is_node_ready():
		return
	_margin.visible = _face_up
	_new_plate.visible = _face_up and _is_new
	if is_instance_valid(_kit_frame):
		_kit_frame.visible = _face_up
	if _face_up and not _pet.is_empty():
		tooltip_text = "%s (%s)" % [
			GameData.display_name(_pet), str(GameData.RARITIES[_rar]["n"]),
		]
	else:
		tooltip_text = "Нажми, чтобы открыть карточку"


func _apply_compact() -> void:
	_margin.add_theme_constant_override("margin_left", 10 if _compact else 16)
	_margin.add_theme_constant_override("margin_right", 10 if _compact else 16)
	_margin.add_theme_constant_override("margin_top", 12 if _compact else 16)
	_margin.add_theme_constant_override("margin_bottom", 14 if _compact else 20)
	_vbox.add_theme_constant_override("separation", 2 if _compact else 4)
	_stars.add_theme_constant_override("separation", 2 if _compact else 4)
	_stars.set_star_size(11 if _compact else 14)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if r.size.x <= 6.0 or r.size.y <= 6.0:
		return
	var hovered: bool = is_hovered()
	var pulse: float = 0.5 + 0.5 * sin(_glow_phase * 3.8)

	if not _face_up:
		_draw_card_back(r, hovered, pulse)
	else:
		_draw_card_front(r, hovered, pulse)

	if _flip_flash > 0.01:
		var fc: Color = _rar_col.lerp(Color.WHITE, 0.55 if _rar >= 4 else 0.72)
		fc.a = clampf(_flip_flash * (0.82 if _rar >= 4 else 0.55), 0.0, 0.85)
		_sb_flash.bg_color = fc
		draw_style_box(_sb_flash, r.grow(-2.0))

	if has_focus():
		draw_style_box(_sb_focus, r.grow(-1.0))


func _draw_card_back(r: Rect2, hovered: bool, pulse: float) -> void:
	# Rarity glow hint around every card back (stronger for Epic / Legendary / Supreme)
	var glow_strength: float = 0.25 if _rar <= 1 else (0.45 if _rar == 2 else 0.72)
	var glow_col: Color = _rar_col.lightened(0.28)
	glow_col.a = glow_strength * (0.65 + 0.35 * pulse)
	_sb_glow.border_color = glow_col
	_sb_glow.shadow_color = Color(_rar_col.r, _rar_col.g, _rar_col.b, glow_col.a * 0.85)
	_sb_glow.shadow_size = 14 if _rar >= 5 else (11 if _rar == 4 else (7 if _rar == 3 else 4))
	draw_style_box(_sb_glow, r.grow(-1.0))

	var fill: Color = BACK_BG.lerp(_rar_col, 0.16 + (0.08 if hovered else 0.0))
	_sb_bg.bg_color = fill
	_sb_bg.border_color = _rar_col.lerp(GOLD_TRIM, 0.45 if _rar < 4 else 0.20)
	draw_style_box(_sb_bg, r.grow(-2.0))

	var halo_t: GradientTexture2D = _get_halo_tex()
	var ctr: Vector2 = r.get_center()
	var rad: float = minf(r.size.x, r.size.y) * (0.46 if _rar >= 4 else 0.36)
	var halo_c: Color = _rar_col.lightened(0.30)
	halo_c.a = (0.34 if _rar >= 4 else 0.20) + 0.14 * pulse
	draw_texture_rect(
		halo_t, Rect2(ctr - Vector2(rad, rad), Vector2(rad * 2.0, rad * 2.0)), false, halo_c
	)

	_sb_inner.border_color = GOLD_TRIM.lerp(_rar_col, 0.35)
	_sb_inner.border_color.a = 0.65
	draw_style_box(_sb_inner, r.grow(-6.5))

	# Centered 8-point starburst + cute Teletubby antenna crest (R05 motif)
	var emb_r: float = minf(r.size.x, r.size.y) * 0.26
	for k in range(16):
		var ang: float = float(k) * PI * 0.125
		var dist: float = emb_r if k % 2 == 0 else emb_r * 0.56
		_star_pts[k] = ctr + Vector2(cos(ang), sin(ang)) * dist
	var emb_col: Color = GOLD_TRIM.lerp(_rar_col, 0.25 if _rar >= 3 else 0.10)
	emb_col.a = 0.85
	draw_colored_polygon(_star_pts, emb_col)
	draw_circle(ctr, emb_r * 0.54, BACK_BG.lerp(_rar_col, 0.22))
	draw_arc(ctr, emb_r * 0.54, 0.0, TAU, 28, GOLD_TRIM, 2.0, true)
	var crest_r: float = emb_r * 0.28
	draw_arc(ctr + Vector2(0.0, crest_r * 0.35), crest_r, 0.0, TAU, 20, GOLD_TRIM, 2.2, true)
	draw_circle(ctr + Vector2(0.0, -crest_r * 1.15), crest_r * 0.42, GOLD_TRIM)
	draw_line(
		ctr + Vector2(0.0, -crest_r * 0.65), ctr + Vector2(0.0, -crest_r * 0.85),
		GOLD_TRIM, 2.2, true
	)


func _draw_card_front(r: Rect2, hovered: bool, pulse: float) -> void:
	if _rar >= 4:
		var glow_col: Color = _rar_col.lightened(0.28)
		glow_col.a = 0.45 + 0.35 * pulse
		_sb_glow.border_color = glow_col
		_sb_glow.shadow_color = Color(_rar_col.r, _rar_col.g, _rar_col.b, 0.45 + 0.30 * pulse)
		_sb_glow.shadow_size = 12 if _rar >= 5 else 9
		draw_style_box(_sb_glow, r.grow(-1.0))

	var bg_base: Color = Color("#1b1336") if GameData.night_mode else Color("#f8f4ff")
	var tint_w: float = 0.24 if _rar >= 4 else 0.14
	var fill: Color = bg_base.lerp(_rar_col, tint_w + (0.08 if hovered else 0.0))
	_sb_bg.bg_color = fill
	_sb_bg.border_color = _rar_col.lightened(0.22 if hovered else 0.08)
	draw_style_box(_sb_bg, r.grow(-2.0))

	if _rar >= 4:
		var halo_t: GradientTexture2D = _get_halo_tex()
		var ctr: Vector2 = r.position + Vector2(r.size.x * 0.5, r.size.y * 0.42)
		var rad: float = minf(r.size.x, r.size.y) * 0.48
		var halo: Color = _rar_col.lightened(0.32)
		halo.a = 0.38 + 0.22 * pulse
		draw_texture_rect(
			halo_t, Rect2(ctr - Vector2(rad, rad), Vector2(rad * 2.0, rad * 2.0)), false, halo
		)

	_sb_inner.border_color = _rar_col.lightened(0.45)
	_sb_inner.border_color.a = 0.55 if _rar >= 4 else 0.28
	draw_style_box(_sb_inner, r.grow(-5.5))


func _on_pressed() -> void:
	if _pet.is_empty():
		return
	if not _face_up:
		if not _flipping:
			flip_open(false)
		return
	if not _flipping:
		pet_chosen.emit(_pet)


static func _get_halo_tex() -> GradientTexture2D:
	if _halo_tex == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		grad.colors = PackedColorArray([
			Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.0),
		])
		_halo_tex = GradientTexture2D.new()
		_halo_tex.gradient = grad
		_halo_tex.width = 96
		_halo_tex.height = 96
		_halo_tex.fill = GradientTexture2D.FILL_RADIAL
		_halo_tex.fill_from = Vector2(0.5, 0.5)
		_halo_tex.fill_to = Vector2(1.0, 0.5)
	return _halo_tex
