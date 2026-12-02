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

const STATUS_TINTS: Dictionary = {
	"burn": [Color("#ff5a1f"), 0.28], "freeze": [Color("#7fd8ff"), 0.36],
	"stun": [Color("#ffe45e"), 0.14], "curse": [Color("#9b5cff"), 0.34],
}

static var _sh_flash: Shader = null

var data: Dictionary = {}
var t: float = 0.0
var blink_t: float = 2.5
var is_blinking: bool = false
var expr: String = "normal" # normal, happy, hurt, ko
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
var _ellipse_pts: PackedVector2Array = PackedVector2Array()
var _ellipse_closed: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	_phase_init = true
	t = randf() * TAU
	blink_t = randf_range(2.2, 4.8)
	_ellipse_pts.resize(28)
	_ellipse_closed.resize(29)


func _ready() -> void:
	_ensure_material()
	_ensure_overlay()


func _exit_tree() -> void:
	_kill_tweens()


func setup(p: Dictionary, p_scale: float = 1.0, p_facing: float = 1.0) -> void:
	data = p
	rig_scale = p_scale
	facing = 1.0 if p_facing >= 0.0 else -1.0
	scale = Vector2(rig_scale * facing, rig_scale)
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


func set_expression(e: String, dur: float = 0.8) -> void:
	expr = e
	expr_timer = dur
	if e != "ko":
		_is_ko = false
	queue_redraw()


func play_attack(crit: bool = false) -> float:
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
			var accent: Color = Color("#ffe45e")
			if not data.is_empty():
				var e1: int = clampi(int(data.get("e1", 0)), 0, GameData.ELEMENTS.size() - 1)
				accent = Color(str(GameData.ELEMENTS[e1]["c"])).lerp(Color("#ffe45e"), 0.65)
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
	set_expression("happy", maxf(1.1, float(count) * 0.34 + 0.35))
	_kill_action_tween()
	var tw: Tween = create_tween()
	_action_tw = tw
	tw.set_parallel(true)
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


func _process(delta: float) -> void:
	if data.is_empty():
		return
	var dt: float = minf(delta, 0.05)

	if expr_timer > 0.0:
		expr_timer -= dt
		if expr_timer <= 0.0 and expr != "ko":
			expr = "normal"

	var gaze_w: float = minf(1.0, dt * 12.0)
	_gaze_cur = _gaze_cur.lerp(_gaze_target, gaze_w)

	if not _idle_paused:
		t += dt
		blink_t -= dt
		if blink_t <= 0.0:
			is_blinking = not is_blinking
			blink_t = 0.13 if is_blinking else randf_range(2.4, 5.2)

	_step_antenna_spring(dt)
	if _overlay != null:
		_overlay.step(dt, _anim_offset, _bob_at(t - 0.22))
	queue_redraw()


func _step_antenna_spring(dt: float) -> void:
	if _idle_paused and absf(_ant_vel) < 0.001 and absf(_ant_angle) < 0.001:
		return
	var cur_head_y: float = _bob_at(t - 0.22) + _anim_offset.y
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
	return sin(phase_t * 2.8) * 5.0


func _step_enter_arc(u: float, start_x: float) -> void:
	_anim_offset = Vector2(lerpf(start_x, 0.0, u), -32.0 * sin(u * PI))
	_anim_rot = (1.0 - u) * signf(start_x) * -0.10


func _draw() -> void:
	if data.is_empty():
		return
	var bob_body: float = _bob_at(t)
	var bob_head: float = _bob_at(t - 0.12)
	var bob_ears: float = _bob_at(t - 0.22)
	var bob_tail: float = _bob_at(t - 0.30)
	var breath_y: float = 1.0 + sin(t * 2.2) * 0.03
	var breath_x: float = 1.0 / breath_y
	var wing_flap: float = sin((t - 0.18) * 4.5) * 10.0
	var tail_sw: float = sin((t - 0.30) * 3.4) * 9.0
	var fur: Color = Color(str(data.get("fur", "#7c3aed")))
	var fur2: Color = Color(str(data.get("fur2", "#00e5ff")))
	var hair: Color = Color(str(data.get("hair", "#7c3aed")))
	var eye_c: Color = Color(str(data.get("eye", "#3b82f6")))
	var skin: Color = Color(str(data.get("skin", "#ffe8dc")))
	var ol := Color("#231338")
	var tier: int = int(data.get("tier", 0))
	var rar: int = int(data.get("rar", 1))
	var sup: bool = bool(data.get("supreme", false))
	var spooky: bool = bool(data.get("spooky", false))
	var muts: Array = data.get("muts", [])
	var wings: String = str(data.get("wings", "none"))

	# Ground shadow (stays on floor while rig jumps)
	var air_sc: float = clampf(1.0 + _anim_offset.y * 0.008, 0.65, 1.05)
	var sh_rad := Vector2(44.0 * air_sc, 9.0 * air_sc)
	_draw_ellipse(Vector2(_anim_offset.x, 92.0), sh_rad, Color(0.08, 0.03, 0.15, 0.32))
	# Whole-rig action transform pivoted at feet (0, 90)
	var pivot := Vector2(0.0, 90.0)
	var rig_xf: Transform2D = (
		Transform2D(0.0, _anim_offset + pivot) * Transform2D(_anim_rot, Vector2.ZERO)
		* Transform2D.IDENTITY.scaled(_anim_scale) * Transform2D(0.0, -pivot)
	)
	draw_set_transform_matrix(rig_xf)
	# 1. Legendary / Supreme Rotating Magic Rune Ring
	if tier >= 3 or rar >= 4:
		var r_rad: float = 82.0 if (tier == 4 or sup) else 68.0
		var e1: int = clampi(int(data.get("e1", 0)), 0, GameData.ELEMENTS.size() - 1)
		var rc1: Color = fur2 if sup else Color(str(GameData.ELEMENTS[e1]["c"]))
		var rc2 := Color("#ffd23f")
		var rc := Vector2(0.0, -10.0 + bob_body * 0.4)
		draw_arc(rc, r_rad, t * 0.7, t * 0.7 + TAU * 0.82, 48, Color(rc1, 0.65), 3.0, true)
		if tier == 4 or sup:
			draw_arc(rc, r_rad - 12.0, -t * 0.9, -t * 0.9 + TAU * 0.75, 42, Color(rc2, 0.55), 2.2, true)
		for i in range(4 if (tier == 4 or sup) else 2):
			var ang: float = t * 1.2 + float(i) * PI * 0.5
			var op := rc + Vector2(cos(ang) * r_rad, sin(ang) * r_rad)
			draw_circle(op, 7.0, Color(rc1, 0.35))
			draw_circle(op, 4.2, rc2 if i % 2 == 0 else rc1)
	# 2. Shadow Tentacles Mutation (behind body)
	if "tentacles" in muts:
		for sgn: float in [-1.0, 1.0]:
			var pts := PackedVector2Array([
				Vector2(sgn * 18, 28 + bob_body),
				Vector2(sgn * 62, 16 + bob_tail + sin(t * 3.0 + sgn) * 8.0),
				Vector2(sgn * 84, 46 + bob_tail + cos(t * 2.5) * 8.0),
				Vector2(sgn * 56, 44 + bob_tail), Vector2(sgn * 22, 46 + bob_body)
			])
			draw_colored_polygon(pts, Color("#1a0e2e"))
			draw_polyline(pts, Color("#a855f7"), 2.2, true)

	# 3. Wings
	if wings != "none" or "wings_bat" in muts or tier >= 3:
		var wkey: String = "bat_flame" if "wings_bat" in muts else wings
		var wpal: Array = TubbyRigDraw.WING_PALETTES.get(wkey, [fur2, fur.lightened(0.25)])
		var wc1: Color = wpal[0]
		var wc2: Color = wpal[1]
		for sgn: float in [-1.0, 1.0]:
			var w_pts := PackedVector2Array([
				Vector2(sgn * 20, 10 + bob_body), Vector2(sgn * 84, -36 + bob_body - wing_flap),
				Vector2(sgn * 94, 4 + bob_body - wing_flap * 0.5), Vector2(sgn * 74, 24 + bob_body),
				Vector2(sgn * 64, 40 + bob_body + wing_flap * 0.3), Vector2(sgn * 24, 34 + bob_body)
			])
			draw_colored_polygon(w_pts, wc1)
			draw_polyline(w_pts, wc2, 2.8, true)
			var inner := PackedVector2Array([
				Vector2(sgn * 26, 14 + bob_body),
				Vector2(sgn * 68, -18 + bob_body - wing_flap * 0.8),
				Vector2(sgn * 62, 18 + bob_body),
			])
			draw_colored_polygon(inner, Color(wc2.r, wc2.g, wc2.b, 0.65))

	# 4. Royal Cape
	if tier >= 3 or sup:
		var cape := PackedVector2Array([
			Vector2(-26, 4 + bob_body), Vector2(26, 4 + bob_body),
			Vector2(54, 84 + bob_tail * 0.5), Vector2(0, 92 + bob_tail * 0.5),
			Vector2(-54, 84 + bob_tail * 0.5)
		])
		draw_colored_polygon(cape, fur2.darkened(0.45))
		draw_polyline(cape, ol, 2.5, true)
		draw_line(
			Vector2(-46, 78 + bob_tail * 0.5), Vector2(46, 78 + bob_tail * 0.5),
			Color("#ffd23f"), 3.2, true
		)

	# 5. Fluffy Tail (+ Twin Tail mutation) — phase lag t - 0.30
	var tail_pts := PackedVector2Array([
		Vector2(22, 42 + bob_body), Vector2(62, 30 + bob_tail + tail_sw),
		Vector2(70, 62 + bob_tail + tail_sw), Vector2(44, 72 + bob_tail),
		Vector2(24, 56 + bob_body)
	])
	draw_colored_polygon(tail_pts, hair)
	draw_polyline(tail_pts, ol, 2.4, true)
	if "twin_tail" in muts:
		var tt := PackedVector2Array([
			Vector2(-22, 42 + bob_body), Vector2(-62, 30 + bob_tail - tail_sw),
			Vector2(-70, 62 + bob_tail - tail_sw), Vector2(-44, 72 + bob_tail),
			Vector2(-24, 56 + bob_body)
		])
		draw_colored_polygon(tt, fur2)
		draw_polyline(tt, ol, 2.4, true)

	# 6. Crystal Spikes Mutation
	if "crystal_spikes" in muts:
		for sgn: float in [-1.0, 1.0]:
			var spk := PackedVector2Array([
				Vector2(sgn * 22, 6 + bob_body), Vector2(sgn * 48, -16 + bob_body),
				Vector2(sgn * 34, 16 + bob_body), Vector2(sgn * 54, 6 + bob_body),
				Vector2(sgn * 30, 26 + bob_body)
			])
			draw_colored_polygon(spk, Color("#7ce8ff"))
			draw_polyline(spk, Color("#1c7ed6"), 2.0, true)
	# 7. Plush Legs & Breathing Torso Onesie
	_draw_pill(Vector2(-18, 66 + bob_body * 0.45), Vector2(14, 24), fur, ol)
	_draw_pill(Vector2(18, 66 + bob_body * 0.45), Vector2(14, 24), fur, ol)
	var torso_rad := Vector2(34.0 * breath_x, 36.0 * breath_y)
	_draw_ellipse_ol(Vector2(0, 38 + bob_body), torso_rad, fur, ol, 2.8)
	if int(data.get("pat", 0)) > 0:
		var pat_r := Vector2(16 * breath_x, 26 * breath_y)
		_draw_ellipse(Vector2(12 * breath_x, 42 + bob_body), pat_r, Color(fur2, 0.35))
	if int(data.get("v", 0)) == 3 or str(data.get("tv", "")) == "cracked_fire":
		var bx1: float = 28.0 * breath_x
		var bx2: float = 30.0 * breath_x
		draw_line(Vector2(-bx1, 22 + bob_body), Vector2(bx1, 12 + bob_body), Color("#f5f0f7"), 5.5, true)
		draw_line(Vector2(-bx2, 56 + bob_body), Vector2(bx2, 48 + bob_body), Color("#f5f0f7"), 5.5, true)
	# 8. Glowing Belly TV Screen (breathes subtly with torso)
	var tv_st: String = str(data.get("tv", "classic"))
	TubbyRigDraw.draw_tv_screen(
		self, Vector2(0, 38 + bob_body), tv_st, fur2, ol, Vector2(breath_x, breath_y)
	)
	# 9. Plush Arms (+ Claws mutation)
	var arm_w: float = sin(t * 3.0) * 4.0
	var arm_x: float = 36.0 * (0.5 + 0.5 * breath_x)
	_draw_pill(Vector2(-arm_x, 28 + bob_body + arm_w), Vector2(11, 20), fur, ol)
	_draw_pill(Vector2(arm_x, 28 + bob_body - arm_w), Vector2(11, 20), fur, ol)
	if "claws" in muts:
		for sgn: float in [-1.0, 1.0]:
			var cx: float = sgn * (arm_x + 2.0)
			var cy: float = 44.0 + bob_body + (arm_w if sgn < 0 else -arm_w)
			draw_line(Vector2(cx - 5, cy), Vector2(cx - 8, cy + 9), Color("#ff2a5f"), 2.8, true)
			draw_line(Vector2(cx, cy + 2), Vector2(cx, cy + 11), Color("#ff2a5f"), 2.8, true)
			draw_line(Vector2(cx + 5, cy), Vector2(cx + 8, cy + 9), Color("#ff2a5f"), 2.8, true)
	# 10. Teletubby Antenna on damped spring (phase lag t - 0.22)
	draw_set_transform_matrix(rig_xf * Transform2D(_ant_angle, Vector2(0.0, -68.0 + bob_ears)))
	TubbyRigDraw.draw_antenna(
		self, Vector2.ZERO, str(data.get("ant", "triangle")), fur2 if sup else fur, ol
	)
	draw_set_transform_matrix(rig_xf)
	# 11. Fluffy Anime Ears (phase lag t - 0.22)
	var ear_tw: float = sin((t - 0.22) * 2.2) * 3.0
	for sgn: float in [-1.0, 1.0]:
		var e_pts := PackedVector2Array([
			Vector2(sgn * 26, -42 + bob_head), Vector2(sgn * 58, -68 + bob_ears + ear_tw * sgn),
			Vector2(sgn * 48, -22 + bob_ears), Vector2(sgn * 24, -24 + bob_head)
		])
		draw_colored_polygon(e_pts, fur)
		draw_polyline(e_pts, ol, 2.5, true)
		var e_in := PackedVector2Array([
			Vector2(sgn * 30, -40 + bob_head), Vector2(sgn * 49, -58 + bob_ears + ear_tw * sgn),
			Vector2(sgn * 42, -28 + bob_ears)
		])
		draw_colored_polygon(e_in, skin.lerp(Color("#ff8fb5"), 0.4))
	# 12. Head Hood, Face & Lush Anime Hair (phase lag t - 0.12)
	_draw_ellipse_ol(Vector2(0, -30 + bob_head), Vector2(44, 40), fur, ol, 2.8)
	_draw_ellipse_ol(Vector2(0, -24 + bob_head), Vector2(34, 30), skin, ol, 2.0)
	_draw_ellipse(Vector2(-20, -14 + bob_head), Vector2(6.5, 3.5), Color(1.0, 0.45, 0.65, 0.45))
	_draw_ellipse(Vector2(20, -14 + bob_head), Vector2(6.5, 3.5), Color(1.0, 0.45, 0.65, 0.45))
	TubbyRigDraw.draw_eyes(
		self, Vector2(0, -26 + bob_head), eye_c, spooky, tier >= 3 or sup, _gaze_cur
	)
	var bangs := PackedVector2Array([
		Vector2(-38, -32 + bob_head), Vector2(-28, -62 + bob_head), Vector2(0, -68 + bob_head),
		Vector2(28, -62 + bob_head), Vector2(38, -32 + bob_head), Vector2(22, -46 + bob_head),
		Vector2(12, -34 + bob_head), Vector2(0, -48 + bob_head), Vector2(-12, -34 + bob_head),
		Vector2(-22, -46 + bob_head)
	])
	draw_colored_polygon(bangs, hair)
	draw_polyline(bangs, ol, 2.2, true)
	# 13. Cow-Print Hat
	if bool(data.get("hat", false)):
		var hb := Rect2(-26, -86 + bob_ears, 52, 22)
		draw_rect(hb, Color.WHITE, true)
		draw_rect(hb, ol, false, 2.4)
		draw_circle(Vector2(-12, -76 + bob_ears), 6.0, ol)
		draw_circle(Vector2(10, -79 + bob_ears), 7.0, ol)
		draw_circle(Vector2(2, -69 + bob_ears), 5.0, ol)
		_draw_ellipse_ol(Vector2(0, -64 + bob_ears), Vector2(34, 6), Color.WHITE, ol, 2.2)
	# 14. Front Mutations & Supreme Crown
	if "horns" in muts:
		for sgn: float in [-1.0, 1.0]:
			var hp := PackedVector2Array([
				Vector2(sgn * 18, -60 + bob_head), Vector2(sgn * 34, -84 + bob_ears),
				Vector2(sgn * 22, -88 + bob_ears), Vector2(sgn * 10, -64 + bob_head)
			])
			draw_colored_polygon(hp, Color("#24122e"))
			draw_polyline(hp, fur2, 2.2, true)
	if "eyes3" in muts:
		_draw_ellipse_ol(Vector2(0, -44 + bob_head), Vector2(8, 5), Color("#140b24"), ol, 1.6)
		draw_circle(Vector2(0, -44 + bob_head) + _gaze_cur * 0.5, 3.2, Color("#00f0ff"))
	if "halo_glitch" in muts:
		var hy: float = -92.0 + bob_ears + sin(t * 3.5) * 3.0
		draw_arc(Vector2(0, hy), 26.0, 0.0, TAU, 32, Color("#00f0ff"), 3.2, true)
		draw_arc(Vector2(2, hy + 2), 26.0, 0.4, TAU - 0.8, 28, Color("#ff2bd6"), 2.2, true)
	if "pumpkin" in muts:
		var pp := Vector2(64, -36 + bob_ears + sin(t * 3.2) * 7.0)
		_draw_ellipse_ol(pp, Vector2(15, 13), Color("#ff7b1c"), ol, 2.2)
		draw_line(pp + Vector2(0, -13), pp + Vector2(4, -20), Color("#2fb35a"), 3.0, true)
		draw_circle(pp + Vector2(-5, -2), 2.5, Color("#ffe45e"))
		draw_circle(pp + Vector2(5, -2), 2.5, Color("#ffe45e"))
		draw_line(pp + Vector2(-6, 5), pp + Vector2(6, 5), Color("#ffe45e"), 2.2, true)
	if "custard_aura" in muts:
		for i in range(4):
			var a: float = t * 2.0 + float(i) * 1.57
			draw_circle(Vector2(cos(a) * 58, 10 + sin(a) * 44), 5.0, Color("#ff74b7"))
	if tier == 4 or sup:
		var cy: float = -82.0 + bob_ears + sin(t * 3.0) * 3.0
		var cr := PackedVector2Array([
			Vector2(-14, cy), Vector2(-12, cy - 16), Vector2(-5, cy - 8),
			Vector2(0, cy - 20), Vector2(5, cy - 8), Vector2(12, cy - 16), Vector2(14, cy)
		])
		draw_colored_polygon(cr, Color("#ffd23f"))
		draw_polyline(cr, ol, 2.0, true)

	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_ellipse(c: Vector2, rad: Vector2, col: Color) -> void:
	for i in range(28):
		var a: float = float(i) * TAU / 28.0
		_ellipse_pts[i] = c + Vector2(cos(a) * rad.x, sin(a) * rad.y)
	draw_colored_polygon(_ellipse_pts, col)


func _draw_ellipse_ol(c: Vector2, rad: Vector2, col: Color, ol: Color, w: float) -> void:
	for i in range(28):
		var a: float = float(i) * TAU / 28.0
		var pt := c + Vector2(cos(a) * rad.x, sin(a) * rad.y)
		_ellipse_pts[i] = pt
		_ellipse_closed[i] = pt
	_ellipse_closed[28] = _ellipse_pts[0]
	draw_colored_polygon(_ellipse_pts, col)
	draw_polyline(_ellipse_closed, ol, w, true)


func _draw_pill(c: Vector2, rad: Vector2, col: Color, ol: Color) -> void:
	_draw_ellipse_ol(c, rad, col, ol, 2.4)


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
