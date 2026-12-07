class_name NavBar
extends PanelContainer
## Bottom navigation bar with 5 themed NavButtons, active accent + 1.15x icon + 4 px top stripe.

signal tab_selected(tab: String)

const TABS: Array[Dictionary] = [
	{"id": "home", "icon": "tab_home", "full": "Супердом", "short": "Дом"},
	{"id": "lab", "icon": "tab_lab", "full": "Лаборатория", "short": "Лаба"},
	{"id": "arena", "icon": "tab_arena", "full": "Арена", "short": "Арена"},
	{"id": "supremes", "icon": "tab_legends", "full": "Высш. леги", "short": "Леги"},
	{"id": "goals", "icon": "tab_goals", "full": "Цели", "short": "Цели"},
]
const ACTIVE_ICON_SCALE: float = 1.15
const ICON_PX: float = 24.0

var goals_badge: GoalBadge
var _buttons: Dictionary = {}
var _icons: Dictionary = {}
var _labels: Dictionary = {}
var _icon_tweens: Dictionary = {}
var _active_tab: String = "home"
var _compact: bool = false

@onready var _row: HBoxContainer = $Row


func _ready() -> void:
	_build_buttons()
	set_active_tab(_active_tab, false)
	_apply_compact()
	goals_badge = GoalBadge.new()
	goals_badge.name = "ClaimableBadge"
	get_button("goals").add_child(goals_badge)
	goals_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	goals_badge.offset_left = -38
	goals_badge.offset_top = -5
	goals_badge.offset_right = -2
	GameData.goals_changed.connect(_update_goals_badge)
	_update_goals_badge()


func _update_goals_badge() -> void:
	goals_badge.set_count(GameData.claimable_count())


func set_active_tab(tab: String, animate: bool = true) -> void:
	_active_tab = tab
	for cfg in TABS:
		var tab_id: String = str(cfg["id"])
		if not _buttons.has(tab_id):
			continue
		var btn: Button = _buttons[tab_id]
		var icon_rect: TextureRect = _icons[tab_id]
		var lbl: Label = _labels[tab_id]
		var is_active: bool = tab_id == tab
		btn.set_pressed_no_signal(is_active)
		lbl.theme_type_variation = &"ChipLabel" if is_active else &"DimLabel"
		var target_scale: Vector2 = (
			Vector2.ONE * ACTIVE_ICON_SCALE if is_active else Vector2.ONE
		)
		_set_icon_scale(tab_id, icon_rect, target_scale, animate)


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func get_button(tab: String) -> Button:
	if _buttons.has(tab):
		return _buttons[tab] as Button
	return null


func press_neighbor(direction: int) -> void:
	for i in range(TABS.size()):
		if str(TABS[i]["id"]) == _active_tab:
			var next: int = wrapi(i + direction, 0, TABS.size())
			var button: Button = get_button(str(TABS[next]["id"]))
			if is_instance_valid(button) and not button.disabled:
				button.pressed.emit()
			return


func _build_buttons() -> void:
	for cfg in TABS:
		var tab_id: String = str(cfg["id"])
		var btn := Button.new()
		btn.name = "Nav_" + tab_id
		btn.theme_type_variation = &"NavButton"
		btn.toggle_mode = true
		btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, float(UiTokens.TOUCH_MIN_COMPACT))
		btn.tooltip_text = str(cfg["full"])
		btn.pressed.connect(func() -> void: _on_tab_pressed(tab_id))
		CoachTarget.tag(btn, CoachTarget.tab_id(tab_id))

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(center)

		var inner := HBoxContainer.new()
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(inner)

		var icon_box := Control.new()
		icon_box.custom_minimum_size = Vector2(28.0, 28.0)
		icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(icon_box)

		var icon_rect := TextureRect.new()
		icon_rect.texture = UiIcons.get_icon(str(cfg["icon"]))
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.position = Vector2(2.0, 2.0)
		icon_rect.size = Vector2(ICON_PX, ICON_PX)
		icon_rect.pivot_offset = Vector2(ICON_PX * 0.5, ICON_PX * 0.5)
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_box.add_child(icon_rect)

		var lbl := Label.new()
		lbl.text = str(cfg["full"])
		lbl.theme_type_variation = &"DimLabel"
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(lbl)

		_row.add_child(btn)
		_buttons[tab_id] = btn
		_icons[tab_id] = icon_rect
		_labels[tab_id] = lbl


func _on_tab_pressed(tab_id: String) -> void:
	set_active_tab(_active_tab, false)
	tab_selected.emit(tab_id)


func _set_icon_scale(
	tab_id: String, icon_rect: TextureRect, target: Vector2, animate: bool
) -> void:
	if _icon_tweens.has(tab_id):
		var old_tw: Variant = _icon_tweens[tab_id]
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
		_icon_tweens.erase(tab_id)
	icon_rect.pivot_offset = Vector2(ICON_PX * 0.5, ICON_PX * 0.5)
	if not animate or not icon_rect.is_inside_tree():
		icon_rect.scale = target
		return
	var tw: Tween = icon_rect.create_tween()
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(icon_rect, "scale", target, UiTokens.T_HOVER)
	_icon_tweens[tab_id] = tw


func _apply_compact() -> void:
	var h: float = float(UiTokens.TOUCH_MIN_COMPACT)
	for cfg in TABS:
		var tab_id: String = str(cfg["id"])
		if not _labels.has(tab_id):
			continue
		var lbl: Label = _labels[tab_id]
		lbl.text = str(cfg["short"]) if _compact else str(cfg["full"])
		var btn: Button = _buttons[tab_id]
		btn.custom_minimum_size = Vector2(0.0, h)
