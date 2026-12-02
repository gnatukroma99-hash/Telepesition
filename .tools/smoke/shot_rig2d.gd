extends "res://__smoke/smoke_base.gd"
## Stage 4 2D rig visual review shots (.tools/shots/rig2d_*.png) + windowed GLES3 R7 check:
## - Idle phases at 4 times, antenna after hit, gaze left/center/right
## - Attack wind-up & dash, white hit flash (fixed hit_flash shader), hurt knockback, happy, enter
## - KO sequence (tilt 20 deg + drop 30 px + dissolve with stars)
## - 4 status looks (burn, freeze, stun, curse) in night + day
## - Windowed GLES3 double-setup check on Tubby3D and Legend3D (0 material-null errors)

var _out_dir: String = ""
var _stage: Control


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_out_dir = a.substr(8)
	await frames(2)

	await _shot_idle_and_gaze()
	await _shot_actions_and_flash()
	await _shot_ko_sequence()
	await _shot_statuses(true)
	await _shot_statuses(false)
	await _check_gles3_double_setup()
	finish()


func _make_stage(night: bool, title: String) -> void:
	if is_instance_valid(_stage):
		_stage.queue_free()
		await frames(2)
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(_stage)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#180d30") if night else Color("#d9ecff")
	_stage.add_child(bg)

	var hdr := Label.new()
	hdr.text = title
	hdr.position = Vector2(28.0, 14.0)
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", Color("#f8f5ff") if night else Color("#1c1330"))
	_stage.add_child(hdr)


func _place_rig(
	p: Dictionary, pos: Vector2, caption: String, night: bool,
	rig_scale: float = 1.05, facing: float = 1.0
) -> TubbyRig:
	var card := ColorRect.new()
	card.position = pos - Vector2(128.0, 148.0)
	card.size = Vector2(256.0, 300.0)
	card.color = Color(0.18, 0.11, 0.34, 0.72) if night else Color(1.0, 1.0, 1.0, 0.72)
	_stage.add_child(card)

	var ref_line := ColorRect.new()
	ref_line.position = pos + Vector2(-95.0, 96.0)
	ref_line.size = Vector2(190.0, 2.0)
	ref_line.color = Color(1.0, 1.0, 1.0, 0.18) if night else Color(0.15, 0.1, 0.3, 0.18)
	_stage.add_child(ref_line)

	var rig := TubbyRig.new()
	rig.position = pos
	_stage.add_child(rig)
	rig.setup(p, rig_scale, facing)

	var lbl := Label.new()
	lbl.text = caption
	lbl.position = pos + Vector2(-120.0, 114.0)
	lbl.custom_minimum_size = Vector2(240.0, 28.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color("#f4efff") if night else Color("#1d1233"))
	_stage.add_child(lbl)
	return rig


func _shot_idle_and_gaze() -> void:
	await _make_stage(true, "2D Rig: Idle Phase Lag (4 times) + Gaze & Antenna Spring")
	var p0: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[0])
	var p1: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[2])
	var xs: Array[float] = [190.0, 490.0, 790.0, 1090.0]
	var times: Array[float] = [0.0, 0.45, 0.90, 1.35]
	for i in range(4):
		var r: TubbyRig = _place_rig(p0, Vector2(xs[i], 235.0), "Idle t=%.2f" % times[i], true)
		r.t = times[i]
		r.set_idle_paused(true)
		r.queue_redraw()

	var r_gl: TubbyRig = _place_rig(p1, Vector2(xs[0], 590.0), "Gaze Left", true)
	var r_gc: TubbyRig = _place_rig(p1, Vector2(xs[1], 590.0), "Gaze Center", true)
	var r_gr: TubbyRig = _place_rig(p1, Vector2(xs[2], 590.0), "Gaze Right", true)
	var r_ant: TubbyRig = _place_rig(p0, Vector2(xs[3], 590.0), "Antenna After Hit", true)
	r_gl.look_at_point(r_gl.global_position + Vector2(-420.0, -40.0))
	r_gc.clear_look()
	r_gr.look_at_point(r_gr.global_position + Vector2(420.0, -40.0))
	for _k in range(20):
		r_gl._process(0.03)
		r_gc._process(0.03)
		r_gr._process(0.03)
	r_ant.play_hit(1.0)
	await wait(0.05)
	await _shot("rig2d_idle_gaze_night")


func _shot_actions_and_flash() -> void:
	await _make_stage(true, "2D Rig: Attack Wind-up / Dash / White Flash / Knockback / Happy / Enter")
	var p0: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[0])
	var p3: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[3])
	var xs: Array[float] = [190.0, 490.0, 790.0, 1090.0]

	var r_wu: TubbyRig = _place_rig(p0, Vector2(xs[0], 235.0), "Attack Wind-up", true)
	var r_ds: TubbyRig = _place_rig(p0, Vector2(xs[1], 235.0), "Attack Dash (+40px)", true)
	var r_fl: TubbyRig = _place_rig(p3, Vector2(xs[2], 235.0), "Hit White Flash", true)
	var r_kb: TubbyRig = _place_rig(p3, Vector2(xs[3], 235.0), "Hurt + Knockback", true)

	var r_hp: TubbyRig = _place_rig(p0, Vector2(xs[0], 590.0), "Happy Jump", true)
	var r_en: TubbyRig = _place_rig(p3, Vector2(xs[1], 590.0), "Enter Mid-Arc", true)
	var r_sq: TubbyRig = _place_rig(p3, Vector2(xs[2], 590.0), "Enter Land Squash", true)
	_place_rig(p0, Vector2(xs[3], 590.0), "Normal Rest (Shader OK)", true)

	# Pose each frame cleanly at its key beat
	r_wu._anim_offset = Vector2(-10.0, 0.0)
	r_wu._anim_scale = Vector2(1.06, 0.92)
	r_wu._anim_rot = -0.07
	r_wu._ant_angle = -0.28

	r_ds._anim_offset = Vector2(40.0, -2.0)
	r_ds._anim_scale = Vector2(1.05, 0.96)
	r_ds._anim_rot = 0.09
	r_ds._ant_angle = 0.42

	r_fl.set_expression("hurt", 9.0)
	r_fl._set_flash(0.95)
	r_fl._anim_offset = Vector2(-18.0, -3.0)

	r_kb.set_expression("hurt", 9.0)
	r_kb._anim_offset = Vector2(-18.0, -3.0)
	r_kb._anim_rot = -0.13
	r_kb._anim_scale = Vector2(0.90, 1.08)
	r_kb._ant_angle = -0.52

	r_hp.set_expression("happy", 9.0)
	r_hp._anim_offset = Vector2(0.0, -24.0)
	r_hp._anim_scale = Vector2(0.92, 1.12)
	r_hp._ant_angle = 0.25

	r_en._step_enter_arc(0.45, -130.0)
	r_en._anim_scale = Vector2(0.94, 1.06)

	r_sq._anim_offset = Vector2.ZERO
	r_sq._anim_scale = Vector2(1.16, 0.84)

	await frames(3)
	await _shot("rig2d_actions_night")


func _shot_ko_sequence() -> void:
	await _make_stage(true, "2D Rig: KO Sequence (Normal -> Tilt 20 deg + Drop -> Dissolve + Stars)")
	var p4: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[4])
	var xs: Array[float] = [190.0, 490.0, 790.0, 1090.0]
	_place_rig(p4, Vector2(xs[0], 410.0), "1. Normal", true, 1.15)
	var r2: TubbyRig = _place_rig(p4, Vector2(xs[1], 410.0), "2. KO Tilt + Drop", true, 1.15)
	var r3: TubbyRig = _place_rig(p4, Vector2(xs[2], 410.0), "3. Dissolve 45% + Stars", true, 1.15)
	var r4: TubbyRig = _place_rig(p4, Vector2(xs[3], 410.0), "4. Dissolve 85% + Stars", true, 1.15)

	for r: TubbyRig in [r2, r3, r4]:
		r.set_expression("ko", 99.0)
		r._anim_rot = deg_to_rad(-20.0)
		r._anim_offset = Vector2(-6.0, 30.0)
		r._anim_scale = Vector2(1.06, 0.92)
	r3._set_dissolve(0.45)
	r3._overlay.spawn_ko_stars(Vector2(-4.0, 20.0), Color("#ffe45e"))
	for _s in range(6):
		r3._overlay.step(0.03, r3._anim_offset, 0.0)
	r4._set_dissolve(0.85)
	r4._overlay.spawn_ko_stars(Vector2(-4.0, 20.0), Color("#ffe45e"))
	for _s in range(12):
		r4._overlay.step(0.03, r4._anim_offset, 0.0)
	await frames(3)
	await _shot("rig2d_ko_seq_night")


func _shot_statuses(night: bool) -> void:
	var tag: String = "Night" if night else "Day"
	await _make_stage(night, "2D Rig: 4 Status Looks (%s) — Burn / Freeze / Stun / Curse" % tag)
	var p1: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[1])
	var xs: Array[float] = [190.0, 490.0, 790.0, 1090.0]
	var sts: Array[Array] = [
		["burn", "Burn (Tint + Sparks)"],
		["freeze", "Freeze (Blue + Stop)"],
		["stun", "Stun (Stars Over Head)"],
		["curse", "Curse (Purple Smoke)"],
	]
	for i in range(4):
		var r: TubbyRig = _place_rig(p1, Vector2(xs[i], 410.0), str(sts[i][1]), night, 1.15)
		r.set_status_look(str(sts[i][0]))
	await wait(0.35)
	await _shot("rig2d_statuses_" + ("night" if night else "day"))


func _check_gles3_double_setup() -> void:
	if is_instance_valid(_stage):
		_stage.queue_free()
		await frames(2)
	var world := Node3D.new()
	get_tree().root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 1.1, 3.6), Vector3(0.0, 0.6, 0.0))
	cam.make_current()

	var t3d: Tubby3D = Legend3D.spawn(GameData.make_founder_instance(GameData.FOUNDERS[0]))
	world.add_child(t3d)
	t3d.position = Vector3(-0.8, 0.0, 0.0)
	t3d.setup(GameData.make_founder_instance(GameData.FOUNDERS[0]), 1.0, 1.0)
	t3d.setup(GameData.make_founder_instance(GameData.FOUNDERS[3]), 1.0, 1.0)

	var leg: Tubby3D = Legend3D.spawn(GameData.make_supreme_demo("8_9_4"))
	world.add_child(leg)
	leg.position = Vector3(0.8, 0.0, 0.0)
	leg.setup(GameData.make_supreme_demo("8_9_4"), 1.0, 1.0)
	leg.setup(GameData.make_supreme_demo("0_8_4"), 1.0, 1.0)

	await frames(6)
	check(t3d._retiring_kits.is_empty(), "GLES3 windowed Tubby3D double setup flushed cleanly")
	check(leg._retiring_kits.is_empty(), "GLES3 windowed Legend3D double setup flushed cleanly")
	world.queue_free()
	await frames(2)


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	if _out_dir != "":
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png(_out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
