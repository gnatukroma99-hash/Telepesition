class_name BattleChoreo3D
extends RefCounted
## Choreography controller for BattleStage3D: standard attacks, legend 1.5-2.5 s mini-cinematics,
## legend entrances, hit-stop, swaps, KO dissolve, victory cheers, and status/support beats.

const FAST_SKILLS: Array[String] = ["dash", "wind_hit"]
const IMPACT_PHYSICAL_SKILLS: Array[String] = ["hoof", "earth_hit"]
const WINDUP_DUR: float = 0.12
const DASH_DUR: float = 0.08
const HITSTOP_DUR: float = 0.070
const HITSTOP_CRIT_DUR: float = 0.120
const RETURN_DUR: float = 0.25
const HIT_FLASH_DUR: float = 0.08
const HIT_KNOCKBACK_DUR: float = 0.06
const HIT_RECOVER_DUR: float = 0.20

var _stage: BattleStage3D = null
var _tweens: Array[Tween] = []
var _last_recover: float = 0.42
var _last_hitstop_dur: float = 0.0

var _hitstop_active: bool = false
var _hitstop_saved_scale: float = 1.0
var _hitstop_end_usec: int = 0


static func hitstop_duration(crit: bool) -> float:
	return HITSTOP_CRIT_DUR if crit else HITSTOP_DUR


func is_hitstop_active() -> bool:
	return _hitstop_active


func last_hitstop_dur() -> float:
	return _last_hitstop_dur


func _init(stage: BattleStage3D) -> void:
	_stage = stage


func step(_delta: float) -> void:
	if _hitstop_active and Time.get_ticks_usec() >= _hitstop_end_usec:
		end_hitstop()


func impact_recover_time() -> float:
	return _last_recover


func cancel_all() -> void:
	for tw: Tween in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()


func end_hitstop() -> void:
	if not _hitstop_active:
		return
	_hitstop_active = false
	_hitstop_end_usec = 0
	Engine.time_scale = _hitstop_saved_scale


func reset_fighter_motion() -> void:
	cancel_all()
	for side: String in ["pl", "en"]:
		var holders: Array = _stage.side_holders(side)
		var fighters: Array = _stage.side_fighters(side)
		var act_i: int = _stage.active_index(side)
		for i in range(act_i, holders.size()):
			if is_instance_valid(holders[i]):
				var h: Node3D = holders[i] as Node3D
				h.position = _stage.slot_pos(side, i)
				h.scale = Vector3.ONE * _stage.slot_scale(side, i)
			if i < fighters.size() and is_instance_valid(fighters[i]):
				var f: Tubby3D = fighters[i] as Tubby3D
				set_legend_wind(f, 0.0)
				set_legend_eye_glow(f, 0.0)
				f.set_glow(0.0)


func play_legend_entrance(side: String, spd: float) -> float:
	var f: Tubby3D = _stage.active_fighter(side)
	var cam: BattleCamera3D = _stage.camera_3d()
	if f == null or cam == null:
		return cam.play_intro(spd) if cam != null else 0.0
	var hero_pos: Vector3 = _stage.slot_pos(side, _stage.active_index(side))
	var col: Color = _legend_accent_color(side)
	play_legend_clip(f, "intro", 0.10, spd)
	set_legend_eye_glow(f, 0.78)
	set_legend_wind(f, 1.15, Vector3.BACK)
	_pulse_glow(f, 0.70, 1.35 / spd)
	var vfx: BattleVFX3D = _stage.vfx_3d()
	if vfx != null:
		vfx.legend_aura(f, col, 1.45 / spd)
	var dur: float = cam.play_legend_intro(hero_pos, side, spd, f)
	var tw: Tween = _track()
	tw.tween_interval(maxf(0.2, dur - 0.35 / spd))
	tw.tween_callback(func() -> void:
		if is_instance_valid(f):
			set_legend_eye_glow(f, 0.0)
			set_legend_wind(f, 0.0)
	)
	return dur


func play_swap(side: String, idx: int) -> float:
	var spd: float = _stage.spd()
	var is_leg: bool = _stage.is_legend_unit(side, idx)
	var enter_dur: float = 0.35 / spd
	var from_dir: float = -1.0 if side == "pl" else 1.0
	var holders: Array = _stage.side_holders(side)
	var fighters: Array = _stage.side_fighters(side)
	for i in holders.size():
		if not is_instance_valid(holders[i]):
			continue
		var h: Node3D = holders[i] as Node3D
		if i < idx:
			h.visible = false
			continue
		h.visible = true
		var tgt_p: Vector3 = _stage.slot_pos(side, i)
		var tgt_s: Vector3 = Vector3.ONE * _stage.slot_scale(side, i)
		if i == idx:
			h.position = tgt_p
			h.scale = tgt_s
			if i < fighters.size() and is_instance_valid(fighters[i]):
				enter_dur = (fighters[i] as Tubby3D).play_enter(from_dir) / spd
			var land_tw: Tween = _track()
			land_tw.tween_interval(enter_dur * 0.72)
			land_tw.tween_callback(_on_swap_landed.bind(h, tgt_p, tgt_s, side, is_leg))
		else:
			if i < fighters.size() and is_instance_valid(fighters[i]):
				(fighters[i] as Tubby3D).reset_dissolve()
			var tw: Tween = _track()
			tw.set_parallel(true)
			tw.tween_property(h, "position", tgt_p, enter_dur).set_trans(Tween.TRANS_CUBIC)
			tw.tween_property(h, "scale", tgt_s, enter_dur).set_trans(Tween.TRANS_CUBIC)

	_stage.face_all()
	var world: BattleWorld3D = _stage.world_3d()
	if world != null:
		world.set_elements(_stage.active_element("pl"), _stage.active_element("en"), false)
	var cam: BattleCamera3D = _stage.camera_3d()
	if is_leg:
		var slot_p: Vector3 = _stage.slot_pos(side, idx)
		var sgn: float = 1.0 if side == "pl" else -1.0
		var lf: Tubby3D = _stage.active_fighter(side)
		var k1_pos: Vector3 = slot_p + Vector3(sgn * 1.95, 1.05, 2.85)
		var k2_pos: Vector3 = slot_p + Vector3(sgn * 2.25, 1.22, 3.10)
		var k_look: Vector3 = slot_p + Vector3(0.0, 1.15, 0.0)
		var k_fov: float = 35.0
		if lf != null and lf.is_inside_tree():
			var delta_p: Vector3 = slot_p - lf.global_position
			var s1: Dictionary = BattleCamera3D.hero_front_shot(lf, {
				"fov": 35.0, "letterbox": false, "full_body": false,
				"yaw_bias": 0.34, "pitch_drop": 0.20, "dist_scale": 1.04,
			})
			var s2: Dictionary = BattleCamera3D.hero_front_shot(lf, {
				"fov": 36.5, "letterbox": false, "full_body": false,
				"yaw_bias": 0.44, "pitch_drop": 0.12, "dist_scale": 1.14,
			})
			k1_pos = (s1["pos"] as Vector3) + delta_p
			k2_pos = (s2["pos"] as Vector3) + delta_p
			k_look = (s1["look"] as Vector3) + delta_p
			k_fov = float(s1["fov"])
		cam.play_shot(
			[
				{
					"pos": k1_pos, "look": k_look,
					"fov": k_fov, "roll": -0.035 * sgn, "ease": "out", "dur": 0.34 / spd,
				},
				{
					"pos": k2_pos, "look": k_look + Vector3(0.0, 0.04, 0.0),
					"fov": k_fov + 1.5, "roll": 0.0, "ease": "linear", "dur": 0.42 / spd,
				},
			],
			"swap"
		)
		var cam_tw: Tween = _track()
		cam_tw.tween_interval(0.92 / spd)
		cam_tw.tween_callback(_stage.return_to_overview.bind(0.36 / spd))
		return 0.95 / spd
	cam.play_swap_shot(side, spd)
	var ctw: Tween = _track()
	ctw.tween_interval(0.55 / spd)
	ctw.tween_callback(_stage.return_to_overview.bind(0.35 / spd))
	return 0.52 / spd


func play_attack(
	actor: String, skill: Dictionary, outcome: String, crit: bool, big: bool
) -> float:
	reset_fighter_motion()
	var spd: float = _stage.spd()
	var target: String = _stage.other_side(actor)
	var kind: String = str(skill.get("k", "p"))
	var skill_id: String = str(skill.get("id", ""))
	var elem: int = int(skill.get("e", -1))
	_stage.update_gaze(target)

	if _stage.is_legend_unit(actor):
		return _play_legend_attack(actor, target, skill_id, kind, elem, outcome, crit, big, spd)
	_stage.camera_3d().play_attack_shot(actor, spd)
	if kind == "p":
		return _play_physical(actor, target, skill_id, elem, outcome, crit, big, spd)
	return _play_magic(actor, target, skill_id, elem, outcome, crit, big, spd)


func play_simple(kind: String, side: String, arg: Variant = null) -> float:
	var spd: float = _stage.spd()
	var f: Tubby3D = _stage.active_fighter(side)
	var h: Node3D = _stage.active_holder(side)
	var vfx: BattleVFX3D = _stage.vfx_3d()
	var dur: float = 0.25 / spd
	match kind:
		"heal":
			var from_skill: bool = bool(arg)
			if f != null:
				if from_skill and h != null:
					_hop_holder(
						h, f, _stage.slot_pos(side, _stage.active_index(side)), 0.18, 0.36 / spd
					)
				if vfx != null:
					vfx.heal(f.anchor_position("body"))
				_pulse_glow(f, 0.78, 0.45 / spd)
			dur = (0.55 if from_skill else 0.28) / spd
		"drain":
			var src: Tubby3D = _stage.active_fighter(_stage.other_side(side))
			var travel: float = 0.35 / spd
			if src != null and f != null and vfx != null:
				vfx.drain(src.anchor_position("body"), f.anchor_position("body"), travel)
				var tw: Tween = _track()
				tw.tween_interval(travel * 0.65)
				tw.tween_callback(_pulse_glow.bind(f, 0.65, 0.32 / spd))
			dur = 0.35 / spd
		"thorns":
			if f != null:
				play_legend_clip(f, "hit", 0.08, spd)
				if vfx != null:
					vfx.impact(f.anchor_position("body"), 6, 0)
				_recoil_holder(side, 0.10, 0.22 / spd)
				_stage.add_trauma(0.18)
			dur = 0.28 / spd
		"skip":
			var reason: String = str(arg)
			if f != null:
				f.set_expression("hurt", 0.45 / spd)
				if vfx != null:
					vfx.status_burst(
						f.anchor_position("head" if reason == "stun" else "body"), reason
					)
			if h != null:
				var bp: Vector3 = _stage.slot_pos(side, _stage.active_index(side))
				var amp: float = 0.05 if reason == "freeze" else 0.08
				var tw: Tween = _track()
				tw.tween_property(h, "position", bp + Vector3(amp, 0.0, 0.0), 0.06 / spd)
				tw.tween_property(h, "position", bp - Vector3(amp, 0.0, 0.0), 0.08 / spd)
				tw.tween_property(h, "position", bp + Vector3(amp * 0.5, 0.0, 0.0), 0.08 / spd)
				tw.tween_property(h, "position", bp, 0.10 / spd)
			dur = 0.45 / spd
		"dot":
			if f != null:
				play_legend_clip(f, "hit", 0.08, spd)
				if vfx != null:
					vfx.status_burst(f.anchor_position("body"), str(arg))
				_recoil_holder(side, 0.08, 0.22 / spd)
				_stage.add_trauma(0.15)
			dur = 0.30 / spd
		"regen":
			if f != null:
				if vfx != null:
					vfx.heal(f.anchor_position("body"))
				_pulse_glow(f, 0.50, 0.30 / spd)
			dur = 0.25 / spd
		"revive":
			if h != null:
				h.visible = true
			if f != null:
				f.reset_dissolve()
				if h != null:
					_hop_holder(
						h, f, _stage.slot_pos(side, _stage.active_index(side)), 0.22, 0.40 / spd
					)
				if vfx != null:
					vfx.revive(f.anchor_position("body"))
				_pulse_glow(f, 0.95, 0.55 / spd)
				_stage.add_trauma(0.22)
			dur = 0.45 / spd
		"break":
			if f != null:
				if vfx != null:
					vfx.debuff(f.anchor_position("head"))
				f.set_expression("hurt", 0.35 / spd)
			if h != null:
				var bsc: Vector3 = Vector3.ONE * _stage.slot_scale(side, _stage.active_index(side))
				var tw: Tween = _track()
				tw.tween_property(h, "scale", bsc * Vector3(1.10, 0.86, 1.10), 0.10 / spd)
				tw.tween_property(h, "scale", bsc, 0.16 / spd).set_trans(Tween.TRANS_BACK)
			dur = 0.30 / spd
		"status":
			if f != null:
				if vfx != null:
					vfx.status_burst(f.anchor_position("body"), str(arg))
				f.set_expression("hurt", 0.35 / spd)
			dur = 0.28 / spd
		"mega":
			var col: Color = arg as Color if arg is Color else Color("#f59e0b")
			if f != null:
				play_legend_clip(f, "cast", 0.10, spd)
				if vfx != null:
					vfx.mega_aura(f.anchor_position("body"), col)
				_pulse_glow(f, 0.90, 0.45 / spd)
				_stage.add_trauma(0.26)
				_stage.flash_vignette(col, 0.24, 0.38 / spd)
			dur = 0.50 / spd
	return dur


func play_ko(side: String) -> float:
	var spd: float = _stage.spd()
	var f: Tubby3D = _stage.active_fighter(side)
	var h: Node3D = _stage.active_holder(side)
	_stage.camera_3d().play_ko_shot(_stage.slot_pos(side, _stage.active_index(side)), spd)
	if f == null:
		return 0.25 / spd
	f.set_status_look("")
	set_legend_eye_glow(f, 0.0)
	set_legend_wind(f, 0.0)
	var ko_dur: float = f.play_ko()
	_stage.add_trauma(0.24)
	var tw: Tween = _stage.create_tween()
	tw.tween_interval(0.34 / spd)
	tw.tween_callback(_emit_ko_stars.bind(f))
	tw.tween_interval(maxf(0.18, ko_dur - 0.32) / spd)
	tw.tween_callback(func() -> void:
		if is_instance_valid(h):
			h.visible = false
	)
	return (ko_dur + 0.07) / spd


func play_victory(side: String, level_up_indices: Array = []) -> float:
	end_hitstop()
	cancel_all()
	var spd: float = _stage.spd()
	var center: Vector3 = _stage.slot_pos(side, _stage.active_index(side))
	_stage.camera_3d().play_victory_orbit(center, spd)
	var holders: Array = _stage.side_holders(side)
	var fighters: Array = _stage.side_fighters(side)
	var vfx: BattleVFX3D = _stage.vfx_3d()
	var delay: float = 0.0
	for i in range(_stage.active_index(side), mini(holders.size(), fighters.size())):
		if not is_instance_valid(holders[i]) or not is_instance_valid(fighters[i]):
			continue
		var h: Node3D = holders[i] as Node3D
		var f: Tubby3D = fighters[i] as Tubby3D
		if not f.is_visible_in_tree():
			continue
		if _stage.is_legend_unit(side, i):
			play_legend_clip(f, "victory", 0.12, spd)
		var leveled: bool = side == "pl" and (i in level_up_indices)
		_schedule_victory_hops(h, f, _stage.slot_pos(side, i), delay, spd, leveled)
		if leveled:
			_pulse_glow(f, 0.95, 0.65 / spd)
			if vfx != null:
				vfx.confetti(f.anchor_position("body") + Vector3(0.0, 0.45, 0.0))
		delay += 0.12 / spd
	if vfx != null:
		vfx.confetti(center + Vector3(0.0, 1.35, 0.0))
		var tw: Tween = _track()
		tw.tween_interval(0.55 / spd)
		tw.tween_callback(func() -> void:
			if vfx != null and _stage.is_inside_tree():
				vfx.confetti(center + Vector3(0.0, 1.45, 0.0))
		)
	return (1.85 if not level_up_indices.is_empty() else 1.55) / spd


func play_level_up(indices: Array) -> float:
	var spd: float = _stage.spd()
	var holders: Array = _stage.side_holders("pl")
	var fighters: Array = _stage.side_fighters("pl")
	var vfx: BattleVFX3D = _stage.vfx_3d()
	var delay: float = 0.0
	var played: bool = false
	for raw_i in indices:
		var i: int = int(raw_i)
		if i < _stage.active_index("pl") or i >= mini(holders.size(), fighters.size()):
			continue
		if not is_instance_valid(holders[i]) or not is_instance_valid(fighters[i]):
			continue
		var h: Node3D = holders[i] as Node3D
		var f: Tubby3D = fighters[i] as Tubby3D
		if not f.is_visible_in_tree():
			continue
		played = true
		if _stage.is_legend_unit("pl", i):
			play_legend_clip(f, "victory", 0.12, spd)
		_schedule_victory_hops(h, f, _stage.slot_pos("pl", i), delay, spd, true)
		_pulse_glow(f, 0.95, 0.65 / spd)
		if vfx != null:
			vfx.confetti(f.anchor_position("body") + Vector3(0.0, 0.45, 0.0))
		delay += 0.12 / spd
	return (0.95 / spd) if played else 0.0


func _play_legend_attack(
	actor: String, target: String, skill_id: String, kind: String,
	elem: int, outcome: String, crit: bool, big: bool, spd: float
) -> float:
	# 1.75 - 2.15 s HSR-style mini-cinematic for Supreme Legends' normal attacks
	var closeup_t: float = 0.48 / spd
	var action_t: float = (0.48 if kind == "p" else 0.56) / spd
	var impact_t: float = closeup_t + action_t
	var hold_t: float = 0.18 / spd
	var ret_t: float = 0.44 / spd
	_last_recover = hold_t + ret_t + 0.18 / spd

	var a: Tubby3D = _stage.active_fighter(actor)
	var h: Node3D = _stage.active_holder(actor)
	var t_f: Tubby3D = _stage.active_fighter(target)
	var home: Vector3 = _stage.slot_pos(actor, _stage.active_index(actor))
	var tgt_pos: Vector3 = _stage.slot_pos(target, _stage.active_index(target))
	var flat_dir: Vector3 = _flat_dir(home, tgt_pos)
	var side_dir: Vector3 = Vector3(-flat_dir.z, 0.0, flat_dir.x)
	var sgn: float = 1.0 if actor == "pl" else -1.0
	var col: Color = _legend_accent_color(actor)
	if elem >= 0:
		col = col.lerp(BattleWorld3D.element_color(elem), 0.55)

	# 1) Dramatic low-angle 3/4-front close-up from real bounds + aura + wind + eye glow
	var cam: BattleCamera3D = _stage.camera_3d()
	var c1_pos: Vector3 = home + Vector3(sgn * 1.95, 0.95, 2.75)
	var c2_pos: Vector3 = home + Vector3(sgn * 2.25, 1.12, 2.95)
	var c_look: Vector3 = home + Vector3(0.0, 1.15, 0.0)
	var c_fov: float = 35.0
	if a != null and a.is_inside_tree():
		var f1: Dictionary = BattleCamera3D.hero_front_shot(a, {
			"fov": 35.0, "letterbox": false, "full_body": false,
			"yaw_bias": 0.32, "pitch_drop": 0.24, "dist_scale": 1.00,
		})
		var f2: Dictionary = BattleCamera3D.hero_front_shot(a, {
			"fov": 33.5, "letterbox": false, "full_body": false,
			"yaw_bias": 0.42, "pitch_drop": 0.16, "dist_scale": 0.96,
		})
		c1_pos = f1["pos"]
		c2_pos = f2["pos"]
		c_look = f1["look"]
		c_fov = float(f1["fov"])
	cam.play_shot(
		[
			{
				"pos": c1_pos, "look": c_look,
				"fov": c_fov, "roll": -0.04 * sgn, "ease": "out", "dur": 0.24 / spd,
			},
			{
				"pos": c2_pos, "look": c_look + Vector3(0.0, 0.04, 0.0),
				"fov": c_fov - 1.5, "roll": -0.02 * sgn, "ease": "linear", "dur": 0.24 / spd,
			},
		],
		"attack_" + actor
	)
	_stage.set_post_param("dim_amount", 0.20)
	_stage.set_post_param("tint_color", col)
	_stage.set_post_param("tint_strength", 0.16)
	var vfx: BattleVFX3D = _stage.vfx_3d()
	if a != null:
		set_legend_eye_glow(a, 0.90)
		set_legend_wind(a, 1.35, -flat_dir)
		_pulse_glow(a, 0.85, impact_t + 0.15 / spd)
		if vfx != null:
			vfx.legend_aura(a, col, impact_t + 0.25 / spd)
			var src_pt: Vector3 = legend_bone_pos(a, "fx_hand_r", "body")
			vfx.charge(src_pt, elem, closeup_t)
		play_legend_clip(a, "cast" if kind == "m" else "dash", 0.10, spd)

	var tw: Tween = _track()
	if kind == "p":
		var strike_pos: Vector3 = tgt_pos - flat_dir * 0.82
		if outcome == "miss":
			strike_pos += side_dir * 0.52
		var base_sc: Vector3 = Vector3.ONE * _stage.slot_scale(actor, _stage.active_index(actor))
		tw.tween_interval(closeup_t)
		tw.tween_callback(func() -> void:
			if not _stage.is_inside_tree():
				return
			cam.play_attack_shot(actor, spd)
			if is_instance_valid(a):
				play_legend_clip(a, "attack", 0.08, spd)
			if vfx != null and is_instance_valid(h):
				vfx.dash_trail(h, elem, action_t)
				vfx.skill_effect(
					skill_id, elem,
					home + Vector3(0.0, 0.52, 0.0), strike_pos + Vector3(0.0, 0.52, 0.0), action_t
				)
		)
		if h != null:
			tw.tween_method(_arc_pos.bind(h, home, strike_pos, 0.34), 0.0, 1.0, action_t).set_trans(
				Tween.TRANS_CUBIC
			).set_ease(Tween.EASE_IN)
		else:
			tw.tween_interval(action_t)
		tw.tween_callback(_on_legend_impact.bind(actor, target, elem, outcome, crit, big, flat_dir))
		tw.tween_interval(hold_t)
		if h != null:
			tw.tween_method(_arc_pos.bind(h, strike_pos, home, 0.42), 0.0, 1.0, ret_t).set_trans(
				Tween.TRANS_BACK
			).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(h, "scale", base_sc, ret_t)
		else:
			tw.tween_interval(ret_t)
		tw.tween_callback(_finish_legend_attack.bind(a, spd))
	else:
		var from_pos: Vector3 = (
			legend_bone_pos(a, "fx_head" if skill_id == "bolt_hit" else "fx_hand_r", "body")
			if a != null else home + Vector3(0.0, 0.65, 0.0)
		)
		var to_pos: Vector3 = (
			t_f.anchor_position("body") if t_f != null else tgt_pos + Vector3(0.0, 0.52, 0.0)
		)
		if outcome == "miss":
			to_pos += side_dir * 0.65 + Vector3(0.0, 0.14, 0.0)
		tw.tween_interval(closeup_t)
		tw.tween_callback(func() -> void:
			if not _stage.is_inside_tree():
				return
			cam.play_attack_shot(actor, spd)
			if is_instance_valid(a):
				play_legend_clip(a, "cast", 0.08, spd)
			if vfx != null:
				vfx.skill_effect(skill_id, elem, from_pos, to_pos, action_t)
		)
		tw.tween_interval(action_t)
		tw.tween_callback(_on_legend_impact.bind(actor, target, elem, outcome, crit, big, flat_dir))
		tw.tween_interval(hold_t + ret_t)
		tw.tween_callback(_finish_legend_attack.bind(a, spd))
	return impact_t


func _on_legend_impact(
	actor: String, target: String, elem: int, outcome: String,
	crit: bool, _big: bool, flat_dir: Vector3
) -> void:
	_on_impact(actor, target, elem, outcome, crit, true, flat_dir)
	if outcome == "hit" and _stage.is_inside_tree():
		var spd: float = _stage.spd()
		var t_f: Tubby3D = _stage.active_fighter(target)
		var pt: Vector3 = (
			t_f.anchor_position("body")
			if t_f != null else _stage.slot_pos(target, _stage.active_index(target))
		)
		_stage.set_post_param("focal_point", _stage.stage_uv_for(pt))
		_stage.set_post_param("flash_color", Color.WHITE)
		_stage.set_post_param("flash_amount", 0.24 if crit else 0.16)
		_stage.set_post_param("radial_blur", 0.38 if crit else 0.26)
		_stage.set_post_param("chromatic", 0.32 if crit else 0.22)
		var ptw: Tween = _track()
		ptw.tween_method(_fade_legend_post, 1.0, 0.0, 0.16 / spd).set_trans(Tween.TRANS_QUAD)


func _fade_legend_post(w: float) -> void:
	_stage.set_post_param("flash_amount", maxf(0.0, (w - 0.55) / 0.45) * 0.22)
	_stage.set_post_param("radial_blur", w * 0.36)
	_stage.set_post_param("chromatic", w * 0.30)


func _finish_legend_attack(a_v: Variant, spd: float) -> void:
	if is_instance_valid(a_v):
		var a: Tubby3D = a_v as Tubby3D
		set_legend_eye_glow(a, 0.0)
		set_legend_wind(a, 0.0)
	_stage.reset_post_fx()
	_stage.return_to_overview(0.36 / spd)


func _play_physical(
	actor: String, target: String, skill_id: String, elem: int,
	outcome: String, crit: bool, big: bool, spd: float
) -> float:
	var fast: bool = skill_id in FAST_SKILLS
	var windup: float = (0.10 if fast else WINDUP_DUR) / spd
	var dash: float = (0.07 if fast else DASH_DUR) / spd
	var hold: float = 0.03 / spd
	var ret: float = RETURN_DUR / spd
	var impact_t: float = windup + dash
	_last_recover = hold + ret + 0.06 / spd

	var h: Node3D = _stage.active_holder(actor)
	var a: Tubby3D = _stage.active_fighter(actor)
	var home: Vector3 = _stage.slot_pos(actor, _stage.active_index(actor))
	var tgt_pos: Vector3 = _stage.slot_pos(target, _stage.active_index(target))
	var flat_dir: Vector3 = _flat_dir(home, tgt_pos)
	var side_dir: Vector3 = Vector3(-flat_dir.z, 0.0, flat_dir.x)
	var strike_pos: Vector3 = tgt_pos - flat_dir * 0.75
	if outcome == "miss":
		strike_pos += side_dir * 0.48

	if h != null:
		var base_sc: Vector3 = Vector3.ONE * _stage.slot_scale(actor, _stage.active_index(actor))
		var back_pos: Vector3 = home - flat_dir * 0.26
		var tw: Tween = _track()
		tw.set_parallel(true)
		tw.tween_property(h, "position", back_pos, windup).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(h, "scale", base_sc * Vector3(1.08, 0.92, 1.08), windup)
		tw.chain().tween_callback(
			_on_dash_start.bind(a, h, skill_id, elem, home, strike_pos, dash)
		)
		tw.set_parallel(true)
		tw.tween_method(_arc_pos.bind(h, back_pos, strike_pos, 0.22), 0.0, 1.0, dash).set_trans(
			Tween.TRANS_CUBIC
		).set_ease(Tween.EASE_IN)
		tw.tween_property(h, "scale", base_sc * Vector3(0.94, 1.06, 1.06), dash)
		tw.chain().tween_callback(
			_on_impact.bind(actor, target, elem, outcome, crit, big, flat_dir, skill_id)
		)
		tw.tween_interval(hold)
		tw.chain().set_parallel(true)
		tw.tween_method(_arc_pos.bind(h, strike_pos, home, 0.34), 0.0, 1.0, ret).set_trans(
			Tween.TRANS_BACK
		).set_ease(Tween.EASE_OUT)
		tw.tween_property(h, "scale", base_sc, ret).set_trans(Tween.TRANS_BACK).set_ease(
			Tween.EASE_OUT
		)
		tw.chain().tween_callback(_stage.return_to_overview.bind(0.30 / spd))
	else:
		var ftw: Tween = _track()
		ftw.tween_interval(impact_t)
		ftw.tween_callback(
			_on_impact.bind(actor, target, elem, outcome, crit, big, flat_dir, skill_id)
		)
		ftw.tween_interval(hold + ret)
		ftw.tween_callback(_stage.return_to_overview.bind(0.30 / spd))
	return impact_t


func _play_magic(
	actor: String, target: String, skill_id: String, elem: int,
	outcome: String, crit: bool, big: bool, spd: float
) -> float:
	var charge_t: float = 0.24 / spd
	var travel_t: float = (
		0.32 if skill_id == "star_hit"
		else (0.24 if skill_id in ["bolt_hit", "light_hit"] else 0.28)
	) / spd
	_last_recover = 0.36 / spd
	var a: Tubby3D = _stage.active_fighter(actor)
	var t_f: Tubby3D = _stage.active_fighter(target)
	var home: Vector3 = _stage.slot_pos(actor, _stage.active_index(actor))
	var tgt_pos: Vector3 = _stage.slot_pos(target, _stage.active_index(target))
	var flat_dir: Vector3 = _flat_dir(home, tgt_pos)
	var side_dir: Vector3 = Vector3(-flat_dir.z, 0.0, flat_dir.x)
	var from_pos: Vector3 = (
		a.anchor_position("head" if skill_id == "bolt_hit" else "body")
		if a != null else home + Vector3(0.0, 0.55, 0.0)
	)
	var to_pos: Vector3 = (
		t_f.anchor_position("body") if t_f != null else tgt_pos + Vector3(0.0, 0.48, 0.0)
	)
	if outcome == "miss":
		to_pos += side_dir * 0.65 + Vector3(0.0, 0.12, 0.0)
	if a != null:
		a.play_cast(charge_t)
		_pulse_glow(a, 0.72, charge_t + 0.16 / spd)
	var vfx: BattleVFX3D = _stage.vfx_3d()
	if vfx != null:
		vfx.charge(from_pos, elem, charge_t)
	var tw: Tween = _track()
	tw.tween_interval(charge_t)
	tw.tween_callback(func() -> void:
		if vfx != null and _stage.is_inside_tree():
			vfx.skill_effect(skill_id, elem, from_pos, to_pos, travel_t)
	)
	tw.tween_interval(travel_t)
	tw.tween_callback(_on_impact.bind(actor, target, elem, outcome, crit, big, flat_dir))
	tw.tween_interval(0.32 / spd)
	tw.tween_callback(_stage.return_to_overview.bind(0.34 / spd))
	return charge_t + travel_t


func _on_dash_start(
	a_v: Variant, h_v: Variant, skill_id: String, elem: int,
	from_pos: Vector3, to_pos: Vector3, dash_dur: float
) -> void:
	if is_instance_valid(a_v):
		(a_v as Tubby3D).play_attack()
	var vfx: BattleVFX3D = _stage.vfx_3d()
	if vfx != null and is_instance_valid(h_v):
		vfx.dash_trail(h_v as Node3D, elem, dash_dur)
		if not (skill_id in IMPACT_PHYSICAL_SKILLS):
			vfx.skill_effect(
				skill_id, elem,
				from_pos + Vector3(0.0, 0.42, 0.0), to_pos + Vector3(0.0, 0.42, 0.0), dash_dur
			)


func _on_impact(
	actor: String, target: String, elem: int, outcome: String,
	crit: bool, big: bool, flat_dir: Vector3, skill_id: String = ""
) -> void:
	if not _stage.is_inside_tree():
		return
	var spd: float = _stage.spd()
	var t_f: Tubby3D = _stage.active_fighter(target)
	var t_h: Node3D = _stage.active_holder(target)
	var vfx: BattleVFX3D = _stage.vfx_3d()
	var strong: bool = crit or big
	var impact_pt: Vector3 = (
		t_f.anchor_position("body")
		if t_f != null
		else _stage.slot_pos(target, _stage.active_index(target)) + Vector3(0.0, 0.45, 0.0)
	)

	if outcome == "hit":
		_stage.camera_3d().play_impact_shot(target, strong, spd)
		if t_f != null:
			var from_dir: float = -1.0 if target == "en" else 1.0
			t_f.play_hit(from_dir)
		if vfx != null:
			if skill_id in IMPACT_PHYSICAL_SKILLS:
				vfx.skill_effect(skill_id, elem, impact_pt, impact_pt, 0.30 / spd)
			vfx.impact(impact_pt, elem, 2 if strong else 1)
		_stage.add_trauma(0.42 if crit else (0.32 if big else 0.20))
		if strong:
			_stage.flash_vignette(BattleWorld3D.element_color(elem), 0.24 if crit else 0.16, 0.28 / spd)
		if t_h != null:
			var kb: float = 0.26 if strong else 0.18
			var home: Vector3 = _stage.slot_pos(target, _stage.active_index(target))
			var kb_tw: Tween = _track()
			kb_tw.tween_property(
				t_h, "position", home + flat_dir * kb, HIT_KNOCKBACK_DUR / spd
			).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			kb_tw.tween_property(
				t_h, "position", home, HIT_RECOVER_DUR / spd
			).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var hs_dur: float = hitstop_duration(crit)
		_start_hitstop(hs_dur / spd)
		_reserves_flinch(target, spd)
		if crit:
			_reserves_cheer(actor, spd)
	elif outcome == "dodge":
		if t_h != null:
			var side_dir: Vector3 = Vector3(-flat_dir.z, 0.0, flat_dir.x)
			var home: Vector3 = _stage.slot_pos(target, _stage.active_index(target))
			var dg_tw: Tween = _track()
			dg_tw.tween_property(t_h, "position", home + side_dir * 0.28, 0.08 / spd)
			dg_tw.tween_interval(0.10 / spd)
			dg_tw.tween_property(t_h, "position", home, 0.16 / spd)
		if vfx != null:
			vfx.landing_dust(_stage.slot_pos(target, _stage.active_index(target)))
	elif outcome == "absorb":
		_stage.camera_3d().play_impact_shot(target, false, spd)
		if vfx != null:
			vfx.shield(impact_pt, Color("#7c3aed"))
		if t_f != null:
			_pulse_glow(t_f, 0.65, 0.30 / spd)
		_stage.add_trauma(0.14)
	else:
		var side_dir: Vector3 = Vector3(-flat_dir.z, 0.0, flat_dir.x)
		if vfx != null:
			vfx.impact(impact_pt + side_dir * 0.55, elem, 0)


func _start_hitstop(dur_sec: float) -> void:
	if dur_sec <= 0.0 or not _stage.is_inside_tree():
		return
	if not _hitstop_active:
		_hitstop_saved_scale = Engine.time_scale
		_hitstop_active = true
		Engine.time_scale = 0.05
	var wall_dur: float = dur_sec / maxf(_hitstop_saved_scale, 0.1)
	_last_hitstop_dur = wall_dur
	var end_usec: int = Time.get_ticks_usec() + int(wall_dur * 1000000.0)
	if end_usec > _hitstop_end_usec:
		_hitstop_end_usec = end_usec
	_stage.get_tree().create_timer(wall_dur, true, false, true).timeout.connect(func() -> void:
		if not is_instance_valid(_stage) or not _stage.can_process():
			return
		if _hitstop_active and Time.get_ticks_usec() >= _hitstop_end_usec:
			end_hitstop()
	)


func _on_swap_landed(
	h_v: Variant, land_pos: Vector3, base_sc: Vector3, side: String, is_leg: bool
) -> void:
	if not _stage.is_inside_tree():
		return
	var vfx: BattleVFX3D = _stage.vfx_3d()
	if vfx != null:
		vfx.landing_dust(land_pos)
	_stage.add_trauma(0.24 if is_leg else 0.14)
	var spd: float = _stage.spd()
	if is_instance_valid(h_v):
		var h: Node3D = h_v as Node3D
		h.scale = base_sc
	if is_leg:
		var f: Tubby3D = _stage.active_fighter(side)
		if f != null:
			play_legend_clip(f, "intro", 0.08, spd)
			set_legend_eye_glow(f, 0.85)
			set_legend_wind(f, 1.25, Vector3.BACK)
			_pulse_glow(f, 0.80, 0.65 / spd)
			if vfx != null:
				vfx.legend_aura(f, _legend_accent_color(side), 1.1 / spd)
			var ctw: Tween = _track()
			ctw.tween_interval(0.52 / spd)
			ctw.tween_callback(func() -> void:
				if is_instance_valid(f):
					set_legend_eye_glow(f, 0.0)
					set_legend_wind(f, 0.0)
			)
	_stage.update_gaze()


func _emit_ko_stars(f_v: Variant) -> void:
	if not _stage.is_inside_tree() or not is_instance_valid(f_v):
		return
	var f: Tubby3D = f_v as Tubby3D
	var vfx: BattleVFX3D = _stage.vfx_3d()
	if vfx != null:
		vfx.ko_stars(f.anchor_position("body"))


func _schedule_victory_hops(
	h: Node3D, f: Tubby3D, home: Vector3, delay: float, spd: float, extra_jump: bool = false
) -> void:
	f.set_expression("happy", 99.0)
	var tw: Tween = _track()
	if delay > 0.001:
		tw.tween_interval(delay)
	var hops: int = 3 if extra_jump else 2
	for hop in hops:
		if hop > 0:
			tw.tween_interval(0.36 / spd)
		var height: float = 0.42 if (extra_jump and hop == hops - 1) else 0.24
		tw.tween_callback(_hop_holder.bind(h, f, home, height, 0.30 / spd))


func _hop_holder(
	h_v: Variant, f_v: Variant, home: Vector3, height: float, dur: float
) -> void:
	if not is_instance_valid(h_v):
		return
	var h: Node3D = h_v as Node3D
	if is_instance_valid(f_v):
		(f_v as Tubby3D).set_expression("happy", 1.1)
	var base_sc: Vector3 = h.scale
	var tw: Tween = _track()
	tw.tween_property(h, "scale", base_sc * Vector3(1.12, 0.88, 1.12), dur * 0.20)
	tw.chain().tween_method(_arc_pos.bind(h, home, home, height), 0.0, 1.0, dur * 0.60)
	tw.parallel().tween_property(h, "scale", base_sc * Vector3(0.94, 1.10, 0.94), dur * 0.30)
	tw.chain().tween_property(h, "scale", base_sc, dur * 0.20).set_trans(Tween.TRANS_BACK)


func _reserves_flinch(side: String, spd: float) -> void:
	var holders: Array = _stage.side_holders(side)
	for i in range(_stage.active_index(side) + 1, holders.size()):
		if not is_instance_valid(holders[i]) or not (holders[i] as Node3D).visible:
			continue
		var h: Node3D = holders[i] as Node3D
		var sc: Vector3 = Vector3.ONE * _stage.slot_scale(side, i)
		var tw: Tween = _track()
		tw.tween_property(h, "scale", sc * Vector3(1.08, 0.90, 1.08), 0.07 / spd)
		tw.tween_property(h, "scale", sc, 0.16 / spd).set_trans(Tween.TRANS_BACK)


func _reserves_cheer(side: String, spd: float) -> void:
	var holders: Array = _stage.side_holders(side)
	var fighters: Array = _stage.side_fighters(side)
	var delay: float = 0.06 / spd
	for i in range(_stage.active_index(side) + 1, mini(holders.size(), fighters.size())):
		if not is_instance_valid(holders[i]) or not is_instance_valid(fighters[i]):
			continue
		if not (fighters[i] as Tubby3D).is_visible_in_tree():
			continue
		var tw: Tween = _track()
		tw.tween_interval(delay)
		tw.tween_callback(
			_hop_holder.bind(holders[i], fighters[i], _stage.slot_pos(side, i), 0.18, 0.32 / spd)
		)
		delay += 0.08 / spd


func _recoil_holder(side: String, dist: float, dur: float) -> void:
	var h: Node3D = _stage.active_holder(side)
	if h == null:
		return
	var home: Vector3 = _stage.slot_pos(side, _stage.active_index(side))
	var back: Vector3 = Vector3(-1.0, 0.0, 0.4) if side == "pl" else Vector3(1.0, 0.0, -0.4)
	var tw: Tween = _track()
	tw.tween_property(h, "position", home + back.normalized() * dist, dur * 0.35)
	tw.tween_property(h, "position", home, dur * 0.65).set_trans(Tween.TRANS_BACK)


func _pulse_glow(f_v: Variant, peak: float, dur: float) -> void:
	if not is_instance_valid(f_v):
		return
	var setter := func(v: float) -> void:
		if is_instance_valid(f_v):
			(f_v as Tubby3D).set_glow(v)
	var tw: Tween = _track()
	tw.tween_method(setter, 0.0, peak, dur * 0.25)
	tw.tween_method(setter, peak, 0.0, dur * 0.75)


func _legend_accent_color(side: String) -> Color:
	var key: String = _stage.legend_key(side)
	if GameData.ULTS.has(key):
		return Color(str((GameData.ULTS[key] as Dictionary).get("col", "#7c5cff")))
	return BattleWorld3D.element_color(_stage.active_element(side))


func _track() -> Tween:
	var kept: Array[Tween] = []
	for tw: Tween in _tweens:
		if tw != null and tw.is_valid():
			kept.append(tw)
	_tweens = kept
	var new_tw: Tween = _stage.create_tween()
	_tweens.append(new_tw)
	return new_tw


static func play_legend_clip(
	f: Tubby3D, clip: String, blend: float = 0.12, clip_speed: float = 1.0
) -> float:
	if f == null:
		return 0.0
	if f is Legend3D:
		return (f as Legend3D).play_clip(clip, blend, clip_speed)
	match clip:
		"attack", "dash":
			f.play_attack()
		"cast", "ult_charge", "ult_release":
			f.play_cast(0.32 / maxf(clip_speed, 0.1))
		"hit":
			f.play_hit()
		"ko":
			f.play_ko()
		"victory", "intro":
			f.play_happy()
	return float(Legend3D.CLIP_LENGTHS.get(clip, 0.6)) / maxf(clip_speed, 0.1)


static func set_legend_wind(
	f: Tubby3D, strength: float, dir: Vector3 = Vector3.BACK
) -> void:
	if f is Legend3D:
		(f as Legend3D).set_wind(strength, dir)


static func set_legend_eye_glow(f: Tubby3D, amount: float) -> void:
	if f is Legend3D:
		(f as Legend3D).set_eye_glow(amount)


static func legend_bone_pos(
	f: Tubby3D, bone: String, fallback_anchor: String = "body"
) -> Vector3:
	if f == null:
		return Vector3.ZERO
	if f is Legend3D:
		return (f as Legend3D).bone_position(bone)
	return f.anchor_position(fallback_anchor)


static func _arc_pos(t: float, node_v: Variant, p0: Vector3, p1: Vector3, arc_h: float) -> void:
	if is_instance_valid(node_v):
		var arc_u: float = clampf(t, 0.0, 1.0)
		(node_v as Node3D).position = p0.lerp(p1, t) + Vector3(0.0, sin(arc_u * PI) * arc_h, 0.0)


static func _flat_dir(from: Vector3, to: Vector3) -> Vector3:
	var d: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	return d.normalized() if d.length_squared() > 0.001 else Vector3.RIGHT
