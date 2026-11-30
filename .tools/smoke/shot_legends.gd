extends "res://__smoke/smoke_base.gd"
## Stage 3D-3 art review for Legend3D (real renderer):
## Captures front lineup, 3/4 view, face close-ups (normal + eye glow), clip key poses
## with wind & springs settled, shader effects (glow/tint/dissolve), and CreatureView framing.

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

	# 1. Front lineup (springs settled)
	_make_world(Vector3(0.0, 1.15, 5.6), Vector3(0.0, 0.72, 0.0), 30.0)
	var row_f: Array[Tubby3D] = _spawn_row(demos, 1.38, 0.0)
	await wait(0.9)
	await shot("legend3d_front")
	await _clear_world()

	# 2. 3/4 hero lineup (angle showcases wings, capes, hair angel-ring and outlines)
	_make_world(Vector3(0.0, 1.25, 5.7), Vector3(0.0, 0.74, 0.0), 30.0)
	var row_3q: Array[Tubby3D] = _spawn_row(demos, 1.42, 34.0)
	for i in row_3q.size():
		if row_3q[i] is Legend3D:
			(row_3q[i] as Legend3D).set_wind(0.8)
	await wait(0.9)
	await shot("legend3d_3q")
	await _clear_world()

	# 3. Face close-ups (lashes, star pupils, black sclera, fangs, third eye)
	var has_prem: bool = Legend3D.model_path(demos[0]) != ""
	var face_y: float = 0.98 if has_prem else 0.68
	_make_world(Vector3(0.0, face_y + 0.06, 2.85), Vector3(0.0, face_y, 0.0), 26.0)
	var row_face: Array[Tubby3D] = _spawn_row(demos, 0.74, 0.0)
	for t: Tubby3D in row_face:
		t.look_at_point(Vector3(0.0, face_y + 0.05, 3.0))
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
	_make_world(Vector3(0.0, 1.22, 5.9), Vector3(0.0, 0.72, 0.0), 31.0)
	var row_pose: Array[Tubby3D] = _spawn_row(demos, 1.44, 18.0)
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
			# Step manually to reach each clip's dramatic peak pose with springs following.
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

	# 6. Shader effects (glow, status tint, dissolve) + hair_toon / toon mask preview
	_make_world(Vector3(0.0, 1.12, 5.4), Vector3(0.0, 0.70, 0.0), 30.0)
	var row_fx: Array[Tubby3D] = _spawn_row(demos, 1.36, 12.0)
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

	# 7. CreatureView framing check (5 compact + showcase cards)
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
	plane.size = Vector2(18.0, 10.0)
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
