class_name BattleArena
extends VBoxContainer

signal battle_finished(won: bool, reward: int)

const MEGA_COLORS: Dictionary = {
	"m_immortal": "#9333ea",
	"m_summon": "#3b82f6",
	"m_oath": "#f59e0b",
	"m_eclipse": "#7c3aed",
	"m_mirror": "#00e5ff",
	"m_time": "#22d3ee",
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
var log_lbl: Label
var moves_box: GridContainer

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _bg_2d: ColorRect
var _is_3d: bool = true
var _visuals_built: bool = false
var _presenting: bool = false
var _disp_hp: Dictionary = {}


func _ready() -> void:
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_stage_height):
		vp.size_changed.connect(_update_stage_height)
	_update_stage_height()


func _exit_tree() -> void:
	_clear_disp_hp()
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_update_stage_height):
		vp.size_changed.disconnect(_update_stage_height)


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
		pl_team.append(BattleRules.make_fighter(u))
	for u in enemy_units:
		en_team.append(BattleRules.make_fighter(u))
	pi = 0
	ei = 0
	busy = false
	over = false
	is_practice = practice
	_clear_disp_hp()
	if pl_team.is_empty() or en_team.is_empty():
		over = true
		return
	BattleRules.apply_oath_locks(pl_team[pi], en_team[ei])
	_sync_visuals_to_state()
	_refresh_stage()
	log_lbl.text = "Бой начался! Вперёд, %s!" % pl_team[pi]["p"]["name"]
	_refresh_moves()


func _build_ui() -> void:
	stage = Control.new()
	stage.custom_minimum_size = Vector2(0.0, STAGE_HEIGHT_MIN)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	stage.resized.connect(_layout_2d_rigs)
	add_child(stage)

	var en_plate: Dictionary = _add_hp_plate(true, Color("#f43f5e"))
	en_hp_lbl = en_plate["label"]
	en_bar = en_plate["bar"]
	var pl_plate: Dictionary = _add_hp_plate(false, Color("#22c55e"))
	pl_hp_lbl = pl_plate["label"]
	pl_bar = pl_plate["bar"]

	_rebuild_visuals(true)

	log_lbl = Label.new()
	log_lbl.text = "Нажми «Начать бой» или выбери Высш. легу для тест-боя!"
	log_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_lbl.add_theme_font_size_override("font_size", 18)
	add_child(log_lbl)

	moves_box = GridContainer.new()
	moves_box.columns = 2
	moves_box.add_theme_constant_override("h_separation", 10)
	moves_box.add_theme_constant_override("v_separation", 10)
	add_child(moves_box)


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
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT if is_enemy else Control.PRESET_BOTTOM_LEFT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if is_enemy else Control.GROW_DIRECTION_END
	panel.grow_vertical = Control.GROW_DIRECTION_END if is_enemy else Control.GROW_DIRECTION_BEGIN
	if is_enemy:
		panel.offset_right = -18.0
		panel.offset_top = 14.0
	else:
		panel.offset_left = 18.0
		panel.offset_bottom = -14.0
	stage.add_child(panel)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 18)
	if is_enemy:
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(lbl)

	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = Vector2(280.0, 18.0)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _flat_box(Color(0.06, 0.03, 0.13, 0.9), 6))
	bar.add_theme_stylebox_override("fill", _flat_box(fill_col, 6))
	vb.add_child(bar)
	return {"label": lbl, "bar": bar}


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
	for n in [stage_3d, _bg_2d, pl_rig, en_rig]:
		if is_instance_valid(n):
			if n.get_parent() == stage:
				stage.remove_child(n)
			n.queue_free()
	stage_3d = null
	_bg_2d = null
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
		_bg_2d = ColorRect.new()
		_bg_2d.set_anchors_preset(Control.PRESET_FULL_RECT)
		_bg_2d.color = Color("#241442")
		_bg_2d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(_bg_2d)
		stage.move_child(_bg_2d, 0)
		pl_rig = TubbyRig.new()
		en_rig = TubbyRig.new()
		stage.add_child(pl_rig)
		stage.add_child(en_rig)
		stage.move_child(pl_rig, 1)
		stage.move_child(en_rig, 2)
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


func _shown_hp(side: String) -> int:
	if _presenting and _disp_hp.has(side):
		return int(_disp_hp[side])
	return int(_fighter_for_side(side)["hp"])


func _add_disp_hp(side: String, delta: int) -> void:
	if not _presenting or not _disp_hp.has(side):
		return
	var max_hp: int = int(_fighter_for_side(side)["max"])
	_disp_hp[side] = clampi(int(_disp_hp[side]) + delta, 0, max_hp)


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


func _pop(side: String, txt: String, col: Color = Color.WHITE, big: bool = false) -> void:
	if is_instance_valid(fx):
		fx.pop_text(_anchor_pos(side), txt, col, big)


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
	lbl.text = "%s (%s) · %d/%d HP%s" % [
		f["p"]["name"], rar, hp_val, f["max"], _format_status(f)
	]
	bar.max_value = f["max"]
	bar.value = hp_val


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


func _refresh_moves() -> void:
	for c in moves_box.get_children():
		c.queue_free()
	if over or pl_team.is_empty():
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


func _alive_in_tree() -> bool:
	return is_inside_tree() and not is_queued_for_deletion()


func _wait(sec: float) -> bool:
	if not _alive_in_tree():
		return false
	if sec <= 0.0:
		return true
	await get_tree().create_timer(sec).timeout
	return _alive_in_tree()


func _on_player_skill(idx: int) -> void:
	if busy or over:
		return
	busy = true
	_refresh_moves()
	var pl: Dictionary = pl_team[pi]
	var en: Dictionary = en_team[ei]
	var e_idx: int = BattleRules.choose_ai_skill(en, pl, _rng)
	var turn_skills: Dictionary = {"pl": pl["skills"][idx], "en": en["skills"][e_idx]}
	_disp_hp = {"pl": int(pl["hp"]), "en": int(en["hp"])}
	_presenting = true
	var events: Array = BattleRules.resolve_turn(pl, en, idx, e_idx, _rng)
	var events_ok: bool = await _play_events(events, turn_skills)
	_clear_disp_hp()
	if not events_ok:
		return
	_refresh_stage()
	if not await _play_kos():
		return
	var f_res: Dictionary = BattleRules.check_faints(pl_team, en_team, pi, ei)
	pi = int(f_res["pi"])
	ei = int(f_res["ei"])
	if not await _play_swaps(f_res["events"]):
		return
	if bool(f_res["over"]):
		over = true
		var won: bool = bool(f_res["won"])
		_play_victory("pl" if won else "en")
		_finish_battle(won)
		_refresh_stage()
		_refresh_moves()
	else:
		BattleRules.apply_oath_locks(pl_team[pi], en_team[ei])
		busy = false
		_refresh_stage()
		_refresh_moves()


func _play_events(events: Array, turn_skills: Dictionary) -> bool:
	var last_actor: String = ""
	var last_phase: String = ""
	var actor_did_hit: bool = false
	for ev_v in events:
		if not _alive_in_tree():
			return false
		var ev: Dictionary = ev_v
		var actor: String = str(ev.get("actor", "pl"))
		var phase: String = str(ev.get("phase", "skill"))
		if actor != last_actor or phase != last_phase:
			last_actor = actor
			last_phase = phase
			actor_did_hit = false
		if not await _present_event(ev, turn_skills, actor_did_hit):
			return false
		if str(ev["type"]) == "hit":
			actor_did_hit = true
		_refresh_stage()
	return _alive_in_tree()


func _play_kos() -> bool:
	for side: String in ["en", "pl"]:
		var f: Dictionary = _fighter_for_side(side)
		if int(f["hp"]) > 0:
			continue
		if _using_3d():
			var d_ko: float = stage_3d.play_ko(side)
			if not await _wait(d_ko):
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


func _present_hit(ev: Dictionary, sk: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var target: String = str(ev.get("target", "en"))
	var idmg: int = int(ev["dmg"])
	var crit: bool = bool(ev.get("crit", false))
	var mult: float = float(ev.get("mult", 1.0))
	var big: bool = crit or mult > 1.2
	var txt: String = ("-%d!" if crit else "-%d") % idmg
	var col: Color = Color("#ffd23f") if big else Color.WHITE
	if _using_3d():
		var d: float = stage_3d.play_attack(actor, sk, "hit", crit, big)
		if not await _wait(d):
			return false
		_add_disp_hp(target, -idmg)
		_pop(target, txt, col, big)
		_refresh_stage()
		return await _wait(_stage_recover_time())
	var actor_rig: TubbyRig = _rig_for_side(actor)
	var target_rig: TubbyRig = _rig_for_side(target)
	if is_instance_valid(actor_rig):
		actor_rig.play_attack()
	var sk_e: int = int(ev.get("skill_e", -1))
	var e_col: Color = Color("#ffd23f") if sk_e < 0 else Color(GameData.ELEMENTS[sk_e]["c"])
	_burst_2d(target, e_col, 24, 240.0)
	if is_instance_valid(fx):
		fx.shake(stage, 10.0)
	if is_instance_valid(target_rig):
		target_rig.play_hit()
	_add_disp_hp(target, -idmg)
	_pop(target, txt, col, big)
	_refresh_stage()
	return await _wait(0.55)


func _present_avoid(ev: Dictionary, ev_type: String, sk: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var target: String = str(ev.get("target", "en"))
	var lbl_txt: String = "ПРОМАХ" if ev_type == "miss" else "УКЛОН"
	if _using_3d():
		var d: float = stage_3d.play_attack(actor, sk, ev_type, false, false)
		if not await _wait(d):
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
	var amt_txt: String = "+%d" % amt
	_add_disp_hp(side, amt)
	if _using_3d():
		var d: float = stage_3d.play_heal(side, is_skill_heal)
		_pop(side, amt_txt, Color("#7dffcf"))
		_refresh_stage()
		return await _wait(d)
	if is_skill_heal:
		var actor_rig: TubbyRig = _rig_for_side(str(ev.get("actor", "pl")))
		if is_instance_valid(actor_rig):
			actor_rig.play_attack()
		_burst_2d(side, Color("#22c55e"), 18, 160.0)
	_pop(side, amt_txt, Color("#7dffcf"))
	_refresh_stage()
	return await _wait(0.55 if is_skill_heal else 0.25)


func _present_mega(ev: Dictionary, sk: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var target: String = str(ev.get("target", "en"))
	var mid: String = str(ev.get("id", ""))
	var col: Color = Color(str(MEGA_COLORS.get(mid, "#a855f7")))
	if is_instance_valid(fx):
		fx.show_mega_seal(str(ev["text"]), col)
	if mid == "m_eclipse" and _using_3d():
		var d_abs: float = stage_3d.play_attack(actor, sk, "absorb", false, false)
		if not await _wait(d_abs):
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
		var owner_side: String = actor if mid == "m_summon" else target
		return await _wait(stage_3d.play_mega(owner_side, mid, col))
	return await _wait(0.45)


func _present_drain(ev: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var amt: int = int(ev["amount"])
	_add_disp_hp(actor, amt)
	_pop(actor, "+%d" % amt, Color("#7dffcf"))
	_refresh_stage()
	return await _wait(stage_3d.play_drain(actor) if _using_3d() else 0.25)


func _present_thorns(ev: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var dmg: int = int(ev["dmg"])
	_add_disp_hp(actor, -dmg)
	_pop(actor, "-%d" % dmg, Color("#ff4f6d"))
	_refresh_stage()
	if _using_3d():
		return await _wait(stage_3d.play_thorns(actor))
	var actor_rig: TubbyRig = _rig_for_side(actor)
	if is_instance_valid(actor_rig):
		actor_rig.play_hit()
	return await _wait(0.25)


func _present_skip(ev: Dictionary) -> bool:
	var side: String = _event_side(ev)
	return await _wait(
		stage_3d.play_skip(side, str(ev.get("reason", ""))) if _using_3d() else 0.45
	)


func _present_break(ev: Dictionary) -> bool:
	var side: String = _event_side(ev)
	_pop(side, "ЗАЩ↓", Color("#fb923c"))
	return await _wait(stage_3d.play_break(side) if _using_3d() else 0.25)


func _present_status(ev: Dictionary) -> bool:
	var side: String = _event_side(ev)
	var st_id: String = str(ev.get("status", ""))
	_pop(side, str(GameData.STATUS_NAMES.get(st_id, st_id)), Color("#c084fc"))
	_refresh_stage()
	return await _wait(stage_3d.play_status_applied(side, st_id) if _using_3d() else 0.25)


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
	_add_disp_hp(side, -dmg)
	_pop(side, "-%d ДОТ" % dmg, Color("#ff4f8b"))
	_refresh_stage()
	return await _wait(
		stage_3d.play_dot(side, _dot_status_id(ev, side)) if _using_3d() else 0.25
	)


func _present_regen(ev: Dictionary) -> bool:
	var side: String = _event_side(ev)
	var amt: int = int(ev["amount"])
	_add_disp_hp(side, amt)
	_pop(side, "+%d" % amt, Color("#7dffcf"))
	_refresh_stage()
	return await _wait(stage_3d.play_regen(side) if _using_3d() else 0.2)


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
	var lvl_txt: String = (
		"" if last_result.get("level_ups", []).is_empty() else " Повышение уровня!"
	)
	if won:
		var hdr: String = (
			"ПОБЕДА В ИСПЫТАНИИ!" if bool(last_result.get("first_clear", false)) else "ПОБЕДА!"
		)
		log_lbl.text = "%s +%d пузи-крема · +%d опыта!%s" % [hdr, rw, xp_g, lvl_txt]
		_burst_2d("pl", Color("#ffd23f"), 42, 320.0)
	else:
		log_lbl.text = "Поражение… +%d пузи-крема · +%d опыта.%s" % [rw, xp_g, lvl_txt]
	battle_finished.emit(won, rw)
