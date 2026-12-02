class_name Legend3D
extends Tubby3D
## Premium Supreme Legend: bespoke skinned model with animation clips, anime hair shader,
## Col vertex-colour masks, procedural spring chains and legend face options on top of Tubby3D.

const MODEL_DIR: String = "res://assets/models/legends/"
const BASE_MODEL: String = "res://assets/models/legends/legend_base.glb"
const SH_HAIR_PATH: String = "res://shaders/hair_toon.gdshader"
const TUBBY_SCENE: PackedScene = preload("res://scenes/tubby_3d.tscn")
const PALETTES: Dictionary = LegendLook.PALETTES

const SLUGS: Dictionary = {
	"8_9_4": "astral_winky",
	"0_8_4": "inferno_po",
	"0_3_4": "solar_po",
	"2_6_4": "cave_dipsy",
	"4_7_4": "cryo_walten",
}
const CLIPS: Array[String] = [
	"idle", "intro", "attack", "cast", "hit", "ko", "victory", "ult_charge", "ult_release", "dash",
]
const CLIP_LENGTHS: Dictionary = {
	"idle": 2.4, "intro": 1.2, "attack": 0.9, "cast": 1.0, "hit": 0.45, "ko": 0.9,
	"victory": 1.6, "ult_charge": 1.6, "ult_release": 1.2, "dash": 0.3,
}
# Bone-attached accessory meshes animated as nodes: [spin rad/s, hover bob m].
const ACCESSORY_MOTION: Dictionary = {
	"halo": [0.9, 0.018],
	"rune_ring": [0.5, 0.012],
	"crown": [0.3, 0.014],
	"drops": [0.0, 0.030],
	"pumpkin": [0.0, 0.035],
}

static var _model_cache: Dictionary = {}
static var _usable_cache: Dictionary = {}
static var _sh_hair: Shader = null

var _is_premium: bool = false
var _slug: String = ""
var _eye_glow: float = 0.0
var _wind: Vector3 = Vector3.ZERO
var _wind_is_default: bool = true
var _spring_impulse: Vector3 = Vector3.ZERO

var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _springs: LegendSprings = null
var _clip_map: Dictionary = {}
var _bone_idx_cache: Dictionary = {}

var _bi_root: int = -1
var _bi_chest: int = -1
var _bi_neck: int = -1
var _bi_head: int = -1
var _bi_screen: int = -1
var _bi_fx_head: int = -1
var _rest_neck_rot: Quaternion = Quaternion.IDENTITY
var _rest_head_rot_q: Quaternion = Quaternion.IDENTITY

var _current_clip: String = "idle"
var _one_shot: bool = false
var _hold_at_end: bool = false
var _clip_elapsed: float = 0.0
var _clip_dur: float = 0.0

var _hover_amp: float = 0.0
var _hover_base: float = 0.0
var _hop_y: float = 0.0
var _local_bounds: AABB = AABB(Vector3(-0.7, 0.0, -0.5), Vector3(1.4, 1.7, 1.0))
var _hair_outline_mat: ShaderMaterial = null
var _eye_slot_mat: ShaderMaterial = null
var _no_vcol_cache: Dictionary = {}
var _cast_glow_tw: Tween = null
# Applied on enter_tree: GLES3 errors if an off-tree skinned mesh is freed with overrides set.
var _pending_mat_bundle: Dictionary = {}

var _acc_nodes: Array[Node3D] = []
var _acc_rest: Array[Transform3D] = []
var _acc_center: PackedVector3Array = PackedVector3Array()
var _acc_axis: PackedVector3Array = PackedVector3Array()
var _acc_spin: PackedFloat32Array = PackedFloat32Array()
var _acc_bob: PackedFloat32Array = PackedFloat32Array()


## Model of a Supreme Legend: its own glb, or the shared base body until the bespoke one exists.
static func model_path(p: Dictionary) -> String:
	var slug: String = str(SLUGS.get(GameData.supreme_key(p), ""))
	if slug == "":
		return ""
	var own: String = MODEL_DIR + slug + ".glb"
	if _model_usable(own):
		return own
	return BASE_MODEL if _model_usable(BASE_MODEL) else ""


## True when the glb exists and holds at least one mesh (a rig-only export is not showable).
static func _model_usable(path: String) -> bool:
	if _usable_cache.has(path):
		return bool(_usable_cache[path])
	var ok: bool = false
	var scene: PackedScene = _load_model(path)
	if scene != null:
		var st: SceneState = scene.get_state()
		for i in st.get_node_count():
			if st.get_node_type(i) == &"MeshInstance3D":
				ok = true
				break
	_usable_cache[path] = ok
	return ok


## Creates the right 3D creature for p (not yet in the tree, setup() not called).
static func spawn(p: Dictionary) -> Tubby3D:
	if model_path(p) != "":
		var leg := Legend3D.new()
		leg._ensure_pivot()
		return leg
	return TUBBY_SCENE.instantiate() as Tubby3D


func setup(p: Dictionary, p_scale: float = 1.0, p_facing: float = 1.0) -> void:
	var path: String = model_path(p)
	if path == "":
		_reset_legend_state()
		super.setup(p, p_scale, p_facing)
		return

	var scene: PackedScene = _load_model(path)
	if scene == null:
		_reset_legend_state()
		super.setup(p, p_scale, p_facing)
		return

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
	_kill_cast_glow_tween()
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
	_eye_glow = 0.0
	_wind = Vector3.ZERO
	_wind_is_default = true
	_spring_impulse = Vector3.ZERO
	_hop_y = 0.0
	_status_look = ""

	_ensure_pivot()
	_anim_pivot.position = Vector3.ZERO
	_anim_pivot.rotation = Vector3.ZERO
	_anim_pivot.scale = Vector3.ONE

	_clear_kit()
	_reset_legend_state()
	_ensure_shared_resources()
	_ensure_legend_shaders()

	var inst: Node = scene.instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		super.setup(p, p_scale, p_facing)
		return

	_kit_root = inst as Node3D
	_anim_pivot.add_child(_kit_root)
	_is_premium = true
	_slug = str(SLUGS.get(GameData.supreme_key(p), ""))

	var pal: Dictionary = LegendLook.palette_for(_slug, p)
	_hover_amp = float(pal.get("hover_amp", 0.0))
	_hover_base = float(pal.get("hover_base", 0.0))
	if _hover_base > 0.0:
		_anim_pivot.position.y = _hover_base

	_find_rig_nodes(_kit_root)
	_apply_legend_materials(_kit_root, p, pal)
	_cache_legend_bones()
	_collect_accessories()
	_local_bounds = _compute_local_bounds()
	_setup_animations()
	_springs = LegendSprings.new()
	_springs.setup(_skeleton)

	_set_flash(0.0)
	_apply_glow()
	_set_dissolve(0.0)
	set_eye_glow(0.0)


func is_premium() -> bool:
	return _is_premium


## Unscaled local-space bounds including wide wings, accessories and hover amplitude.
func local_bounds() -> AABB:
	return _local_bounds


func clip_length(clip: String) -> float:
	if _is_premium and _anim_player != null and _clip_map.has(clip):
		var anim_name: StringName = _clip_map[clip]
		var anim: Animation = _anim_player.get_animation(anim_name)
		if anim != null:
			return anim.length
	return float(CLIP_LENGTHS.get(clip, 0.0))


func play_clip(clip: String, blend: float = 0.12, clip_speed: float = 1.0) -> float:
	var spd: float = maxf(0.05, clip_speed)
	if not _is_premium or _anim_player == null:
		match clip:
			"attack", "dash":
				super.play_attack()
			"cast", "ult_charge", "ult_release":
				super.play_cast(0.3)
			"hit":
				super.play_hit()
			"ko":
				super.play_ko()
			"victory", "intro":
				super.play_happy()
		return clip_length(clip) / spd

	var resolved_key: String = clip if _clip_map.has(clip) else "idle"
	if not _clip_map.has(resolved_key):
		return clip_length(clip) / spd

	var anim_name: StringName = _clip_map[resolved_key]
	var anim: Animation = _anim_player.get_animation(anim_name)
	var raw_len: float = anim.length if anim != null else clip_length(clip)
	var is_idle_clip: bool = clip == "idle"
	var is_ko_clip: bool = clip == "ko"

	_current_clip = clip
	_one_shot = not is_idle_clip and not is_ko_clip
	_hold_at_end = is_ko_clip
	_is_ko = is_ko_clip
	_clip_elapsed = 0.0
	_clip_dur = raw_len / spd

	var same_anim: bool = _anim_player.current_animation == String(anim_name)
	_anim_player.play(anim_name, maxf(0.0, blend), spd)
	if blend <= 0.001 or (same_anim and not is_idle_clip):
		_anim_player.seek(0.0, true)
	_restore_procedural_rest_poses()
	_anim_player.advance(0.0)

	var fwd_w: Vector3 = global_transform.basis.z if is_inside_tree() else Vector3.BACK
	if clip == "attack" or clip == "dash":
		_spring_impulse -= fwd_w * 9.0
	elif clip == "hit":
		_spring_impulse += fwd_w * 12.0 + Vector3(0.0, 4.0, 0.0)
	elif clip == "ult_release":
		_spring_impulse -= fwd_w * 14.0 - Vector3(0.0, 5.0, 0.0)
	elif clip == "victory" or clip == "intro":
		_spring_impulse += Vector3(0.0, -6.0, 0.0)
	return _clip_dur


func set_wind(strength: float, dir: Vector3 = Vector3.BACK) -> void:
	var s: float = maxf(0.0, strength)
	_wind_is_default = dir.is_equal_approx(Vector3.BACK)
	_wind = (dir.normalized() if dir.length_squared() > 1e-6 else Vector3.BACK) * s


func set_eye_glow(amount: float) -> void:
	_eye_glow = clampf(amount, 0.0, 2.0)
	if _face_mat != null:
		_face_mat.set_shader_parameter("eye_glow", _eye_glow)
	if _eye_slot_mat != null:
		_eye_slot_mat.set_shader_parameter("emission_strength", 0.35 + _eye_glow * 1.45)


func bone_position(bone: String) -> Vector3:
	if _is_premium and _skeleton != null and _skeleton.is_inside_tree():
		var idx: int = int(_bone_idx_cache.get(bone, -1))
		if idx < 0:
			idx = _skeleton.find_bone(bone)
			if idx >= 0:
				_bone_idx_cache[bone] = idx
		if idx >= 0:
			return _skeleton.global_transform * _skeleton.get_bone_global_pose(idx).origin
	if bone.begins_with("hand") or bone.begins_with("fx_hand") or bone == "screen":
		return anchor_position("body")
	if bone == "root" or bone.begins_with("foot"):
		return anchor_position("feet")
	return anchor_position("head")


func anchor_position(kind: String = "head") -> Vector3:
	if not _is_premium or _skeleton == null or not _skeleton.is_inside_tree():
		return super.anchor_position(kind)
	var xf: Transform3D = _skeleton.global_transform
	var out: Vector3 = global_position + Vector3(0.0, 1.18 * _rig_scale, 0.0)
	if kind == "feet":
		out = (
			xf * _skeleton.get_bone_global_pose(_bi_root).origin
			if _bi_root >= 0 else global_position
		)
	elif kind == "body":
		var body_bi: int = _bi_screen if _bi_screen >= 0 else _bi_chest
		out = (
			xf * _skeleton.get_bone_global_pose(body_bi).origin
			if body_bi >= 0 else global_position + Vector3(0.0, 0.56 * _rig_scale, 0.0)
		)
	elif _bi_fx_head >= 0:
		out = xf * _skeleton.get_bone_global_pose(_bi_fx_head).origin
	elif _bi_head >= 0:
		out = (
			xf * _skeleton.get_bone_global_pose(_bi_head).origin
			+ Vector3(0.0, 0.24 * _rig_scale, 0.0)
		)
	return out


func look_at_point(world_pos: Vector3) -> void:
	if not _is_premium or _skeleton == null or not is_inside_tree():
		super.look_at_point(world_pos)
		return
	var local_target: Vector3 = to_local(world_pos)
	var head_origin: Vector3 = Vector3(0.0, 1.02, 0.0)
	if _bi_head >= 0 and _skeleton.is_inside_tree():
		var head_world: Vector3 = (
			_skeleton.global_transform * _skeleton.get_bone_global_pose(_bi_head).origin
		)
		head_origin = to_local(head_world)
	var d: Vector3 = local_target - head_origin
	var fwd: float = maxf(d.z, 0.25)
	_gaze_target = Vector2(clampf(d.x / fwd, -1.0, 1.0), clampf(-d.y / fwd, -1.0, 1.0))
	_head_look_target = Vector2(
		clampf(atan2(d.x, maxf(d.z, 0.3)), -0.34, 0.34),
		clampf(-atan2(d.y, maxf(d.z, 0.3)), -0.20, 0.20)
	)


func play_attack(crit: bool = false) -> float:
	if not _is_premium:
		return super.play_attack(crit)
	play_clip("attack", 0.09)
	if crit:
		var fwd_w: Vector3 = global_transform.basis.z if is_inside_tree() else Vector3.BACK
		_spring_impulse -= fwd_w * 7.0
	return 0.20


func play_cast(dur: float = 0.3) -> void:
	if not _is_premium:
		super.play_cast(dur)
		return
	play_clip("cast", 0.10)
	_kill_cast_glow_tween()
	var d: float = maxf(0.18, dur)
	_cast_glow_tw = create_tween()
	_cast_glow_tw.tween_method(_set_legend_cast_glow, 0.0, 0.75, d * 0.45)
	_cast_glow_tw.tween_method(_set_legend_cast_glow, 0.75, 0.0, d * 0.55)


func play_hit(from_dir: float = 0.0) -> void:
	if not _is_premium:
		super.play_hit(from_dir)
		return
	_ensure_pivot()
	set_expression("hurt", 0.55)
	if _flash_tw != null and _flash_tw.is_valid():
		_flash_tw.kill()
	_set_flash(1.0)
	_flash_tw = create_tween()
	_flash_tw.tween_method(_set_flash, 1.0, 0.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_IN
	)
	var lat: float = -signf(from_dir) if absf(from_dir) > 0.01 else -0.4 * _facing
	_kill_action_tween()
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	_tw_piv(tw, "position:x", lat * 0.12, 0.06, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_tw_piv(tw, "position:z", -0.16, 0.06, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tw.chain()
	_tw_piv(tw, "position:x", 0.0, 0.20, Tween.TRANS_BACK, Tween.EASE_OUT)
	_tw_piv(tw, "position:z", 0.0, 0.20, Tween.TRANS_BACK, Tween.EASE_OUT)
	play_clip("hit", 0.05)


func play_happy(jumps: int = 2) -> void:
	if not _is_premium:
		super.play_happy(jumps)
		return
	var count: int = clampi(jumps, 1, 5)
	set_expression("happy", maxf(1.55, float(count) * 0.42 + 0.5))
	play_clip("victory", 0.14)
	_kill_action_tween()
	var tw: Tween = create_tween()
	_action_tw = tw
	for i in range(count):
		tw.tween_callback(func() -> void:
			_spring_impulse += Vector3(0.0, -6.0, 0.0)
		)
		tw.tween_property(self, "_hop_y", 0.16 if i == 0 else 0.13, 0.14).set_trans(
			Tween.TRANS_QUAD
		).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "_hop_y", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(
			Tween.EASE_IN
		)


func play_ko() -> float:
	if not _is_premium:
		return super.play_ko()
	_is_ko = true
	set_expression("ko", 999.0)
	play_clip("ko", 0.12)
	_kill_action_tween()
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.tween_interval(KO_FALL_DUR)
	tw.tween_callback(play_dissolve.bind(KO_DISSOLVE_DUR))
	return KO_FALL_DUR + KO_DISSOLVE_DUR


func play_enter(from_dir: float = 0.0) -> float:
	if not _is_premium:
		return super.play_enter(from_dir)
	_ensure_pivot()
	_kill_action_tween()
	reset_dissolve()
	_is_ko = false
	_hop_y = 0.0
	set_expression("normal", 0.0)
	var sgn: float = signf(from_dir) if absf(from_dir) > 0.01 else -_facing
	var start_x: float = sgn * 1.10
	_anim_pivot.position.x = start_x
	_anim_pivot.position.z = 0.0
	_anim_pivot.scale = Vector3(0.94, 1.06, 0.94)
	_spring_impulse += Vector3(-sgn * 9.0, -5.0, 0.0)
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	tw.tween_method(_step_legend_enter.bind(start_x), 0.0, 1.0, 0.24).set_trans(
		Tween.TRANS_CUBIC
	).set_ease(Tween.EASE_OUT)
	tw.chain()
	tw.tween_property(_anim_pivot, "position:x", 0.0, 0.04)
	tw.tween_property(self, "_hop_y", 0.0, 0.04)
	tw.tween_property(_anim_pivot, "scale", Vector3(1.10, 0.90, 1.10), 0.04)
	tw.chain()
	_tw_piv(tw, "scale", Vector3.ONE, 0.07, Tween.TRANS_BACK, Tween.EASE_OUT)
	return ENTER_DUR


func _exit_tree() -> void:
	_kill_cast_glow_tween()
	super._exit_tree()


func _process(delta: float) -> void:
	if not _is_premium:
		super._process(delta)
		return
	_flush_retiring_kits(false)
	if data.is_empty():
		return
	var dt: float = minf(delta, 0.05)

	if _expr_timer > 0.0 and _expr != "ko":
		_expr_timer -= dt
		if _expr_timer <= 0.0:
			set_expression("normal", 0.0)

	var look_w: float = minf(1.0, dt * 10.0)
	_gaze_cur = _gaze_cur.lerp(_gaze_target, look_w)
	_head_look_cur = _head_look_cur.lerp(_head_look_target, minf(1.0, dt * 7.0))
	if _face_mat != null:
		_face_mat.set_shader_parameter("gaze", _gaze_cur)

	if _idle_paused:
		return

	_t += dt
	_update_blink(dt)

	# 1) Restore procedural bones to rest, then advance AnimationPlayer deterministically.
	_restore_procedural_rest_poses()
	if _anim_player != null:
		if _hold_at_end:
			var rem: float = (
				_anim_player.current_animation_length
				- _anim_player.current_animation_position
			)
			var play_spd: float = maxf(absf(_anim_player.get_playing_speed()), 0.05)
			var margin: float = 0.02
			if rem > margin:
				_anim_player.advance(minf(dt, (rem - margin) / play_spd))
			else:
				_anim_player.advance(0.0)
		else:
			_anim_player.advance(dt)
			if _one_shot:
				_clip_elapsed += dt
				if not _anim_player.is_playing() or _clip_elapsed >= _clip_dur:
					play_clip("idle", 0.18)

	# 2) Floating hover bob + hop offset for legends.
	if _anim_pivot != null:
		if _hover_amp > 0.0 and not _is_ko:
			_anim_pivot.position.y = _hover_base + sin(_t * 2.15) * _hover_amp + _hop_y
			_anim_pivot.rotation.z = sin(_t * 1.35) * 0.024
		elif _hover_base > 0.0 and _is_ko:
			_anim_pivot.position.y = lerpf(_anim_pivot.position.y, 0.0, minf(1.0, dt * 6.0))
			_anim_pivot.rotation.z = lerpf(_anim_pivot.rotation.z, 0.0, minf(1.0, dt * 6.0))
		elif not _is_ko:
			_anim_pivot.position.y = _hover_base + _hop_y

	# 3) Procedural neck/head look-at layered after animation pose.
	_apply_head_look()

	# 4) Procedural spring chains (hair, cape, wings, tail, antenna, tentacles, bandages).
	if _springs != null and _skeleton != null:
		var world_wind: Vector3 = _compute_world_wind()
		_springs.step(dt, world_wind, _spring_impulse, _t, GraphicsQuality.spring_level())
		_spring_impulse = Vector3.ZERO

	# 5) Bone-attached accessories (halo, rune ring, crown, drops, pumpkin): spin + hover.
	_animate_accessories()


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and not _pending_mat_bundle.is_empty():
		if _kit_root != null and is_instance_valid(_kit_root):
			LegendLook.assign_recursive(_kit_root, _pending_mat_bundle)
		_pending_mat_bundle = {}


func _apply_legend_materials(root: Node, p: Dictionary, pal: Dictionary) -> void:
	var shaders: Dictionary = {
		"toon": _sh_toon, "hair": _sh_hair, "outline": _sh_outline,
		"face": _sh_face, "screen": _sh_screen,
	}
	var built: Dictionary = LegendLook.build_materials(p, pal, shaders, SCREEN_STYLE_IDS)
	_inst_outline_mat = built["outline_mat"] as ShaderMaterial
	_hair_outline_mat = built["hair_outline_mat"] as ShaderMaterial
	_face_mat = built["face_mat"] as ShaderMaterial
	_screen_mat = built["screen_mat"] as ShaderMaterial
	_eye_slot_mat = built["eye_slot_mat"] as ShaderMaterial
	var built_mats: Array[ShaderMaterial] = built["mats"]
	for m: ShaderMaterial in built_mats:
		_mats.append(m)

	_no_vcol_cache.clear()
	var bundle: Dictionary = {
		"slot_mats": built["slot_mats"],
		"face_mat": _face_mat,
		"screen_mat": _screen_mat,
		"no_vcol": _no_vcol_cache,
		"mats": _mats,
	}
	if is_inside_tree():
		LegendLook.assign_recursive(root, bundle)
	else:
		_pending_mat_bundle = bundle


func _compute_local_bounds() -> AABB:
	var box := AABB()
	var has_any: bool = false
	if _kit_root != null:
		for n: Node in _kit_root.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh == null:
				continue
			var mb: AABB = mi.mesh.get_aabb()
			if not has_any:
				box = mb
				has_any = true
			else:
				box = box.merge(mb)
	if not has_any:
		return AABB(Vector3(-0.7, 0.0, -0.5), Vector3(1.4, 1.7, 1.0))
	if _hover_base + _hover_amp > 0.0:
		box.size.y += _hover_base + _hover_amp
	return box


func _collect_accessories() -> void:
	_acc_center = PackedVector3Array()
	_acc_axis = PackedVector3Array()
	_acc_spin = PackedFloat32Array()
	_acc_bob = PackedFloat32Array()
	if _skeleton == null:
		return
	for n: Node in _skeleton.find_children("*", "BoneAttachment3D", true, false):
		var att: BoneAttachment3D = n as BoneAttachment3D
		var bi: int = _skeleton.find_bone(att.bone_name)
		var bone_basis: Basis = (
			_skeleton.get_bone_global_rest(bi).basis if bi >= 0 else Basis.IDENTITY
		)
		var motion: Array = ACCESSORY_MOTION.get(String(att.name).to_lower(), [0.0, 0.015])
		for ch: Node in att.get_children():
			if not (ch is MeshInstance3D):
				continue
			var mi: MeshInstance3D = ch as MeshInstance3D
			var aabb: AABB = mi.get_aabb()
			var up_local: Vector3 = ((bone_basis * mi.transform.basis).inverse() * Vector3.UP)
			_acc_nodes.append(mi)
			_acc_rest.append(mi.transform)
			_acc_center.append(aabb.get_center())
			_acc_axis.append(
				up_local.normalized() if up_local.length_squared() > 1e-6 else Vector3.UP
			)
			_acc_spin.append(float(motion[0]))
			_acc_bob.append(float(motion[1]))


func _animate_accessories() -> void:
	for i in _acc_nodes.size():
		var axis: Vector3 = _acc_axis[i]
		var c: Vector3 = _acc_center[i]
		var rot: Basis = Basis(axis, _t * _acc_spin[i])
		var bob: float = sin(_t * 2.6 + float(i) * 1.3) * _acc_bob[i]
		var local_xf := Transform3D(rot, c - rot * c + axis * bob)
		_acc_nodes[i].transform = _acc_rest[i] * local_xf


func _set_dissolve(v: float) -> void:
	super._set_dissolve(v)
	if _hair_outline_mat != null:
		_hair_outline_mat.set_shader_parameter("dissolve", _dissolve_val)


func _set_dissolve_color(col: Color) -> void:
	super._set_dissolve_color(col)
	if _hair_outline_mat != null:
		_hair_outline_mat.set_shader_parameter("dissolve_color", col)


func _set_legend_cast_glow(v: float) -> void:
	_cast_glow = clampf(v, 0.0, 1.0)
	_apply_glow()


func _kill_cast_glow_tween() -> void:
	if _cast_glow_tw != null and _cast_glow_tw.is_valid():
		_cast_glow_tw.kill()
	_cast_glow_tw = null


func _clear_kit() -> void:
	if is_inside_tree() and _hair_outline_mat != null:
		_retiring_mats.append(_hair_outline_mat)
	super._clear_kit()


func _step_legend_enter(u: float, start_x: float) -> void:
	if _anim_pivot != null:
		_anim_pivot.position.x = lerpf(start_x, 0.0, u)
	_hop_y = 0.32 * sin(u * PI)


func _reset_legend_state() -> void:
	_is_premium = false
	_slug = ""
	_hop_y = 0.0
	_skeleton = null
	_anim_player = null
	if _springs != null:
		_springs.clear()
	_springs = null
	_clip_map.clear()
	_bone_idx_cache.clear()
	_bi_root = -1
	_bi_chest = -1
	_bi_neck = -1
	_bi_head = -1
	_bi_screen = -1
	_bi_fx_head = -1
	_current_clip = "idle"
	_one_shot = false
	_hold_at_end = false
	_clip_elapsed = 0.0
	_clip_dur = 0.0
	_hover_amp = 0.0
	_hover_base = 0.0
	_hair_outline_mat = null
	_eye_slot_mat = null
	_no_vcol_cache.clear()
	_pending_mat_bundle = {}
	_acc_nodes.clear()
	_acc_rest.clear()


func _compute_world_wind() -> Vector3:
	var mag: float = _wind.length()
	if mag < 0.0001:
		return Vector3.ZERO
	if _wind_is_default and is_inside_tree():
		var back_dir: Vector3 = -global_transform.basis.z.normalized()
		return (back_dir + Vector3(0.0, 0.22, 0.0)).normalized() * (mag * 7.5)
	return _wind * 7.5


func _restore_procedural_rest_poses() -> void:
	if _skeleton != null:
		if _bi_neck >= 0:
			_skeleton.set_bone_pose_rotation(_bi_neck, _rest_neck_rot)
		if _bi_head >= 0:
			_skeleton.set_bone_pose_rotation(_bi_head, _rest_head_rot_q)
	if _springs != null:
		_springs.restore_rest_poses()


func _apply_head_look() -> void:
	if _is_ko or _skeleton == null or _head_look_cur.length_squared() < 1e-6:
		return
	var yaw: float = _head_look_cur.x
	var pitch: float = _head_look_cur.y
	if _bi_neck >= 0:
		var nr: Quaternion = _skeleton.get_bone_pose_rotation(_bi_neck)
		var nd: Quaternion = Quaternion.from_euler(Vector3(pitch * 0.35, yaw * 0.35, 0.0))
		_skeleton.set_bone_pose_rotation(_bi_neck, (nr * nd).normalized())
	if _bi_head >= 0:
		var hr: Quaternion = _skeleton.get_bone_pose_rotation(_bi_head)
		var hd: Quaternion = Quaternion.from_euler(Vector3(pitch * 0.65, yaw * 0.65, 0.0))
		_skeleton.set_bone_pose_rotation(_bi_head, (hr * hd).normalized())


func _find_rig_nodes(root: Node) -> void:
	var parts: PackedStringArray = PackedStringArray()
	_scan_rig_recursive(root, parts)
	_shown_parts = parts


func _scan_rig_recursive(node: Node, parts: PackedStringArray) -> void:
	var nname: String = String(node.name)
	if node != _kit_root:
		parts.append(nname)
	if node is Skeleton3D and _skeleton == null:
		_skeleton = node as Skeleton3D
	elif node is AnimationPlayer and _anim_player == null:
		_anim_player = node as AnimationPlayer
	for ch: Node in node.get_children():
		_scan_rig_recursive(ch, parts)


func _cache_legend_bones() -> void:
	_bone_idx_cache.clear()
	if _skeleton == null:
		return
	for i in _skeleton.get_bone_count():
		_bone_idx_cache[_skeleton.get_bone_name(i)] = i
	_bi_root = int(_bone_idx_cache.get("root", -1))
	_bi_chest = int(_bone_idx_cache.get("chest", _bone_idx_cache.get("spine", -1)))
	_bi_neck = int(_bone_idx_cache.get("neck", -1))
	_bi_head = int(_bone_idx_cache.get("head", -1))
	_bi_screen = int(_bone_idx_cache.get("screen", -1))
	_bi_fx_head = int(_bone_idx_cache.get("fx_head", -1))
	_rest_neck_rot = (
		_skeleton.get_bone_rest(_bi_neck).basis.get_rotation_quaternion().normalized()
		if _bi_neck >= 0 else Quaternion.IDENTITY
	)
	_rest_head_rot_q = (
		_skeleton.get_bone_rest(_bi_head).basis.get_rotation_quaternion().normalized()
		if _bi_head >= 0 else Quaternion.IDENTITY
	)


func _setup_animations() -> void:
	_clip_map.clear()
	if _anim_player == null:
		return
	_anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for raw: String in _anim_player.get_animation_list():
		var tail: String = raw.get_slice("/", raw.get_slice_count("/") - 1)
		if tail.contains("|"):
			tail = tail.get_slice("|", tail.get_slice_count("|") - 1)
		tail = tail.to_lower().strip_edges()
		for clip: String in CLIPS:
			if tail == clip and not _clip_map.has(clip):
				_clip_map[clip] = StringName(raw)
				var anim: Animation = _anim_player.get_animation(raw)
				if anim != null:
					anim.loop_mode = (
						Animation.LOOP_LINEAR if clip == "idle" else Animation.LOOP_NONE
					)
	if _clip_map.has("idle"):
		play_clip("idle", 0.0, 1.0)


static func _load_model(path: String) -> PackedScene:
	if _model_cache.has(path):
		return _model_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var loaded: Resource = load(path)
	if loaded is PackedScene:
		_model_cache[path] = loaded
		return loaded as PackedScene
	return null


static func _ensure_legend_shaders() -> void:
	if _sh_hair == null and ResourceLoader.exists(SH_HAIR_PATH):
		_sh_hair = load(SH_HAIR_PATH) as Shader
