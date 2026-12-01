class_name BattleResult
extends PanelContainer
## Themed post-battle summary card: outcome header, custard & XP rewards,
## trial clear status, level-ups, and «Ещё бой» / «В Супердом» actions.

signal again_pressed
signal home_pressed

var _compact: bool = false

@onready var _header_icon: TextureRect = $VBox/HeaderRow/HeaderIcon
@onready var _header_lbl: Label = $VBox/HeaderRow/HeaderLabel
@onready var _practice_lbl: Label = $VBox/DetailsPanel/DetailsVBox/PracticeLabel
@onready var _rewards_row: HBoxContainer = $VBox/DetailsPanel/DetailsVBox/RewardsRow
@onready var _custard_icon: TextureRect = (
	$VBox/DetailsPanel/DetailsVBox/RewardsRow/CustardBox/CustardIcon
)
@onready var _custard_lbl: Label = (
	$VBox/DetailsPanel/DetailsVBox/RewardsRow/CustardBox/CustardLabel
)
@onready var _xp_icon: TextureRect = $VBox/DetailsPanel/DetailsVBox/RewardsRow/XpBox/XpIcon
@onready var _xp_lbl: Label = $VBox/DetailsPanel/DetailsVBox/RewardsRow/XpBox/XpLabel
@onready var _trial_row: HBoxContainer = $VBox/DetailsPanel/DetailsVBox/TrialRow
@onready var _trial_icon: TextureRect = $VBox/DetailsPanel/DetailsVBox/TrialRow/TrialIcon
@onready var _trial_lbl: Label = $VBox/DetailsPanel/DetailsVBox/TrialRow/TrialLabel
@onready var _level_ups_row: HBoxContainer = $VBox/DetailsPanel/DetailsVBox/LevelUpsRow
@onready var _level_ups_icon: TextureRect = (
	$VBox/DetailsPanel/DetailsVBox/LevelUpsRow/LevelUpsIcon
)
@onready var _level_ups_lbl: Label = $VBox/DetailsPanel/DetailsVBox/LevelUpsRow/LevelUpsLabel
@onready var _again_btn: Button = $VBox/ButtonsRow/AgainBtn
@onready var _home_btn: Button = $VBox/ButtonsRow/HomeBtn


func _ready() -> void:
	_custard_icon.texture = UiIcons.get_icon("custard")
	_xp_icon.texture = UiIcons.get_icon("xp")
	_level_ups_icon.texture = UiIcons.get_icon("xp")
	_again_btn.icon = UltButton.sized_icon(UiIcons.get_icon("swords"), 24)
	_home_btn.icon = UltButton.sized_icon(UiIcons.get_icon("tab_home"), 24)
	_again_btn.pressed.connect(func() -> void: again_pressed.emit())
	_home_btn.pressed.connect(func() -> void: home_pressed.emit())
	_apply_compact()


func bind(data: Dictionary) -> void:
	var won: bool = bool(data.get("won", false))
	var res: Dictionary = data.get("result", {})
	var is_prac: bool = bool(data.get("is_practice", false)) or res.is_empty()

	theme_type_variation = &"CardPanelR4" if won else &"CardPanel"
	_header_icon.texture = UiIcons.get_icon("trophy" if won else "warning")
	_header_lbl.theme_type_variation = &"SuccessLabel" if won else &"DangerLabel"
	if is_prac:
		_header_lbl.text = (
			"Победа в тренировочном бою!" if won else "Тренировочный бой завершён"
		)
	else:
		_header_lbl.text = "Победа!" if won else "Поражение"

	_practice_lbl.visible = is_prac
	_rewards_row.visible = not is_prac
	_trial_row.visible = false
	_level_ups_row.visible = false
	if is_prac:
		return

	var got_c: int = int(res.get("custard", 0))
	var got_xp: int = int(res.get("xp", 0))
	_custard_lbl.text = "+%d пузи-крема" % got_c
	_xp_lbl.text = "+%d опыта каждому бойцу" % got_xp

	var t_idx: int = int(res.get("trial_index", -1))
	if t_idx >= 0:
		var passed: bool = bool(res.get("trial_passed", false))
		var first_c: bool = bool(res.get("first_clear", false))
		var t_fmt: String = (
			("Испытание %d пройдено впервые!" if first_c else "Испытание %d пройдено!")
			if passed else "Испытание %d не пройдено."
		)
		_trial_lbl.text = t_fmt % (t_idx + 1)
		_trial_lbl.theme_type_variation = &"SuccessLabel" if passed else &"DangerLabel"
		_trial_icon.texture = UiIcons.get_icon("check" if passed else "warning")
		_trial_row.visible = true

	var lvl_ups: Array = res.get("level_ups", [])
	if not lvl_ups.is_empty():
		var lu_parts: PackedStringArray = PackedStringArray()
		for lu_v in lvl_ups:
			var lu: Dictionary = lu_v
			var cu: Dictionary = GameData.get_by_uid(int(lu["uid"]))
			lu_parts.append(
				"%s: ур. %d!" % [str(cu.get("name", "Персонаж")), int(lu["to"])]
			)
		_level_ups_lbl.text = "Повышение уровня: " + ", ".join(lu_parts)
		_level_ups_row.visible = true


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func _apply_compact() -> void:
	var h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else 52)
	if is_instance_valid(_again_btn):
		_again_btn.custom_minimum_size = Vector2(0.0, h)
	if is_instance_valid(_home_btn):
		_home_btn.custom_minimum_size = Vector2(0.0, h)
