class_name Tubby3D
extends Node3D
## 3D cel-shaded creature (2.5D HSR look) assembled from assets/models/tubby_kit.glb.
## Public API matches TubbyRig plus 3D gaze, KO, anchors and visible_parts inspection.

const KIT_PATH: String = "res://assets/models/tubby_kit.glb"
const SH_TOON_PATH: String = "res://shaders/toon.gdshader"
const SH_OUTLINE_PATH: String = "res://shaders/outline.gdshader"
const SH_FACE_PATH: String = "res://shaders/tubby_face.gdshader"
const SH_SCREEN_PATH: String = "res://shaders/tubby_screen.gdshader"

const EXPR_IDS: Dictionary = {
	"normal": 0,
	"happy": 1,
	"hurt": 2,
	"ko": 3,
}

const SCREEN_STYLE_IDS: Dictionary = {
	"classic": 0,
	"heart": 1,
	"wave": 2,
	"cracked_fire": 3,
	"aurora": 4,
	"cracked_red": 5,
	"galaxy": 6,
}

const VALID_WINGS: Dictionary = {
	"cosmic": "wings_cosmic",
	"bat_flame": "wings_bat_flame",
	"radiant": "wings_radiant",
	"emerald": "wings_emerald",
	"aurora": "wings_aurora",
}

const VALID_ANTS: Dictionary = {
	"circle": "ant_circle",
	"loop": "ant_loop",
	"triangle": "ant_triangle",
	"dipstick": "ant_dipstick",
	"curly": "ant_curly",
	"arrow": "ant_arrow",
	"cross": "ant_cross",
	"double": "ant_double",
	"star": "ant_star",
	"heart": "ant_heart",
	"bolt": "ant_bolt",
	"moon": "ant_moon",
	"crown": "ant_crown",
	"twin": "ant_twin",
}

const OPTIONAL_PARTS: Dictionary = {
	"ears_0": true, "ears_1": true, "ears_2": true, "ears_3": true,
	"ant_circle": true, "ant_loop": true, "ant_triangle": true, "ant_dipstick": true,
	"ant_curly": true, "ant_arrow": true, "ant_cross": true, "ant_double": true,
	"ant_star": true, "ant_heart": true, "ant_bolt": true, "ant_moon": true,
	"ant_crown": true, "ant_twin": true,
	"hat": true, "crown": true, "cloak": true, "rune_ring": true,
	"wings_cosmic": true, "wings_bat_flame": true, "wings_radiant": true,
	"wings_emerald": true, "wings_aurora": true,
	"mut_horns": true, "mut_halo_glitch": true, "mut_eyes3": true, "mut_pumpkin": true,
	"mut_claws_l": true, "mut_claws_r": true, "mut_wings_bat": true,
	"mut_tentacles": true, "mut_crystal_spikes": true, "mut_twin_tail": true,
	"mut_custard_aura": true,
}

const SPRING_STIFFNESS: float = 180.0
const SPRING_DAMPING: float = 12.0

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
var _expr: String = "normal"
var _expr_timer: float = 0.0
var _is_ko: bool = false

var _gaze_target: Vector2 = Vector2.ZERO
var _gaze_cur: Vector2 = Vector2.ZERO
var _head_look_target: Vector2 = Vector2.ZERO
var _head_look_cur: Vector2 = Vector2.ZERO
var _prev_head_bob: float = 0.0
var _ant_pos: Vector2 = Vector2.ZERO
var _ant_vel: Vector2 = Vector2.ZERO

var _action_tw: Tween = null
var _flash_tw: Tween = null
var _fade_tw: Tween = null
var _idle_paused: bool = false
var _base_glow: float = 0.0
var _cast_glow: float = 0.0
var _cast_arm_lift: float = 0.0
var _dissolve_val: float = 0.0

var _face_mat: ShaderMaterial = null
var _screen_mat: ShaderMaterial = null
var _inst_outline_mat: ShaderMaterial = null
var _mats: Array[ShaderMaterial] = []
var _shown_parts: PackedStringArray = PackedStringArray()

# Cached bone/part references and rest transforms (zero per-frame lookup/alloc)
var _n_body: Node3D = null
var _n_head: Node3D = null
var _n_arm_l: Node3D = null
var _n_arm_r: Node3D = null
var _n_tail: Node3D = null
var _n_twin_tail: Node3D = null
var _n_ears: Node3D = null
var _n_ant: Node3D = null
var _n_wings: Node3D = null
var _n_mut_wings: Node3D = null
var _n_rune_ring: Node3D = null
var _n_halo: Node3D = null
var _n_pumpkin: Node3D = null
var _n_aura: Node3D = null

var _rest_body_pos: Vector3 = Vector3.ZERO
var _rest_head_rot: Vector3 = Vector3.ZERO
var _rest_arm_l_rot: Vector3 = Vector3.ZERO
var _rest_arm_r_rot: Vector3 = Vector3.ZERO
var _rest_tail_rot: Vector3 = Vector3.ZERO
var _rest_twin_tail_rot: Vector3 = Vector3.ZERO
var _rest_ears_rot: Vector3 = Vector3.ZERO
var _rest_ant_rot: Vector3 = Vector3.ZERO
var _rest_wings_rot: Vector3 = Vector3.ZERO
var _rest_mut_wings_rot: Vector3 = Vector3.ZERO
var _rest_halo_pos: Vector3 = Vector3.ZERO
var _rest_pumpkin_pos: Vector3 = Vector3.ZERO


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
	reset_dissolve()
	_idle_paused = false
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

	_ensure_pivot()
	_anim_pivot.position = Vector3.ZERO
	_anim_pivot.rotation = Vector3.ZERO
	_anim_pivot.scale = Vector3.ONE

	_clear_kit()
	_ensure_shared_resources()

	var keep: Dictionary = _compute_keep_parts(data)
	var kit_scene: PackedScene = _load_kit()
	if kit_scene == null:
		_shown_parts = _fallback_part_list(keep)
		return

	var inst: Node = kit_scene.instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return
	_kit_root = inst as Node3D
	_anim_pivot.add_child(_kit_root)

	_prune_unused_parts(_kit_root, keep)
	_apply_materials(_kit_root, data)
	_cache_bones_and_parts(_kit_root)
	_set_flash(0.0)
	_apply_glow()
	_set_dissolve(0.0)


func set_expression(e: String, dur: float = 0.8) -> void:
	var key: String = e if EXPR_IDS.has(e) else "normal"
	_expr = key
	_expr_timer = dur
	if key != "ko":
		_is_ko = false
	if _face_mat != null:
		_face_mat.set_shader_parameter("expression", int(EXPR_IDS[key]))


func play_attack() -> void:
	_ensure_pivot()
	_kill_action_tween()
	_ant_vel += Vector2(6.5, randf_range(-2.5, 2.5))
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	tw.tween_property(
		_anim_pivot, "scale", Vector3(1.10, 0.88, 1.10), 0.08
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "rotation:x", -0.14, 0.08
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(
		_anim_pivot, "position:z", 0.28, 0.12
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "rotation:x", 0.24, 0.12
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "scale", Vector3(0.94, 1.10, 1.06), 0.12
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(
		_anim_pivot, "position", Vector3.ZERO, 0.18
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "rotation", Vector3.ZERO, 0.18
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "scale", Vector3.ONE, 0.18
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func play_hit() -> void:
	_ensure_pivot()
	set_expression("hurt", 0.55)
	_kill_action_tween()
	_ant_vel += Vector2(-9.0, randf_range(-5.5, 5.5))

	if _flash_tw != null and _flash_tw.is_valid():
		_flash_tw.kill()
	_set_flash(1.0)
	_flash_tw = create_tween()
	_flash_tw.tween_method(_set_flash, 1.0, 0.0, 0.18).set_trans(Tween.TRANS_QUAD)

	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	tw.tween_property(_anim_pivot, "position", Vector3(-0.08, 0.0, -0.14), 0.05)
	tw.tween_property(_anim_pivot, "rotation:x", -0.22, 0.05)
	tw.tween_property(_anim_pivot, "scale", Vector3(1.16, 0.84, 1.16), 0.05)
	tw.chain().tween_property(_anim_pivot, "position:x", 0.07, 0.05)
	tw.chain().tween_property(_anim_pivot, "position:x", -0.05, 0.05)
	tw.chain().tween_property(
		_anim_pivot, "position", Vector3.ZERO, 0.12
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "rotation", Vector3.ZERO, 0.12
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "scale", Vector3.ONE, 0.12
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_happy() -> void:
	_ensure_pivot()
	set_expression("happy", 1.1)
	_kill_action_tween()
	_ant_vel += Vector2(4.0, 5.0)
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	tw.tween_property(
		_anim_pivot, "scale", Vector3(1.14, 0.86, 1.14), 0.09
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(
		_anim_pivot, "position:y", 0.16, 0.15
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "scale", Vector3(0.92, 1.14, 0.92), 0.15
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(
		_anim_pivot, "position:y", 0.0, 0.14
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(
		_anim_pivot, "scale", Vector3(1.10, 0.90, 1.10), 0.14
	)
	tw.chain().tween_property(
		_anim_pivot, "scale", Vector3.ONE, 0.16
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "position", Vector3.ZERO, 0.16
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "rotation", Vector3.ZERO, 0.16
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func play_ko() -> void:
	_ensure_pivot()
	_is_ko = true
	set_expression("ko", 999.0)
	_kill_action_tween()
	_ant_vel += Vector2(-7.0, 6.0)
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	tw.tween_property(
		_anim_pivot, "rotation", Vector3(-0.32, 0.0, 1.12 * _facing), 0.34
	).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "position", Vector3(0.08 * _facing, -0.06, -0.06), 0.34
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "scale", Vector3(1.06, 0.92, 1.06), 0.25
	)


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
		return _n_head.global_position + Vector3(0.0, 0.16 * _rig_scale, 0.0)
	return global_position + Vector3(0.0, 0.78 * _rig_scale, 0.0)


func visible_parts() -> PackedStringArray:
	return _shown_parts


func set_status_tint(col: Color, amount: float) -> void:
	var clamped: float = clampf(amount, 0.0, 1.0)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("tint_color", col)
		m.set_shader_parameter("tint_amount", clamped)


func play_cast(dur: float = 0.3) -> void:
	_ensure_pivot()
	_kill_action_tween()
	var d: float = maxf(0.08, dur)
	_ant_vel += Vector2(-5.5, 4.0)
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	tw.tween_property(
		_anim_pivot, "rotation:x", -0.22, d * 0.55
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "position:y", 0.05, d * 0.55
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "scale", Vector3(0.94, 1.09, 0.94), d * 0.55
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(
		_set_cast_pose, 0.0, 1.0, d * 0.55
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(
		_anim_pivot, "rotation", Vector3(0.08, 0.0, 0.0), d * 0.2
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(
		_anim_pivot, "position:y", 0.0, d * 0.2
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(
		_anim_pivot, "scale", Vector3(1.06, 0.94, 1.06), d * 0.2
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_property(
		_anim_pivot, "rotation", Vector3.ZERO, d * 0.25
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "position", Vector3.ZERO, d * 0.25
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(
		_anim_pivot, "scale", Vector3.ONE, d * 0.25
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(
		_set_cast_pose, 1.0, 0.0, d * 0.25
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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


func set_glow(amount: float) -> void:
	_base_glow = clampf(amount, 0.0, 1.0)
	_apply_glow()


func _process(delta: float) -> void:
	if data.is_empty():
		return
	var dt: float = minf(delta, 0.05)

	# Expression timer
	if _expr_timer > 0.0 and _expr != "ko":
		_expr_timer -= dt
		if _expr_timer <= 0.0:
			set_expression("normal", 0.0)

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
		_n_head.rotation = Vector3(
			_rest_head_rot.x + bob_head * 0.045 + _head_look_cur.y,
			_rest_head_rot.y + _head_look_cur.x,
			_rest_head_rot.z + sin((_t - 0.12) * 1.4) * 0.035
		)

	if _n_ears != null:
		_n_ears.rotation = Vector3(
			_rest_ears_rot.x + bob_ears * 0.04,
			_rest_ears_rot.y,
			_rest_ears_rot.z + sin((_t - 0.22) * 2.2) * 0.055
		)

	_apply_cast_arms(sin(_t * 3.0) * 0.09)

	if _n_tail != null:
		_n_tail.rotation.y = _rest_tail_rot.y + bob_tail * 0.24
	if _n_twin_tail != null:
		_n_twin_tail.rotation.y = _rest_twin_tail_rot.y - bob_tail * 0.24

	# Damped spring on the antenna reacting to head motion and action impulses
	var head_vel_y: float = (bob_head - _prev_head_bob) / maxf(dt, 0.001)
	_prev_head_bob = bob_head
	if _n_ant != null:
		var sub_dt: float = minf(dt, 0.033)
		var target_ant: Vector2 = Vector2(
			bob_ears * 0.06 - clampf(head_vel_y * 0.025, -0.25, 0.25),
			sin((_t - 0.22) * 1.9) * 0.05 - _head_look_cur.x * 0.25
		)
		var force: Vector2 = (target_ant - _ant_pos) * SPRING_STIFFNESS - _ant_vel * SPRING_DAMPING
		_ant_vel += force * sub_dt
		_ant_pos += _ant_vel * sub_dt
		_ant_pos.x = clampf(_ant_pos.x, -0.45, 0.45)
		_ant_pos.y = clampf(_ant_pos.y, -0.45, 0.45)
		_n_ant.rotation = Vector3(
			_rest_ant_rot.x + _ant_pos.x,
			_rest_ant_rot.y,
			_rest_ant_rot.z + _ant_pos.y
		)

	if _n_wings != null or _n_mut_wings != null:
		var flap: float = sin(_t * 4.5)
		if _n_wings != null:
			_n_wings.rotation.x = _rest_wings_rot.x + flap * 0.09
			_n_wings.scale = Vector3(1.0 + flap * 0.05, 1.0, 1.0)
		if _n_mut_wings != null:
			_n_mut_wings.rotation.x = _rest_mut_wings_rot.x + flap * 0.09
			_n_mut_wings.scale = Vector3(1.0 + flap * 0.05, 1.0, 1.0)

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
		if _kit_root.get_parent() != null:
			_kit_root.get_parent().remove_child(_kit_root)
		_kit_root.queue_free()
	_kit_root = null
	_face_mat = null
	_screen_mat = null
	_inst_outline_mat = null
	_mats.clear()
	_shown_parts = PackedStringArray()
	_n_body = null
	_n_head = null
	_n_arm_l = null
	_n_arm_r = null
	_n_tail = null
	_n_twin_tail = null
	_n_ears = null
	_n_ant = null
	_n_wings = null
	_n_mut_wings = null
	_n_rune_ring = null
	_n_halo = null
	_n_pumpkin = null
	_n_aura = null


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
		_n_arm_l.rotation = Vector3(
			_rest_arm_l_rot.x + idle_swing * (1.0 - lift) - lift * 0.55,
			_rest_arm_l_rot.y,
			_rest_arm_l_rot.z + lift * 1.15
		)
	if _n_arm_r != null:
		_n_arm_r.rotation = Vector3(
			_rest_arm_r_rot.x - idle_swing * (1.0 - lift) - lift * 0.55,
			_rest_arm_r_rot.y,
			_rest_arm_r_rot.z - lift * 1.15
		)


func _apply_glow() -> void:
	var total: float = clampf(_base_glow + _cast_glow, 0.0, 1.0)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("glow_boost", total)
	if _screen_mat != null:
		_screen_mat.set_shader_parameter("glow_boost", clampf(total + _cast_glow * 0.25, 0.0, 1.0))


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


func _compute_keep_parts(p: Dictionary) -> Dictionary:
	var keep: Dictionary = {}
	var tier: int = int(p.get("tier", 0))
	var rar: int = int(p.get("rar", 1))
	var sup: bool = bool(p.get("supreme", false))
	var ear_type: int = clampi(int(p.get("ear_type", 0)), 0, 3)
	var ant: String = str(p.get("ant", "triangle"))
	var wings: String = str(p.get("wings", "none"))
	var has_hat: bool = bool(p.get("hat", false))

	keep["ears_%d" % ear_type] = true

	if ant != "none" and ant != "" and VALID_ANTS.has(ant):
		keep[str(VALID_ANTS[ant])] = true

	if has_hat:
		keep["hat"] = true
	if tier >= 4 or sup:
		keep["crown"] = true
	if tier >= 3 or sup:
		keep["cloak"] = true
	if tier >= 3 or rar >= 4 or sup:
		keep["rune_ring"] = true

	# Mutations (max 2, mirroring tubby_rig.gd)
	var raw_muts: Array = p.get("muts", [])
	var mut_set: Dictionary = {}
	var mut_count: int = 0
	for mv in raw_muts:
		var mid: String = str(mv)
		if mut_set.has(mid):
			continue
		mut_set[mid] = true
		mut_count += 1
		if mut_count >= 2:
			break

	if mut_set.has("horns"):
		keep["mut_horns"] = true
	if mut_set.has("halo_glitch"):
		keep["mut_halo_glitch"] = true
	if mut_set.has("eyes3"):
		keep["mut_eyes3"] = true
	if mut_set.has("pumpkin"):
		keep["mut_pumpkin"] = true
	if mut_set.has("claws"):
		keep["mut_claws_l"] = true
		keep["mut_claws_r"] = true
	if mut_set.has("tentacles"):
		keep["mut_tentacles"] = true
	if mut_set.has("crystal_spikes"):
		keep["mut_crystal_spikes"] = true
	if mut_set.has("twin_tail"):
		keep["mut_twin_tail"] = true
	if mut_set.has("custard_aura"):
		keep["mut_custard_aura"] = true
	if mut_set.has("wings_bat"):
		keep["mut_wings_bat"] = true

	# Wings field / tier 3+ fallback
	if VALID_WINGS.has(wings):
		keep[str(VALID_WINGS[wings])] = true
	elif tier >= 3:
		keep["wings_cosmic"] = true

	return keep


func _fallback_part_list(keep: Dictionary) -> PackedStringArray:
	var list: PackedStringArray = PackedStringArray([
		"body", "screen", "screen_face", "arm_l", "arm_r", "leg_l", "leg_r",
		"tail", "head", "face", "hair",
	])
	for k in keep.keys():
		list.append(str(k))
	return list


func _prune_unused_parts(node: Node, keep: Dictionary) -> void:
	var children: Array[Node] = node.get_children()
	for ch: Node in children:
		var cname: String = String(ch.name)
		if OPTIONAL_PARTS.has(cname) and not keep.has(cname):
			node.remove_child(ch)
			ch.queue_free()
		else:
			_prune_unused_parts(ch, keep)


func _apply_materials(root: Node, p: Dictionary) -> void:
	var fur_c: Color = Color(p.get("fur", "#7c3aed"))
	var fur2_c: Color = Color(p.get("fur2", "#00e5ff"))
	var hair_c: Color = Color(p.get("hair", "#7c3aed"))
	var eye_c: Color = Color(p.get("eye", "#3b82f6"))
	var skin_c: Color = Color(p.get("skin", "#ffe8dc"))
	var tier: int = int(p.get("tier", 0))
	var sup: bool = bool(p.get("supreme", false))
	var spooky: bool = bool(p.get("spooky", false))
	var pat: int = clampi(int(p.get("pat", 0)), 0, 4)
	var e1: int = clampi(int(p.get("e1", 0)), 0, GameData.ELEMENTS.size() - 1)
	var el_c: Color = Color(GameData.ELEMENTS[e1]["c"])
	var accent_c: Color = fur2_c if (sup and fur2_c.get_luminance() >= 0.25) else el_c
	var glow_c: Color = fur2_c if fur2_c.get_luminance() >= 0.25 else el_c

	if _sh_outline != null:
		_inst_outline_mat = ShaderMaterial.new()
		_inst_outline_mat.shader = _sh_outline
		_inst_outline_mat.set_shader_parameter("dissolve", 0.0)

	var slot_mats: Dictionary = {
		"fur": _make_toon_mat(fur_c, fur2_c, pat, 0.32, 0.0, true),
		"fur2": _make_toon_mat(fur2_c, fur2_c, 0, 0.34, 0.0, true),
		"hair": _make_toon_mat(hair_c, hair_c, 0, 0.38, 0.0, true),
		"skin": _make_toon_mat(skin_c, skin_c, 0, 0.20, 0.0, true),
		"eye": _make_toon_mat(eye_c, eye_c, 0, 0.30, 0.25, true),
		"accent": _make_toon_mat(accent_c, accent_c, 0, 0.38, 0.0, true),
		"dark": _make_toon_mat(Color("#231338"), Color("#231338"), 0, 0.18, 0.0, true),
		"gold": _make_toon_mat(Color("#ffd23f"), Color("#ffd23f"), 0, 0.62, 0.08, true),
		"glow": _make_toon_mat(glow_c, glow_c, 0, 0.45, 0.90, false),
	}
	if bool(p.get("hat", false)):
		slot_mats["_hat_white"] = _make_toon_mat(
			Color("#f8f6fc"), Color("#f8f6fc"), 0, 0.25, 0.0, true
		)
	var muts_arr: Array = p.get("muts", [])
	if "pumpkin" in muts_arr:
		slot_mats["_pumpkin_shell"] = _make_toon_mat(
			Color("#ff7b1c"), Color("#ff7b1c"), 0, 0.35, 0.05, true
		)
		slot_mats["_pumpkin_glow"] = _make_toon_mat(
			Color("#ffe45e"), Color("#ffe45e"), 0, 0.40, 0.95, false
		)

	_face_mat = ShaderMaterial.new()
	_face_mat.shader = _sh_face
	_face_mat.set_shader_parameter("skin_color", skin_c)
	_face_mat.set_shader_parameter("eye_color", eye_c)
	_face_mat.set_shader_parameter("spooky", 1.0 if spooky else 0.0)
	_face_mat.set_shader_parameter("starry", 1.0 if (tier >= 3 or sup) else 0.0)
	_face_mat.set_shader_parameter("expression", 0)
	_face_mat.set_shader_parameter("blink", 0.0)
	_face_mat.set_shader_parameter("gaze", Vector2.ZERO)
	slot_mats["face"] = _face_mat
	_mats.append(_face_mat)

	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = _sh_screen
	var tv_str: String = str(p.get("tv", "classic"))
	var tv_id: int = int(SCREEN_STYLE_IDS.get(tv_str, 0))
	_screen_mat.set_shader_parameter("screen_style", tv_id)
	_screen_mat.set_shader_parameter("accent_color", fur2_c)
	slot_mats["screen"] = _screen_mat
	_mats.append(_screen_mat)

	_assign_mats_recursive(root, slot_mats)


func _make_toon_mat(
	albedo: Color, secondary: Color, pat: int,
	rim_str: float, emissive: float, use_outline: bool
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _sh_toon
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("pattern_id", pat)
	mat.set_shader_parameter("rim_strength", rim_str)
	mat.set_shader_parameter("emission_strength", emissive)
	if use_outline and _inst_outline_mat != null:
		mat.next_pass = _inst_outline_mat
	elif use_outline and _outline_mat != null:
		mat.next_pass = _outline_mat
	_mats.append(mat)
	return mat


func _assign_mats_recursive(node: Node, slot_mats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var nname: String = String(mi.name)
		var mesh: Mesh = mi.mesh
		if mesh != null:
			var sc: int = mesh.get_surface_count()
			for si in range(sc):
				if nname == "face":
					mi.set_surface_override_material(si, _face_mat)
					continue
				if nname == "screen_face":
					mi.set_surface_override_material(si, _screen_mat)
					continue
				var src_mat: Material = mesh.surface_get_material(si)
				var slot: String = "fur"
				if src_mat != null and src_mat.resource_name != "":
					slot = src_mat.resource_name.to_lower().split(".")[0]
				if nname == "hat" and slot == "fur":
					slot = "_hat_white"
				elif nname == "mut_pumpkin" and slot == "accent":
					slot = "_pumpkin_shell"
				elif nname == "mut_pumpkin" and slot == "glow":
					slot = "_pumpkin_glow"
				if slot_mats.has(slot):
					var sm: ShaderMaterial = slot_mats[slot]
					mi.set_surface_override_material(si, sm)
				else:
					var fallback_m: ShaderMaterial = slot_mats["fur"]
					mi.set_surface_override_material(si, fallback_m)
	for ch: Node in node.get_children():
		_assign_mats_recursive(ch, slot_mats)


func _cache_bones_and_parts(root: Node) -> void:
	var parts: PackedStringArray = PackedStringArray()
	_collect_nodes_recursive(root, parts)
	_shown_parts = parts


func _collect_nodes_recursive(node: Node, parts: PackedStringArray) -> void:
	var nname: String = String(node.name)
	if node != _kit_root and nname != "tubby":
		parts.append(nname)
	if node is Node3D:
		var n3: Node3D = node as Node3D
		if nname == "body":
			_n_body = n3
			_rest_body_pos = n3.position
		elif nname == "head":
			_n_head = n3
			_rest_head_rot = n3.rotation
		elif nname == "arm_l":
			_n_arm_l = n3
			_rest_arm_l_rot = n3.rotation
		elif nname == "arm_r":
			_n_arm_r = n3
			_rest_arm_r_rot = n3.rotation
		elif nname == "tail":
			_n_tail = n3
			_rest_tail_rot = n3.rotation
		elif nname == "mut_twin_tail":
			_n_twin_tail = n3
			_rest_twin_tail_rot = n3.rotation
		elif nname.begins_with("ears_"):
			_n_ears = n3
			_rest_ears_rot = n3.rotation
		elif nname.begins_with("ant_"):
			_n_ant = n3
			_rest_ant_rot = n3.rotation
		elif nname.begins_with("wings_"):
			_n_wings = n3
			_rest_wings_rot = n3.rotation
		elif nname == "mut_wings_bat":
			_n_mut_wings = n3
			_rest_mut_wings_rot = n3.rotation
		elif nname == "rune_ring":
			_n_rune_ring = n3
		elif nname == "mut_halo_glitch":
			_n_halo = n3
			_rest_halo_pos = n3.position
		elif nname == "mut_pumpkin":
			_n_pumpkin = n3
			_rest_pumpkin_pos = n3.position
		elif nname == "mut_custard_aura":
			_n_aura = n3
	for ch: Node in node.get_children():
		_collect_nodes_recursive(ch, parts)
