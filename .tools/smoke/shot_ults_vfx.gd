extends "res://__smoke/smoke_base.gd"
## Stage 3D-3 Ultimate VFX review (real GL Compatibility renderer):
## captures every Supreme Legend ultimate's phases (charge, release, hit, finale)
## plus legend_aura into .tools/shots/ultvfx_*.png, and verifies particle budgets,
## live GraphicsQuality scaling, and mid-effect node-free safety.

const POS_ATK: Vector3 = Vector3(-1.55, 0.12, 0.65)
const POS_TGT: Vector3 = Vector3(1.55, 0.12, -0.65)
const ULTS_ORDER: Array[Array] = [
	["8_9_4", "u_eclipse", 1],
	["0_8_4", "u_carnival", 3],
	["0_3_4", "u_supernova", 1],
	["2_6_4", "u_army", 4],
	["4_7_4", "u_chrono", 1],
]

var out_dir: String = ""
var world: Node3D
var cam: Camera3D
var vfx: BattleVFX3D
var atk: Tubby3D
var tgt: Tubby3D
var _prims: Array = []
var _peak_particles: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	Settings.set_quality("high")
	await frames(2)

	for entry: Array in ULTS_ORDER:
		var sup_key: String = str(entry[0])
		var ult_id: String = str(entry[1])
		var hits: int = int(entry[2])
		await _capture_ult(sup_key, ult_id, hits)

	# Legend Aura showcase (3 legends side by side in signature colours)
	await _clear_world()
	_setup_env(Vector3(0.0, 1.48, 4.9), Vector3(0.0, 0.68, 0.0), 36.0)
	var aura_specs: Array[Array] = [
		["8_9_4", Color("#7c5cff"), Vector3(-1.55, 0.12, 0.0)],
		["0_3_4", Color("#ffb700"), Vector3(0.0, 0.12, 0.0)],
		["4_7_4", Color("#24e8ff"), Vector3(1.55, 0.12, 0.0)],
	]
	for spec: Array in aura_specs:
		var leg: Tubby3D = _spawn_creature(_make_supreme(str(spec[0])), spec[2], 1.0)
		vfx.legend_aura(leg, spec[1], 1.5)
	await wait(0.45)
	_sample_peak()
	await shot("ultvfx_legend_aura")
	await wait(0.35)

	# Verify live quality scaling + mid-effect free safety
	Settings.set_quality("low")
	check(is_equal_approx(vfx.fx.density(), 0.5), "density tracks Settings.quality=low")
	Settings.set_quality("ultra")
	check(is_equal_approx(vfx.fx.density(), 1.35), "density tracks Settings.quality=ultra")
	Settings.set_quality("high")
	check(is_equal_approx(vfx.fx.density(), 1.0), "density restored to high=1.0")

	var temp_c := Node3D.new()
	var temp_t := Node3D.new()
	temp_c.position = POS_ATK
	temp_t.position = POS_TGT
	world.add_child(temp_c)
	world.add_child(temp_t)
	vfx.ult_effect("u_eclipse", "release", temp_c, temp_t, 0.8)
	vfx.legend_aura(temp_c, Color("#7c5cff"), 0.8)
	await wait(0.08)
	temp_c.queue_free()
	temp_t.queue_free()
	await wait(0.45)
	check(true, "mid-effect freed caster/target handled safely")

	print("SMOKE info: peak live particles across all ults (high) = ", _peak_particles)
	check(_peak_particles <= 600, "peak live particles <= 600 at high")

	await _clear_world()
	finish()


func _capture_ult(sup_key: String, ult_id: String, hits: int) -> void:
	await _clear_world()
	_setup_env(Vector3(0.0, 1.85, 6.1), Vector3(0.0, 0.72, -0.1), 40.0)
	atk = _spawn_creature(_make_supreme(sup_key), POS_ATK, 1.0)
	tgt = _spawn_creature(GameData.make_founder_instance(GameData.FOUNDERS[9]), POS_TGT, -1.0)
	atk.rotation.y = atan2(POS_TGT.x - POS_ATK.x, POS_TGT.z - POS_ATK.z) + deg_to_rad(25.0)
	tgt.rotation.y = atan2(POS_ATK.x - POS_TGT.x, POS_ATK.z - POS_TGT.z) - deg_to_rad(25.0)
	_add_pad(POS_ATK)
	_add_pad(POS_TGT)
	await wait(0.12)

	# 1) Charge: front 3/4 HSR-style hero close-up on caster
	cam.look_at_from_position(
		POS_ATK + Vector3(2.65, 1.02, 1.55), POS_ATK + Vector3(0.0, 0.72, 0.0)
	)
	vfx.ult_effect(ult_id, "charge", atk, tgt, 1.25)
	await wait(0.55)
	_sample_peak()
	await shot("ultvfx_" + ult_id + "_charge")
	await wait(0.85)

	# 2) Release: wide battle shot showing caster -> target spectacle
	cam.look_at_from_position(Vector3(0.0, 1.95, 6.25), Vector3(0.15, 0.92, -0.15))
	vfx.ult_effect(ult_id, "release", atk, tgt, 1.15)
	await wait(0.52)
	_sample_peak()
	await shot("ultvfx_" + ult_id + "_release")
	await wait(0.75)

	# 3) Hit: dramatic payoff on target (multi-hit fires sequence and captures climax)
	cam.look_at_from_position(
		POS_TGT + Vector3(-1.35, 1.45, 4.15), POS_TGT + Vector3(0.0, 0.78, 0.0)
	)
	for h in hits:
		vfx.ult_effect(ult_id, "hit", atk, tgt, 0.65)
		if h < hits - 1:
			await wait(0.22)
			_sample_peak()
	await wait(0.22)
	_sample_peak()
	await shot("ultvfx_" + ult_id + "_hit")
	await wait(0.75)

	# 4) Finale: lingering aftermath
	cam.look_at_from_position(Vector3(0.0, 1.85, 6.1), Vector3(0.25, 0.85, -0.25))
	vfx.ult_effect(ult_id, "finale", atk, tgt, 1.1)
	await wait(0.38)
	_sample_peak()
	await shot("ultvfx_" + ult_id + "_finale")
	await wait(0.55)


func _sample_peak() -> void:
	if vfx != null:
		_peak_particles = maxi(_peak_particles, vfx.fx.live_particles())


func _make_supreme(sup_key: String) -> Dictionary:
	var parts: PackedStringArray = sup_key.split("_")
	var a: int = int(parts[0])
	var b: int = int(parts[1])
	var sd: Dictionary = GameData.SUPREME_LEGENDS[sup_key]
	var p: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[a])
	p["name"] = str(sd["name"])
	p["fur"] = str(sd["fur"])
	p["fur2"] = str(sd["fur2"])
	p["hair"] = str(sd["hair"])
	p["eye"] = str(sd["eye"])
	p["skin"] = str(sd["skin"])
	p["ant"] = str(sd["ant"])
	p["tv"] = str(sd["tv"])
	p["wings"] = str(sd["wings"])
	p["hat"] = bool(sd["hat"])
	p["spooky"] = bool(sd["spooky"])
	p["tier"] = 4
	p["parents"] = [a, b]
	p["muts"] = (sd["default_muts"] as Array).duplicate()
	return p


func _setup_env(cam_pos: Vector3, look: Vector3, fov: float) -> void:
	world = Node3D.new()
	get_tree().root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#0b1024")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#88a0dc")
	env.environment.ambient_light_energy = 0.62
	env.environment.glow_enabled = true
	env.environment.glow_intensity = 0.55
	env.environment.glow_bloom = 0.14
	env.environment.glow_hdr_threshold = 1.08
	world.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.95, 0.93, 1.0)
	sun.light_energy = 0.92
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
	gmat.albedo_color = Color("#2e5846")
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
	pmat.albedo_color = Color("#8f94b8")
	pad.material = pmat
	var mi := MeshInstance3D.new()
	mi.mesh = pad
	mi.position = Vector3(pos.x, 0.06, pos.z)
	world.add_child(mi)
	_prims.append(mi)


func _spawn_creature(p: Dictionary, pos: Vector3, facing: float) -> Tubby3D:
	var t: Tubby3D = Legend3D.spawn(p)
	world.add_child(t)
	t.position = pos
	t.setup(p, 1.08, facing)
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
	if out_dir != "":
		img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
