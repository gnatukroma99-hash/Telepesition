class_name BattleArena
extends VBoxContainer

signal battle_finished(won: bool, reward: int)
signal battle_surrendered
signal wait_tick

const DEFAULT_WIN_HEIGHT: float = 820.0
const FAST_FORWARD_MULT: float = 2.5
const MAX_SKILL_SLOTS: int = 4
const AUTO_TURN_DELAY: float = 0.35
const AUTO_OVERRIDE_DELAY: float = 0.06
const SPEED_HINT_DURATION: float = 2.4

var fx: FXManager
var pl_team: Array = []
var en_team: Array = []
var pi: int = 0
var ei: int = 0
var busy: bool = false
var over: bool = false
var is_practice: bool = false
var stage_index: int = -1
var last_result: Dictionary = {}

var stage_host: Control
var stage: Control
var stage_3d: BattleStage3D
var pl_rig: TubbyRig
var en_rig: TubbyRig
var pl_plate: HpPlate
var en_plate: HpPlate
var battle_log: BattleLog
var turn_indicator: TurnIndicator
var hud_controls: Control
var auto_btn: BattleHudBtn
var speed_btn: BattleHudBtn
var pl_hp_lbl: Label
var en_hp_lbl: Label
var pl_bar: ProgressBar
var en_bar: ProgressBar
var en_energy_bar: ProgressBar
var ult_btn: UltButton
var moves_box: GridContainer

var log_lbl: Label:
	get:
		return battle_log.newest_label() if is_instance_valid(battle_log) else null

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _tally: BattleTally = null
var _presenter: BattlePresenter = null
var _quips: BattleQuips = null
var _platform_2d: Platform2D
var _skill_buttons: Array[SkillButton] = []
var _skip_lbl: Label
var _speed_hint_lbl: Label
var _speed_hint_rem: float = 0.0
var _practice_auto: bool = false
var _auto_timer: float = -1.0
var _queued_override: int = -1
var _is_3d: bool = true
var _visuals_built: bool = false
var _presenting: bool = false
var _compact: bool = false
var _speed_applied: bool = false
var _fast_forward: bool = false
var _disp_hp: Dictionary = {}
var _disp_energy: Dictionary = {}
var _in_cutscene: bool = false
var _cutscene_skipped: bool = false
var _cutscene_seen_active: bool = false
var _aborted: bool = false
var _celebrating: bool = false
var _paused: bool = false
var _paused_had_speed: bool = false
var _owns_battle_music: bool = false
var _wait_active: bool = false
var _wait_skippable_mode: bool = false
var _wait_rem: float = 0.0
var _pl_rig_scale: float = 1.05
var _en_rig_scale: float = 0.90


func _ready() -> void:
	_presenter = BattlePresenter.new(self)
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	if not UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.connect(_on_safe_margins_changed)
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_stage_height):
		vp.size_changed.connect(_update_stage_height)
	_update_stage_height()


func _process(delta: float) -> void:
	if _speed_hint_rem > 0.0:
		_speed_hint_rem -= minf(delta, 0.05)
		if _speed_hint_rem <= 0.0 and is_instance_valid(_speed_hint_lbl):
			_speed_hint_lbl.visible = false
	if _paused:
		return
	if _wait_active:
		if not _alive_in_tree():
			_finish_wait()
			return
		if _wait_skippable_mode:
			if _cutscene_skipped:
				_finish_wait()
				return
			if _using_3d():
				if stage_3d.cutscene_active():
					_cutscene_seen_active = true
				elif _cutscene_seen_active:
					_cutscene_skipped = true
					_finish_wait()
					return
		var dt: float = minf(delta, 0.05 * maxf(1.0, Engine.time_scale))
		_wait_rem -= dt
		if _wait_rem <= 0.0:
			_finish_wait()
		return
	if _auto_timer >= 0.0 and _can_auto_act():
		_auto_timer -= minf(delta, 0.05)
		if _auto_timer <= 0.0:
			_auto_timer = -1.0
			_run_auto_turn()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		if _presenter != null:
			_presenter.clear_quips()
		restore_battle_speed()
		_end_battle_music()
	elif what in [NOTIFICATION_EXIT_TREE, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_PREDELETE]:
		restore_battle_speed()


func _exit_tree() -> void:
	abort_battle()
	if is_instance_valid(fx):
		fx.set_shake_target(null)
	_end_cutscene_state()
	_clear_disp_hp()
	_presenter = null
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)
	if UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.disconnect(_on_safe_margins_changed)
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_update_stage_height):
		vp.size_changed.disconnect(_update_stage_height)


func _input(event: InputEvent) -> void:
	if _paused or not is_visible_in_tree():
		return
	if _in_cutscene:
		if _is_key_action(event, &"battle_fast", KEY_SPACE) or _is_stage_tap(event):
			_request_cutscene_skip()
			get_viewport().set_input_as_handled()
		return
	if busy and not over:
		if _is_key_action(event, &"battle_fast", KEY_SPACE) or _is_stage_tap(event):
			_trigger_fast_forward()
			get_viewport().set_input_as_handled()
		return
	if busy or over or pl_team.is_empty():
		return
	if _is_key_action(event, &"battle_ult", KEY_Q) and BattleRules.ult_ready(pl_team[pi]):
		_on_player_skill(BattleRules.ULT_ACTION)
		get_viewport().set_input_as_handled()
		return
	var pl: Dictionary = pl_team[pi]
	for i in range(mini(MAX_SKILL_SLOTS, (pl["skills"] as Array).size())):
		if event.is_action_pressed("battle_skill_%d" % (i + 1)):
			if int(pl["locked"]) != i:
				_on_player_skill(i)
				get_viewport().set_input_as_handled()
			return


func init_arena(p_fx: FXManager) -> void:
	fx = p_fx
	if _presenter == null:
		_presenter = BattlePresenter.new(self)
	add_theme_constant_override("separation", 6)
	_build_ui()
	_update_stage_height()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	BattleArenaView.apply_compact(self)


func is_active() -> bool:
	return (
		not over and not _aborted and not _celebrating
		and not pl_team.is_empty() and not en_team.is_empty()
	)


func surrender() -> void:
	var was_over: bool = over
	_celebrating = false
	_auto_timer = -1.0
	_queued_override = -1
	over = true
	busy = false
	last_result = {}
	if _using_3d() and stage_3d.cutscene_active():
		stage_3d.skip_cutscene()
	abort_battle()
	_end_cutscene_state()
	_clear_disp_hp()
	if is_instance_valid(turn_indicator):
		turn_indicator.visible = false
	_refresh_moves()
	if not was_over:
		battle_surrendered.emit()


func is_paused() -> bool:
	return _paused


func set_app_paused(paused: bool) -> void:
	if paused:
		if _paused or over or _aborted:
			return
		if _presenter != null:
			_presenter.clear_quips()
		if _using_3d():
			if stage_3d._choreo != null:
				stage_3d._choreo.end_hitstop()
			if stage_3d._cutscene != null:
				stage_3d._cutscene._restore_slowmo()
		_paused_had_speed = _speed_applied
		_paused = true
		if _speed_applied:
			Engine.time_scale = 1.0
		process_mode = Node.PROCESS_MODE_DISABLED
		if is_instance_valid(fx):
			fx.set_battle_paused(true)
	else:
		if not _paused:
			return
		_paused = false
		process_mode = Node.PROCESS_MODE_INHERIT
		if is_instance_valid(fx):
			fx.set_battle_paused(false)
		if _paused_had_speed and busy and not over and not _aborted:
			_apply_battle_speed()
		_paused_had_speed = false


func restore_battle_speed() -> void:
	_fast_forward = false
	_paused_had_speed = false
	if _speed_applied:
		_speed_applied = false
		Engine.time_scale = 1.0
	if is_instance_valid(_skip_lbl) and not _in_cutscene:
		_skip_lbl.visible = false


func abort_battle() -> void:
	_end_battle_music()
	_aborted = true
	_celebrating = false
	_auto_timer = -1.0
	_queued_override = -1
	_clear_fx_transient()
	if _paused:
		_paused = false
		process_mode = Node.PROCESS_MODE_INHERIT
		if is_instance_valid(fx):
			fx.set_battle_paused(false)
	restore_battle_speed()
	_finish_wait()


func _end_battle_music() -> void:
	if _owns_battle_music:
		_owns_battle_music = false
		Sfx.play_music("home")


func is_fast_forwarded() -> bool:
	return _fast_forward


func fighter_stage_rect(side: String) -> Rect2:
	if _using_3d():
		return stage_3d.overview_fighter_rect(side)
	var rig: TubbyRig = _rig(side)
	if not is_instance_valid(rig):
		return Rect2()
	var sc: float = _pl_rig_scale if side == "pl" else _en_rig_scale
	return BattleHudLayout.fighter_2d_rect(rig.position, sc)


func is_auto_enabled() -> bool:
	return _practice_auto if is_practice else GameData.afk.auto_battle


func toggle_auto() -> void:
	if is_practice:
		_practice_auto = not _practice_auto
	else:
		GameData.afk.auto_battle = not GameData.afk.auto_battle
		GameData.save_game()
	if not is_auto_enabled():
		_auto_timer = -1.0
		_queued_override = -1
	else:
		_schedule_auto_turn()
	BattleArenaView.refresh_hud_controls(self)
	_refresh_moves()


func effective_battle_speed() -> int:
	var spd: int = Settings.battle_speed
	if spd >= 3 and not CampaignRules.speed_unlocked(3, GameData.campaign_cleared()):
		return 2
	return clampi(spd, 1, 3)


func cycle_battle_speed() -> void:
	var cur: int = effective_battle_speed()
	var x3_open: bool = CampaignRules.speed_unlocked(3, GameData.campaign_cleared())
	var nxt: int = 1
	if cur == 1:
		nxt = 2
	elif cur == 2 and x3_open:
		nxt = 3
	elif cur == 2:
		nxt = 1
		_show_speed_lock_hint()
	Settings.set_battle_speed(nxt)
	BattleArenaView.refresh_hud_controls(self)


func start_battle(
	player_units: Array, enemy_units: Array, practice: bool = false, p_stage_index: int = -1
) -> void:
	_rng.randomize()
	_quips = BattleQuips.new()
	_quips.begin(Time.get_ticks_usec())
	if _presenter != null:
		_presenter.prepare_quips()
	stage_index = p_stage_index
	last_result = {}
	_aborted = false
	_celebrating = false
	_practice_auto = false
	_auto_timer = -1.0
	_queued_override = -1
	pl_team.clear()
	en_team.clear()
	for u in player_units:
		pl_team.append(_make_unit(u, practice))
	for u in enemy_units:
		en_team.append(_make_unit(u, practice))
	pi = 0
	ei = 0
	busy = false
	over = false
	is_practice = practice
	_tally = null if practice else BattleTally.new()
	if _tally != null:
		_tally.begin(pl_team.size(), en_team.size())
	restore_battle_speed()
	_end_cutscene_state()
	_clear_disp_hp()
	if is_instance_valid(battle_log):
		battle_log.clear_log()
	if pl_team.is_empty() or en_team.is_empty():
		over = true
		_end_battle_music()
		if is_instance_valid(turn_indicator):
			turn_indicator.visible = false
		return
	_owns_battle_music = true
	Sfx.play_music("battle")
	BattleRules.apply_oath_locks(pl_team[pi], en_team[ei])
	_sync_visuals_to_state()
	_refresh_stage()
	BattleArenaView.refresh_hud_controls(self)
	_set_turn_state("player", true)
	var pl_name: String = GameData.display_name(pl_team[pi]["p"])
	var stage_tag: String = (
		"Этап %s · " % CampaignRules.label(stage_index)
		if (not practice and stage_index >= 0) else ""
	)
	_push_log("%sБой начался! Вперёд, %s!" % [stage_tag, pl_name], "normal", true)
	_refresh_moves()
	_schedule_auto_turn()
	call_deferred("_layout_plates")


func _finish_wait() -> void:
	var was_waiting: bool = _wait_active
	_wait_active = false
	_wait_skippable_mode = false
	_wait_rem = 0.0
	if was_waiting:
		wait_tick.emit()


func _apply_battle_speed() -> void:
	_speed_applied = true
	Engine.time_scale = (
		float(effective_battle_speed()) * (FAST_FORWARD_MULT if _fast_forward else 1.0)
	)


func _trigger_fast_forward() -> void:
	if not busy or over or _in_cutscene or _fast_forward:
		return
	_fast_forward = true
	_apply_battle_speed()
	if is_instance_valid(_skip_lbl):
		_skip_lbl.text = "Ускорение ×2.5"
		_skip_lbl.visible = true


func _is_key_action(event: InputEvent, action: StringName, fallback_key: Key) -> bool:
	if event.is_action_pressed(action):
		return true
	if event is InputEventKey:
		var ke: InputEventKey = event
		return ke.pressed and not ke.echo and ke.keycode == fallback_key
	return false


func _make_unit(u: Dictionary, practice: bool) -> Dictionary:
	var f: Dictionary = BattleRules.make_fighter(u, practice)
	if practice and not (f.get("ult", {}) as Dictionary).is_empty():
		f["energy"] = BattleRules.ENERGY_MAX
	return f


func _build_ui() -> void:
	BattleArenaView.build_ui(self)


func _on_safe_margins_changed(_margins: Vector4i) -> void:
	_update_stage_height()
	call_deferred("_layout_plates")


func _update_stage_height() -> void:
	BattleArenaView.update_stage_height(self)


func _on_stage_resized() -> void:
	_layout_2d_rigs()
	_layout_plates()


func _on_settings_changed(key: String) -> void:
	if key == "graphics_3d" and is_instance_valid(stage):
		_rebuild_visuals(false)
	elif key == "battle_speed":
		BattleArenaView.refresh_hud_controls(self)
		if busy and not over and not _in_cutscene and not _paused:
			_apply_battle_speed()


func _rebuild_visuals(force: bool) -> void:
	BattleArenaView.rebuild_visuals(self, force)


func _layout_2d_rigs() -> void:
	BattleArenaView.layout_2d_rigs(self)


func _layout_plates(animate_side: String = "") -> void:
	BattleArenaView.layout_plates(self, animate_side)


func _sync_visuals_to_state() -> void:
	if pl_team.is_empty() or en_team.is_empty():
		return
	if _using_3d():
		var pl_u: Array = pl_team.map(func(f: Dictionary) -> Dictionary: return f["p"])
		var en_u: Array = en_team.map(func(f: Dictionary) -> Dictionary: return f["p"])
		stage_3d.setup_battle(pl_u, en_u, pi, ei)
		if over or _celebrating:
			stage_3d.play_victory("pl" if int(en_team[ei]["hp"]) <= 0 else "en")
		return
	_apply_2d_rigs(true)
	if is_instance_valid(pl_rig) and _shown_hp("pl") <= 0:
		pl_rig.set_expression("ko", 99.0)
	if is_instance_valid(en_rig) and _shown_hp("en") <= 0:
		en_rig.set_expression("ko", 99.0)


func _clear_disp_hp() -> void:
	_presenting = false
	_disp_hp.clear()
	_disp_energy.clear()


func _shown_hp(side: String) -> int:
	return int(_disp_hp[side]) if (_presenting and _disp_hp.has(side)) else int(_fighter(side)["hp"])


func _add_disp_hp(side: String, delta: int) -> void:
	if _presenting and _disp_hp.has(side):
		_disp_hp[side] = clampi(int(_disp_hp[side]) + delta, 0, int(_fighter(side)["max"]))


func _set_disp_hp_revive(side: String) -> void:
	if _presenting and _disp_hp.has(side):
		_disp_hp[side] = mini(1, int(_fighter(side)["max"]))


func _shown_energy(side: String) -> int:
	var f: Dictionary = _fighter(side)
	if (f.get("ult", {}) as Dictionary).is_empty():
		return 0
	if _presenting and _disp_energy.has(side):
		return int(_disp_energy[side])
	return int(f.get("energy", 0))


func _set_disp_energy(side: String, val: int) -> void:
	if not _presenting or not _disp_energy.has(side):
		return
	var has_ult: bool = not (_fighter(side).get("ult", {}) as Dictionary).is_empty()
	_disp_energy[side] = clampi(val, 0, BattleRules.ENERGY_MAX) if has_ult else 0


func _add_disp_energy(side: String, delta: int) -> void:
	if _presenting and _disp_energy.has(side):
		_set_disp_energy(side, int(_disp_energy[side]) + delta)


func _using_3d() -> bool:
	return _is_3d and is_instance_valid(stage_3d)


func _fighter(side: String) -> Dictionary:
	return pl_team[pi] if side == "pl" else en_team[ei]


func _rig(side: String) -> TubbyRig:
	return pl_rig if side == "pl" else en_rig


func _anchor_pos(side: String, anchor: String = "head") -> Vector2:
	if _using_3d():
		return stage_3d.screen_point(side, anchor)
	if is_instance_valid(_rig(side)):
		return _rig(side).global_position
	return stage.global_position + stage.size * 0.5 if is_instance_valid(stage) else Vector2.ZERO


func _alive_in_tree() -> bool:
	return not _aborted and is_inside_tree() and not is_queued_for_deletion()


func _stage_recover_time() -> float:
	return stage_3d.impact_recover_time() if _using_3d() else 0.15


func _clear_fx_transient() -> void:
	if _presenter != null:
		_presenter.clear_2d_fx()
	if is_instance_valid(fx):
		fx.clear_cutins()
		fx.clear_particles()


func _push_log(text: String, kind: String = "", instant: bool = false) -> void:
	if is_instance_valid(battle_log):
		battle_log.push_line(text, kind, instant)


func _set_turn_state(side: String, pulsing: bool) -> void:
	if not is_instance_valid(turn_indicator):
		return
	if over or _celebrating or _in_cutscene or pl_team.is_empty():
		turn_indicator.visible = false
		return
	var changed: bool = not turn_indicator.visible or turn_indicator.current_side != side
	turn_indicator.visible = true
	turn_indicator.set_turn(side, pulsing)
	if changed:
		call_deferred("_layout_plates")


func _apply_2d_rigs(force: bool = false) -> void:
	BattleArenaView.apply_2d_rigs(self, force)


func _update_ult_button(pl: Dictionary) -> void:
	BattleArenaView.update_ult_button(self, pl)


func _refresh_stage() -> void:
	if pl_team.is_empty() or en_team.is_empty():
		return
	var pl: Dictionary = pl_team[pi]
	var en: Dictionary = en_team[ei]
	if _using_3d():
		stage_3d.set_status_visual("pl", str(pl.get("status", "")))
		stage_3d.set_status_visual("en", str(en.get("status", "")))
	else:
		_apply_2d_rigs()
	var prev_en_h: float = en_plate.size.y if is_instance_valid(en_plate) else 0.0
	var prev_pl_h: float = pl_plate.size.y if is_instance_valid(pl_plate) else 0.0
	if is_instance_valid(pl_plate):
		pl_plate.update_fighter(pl, _shown_hp("pl"), pl_team, pi)
	if is_instance_valid(en_plate):
		en_plate.update_fighter(en, _shown_hp("en"), en_team, ei, _shown_energy("en"))
	if (
		(is_instance_valid(en_plate) and absf(en_plate.size.y - prev_en_h) > 1.0)
		or (is_instance_valid(pl_plate) and absf(pl_plate.size.y - prev_pl_h) > 1.0)
	):
		call_deferred("_layout_plates")
	_update_ult_button(pl)


func _refresh_moves() -> void:
	BattleArenaView.refresh_moves(self)


func _wait(sec: float) -> bool:
	if not _alive_in_tree():
		return false
	if sec > 0.0:
		_wait_rem = sec
		_wait_active = true
		_wait_skippable_mode = false
		await wait_tick
	return _alive_in_tree()


func _wait_skippable(sec: float) -> bool:
	if not _alive_in_tree():
		return false
	if _cutscene_skipped or sec <= 0.0:
		return true
	if _using_3d() and stage_3d.cutscene_active():
		_cutscene_seen_active = true
	_wait_rem = sec
	_wait_active = true
	_wait_skippable_mode = true
	await wait_tick
	return _alive_in_tree()


func _is_stage_tap(event: InputEvent) -> bool:
	if not is_instance_valid(stage):
		return false
	var pressed: bool = false
	var pos: Vector2 = Vector2.ZERO
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		pressed = mb.pressed
		pos = mb.global_position
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		pressed = st.pressed
		pos = st.position
	if not pressed or not stage.get_global_rect().has_point(pos):
		return false
	var on_hud: bool = (
		is_instance_valid(hud_controls) and hud_controls.visible
		and hud_controls.get_global_rect().has_point(pos)
	)
	return not on_hud


func _on_stage_gui_input(event: InputEvent) -> void:
	if _paused:
		return
	var mb_p: bool = event is InputEventMouseButton and (event as InputEventMouseButton).pressed
	var st_p: bool = event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	if not mb_p and not st_p:
		return
	if _in_cutscene:
		_request_cutscene_skip()
	elif busy and not over:
		_trigger_fast_forward()
	else:
		return
	if is_instance_valid(stage):
		stage.accept_event()


func _request_cutscene_skip() -> void:
	if not _in_cutscene or _cutscene_skipped:
		return
	_cutscene_skipped = true
	if _using_3d():
		stage_3d.skip_cutscene()
	if _wait_active and _wait_skippable_mode:
		_finish_wait()


func _set_hud_cutscene_hidden(hidden: bool) -> void:
	if is_instance_valid(pl_plate):
		pl_plate.visible = not hidden
	if is_instance_valid(en_plate):
		en_plate.visible = not hidden
	if is_instance_valid(turn_indicator):
		turn_indicator.visible = not hidden and not over and not pl_team.is_empty()
	if is_instance_valid(hud_controls):
		hud_controls.visible = not hidden and not over
	if hidden and is_instance_valid(_speed_hint_lbl):
		_speed_hint_lbl.visible = false


func _begin_cutscene_state() -> void:
	if _presenter != null:
		_presenter.clear_quips()
	_in_cutscene = true
	_cutscene_skipped = false
	_cutscene_seen_active = false
	_set_hud_cutscene_hidden(true)
	if is_instance_valid(_skip_lbl):
		_skip_lbl.text = (
			"Нажми на экран, чтобы пропустить" if Platform.is_phone()
			else "Нажми на сцену или Пробел, чтобы пропустить"
		)
		_skip_lbl.visible = true


func _end_cutscene_state() -> void:
	_in_cutscene = false
	_cutscene_skipped = false
	_cutscene_seen_active = false
	_set_hud_cutscene_hidden(false)
	if is_instance_valid(_skip_lbl):
		if _fast_forward and busy and not over:
			_skip_lbl.text = "Ускорение ×2.5"
			_skip_lbl.visible = true
		else:
			_skip_lbl.visible = false


func _can_auto_act() -> bool:
	return (
		not _paused and not busy and not over and not _celebrating
		and not _in_cutscene and not _aborted and is_auto_enabled()
		and not pl_team.is_empty() and not en_team.is_empty()
	)


func _schedule_auto_turn() -> void:
	if not _can_auto_act():
		_auto_timer = -1.0
		return
	var pl: Dictionary = pl_team[pi]
	if _queued_override >= 0 and not _is_valid_player_action(pl, _queued_override):
		_queued_override = -1
	if _queued_override >= 0:
		_auto_timer = AUTO_OVERRIDE_DELAY
	else:
		_auto_timer = AUTO_TURN_DELAY / float(effective_battle_speed())


func _run_auto_turn() -> void:
	if not _can_auto_act():
		return
	var pl: Dictionary = pl_team[pi]
	var en: Dictionary = en_team[ei]
	var idx: int = -1
	if _queued_override >= 0 and _is_valid_player_action(pl, _queued_override):
		idx = _queued_override
		_queued_override = -1
	else:
		_queued_override = -1
		idx = BattleRules.choose_ai_skill(pl, en, _rng)
	_on_player_skill(idx)


func _is_valid_player_action(pl: Dictionary, idx: int) -> bool:
	if idx == BattleRules.ULT_ACTION:
		return BattleRules.ult_ready(pl)
	var skills: Array = pl.get("skills", [])
	return idx >= 0 and idx < skills.size() and int(pl.get("locked", -1)) != idx


func _show_speed_lock_hint() -> void:
	_speed_hint_rem = SPEED_HINT_DURATION
	if is_instance_valid(_speed_hint_lbl):
		_speed_hint_lbl.text = "×3 откроется после главы 2"
		_speed_hint_lbl.visible = not _in_cutscene and not over


func _on_player_skill(idx: int) -> void:
	if _paused or over or _presenter == null or pl_team.is_empty() or en_team.is_empty():
		return
	if busy:
		if is_auto_enabled() and not _in_cutscene and not _celebrating:
			if _is_valid_player_action(pl_team[pi], idx):
				_queued_override = idx
				_refresh_moves()
		return
	_auto_timer = -1.0
	_queued_override = -1
	busy = true
	_fast_forward = false
	_apply_battle_speed()
	_set_turn_state("player", false)
	_refresh_moves()
	var pl: Dictionary = pl_team[pi]
	var en: Dictionary = en_team[ei]
	var e_idx: int = BattleRules.choose_ai_skill(en, pl, _rng)
	var turn_skills: Dictionary = {
		"pl": BattleRules.action_skill(pl, idx),
		"en": BattleRules.action_skill(en, e_idx),
	}
	_disp_hp = {"pl": int(pl["hp"]), "en": int(en["hp"])}
	_disp_energy = {"pl": int(pl.get("energy", 0)), "en": int(en.get("energy", 0))}
	_presenting = true
	var events: Array = BattleRules.resolve_turn(pl, en, idx, e_idx, _rng)
	var quip: Dictionary = _quips.next_turn(events)
	if _tally != null:
		_tally.note_turn(events, int(en["hp"]))
	var events_ok: bool = await _presenter.play_events(events, turn_skills, quip)
	_end_cutscene_state()
	_clear_disp_hp()
	if not events_ok:
		restore_battle_speed()
		return
	_refresh_stage()
	if not await _presenter.play_kos():
		restore_battle_speed()
		return
	var f_res: Dictionary = BattleRules.check_faints(pl_team, en_team, pi, ei)
	pi = int(f_res["pi"])
	ei = int(f_res["ei"])
	if not await _presenter.play_swaps(f_res["events"]):
		restore_battle_speed()
		return
	restore_battle_speed()
	if bool(f_res["over"]):
		var won: bool = bool(f_res["won"])
		_celebrating = true
		_set_turn_state("player", false)
		_refresh_stage()
		_refresh_moves()
		await _finish_battle(won)
		return
	BattleRules.apply_oath_locks(pl_team[pi], en_team[ei])
	busy = false
	_set_turn_state("player", true)
	_refresh_stage()
	_refresh_moves()
	_schedule_auto_turn()


func _finish_battle(won: bool) -> void:
	if _presenter != null:
		_presenter.clear_quips()
	_auto_timer = -1.0
	_queued_override = -1
	restore_battle_speed()
	var winner_side: String = "pl" if won else "en"
	var rw: int = 0
	var lu: Array = []
	if is_practice:
		last_result = {}
		var p_txt: String = (
			"ПОБЕДА в тест-бое! (без награды)" if won else "Поражение в тест-бое (без награды)."
		)
		_push_log(p_txt, "ult" if won else "ko")
		if won and _presenter != null:
			_presenter.burst_2d_plain("pl", UiTokens.GOLD, 42, 320.0)
	else:
		var summary: Dictionary = _tally.summary(won, pl_team) if _tally != null else {}
		last_result = GameData.apply_stage_result(won, summary)
		var reward_map: Dictionary = last_result.get("reward", {})
		rw = int(reward_map.get("custard", 0))
		var st_lbl: String = str(last_result.get("label", ""))
		if won:
			var hdr: String = (
				"ПОБЕДА! Этап %s пройден!" % st_lbl if st_lbl != "" else "ПОБЕДА!"
			)
			_push_log(hdr, "ult")
			if _presenter != null:
				_presenter.burst_2d_plain("pl", UiTokens.GOLD, 42, 320.0)
		else:
			_push_log("Поражение… Улучши питомцев или поменяй команду.", "ko")
	var celeb_t: float = _presenter.play_victory(winner_side, lu) if _presenter != null else 0.55
	var wait_ok: bool = await _wait(celeb_t)
	_celebrating = false
	over = true
	if is_instance_valid(hud_controls):
		hud_controls.visible = false
	if is_instance_valid(_speed_hint_lbl):
		_speed_hint_lbl.visible = false
	_clear_fx_transient()
	_refresh_stage()
	_refresh_moves()
	if wait_ok:
		_end_battle_music()
		battle_finished.emit(won, rw)
