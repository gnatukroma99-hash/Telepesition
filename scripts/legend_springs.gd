class_name LegendSprings
extends RefCounted
## Zero-allocation procedural spring chains for Legend3D Skeleton3D rigs.
## Simulates hair, capes, wings, tails, antennas, tentacles and extra chains after
## AnimationPlayer.advance(), with gravity, inertia, wind, soft body collision and
## GraphicsQuality.spring_level() scaling (low = main chains at 30 Hz, ultra = 2 substeps).

enum ChainKind {
	HAIR = 0,
	HAIR_FRONT = 1,
	CAPE = 2,
	WING = 3,
	TAIL = 4,
	ANTENNA = 5,
	TENTACLE = 6,
	RIBBON = 7,
	COMPANION = 8,
}

const CORE_PREFIXES: PackedStringArray = [
	"root", "hips", "spine", "chest", "neck", "head", "ear_",
	"shoulder_", "arm_", "forearm_", "hand_",
	"thigh_", "shin_", "foot_", "screen", "fx_",
]
const LOW_STEP: float = 1.0 / 30.0
const TELEPORT_DIST_SQ: float = 1.44

# Per-kind tuning: [stiffness, damping, gravity_w, wind_w, inertia_w, max_angle, freq, sway, main]
const KIND_CFG: Dictionary = {
	ChainKind.HAIR: [30.0, 0.86, 0.55, 1.25, 1.15, 0.82, 2.3, 0.22, 1.0],
	ChainKind.HAIR_FRONT: [62.0, 0.85, 0.14, 0.58, 0.72, 0.28, 2.6, 0.08, 0.0],
	ChainKind.CAPE: [22.0, 0.84, 0.72, 1.55, 1.30, 1.02, 1.9, 0.30, 1.0],
	ChainKind.WING: [54.0, 0.82, 0.14, 0.72, 0.75, 0.50, 3.1, 0.34, 1.0],
	ChainKind.TAIL: [34.0, 0.83, 0.32, 0.80, 1.10, 0.76, 2.8, 0.38, 1.0],
	ChainKind.ANTENNA: [68.0, 0.76, 0.12, 0.55, 1.35, 0.56, 3.4, 0.18, 1.0],
	ChainKind.TENTACLE: [24.0, 0.85, 0.18, 0.85, 1.20, 0.92, 1.8, 0.52, 1.0],
	ChainKind.RIBBON: [28.0, 0.84, 0.62, 1.40, 1.25, 0.92, 2.5, 0.26, 0.0],
	ChainKind.COMPANION: [18.0, 0.88, 0.00, 0.48, 1.35, 0.45, 2.2, 0.40, 0.0],
}

var _skel: Skeleton3D = null
var _count: int = 0
var _head_bone: int = -1
var _chest_bone: int = -1
var _hips_bone: int = -1

# Struct-of-arrays (allocated once in setup, zero per-frame allocations)
var _bone_idx: PackedInt32Array = PackedInt32Array()
var _parent_idx: PackedInt32Array = PackedInt32Array()
var _kind: PackedInt32Array = PackedInt32Array()
var _is_main: PackedByteArray = PackedByteArray()
var _bone_len: PackedFloat32Array = PackedFloat32Array()
var _rest_aim: PackedVector3Array = PackedVector3Array()
var _stiffness: PackedFloat32Array = PackedFloat32Array()
var _damping: PackedFloat32Array = PackedFloat32Array()
var _gravity_w: PackedFloat32Array = PackedFloat32Array()
var _wind_w: PackedFloat32Array = PackedFloat32Array()
var _inertia_w: PackedFloat32Array = PackedFloat32Array()
var _max_angle: PackedFloat32Array = PackedFloat32Array()
var _freq: PackedFloat32Array = PackedFloat32Array()
var _sway: PackedFloat32Array = PackedFloat32Array()
var _phase: PackedFloat32Array = PackedFloat32Array()

var _tip_world: PackedVector3Array = PackedVector3Array()
var _tip_vel: PackedVector3Array = PackedVector3Array()
var _rest_rot: Array[Quaternion] = []
var _cached_delta: Array[Quaternion] = []

var _initialized: bool = false
var _prev_skel_pos: Vector3 = Vector3.ZERO
var _low_accum: float = 0.0
var _frame_skel_world: Transform3D = Transform3D.IDENTITY
var _frame_skel_basis: Basis = Basis.IDENTITY
var _frame_world_scale: float = 1.0


func setup(skeleton: Skeleton3D) -> void:
	clear()
	if skeleton == null:
		return
	_skel = skeleton
	_head_bone = _skel.find_bone("head")
	_chest_bone = _skel.find_bone("chest")
	if _chest_bone < 0:
		_chest_bone = _skel.find_bone("spine")
	_hips_bone = _skel.find_bone("hips")

	var bcount: int = _skel.get_bone_count()
	if bcount <= 0:
		return

	# Collect children map to measure actual segment lengths and aim directions.
	var first_child: PackedInt32Array = PackedInt32Array()
	first_child.resize(bcount)
	first_child.fill(-1)
	for i in bcount:
		var p: int = _skel.get_bone_parent(i)
		if p >= 0 and p < bcount and first_child[p] < 0:
			first_child[p] = i

	# Gather spring bones with their hierarchy depth for strict parent-before-child ordering.
	var candidates: Array[Array] = []
	for i in bcount:
		var bname: String = _skel.get_bone_name(i)
		var k: int = _classify_bone(bname)
		# A companion's end bone carries a node-animated accessory: only its chain swings.
		if k < 0 or (k == ChainKind.COMPANION and first_child[i] < 0):
			continue
		var depth: int = _bone_depth(i)
		candidates.append([depth, i, k, bname])

	candidates.sort_custom(func(a: Array, b: Array) -> bool:
		if int(a[0]) != int(b[0]):
			return int(a[0]) < int(b[0])
		return int(a[1]) < int(b[1])
	)

	_count = candidates.size()
	if _count == 0:
		return

	_alloc_arrays(_count)
	for j in _count:
		var entry: Array = candidates[j]
		var bi: int = int(entry[1])
		var k: int = int(entry[2])
		var bname: String = str(entry[3])
		var cfg: Array = KIND_CFG[k]
		var child_i: int = first_child[bi]
		var seg_len: float = 0.16
		var aim: Vector3 = Vector3.UP
		if child_i >= 0:
			var cpos: Vector3 = _skel.get_bone_rest(child_i).origin
			var clen: float = cpos.length()
			if clen > 0.005:
				seg_len = clampf(clen, 0.04, 0.65)
				aim = cpos / clen
		# Deeper segments in a chain become slightly softer for natural whip falloff.
		var chain_step: int = _trailing_index(bname)
		var stiff_mul: float = maxf(0.55, 1.0 - float(maxi(0, chain_step - 1)) * 0.13)

		_bone_idx[j] = bi
		_parent_idx[j] = _skel.get_bone_parent(bi)
		_kind[j] = k
		_is_main[j] = 1 if float(cfg[8]) > 0.5 else 0
		_bone_len[j] = seg_len
		_rest_aim[j] = aim
		_stiffness[j] = float(cfg[0]) * stiff_mul
		_damping[j] = float(cfg[1])
		_gravity_w[j] = float(cfg[2])
		_wind_w[j] = float(cfg[3]) * (1.0 + float(maxi(0, chain_step - 1)) * 0.18)
		_inertia_w[j] = float(cfg[4])
		_max_angle[j] = float(cfg[5])
		_freq[j] = float(cfg[6])
		_sway[j] = float(cfg[7])
		_phase[j] = float(bi) * 0.73 + float(chain_step) * 0.55
		_tip_world[j] = Vector3.ZERO
		_tip_vel[j] = Vector3.ZERO
		_rest_rot[j] = _skel.get_bone_rest(bi).basis.get_rotation_quaternion().normalized()
		_cached_delta[j] = Quaternion.IDENTITY


func clear() -> void:
	_skel = null
	_count = 0
	_head_bone = -1
	_chest_bone = -1
	_hips_bone = -1
	_initialized = false
	_low_accum = 0.0
	_bone_idx = PackedInt32Array()
	_parent_idx = PackedInt32Array()
	_kind = PackedInt32Array()
	_is_main = PackedByteArray()
	_bone_len = PackedFloat32Array()
	_rest_aim = PackedVector3Array()
	_stiffness = PackedFloat32Array()
	_damping = PackedFloat32Array()
	_gravity_w = PackedFloat32Array()
	_wind_w = PackedFloat32Array()
	_inertia_w = PackedFloat32Array()
	_max_angle = PackedFloat32Array()
	_freq = PackedFloat32Array()
	_sway = PackedFloat32Array()
	_phase = PackedFloat32Array()
	_tip_world = PackedVector3Array()
	_tip_vel = PackedVector3Array()
	_rest_rot.clear()
	_cached_delta.clear()


func bone_count() -> int:
	return _count


func reset() -> void:
	_initialized = false
	_low_accum = 0.0
	for j in _count:
		_tip_vel[j] = Vector3.ZERO
		_cached_delta[j] = Quaternion.IDENTITY


## Must be called right before AnimationPlayer.advance() so un-keyed spring bones never
## accumulate last frame's procedural rotation while keyed bones (e.g. wing flaps) still override.
func restore_rest_poses() -> void:
	if _count <= 0 or _skel == null:
		return
	for j in _count:
		_skel.set_bone_pose_rotation(_bone_idx[j], _rest_rot[j])


func step(
	dt: float,
	wind_world: Vector3,
	impulse_world: Vector3,
	time_s: float,
	quality_level: int = 1
) -> void:
	if _count <= 0 or _skel == null or not _skel.is_inside_tree():
		return
	_frame_skel_world = _skel.global_transform
	var skel_pos: Vector3 = _frame_skel_world.origin
	_frame_world_scale = maxf(_frame_skel_world.basis.get_scale().y, 0.001)
	_frame_skel_basis = _frame_skel_world.basis.orthonormalized()

	if not _initialized or skel_pos.distance_squared_to(_prev_skel_pos) > TELEPORT_DIST_SQ:
		_snap_to_animated_pose()
		_prev_skel_pos = skel_pos
		_initialized = true
		return
	_prev_skel_pos = skel_pos

	var main_only: bool = quality_level <= 0
	var substeps: int = 2 if quality_level >= 2 else 1
	var detail_mul: float = 1.22 if quality_level >= 2 else 1.0

	if main_only:
		_low_accum += dt
		if _low_accum < LOW_STEP:
			_reapply_cached_deltas(true)
			return
		var sim_dt: float = minf(_low_accum, 0.05)
		_low_accum = 0.0
		_integrate_pass(sim_dt, wind_world, impulse_world, time_s, true, detail_mul)
		return

	var sub_dt: float = minf(dt, 0.05) / float(substeps)
	var imp_sub: Vector3 = impulse_world / float(substeps)
	for _s in substeps:
		_integrate_pass(sub_dt, wind_world, imp_sub, time_s, false, detail_mul)


func _snap_to_animated_pose() -> void:
	for j in _count:
		var bi: int = _bone_idx[j]
		var pi: int = _parent_idx[j]
		var p_glob: Transform3D = (
			_skel.get_bone_global_pose(pi) if pi >= 0 else Transform3D.IDENTITY
		)
		var anim_pos: Vector3 = _skel.get_bone_pose_position(bi)
		var anim_rot: Quaternion = _skel.get_bone_pose_rotation(bi)
		var b_world_pos: Vector3 = _frame_skel_world * (p_glob * anim_pos)
		var b_world_basis: Basis = (
			_frame_skel_basis * p_glob.basis * Basis(anim_rot)
		).orthonormalized()
		var target_dir: Vector3 = (b_world_basis * _rest_aim[j]).normalized()
		_tip_world[j] = b_world_pos + target_dir * (_bone_len[j] * _frame_world_scale)
		_tip_vel[j] = Vector3.ZERO
		_cached_delta[j] = Quaternion.IDENTITY


func _reapply_cached_deltas(main_only: bool) -> void:
	for j in _count:
		if main_only and _is_main[j] == 0:
			continue
		var bi: int = _bone_idx[j]
		var anim_rot: Quaternion = _skel.get_bone_pose_rotation(bi)
		_skel.set_bone_pose_rotation(bi, (_cached_delta[j] * anim_rot).normalized())


func _integrate_pass(
	sub_dt: float,
	wind_world: Vector3,
	impulse_world: Vector3,
	time_s: float,
	main_only: bool,
	detail_mul: float
) -> void:
	var skel_world: Transform3D = _frame_skel_world
	var skel_basis_n: Basis = _frame_skel_basis
	var world_scale: float = _frame_world_scale
	var head_c: Vector3 = Vector3.ZERO
	var has_head_col: bool = false
	if _head_bone >= 0:
		var h_off: Vector3 = _skel.get_bone_global_pose(_head_bone).origin + Vector3(0.0, 0.08, 0.0)
		head_c = skel_world * h_off
		has_head_col = true
	var chest_c: Vector3 = Vector3.ZERO
	var has_chest_col: bool = false
	if _chest_bone >= 0:
		chest_c = skel_world * _skel.get_bone_global_pose(_chest_bone).origin
		has_chest_col = true
	var head_r: float = 0.23 * world_scale
	var chest_r: float = 0.24 * world_scale
	var right_w: Vector3 = skel_basis_n.x
	var back_w: Vector3 = -skel_basis_n.z

	for j in _count:
		if main_only and _is_main[j] == 0:
			continue
		var bi: int = _bone_idx[j]
		var pi: int = _parent_idx[j]
		var p_glob: Transform3D = (
			_skel.get_bone_global_pose(pi) if pi >= 0 else Transform3D.IDENTITY
		)
		var anim_pos: Vector3 = _skel.get_bone_pose_position(bi)
		var anim_rot: Quaternion = _skel.get_bone_pose_rotation(bi)
		var p_world_basis: Basis = (skel_basis_n * p_glob.basis).orthonormalized()
		var b_world_pos: Vector3 = skel_world * (p_glob * anim_pos)
		var b_world_basis: Basis = (p_world_basis * Basis(anim_rot)).orthonormalized()

		var len_w: float = _bone_len[j] * world_scale
		var target_dir: Vector3 = (b_world_basis * _rest_aim[j]).normalized()
		var target_tip: Vector3 = b_world_pos + target_dir * len_w

		var tip: Vector3 = _tip_world[j]
		var vel: Vector3 = _tip_vel[j]
		var k: int = _kind[j]

		# Restoring spring + gravity + wind + gentle organic motion
		var acc: Vector3 = (target_tip - tip) * _stiffness[j]
		acc.y -= 2.2 * _gravity_w[j] * world_scale
		var ph: float = time_s * _freq[j] + _phase[j]
		var sway_a: float = _sway[j] * detail_mul * world_scale
		var wave_s: float = sin(ph) * sway_a
		var wave_c: float = cos(ph * 0.71) * sway_a * 0.6
		if k == ChainKind.WING:
			acc += (back_w * wave_s + Vector3.UP * wave_c * 0.5)
		elif k == ChainKind.TENTACLE:
			acc += (right_w * wave_s * 1.4 + Vector3.UP * wave_c * 1.1 + back_w * wave_c * 0.6)
		else:
			acc += (right_w * wave_s + back_w * wave_c)

		# Dynamic wind with subtle gust modulation
		if wind_world.length_squared() > 0.0001:
			var gust: float = 0.84 + 0.26 * sin(time_s * 5.8 + _phase[j] * 1.7)
			acc += wind_world * (_wind_w[j] * gust * world_scale)

		acc += impulse_world * (_inertia_w[j] * world_scale)

		vel += acc * sub_dt
		vel *= pow(_damping[j], sub_dt * 60.0)
		tip += vel * sub_dt

		# Soft sphere push-out against head/chest for hair and capes so they do not clip the face.
		if k == ChainKind.HAIR or k == ChainKind.HAIR_FRONT or k == ChainKind.CAPE:
			if has_head_col:
				var dh: Vector3 = tip - head_c
				var dhl: float = dh.length()
				if dhl > 0.0001 and dhl < head_r:
					tip = head_c + (dh / dhl) * head_r
			if has_chest_col and k != ChainKind.HAIR_FRONT:
				var dc: Vector3 = tip - chest_c
				var dcl: float = dc.length()
				if dcl > 0.0001 and dcl < chest_r:
					tip = chest_c + (dc / dcl) * chest_r

		# Length constraint + cone clamp around target_dir
		var raw_dir: Vector3 = tip - b_world_pos
		var cur_dir: Vector3 = (
			raw_dir.normalized() if raw_dir.length_squared() > 1e-8 else target_dir
		)
		var dot_v: float = clampf(target_dir.dot(cur_dir), -1.0, 1.0)
		var ang: float = acos(dot_v)
		var max_a: float = _max_angle[j]
		if ang > max_a and ang > 0.0001:
			var axis: Vector3 = target_dir.cross(cur_dir)
			if axis.length_squared() > 1e-8:
				cur_dir = target_dir.rotated(axis.normalized(), max_a)
			else:
				cur_dir = target_dir

		var clamped_tip: Vector3 = b_world_pos + cur_dir * len_w
		# Damp radial/excess velocity on hard clamp to avoid jitter
		if clamped_tip.distance_squared_to(tip) > 1e-6:
			vel *= 0.65
		_tip_world[j] = clamped_tip
		_tip_vel[j] = vel

		var inv_p_basis: Basis = p_world_basis.transposed()
		var local_from: Vector3 = (inv_p_basis * target_dir).normalized()
		var local_to: Vector3 = (inv_p_basis * cur_dir).normalized()
		var delta_q: Quaternion = Quaternion(local_from, local_to)
		_cached_delta[j] = delta_q
		_skel.set_bone_pose_rotation(bi, (delta_q * anim_rot).normalized())


func _alloc_arrays(n: int) -> void:
	_bone_idx.resize(n)
	_parent_idx.resize(n)
	_kind.resize(n)
	_is_main.resize(n)
	_bone_len.resize(n)
	_rest_aim.resize(n)
	_stiffness.resize(n)
	_damping.resize(n)
	_gravity_w.resize(n)
	_wind_w.resize(n)
	_inertia_w.resize(n)
	_max_angle.resize(n)
	_freq.resize(n)
	_sway.resize(n)
	_phase.resize(n)
	_tip_world.resize(n)
	_tip_vel.resize(n)
	_rest_rot.resize(n)
	_cached_delta.resize(n)


func _bone_depth(bi: int) -> int:
	var d: int = 0
	var cur: int = _skel.get_bone_parent(bi)
	while cur >= 0 and d < 32:
		d += 1
		cur = _skel.get_bone_parent(cur)
	return d


static func _classify_bone(bname: String) -> int:
	var lo: String = bname.to_lower()
	if lo.begins_with("hair_f"):
		return ChainKind.HAIR_FRONT
	if lo.begins_with("hair"):
		return ChainKind.HAIR
	if lo.begins_with("cape") or lo.begins_with("cloak"):
		return ChainKind.CAPE
	if lo.begins_with("wing"):
		return ChainKind.WING
	if lo.begins_with("tail"):
		return ChainKind.TAIL
	if lo.begins_with("ant_"):
		return ChainKind.ANTENNA
	if lo.begins_with("tent"):
		return ChainKind.TENTACLE
	if (
		lo.begins_with("band") or lo.begins_with("ribbon")
		or lo.begins_with("scarf") or lo.begins_with("chain")
		or lo.begins_with("tassel")
	):
		return ChainKind.RIBBON
	if lo.begins_with("comp") or lo.begins_with("pumpkin"):
		return ChainKind.COMPANION
	# Catch-all for any extra numbered chain bone added by bespoke legend models
	for pref: String in CORE_PREFIXES:
		if lo == pref or lo.begins_with(pref):
			return -1
	if _trailing_index(lo) > 0:
		return ChainKind.RIBBON
	return -1


static func _trailing_index(bname: String) -> int:
	var parts: PackedStringArray = bname.split("_")
	if parts.size() < 2:
		return 0
	var last: String = parts[parts.size() - 1]
	if last.is_valid_int():
		return int(last)
	return 0
