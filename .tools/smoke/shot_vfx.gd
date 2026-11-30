extends "res://__smoke/smoke_base.gd"
## Stage 3D-2 VFX review (real GL Compatibility renderer):
## fires every signature skill effect, all 11 impact presets, all 4 status loops,
## Tubby3D cast / glow / dissolve, and all misc effects into .tools/shots/vfx_*.png.

const TUBBY_SCENE: PackedScene = preload("res://scenes/tubby_3d.tscn")
const POS_ATK: Vector3 = Vector3(-1.55, 0.12, 0.65)
const POS_TGT: Vector3 = Vector3(1.55, 0.12, -0.65)

var out_dir: String = ""
var world: Node3D
var cam: Camera3D
var vfx: BattleVFX3D
var atk: Tubby3D
var tgt: Tubby3D
var _prims: Array = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	await frames(2)
	_setup_stage(Vector3(0.0, 1.75, 5.7), Vector3(0.0, 0.55, -0.1), 38.0)
	await wait(0.2)

	var skills: Array[Array] = [
		["hoof", -1, 0.25, 0.12],
		["dash", -1, 0.35, 0.16],
		["fire_hit", 0, 0.42, 0.24],
		["water_hit", 1, 0.48, 0.22],
		["leaf_hit", 2, 0.48, 0.24],
		["bolt_hit", 3, 0.36, 0.14],
		["ice_hit", 4, 0.48, 0.22],
		["wind_hit", 5, 0.38, 0.18],
		["earth_hit", 6, 0.52, 0.26],
		["light_hit", 7, 0.44, 0.18],
		["shadow_hit", 8, 0.52, 0.28],
	]
	for item: Array in skills:
		var sid: String = str(item[0])
		var el: int = int(item[1])
		var tr: float = float(item[2])
		var cap: float = float(item[3])
		var from_p: Vector3 = atk.anchor_position("body")
		var to_p: Vector3 = tgt.anchor_position("body")
		vfx.skill_effect(sid, el, from_p, to_p, tr)
		await wait(cap)
		await shot("vfx_skill_" + sid)
		await wait(0.65)

	# Supernova: capture gather AND explosion
	vfx.skill_effect("star_hit", 9, atk.anchor_position("body"), tgt.anchor_position("body"), 0.52)
	await wait(0.32)
	await shot("vfx_skill_star_gather")
	await wait(0.24)
	await shot("vfx_skill_star_boom")
	await wait(0.75)

	# Impacts showcase A (neutral, fire, water, leaf, bolt, ice)
	await _clear_world()
	_setup_gallery_stage(Vector3(0.0, 1.55, 6.2), Vector3(0.0, 0.55, 0.0), 36.0)
	await wait(0.15)
	var els_a: Array[int] = [-1, 0, 1, 2, 3, 4]
	for i in els_a.size():
		var px: float = -2.5 + float(i) * 1.0
		vfx.impact(Vector3(px, 0.65, 0.0), els_a[i], 2)
	await wait(0.14)
	await shot("vfx_impacts_a")
	await wait(0.75)

	# Impacts showcase B (wind, earth, light, shadow, star)
	var els_b: Array[int] = [5, 6, 7, 8, 9]
	for i in els_b.size():
		var px: float = -2.0 + float(i) * 1.0
		vfx.impact(Vector3(px, 0.65, 0.0), els_b[i], 2)
	await wait(0.14)
	await shot("vfx_impacts_b")
	await wait(0.75)

	# Status loops on 4 Tubby3D (burn, freeze, stun, curse)
	await _clear_world()
	_setup_gallery_stage(Vector3(0.0, 1.35, 4.4), Vector3(0.0, 0.62, 0.0), 34.0)
	var st_ids: Array[String] = ["burn", "freeze", "stun", "curse"]
	var st_tints: Array[Color] = [
		Color("#ff7a3c"), Color("#7fd8ff"), Color("#ffe45e"), Color("#9b5cff"),
	]
	var handles: Array[Node3D] = []
	for i in 4:
		var t: Tubby3D = _spawn_tubby(
			GameData.make_founder_instance(GameData.FOUNDERS[i]),
			Vector3(-1.65 + float(i) * 1.1, 0.12, 0.0), 1.0
		)
		t.set_status_tint(st_tints[i], 0.35)
		if st_ids[i] == "freeze":
			t.set_idle_paused(true)
		handles.append(vfx.status_loop(t, st_ids[i]))
		vfx.status_burst(t.anchor_position("body"), st_ids[i])
	await wait(0.45)
	await shot("vfx_statuses")
	for h: Node3D in handles:
		vfx.stop_loop(h)
	await wait(0.25)

	# Tubby3D additions: cast + charge, glow + shield, dissolve + ko_stars
	await _clear_world()
	_setup_gallery_stage(Vector3(0.0, 1.25, 4.0), Vector3(0.0, 0.58, 0.0), 34.0)
	var t_cast: Tubby3D = _spawn_tubby(
		GameData.make_founder_instance(GameData.FOUNDERS[9]), Vector3(-1.35, 0.12, 0.0), 1.0
	)
	var t_glow: Tubby3D = _spawn_tubby(
		GameData.make_founder_instance(GameData.FOUNDERS[7]), Vector3(0.0, 0.12, 0.0), 1.0
	)
	var t_diss: Tubby3D = _spawn_tubby(
		GameData.make_founder_instance(GameData.FOUNDERS[0]), Vector3(1.35, 0.12, 0.0), 1.0
	)
	await wait(0.1)
	t_cast.play_cast(0.8)
	vfx.charge(t_cast.anchor_position("body"), 9, 0.75)
	t_glow.set_glow(0.95)
	vfx.shield(t_glow.anchor_position("body"), Color("#7c3aed"))
	t_diss.play_ko()
	t_diss.play_dissolve(0.75)
	vfx.ko_stars(t_diss.anchor_position("body"))
	await wait(0.32)
	await shot("vfx_tubby_cast_dissolve")
	t_diss.reset_dissolve()
	await wait(0.55)

	# Misc A: heal, drain, debuff, revive
	await _clear_world()
	_setup_gallery_stage(Vector3(0.0, 1.55, 5.4), Vector3(0.0, 0.58, 0.0), 36.0)
	var m_pos: Array[Vector3] = [
		Vector3(-1.9, 0.55, 0.0), Vector3(-0.6, 0.55, 0.0),
		Vector3(0.7, 0.55, 0.0), Vector3(1.9, 0.55, 0.0),
	]
	for i in 4:
		_spawn_tubby(
			GameData.make_founder_instance(GameData.FOUNDERS[i + 2]),
			Vector3(m_pos[i].x, 0.12, 0.0), 1.0
		)
	vfx.heal(m_pos[0])
	vfx.drain(m_pos[1] - Vector3(0.4, 0.0, 0.0), m_pos[1] + Vector3(0.4, 0.1, 0.0), 0.5)
	vfx.debuff(m_pos[2] + Vector3(0.0, 0.25, 0.0))
	vfx.revive(m_pos[3])
	await wait(0.24)
	await shot("vfx_misc_a")
	await wait(0.75)

	# Misc B: mega_aura, landing_dust, dash_trail, confetti
	vfx.mega_aura(m_pos[0], Color("#ff5fc8"))
	vfx.landing_dust(Vector3(m_pos[1].x, 0.12, 0.0))
	var mover := Node3D.new()
	mover.position = Vector3(m_pos[2].x - 0.5, 0.12, 0.0)
	world.add_child(mover)
	vfx.dash_trail(mover, 3, 0.35)
	var tw: Tween = create_tween()
	tw.tween_property(mover, "position:x", m_pos[2].x + 0.5, 0.28)
	vfx.confetti(m_pos[3])
	await wait(0.24)
	await shot("vfx_misc_b")
	print("SMOKE info: vfx active_count peak sample = ", vfx.active_count())
	await wait(1.3)
	print("SMOKE info: vfx active_count settled = ", vfx.active_count())

	await _clear_world()
	finish()


func _setup_stage(cam_pos: Vector3, look: Vector3, fov: float) -> void:
	_setup_gallery_stage(cam_pos, look, fov)
	atk = _spawn_tubby(GameData.make_founder_instance(GameData.FOUNDERS[0]), POS_ATK, 1.0)
	tgt = _spawn_tubby(GameData.make_founder_instance(GameData.FOUNDERS[9]), POS_TGT, -1.0)
	atk.rotation.y = atan2(POS_TGT.x - POS_ATK.x, POS_TGT.z - POS_ATK.z) + deg_to_rad(25.0)
	tgt.rotation.y = atan2(POS_ATK.x - POS_TGT.x, POS_ATK.z - POS_TGT.z) - deg_to_rad(25.0)
	_add_pad(POS_ATK)
	_add_pad(POS_TGT)


func _setup_gallery_stage(cam_pos: Vector3, look: Vector3, fov: float) -> void:
	world = Node3D.new()
	get_tree().root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#58b6f5")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#dce6ff")
	env.environment.ambient_light_energy = 0.72
	world.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.15
	sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	world.add_child(sun)

	cam = Camera3D.new()
	cam.fov = fov
	world.add_child(cam)
	cam.look_at_from_position(cam_pos, look)
	cam.make_current()

	var ground := CylinderMesh.new()
	ground.top_radius = 12.0
	ground.bottom_radius = 12.0
	ground.height = 0.1
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color("#58be56")
	ground.material = gmat
	var gmi := MeshInstance3D.new()
	gmi.mesh = ground
	gmi.position = Vector3(0.0, -0.05, 0.0)
	world.add_child(gmi)
	_prims.append(gmi)

	vfx = BattleVFX3D.new()
	world.add_child(vfx)


func _add_pad(pos: Vector3) -> void:
	var pad := CylinderMesh.new()
	pad.top_radius = 0.62
	pad.bottom_radius = 0.66
	pad.height = 0.12
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("#e8e4f2")
	pad.material = pmat
	var mi := MeshInstance3D.new()
	mi.mesh = pad
	mi.position = Vector3(pos.x, 0.06, pos.z)
	world.add_child(mi)
	_prims.append(mi)


func _spawn_tubby(p: Dictionary, pos: Vector3, facing: float) -> Tubby3D:
	var t: Tubby3D = TUBBY_SCENE.instantiate() as Tubby3D
	world.add_child(t)
	t.position = pos
	t.setup(p, 1.0, facing)
	return t


func _clear_world() -> void:
	for mi in _prims:
		if is_instance_valid(mi):
			(mi as MeshInstance3D).mesh = null
	_prims.clear()
	if is_instance_valid(world):
		world.queue_free()
	world = null
	await frames(2)


func shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
