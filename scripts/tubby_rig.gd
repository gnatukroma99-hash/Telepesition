class_name TubbyRig
extends Node2D

# 60 FPS Procedural 2D Animated Pony-Teletubby Rig!
# Supports all 10 Founders, Hybrids, 10 Visual Mutations,
# bespoke Supreme Legend ("Высш. лега") Rigs, phase-lagged idle,
# spring antenna, eye gaze, battle beats, KO dissolve and status visuals.

const SH_FLASH_PATH: String = "res://shaders/hit_flash.gdshader"
const ANT_SPRING_STIFFNESS: float = 180.0
const ANT_SPRING_DAMPING: float = 12.0
const GAZE_MAX_PX: float = 2.8
const ATTACK_WINDUP_DUR: float = 0.12
const ATTACK_DASH_DUR: float = 0.08
const ATTACK_RETURN_DUR: float = 0.25
const ATTACK_HOLD_FALLBACK: float = 0.32
const HIT_FLASH_DUR: float = 0.08
const HIT_KB_DUR: float = 0.06
const HIT_BACK_DUR: float = 0.20
const KO_FALL_DUR: float = 0.30
const KO_DISSOLVE_DUR: float = 0.50
const ENTER_DUR: float = 0.35
const POSE_DUR: float = 0.30
const INK: Color = Color("#231338")
const SIDES: Array[float] = [-1.0, 1.0]

const STATUS_TINTS: Dictionary = {
	"burn": [Color("#ff5a1f"), 0.28], "freeze": [Color("#7fd8ff"), 0.36],
	"stun": [Color("#ffe45e"), 0.14], "curse": [Color("#9b5cff"), 0.34],
}

static var _sh_flash: Shader = null
static var _bangs := PackedVector2Array([
	Vector2(-38, -32), Vector2(-28, -62), Vector2(0, -68), Vector2(28, -62),
	Vector2(38, -32), Vector2(22, -46), Vector2(12, -34), Vector2(0, -48),
	Vector2(-12, -34), Vector2(-22, -46),
])
static var _crown := PackedVector2Array([
	Vector2(-12, 0), Vector2(-15, -14), Vector2(-6, -8), Vector2(0, -19),
	Vector2(6, -8), Vector2(15, -14), Vector2(12, 0),
])

var data: Dictionary = {}
var t: float = 0.0
var blink_t: float = 2.5
var is_blinking: bool = false
var expr: String = "normal"
var expr_timer: float = 0.0
var facing: float = 1.0
var rig_scale: float = 1.0
var status_look: String = ""

var _phase_init: bool = false
var _idle_paused: bool = false
var _is_ko: bool = false
var _ko_dissolve: float = 0.0
var _anim_offset: Vector2 = Vector2.ZERO
var _anim_scale: Vector2 = Vector2.ONE
var _anim_rot: float = 0.0
var _in_yard: bool = false
var _pose: String = "stand"
var _sit: float = 0.0
var _doze: float = 0.0
var _walk_speed: float = 0.0
var _walk_weight: float = 0.0
var _walk_phase: float = 0.0
var _stride: float = 0.0
var _yard_hop: float = 0.0
var _wave_duration: float = 0.0
var _wave_left: float = 0.0
var _wave_delay: float = 0.0
var _wave_angle: float = 0.0
var _ant_angle: float = 0.0
var _ant_vel: float = 0.0
var _prev_head_y: float = 0.0
var _prev_anim_x: float = 0.0
var _spring_primed: bool = false
var _gaze_target: Vector2 = Vector2.ZERO
var _gaze_cur: Vector2 = Vector2.ZERO
var _action_tw: Tween = null
var _flash_tw: Tween = null
var _flash_mat: ShaderMaterial = null
var _overlay: RigOverlay2D = null
var _shape := TubbyRigShapes.new()
var _glow: TubbyRigGlow = null
var _extras: Dictionary = {}
var _muts: Array[String] = []
var _fur: Color = Color.WHITE
var _fur_b: Color = Color.WHITE
var _fur2: Color = Color.WHITE
var _hair: Color = Color.WHITE
var _eye: Color = Color.WHITE
var _skin: Color = Color.WHITE
var _inner_ear: Color = Color.WHITE
var _highlight: Color = Color.WHITE
var _element: Color = Color.WHITE
var _ring_color: Color = Color.WHITE
var _wing_fill: Color = Color.WHITE
var _wing_trim: Color = Color.WHITE
var _cape_fill: Color = Color.WHITE
var _ant_color: Color = Color.WHITE
var _tv: String = "classic"
var _ant: String = "triangle"
var _spooky: bool = false
var _starry: bool = false
var _pattern: bool = false
var _bands: bool = false


func _init() -> void:
	_phase_init = true
	t = randf() * TAU
	blink_t = randf_range(2.2, 4.8)


func _ready() -> void:
	_ensure_material()
	_ensure_overlay()


func _exit_tree() -> void:
	_kill_tweens()


func setup(p: Dictionary, p_scale: float = 1.0, p_facing: float = 1.0) -> void:
	data = p
	_cache_look()
	rig_scale = p_scale
	_apply_facing(p_facing)
	if not _phase_init:
		_phase_init = true
		t = randf() * TAU
		blink_t = randf_range(2.2, 4.8)
	_ensure_material()
	_ensure_overlay()
	_kill_tweens()
	_reset_pose_and_ko()
	set_status_look("")
	_set_flash(0.0)
	_spring_primed = false
	_ant_angle = 0.0
	_ant_vel = 0.0
	_gaze_target = Vector2.ZERO
	_gaze_cur = Vector2.ZERO
	expr = "normal"
	expr_timer = 0.0
	queue_redraw()


## A copy of the draw plan; callers cannot change a rig's equipped details.
func drawn_extras() -> Dictionary:
	return _extras.duplicate(true)


func zone_colors() -> Dictionary:
	return {"body": _fur, "ears": _fur_b, "tail": _fur_b, "hair": _hair}


func _cache_look() -> void:
	var small: bool = bool(data.get(CreatureLook.SMALL_KEY, false))
	_extras = CreatureLook.details(data, small) if not data.is_empty() else {}
	_update_glow_layer()
	if _extras.is_empty():
		return
	_muts = _extras["muts"]
	var fur_hex: String = str(data.get("fur", "#7c3aed"))
	_fur = Color(fur_hex)
	_fur_b = Color(str(data.get("fur_b", fur_hex)))
	_fur2 = Color(str(data.get("fur2", "#00e5ff")))
	_hair = Color(str(data.get("hair", "#7c3aed")))
	_eye = Color(str(data.get("eye", "#3b82f6")))
	_skin = Color(str(data.get("skin", "#ffe8dc")))
	_inner_ear = ColorMix.mix(_skin, Color("#ff8fb5"), 0.4)
	_highlight = Color(ColorMix.lighten(_fur, 0.52), 0.82)
	_tv = str(data.get("tv", "classic"))
	_ant = str(data.get("ant", "triangle"))
	_spooky = bool(data.get("spooky", false))
	_pattern = int(data.get("pat", 0)) > 0
	_bands = int(data.get("v", 0)) == 3 or _tv == "cracked_fire"
	var sup: bool = bool(data.get("supreme", false))
	_starry = int(data.get("tier", 0)) >= 3 or sup
	_ant_color = _fur2 if sup else _fur
	var e1: int = clampi(int(data.get("e1", 0)), 0, GameData.ELEMENTS.size() - 1)
	_element = Color(str(GameData.ELEMENTS[e1]["c"]))
	if _extras["ring"]:
		_ring_color = ColorMix.lighten(_fur2 if sup else _element, 0.38)
	if _extras["back"] == "wings":
		var pal: Array = TubbyRigDraw.WING_PALETTES.get(_extras["wing_key"], [])
		_wing_fill = ColorMix.mix(_fur2, _fur, 0.45) if pal.is_empty() else pal[0] as Color
		_wing_trim = ColorMix.lighten(_wing_fill, 0.52) if pal.is_empty() else pal[1] as Color
	elif _extras["back"] == "cloak":
		_cape_fill = _fur2.darkened(0.45)
	if _extras["shine"]:
		TubbyRigDraw.prepare_shine()
	if _glow != null:
		var rar: int = 5 if sup else clampi(int(data.get("rar", 4)), 1, 5)
		_glow.tint = ColorMix.mix(_element, Color(str(GameData.RARITIES[rar]["c"])), 0.42)


func _update_glow_layer() -> void:
	if _extras.get("glow", false):
		if _glow == null:
			_glow = TubbyRigGlow.new()
			_glow.name = "RigGlow"
			add_child(_glow)
	elif _glow != null:
		_glow.free()
		_glow = null


func set_expression(e: String, dur: float = 0.8) -> void:
	expr = e
	expr_timer = maxf(dur, 0.0)
	if e != "ko":
		_is_ko = false
	queue_redraw()


func set_pose(pose: String) -> void:
	if pose not in ["stand", "sit", "sleep"]:
		return
	_in_yard = true
	if _pose == pose:
		return
	_pose = pose
	if pose != "stand":
		set_walk(0.0)
	if pose == "sleep":
		_wave_left = 0.0
		_wave_delay = 0.0
		_wave_angle = 0.0
		set_expression("sleep", 0.0)
	elif expr == "sleep":
		set_expression("normal", 0.0)


func set_walk(speed: float) -> void:
	_walk_speed = maxf(speed, 0.0)
	if _walk_speed > 0.0:
		_in_yard = true
		set_pose("stand")


func set_facing(dir: float) -> void:
	_in_yard = true
	_apply_facing(dir)


func play_wave(dur: float = 1.2) -> void:
	_in_yard = true
	_wave_delay = _wake_for_action()
	_wave_duration = maxf(dur, 0.10)
	_wave_left = _wave_duration
	set_expression("happy", _wave_duration + _wave_delay)


## World canvas point, following the rig's facing, pose and action transforms.
func anchor_position(kind: String = "head") -> Vector2:
	if kind == "feet":
		return to_global(Vector2(0.0, 90.0))
	var point := Vector2(0.0, -108.0 + _bob_at(t - 0.22))
	if kind == "body":
		point.y = 38.0 + _bob_at(t)
	elif "halo_glitch" in _muts:
		point.y -= 14.0
	return to_global(_rig_transform() * point)


func _apply_facing(dir: float) -> void:
	# Scale the basis directly: decomposing negative X scale can move the sign to Y.
	var next: float = 1.0 if dir >= 0.0 else -1.0
	var xf: Transform2D = transform
	xf.x = xf.x.normalized() * (rig_scale * facing * next)
	xf.y = xf.y.normalized() * rig_scale
	transform = xf
	facing = next


func play_attack(crit: bool = false) -> float:
	_clear_yard_motion()
	_kill_action_tween()
	var back_x: float = -12.0 if crit else -10.0
	var dash_x: float = 46.0 if crit else 40.0
	var wind_sc := Vector2(1.09, 0.89) if crit else Vector2(1.06, 0.92)
	var dash_sc := Vector2(1.08, 0.95) if crit else Vector2(1.05, 0.96)
	_ant_vel -= 8.0 if crit else 6.0
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	var w_off := Vector2(back_x, 0.0)
	var w_rot: float = -0.09 if crit else -0.07
	_tw_p(tw, "_anim_offset", w_off, ATTACK_WINDUP_DUR, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_tw_p(tw, "_anim_scale", wind_sc, ATTACK_WINDUP_DUR, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_tw_p(tw, "_anim_rot", w_rot, ATTACK_WINDUP_DUR, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tw.chain().tween_callback(func() -> void:
		_ant_vel += 18.0 if crit else 14.0
	)
	_tw_p(tw, "_anim_offset", Vector2(dash_x, -2.0), ATTACK_DASH_DUR, Tween.TRANS_QUAD, Tween.EASE_IN)
	_tw_p(tw, "_anim_scale", dash_sc, ATTACK_DASH_DUR, Tween.TRANS_QUAD, Tween.EASE_IN)
	_tw_p(tw, "_anim_rot", 0.11 if crit else 0.09, ATTACK_DASH_DUR, Tween.TRANS_QUAD, Tween.EASE_IN)
	# Safety auto-return if caller does not invoke finish_attack() after hitstop.
	tw.chain().tween_interval(ATTACK_HOLD_FALLBACK)
	tw.chain()
	_tw_rest(tw, ATTACK_RETURN_DUR)
	return ATTACK_WINDUP_DUR + ATTACK_DASH_DUR


func finish_attack() -> float:
	_kill_action_tween()
	_ant_vel -= 6.5
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	_tw_rest(tw, ATTACK_RETURN_DUR)
	return ATTACK_RETURN_DUR


func play_hit(from_dir: float = 0.0) -> void:
	_clear_yard_motion()
	_ensure_material()
	set_expression("hurt", 0.55)
	_kill_action_tween()
	var kb_dir: float = -signf(from_dir) * signf(facing) if absf(from_dir) > 0.01 else -1.0
	_ant_vel += kb_dir * 15.0

	if _flash_tw != null and _flash_tw.is_valid():
		_flash_tw.kill()
	_set_flash(1.0)
	_flash_tw = create_tween()
	_flash_tw.tween_method(_set_flash, 1.0, 0.0, HIT_FLASH_DUR).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_IN
	)

	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	var kb_off := Vector2(kb_dir * 18.0, -3.0)
	_tw_p(tw, "_anim_offset", kb_off, HIT_KB_DUR, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_tw_p(tw, "_anim_rot", kb_dir * 0.13, HIT_KB_DUR, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_tw_p(tw, "_anim_scale", Vector2(0.90, 1.08), HIT_KB_DUR, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tw.chain()
	_tw_rest(tw, HIT_BACK_DUR)


func play_ko() -> float:
	_clear_yard_motion()
	_ensure_material()
	_ensure_overlay()
	_is_ko = true
	set_expression("ko", 999.0)
	set_status_look("")
	_kill_action_tween()
	_ant_vel -= 11.0
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	_tw_p(tw, "_anim_rot", deg_to_rad(-20.0), KO_FALL_DUR, Tween.TRANS_QUAD, Tween.EASE_IN)
	_tw_p(tw, "_anim_offset", Vector2(-6.0, 30.0), KO_FALL_DUR, Tween.TRANS_QUAD, Tween.EASE_IN)
	tw.tween_property(self, "_anim_scale", Vector2(1.06, 0.92), KO_FALL_DUR)
	tw.chain().tween_callback(func() -> void:
		if _overlay != null:
			var accent: Color = ColorMix.mix(_element, Color("#ffe45e"), 0.65)
			_overlay.spawn_ko_stars(Vector2(-4.0, 10.0), accent)
	)
	tw.tween_method(_set_dissolve, 0.0, 1.0, KO_DISSOLVE_DUR).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN_OUT
	)
	return KO_FALL_DUR + KO_DISSOLVE_DUR


func play_enter(from_dir: float = 0.0) -> float:
	_ensure_material()
	_ensure_overlay()
	_kill_action_tween()
	_reset_pose_and_ko()
	set_expression("normal", 0.0)
	var start_dir: float = signf(from_dir) * signf(facing) if absf(from_dir) > 0.01 else -1.0
	var start_x: float = start_dir * 130.0
	_anim_offset = Vector2(start_x, 0.0)
	_anim_scale = Vector2(0.92, 1.08)
	_ant_vel -= start_dir * 11.0

	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	tw.tween_method(_step_enter_arc.bind(start_x), 0.0, 1.0, 0.24).set_trans(
		Tween.TRANS_CUBIC
	).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func() -> void:
		_ant_vel += start_dir * 9.0
	)
	tw.tween_property(self, "_anim_offset", Vector2.ZERO, 0.04)
	_tw_p(tw, "_anim_scale", Vector2(1.16, 0.84), 0.04, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tw.tween_property(self, "_anim_rot", 0.0, 0.04)
	tw.chain()
	_tw_p(tw, "_anim_scale", Vector2.ONE, ENTER_DUR - 0.28, Tween.TRANS_BACK, Tween.EASE_OUT)
	return ENTER_DUR


func play_happy(jumps: int = 2) -> void:
	var count: int = clampi(jumps, 1, 5)
	var wake: float = _wake_for_action()
	_wave_left = 0.0
	_wave_angle = 0.0
	set_expression("happy", wake + maxf(1.1, float(count) * 0.34 + 0.35))
	_kill_action_tween()
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
	if wake > 0.0:
		tw.tween_interval(wake)
		tw.chain()
	for i in range(count):
		if i > 0:
			tw.chain()
		tw.tween_callback(func() -> void:
			_ant_vel += 7.5
		)
		_tw_p(tw, "_anim_scale", Vector2(1.12, 0.88), 0.06, Tween.TRANS_QUAD, Tween.EASE_OUT)
		tw.tween_property(self, "_anim_offset", Vector2.ZERO, 0.06)
		tw.chain()
		var peak_y: float = -24.0 if i == 0 else -19.0
		_tw_p(tw, "_anim_offset", Vector2(0.0, peak_y), 0.11, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_tw_p(tw, "_anim_scale", Vector2(0.92, 1.12), 0.11, Tween.TRANS_QUAD, Tween.EASE_OUT)
		tw.chain()
		_tw_p(tw, "_anim_offset", Vector2.ZERO, 0.10, Tween.TRANS_QUAD, Tween.EASE_IN)
		_tw_p(tw, "_anim_scale", Vector2(1.10, 0.90), 0.10, Tween.TRANS_QUAD, Tween.EASE_IN)
	tw.chain()
	_tw_rest(tw, 0.10)
	if _in_yard and _idle_paused:
		tw.pause()


func set_status_look(status_id: String) -> void:
	_ensure_material()
	_ensure_overlay()
	status_look = status_id
	_idle_paused = status_id == "freeze"
	if STATUS_TINTS.has(status_id):
		var spec: Array = STATUS_TINTS[status_id]
		_set_tint(spec[0] as Color, float(spec[1]))
	else:
		_set_tint(Color.WHITE, 0.0)
	if _overlay != null:
		_overlay.set_status(status_id)
	queue_redraw()


func look_at_point(global_pos: Vector2) -> void:
	var lp: Vector2 = to_local(global_pos) if is_inside_tree() else (global_pos - position)
	var delta_v: Vector2 = lp - Vector2(0.0, -26.0)
	var dlen: float = delta_v.length()
	if dlen < 0.001:
		_gaze_target = Vector2.ZERO
		return
	var mag: float = minf(GAZE_MAX_PX, dlen * 0.04)
	var v: Vector2 = (delta_v / dlen) * mag
	v.y = clampf(v.y, -2.2, 2.2)
	if v.length() > GAZE_MAX_PX:
		v = v.normalized() * GAZE_MAX_PX
	_gaze_target = v


func clear_look() -> void:
	_gaze_target = Vector2.ZERO


func set_idle_paused(on: bool) -> void:
	_idle_paused = on
	if _in_yard and _action_tw != null and _action_tw.is_valid():
		if on:
			_action_tw.pause()
		else:
			_action_tw.play()


func _process(delta: float) -> void:
	if data.is_empty() or (_in_yard and _idle_paused):
		return
	var dt: float = minf(delta, 0.05)

	if expr_timer > 0.0:
		expr_timer -= dt
		if expr_timer <= 0.0 and expr != "ko":
			expr = "sleep" if _pose == "sleep" else "normal"

	var gaze_w: float = minf(1.0, dt * 12.0)
	_gaze_cur = _gaze_cur.lerp(_gaze_target, gaze_w)

	if not _idle_paused:
		t += dt
		blink_t -= dt
		if blink_t <= 0.0:
			is_blinking = not is_blinking
			blink_t = 0.13 if is_blinking else randf_range(2.4, 5.2)
		if _in_yard:
			_step_yard(dt)

	_step_antenna_spring(dt)
	if _overlay != null:
		_overlay.step(dt, _anim_offset, _bob_at(t - 0.22))
	queue_redraw()


func _step_antenna_spring(dt: float) -> void:
	if _idle_paused and absf(_ant_vel) < 0.001 and absf(_ant_angle) < 0.001:
		return
	var cur_head_y: float = _bob_at(t - 0.22) + _anim_offset.y + _yard_hop
	if not _spring_primed:
		_spring_primed = true
		_prev_head_y = cur_head_y
		_prev_anim_x = _anim_offset.x
	var head_vy: float = (cur_head_y - _prev_head_y) / maxf(dt, 0.001)
	var body_vx: float = (_anim_offset.x - _prev_anim_x) / maxf(dt, 0.001)
	_prev_head_y = cur_head_y
	_prev_anim_x = _anim_offset.x

	var sway: float = 0.0 if _idle_paused else sin((t - 0.22) * 1.9) * 0.04
	var target_ang: float = clampf(
		-body_vx * 0.0022 + head_vy * 0.0045 + sway, -0.42, 0.42
	)
	var steps: int = 2 if dt > 0.025 else 1
	var sdt: float = dt / float(steps)
	for _s in range(steps):
		var acc: float = (
			(target_ang - _ant_angle) * ANT_SPRING_STIFFNESS - _ant_vel * ANT_SPRING_DAMPING
		)
		_ant_vel += acc * sdt
		_ant_angle += _ant_vel * sdt
	_ant_angle = clampf(_ant_angle, -0.68, 0.68)


func _bob_at(phase_t: float) -> float:
	var awake: float = sin(phase_t * 2.8) * 5.0
	if _doze > 0.0:
		return lerpf(awake, sin(phase_t * 1.55) * 2.1, _doze)
	return awake


func _wake_for_action() -> float:
	if _pose == "sleep" or _doze > 0.0 or expr == "sleep":
		set_pose("stand")
		return POSE_DUR if _sit > 0.0 else 0.0
	return 0.0


func _step_yard(dt: float) -> void:
	_sit = move_toward(_sit, 0.0 if _pose == "stand" else 1.0, dt / POSE_DUR)
	_doze = move_toward(_doze, 1.0 if _pose == "sleep" else 0.0, dt / POSE_DUR)
	_walk_weight = move_toward(_walk_weight, 1.0 if _walk_speed > 0.0 else 0.0, dt * 8.0)
	if _walk_speed > 0.0:
		_walk_phase = fposmod(_walk_phase + dt * TAU * 1.8 * _walk_speed, TAU)
	_stride = sin(_walk_phase) * _walk_weight
	_yard_hop = -7.5 * _stride * _stride
	if _wave_delay > 0.0:
		_wave_delay = maxf(_wave_delay - dt, 0.0)
	elif _wave_left > 0.0:
		_wave_left = maxf(_wave_left - dt, 0.0)
		var age: float = _wave_duration - _wave_left
		var rise: float = smoothstep(0.0, minf(_wave_duration * 0.4, 0.16), minf(age, _wave_left))
		_wave_angle = (1.97 + sin(age * TAU * 3.1) * 0.37) * rise


func _clear_yard_motion() -> void:
	if not _in_yard:
		return
	_in_yard = false
	_pose = "stand"
	_sit = 0.0
	_doze = 0.0
	_walk_speed = 0.0
	_walk_weight = 0.0
	_walk_phase = 0.0
	_stride = 0.0
	_yard_hop = 0.0
	_wave_left = 0.0
	_wave_delay = 0.0
	_wave_angle = 0.0
	if expr == "sleep":
		set_expression("normal", 0.0)


func _step_enter_arc(u: float, start_x: float) -> void:
	_anim_offset = Vector2(lerpf(start_x, 0.0, u), -32.0 * sin(u * PI))
	_anim_rot = (1.0 - u) * signf(start_x) * -0.10


func _draw() -> void:
	if _extras.is_empty():
		return
	var bob_body: float = _bob_at(t)
	var bob_head: float = _bob_at(t - 0.12)
	var bob_ears: float = _bob_at(t - 0.22)
	var bob_tail: float = _bob_at(t - 0.30)
	var breath_y: float = 1.0 + sin(t * 2.2) * 0.03
	if _in_yard:
		var doze: float = smoothstep(0.0, 1.0, _doze)
		breath_y = lerpf(breath_y, 1.0 + sin(t * 1.55) * 0.066, doze)
	var breath := Vector2(1.0 / breath_y, breath_y)

	var air_sc: float = clampf(1.0 + (_anim_offset.y + _yard_hop) * 0.008, 0.65, 1.05)
	var sh_rad := Vector2(44.0 * air_sc, 9.0 * air_sc)
	_draw_ellipse(Vector2(_anim_offset.x, 92.0), sh_rad, Color(0.08, 0.03, 0.15, 0.32))
	var rig_xf: Transform2D = _rig_transform()
	if _glow != null:
		_glow.pose(rig_xf, t, bob_body, _ko_dissolve)
	draw_set_transform_matrix(rig_xf)
	_draw_rear(bob_body, bob_tail)
	_draw_body(bob_body, breath, rig_xf)
	_draw_head(rig_xf, bob_head, bob_ears)
	_draw_front(rig_xf, bob_head, bob_ears)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _rig_transform() -> Transform2D:
	# Action transform pivots at ground level; the yard pose is composed inside it.
	var pivot := Vector2(0.0, 90.0)
	var xf: Transform2D = Transform2D(_anim_rot, _anim_offset + pivot).scaled_local(_anim_scale)
	if _in_yard:
		var sit: float = smoothstep(0.0, 1.0, _sit)
		var doze: float = smoothstep(0.0, 1.0, _doze)
		var tilt: float = _stride * 0.075 + doze * 0.115
		xf *= Transform2D(tilt, Vector2(_stride * 2.7, _yard_hop)).scaled_local(
			Vector2(1.0 + sit * 0.06, 1.0 - sit * 0.15 - doze * 0.045)
		)
	return xf.translated_local(-pivot)


func _draw_rear(bob: float, tail_bob: float) -> void:
	if _extras["ring"]:
		_draw_rune_ring(Vector2(0.0, -52.0 + bob * 0.48))
	if "tentacles" in _muts:
		var drift: float = cos(t * 2.5) * 8.0
		for sgn: float in SIDES:
			_shape.p5[0] = Vector2(sgn * 18, 28 + bob)
			_shape.p5[1] = Vector2(sgn * 62, 16 + tail_bob + sin(t * 3.0 + sgn) * 8.0)
			_shape.p5[2] = Vector2(sgn * 84, 46 + tail_bob + drift)
			_shape.p5[3] = Vector2(sgn * 56, 44 + tail_bob)
			_shape.p5[4] = Vector2(sgn * 22, 46 + bob)
			_shape.polygon(self, _shape.p5, Color("#261339"), Color("#ac70e7"), 2.0)
	match _extras["back"]:
		"wings":
			_draw_wings(bob)
		"cloak":
			_draw_cape(bob, tail_bob)
	var tail_sw: float = sin((t - 0.30) * 3.4) * 9.0
	_draw_tail(1.0, bob, tail_bob, tail_sw)
	if "twin_tail" in _muts:
		_draw_tail(-1.0, bob, tail_bob, -tail_sw)
	if "crystal_spikes" in _muts:
		for sgn: float in SIDES:
			_shape.p5[0] = Vector2(sgn * 22, 6 + bob)
			_shape.p5[1] = Vector2(sgn * 48, -16 + bob)
			_shape.p5[2] = Vector2(sgn * 34, 16 + bob)
			_shape.p5[3] = Vector2(sgn * 54, 6 + bob)
			_shape.p5[4] = Vector2(sgn * 30, 26 + bob)
			_shape.polygon(self, _shape.p5, Color("#7ce8ff"), Color("#1c7ed6"), 2.0)


func _draw_rune_ring(center: Vector2) -> void:
	const RADIUS: float = 42.0
	var phase: float = t * 0.42 + PI
	draw_arc(center, RADIUS, phase, phase + TAU * 0.86, 36, Color(_ring_color, 0.72), 1.55, true)
	for i: int in 3:
		var dir: Vector2 = Vector2.from_angle(phase + 0.22 + float(i) * 2.32)
		var stone: Vector2 = center + dir * RADIUS
		draw_line(stone - dir * 2.8, stone + dir * 2.8, _ring_color, 2.4, true)


func _draw_wings(bob: float) -> void:
	var flap: float = sin((t - 0.18) * 4.5) * 10.0
	var bat: bool = _extras["wing_key"] == "bat_flame"
	for sgn: float in SIDES:
		_shape.p6[0] = Vector2(sgn * 20, 10 + bob)
		_shape.p6[1] = Vector2(sgn * 84, -36 + bob - flap)
		_shape.p6[2] = Vector2(sgn * 92, 2 + bob - flap * 0.5)
		_shape.p6[3] = Vector2(sgn * 72, (12.0 if bat else 23.0) + bob)
		_shape.p6[4] = Vector2(sgn * 65, 40 + bob + flap * 0.3)
		_shape.p6[5] = Vector2(sgn * 24, 34 + bob)
		_shape.polygon(self, _shape.p6, _wing_fill, _wing_trim, 2.2)
		_shape.p3[0] = Vector2(sgn * 26, 21 + bob)
		_shape.p3[1] = Vector2(sgn * 78, -23 + bob - flap * 0.78)
		_shape.p3[2] = Vector2(sgn * 60, 15 + bob)
		draw_colored_polygon(_shape.p3, Color(_wing_trim, 0.34))
		if bat:
			draw_line(_shape.p3[2], _shape.p6[3], Color(_wing_trim, 0.62), 1.4, true)


func _draw_cape(bob: float, tail_bob: float) -> void:
	var hem: float = 84.0 + tail_bob * 0.5
	_shape.p5[0] = Vector2(-26, 4 + bob)
	_shape.p5[1] = Vector2(26, 4 + bob)
	_shape.p5[2] = Vector2(54, hem)
	_shape.p5[3] = Vector2(0, hem + 8)
	_shape.p5[4] = Vector2(-54, hem)
	_shape.polygon(self, _shape.p5, _cape_fill, INK, 2.5)
	for sgn: float in SIDES:
		draw_line(
			Vector2(sgn * 45, hem - 5), Vector2(0, hem + 1.5), Color("#ffe1a0"), 1.8, true
		)


func _draw_tail(sgn: float, bob: float, tail_bob: float, sw: float) -> void:
	_shape.p5[0] = Vector2(sgn * 22, 42 + bob)
	_shape.p5[1] = Vector2(sgn * 62, 30 + tail_bob + sw)
	_shape.p5[2] = Vector2(sgn * 70, 62 + tail_bob + sw)
	_shape.p5[3] = Vector2(sgn * 44, 72 + tail_bob)
	_shape.p5[4] = Vector2(sgn * 24, 56 + bob)
	_shape.polygon(self, _shape.p5, _fur_b, INK, 2.4)


func _draw_body(bob: float, breath: Vector2, rig_xf: Transform2D) -> void:
	var sit: float = smoothstep(0.0, 1.0, _sit) if _in_yard else 0.0
	if not _in_yard:
		for sgn: float in SIDES:
			_draw_pill(Vector2(sgn * 18, 66 + bob * 0.45), Vector2(14, 24))
	elif sit == 0.0:
		for sgn: float in SIDES:
			var lift: float = maxf(0.0, sgn * _stride)
			var foot: Vector2 = TubbyRigDraw.yard_foot(self, sgn, sit, bob)
			_draw_pill(foot + Vector2(0.0, -lift * 8.0), Vector2(14, 24))
	_shape.outlined_ellipse(self, Vector2(0, 38 + bob), Vector2(34, 36) * breath, _fur, INK, 2.8, true)
	if _pattern:
		_draw_ellipse(Vector2(12 * breath.x, 42 + bob), Vector2(16, 26) * breath, Color(_fur2, 0.35))
	if _bands:
		var bx1: float = 28.0 * breath.x
		var bx2: float = 30.0 * breath.x
		draw_line(Vector2(-bx1, 22 + bob), Vector2(bx1, 12 + bob), Color("#f5f0f7"), 5.5, true)
		draw_line(Vector2(-bx2, 56 + bob), Vector2(bx2, 48 + bob), Color("#f5f0f7"), 5.5, true)
	TubbyRigDraw.draw_tv_screen(
		self, Vector2(0, 38 + bob), _tv, _fur2, INK, breath, _extras["shine"]
	)
	var arm_w: float = sin(t * 3.0) * 4.0
	var arm_x: float = 36.0 * (0.5 + 0.5 * breath.x)
	if _in_yard:
		TubbyRigDraw.draw_yard_paws(self, rig_xf, bob, sit, arm_x)
		return
	for sgn: float in SIDES:
		_draw_pill(Vector2(sgn * arm_x, 28 + bob - sgn * arm_w), Vector2(11, 20))
	if "claws" in _muts:
		for sgn: float in SIDES:
			var cx: float = sgn * (arm_x + 2.0)
			var cy: float = 44.0 + bob - sgn * arm_w
			draw_line(Vector2(cx - 5, cy), Vector2(cx - 8, cy + 9), Color("#ff2a5f"), 2.8, true)
			draw_line(Vector2(cx, cy + 2), Vector2(cx, cy + 11), Color("#ff2a5f"), 2.8, true)
			draw_line(Vector2(cx + 5, cy), Vector2(cx + 8, cy + 9), Color("#ff2a5f"), 2.8, true)


func _draw_head(rig_xf: Transform2D, bob_head: float, bob_ears: float) -> void:
	draw_set_transform_matrix(rig_xf * Transform2D(_ant_angle, Vector2(0.0, -68.0 + bob_ears)))
	TubbyRigDraw.draw_antenna(self, _ant, _ant_color, INK)
	draw_set_transform_matrix(rig_xf)
	var ear_tw: float = sin((t - 0.22) * 2.2) * 3.0
	for sgn: float in SIDES:
		_shape.p4[0] = Vector2(sgn * 26, -42 + bob_head)
		_shape.p4[1] = Vector2(sgn * 58, -68 + bob_ears + ear_tw * sgn)
		_shape.p4[2] = Vector2(sgn * 48, -22 + bob_ears)
		_shape.p4[3] = Vector2(sgn * 24, -24 + bob_head)
		_shape.polygon(self, _shape.p4, _fur_b, INK, 2.5)
		_shape.p3[0] = Vector2(sgn * 30, -40 + bob_head)
		_shape.p3[1] = Vector2(sgn * 49, -58 + bob_ears + ear_tw * sgn)
		_shape.p3[2] = Vector2(sgn * 42, -28 + bob_ears)
		draw_colored_polygon(_shape.p3, _inner_ear)
	_shape.outlined_ellipse(self, Vector2(0, -30 + bob_head), Vector2(44, 40), _fur, INK, 2.8, true)
	_shape.ellipse(self, Vector2(-34.5, -49 + bob_head), Vector2(2.9, 7.8), _highlight, 0.5)
	_draw_ellipse_ol(Vector2(0, -24 + bob_head), Vector2(34, 30), _skin, INK, 2.0)
	_draw_ellipse(Vector2(-20, -14 + bob_head), Vector2(6.5, 3.5), Color(1.0, 0.45, 0.65, 0.45))
	_draw_ellipse(Vector2(20, -14 + bob_head), Vector2(6.5, 3.5), Color(1.0, 0.45, 0.65, 0.45))
	var gaze: Vector2 = _gaze_cur + Vector2(1.7, 0.0) if _in_yard else _gaze_cur
	TubbyRigDraw.draw_eyes(self, Vector2(0, -26 + bob_head), _eye, _spooky, _starry, gaze)
	draw_set_transform_matrix(rig_xf.translated_local(Vector2(0, bob_head)))
	_shape.polygon(self, _bangs, _hair, INK, 2.2)
	draw_set_transform_matrix(rig_xf)
	if _extras["hat"]:
		var brim_y: float = -64.0 + bob_ears
		_draw_box(Rect2(-26, brim_y - 22, 52, 22), Color.WHITE, INK, 2.4)
		draw_circle(Vector2(-12, -76 + bob_ears), 6.0, INK)
		draw_circle(Vector2(10, -79 + bob_ears), 7.0, INK)
		draw_circle(Vector2(2, -69 + bob_ears), 5.0, INK)
		_draw_ellipse_ol(Vector2(0, brim_y), Vector2(34, 6), Color.WHITE, INK, 2.2)


func _draw_front(rig_xf: Transform2D, bob_head: float, bob_ears: float) -> void:
	if "horns" in _muts:
		for sgn: float in SIDES:
			_shape.p4[0] = Vector2(sgn * 18, -60 + bob_head)
			_shape.p4[1] = Vector2(sgn * 34, -84 + bob_ears)
			_shape.p4[2] = Vector2(sgn * 22, -88 + bob_ears)
			_shape.p4[3] = Vector2(sgn * 10, -64 + bob_head)
			_shape.polygon(self, _shape.p4, Color("#24122e"), _fur2, 2.2)
	if "eyes3" in _muts:
		var eye_pos := Vector2(0, -44 + bob_head)
		if expr == "sleep":
			draw_arc(eye_pos, 6.0, 0.25, PI - 0.25, 10, INK, 2.0, true)
		else:
			_draw_ellipse_ol(eye_pos, Vector2(8, 5), Color("#140b24"), INK, 1.6)
			draw_circle(eye_pos + _gaze_cur * 0.5, 3.2, Color("#00f0ff"))
	if "halo_glitch" in _muts:
		var hy: float = -92.0 + bob_ears + sin(t * 3.5) * 3.0
		draw_arc(Vector2(0, hy), 26.0, 0.0, TAU, 32, Color("#00f0ff"), 3.2, true)
		draw_arc(Vector2(2, hy + 2), 26.0, 0.4, TAU - 0.8, 28, Color("#ff2bd6"), 2.2, true)
	if "pumpkin" in _muts:
		var pp := Vector2(64, -36 + bob_ears + sin(t * 3.2) * 7.0)
		_draw_ellipse_ol(pp, Vector2(15, 13), Color("#ff7b1c"), INK, 2.2)
		draw_line(pp + Vector2(0, -13), pp + Vector2(4, -20), Color("#2fb35a"), 3.0, true)
		draw_circle(pp + Vector2(-5, -2), 2.5, Color("#ffe45e"))
		draw_circle(pp + Vector2(5, -2), 2.5, Color("#ffe45e"))
		draw_line(pp + Vector2(-6, 5), pp + Vector2(6, 5), Color("#ffe45e"), 2.2, true)
	if "custard_aura" in _muts:
		for i: int in 4:
			var a: float = t * 2.0 + float(i) * 1.57
			draw_circle(Vector2(cos(a) * 58, 10 + sin(a) * 44), 5.0, Color("#ff74b7"))
	if _extras["crown"]:
		var crown_pos := Vector2(19.0, -67.0 + bob_ears + sin(t * 3.0) * 1.7)
		draw_set_transform_matrix(rig_xf * Transform2D(0.14, crown_pos))
		_shape.polygon(self, _crown, Color("#ffd45f"), INK, 2.2)
		draw_line(Vector2(-9, -3.5), Vector2(9, -3.5), Color("#cb792b"), 1.7, true)
		draw_line(Vector2(0, -12), Vector2(0, -7), Color("#fff2bd"), 2.8, true)


func _draw_ellipse(c: Vector2, rad: Vector2, col: Color) -> void:
	_shape.ellipse(self, c, rad, col)


func _draw_ellipse_ol(c: Vector2, rad: Vector2, col: Color, ol: Color, w: float) -> void:
	_shape.outlined_ellipse(self, c, rad, col, ol, w)


func _draw_pill(c: Vector2, rad: Vector2) -> void:
	_shape.outlined_ellipse(self, c, rad, _fur, INK, 2.4, true)


func _draw_box(r: Rect2, col: Color, ol: Color, w: float) -> void:
	draw_rect(r, col)
	_stroke_box(r, ol, w)


func _stroke_box(r: Rect2, ol: Color, w: float) -> void:
	_shape.p4[0] = r.position
	_shape.p4[1] = Vector2(r.end.x, r.position.y)
	_shape.p4[2] = r.end
	_shape.p4[3] = Vector2(r.position.x, r.end.y)
	_shape.outline(self, _shape.p4, ol, w)


func _ensure_material() -> void:
	if _flash_mat != null:
		return
	if _sh_flash == null and ResourceLoader.exists(SH_FLASH_PATH):
		_sh_flash = load(SH_FLASH_PATH) as Shader
	if _sh_flash != null:
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = _sh_flash
		material = _flash_mat


func _ensure_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	_overlay = RigOverlay2D.new()
	_overlay.name = "RigOverlay2D"
	_overlay.z_index = 2
	add_child(_overlay)


func _reset_pose_and_ko() -> void:
	_clear_yard_motion()
	_is_ko = false
	_anim_offset = Vector2.ZERO
	_anim_scale = Vector2.ONE
	_anim_rot = 0.0
	_set_dissolve(0.0)
	if _overlay != null:
		_overlay.clear_ko_stars()


func _kill_action_tween() -> void:
	if _action_tw != null and _action_tw.is_valid():
		_action_tw.kill()
	_action_tw = null


func _kill_tweens() -> void:
	_kill_action_tween()
	if _flash_tw != null and _flash_tw.is_valid():
		_flash_tw.kill()
	_flash_tw = null


func _set_flash(v: float) -> void:
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", clampf(v, 0.0, 1.0))


func _set_tint(col: Color, amount: float) -> void:
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("tint_color", col)
		_flash_mat.set_shader_parameter("tint_amount", clampf(amount, 0.0, 1.0))


func _set_dissolve(v: float) -> void:
	_ko_dissolve = clampf(v, 0.0, 1.0)
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("dissolve_amount", _ko_dissolve)
	queue_redraw()


func _tw_p(
	tw: Tween, prop: NodePath, val: Variant, dur: float,
	trans: Tween.TransitionType, ease_t: Tween.EaseType
) -> void:
	tw.tween_property(self, prop, val, dur).set_trans(trans).set_ease(ease_t)


func _tw_rest(tw: Tween, dur: float) -> void:
	_tw_p(tw, "_anim_offset", Vector2.ZERO, dur, Tween.TRANS_BACK, Tween.EASE_OUT)
	_tw_p(tw, "_anim_scale", Vector2.ONE, dur, Tween.TRANS_BACK, Tween.EASE_OUT)
	_tw_p(tw, "_anim_rot", 0.0, dur, Tween.TRANS_BACK, Tween.EASE_OUT)
