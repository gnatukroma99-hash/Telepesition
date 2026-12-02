class_name ParticlePresets
extends RefCounted
## Procedural soft particle textures (cached ImageTextures), scale curves,
## color ramps to transparent, and 10 distinct presets for GameData.ELEMENTS.

const ELEMENT_COUNT: int = 10

static var _tex_cache: Dictionary = {}
static var _curve_cache: Dictionary = {}
static var _ramp_cache: Dictionary = {}


static func clear_caches() -> void:
	_tex_cache.clear()
	_curve_cache.clear()
	_ramp_cache.clear()


static func get_texture(kind: String) -> ImageTexture:
	if _tex_cache.has(kind):
		return _tex_cache[kind] as ImageTexture
	var img: Image = _build_image(kind)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_tex_cache[kind] = tex
	return tex


static func get_scale_curve(kind: String) -> Curve:
	if _curve_cache.has(kind):
		return _curve_cache[kind] as Curve
	var c := Curve.new()
	match kind:
		"puff":
			c.add_point(Vector2(0.0, 0.45))
			c.add_point(Vector2(0.45, 1.15))
			c.add_point(Vector2(1.0, 1.55))
		"snap":
			c.add_point(Vector2(0.0, 0.35))
			c.add_point(Vector2(0.18, 1.15))
			c.add_point(Vector2(0.75, 0.72))
			c.add_point(Vector2(1.0, 0.0))
		"ray":
			c.add_point(Vector2(0.0, 0.4))
			c.add_point(Vector2(0.22, 1.15))
			c.add_point(Vector2(1.0, 0.1))
		_:
			c.add_point(Vector2(0.0, 1.0))
			c.add_point(Vector2(0.55, 0.82))
			c.add_point(Vector2(1.0, 0.0))
	c.bake()
	_curve_cache[kind] = c
	return c


static func get_preset(element_id: int) -> Dictionary:
	var idx: int = clampi(element_id, 0, ELEMENT_COUNT - 1)
	match idx:
		0:  # fire — sparks rising up
			return {
				"id": "fire",
				"tex": "spark",
				"amount": 28,
				"lifetime": 0.65,
				"explosiveness": 0.85,
				"direction": Vector2(0.0, -1.0),
				"spread": 62.0,
				"vel_min": 110.0,
				"vel_max": 265.0,
				"gravity": Vector2(0.0, -95.0),
				"scale_min": 0.45,
				"scale_max": 0.95,
				"curve": "shrink",
				"ang_vel": 220.0,
				"align_y": true,
				"colors": [Color("#fff7b2"), Color("#ff8a2b"), Color("#ff3b2f")],
			}
		1:  # water — droplets with gravity
			return {
				"id": "water",
				"tex": "drop",
				"amount": 26,
				"lifetime": 0.72,
				"explosiveness": 0.90,
				"direction": Vector2(0.0, -1.0),
				"spread": 115.0,
				"vel_min": 120.0,
				"vel_max": 260.0,
				"gravity": Vector2(0.0, 440.0),
				"scale_min": 0.42,
				"scale_max": 0.90,
				"curve": "shrink",
				"ang_vel": 90.0,
				"align_y": true,
				"colors": [Color("#e0f7ff"), Color("#38bdf8"), Color("#1d6feb")],
			}
		2:  # leaf — flora leaves on a spiral
			return {
				"id": "leaf",
				"tex": "leaf",
				"amount": 24,
				"lifetime": 0.88,
				"explosiveness": 0.80,
				"direction": Vector2(0.0, -1.0),
				"spread": 180.0,
				"vel_min": 75.0,
				"vel_max": 170.0,
				"gravity": Vector2(0.0, 28.0),
				"orbit_min": 0.75,
				"orbit_max": 1.45,
				"tangential_min": 55.0,
				"tangential_max": 110.0,
				"scale_min": 0.55,
				"scale_max": 1.05,
				"curve": "snap",
				"ang_vel": 260.0,
				"colors": [Color("#d9f99d"), Color("#4ade80"), Color("#16a34a")],
			}
		3:  # bolt — lightning zigzags
			return {
				"id": "bolt",
				"tex": "zigzag",
				"amount": 22,
				"lifetime": 0.42,
				"explosiveness": 0.96,
				"direction": Vector2(0.0, -1.0),
				"spread": 180.0,
				"vel_min": 180.0,
				"vel_max": 340.0,
				"gravity": Vector2.ZERO,
				"damping": 180.0,
				"scale_min": 0.55,
				"scale_max": 1.15,
				"curve": "snap",
				"ang_vel": 420.0,
				"colors": [Color("#ffffff"), Color("#ffe047"), Color("#f59e0b")],
			}
		4:  # ice — faceted ice shards
			return {
				"id": "ice",
				"tex": "shard",
				"amount": 26,
				"lifetime": 0.68,
				"explosiveness": 0.92,
				"direction": Vector2(0.0, -1.0),
				"spread": 160.0,
				"vel_min": 135.0,
				"vel_max": 285.0,
				"gravity": Vector2(0.0, 160.0),
				"scale_min": 0.48,
				"scale_max": 1.0,
				"curve": "shrink",
				"ang_vel": 320.0,
				"colors": [Color("#f0fdff"), Color("#67e8f9"), Color("#0ea5e9")],
			}
		5:  # wind — swirling wind arcs
			return {
				"id": "wind",
				"tex": "arc",
				"amount": 22,
				"lifetime": 0.62,
				"explosiveness": 0.84,
				"direction": Vector2(1.0, -0.2),
				"spread": 180.0,
				"vel_min": 130.0,
				"vel_max": 255.0,
				"gravity": Vector2(0.0, -25.0),
				"orbit_min": 0.65,
				"orbit_max": 1.25,
				"tangential_min": 75.0,
				"tangential_max": 140.0,
				"scale_min": 0.62,
				"scale_max": 1.18,
				"curve": "snap",
				"ang_vel": 310.0,
				"colors": [Color("#ecfdf5"), Color("#2dd4bf"), Color("#0d9488")],
			}
		6:  # earth — tumbling pebbles
			return {
				"id": "earth",
				"tex": "pebble",
				"amount": 24,
				"lifetime": 0.78,
				"explosiveness": 0.94,
				"direction": Vector2(0.0, -1.0),
				"spread": 78.0,
				"vel_min": 150.0,
				"vel_max": 310.0,
				"gravity": Vector2(0.0, 560.0),
				"scale_min": 0.45,
				"scale_max": 0.98,
				"curve": "shrink",
				"ang_vel": 380.0,
				"colors": [Color("#f3d5a5"), Color("#c88a4b"), Color("#7c4a21")],
			}
		7:  # light — radiant sunburst rays
			return {
				"id": "light",
				"tex": "ray",
				"amount": 26,
				"lifetime": 0.55,
				"explosiveness": 0.95,
				"direction": Vector2(0.0, -1.0),
				"spread": 180.0,
				"vel_min": 140.0,
				"vel_max": 290.0,
				"gravity": Vector2.ZERO,
				"damping": 90.0,
				"scale_min": 0.58,
				"scale_max": 1.18,
				"curve": "ray",
				"align_y": true,
				"colors": [Color("#fff9d6"), Color("#fbbf24"), Color("#ea8a00")],
			}
		8:  # shadow — billowing purple smoke
			return {
				"id": "shadow",
				"tex": "smoke",
				"amount": 24,
				"lifetime": 0.85,
				"explosiveness": 0.78,
				"direction": Vector2(0.0, -1.0),
				"spread": 155.0,
				"vel_min": 70.0,
				"vel_max": 175.0,
				"gravity": Vector2(0.0, -52.0),
				"damping": 70.0,
				"scale_min": 0.75,
				"scale_max": 1.38,
				"curve": "puff",
				"ang_vel": 95.0,
				"colors": [Color("#c084fc"), Color("#7b4fc9"), Color("#2e1065")],
			}
		_:  # 9: star — cosmos twinkling stars
			return {
				"id": "star",
				"tex": "star",
				"amount": 28,
				"lifetime": 0.82,
				"explosiveness": 0.88,
				"direction": Vector2(0.0, -1.0),
				"spread": 180.0,
				"vel_min": 95.0,
				"vel_max": 245.0,
				"gravity": Vector2(0.0, -18.0),
				"orbit_min": 0.28,
				"orbit_max": 0.62,
				"scale_min": 0.48,
				"scale_max": 1.08,
				"curve": "snap",
				"ang_vel": 240.0,
				"colors": [Color("#ffffff"), Color("#ff70d9"), Color("#a855f7")],
			}


static func get_color_ramp(element_id: int) -> Gradient:
	var idx: int = clampi(element_id, 0, ELEMENT_COUNT - 1)
	var key: String = "el_%d" % idx
	if _ramp_cache.has(key):
		return _ramp_cache[key] as Gradient
	var preset: Dictionary = get_preset(idx)
	var cols: Array = preset["colors"]
	var g: Gradient = _build_ramp(cols)
	_ramp_cache[key] = g
	return g


static func get_plain_ramp(col: Color) -> Gradient:
	var key: String = "plain_%s" % col.to_html(false)
	if _ramp_cache.has(key):
		return _ramp_cache[key] as Gradient
	var bright: Color = col.lerp(Color.WHITE, 0.45)
	var deep: Color = col.darkened(0.18)
	var g: Gradient = _build_ramp([bright, col, deep])
	_ramp_cache[key] = g
	return g


static func apply_preset(
	p: CPUParticles2D, element_id: int, amount_override: int = -1
) -> void:
	_reset_particle_node(p)
	var preset: Dictionary = get_preset(element_id)
	var base_amt: int = amount_override if amount_override > 0 else int(preset["amount"])
	p.texture = get_texture(str(preset["tex"]))
	p.amount = GraphicsQuality.particle_count(base_amt)
	p.lifetime = float(preset["lifetime"])
	p.explosiveness = float(preset["explosiveness"])
	p.direction = preset["direction"] as Vector2
	p.spread = float(preset["spread"])
	p.initial_velocity_min = float(preset["vel_min"])
	p.initial_velocity_max = float(preset["vel_max"])
	p.gravity = preset["gravity"] as Vector2
	p.orbit_velocity_min = float(preset.get("orbit_min", 0.0))
	p.orbit_velocity_max = float(preset.get("orbit_max", 0.0))
	p.tangential_accel_min = float(preset.get("tangential_min", 0.0))
	p.tangential_accel_max = float(preset.get("tangential_max", 0.0))
	var damp: float = float(preset.get("damping", 0.0))
	p.damping_min = damp * 0.7
	p.damping_max = damp
	p.scale_amount_min = float(preset["scale_min"])
	p.scale_amount_max = float(preset["scale_max"])
	p.scale_amount_curve = get_scale_curve(str(preset["curve"]))
	var ang: float = float(preset.get("ang_vel", 0.0))
	p.angular_velocity_min = -ang
	p.angular_velocity_max = ang
	var align_y: bool = bool(preset.get("align_y", false))
	p.particle_flag_align_y = align_y
	if not align_y:
		p.angle_min = -180.0
		p.angle_max = 180.0
	p.color = Color.WHITE
	p.color_ramp = get_color_ramp(element_id)


static func apply_plain(
	p: CPUParticles2D, col: Color, amount: int = 26, spread_speed: float = 240.0
) -> void:
	_reset_particle_node(p)
	p.texture = get_texture("circle")
	p.amount = GraphicsQuality.particle_count(amount)
	p.lifetime = 0.68
	p.explosiveness = 0.90
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = spread_speed * 0.42
	p.initial_velocity_max = spread_speed
	p.gravity = Vector2(0.0, 220.0)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.85
	p.scale_amount_curve = get_scale_curve("shrink")
	p.color = Color.WHITE
	p.color_ramp = get_plain_ramp(col)


static func _reset_particle_node(p: CPUParticles2D) -> void:
	p.emitting = false
	p.one_shot = true
	p.local_coords = false
	p.orbit_velocity_min = 0.0
	p.orbit_velocity_max = 0.0
	p.tangential_accel_min = 0.0
	p.tangential_accel_max = 0.0
	p.radial_accel_min = 0.0
	p.radial_accel_max = 0.0
	p.damping_min = 0.0
	p.damping_max = 0.0
	p.angular_velocity_min = 0.0
	p.angular_velocity_max = 0.0
	p.angle_min = 0.0
	p.angle_max = 0.0
	p.particle_flag_align_y = false
	p.gravity = Vector2.ZERO
	p.color = Color.WHITE
	p.color_ramp = null
	p.scale_amount_curve = null


static func _build_ramp(cols: Array) -> Gradient:
	var g := Gradient.new()
	var c0: Color = cols[0] as Color
	var c1: Color = cols[mini(1, cols.size() - 1)] as Color
	var c2: Color = cols[cols.size() - 1] as Color
	var c_end := Color(c2.r, c2.g, c2.b, 0.0)
	g.offsets = PackedFloat32Array([0.0, 0.28, 0.72, 1.0])
	g.colors = PackedColorArray([c0, c1, Color(c2.r, c2.g, c2.b, 0.82), c_end])
	return g


static func _build_image(kind: String) -> Image:
	var sz: int = 48 if kind == "smoke" else 32
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for iy in range(sz):
		var ny: float = (float(iy) + 0.5 - half) / half
		for ix in range(sz):
			var nx: float = (float(ix) + 0.5 - half) / half
			var px: Color = _sample_shape(kind, nx, ny)
			img.set_pixel(ix, iy, px)
	return img


static func _sample_shape(kind: String, nx: float, ny: float) -> Color:
	var a: float = 0.0
	var lum: float = 1.0
	match kind:
		"spark":
			var d: float = sqrt(nx * nx * 5.2 + (ny + 0.08) * (ny + 0.08) * 1.1)
			a = _smooth_falloff(d, 0.95)
			lum = clampf(1.25 - d * 0.4, 0.7, 1.0)
		"drop":
			var ty: float = (ny + 0.15) * 0.88
			var w: float = clampf(0.55 + ny * 0.36, 0.12, 0.86)
			var d: float = sqrt((nx / w) * (nx / w) + ty * ty)
			a = _smooth_falloff(d, 0.92)
			var spec: float = _smooth_falloff(
				Vector2(nx + 0.16, ny + 0.18).length(), 0.24
			)
			lum = clampf(0.86 + spec * 0.25, 0.0, 1.0)
		"leaf":
			var tip_w: float = maxf(0.04, 0.62 * (1.0 - ny * ny))
			var d: float = sqrt((nx / tip_w) * (nx / tip_w) + ny * ny)
			a = _smooth_falloff(d, 0.95)
			var vein: float = exp(-absf(nx) * 14.0) * (1.0 - absf(ny))
			lum = clampf(0.85 + vein * 0.2, 0.0, 1.0)
		"zigzag":
			var d1: float = _seg_dist(Vector2(nx, ny), Vector2(0.18, -0.82), Vector2(-0.26, -0.05))
			var d2: float = _seg_dist(Vector2(nx, ny), Vector2(-0.26, -0.05), Vector2(0.24, 0.05))
			var d3: float = _seg_dist(Vector2(nx, ny), Vector2(0.24, 0.05), Vector2(-0.18, 0.82))
			var d: float = minf(d1, minf(d2, d3))
			a = clampf(1.0 - _smoothstep(0.08, 0.28, d), 0.0, 1.0)
			lum = clampf(1.0 - _smoothstep(0.02, 0.16, d) * 0.2, 0.8, 1.0)
		"shard":
			var d: float = absf(nx) * 1.95 + absf(ny) * 1.02
			a = clampf(1.0 - _smoothstep(0.74, 0.98, d), 0.0, 1.0)
			var facet: float = 1.0 if nx < 0.0 else 0.82
			lum = clampf(facet, 0.7, 1.0)
		"arc":
			var cx_a: float = nx
			var cy_a: float = ny + 0.35
			var rad: float = Vector2(cx_a, cy_a).length()
			var ang: float = atan2(cy_a, cx_a)
			var u_ang: float = (ang + PI * 0.86) / (PI * 0.72)
			if u_ang > 0.0 and u_ang < 1.0:
				var taper: float = sin(u_ang * PI)
				var half_w: float = 0.04 + 0.14 * taper
				var dr: float = absf(rad - 0.68)
				a = clampf((1.0 - _smoothstep(half_w * 0.35, half_w, dr)) * taper, 0.0, 1.0)
				lum = clampf(0.86 + (1.0 - dr / maxf(0.01, half_w)) * 0.2, 0.75, 1.0)
		"pebble":
			var ang: float = atan2(ny, nx)
			var wobble: float = 0.74 + 0.10 * cos(ang * 3.0 + 0.7) + 0.06 * sin(ang * 2.0)
			var d: float = Vector2(nx, ny * 1.18).length() / wobble
			a = clampf(1.0 - _smoothstep(0.72, 1.0, d), 0.0, 1.0)
			lum = clampf(0.88 - (nx + ny) * 0.14, 0.68, 1.0)
		"ray":
			var d_x: float = absf(nx) / maxf(0.05, 0.24 * (1.0 - absf(ny) * 0.72))
			var d_y: float = absf(ny)
			var mx: float = 1.0 - _smoothstep(0.35, 1.0, d_x)
			var my: float = 1.0 - _smoothstep(0.55, 0.98, d_y)
			a = clampf(mx * my, 0.0, 1.0)
		"smoke":
			var b0: float = _smooth_falloff(Vector2(nx, ny).length(), 0.78)
			var b1: float = _smooth_falloff(Vector2(nx - 0.26, ny + 0.12).length(), 0.56)
			var b2: float = _smooth_falloff(Vector2(nx + 0.24, ny - 0.14).length(), 0.54)
			var b3: float = _smooth_falloff(Vector2(nx + 0.10, ny + 0.24).length(), 0.50)
			a = clampf(maxf(maxf(b0, b1), maxf(b2, b3)) * 0.82, 0.0, 1.0)
			lum = clampf(0.84 - ny * 0.14, 0.65, 1.0)
		"star":
			var ax: float = absf(nx)
			var ay: float = absf(ny)
			var cross_d: float = minf(ax * 4.6 + ay * 1.05, ay * 4.6 + ax * 1.05)
			var core: float = _smooth_falloff(Vector2(nx, ny).length(), 0.45)
			var rays: float = clampf(1.0 - _smoothstep(0.68, 1.0, cross_d), 0.0, 1.0)
			a = clampf(maxf(core, rays), 0.0, 1.0)
			lum = clampf(0.88 + core * 0.18, 0.0, 1.0)
		_:  # "circle"
			var d: float = Vector2(nx, ny).length()
			a = _smooth_falloff(d, 0.96)
			lum = clampf(1.05 - d * 0.15, 0.85, 1.0)
	return Color(lum, lum, lum, a)


static func _smooth_falloff(d: float, radius: float) -> float:
	if d >= radius:
		return 0.0
	var t: float = 1.0 - d / radius
	return t * t * (3.0 - 2.0 * t)


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 <= 0.00001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
