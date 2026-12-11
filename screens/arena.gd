extends ScreenBase
## Поход screen (tab id "campaign"): chapter map (CampaignMap) + idle chest modal (ChestDialog),
## BattleArena per battle (campaign auto/manual & legends practice), themed SurrenderDialog,
## and AFK BattleResult summary.

const RESULT_SCENE: PackedScene = preload("res://ui/battle_result.tscn")

var arena: BattleArena
var result_panel: Control
var last_practice_key: String = ""
var last_won: bool = false

var _pending_next_tab: String = ""
var _battle_paused: bool = false
var _resume_frames: int = 0
var _pause_epoch: int = 0
var _backdrop_host: Control
var _backdrop_rect: TextureRect
var _backdrop_chapter: int = 1
var _backdrop_dim: bool = false

@onready var campaign_map: CampaignMap = $Content/CampaignMap
@onready var chest_dialog: ChestDialog = $ModalLayer/ChestDialog
@onready var surrender_dialog: ConfirmationDialog = $SurrenderDialog
@onready var _content: VBoxContainer = $Content


func _ready() -> void:
	screen_id = "campaign"
	campaign_map.fight_pressed.connect(start_campaign_battle)
	campaign_map.chest_pressed.connect(open_chest)
	campaign_map.change_team_pressed.connect(func() -> void: navigate_requested.emit("home"))
	campaign_map.chapter_changed.connect(_on_chapter_changed)
	surrender_dialog.confirmed.connect(_on_surrender_confirmed)
	surrender_dialog.canceled.connect(_on_surrender_canceled)
	_connect_signals()
	_configure_surrender_dialog()
	_apply_compact()
	if is_instance_valid(chest_dialog):
		chest_dialog.set_safe_margins(UiWindow.safe_margins)
	if is_instance_valid(_backdrop_host):
		campaign_map.set_external_backdrop(true)
		_sync_backdrop(campaign_map.get_viewed_chapter())


func get_backdrop() -> Control:
	if not is_instance_valid(_backdrop_host):
		_backdrop_host = Control.new()
		_backdrop_host.name = "CampaignBackdrop"
		_backdrop_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_backdrop_rect = TextureRect.new()
		_backdrop_rect.name = "ChapterTexture"
		_backdrop_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_backdrop_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_backdrop_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_backdrop_host.add_child(_backdrop_rect)
	if is_instance_valid(campaign_map):
		campaign_map.set_external_backdrop(true)
		_sync_backdrop(campaign_map.get_viewed_chapter())
	else:
		_sync_backdrop(CampaignRules.chapter_of(GameData.campaign_next()))
	return _backdrop_host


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
	_disconnect_signals()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_shown or not is_visible_in_tree():
		return
	if not is_instance_valid(campaign_map) or not campaign_map.visible:
		return
	if not campaign_map.can_start_fight():
		return
	if is_instance_valid(chest_dialog) and chest_dialog.visible:
		return
	if is_instance_valid(surrender_dialog) and surrender_dialog.visible:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event
		if kev.pressed and not kev.echo and kev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			var focus_owner: Control = get_viewport().gui_get_focus_owner()
			if focus_owner is LineEdit or focus_owner is TextEdit:
				return
			start_campaign_battle()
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
	return (
		(is_instance_valid(campaign_map) and campaign_map.visible)
		or (is_instance_valid(result_panel) and result_panel.visible)
	)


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


func handle_back() -> bool:
	if is_instance_valid(surrender_dialog) and surrender_dialog.visible:
		_pending_next_tab = ""
		surrender_dialog.hide()
		return true
	if is_instance_valid(chest_dialog) and chest_dialog.handle_back():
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
	_set_backdrop_dim(false)
	if is_instance_valid(campaign_map):
		campaign_map.set_compact(_compact)
		campaign_map.jump_to_current()
		campaign_map.visible = true
	minimum_size_changed.emit()


func open_chest() -> void:
	if is_instance_valid(chest_dialog):
		chest_dialog.set_compact(_compact)
		chest_dialog.set_safe_margins(UiWindow.safe_margins)
		chest_dialog.open_dialog()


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
	if is_instance_valid(campaign_map):
		campaign_map.visible = false


func start_campaign_battle() -> void:
	_close_overlays()
	clear_arena()
	last_practice_key = ""
	var my_team: Array = GameData.team_units()
	if my_team.is_empty() or GameData.campaign_done():
		show_prep()
		return
	var stage: int = GameData.campaign_next()
	var enemies: Array = GameData.campaign_enemies(stage)
	if enemies.is_empty():
		show_prep()
		return
	launch_battle(my_team, enemies, false, stage)


func start_practice(sup_k: String) -> void:
	_close_overlays()
	clear_arena()
	last_practice_key = sup_k
	launch_battle(
		[GameData.make_supreme_demo(sup_k)],
		[GameData.make_supreme_demo("2_6_4"), GameData.make_supreme_demo("8_9_4")],
		true, -1
	)


func launch_battle(
	my_team: Array, enemies: Array, practice: bool = false, stage_idx: int = -1
) -> void:
	_close_overlays()
	_set_backdrop_dim(true)
	if is_instance_valid(campaign_map):
		campaign_map.visible = false
	arena = BattleArena.new()
	_content.add_child(arena)
	arena.init_arena(fx)
	arena.set_compact(_compact)
	if not arena.battle_finished.is_connected(_on_battle_finished):
		arena.battle_finished.connect(_on_battle_finished)
	arena.start_battle(my_team, enemies, practice, stage_idx)
	minimum_size_changed.emit()


func show_result_preview(won: bool, res: Dictionary, is_practice: bool = false) -> BattleResult:
	_close_overlays()
	_set_backdrop_dim(true)
	if is_instance_valid(campaign_map):
		campaign_map.visible = false
	if is_instance_valid(arena):
		arena.visible = false
	return _build_result_card(won, res, is_practice)


func _finish_resume(epoch: int) -> void:
	if epoch != _pause_epoch or not _battle_paused or _resume_frames > 0:
		return
	_battle_paused = false
	if is_instance_valid(arena):
		arena.set_app_paused(false)


func _connect_signals() -> void:
	if not GameData.team_changed.is_connected(_on_map_data_changed):
		GameData.team_changed.connect(_on_map_data_changed)
	if not GameData.roster_changed.is_connected(_on_map_data_changed):
		GameData.roster_changed.connect(_on_map_data_changed)
	if not GameData.campaign_changed.is_connected(_on_map_data_changed):
		GameData.campaign_changed.connect(_on_map_data_changed)
	if not GameData.chest_changed.is_connected(_on_chest_changed):
		GameData.chest_changed.connect(_on_chest_changed)
	if not GameData.creature_leveled_up.is_connected(_on_pet_leveled_up):
		GameData.creature_leveled_up.connect(_on_pet_leveled_up)
	if not GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.connect(_on_night_changed)
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)
	if not UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.connect(_on_safe_margins_changed)


func _disconnect_signals() -> void:
	if GameData.team_changed.is_connected(_on_map_data_changed):
		GameData.team_changed.disconnect(_on_map_data_changed)
	if GameData.roster_changed.is_connected(_on_map_data_changed):
		GameData.roster_changed.disconnect(_on_map_data_changed)
	if GameData.campaign_changed.is_connected(_on_map_data_changed):
		GameData.campaign_changed.disconnect(_on_map_data_changed)
	if GameData.chest_changed.is_connected(_on_chest_changed):
		GameData.chest_changed.disconnect(_on_chest_changed)
	if GameData.creature_leveled_up.is_connected(_on_pet_leveled_up):
		GameData.creature_leveled_up.disconnect(_on_pet_leveled_up)
	if GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.disconnect(_on_night_changed)
	if GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.disconnect(_on_progress_reset)
	if UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.disconnect(_on_safe_margins_changed)


func _on_map_data_changed() -> void:
	if _is_shown and is_instance_valid(campaign_map) and campaign_map.visible:
		campaign_map.refresh()


func _on_chest_changed() -> void:
	if is_instance_valid(campaign_map) and is_instance_valid(campaign_map.chest_button):
		campaign_map.chest_button.refresh()


func _on_pet_leveled_up(_uid: int, _lvl: int) -> void:
	_on_map_data_changed()


func _on_night_changed(_night: bool) -> void:
	_sync_backdrop(_backdrop_chapter)
	if is_instance_valid(campaign_map) and campaign_map.visible:
		campaign_map.refresh()


func _on_chapter_changed(chapter: int) -> void:
	_sync_backdrop(chapter)


func _set_backdrop_dim(dim: bool) -> void:
	_backdrop_dim = dim
	_sync_backdrop(_backdrop_chapter)


func _sync_backdrop(chapter: int) -> void:
	_backdrop_chapter = clampi(chapter, 1, CampaignRules.CHAPTERS)
	if not is_instance_valid(_backdrop_rect):
		return
	var tex: Texture2D = CampaignMap.load_backdrop_texture(_backdrop_chapter)
	_backdrop_rect.texture = tex
	_backdrop_rect.visible = tex != null
	var col: Color = CampaignMap.backdrop_modulate(_backdrop_chapter, GameData.night_mode)
	if _backdrop_dim:
		col = Color(col.r * 0.58, col.g * 0.58, col.b * 0.64, 1.0)
	_backdrop_rect.modulate = col


func _on_safe_margins_changed(m: Vector4i) -> void:
	if is_instance_valid(chest_dialog):
		chest_dialog.set_safe_margins(m)


func _on_progress_reset() -> void:
	_close_overlays()
	clear_arena()
	if _is_shown and is_instance_valid(campaign_map):
		campaign_map.jump_to_current()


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
	var showcase_team: Array = []
	if is_practice and is_instance_valid(arena):
		for f: Dictionary in arena.pl_team:
			showcase_team.append(f["p"])
	card.set_compact(_compact)
	card.bind({
		"won": won,
		"result": res,
		"is_practice": is_practice,
		"team": showcase_team,
	})
	var retry_prac: String = last_practice_key if is_practice else ""
	card.next_stage_pressed.connect(start_campaign_battle)
	card.again_pressed.connect(func() -> void:
		if not retry_prac.is_empty():
			start_practice(retry_prac)
		else:
			start_campaign_battle()
	)
	card.back_pressed.connect(show_prep)
	card.home_pressed.connect(func() -> void: navigate_requested.emit("home"))
	minimum_size_changed.emit()
	return card


func _on_surrender_confirmed() -> void:
	var target: String = _pending_next_tab
	_pending_next_tab = ""
	if is_instance_valid(surrender_dialog):
		surrender_dialog.hide()
	if is_instance_valid(arena) and arena.is_active():
		arena.surrender()
	clear_arena()
	if not target.is_empty() and target != "campaign":
		navigate_requested.emit(target)
	else:
		show_prep()


func _on_surrender_canceled() -> void:
	_pending_next_tab = ""


func _close_overlays() -> void:
	_pending_next_tab = ""
	if is_instance_valid(chest_dialog) and chest_dialog.visible:
		chest_dialog.hide()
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
	if is_instance_valid(campaign_map):
		campaign_map.set_compact(_compact)
	if is_instance_valid(chest_dialog):
		chest_dialog.set_compact(_compact)
	if is_instance_valid(arena):
		arena.set_compact(_compact)
	if is_instance_valid(result_panel) and result_panel.has_method("set_compact"):
		result_panel.call("set_compact", _compact)
	_configure_surrender_dialog()
