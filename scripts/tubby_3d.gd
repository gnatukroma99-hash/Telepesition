class_name Tubby3D
extends Tubby3DKit.Appearance
## 3D cel-shaded creature (2.5D HSR look) assembled from assets/models/tubby_kit.glb.
## Public API matches TubbyRig plus 3D gaze, KO, anchors and visible_parts inspection.

const KIT_PATH: String = "res://assets/models/tubby_kit.glb"
const SH_TOON_PATH: String = "res://shaders/toon.gdshader"
const SH_OUTLINE_PATH: String = "res://shaders/outline.gdshader"
const SH_FACE_PATH: String = "res://shaders/tubby_face.gdshader"
const SH_SCREEN_PATH: String = "res://shaders/tubby_screen.gdshader"

const SCREEN_STYLE_IDS: Dictionary = {
	"classic": 0, "heart": 1, "wave": 2, "cracked_fire": 3,
	"aurora": 4, "cracked_red": 5, "galaxy": 6,
}

const SPRING_STIFFNESS: float = 180.0
const SPRING_DAMPING: float = 12.0
const ENTER_DUR: float = 0.35
const KO_FALL_DUR: float = 0.35
const KO_DISSOLVE_DUR: float = 0.50
const SMALL_RING_SCALE: Vector3 = Vector3(0.60, 0.68, 0.60)
const LEGENDARY_GLOW: float = 0.23
const POSE_DUR: float = 0.30

const STATUS_TINTS: Dictionary = {
	"burn": [Color("#ff7a3c"), 0.35],
	"freeze": [Color("#7fd8ff"), 0.42],
	"stun": [Color("#ffe45e"), 0.22],
	"curse": [Color("#9b5cff"), 0.38],
}

static var _kit_cache: PackedScene = null
static var _sh_toon: Shader = null
static var _sh_outline: Shader = null
static var _sh_face: Shader = null
static var _sh_screen: Shader = null
static var _outline_mat: ShaderMaterial = null

var data: Dictionary = {}

var _anim_pivot: Node3D = null
var _kit_root: Node3D = null
var _rig_scale: float = 1.0
var _facing: float = 1.0

var _phase_init: bool = false
var _t: float = 0.0
var _blink_timer: float = 2.6
var _blink_elapsed: float = -1.0
var _in_yard: bool = false
var _pose: String = "stand"
var _sit: float = 0.0
var _doze: float = 0.0
var _walk_speed: float = 0.0
var _walk_weight: float = 0.0
var _walk_phase: float = 0.0
var _stride: float = 0.0
var _wave_duration: float = 0.0
var _wave_left: float = 0.0
var _wave_delay: float = 0.0
var _wave_angle: float = 0.0
var _wave_side: float = -1.0
var _yard_pose_applied: bool = false

var _gaze_target: Vector2 = Vector2.ZERO
var _gaze_cur: Vector2 = Vector2.ZERO
var _head_look_target: Vector2 = Vector2.ZERO
var _head_look_cur: Vector2 = Vector2.ZERO
var _prev_head_bob: float = 0.0
var _prev_world_pos: Vector3 = Vector3.ZERO
var _world_pos_primed: bool = false
var _ant_pos: Vector2 = Vector2.ZERO
var _ant_vel: Vector2 = Vector2.ZERO
var _status_look: String = ""

var _action_tw: Tween = null
var _flash_tw: Tween = null
var _fade_tw: Tween = null
var _retiring_kits: Array[Node] = []
var _retiring_mats: Array = []
var _retire_frames: int = 0
var _idle_paused: bool = false
var _has_shine: bool = false
var _cast_arm_lift: float = 0.0
var _dissolve_val: float = 0.0

var _inst_outline_mat: ShaderMaterial = null
var _shown_parts: PackedStringArray = PackedStringArray()

# Cached bone/part references and rest transforms (zero per-frame lookup/alloc)
var _n_body: Node3D = null
var _n_head: Node3D = null
var _n_arm_l: Node3D = null
var _n_arm_r: Node3D = null
var _n_leg_l: Node3D = null
var _n_leg_r: Node3D = null
var _n_tail: Node3D = null
var _n_twin_tail: Node3D = null
var _n_ears: Node3D = null
var _n_ant: Node3D = null
var _n_wings: Node3D = null
var _n_rune_ring: Node3D = null
var _n_halo: Node3D = null
var _n_pumpkin: Node3D = null
var _n_aura: Node3D = null

var _rest_body_pos: Vector3 = Vector3.ZERO
var _rest_head_rot: Vector3 = Vector3.ZERO
var _rest_arm_l_rot: Vector3 = Vector3.ZERO
var _rest_arm_r_rot: Vector3 = Vector3.ZERO
var _rest_leg_l: Transform3D = Transform3D.IDENTITY
var _rest_leg_r: Transform3D = Transform3D.IDENTITY
var _rest_tail_rot: Vector3 = Vector3.ZERO
var _rest_twin_tail_rot: Vector3 = Vector3.ZERO
var _rest_ears_rot: Vector3 = Vector3.ZERO
var _rest_ant_rot: Vector3 = Vector3.ZERO
var _rest_wings_rot: Vector3 = Vector3.ZERO
var _rest_halo_pos: Vector3 = Vector3.ZERO
var _rest_pumpkin_pos: Vector3 = Vector3.ZERO


func _init() -> void:
	_phase_init = true
	_t = randf() * TAU
	_blink_timer = randf_range(2.2, 4.8)


func _exit_tree() -> void:
	_kill_tweens()
	if _fade_tw != null and _fade_tw.is_valid():
		_fade_tw.kill()
	_fade_tw = null
	_flush_retiring_kits(true)


func setup(p: Dictionary, p_scale: float = 1.0, p_facing: float = 1.0) -> void:
	data = p
	_rig_scale = p_scale
	_facing = 1.0 if p_facing >= 0.0 else -1.0
	scale = Vector3.ONE * _rig_scale
	rotation.y = deg_to_rad(20.0) * _facing

	if not _phase_init:
		_phase_init = true
		_t = randf() * TAU
		_blink_timer = randf_range(2.2, 4.8)

	_kill_tweens()
	_clear_yard_motion()
	reset_dissolve()
	_idle_paused = false
	_status_look = ""
	_base_glow = 0.0
	_cast_glow = 0.0
	_cast_arm_lift = 0.0
	_is_ko = false
	_expr = "normal"
	_expr_timer = 0.0
	_gaze_target = Vector2.ZERO
	_gaze_cur = Vector2.ZERO
	_head_look_target = Vector2.ZERO
	_head_look_cur = Vector2.ZERO
	_ant_pos = Vector2.ZERO
	_ant_vel = Vector2.ZERO
	_world_pos_primed = false

	_ensure_pivot()
	_anim_pivot.position = Vector3.ZERO
	_anim_pivot.rotation = Vector3.ZERO
	_anim_pivot.scale = Vector3.ONE

	_clear_kit()
	_ensure_shared_resources()

	var look: Dictionary = CreatureLook.details(data)
	_has_shine = look["shine"]
	_look_glow = LEGENDARY_GLOW if bool(look["glow"]) else 0.0
	var keep: Dictionary = Tubby3DKit.compute_keep_parts(data, look)
	var kit_scene: PackedScene = _load_kit()
	if kit_scene == null:
		_shown_parts = Tubby3DKit.fallback_part_list(keep)
		return

	var inst: Node = kit_scene.instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return
	_kit_root = inst as Node3D
	_anim_pivot.add_child(_kit_root)

	Tubby3DKit.prune_unused_parts(_kit_root, keep)
	_apply_materials(_kit_root, data, look)
	_cache_bones_and_parts(_kit_root)
	_set_flash(0.0)
	_apply_glow()
	_set_dissolve(0.0)


func set_pose(pose: String) -> void:
	if pose not in ["stand", "sit", "sleep"]:
		return
	_in_yard = true
	if _pose == pose:
		return
	_pose = pose
	if pose != "stand":
		set_walk(0.0)
	if pose == "sleep":
		_wave_left = 0.0
		_wave_delay = 0.0
		_wave_angle = 0.0
		set_expression("sleep", 0.0)
	elif _expr == "sleep":
		set_expression("normal", 0.0)


func set_walk(speed: float) -> void:
	_walk_speed = maxf(speed, 0.0)
	if _walk_speed > 0.0:
		_in_yard = true
		set_pose("stand")


func set_facing(dir: float) -> void:
	_in_yard = true
	_facing = 1.0 if dir >= 0.0 else -1.0
	rotation.y = deg_to_rad(30.0) * _facing


func play_wave(dur: float = 1.2) -> void:
	_in_yard = true
	_wave_delay = _wake_for_action()
	_wave_duration = maxf(dur, 0.10)
	_wave_left = _wave_duration
	_wave_side = -_facing
	if is_inside_tree():
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			var cam_x: float = to_local(camera.global_position).x
			if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
				cam_x = global_basis.x.dot(camera.global_basis.z)
			if absf(cam_x) > 0.01:
				_wave_side = signf(cam_x)
	set_expression("happy", _wave_duration + _wave_delay)


func play_attack(crit: bool = false) -> float:
	_clear_yard_motion()
	_ensure_pivot()
	_kill_action_tween()
	_ant_vel += Vector2(10.5 if crit else 7.0, randf_range(-3.0, 3.0))
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	var wind_sc := Vector3(1.12, 0.86, 1.12) if crit else Vector3(1.10, 0.88, 1.10)
	_tw_piv(tw, "scale", wind_sc, 0.08, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_tw_piv(tw, "rotation:x", -0.16 if crit else -0.14, 0.08, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tw.chain()
	_tw_piv(tw, "position:z", 0.34 if crit else 0.28, 0.12, Tween.TRANS_BACK, Tween.EASE_OUT)
	_tw_piv(tw, "rotation:x", 0.26 if crit else 0.24, 0.12, Tween.TRANS_BACK, Tween.EASE_OUT)
	_tw_piv(tw, "scale", Vector3(0.94, 1.10, 1.06), 0.12, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tw.chain()
	_tw_piv_rest(tw, 0.20, Tween.TRANS_QUAD)
	return 0.20


func finish_attack() -> float:
	_ensure_pivot()
	_kill_action_tween()
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	_tw_piv_rest(tw, 0.25, Tween.TRANS_BACK)
	return 0.25


func play_hit(from_dir: float = 0.0) -> void:
	_clear_yard_motion()
	_ensure_pivot()
	set_expression("hurt", 0.55)
	_kill_action_tween()
	var lat: float = -signf(from_dir) if absf(from_dir) > 0.01 else -0.5 * _facing
	_ant_vel += Vector2(-11.5, lat * 6.5)

	if _flash_tw != null and _flash_tw.is_valid():
		_flash_tw.kill()
	_set_flash(1.0)
	_flash_tw = create_tween()
	_flash_tw.tween_method(_set_flash, 1.0, 0.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_IN
	)

	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	_tw_piv(tw, "position", Vector3(lat * 0.12, 0.0, -0.16), 0.06, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tw.tween_property(_anim_pivot, "rotation:x", -0.22, 0.06)
	tw.tween_property(_anim_pivot, "scale", Vector3(1.14, 0.86, 1.14), 0.06)
	tw.chain()
	_tw_piv_rest(tw, 0.20, Tween.TRANS_BACK)


func play_happy(jumps: int = 2) -> void:
	_ensure_pivot()
	var count: int = clampi(jumps, 1, 5)
	var wake: float = _wake_for_action()
	_wave_left = 0.0
	_wave_angle = 0.0
	set_expression("happy", wake + maxf(1.1, float(count) * 0.36 + 0.35))
	_kill_action_tween()
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	if wake > 0.0:
		tw.tween_interval(wake)
		tw.chain()
	for i in range(count):
		if i > 0:
			tw.chain()
		tw.tween_callback(func() -> void:
			_ant_vel += Vector2(4.5, 4.0)
		)
		_tw_piv(tw, "scale", Vector3(1.14, 0.86, 1.14), 0.06, Tween.TRANS_QUAD, Tween.EASE_OUT)
		tw.chain()
		_tw_piv(tw, "position:y", 0.18 if i == 0 else 0.15, 0.12, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_tw_piv(tw, "scale", Vector3(0.92, 1.14, 0.92), 0.12, Tween.TRANS_QUAD, Tween.EASE_OUT)
		tw.chain()
		_tw_piv(tw, "position:y", 0.0, 0.11, Tween.TRANS_QUAD, Tween.EASE_IN)
		tw.tween_property(_anim_pivot, "scale", Vector3(1.10, 0.90, 1.10), 0.11)
	tw.chain()
	_tw_piv_rest(tw, 0.12, Tween.TRANS_BACK)
	if _in_yard and _idle_paused:
		tw.pause()


func play_ko() -> float:
	_clear_yard_motion()
	_ensure_pivot()
	_is_ko = true
	set_expression("ko", 999.0)
	_kill_action_tween()
	_ant_vel += Vector2(-8.0, 6.5)
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	var ko_rot := Vector3(-0.32, 0.0, 1.12 * _facing)
	var ko_pos := Vector3(0.08 * _facing, -0.06, -0.06)
	_tw_piv(tw, "rotation", ko_rot, 0.34, Tween.TRANS_BOUNCE, Tween.EASE_OUT)
	_tw_piv(tw, "position", ko_pos, 0.34, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tw.tween_property(_anim_pivot, "scale", Vector3(1.06, 0.92, 1.06), 0.25)
	tw.chain().tween_callback(play_dissolve.bind(KO_DISSOLVE_DUR))
	return KO_FALL_DUR + KO_DISSOLVE_DUR


func play_enter(from_dir: float = 0.0) -> float:
	_clear_yard_motion()
	_ensure_pivot()
	_kill_action_tween()
	reset_dissolve()
	_is_ko = false
	set_expression("normal", 0.0)
	var sgn: float = signf(from_dir) if absf(from_dir) > 0.01 else -_facing
	var start_x: float = sgn * 1.10
	_anim_pivot.position = Vector3(start_x, 0.0, 0.0)
	_anim_pivot.rotation = Vector3.ZERO
	_anim_pivot.scale = Vector3(0.92, 1.08, 0.92)
	_ant_vel += Vector2(-7.0, -sgn * 6.0)
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	tw.tween_method(_step_enter_arc.bind(start_x), 0.0, 1.0, 0.24).set_trans(
		Tween.TRANS_CUBIC
	).set_ease(Tween.EASE_OUT)
	tw.chain()
	tw.tween_property(_anim_pivot, "position", Vector3.ZERO, 0.04)
	tw.tween_property(_anim_pivot, "scale", Vector3(1.14, 0.86, 1.14), 0.04)
	tw.chain()
	_tw_piv(tw, "scale", Vector3.ONE, 0.07, Tween.TRANS_BACK, Tween.EASE_OUT)
	return ENTER_DUR


func set_status_look(status_id: String) -> void:
	_status_look = status_id
	if STATUS_TINTS.has(status_id):
		var spec: Array = STATUS_TINTS[status_id]
		set_status_tint(spec[0] as Color, float(spec[1]))
	else:
		set_status_tint(Color.WHITE, 0.0)
	set_idle_paused(status_id == "freeze")


func look_at_point(world_pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var local_target: Vector3 = to_local(world_pos)
	var head_origin: Vector3 = Vector3(0.0, 0.68, 0.0)
	if _n_head != null:
		head_origin = to_local(_n_head.global_position)
	var d: Vector3 = local_target - head_origin
	var fwd: float = maxf(d.z, 0.25)
	var gx: float = clampf(d.x / fwd, -1.0, 1.0)
	var gy: float = clampf(-d.y / fwd, -1.0, 1.0)
	_gaze_target = Vector2(gx, gy)
	_head_look_target = Vector2(
		clampf(atan2(d.x, maxf(d.z, 0.3)), -0.32, 0.32),
		clampf(-atan2(d.y, maxf(d.z, 0.3)), -0.18, 0.18)
	)


func clear_look() -> void:
	_gaze_target = Vector2.ZERO
	_head_look_target = Vector2.ZERO


func anchor_position(kind: String = "head") -> Vector3:
	if kind == "feet":
		return global_position
	if kind == "body":
		if _n_body != null and _n_body.is_inside_tree():
			return _n_body.global_position
		return global_position + Vector3(0.0, 0.42 * _rig_scale, 0.0)
	if _n_head != null and _n_head.is_inside_tree():
		var height: float = 0.66 if _in_yard else 0.16
		return _n_head.global_position + Vector3(0.0, height * _rig_scale, 0.0)
	return global_position + Vector3(0.0, 0.78 * _rig_scale, 0.0)


func visible_parts() -> PackedStringArray:
	return _shown_parts


func play_cast(dur: float = 0.3) -> void:
	_clear_yard_motion()
	_ensure_pivot()
	_kill_action_tween()
	var d: float = maxf(0.08, dur)
	_ant_vel += Vector2(-5.5, 4.0)
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	_tw_piv(tw, "rotation:x", -0.22, d * 0.55, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_tw_piv(tw, "position:y", 0.05, d * 0.55, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_tw_piv(tw, "scale", Vector3(0.94, 1.09, 0.94), d * 0.55, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tw.tween_method(_set_cast_pose, 0.0, 1.0, d * 0.55).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)
	tw.chain()
	_tw_piv(tw, "rotation", Vector3(0.08, 0.0, 0.0), d * 0.2, Tween.TRANS_QUAD, Tween.EASE_IN)
	_tw_piv(tw, "position:y", 0.0, d * 0.2, Tween.TRANS_QUAD, Tween.EASE_IN)
	_tw_piv(tw, "scale", Vector3(1.06, 0.94, 1.06), d * 0.2, Tween.TRANS_QUAD, Tween.EASE_IN)
	tw.chain()
	_tw_piv_rest(tw, d * 0.25, Tween.TRANS_QUAD)
	tw.tween_method(_set_cast_pose, 1.0, 0.0, d * 0.25).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_OUT
	)


func play_dissolve(dur: float = 0.5) -> void:
	_ensure_pivot()
	if _fade_tw != null and _fade_tw.is_valid():
		_fade_tw.kill()
	var d: float = maxf(0.05, dur)
	var edge_c: Color = Color("#ffe45e")
	if not data.is_empty():
		var e1: int = clampi(int(data.get("e1", 0)), 0, GameData.ELEMENTS.size() - 1)
		edge_c = Color(str(GameData.ELEMENTS[e1]["c"])).lerp(Color("#fff2a8"), 0.55)
	_set_dissolve_color(edge_c)
	_fade_tw = create_tween()
	_fade_tw.tween_method(
		_set_dissolve, _dissolve_val, 1.0, d
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade_tw.tween_callback(hide)


func reset_dissolve() -> void:
	if _fade_tw != null and _fade_tw.is_valid():
		_fade_tw.kill()
	_fade_tw = null
	_set_dissolve(0.0)
	show()
	if _anim_pivot != null:
		_anim_pivot.scale = Vector3.ONE


func set_idle_paused(on: bool) -> void:
	_idle_paused = on
	if _in_yard and _action_tw != null and _action_tw.is_valid():
		if on:
			_action_tw.pause()
		else:
			_action_tw.play()


func _process(delta: float) -> void:
	_flush_retiring_kits(false)
	if data.is_empty() or (_in_yard and _idle_paused):
		return
	var dt: float = minf(delta, 0.05)

	# Expression timer
	if _expr_timer > 0.0 and _expr != "ko":
		_expr_timer -= dt
		if _expr_timer <= 0.0:
			set_expression("sleep" if _pose == "sleep" else "normal", 0.0)

	# Smooth eye gaze & head look
	var look_w: float = minf(1.0, dt * 10.0)
	_gaze_cur = _gaze_cur.lerp(_gaze_target, look_w)
	_head_look_cur = _head_look_cur.lerp(_head_look_target, minf(1.0, dt * 7.0))
	if _face_mat != null:
		_face_mat.set_shader_parameter("gaze", _gaze_cur)

	if _idle_paused:
		_apply_cast_arms(0.0)
		return

	_t += dt

	# Smooth blink animation
	_update_blink(dt)

	if _kit_root == null or _is_ko:
		return
	if _has_shine and _screen_mat != null:
		_screen_mat.set_shader_parameter("shine_time", _t)
	if _in_yard:
		_step_yard(dt)

	# Idle bob + breathing with phase lag: body (0), head (-0.12), ears/ant (-0.22), tail (-0.30)
	var bob_body: float = sin(_t * 2.8)
	var bob_head: float = sin((_t - 0.12) * 2.8)
	var bob_ears: float = sin((_t - 0.22) * 2.8)
	var bob_tail: float = sin((_t - 0.30) * 3.4)

	if _n_body != null:
		var breath_y: float = 1.0 + sin(_t * 2.2) * 0.03
		var breath_xz: float = 1.0 / sqrt(breath_y)
		_n_body.position.y = _rest_body_pos.y + bob_body * 0.020
		_n_body.scale = Vector3(breath_xz, breath_y, breath_xz)
	if _n_head != null:
		_n_head.rotation = _rest_head_rot + Vector3(
			bob_head * 0.045 + _head_look_cur.y,
			_head_look_cur.x,
			sin((_t - 0.12) * 1.4) * 0.035
		)
	if _n_ears != null:
		_n_ears.rotation = _rest_ears_rot + Vector3(
			bob_ears * 0.04, 0.0, sin((_t - 0.22) * 2.2) * 0.055
		)
	_apply_cast_arms(sin(_t * 3.0) * 0.09)
	if _in_yard:
		_apply_yard_pose()
	if _n_tail != null:
		_n_tail.rotation.y = _rest_tail_rot.y + bob_tail * 0.24
	if _n_twin_tail != null:
		_n_twin_tail.rotation.y = _rest_twin_tail_rot.y - bob_tail * 0.24

	# Damped spring on antenna reacting to head bob, world dash/knockback velocity and impulses
	var head_vel_y: float = (bob_head - _prev_head_bob) / maxf(dt, 0.001)
	_prev_head_bob = bob_head
	var move_inertia := Vector2.ZERO
	if is_inside_tree():
		var piv_p: Vector3 = _anim_pivot.position if _anim_pivot != null else Vector3.ZERO
		var wpos: Vector3 = global_position + piv_p
		if _world_pos_primed:
			var disp: Vector3 = wpos - _prev_world_pos
			if disp.length_squared() < 2.25:
				var lvel: Vector3 = global_transform.basis.inverse() * (disp / maxf(dt, 0.001))
				move_inertia = Vector2(
					clampf(-lvel.z * 0.09, -0.35, 0.35), clampf(-lvel.x * 0.09, -0.35, 0.35)
				)
		_prev_world_pos = wpos
		_world_pos_primed = true
	if _n_ant != null:
		var sub_dt: float = minf(dt, 0.025)
		var target_ant := Vector2(
			bob_ears * 0.06 - clampf(head_vel_y * 0.025, -0.25, 0.25) + move_inertia.x,
			sin((_t - 0.22) * 1.9) * 0.05 - _head_look_cur.x * 0.25 + move_inertia.y
		)
		var force: Vector2 = (target_ant - _ant_pos) * SPRING_STIFFNESS - _ant_vel * SPRING_DAMPING
		_ant_vel += force * sub_dt
		_ant_pos = (_ant_pos + _ant_vel * sub_dt).clamp(Vector2(-0.45, -0.45), Vector2(0.45, 0.45))
		_n_ant.rotation = _rest_ant_rot + Vector3(_ant_pos.x, 0.0, _ant_pos.y)
	if _n_wings != null:
		var flap: float = sin(_t * 4.5)
		_n_wings.rotation.x = _rest_wings_rot.x + flap * 0.09
		_n_wings.scale = Vector3(1.0 + flap * 0.05, 1.0, 1.0)
	if _n_rune_ring != null:
		_n_rune_ring.rotation.y += dt * 0.75
	if _n_halo != null:
		_n_halo.position.y = _rest_halo_pos.y + sin(_t * 3.5) * 0.018
		_n_halo.rotation.y += dt * 1.1
	if _n_pumpkin != null:
		_n_pumpkin.position.y = _rest_pumpkin_pos.y + sin(_t * 3.2) * 0.028
	if _n_aura != null:
		_n_aura.rotation.y += dt * 1.4


func _update_blink(dt: float) -> void:
	if _face_mat == null:
		return
	if _blink_elapsed >= 0.0:
		_blink_elapsed += dt
		var dur: float = 0.14
		if _blink_elapsed >= dur:
			_blink_elapsed = -1.0
			_blink_timer = randf_range(2.4, 5.2)
			_face_mat.set_shader_parameter("blink", 0.0)
		else:
			var phase: float = _blink_elapsed / dur
			var v: float = sin(phase * PI)
			_face_mat.set_shader_parameter("blink", v)
	else:
		_blink_timer -= dt
		if _blink_timer <= 0.0:
			_blink_elapsed = 0.0


func _wake_for_action() -> float:
	if _pose == "sleep" or _doze > 0.0 or _expr == "sleep":
		set_pose("stand")
		return POSE_DUR if _sit > 0.0 else 0.0
	return 0.0


func _step_yard(dt: float) -> void:
	_sit = move_toward(_sit, 0.0 if _pose == "stand" else 1.0, dt / POSE_DUR)
	_doze = move_toward(_doze, 1.0 if _pose == "sleep" else 0.0, dt / POSE_DUR)
	_walk_weight = move_toward(_walk_weight, 1.0 if _walk_speed > 0.0 else 0.0, dt * 8.0)
	if _walk_speed > 0.0:
		_walk_phase = fposmod(_walk_phase + dt * TAU * 1.8 * _walk_speed, TAU)
	_stride = sin(_walk_phase) * _walk_weight
	if _wave_delay > 0.0:
		_wave_delay = maxf(_wave_delay - dt, 0.0)
	elif _wave_left > 0.0:
		_wave_left = maxf(_wave_left - dt, 0.0)
		var age: float = _wave_duration - _wave_left
		var rise: float = smoothstep(0.0, minf(_wave_duration * 0.4, 0.16), minf(age, _wave_left))
		_wave_angle = (2.07 + sin(age * TAU * 3.1) * 0.38) * rise


func _apply_yard_pose() -> void:
	var active: bool = _sit > 0.0 or _doze > 0.0 or _walk_weight > 0.0 or _wave_angle > 0.0
	if not active and not _yard_pose_applied:
		return
	# Restore the kit once on the frame that yard motion settles back to standing.
	_yard_pose_applied = active
	var sit: float = smoothstep(0.0, 1.0, _sit)
	var doze: float = smoothstep(0.0, 1.0, _doze)
	_kit_root.position.y = 0.047 * _stride * _stride
	_kit_root.rotation.z = _stride * 0.075
	if _n_body != null:
		_n_body.position.y = lerpf(_n_body.position.y, _rest_body_pos.y - 0.012, doze)
		_n_body.position.y -= sit * 0.13
		var breath: float = lerpf(_n_body.scale.y, 1.0 + sin(_t * 1.55) * 0.068, doze)
		var width: float = 1.0 / sqrt(breath)
		_n_body.scale = Vector3(width, breath, width)
	if _n_head != null:
		_n_head.rotation.x += doze * (0.22 + sin(_t * 1.55) * 0.043)
		_n_head.rotation.z -= doze * 0.13
	var tuck: float = 0.024 * sit + 0.034 * sin(sit * PI)
	_pose_leg(_n_leg_l, _rest_leg_l, 1.0, sit, tuck)
	_pose_leg(_n_leg_r, _rest_leg_r, -1.0, sit, tuck)
	_pose_arm(_n_arm_l, 1.0, sit)
	_pose_arm(_n_arm_r, -1.0, sit)


func _pose_leg(leg: Node3D, rest: Transform3D, side: float, sit: float, tuck: float) -> void:
	if leg == null:
		return
	var angles := Vector3(-1.28 * sit + side * _stride * 0.60, side * sit * 0.19, 0.0)
	var lift: float = maxf(0.0, -side * _stride) * 0.036
	var offset := Vector3(side * sit * 0.023, tuck + lift, sit * 0.045)
	leg.transform = Transform3D(Basis.from_euler(angles) * rest.basis, rest.origin + offset)


func _pose_arm(arm: Node3D, side: float, sit: float) -> void:
	if arm == null:
		return
	var wave: float = _wave_angle if side == _wave_side else 0.0
	arm.rotation.x -= sit * 0.47 + side * _stride * 0.49 + wave * 0.16
	arm.rotation.y -= side * wave * 0.11
	arm.rotation.z += side * wave


func _clear_yard_motion() -> void:
	if not _in_yard:
		return
	_in_yard = false
	_pose = "stand"
	_sit = 0.0
	_doze = 0.0
	_walk_speed = 0.0
	_walk_weight = 0.0
	_walk_phase = 0.0
	_stride = 0.0
	_wave_left = 0.0
	_wave_delay = 0.0
	_wave_angle = 0.0
	_yard_pose_applied = false
	if _expr == "sleep":
		set_expression("normal", 0.0)
	if _kit_root != null:
		_kit_root.position.y = 0.0
		_kit_root.rotation.z = 0.0
	if _n_body != null:
		_n_body.position = _rest_body_pos
		_n_body.scale = Vector3.ONE
	if _n_head != null:
		_n_head.rotation = _rest_head_rot
	if _n_leg_l != null:
		_n_leg_l.transform = _rest_leg_l
	if _n_leg_r != null:
		_n_leg_r.transform = _rest_leg_r


func _ensure_pivot() -> void:
	if _anim_pivot != null and is_instance_valid(_anim_pivot):
		return
	var existing: Node = get_node_or_null("AnimPivot")
	if existing is Node3D:
		_anim_pivot = existing as Node3D
		return
	_anim_pivot = Node3D.new()
	_anim_pivot.name = "AnimPivot"
	add_child(_anim_pivot)


func _clear_kit() -> void:
	if _kit_root != null and is_instance_valid(_kit_root):
		if is_inside_tree():
			# Keep hidden for one rendered frame so GLES3 never draws freed meshes/overrides.
			_kit_root.visible = false
			_retiring_kits.append(_kit_root)
			if not _mats.is_empty():
				_retiring_mats.append(_mats.duplicate())
			if _inst_outline_mat != null:
				_retiring_mats.append(_inst_outline_mat)
			_retire_frames = 2
		else:
			if _kit_root.get_parent() != null:
				_kit_root.get_parent().remove_child(_kit_root)
			_kit_root.queue_free()
	_kit_root = null
	_face_mat = null
	_screen_mat = null
	_inst_outline_mat = null
	_mats.clear()
	_shown_parts = PackedStringArray()
	_reset_part_refs()


func _reset_part_refs() -> void:
	_n_body = null; _n_head = null; _n_arm_l = null; _n_arm_r = null
	_n_leg_l = null; _n_leg_r = null; _n_third_eye = null
	_n_tail = null; _n_twin_tail = null; _n_ears = null; _n_ant = null
	_n_wings = null; _n_rune_ring = null
	_n_halo = null; _n_pumpkin = null; _n_aura = null


func _flush_retiring_kits(immediate: bool = false) -> void:
	if _retiring_kits.is_empty():
		return
	if not immediate:
		_retire_frames -= 1
		if _retire_frames > 0:
			return
	for node: Node in _retiring_kits:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	_retiring_kits.clear()
	_retiring_mats.clear()


func _step_enter_arc(u: float, start_x: float) -> void:
	if _anim_pivot != null:
		_anim_pivot.position = Vector3(lerpf(start_x, 0.0, u), 0.36 * sin(u * PI), 0.0)


func _tw_piv(
	tw: Tween, prop: NodePath, val: Variant, dur: float,
	trans: Tween.TransitionType, ease_t: Tween.EaseType
) -> void:
	tw.tween_property(_anim_pivot, prop, val, dur).set_trans(trans).set_ease(ease_t)


func _tw_piv_rest(tw: Tween, dur: float, trans: Tween.TransitionType) -> void:
	_tw_piv(tw, "position", Vector3.ZERO, dur, trans, Tween.EASE_OUT)
	_tw_piv(tw, "rotation", Vector3.ZERO, dur, trans, Tween.EASE_OUT)
	_tw_piv(tw, "scale", Vector3.ONE, dur, trans, Tween.EASE_OUT)


func _kill_action_tween() -> void:
	if _action_tw != null and _action_tw.is_valid():
		_action_tw.kill()
	_action_tw = null
	_set_cast_pose(0.0)


func _kill_tweens() -> void:
	_kill_action_tween()
	if _flash_tw != null and _flash_tw.is_valid():
		_flash_tw.kill()
	_flash_tw = null


func _set_flash(v: float) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("flash_amount", v)


func _set_cast_pose(v: float) -> void:
	_cast_arm_lift = clampf(v, 0.0, 1.0)
	_cast_glow = _cast_arm_lift * 0.72
	_apply_glow()
	_apply_cast_arms(0.0)


func _apply_cast_arms(idle_swing: float) -> void:
	var lift: float = _cast_arm_lift
	if _n_arm_l != null:
		_n_arm_l.rotation = _rest_arm_l_rot + Vector3(
			idle_swing * (1.0 - lift) - lift * 0.55, 0.0, lift * 1.15
		)
	if _n_arm_r != null:
		_n_arm_r.rotation = _rest_arm_r_rot + Vector3(
			-idle_swing * (1.0 - lift) - lift * 0.55, 0.0, -lift * 1.15
		)


func _set_dissolve(v: float) -> void:
	_dissolve_val = clampf(v, 0.0, 1.0)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("dissolve", _dissolve_val)
	if _inst_outline_mat != null:
		_inst_outline_mat.set_shader_parameter("dissolve", _dissolve_val)


func _set_dissolve_color(col: Color) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("dissolve_color", col)
	if _inst_outline_mat != null:
		_inst_outline_mat.set_shader_parameter("dissolve_color", col)


static func _load_kit() -> PackedScene:
	if _kit_cache != null:
		return _kit_cache
	if not ResourceLoader.exists(KIT_PATH):
		return null
	var loaded: Resource = load(KIT_PATH)
	if loaded is PackedScene:
		_kit_cache = loaded as PackedScene
	return _kit_cache


static func _ensure_shared_resources() -> void:
	if _sh_toon == null:
		_sh_toon = load(SH_TOON_PATH) as Shader
	if _sh_outline == null:
		_sh_outline = load(SH_OUTLINE_PATH) as Shader
	if _sh_face == null:
		_sh_face = load(SH_FACE_PATH) as Shader
	if _sh_screen == null:
		_sh_screen = load(SH_SCREEN_PATH) as Shader
	if _outline_mat == null and _sh_outline != null:
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = _sh_outline


func _apply_materials(root: Node, p: Dictionary, look: Dictionary) -> void:
	var shaders: Dictionary = {
		"toon": _sh_toon, "outline": _sh_outline, "face": _sh_face, "screen": _sh_screen,
	}
	var built: Dictionary = Tubby3DKit.apply_materials(
		root, p, look, shaders, SCREEN_STYLE_IDS, _outline_mat
	)
	_face_mat = built["face_mat"] as ShaderMaterial
	_screen_mat = built["screen_mat"] as ShaderMaterial
	_inst_outline_mat = built["inst_outline_mat"] as ShaderMaterial
	var built_mats: Array[ShaderMaterial] = built["mats"]
	for m: ShaderMaterial in built_mats:
		_mats.append(m)


func _cache_bones_and_parts(root: Node) -> void:
	var res: Dictionary = Tubby3DKit.collect_parts(root, _kit_root)
	_shown_parts = res["parts"] as PackedStringArray
	var refs: Dictionary = res["refs"]
	if refs.has("body"):
		_n_body = refs["body"] as Node3D
		_rest_body_pos = _n_body.position
	if refs.has("head"):
		_n_head = refs["head"] as Node3D
		_rest_head_rot = _n_head.rotation
	if refs.has("arm_l"):
		_n_arm_l = refs["arm_l"] as Node3D
		_rest_arm_l_rot = _n_arm_l.rotation
	if refs.has("arm_r"):
		_n_arm_r = refs["arm_r"] as Node3D
		_rest_arm_r_rot = _n_arm_r.rotation
	if refs.has("leg_l"):
		_n_leg_l = refs["leg_l"] as Node3D
		_rest_leg_l = _n_leg_l.transform
	if refs.has("leg_r"):
		_n_leg_r = refs["leg_r"] as Node3D
		_rest_leg_r = _n_leg_r.transform
	if refs.has("mut_eyes3"):
		_n_third_eye = refs["mut_eyes3"] as Node3D
		_rest_third_eye_y = _n_third_eye.scale.y
	if refs.has("tail"):
		_n_tail = refs["tail"] as Node3D
		_rest_tail_rot = _n_tail.rotation
	if refs.has("mut_twin_tail"):
		_n_twin_tail = refs["mut_twin_tail"] as Node3D
		_rest_twin_tail_rot = _n_twin_tail.rotation
	if refs.has("ears"):
		_n_ears = refs["ears"] as Node3D
		_rest_ears_rot = _n_ears.rotation
	if refs.has("ant"):
		_n_ant = refs["ant"] as Node3D
		_rest_ant_rot = _n_ant.rotation
	if refs.has("wings"):
		_n_wings = refs["wings"] as Node3D
		_rest_wings_rot = _n_wings.rotation
	if refs.has("rune_ring"):
		_n_rune_ring = refs["rune_ring"] as Node3D
		_n_rune_ring.scale *= SMALL_RING_SCALE
	if refs.has("mut_halo_glitch"):
		_n_halo = refs["mut_halo_glitch"] as Node3D
		_rest_halo_pos = _n_halo.position
	if refs.has("mut_pumpkin"):
		_n_pumpkin = refs["mut_pumpkin"] as Node3D
		_rest_pumpkin_pos = _n_pumpkin.position
	if refs.has("mut_custard_aura"):
		_n_aura = refs["mut_custard_aura"] as Node3D
