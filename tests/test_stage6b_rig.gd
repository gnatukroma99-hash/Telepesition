extends "res://tests/test_case.gd"


func test_expression_holds_and_expires() -> void:
	for rig: Variant in _rigs():
		for expression: String in ["normal", "happy", "hurt", "ko", "sleep"]:
			rig.set_expression(expression, 0.0)
			_step(rig, 20)
			eq(_face(rig), expression, "zero-time expression holds: " + expression)
		rig.set_expression("happy", -2.0)
		_step(rig, 20)
		eq(_face(rig), "happy", "negative-time expression holds")
		rig.set_expression("sleep", 0.10)
		if rig is Tubby3D:
			eq(rig._face_mat.get_shader_parameter("expression"), 4, "3D material receives sleep face")
		_step(rig, 4)
		eq(_face(rig), "normal", "timed expression expires")
		rig.free()


func test_sitting_sleeping_and_head_anchor() -> void:
	for rig: Variant in _rigs():
		rig.set_pose("stand")
		_step(rig, 12)
		var stand_h: float = _height(rig)
		rig.set_pose("sit")
		_step(rig, 3)
		ok(rig._sit > 0.0 and rig._sit < 1.0, "sit transitions instead of snapping")
		_step(rig, 7)
		near(rig._sit, 1.0, 0.001, "sit settles within 0.3 seconds")
		ok(_height(rig) < stand_h, "head anchor follows the lower seated pose")
		rig.set_pose("sleep")
		_step(rig, 10)
		near(rig._doze, 1.0, 0.001, "sleep slumps after the transition")
		eq(_face(rig), "sleep", "sleep pose closes eyes")
		rig.set_expression("happy", 0.16)
		_step(rig, 8)
		eq(_face(rig), "sleep", "timed face restores sleep while still in sleep pose")
		rig.set_pose("stand")
		_step(rig, 10)
		near(rig._sit + rig._doze, 0.0, 0.001, "stand clears both sit and slump")
		eq(_face(rig), "normal", "standing wakes the face")
		rig.free()


func test_walk_facing_and_pause() -> void:
	for rig: Variant in _rigs():
		var origin: Variant = rig.position
		rig.set_facing(-1.0)
		_check_facing(rig, -1.0)
		rig.set_facing(1.0)
		_check_facing(rig, 1.0)
		rig.set_facing(-1.0)
		_check_facing(rig, -1.0)
		rig.set_walk(0.5)
		_step(rig, 1)
		var phase_a: float = rig._walk_phase
		rig.set_walk(1.0)
		_step(rig, 1)
		near(rig._walk_phase - phase_a, phase_a * 2.0, 0.0001, "speed scales cadence")
		_step(rig, 3)
		ok(absf(rig._stride) > 0.1, "walk cycles with visible stride")
		var phase_b: float = rig._walk_phase
		rig.set_idle_paused(true)
		_step(rig, 5)
		near(rig._walk_phase, phase_b, 0.0001, "paused yard walk does not progress")
		rig.set_idle_paused(false)
		rig.set_walk(0.0)
		_step(rig, 5)
		near(rig._stride, 0.0, 0.001, "stop blends back to neutral")
		eq(rig.position, origin, "the caller, not the walk, moves the node")
		rig.free()


func test_wave_and_happy_from_seated_poses() -> void:
	for rig: Variant in _rigs():
		rig.set_pose("sit")
		_step(rig, 10)
		rig.play_wave(0.8)
		_step(rig, 5)
		ok(rig._wave_angle > 1.5, "seated wave lifts one paw")
		eq(rig._pose, "sit", "seated wave preserves sit")
		_step(rig, 24)
		near(rig._wave_angle, 0.0, 0.001, "wave returns to rest")
		rig.set_pose("sleep")
		_step(rig, 10)
		rig.play_wave()
		_step(rig, 3)
		eq(rig._pose, "stand", "wave wakes sleeping rig")
		near(rig._wave_angle, 0.0, 0.001, "wave waits until the rig stands")
		_step(rig, 13)
		ok(rig._wave_angle > 1.5, "wave follows wake-up")
		rig.set_pose("sleep")
		_step(rig, 10)
		rig.play_happy(1)
		eq(rig._pose, "stand", "happy wakes sleeping rig")
		eq(_face(rig), "happy", "happy does not retain closed sleep lids")
		rig._action_tw.custom_step(0.10)
		near(_jump_height(rig), 0.0, 0.001, "happy bounce waits until wake-up")
		_step(rig, 10)
		rig._action_tw.custom_step(0.36)
		ok(_jump_height(rig) > 0.0, "happy jump starts after wake-up")
		rig.free()


func test_battle_and_setup_reset_yard_motion() -> void:
	for rig: Variant in _rigs():
		rig.set_walk(1.0)
		rig.play_wave()
		_step(rig, 8)
		near(rig.play_attack(), 0.20, 0.001, "battle attack timing preserved")
		ok(not rig._in_yard, "battle attack leaves the yard motion path")
		near(rig._stride + rig._wave_angle, 0.0, 0.001, "battle resets stride and wave")
		rig.finish_attack()
		rig.play_hit(1.0)
		eq(_face(rig), "hurt", "battle hit expression preserved")
		rig.play_ko()
		eq(_face(rig), "ko", "battle KO expression preserved")
		rig.play_enter()
		eq(_face(rig), "normal", "battle enter resets expression")
		rig.set_pose("sleep")
		_step(rig, 10)
		rig.setup(founder(2), 0.75, -1.0)
		rig.setup(founder(0), 1.0, 1.0)
		_step(rig, 3)
		eq(rig._pose, "stand", "double setup restores standing pose")
		eq(_face(rig), "normal", "double setup restores face")
		_check_facing(rig, 1.0)
		rig.free()


func test_ortho_wave_uses_near_arm_at_either_end_of_yard() -> void:
	var viewport := SubViewport.new()
	var camera := Camera3D.new()
	var rig := Tubby3D.new()
	add_child(viewport)
	viewport.add_child(camera)
	viewport.add_child(rig)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z = 8.0
	camera.make_current()
	rig.setup(founder(0))
	for side: float in [-1.0, 1.0]:
		rig.set_facing(side)
		rig.position.x = -side * 8.0
		rig.play_wave()
		_step(rig, 6)
		var left_lift: float = absf(rig._n_arm_l.rotation.z - rig._rest_arm_l_rot.z)
		var right_lift: float = absf(rig._n_arm_r.rotation.z - rig._rest_arm_r_rot.z)
		ok((left_lift - right_lift) * -side > 1.5, "only camera-side arm waves")
	viewport.free()


func _rigs() -> Array[Node]:
	var a := TubbyRig.new()
	var b := Tubby3D.new()
	add_child(a)
	add_child(b)
	a.setup(founder(0))
	b.setup(founder(0))
	a.set_process(false)
	b.set_process(false)
	return [a, b]


func _step(rig: Node, steps: int) -> void:
	for _i: int in steps:
		rig._process(0.03)


func _face(rig: Variant) -> String:
	return rig.expr if rig is TubbyRig else rig._expr


func _height(rig: Variant) -> float:
	var anchor: Variant = rig.anchor_position("head")
	return -anchor.y if rig is TubbyRig else anchor.y


func _jump_height(rig: Variant) -> float:
	return -rig._anim_offset.y if rig is TubbyRig else rig._anim_pivot.position.y


func _check_facing(rig: Variant, side: float) -> void:
	if rig is TubbyRig:
		near(signf(rig.transform.x.x), side, 0.001, "2D mirrors horizontally")
		ok(rig.transform.y.y > 0.0, "2D never flips vertically")
	else:
		near(signf(rig.rotation.y), side, 0.001, "3D turns toward the intended side")
		ok(absf(rig.rotation.y) < PI * 0.25, "3D keeps the face readable")
