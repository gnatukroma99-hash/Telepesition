class_name GoalAchievementCard
extends GoalsFocusPanel

var unlocked: bool = false
var achievement_id: String = ""
var progress_bar: ProgressBar
var _title: Label
var _description: Label
var _icon: TextureRect
var _check: TextureRect
var _count: Label
var _reward: CurrencyRow


func _ready() -> void:
	super._ready()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = GoalsUi.column(self, 6)
	var heading: HBoxContainer = GoalsUi.row(column)
	_icon = GoalsUi.icon(heading, null, 32)
	_title = GoalsUi.label(heading, "", &"ChipLabel")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_check = GoalsUi.icon(heading, UiIcons.get_icon("check"), 20)
	_description = GoalsUi.label(column, "")
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.custom_minimum_size.y = 44
	var footer: HBoxContainer = GoalsUi.row(column)
	progress_bar = GoalsUi.bar(footer)
	_count = GoalsUi.label(footer, "")
	_reward = GoalsUi.reward(footer)
	_reward.set_icon_px(18.0)
	_reward.set_short(true)


func bind(achievement: Dictionary, stats: Dictionary, is_unlocked: bool) -> void:
	unlocked = is_unlocked
	achievement_id = str(achievement["id"])
	theme_type_variation = &"RarityPlateR4" if unlocked else &"InnerPanel"
	_title.text = str(achievement["n"])
	_title.theme_type_variation = &"GoldLabel" if unlocked else &"ChipLabel"
	_description.text = str(achievement["d"])
	_icon.texture = UiIcons.get_icon(str(achievement["icon"]))
	_icon.modulate.a = 1.0 if unlocked else 0.55
	_check.visible = unlocked
	var progress: Array[int] = Achievements.progress(achievement, stats)
	progress_bar.max_value = progress[1]
	progress_bar.value = progress[1] if unlocked else progress[0]
	_count.text = "%d / %d" % [int(progress_bar.value), progress[1]]
	_reward.set_reward(GameData.resolve_reward(Achievements.reward(achievement_id)))
	tooltip_text = "Награда уже получена" if unlocked else "Награда придёт сразу после открытия"
