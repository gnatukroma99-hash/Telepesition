class_name BattleArena
extends VBoxContainer

signal battle_finished(won: bool, reward: int)
signal battle_surrendered
signal wait_tick

const HP_PLATE_SCENE: PackedScene = preload("res://ui/battle/hp_plate.tscn")
const SKILL_BUTTON_SCENE: PackedScene = preload("res://ui/battle/skill_button.tscn")
const BATTLE_LOG_SCENE: PackedScene = preload("res://ui/battle/battle_log.tscn")
const TURN_INDICATOR_SCENE: PackedScene = preload("res://ui/battle/turn_indicator.tscn")

const MEGA_COLORS: Dictionary = {
	"m_immortal": "#9333ea", "m_summon": "#3b82f6", "m_oath": "#f59e0b",
	"m_eclipse": "#7c3aed", "m_mirror": "#00e5ff", "m_time": "#22d3ee",
}
const STAGE_HEIGHT_RATIO: float = 0.55
const STAGE_HEIGHT_MIN: float = 340.0
const STAGE_HEIGHT_MAX: float = 540.0
const STAGE_COMPACT_MIN: float = 210.0
const STAGE_COMPACT_MAX: float = 290.0
const STAGE_COMPACT_CHROME: float = 296.0
const STAGE_PC_CHROME_3: float = 384.0
const STAGE_PC_CHROME_4: float = 408.0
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
var _wait_timer: SceneTreeTimer = null
var _pl_rig_scale: float = 1.05
var _en_rig_scale: float = 0.90


func _ready() -> void:
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_stage_height):
		vp.size_changed.connect(_update_stage_height)
	_update_stage_height()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		restore_battle_speed()
	elif what in [NOTIFICATION_EXIT_TREE, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_PREDELETE]:
		restore_battle_speed()


func _exit_tree() -> void:
	abort_battle()
	_end_cutscene_state()
	_clear_disp_hp()
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_update_stage_height):
		vp.size_changed.disconnect(_update_stage_height)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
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
	add_theme_constant_override("separation", 6)
	_build_ui()
	_update_stage_height()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	add_theme_constant_override("separation", 4 if _compact else 6)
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
	return not over and not _aborted and not pl_team.is_empty() and not en_team.is_empty()


func surrender() -> void:
	var was_over: bool = over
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


func restore_battle_speed() -> void:
	_fast_forward = false
	if _speed_applied:
		_speed_applied = false
		Engine.time_scale = 1.0
	if is_instance_valid(_skip_lbl) and not _in_cutscene:
		_skip_lbl.visible = false


func abort_battle() -> void:
	_aborted = true
	restore_battle_speed()
	if _wait_timer != null:
		if _wait_timer.timeout.is_connected(_on_wait_done):
			_wait_timer.timeout.disconnect(_on_wait_done)
		_wait_timer = null
	if is_inside_tree() and get_tree().process_frame.is_connected(_on_wait_done):
		get_tree().process_frame.disconnect(_on_wait_done)
	wait_tick.emit()


func is_fast_forwarded() -> bool:
	return _fast_forward


func fighter_stage_rect(side: String) -> Rect2:
	if _using_3d():
		return stage_3d.overview_fighter_rect(side)
	var rig: TubbyRig = _rig(side)
	if not is_instance_valid(rig):
		return Rect2()
	var sc: float = _pl_rig_scale if side == "pl" else _en_rig_scale
	var half := Vector2(54.0, 92.0) * sc
	return Rect2(rig.position - half, half * 2.0)


func start_battle(
	player_units: Array, enemy_units: Array, practice: bool = false, p_trial_index: int = -1
) -> void:
	_rng.randomize()
	trial_index = p_trial_index
	last_result = {}
	_aborted = false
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


func _on_wait_done() -> void:
	_wait_timer = null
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
	stage = Control.new()
	stage.name = "BattleStage"
	stage.custom_minimum_size = Vector2(0.0, STAGE_HEIGHT_MIN)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	stage.resized.connect(_on_stage_resized)
	stage.gui_input.connect(_on_stage_gui_input)
	add_child(stage)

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


func _update_stage_height() -> void:
	if not is_instance_valid(stage):
		return
	var vp: Viewport = get_viewport()
	var win_h: float = DEFAULT_WIN_HEIGHT
	if vp != null and vp.get_visible_rect().size.y > 0.0:
		win_h = vp.get_visible_rect().size.y
	var log_lines: int = 2 if _compact else (4 if win_h >= 870.0 else 3)
	if is_instance_valid(battle_log):
		battle_log.set_max_lines(log_lines)
	var h: float
	if _compact:
		var min_c: float = maxf(STAGE_COMPACT_MIN, ceilf(win_h * 0.45))
		h = clampf(roundf(win_h - STAGE_COMPACT_CHROME), min_c, STAGE_COMPACT_MAX)
	else:
		var chrome: float = STAGE_PC_CHROME_4 if log_lines >= 4 else STAGE_PC_CHROME_3
		var target_h: float = minf(roundf(win_h * STAGE_HEIGHT_RATIO), roundf(win_h - chrome))
		h = clampf(target_h, STAGE_HEIGHT_MIN, STAGE_HEIGHT_MAX)
	stage.custom_minimum_size = Vector2(0.0, h)
	_on_stage_resized()


func _on_stage_resized() -> void:
	_layout_2d_rigs()
	_layout_plates()


func _on_settings_changed(key: String) -> void:
	if key == "graphics_3d" and is_instance_valid(stage):
		_rebuild_visuals(false)
	elif key == "battle_speed" and busy and not over and not _in_cutscene:
		_apply_battle_speed()


func _rebuild_visuals(force: bool) -> void:
	var want_3d: bool = Settings.graphics_3d
	if _visuals_built and not force and want_3d == _is_3d:
		return
	if _in_cutscene:
		_cutscene_skipped = true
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
	var w: float = stage.size.x if stage.size.x > 100.0 else 960.0
	var h: float = stage.size.y if stage.size.y > 100.0 else stage.custom_minimum_size.y
	var base_s: float = clampf(h / 380.0, 0.62, 1.04)
	_pl_rig_scale = base_s * 1.04
	_en_rig_scale = base_s * 0.90
	var pl_pos := Vector2(w * 0.22, clampf(h * 0.65, 92.0 * _pl_rig_scale, h - 86.0 * _pl_rig_scale))
	var en_pos := Vector2(w * 0.76, clampf(h * 0.36, 78.0 * _en_rig_scale, h - 94.0 * _en_rig_scale))
	if is_instance_valid(pl_rig):
		pl_rig.position = pl_pos
		pl_rig.rig_scale = _pl_rig_scale
		pl_rig.scale = Vector2(_pl_rig_scale * pl_rig.facing, _pl_rig_scale)
	if is_instance_valid(en_rig):
		en_rig.position = en_pos
		en_rig.rig_scale = _en_rig_scale
		en_rig.scale = Vector2(_en_rig_scale * en_rig.facing, _en_rig_scale)
	if is_instance_valid(_platform_2d):
		var pl_foot: Vector2 = pl_pos + Vector2(0.0, 88.0 * _pl_rig_scale)
		var en_foot: Vector2 = en_pos + Vector2(0.0, 88.0 * _en_rig_scale)
		_platform_2d.set_platforms(pl_foot, en_foot, _pl_rig_scale, _en_rig_scale)


func _layout_plates(animate_side: String = "") -> void:
	if not is_instance_valid(stage) or not is_instance_valid(pl_plate):
		return
	if not is_instance_valid(en_plate):
		return
	var st_sz: Vector2 = stage.size
	if st_sz.x < 100.0 or st_sz.y < 100.0:
		return
	var pad: float = 8.0 if _compact else 14.0
	var gap: float = 12.0 if _compact else 20.0
	var pl_f: Rect2 = fighter_stage_rect("pl")
	var en_f: Rect2 = fighter_stage_rect("en")
	var turn_r: Rect2 = _turn_indicator_rect(st_sz)

	var en_sz: Vector2 = _plate_size(en_plate)
	var en_pos: Vector2 = _place_enemy_plate(st_sz, en_sz, en_f, pl_f, turn_r, pad, gap)
	en_plate.set_plate_position(en_pos, animate_side == "en", -22.0 if animate_side == "en" else 0.0)

	var pl_sz: Vector2 = _plate_size(pl_plate)
	var pl_pos: Vector2 = _place_player_plate(st_sz, pl_sz, pl_f, en_f, pad, gap)
	pl_plate.set_plate_position(pl_pos, animate_side == "pl", 22.0 if animate_side == "pl" else 0.0)


func _plate_size(plate: HpPlate) -> Vector2:
	var min_sz: Vector2 = plate.get_combined_minimum_size()
	var w: float = maxf(plate.size.x, min_sz.x)
	var h: float = maxf(plate.size.y, min_sz.y)
	return Vector2(w, h)


func _turn_indicator_rect(st_sz: Vector2) -> Rect2:
	if not is_instance_valid(turn_indicator):
		return Rect2()
	var sz: Vector2 = turn_indicator.get_combined_minimum_size()
	sz = sz.max(turn_indicator.size)
	return Rect2(Vector2((st_sz.x - sz.x) * 0.5, turn_indicator.offset_top), sz)


func _place_enemy_plate(
	st_sz: Vector2, p_sz: Vector2, en_f: Rect2, pl_f: Rect2, turn_r: Rect2, pad: float, gap: float
) -> Vector2:
	var max_x_left_of_en: float = en_f.position.x - gap - p_sz.x if en_f.size.x > 0.0 else st_sz.x * 0.5 - p_sz.x
	var max_x: float = clampf(max_x_left_of_en, pad, maxf(pad, st_sz.x - p_sz.x - pad))
	var x: float = max_x
	var max_y: float = maxf(pad, st_sz.y * 0.50 - p_sz.y - 4.0)
	var ideal_y: float = en_f.position.y - 8.0 if en_f.size.y > 0.0 else pad
	var y: float = clampf(ideal_y, pad, max_y)

	var cand := Rect2(Vector2(x, y), p_sz)
	if turn_r.size.x > 0.0 and cand.intersects(turn_r.grow(6.0)):
		var left_of_turn: float = turn_r.position.x - 10.0 - p_sz.x
		if left_of_turn >= pad:
			x = minf(x, left_of_turn)
			cand = Rect2(Vector2(x, y), p_sz)
	if pl_f.size.x > 0.0 and cand.intersects(pl_f.grow(4.0)):
		y = pad
		cand = Rect2(Vector2(x, y), p_sz)
		if cand.intersects(pl_f.grow(4.0)):
			var left_of_pl: float = pl_f.position.x - 10.0 - p_sz.x
			var right_of_pl: float = pl_f.end.x + 10.0
			if left_of_pl >= pad:
				x = left_of_pl
			elif right_of_pl <= max_x:
				x = right_of_pl
			else:
				x = pad
	x = clampf(x, pad, max_x)
	y = clampf(y, pad, max_y)
	return Vector2(roundf(x), roundf(y))


func _place_player_plate(
	st_sz: Vector2, p_sz: Vector2, pl_f: Rect2, en_f: Rect2, pad: float, gap: float
) -> Vector2:
	var min_x_right_of_pl: float = pl_f.end.x + gap if pl_f.size.x > 0.0 else st_sz.x * 0.5
	var max_x: float = maxf(pad, st_sz.x - p_sz.x - pad)
	var min_x: float = clampf(min_x_right_of_pl, pad, max_x)
	var x: float = min_x
	var min_y: float = minf(st_sz.y * 0.50 + 4.0, maxf(pad, st_sz.y - p_sz.y - pad))
	var max_y: float = maxf(min_y, st_sz.y - p_sz.y - pad)
	var ideal_y: float = pl_f.end.y - p_sz.y if pl_f.size.y > 0.0 else max_y
	var y: float = clampf(ideal_y, min_y, max_y)

	var cand := Rect2(Vector2(x, y), p_sz)
	if en_f.size.x > 0.0 and cand.intersects(en_f.grow(4.0)):
		var right_of_en: float = en_f.end.x + 12.0
		if right_of_en <= max_x:
			x = right_of_en
		else:
			y = max_y
			cand = Rect2(Vector2(x, y), p_sz)
			if cand.intersects(en_f.grow(4.0)):
				x = max_x
	x = clampf(x, min_x, max_x)
	y = clampf(y, min_y, max_y)
	return Vector2(roundf(x), roundf(y))


func _sync_visuals_to_state() -> void:
	if pl_team.is_empty() or en_team.is_empty():
		return
	if _using_3d():
		var pl_u: Array = pl_team.map(func(f: Dictionary) -> Dictionary: return f["p"])
		var en_u: Array = en_team.map(func(f: Dictionary) -> Dictionary: return f["p"])
		stage_3d.setup_battle(pl_u, en_u, pi, ei)
		if over:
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


func _event_side(ev: Dictionary) -> String:
	var a: String = str(ev.get("actor", "pl"))
	var t: String = str(ev.get("target", "en"))
	var w: String = str(ev.get("who", "a"))
	return (a if w == "self" else t) if str(ev.get("phase", "skill")) == "eot" else (
		a if w == "a" else t
	)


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


func _pop(
	side: String, txt: String, col: Color = Color.WHITE, big: bool = false, off: Vector2 = Vector2.ZERO
) -> void:
	if is_instance_valid(fx):
		fx.pop_text(_anchor_pos(side) + off, txt, col, big)


func _burst_2d(side: String, col: Color, amount: int, speed: float) -> void:
	if not _using_3d() and is_instance_valid(fx):
		fx.burst(_anchor_pos(side), col, amount, speed)


func _push_log(text: String, kind: String = "", instant: bool = false) -> void:
	if is_instance_valid(battle_log):
		battle_log.push_line(text, kind, instant)


func _set_turn_state(side: String, pulsing: bool) -> void:
	if not is_instance_valid(turn_indicator):
		return
	if over or _in_cutscene or pl_team.is_empty():
		turn_indicator.visible = false
		return
	turn_indicator.visible = true
	turn_indicator.set_turn(side, pulsing)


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
	if is_instance_valid(_platform_2d):
		_platform_2d.set_elements(int(pl_p.get("e1", -1)), int(en_p.get("e1", -1)))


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
	ult_btn.tooltip_text = "%s\n%s\nЭнергия: %d/%d (клавиша Q)" % [
		ult_name, str(ult.get("d", "")), cur, mx
	]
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
	if is_instance_valid(pl_plate):
		pl_plate.update_fighter(pl, _shown_hp("pl"), pl_team, pi)
	if is_instance_valid(en_plate):
		en_plate.update_fighter(en, _shown_hp("en"), en_team, ei, _shown_energy("en"))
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
		_wait_timer = get_tree().create_timer(sec)
		_wait_timer.timeout.connect(_on_wait_done, CONNECT_ONE_SHOT)
		await wait_tick
	return _alive_in_tree()


func _wait_skippable(sec: float) -> bool:
	if not _alive_in_tree():
		return false
	if _cutscene_skipped or sec <= 0.0:
		return true
	var elapsed: float = 0.0
	var tr: SceneTree = get_tree()
	while elapsed < sec and _alive_in_tree() and not _cutscene_skipped:
		if not tr.process_frame.is_connected(_on_wait_done):
			tr.process_frame.connect(_on_wait_done, CONNECT_ONE_SHOT)
		await wait_tick
		if not _alive_in_tree() or _cutscene_skipped:
			break
		if _using_3d():
			if stage_3d.cutscene_active():
				_cutscene_seen_active = true
			elif _cutscene_seen_active:
				_cutscene_skipped = true
				break
		elapsed += get_process_delta_time()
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


func _set_hud_cutscene_hidden(hidden: bool) -> void:
	if is_instance_valid(pl_plate):
		pl_plate.visible = not hidden
	if is_instance_valid(en_plate):
		en_plate.visible = not hidden
	if is_instance_valid(turn_indicator):
		turn_indicator.visible = not hidden and not over and not pl_team.is_empty()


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
	if busy or over:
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
	var events_ok: bool = await _play_events(events, turn_skills)
	_end_cutscene_state()
	_clear_disp_hp()
	if not events_ok:
		restore_battle_speed()
		return
	_refresh_stage()
	if not await _play_kos():
		restore_battle_speed()
		return
	var f_res: Dictionary = BattleRules.check_faints(pl_team, en_team, pi, ei)
	pi = int(f_res["pi"])
	ei = int(f_res["ei"])
	if not await _play_swaps(f_res["events"]):
		restore_battle_speed()
		return
	restore_battle_speed()
	if bool(f_res["over"]):
		over = true
		var won: bool = bool(f_res["won"])
		_set_turn_state("player", false)
		_play_victory("pl" if won else "en")
		_finish_battle(won)
	else:
		BattleRules.apply_oath_locks(pl_team[pi], en_team[ei])
		busy = false
		_set_turn_state("player", true)
	_refresh_stage()
	_refresh_moves()


func _play_events(events: Array, turn_skills: Dictionary) -> bool:
	var last_actor: String = ""
	var last_phase: String = ""
	var did_hit: bool = false
	var skipped: bool = false
	var used_ult: bool = false
	var i: int = 0
	while i < events.size():
		if not _alive_in_tree():
			return false
		var ev: Dictionary = events[i]
		var actor: String = str(ev.get("actor", "pl"))
		var phase: String = str(ev.get("phase", "skill"))
		if actor != last_actor or phase != last_phase:
			if last_phase == "skill" and last_actor != "" and not skipped and not used_ult:
				_add_disp_energy(last_actor, BattleRules.ENERGY_PER_ACTION)
				_refresh_stage()
			last_actor = actor
			last_phase = phase
			did_hit = false
			skipped = false
			used_ult = false
			if phase == "skill":
				_set_turn_state("enemy" if actor == "en" else "player", false)
		var ev_type: String = str(ev["type"])
		if ev_type == "ult":
			used_ult = true
			var ult_hits: Array = []
			var followups: Array = []
			var j: int = i + 1
			while j < events.size():
				var nev: Dictionary = events[j]
				if str(nev.get("actor", "")) != actor or str(nev.get("phase", "")) != phase:
					break
				(ult_hits if str(nev["type"]) == "hit" else followups).append(nev)
				j += 1
			if not await _present_ult(ev, ult_hits, followups, turn_skills):
				return false
			did_hit = not ult_hits.is_empty()
			i = j
			_refresh_stage()
			continue
		if not await _present_event(ev, turn_skills, did_hit):
			return false
		if ev_type == "hit":
			did_hit = true
		elif ev_type == "skip":
			skipped = true
		_refresh_stage()
		i += 1
	if last_phase == "skill" and last_actor != "" and not skipped and not used_ult:
		_add_disp_energy(last_actor, BattleRules.ENERGY_PER_ACTION)
		_refresh_stage()
	return _alive_in_tree()


func _play_kos() -> bool:
	for side: String in ["en", "pl"]:
		if int(_fighter(side)["hp"]) > 0:
			continue
		if side == "pl":
			Settings.vibrate(120)
		var ko_name: String = GameData.display_name(_fighter(side)["p"])
		_push_log("%s выбывает из боя!" % ko_name, "ko")
		if _using_3d():
			if not await _wait(stage_3d.play_ko(side)):
				return false
		else:
			if is_instance_valid(_rig(side)):
				_rig(side).set_expression("ko", 99.0)
			if not await _wait(0.45):
				return false
	return _alive_in_tree()


func _play_swaps(swap_events: Array) -> bool:
	for sw_v in swap_events:
		var sw: Dictionary = sw_v
		_push_log(str(sw["text"]), "ko")
		var sw_side: String = str(sw.get("side", "en"))
		if _using_3d():
			var d_sw: float = stage_3d.set_active(sw_side, pi if sw_side == "pl" else ei)
			_refresh_stage()
			_layout_plates(sw_side)
			if not await _wait(d_sw):
				return false
		else:
			_refresh_stage()
			_layout_plates(sw_side)
			if not await _wait(0.22):
				return false
	return _alive_in_tree()


func _play_victory(winner_side: String) -> void:
	if _using_3d():
		stage_3d.play_victory(winner_side)
	elif is_instance_valid(_rig(winner_side)):
		_rig(winner_side).play_happy()


func _event_log_kind(ev: Dictionary) -> String:
	var ev_type: String = str(ev["type"])
	if ev_type == "hit":
		if bool(ev.get("crit", false)):
			return "crit"
		var mult: float = float(ev.get("mult", 1.0))
		if mult >= 1.5:
			return "super"
		if mult <= 0.6:
			return "weak"
		return "normal"
	if ev_type in ["heal", "drain", "regen", "revive"]:
		return "heal"
	if ev_type == "ult":
		return "ult"
	if ev_type == "mega":
		return "ult"
	return "normal"


func _present_event(ev: Dictionary, turn_skills: Dictionary, after_hit: bool) -> bool:
	var ev_type: String = str(ev["type"])
	var sk: Dictionary = turn_skills.get(str(ev.get("actor", "pl")), {})
	_push_log(str(ev.get("text", "")), _event_log_kind(ev))
	var ok: bool = true
	match ev_type:
		"hit":
			ok = await _present_hit(ev, sk)
		"miss", "dodge":
			ok = await _present_avoid(ev, ev_type, sk)
		"heal":
			ok = await _present_heal(ev, after_hit)
		"mega":
			ok = await _present_mega(ev, sk)
		"drain":
			var a: String = str(ev.get("actor", "pl"))
			var d: float = stage_3d.play_drain(a) if _using_3d() else 0.25
			ok = await _pop_wait(a, int(ev["amount"]), "+%d" % int(ev["amount"]), Color("#7dffcf"), d)
		"thorns":
			var a: String = str(ev.get("actor", "pl"))
			if not _using_3d() and is_instance_valid(_rig(a)):
				_rig(a).play_hit()
			var d: float = stage_3d.play_thorns(a) if _using_3d() else 0.25
			ok = await _pop_wait(a, -int(ev["dmg"]), "-%d" % int(ev["dmg"]), Color("#ff4f6d"), d)
		"skip":
			var s: String = _event_side(ev)
			ok = await _wait(stage_3d.play_skip(s, str(ev.get("reason", ""))) if _using_3d() else 0.45)
		"break":
			var s: String = _event_side(ev)
			_pop(s, "-ЗАЩ", Color("#fb923c"))
			ok = await _wait(stage_3d.play_break(s) if _using_3d() else 0.25)
		"status":
			var s: String = _event_side(ev)
			var st_id: String = str(ev.get("status", ""))
			var d: float = stage_3d.play_status_applied(s, st_id) if _using_3d() else 0.25
			ok = await _pop_wait(s, 0, str(GameData.STATUS_NAMES.get(st_id, st_id)), Color("#c084fc"), d)
		"dot":
			var s: String = _event_side(ev)
			var d: float = stage_3d.play_dot(s, _dot_status_id(ev, s)) if _using_3d() else 0.25
			ok = await _pop_wait(s, -int(ev["dmg"]), "-%d ДОТ" % int(ev["dmg"]), Color("#ff4f8b"), d)
		"regen":
			var s: String = _event_side(ev)
			var d: float = stage_3d.play_regen(s) if _using_3d() else 0.2
			ok = await _pop_wait(s, int(ev["amount"]), "+%d" % int(ev["amount"]), Color("#7dffcf"), d)
		"revive":
			var s: String = _event_side(ev)
			if _presenting and _disp_hp.has(s):
				_disp_hp[s] = mini(1, int(_fighter(s)["max"]))
			_refresh_stage()
			ok = await _wait(stage_3d.play_revive(s) if _using_3d() else 0.3)
		_:
			ok = await _wait(0.2)
	return ok


func _pop_wait(side: String, delta: int, txt: String, col: Color, dur: float) -> bool:
	if delta != 0:
		_add_disp_hp(side, delta)
	_pop(side, txt, col)
	_refresh_stage()
	return await _wait(dur)


func _present_hit(ev: Dictionary, sk: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var target: String = str(ev.get("target", "en"))
	var idmg: int = int(ev["dmg"])
	var crit: bool = bool(ev.get("crit", false))
	var big: bool = crit or float(ev.get("mult", 1.0)) > 1.2
	var txt: String = ("-%d!" if crit else "-%d") % idmg
	var col: Color = UiTokens.GOLD if big else Color.WHITE
	if _using_3d():
		if not await _wait(stage_3d.play_attack(actor, sk, "hit", crit, big)):
			return false
		_add_disp_hp(target, -idmg)
		_add_disp_energy(target, BattleRules.ENERGY_PER_HIT_TAKEN)
		_pop(target, txt, col, big)
		_refresh_stage()
		return await _wait(_stage_recover_time())
	if is_instance_valid(_rig(actor)):
		_rig(actor).play_attack()
	var sk_e: int = int(ev.get("skill_e", -1))
	_burst_2d(target, UiTokens.GOLD if sk_e < 0 else UiTokens.element_color(sk_e), 24, 240.0)
	if is_instance_valid(fx):
		fx.shake(stage, 10.0)
	if is_instance_valid(_rig(target)):
		_rig(target).play_hit()
	_add_disp_hp(target, -idmg)
	_add_disp_energy(target, BattleRules.ENERGY_PER_HIT_TAKEN)
	_pop(target, txt, col, big)
	_refresh_stage()
	return await _wait(0.55)


func _ult_dict_for(actor: String, ult_ev: Dictionary) -> Dictionary:
	var ult: Dictionary = _fighter(actor).get("ult", {})
	if not ult.is_empty():
		return ult
	var uid: String = str(ult_ev.get("id", ""))
	for v in GameData.ULTS.values():
		if str((v as Dictionary).get("id", "")) == uid:
			return v
	return {}


func _apply_ult_hit_display(
	hit_ev: Dictionary, ult_col: Color, hit_idx: int, is_last: bool
) -> void:
	Settings.vibrate(55)
	var target: String = str(hit_ev.get("target", "en"))
	var idmg: int = int(hit_ev["dmg"])
	var crit: bool = bool(hit_ev.get("crit", false))
	var txt: String = ("-%d!" if crit else "-%d") % idmg
	var col: Color = UiTokens.GOLD if crit else ult_col.lerp(Color.WHITE, 0.35)
	var off: Vector2 = (
		Vector2(float((hit_idx % 2) * 2 - 1) * 22.0, -float(hit_idx) * 18.0)
		if hit_idx > 0 else Vector2.ZERO
	)
	var hit_txt: String = str(hit_ev.get("text", ""))
	if not hit_txt.is_empty():
		_push_log(hit_txt, _event_log_kind(hit_ev))
	_add_disp_hp(target, -idmg)
	if is_last and _shown_hp(target) > 0:
		_add_disp_energy(target, BattleRules.ENERGY_PER_HIT_TAKEN)
	_pop(target, txt, col, true, off)
	_refresh_stage()


func _present_ult_3d(actor: String, ult: Dictionary, ult_col: Color, ult_hits: Array) -> bool:
	var res: Dictionary = stage_3d.play_ult(actor, ult, maxi(1, ult_hits.size()))
	var hit_times: Array = res.get("hit_times", [])
	var end_t: float = float(res.get("end", 1.2))
	var prev_t: float = 0.0
	for hi in range(ult_hits.size()):
		var hit_t: float = prev_t
		if hi < hit_times.size():
			hit_t = float(hit_times[hi])
		elif not hit_times.is_empty():
			hit_t = float(hit_times[hit_times.size() - 1]) + 0.15 * float(hi - hit_times.size() + 1)
		var wait_dt: float = maxf(0.0, hit_t - prev_t)
		if not _cutscene_skipped and wait_dt > 0.0 and not await _wait_skippable(wait_dt):
			return false
		prev_t = maxf(prev_t, hit_t)
		_apply_ult_hit_display(ult_hits[hi] as Dictionary, ult_col, hi, hi == ult_hits.size() - 1)
	var tail: float = maxf(0.0, end_t - prev_t)
	if not _cutscene_skipped and tail > 0.0:
		return await _wait_skippable(tail)
	return _alive_in_tree()


func _present_ult_2d(
	actor: String, target: String, ult_name: String, ult_col: Color, ult_hits: Array
) -> bool:
	if is_instance_valid(fx):
		fx.show_mega_seal(ult_name, ult_col, "ult")
	if not await _wait_skippable(0.55):
		return false
	for hi in range(ult_hits.size()):
		if is_instance_valid(_rig(actor)):
			_rig(actor).play_attack()
		_burst_2d(target, ult_col, 32, 280.0)
		if is_instance_valid(fx):
			fx.shake(stage, 14.0)
		if is_instance_valid(_rig(target)):
			_rig(target).play_hit()
		_apply_ult_hit_display(ult_hits[hi] as Dictionary, ult_col, hi, hi == ult_hits.size() - 1)
		if not _cutscene_skipped and hi + 1 < ult_hits.size() and not await _wait_skippable(0.28):
			return false
	return await _wait_skippable(0.45) if not _cutscene_skipped else _alive_in_tree()


func _present_ult(
	ult_ev: Dictionary, ult_hits: Array, followups: Array, turn_skills: Dictionary
) -> bool:
	var actor: String = str(ult_ev.get("actor", "pl"))
	var target: String = str(ult_ev.get("target", "en"))
	var ult: Dictionary = _ult_dict_for(actor, ult_ev)
	var ult_name: String = str(ult_ev.get("name", ult.get("n", "Ульта")))
	var ult_col: Color = Color(str(ult.get("col", "#f59e0b")))
	_push_log(str(ult_ev.get("text", "")), "ult")
	_set_disp_energy(actor, 0)
	_refresh_stage()
	_in_cutscene = true
	_cutscene_skipped = false
	_cutscene_seen_active = false
	_set_hud_cutscene_hidden(true)
	if is_instance_valid(_skip_lbl):
		_skip_lbl.text = "Нажми на сцену или Пробел, чтобы пропустить"
		_skip_lbl.visible = true
	var ok: bool = (
		await _present_ult_3d(actor, ult, ult_col, ult_hits) if _using_3d()
		else await _present_ult_2d(actor, target, ult_name, ult_col, ult_hits)
	)
	_end_cutscene_state()
	if not ok:
		return false
	for fu_v in followups:
		if not _alive_in_tree() or not await _present_event(fu_v as Dictionary, turn_skills, true):
			return false
		_refresh_stage()
	return _alive_in_tree()


func _present_avoid(ev: Dictionary, ev_type: String, sk: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var target: String = str(ev.get("target", "en"))
	var lbl_txt: String = "ПРОМАХ" if ev_type == "miss" else "УКЛОН"
	if _using_3d():
		if not await _wait(stage_3d.play_attack(actor, sk, ev_type, false, false)):
			return false
		_pop(target, lbl_txt, Color("#cbd5e1"))
		return await _wait(_stage_recover_time())
	if is_instance_valid(_rig(actor)):
		_rig(actor).play_attack()
	_pop(target, lbl_txt, Color("#cbd5e1"))
	return await _wait(0.45)


func _present_heal(ev: Dictionary, after_hit: bool) -> bool:
	var side: String = _event_side(ev)
	var is_skill_heal: bool = not after_hit and str(ev.get("who", "a")) == "a"
	var amt: int = int(ev["amount"])
	if _using_3d():
		var d: float = stage_3d.play_heal(side, is_skill_heal)
		return await _pop_wait(side, amt, "+%d" % amt, Color("#7dffcf"), d)
	if is_skill_heal:
		var actor_rig: TubbyRig = _rig(str(ev.get("actor", "pl")))
		if is_instance_valid(actor_rig):
			actor_rig.play_attack()
		_burst_2d(side, Color("#22c55e"), 18, 160.0)
	return await _pop_wait(side, amt, "+%d" % amt, Color("#7dffcf"), 0.55 if is_skill_heal else 0.25)


func _present_mega(ev: Dictionary, sk: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var target: String = str(ev.get("target", "en"))
	var mid: String = str(ev.get("id", ""))
	var col: Color = Color(str(MEGA_COLORS.get(mid, "#a855f7")))
	if is_instance_valid(fx):
		fx.show_mega_seal(str(ev["text"]), col, "crown")
	if mid == "m_eclipse" and _using_3d():
		if not await _wait(stage_3d.play_attack(actor, sk, "absorb", false, false)):
			return false
		return await _wait(_stage_recover_time())
	var mdmg: int = int(ev.get("dmg", 0))
	if mid == "m_summon":
		_add_disp_hp(target, -mdmg)
		_burst_2d(target, Color("#60a5fa"), 18, 190.0)
		_pop(target, "-%d" % mdmg, Color("#60a5fa"))
	elif mid == "m_oath" or mid == "m_mirror":
		_add_disp_hp(actor, -mdmg)
		_pop(actor, "-%d" % mdmg, Color("#ff4f6d"), true)
	_refresh_stage()
	if _using_3d():
		return await _wait(stage_3d.play_mega(actor if mid == "m_summon" else target, mid, col))
	return await _wait(0.45)


func _dot_status_id(ev: Dictionary, side: String) -> String:
	var st_id: String = str(ev.get("status", ""))
	if st_id != "":
		return st_id
	var cur: String = str(_fighter(side).get("status", ""))
	if cur == "burn" or cur == "curse":
		return cur
	var curse_name: String = str(GameData.STATUS_NAMES.get("curse", "Проклятие"))
	return "curse" if str(ev.get("text", "")).find(curse_name) != -1 else "burn"


func _finish_battle(won: bool) -> void:
	restore_battle_speed()
	if is_practice:
		last_result = {}
		var p_txt: String = (
			"ПОБЕДА в тест-бое! (без награды)" if won else "Поражение в тест-бое (без награды)."
		)
		_push_log(p_txt, "ult" if won else "ko")
		if won:
			_burst_2d("pl", UiTokens.GOLD, 42, 320.0)
		battle_finished.emit(won, 0)
		return
	var player_uids: Array = []
	for f: Dictionary in pl_team:
		if int(f["p"].get("uid", 0)) > 0:
			player_uids.append(int(f["p"]["uid"]))
	var en_lvls: Array = en_team.map(func(f: Dictionary) -> int: return int(f["p"].get("lvl", 1)))
	last_result = GameData.apply_battle_result(won, player_uids, en_lvls, trial_index)
	var rw: int = int(last_result.get("custard", 0))
	var xp_g: int = int(last_result.get("xp", 0))
	var lu: Array = last_result.get("level_ups", [])
	var lvl_txt: String = "" if lu.is_empty() else " Повышение уровня!"
	if won:
		var fc: bool = bool(last_result.get("first_clear", false))
		var hdr: String = "ПОБЕДА В ИСПЫТАНИИ!" if fc else "ПОБЕДА!"
		_push_log("%s +%d пузи-крема · +%d опыта!%s" % [hdr, rw, xp_g, lvl_txt], "ult")
		_burst_2d("pl", UiTokens.GOLD, 42, 320.0)
	else:
		_push_log("Поражение… +%d пузи-крема · +%d опыта.%s" % [rw, xp_g, lvl_txt], "ko")
	battle_finished.emit(won, rw)
