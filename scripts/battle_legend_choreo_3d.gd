class_name BattleLegendChoreo3D
extends RefCounted
## Supreme Legend 3D mini-cinematics for BattleChoreo3D: dramatic entrance, swap close-up,
## and 1.75-2.15 s HSR-style normal attack sequences with post-FX impact bursts.

var _choreo_ref: WeakRef = null
var _stage: BattleStage3D = null


func _init(choreo: BattleChoreo3D, stage: BattleStage3D) -> void:
	_choreo_ref = weakref(choreo)
	_stage = stage


func _choreo() -> BattleChoreo3D:
	return _choreo_ref.get_ref() as BattleChoreo3D if _choreo_ref != null else null


func accent_color(side: String) -> Color:
	var key: String = _stage.legend_key(side)
	if GameData.ULTS.has(key):
		return Color(str((GameData.ULTS[key] as Dictionary).get("col", "#7c5cff")))
	return BattleWorld3D.element_color(_stage.active_element(side))


func play_entrance(side: String, spd: float) -> float:
	var f: Tubby3D = _stage.active_fighter(side)
	var cam: BattleCamera3D = _stage.camera_3d()
	if f == null or cam == null:
		return cam.play_intro(spd) if cam != null else 0.0
	var hero_pos: Vector3 = _stage.slot_pos(side, _stage.active_index(side))
	var col: Color = accent_color(side)
	BattleChoreo3D.play_legend_clip(f, "intro", 0.10, spd)
	BattleChoreo3D.set_legend_eye_glow(f, 0.78)
	BattleChoreo3D.set_legend_wind(f, 1.15, Vector3.BACK)
	_choreo()._pulse_glow(f, 0.70, 1.35 / spd)
	var vfx: BattleVFX3D = _stage.vfx_3d()
	if vfx != null:
		vfx.legend_aura(f, col, 1.45 / spd)
	var dur: float = cam.play_legend_intro(hero_pos, side, spd, f)
	var tw: Tween = _choreo()._track()
	tw.tween_interval(maxf(0.2, dur - 0.35 / spd))
	tw.tween_callback(func() -> void:
		if is_instance_valid(f):
			BattleChoreo3D.set_legend_eye_glow(f, 0.0)
			BattleChoreo3D.set_legend_wind(f, 0.0)
	)
	return dur


func play_swap_camera(side: String, idx: int, spd: float) -> float:
	var cam: BattleCamera3D = _stage.camera_3d()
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
	var cam_tw: Tween = _choreo()._track()
	cam_tw.tween_interval(0.92 / spd)
	cam_tw.tween_callback(_stage.return_to_overview.bind(0.36 / spd))
	return 0.95 / spd


func play_attack(
	actor: String, target: String, skill_id: String, kind: String,
	elem: int, outcome: String, crit: bool, big: bool, spd: float
) -> float:
	# 1.75 - 2.15 s HSR-style mini-cinematic for Supreme Legends' normal attacks
	var closeup_t: float = 0.48 / spd
	var action_t: float = (0.48 if kind == "p" else 0.56) / spd
	var impact_t: float = closeup_t + action_t
	var hold_t: float = 0.18 / spd
	var ret_t: float = 0.44 / spd
	_choreo()._last_recover = hold_t + ret_t + 0.18 / spd

	var a: Tubby3D = _stage.active_fighter(actor)
	var h: Node3D = _stage.active_holder(actor)
	var t_f: Tubby3D = _stage.active_fighter(target)
	var home: Vector3 = _stage.slot_pos(actor, _stage.active_index(actor))
	var tgt_pos: Vector3 = _stage.slot_pos(target, _stage.active_index(target))
	var flat_dir: Vector3 = BattleChoreo3D._flat_dir(home, tgt_pos)
	var side_dir: Vector3 = Vector3(-flat_dir.z, 0.0, flat_dir.x)
	var sgn: float = 1.0 if actor == "pl" else -1.0
	var col: Color = accent_color(actor)
	if elem >= 0:
		col = col.lerp(BattleWorld3D.element_color(elem), 0.55)

	var cam: BattleCamera3D = _stage.camera_3d()
	_play_attack_closeup(cam, a, home, actor, sgn, spd)
	_stage.set_post_param("dim_amount", 0.20)
	_stage.set_post_param("tint_color", col)
	_stage.set_post_param("tint_strength", 0.16)
	var vfx: BattleVFX3D = _stage.vfx_3d()
	if a != null:
		BattleChoreo3D.set_legend_eye_glow(a, 0.90)
		BattleChoreo3D.set_legend_wind(a, 1.35, -flat_dir)
		_choreo()._pulse_glow(a, 0.85, impact_t + 0.15 / spd)
		if vfx != null:
			vfx.legend_aura(a, col, impact_t + 0.25 / spd)
			var src_pt: Vector3 = BattleChoreo3D.legend_bone_pos(a, "fx_hand_r", "body")
			vfx.charge(src_pt, elem, closeup_t)
		BattleChoreo3D.play_legend_clip(a, "cast" if kind == "m" else "dash", 0.10, spd)

	var tw: Tween = _choreo()._track()
	var ctx: Dictionary = {
		"cam": cam, "vfx": vfx, "a": a, "h": h, "t_f": t_f,
		"actor": actor, "target": target, "skill_id": skill_id, "elem": elem,
		"outcome": outcome, "crit": crit, "big": big, "home": home, "tgt_pos": tgt_pos,
		"flat_dir": flat_dir, "side_dir": side_dir, "closeup_t": closeup_t,
		"action_t": action_t, "hold_t": hold_t, "ret_t": ret_t, "spd": spd,
	}
	if kind == "p":
		_chain_physical(tw, ctx)
	else:
		_chain_magic(tw, ctx)
	return impact_t


func _play_attack_closeup(
	cam: BattleCamera3D, a: Tubby3D, home: Vector3, actor: String, sgn: float, spd: float
) -> void:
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


func _chain_physical(tw: Tween, ctx: Dictionary) -> void:
	var cam: BattleCamera3D = ctx["cam"]
	var vfx: BattleVFX3D = ctx["vfx"]
	var a: Tubby3D = ctx["a"]
	var h: Node3D = ctx["h"]
	var actor: String = str(ctx["actor"])
	var target: String = str(ctx["target"])
	var skill_id: String = str(ctx["skill_id"])
	var elem: int = int(ctx["elem"])
	var outcome: String = str(ctx["outcome"])
	var crit: bool = bool(ctx["crit"])
	var big: bool = bool(ctx["big"])
	var home: Vector3 = ctx["home"]
	var tgt_pos: Vector3 = ctx["tgt_pos"]
	var flat_dir: Vector3 = ctx["flat_dir"]
	var side_dir: Vector3 = ctx["side_dir"]
	var closeup_t: float = float(ctx["closeup_t"])
	var action_t: float = float(ctx["action_t"])
	var hold_t: float = float(ctx["hold_t"])
	var ret_t: float = float(ctx["ret_t"])
	var spd: float = float(ctx["spd"])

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
			BattleChoreo3D.play_legend_clip(a, "attack", 0.08, spd)
		if vfx != null and is_instance_valid(h):
			vfx.dash_trail(h, elem, action_t)
			if not (skill_id in BattleChoreo3D.IMPACT_PHYSICAL_SKILLS):
				vfx.skill_effect(
					skill_id, elem,
					home + Vector3(0.0, 0.52, 0.0), strike_pos + Vector3(0.0, 0.52, 0.0), action_t
				)
	)
	if h != null:
		tw.tween_method(
			BattleChoreo3D._arc_pos.bind(h, home, strike_pos, 0.34), 0.0, 1.0, action_t
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	else:
		tw.tween_interval(action_t)
	tw.tween_callback(
		_on_legend_impact.bind(actor, target, elem, outcome, crit, big, flat_dir, skill_id)
	)
	tw.tween_interval(hold_t)
	if h != null:
		tw.tween_method(
			BattleChoreo3D._arc_pos.bind(h, strike_pos, home, 0.42), 0.0, 1.0, ret_t
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(h, "scale", base_sc, ret_t)
	else:
		tw.tween_interval(ret_t)
	tw.tween_callback(_finish_legend_attack.bind(a, spd))


func _chain_magic(tw: Tween, ctx: Dictionary) -> void:
	var cam: BattleCamera3D = ctx["cam"]
	var vfx: BattleVFX3D = ctx["vfx"]
	var a: Tubby3D = ctx["a"]
	var t_f: Tubby3D = ctx["t_f"]
	var actor: String = str(ctx["actor"])
	var target: String = str(ctx["target"])
	var skill_id: String = str(ctx["skill_id"])
	var elem: int = int(ctx["elem"])
	var outcome: String = str(ctx["outcome"])
	var crit: bool = bool(ctx["crit"])
	var big: bool = bool(ctx["big"])
	var home: Vector3 = ctx["home"]
	var tgt_pos: Vector3 = ctx["tgt_pos"]
	var flat_dir: Vector3 = ctx["flat_dir"]
	var side_dir: Vector3 = ctx["side_dir"]
	var closeup_t: float = float(ctx["closeup_t"])
	var action_t: float = float(ctx["action_t"])
	var hold_t: float = float(ctx["hold_t"])
	var ret_t: float = float(ctx["ret_t"])
	var spd: float = float(ctx["spd"])

	var from_pos: Vector3 = (
		BattleChoreo3D.legend_bone_pos(
			a, "fx_head" if skill_id == "bolt_hit" else "fx_hand_r", "body"
		)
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
			BattleChoreo3D.play_legend_clip(a, "cast", 0.08, spd)
		if vfx != null:
			vfx.skill_effect(skill_id, elem, from_pos, to_pos, action_t)
	)
	tw.tween_interval(action_t)
	tw.tween_callback(
		_on_legend_impact.bind(actor, target, elem, outcome, crit, big, flat_dir, skill_id)
	)
	tw.tween_interval(hold_t + ret_t)
	tw.tween_callback(_finish_legend_attack.bind(a, spd))


func _on_legend_impact(
	actor: String, target: String, elem: int, outcome: String,
	crit: bool, _big: bool, flat_dir: Vector3, skill_id: String = ""
) -> void:
	var ch: BattleChoreo3D = _choreo()
	if ch == null:
		return
	ch._on_impact(actor, target, elem, outcome, crit, true, flat_dir, skill_id)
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
		var ptw: Tween = ch._track()
		ptw.tween_method(_fade_legend_post, 1.0, 0.0, 0.16 / spd).set_trans(Tween.TRANS_QUAD)


func _fade_legend_post(w: float) -> void:
	_stage.set_post_param("flash_amount", maxf(0.0, (w - 0.55) / 0.45) * 0.22)
	_stage.set_post_param("radial_blur", w * 0.36)
	_stage.set_post_param("chromatic", w * 0.30)


func _finish_legend_attack(a_v: Variant, spd: float) -> void:
	if is_instance_valid(a_v):
		var a: Tubby3D = a_v as Tubby3D
		BattleChoreo3D.set_legend_eye_glow(a, 0.0)
		BattleChoreo3D.set_legend_wind(a, 0.0)
	_stage.reset_post_fx()
	_stage.return_to_overview(0.36 / spd)
