class_name BattleArena
extends VBoxContainer

signal battle_finished(won: bool, reward: int)
signal battle_surrendered
signal wait_tick

const HP_PLATE_SCENE: PackedScene = preload("res://ui/battle/hp_plate.tscn")
const SKILL_BUTTON_SCENE: PackedScene = preload("res://ui/battle/skill_button.tscn")
const BATTLE_LOG_SCENE: PackedScene = preload("res://ui/battle/battle_log.tscn")
const TURN_INDICATOR_SCENE: PackedScene = preload("res://ui/battle/turn_indicator.tscn")

const DEFAULT_WIN_HEIGHT: float = 820.0
const FAST_FORWARD_MULT: float = 2.5
const MAX_SKILL_SLOTS: int = 4

var fx: FXManager
var pl_team: Array = []
var en_team: Array = []
var pi: int = 0
var ei: int = 0
var busy: bool = false
var over: bool = false
var is_practice: bool = false
var trial_index: int = -1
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
var _presenter: BattlePresenter = null
var _platform_2d: Platform2D
var _skill_buttons: Array[SkillButton] = []
var _skip_lbl: Label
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
	if _paused or not _wait_active:
		return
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


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		restore_battle_speed()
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
	add_theme_constant_override("separation", 3 if _compact else 6)
	if is_instance_valid(moves_box):
		moves_box.columns = 4 if _compact else 2
		moves_box.add_theme_constant_override("h_separation", 6 if _compact else UiTokens.SP_1)
		moves_box.add_theme_constant_override("v_separation", 6 if _compact else UiTokens.SP_1)
	if is_instance_valid(ult_btn):
		ult_btn.set_compact(_compact)
	if is_instance_valid(pl_plate):
		pl_plate.set_compact(_compact)
	if is_instance_valid(en_plate):
		en_plate.set_compact(_compact)
	if is_instance_valid(turn_indicator):
		turn_indicator.set_compact(_compact)
	for btn: SkillButton in _skill_buttons:
		btn.set_compact(_compact)
	_update_stage_height()
	_refresh_moves()
	call_deferred("_layout_plates")


func is_active() -> bool:
	return (
		not over and not _aborted and not _celebrating
		and not pl_team.is_empty() and not en_team.is_empty()
	)


func surrender() -> void:
	var was_over: bool = over
	_celebrating = false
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
	_aborted = true
	_celebrating = false
	_clear_fx_transient()
	if _paused:
		_paused = false
		process_mode = Node.PROCESS_MODE_INHERIT
		if is_instance_valid(fx):
			fx.set_battle_paused(false)
	restore_battle_speed()
	_finish_wait()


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


func start_battle(
	player_units: Array, enemy_units: Array, practice: bool = false, p_trial_index: int = -1
) -> void:
	_rng.randomize()
	trial_index = p_trial_index
	last_result = {}
	_aborted = false
	_celebrating = false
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
	restore_battle_speed()
	_end_cutscene_state()
	_clear_disp_hp()
	if is_instance_valid(battle_log):
		battle_log.clear_log()
	if pl_team.is_empty() or en_team.is_empty():
		over = true
		if is_instance_valid(turn_indicator):
			turn_indicator.visible = false
		return
	BattleRules.apply_oath_locks(pl_team[pi], en_team[ei])
	_sync_visuals_to_state()
	_refresh_stage()
	_set_turn_state("player", true)
	var pl_name: String = GameData.display_name(pl_team[pi]["p"])
	_push_log("Бой начался! Вперёд, %s!" % pl_name, "normal", true)
	_refresh_moves()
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
	Engine.time_scale = float(Settings.battle_speed) * (FAST_FORWARD_MULT if _fast_forward else 1.0)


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
	stage_host = Control.new()
	stage_host.name = "BattleStageHost"
	stage_host.custom_minimum_size = Vector2(0.0, BattleHudLayout.STAGE_HEIGHT_MIN)
	stage_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_host.clip_contents = true
	stage_host.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(stage_host)

	stage = Control.new()
	stage.name = "BattleStage"
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.resized.connect(_on_stage_resized)
	stage.gui_input.connect(_on_stage_gui_input)
	stage_host.add_child(stage)
	if is_instance_valid(fx):
		fx.set_shake_target(stage)

	en_plate = HP_PLATE_SCENE.instantiate() as HpPlate
	en_plate.name = "EnemyHpPlate"
	en_plate.configure(true)
	stage.add_child(en_plate)
	en_hp_lbl = en_plate.name_lbl
	en_bar = en_plate.hp_bar
	en_energy_bar = en_plate.energy_gauge.bar if en_plate.energy_gauge != null else null

	pl_plate = HP_PLATE_SCENE.instantiate() as HpPlate
	pl_plate.name = "PlayerHpPlate"
	pl_plate.configure(false)
	stage.add_child(pl_plate)
	pl_hp_lbl = pl_plate.name_lbl
	pl_bar = pl_plate.hp_bar

	turn_indicator = TURN_INDICATOR_SCENE.instantiate() as TurnIndicator
	turn_indicator.set_anchors_preset(Control.PRESET_CENTER_TOP)
	turn_indicator.grow_horizontal = Control.GROW_DIRECTION_BOTH
	turn_indicator.offset_top = 8.0
	stage.add_child(turn_indicator)

	_skip_lbl = Label.new()
	_skip_lbl.theme_type_variation = &"OutlinedLabel"
	_skip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip_lbl.offset_right = -14.0
	_skip_lbl.offset_bottom = -10.0
	_skip_lbl.visible = false
	stage.add_child(_skip_lbl)

	_rebuild_visuals(true)

	battle_log = BATTLE_LOG_SCENE.instantiate() as BattleLog
	add_child(battle_log)
	battle_log.push_line("Выбери навык, чтобы начать ход.", "normal", true)

	var actions_row := HBoxContainer.new()
	actions_row.name = "ActionsRow"
	actions_row.add_theme_constant_override("separation", UiTokens.SP_1)
	add_child(actions_row)

	moves_box = GridContainer.new()
	moves_box.name = "MovesGrid"
	moves_box.columns = 4 if _compact else 2
	moves_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	moves_box.add_theme_constant_override("h_separation", 6 if _compact else UiTokens.SP_1)
	moves_box.add_theme_constant_override("v_separation", 6 if _compact else UiTokens.SP_1)
	actions_row.add_child(moves_box)

	_skill_buttons.clear()
	for i in range(MAX_SKILL_SLOTS):
		var btn: SkillButton = SKILL_BUTTON_SCENE.instantiate() as SkillButton
		btn.name = "SkillBtn_%d" % i
		btn.pressed.connect(_on_player_skill.bind(i))
		moves_box.add_child(btn)
		btn.set_compact(_compact)
		btn.visible = false
		_skill_buttons.append(btn)

	ult_btn = UltButton.new()
	ult_btn.visible = false
	ult_btn.pressed.connect(_on_player_skill.bind(BattleRules.ULT_ACTION))
	actions_row.add_child(ult_btn)
	ult_btn.set_compact(_compact)


func _on_safe_margins_changed(_margins: Vector4i) -> void:
	_update_stage_height()
	call_deferred("_layout_plates")


func _update_stage_height() -> void:
	if not is_instance_valid(stage_host):
		return
	var vp: Viewport = get_viewport()
	var win_h: float = DEFAULT_WIN_HEIGHT
	if vp != null and vp.get_visible_rect().size.y > 0.0:
		win_h = vp.get_visible_rect().size.y
	var safe_v: float = float(UiWindow.safe_margins.y + UiWindow.safe_margins.w)
	var avail_h: float = maxf(240.0, win_h - safe_v)
	var budget: Dictionary = BattleHudLayout.compute_stage_budget(avail_h, _compact)
	if is_instance_valid(battle_log):
		battle_log.set_max_lines(int(budget["log_lines"]))
	stage_host.custom_minimum_size = Vector2(0.0, float(budget["height"]))
	_on_stage_resized()


func _on_stage_resized() -> void:
	_layout_2d_rigs()
	_layout_plates()


func _on_settings_changed(key: String) -> void:
	if key == "graphics_3d" and is_instance_valid(stage):
		_rebuild_visuals(false)
	elif key == "battle_speed" and busy and not over and not _in_cutscene and not _paused:
		_apply_battle_speed()


func _rebuild_visuals(force: bool) -> void:
	var want_3d: bool = Settings.graphics_3d
	if _visuals_built and not force and want_3d == _is_3d:
		return
	if _in_cutscene:
		_cutscene_skipped = true
	if _presenter != null:
		_presenter.clear_2d_fx()
	for n in [stage_3d, _platform_2d, pl_rig, en_rig]:
		if is_instance_valid(n):
			if n.get_parent() == stage:
				stage.remove_child(n)
			n.queue_free()
	stage_3d = null
	_platform_2d = null
	pl_rig = null
	en_rig = null
	_is_3d = want_3d
	_visuals_built = true
	if _is_3d:
		stage_3d = BattleStage3D.new()
		stage_3d.set_anchors_preset(Control.PRESET_FULL_RECT)
		stage_3d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(stage_3d)
		stage.move_child(stage_3d, 0)
	else:
		_platform_2d = Platform2D.new()
		_platform_2d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.add_child(_platform_2d)
		stage.move_child(_platform_2d, 0)
		pl_rig = TubbyRig.new()
		en_rig = TubbyRig.new()
		stage.add_child(pl_rig)
		stage.add_child(en_rig)
		stage.move_child(pl_rig, 1)
		stage.move_child(en_rig, 2)
		_layout_2d_rigs()
	_sync_visuals_to_state()
	_refresh_stage()
	call_deferred("_layout_plates")


func _layout_2d_rigs() -> void:
	if not is_instance_valid(stage) or _using_3d():
		return
	var fallback_h: float = (
		stage_host.custom_minimum_size.y
		if is_instance_valid(stage_host) else BattleHudLayout.STAGE_HEIGHT_MIN
	)
	var lay: Dictionary = BattleHudLayout.compute_2d_layout(stage.size, fallback_h)
	_pl_rig_scale = float(lay["pl_scale"])
	_en_rig_scale = float(lay["en_scale"])
	if is_instance_valid(pl_rig):
		pl_rig.position = lay["pl_pos"] as Vector2
		pl_rig.rig_scale = _pl_rig_scale
		pl_rig.scale = Vector2(_pl_rig_scale * pl_rig.facing, _pl_rig_scale)
	if is_instance_valid(en_rig):
		en_rig.position = lay["en_pos"] as Vector2
		en_rig.rig_scale = _en_rig_scale
		en_rig.scale = Vector2(_en_rig_scale * en_rig.facing, _en_rig_scale)
	if is_instance_valid(_platform_2d):
		_platform_2d.set_platforms(
			lay["pl_foot"] as Vector2, lay["en_foot"] as Vector2, _pl_rig_scale, _en_rig_scale
		)
	if _presenter != null:
		_presenter.update_2d_gaze()


func _layout_plates(animate_side: String = "") -> void:
	if not is_instance_valid(stage) or not is_instance_valid(pl_plate):
		return
	if not is_instance_valid(en_plate):
		return
	var st_sz: Vector2 = stage.size
	if st_sz.x < 100.0 or st_sz.y < 100.0:
		return
	var rects: Dictionary = {
		"pl": fighter_stage_rect("pl"),
		"en": fighter_stage_rect("en"),
		"pl_res": stage_3d.overview_reserves_rect("pl") if _using_3d() else Rect2(),
		"turn": _turn_indicator_rect(st_sz),
	}
	var en_sz: Vector2 = _plate_size(en_plate)
	var en_pos: Vector2 = BattleHudLayout.place_enemy_plate(st_sz, en_sz, rects, _compact)
	en_plate.set_plate_position(en_pos, animate_side == "en", -22.0 if animate_side == "en" else 0.0)

	var pl_sz: Vector2 = _plate_size(pl_plate)
	var pl_pos: Vector2 = BattleHudLayout.place_player_plate(st_sz, pl_sz, rects, _compact)
	pl_plate.set_plate_position(pl_pos, animate_side == "pl", 22.0 if animate_side == "pl" else 0.0)


func _plate_size(plate: HpPlate) -> Vector2:
	plate.reset_size()
	return plate.get_combined_minimum_size()


func _turn_indicator_rect(st_sz: Vector2) -> Rect2:
	if not is_instance_valid(turn_indicator):
		return Rect2()
	var sz: Vector2 = turn_indicator.get_combined_minimum_size().max(turn_indicator.size)
	return Rect2(Vector2((st_sz.x - sz.x) * 0.5, turn_indicator.offset_top), sz)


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
	if pl_team.is_empty() or en_team.is_empty():
		return
	var pl_p: Dictionary = pl_team[pi]["p"]
	var en_p: Dictionary = en_team[ei]["p"]
	if is_instance_valid(pl_rig) and (force or pl_rig.data != pl_p):
		pl_rig.setup(pl_p, _pl_rig_scale, 1.0)
		pl_rig.set_expression("normal", 0.0)
	if is_instance_valid(en_rig) and (force or en_rig.data != en_p):
		en_rig.setup(en_p, _en_rig_scale, -1.0)
		en_rig.set_expression("normal", 0.0)
	if is_instance_valid(pl_rig):
		pl_rig.set_status_look(str(pl_team[pi].get("status", "")))
	if is_instance_valid(en_rig):
		en_rig.set_status_look(str(en_team[ei].get("status", "")))
	if is_instance_valid(_platform_2d):
		_platform_2d.set_elements(int(pl_p.get("e1", -1)), int(en_p.get("e1", -1)))
	if _presenter != null:
		_presenter.update_2d_gaze()


func _update_ult_button(pl: Dictionary) -> void:
	if not is_instance_valid(ult_btn):
		return
	var ult: Dictionary = pl.get("ult", {})
	ult_btn.visible = not ult.is_empty() and not over
	if ult.is_empty():
		return
	var cur: int = _shown_energy("pl")
	var mx: int = BattleRules.ENERGY_MAX
	var is_ready: bool = cur >= mx and not over
	var sup_cfg: Dictionary = GameData.SUPREME_LEGENDS.get(GameData.supreme_key(pl["p"]), {})
	var art_path: String = str(sup_cfg.get("art", pl["p"].get("art", "")))
	var ult_name: String = str(ult.get("n", "Ульта"))
	var ult_col: Color = Color(str(ult.get("col", "#f59e0b")))
	ult_btn.disabled = busy or over or not is_ready
	var energy_line: String = (
		"Энергия: %d/%d" % [cur, mx] if Platform.is_phone()
		else "Энергия: %d/%d (клавиша Q)" % [cur, mx]
	)
	ult_btn.tooltip_text = "%s\n%s\n%s" % [ult_name, str(ult.get("d", "")), energy_line]
	ult_btn.update_state(art_path, ult_name, float(cur) / float(mx), is_ready, ult_col)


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
	if not is_instance_valid(moves_box):
		return
	if over or pl_team.is_empty() or en_team.is_empty():
		for btn: SkillButton in _skill_buttons:
			btn.visible = false
		if is_instance_valid(ult_btn):
			ult_btn.visible = false
		return
	var pl: Dictionary = pl_team[pi]
	var en: Dictionary = en_team[ei]
	var skills: Array = pl["skills"]
	for i in range(_skill_buttons.size()):
		var btn: SkillButton = _skill_buttons[i]
		if i < skills.size():
			btn.visible = true
			btn.bind_skill(
				skills[i] as Dictionary,
				i,
				pl,
				en,
				{"locked": int(pl["locked"]) == i, "busy": busy}
			)
		else:
			btn.visible = false
	_update_ult_button(pl)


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
	var r: Rect2 = stage.get_global_rect()
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		return mb.pressed and r.has_point(mb.global_position)
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		return st.pressed and r.has_point(st.position)
	return false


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


func _begin_cutscene_state() -> void:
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


func _on_player_skill(idx: int) -> void:
	if _paused or busy or over or _presenter == null:
		return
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
	var events_ok: bool = await _presenter.play_events(events, turn_skills)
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


func _finish_battle(won: bool) -> void:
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
		var player_uids: Array = []
		for f: Dictionary in pl_team:
			if int(f["p"].get("uid", 0)) > 0:
				player_uids.append(int(f["p"]["uid"]))
		var en_lvls: Array = en_team.map(func(f: Dictionary) -> int: return int(f["p"].get("lvl", 1)))
		last_result = GameData.apply_battle_result(won, player_uids, en_lvls, trial_index)
		rw = int(last_result.get("custard", 0))
		var xp_g: int = int(last_result.get("xp", 0))
		lu = last_result.get("level_ups", [])
		var lvl_txt: String = "" if lu.is_empty() else " Повышение уровня!"
		if won:
			var fc: bool = bool(last_result.get("first_clear", false))
			var hdr: String = "ПОБЕДА В ИСПЫТАНИИ!" if fc else "ПОБЕДА!"
			_push_log("%s +%d пузи-крема · +%d опыта!%s" % [hdr, rw, xp_g, lvl_txt], "ult")
			if _presenter != null:
				_presenter.burst_2d_plain("pl", UiTokens.GOLD, 42, 320.0)
		else:
			_push_log("Поражение… +%d пузи-крема · +%d опыта.%s" % [rw, xp_g, lvl_txt], "ko")
	var celeb_t: float = _presenter.play_victory(winner_side, lu) if _presenter != null else 0.55
	var wait_ok: bool = await _wait(celeb_t)
	_celebrating = false
	over = true
	_clear_fx_transient()
	_refresh_stage()
	_refresh_moves()
	if wait_ok:
		battle_finished.emit(won, rw)
