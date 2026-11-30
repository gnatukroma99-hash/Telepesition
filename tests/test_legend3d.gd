extends "res://tests/test_case.gd"
## Stage 3D-3 premium Supreme Legends: glb assets (skeleton, contract bones, 10 clips,
## <= 100 bones, <= 20000 tris, contract material slots, no empty surfaces), Legend3D factory,
## clip playback returning to idle, and glow / dissolve / tint / API checks.

const MODEL_DIR: String = "res://assets/models/legends/"
const MAX_BONES: int = 100
const MAX_TRIS: int = 20000

const LEGENDS: Dictionary = {
	"8_9_4": "astral_winky",
	"0_8_4": "inferno_po",
	"0_3_4": "solar_po",
	"2_6_4": "cave_dipsy",
	"4_7_4": "cryo_walten",
}

const CONTRACT_BONES: Array[String] = [
	"root", "hips", "spine", "chest", "neck", "head", "ear_l", "ear_r", "ant_1", "ant_2",
	"shoulder_l", "arm_l", "forearm_l", "hand_l",
	"shoulder_r", "arm_r", "forearm_r", "hand_r",
	"thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r",
	"tail_1", "tail_2", "tail_3",
	"hair_f_1", "hair_f_2",
	"hair_l_1", "hair_l_2", "hair_l_3",
	"hair_r_1", "hair_r_2", "hair_r_3",
	"hair_b_1", "hair_b_2", "hair_b_3", "hair_b_4",
	"cape_l_1", "cape_l_2", "cape_l_3",
	"cape_c_1", "cape_c_2", "cape_c_3",
	"cape_r_1", "cape_r_2", "cape_r_3",
	"wing_l_1", "wing_l_2", "wing_l_3",
	"wing_r_1", "wing_r_2", "wing_r_3",
	"screen", "fx_hand_l", "fx_hand_r", "fx_head",
]

const CONTRACT_CLIPS: Array[String] = [
	"idle", "intro", "attack", "cast", "hit", "ko", "victory", "ult_charge", "ult_release", "dash",
]

const ONE_SHOT_CLIPS: Array[String] = [
	"intro", "attack", "cast", "hit", "victory", "ult_charge", "ult_release", "dash",
]

const CONTRACT_SLOTS: Array[String] = [
	"fur", "fur2", "hair", "hair2", "skin", "pad", "eye", "face", "screen", "dark", "gold",
	"accent", "glow", "cape", "cape2", "wing", "wing2", "membrane", "bandage", "metal",
	"crystal", "pumpkin", "claw", "halo",
]


func _clip_tail(raw_name: String) -> String:
	var tail: String = raw_name.get_slice("/", raw_name.get_slice_count("/") - 1)
	if tail.contains("|"):
		tail = tail.get_slice("|", tail.get_slice_count("|") - 1)
	return tail.to_lower().strip_edges()


func _find_first_of_type(root: Node, cls: String) -> Node:
	if root.is_class(cls):
		return root
	for ch: Node in root.get_children():
		var hit: Node = _find_first_of_type(ch, cls)
		if hit != null:
			return hit
	return null


func _collect_meshes(root: Node, out: Array[MeshInstance3D]) -> void:
	if root is MeshInstance3D:
		out.append(root as MeshInstance3D)
	for ch: Node in root.get_children():
		_collect_meshes(ch, out)


func _count_surface_tris(mesh: Mesh, si: int) -> int:
	var prim: Mesh.PrimitiveType = mesh.surface_get_primitive_type(si)
	var arrays: Array = mesh.surface_get_arrays(si)
	if arrays.is_empty():
		return 0
	var count: int = 0
	var indices: Variant = arrays[Mesh.ARRAY_INDEX]
	if indices is PackedInt32Array and (indices as PackedInt32Array).size() > 0:
		count = (indices as PackedInt32Array).size()
	else:
		var verts: Variant = arrays[Mesh.ARRAY_VERTEX]
		if verts is PackedVector3Array:
			count = (verts as PackedVector3Array).size()
	if prim == Mesh.PRIMITIVE_TRIANGLES:
		return count / 3
	if prim == Mesh.PRIMITIVE_TRIANGLE_STRIP:
		return maxi(0, count - 2)
	return 0


func _check_glb_skeleton(slug: String, skel: Skeleton3D) -> void:
	ok(skel != null, "%s: has a Skeleton3D" % slug)
	if skel == null:
		return
	var bone_count: int = skel.get_bone_count()
	ok(
		bone_count <= MAX_BONES,
		"%s: bone count %d <= %d" % [slug, bone_count, MAX_BONES]
	)
	var bone_set: Dictionary = {}
	for i in range(bone_count):
		bone_set[skel.get_bone_name(i)] = true
	var missing_bones: PackedStringArray = PackedStringArray()
	for req_bone: String in CONTRACT_BONES:
		if not bone_set.has(req_bone):
			missing_bones.append(req_bone)
	ok(
		missing_bones.is_empty(),
		"%s: missing contract bones: %s" % [slug, ", ".join(missing_bones)]
	)


func _check_glb_clips(slug: String, anim_player: AnimationPlayer) -> void:
	ok(anim_player != null, "%s: has an AnimationPlayer" % slug)
	if anim_player == null:
		return
	var found_clips: Dictionary = {}
	for raw: String in anim_player.get_animation_list():
		found_clips[_clip_tail(raw)] = true
	var missing_clips: PackedStringArray = PackedStringArray()
	for req_clip: String in CONTRACT_CLIPS:
		if not found_clips.has(req_clip):
			missing_clips.append(req_clip)
	ok(
		missing_clips.is_empty(),
		"%s: missing contract clips: %s" % [slug, ", ".join(missing_clips)]
	)


func _check_glb_meshes(slug: String, meshes: Array[MeshInstance3D]) -> int:
	ok(not meshes.is_empty(), "%s: has at least one MeshInstance3D" % slug)
	var total_tris: int = 0
	var bad_slots: PackedStringArray = PackedStringArray()
	var missing_mats: PackedStringArray = PackedStringArray()
	for mi: MeshInstance3D in meshes:
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for si in range(mesh.get_surface_count()):
			total_tris += _count_surface_tris(mesh, si)
			var mat: Material = mi.get_active_material(si)
			if mat == null:
				mat = mesh.surface_get_material(si)
			if mat == null:
				missing_mats.append("%s[%d]" % [String(mi.name), si])
				continue
			var slot_name: String = mat.resource_name.strip_edges()
			if not (slot_name in CONTRACT_SLOTS):
				bad_slots.append("%s[%d]=%s" % [String(mi.name), si, slot_name])
	ok(
		total_tris > 0 and total_tris <= MAX_TRIS,
		"%s: triangles %d within 1..%d" % [slug, total_tris, MAX_TRIS]
	)
	ok(
		missing_mats.is_empty(),
		"%s: surfaces without material: %s" % [slug, ", ".join(missing_mats)]
	)
	ok(
		bad_slots.is_empty(),
		"%s: non-contract material slots: %s" % [slug, ", ".join(bad_slots)]
	)
	return total_tris


func test_legend_glbs_rig_clips_budget_and_slots() -> void:
	for key_v in LEGENDS:
		var slug: String = str(LEGENDS[key_v])
		var path: String = MODEL_DIR + slug + ".glb"
		ok(ResourceLoader.exists(path), "%s: glb exists at %s" % [slug, path])
		var packed: Resource = load(path)
		ok(packed is PackedScene, "%s: glb loads as PackedScene" % slug)
		if not (packed is PackedScene):
			continue
		var inst: Node = (packed as PackedScene).instantiate()
		ok(inst != null, "%s: glb instantiates" % slug)
		if inst == null:
			continue
		var skel: Skeleton3D = _find_first_of_type(inst, "Skeleton3D") as Skeleton3D
		var anim_player: AnimationPlayer = (
			_find_first_of_type(inst, "AnimationPlayer") as AnimationPlayer
		)
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(inst, meshes)
		_check_glb_skeleton(slug, skel)
		_check_glb_clips(slug, anim_player)
		var tris: int = _check_glb_meshes(slug, meshes)
		var bones: int = skel.get_bone_count() if skel != null else 0
		info("%s: %d bones, %d tris, %d meshes" % [slug, bones, tris, meshes.size()])
		inst.free()


func test_factory_and_model_lookup() -> void:
	for key_v in LEGENDS:
		var key: String = str(key_v)
		var slug: String = str(LEGENDS[key])
		var demo: Dictionary = GameData.make_supreme_demo(key)
		eq(
			Legend3D.model_path(demo), MODEL_DIR + slug + ".glb",
			"%s: model_path points to bespoke glb" % key
		)
		var spawned: Tubby3D = Legend3D.spawn(demo)
		ok(spawned is Legend3D, "%s: spawn returns Legend3D" % key)
		add_child(spawned)
		spawned.setup(demo, 1.0, 1.0)
		ok(
			(spawned as Legend3D).is_premium(),
			"%s: Legend3D reports is_premium() == true" % key
		)
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(spawned, meshes)
		var missing: PackedStringArray = PackedStringArray()
		for mi: MeshInstance3D in meshes:
			if mi.mesh == null:
				continue
			for si in range(mi.mesh.get_surface_count()):
				if mi.get_active_material(si) == null:
					missing.append("%s[%d]" % [String(mi.name), si])
		ok(
			missing.is_empty(),
			"%s: instantiated Legend3D surfaces without material: %s" % [key, ", ".join(missing)]
		)
		remove_child(spawned)
		spawned.free()

	for f_idx in [0, 3, 7, 9]:
		var ord_p: Dictionary = founder(f_idx)
		eq(Legend3D.model_path(ord_p), "", "founder %d has empty model_path" % f_idx)
		var ord_node: Tubby3D = Legend3D.spawn(ord_p)
		ok(
			ord_node is Tubby3D and not (ord_node is Legend3D),
			"founder %d spawns plain Tubby3D" % f_idx
		)
		ord_node.free()

	for w_idx in range(5):
		var wild: Dictionary = GameData.make_wild(15 + w_idx, w_idx % 4)
		eq(Legend3D.model_path(wild), "", "wild %d has empty model_path" % w_idx)
		var wild_node: Tubby3D = Legend3D.spawn(wild)
		ok(
			wild_node is Tubby3D and not (wild_node is Legend3D),
			"wild %d spawns plain Tubby3D" % w_idx
		)
		wild_node.free()


func _spawn_all_legends() -> Dictionary:
	var out: Dictionary = {}
	var idx: int = 0
	for key_v in LEGENDS:
		var key: String = str(key_v)
		var demo: Dictionary = GameData.make_supreme_demo(key)
		var leg: Legend3D = Legend3D.spawn(demo) as Legend3D
		add_child(leg)
		leg.position = Vector3(float(idx) * 2.5, 0.0, 0.0)
		leg.setup(demo, 1.0, 1.0)
		out[key] = leg
		idx += 1
	return out


func _free_legends(legs: Dictionary) -> void:
	for key_v in legs:
		var leg: Node = legs[key_v]
		if is_instance_valid(leg):
			if leg.get_parent() != null:
				leg.get_parent().remove_child(leg)
			leg.free()


func test_every_clip_plays_and_returns_to_idle() -> void:
	var legs: Dictionary = _spawn_all_legends()
	var players: Dictionary = {}
	for key_v in legs:
		var key: String = str(key_v)
		var leg: Legend3D = legs[key]
		var ap: AnimationPlayer = _find_first_of_type(leg, "AnimationPlayer") as AnimationPlayer
		ok(ap != null, "%s: runtime AnimationPlayer found" % key)
		players[key] = ap
		for clip: String in CONTRACT_CLIPS:
			ok(leg.clip_length(clip) > 0.0, "%s: clip_length(%s) > 0" % [key, clip])

	await get_tree().process_frame
	for key_v in players:
		var ap: AnimationPlayer = players[key_v]
		if ap != null:
			eq(
				_clip_tail(ap.current_animation), "idle",
				"%s: starts in idle clip" % str(key_v)
			)

	var play_spd: float = 8.0
	for clip: String in ONE_SHOT_CLIPS:
		var max_dur: float = 0.0
		for key_v in legs:
			var key: String = str(key_v)
			var leg: Legend3D = legs[key]
			var d: float = leg.play_clip(clip, 0.03, play_spd)
			ok(d > 0.0, "%s: play_clip(%s) returns positive duration" % [key, clip])
			max_dur = maxf(max_dur, d)
			var ap: AnimationPlayer = players[key]
			if ap != null:
				eq(
					_clip_tail(ap.current_animation), clip,
					"%s: play_clip(%s) activates clip" % [key, clip]
				)
		var t0: int = Time.get_ticks_msec()
		var wait_ms: int = int((max_dur + 0.30) * 1000.0)
		while Time.get_ticks_msec() - t0 < wait_ms:
			await get_tree().process_frame
		for key_v in players:
			var ap: AnimationPlayer = players[key_v]
			if ap != null:
				eq(
					_clip_tail(ap.current_animation), "idle",
					"%s: %s returns to idle" % [str(key_v), clip]
				)

	# KO holds at end, then idle restores normal looping.
	var ko_dur: float = 0.0
	for key_v in legs:
		var key: String = str(key_v)
		var leg: Legend3D = legs[key]
		ko_dur = maxf(ko_dur, leg.play_clip("ko", 0.03, play_spd))
		var ap: AnimationPlayer = players[key]
		if ap != null:
			eq(_clip_tail(ap.current_animation), "ko", "%s: ko clip activates" % key)
	await get_tree().create_timer(ko_dur + 0.15).timeout
	for key_v in legs:
		var key: String = str(key_v)
		var leg: Legend3D = legs[key]
		leg.play_clip("idle", 0.03, 1.0)
		var ap: AnimationPlayer = players[key]
		if ap != null:
			eq(_clip_tail(ap.current_animation), "idle", "%s: idle restores after ko" % key)
	_free_legends(legs)


func _shader_mats(root: Node) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var seen: Dictionary = {}
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(si)
			if mat is ShaderMaterial:
				var id: int = mat.get_instance_id()
				if not seen.has(id):
					seen[id] = true
					out.append(mat as ShaderMaterial)
	return out


func test_glow_dissolve_tint_and_legend_api() -> void:
	var legs: Dictionary = _spawn_all_legends()
	await get_tree().process_frame

	for key_v in legs:
		var key: String = str(key_v)
		var leg: Legend3D = legs[key]
		var mats: Array[ShaderMaterial] = _shader_mats(leg)
		ok(not mats.is_empty(), "%s: has ShaderMaterials applied" % key)

		leg.set_glow(0.85)
		var glow_applied: bool = false
		for m: ShaderMaterial in mats:
			var v: Variant = m.get_shader_parameter("glow_boost")
			if v != null and float(v) > 0.7:
				glow_applied = true
				break
		ok(glow_applied, "%s: set_glow(0.85) raises glow_boost" % key)
		leg.set_glow(0.0)
		var glow_cleared: bool = true
		for m: ShaderMaterial in mats:
			var v: Variant = m.get_shader_parameter("glow_boost")
			if v != null and float(v) > 0.05:
				glow_cleared = false
				break
		ok(glow_cleared, "%s: set_glow(0.0) clears glow_boost" % key)

		var tint_col := Color("#38bdf8")
		leg.set_status_tint(tint_col, 0.75)
		var tint_applied: bool = false
		for m: ShaderMaterial in mats:
			var amt: Variant = m.get_shader_parameter("tint_amount")
			var col: Variant = m.get_shader_parameter("tint_color")
			if amt != null and float(amt) > 0.7 and col is Color:
				if (col as Color).is_equal_approx(tint_col):
					tint_applied = true
					break
		ok(tint_applied, "%s: set_status_tint applies tint_color and tint_amount" % key)
		leg.set_status_tint(Color.WHITE, 0.0)
		var tint_cleared: bool = true
		for m: ShaderMaterial in mats:
			var amt: Variant = m.get_shader_parameter("tint_amount")
			if amt != null and float(amt) > 0.05:
				tint_cleared = false
				break
		ok(tint_cleared, "%s: set_status_tint(..., 0.0) clears tint_amount" % key)

		leg.set_eye_glow(1.2)
		leg.set_eye_glow(0.0)
		leg.set_wind(1.5, Vector3.BACK)
		leg.set_wind(0.0)
		leg.look_at_point(leg.global_position + Vector3(1.0, 1.0, 2.0))
		leg.clear_look()
		ok(
			leg.anchor_position("head").y > leg.anchor_position("feet").y + 0.3,
			"%s: head anchor above feet" % key
		)
		ok(
			leg.bone_position("head").y > leg.bone_position("root").y + 0.2,
			"%s: head bone above root bone" % key
		)
		leg.play_dissolve(0.25)

	await get_tree().create_timer(0.45).timeout
	for key_v in legs:
		var key: String = str(key_v)
		var leg: Legend3D = legs[key]
		ok(not leg.is_visible_in_tree(), "%s: dissolved legend is hidden" % key)
		leg.reset_dissolve()
		ok(leg.is_visible_in_tree(), "%s: reset_dissolve shows legend again" % key)
		for m: ShaderMaterial in _shader_mats(leg):
			var dv: Variant = m.get_shader_parameter("dissolve")
			if dv != null:
				ok(float(dv) < 0.05, "%s: reset_dissolve clears dissolve uniform" % key)
				break
	_free_legends(legs)
