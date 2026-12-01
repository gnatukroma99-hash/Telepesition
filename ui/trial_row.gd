class_name TrialRow
extends PanelContainer
## Single row in the trials ladder: trophy/check/lock icon, trial title & legend,
## recommended level, GoldLabel reward + custard icon, status IconChip, select action.

signal start_pressed(trial_idx: int)

var _trial_idx: int = -1
var _compact: bool = false

@onready var _trophy_icon: TextureRect = $HBox/TrophyIcon
@onready var _title_lbl: Label = $HBox/InfoVBox/TopRow/TitleLabel
@onready var _status_chip: IconChip = $HBox/InfoVBox/TopRow/StatusChip
@onready var _level_lbl: Label = $HBox/InfoVBox/MetaRow/LevelLabel
@onready var _custard_icon: TextureRect = $HBox/InfoVBox/MetaRow/RewardBox/CustardIcon
@onready var _reward_lbl: Label = $HBox/InfoVBox/MetaRow/RewardBox/RewardLabel
@onready var _start_btn: Button = $HBox/StartBtn


func _ready() -> void:
	_trophy_icon.texture = UiIcons.get_icon("trophy")
	_custard_icon.texture = UiIcons.get_icon("custard")
	_start_btn.icon = UltButton.sized_icon(UiIcons.get_icon("swords"), 22)
	_start_btn.pressed.connect(func() -> void:
		if _trial_idx >= 0:
			start_pressed.emit(_trial_idx)
	)
	_apply_compact()


func bind(data: Dictionary) -> void:
	_trial_idx = int(data.get("index", 0))
	var leg_name: String = str(data.get("name", ""))
	var lvl: int = int(data.get("lvl", 1))
	var reward: int = int(data.get("reward", 0))
	var is_done: bool = bool(data.get("done", false))
	var is_open: bool = bool(data.get("open", false))
	var is_selected: bool = bool(data.get("selected", false))

	_title_lbl.text = "Испытание %d: %s" % [_trial_idx + 1, leg_name]
	_level_lbl.text = "Рек. ур. %d" % lvl if _compact else "Рекомендуемый уровень: %d" % lvl
	_reward_lbl.text = "%d" % reward if _compact else "%d пузи-крема" % reward

	_trophy_icon.texture = UiIcons.get_icon(
		"check" if is_done else ("trophy" if is_open else "lock")
	)
	_status_chip.set_icon_size(18)
	if is_done:
		_status_chip.setup(
			UiIcons.get_icon("check"), "Пройдено",
			"Испытание пройдено", &"ElementChip_leaf"
		)
	elif is_open:
		_status_chip.setup(
			UiIcons.get_icon("swords"), "Доступно",
			"Готово к прохождению", &"ElementChip_water"
		)
	else:
		_status_chip.setup(
			UiIcons.get_icon("lock"), "Закрыто",
			"Пройди предыдущее испытание", &"ChipPanel"
		)

	_start_btn.disabled = not is_open
	if not is_open:
		_start_btn.text = "Закрыто"
		_start_btn.theme_type_variation = &""
		_start_btn.icon = UltButton.sized_icon(UiIcons.get_icon("lock"), 20)
	elif is_selected:
		_start_btn.text = "Выбрано"
		_start_btn.theme_type_variation = &"PrimaryButton"
		_start_btn.icon = UltButton.sized_icon(UiIcons.get_icon("check"), 20)
	else:
		_start_btn.text = "Выбрать"
		_start_btn.theme_type_variation = &"PrimaryButton" if not is_done else &""
		_start_btn.icon = UltButton.sized_icon(UiIcons.get_icon("swords"), 20)

	_start_btn.tooltip_text = (
		"Выбрать испытание против %s" % leg_name if is_open
		else "Сначала пройди предыдущее испытание"
	)


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func _apply_compact() -> void:
	if not is_node_ready():
		return
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_start_btn.custom_minimum_size = Vector2(148.0 if _compact else 164.0, btn_h)
	_trophy_icon.custom_minimum_size = Vector2(28.0, 28.0) if _compact else Vector2(36.0, 36.0)
