class_name SummonResultCard
extends Button
## Single collectible card inside the 2x5 SummonResults grid:
## rarity-coloured frame, portrait from Portraits, AfkRules stars, name, «Новое!» badge,
## and animated gold/pink radiant glow for Legendary (4) and Supreme (5) pets.

signal pet_chosen(pet: Dictionary)

const PORTRAIT_PX: int = 128
const RARITY_STARS_SCENE: PackedScene = preload("res://ui/rarity_stars.tscn")

static var _halo_tex: GradientTexture2D = null

var _pet: Dictionary = {}
var _rar: int = 1
var _rar_col: Color = Color("#64748b")
var _is_new: bool = false
var _compact: bool = false
var _glow_phase: float = 0.0

var _margin: MarginContainer
var _vbox: VBoxContainer
var _portrait_box: Control
var _portrait: TextureRect
var _stars: RarityStars
var _name_lbl: Label
var _new_plate: PanelContainer
var _new_lbl: Label

var _sb_bg: StyleBoxFlat = StyleBoxFlat.new()
var _sb_glow: StyleBoxFlat = StyleBoxFlat.new()
var _sb_inner: StyleBoxFlat = StyleBoxFlat.new()
var _sb_focus: StyleBoxFlat = StyleBoxFlat.new()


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


func bind_pet(pet: Dictionary, is_new: bool) -> void:
	_pet = pet
	_is_new = is_new
	_rar = AfkRules.rarity_of(pet)
	var rcfg: Dictionary = GameData.RARITIES.get(_rar, GameData.RARITIES[1])
	_rar_col = Color(str(rcfg["c"]))
	theme_type_variation = StringName("CardButtonR%d" % _rar)

	if is_node_ready():
		_apply_pet()


func get_pet() -> Dictionary:
	return _pet


func is_high_rarity() -> bool:
	return _rar >= 4


func set_glow_phase(t: float) -> void:
	_glow_phase = t
	if _rar >= 4 and visible:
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
	_sb_focus.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_sb_focus.border_color = Color("#67e8f9")
	_sb_focus.set_border_width_all(3)
	_sb_focus.set_corner_radius_all(16)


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

	if not _pet.is_empty():
		_apply_pet()


func _apply_pet() -> void:
	Portraits.bind_portrait(_portrait, _pet, PORTRAIT_PX)
	_stars.set_rarity(AfkRules.stars_of(_pet))
	_name_lbl.theme_type_variation = StringName("NameLabelR%d" % _rar)
	_name_lbl.text = GameData.display_name(_pet)
	_new_plate.visible = _is_new
	tooltip_text = "%s (%s)" % [
		GameData.display_name(_pet),
		str(GameData.RARITIES[_rar]["n"]),
	]
	queue_redraw()


func _apply_compact() -> void:
	var pad: int = 4 if _compact else 8
	_margin.add_theme_constant_override("margin_left", pad)
	_margin.add_theme_constant_override("margin_right", pad)
	_margin.add_theme_constant_override("margin_top", pad)
	_margin.add_theme_constant_override("margin_bottom", pad)
	_vbox.add_theme_constant_override("separation", 2 if _compact else 4)
	_stars.add_theme_constant_override("separation", 2 if _compact else 4)
	_stars.set_star_size(11 if _compact else 15)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if r.size.x <= 6.0 or r.size.y <= 6.0:
		return
	var hovered: bool = is_hovered()
	var pulse: float = 0.5 + 0.5 * sin(_glow_phase * 3.8)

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

	if has_focus():
		draw_style_box(_sb_focus, r.grow(-1.0))


func _on_pressed() -> void:
	if not _pet.is_empty():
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
