class_name TubbyRigDraw
extends RefCounted
## Pure static 2D feature drawing helpers for TubbyRig (TV screen, antennas,
## anime eyes/mouth and wing/screen palettes). Keeps TubbyRig lean for Stage 5.

const WING_PALETTES: Dictionary = {
	"bat_flame": [Color("#240c18"), Color("#ff3b1f")],
	"cosmic": [Color("#5b21b6"), Color("#00f0ff")],
	"radiant": [Color("#ffd23f"), Color("#ff6ea8")],
	"emerald": [Color("#0f2b1d"), Color("#22ff66")],
	"aurora": [Color("#4ce8ff"), Color("#c084fc")],
}

const TV_GLOW_COLORS: Dictionary = {
	"galaxy": Color("#0b2747"), "cracked_fire": Color("#ff6a1a"),
	"cracked_red": Color("#9e1132"), "aurora": Color("#48e5ff"), "heart": Color("#ff8fc4"),
}
static var _sheen: GradientTexture2D
static var _tri_ant := PackedVector2Array([
	Vector2.ZERO, Vector2(0, -10), Vector2(-13, -30), Vector2(13, -30), Vector2(0, -10),
])
static var _arrow_ant := PackedVector2Array([
	Vector2(-10, -22), Vector2(0, -34), Vector2(10, -22),
])

static func prepare_shine() -> void:
	if _sheen != null:
		return
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.43, 0.48, 0.53, 0.56, 0.59, 1.0])
	ramp.colors = PackedColorArray([
		Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0.26), Color.WHITE,
		Color(1, 1, 1, 0.35), Color(1, 1, 1, 0), Color(1, 1, 1, 0),
	])
	_sheen = GradientTexture2D.new()
	_sheen.width = 176
	_sheen.height = 44
	_sheen.gradient = ramp
	_sheen.fill_from = Vector2(0.0, 0.44)
	_sheen.fill_to = Vector2(1.0, 0.55)


static func draw_tv_screen(
	rig: TubbyRig, pos: Vector2, style: String, accent: Color, ol: Color, breath: Vector2, shiny: bool
) -> void:
	var t: float = rig.t
	var glow: Color = TV_GLOW_COLORS.get(style, Color("#b8c2d1"))
	var hw: float = 19.0 * breath.x
	var hh: float = 13.0 * breath.y
	var r := Rect2(pos.x - hw, pos.y - hh, hw * 2.0, hh * 2.0)
	rig.draw_rect(r, glow)
	if style == "galaxy":
		rig.draw_arc(pos, 9.0, t * 2.0, t * 2.0 + 4.8, 20, Color("#00f0ff"), 2.4, true)
		rig.draw_arc(pos, 4.5, -t * 3.0, -t * 3.0 + 4.0, 14, Color("#ff79e6"), 2.0, true)
	elif style == "heart":
		rig.draw_circle(pos + Vector2(-4, -2), 5.0, Color("#fff5c2"))
		rig.draw_circle(pos + Vector2(4, -2), 5.0, Color("#fff5c2"))
		rig._shape.p3[0] = pos + Vector2(-8.5, 0)
		rig._shape.p3[1] = pos + Vector2(8.5, 0)
		rig._shape.p3[2] = pos + Vector2(0, 9)
		rig.draw_colored_polygon(rig._shape.p3, Color("#fff5c2"))
	elif style == "cracked_fire" or style == "cracked_red":
		rig.draw_line(pos + Vector2(-14, -9), pos + Vector2(2, 1), Color("#231338"), 2.0, true)
		rig.draw_line(pos + Vector2(2, 1), pos + Vector2(14, -6), Color("#231338"), 2.0, true)
		rig.draw_line(pos + Vector2(2, 1), pos + Vector2(-4, 10), Color("#231338"), 2.0, true)
	elif style == "aurora":
		rig.draw_line(pos + Vector2(-14, 2), pos + Vector2(-4, -5), Color("#c084fc"), 3.0, true)
		rig.draw_line(pos + Vector2(-4, -5), pos + Vector2(6, 4), Color("#ffffff"), 3.0, true)
		rig.draw_line(pos + Vector2(6, 4), pos + Vector2(14, -4), Color("#5efce8"), 3.0, true)
	else:
		rig.draw_circle(pos, 5.0, Color(accent.r, accent.g, accent.b, 0.45))
	if shiny:
		var phase: float = fposmod(t, 3.0)
		if phase < 1.12:
			# Scroll a window over the diagonal band; the highlight never leaves the glass.
			var source := Rect2(lerpf(108.0, 0.0, phase / 1.12), 0, 68, 44)
			rig.draw_texture_rect_region(_sheen, r.grow(-1.4), source, Color(1, 1, 1, 0.42))
	rig._stroke_box(r, ol, 2.4)


static func draw_antenna(rig: TubbyRig, ant: String, col: Color, ol: Color) -> void:
	var base: Vector2 = Vector2.ZERO # The caller's transform pivots at the base.
	if ant == "none":
		return
	if ant == "triangle":
		rig.draw_polyline(_tri_ant, ol, 8.0, true)
		rig.draw_polyline(_tri_ant, col, 4.4, true)
	elif ant == "circle":
		_ant_seg(rig, base, base + Vector2(0, -12), col, ol, 8.0, 4.4)
		rig.draw_arc(base + Vector2(0, -22), 10.0, 0.0, TAU, 24, ol, 8.0, true)
		rig.draw_arc(base + Vector2(0, -22), 10.0, 0.0, TAU, 24, col, 4.4, true)
	elif ant == "dipstick":
		_ant_seg(rig, base, base + Vector2(4, -34), col, ol, 9.0, 5.0)
	elif ant == "curly":
		rig.draw_arc(base + Vector2(0, -18), 11.0, 0.4, TAU * 0.85, 24, ol, 8.0, true)
		rig.draw_arc(base + Vector2(0, -18), 11.0, 0.4, TAU * 0.85, 24, col, 4.4, true)
	elif ant == "cross":
		_ant_seg(rig, base, base + Vector2(0, -34), col, ol, 8.5, 4.8)
		_ant_seg(rig, base + Vector2(-13, -22), base + Vector2(13, -22), col, ol, 8.5, 4.8)
	elif ant == "arrow":
		_ant_seg(rig, base, base + Vector2(0, -34), col, ol, 8.5, 4.8)
		rig.draw_polyline(_arrow_ant, ol, 8.5, true)
		rig.draw_polyline(_arrow_ant, col, 4.8, true)
	elif ant == "double" or ant == "twin":
		_ant_seg(rig, base + Vector2(-6, 0), base + Vector2(-12, -32), col, ol, 8.0, 4.4)
		_ant_seg(rig, base + Vector2(6, 0), base + Vector2(12, -26), col, ol, 8.0, 4.4)
	else:
		_ant_seg(rig, base, base + Vector2(0, -16), col, ol, 8.0, 4.4)
		rig.draw_circle(base + Vector2(0, -24), 9.0, ol)
		rig.draw_circle(base + Vector2(0, -24), 6.2, Color("#ffd23f"))


static func draw_eyes(
	rig: TubbyRig, c: Vector2, col: Color, spooky: bool, starry: bool, gaze: Vector2
) -> void:
	var ol := Color("#231338")
	var expr: String = rig.expr
	for sgn: float in TubbyRig.SIDES:
		var ec := c + Vector2(sgn * 14.0, 0)
		if expr == "sleep":
			rig.draw_arc(ec - Vector2(0, 5), 8.0, 0.48, PI - 0.48, 12, ol, 3.1, true)
		elif expr == "hurt":
			rig.draw_line(ec + Vector2(-6, -5), ec + Vector2(6, 0), ol, 3.0, true)
			rig.draw_line(ec + Vector2(6, 0), ec + Vector2(-6, 5), ol, 3.0, true)
		elif expr == "happy" or rig.is_blinking:
			rig.draw_arc(ec + Vector2(0, 3), 7.0, PI, TAU, 14, ol, 3.0, true)
		elif expr == "ko":
			rig.draw_line(ec + Vector2(-6, -6), ec + Vector2(6, 6), ol, 3.0, true)
			rig.draw_line(ec + Vector2(6, -6), ec + Vector2(-6, 6), ol, 3.0, true)
		else:
			var iris_c: Color = Color("#140b20") if spooky else col
			rig._draw_ellipse_ol(ec, Vector2(8.5, 10.5), iris_c, ol, 2.0)
			if spooky:
				rig.draw_circle(ec + gaze, 3.8, col)
				rig.draw_circle(ec + Vector2(-2, -3) + gaze * 0.45, 1.8, Color.WHITE)
			else:
				rig.draw_circle(ec + Vector2(0, 1.5) + gaze, 4.2, Color("#1a0c24"))
				rig.draw_circle(
					ec + Vector2(-3, -4) + gaze * 0.45, 3.0 if starry else 2.6, Color.WHITE
				)
				rig.draw_circle(ec + Vector2(3, 3) + gaze * 0.35, 1.5, Color.WHITE)
	var mc := c + Vector2(0, 14)
	if expr == "happy":
		rig.draw_arc(mc, 6.0, 0.0, PI, 14, Color("#d6405f"), 3.0, true)
	elif expr == "hurt":
		rig.draw_circle(mc, 4.0, Color("#d6405f"))
	elif expr == "ko":
		rig.draw_line(mc + Vector2(-5, 1), mc + Vector2(5, -1), ol, 2.4, true)
	elif expr == "sleep":
		rig._draw_ellipse(mc, Vector2(3.5, 4.2), ol)
	else:
		rig.draw_arc(mc - Vector2(0, 2), 5.0, 0.2, PI - 0.2, 12, ol, 2.2, true)


static func draw_yard_paws(
	rig: TubbyRig, rig_xf: Transform2D, bob: float, sit: float, arm_x: float
) -> void:
	for sgn: float in TubbyRig.SIDES:
		var shoulder := Vector2(sgn * (arm_x - 4.0), 15.0 + bob)
		var turn: float = sgn * (sit * 0.32 + rig._stride * 0.47)
		if sgn < 0.0:
			turn += rig._wave_angle
			shoulder.x -= rig._wave_angle * 1.7
		rig.draw_set_transform_matrix(rig_xf * Transform2D(turn, shoulder))
		rig._draw_pill(Vector2(sgn * 4.0, 14.0), Vector2(11.0, 20.0))
		if "claws" in rig._muts:
			var claw: Color = Color("#ff2a5f")
			rig.draw_line(Vector2(-5, 29), Vector2(-8, 38), claw, 2.8, true)
			rig.draw_line(Vector2(0, 31), Vector2(0, 40), claw, 2.8, true)
			rig.draw_line(Vector2(5, 29), Vector2(8, 38), claw, 2.8, true)
		if sgn < 0.0 and rig._wave_angle > 0.85:
			rig._draw_ellipse(Vector2(-4.0, 23.0), Vector2(4.8, 6.0), rig._inner_ear)
	rig.draw_set_transform_matrix(rig_xf)
	if sit > 0.0:
		for sgn: float in TubbyRig.SIDES:
			var center: Vector2 = yard_foot(rig, sgn, sit, bob)
			var lift: float = maxf(0.0, sgn * rig._stride) * 8.0
			center.y -= lift
			rig._draw_pill(center, Vector2(14.0 + sit * 4.0, 24.0 - sit * 9.0))
			var pad: Color = Color(rig._inner_ear, sit * 0.84)
			rig._draw_ellipse(center + Vector2(1.0, 4.0), Vector2(9.0, 6.0) * sit, pad)


static func yard_foot(rig: TubbyRig, side: float, sit: float, bob: float) -> Vector2:
	return Vector2(
		side * lerpf(18.0, 23.0, sit) + sit * 4.0 + rig._stride * 9.0,
		lerpf(66.0 + bob * 0.45, 76.0, sit)
	)


static func _ant_seg(
	rig: TubbyRig, a: Vector2, b: Vector2, col: Color, ol: Color, w_ol: float, w_in: float
) -> void:
	rig.draw_line(a, b, ol, w_ol, true)
	rig.draw_line(a, b, col, w_in, true)
