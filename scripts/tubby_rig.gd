class_name TubbyRig
extends Node2D

# 60 FPS Procedural 2D Animated Pony-Teletubby Rig!
# Supports all 10 Founders, Hybrids, 10 Visual Mutations,
# and bespoke Supreme Legend ("Высш. лега") Rigs.

var data: Dictionary = {}
var t: float = 0.0
var blink_t: float = 2.5
var is_blinking: bool = false
var expr: String = "normal" # normal, happy, hurt, ko
var expr_timer: float = 0.0
var facing: float = 1.0
var rig_scale: float = 1.0

func setup(p: Dictionary, p_scale: float = 1.0, p_facing: float = 1.0) -> void:
	data = p
	rig_scale = p_scale
	facing = p_facing
	scale = Vector2(rig_scale * facing, rig_scale)
	t = randf() * 6.28
	queue_redraw()

func set_expression(e: String, dur: float = 0.8) -> void:
	expr = e
	expr_timer = dur
	queue_redraw()

func play_attack() -> void:
	var tw := create_tween()
	tw.tween_property(
		self, "position:x", position.x + 36.0 * facing, 0.14
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:x", position.x, 0.18).set_trans(Tween.TRANS_QUAD)

func play_hit() -> void:
	set_expression("hurt", 0.55)
	var orig := position.x
	var tw := create_tween()
	tw.tween_property(self, "position:x", orig - 14.0 * facing, 0.06)
	tw.tween_property(self, "position:x", orig + 12.0 * facing, 0.06)
	tw.tween_property(self, "position:x", orig - 8.0 * facing, 0.06)
	tw.tween_property(self, "position:x", orig, 0.06)

func play_happy() -> void:
	set_expression("happy", 1.1)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(rig_scale * facing * 1.12, rig_scale * 0.92), 0.12)
	tw.tween_property(self, "scale", Vector2(rig_scale * facing * 0.95, rig_scale * 1.1), 0.14)
	tw.tween_property(self, "scale", Vector2(rig_scale * facing, rig_scale), 0.14)

func _process(delta: float) -> void:
	if data.is_empty():
		return
	t += delta
	blink_t -= delta
	if blink_t <= 0.0:
		is_blinking = not is_blinking
		blink_t = 0.13 if is_blinking else randf_range(2.4, 5.2)
	if expr_timer > 0.0:
		expr_timer -= delta
		if expr_timer <= 0.0 and expr != "ko":
			expr = "normal"
	queue_redraw()

func _draw() -> void:
	if data.is_empty():
		return
	var bob := sin(t * 2.8) * 5.0
	var wing_flap := sin(t * 4.5) * 10.0
	var tail_sw := sin(t * 3.4) * 9.0
	var fur: Color = Color(data.get("fur", "#7c3aed"))
	var fur2: Color = Color(data.get("fur2", "#00e5ff"))
	var hair: Color = Color(data.get("hair", "#7c3aed"))
	var eye_c: Color = Color(data.get("eye", "#3b82f6"))
	var skin: Color = Color(data.get("skin", "#ffe8dc"))
	var ol := Color("#231338")
	var tier: int = int(data.get("tier", 0))
	var rar: int = int(data.get("rar", 1))
	var sup: bool = bool(data.get("supreme", false))
	var spooky: bool = bool(data.get("spooky", false))
	var muts: Array = data.get("muts", [])
	var wings: String = data.get("wings", "none")

	# Ground shadow
	_draw_ellipse(Vector2(0, 92), Vector2(44, 9), Color(0.08, 0.03, 0.15, 0.32))

	# 1. Legendary / Supreme Rotating Magic Rune Ring
	if tier >= 3 or rar >= 4:
		var r_rad := 82.0 if (tier == 4 or sup) else 68.0
		var rc1: Color = fur2 if sup else Color(GameData.ELEMENTS[data["e1"]]["c"])
		var rc2 := Color("#ffd23f")
		draw_arc(
			Vector2(0, -10 + bob * 0.4), r_rad, t * 0.7, t * 0.7 + TAU * 0.82, 48,
			Color(rc1.r, rc1.g, rc1.b, 0.65), 3.0, true
		)
		if tier == 4 or sup:
			draw_arc(
				Vector2(0, -10 + bob * 0.4), r_rad - 12.0, -t * 0.9, -t * 0.9 + TAU * 0.75, 42,
				Color(rc2.r, rc2.g, rc2.b, 0.55), 2.2, true
			)
		for i in range(4 if (tier == 4 or sup) else 2):
			var ang := t * 1.2 + i * PI * 0.5
			var op := Vector2(cos(ang) * r_rad, -10 + bob * 0.4 + sin(ang) * r_rad)
			draw_circle(op, 7.0, Color(rc1.r, rc1.g, rc1.b, 0.35))
			draw_circle(op, 4.2, rc2 if i % 2 == 0 else rc1)

	# 2. Shadow Tentacles Mutation (behind body)
	if "tentacles" in muts:
		for sgn: float in [-1.0, 1.0]:
			var pts := PackedVector2Array([
				Vector2(sgn * 18, 28 + bob),
				Vector2(sgn * 62, 16 + bob + sin(t * 3.0 + sgn) * 8.0),
				Vector2(sgn * 84, 46 + bob + cos(t * 2.5) * 8.0),
				Vector2(sgn * 56, 44 + bob),
				Vector2(sgn * 22, 46 + bob),
			])
			draw_colored_polygon(pts, Color("#1a0e2e"))
			draw_polyline(pts, Color("#a855f7"), 2.2, true)

	# 3. Wings (Supreme bespoke energy wings OR Bat wings mutation OR Tier 3+ wings)
	if wings != "none" or "wings_bat" in muts or tier >= 3:
		var wc1 := fur2
		var wc2 := fur.lightened(0.25)
		if wings == "bat_flame" or "wings_bat" in muts:
			wc1 = Color("#240c18")
			wc2 = Color("#ff3b1f")
		elif wings == "cosmic":
			wc1 = Color("#5b21b6")
			wc2 = Color("#00f0ff")
		elif wings == "radiant":
			wc1 = Color("#ffd23f")
			wc2 = Color("#ff6ea8")
		elif wings == "emerald":
			wc1 = Color("#0f2b1d")
			wc2 = Color("#22ff66")
		elif wings == "aurora":
			wc1 = Color("#4ce8ff")
			wc2 = Color("#c084fc")
		for sgn: float in [-1.0, 1.0]:
			var w_pts := PackedVector2Array([
				Vector2(sgn * 20, 10 + bob),
				Vector2(sgn * 84, -36 + bob - wing_flap),
				Vector2(sgn * 94, 4 + bob - wing_flap * 0.5),
				Vector2(sgn * 74, 24 + bob),
				Vector2(sgn * 64, 40 + bob + wing_flap * 0.3),
				Vector2(sgn * 24, 34 + bob),
			])
			draw_colored_polygon(w_pts, wc1)
			draw_polyline(w_pts, wc2, 2.8, true)
			var inner := PackedVector2Array([
				Vector2(sgn * 26, 14 + bob),
				Vector2(sgn * 68, -18 + bob - wing_flap * 0.8),
				Vector2(sgn * 62, 18 + bob),
			])
			draw_colored_polygon(inner, Color(wc2.r, wc2.g, wc2.b, 0.65))

	# 4. Royal Cape for Tier III/IV & Supreme Legends
	if tier >= 3 or sup:
		var cape := PackedVector2Array([
			Vector2(-26, 4 + bob), Vector2(26, 4 + bob),
			Vector2(54, 84 + bob), Vector2(0, 92 + bob), Vector2(-54, 84 + bob)
		])
		draw_colored_polygon(cape, fur2.darkened(0.45))
		draw_polyline(cape, ol, 2.5, true)
		draw_line(Vector2(-46, 78 + bob), Vector2(46, 78 + bob), Color("#ffd23f"), 3.2, true)

	# 5. Fluffy Tail (+ Twin Tail mutation)
	var tail_pts := PackedVector2Array([
		Vector2(22, 42 + bob), Vector2(62, 30 + bob + tail_sw),
		Vector2(70, 62 + bob + tail_sw), Vector2(44, 72 + bob), Vector2(24, 56 + bob)
	])
	draw_colored_polygon(tail_pts, hair)
	draw_polyline(tail_pts, ol, 2.4, true)
	if "twin_tail" in muts:
		var tt := PackedVector2Array([
			Vector2(-22, 42 + bob), Vector2(-62, 30 + bob - tail_sw),
			Vector2(-70, 62 + bob - tail_sw), Vector2(-44, 72 + bob), Vector2(-24, 56 + bob)
		])
		draw_colored_polygon(tt, fur2)
		draw_polyline(tt, ol, 2.4, true)

	# 6. Crystal Spikes Mutation
	if "crystal_spikes" in muts:
		for sgn: float in [-1.0, 1.0]:
			var spk := PackedVector2Array([
				Vector2(sgn * 22, 6 + bob), Vector2(sgn * 48, -16 + bob), Vector2(sgn * 34, 16 + bob),
				Vector2(sgn * 54, 6 + bob), Vector2(sgn * 30, 26 + bob)
			])
			draw_colored_polygon(spk, Color("#7ce8ff"))
			draw_polyline(spk, Color("#1c7ed6"), 2.0, true)

	# 7. Plush Legs & Torso Onesie
	_draw_pill(Vector2(-18, 66 + bob), Vector2(14, 24), fur, ol)
	_draw_pill(Vector2(18, 66 + bob), Vector2(14, 24), fur, ol)
	_draw_ellipse_ol(Vector2(0, 38 + bob), Vector2(34, 36), fur, ol, 2.8)
	if data.get("pat", 0) > 0:
		_draw_ellipse(Vector2(12, 42 + bob), Vector2(16, 26), Color(fur2.r, fur2.g, fur2.b, 0.35))
	# Bandages for Inferno-Po or Halloween variant
	if data.get("v", 0) == 3 or data.get("tv", "") == "cracked_fire":
		draw_line(Vector2(-28, 22 + bob), Vector2(28, 12 + bob), Color("#f5f0f7"), 5.5, true)
		draw_line(Vector2(-30, 56 + bob), Vector2(30, 48 + bob), Color("#f5f0f7"), 5.5, true)

	# 8. Glowing Belly TV Screen!
	_draw_tv_screen(Vector2(0, 38 + bob), data.get("tv", "classic"), fur2, ol)

	# 9. Plush Arms (+ Claws mutation)
	var arm_w := sin(t * 3.0) * 4.0
	_draw_pill(Vector2(-36, 28 + bob + arm_w), Vector2(11, 20), fur, ol)
	_draw_pill(Vector2(36, 28 + bob - arm_w), Vector2(11, 20), fur, ol)
	if "claws" in muts:
		for sgn: float in [-1.0, 1.0]:
			var cx: float = sgn * 38.0
			var cy := 44.0 + bob + (arm_w if sgn < 0 else -arm_w)
			draw_line(Vector2(cx - 5, cy), Vector2(cx - 8, cy + 9), Color("#ff2a5f"), 2.8, true)
			draw_line(Vector2(cx, cy + 2), Vector2(cx, cy + 11), Color("#ff2a5f"), 2.8, true)
			draw_line(Vector2(cx + 5, cy), Vector2(cx + 8, cy + 9), Color("#ff2a5f"), 2.8, true)

	# 10. Teletubby Antenna on top of head!
	_draw_antenna(Vector2(0, -68 + bob), data.get("ant", "triangle"), fur2 if sup else fur, ol)

	# 11. Fluffy Anime Ears
	var ear_tw := sin(t * 2.2) * 3.0
	for sgn: float in [-1.0, 1.0]:
		var e_pts := PackedVector2Array([
			Vector2(sgn * 26, -42 + bob), Vector2(sgn * 58, -68 + bob + ear_tw * sgn),
			Vector2(sgn * 48, -22 + bob), Vector2(sgn * 24, -24 + bob)
		])
		draw_colored_polygon(e_pts, fur)
		draw_polyline(e_pts, ol, 2.5, true)
		var e_in := PackedVector2Array([
			Vector2(sgn * 30, -40 + bob),
			Vector2(sgn * 49, -58 + bob + ear_tw * sgn),
			Vector2(sgn * 42, -28 + bob),
		])
		draw_colored_polygon(e_in, skin.lerp(Color("#ff8fb5"), 0.4))

	# 12. Head Hood, Face & Lush Anime Hair
	_draw_ellipse_ol(Vector2(0, -30 + bob), Vector2(44, 40), fur, ol, 2.8)
	_draw_ellipse_ol(Vector2(0, -24 + bob), Vector2(34, 30), skin, ol, 2.0)
	# Blush
	_draw_ellipse(Vector2(-20, -14 + bob), Vector2(6.5, 3.5), Color(1.0, 0.45, 0.65, 0.45))
	_draw_ellipse(Vector2(20, -14 + bob), Vector2(6.5, 3.5), Color(1.0, 0.45, 0.65, 0.45))
	# Anime Eyes + Expressions
	_draw_eyes(Vector2(0, -26 + bob), eye_c, spooky, tier >= 3 or sup)
	# Hair bangs
	var bangs := PackedVector2Array([
		Vector2(-38, -32 + bob), Vector2(-28, -62 + bob), Vector2(0, -68 + bob),
		Vector2(28, -62 + bob), Vector2(38, -32 + bob), Vector2(22, -46 + bob),
		Vector2(12, -34 + bob), Vector2(0, -48 + bob), Vector2(-12, -34 + bob), Vector2(-22, -46 + bob)
	])
	draw_colored_polygon(bangs, hair)
	draw_polyline(bangs, ol, 2.2, true)

	# 13. Cow-Print Hat (Dipsy / Walten / Cave-Dipsy)
	if data.get("hat", false):
		var hb := Rect2(-26, -86 + bob, 52, 22)
		draw_rect(hb, Color.WHITE, true)
		draw_rect(hb, ol, false, 2.4)
		draw_circle(Vector2(-12, -76 + bob), 6.0, ol)
		draw_circle(Vector2(10, -79 + bob), 7.0, ol)
		draw_circle(Vector2(2, -69 + bob), 5.0, ol)
		_draw_ellipse_ol(Vector2(0, -64 + bob), Vector2(34, 6), Color.WHITE, ol, 2.2)

	# 14. Front Mutations & Supreme Crown
	if "horns" in muts:
		for sgn: float in [-1.0, 1.0]:
			var hp := PackedVector2Array([
				Vector2(sgn * 18, -60 + bob), Vector2(sgn * 34, -84 + bob),
				Vector2(sgn * 22, -88 + bob), Vector2(sgn * 10, -64 + bob)
			])
			draw_colored_polygon(hp, Color("#24122e"))
			draw_polyline(hp, fur2, 2.2, true)
	if "eyes3" in muts:
		_draw_ellipse_ol(Vector2(0, -44 + bob), Vector2(8, 5), Color("#140b24"), ol, 1.6)
		draw_circle(Vector2(0, -44 + bob), 3.2, Color("#00f0ff"))
	if "halo_glitch" in muts:
		var hy := -92.0 + bob + sin(t * 3.5) * 3.0
		draw_arc(Vector2(0, hy), 26.0, 0.0, TAU, 32, Color("#00f0ff"), 3.2, true)
		draw_arc(Vector2(2, hy + 2), 26.0, 0.4, TAU - 0.8, 28, Color("#ff2bd6"), 2.2, true)
	if "pumpkin" in muts:
		var pp := Vector2(64, -36 + bob + sin(t * 3.2) * 7.0)
		_draw_ellipse_ol(pp, Vector2(15, 13), Color("#ff7b1c"), ol, 2.2)
		draw_line(pp + Vector2(0, -13), pp + Vector2(4, -20), Color("#2fb35a"), 3.0, true)
		draw_circle(pp + Vector2(-5, -2), 2.5, Color("#ffe45e"))
		draw_circle(pp + Vector2(5, -2), 2.5, Color("#ffe45e"))
		draw_line(pp + Vector2(-6, 5), pp + Vector2(6, 5), Color("#ffe45e"), 2.2, true)
	if "custard_aura" in muts:
		for i in range(4):
			var a := t * 2.0 + i * 1.57
			draw_circle(Vector2(cos(a) * 58, 10 + sin(a) * 44), 5.0, Color("#ff74b7"))
	if tier == 4 or sup:
		var cy := -82.0 + bob + sin(t * 3.0) * 3.0
		var cr := PackedVector2Array([
			Vector2(-14, cy), Vector2(-12, cy - 16), Vector2(-5, cy - 8),
			Vector2(0, cy - 20), Vector2(5, cy - 8), Vector2(12, cy - 16), Vector2(14, cy)
		])
		draw_colored_polygon(cr, Color("#ffd23f"))
		draw_polyline(cr, ol, 2.0, true)

func _draw_tv_screen(pos: Vector2, style: String, accent: Color, ol: Color) -> void:
	var glow := Color("#b8c2d1")
	if style == "galaxy":
		glow = Color("#0b2747")
	elif style == "cracked_fire":
		glow = Color("#ff6a1a")
	elif style == "cracked_red":
		glow = Color("#9e1132")
	elif style == "aurora":
		glow = Color("#48e5ff")
	elif style == "heart":
		glow = Color("#ff8fc4")
	var r := Rect2(pos.x - 19, pos.y - 13, 38, 26)
	draw_rect(r, glow, true)
	draw_rect(r, ol, false, 2.4)
	if style == "galaxy":
		draw_arc(pos, 9.0, t * 2.0, t * 2.0 + 4.8, 20, Color("#00f0ff"), 2.4, true)
		draw_arc(pos, 4.5, -t * 3.0, -t * 3.0 + 4.0, 14, Color("#ff79e6"), 2.0, true)
	elif style == "heart":
		draw_circle(pos + Vector2(-4, -2), 5.0, Color("#fff5c2"))
		draw_circle(pos + Vector2(4, -2), 5.0, Color("#fff5c2"))
		draw_colored_polygon(
			PackedVector2Array([
				pos + Vector2(-8.5, 0), pos + Vector2(8.5, 0), pos + Vector2(0, 9)
			]),
			Color("#fff5c2")
		)
	elif style == "cracked_fire" or style == "cracked_red":
		draw_line(pos + Vector2(-14, -9), pos + Vector2(2, 1), Color("#231338"), 2.0, true)
		draw_line(pos + Vector2(2, 1), pos + Vector2(14, -6), Color("#231338"), 2.0, true)
		draw_line(pos + Vector2(2, 1), pos + Vector2(-4, 10), Color("#231338"), 2.0, true)
	elif style == "aurora":
		draw_line(pos + Vector2(-14, 2), pos + Vector2(-4, -5), Color("#c084fc"), 3.0, true)
		draw_line(pos + Vector2(-4, -5), pos + Vector2(6, 4), Color("#ffffff"), 3.0, true)
		draw_line(pos + Vector2(6, 4), pos + Vector2(14, -4), Color("#5efce8"), 3.0, true)
	else:
		draw_circle(pos, 5.0, Color(accent.r, accent.g, accent.b, 0.45))

func _draw_antenna(base: Vector2, ant: String, col: Color, ol: Color) -> void:
	if ant == "none":
		return
	if ant == "triangle":
		var pts := PackedVector2Array([
			base, base + Vector2(0, -10), base + Vector2(-13, -30),
			base + Vector2(13, -30), base + Vector2(0, -10)
		])
		draw_polyline(pts, ol, 8.0, true)
		draw_polyline(pts, col, 4.4, true)
	elif ant == "circle":
		draw_line(base, base + Vector2(0, -12), ol, 8.0, true)
		draw_line(base, base + Vector2(0, -12), col, 4.4, true)
		draw_arc(base + Vector2(0, -22), 10.0, 0.0, TAU, 24, ol, 8.0, true)
		draw_arc(base + Vector2(0, -22), 10.0, 0.0, TAU, 24, col, 4.4, true)
	elif ant == "dipstick":
		draw_line(base, base + Vector2(4, -34), ol, 9.0, true)
		draw_line(base, base + Vector2(4, -34), col, 5.0, true)
	elif ant == "curly":
		draw_arc(base + Vector2(0, -18), 11.0, 0.4, TAU * 0.85, 24, ol, 8.0, true)
		draw_arc(base + Vector2(0, -18), 11.0, 0.4, TAU * 0.85, 24, col, 4.4, true)
	elif ant == "cross":
		draw_line(base, base + Vector2(0, -34), ol, 8.5, true)
		draw_line(base + Vector2(-13, -22), base + Vector2(13, -22), ol, 8.5, true)
		draw_line(base, base + Vector2(0, -34), col, 4.8, true)
		draw_line(base + Vector2(-13, -22), base + Vector2(13, -22), col, 4.8, true)
	elif ant == "arrow":
		draw_line(base, base + Vector2(0, -34), ol, 8.5, true)
		var arrow_pts := PackedVector2Array([
			base + Vector2(-10, -22), base + Vector2(0, -34), base + Vector2(10, -22)
		])
		draw_polyline(arrow_pts, ol, 8.5, true)
		draw_line(base, base + Vector2(0, -34), col, 4.8, true)
		draw_polyline(arrow_pts, col, 4.8, true)
	elif ant == "double" or ant == "twin":
		draw_line(base + Vector2(-6, 0), base + Vector2(-12, -32), ol, 8.0, true)
		draw_line(base + Vector2(6, 0), base + Vector2(12, -26), ol, 8.0, true)
		draw_line(base + Vector2(-6, 0), base + Vector2(-12, -32), col, 4.4, true)
		draw_line(base + Vector2(6, 0), base + Vector2(12, -26), col, 4.4, true)
	else:
		draw_line(base, base + Vector2(0, -16), ol, 8.0, true)
		draw_line(base, base + Vector2(0, -16), col, 4.4, true)
		draw_circle(base + Vector2(0, -24), 9.0, ol)
		draw_circle(base + Vector2(0, -24), 6.2, Color("#ffd23f"))

func _draw_eyes(c: Vector2, col: Color, spooky: bool, starry: bool) -> void:
	var ol := Color("#231338")
	for sgn: float in [-1.0, 1.0]:
		var ec := c + Vector2(sgn * 14.0, 0)
		if expr == "hurt":
			draw_line(ec + Vector2(-6, -5), ec + Vector2(6, 0), ol, 3.0, true)
			draw_line(ec + Vector2(6, 0), ec + Vector2(-6, 5), ol, 3.0, true)
		elif expr == "happy" or is_blinking:
			draw_arc(ec + Vector2(0, 3), 7.0, PI, TAU, 14, ol, 3.0, true)
		elif expr == "ko":
			draw_line(ec + Vector2(-6, -6), ec + Vector2(6, 6), ol, 3.0, true)
			draw_line(ec + Vector2(6, -6), ec + Vector2(-6, 6), ol, 3.0, true)
		else:
			_draw_ellipse_ol(ec, Vector2(8.5, 10.5), Color("#140b20") if spooky else col, ol, 2.0)
			if spooky:
				draw_circle(ec, 3.8, col)
				draw_circle(ec + Vector2(-2, -3), 1.8, Color.WHITE)
			else:
				draw_circle(ec + Vector2(0, 1.5), 4.2, Color("#1a0c24"))
				draw_circle(ec + Vector2(-3, -4), 3.0 if starry else 2.6, Color.WHITE)
				draw_circle(ec + Vector2(3, 3), 1.5, Color.WHITE)
	# Mouth
	var mc := c + Vector2(0, 14)
	if expr == "happy":
		draw_arc(mc, 6.0, 0.0, PI, 14, Color("#d6405f"), 3.0, true)
	elif expr == "hurt":
		draw_circle(mc, 4.0, Color("#d6405f"))
	else:
		draw_arc(mc - Vector2(0, 2), 5.0, 0.2, PI - 0.2, 12, ol, 2.2, true)

func _draw_ellipse(c: Vector2, rad: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(28):
		var a := i * TAU / 28.0
		pts.append(c + Vector2(cos(a) * rad.x, sin(a) * rad.y))
	draw_colored_polygon(pts, col)

func _draw_ellipse_ol(c: Vector2, rad: Vector2, col: Color, ol: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in range(28):
		var a := i * TAU / 28.0
		pts.append(c + Vector2(cos(a) * rad.x, sin(a) * rad.y))
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, ol, w, true)

func _draw_pill(c: Vector2, rad: Vector2, col: Color, ol: Color) -> void:
	_draw_ellipse_ol(c, rad, col, ol, 2.4)
