class_name CreatureCard
extends Button
## Collectible roster card for a single creature; pooled and reused in Супердом,
## Лаборатория (picker), and Арена (prep).

signal card_pressed(uid: int)

const MIN_SIZE_NORMAL: Vector2 = Vector2(220.0, 140.0)
const MIN_SIZE_COMPACT: Vector2 = Vector2(200.0, 136.0)
const PORTRAIT_FRAME_NORMAL: Vector2 = Vector2(84.0, 84.0)
const PORTRAIT_FRAME_COMPACT: Vector2 = Vector2(76.0, 76.0)
const PORTRAIT_PX: int = 128
const STAR_PX: int = 14

var uid: int = -1

var _selected: bool = false
var _compact: bool = false
var _read_only: bool = false
var _disabled_reason: String = ""
var _base_tooltip: String = ""
var _nodes_bound: bool = false

var _portrait_frame: PanelContainer
var _portrait: TextureRect
var _info_col: VBoxContainer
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
var _selection_frame: Panel


func _ready() -> void:
	_ensure_nodes()
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)
	_apply_interaction_state()


func bind(p: Dictionary) -> void:
	_ensure_nodes()
	uid = int(p.get("uid", -1))
	var rar: int = clampi(int(p.get("rar", 1)), 1, 5)
	var lvl: int = int(p.get("lvl", 1))
	var nm: String = GameData.display_name(p)
	var rar_cfg: Dictionary = GameData.RARITIES.get(rar, GameData.RARITIES[1])

	theme_type_variation = StringName("CardButtonR%d" % rar)
	_name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	_name_lbl.text = nm
	_breed_lbl.text = str(p.get("name", ""))
	_breed_lbl.visible = not str(p.get("nick", "")).strip_edges().is_empty()
	_name_lbl.custom_minimum_size.y = 31.0 if _breed_lbl.visible else 62.0
	_name_lbl.max_lines_visible = 1 if _breed_lbl.visible else 2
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


func set_disabled_reason(text: String) -> void:
	_ensure_nodes()
	_disabled_reason = text.strip_edges()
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
	_portrait_frame.custom_minimum_size = (
		PORTRAIT_FRAME_COMPACT if _compact else PORTRAIT_FRAME_NORMAL
	)


func update_level(new_lvl: int) -> void:
	_ensure_nodes()
	_level_lbl.text = "Ур. %d" % new_lvl
	var p: Dictionary = GameData.get_by_uid(uid)
	if not p.is_empty():
		var rar: int = clampi(int(p.get("rar", 1)), 1, 5)
		var rar_cfg: Dictionary = GameData.RARITIES.get(rar, GameData.RARITIES[1])
		_base_tooltip = "%s · %s · Ур. %d" % [GameData.display_name(p), str(rar_cfg["n"]), new_lvl]
		if _breed_lbl.visible:
			_base_tooltip += "\n" + _breed_lbl.text
		if _disabled_reason.is_empty():
			tooltip_text = _base_tooltip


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
		_portrait_frame.modulate = Color(1.0, 1.0, 1.0, 0.45)
		_info_col.modulate = Color(1.0, 1.0, 1.0, 0.60)
		tooltip_text = _disabled_reason
	elif _read_only:
		disabled = false
		toggle_mode = false
		button_mask = 0
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		set_pressed_no_signal(false)
		_selection_frame.visible = false
		_portrait_frame.modulate = Color.WHITE
		_info_col.modulate = Color.WHITE
		tooltip_text = _base_tooltip
	else:
		disabled = false
		toggle_mode = true
		button_mask = MOUSE_BUTTON_MASK_LEFT
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_pressed_no_signal(_selected)
		_selection_frame.visible = _selected
		_portrait_frame.modulate = Color.WHITE
		_info_col.modulate = Color.WHITE
		tooltip_text = _base_tooltip


func _ensure_nodes() -> void:
	if _nodes_bound:
		return
	_nodes_bound = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	text = ""
	var row: String = "Margin/RootVBox/MainRow"
	var info: String = row + "/InfoCol"
	_portrait_frame = get_node(row + "/PortraitFrame") as PanelContainer
	_portrait = get_node(row + "/PortraitFrame/Portrait") as TextureRect
	_info_col = get_node(info) as VBoxContainer
	_name_lbl = get_node(info + "/TopRow/NameLabel") as Label
	_breed_lbl = get_node(info + "/BreedLabel") as Label
	_favorite_badge = get_node(row + "/PortraitFrame/FavoriteBadge") as TextureRect
	_favorite_badge.texture = UiIcons.get_icon("heart")
	_team_badge = get_node(info + "/BottomRow/TeamBadge") as HBoxContainer
	_team_icon = get_node(info + "/BottomRow/TeamBadge/TeamIcon") as TextureRect
	_team_num = get_node(info + "/BottomRow/TeamBadge/TeamNum") as Label
	_stars = get_node(info + "/MidRow/RarityStars") as StarStrip
	_level_lbl = get_node(info + "/MidRow/LevelLabel") as Label
	_el1_icon = get_node(info + "/BottomRow/ElementsBox/El1Icon") as TextureRect
	_el2_icon = get_node(info + "/BottomRow/ElementsBox/El2Icon") as TextureRect
	_mut_box = get_node(info + "/BottomRow/MutBox") as HBoxContainer
	_mut_icon = get_node(info + "/BottomRow/MutBox/MutIcon") as TextureRect
	_mut_count = get_node(info + "/BottomRow/MutBox/MutCount") as Label
	_reason_lbl = get_node("Margin/RootVBox/ReasonLabel") as Label
	_selection_frame = get_node("SelectionFrame") as Panel
	_stars.set_star_size(STAR_PX)
	_mut_icon.texture = UiIcons.get_icon("mutation")
	_team_icon.texture = UiIcons.get_icon("team")
	custom_minimum_size = MIN_SIZE_COMPACT if _compact else MIN_SIZE_NORMAL
	_portrait_frame.custom_minimum_size = (
		PORTRAIT_FRAME_COMPACT if _compact else PORTRAIT_FRAME_NORMAL
	)


func _on_pressed() -> void:
	if _read_only or not _disabled_reason.is_empty():
		set_pressed_no_signal(false)
		return
	set_pressed_no_signal(_selected)
	if uid >= 0:
		card_pressed.emit(uid)
