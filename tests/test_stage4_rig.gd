extends "res://tests/test_case.gd"
## Stage 4 rig unit tests (2D TubbyRig, 3D Tubby3D, Legend3D, CreatureView 2D gaze):
## - Phase preserved across setup() calls (2D, 3D, Legend3D)
## - Antenna damped spring reacts to hit/movement and settles
## - Eye gaze offset clamped to 2-3 px in 2D and [-1, 1] in 3D
## - API 2.1 durations, freeze idle stop, KO dissolve, enter reset
## - Double setup() in one frame retires old kits cleanly without leaks


func _spawn_2d(p: Dictionary, facing: float = 1.0) -> TubbyRig:
	var rig := TubbyRig.new()
	add_child(rig)
	rig.position = Vector2(320.0, 240.0)
	rig.setup(p, 1.0, facing)
	return rig


func _spawn_3d(p: Dictionary, facing: float = 1.0) -> Tubby3D:
	var node: Tubby3D = Legend3D.spawn(p)
	add_child(node)
	node.setup(p, 1.0, facing)
	return node


func test_phase_kept_across_setup() -> void:
	var f0: Dictionary = founder(0)
	var f1: Dictionary = founder(1)
	var rig := TubbyRig.new()
	add_child(rig)
	var t_init_2d: float = rig.t
	rig.setup(f0, 1.0, 1.0)
	ok(is_equal_approx(rig.t, t_init_2d), "2D rig keeps creation phase on first setup")
	rig.t = 2.345
	rig.setup(f1, 1.0, -1.0)
	ok(is_equal_approx(rig.t, 2.345), "2D rig keeps phase across re-setup")
	rig.free()

	var t3d: Tubby3D = _spawn_3d(f0)
	t3d._t = 3.21
	t3d.setup(f1, 1.0, -1.0)
	ok(is_equal_approx(t3d._t, 3.21), "3D Tubby3D keeps phase across re-setup")
	t3d.free()

	var leg_a: Dictionary = GameData.make_supreme_demo("8_9_4")
	var leg_b: Dictionary = GameData.make_supreme_demo("0_8_4")
	var leg: Tubby3D = _spawn_3d(leg_a)
	leg._t = 4.56
	leg.setup(leg_b, 1.0, -1.0)
	ok(is_equal_approx(leg._t, 4.56), "Legend3D keeps phase across re-setup")
	leg.free()


func test_2d_spring_reacts_and_settles() -> void:
	var rig: TubbyRig = _spawn_2d(founder(0), 1.0)
	rig.play_hit(1.0)
	await get_tree().create_timer(0.06).timeout
	var peak_ang: float = absf(rig._ant_angle)
	ok(peak_ang > 0.12, "2D antenna deflects after hit (%.3f rad)" % peak_ang)
	await get_tree().create_timer(1.15).timeout
	ok(
		absf(rig._ant_angle) < 0.12 and absf(rig._ant_vel) < 0.8,
		"2D antenna settles (ang %.3f vel %.3f)" % [rig._ant_angle, rig._ant_vel]
	)
	rig.free()


func test_3d_spring_reacts_to_hit_and_dash() -> void:
	var t3d: Tubby3D = _spawn_3d(founder(0), 1.0)
	await get_tree().process_frame
	t3d.play_hit(1.0)
	await get_tree().create_timer(0.06).timeout
	var hit_deflect: float = t3d._ant_pos.length()
	ok(hit_deflect > 0.08, "3D antenna deflects on hit (%.3f)" % hit_deflect)
	await get_tree().create_timer(1.10).timeout
	ok(t3d._ant_pos.length() < 0.12, "3D antenna settles after hit (%.3f)" % t3d._ant_pos.length())

	# Simulate holder dash translation across frames -> inertia bends antenna
	var base_pos: Vector3 = t3d.position
	for i in range(6):
		t3d.position = base_pos + Vector3(0.0, 0.0, float(i + 1) * 0.18)
		await get_tree().process_frame
	ok(
		t3d._ant_pos.length() > 0.05,
		"3D antenna reacts to world dash motion (%.3f)" % t3d._ant_pos.length()
	)
	t3d.free()


func test_gaze_offset_clamped() -> void:
	var rig: TubbyRig = _spawn_2d(founder(2), 1.0)
	rig.look_at_point(rig.global_position + Vector2(5000.0, -4000.0))
	for _i in range(25):
		rig._process(0.03)
	var g_right: Vector2 = rig._gaze_cur
	ok(
		g_right.length() >= 1.8 and g_right.length() <= 3.0 and g_right.x > 1.5,
		"2D gaze right clamped 2-3 px (%s)" % str(g_right)
	)
	rig.look_at_point(rig.global_position + Vector2(-5000.0, 4000.0))
	for _i in range(25):
		rig._process(0.03)
	var g_left: Vector2 = rig._gaze_cur
	ok(
		g_left.length() >= 1.8 and g_left.length() <= 3.0 and g_left.x < -1.5,
		"2D gaze left clamped 2-3 px (%s)" % str(g_left)
	)
	rig.clear_look()
	for _i in range(25):
		rig._process(0.03)
	ok(rig._gaze_cur.length() < 0.25, "2D clear_look returns to center (%s)" % str(rig._gaze_cur))
	rig.free()

	# CreatureView in 2D mode forwards look_at_screen_point to TubbyRig
	var saved_3d: bool = Settings.graphics_3d
	Settings.graphics_3d = false
	var cv := CreatureView.new()
	cv.custom_minimum_size = Vector2(220.0, 220.0)
	cv.size = Vector2(220.0, 220.0)
	add_child(cv)
	cv.show_creature(founder(0), 1.0)
	await get_tree().process_frame
	cv.look_at_screen_point(cv.global_position + Vector2(600.0, 100.0))
	var inner_rig: TubbyRig = cv.creature() as TubbyRig
	ok(inner_rig != null and inner_rig._gaze_target.x > 1.5, "CreatureView 2D forwards gaze")
	cv.free()
	Settings.graphics_3d = saved_3d


func test_2d_api_durations_and_beats() -> void:
	var rig: TubbyRig = _spawn_2d(founder(0), 1.0)
	# Let the first draw pass: in a long suite its hitch delays the tween start but not the timer.
	await get_tree().process_frame
	await get_tree().process_frame
	var t_atk: float = rig.play_attack(false)
	ok(is_equal_approx(t_atk, 0.20), "2D play_attack impact time is 0.20 s (got %.3f)" % t_atk)
	await get_tree().create_timer(0.11).timeout
	ok(rig._anim_offset.x < -4.0, "2D attack winds up backward (x %.1f)" % rig._anim_offset.x)
	await get_tree().create_timer(0.10).timeout
	ok(rig._anim_offset.x > 25.0, "2D attack dashes forward (x %.1f)" % rig._anim_offset.x)
	var t_ret: float = rig.finish_attack()
	ok(is_equal_approx(t_ret, 0.25), "2D finish_attack returns 0.25 s (got %.3f)" % t_ret)
	await get_tree().create_timer(0.32).timeout
	ok(rig._anim_offset.length() < 1.5, "2D finish_attack returns to rest")

	rig.play_hit(1.0)
	eq(rig.expr, "hurt", "2D play_hit sets hurt expression")
	await get_tree().create_timer(0.04).timeout
	ok(rig._anim_offset.x < -6.0, "2D play_hit knocks back (x %.1f)" % rig._anim_offset.x)
	await get_tree().create_timer(0.30).timeout
	ok(rig._anim_offset.length() < 1.5, "2D play_hit returns to rest")

	rig.play_happy(2)
	eq(rig.expr, "happy", "2D play_happy sets happy expression")
	await get_tree().create_timer(0.75).timeout
	ok(rig._anim_offset.length() < 1.5, "2D play_happy lands at rest")

	var t_ko: float = rig.play_ko()
	ok(is_equal_approx(t_ko, 0.80), "2D play_ko returns 0.80 s (got %.3f)" % t_ko)
	eq(rig.expr, "ko", "2D play_ko sets ko expression")
	await get_tree().create_timer(0.88).timeout
	ok(rig._ko_dissolve > 0.95, "2D play_ko completes dissolve (%.2f)" % rig._ko_dissolve)

	var t_ent: float = rig.play_enter(-1.0)
	ok(is_equal_approx(t_ent, 0.35), "2D play_enter returns 0.35 s (got %.3f)" % t_ent)
	ok(rig._ko_dissolve < 0.01, "2D play_enter resets KO dissolve")
	await get_tree().create_timer(0.42).timeout
	ok(rig._anim_offset.length() < 1.5, "2D play_enter settles at rest")

	rig.set_status_look("freeze")
	var t_before: float = rig.t
	await get_tree().create_timer(0.10).timeout
	ok(is_equal_approx(rig.t, t_before), "2D freeze status pauses idle phase")
	for st: String in ["burn", "stun", "curse", ""]:
		rig.set_status_look(st)
		await get_tree().process_frame
	var t_after_clear: float = rig.t
	await get_tree().create_timer(0.10).timeout
	ok(rig.t > t_after_clear + 0.03, "2D clearing freeze resumes idle phase")
	rig.free()


func test_3d_api_durations_and_double_setup() -> void:
	var f0: Dictionary = founder(0)
	var f1: Dictionary = founder(4)
	var t3d: Tubby3D = _spawn_3d(f0, 1.0)
	# Double setup in the same frame retires old kit cleanly
	t3d.setup(f1, 1.0, 1.0)
	ok(not t3d._retiring_kits.is_empty(), "3D double setup queues old kit for next-frame free")
	for _f in range(4):
		await get_tree().process_frame
	ok(t3d._retiring_kits.is_empty(), "3D retiring kit flushed after next frame")

	ok(is_equal_approx(t3d.play_attack(true), 0.20), "3D play_attack returns 0.20 s")
	ok(is_equal_approx(t3d.finish_attack(), 0.25), "3D finish_attack returns 0.25 s")
	t3d.play_hit(1.0)
	t3d.play_happy(2)
	ok(is_equal_approx(t3d.play_enter(-1.0), 0.35), "3D play_enter returns 0.35 s")
	ok(t3d.play_ko() >= 0.80, "3D play_ko returns fall+dissolve duration")
	t3d.reset_dissolve()
	t3d.set_status_look("freeze")
	var frozen_t: float = t3d._t
	await get_tree().create_timer(0.08).timeout
	ok(is_equal_approx(t3d._t, frozen_t), "3D freeze status pauses idle")
	t3d.set_status_look("")
	t3d.free()

	# Legend3D double setup in the same frame + API durations
	var leg: Legend3D = _spawn_3d(GameData.make_supreme_demo("8_9_4"), 1.0) as Legend3D
	leg.setup(GameData.make_supreme_demo("0_8_4"), 1.0, 1.0)
	ok(not leg._retiring_kits.is_empty(), "Legend3D double setup queues old kit safely")
	for _f in range(4):
		await get_tree().process_frame
	ok(leg._retiring_kits.is_empty(), "Legend3D retiring kit flushed")
	ok(is_equal_approx(leg.play_attack(true), 0.20), "Legend3D play_attack returns 0.20 s")
	ok(is_equal_approx(leg.play_enter(-1.0), 0.35), "Legend3D play_enter returns 0.35 s")
	ok(leg.play_ko() >= 0.80, "Legend3D play_ko returns total duration")
	leg.free()
