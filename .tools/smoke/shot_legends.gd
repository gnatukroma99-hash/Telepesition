extends "res://__smoke/smoke_base.gd"
## Stage 3D-3 art review for Legend3D (real renderer), saved to .tools/shots/legend3d_*.png:
## every legend in its own framed panel (3 x 2 grid of sub-viewports): front, 3/4, back, face
## close-ups (normal + eye glow / expressions), two sets of clip key poses with springs settled,
## shader effects (glow / tint / dissolve), the shader board and CreatureView cards.
## Runtime checks on the real models: off-tree re-setup, materials on every surface, springs on
## every chain type (hair/cape/wing/tail/ant/tent/band), accessories, all clips returning to idle,
## look-at, dissolve, glow and status tint on every material.

const LEGEND_KEYS: Array[String] = ["8_9_4", "0_8_4", "0_3_4", "2_6_4", "4_7_4"]
const POSES_A: Array[String] = ["ult_charge", "attack", "victory", "ult_release", "ko"]
const TIMES_A: Array[float] = [0.85, 0.40, 0.90, 0.50, 0.90]
const POSES_B: Array[String] = ["intro", "cast", "hit", "dash", "ult_charge"]
const TIMES_B: Array[float] = [0.55, 0.55, 0.12, 0.20, 1.40]
const DRIVEN_ASTRAL: Array[String] = [
	"hair_b_3", "hair_r_3", "cape_c_3", "wing_l_2", "tail_3", "ant_2", "tent_1_2", "tent_3r_3",
]
const DRIVEN_INFERNO: Array[String] = ["band_l_2", "band_r_2"]

var out_dir: String = ""
var world: Node3D = null
var ui_root: Control = null
var _cams: Array[Camera3D] = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	await frames(2)

	var demos: Array = []
	for key: String in LEGEND_KEYS:
		demos.append(GameData.make_supreme_demo(key))

	await _runtime_checks(demos)

	var legs: Array[Tubby3D] = _grid(demos, 0.0, "front")
	await wait(0.9)
	await shot("legend3d_front")
	_clear_grid()

	legs = _grid(demos, 32.0, "3/4, light wind")
	for t: Tubby3D in legs:
		if t is Legend3D:
			(t as Legend3D).set_wind(0.8)
	await wait(0.9)
	await shot("legend3d_3q")
	_clear_grid()

	legs = _grid(demos, 200.0, "back: capes, wings, tails")
	await wait(0.9)
	await shot("legend3d_back")
	_clear_grid()

	legs = _grid(demos, 0.0, "faces")
	await wait(0.6)
	_frame_faces(legs)
	for i in legs.size():
		legs[i].look_at_point(_cams[i].global_position)
	await wait(0.45)
	await shot("legend3d_faces")
	var exprs: Array[String] = ["normal", "hurt", "happy", "normal", "happy"]
	for i in legs.size():
		if legs[i] is Legend3D:
			(legs[i] as Legend3D).set_eye_glow(1.0)
		legs[i].set_expression(exprs[i], 10.0)
	await wait(0.35)
	await shot("legend3d_faces_glow")
	_clear_grid()

	legs = _grid(demos, 18.0, "poses: ult_charge, attack, victory, ult_release, ko")
	await wait(0.5)
	_pose(legs, POSES_A, TIMES_A)
	await wait(0.25)
	await shot("legend3d_poses")
	_clear_grid()

	legs = _grid(demos, 18.0, "poses: intro, cast, hit, dash, ult_charge")
	await wait(0.5)
	_pose(legs, POSES_B, TIMES_B)
	await wait(0.25)
	await shot("legend3d_poses2")
	_clear_grid()

	legs = _grid(demos, 14.0, "glow, burn tint, freeze tint, dissolve, eye glow + wind")
	await wait(0.5)
	legs[0].set_glow(0.95)
	legs[1].set_status_tint(Color("#ff5522"), 0.55)
	legs[2].set_status_tint(Color("#44ddff"), 0.55)
	legs[3].play_dissolve(1.0)
	if legs[4] is Legend3D:
		(legs[4] as Legend3D).set_eye_glow(1.0)
		(legs[4] as Legend3D).set_wind(2.8)
	await wait(0.45)
	await shot("legend3d_effects")
	_clear_grid()

	_make_world(Vector3(0.0, 1.05, 5.4), Vector3(0.0, 0.92, 0.0), 30.0)
	var face_mats: Array[ShaderMaterial] = _build_shader_board()
	await wait(0.45)
	await shot("legend3d_shaders")
	for fm: ShaderMaterial in face_mats:
		fm.set_shader_parameter("eye_glow", 1.0)
	await wait(0.35)
	await shot("legend3d_shaders_glow")
	await _clear_world()

	_views(demos)
	await wait(0.9)
	await shot("legend3d_views")
	ui_root.queue_free()
	ui_root = null
	await frames(2)

	_verify_springs_and_quality()
	finish()


## One sub-viewport per legend (3 columns); the sixth cell names the shot.
func _grid(demos: Array, yaw_deg: float, title: String) -> Array[Tubby3D]:
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(ui_root)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#0e0820")
	ui_root.add_child(bg)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	ui_root.add_child(grid)
	_cams.clear()
	var out: Array[Tubby3D] = []
	for i in demos.size():
		var cont := SubViewportContainer.new()
		cont.stretch = true
		cont.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cont.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(cont)
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		cont.add_child(vp)
		var cam: Camera3D = _cell_world(vp)
		_cams.append(cam)
		var t: Tubby3D = Legend3D.spawn(demos[i])
		vp.add_child(t)
		t.setup(demos[i], 1.0, 1.0)
		t.rotation_degrees.y = yaw_deg
		out.append(t)
		var tgt := Vector3(0.0, 0.88, 0.0)
		cam.look_at_from_position(tgt + Vector3(0.0, 0.42, 5.4), tgt)
	var lbl := Label.new()
	lbl.text = "Legend3D\n" + title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 22)
	grid.add_child(lbl)
	return out


func _cell_world(vp: SubViewport) -> Camera3D:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#231541")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#948bc4")
	env.environment.ambient_light_energy = 0.72
	env.environment.glow_enabled = true
	env.environment.glow_intensity = 0.42
	env.environment.glow_bloom = 0.12
	env.environment.glow_hdr_threshold = 0.95
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff6e8")
	sun.light_energy = 1.2
	sun.rotation_degrees = Vector3(-38.0, 28.0, 0.0)
	sun.shadow_enabled = true
	vp.add_child(sun)
	var rim_l := DirectionalLight3D.new()
	rim_l.light_color = Color("#99ccff")
	rim_l.light_energy = 0.35
	rim_l.rotation_degrees = Vector3(-18.0, -145.0, 0.0)
	vp.add_child(rim_l)
	var disk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.5
	cyl.bottom_radius = 1.5
	cyl.height = 0.02
	cyl.radial_segments = 48
	disk.mesh = cyl
	disk.position = Vector3(0.0, -0.01, 0.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("#3a2768")
	fmat.roughness = 0.9
	disk.material_override = fmat
	vp.add_child(disk)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.make_current()
	return cam


func _frame_faces(legs: Array[Tubby3D]) -> void:
	for i in legs.size():
		var head: Vector3 = legs[i].anchor_position("head")
		if legs[i] is Legend3D:
			head = (legs[i] as Legend3D).bone_position("head") + Vector3(0.0, 0.13, 0.0)
		_cams[i].look_at_from_position(head + Vector3(0.0, 0.05, 1.75), head)


## Plays each legend's clip from the start and steps it to a key pose with the springs following.
func _pose(legs: Array[Tubby3D], clips: Array[String], times: Array[float]) -> void:
	for i in legs.size():
		if not (legs[i] is Legend3D and (legs[i] as Legend3D).is_premium()):
			continue
		var leg: Legend3D = legs[i] as Legend3D
		leg.play_clip(clips[i], 0.0, 1.0)
		if clips[i].begins_with("ult"):
			leg.set_wind(2.2)
			leg.set_eye_glow(0.9)
		for _s in int(times[i] / 0.025):
			leg._process(0.025)
		leg.set_idle_paused(true)


func _clear_grid() -> void:
	if ui_root != null and is_instance_valid(ui_root):
		ui_root.queue_free()
	ui_root = null
	_cams.clear()


func _views(demos: Array) -> void:
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(ui_root)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#160b2e")
	ui_root.add_child(bg)
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 10)
	ui_root.add_child(vbox)
	var top := HBoxContainer.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 10)
	vbox.add_child(top)
	for demo in demos:
		var cv := CreatureView.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.show_creature(demo, 1.0)
		top.add_child(cv)
	# Real card sizes of Супердом / Лаборатория / Высш. леги (main.gd).
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 24)
	vbox.add_child(bottom)
	var sizes: Array[Vector2] = [Vector2(260, 260), Vector2(220, 220), Vector2(200, 210)]
	for i in sizes.size():
		var cv := CreatureView.new()
		cv.custom_minimum_size = sizes[i]
		bottom.add_child(cv)
		cv.show_creature(demos[i * 2], -1.0 if i == 2 else 1.0)


func _runtime_checks(demos: Array) -> void:
	var w := Node3D.new()
	get_tree().root.add_child(w)
	var legs: Array[Legend3D] = []
	for d in demos:
		var t: Tubby3D = Legend3D.spawn(d)
		var leg: Legend3D = t as Legend3D
		check(leg != null, "Legend3D.spawn gives Legend3D for %s" % str(d.get("name", "?")))
		if leg == null:
			t.free()
			continue
		# CreatureView-like: set up twice off-tree, then enter the tree.
		var holder := Node3D.new()
		holder.add_child(leg)
		leg.setup(d, 1.0, 1.0)
		leg.setup(d, 1.0, 1.0)
		w.add_child(holder)
		legs.append(leg)
	await frames(3)
	for leg: Legend3D in legs:
		var label: String = leg._slug
		check(leg.is_premium(), "%s is premium (%s)" % [label, Legend3D.model_path(leg.data)])
		check(_materials_ok(leg), "%s: every surface has a legend material" % label)
		check(leg._springs != null and leg._springs.bone_count() >= 20, (
			"%s: %d spring bones" % [label, leg._springs.bone_count() if leg._springs else 0]
		))
	if legs.size() >= 2:
		await _check_springs_and_accessories(legs)
		await _check_clips_look_and_fx(legs)
	w.queue_free()
	await frames(2)


func _check_springs_and_accessories(legs: Array[Legend3D]) -> void:
	var astral: Legend3D = legs[0]
	var inferno: Legend3D = legs[1]
	astral.set_wind(1.5)
	inferno.set_wind(1.5)
	var b_a: Array[Quaternion] = _bone_rots(astral, DRIVEN_ASTRAL)
	var b_i: Array[Quaternion] = _bone_rots(inferno, DRIVEN_INFERNO)
	var acc_before: Array[Array] = []
	for leg: Legend3D in legs:
		var arr: Array[Transform3D] = []
		for n: Node3D in leg._acc_nodes:
			arr.append(n.transform)
		acc_before.append(arr)
	await wait(0.35)
	var a_a: Array[Quaternion] = _bone_rots(astral, DRIVEN_ASTRAL)
	for i in DRIVEN_ASTRAL.size():
		var moved: float = b_a[i].angle_to(a_a[i])
		check(moved > 0.002, "astral spring %s moves (%.4f rad)" % [DRIVEN_ASTRAL[i], moved])
	var a_i: Array[Quaternion] = _bone_rots(inferno, DRIVEN_INFERNO)
	for i in DRIVEN_INFERNO.size():
		if inferno._skeleton.find_bone(DRIVEN_INFERNO[i]) >= 0:
			var moved: float = b_i[i].angle_to(a_i[i])
			check(moved > 0.002, "inferno spring %s moves (%.4f rad)" % [DRIVEN_INFERNO[i], moved])
	for li in legs.size():
		var leg: Legend3D = legs[li]
		for ai in leg._acc_nodes.size():
			var prev_xf: Transform3D = acc_before[li][ai]
			var moved_acc: bool = not leg._acc_nodes[ai].transform.is_equal_approx(prev_xf)
			check(moved_acc, "%s accessory %s animates" % [leg._slug, leg._acc_nodes[ai].name])


func _check_clips_look_and_fx(legs: Array[Legend3D]) -> void:
	var astral: Legend3D = legs[0]
	for clip: String in Legend3D.CLIPS:
		if clip == "idle" or clip == "ko":
			continue
		var dur: float = astral.play_clip(clip, 0.12)
		check(dur > 0.1 and astral._anim_player.current_animation == clip, "clip %s plays" % clip)
		var steps: int = int(ceil((dur + 0.15) / 0.05))
		for _s in steps:
			astral._process(0.05)
		check(astral._anim_player.current_animation == "idle", "clip %s returns to idle" % clip)
	astral.play_clip("ko", 0.1)
	for _s in 30:
		astral._process(0.05)
	check(astral._anim_player.current_animation == "ko", "ko clip holds at end")
	astral.play_clip("idle", 0.0)

	astral.look_at_point(astral.global_position + Vector3(2.0, 1.2, 1.0))
	await wait(0.4)
	check(astral._head_look_cur.x > 0.12, "head turns to the look-at point")

	for leg: Legend3D in legs:
		leg.set_glow(0.8)
		leg.set_status_tint(Color("#ff5522"), 0.5)
		check(_all_param_near(leg, "glow_boost", 0.8), "%s glow on every material" % leg._slug)
		check(_all_param_near(leg, "tint_amount", 0.5), "%s tint on every material" % leg._slug)
		leg.set_glow(0.0)
		leg.set_status_tint(Color.WHITE, 0.0)
		leg.play_dissolve(0.18)
	await wait(0.35)
	for leg: Legend3D in legs:
		check(not leg.visible and _all_dissolved(leg), "%s dissolves fully" % leg._slug)
		leg.reset_dissolve()


func _bone_rots(leg: Legend3D, names: Array[String]) -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	for bn: String in names:
		var bi: int = leg._skeleton.find_bone(bn)
		out.append(leg._skeleton.get_bone_pose_rotation(bi) if bi >= 0 else Quaternion())
	return out


func _meshes(leg: Legend3D) -> Array[Node]:
	return leg._kit_root.find_children("*", "MeshInstance3D", true, false)


func _materials_ok(leg: Legend3D) -> bool:
	for n: Node in _meshes(leg):
		var mi: MeshInstance3D = n as MeshInstance3D
		for si in mi.mesh.get_surface_count():
			var m: Material = mi.get_surface_override_material(si)
			if not (m is ShaderMaterial) or not leg._mats.has(m):
				return false
	return true


func _all_param_near(leg: Legend3D, pname: String, want: float) -> bool:
	for n: Node in _meshes(leg):
		var mi: MeshInstance3D = n as MeshInstance3D
		for si in mi.mesh.get_surface_count():
			var m: ShaderMaterial = mi.get_surface_override_material(si) as ShaderMaterial
			if m == null or absf(float(m.get_shader_parameter(pname)) - want) > 0.05:
				return false
	return true


func _all_dissolved(leg: Legend3D) -> bool:
	for n: Node in _meshes(leg):
		var mi: MeshInstance3D = n as MeshInstance3D
		for si in mi.mesh.get_surface_count():
			var m: ShaderMaterial = mi.get_surface_override_material(si) as ShaderMaterial
			while m != null:
				if float(m.get_shader_parameter("dissolve")) < 0.99:
					return false
				m = m.next_pass as ShaderMaterial
	return true


func _make_world(cam_pos: Vector3, look: Vector3, fov: float) -> void:
	world = Node3D.new()
	get_tree().root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#1d1038")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#948bc4")
	env.environment.ambient_light_energy = 0.72
	env.environment.glow_enabled = true
	env.environment.glow_intensity = 0.48
	env.environment.glow_bloom = 0.16
	env.environment.glow_hdr_threshold = 0.92
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff6e8")
	sun.light_energy = 1.25
	sun.rotation_degrees = Vector3(-38.0, 28.0, 0.0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = fov
	world.add_child(cam)
	cam.look_at_from_position(cam_pos, look)
	cam.make_current()


func _build_shader_board() -> Array[ShaderMaterial]:
	var face_mats: Array[ShaderMaterial] = []
	var sh_face: Shader = load("res://shaders/tubby_face.gdshader") as Shader
	var sh_hair: Shader = load("res://shaders/hair_toon.gdshader") as Shader
	var sh_toon: Shader = load("res://shaders/toon.gdshader") as Shader
	var sh_out: Shader = load("res://shaders/outline.gdshader") as Shader
	var vcol_sphere: ArrayMesh = _make_vcol_sphere(0.32, 24, 16)
	var face_quad := QuadMesh.new()
	face_quad.size = Vector2(0.68, 0.68)

	var spacing: float = 0.92
	var x0: float = -spacing * 2.0
	for i in LEGEND_KEYS.size():
		var key: String = LEGEND_KEYS[i]
		var slug: String = str(Legend3D.SLUGS[key])
		var pal: Dictionary = LegendLook.PALETTES[slug]
		var x: float = x0 + spacing * float(i)
		var out_mat := ShaderMaterial.new()
		out_mat.shader = sh_out
		out_mat.set_shader_parameter("outline_color", Color(str(pal["outline"])))
		out_mat.set_shader_parameter("outline_width", 0.008)
		out_mat.set_shader_parameter("distance_scale", 0.5)

		var fmat := ShaderMaterial.new()
		fmat.shader = sh_face
		fmat.set_shader_parameter("skin_color", Color(str(pal["skin"])))
		fmat.set_shader_parameter("eye_color", Color(str(pal["eye"])))
		fmat.set_shader_parameter("outline_color", Color(str(pal["outline"])))
		fmat.set_shader_parameter("starry", 1.0)
		fmat.set_shader_parameter("lashes", float(pal["lashes"]))
		fmat.set_shader_parameter("star_pupil", float(pal["star_pupil"]))
		fmat.set_shader_parameter("black_sclera", float(pal["black_sclera"]))
		fmat.set_shader_parameter("fangs", float(pal["fangs"]))
		fmat.set_shader_parameter("third_eye", float(pal["third_eye"]))
		face_mats.append(fmat)
		var fmi := MeshInstance3D.new()
		fmi.mesh = face_quad
		fmi.material_override = fmat
		fmi.position = Vector3(x, 1.50, 0.0)
		world.add_child(fmi)

		var hmat := ShaderMaterial.new()
		hmat.shader = sh_hair
		hmat.set_shader_parameter("albedo_color", Color(str(pal["hair"])))
		hmat.set_shader_parameter("secondary_color", Color(str(pal["hair2"])))
		hmat.set_shader_parameter("shadow_tint", Color(str(pal["shadow_tint"])))
		hmat.set_shader_parameter("ring_color", Color(str(pal["ring"])))
		hmat.set_shader_parameter("ring_strength", 0.88)
		hmat.set_shader_parameter("use_vcol_mask", 1.0)
		hmat.set_shader_parameter("vcol_secondary_strength", 0.95)
		hmat.set_shader_parameter("vcol_sparkle_strength", 0.85)
		hmat.set_shader_parameter("sparkle_color", Color(str(pal["sparkle"])))
		hmat.set_shader_parameter("vcol_crevice_strength", 0.55)
		hmat.next_pass = out_mat
		var hmi := MeshInstance3D.new()
		hmi.mesh = vcol_sphere
		hmi.material_override = hmat
		hmi.position = Vector3(x, 0.88, 0.0)
		world.add_child(hmi)

		var tmat := ShaderMaterial.new()
		tmat.shader = sh_toon
		tmat.set_shader_parameter("albedo_color", Color(str(pal["wing"])))
		tmat.set_shader_parameter("secondary_color", Color(str(pal["wing2"])))
		tmat.set_shader_parameter("shadow_tint", Color(str(pal["shadow_tint"])))
		tmat.set_shader_parameter("use_vcol_mask", 1.0)
		tmat.set_shader_parameter("vcol_secondary_strength", 0.95)
		tmat.set_shader_parameter("vcol_sparkle_strength", 1.25)
		tmat.set_shader_parameter("sparkle_color", Color(str(pal["sparkle"])))
		tmat.set_shader_parameter("vcol_crevice_strength", 0.60)
		tmat.set_shader_parameter("spec_strength", 0.85)
		tmat.set_shader_parameter("emission_strength", float(pal["wing_emit"]))
		tmat.next_pass = out_mat
		var tmi := MeshInstance3D.new()
		tmi.mesh = vcol_sphere
		tmi.material_override = tmat
		tmi.position = Vector3(x, 0.34, 0.0)
		world.add_child(tmi)
	return face_mats


func _make_vcol_sphere(radius: float, segs: int, rings: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings:
		var v0: float = float(r) / float(rings)
		var v1: float = float(r + 1) / float(rings)
		var phi0: float = v0 * PI
		var phi1: float = v1 * PI
		for s in segs:
			var u0: float = float(s) / float(segs)
			var u1: float = float(s + 1) / float(segs)
			var th0: float = u0 * TAU
			var th1: float = u1 * TAU
			var p00: Vector3 = _sph_pt(radius, phi0, th0)
			var p10: Vector3 = _sph_pt(radius, phi1, th0)
			var p11: Vector3 = _sph_pt(radius, phi1, th1)
			var p01: Vector3 = _sph_pt(radius, phi0, th1)
			_emit_vcol_tri(st, p00, p10, p11, radius)
			_emit_vcol_tri(st, p00, p11, p01, radius)
	return st.commit()


func _sph_pt(rad: float, phi: float, th: float) -> Vector3:
	return Vector3(rad * sin(phi) * cos(th), rad * cos(phi), rad * sin(phi) * sin(th))


func _emit_vcol_tri(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, rad: float
) -> void:
	for pt: Vector3 in [a, b, c]:
		var n: Vector3 = pt.normalized()
		var r_mask: float = clampf((rad - pt.y) / (2.0 * rad), 0.0, 1.0)
		var spk: float = (
			1.0 if sin(pt.x * 55.0) * sin(pt.y * 55.0) * cos(pt.z * 55.0) > 0.72 else 0.0
		)
		var crev: float = clampf(1.0 - absf(n.y) * 5.0, 0.0, 1.0) * 0.45
		st.set_normal(n)
		st.set_color(Color(r_mask, spk, crev, 1.0))
		st.add_vertex(pt)


func _verify_springs_and_quality() -> void:
	var skel := Skeleton3D.new()
	get_tree().root.add_child(skel)
	var names: Array[String] = [
		"root", "chest", "head",
		"hair_b_1", "hair_b_2", "cape_c_1", "cape_c_2",
		"wing_l_1", "tail_1", "ant_1", "tent_1_1", "tent_1_2",
	]
	var parents: Array[int] = [-1, 0, 1, 2, 3, 1, 5, 1, 0, 2, 1, 10]
	for i in names.size():
		skel.add_bone(names[i])
		if parents[i] >= 0:
			skel.set_bone_parent(i, parents[i])
		skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.18, 0.0)))
	var sp := LegendSprings.new()
	sp.setup(skel)
	check(sp.bone_count() == 9, "procedural springs found 9 bones")
	for q_lvl in [0, 1, 2]:
		sp.restore_rest_poses()
		sp.step(0.016, Vector3(0.0, 0.0, -5.0), Vector3(1.0, 0.0, 0.0), 0.5, q_lvl)
	check(skel.get_bone_pose_rotation(3).is_normalized(), "spring rotation stays normalized")
	skel.queue_free()

	var saved_q: String = Settings.quality
	var cv := CreatureView.new()
	get_tree().root.add_child(cv)
	for q: String in ["low", "medium", "high", "ultra"]:
		Settings.set_quality(q)
		check(cv._viewport.msaa_3d == GraphicsQuality.msaa(), "CreatureView MSAA live (%s)" % q)
		check(
			absf(cv._viewport.scaling_3d_scale - GraphicsQuality.scale_3d()) < 0.001,
			"CreatureView 3D scale live (%s)" % q
		)
	Settings.set_quality(saved_q)
	cv.queue_free()


func _clear_world() -> void:
	if world != null and is_instance_valid(world):
		world.queue_free()
	world = null
	await frames(2)


func shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if out_dir != "":
		img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
