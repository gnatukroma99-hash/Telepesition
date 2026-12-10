extends "res://__smoke/smoke_base.gd"
## 3D-1 art review (real renderer): lineups of founders, legends + hybrids, a face close-up with
## expressions, then the screens in 3D mode.

var out_dir: String = ""
var world: Node3D


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	await frames(2)
	_make_world(Vector3(0, 1.6, 7.2), Vector3(0, 0.55, 0))
	var founders: Array = []
	for f in GameData.FOUNDERS:
		founders.append(GameData.make_founder_instance(f))
	_row(founders.slice(0, 5), 1.05)
	_row(founders.slice(5, 10), -0.25)
	await wait(1.2)
	await shot("3d_founders")
	await _clear_world()
	_make_world(Vector3(0, 1.6, 7.2), Vector3(0, 0.55, 0))
	var legends: Array = []
	for key in GameData.SUPREME_LEGENDS:
		legends.append(GameData.make_supreme_demo(str(key)))
	_row(legends, 1.05)
	var hybrids: Array = []
	for i in 5:
		var h: Dictionary = GameData.make_wild(20 + i * 6, i)
		h["muts"] = [GameData.MUTATIONS[i * 2]["id"], GameData.MUTATIONS[i * 2 + 1]["id"]]
		hybrids.append(h)
	_row(hybrids, -0.25)
	await wait(1.2)
	await shot("3d_legends_hybrids")
	await _clear_world()
	_make_world(Vector3(0, 0.95, 3.6), Vector3(0, 0.62, 0))
	var faces: Array[Node3D] = _row([founders[0], founders[0], founders[9], founders[9]], 0.0, 0.85)
	var exprs: Array[String] = ["normal", "happy", "hurt", "ko"]
	for i in faces.size():
		faces[i].set_expression(exprs[i], 30.0)
	await wait(0.8)
	await shot("3d_faces")
	await _clear_world()
	var main = await spawn_main()
	await wait(1.0)
	await shot("3d_home")
	main._show_tab("summon")
	await wait(0.8)
	await shot("3d_lab")
	main._show_tab("supremes")
	await wait(0.8)
	await shot("3d_supremes")
	finish()


func _make_world(cam_pos: Vector3, look: Vector3) -> void:
	world = Node3D.new()
	get_tree().root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#241442")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#8f86b8")
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	world.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 32.0
	world.add_child(cam)
	cam.look_at_from_position(cam_pos, look)
	cam.make_current()


func _row(list: Array, y: float, spacing: float = 1.15) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var x0: float = -spacing * float(list.size() - 1) * 0.5
	for i in list.size():
		var t: Node3D = load("res://scenes/tubby_3d.tscn").instantiate()
		world.add_child(t)
		t.position = Vector3(x0 + spacing * i, y, 0)
		t.setup(list[i], 1.0, 1.0)
		out.append(t)
	return out


func _clear_world() -> void:
	world.queue_free()
	await frames(2)


func shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
