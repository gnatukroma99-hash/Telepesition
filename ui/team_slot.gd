class_name TeamSlot
extends PanelContainer
## Single team deck slot in Супердом: portrait + mini-card + order/remove controls,
## or empty placeholder.

signal slot_selected(uid: int)
signal move_requested(uid: int, delta: int)
signal remove_requested(uid: int)

const STAR_PX: int = 14
const PORTRAIT_PX: int = 128

var uid: int = -1
var slot_index: int = 0

var _compact: bool = false
var _nodes_bound: bool = false

var _occupied_box: VBoxContainer
var _mini_btn: Button
var _num_lbl: Label
var _portrait_frame: PanelContainer
var _portrait_rim: NinePatchRect
var _portrait: TextureRect
var _name_lbl: Label
var _favorite_badge: TextureRect
var _stars: StarStrip
var _lvl_lbl: Label
var _el1_icon: TextureRect
var _el2_icon: TextureRect
var _prev_btn: Button
var _next_btn: Button
var _remove_btn: Button
var _empty_box: VBoxContainer
var _empty_icon: TextureRect
var _empty_lbl: Label


func _ready() -> void:
	_ensure_nodes()
	if not _mini_btn.pressed.is_connected(_on_mini_pressed):
		_mini_btn.pressed.connect(_on_mini_pressed)
	if not _prev_btn.pressed.is_connected(_on_prev_pressed):
		_prev_btn.pressed.connect(_on_prev_pressed)
	if not _next_btn.pressed.is_connected(_on_next_pressed):
		_next_btn.pressed.connect(_on_next_pressed)
	if not _remove_btn.pressed.is_connected(_on_remove_pressed):
		_remove_btn.pressed.connect(_on_remove_pressed)


func bind(index: int, p: Dictionary, can_prev: bool, can_next: bool) -> void:
	_ensure_nodes()
	slot_index = index
	var has_unit: bool = not p.is_empty()
	_occupied_box.visible = has_unit
	_empty_box.visible = not has_unit

	if not has_unit:
		uid = -1
		_empty_lbl.text = "%d. Пусто — выбери в коллекции" % (index + 1)
		return

	uid = int(p.get("uid", -1))
	var rar: int = AfkRules.rarity_of(p)
	var lvl: int = int(p.get("lvl", 1))
	var nm: String = GameData.display_name(p)
	_mini_btn.theme_type_variation = StringName("CardButtonR%d" % rar)
	_mini_btn.tooltip_text = "Показать %s в витрине" % nm
	_num_lbl.text = str(index + 1)
	_name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	_name_lbl.text = nm
	_favorite_badge.visible = bool(p.get("fav", false))
	_stars.set_stars(AfkRules.stars_of(p))
	_lvl_lbl.text = "Ур. %d" % lvl
	Portraits.bind_portrait(_portrait, p, PORTRAIT_PX)
	_apply_portrait_rim(rar)

	var e1: int = int(p.get("e1", 0))
	var e2: int = int(p.get("e2", e1))
	_el1_icon.texture = UiIcons.element(e1)
	_el1_icon.visible = _el1_icon.texture != null
	var has_e2: bool = e2 != e1 and e2 >= 0
	_el2_icon.texture = UiIcons.element(e2) if has_e2 else null
	_el2_icon.visible = has_e2 and _el2_icon.texture != null

	_prev_btn.disabled = not can_prev
	_next_btn.disabled = not can_next


func set_compact(on: bool) -> void:
	_compact = on
	_ensure_nodes()
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if on else UiTokens.TOUCH_MIN)
	var mini_h: float = 86.0 if on else 84.0
	var p_sz: float = 56.0 if on else 60.0
	_mini_btn.custom_minimum_size = Vector2(0.0, mini_h)
	_portrait_frame.custom_minimum_size = Vector2(p_sz, p_sz)
	_prev_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_next_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_remove_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_empty_box.custom_minimum_size = Vector2(0.0, mini_h + btn_h + 8.0)


func update_level(new_lvl: int) -> void:
	_ensure_nodes()
	_lvl_lbl.text = "Ур. %d" % new_lvl


func _ensure_nodes() -> void:
	if _nodes_bound:
		return
	_nodes_bound = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	var occ: String = "VBox/OccupiedBox"
	var row: String = occ + "/MiniCardBtn/CardMargin/Row"
	_occupied_box = get_node(occ) as VBoxContainer
	_mini_btn = get_node(occ + "/MiniCardBtn") as Button
	_num_lbl = get_node(row + "/SlotBadge/NumLabel") as Label
	_portrait_frame = get_node(row + "/PortraitFrame") as PanelContainer
	_portrait = get_node(row + "/PortraitFrame/Portrait") as TextureRect
	_portrait_rim = UiKit.nine("frame_common", 0.22)
	_portrait_rim.name = "PortraitKitRim"
	_portrait_rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait_frame.add_child(_portrait_rim)
	_portrait_frame.move_child(_portrait_rim, _portrait.get_index() + 1)
	_name_lbl = get_node(row + "/Info/NameLabel") as Label
	_favorite_badge = get_node(row + "/PortraitFrame/FavoriteBadge") as TextureRect
	_favorite_badge.texture = UiIcons.get_icon("heart")
	_stars = get_node(row + "/Info/MetaRow/RarityStars") as StarStrip
	_lvl_lbl = get_node(row + "/Info/MetaRow/LvlLabel") as Label
	_el1_icon = get_node(row + "/ElBox/El1Icon") as TextureRect
	_el2_icon = get_node(row + "/ElBox/El2Icon") as TextureRect
	_prev_btn = get_node(occ + "/ControlsRow/PrevBtn") as Button
	_next_btn = get_node(occ + "/ControlsRow/NextBtn") as Button
	_remove_btn = get_node(occ + "/ControlsRow/RemoveBtn") as Button
	_empty_box = get_node("VBox/EmptyBox") as VBoxContainer
	_empty_icon = get_node("VBox/EmptyBox/EmptyIcon") as TextureRect
	_empty_lbl = get_node("VBox/EmptyBox/EmptyLabel") as Label
	_stars.set_star_size(STAR_PX)
	_empty_icon.texture = UiIcons.get_icon("team")
	_prev_btn.tooltip_text = "Поставить раньше в очереди выхода в бой"
	_next_btn.tooltip_text = "Поставить позже в очереди выхода в бой"
	_remove_btn.tooltip_text = "Убрать персонажа из команды"
	for b: Control in [_mini_btn, _prev_btn, _next_btn, _remove_btn]:
		b.mouse_filter = Control.MOUSE_FILTER_PASS


func _apply_portrait_rim(rar: int) -> void:
	if not is_instance_valid(_portrait_rim):
		return
	var piece: String = UiKit.RARITY_FRAMES[clampi(rar, 1, UiKit.RARITY_FRAMES.size()) - 1]
	var sample: NinePatchRect = UiKit.nine(piece, 0.22)
	_portrait_rim.texture = sample.texture
	_portrait_rim.patch_margin_left = sample.patch_margin_left
	_portrait_rim.patch_margin_top = sample.patch_margin_top
	_portrait_rim.patch_margin_right = sample.patch_margin_right
	_portrait_rim.patch_margin_bottom = sample.patch_margin_bottom
	sample.free()


func _on_mini_pressed() -> void:
	if uid >= 0:
		slot_selected.emit(uid)


func _on_prev_pressed() -> void:
	if uid >= 0:
		move_requested.emit(uid, -1)


func _on_next_pressed() -> void:
	if uid >= 0:
		move_requested.emit(uid, 1)


func _on_remove_pressed() -> void:
	if uid >= 0:
		remove_requested.emit(uid)
