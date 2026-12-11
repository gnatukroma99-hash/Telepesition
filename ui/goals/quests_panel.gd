class_name GoalsQuestsPanel
extends VBoxContainer

signal quest_claim_requested(index: int, origin: Vector2)
signal gift_claim_requested(origin: Vector2)

const STREAK: PackedScene = preload("res://ui/goals/streak_strip.tscn")
const QUEST: PackedScene = preload("res://ui/goals/quest_card.tscn")

var gift_button: Button
var streak_strip: StreakStrip
var cards: Array[GoalQuestCard] = []
var _streak_label: Label
var _countdown: Label
var _clock: Timer
var _top: GridContainer
var _board: QuestBoardFrame
var _board_col: VBoxContainer
var _meta: VBoxContainer
var _meta_line: HBoxContainer
var _strip_scroll: ScrollContainer
var _compact: bool = false


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	_board = QuestBoardFrame.new()
	_board.name = "QuestBoard"
	add_child(_board)
	_board_col = GoalsUi.column(_board, 10)
	_top = GridContainer.new()
	_top.columns = 2
	_top.add_theme_constant_override("h_separation", 12)
	_top.add_theme_constant_override("v_separation", 6)
	_board_col.add_child(_top)
	_meta = GoalsUi.column(_top, 2)
	_meta.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_meta_line = GoalsUi.row(_meta)
	_streak_label = GoalsUi.label(_meta_line, "", &"GoldLabel")
	QuestBoardFrame.style_board_label(_streak_label, true)
	gift_button = GoalsUi.button(_meta_line, "Забрать")
	gift_button.pressed.connect(_gift_pressed)
	_countdown = GoalsUi.label(_meta, "", &"ChipLabel")
	QuestBoardFrame.style_board_label(_countdown, false)
	_strip_scroll = ScrollContainer.new()
	_strip_scroll.name = "StripScroll"
	_strip_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strip_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_strip_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_strip_scroll.custom_minimum_size = Vector2(0.0, 82.0)
	_top.add_child(_strip_scroll)
	streak_strip = STREAK.instantiate()
	streak_strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_strip_scroll.add_child(streak_strip)
	var quests: HBoxContainer = GoalsUi.row(_board_col, 10)
	for i in DailyQuests.PER_DAY:
		var card: GoalQuestCard = QUEST.instantiate()
		quests.add_child(card)
		card.claim_requested.connect(_quest_pressed)
		cards.append(card)
	_clock = Timer.new()
	_clock.wait_time = 30.0
	_clock.timeout.connect(_update_countdown)
	add_child(_clock)
	visibility_changed.connect(_sync_clock)
	resized.connect(_fit_width)
	_sync_clock()


func refresh() -> void:
	var streak: int = GameData.login_streak()
	var ready: bool = GameData.daily_gift_ready()
	streak_strip.set_state(streak, ready)
	var day_str: String = RuPlural.count(streak, "день", "дня", "дней")
	_streak_label.text = (
		"Серия входов: " + day_str if _top.columns == 1 else "Серия входов:\n" + day_str
	)
	gift_button.visible = ready
	gift_button.disabled = not ready
	var quests: Array[Dictionary] = GameData.daily_quests()
	for i in cards.size():
		cards[i].visible = i < quests.size()
		if i < quests.size():
			cards[i].bind(i, quests[i])
	_update_countdown()


func set_compact(on: bool) -> void:
	_compact = on
	_board.set_compact(on)
	_board_col.add_theme_constant_override("separation", 6 if on else 10)
	gift_button.custom_minimum_size.y = 56 if on else 48
	_strip_scroll.custom_minimum_size.y = 84.0 if on else 82.0
	streak_strip.set_compact(on)
	for card in cards:
		card.set_compact(on)
	_fit_width()


func _fit_width() -> void:
	var safe: Vector4i = UiWindow.safe_margins
	var available: float = get_viewport_rect().size.x - float(safe.x + safe.z) - 16.0
	var single_col: bool = _compact or available < 1420.0
	var columns: int = 1 if single_col else 2
	if _top.columns != columns:
		_top.columns = columns
	_meta.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL if single_col else Control.SIZE_SHRINK_BEGIN
	)
	var target_parent: Node = _meta_line if single_col else _meta
	if _countdown.get_parent() != target_parent:
		_countdown.reparent(target_parent)
	_countdown.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL if single_col else Control.SIZE_SHRINK_BEGIN
	)
	_countdown.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_RIGHT if single_col else HORIZONTAL_ALIGNMENT_LEFT
	)
	var day_str: String = RuPlural.count(GameData.login_streak(), "день", "дня", "дней")
	_streak_label.text = (
		"Серия входов: " + day_str if single_col else "Серия входов:\n" + day_str
	)


func _sync_clock() -> void:
	if is_visible_in_tree():
		_clock.start()
		_update_countdown()
	else:
		_clock.stop()


func _update_countdown() -> void:
	var now: Dictionary = Time.get_time_dict_from_system()
	var minutes: int = 1440 - int(now["hour"]) * 60 - int(now["minute"])
	_countdown.text = "Новые задания через %d ч %d мин" % [floori(minutes / 60.0), minutes % 60]


func _gift_pressed() -> void:
	gift_button.disabled = true
	gift_claim_requested.emit(gift_button.get_global_rect().get_center())


func _quest_pressed(index: int, origin: Vector2) -> void:
	quest_claim_requested.emit(index, origin)
