class_name GoalQuestCard
extends PanelContainer

signal claim_requested(index: int, origin: Vector2)

const ICONS: Dictionary = {
	"battle": "swords", "win": "swords", "win_element": "target", "flawless": "heal",
	"stars": "star", "crit": "stat_atk", "chest": "chest", "fast": "hourglass",
	"summon": "scroll", "mutate": "mutation", "pet": "heart", "level_up": "exp",
}

var quest_index: int = 0
var claim_button: Button
var progress_bar: ProgressBar
var state_label: Label
var reward_line: CurrencyRow
var _icon: TextureRect
var _text: Label
var _count: Label
var _check: TextureRect
var _compact: bool = false
var _ready_to_claim: bool = false
var _column: VBoxContainer


func _ready() -> void:
	theme_type_variation = &"CardPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pins := _NotePins.new()
	pins.name = "NotePins"
	pins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pins)
	_column = GoalsUi.column(self, 6)
	var heading: HBoxContainer = GoalsUi.row(_column)
	_icon = GoalsUi.icon(heading, null, 28)
	_text = GoalsUi.label(heading, "", &"ChipLabel")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.custom_minimum_size.y = 44
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var progress: HBoxContainer = GoalsUi.row(_column)
	progress_bar = GoalsUi.bar(progress)
	_count = GoalsUi.label(progress, "0 / 1")
	var bottom := HFlowContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_PASS
	bottom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_theme_constant_override("h_separation", 6)
	bottom.add_theme_constant_override("v_separation", 4)
	_column.add_child(bottom)
	reward_line = GoalsUi.reward(bottom)
	reward_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward_line.alignment = BoxContainer.ALIGNMENT_BEGIN
	var status_row := HBoxContainer.new()
	status_row.mouse_filter = Control.MOUSE_FILTER_PASS
	status_row.add_theme_constant_override("separation", 6)
	status_row.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_child(status_row)
	_check = GoalsUi.icon(status_row, UiIcons.get_icon("check"), 20)
	state_label = GoalsUi.label(status_row, "", &"SuccessLabel")
	claim_button = GoalsUi.button(status_row, "Забрать")
	claim_button.pressed.connect(_claim)


func bind(index: int, quest: Dictionary) -> void:
	quest_index = index
	_text.text = str(quest.get("text", DailyQuests.text(quest)))
	_icon.texture = UiIcons.get_icon(str(ICONS.get(str(quest.get("kind", "")), "flag")))
	var claimed: bool = bool(quest.get("claimed", false))
	var ready: bool = DailyQuests.can_claim(quest)
	var goal: int = maxi(1, int(quest.get("goal", 1)))
	var current: int = clampi(int(quest.get("progress", 0)), 0, goal)
	progress_bar.max_value = goal
	progress_bar.value = current
	_count.text = "%d / %d" % [current, goal]
	var reward: Dictionary = quest.get("reward", {}) as Dictionary
	if reward.is_empty():
		reward = GameData.resolve_reward(DailyQuests.reward(quest))
	reward_line.set_reward(reward)
	reward_line.set_icon_px(16.0 if _compact else 22.0)
	reward_line.add_theme_constant_override("separation", 6 if _compact else 10)
	reward_line.set_short(_compact or Platform.is_phone())
	claim_button.visible = ready
	claim_button.disabled = not ready
	_check.visible = claimed
	state_label.visible = not ready
	state_label.text = "Получено" if claimed else "В процессе"
	state_label.theme_type_variation = &"SuccessLabel" if claimed else &"DimLabel"
	_ready_to_claim = ready
	_apply_style()
	# A stable footer prevents claiming from moving the other cards.
	state_label.custom_minimum_size.y = claim_button.custom_minimum_size.y


func set_compact(on: bool) -> void:
	_compact = on
	claim_button.custom_minimum_size.y = 56 if on else 48
	state_label.custom_minimum_size.y = claim_button.custom_minimum_size.y
	reward_line.set_icon_px(16.0 if on else 22.0)
	reward_line.add_theme_constant_override("separation", 6 if on else 10)
	reward_line.set_short(on or Platform.is_phone())
	_text.custom_minimum_size.y = 40 if on else 44
	_column.add_theme_constant_override("separation", 4 if on else 6)
	_apply_style()


func _apply_style() -> void:
	theme_type_variation = &"InnerPanel" if _compact else &"CardPanel"
	if _ready_to_claim:
		theme_type_variation = &"RarityPlateR4"


func _claim() -> void:
	if claim_button.disabled or not claim_button.visible:
		return
	claim_button.disabled = true
	claim_requested.emit(quest_index, reward_line.get_global_rect().get_center())


class _NotePins extends Control:
	func _draw() -> void:
		if size.x < 40.0:
			return
		for px: float in [10.0, size.x - 10.0]:
			draw_circle(Vector2(px, 10.0), 4.0, Color("#3a2010", 0.7))
			draw_circle(Vector2(px, 9.5), 2.8, Color("#f4c96b"))
