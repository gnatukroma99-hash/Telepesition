class_name BattlePresenter
extends RefCounted
## Presents BattleRules turn events, KOs, swaps, Mega-Passive cut-ins, and Supreme Legend
## ult cutscenes on behalf of BattleArena (3D BattleStage3D or 2D TubbyRig + FXManager).

signal quip_shown(side: String, text: String)

const MEGA_COLORS: Dictionary = {
	"m_immortal": "#9333ea", "m_summon": "#3b82f6", "m_oath": "#f59e0b",
	"m_eclipse": "#7c3aed", "m_mirror": "#00e5ff", "m_time": "#22d3ee",
}
const BEAM_SKILLS: Array[String] = ["bolt_hit", "light_hit"]

var last_2d_hitstop_dur: float = 0.0
var quip_count: int = 0
var quip_bubbles: Dictionary = {}

var _a: BattleArena
var _magic_fx_2d: MagicProjectile2D = null


class MagicProjectile2D:
	extends Node2D
	const INK: Color = Color("#231338")
	var _active: bool = false
	var _from: Vector2 = Vector2.ZERO
	var _to: Vector2 = Vector2.ZERO
	var _col: Color = Color("#7c5cff")
	var _is_beam: bool = false
	var _elapsed: float = 0.0
	var _dur: float = 0.20

	func launch(from_pt: Vector2, to_pt: Vector2, col: Color, is_beam: bool, dur: float) -> void:
		_from = from_pt
		_to = to_pt
		_col = col
		_is_beam = is_beam
		_elapsed = 0.0
		_dur = maxf(0.08, dur)
		_active = true
		visible = true
		z_index = 20
		set_process(true)
		queue_redraw()

	func stop() -> void:
		_active = false
		visible = false
		set_process(false)

	func _process(delta: float) -> void:
		if not _active:
			return
		_elapsed += minf(delta, 0.05)
		if _elapsed >= _dur + 0.06:
			stop()
			return
		queue_redraw()

	func _draw() -> void:
		if not _active:
			return
		var u: float = clampf(_elapsed / _dur, 0.0, 1.0)
		var fade: float = clampf(1.0 - maxf(0.0, (_elapsed - _dur) / 0.06), 0.0, 1.0)
		var c_fill := Color(_col.r, _col.g, _col.b, fade)
		var c_core := Color(1.0, 1.0, 1.0, 0.92 * fade)
		var c_ink := Color(INK.r, INK.g, INK.b, 0.95 * fade)
		if _is_beam:
			var tip: Vector2 = _from.lerp(_to, clampf(u * 1.35, 0.05, 1.0))
			var pts: PackedVector2Array = PackedVector2Array([_from, tip])
			var dir: Vector2 = (tip - _from)
			if dir.length() > 12.0:
				var perp: Vector2 = Vector2(-dir.y, dir.x).normalized()
				pts = PackedVector2Array([
					_from,
					_from.lerp(tip, 0.25) + perp * 7.0,
					_from.lerp(tip, 0.55) - perp * 6.0,
					_from.lerp(tip, 0.80) + perp * 5.0,
					tip,
				])
			draw_polyline(pts, c_ink, 20.0, true)
			draw_polyline(pts, c_fill, 13.0, true)
			draw_polyline(pts, c_core, 5.5, true)
			draw_circle(tip, 14.0, c_ink)
			draw_circle(tip, 10.5, c_fill)
			draw_circle(tip, 5.0, c_core)
			return
		var cur: Vector2 = _arc_pt(u)
		for k in range(1, 5):
			var tu: float = maxf(0.0, u - float(k) * 0.07)
			var tp: Vector2 = _arc_pt(tu)
			var tr: float = (14.0 - float(k) * 2.5)
			var ta: float = (0.75 - float(k) * 0.16) * fade
			draw_circle(tp, tr + 2.5, Color(INK.r, INK.g, INK.b, ta))
			draw_circle(tp, tr, Color(_col.r, _col.g, _col.b, ta))
		draw_circle(cur, 21.0, c_ink)
		draw_circle(cur, 16.5, c_fill)
		draw_circle(cur + Vector2(-4.0, -4.0), 6.5, c_core)

	func _arc_pt(u: float) -> Vector2:
		return _from.lerp(_to, u) + Vector2(0.0, -sin(u * PI) * 28.0)


func _init(arena: BattleArena) -> void:
	_a = arena


func pop_num(
	side: String, txt: String, kind: String = "damage",
	big: bool = false, off: Vector2 = Vector2.ZERO
) -> void:
	if not is_instance_valid(_a.fx):
		return
	# A bound method, not a lambda: a lambda that captured the arena prints «Lambda capture ... was
	# freed» when the battle closes while a number is still flying; a bound method just turns invalid.
	_a.fx.pop_number(_anchor_at.bind(side, off), txt, kind, big)


## Live screen point of a floating number; null keeps the number in place once the battle is gone.
func _anchor_at(side: String, off: Vector2) -> Variant:
	if not is_instance_valid(_a) or not _a.is_inside_tree():
		return null
	return _a._anchor_pos(side) + off


func add_hit_trauma(
	target_side: String, dmg: int, crit: bool = false, big: bool = false
) -> void:
	if not is_instance_valid(_a.fx):
		return
	var max_hp: int = maxi(1, int(_a._fighter(target_side).get("max", 1)))
	var frac: float = clampf(float(dmg) / float(max_hp), 0.0, 1.0)
	var base: float = clampf(
		0.10 + frac * 0.50 + (0.14 if crit else (0.06 if big else 0.0)), 0.10, 0.52
	)
	_a.fx.add_trauma(base * (0.55 if _a._using_3d() else 1.0))


func burst_2d_element(side: String, element_id: int, amount: int = -1) -> void:
	if not _a._using_3d() and is_instance_valid(_a.fx):
		if element_id >= 0 and element_id < GameData.ELEMENTS.size():
			_a.fx.burst_element(_a._anchor_pos(side), element_id, amount)
		else:
			_a.fx.burst(_a._anchor_pos(side), UiTokens.GOLD, 24 if amount < 0 else amount, 240.0)


func burst_2d_plain(side: String, col: Color, amount: int, speed: float) -> void:
	if not _a._using_3d() and is_instance_valid(_a.fx):
		_a.fx.burst(_a._anchor_pos(side), col, amount, speed)


func clear_2d_fx() -> void:
	clear_quips()
	if is_instance_valid(_magic_fx_2d):
		_magic_fx_2d.stop()
		if _magic_fx_2d.get_parent() != null:
			_magic_fx_2d.get_parent().remove_child(_magic_fx_2d)
		_magic_fx_2d.queue_free()
	_magic_fx_2d = null


func update_2d_gaze() -> void:
	if _a._using_3d() or not is_instance_valid(_a.pl_rig) or not is_instance_valid(_a.en_rig):
		return
	_a.pl_rig.look_at_point(_a.en_rig.global_position)
	_a.en_rig.look_at_point(_a.pl_rig.global_position)


func prepare_quips() -> void:
	clear_quips()
	quip_count = 0
	if not is_instance_valid(_a.stage):
		return
	for side: String in ["pl", "en"]:
		if is_instance_valid(quip_bubbles.get(side)):
			continue
		var bubble: QuipBubble = QuipBubble.new()
		bubble.name = "Quip_" + side
		_a.stage.add_child(bubble)
		quip_bubbles[side] = bubble


func clear_quips() -> void:
	for bubble: QuipBubble in quip_bubbles.values():
		if is_instance_valid(bubble):
			bubble.clear()


func show_quip(quip: Dictionary) -> bool:
	var side: String = str(quip.get("side", ""))
	if side not in ["pl", "en"] or not _a.is_active() or not _a.is_visible_in_tree():
		return false
	if _a.is_paused() or _a._in_cutscene or _a._shown_hp(side) <= 0:
		return false
	var bubble: QuipBubble = quip_bubbles.get(side)
	if not is_instance_valid(bubble):
		return false
	var active_index: int = _a.pi if side == "pl" else _a.ei
	var avoid: Array[Control] = [_a.pl_plate, _a.en_plate, _a.turn_indicator]
	bubble.say(str(quip.get("text", "")), _a._compact,
		_quip_anchor.bind(side, active_index), avoid)
	quip_count += 1
	quip_shown.emit(side, bubble.text)
	return true


func _quip_anchor(side: String, active_index: int) -> Variant:
	if not is_instance_valid(_a) or not _a._alive_in_tree() or not _a.is_active():
		return null
	if active_index != (_a.pi if side == "pl" else _a.ei) or _a._shown_hp(side) <= 0:
		return null
	if _a._using_3d():
		var lift: float = 12.0 if _a._compact else 24.0
		return _a.stage_3d.screen_point(side, "head") - Vector2(0.0, lift)
	if not is_instance_valid(_a._rig(side)):
		return null
	var point: Vector2 = _a._rig(side).anchor_position("head")
	var top: float = _a.stage.global_position.y + _a.fighter_stage_rect(side).position.y
	point.y = minf(point.y, top)
	return point


func play_events(events: Array, turn_skills: Dictionary, quip: Dictionary = {}) -> bool:
	var last_actor: String = ""
	var last_phase: String = ""
	var did_hit: bool = false
	var skipped: bool = false
	var used_ult: bool = false
	var i: int = 0
	while i < events.size():
		if not _a._alive_in_tree():
			return false
		var ev: Dictionary = events[i]
		var actor: String = str(ev.get("actor", "pl"))
		var phase: String = str(ev.get("phase", "skill"))
		if actor != last_actor or phase != last_phase:
			if last_phase == "skill" and last_actor != "" and not skipped and not used_ult:
				_a._add_disp_energy(last_actor, BattleRules.ENERGY_PER_ACTION)
				_a._refresh_stage()
			last_actor = actor
			last_phase = phase
			did_hit = false
			skipped = false
			used_ult = false
			if phase == "skill":
				_a._set_turn_state("enemy" if actor == "en" else "player", false)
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
			_a._refresh_stage()
			continue
		if not await _present_event(ev, turn_skills, did_hit):
			return false
		if i == int(quip.get("index", -1)):
			show_quip(quip)
		if ev_type == "hit":
			did_hit = true
		elif ev_type == "skip":
			skipped = true
		_a._refresh_stage()
		i += 1
	if last_phase == "skill" and last_actor != "" and not skipped and not used_ult:
		_a._add_disp_energy(last_actor, BattleRules.ENERGY_PER_ACTION)
		_a._refresh_stage()
	return _a._alive_in_tree()


func play_kos() -> bool:
	for side: String in ["en", "pl"]:
		if int(_a._fighter(side)["hp"]) > 0:
			continue
		var bubble: QuipBubble = quip_bubbles.get(side)
		if is_instance_valid(bubble):
			bubble.clear()
		Sfx.play("faint")
		if side == "pl":
			Settings.vibrate(40)
		var ko_name: String = GameData.display_name(_a._fighter(side)["p"])
		_a._push_log("%s выбывает из боя!" % ko_name, "ko")
		if _a._using_3d():
			if not await _a._wait(_a.stage_3d.play_ko(side)):
				return false
		else:
			var d_ko: float = 0.45
			var rig: TubbyRig = _a._rig(side)
			if is_instance_valid(rig):
				rig.set_status_look("")
				d_ko = rig.play_ko()
			if not await _a._wait(d_ko):
				return false
	return _a._alive_in_tree()


func play_swaps(swap_events: Array) -> bool:
	for sw_v in swap_events:
		var sw: Dictionary = sw_v
		_a._push_log(str(sw["text"]), "ko")
		var sw_side: String = str(sw.get("side", "en"))
		if _a._using_3d():
			var d_sw: float = _a.stage_3d.set_active(sw_side, _a.pi if sw_side == "pl" else _a.ei)
			_a._refresh_stage()
			_a._layout_plates(sw_side)
			if not await _a._wait(d_sw):
				return false
		else:
			_a._refresh_stage()
			_a._layout_plates(sw_side)
			var rig: TubbyRig = _a._rig(sw_side)
			var d_enter: float = 0.35
			if is_instance_valid(rig):
				d_enter = rig.play_enter(-1.0 if sw_side == "pl" else 1.0)
			update_2d_gaze()
			if not await _a._wait(d_enter):
				return false
	return _a._alive_in_tree()


func play_victory(winner_side: String, level_ups: Array) -> float:
	if not level_ups.is_empty():
		Sfx.play("level_up")
	var lu_by_uid: Dictionary = {}
	for entry_v in level_ups:
		var entry: Dictionary = entry_v
		lu_by_uid[int(entry.get("uid", 0))] = int(entry.get("to", 0))
	var lu_indices: Array[int] = []
	var active_to_lvl: int = 0
	for i in range(_a.pi, _a.pl_team.size()):
		var uid: int = int((_a.pl_team[i]["p"] as Dictionary).get("uid", 0))
		if uid > 0 and lu_by_uid.has(uid):
			lu_indices.append(i)
			if i == _a.pi:
				active_to_lvl = int(lu_by_uid[uid])
	if _a._using_3d():
		_a.stage_3d.play_victory(winner_side, lu_indices)
		if winner_side != "pl" and not lu_indices.is_empty():
			_a.stage_3d.play_level_up(lu_indices)
	else:
		var pl_leveled: bool = _a.pi in lu_indices
		var win_rig: TubbyRig = _a._rig(winner_side)
		if is_instance_valid(win_rig):
			win_rig.play_happy(3 if (winner_side == "pl" and pl_leveled) else 2)
		if pl_leveled and is_instance_valid(_a.pl_rig):
			if winner_side != "pl":
				_a.pl_rig.play_happy(3)
			burst_2d_plain("pl", UiTokens.GOLD, 24, 220.0)
	if active_to_lvl > 0:
		pop_num("pl", "Ур. %d!" % active_to_lvl, "heal", true)
	return 0.95 if not lu_indices.is_empty() else 0.55


static func event_log_kind(ev: Dictionary) -> String:
	var ev_type: String = str(ev["type"])
	var kind: String = "normal"
	if ev_type == "hit":
		var mult: float = float(ev.get("mult", 1.0))
		if bool(ev.get("crit", false)):
			kind = "crit"
		elif mult >= 1.5:
			kind = "super"
		elif mult <= 0.6:
			kind = "weak"
	elif ev_type in ["heal", "drain", "regen", "revive"]:
		kind = "heal"
	elif ev_type == "ult" or ev_type == "mega":
		kind = "ult"
	return kind


static func hit_number_kind(ev: Dictionary) -> String:
	if bool(ev.get("crit", false)):
		return "crit"
	var mult: float = float(ev.get("mult", 1.0))
	if mult >= 1.5:
		return "effective"
	if mult <= 0.6:
		return "weak"
	return "damage"


func _present_event(ev: Dictionary, turn_skills: Dictionary, after_hit: bool) -> bool:
	var ev_type: String = str(ev["type"])
	var sk: Dictionary = turn_skills.get(str(ev.get("actor", "pl")), {})
	_a._push_log(str(ev.get("text", "")), event_log_kind(ev))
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
			var d: float = _a.stage_3d.play_drain(a) if _a._using_3d() else 0.25
			ok = await _pop_wait(a, int(ev["amount"]), "+%d" % int(ev["amount"]), "heal", d)
		"thorns":
			var a: String = str(ev.get("actor", "pl"))
			var tdmg: int = int(ev["dmg"])
			_play_impact(-1, false)
			if not _a._using_3d() and is_instance_valid(_a._rig(a)):
				_a._rig(a).play_hit(0.0)
			add_hit_trauma(a, tdmg, false, false)
			var d: float = _a.stage_3d.play_thorns(a) if _a._using_3d() else 0.25
			ok = await _pop_wait(a, -tdmg, "-%d" % tdmg, "damage", d)
		"skip":
			var s: String = _event_side(ev)
			var d: float = (
				_a.stage_3d.play_skip(s, str(ev.get("reason", ""))) if _a._using_3d() else 0.45
			)
			ok = await _a._wait(d)
		"break":
			var s: String = _event_side(ev)
			pop_num(s, "-ЗАЩ", "status")
			ok = await _a._wait(_a.stage_3d.play_break(s) if _a._using_3d() else 0.25)
		"status":
			var s: String = _event_side(ev)
			var st_id: String = str(ev.get("status", ""))
			var d: float = _a.stage_3d.play_status_applied(s, st_id) if _a._using_3d() else 0.25
			var st_ru: String = str(GameData.STATUS_NAMES.get(st_id, st_id))
			ok = await _pop_wait(s, 0, st_ru, "status", d)
		"dot":
			var s: String = _event_side(ev)
			var ddmg: int = int(ev["dmg"])
			var d: float = _a.stage_3d.play_dot(s, _dot_status_id(ev, s)) if _a._using_3d() else 0.25
			ok = await _pop_wait(s, -ddmg, "-%d" % ddmg, "damage", d)
		"regen":
			var s: String = _event_side(ev)
			var d: float = _a.stage_3d.play_regen(s) if _a._using_3d() else 0.2
			ok = await _pop_wait(s, int(ev["amount"]), "+%d" % int(ev["amount"]), "heal", d)
		"revive":
			var s: String = _event_side(ev)
			Sfx.play("heal")
			_a._set_disp_hp_revive(s)
			_a._refresh_stage()
			ok = await _a._wait(_a.stage_3d.play_revive(s) if _a._using_3d() else 0.3)
		_:
			ok = await _a._wait(0.2)
	return ok


func _pop_wait(side: String, delta: int, txt: String, kind: String, dur: float) -> bool:
	if kind == "heal":
		Sfx.play("heal")
	if delta != 0:
		_a._add_disp_hp(side, delta)
	pop_num(side, txt, kind)
	_a._refresh_stage()
	return await _a._wait(dur)


static func _play_impact(element: int, crit: bool) -> void:
	var id: String = "hit"
	if crit:
		id = "crit"
	elif element >= 0 and element < GameData.ELEMENTS.size():
		id += "_" + str(GameData.ELEMENTS[element]["id"])
	Sfx.play(id)
	Settings.vibrate(40 if crit else 20)


func _present_hit(ev: Dictionary, sk: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var target: String = str(ev.get("target", "en"))
	var idmg: int = int(ev["dmg"])
	var crit: bool = bool(ev.get("crit", false))
	var mult: float = float(ev.get("mult", 1.0))
	var big: bool = crit or mult >= 1.5
	var txt: String = ("-%d!" if crit else "-%d") % idmg
	var kind: String = hit_number_kind(ev)
	if _a._using_3d():
		if not await _a._wait(_a.stage_3d.play_attack(actor, sk, "hit", crit, big)):
			return false
		_play_impact(int(ev.get("skill_e", sk.get("e", -1))), crit)
		_a._add_disp_hp(target, -idmg)
		_a._add_disp_energy(target, BattleRules.ENERGY_PER_HIT_TAKEN)
		add_hit_trauma(target, idmg, crit, big)
		pop_num(target, txt, kind, big)
		_a._refresh_stage()
		return await _a._wait(_a._stage_recover_time())
	return await _present_hit_2d(actor, target, sk, ev, idmg, crit, big, txt, kind)


func _present_hit_2d(
	actor: String, target: String, sk: Dictionary, ev: Dictionary,
	idmg: int, crit: bool, big: bool, txt: String, kind: String
) -> bool:
	var from_dir: float = -1.0 if target == "en" else 1.0
	var sk_e: int = int(ev.get("skill_e", sk.get("e", -1)))
	var sk_id: String = str(sk.get("id", ""))
	var is_magic: bool = str(sk.get("k", "p")) == "m"
	var actor_rig: TubbyRig = _a._rig(actor)
	var target_rig: TubbyRig = _a._rig(target)

	if is_magic:
		var travel_t: float = _launch_magic_2d(actor, target, sk_id, sk_e, false)
		if not await _a._wait(travel_t):
			return false
	else:
		var imp_t: float = actor_rig.play_attack(crit) if is_instance_valid(actor_rig) else 0.20
		if not await _a._wait(imp_t):
			return false

	if is_instance_valid(target_rig):
		target_rig.play_hit(from_dir)
	_play_impact(sk_e, crit)
	burst_2d_element(target, sk_e)
	add_hit_trauma(target, idmg, crit, big)
	_a._add_disp_hp(target, -idmg)
	_a._add_disp_energy(target, BattleRules.ENERGY_PER_HIT_TAKEN)
	pop_num(target, txt, kind, big)
	_a._refresh_stage()

	var hs: float = BattleChoreo3D.hitstop_duration(crit)
	last_2d_hitstop_dur = hs / maxf(Engine.time_scale, 0.1)
	if not await _a._wait(hs):
		return false
	if is_magic:
		return await _a._wait(0.26)
	var ret_t: float = actor_rig.finish_attack() if is_instance_valid(actor_rig) else 0.25
	return await _a._wait(ret_t + 0.06)


func _launch_magic_2d(
	actor: String, target: String, sk_id: String, sk_e: int, miss: bool
) -> float:
	var fx_node: MagicProjectile2D = _ensure_magic_2d()
	if fx_node == null:
		return 0.18
	var a_rig: TubbyRig = _a._rig(actor)
	var t_rig: TubbyRig = _a._rig(target)
	var from_pt: Vector2 = (
		a_rig.position + Vector2(0.0, -14.0) if is_instance_valid(a_rig) else Vector2.ZERO
	)
	var to_pt: Vector2 = (
		t_rig.position + Vector2(0.0, -14.0) if is_instance_valid(t_rig) else from_pt
	)
	if miss:
		to_pt += Vector2(0.0, -48.0)
	var col: Color = UiTokens.GOLD if sk_e < 0 else UiTokens.element_color(sk_e)
	var is_beam: bool = sk_id in BEAM_SKILLS
	var dur: float = 0.18 if is_beam else 0.20
	fx_node.launch(from_pt, to_pt, col, is_beam, dur)
	return dur


func _ensure_magic_2d() -> MagicProjectile2D:
	if not is_instance_valid(_a.stage):
		return null
	if not is_instance_valid(_magic_fx_2d) or _magic_fx_2d.get_parent() != _a.stage:
		_magic_fx_2d = MagicProjectile2D.new()
		_magic_fx_2d.name = "MagicProjectile2D"
		_a.stage.add_child(_magic_fx_2d)
	return _magic_fx_2d


func _ult_dict_for(actor: String, ult_ev: Dictionary) -> Dictionary:
	var ult: Dictionary = _a._fighter(actor).get("ult", {})
	if not ult.is_empty():
		return ult
	var uid: String = str(ult_ev.get("id", ""))
	for v in GameData.ULTS.values():
		if str((v as Dictionary).get("id", "")) == uid:
			return v
	return {}


func _apply_ult_hit_display(hit_ev: Dictionary, is_last: bool) -> void:
	var target: String = str(hit_ev.get("target", "en"))
	var idmg: int = int(hit_ev["dmg"])
	var crit: bool = bool(hit_ev.get("crit", false))
	_play_impact(int(hit_ev.get("skill_e", -1)), crit)
	var txt: String = ("-%d!" if crit else "-%d") % idmg
	var kind: String = hit_number_kind(hit_ev)
	var hit_txt: String = str(hit_ev.get("text", ""))
	if not hit_txt.is_empty():
		_a._push_log(hit_txt, event_log_kind(hit_ev))
	_a._add_disp_hp(target, -idmg)
	if is_last and _a._shown_hp(target) > 0:
		_a._add_disp_energy(target, BattleRules.ENERGY_PER_HIT_TAKEN)
	add_hit_trauma(target, idmg, crit, true)
	pop_num(target, txt, kind, true)
	_a._refresh_stage()


func _present_ult_3d(actor: String, ult: Dictionary, ult_hits: Array) -> bool:
	var res: Dictionary = _a.stage_3d.play_ult(actor, ult, maxi(1, ult_hits.size()))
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
		if not _a._cutscene_skipped and wait_dt > 0.0 and not await _a._wait_skippable(wait_dt):
			return false
		prev_t = maxf(prev_t, hit_t)
		_apply_ult_hit_display(ult_hits[hi] as Dictionary, hi == ult_hits.size() - 1)
	var tail: float = maxf(0.0, end_t - prev_t)
	if not _a._cutscene_skipped and tail > 0.0:
		return await _a._wait_skippable(tail)
	return _a._alive_in_tree()


func _present_ult_2d(
	actor: String, target: String, ult_name: String, ult_col: Color, ult_hits: Array
) -> bool:
	if is_instance_valid(_a.fx):
		_a.fx.show_mega_seal(ult_name, ult_col, "ult")
	if not await _a._wait_skippable(0.55):
		return false
	var from_dir: float = -1.0 if target == "en" else 1.0
	var ult_e: int = int((_a._fighter(actor)["p"] as Dictionary).get("e1", -1))
	for hi in range(ult_hits.size()):
		var actor_rig: TubbyRig = _a._rig(actor)
		var target_rig: TubbyRig = _a._rig(target)
		var imp_t: float = actor_rig.play_attack(true) if is_instance_valid(actor_rig) else 0.20
		if not _a._cutscene_skipped and not await _a._wait_skippable(imp_t):
			return false
		if is_instance_valid(target_rig):
			target_rig.play_hit(from_dir)
		burst_2d_element(target, ult_e, 32)
		_apply_ult_hit_display(ult_hits[hi] as Dictionary, hi == ult_hits.size() - 1)
		if not _a._cutscene_skipped and not await _a._wait_skippable(BattleChoreo3D.HITSTOP_CRIT_DUR):
			return false
		if is_instance_valid(actor_rig):
			actor_rig.finish_attack()
		var more: bool = hi + 1 < ult_hits.size()
		if not _a._cutscene_skipped and more and not await _a._wait_skippable(0.28):
			return false
	return await _a._wait_skippable(0.35) if not _a._cutscene_skipped else _a._alive_in_tree()


func _present_ult(
	ult_ev: Dictionary, ult_hits: Array, followups: Array, turn_skills: Dictionary
) -> bool:
	var actor: String = str(ult_ev.get("actor", "pl"))
	var target: String = str(ult_ev.get("target", "en"))
	var ult: Dictionary = _ult_dict_for(actor, ult_ev)
	var ult_name: String = str(ult_ev.get("name", ult.get("n", "Ульта")))
	var ult_col: Color = Color(str(ult.get("col", "#f59e0b")))
	_a._push_log(str(ult_ev.get("text", "")), "ult")
	_a._set_disp_energy(actor, 0)
	_a._refresh_stage()
	_a._begin_cutscene_state()
	var ok: bool = (
		await _present_ult_3d(actor, ult, ult_hits) if _a._using_3d()
		else await _present_ult_2d(actor, target, ult_name, ult_col, ult_hits)
	)
	_a._end_cutscene_state()
	if not ok:
		return false
	for fu_v in followups:
		if not _a._alive_in_tree() or not await _present_event(fu_v as Dictionary, turn_skills, true):
			return false
		_a._refresh_stage()
	return _a._alive_in_tree()


func _present_avoid(ev: Dictionary, ev_type: String, sk: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var target: String = str(ev.get("target", "en"))
	var lbl_txt: String = "" if ev_type == "miss" else "Уклон!"
	if _a._using_3d():
		if not await _a._wait(_a.stage_3d.play_attack(actor, sk, ev_type, false, false)):
			return false
		Sfx.play("miss")
		pop_num(target, lbl_txt, "miss")
		return await _a._wait(_a._stage_recover_time())
	return await _present_avoid_2d(actor, target, lbl_txt, sk)


func _present_avoid_2d(
	actor: String, target: String, lbl_txt: String, sk: Dictionary
) -> bool:
	if str(sk.get("k", "p")) == "m":
		var tr_t: float = _launch_magic_2d(
			actor, target, str(sk.get("id", "")), int(sk.get("e", -1)), true
		)
		if not await _a._wait(tr_t):
			return false
		Sfx.play("miss")
		pop_num(target, lbl_txt, "miss")
		return await _a._wait(0.24)
	var actor_rig: TubbyRig = _a._rig(actor)
	var imp_t: float = actor_rig.play_attack(false) if is_instance_valid(actor_rig) else 0.20
	if not await _a._wait(imp_t):
		return false
	Sfx.play("miss")
	pop_num(target, lbl_txt, "miss")
	if not await _a._wait(0.05):
		return false
	var ret_t: float = actor_rig.finish_attack() if is_instance_valid(actor_rig) else 0.25
	return await _a._wait(ret_t + 0.04)


func _present_heal(ev: Dictionary, after_hit: bool) -> bool:
	var side: String = _event_side(ev)
	var is_skill_heal: bool = not after_hit and str(ev.get("who", "a")) == "a"
	var amt: int = int(ev["amount"])
	if _a._using_3d():
		var d: float = _a.stage_3d.play_heal(side, is_skill_heal)
		return await _pop_wait(side, amt, "+%d" % amt, "heal", d)
	if is_skill_heal:
		var actor_rig: TubbyRig = _a._rig(str(ev.get("actor", "pl")))
		if is_instance_valid(actor_rig):
			actor_rig.play_happy(1)
		burst_2d_plain(side, Color("#22c55e"), 18, 160.0)
	return await _pop_wait(side, amt, "+%d" % amt, "heal", 0.50 if is_skill_heal else 0.25)


func _present_mega(ev: Dictionary, sk: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var target: String = str(ev.get("target", "en"))
	var mid: String = str(ev.get("id", ""))
	var col: Color = Color(str(MEGA_COLORS.get(mid, "#a855f7")))
	var owner_side: String = actor if mid == "m_summon" else target
	var owner_p: Dictionary = _a._fighter(owner_side)["p"]
	var title: String = _mega_title(mid, str(ev.get("text", "")))
	if is_instance_valid(_a.fx):
		await _a.fx.play_mega_cutin(owner_side, owner_p, title, col)
		if not _a._alive_in_tree():
			return false
	if mid == "m_eclipse" and _a._using_3d():
		if not await _a._wait(_a.stage_3d.play_attack(actor, sk, "absorb", false, false)):
			return false
		return await _a._wait(_a._stage_recover_time())
	var mdmg: int = int(ev.get("dmg", 0))
	if mid == "m_summon":
		if mdmg > 0:
			_play_impact(int(owner_p.get("e1", -1)), false)
		_a._add_disp_hp(target, -mdmg)
		burst_2d_element(target, int(owner_p.get("e1", 1)), 18)
		add_hit_trauma(target, mdmg, false, false)
		pop_num(target, "-%d" % mdmg, "damage")
	elif mid == "m_oath" or mid == "m_mirror":
		if mdmg > 0:
			_play_impact(-1, false)
		_a._add_disp_hp(actor, -mdmg)
		add_hit_trauma(actor, mdmg, false, true)
		pop_num(actor, "-%d" % mdmg, "damage", true)
	_a._refresh_stage()
	if _a._using_3d():
		return await _a._wait(_a.stage_3d.play_mega(owner_side, mid, col))
	return await _a._wait(0.35)


func _mega_title(mid: String, fallback: String) -> String:
	for entry_v in GameData.PASS_MEGA:
		var entry: Dictionary = entry_v
		if str(entry.get("id", "")) == mid:
			return str(entry.get("n", fallback))
	return fallback


func _event_side(ev: Dictionary) -> String:
	var a: String = str(ev.get("actor", "pl"))
	var t: String = str(ev.get("target", "en"))
	var w: String = str(ev.get("who", "a"))
	return (a if w == "self" else t) if str(ev.get("phase", "skill")) == "eot" else (
		a if w == "a" else t
	)


func _dot_status_id(ev: Dictionary, side: String) -> String:
	var st_id: String = str(ev.get("status", ""))
	if st_id != "":
		return st_id
	var cur: String = str(_a._fighter(side).get("status", ""))
	if cur == "burn" or cur == "curse":
		return cur
	var curse_name: String = str(GameData.STATUS_NAMES.get("curse", "Проклятие"))
	return "curse" if str(ev.get("text", "")).find(curse_name) != -1 else "burn"
