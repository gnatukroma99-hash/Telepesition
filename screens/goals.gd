class_name GoalsScreen
extends ScreenBase
## Persistent goals tab. Only the visible segment refreshes or requests portraits.

const QUESTS: PackedScene = preload("res://ui/goals/quests_panel.tscn")
const BOOK: PackedScene = preload("res://ui/goals/book_panel.tscn")
const SEGMENTS: Array[String] = ["Задания", "Пузипедия", "Достижения"]

var segment: int = 0
var quests_panel: GoalsQuestsPanel
var book_panel: GoalsBookPanel
var achievements_panel: GoalsAchievementsPanel
var segment_badges: Array[GoalBadge] = []
var _buttons: Array[Button] = []
var _pages: Dictionary = {}
var _title_ribbon: KitRibbon

@onready var detail: GoalsBookDetail = $DetailLayer/BookDetail
@onready var _content: VBoxContainer = $Content
@onready var _header_row: HBoxContainer = $Content/HeaderRow
@onready var _title_lbl: Label = $Content/HeaderRow/TitleLabel
@onready var _segments: HBoxContainer = $Content/HeaderRow/Segments
@onready var _body: VBoxContainer = $Content/Body


func _ready() -> void:
	screen_id = "goals"
	_title_lbl.visible = false
	_title_ribbon = KitRibbon.new()
	_title_ribbon.name = "BoardTitleRibbon"
	_header_row.add_child(_title_ribbon)
	_header_row.move_child(_title_ribbon, 0)
	_title_ribbon.setup("ribbon", "Доска заданий", "", 0.30)
	var group := ButtonGroup.new()
	for i in _segments.get_child_count():
		var button: Button = _segments.get_child(i)
		_buttons.append(button)
		button.button_group = group
		button.pressed.connect(select_segment.bind(i))
		var badge := GoalBadge.new()
		button.add_child(badge)
		badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		badge.offset_left = -38
		badge.offset_top = -5
		badge.offset_right = -2
		segment_badges.append(badge)
	GameData.goals_changed.connect(request_refresh)
	GameData.currency_changed.connect(_currency_changed)
	Settings.changed.connect(_settings_changed)
	_apply_compact()


func uses_viewport_height() -> bool:
	return true


func on_show() -> void:
	super.on_show()
	if _pages.is_empty():
		refresh()


func on_hide() -> void:
	super.on_hide()
	detail.hide()


func handle_back() -> bool:
	if detail.visible:
		detail.close()
		return true
	if segment != 0:
		select_segment(0)
		_buttons[0].grab_focus()
		return true
	return false


func select_segment(index: int) -> void:
	segment = clampi(index, 0, SEGMENTS.size() - 1)
	detail.hide()
	if _is_shown:
		refresh()
	else:
		mark_dirty()


func refresh() -> void:
	if not _is_shown or not is_node_ready():
		return
	_ensure_page()
	for i: int in _pages:
		(_pages[i] as Control).visible = i == segment
	for i in _buttons.size():
		_buttons[i].set_pressed_no_signal(i == segment)
	var quests_ready: int = int(GameData.daily_gift_ready())
	for q: Dictionary in GameData.daily_quests():
		quests_ready += int(DailyQuests.can_claim(q))
	segment_badges[0].set_count(quests_ready)
	segment_badges[1].set_count(GameData.milestones_ready())
	# Achievements pay automatically, so there is no claimable achievement badge.
	segment_badges[2].set_count(0)
	_pages[segment].refresh()
	_apply_compact()


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply_compact()


func _ensure_page() -> void:
	if _pages.has(segment):
		return
	match segment:
		0:
			quests_panel = QUESTS.instantiate()
			_body.add_child(quests_panel)
			quests_panel.quest_claim_requested.connect(_claim_quest)
			quests_panel.gift_claim_requested.connect(_claim_gift)
			_pages[0] = quests_panel
		1:
			book_panel = BOOK.instantiate()
			_body.add_child(book_panel)
			book_panel.milestone_claim_requested.connect(_claim_milestone)
			book_panel.cell_selected.connect(detail.open_cell)
			_pages[1] = book_panel
		2:
			achievements_panel = GoalsAchievementsPanel.new()
			_body.add_child(achievements_panel)
			_pages[2] = achievements_panel


func _apply_compact() -> void:
	_content.add_theme_constant_override("separation", 6 if _compact else 12)
	if is_instance_valid(_title_ribbon):
		_title_ribbon.set_compact(_compact)
	for button in _buttons:
		button.custom_minimum_size = Vector2(148 if _compact else 184, 56 if _compact else 48)
	if is_instance_valid(quests_panel):
		quests_panel.set_compact(_compact)
	if is_instance_valid(book_panel):
		book_panel.set_compact(_compact)
	if is_instance_valid(achievements_panel):
		achievements_panel.set_compact(_compact)


func _claim_quest(index: int, origin: Vector2) -> void:
	var quests: Array[Dictionary] = GameData.daily_quests()
	if index < 0 or index >= quests.size() or not DailyQuests.can_claim(quests[index]):
		request_refresh()
		return
	var expected: Dictionary = quests[index].get("reward", {}) as Dictionary
	UiFx.reserve_custard_flight(int(expected.get("custard", 0)))
	_finish_claim(GameData.claim_quest(index), origin)


func _claim_gift(origin: Vector2) -> void:
	if not GameData.daily_gift_ready():
		request_refresh()
		return
	UiFx.reserve_custard_flight(int(GameData.daily_gift().get("custard", 0)))
	_finish_claim(GameData.claim_daily_gift(), origin)


func _claim_milestone(origin: Vector2) -> void:
	if GameData.milestones_ready() <= 0:
		request_refresh()
		return
	var raw: Dictionary = CollectionBook.milestone_reward(GameData.milestones_claimed() + 1)
	var reward: Dictionary = GameData.resolve_reward(raw)
	UiFx.reserve_custard_flight(int(reward.get("custard", 0)))
	_finish_claim(GameData.claim_milestone(), origin)


func _finish_claim(reward: Dictionary, origin: Vector2) -> void:
	if reward.is_empty():
		UiFx.cancel_reserved_custard_flight()
	else:
		UiFx.fly_reward(origin, reward)
	request_refresh()


func _settings_changed(key: String) -> void:
	if key in ["graphics_3d", "quality"]:
		request_refresh()


func _currency_changed(_id: String, _value: int) -> void:
	if segment == 2:
		request_refresh()
