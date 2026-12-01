extends ScreenBase
## Арена screen: BattleArena per battle, themed BattleResult card, empty-team notice,
## trials and practice launches, back-key guard while battle is active.

const RESULT_SCENE: PackedScene = preload("res://ui/battle_result.tscn")

var arena: BattleArena
var result_panel: Control
var last_trial_idx: int = -1
var last_practice_key: String = ""

@onready var _content: VBoxContainer = $Content
@onready var _empty_notice: PanelContainer = $Content/EmptyNotice
@onready var _warn_icon: TextureRect = $Content/EmptyNotice/VBox/WarnIcon
@onready var _empty_home_btn: Button = $Content/EmptyNotice/VBox/HomeBtn


func _ready() -> void:
	screen_id = "arena"
	_warn_icon.texture = UiIcons.get_icon("warning")
	_empty_home_btn.icon = UltButton.sized_icon(UiIcons.get_icon("tab_home"), 24)
	_empty_home_btn.pressed.connect(func() -> void: navigate_requested.emit("home"))
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)
	_apply_compact()


func _exit_tree() -> void:
	if is_instance_valid(arena):
		arena.abort_battle()
	if GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.disconnect(_on_progress_reset)


func mark_shown() -> void:
	_is_shown = true
	_dirty = false
	_refresh_queued = false


func on_show() -> void:
	_is_shown = true
	_dirty = false
	_refresh_queued = false
	if not is_instance_valid(arena) and not is_instance_valid(result_panel):
		start_normal_battle()


func on_hide() -> void:
	_is_shown = false
	clear_arena()


func handle_back() -> bool:
	return is_instance_valid(arena) and not arena.over


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func clear_arena() -> void:
	if is_instance_valid(arena):
		arena.abort_battle()
		if arena.get_parent() == _content:
			_content.remove_child(arena)
		arena.queue_free()
	arena = null
	if is_instance_valid(result_panel):
		if result_panel.get_parent() == _content:
			_content.remove_child(result_panel)
		result_panel.queue_free()
	result_panel = null
	if is_instance_valid(_empty_notice):
		_empty_notice.visible = false


func start_normal_battle() -> void:
	clear_arena()
	last_trial_idx = -1
	last_practice_key = ""
	var my_team: Array = GameData.team_units()
	if my_team.is_empty():
		_show_empty_team_notice()
		return
	var enemies: Array = GameData.generate_enemies(my_team)
	launch_battle(my_team, enemies, false, -1)


func start_trial(trial_idx: int) -> void:
	clear_arena()
	var my_team: Array = GameData.team_units()
	if my_team.is_empty():
		_show_empty_team_notice()
		return
	last_trial_idx = trial_idx
	last_practice_key = ""
	launch_battle(my_team, GameData.trial_enemies(trial_idx), false, trial_idx)


func start_practice(sup_k: String) -> void:
	clear_arena()
	last_trial_idx = -1
	last_practice_key = sup_k
	launch_battle(
		[GameData.make_supreme_demo(sup_k)],
		[GameData.make_supreme_demo("2_6_4"), GameData.make_supreme_demo("8_9_4")],
		true, -1
	)


func launch_battle(
	my_team: Array, enemies: Array, practice: bool = false, trial_idx: int = -1
) -> void:
	if is_instance_valid(_empty_notice):
		_empty_notice.visible = false
	arena = BattleArena.new()
	_content.add_child(arena)
	arena.init_arena(fx)
	arena.set_compact(_compact)
	if not arena.battle_finished.is_connected(_on_battle_finished):
		arena.battle_finished.connect(_on_battle_finished)
	arena.start_battle(my_team, enemies, practice, trial_idx)


func _on_progress_reset() -> void:
	clear_arena()


func _on_battle_finished(won: bool, _reward: int) -> void:
	if not _is_shown or not is_instance_valid(arena):
		return
	_show_battle_result(won)


func _show_empty_team_notice() -> void:
	if is_instance_valid(_empty_notice):
		_empty_notice.visible = true


func _show_battle_result(won: bool) -> void:
	if is_instance_valid(result_panel):
		if result_panel.get_parent() == _content:
			_content.remove_child(result_panel)
		result_panel.queue_free()
	var card: BattleResult = RESULT_SCENE.instantiate() as BattleResult
	result_panel = card
	_content.add_child(card)
	_content.move_child(card, 0)
	card.set_compact(_compact)
	card.bind({
		"won": won,
		"result": arena.last_result,
		"is_practice": arena.is_practice,
	})
	var retry_trial: int = last_trial_idx
	var retry_prac: String = last_practice_key
	card.again_pressed.connect(func() -> void:
		if retry_prac != "":
			start_practice(retry_prac)
		elif retry_trial >= 0:
			start_trial(retry_trial)
		else:
			start_normal_battle()
	)
	card.home_pressed.connect(func() -> void: navigate_requested.emit("home"))


func _apply_compact() -> void:
	if is_instance_valid(arena):
		arena.set_compact(_compact)
	if is_instance_valid(result_panel) and result_panel is BattleResult:
		(result_panel as BattleResult).set_compact(_compact)
	if is_instance_valid(_empty_home_btn):
		var h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else 52)
		_empty_home_btn.custom_minimum_size = Vector2(240.0, h)
