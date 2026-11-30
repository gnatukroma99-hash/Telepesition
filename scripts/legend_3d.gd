class_name Legend3D
extends Tubby3D
## Premium Supreme Legend: bespoke skinned model with animation clips, anime hair shader,
## Col vertex-colour masks, procedural spring chains and legend face options on top of Tubby3D.

const MODEL_DIR: String = "res://assets/models/legends/"
const BASE_MODEL: String = "res://assets/models/legends/legend_base.glb"
const SH_HAIR_PATH: String = "res://shaders/hair_toon.gdshader"
const TUBBY_SCENE: PackedScene = preload("res://scenes/tubby_3d.tscn")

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

# Per-slug palettes calibrated directly from the canon arts (assets/art/<slug>.jpg).
const PALETTES: Dictionary = {
	"astral_winky": {
		"fur": "#6232b8", "fur2": "#2a1e68", "hair": "#7c5cff", "hair2": "#5af2ff",
		"skin": "#eee5ff", "pad": "#6842a8", "eye": "#2cf4ff",
		"dark": "#1d1433", "gold": "#f5cb4c", "accent": "#c86dff", "glow": "#4df6ff",
		"cape": "#202f7d", "cape2": "#131947", "wing": "#784dff", "wing2": "#5cf6ff",
		"membrane": "#2e1f6e", "bandage": "#dce6ff", "metal": "#7e8ec2",
		"crystal": "#7df6ff", "pumpkin": "#ff8826", "claw": "#62f0ff", "halo": "#5ef4ff",
		"shadow_tint": "#4c387a", "outline": "#180d2e", "ring": "#d8f8ff", "sparkle": "#d8fbff",
		"wing_emit": 0.36, "fur_sparkle": 0.4, "hover_amp": 0.075, "hover_base": 0.10,
		"lashes": 1.0, "star_pupil": 1.0, "black_sclera": 1.0, "fangs": 0.0, "third_eye": 0.0,
	},
	"inferno_po": {
		"fur": "#b8162e", "fur2": "#1c1218", "hair": "#eb261e", "hair2": "#ff9124",
		"skin": "#f0dfe8", "pad": "#3d1621", "eye": "#ff263c",
		"dark": "#26161b", "gold": "#f0b93c", "accent": "#ff5b24", "glow": "#ff4a24",
		"cape": "#1e1219", "cape2": "#61101d", "wing": "#4d0e17", "wing2": "#e83b18",
		"membrane": "#6e111b", "bandage": "#f2ece4", "metal": "#6e5c64",
		"crystal": "#ff6a2b", "pumpkin": "#ff8424", "claw": "#ff3824", "halo": "#ff4024",
		"shadow_tint": "#5c273b", "outline": "#210a12", "ring": "#ffe2b0", "sparkle": "#ffdd78",
		"wing_emit": 0.28, "fur_sparkle": 0.30, "hover_amp": 0.0, "hover_base": 0.0,
		"lashes": 1.0, "star_pupil": 0.0, "black_sclera": 1.0, "fangs": 1.0, "third_eye": 0.0,
	},
	"solar_po": {
		"fur": "#ffd24c", "fur2": "#eb4f82", "hair": "#ffd966", "hair2": "#ff6e98",
		"skin": "#fff0e6", "pad": "#ffe08a", "eye": "#ffba29",
		"dark": "#52243b", "gold": "#ffd94d", "accent": "#ff7ab0", "glow": "#ffe87a",
		"cape": "#c42759", "cape2": "#87173f", "wing": "#fff099", "wing2": "#ff7ea8",
		"membrane": "#ff9ec2", "bandage": "#fff6eb", "metal": "#ffe38f",
		"crystal": "#ff8ec0", "pumpkin": "#ffa63b", "claw": "#ff6b98", "halo": "#ffd8f0",
		"shadow_tint": "#8f5278", "outline": "#381429", "ring": "#fff8d6", "sparkle": "#fff7b8",
		"wing_emit": 0.40, "fur_sparkle": 1.15, "hover_amp": 0.080, "hover_base": 0.11,
		"lashes": 1.0, "star_pupil": 1.0, "black_sclera": 0.0, "fangs": 0.0, "third_eye": 0.0,
	},
	"cave_dipsy": {
		"fur": "#469e40", "fur2": "#593820", "hair": "#42bd47", "hair2": "#cc2d35",
		"skin": "#c2a296", "pad": "#ff2454", "eye": "#cc3bff",
		"dark": "#1f1824", "gold": "#e8ba3c", "accent": "#38ff7a", "glow": "#5eff96",
		"cape": "#5e3099", "cape2": "#381a63", "wing": "#15141c", "wing2": "#33ff77",
		"membrane": "#26e86c", "bandage": "#ebe8e0", "metal": "#7c7088",
		"crystal": "#33ff7a", "pumpkin": "#ff6624", "claw": "#ff2452", "halo": "#5eff96",
		"shadow_tint": "#3d3354", "outline": "#160f21", "ring": "#b8ffbe", "sparkle": "#7dffaa",
		"wing_emit": 0.45, "fur_sparkle": 0.35, "hover_amp": 0.0, "hover_base": 0.0,
		"lashes": 1.0, "star_pupil": 0.0, "black_sclera": 1.0, "fangs": 1.0, "third_eye": 0.0,
	},
	"cryo_walten": {
		"fur": "#e8f4ff", "fur2": "#5ce2ff", "hair": "#d8efff", "hair2": "#74dfff",
		"skin": "#ffefe8", "pad": "#75dcf5", "eye": "#22dcff",
		"dark": "#263b5e", "gold": "#f2cc59", "accent": "#8cf2ff", "glow": "#78f5ff",
		"cape": "#eaf4ff", "cape2": "#b4e0f8", "wing": "#56e8ff", "wing2": "#c48aff",
		"membrane": "#8ceeff", "bandage": "#f0f8ff", "metal": "#b8dff5",
		"crystal": "#72efff", "pumpkin": "#ff9c42", "claw": "#6ef0ff", "halo": "#7ef6ff",
		"shadow_tint": "#5c72ab", "outline": "#1c284a", "ring": "#ffffff", "sparkle": "#d8fbff",
		"wing_emit": 0.34, "fur_sparkle": 0.55, "hover_amp": 0.065, "hover_base": 0.09,
		"lashes": 1.0, "star_pupil": 1.0, "black_sclera": 0.0, "fangs": 0.0, "third_eye": 1.0,
	},
}

# Bone-attached accessory meshes animated as nodes: [spin rad/s, hover bob m].
const ACCESSORY_MOTION: Dictionary = {
	"halo": [0.9, 0.018],
	"rune_ring": [0.5, 0.012],
	"crown": [0.3, 0.014],
	"drops": [0.0, 0.03],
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
var _hair_outline_mat: ShaderMaterial = null
var _eye_slot_mat: ShaderMaterial = null
var _no_vcol_cache: Dictionary = {}
var _cast_glow_tw: Tween = null
# Applied on enter_tree: GLES3 errors if an off-tree skinned mesh is freed with overrides set.
var _pending_slot_mats: Dictionary = {}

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

	var pal: Dictionary = _palette_for(_slug, p)
	_hover_amp = float(pal.get("hover_amp", 0.0))
	_hover_base = float(pal.get("hover_base", 0.0))
	if _hover_base > 0.0:
		_anim_pivot.position.y = _hover_base

	_find_rig_nodes(_kit_root)
	_apply_legend_materials(_kit_root, p, pal)
	_cache_legend_bones()
	_collect_accessories()
	_setup_animations()
	_springs = LegendSprings.new()
	_springs.setup(_skeleton)

	_set_flash(0.0)
	_apply_glow()
	_set_dissolve(0.0)
	set_eye_glow(0.0)


func is_premium() -> bool:
	return _is_premium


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

	var resolved_key: String = clip
	if not _clip_map.has(resolved_key):
		resolved_key = "idle"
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

	# Punchy spring impulses matching anime anticipation/impact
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
	if dir.length_squared() > 1e-6:
		_wind = dir.normalized() * s
	else:
		_wind = Vector3.BACK * s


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
		out = xf * _skeleton.get_bone_global_pose(_bi_head).origin + Vector3(0.0, 0.24 * _rig_scale, 0.0)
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


func play_attack() -> void:
	if not _is_premium:
		super.play_attack()
		return
	play_clip("attack", 0.09)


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


func play_hit() -> void:
	if not _is_premium:
		super.play_hit()
		return
	set_expression("hurt", 0.55)
	if _flash_tw != null and _flash_tw.is_valid():
		_flash_tw.kill()
	_set_flash(1.0)
	_flash_tw = create_tween()
	_flash_tw.tween_method(_set_flash, 1.0, 0.0, 0.18).set_trans(Tween.TRANS_QUAD)
	play_clip("hit", 0.05)


func play_happy() -> void:
	if not _is_premium:
		super.play_happy()
		return
	set_expression("happy", 1.55)
	play_clip("victory", 0.14)


func play_ko() -> void:
	if not _is_premium:
		super.play_ko()
		return
	_is_ko = true
	set_expression("ko", 999.0)
	play_clip("ko", 0.12)


func _process(delta: float) -> void:
	if not _is_premium:
		super._process(delta)
		return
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
			if rem > 0.005:
				_anim_player.advance(minf(dt, rem / play_spd))
			else:
				_anim_player.advance(0.0)
		else:
			_anim_player.advance(dt)
			if _one_shot:
				_clip_elapsed += dt
				if not _anim_player.is_playing() or _clip_elapsed >= _clip_dur:
					play_clip("idle", 0.18)

	# 2) Floating hover bob for airborne legends (Astral, Solar, Cryo).
	if _anim_pivot != null:
		if _hover_amp > 0.0 and not _is_ko:
			_anim_pivot.position.y = _hover_base + sin(_t * 2.15) * _hover_amp
			_anim_pivot.rotation.z = sin(_t * 1.35) * 0.024
		elif _hover_base > 0.0 and _is_ko:
			_anim_pivot.position.y = lerpf(_anim_pivot.position.y, 0.0, minf(1.0, dt * 6.0))
			_anim_pivot.rotation.z = lerpf(_anim_pivot.rotation.z, 0.0, minf(1.0, dt * 6.0))

	# 3) Procedural neck/head look-at layered after animation pose.
	_apply_head_look()

	# 4) Procedural spring chains (hair, cape, wings, tail, antenna, tentacles, companions).
	if _springs != null and _skeleton != null:
		var world_wind: Vector3 = _compute_world_wind()
		_springs.step(dt, world_wind, _spring_impulse, _t, GraphicsQuality.spring_level())
		_spring_impulse = Vector3.ZERO

	# 5) Bone-attached accessories (halo, rune ring, crown, drops, pumpkin): spin + hover.
	_animate_accessories()


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and not _pending_slot_mats.is_empty():
		if _kit_root != null and is_instance_valid(_kit_root):
			_assign_legend_mats_recursive(_kit_root, _pending_slot_mats)
		_pending_slot_mats = {}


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
			# Model "up" expressed in the mesh's local space: spin/bob stay vertical.
			var up_local: Vector3 = ((bone_basis * mi.transform.basis).inverse() * Vector3.UP)
			_acc_nodes.append(mi)
			_acc_rest.append(mi.transform)
			_acc_center.append(aabb.get_center())
			_acc_axis.append(up_local.normalized() if up_local.length_squared() > 1e-6 else Vector3.UP)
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


func _reset_legend_state() -> void:
	_is_premium = false
	_slug = ""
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
	_pending_slot_mats = {}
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
	if _is_ko or _skeleton == null:
		return
	if _head_look_cur.length_squared() < 1e-6:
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
	var bcount: int = _skeleton.get_bone_count()
	for i in bcount:
		var bname: String = _skeleton.get_bone_name(i)
		_bone_idx_cache[bname] = i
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
	var raw_list: PackedStringArray = _anim_player.get_animation_list()
	for raw: String in raw_list:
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


func _palette_for(slug: String, p: Dictionary) -> Dictionary:
	if PALETTES.has(slug):
		return PALETTES[slug]
	# Unknown slug: the reference palette recoloured with the creature's own colours.
	var pal: Dictionary = (PALETTES["astral_winky"] as Dictionary).duplicate()
	for k: String in ["fur", "fur2", "hair", "skin", "eye"]:
		pal[k] = str(p.get(k, pal[k]))
	pal["hair2"] = pal["fur2"]
	pal["black_sclera"] = 0.0
	return pal


func _apply_legend_materials(root: Node, p: Dictionary, pal: Dictionary) -> void:
	var sh_tint: Color = Color(str(pal["shadow_tint"]))
	var out_col: Color = Color(str(pal["outline"]))
	var spk_col: Color = Color(str(pal["sparkle"]))
	var ring_col: Color = Color(str(pal["ring"]))
	var wing_emit: float = float(pal["wing_emit"])
	var fur_spk: float = float(pal["fur_sparkle"])

	_inst_outline_mat = _make_outline_mat(out_col, 0.0046, 0.65)
	_hair_outline_mat = _make_outline_mat(out_col, 0.0038, 0.65)

	var c_fur: Color = Color(str(pal["fur"]))
	var c_fur2: Color = Color(str(pal["fur2"]))
	var c_hair: Color = Color(str(pal["hair"]))
	var c_hair2: Color = Color(str(pal["hair2"]))
	var c_skin: Color = Color(str(pal["skin"]))
	var c_eye: Color = Color(str(pal["eye"]))
	var c_cape: Color = Color(str(pal["cape"]))
	var c_cape2: Color = Color(str(pal["cape2"]))
	var c_wing: Color = Color(str(pal["wing"]))
	var c_wing2: Color = Color(str(pal["wing2"]))
	var c_glow: Color = Color(str(pal["glow"]))
	var c_halo: Color = Color(str(pal["halo"]))
	var fur_tint: Color = sh_tint.lerp(Color(1.0, 1.0, 1.0), 0.22)
	var gold_tint: Color = sh_tint.lerp(Color("#7a5522"), 0.5)
	var ice_tint: Color = sh_tint.lerp(Color("#6cb8e6"), 0.5)

	var slot_mats: Dictionary = {
		"fur": _make_toon_slot(c_fur, c_fur2, fur_tint, spk_col, {
			"rim": 0.12, "sec": 0.92, "spk": fur_spk, "crev": 0.5, "fuzz": 0.55, "soft": 0.13,
		}),
		"fur2": _make_toon_slot(c_fur2, c_fur, fur_tint, spk_col, {
			"rim": 0.12, "sec": 0.85, "spk": fur_spk * 0.7, "crev": 0.5, "fuzz": 0.55, "soft": 0.13,
		}),
		"hair": _make_hair_mat(c_hair, c_hair2, sh_tint, ring_col, spk_col, 0.82),
		"hair2": _make_hair_mat(c_hair2, c_hair, sh_tint, ring_col, spk_col, 0.78),
		"skin": _make_toon_slot(c_skin, c_skin, sh_tint.lerp(Color("#e8b8c8"), 0.45), spk_col, {
			"rim": 0.18, "sec": 0.0, "spk": 0.0, "crev": 0.28, "fuzz": 0.25, "soft": 0.1,
		}),
		"pad": _make_toon_slot(Color(str(pal["pad"])), c_glow, sh_tint, spk_col, {
			"rim": 0.18, "emit": 0.08, "sec": 0.5, "spk": 0.2, "crev": 0.35, "fuzz": 0.3, "soft": 0.1,
		}),
		"eye": _make_toon_slot(c_eye, c_glow, sh_tint, spk_col, {
			"rim": 0.45, "emit": 0.35, "sec": 0.5, "spk": 0.6,
			"crev": 0.1, "spec": 0.6, "wrap": 0.4, "outline": false,
		}),
		"dark": _make_toon_slot(Color(str(pal["dark"])), c_fur2, sh_tint, spk_col, {
			"rim": 0.28, "sec": 0.45, "spk": 0.2, "crev": 0.55, "spec": 0.18,
		}),
		"gold": _make_toon_slot(Color(str(pal["gold"])), Color("#fff2a6"), gold_tint, spk_col, {
			"rim": 0.66, "emit": 0.12, "sec": 0.5, "spk": 0.5, "crev": 0.45, "spec": 1.15,
			"wrap": 0.2, "matte": 0.4,
		}),
		"accent": _make_toon_slot(Color(str(pal["accent"])), c_glow, sh_tint, spk_col, {
			"rim": 0.48, "emit": 0.16, "sec": 0.8, "spk": 0.6,
			"crev": 0.4, "spec": 0.45, "wrap": 0.25,
		}),
		"glow": _make_toon_slot(c_glow, Color("#ffffff"), sh_tint, spk_col, {
			"rim": 0.55, "emit": 1.30, "sec": 0.6, "spk": 0.9,
			"crev": 0.0, "spec": 0.4, "wrap": 1.0, "outline": false,
		}),
		"cape": _make_toon_slot(c_cape, c_cape2, sh_tint, spk_col, {
			"rim": 0.38, "emit": 0.04, "sec": 0.90, "spk": 0.65,
			"crev": 0.62, "wrap": 0.1, "soft": 0.08,
		}),
		"cape2": _make_toon_slot(c_cape2, c_cape, sh_tint, spk_col, {
			"rim": 0.26, "emit": 0.02, "sec": 0.85, "spk": 0.55, "crev": 0.62, "soft": 0.08,
		}),
		"wing": _make_toon_slot(c_wing, c_wing2, sh_tint, spk_col, {
			"rim": 0.56, "emit": wing_emit, "sec": 0.95, "spk": 1.25,
			"crev": 0.45, "spec": 0.2, "wrap": 0.65,
		}),
		"wing2": _make_toon_slot(c_wing2, c_wing, sh_tint, spk_col, {
			"rim": 0.60, "emit": wing_emit * 1.15, "sec": 0.90, "spk": 1.35,
			"crev": 0.35, "spec": 0.2, "wrap": 0.75,
		}),
		"membrane": _make_toon_slot(Color(str(pal["membrane"])), c_wing2, sh_tint, spk_col, {
			"rim": 0.45, "emit": wing_emit * 0.85, "sec": 0.92, "spk": 0.90,
			"crev": 0.50, "spec": 0.1, "wrap": 0.50,
		}),
		"bandage": _make_toon_slot(Color(str(pal["bandage"])), Color("#d6ccc4"), fur_tint, spk_col, {
			"rim": 0.22, "sec": 0.4, "spk": 0.0, "crev": 0.65, "fuzz": 0.2, "soft": 0.1}),
		"metal": _make_toon_slot(Color(str(pal["metal"])), Color("#eef4ff"), sh_tint, spk_col, {
			"rim": 0.55, "emit": 0.06, "sec": 0.5, "spk": 0.3,
			"crev": 0.50, "spec": 1.05, "wrap": 0.15, "matte": 0.4,
		}),
		"crystal": _make_toon_slot(Color(str(pal["crystal"])), Color("#ffffff"), ice_tint, spk_col, {
			"rim": 0.82, "emit": 0.38, "sec": 0.8, "spk": 1.1, "crev": 0.25, "spec": 1.35,
			"wrap": 0.85, "matte": 0.4,
		}),
		"pumpkin": _make_toon_slot(
			Color(str(pal["pumpkin"])), Color("#ffe86b"), sh_tint, Color("#ffe86b"),
			{"rim": 0.42, "emit": 0.12, "sec": 0.8, "spk": 1.15, "crev": 0.50, "spec": 0.35}
		),
		"claw": _make_toon_slot(Color(str(pal["claw"])), Color("#fff0f5"), sh_tint, spk_col, {
			"rim": 0.62, "emit": 0.72, "sec": 0.7, "spk": 0.6,
			"crev": 0.20, "spec": 0.95, "wrap": 0.70, "matte": 0.5,
		}),
		"halo": _make_toon_slot(c_halo, Color("#ffffff"), sh_tint, spk_col, {
			"rim": 0.65, "emit": 1.45, "sec": 0.8, "spk": 1.1,
			"crev": 0.0, "spec": 0.5, "wrap": 1.0, "outline": false,
		}),
	}
	_eye_slot_mat = slot_mats["eye"] as ShaderMaterial

	_face_mat = ShaderMaterial.new()
	_face_mat.shader = _sh_face
	_face_mat.set_shader_parameter("skin_color", c_skin)
	_face_mat.set_shader_parameter("eye_color", c_eye)
	_face_mat.set_shader_parameter("outline_color", out_col)
	_face_mat.set_shader_parameter("shadow_tint", sh_tint.lerp(Color("#e8c8dc"), 0.48))
	_face_mat.set_shader_parameter("spooky", 1.0 if bool(p.get("spooky", false)) else 0.0)
	_face_mat.set_shader_parameter("starry", 1.0)
	_face_mat.set_shader_parameter("lashes", float(pal["lashes"]))
	_face_mat.set_shader_parameter("star_pupil", float(pal["star_pupil"]))
	_face_mat.set_shader_parameter("black_sclera", float(pal["black_sclera"]))
	_face_mat.set_shader_parameter("fangs", float(pal["fangs"]))
	_face_mat.set_shader_parameter("third_eye", float(pal["third_eye"]))
	_face_mat.set_shader_parameter("eye_glow", 0.0)
	_face_mat.set_shader_parameter("expression", 0)
	_face_mat.set_shader_parameter("blink", 0.0)
	_face_mat.set_shader_parameter("gaze", Vector2.ZERO)
	slot_mats["face"] = _face_mat
	_mats.append(_face_mat)

	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = _sh_screen
	var tv_str: String = str(p.get("tv", "classic"))
	_screen_mat.set_shader_parameter("screen_style", int(SCREEN_STYLE_IDS.get(tv_str, 0)))
	_screen_mat.set_shader_parameter("accent_color", c_glow)
	_screen_mat.set_shader_parameter("hdr_boost", 0.55)
	slot_mats["screen"] = _screen_mat
	_mats.append(_screen_mat)

	_no_vcol_cache.clear()
	if is_inside_tree():
		_assign_legend_mats_recursive(root, slot_mats)
	else:
		_pending_slot_mats = slot_mats


func _make_outline_mat(col: Color, width: float, dist_scale: float) -> ShaderMaterial:
	if _sh_outline == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = _sh_outline
	mat.set_shader_parameter("outline_color", col)
	mat.set_shader_parameter("outline_width", width)
	mat.set_shader_parameter("distance_scale", dist_scale)
	mat.set_shader_parameter("dissolve", 0.0)
	return mat


func _make_toon_slot(
	albedo: Color, secondary: Color, sh_tint: Color, spk_col: Color, opts: Dictionary
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _sh_toon
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("shadow_tint", sh_tint)
	mat.set_shader_parameter("rim_strength", float(opts.get("rim", 0.34)))
	mat.set_shader_parameter("emission_strength", float(opts.get("emit", 0.0)))
	mat.set_shader_parameter("use_vcol_mask", 1.0)
	mat.set_shader_parameter("vcol_secondary_strength", float(opts.get("sec", 0.85)))
	mat.set_shader_parameter("vcol_sparkle_strength", float(opts.get("spk", 0.0)))
	mat.set_shader_parameter("sparkle_color", spk_col)
	mat.set_shader_parameter("vcol_crevice_strength", float(opts.get("crev", 0.45)))
	mat.set_shader_parameter("spec_strength", float(opts.get("spec", 0.0)))
	mat.set_shader_parameter("rim_wrap", float(opts.get("wrap", 0.0)))
	mat.set_shader_parameter("matte", float(opts.get("matte", 1.0)))
	mat.set_shader_parameter("fuzz_strength", float(opts.get("fuzz", 0.0)))
	mat.set_shader_parameter("cel_smoothness", float(opts.get("soft", 0.05)))
	if bool(opts.get("outline", true)) and _inst_outline_mat != null:
		mat.next_pass = _inst_outline_mat
	_mats.append(mat)
	return mat


func _make_hair_mat(
	albedo: Color, secondary: Color, sh_tint: Color,
	ring_col: Color, spk_col: Color, ring_str: float
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _sh_hair if _sh_hair != null else _sh_toon
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("shadow_tint", sh_tint)
	mat.set_shader_parameter("ring_color", ring_col)
	mat.set_shader_parameter("ring_strength", ring_str)
	mat.set_shader_parameter("use_vcol_mask", 1.0)
	mat.set_shader_parameter("vcol_secondary_strength", 0.94)
	mat.set_shader_parameter("vcol_sparkle_strength", 0.60)
	mat.set_shader_parameter("sparkle_color", spk_col)
	mat.set_shader_parameter("vcol_crevice_strength", 0.62)
	if _hair_outline_mat != null:
		mat.next_pass = _hair_outline_mat
	_mats.append(mat)
	return mat


func _assign_legend_mats_recursive(node: Node, slot_mats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var nname: String = String(mi.name).to_lower()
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
				if slot == "face":
					mi.set_surface_override_material(si, _face_mat)
					continue
				if slot == "screen":
					mi.set_surface_override_material(si, _screen_mat)
					continue
				var base_mat: ShaderMaterial = (
					slot_mats[slot] if slot_mats.has(slot) else slot_mats["fur"]
				)
				var has_vcol: bool = (mesh.surface_get_format(si) & Mesh.ARRAY_FORMAT_COLOR) != 0
				if has_vcol:
					mi.set_surface_override_material(si, base_mat)
				else:
					mi.set_surface_override_material(si, _no_vcol_variant(slot, base_mat))
	for ch: Node in node.get_children():
		_assign_legend_mats_recursive(ch, slot_mats)


func _no_vcol_variant(slot: String, base_mat: ShaderMaterial) -> ShaderMaterial:
	if _no_vcol_cache.has(slot):
		return _no_vcol_cache[slot] as ShaderMaterial
	var dup: ShaderMaterial = base_mat.duplicate() as ShaderMaterial
	dup.set_shader_parameter("use_vcol_mask", 0.0)
	_no_vcol_cache[slot] = dup
	_mats.append(dup)
	return dup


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
