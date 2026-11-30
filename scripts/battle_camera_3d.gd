class_name BattleCamera3D
extends Camera3D
## HSR-like battle camera rig: cubic-eased shots, idle breathing drift,
## trauma-squared shake (respecting Settings reduce_shake), victory orbit,
## and generic keyframe play_shot(keys) for cutscenes.

const OVERVIEW_POS: Vector3 = Vector3(0.0, 1.62, 5.75)
const OVERVIEW_LOOK: Vector3 = Vector3(0.0, 0.68, -0.10)
const OVERVIEW_FOV: float = 38.0

const TRAUMA_DECAY: float = 1.5
const SHAKE_MAX_OFFSET: Vector2 = Vector2(0.16, 0.12)
const SHAKE_MAX_ROLL: float = 0.042
const REDUCE_SHAKE_SCALE: float = 0.35

var _shot_name: String = "overview"
var _cur_pos: Vector3 = OVERVIEW_POS
var _cur_look: Vector3 = OVERVIEW_LOOK
var _cur_fov: float = OVERVIEW_FOV
var _cur_roll: float = 0.0

var _from_pos: Vector3 = OVERVIEW_POS
var _from_look: Vector3 = OVERVIEW_LOOK
var _from_fov: float = OVERVIEW_FOV
var _from_roll: float = 0.0
var _keys: Array = []
var _key_idx: int = 0
var _key_elapsed: float = 0.0
var _playing: bool = false
var _on_finish_shot: String = ""

var _orbit_active: bool = false
var _orbit_center: Vector3 = Vector3.ZERO
var _orbit_radius: float = 4.2
var _orbit_height: float = 1.48
var _orbit_angle: float = 0.0
var _orbit_base_angle: float = 0.0
var _orbit_time: float = 0.0

var _trauma: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	near = 0.1
	far = 180.0
	fov = OVERVIEW_FOV
	current = true
	_apply_camera_transform()


func snap_to(pos: Vector3, look: Vector3, p_fov: float, shot_name: String = "overview") -> void:
	_playing = false
	_orbit_active = false
	_keys.clear()
	_shot_name = shot_name
	_cur_pos = pos
	_cur_look = look
	_cur_fov = p_fov
	_cur_roll = 0.0
	_from_pos = pos
	_from_look = look
	_from_fov = p_fov
	_from_roll = 0.0
	_apply_camera_transform()


## Plays a sequence of keyframes: each entry is {pos, look, fov, dur, roll?, ease?, unscaled?}.
## Reused by 3D-3 ult cutscenes as well as all standard battle shots.
func play_shot(keys: Array, shot_name: String = "", finish_shot: String = "") -> void:
	_orbit_active = false
	if shot_name != "":
		_shot_name = shot_name
	_on_finish_shot = finish_shot
	_keys = keys.duplicate(true)
	if _keys.is_empty():
		_playing = false
		return
	_key_idx = 0
	_key_elapsed = 0.0
	_from_pos = _cur_pos
	_from_look = _cur_look
	_from_fov = _cur_fov
	_from_roll = _cur_roll
	_playing = true
	# Handle zero-duration initial snap keyframe immediately
	var first_dur: float = float((_keys[0] as Dictionary).get("dur", 0.0))
	if first_dur <= 0.0001:
		var k0: Dictionary = _keys[0]
		_cur_pos = k0.get("pos", _cur_pos)
		_cur_look = k0.get("look", _cur_look)
		_cur_fov = float(k0.get("fov", _cur_fov))
		_cur_roll = float(k0.get("roll", 0.0))
		_from_pos = _cur_pos
		_from_look = _cur_look
		_from_fov = _cur_fov
		_from_roll = _cur_roll
		_key_idx = 1
		if _key_idx >= _keys.size():
			_playing = false
			if _on_finish_shot != "":
				_shot_name = _on_finish_shot
		_apply_camera_transform()


func play_overview(dur: float = 0.45) -> void:
	play_shot(
		[{
			"pos": OVERVIEW_POS, "look": OVERVIEW_LOOK, "fov": OVERVIEW_FOV,
			"roll": 0.0, "dur": maxf(0.0, dur),
		}],
		"overview"
	)


func play_legend_intro(
	hero_pos: Vector3, side: String, speed: float = 1.0, fighter: Tubby3D = null
) -> float:
	var spd: float = maxf(speed, 0.1)
	var d1: float = 0.62 / spd
	var d2: float = 0.52 / spd
	var d3: float = 0.68 / spd
	var sgn: float = 1.0 if side == "pl" else -1.0
	var close_a: Vector3
	var close_b: Vector3
	var close_look: Vector3
	var fov_a: float = 34.0
	if fighter != null and fighter.is_inside_tree():
		var f_a: Dictionary = hero_front_shot(fighter, {
			"fov": 34.0, "letterbox": false, "yaw_bias": 0.34,
			"pitch_drop": 0.24, "full_body": false, "dist_scale": 1.02,
		})
		var f_b: Dictionary = hero_front_shot(fighter, {
			"fov": 35.5, "letterbox": false, "yaw_bias": 0.44,
			"pitch_drop": 0.14, "full_body": false, "dist_scale": 1.12,
		})
		close_a = f_a["pos"]
		close_b = f_b["pos"]
		close_look = f_a["look"]
		fov_a = float(f_a["fov"])
	else:
		close_look = hero_pos + Vector3(0.0, 0.95, 0.0)
		close_a = hero_pos + Vector3(sgn * 1.85, 0.85, 2.75)
		close_b = hero_pos + Vector3(sgn * 2.25, 1.10, 3.05)
	var keys: Array = [
		{
			"pos": close_a, "look": close_look, "fov": fov_a,
			"roll": -0.04 * sgn, "dur": 0.0,
		},
		{
			"pos": close_b, "look": close_look + Vector3(0.0, 0.04, 0.0), "fov": fov_a + 1.5,
			"roll": -0.015 * sgn, "ease": "out", "dur": d1,
		},
		{
			"pos": close_b.lerp(OVERVIEW_POS, 0.18), "look": close_look, "fov": fov_a + 2.5,
			"roll": 0.0, "ease": "linear", "dur": d2,
		},
		{
			"pos": OVERVIEW_POS, "look": OVERVIEW_LOOK, "fov": OVERVIEW_FOV,
			"roll": 0.0, "ease": "cubic", "dur": d3,
		},
	]
	play_shot(keys, "intro", "overview")
	return d1 + d2 + d3


## Computes world-space framing metrics for a fighter using Legend3D.local_bounds() and head bone.
static func hero_frame_info(fighter: Tubby3D) -> Dictionary:
	var xf: Transform3D = fighter.global_transform
	var fwd := Vector3(xf.basis.z.x, 0.0, xf.basis.z.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.BACK
	var right: Vector3 = Vector3.UP.cross(fwd).normalized()
	var front_side: Vector3 = right if right.z >= 0.0 else -right
	var lb: AABB = (
		(fighter as Legend3D).local_bounds() if fighter is Legend3D
		else AABB(Vector3(-0.45, 0.0, -0.35), Vector3(0.90, 1.15, 0.70))
	)
	var sc_v: Vector3 = xf.basis.get_scale()
	var sc: float = maxf(0.1, (sc_v.x + sc_v.y + sc_v.z) / 3.0)
	var min_y: float = xf.origin.y + lb.position.y * sc
	var max_y: float = xf.origin.y + lb.end.y * sc
	var height: float = maxf(0.95, max_y - min_y)
	var half_w: float = maxf(absf(lb.position.x), absf(lb.end.x)) * sc
	var front_z: float = maxf(0.35, lb.end.z * sc)
	var head_p: Vector3 = (
		(fighter as Legend3D).bone_position("head") if fighter is Legend3D
		else fighter.anchor_position("head")
	)
	var chest_p: Vector3 = (
		(fighter as Legend3D).bone_position("chest") if fighter is Legend3D
		else fighter.anchor_position("body")
	)
	return {
		"origin": xf.origin, "fwd": fwd, "front_side": front_side,
		"min_y": min_y, "max_y": max_y, "height": height,
		"half_w": half_w, "front_z": front_z,
		"head": head_p, "chest": chest_p,
	}


## Computes an unobstructed 3/4-front hero camera {pos, look, fov} with guaranteed bounds clearance.
static func hero_front_shot(fighter: Tubby3D, opts: Dictionary = {}) -> Dictionary:
	var info: Dictionary = hero_frame_info(fighter)
	var fwd: Vector3 = info["fwd"]
	var front_side: Vector3 = info["front_side"]
	var origin: Vector3 = info["origin"]
	var min_y: float = float(info["min_y"])
	var max_y: float = float(info["max_y"])
	var height: float = float(info["height"])
	var half_w: float = float(info["half_w"])
	var front_z: float = float(info["front_z"])
	var head_p: Vector3 = info["head"]
	var chest_p: Vector3 = info["chest"]

	var fov_v: float = float(opts.get("fov", 36.0))
	var lift: float = float(opts.get("lift", 0.0))
	var letterbox: bool = bool(opts.get("letterbox", true))
	var full_body: bool = bool(opts.get("full_body", false))
	var yaw_bias: float = float(opts.get("yaw_bias", 0.36))
	var pitch_drop: float = float(opts.get("pitch_drop", 0.28))
	var dist_scale: float = float(opts.get("dist_scale", 1.0))

	var top_y: float = max_y + lift + 0.14
	var bot_y: float = min_y + lift - 0.06
	var look_y: float
	var need_half_h: float
	if full_body:
		look_y = lerpf(bot_y, top_y, 0.50)
		need_half_h = maxf((top_y - bot_y) * 0.54, 0.72)
	else:
		var upper_mid: float = lerpf(chest_p.y + lift, top_y, 0.44)
		look_y = maxf(head_p.y + lift * 0.80 - height * 0.06, upper_mid)
		need_half_h = maxf(top_y - look_y + 0.08, height * 0.44)

	var tan_half: float = tan(deg_to_rad(fov_v * 0.5))
	var usable_v: float = 0.74 if letterbox else 0.84
	var dist_v: float = need_half_h / maxf(tan_half * usable_v, 0.05)
	var dist_h: float = (half_w * 1.18) / maxf(tan_half * 2.45 * 0.82, 0.1)
	var dist_clear: float = front_z + maxf(1.85, half_w * 1.15)
	var dist: float = maxf(dist_v, maxf(dist_h, dist_clear)) * dist_scale

	var cam_dir: Vector3 = (fwd + front_side * yaw_bias).normalized()
	var anchor_xz := Vector3(
		lerpf(origin.x, head_p.x, 0.45),
		0.0,
		lerpf(origin.z, head_p.z, 0.45)
	)
	var cam_y: float = maxf(0.58, look_y - pitch_drop)
	return {
		"pos": anchor_xz + cam_dir * dist + Vector3(0.0, cam_y, 0.0),
		"look": anchor_xz + Vector3(0.0, look_y, 0.0),
		"fov": fov_v,
	}


func play_intro(speed: float = 1.0) -> float:
	var spd: float = maxf(speed, 0.1)
	var d1: float = 0.75 / spd
	var d2: float = 0.65 / spd
	var keys: Array = [
		{
			"pos": Vector3(1.15, 2.30, 6.55),
			"look": Vector3(0.30, 0.62, -0.30),
			"fov": 40.0,
			"dur": 0.0,
		},
		{
			"pos": Vector3(-0.90, 1.56, 5.25),
			"look": Vector3(-0.15, 0.56, -0.05),
			"fov": 37.0,
			"dur": d1,
		},
		{
			"pos": OVERVIEW_POS,
			"look": OVERVIEW_LOOK,
			"fov": OVERVIEW_FOV,
			"dur": d2,
		},
	]
	play_shot(keys, "intro", "overview")
	return d1 + d2


func play_attack_shot(actor: String, speed: float = 1.0) -> void:
	var spd: float = maxf(speed, 0.1)
	if actor == "pl":
		play_shot(
			[{
				"pos": Vector3(-2.30, 1.44, 2.95),
				"look": Vector3(0.65, 0.62, -0.35),
				"fov": 35.0,
				"dur": 0.24 / spd,
			}],
			"attack_pl"
		)
	else:
		play_shot(
			[{
				"pos": Vector3(2.85, 1.50, 1.55),
				"look": Vector3(-0.70, 0.58, 0.35),
				"fov": 35.0,
				"dur": 0.24 / spd,
			}],
			"attack_en"
		)


func play_impact_shot(target: String, strong: bool, speed: float = 1.0) -> void:
	var spd: float = maxf(speed, 0.1)
	var push_fov: float = 31.5 if strong else 34.0
	if target == "en":
		play_shot(
			[{
				"pos": Vector3(-0.35, 1.40, 3.85 if strong else 4.20),
				"look": Vector3(1.10, 0.62, -0.45),
				"fov": push_fov,
				"dur": 0.10 / spd,
			}],
			"impact"
		)
	else:
		play_shot(
			[{
				"pos": Vector3(0.55, 1.40, 4.15 if strong else 4.45),
				"look": Vector3(-0.95, 0.60, 0.35),
				"fov": push_fov,
				"dur": 0.10 / spd,
			}],
			"impact"
		)


func play_ko_shot(target_pos: Vector3, speed: float = 1.0) -> void:
	var spd: float = maxf(speed, 0.1)
	var cam_pos: Vector3 = Vector3(target_pos.x * 0.55, 1.28, target_pos.z + 3.45)
	play_shot(
		[{
			"pos": cam_pos,
			"look": target_pos + Vector3(0.0, 0.45, 0.0),
			"fov": 31.0,
			"dur": 0.45 / spd,
		}],
		"ko"
	)


func play_swap_shot(side: String, speed: float = 1.0) -> void:
	var spd: float = maxf(speed, 0.1)
	var cam_pos: Vector3 = (
		Vector3(-0.65, 1.56, 4.95) if side == "pl" else Vector3(0.65, 1.56, 4.65)
	)
	var look_pos: Vector3 = (
		Vector3(-1.45, 0.60, 0.55) if side == "pl" else Vector3(1.45, 0.60, -0.55)
	)
	play_shot(
		[{"pos": cam_pos, "look": look_pos, "fov": 36.0, "dur": 0.28 / spd}],
		"swap"
	)


func play_victory_orbit(center: Vector3, speed: float = 1.0) -> void:
	var spd: float = maxf(speed, 0.1)
	var focus: Vector3 = center + Vector3(-0.45 if center.x < 0.0 else 0.45, 0.58, 0.10)
	_orbit_center = focus
	_orbit_radius = 3.85
	_orbit_height = 1.42
	# Position on the front side of the winning team so their happy faces beam toward the camera
	_orbit_base_angle = 0.72 if center.x < 0.0 else -0.48
	_orbit_angle = _orbit_base_angle
	_orbit_time = 0.0
	var start_pos: Vector3 = _orbit_center + Vector3(
		sin(_orbit_angle) * _orbit_radius,
		_orbit_height - _orbit_center.y,
		cos(_orbit_angle) * _orbit_radius
	)
	play_shot(
		[{"pos": start_pos, "look": _orbit_center, "fov": 35.0, "dur": 0.45 / spd}],
		"victory"
	)
	_orbit_active = true


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func shot_name() -> String:
	return _shot_name


func is_playing_shot() -> bool:
	return _playing


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	_t += dt
	_trauma = maxf(0.0, _trauma - dt * TRAUMA_DECAY)

	if _playing and _key_idx < _keys.size():
		var k: Dictionary = _keys[_key_idx]
		var dur: float = maxf(float(k.get("dur", 0.0)), 0.0001)
		var step_dt: float = dt
		if bool(k.get("unscaled", false)):
			step_dt = minf(delta / maxf(Engine.time_scale, 0.05), 0.05)
		_key_elapsed += step_dt
		var u: float = clampf(_key_elapsed / dur, 0.0, 1.0)
		var e: float = _eval_ease(u, str(k.get("ease", "cubic")))
		var tgt_pos: Vector3 = k.get("pos", _from_pos)
		var tgt_look: Vector3 = k.get("look", _from_look)
		var tgt_fov: float = float(k.get("fov", _from_fov))
		var tgt_roll: float = float(k.get("roll", 0.0))
		_cur_pos = _from_pos.lerp(tgt_pos, e)
		_cur_look = _from_look.lerp(tgt_look, e)
		_cur_fov = lerpf(_from_fov, tgt_fov, e)
		_cur_roll = lerpf(_from_roll, tgt_roll, e)
		if u >= 1.0:
			_from_pos = tgt_pos
			_from_look = tgt_look
			_from_fov = tgt_fov
			_from_roll = tgt_roll
			_key_idx += 1
			_key_elapsed = 0.0
			if _key_idx >= _keys.size():
				_playing = false
				if _on_finish_shot != "":
					_shot_name = _on_finish_shot
	elif _orbit_active:
		_orbit_time += dt
		_orbit_angle = _orbit_base_angle + sin(_orbit_time * 0.48) * 0.28
		_cur_pos = _orbit_center + Vector3(
			sin(_orbit_angle) * _orbit_radius,
			_orbit_height - _orbit_center.y + sin(_orbit_time * 0.7) * 0.06,
			cos(_orbit_angle) * _orbit_radius
		)
		_cur_look = _orbit_center
		_cur_roll = lerpf(_cur_roll, 0.0, minf(1.0, dt * 6.0))

	_apply_camera_transform()


func _apply_camera_transform() -> void:
	var drift_w: float = 1.0 if _shot_name == "overview" else 0.30
	if _shot_name == "intro":
		drift_w = 0.15
	elif _shot_name.begins_with("ult"):
		drift_w = 0.06
	var drift_pos: Vector3 = Vector3(
		sin(_t * 0.72) * 0.045 + cos(_t * 0.41) * 0.020,
		sin(_t * 1.15) * 0.024,
		cos(_t * 0.53) * 0.025
	) * drift_w
	var drift_look: Vector3 = Vector3(
		cos(_t * 0.64) * 0.018,
		sin(_t * 0.95) * 0.014,
		0.0
	) * drift_w

	var pos: Vector3 = _cur_pos + drift_pos
	var look: Vector3 = _cur_look + drift_look
	var dir: Vector3 = look - pos
	if dir.length_squared() < 0.0001:
		dir = Vector3(0.0, 0.0, -1.0)
	var basis: Basis = Basis.looking_at(dir, Vector3.UP)
	if absf(_cur_roll) > 0.0005:
		basis = basis * Basis(Vector3.BACK, _cur_roll)

	# Trauma-squared camera shake
	if _trauma > 0.001:
		var reduce: bool = bool(Settings.get_value("reduce_shake", false))
		var mult: float = REDUCE_SHAKE_SCALE if reduce else 1.0
		var mag: float = _trauma * _trauma * mult
		var nx: float = sin(_t * 43.1) * 0.65 + cos(_t * 71.3) * 0.35
		var ny: float = cos(_t * 37.7) * 0.65 + sin(_t * 63.9) * 0.35
		var nr: float = sin(_t * 53.3) * 0.6 + cos(_t * 89.1) * 0.4
		pos += basis.x * (nx * SHAKE_MAX_OFFSET.x * mag)
		pos += basis.y * (ny * SHAKE_MAX_OFFSET.y * mag)
		basis = basis * Basis(Vector3.BACK, nr * SHAKE_MAX_ROLL * mag)

	fov = _cur_fov
	transform = Transform3D(basis, pos)


static func _eval_ease(t: float, kind: String) -> float:
	match kind:
		"linear":
			return t
		"out":
			var inv: float = 1.0 - t
			return 1.0 - inv * inv * inv
		"in":
			return t * t * t
		"expo_out":
			return 1.0 if t >= 1.0 else 1.0 - pow(2.0, -10.0 * t)
		"snap":
			return 1.0
	return _cubic_in_out(t)


static func _cubic_in_out(t: float) -> float:
	if t < 0.5:
		return 4.0 * t * t * t
	var f: float = 2.0 * t - 2.0
	return 1.0 + 0.5 * f * f * f
