extends ScreenBase
## Арена screen: pre-battle prep (ArenaPrep), TrialsPanel modal, BattleArena per battle,
## themed SurrenderDialog (ConfirmationDialog), and animated BattleResult summary.

const RESULT_SCENE: PackedScene = preload("res://ui/battle_result.tscn")

var arena: BattleArena
var result_panel: Control
var last_trial_idx: int = -1
var last_practice_key: String = ""
var last_won: bool = false
var prep_enemies: Array = []
var selected_trial_idx: int = -1

var _enemies_dirty: bool = true
var _pending_next_tab: String = ""
var _battle_paused: bool = false
var _resume_frames: int = 0
var _pause_epoch: int = 0

@onready var prep: ArenaPrep = $Content/ArenaPrep
@onready var trials_panel: TrialsPanel = $TrialsPanel
@onready var surrender_dialog: ConfirmationDialog = $SurrenderDialog
@onready var _content: VBoxContainer = $Content


func _ready() -> void:
	screen_id = "arena"
	prep.fight_pressed.connect(_on_prep_fight_pressed)
	prep.trials_pressed.connect(open_trials)
	prep.change_team_pressed.connect(func() -> void: navigate_requested.emit("home"))
	prep.clear_trial_pressed.connect(_on_clear_trial_pressed)
	trials_panel.trial_selected.connect(_on_trial_selected)
	surrender_dialog.confirmed.connect(_on_surrender_confirmed)
	surrender_dialog.canceled.connect(_on_surrender_canceled)
	if not GameData.team_changed.is_connected(_on_team_changed):
		GameData.team_changed.connect(_on_team_changed)
	if not GameData.roster_changed.is_connected(_on_roster_changed):
		GameData.roster_changed.connect(_on_roster_changed)
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)
	_configure_surrender_dialog()
	_apply_compact()


func _process(_delta: float) -> void:
	if _resume_frames > 0:
		_resume_frames -= 1
		if _resume_frames == 0:
			call_deferred("_finish_resume", _pause_epoch)


func _exit_tree() -> void:
	_battle_paused = false
	_resume_frames = 0
	_pause_epoch += 1
	if is_instance_valid(arena):
		arena.abort_battle()
	if GameData.team_changed.is_connected(_on_team_changed):
		GameData.team_changed.disconnect(_on_team_changed)
	if GameData.roster_changed.is_connected(_on_roster_changed):
		GameData.roster_changed.disconnect(_on_roster_changed)
	if GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.disconnect(_on_progress_reset)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_shown or not is_visible_in_tree():
		return
	if not is_instance_valid(prep) or not prep.visible or not prep.can_start_fight():
		return
	if is_instance_valid(trials_panel) and trials_panel.visible:
		return
	if is_instance_valid(surrender_dialog) and surrender_dialog.visible:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event
		if kev.pressed and not kev.echo and kev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			var focus_owner: Control = get_viewport().gui_get_focus_owner()
			if focus_owner is LineEdit or focus_owner is TextEdit:
				return
			_on_prep_fight_pressed()
			get_viewport().set_input_as_handled()


func mark_shown() -> void:
	_is_shown = true
	_dirty = false
	_refresh_queued = false


func on_show() -> void:
	_is_shown = true
	_dirty = false
	_refresh_queued = false
	if not is_instance_valid(arena) and not is_instance_valid(result_panel):
		show_prep()


func on_hide() -> void:
	_is_shown = false
	_close_overlays()
	clear_arena()


func can_leave(next_tab: String) -> bool:
	if is_instance_valid(arena) and arena.is_active():
		ask_surrender(next_tab)
		return false
	return true


func uses_viewport_height() -> bool:
	return is_instance_valid(prep) and prep.visible


func on_app_paused() -> void:
	_resume_frames = 0
	_pause_epoch += 1
	if is_instance_valid(arena) and arena.is_active():
		_battle_paused = true
		arena.set_app_paused(true)


func on_app_resumed() -> void:
	if not _battle_paused:
		return
	if not is_instance_valid(arena) or not arena.is_active():
		_battle_paused = false
		_resume_frames = 0
		return
	_resume_frames = 2


func _finish_resume(epoch: int) -> void:
	if epoch != _pause_epoch or not _battle_paused or _resume_frames > 0:
		return
	_battle_paused = false
	if is_instance_valid(arena):
		arena.set_app_paused(false)


func handle_back() -> bool:
	if is_instance_valid(surrender_dialog) and surrender_dialog.visible:
		_pending_next_tab = ""
		surrender_dialog.hide()
		return true
	if is_instance_valid(trials_panel) and trials_panel.handle_back():
		return true
	if is_instance_valid(result_panel) and result_panel.visible:
		if result_panel.has_method("handle_back"):
			return bool(result_panel.call("handle_back"))
		show_prep()
		return true
	if is_instance_valid(arena) and arena.is_active():
		ask_surrender("")
		return true
	return false


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func show_prep() -> void:
	_close_overlays()
	clear_arena()
	_ensure_prep_enemies()
	if is_instance_valid(prep):
		prep.set_compact(_compact)
		prep.bind(GameData.team_units(), prep_enemies, selected_trial_idx)
		prep.visible = true
	minimum_size_changed.emit()


func open_trials() -> void:
	if is_instance_valid(trials_panel):
		trials_panel.set_compact(_compact)
		trials_panel.open_panel(selected_trial_idx)


func ask_surrender(next_tab: String) -> void:
	_pending_next_tab = next_tab
	if not is_instance_valid(surrender_dialog):
		return
	var is_prac: bool = is_instance_valid(arena) and arena.is_practice
	if is_prac:
		surrender_dialog.title = "Выйти из тренировки?"
		surrender_dialog.dialog_text = "Выйти из тренировки?"
		surrender_dialog.ok_button_text = "Выйти"
	else:
		surrender_dialog.title = "Сдаться?"
		surrender_dialog.dialog_text = "Сдаться? Бой закончится без награды."
		surrender_dialog.ok_button_text = "Сдаться"
	surrender_dialog.cancel_button_text = "Продолжить бой"
	_configure_surrender_dialog()
	surrender_dialog.popup_centered()
	surrender_dialog.get_cancel_button().grab_focus()


func select_trial_for_prep(trial_idx: int) -> void:
	if trial_idx < 0 or trial_idx >= GameData.TRIALS.size():
		return
	selected_trial_idx = trial_idx
	prep_enemies = GameData.trial_enemies(trial_idx)
	_enemies_dirty = false
	show_prep()


func clear_arena() -> void:
	_battle_paused = false
	_resume_frames = 0
	_pause_epoch += 1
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
	if is_instance_valid(prep):
		prep.visible = false


func start_normal_battle() -> void:
	_close_overlays()
	clear_arena()
	last_trial_idx = -1
	last_practice_key = ""
	var my_team: Array = GameData.team_units()
	if my_team.is_empty():
		show_prep()
		return
	var enemies: Array = GameData.generate_enemies(my_team)
	_enemies_dirty = true
	launch_battle(my_team, enemies, false, -1)


func start_trial(trial_idx: int) -> void:
	_close_overlays()
	clear_arena()
	var my_team: Array = GameData.team_units()
	if my_team.is_empty():
		selected_trial_idx = trial_idx
		prep_enemies = GameData.trial_enemies(trial_idx)
		_enemies_dirty = false
		show_prep()
		return
	last_trial_idx = trial_idx
	last_practice_key = ""
	launch_battle(my_team, GameData.trial_enemies(trial_idx), false, trial_idx)


func start_practice(sup_k: String) -> void:
	_close_overlays()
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
	_close_overlays()
	if is_instance_valid(prep):
		prep.visible = false
	arena = BattleArena.new()
	_content.add_child(arena)
	arena.init_arena(fx)
	arena.set_compact(_compact)
	if not arena.battle_finished.is_connected(_on_battle_finished):
		arena.battle_finished.connect(_on_battle_finished)
	arena.start_battle(my_team, enemies, practice, trial_idx)
	minimum_size_changed.emit()


func show_result_preview(won: bool, res: Dictionary, is_practice: bool = false) -> BattleResult:
	_close_overlays()
	if is_instance_valid(prep):
		prep.visible = false
	if is_instance_valid(arena):
		arena.visible = false
	return _build_result_card(won, res, is_practice)


func _ensure_prep_enemies() -> void:
	if selected_trial_idx >= 0:
		if not GameData.trial_unlocked(selected_trial_idx):
			selected_trial_idx = -1
			_enemies_dirty = true
		elif _enemies_dirty or prep_enemies.is_empty():
			prep_enemies = GameData.trial_enemies(selected_trial_idx)
			_enemies_dirty = false
	if selected_trial_idx < 0:
		if _enemies_dirty or prep_enemies.is_empty():
			prep_enemies = GameData.generate_enemies(GameData.team_units())
			_enemies_dirty = false


func _on_prep_fight_pressed() -> void:
	var my_team: Array = GameData.team_units()
	if my_team.is_empty():
		return
	_ensure_prep_enemies()
	if prep_enemies.is_empty():
		return
	var enemies_to_fight: Array = prep_enemies.duplicate(false)
	var t_idx: int = selected_trial_idx
	last_trial_idx = t_idx
	last_practice_key = ""
	_enemies_dirty = true
	clear_arena()
	launch_battle(my_team, enemies_to_fight, false, t_idx)


func _on_trial_selected(trial_idx: int) -> void:
	select_trial_for_prep(trial_idx)


func _on_clear_trial_pressed() -> void:
	selected_trial_idx = -1
	prep_enemies = GameData.generate_enemies(GameData.team_units())
	_enemies_dirty = false
	show_prep()


func _on_team_changed() -> void:
	if selected_trial_idx < 0:
		_enemies_dirty = true
	if _is_shown and is_instance_valid(prep) and prep.visible:
		_ensure_prep_enemies()
		prep.bind(GameData.team_units(), prep_enemies, selected_trial_idx)


func _on_roster_changed() -> void:
	if _is_shown and is_instance_valid(prep) and prep.visible:
		prep.bind(GameData.team_units(), prep_enemies, selected_trial_idx)


func _on_progress_reset() -> void:
	_close_overlays()
	selected_trial_idx = -1
	prep_enemies = []
	_enemies_dirty = true
	clear_arena()


func _on_battle_finished(won: bool, _reward: int) -> void:
	if not _is_shown or not is_instance_valid(arena):
		return
	last_won = won
	arena.visible = false
	_build_result_card(won, arena.last_result, arena.is_practice)


func _build_result_card(won: bool, res: Dictionary, is_practice: bool) -> BattleResult:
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
		"result": res,
		"is_practice": is_practice,
	})
	var retry_trial: int = last_trial_idx
	var retry_prac: String = last_practice_key
	var back_trial: int = -1 if is_practice else retry_trial
	var did_win: bool = won
	card.again_pressed.connect(func() -> void:
		if retry_prac != "":
			start_practice(retry_prac)
		else:
			_close_result_to_prep(retry_trial, did_win)
	)
	card.back_pressed.connect(func() -> void:
		_close_result_to_prep(back_trial, did_win)
	)
	card.home_pressed.connect(func() -> void: navigate_requested.emit("home"))
	minimum_size_changed.emit()
	return card


func _close_result_to_prep(retry_trial: int, did_win: bool) -> void:
	if retry_trial >= 0 and not did_win:
		select_trial_for_prep(retry_trial)
	else:
		selected_trial_idx = -1
		_enemies_dirty = true
		show_prep()


func _on_surrender_confirmed() -> void:
	var target: String = _pending_next_tab
	_pending_next_tab = ""
	if is_instance_valid(surrender_dialog):
		surrender_dialog.hide()
	if is_instance_valid(arena) and arena.is_active():
		arena.surrender()
	clear_arena()
	if not target.is_empty() and target != "arena":
		navigate_requested.emit(target)
	else:
		show_prep()


func _on_surrender_canceled() -> void:
	_pending_next_tab = ""


func _close_overlays() -> void:
	_pending_next_tab = ""
	if is_instance_valid(trials_panel) and trials_panel.visible:
		trials_panel.close_panel()
	if is_instance_valid(surrender_dialog) and surrender_dialog.visible:
		surrender_dialog.hide()


func _configure_surrender_dialog() -> void:
	if not is_instance_valid(surrender_dialog):
		return
	var ok_btn: Button = surrender_dialog.get_ok_button()
	var cancel_btn: Button = surrender_dialog.get_cancel_button()
	ok_btn.theme_type_variation = &"DangerButton"
	ok_btn.icon = UltButton.sized_icon(UiIcons.get_icon("flag"), 20)
	cancel_btn.theme_type_variation = &"GhostButton"
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	ok_btn.custom_minimum_size = Vector2(144.0, btn_h)
	cancel_btn.custom_minimum_size = Vector2(168.0, btn_h)
	var target_w: int = 400 if _compact else 460
	var vp: Viewport = get_viewport()
	if vp != null:
		var m: Vector4i = UiWindow.safe_margins
		var safe_w: int = int(vp.get_visible_rect().size.x) - m.x - m.z - 32
		if safe_w > 0:
			target_w = mini(target_w, maxi(280, safe_w))
	surrender_dialog.min_size = Vector2i(target_w, 176 if _compact else 184)


func _apply_compact() -> void:
	if is_instance_valid(prep):
		prep.set_compact(_compact)
	if is_instance_valid(trials_panel):
		trials_panel.set_compact(_compact)
	if is_instance_valid(arena):
		arena.set_compact(_compact)
	if is_instance_valid(result_panel) and result_panel is BattleResult:
		(result_panel as BattleResult).set_compact(_compact)
	_configure_surrender_dialog()
