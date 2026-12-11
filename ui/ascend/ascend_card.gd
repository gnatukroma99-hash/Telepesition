class_name AscendCard
extends PanelContainer
## Pet card used in R08 Ascension overlay: middle current card and right next-star preview card.

const PORTRAIT_NORMAL: float = 124.0
const PORTRAIT_COMPACT: float = 86.0
const PORTRAIT_PX: int = 128

var _compact: bool = false
var _is_preview: bool = false
var _pet_lvl: int = 1
var _flash_alpha: float = 0.0
var _flash_tw: Tween
var _pop_tw: Tween
var _cap_tw: Tween

var _glow_bg: _GlowBackdrop
var _vbox: VBoxContainer
var _stage: Control
var _portrait_frame: PanelContainer
var _kit_frame: NinePatchRect
var _portrait: TextureRect
var _flash_rect: ColorRect
var _pop_box: HBoxContainer
var _name_lbl: Label
var _stars: StarStrip
var _line1: Label
var _line2: Label


func _ready() -> void:
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_PASS

	_glow_bg = _GlowBackdrop.new()
	_glow_bg.name = "GlowBackdrop"
	_glow_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glow_bg)

	_vbox = VBoxContainer.new()
	_vbox.name = "CardVBox"
	_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_vbox.add_theme_constant_override("separation", 6)
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vbox)

	_stage = Control.new()
	_stage.name = "PortraitStage"
	_stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_child(_stage)

	_portrait_frame = PanelContainer.new()
	_portrait_frame.name = "PortraitFrame"
	_portrait_frame.theme_type_variation = &"ShowcasePanel"
	_portrait_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_portrait_frame)

	_portrait = TextureRect.new()
	_portrait.name = "Portrait"
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.add_child(_portrait)

	_kit_frame = UiKit.nine("frame_common", 0.30)
	_kit_frame.name = "KitRarityFrame"
	_kit_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(_kit_frame)

	_flash_rect = ColorRect.new()
	_flash_rect.name = "FlashRect"
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.94, 0.68, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_flash_rect)

	_pop_box = HBoxContainer.new()
	_pop_box.name = "StarPop"
	_pop_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_pop_box.add_theme_constant_override("separation", 4)
	_pop_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pop_box.visible = false
	var pop_lbl := Label.new()
	pop_lbl.text = "+1"
	pop_lbl.theme_type_variation = &"TitleLabel"
	pop_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pop_box.add_child(pop_lbl)
	var pop_star := TextureRect.new()
	pop_star.custom_minimum_size = Vector2(24.0, 24.0)
	pop_star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pop_star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var st_tex: Texture2D = UiKit.tex("star_full")
	pop_star.texture = st_tex if st_tex != null else UiIcons.get_icon("star")
	pop_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pop_box.add_child(pop_star)
	_stage.add_child(_pop_box)

	_name_lbl = Label.new()
	_name_lbl.name = "NameLabel"
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.clip_text = true
	_name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_child(_name_lbl)

	_stars = StarStrip.new()
	_stars.name = "StarStrip"
	_vbox.add_child(_stars)

	_line1 = Label.new()
	_line1.name = "Line1"
	_line1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_child(_line1)

	_line2 = Label.new()
	_line2.name = "Line2"
	_line2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_child(_line2)

	_apply_size()


func _exit_tree() -> void:
	_kill_tweens()


func bind_current(p: Dictionary) -> void:
	_is_preview = false
	if p.is_empty():
		return
	var rar: int = AfkRules.rarity_of(p)
	var stars: int = AfkRules.stars_of(p)
	var max_s: int = AfkRules.max_stars(rar)
	var lvl: int = int(p.get("lvl", 1))
	var cap: int = GameData.level_cap(p)
	var is_top: bool = not AscendRules.can_gain_star(p)
	_pet_lvl = lvl
	theme_type_variation = &"CardPanelR4" if is_top else StringName("CardPanelR%d" % rar)
	_name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	_name_lbl.text = GameData.display_name(p)
	Portraits.bind_portrait(_portrait, p, PORTRAIT_PX)
	_apply_kit_frame(4 if is_top else rar)
	_stars.set_stars(stars, max_s, -1)
	_glow_bg.set_glow(is_top, Color("#ffd66b"))
	if is_top:
		_line1.theme_type_variation = &"GoldLabel"
		_line1.text = "Высшая звезда"
		_line2.theme_type_variation = &"DimLabel"
		_line2.text = "Ур. %d / %d\nСила %s" % [
			lvl, cap, CurrencyRow.format_amount(GameData.power(p)),
		]
	else:
		_line1.theme_type_variation = &"ChipLabel"
		_line1.text = "Ур. %d / %d" % [lvl, cap]
		_line2.theme_type_variation = &"GoldLabel"
		_line2.text = "Сила %s" % CurrencyRow.format_amount(GameData.power(p))


func bind_preview(p: Dictionary) -> void:
	_is_preview = true
	if p.is_empty():
		return
	var prev: Dictionary = AscendRules.preview(p)
	if prev.is_empty():
		visible = false
		return
	visible = true
	var rar: int = AfkRules.rarity_of(p)
	var next_stars: int = int(prev["stars"])
	var max_s: int = AfkRules.max_stars(rar)
	theme_type_variation = &"RarityPlateR4"
	_name_lbl.theme_type_variation = &"GoldLabel"
	_name_lbl.text = GameData.display_name(p)
	Portraits.bind_portrait(_portrait, p, PORTRAIT_PX)
	_apply_kit_frame(5 if rar == 5 else 4)
	_stars.set_stars(next_stars, max_s, next_stars - 1)
	_glow_bg.set_glow(true, Color("#ffe07a"))
	_line1.theme_type_variation = &"GoldLabel"
	_line1.text = "+%d %% ко всем характеристикам" % int(prev["bonus_pct"])
	_line2.theme_type_variation = &"ChipLabel"
	_line2.text = "Предел уровня %d → %d" % [int(prev["cap_before"]), int(prev["cap"])]


func play_ascend_moment(old_cap: int, new_cap: int, new_star_idx: int, pet_lvl: int) -> void:
	_kill_tweens()
	_pet_lvl = pet_lvl
	_stars.stamp_star(new_star_idx)
	if not is_inside_tree():
		return
	_flash_rect.color = Color(1.0, 0.94, 0.68, 0.85)
	_flash_tw = create_tween()
	_flash_tw.tween_property(_flash_rect, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD)

	_pop_box.reset_size()
	var sz: Vector2 = _pop_box.get_combined_minimum_size()
	var start_y: float = _stage.size.y * 0.32
	_pop_box.size = sz
	_pop_box.pivot_offset = sz * 0.5
	_pop_box.position = Vector2((_stage.size.x - sz.x) * 0.5, start_y)
	_pop_box.scale = Vector2(0.65, 0.65)
	_pop_box.modulate = UiTokens.GOLD
	_pop_box.visible = true
	_pop_tw = create_tween()
	_pop_tw.set_parallel(true)
	_pop_tw.tween_property(
		_pop_box, "scale", Vector2(1.18, 1.18), 0.18
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_tw.tween_property(
		_pop_box, "position:y", start_y - 42.0, 0.85
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pop_tw.tween_property(_pop_box, "modulate:a", 0.0, 0.30).set_delay(0.55)
	_pop_tw.chain().tween_callback(func() -> void: _pop_box.visible = false)

	if old_cap < new_cap and _line1.text.begins_with("Ур. "):
		_cap_tw = create_tween()
		_cap_tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_cap_tw.tween_method(_set_cap_text, old_cap, new_cap, 0.55)
	TweenFX.pulsate(self, 0.30, 1.04)


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply_size()


func _apply_kit_frame(rar: int) -> void:
	if not is_instance_valid(_kit_frame):
		return
	var piece: String = UiKit.RARITY_FRAMES[clampi(rar, 1, UiKit.RARITY_FRAMES.size()) - 1]
	var sample: NinePatchRect = UiKit.nine(piece, 0.30)
	_kit_frame.texture = sample.texture
	_kit_frame.patch_margin_left = sample.patch_margin_left
	_kit_frame.patch_margin_top = sample.patch_margin_top
	_kit_frame.patch_margin_right = sample.patch_margin_right
	_kit_frame.patch_margin_bottom = sample.patch_margin_bottom
	sample.free()


func _set_cap_text(cap_val: int) -> void:
	_line1.text = "Ур. %d / %d" % [_pet_lvl, cap_val]


func _apply_size() -> void:
	var px: float = PORTRAIT_COMPACT if _compact else PORTRAIT_NORMAL
	_stage.custom_minimum_size = Vector2(px, px)
	_stars.set_star_size(15 if _compact else 18)
	_vbox.add_theme_constant_override("separation", 4 if _compact else 6)
	custom_minimum_size = Vector2(210.0 if _compact else 248.0, 0.0)


func _kill_tweens() -> void:
	for tw: Tween in [_flash_tw, _pop_tw, _cap_tw]:
		if tw != null and tw.is_valid():
			tw.kill()
	_flash_tw = null
	_pop_tw = null
	_cap_tw = null
	if is_instance_valid(_pop_box):
		_pop_box.visible = false
	if is_instance_valid(_flash_rect):
		_flash_rect.color.a = 0.0


class _GlowBackdrop extends Control:
	var _active: bool = false
	var _color: Color = Color("#ffe07a")

	func set_glow(active: bool, col: Color) -> void:
		_active = active
		_color = col
		queue_redraw()

	func _draw() -> void:
		if not _active:
			return
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.52
		if r <= 8.0:
			return
		draw_circle(c, r, Color(_color.r, _color.g, _color.b, 0.10))
		draw_circle(c, r * 0.72, Color(_color.r, _color.g, _color.b, 0.12))
