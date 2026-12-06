class_name GoalsAchievementsPanel
extends VBoxContainer

var cards: Array[GoalAchievementCard] = []
var _count: Label
var _grid: GridContainer


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	var row: HBoxContainer = GoalsUi.row(self)
	_count = GoalsUi.label(row, "", &"SubtitleLabel")
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GoalsUi.label(row, "Награды приходят сразу", &"DimLabel")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	add_child(scroll)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)
	for achievement: Dictionary in Achievements.LIST:
		var card := GoalAchievementCard.new()
		card.name = str(achievement["id"])
		_grid.add_child(card)
		cards.append(card)
	resized.connect(_fit_columns)
	_fit_columns()


func refresh() -> void:
	var unlocked: Array[String] = GameData.unlocked_achievements()
	var stats: Dictionary = GameData.achievement_stats()
	_count.text = "Открыто %d из %d" % [unlocked.size(), Achievements.LIST.size()]
	for i in cards.size():
		var a: Dictionary = Achievements.LIST[i]
		cards[i].bind(a, stats, str(a["id"]) in unlocked)


func _fit_columns() -> void:
	_grid.columns = 3 if size.x >= 1040 else 2
