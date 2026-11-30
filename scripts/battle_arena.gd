class_name BattleArena
extends VBoxContainer

signal battle_finished(won: bool, reward: int)

const MEGA_COLORS: Dictionary = {
	"m_immortal": "#9333ea", "m_summon": "#3b82f6", "m_oath": "#f59e0b",
	"m_eclipse": "#7c3aed", "m_mirror": "#00e5ff", "m_time": "#22d3ee",
}
const STAGE_HEIGHT_RATIO: float = 0.52
const STAGE_HEIGHT_MIN: float = 340.0
const STAGE_HEIGHT_MAX: float = 520.0
const DEFAULT_WIN_HEIGHT: float = 820.0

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
var pl_hp_lbl: Label
var en_hp_lbl: Label
var pl_bar: ProgressBar
var en_bar: ProgressBar
var en_energy_bar: ProgressBar
var ult_btn: UltButton
var log_lbl: Label
var moves_box: GridContainer

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _bg_2d: ColorRect
var _en_energy_row: HBoxContainer
var _en_energy_lbl: Label
var _skip_lbl: Label
var _is_3d: bool = true
var _visuals_built: bool = false
var _presenting: bool = false
var _disp_hp: Dictionary = {}
var _disp_energy: Dictionary = {}
var _in_cutscene: bool = false
var _cutscene_skipped: bool = false
var _cutscene_seen_active: bool = false

func _ready() -> void:
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_stage_height):
		vp.size_changed.connect(_update_stage_height)
	_update_stage_height()

func _exit_tree() -> void:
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
		var skip_key: bool = (
			event is InputEventKey and (event as InputEventKey).pressed
			and not (event as InputEventKey).echo
			and (event as InputEventKey).keycode == KEY_SPACE
		)
		if skip_key or _is_stage_tap(event):
			_request_cutscene_skip()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo and ke.keycode == KEY_Q:
			if not busy and not over and not pl_team.is_empty():
				if BattleRules.ult_ready(pl_team[pi]):
					_on_player_skill(BattleRules.ULT_ACTION)
					get_viewport().set_input_as_handled()

func init_arena(p_fx: FXManager) -> void:
	fx = p_fx
	add_theme_constant_override("separation", 12)
	_build_ui()
	_update_stage_height()

func start_battle(
	player_units: Array, enemy_units: Array, practice: bool = false, p_trial_index: int = -1
) -> void:
	_rng.randomize()
	trial_index = p_trial_index
	last_result = {}
	pl_team.clear()
	en_team.clear()
	for u in player_units:
		pl_team.append(_make_unit(u, practice))
	for u in enemy_units:
		en_team.append(_make_unit(u, practice))
	pi = 0; ei = 0; busy = false; over = false; is_practice = practice
	_end_cutscene_state()
	_clear_disp_hp()
	if pl_team.is_empty() or en_team.is_empty():
		over = true
		return
	BattleRules.apply_oath_locks(pl_team[pi], en_team[ei])
	_sync_visuals_to_state()
	_refresh_stage()
	log_lbl.text = "Бой начался! Вперёд, %s!" % pl_team[pi]["p"]["name"]
	_refresh_moves()

func _make_unit(u: Dictionary, practice: bool) -> Dictionary:
	var f: Dictionary = BattleRules.make_fighter(u)
	if practice and not (f.get("ult", {}) as Dictionary).is_empty():
		f["energy"] = BattleRules.ENERGY_MAX
	return f

func _build_ui() -> void:
	stage = Control.new()
	stage.custom_minimum_size = Vector2(0.0, STAGE_HEIGHT_MIN)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	stage.resized.connect(_layout_2d_rigs)
	stage.gui_input.connect(_on_stage_gui_input)
	add_child(stage)

	var en_plate: Dictionary = _add_hp_plate(true, Color("#f43f5e"))
	en_hp_lbl = en_plate["label"]
	en_bar = en_plate["bar"]
	_en_energy_row = en_plate["energy_row"]
	_en_energy_lbl = en_plate["energy_lbl"]
	en_energy_bar = en_plate["energy_bar"]
	var pl_plate: Dictionary = _add_hp_plate(false, Color("#22c55e"))
	pl_hp_lbl = pl_plate["label"]
	pl_bar = pl_plate["bar"]

	_skip_lbl = _make_lbl(
		"Нажми на сцену или Пробел, чтобы пропустить", 14, Color(0.95, 0.92, 1.0, 0.92)
	)
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_lbl.add_theme_color_override("font_outline_color", Color("#120822"))
	_skip_lbl.add_theme_constant_override("outline_size", 4)
	_skip_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_skip_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_skip_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip_lbl.offset_bottom = -12.0
	_skip_lbl.visible = false
	stage.add_child(_skip_lbl)

	_rebuild_visuals(true)

	log_lbl = _make_lbl("Нажми «Начать бой» или выбери Высш. легу для тест-боя!", 18)
	log_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	log_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(log_lbl)

	var actions_row := HBoxContainer.new()
	actions_row.add_theme_constant_override("separation", 12)
	add_child(actions_row)

	moves_box = GridContainer.new()
	moves_box.columns = 2
	moves_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	moves_box.add_theme_constant_override("h_separation", 10)
	moves_box.add_theme_constant_override("v_separation", 10)
	actions_row.add_child(moves_box)

	ult_btn = UltButton.new()
	ult_btn.visible = false
	ult_btn.pressed.connect(_on_player_skill.bind(BattleRules.ULT_ACTION))
	actions_row.add_child(ult_btn)

func _make_lbl(txt: String, sz: int, col: Color = Color.TRANSPARENT) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", sz)
	if col.a > 0.0:
		lbl.add_theme_color_override("font_color", col)
	return lbl

func _make_bar(min_sz: Vector2, rad: int, fill_col: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = min_sz
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _flat_box(Color(0.06, 0.03, 0.13, 0.9), rad))
	bar.add_theme_stylebox_override("fill", _flat_box(fill_col, rad))
	return bar

func _flat_box(bg: Color, radius: int, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(2)
	return sb

func _add_hp_plate(is_enemy: bool, fill_col: Color) -> Dictionary:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = _flat_box(Color(0.08, 0.05, 0.16, 0.74), 12, Color(0.55, 0.45, 0.85, 0.55))
	sb.set_content_margin_all(10)
	sb.content_margin_left = 12; sb.content_margin_right = 12
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT if is_enemy else Control.PRESET_BOTTOM_LEFT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if is_enemy else Control.GROW_DIRECTION_END
	panel.grow_vertical = Control.GROW_DIRECTION_END if is_enemy else Control.GROW_DIRECTION_BEGIN
	if is_enemy:
		panel.offset_right = -18.0; panel.offset_top = 14.0
	else:
		panel.offset_left = 18.0; panel.offset_bottom = -14.0
	stage.add_child(panel)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var lbl: Label = _make_lbl("", 18)
	if is_enemy:
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(lbl)
	var bar: ProgressBar = _make_bar(Vector2(280.0, 18.0), 6, fill_col)
	vb.add_child(bar)

	var res: Dictionary = {"label": lbl, "bar": bar}
	if is_enemy:
		var erow := HBoxContainer.new()
		erow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		erow.add_theme_constant_override("separation", 8)
		erow.visible = false
		vb.add_child(erow)
		var elbl: Label = _make_lbl("", 12, Color("#c4b5fd"))
		erow.add_child(elbl)
		var ebar: ProgressBar = _make_bar(Vector2(140.0, 8.0), 4, Color("#f59e0b"))
		ebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ebar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		erow.add_child(ebar)
		res["energy_row"] = erow; res["energy_lbl"] = elbl; res["energy_bar"] = ebar
	return res

func _update_stage_height() -> void:
	if not is_instance_valid(stage):
		return
	var win_h: float = DEFAULT_WIN_HEIGHT
	var vp: Viewport = get_viewport()
	if vp != null and vp.get_visible_rect().size.y > 0.0:
		win_h = vp.get_visible_rect().size.y
	var h: float = clampf(roundf(win_h * STAGE_HEIGHT_RATIO), STAGE_HEIGHT_MIN, STAGE_HEIGHT_MAX)
	stage.custom_minimum_size = Vector2(0.0, h)
	_layout_2d_rigs()

func _on_settings_changed(key: String) -> void:
	if key == "graphics_3d" and is_instance_valid(stage):
		_rebuild_visuals(false)

func _rebuild_visuals(force: bool) -> void:
	var want_3d: bool = Settings.graphics_3d
	if _visuals_built and not force and want_3d == _is_3d:
		return
	if _in_cutscene:
		_cutscene_skipped = true
	for n in [stage_3d, _bg_2d, pl_rig, en_rig]:
		if is_instance_valid(n):
			if n.get_parent() == stage:
				stage.remove_child(n)
			n.queue_free()
	stage_3d = null; _bg_2d = null; pl_rig = null; en_rig = null
	_is_3d = want_3d
	_visuals_built = true
	if _is_3d:
		stage_3d = BattleStage3D.new()
		stage_3d.set_anchors_preset(Control.PRESET_FULL_RECT)
		stage_3d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(stage_3d)
		stage.move_child(stage_3d, 0)
	else:
		_bg_2d = ColorRect.new()
		_bg_2d.set_anchors_preset(Control.PRESET_FULL_RECT)
		_bg_2d.color = Color("#241442")
		_bg_2d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(_bg_2d)
		stage.move_child(_bg_2d, 0)
		pl_rig = TubbyRig.new(); en_rig = TubbyRig.new()
		stage.add_child(pl_rig); stage.add_child(en_rig)
		stage.move_child(pl_rig, 1); stage.move_child(en_rig, 2)
		_layout_2d_rigs()
	_sync_visuals_to_state()
	_refresh_stage()

func _layout_2d_rigs() -> void:
	if not is_instance_valid(stage):
		return
	var w: float = stage.size.x if stage.size.x > 100.0 else 960.0
	var h: float = stage.size.y if stage.size.y > 100.0 else stage.custom_minimum_size.y
	if is_instance_valid(pl_rig):
		pl_rig.position = Vector2(clampf(w * 0.24, 180.0, 340.0), clampf(h * 0.56, 170.0, h - 155.0))
	if is_instance_valid(en_rig):
		en_rig.position = Vector2(clampf(w * 0.74, 520.0, w - 180.0), clampf(h * 0.44, 155.0, h - 130.0))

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
	if _presenting and _disp_hp.has(side):
		return int(_disp_hp[side])
	return int(_fighter_for_side(side)["hp"])

func _add_disp_hp(side: String, delta: int) -> void:
	if _presenting and _disp_hp.has(side):
		_disp_hp[side] = clampi(int(_disp_hp[side]) + delta, 0, int(_fighter_for_side(side)["max"]))

func _shown_energy(side: String) -> int:
	var f: Dictionary = _fighter_for_side(side)
	if (f.get("ult", {}) as Dictionary).is_empty():
		return 0
	if _presenting and _disp_energy.has(side):
		return int(_disp_energy[side])
	return int(f.get("energy", 0))

func _set_disp_energy(side: String, val: int) -> void:
	if not _presenting or not _disp_energy.has(side):
		return
	var has_ult: bool = not (_fighter_for_side(side).get("ult", {}) as Dictionary).is_empty()
	_disp_energy[side] = clampi(val, 0, BattleRules.ENERGY_MAX) if has_ult else 0

func _add_disp_energy(side: String, delta: int) -> void:
	if _presenting and _disp_energy.has(side):
		_set_disp_energy(side, int(_disp_energy[side]) + delta)

func _using_3d() -> bool:
	return _is_3d and is_instance_valid(stage_3d)

func _fighter_for_side(side: String) -> Dictionary:
	return pl_team[pi] if side == "pl" else en_team[ei]

func _rig_for_side(side: String) -> TubbyRig:
	return pl_rig if side == "pl" else en_rig

func _event_side(ev: Dictionary) -> String:
	var actor: String = str(ev.get("actor", "pl"))
	var target: String = str(ev.get("target", "en"))
	var who: String = str(ev.get("who", "a"))
	if str(ev.get("phase", "skill")) == "eot":
		return actor if who == "self" else target
	return actor if who == "a" else target

func _anchor_pos(side: String, anchor: String = "head") -> Vector2:
	if _using_3d():
		return stage_3d.screen_point(side, anchor)
	var rig: TubbyRig = _rig_for_side(side)
	if is_instance_valid(rig):
		return rig.global_position
	return stage.global_position + stage.size * 0.5 if is_instance_valid(stage) else Vector2.ZERO

func _stage_recover_time() -> float:
	return stage_3d.impact_recover_time() if _using_3d() else 0.15

func _pop(
	side: String, txt: String, col: Color = Color.WHITE, big: bool = false,
	offset: Vector2 = Vector2.ZERO
) -> void:
	if is_instance_valid(fx):
		fx.pop_text(_anchor_pos(side) + offset, txt, col, big)

func _burst_2d(side: String, col: Color, amount: int, speed: float) -> void:
	if not _using_3d() and is_instance_valid(fx):
		fx.burst(_anchor_pos(side), col, amount, speed)

func _format_status(f: Dictionary) -> String:
	var st_id: String = str(f.get("status", ""))
	if st_id == "":
		return ""
	var st_name: String = str(GameData.STATUS_NAMES.get(st_id, st_id))
	var turns: int = int(f.get("status_turns", 0))
	return " · %s (%d)" % [st_name, turns] if turns > 0 else " · %s" % st_name

func _apply_2d_rigs(force: bool = false) -> void:
	if pl_team.is_empty() or en_team.is_empty():
		return
	var pl_p: Dictionary = pl_team[pi]["p"]
	var en_p: Dictionary = en_team[ei]["p"]
	if is_instance_valid(pl_rig) and (force or pl_rig.data != pl_p):
		pl_rig.setup(pl_p, 1.05, 1.0)
		pl_rig.set_expression("normal", 0.0)
	if is_instance_valid(en_rig) and (force or en_rig.data != en_p):
		en_rig.setup(en_p, 0.92, -1.0)
		en_rig.set_expression("normal", 0.0)

func _update_plate(lbl: Label, bar: ProgressBar, side: String, f: Dictionary) -> void:
	var rar: String = GameData.RARITIES[int(f["p"]["rar"])]["n"]
	var hp_val: int = _shown_hp(side)
	lbl.text = "%s (%s) · %d/%d HP%s" % [f["p"]["name"], rar, hp_val, f["max"], _format_status(f)]
	bar.max_value = f["max"]
	bar.value = hp_val

func _update_enemy_energy(en: Dictionary) -> void:
	if not is_instance_valid(_en_energy_row):
		return
	var ult: Dictionary = en.get("ult", {})
	_en_energy_row.visible = not ult.is_empty()
	if ult.is_empty():
		return
	var cur: int = _shown_energy("en")
	var mx: int = BattleRules.ENERGY_MAX
	var is_ready: bool = cur >= mx
	en_energy_bar.max_value = float(mx)
	en_energy_bar.value = float(cur)
	var col: Color = Color("#ffd23f") if is_ready else Color(str(ult.get("col", "#a855f7")))
	en_energy_bar.add_theme_stylebox_override("fill", _flat_box(col, 4))
	_en_energy_lbl.text = "Ульта готова!" if is_ready else "Ульта: %d%%" % int(round(100.0 * cur / mx))
	_en_energy_lbl.add_theme_color_override(
		"font_color", Color("#ffd23f") if is_ready else Color("#c4b5fd")
	)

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
	var ult_desc: String = str(ult.get("d", ""))
	var ult_col: Color = Color(str(ult.get("col", "#f59e0b")))
	ult_btn.disabled = busy or over or not is_ready
	ult_btn.tooltip_text = "%s\n%s\nЭнергия: %d/%d (клавиша Q)" % [ult_name, ult_desc, cur, mx]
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
	_update_plate(pl_hp_lbl, pl_bar, "pl", pl)
	_update_plate(en_hp_lbl, en_bar, "en", en)
	_update_enemy_energy(en)
	_update_ult_button(pl)

func _refresh_moves() -> void:
	for c in moves_box.get_children():
		c.queue_free()
	if over or pl_team.is_empty():
		if is_instance_valid(ult_btn):
			ult_btn.visible = false
		return
	var pl: Dictionary = pl_team[pi]
	for i in range(pl["skills"].size()):
		var sk: Dictionary = pl["skills"][i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0.0, 56.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var locked: bool = int(pl["locked"]) == i
		btn.disabled = busy or locked
		var kind_txt: String = "леч." if sk["k"] == "s" else "сила %d" % sk["pw"]
		btn.text = ("🔒 " if locked else "") + "%s (%s)" % [sk["n"], kind_txt]
		btn.pressed.connect(_on_player_skill.bind(i))
		moves_box.add_child(btn)
	_update_ult_button(pl)

func _alive_in_tree() -> bool:
	return is_inside_tree() and not is_queued_for_deletion()

func _wait(sec: float) -> bool:
	if not _alive_in_tree():
		return false
	if sec > 0.0:
		await get_tree().create_timer(sec).timeout
	return _alive_in_tree()

func _wait_skippable(sec: float) -> bool:
	if not _alive_in_tree():
		return false
	if _cutscene_skipped or sec <= 0.0:
		return true
	var elapsed: float = 0.0
	while elapsed < sec:
		await get_tree().process_frame
		if not _alive_in_tree():
			return false
		if _cutscene_skipped:
			return true
		if _using_3d():
			if stage_3d.cutscene_active():
				_cutscene_seen_active = true
			elif _cutscene_seen_active:
				_cutscene_skipped = true
				return true
		elapsed += get_process_delta_time()
	return _alive_in_tree()

func _is_stage_tap(event: InputEvent) -> bool:
	if not is_instance_valid(stage):
		return false
	var rect: Rect2 = stage.get_global_rect()
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		return mb.pressed and rect.has_point(mb.global_position)
	if event is InputEventScreenTouch:
		var st_ev: InputEventScreenTouch = event
		return st_ev.pressed and rect.has_point(st_ev.position)
	return false

func _on_stage_gui_input(event: InputEvent) -> void:
	if not _in_cutscene:
		return
	var tapped: bool = (
		(event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
		or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	)
	if tapped:
		_request_cutscene_skip()
		if is_instance_valid(stage):
			stage.accept_event()

func _request_cutscene_skip() -> void:
	if not _in_cutscene or _cutscene_skipped:
		return
	_cutscene_skipped = true
	if _using_3d():
		stage_3d.skip_cutscene()

func _end_cutscene_state() -> void:
	_in_cutscene = false
	_cutscene_skipped = false
	_cutscene_seen_active = false
	if is_instance_valid(_skip_lbl):
		_skip_lbl.visible = false

func _on_player_skill(idx: int) -> void:
	if busy or over:
		return
	busy = true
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
		return
	_refresh_stage()
	if not await _play_kos():
		return
	var f_res: Dictionary = BattleRules.check_faints(pl_team, en_team, pi, ei)
	pi = int(f_res["pi"]); ei = int(f_res["ei"])
	if not await _play_swaps(f_res["events"]):
		return
	if bool(f_res["over"]):
		over = true
		var won: bool = bool(f_res["won"])
		_play_victory("pl" if won else "en")
		_finish_battle(won)
	else:
		BattleRules.apply_oath_locks(pl_team[pi], en_team[ei])
		busy = false
	_refresh_stage()
	_refresh_moves()

func _play_events(events: Array, turn_skills: Dictionary) -> bool:
	var last_actor: String = ""; var last_phase: String = ""
	var did_hit: bool = false; var skipped: bool = false; var used_ult: bool = false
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
			last_actor = actor; last_phase = phase
			did_hit = false; skipped = false; used_ult = false
		var ev_type: String = str(ev["type"])
		if ev_type == "ult":
			used_ult = true
			var ult_hits: Array = []; var followups: Array = []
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
		if int(_fighter_for_side(side)["hp"]) > 0:
			continue
		if _using_3d():
			if not await _wait(stage_3d.play_ko(side)):
				return false
		else:
			var rig: TubbyRig = _rig_for_side(side)
			if is_instance_valid(rig):
				rig.set_expression("ko", 99.0)
			if not await _wait(0.45):
				return false
	return _alive_in_tree()

func _play_swaps(swap_events: Array) -> bool:
	for sw_v in swap_events:
		var sw: Dictionary = sw_v
		log_lbl.text = str(sw["text"])
		var sw_side: String = str(sw.get("side", "en"))
		var new_idx: int = pi if sw_side == "pl" else ei
		if _using_3d():
			var d_sw: float = stage_3d.set_active(sw_side, new_idx)
			_refresh_stage()
			if not await _wait(d_sw):
				return false
		else:
			_refresh_stage()
	return _alive_in_tree()

func _play_victory(winner_side: String) -> void:
	if _using_3d():
		stage_3d.play_victory(winner_side)
	else:
		var rig: TubbyRig = _rig_for_side(winner_side)
		if is_instance_valid(rig):
			rig.play_happy()

func _present_event(ev: Dictionary, turn_skills: Dictionary, after_hit: bool) -> bool:
	var ev_type: String = str(ev["type"])
	var sk: Dictionary = turn_skills.get(str(ev.get("actor", "pl")), {})
	log_lbl.text = str(ev.get("text", ""))
	var ok: bool = true
	match ev_type:
		"hit": ok = await _present_hit(ev, sk)
		"miss", "dodge": ok = await _present_avoid(ev, ev_type, sk)
		"heal": ok = await _present_heal(ev, after_hit)
		"mega": ok = await _present_mega(ev, sk)
		"drain": ok = await _present_drain(ev)
		"thorns": ok = await _present_thorns(ev)
		"skip": ok = await _present_skip(ev)
		"break": ok = await _present_break(ev)
		"status": ok = await _present_status(ev)
		"dot": ok = await _present_dot(ev)
		"regen": ok = await _present_regen(ev)
		"revive": ok = await _present_revive(ev)
		_: ok = await _wait(0.2)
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
	var col: Color = Color("#ffd23f") if big else Color.WHITE
	if _using_3d():
		if not await _wait(stage_3d.play_attack(actor, sk, "hit", crit, big)):
			return false
		_add_disp_hp(target, -idmg)
		_add_disp_energy(target, BattleRules.ENERGY_PER_HIT_TAKEN)
		_pop(target, txt, col, big)
		_refresh_stage()
		return await _wait(_stage_recover_time())
	var actor_rig: TubbyRig = _rig_for_side(actor)
	var target_rig: TubbyRig = _rig_for_side(target)
	if is_instance_valid(actor_rig):
		actor_rig.play_attack()
	var sk_e: int = int(ev.get("skill_e", -1))
	_burst_2d(target, Color("#ffd23f") if sk_e < 0 else Color(GameData.ELEMENTS[sk_e]["c"]), 24, 240.0)
	if is_instance_valid(fx):
		fx.shake(stage, 10.0)
	if is_instance_valid(target_rig):
		target_rig.play_hit()
	_add_disp_hp(target, -idmg)
	_add_disp_energy(target, BattleRules.ENERGY_PER_HIT_TAKEN)
	_pop(target, txt, col, big)
	_refresh_stage()
	return await _wait(0.55)

func _ult_dict_for(actor: String, ult_ev: Dictionary) -> Dictionary:
	var ult: Dictionary = _fighter_for_side(actor).get("ult", {})
	if not ult.is_empty():
		return ult
	var uid: String = str(ult_ev.get("id", ""))
	for v in GameData.ULTS.values():
		if str((v as Dictionary).get("id", "")) == uid:
			return v
	return {}

func _apply_ult_hit_display(hit_ev: Dictionary, ult_col: Color, hit_idx: int) -> void:
	var target: String = str(hit_ev.get("target", "en"))
	var idmg: int = int(hit_ev["dmg"])
	var crit: bool = bool(hit_ev.get("crit", false))
	var txt: String = ("-%d!" if crit else "-%d") % idmg
	var col: Color = Color("#ffd23f") if crit else ult_col.lerp(Color.WHITE, 0.35)
	var off: Vector2 = (
		Vector2(float((hit_idx % 2) * 2 - 1) * 22.0, -float(hit_idx) * 18.0)
		if hit_idx > 0 else Vector2.ZERO
	)
	log_lbl.text = str(hit_ev.get("text", log_lbl.text))
	_add_disp_hp(target, -idmg)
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
		_apply_ult_hit_display(ult_hits[hi] as Dictionary, ult_col, hi)
	var tail: float = maxf(0.0, end_t - prev_t)
	if not _cutscene_skipped and tail > 0.0:
		return await _wait_skippable(tail)
	return _alive_in_tree()

func _present_ult_2d(
	actor: String, target: String, ult_name: String, ult_col: Color, ult_hits: Array
) -> bool:
	if is_instance_valid(fx):
		fx.show_mega_seal(ult_name, ult_col)
	if not await _wait_skippable(0.55):
		return false
	var actor_rig: TubbyRig = _rig_for_side(actor)
	var target_rig: TubbyRig = _rig_for_side(target)
	for hi in range(ult_hits.size()):
		if is_instance_valid(actor_rig):
			actor_rig.play_attack()
		_burst_2d(target, ult_col, 32, 280.0)
		if is_instance_valid(fx):
			fx.shake(stage, 14.0)
		if is_instance_valid(target_rig):
			target_rig.play_hit()
		_apply_ult_hit_display(ult_hits[hi] as Dictionary, ult_col, hi)
		if not _cutscene_skipped and hi + 1 < ult_hits.size():
			if not await _wait_skippable(0.28):
				return false
	if not _cutscene_skipped:
		return await _wait_skippable(0.45)
	return _alive_in_tree()

func _present_ult(
	ult_ev: Dictionary, ult_hits: Array, followups: Array, turn_skills: Dictionary
) -> bool:
	var actor: String = str(ult_ev.get("actor", "pl"))
	var target: String = str(ult_ev.get("target", "en"))
	var ult: Dictionary = _ult_dict_for(actor, ult_ev)
	var ult_name: String = str(ult_ev.get("name", ult.get("n", "Ульта")))
	var ult_col: Color = Color(str(ult.get("col", "#f59e0b")))
	log_lbl.text = str(ult_ev.get("text", ""))
	_set_disp_energy(actor, 0)
	_refresh_stage()
	_in_cutscene = true; _cutscene_skipped = false; _cutscene_seen_active = false
	if is_instance_valid(_skip_lbl):
		_skip_lbl.visible = true
	var ok: bool = (
		await _present_ult_3d(actor, ult, ult_col, ult_hits) if _using_3d()
		else await _present_ult_2d(actor, target, ult_name, ult_col, ult_hits)
	)
	_end_cutscene_state()
	if not ok:
		return false
	for fu_v in followups:
		if not _alive_in_tree():
			return false
		if not await _present_event(fu_v as Dictionary, turn_skills, true):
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
	var actor_rig: TubbyRig = _rig_for_side(actor)
	if is_instance_valid(actor_rig):
		actor_rig.play_attack()
	_pop(target, lbl_txt, Color("#cbd5e1"))
	return await _wait(0.45)

func _present_heal(ev: Dictionary, after_hit: bool) -> bool:
	var side: String = _event_side(ev)
	var is_skill_heal: bool = not after_hit and str(ev.get("who", "a")) == "a"
	var amt: int = int(ev["amount"])
	if _using_3d():
		return await _pop_wait(side, amt, "+%d" % amt, Color("#7dffcf"), stage_3d.play_heal(side, is_skill_heal))
	if is_skill_heal:
		var actor_rig: TubbyRig = _rig_for_side(str(ev.get("actor", "pl")))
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
		fx.show_mega_seal(str(ev["text"]), col)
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

func _present_drain(ev: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var amt: int = int(ev["amount"])
	var d: float = stage_3d.play_drain(actor) if _using_3d() else 0.25
	return await _pop_wait(actor, amt, "+%d" % amt, Color("#7dffcf"), d)

func _present_thorns(ev: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var dmg: int = int(ev["dmg"])
	if not _using_3d() and is_instance_valid(_rig_for_side(actor)):
		_rig_for_side(actor).play_hit()
	var d: float = stage_3d.play_thorns(actor) if _using_3d() else 0.25
	return await _pop_wait(actor, -dmg, "-%d" % dmg, Color("#ff4f6d"), d)

func _present_skip(ev: Dictionary) -> bool:
	var side: String = _event_side(ev)
	return await _wait(stage_3d.play_skip(side, str(ev.get("reason", ""))) if _using_3d() else 0.45)

func _present_break(ev: Dictionary) -> bool:
	var side: String = _event_side(ev)
	_pop(side, "ЗАЩ↓", Color("#fb923c"))
	return await _wait(stage_3d.play_break(side) if _using_3d() else 0.25)

func _present_status(ev: Dictionary) -> bool:
	var side: String = _event_side(ev)
	var st_id: String = str(ev.get("status", ""))
	var d: float = stage_3d.play_status_applied(side, st_id) if _using_3d() else 0.25
	return await _pop_wait(side, 0, str(GameData.STATUS_NAMES.get(st_id, st_id)), Color("#c084fc"), d)

func _dot_status_id(ev: Dictionary, side: String) -> String:
	var st_id: String = str(ev.get("status", ""))
	if st_id != "":
		return st_id
	var cur: String = str(_fighter_for_side(side).get("status", ""))
	if cur == "burn" or cur == "curse":
		return cur
	var curse_name: String = str(GameData.STATUS_NAMES.get("curse", "Проклятие"))
	return "curse" if str(ev.get("text", "")).find(curse_name) != -1 else "burn"

func _present_dot(ev: Dictionary) -> bool:
	var side: String = _event_side(ev)
	var dmg: int = int(ev["dmg"])
	var d: float = stage_3d.play_dot(side, _dot_status_id(ev, side)) if _using_3d() else 0.25
	return await _pop_wait(side, -dmg, "-%d ДОТ" % dmg, Color("#ff4f8b"), d)

func _present_regen(ev: Dictionary) -> bool:
	var side: String = _event_side(ev)
	var amt: int = int(ev["amount"])
	var d: float = stage_3d.play_regen(side) if _using_3d() else 0.2
	return await _pop_wait(side, amt, "+%d" % amt, Color("#7dffcf"), d)

func _present_revive(ev: Dictionary) -> bool:
	var side: String = _event_side(ev)
	if _presenting and _disp_hp.has(side):
		_disp_hp[side] = mini(1, int(_fighter_for_side(side)["max"]))
	_refresh_stage()
	return await _wait(stage_3d.play_revive(side) if _using_3d() else 0.3)

func _finish_battle(won: bool) -> void:
	if is_practice:
		last_result = {}
		log_lbl.text = (
			"ПОБЕДА в тест-бое! (без награды)" if won else "Поражение в тест-бое (без награды)."
		)
		if won:
			_burst_2d("pl", Color("#ffd23f"), 42, 320.0)
		battle_finished.emit(won, 0)
		return
	var player_uids: Array = []
	for f: Dictionary in pl_team:
		var uid: int = int(f["p"].get("uid", 0))
		if uid > 0:
			player_uids.append(uid)
	var enemy_levels: Array = en_team.map(func(f: Dictionary) -> int: return int(f["p"].get("lvl", 1)))
	last_result = GameData.apply_battle_result(won, player_uids, enemy_levels, trial_index)
	var rw: int = int(last_result.get("custard", 0))
	var xp_g: int = int(last_result.get("xp", 0))
	var lvl_txt: String = "" if last_result.get("level_ups", []).is_empty() else " Повышение уровня!"
	if won:
		var hdr: String = (
			"ПОБЕДА В ИСПЫТАНИИ!" if bool(last_result.get("first_clear", false)) else "ПОБЕДА!"
		)
		log_lbl.text = "%s +%d пузи-крема · +%d опыта!%s" % [hdr, rw, xp_g, lvl_txt]
		_burst_2d("pl", Color("#ffd23f"), 42, 320.0)
	else:
		log_lbl.text = "Поражение… +%d пузи-крема · +%d опыта.%s" % [rw, xp_g, lvl_txt]
	battle_finished.emit(won, rw)


class UltButton extends Button:
	const RING_SEGS: int = 48
	const PORTRAIT_R: float = 34.0
	const RING_R: float = 39.5
	const CENTER_Y: float = 47.0

	var ratio: float = 0.0
	var ready_state: bool = false
	var accent_col: Color = Color("#f59e0b")
	var portrait_tex: Texture2D = null

	var _art_path: String = ""
	var _pulse_t: float = 0.0
	var _name_lbl: Label = null
	var _badge_lbl: Label = null
	var _card_sb: StyleBoxFlat = null
	var _pill_sb: StyleBoxFlat = null

	func _ready() -> void:
		custom_minimum_size = Vector2(160.0, 122.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		focus_mode = Control.FOCUS_NONE
		var empty := StyleBoxEmpty.new()
		for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, empty)
		for ck: String in [
			"font_color", "font_hover_color", "font_pressed_color",
			"font_disabled_color", "font_focus_color"
		]:
			add_theme_color_override(ck, Color(0.0, 0.0, 0.0, 0.0))
		_card_sb = StyleBoxFlat.new()
		_card_sb.set_corner_radius_all(16); _card_sb.set_border_width_all(2)
		_pill_sb = StyleBoxFlat.new()
		_pill_sb.set_corner_radius_all(8); _pill_sb.set_border_width_all(1)
		_badge_lbl = _mk_lbl(11, Control.PRESET_TOP_WIDE, 73.0, 91.0)
		_name_lbl = _mk_lbl(12, Control.PRESET_BOTTOM_WIDE, -31.0, -2.0)
		_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_name_lbl.offset_left = 6.0; _name_lbl.offset_right = -6.0
		_name_lbl.add_theme_constant_override("line_spacing", -2)

	func _mk_lbl(sz: int, preset: Control.LayoutPreset, top: float, bot: float) -> Label:
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.set_anchors_preset(preset)
		l.offset_top = top; l.offset_bottom = bot
		l.add_theme_font_size_override("font_size", sz)
		l.add_theme_color_override("font_outline_color", Color("#120822"))
		l.add_theme_constant_override("outline_size", 3)
		add_child(l)
		return l

	func _process(delta: float) -> void:
		if visible and ready_state and not disabled:
			_pulse_t += delta
			queue_redraw()

	func update_state(
		art_path: String, ult_name: String, p_ratio: float, is_ready: bool, col: Color
	) -> void:
		ratio = clampf(p_ratio, 0.0, 1.0)
		ready_state = is_ready
		accent_col = col
		text = ult_name
		if art_path != _art_path:
			_art_path = art_path
			portrait_tex = (
				load(art_path) if (art_path != "" and ResourceLoader.exists(art_path)) else null
			)
		if _name_lbl != null:
			_name_lbl.text = ult_name
			_name_lbl.add_theme_color_override(
				"font_color", Color("#ffe57f") if ready_state else Color("#cbd5e1")
			)
		if _badge_lbl != null:
			_badge_lbl.text = "Q" if ready_state else "%d%%" % int(round(ratio * 100.0))
			_badge_lbl.add_theme_color_override(
				"font_color", Color("#ffd23f") if ready_state else Color("#e2e8f0")
			)
		queue_redraw()

	func _draw() -> void:
		var pulse: float = (0.5 + 0.5 * sin(_pulse_t * 5.0)) if (ready_state and not disabled) else 0.0
		var hov: float = 0.08 if (is_hovered() and not disabled) else 0.0
		_card_sb.bg_color = Color(0.11 + hov, 0.07 + hov, 0.21 + hov, 0.90)
		_card_sb.border_color = (
			accent_col.lerp(Color("#ffd23f"), 0.35 + pulse * 0.35)
			if ready_state else Color(0.42, 0.32, 0.65, 0.60)
		)
		draw_style_box(_card_sb, Rect2(Vector2.ZERO, size))
		var c := Vector2(size.x * 0.5, CENTER_Y)
		if ready_state and not disabled:
			var g1 := Color(accent_col.r, accent_col.g, accent_col.b, 0.22 + pulse * 0.28)
			var g2 := Color(1.0, 0.9, 0.45, 0.4 + pulse * 0.4)
			draw_arc(c, RING_R + 4.0 + pulse * 3.0, 0.0, TAU, RING_SEGS, g1, 5.5, true)
			draw_arc(c, RING_R + 2.0, 0.0, TAU, RING_SEGS, g2, 2.0, true)
		draw_circle(c, PORTRAIT_R + 1.0, Color(0.07, 0.04, 0.14, 1.0))
		if portrait_tex != null:
			var pts := PackedVector2Array(); var uvs := PackedVector2Array()
			pts.resize(RING_SEGS); uvs.resize(RING_SEGS)
			for i in RING_SEGS:
				var a: float = TAU * float(i) / float(RING_SEGS)
				var ca: float = cos(a); var sa: float = sin(a)
				pts[i] = c + Vector2(ca, sa) * PORTRAIT_R
				uvs[i] = Vector2(0.5 + ca * 0.33, 0.34 + sa * 0.33)
			var tint: Color = Color.WHITE if ready_state else Color(0.62, 0.58, 0.72, 1.0)
			draw_polygon(pts, PackedColorArray([tint]), uvs, portrait_tex)
		else:
			draw_circle(c, PORTRAIT_R, accent_col.darkened(0.45))
		draw_arc(c, PORTRAIT_R, 0.0, TAU, RING_SEGS, Color(0.14, 0.09, 0.26, 0.95), 2.5, true)
		draw_arc(c, RING_R, 0.0, TAU, RING_SEGS, Color(0.08, 0.05, 0.16, 0.92), 6.0, true)
		if ratio > 0.005:
			var end_a: float = -PI * 0.5 + TAU * ratio
			var segs: int = maxi(8, int(float(RING_SEGS) * ratio))
			var col: Color = accent_col.lerp(Color("#ffd23f"), 0.35) if ready_state else accent_col
			draw_arc(c, RING_R, -PI * 0.5, end_a, segs, col, 5.5, true)
			draw_arc(c, RING_R, -PI * 0.5, end_a, segs, col.lightened(0.45), 2.0, true)
			draw_circle(c + Vector2(cos(end_a), sin(end_a)) * RING_R, 3.2, Color.WHITE)
		if ready_state and not disabled:
			for k in 4:
				var sa: float = _pulse_t * 1.4 + float(k) * PI * 0.5
				var sp: Vector2 = c + Vector2(cos(sa), sin(sa)) * (RING_R + 2.5)
				draw_circle(sp, 2.4 + pulse * 1.1, Color(1.0, 0.95, 0.75, 0.85))
		_pill_sb.bg_color = Color(0.12, 0.07, 0.24, 0.96)
		_pill_sb.border_color = Color("#ffd23f") if ready_state else Color(0.5, 0.4, 0.75, 0.8)
		draw_style_box(_pill_sb, Rect2(c.x - 22.0, 74.0, 44.0, 17.0))
