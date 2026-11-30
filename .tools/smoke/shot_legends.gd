extends "res://__smoke/smoke_base.gd"
## Stage 3D-3 art review for Legend3D (real renderer):
## Captures front lineup, 3/4 view, face close-ups (normal + eye glow), clip key poses
## with wind & springs settled, shader effects (glow/tint/dissolve), CreatureView framing,
## and a direct shader showcase of all 5 legend faces + hair_toon angel-ring + Col masks.

const LEGEND_KEYS: Array[String] = ["8_9_4", "0_8_4", "0_3_4", "2_6_4", "4_7_4"]

var out_dir: String = ""
var world: Node3D = null


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	await frames(2)

	var demos: Array = []
	for key: String in LEGEND_KEYS:
		demos.append(GameData.make_supreme_demo(key))

	var has_prem: bool = Legend3D.model_path(demos[0]) != ""

	# 1. Front lineup (all 5 legends framed cleanly, springs settled)
	_make_world(Vector3(0.0, 1.30, 8.2), Vector3(0.0, 0.72, 0.0), 30.0)
	_spawn_row(demos, 1.48, 0.0)
	await wait(0.9)
	await shot("legend3d_front")
	await _clear_world()

	# 2. 3/4 hero lineup (angle showcases wings, capes, hair angel-ring and outlines)
	_make_world(Vector3(0.0, 1.35, 8.4), Vector3(0.0, 0.74, 0.0), 30.0)
	var row_3q: Array[Tubby3D] = _spawn_row(demos, 1.50, 34.0)
	for i in row_3q.size():
		if row_3q[i] is Legend3D:
			(row_3q[i] as Legend3D).set_wind(0.9)
	await wait(0.9)
	await shot("legend3d_3q")
	await _clear_world()

	# 3. Face close-ups (lashes, star pupils, black sclera, fangs, third eye)
	var face_y: float = 0.98 if has_prem else 0.68
	_make_world(Vector3(0.0, face_y + 0.06, 4.6), Vector3(0.0, face_y, 0.0), 26.0)
	var row_face: Array[Tubby3D] = _spawn_row(demos, 0.90, 0.0)
	for t: Tubby3D in row_face:
		t.look_at_point(Vector3(0.0, face_y + 0.05, 4.0))
	await wait(0.6)
	await shot("legend3d_faces")

	# 4. Face close-ups with eye glow + expressions
	for i in row_face.size():
		if row_face[i] is Legend3D:
			(row_face[i] as Legend3D).set_eye_glow(1.0)
		if i == 2:
			row_face[i].set_expression("happy", 10.0)
		elif i == 3:
			row_face[i].set_expression("hurt", 10.0)
	await wait(0.45)
	await shot("legend3d_faces_glow")
	await _clear_world()

	# 5. Clip key poses with wind and settled springs
	_make_world(Vector3(0.0, 1.35, 8.6), Vector3(0.0, 0.74, 0.0), 31.0)
	var row_pose: Array[Tubby3D] = _spawn_row(demos, 1.52, 18.0)
	var pose_clips: Array[String] = ["ult_charge", "attack", "victory", "ult_release", "ko"]
	var pose_times: Array[float] = [0.85, 0.45, 0.90, 0.60, 0.85]
	for i in row_pose.size():
		var t: Tubby3D = row_pose[i]
		if t is Legend3D and (t as Legend3D).is_premium():
			var leg: Legend3D = t as Legend3D
			leg.play_clip(pose_clips[i], 0.0, 1.0)
			if pose_clips[i] == "ult_charge" or pose_clips[i] == "ult_release":
				leg.set_wind(2.4)
				leg.set_eye_glow(0.95)
			var steps: int = int(pose_times[i] / 0.025)
			for _s in steps:
				leg._process(0.025)
			leg.set_idle_paused(true)
		else:
			if i == 1:
				t.play_attack()
			elif i == 2:
				t.play_happy()
			elif i == 4:
				t.play_ko()
	await wait(0.35)
	await shot("legend3d_poses")
	await _clear_world()

	# 6. Shader effects (glow, status tint, dissolve)
	_make_world(Vector3(0.0, 1.30, 8.2), Vector3(0.0, 0.72, 0.0), 30.0)
	var row_fx: Array[Tubby3D] = _spawn_row(demos, 1.48, 12.0)
	row_fx[0].set_glow(0.95)
	row_fx[1].set_status_tint(Color("#ff5522"), 0.55)
	row_fx[2].set_status_tint(Color("#44ddff"), 0.55)
	row_fx[3].play_dissolve(1.0)
	if row_fx[4] is Legend3D:
		(row_fx[4] as Legend3D).set_eye_glow(1.0)
		(row_fx[4] as Legend3D).set_wind(2.8)
	await wait(0.45)
	await shot("legend3d_effects")
	await _clear_world()

	# 7. Direct shader board: all 5 legend faces + hair_toon angel-ring + toon Col masks
	_make_world(Vector3(0.0, 1.05, 5.4), Vector3(0.0, 0.92, 0.0), 30.0)
	var face_mats: Array[ShaderMaterial] = _build_shader_board()
	await wait(0.5)
	await shot("legend3d_shaders")
	for fm: ShaderMaterial in face_mats:
		fm.set_shader_parameter("eye_glow", 1.0)
	await wait(0.35)
	await shot("legend3d_shaders_glow")
	await _clear_world()

	# 8. CreatureView framing check (5 showcase cards)
	var ui_root := Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#160b2e")
	ui_root.add_child(bg)
	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 12)
	ui_root.add_child(hbox)
	for demo in demos:
		var cv := CreatureView.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.size_flags_vertical = Control.SIZE_EXPAND_FILL
		hbox.add_child(cv)
		cv.show_creature(demo, 1.0)
	get_tree().root.add_child(ui_root)
	await wait(0.9)
	await shot("legend3d_views")
	ui_root.queue_free()
	await frames(2)

	# 9. Live spring solver & CreatureView GraphicsQuality smoke verification
	_verify_springs_and_quality()

	finish()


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

	var rim_l := DirectionalLight3D.new()
	rim_l.light_color = Color("#99ccff")
	rim_l.light_energy = 0.45
	rim_l.rotation_degrees = Vector3(-18.0, -145.0, 0.0)
	world.add_child(rim_l)

	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(22.0, 12.0)
	floor_mi.mesh = plane
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("#28184d")
	fmat.roughness = 0.85
	floor_mi.material_override = fmat
	world.add_child(floor_mi)

	var cam := Camera3D.new()
	cam.fov = fov
	world.add_child(cam)
	cam.look_at_from_position(cam_pos, look)
	cam.make_current()


func _spawn_row(list: Array, spacing: float, yaw_deg: float) -> Array[Tubby3D]:
	var out: Array[Tubby3D] = []
	var x0: float = -spacing * float(list.size() - 1) * 0.5
	for i in list.size():
		var t: Tubby3D = Legend3D.spawn(list[i])
		world.add_child(t)
		t.position = Vector3(x0 + spacing * float(i), 0.0, 0.0)
		t.setup(list[i], 1.0, 1.0)
		t.rotation_degrees.y = yaw_deg
		out.append(t)
	return out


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
		var pal: Dictionary = Legend3D.PALETTES[slug]
		var x: float = x0 + spacing * float(i)
		var out_mat := ShaderMaterial.new()
		out_mat.shader = sh_out
		out_mat.set_shader_parameter("outline_color", Color(str(pal["outline"])))
		out_mat.set_shader_parameter("outline_width", 0.008)
		out_mat.set_shader_parameter("distance_scale", 0.5)

		# Top row: legend face shader with all bespoke options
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

		# Middle row: hair_toon angel-ring + ombre + sparkle + outline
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

		# Bottom row: toon Col masks (wing gradient + star sparkle + crevice + specular)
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
		# R = bottom-to-top ombre, G = star sparkle spots, B = equatorial crevice band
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
	assert(sp.bone_count() == 9, "expected 9 spring bones")
	for q_lvl in [0, 1, 2]:
		sp.restore_rest_poses()
		sp.step(0.016, Vector3(0.0, 0.0, -5.0), Vector3(1.0, 0.0, 0.0), 0.5, q_lvl)
	var rot_after: Quaternion = skel.get_bone_pose_rotation(3)
	assert(rot_after.is_normalized(), "spring rotation stays normalized")
	skel.queue_free()

	# Verify CreatureView tracks Settings.changed("quality") live
	var saved_q: String = Settings.quality
	var cv := CreatureView.new()
	get_tree().root.add_child(cv)
	for q: String in ["low", "medium", "high", "ultra"]:
		Settings.set_quality(q)
		assert(cv._viewport.msaa_3d == GraphicsQuality.msaa(), "CreatureView MSAA live")
		assert(
			absf(cv._viewport.scaling_3d_scale - GraphicsQuality.scale_3d()) < 0.001,
			"CreatureView 3D scale live"
		)
	Settings.set_quality(saved_q)
	cv.queue_free()
	print("SMOKE pass: springs (", sp.bone_count(), " chains) + CreatureView live quality")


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
