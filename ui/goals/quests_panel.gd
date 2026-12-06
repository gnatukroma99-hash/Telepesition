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


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_top = GridContainer.new()
	_top.columns = 2
	_top.add_theme_constant_override("h_separation", 12)
	_top.add_theme_constant_override("v_separation", 8)
	add_child(_top)
	var meta: VBoxContainer = GoalsUi.column(_top, 2)
	meta.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var line: HBoxContainer = GoalsUi.row(meta)
	_streak_label = GoalsUi.label(line, "", &"ChipLabel")
	gift_button = GoalsUi.button(line, "Забрать")
	gift_button.pressed.connect(_gift_pressed)
	_countdown = GoalsUi.label(meta, "")
	streak_strip = STREAK.instantiate()
	_top.add_child(streak_strip)
	var quests: HBoxContainer = GoalsUi.row(self, 12)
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
	_streak_label.text = "Серия входов:\n" + RuPlural.count(streak, "день", "дня", "дней")
	gift_button.visible = ready
	gift_button.disabled = not ready
	var quests: Array[Dictionary] = GameData.daily_quests()
	for i in cards.size():
		cards[i].visible = i < quests.size()
		if i < quests.size():
			cards[i].bind(i, quests[i])
	_update_countdown()


func set_compact(on: bool) -> void:
	gift_button.custom_minimum_size.y = 56 if on else 48
	streak_strip.set_compact(on)
	for card in cards:
		card.set_compact(on)
	_fit_width()


func _fit_width() -> void:
	var safe: Vector4i = UiWindow.safe_margins
	var available: float = get_viewport_rect().size.x - float(safe.x + safe.z) - 16.0
	var columns: int = 1 if available < 920 else 2
	if _top.columns != columns:
		_top.columns = columns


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
