class_name BattlePresenter
extends RefCounted
## Presents BattleRules turn events, KOs, swaps, and Supreme Legend ult cutscenes
## on behalf of BattleArena (3D BattleStage3D or 2D TubbyRig + FXManager).

const MEGA_COLORS: Dictionary = {
	"m_immortal": "#9333ea", "m_summon": "#3b82f6", "m_oath": "#f59e0b",
	"m_eclipse": "#7c3aed", "m_mirror": "#00e5ff", "m_time": "#22d3ee",
}

var _a: BattleArena


func _init(arena: BattleArena) -> void:
	_a = arena


func play_events(events: Array, turn_skills: Dictionary) -> bool:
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
		if side == "pl":
			Settings.vibrate(120)
		var ko_name: String = GameData.display_name(_a._fighter(side)["p"])
		_a._push_log("%s выбывает из боя!" % ko_name, "ko")
		if _a._using_3d():
			if not await _a._wait(_a.stage_3d.play_ko(side)):
				return false
		else:
			if is_instance_valid(_a._rig(side)):
				_a._rig(side).set_expression("ko", 99.0)
			if not await _a._wait(0.45):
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
			if not await _a._wait(0.22):
				return false
	return _a._alive_in_tree()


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
			ok = await _pop_wait(a, int(ev["amount"]), "+%d" % int(ev["amount"]), Color("#7dffcf"), d)
		"thorns":
			var a: String = str(ev.get("actor", "pl"))
			if not _a._using_3d() and is_instance_valid(_a._rig(a)):
				_a._rig(a).play_hit()
			var d: float = _a.stage_3d.play_thorns(a) if _a._using_3d() else 0.25
			ok = await _pop_wait(a, -int(ev["dmg"]), "-%d" % int(ev["dmg"]), Color("#ff4f6d"), d)
		"skip":
			var s: String = _event_side(ev)
			var d: float = (
				_a.stage_3d.play_skip(s, str(ev.get("reason", ""))) if _a._using_3d() else 0.45
			)
			ok = await _a._wait(d)
		"break":
			var s: String = _event_side(ev)
			_a._pop(s, "-ЗАЩ", Color("#fb923c"))
			ok = await _a._wait(_a.stage_3d.play_break(s) if _a._using_3d() else 0.25)
		"status":
			var s: String = _event_side(ev)
			var st_id: String = str(ev.get("status", ""))
			var d: float = _a.stage_3d.play_status_applied(s, st_id) if _a._using_3d() else 0.25
			var st_ru: String = str(GameData.STATUS_NAMES.get(st_id, st_id))
			ok = await _pop_wait(s, 0, st_ru, Color("#c084fc"), d)
		"dot":
			var s: String = _event_side(ev)
			var d: float = _a.stage_3d.play_dot(s, _dot_status_id(ev, s)) if _a._using_3d() else 0.25
			ok = await _pop_wait(s, -int(ev["dmg"]), "-%d ДОТ" % int(ev["dmg"]), Color("#ff4f8b"), d)
		"regen":
			var s: String = _event_side(ev)
			var d: float = _a.stage_3d.play_regen(s) if _a._using_3d() else 0.2
			ok = await _pop_wait(s, int(ev["amount"]), "+%d" % int(ev["amount"]), Color("#7dffcf"), d)
		"revive":
			var s: String = _event_side(ev)
			_a._set_disp_hp_revive(s)
			_a._refresh_stage()
			ok = await _a._wait(_a.stage_3d.play_revive(s) if _a._using_3d() else 0.3)
		_:
			ok = await _a._wait(0.2)
	return ok


func _pop_wait(side: String, delta: int, txt: String, col: Color, dur: float) -> bool:
	if delta != 0:
		_a._add_disp_hp(side, delta)
	_a._pop(side, txt, col)
	_a._refresh_stage()
	return await _a._wait(dur)


func _present_hit(ev: Dictionary, sk: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var target: String = str(ev.get("target", "en"))
	var idmg: int = int(ev["dmg"])
	var crit: bool = bool(ev.get("crit", false))
	var big: bool = crit or float(ev.get("mult", 1.0)) > 1.2
	var txt: String = ("-%d!" if crit else "-%d") % idmg
	var col: Color = UiTokens.GOLD if big else Color.WHITE
	if _a._using_3d():
		if not await _a._wait(_a.stage_3d.play_attack(actor, sk, "hit", crit, big)):
			return false
		_a._add_disp_hp(target, -idmg)
		_a._add_disp_energy(target, BattleRules.ENERGY_PER_HIT_TAKEN)
		_a._pop(target, txt, col, big)
		_a._refresh_stage()
		return await _a._wait(_a._stage_recover_time())
	if is_instance_valid(_a._rig(actor)):
		_a._rig(actor).play_attack()
	var sk_e: int = int(ev.get("skill_e", -1))
	_a._burst_2d(target, UiTokens.GOLD if sk_e < 0 else UiTokens.element_color(sk_e), 24, 240.0)
	if is_instance_valid(_a.fx):
		_a.fx.shake(_a.stage, 10.0)
	if is_instance_valid(_a._rig(target)):
		_a._rig(target).play_hit()
	_a._add_disp_hp(target, -idmg)
	_a._add_disp_energy(target, BattleRules.ENERGY_PER_HIT_TAKEN)
	_a._pop(target, txt, col, big)
	_a._refresh_stage()
	return await _a._wait(0.55)


func _ult_dict_for(actor: String, ult_ev: Dictionary) -> Dictionary:
	var ult: Dictionary = _a._fighter(actor).get("ult", {})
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
		_a._push_log(hit_txt, event_log_kind(hit_ev))
	_a._add_disp_hp(target, -idmg)
	if is_last and _a._shown_hp(target) > 0:
		_a._add_disp_energy(target, BattleRules.ENERGY_PER_HIT_TAKEN)
	_a._pop(target, txt, col, true, off)
	_a._refresh_stage()


func _present_ult_3d(actor: String, ult: Dictionary, ult_col: Color, ult_hits: Array) -> bool:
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
		_apply_ult_hit_display(ult_hits[hi] as Dictionary, ult_col, hi, hi == ult_hits.size() - 1)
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
	for hi in range(ult_hits.size()):
		if is_instance_valid(_a._rig(actor)):
			_a._rig(actor).play_attack()
		_a._burst_2d(target, ult_col, 32, 280.0)
		if is_instance_valid(_a.fx):
			_a.fx.shake(_a.stage, 14.0)
		if is_instance_valid(_a._rig(target)):
			_a._rig(target).play_hit()
		_apply_ult_hit_display(ult_hits[hi] as Dictionary, ult_col, hi, hi == ult_hits.size() - 1)
		var more: bool = hi + 1 < ult_hits.size()
		if not _a._cutscene_skipped and more and not await _a._wait_skippable(0.28):
			return false
	return await _a._wait_skippable(0.45) if not _a._cutscene_skipped else _a._alive_in_tree()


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
		await _present_ult_3d(actor, ult, ult_col, ult_hits) if _a._using_3d()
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
	var lbl_txt: String = "ПРОМАХ" if ev_type == "miss" else "УКЛОН"
	if _a._using_3d():
		if not await _a._wait(_a.stage_3d.play_attack(actor, sk, ev_type, false, false)):
			return false
		_a._pop(target, lbl_txt, Color("#cbd5e1"))
		return await _a._wait(_a._stage_recover_time())
	if is_instance_valid(_a._rig(actor)):
		_a._rig(actor).play_attack()
	_a._pop(target, lbl_txt, Color("#cbd5e1"))
	return await _a._wait(0.45)


func _present_heal(ev: Dictionary, after_hit: bool) -> bool:
	var side: String = _event_side(ev)
	var is_skill_heal: bool = not after_hit and str(ev.get("who", "a")) == "a"
	var amt: int = int(ev["amount"])
	if _a._using_3d():
		var d: float = _a.stage_3d.play_heal(side, is_skill_heal)
		return await _pop_wait(side, amt, "+%d" % amt, Color("#7dffcf"), d)
	if is_skill_heal:
		var actor_rig: TubbyRig = _a._rig(str(ev.get("actor", "pl")))
		if is_instance_valid(actor_rig):
			actor_rig.play_attack()
		_a._burst_2d(side, Color("#22c55e"), 18, 160.0)
	return await _pop_wait(side, amt, "+%d" % amt, Color("#7dffcf"), 0.55 if is_skill_heal else 0.25)


func _present_mega(ev: Dictionary, sk: Dictionary) -> bool:
	var actor: String = str(ev.get("actor", "pl"))
	var target: String = str(ev.get("target", "en"))
	var mid: String = str(ev.get("id", ""))
	var col: Color = Color(str(MEGA_COLORS.get(mid, "#a855f7")))
	if is_instance_valid(_a.fx):
		_a.fx.show_mega_seal(str(ev["text"]), col, "crown")
	if mid == "m_eclipse" and _a._using_3d():
		if not await _a._wait(_a.stage_3d.play_attack(actor, sk, "absorb", false, false)):
			return false
		return await _a._wait(_a._stage_recover_time())
	var mdmg: int = int(ev.get("dmg", 0))
	if mid == "m_summon":
		_a._add_disp_hp(target, -mdmg)
		_a._burst_2d(target, Color("#60a5fa"), 18, 190.0)
		_a._pop(target, "-%d" % mdmg, Color("#60a5fa"))
	elif mid == "m_oath" or mid == "m_mirror":
		_a._add_disp_hp(actor, -mdmg)
		_a._pop(actor, "-%d" % mdmg, Color("#ff4f6d"), true)
	_a._refresh_stage()
	if _a._using_3d():
		var target_side: String = actor if mid == "m_summon" else target
		return await _a._wait(_a.stage_3d.play_mega(target_side, mid, col))
	return await _a._wait(0.45)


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
