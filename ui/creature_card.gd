class_name CreatureCard
extends Button
## Collectible R06 portrait card framed by UiKit.rarity_frame; pooled in Супердом & AscendPicker.

signal card_pressed(uid: int)

const FONT_BOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")
const MIN_SIZE_NORMAL: Vector2 = Vector2(164.0, 192.0)
const MIN_SIZE_COMPACT: Vector2 = Vector2(148.0, 174.0)
const PORTRAIT_PX: int = 128
const STAR_PX: int = 14
const FRAME_SCALE: float = 0.34

var uid: int = -1

var _bound_rar: int = 1
var _selected: bool = false
var _compact: bool = false
var _read_only: bool = false
var _disabled_reason: String = ""
var _base_tooltip: String = ""
var _nodes_bound: bool = false

var _interior: Control
var _bg_art: _CardBackdrop
var _portrait: TextureRect
var _name_lbl: Label
var _breed_lbl: Label
var _favorite_badge: TextureRect
var _team_badge: HBoxContainer
var _team_icon: TextureRect
var _team_num: Label
var _stars: StarStrip
var _level_lbl: Label
var _el1_icon: TextureRect
var _el2_icon: TextureRect
var _mut_box: HBoxContainer
var _mut_icon: TextureRect
var _mut_count: Label
var _reason_lbl: Label
var _rarity_frame: NinePatchRect
var _selection_frame: Panel


func _ready() -> void:
	_ensure_nodes()
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)
	_apply_interaction_state()


func bind(p: Dictionary) -> void:
	_ensure_nodes()
	uid = int(p.get("uid", -1))
	var rar: int = AfkRules.rarity_of(p)
	_bound_rar = rar
	var lvl: int = int(p.get("lvl", 1))
	var nm: String = GameData.display_name(p)
	var rar_cfg: Dictionary = GameData.RARITIES.get(rar, GameData.RARITIES[1])

	theme_type_variation = StringName("CardButtonR%d" % rar)
	_apply_rarity_frame(rar)
	_bg_art.set_rarity(rar)
	_name_lbl.text = nm
	_breed_lbl.text = str(p.get("name", ""))
	_breed_lbl.visible = not str(p.get("nick", "")).strip_edges().is_empty()
	_favorite_badge.visible = bool(p.get("fav", false))
	_stars.set_stars(AfkRules.stars_of(p))
	_level_lbl.text = "Ур. %d" % lvl

	Portraits.bind_portrait(_portrait, p, PORTRAIT_PX)

	var e1: int = int(p.get("e1", 0))
	var e2: int = int(p.get("e2", e1))
	_el1_icon.texture = UiIcons.element(e1)
	_el1_icon.visible = _el1_icon.texture != null
	var has_e2: bool = e2 != e1 and e2 >= 0
	_el2_icon.texture = UiIcons.element(e2) if has_e2 else null
	_el2_icon.visible = has_e2 and _el2_icon.texture != null

	var muts: Array = p.get("muts", [])
	var mut_n: int = muts.size()
	_mut_box.visible = mut_n > 0
	if mut_n > 0:
		_mut_count.text = "×%d" % mut_n

	var team_idx: int = GameData.team.find(uid)
	set_in_team(team_idx >= 0, team_idx + 1 if team_idx >= 0 else 0)
	_base_tooltip = "%s · %s · Ур. %d" % [nm, str(rar_cfg["n"]), lvl]
	if _breed_lbl.visible:
		_base_tooltip += "\n" + _breed_lbl.text
	_apply_interaction_state()


func get_rarity_frame_texture() -> Texture2D:
	return UiKit.rarity_frame(_bound_rar)


func set_selected(on: bool) -> void:
	_ensure_nodes()
	if _read_only:
		_selected = false
		set_pressed_no_signal(false)
		_selection_frame.visible = false
		return
	_selected = on
	set_pressed_no_signal(on)
	_selection_frame.visible = on and _disabled_reason.is_empty()


func set_in_team(in_team: bool, slot_num: int = 0) -> void:
	_ensure_nodes()
	if not in_team:
		_team_badge.visible = false
		return
	var num: int = slot_num
	if num <= 0 and uid >= 0:
		var idx: int = GameData.team.find(uid)
		if idx >= 0:
			num = idx + 1
	_team_badge.visible = true
	_team_num.visible = num > 0
	if num > 0:
		_team_num.text = str(num)


func set_disabled_reason(text_val: String) -> void:
	_ensure_nodes()
	_disabled_reason = text_val.strip_edges()
	_apply_interaction_state()


func set_read_only(on: bool) -> void:
	_ensure_nodes()
	_read_only = on
	if _read_only:
		_selected = false
	_apply_interaction_state()


func set_compact(on: bool) -> void:
	_compact = on
	_ensure_nodes()
	custom_minimum_size = MIN_SIZE_COMPACT if _compact else MIN_SIZE_NORMAL
	_stars.set_star_size(13 if _compact else STAR_PX)


func update_level(new_lvl: int) -> void:
	_ensure_nodes()
	_level_lbl.text = "Ур. %d" % new_lvl
	var p: Dictionary = GameData.get_by_uid(uid)
	if not p.is_empty():
		var rar: int = AfkRules.rarity_of(p)
		var rar_cfg: Dictionary = GameData.RARITIES.get(rar, GameData.RARITIES[1])
		_base_tooltip = "%s · %s · Ур. %d" % [GameData.display_name(p), str(rar_cfg["n"]), new_lvl]
		if _breed_lbl.visible:
			_base_tooltip += "\n" + _breed_lbl.text
		if _disabled_reason.is_empty():
			tooltip_text = _base_tooltip


func _apply_rarity_frame(rar: int) -> void:
	var piece: String = UiKit.RARITY_FRAMES[clampi(rar, 1, UiKit.RARITY_FRAMES.size()) - 1]
	var sample: NinePatchRect = UiKit.nine(piece, FRAME_SCALE)
	_rarity_frame.texture = sample.texture
	_rarity_frame.patch_margin_left = sample.patch_margin_left
	_rarity_frame.patch_margin_top = sample.patch_margin_top
	_rarity_frame.patch_margin_right = sample.patch_margin_right
	_rarity_frame.patch_margin_bottom = sample.patch_margin_bottom
	sample.free()


func _apply_interaction_state() -> void:
	var has_reason: bool = not _disabled_reason.is_empty()
	_reason_lbl.visible = has_reason
	if has_reason:
		_reason_lbl.text = _disabled_reason
	if has_reason:
		disabled = true
		toggle_mode = false
		button_mask = 0
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		set_pressed_no_signal(false)
		_selection_frame.visible = false
		_interior.modulate = Color(0.75, 0.75, 0.80, 0.65)
		tooltip_text = _disabled_reason
	elif _read_only:
		disabled = false
		toggle_mode = false
		button_mask = 0
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		set_pressed_no_signal(false)
		_selection_frame.visible = false
		_interior.modulate = Color.WHITE
		tooltip_text = _base_tooltip
	else:
		disabled = false
		toggle_mode = true
		button_mask = MOUSE_BUTTON_MASK_LEFT
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_pressed_no_signal(_selected)
		_selection_frame.visible = _selected
		_interior.modulate = Color.WHITE
		tooltip_text = _base_tooltip


func _ensure_nodes() -> void:
	if _nodes_bound:
		return
	_nodes_bound = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	text = ""
	_interior = get_node("Interior") as Control
	_bg_art = _CardBackdrop.new()
	_bg_art.name = "RarityBackdrop"
	_bg_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interior.add_child(_bg_art)
	_interior.move_child(_bg_art, 0)

	_portrait = get_node("Interior/Portrait") as TextureRect
	_el1_icon = get_node("Interior/TopLeftEls/El1Icon") as TextureRect
	_el2_icon = get_node("Interior/TopLeftEls/El2Icon") as TextureRect
	_favorite_badge = get_node("Interior/TopRight/FavoriteBadge") as TextureRect
	_favorite_badge.texture = UiIcons.get_icon("heart")
	_team_badge = get_node("Interior/TopRight/TeamBadge") as HBoxContainer
	_team_icon = get_node("Interior/TopRight/TeamBadge/TeamIcon") as TextureRect
	_team_num = get_node("Interior/TopRight/TeamBadge/TeamNum") as Label
	_mut_box = get_node("Interior/TopRight/MutBox") as HBoxContainer
	_mut_icon = get_node("Interior/TopRight/MutBox/MutIcon") as TextureRect
	_mut_count = get_node("Interior/TopRight/MutBox/MutCount") as Label
	_level_lbl = get_node("Interior/Footer/LevelLabel") as Label
	_name_lbl = get_node("Interior/Footer/NameLabel") as Label
	_breed_lbl = get_node("Interior/Footer/BreedLabel") as Label
	_stars = get_node("Interior/Footer/RarityStars") as StarStrip
	_reason_lbl = get_node("Interior/ReasonLabel") as Label
	_rarity_frame = get_node("RarityFrame") as NinePatchRect
	_selection_frame = get_node("SelectionFrame") as Panel

	_apply_label_styles()
	_team_icon.texture = UiIcons.get_icon("team")
	_mut_icon.texture = UiIcons.get_icon("mutation")
	_stars.set_star_size(STAR_PX)
	_apply_rarity_frame(1)


func _apply_label_styles() -> void:
	var nm_ls := LabelSettings.new()
	nm_ls.font = FONT_BOLD
	nm_ls.font_size = 16
	nm_ls.font_color = Color("#fff9ec")
	nm_ls.outline_size = 4
	nm_ls.outline_color = Color("#241236")
	_name_lbl.label_settings = nm_ls

	var lv_ls := LabelSettings.new()
	lv_ls.font = FONT_BOLD
	lv_ls.font_size = 16
	lv_ls.font_color = Color("#ffe58a")
	lv_ls.outline_size = 4
	lv_ls.outline_color = Color("#241236")
	_level_lbl.label_settings = lv_ls

	var br_ls := LabelSettings.new()
	br_ls.font = FONT_BOLD
	br_ls.font_size = 16
	br_ls.font_color = Color("#d8c8f5")
	br_ls.outline_size = 3
	br_ls.outline_color = Color("#241236")
	_breed_lbl.label_settings = br_ls


func _on_pressed() -> void:
	if not _read_only and _disabled_reason.is_empty() and uid >= 0:
		card_pressed.emit(uid)


class _CardBackdrop extends Control:
	const BG_BY_RAR: Array[Color] = [
		Color("#4a435a"), Color("#2c5a8a"), Color("#5c3582"), Color("#8e5b1e"), Color("#842862"),
	]
	const GLOW_BY_RAR: Array[Color] = [
		Color("#b8b2c8"), Color("#68baff"), Color("#c382ff"), Color("#ffdb70"), Color("#ff94d6"),
	]
	var _rar: int = 1

	func set_rarity(rar: int) -> void:
		_rar = clampi(rar, 1, 5)
		queue_redraw()

	func _draw() -> void:
		var idx: int = _rar - 1
		var base: Color = BG_BY_RAR[idx]
		var glow: Color = GLOW_BY_RAR[idx]
		draw_rect(Rect2(Vector2.ZERO, size), base)
		var center := Vector2(size.x * 0.5, size.y * 0.40)
		var rad: float = minf(size.x, size.y) * 0.46
		draw_circle(center, rad, Color(glow.r, glow.g, glow.b, 0.34))
		draw_circle(center, rad * 0.62, Color(1.0, 0.96, 0.84, 0.22))
		var strip_y: float = size.y - 54.0
		draw_rect(Rect2(0.0, strip_y, size.x, 54.0), Color(0.11, 0.06, 0.20, 0.72))
		draw_line(
			Vector2(0.0, strip_y), Vector2(size.x, strip_y), Color(glow.r, glow.g, glow.b, 0.55), 1.5
		)
