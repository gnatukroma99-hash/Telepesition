class_name VfxAssets
extends RefCounted
## Static cached procedural textures, ArrayMeshes, and material/slot builders for BattleVFX3D.

const NEUTRAL_COLOR: Color = Color("#ffb838")

const F_ALPHA: int = 0
const F_ADD: int = 1
const F_ALIGN: int = 2
const F_ADD_ALIGN: int = 3

const SF_NONE: int = 0
const SF_SOLID: int = 1
const SF_VFADE: int = 2
const SF_FOAM: int = 4
const MF_BEAM: int = 8
const MF_WIPE: int = 16

const SH_PART_ADD: Shader = preload("res://shaders/vfx_particle_add.gdshader")
const SH_PART_ALPHA: Shader = preload("res://shaders/vfx_particle_alpha.gdshader")
const SH_BEAM: Shader = preload("res://shaders/vfx_beam.gdshader")
const SH_SHELL: Shader = preload("res://shaders/vfx_shell.gdshader")
const SH_ULT_ECLIPSE: Shader = preload("res://shaders/vfx_ult_eclipse.gdshader")
const SH_ULT_CLOCK: Shader = preload("res://shaders/vfx_ult_clock.gdshader")
const SH_ULT_AURORA: Shader = preload("res://shaders/vfx_ult_aurora.gdshader")
const SH_ULT_SIGIL: Shader = preload("res://shaders/vfx_ult_sigil.gdshader")
const SH_ULT_SURFACE: Shader = preload("res://shaders/vfx_ult_surface.gdshader")

static var _tex_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}


static func ensure_cached() -> void:
	if _tex_cache.is_empty():
		for kind: String in [
			"circle", "star", "spark", "leaf", "shard", "ring", "smoke", "arrow", "zigzag",
			"bat", "drop", "snowflake", "glitch_bar", "heart",
		]:
			_tex_cache[kind] = _build_tex(kind)
	if _mesh_cache.is_empty():
		_mesh_cache["quad"] = _build_quad_mesh()
		_mesh_cache["ring"] = _build_ring_mesh(0.66, 1.0, 32)
		_mesh_cache["ring_wide"] = _build_ring_mesh(0.52, 1.0, 36)
		_mesh_cache["beam"] = _build_beam_mesh()
		_mesh_cache["bolt"] = _build_bolt_mesh()
		_mesh_cache["arc"] = _build_arc_mesh()
		_mesh_cache["sphere"] = _build_sphere_mesh(0.5, 14, 10)
		_mesh_cache["wave"] = _build_wave_mesh()
		_mesh_cache["rock"] = _build_rock_mesh()
		_mesh_cache["shard"] = _build_shard_mesh()
		_mesh_cache["arrow"] = _build_arrow_mesh()
		_mesh_cache["tendril"] = _build_tendril_mesh()
		_mesh_cache["pillar"] = _build_pillar_mesh()
		_mesh_cache["cone"] = _build_cone_mesh()
		_mesh_cache["star3d"] = _build_star3d_mesh()
		_mesh_cache["disc"] = _build_disc_mesh()
		_mesh_cache["ribbon_arc"] = _build_ribbon_arc_mesh()
		_mesh_cache["pumpkin3d"] = _build_pumpkin_mesh()
		_mesh_cache["crystal_cluster"] = _build_crystal_cluster_mesh()
		_mesh_cache["minion3d"] = _build_minion_mesh()
		_mesh_cache["clock_hand"] = _build_clock_hand_mesh()
		_mesh_cache["wing_flare"] = _build_wing_flare_mesh()
		_mesh_cache["heart3d"] = _build_heart3d_mesh()
		_mesh_cache["drop3d"] = _build_drop3d_mesh()
		_mesh_cache["whip_tentacle"] = _build_whip_tentacle_mesh()


static func get_tex(kind: String) -> ImageTexture:
	ensure_cached()
	return _tex_cache.get(kind, _tex_cache["circle"])


static func get_mesh(kind: String) -> ArrayMesh:
	ensure_cached()
	return _mesh_cache.get(kind, _mesh_cache["quad"])


static func make_particle_slot(parent: Node3D, additive: bool) -> Dictionary:
	var p := CPUParticles3D.new()
	p.mesh = get_mesh("quad")
	var mat := ShaderMaterial.new()
	mat.shader = SH_PART_ADD if additive else SH_PART_ALPHA
	mat.set_shader_parameter("albedo_tex", get_tex("circle"))
	p.material_override = mat
	p.one_shot = true
	p.local_coords = false
	p.emitting = false
	p.visible = false
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	grad.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	p.color_ramp = grad
	parent.add_child(p)
	return {
		"node": p, "mat": mat, "curve": curve, "grad": grad,
		"busy": false, "left": 0.0, "count": 0,
	}


static func make_mesh_slot(parent: Node3D, is_beam: bool) -> Dictionary:
	var mi := MeshInstance3D.new()
	mi.mesh = get_mesh("ring")
	var mat := ShaderMaterial.new()
	mat.shader = SH_BEAM if is_beam else SH_SHELL
	mi.material_override = mat
	mi.visible = false
	parent.add_child(mi)
	return {
		"node": mi, "mat": mat, "busy": false, "t": 0.0, "dur": 0.3,
		"p0": Vector3.ZERO, "p1": Vector3.ZERO, "s0": Vector3.ONE, "s1": Vector3.ONE,
		"spin": Vector3.ZERO, "arc_h": 0.0, "base_alpha": 1.0, "wipe": false,
	}


static func make_ult_slot(parent: Node3D) -> Dictionary:
	var mi := MeshInstance3D.new()
	mi.mesh = get_mesh("disc")
	var mats: Dictionary = {}
	var shaders: Dictionary = {
		"eclipse": SH_ULT_ECLIPSE,
		"clock": SH_ULT_CLOCK,
		"aurora": SH_ULT_AURORA,
		"sigil": SH_ULT_SIGIL,
		"surface": SH_ULT_SURFACE,
	}
	for k: String in shaders:
		var m := ShaderMaterial.new()
		m.shader = shaders[k]
		mats[k] = m
	mi.material_override = mats["sigil"]
	mi.visible = false
	parent.add_child(mi)
	return {
		"node": mi, "mats": mats, "mat": mats["sigil"], "busy": false, "t": 0.0, "dur": 0.6,
		"p0": Vector3.ZERO, "p1": Vector3.ZERO, "s0": Vector3.ONE, "s1": Vector3.ONE,
		"spin": Vector3.ZERO, "arc_h": 0.0, "base_alpha": 1.0,
		"track_node": null, "track_off": Vector3.ZERO, "shatter_anim": false,
		"orbit_rad": 0.0, "orbit_spd": 0.0, "orbit_ang": 0.0,
	}


static func build_status_loop(handle: Node3D, status_id: String) -> Node3D:
	if status_id == "burn":
		return _build_burn_loop(handle)
	if status_id == "freeze":
		return _build_freeze_loop(handle)
	if status_id == "stun":
		return _build_stun_loop(handle)
	if status_id == "curse":
		return _build_curse_loop(handle)
	return null


static func orient_along(node: Node3D, from_pos: Vector3, to_pos: Vector3) -> void:
	var d: Vector3 = to_pos - from_pos
	if d.length_squared() < 0.0001:
		return
	var up: Vector3 = Vector3.RIGHT if absf(d.normalized().dot(Vector3.UP)) > 0.96 else Vector3.UP
	node.look_at(to_pos, up)


static func element_color(element: int) -> Color:
	if element < 0 or element >= GameData.ELEMENTS.size():
		return NEUTRAL_COLOR
	return Color(str(GameData.ELEMENTS[element]["c"]))


static func status_color(status_id: String) -> Color:
	if status_id == "burn":
		return Color("#ff5a26")
	if status_id == "freeze":
		return Color("#4cd4ff")
	if status_id == "curse":
		return Color("#9b5cff")
	return Color("#ffd426")


static func smoothstep_f(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


# --- Persistent status loop subtrees --------------------------------------------------------------

static func _build_burn_loop(handle: Node3D) -> Node3D:
	var flames: CPUParticles3D = _make_loop_particles(
		"smoke", Color("#ff4214"), Color("#ffe658"), Vector3(14, 0.74, 0.40),
		Vector4(0.24, 0.36, 0.5, 1.3), Vector3.UP, Vector3(0.0, 1.4, 0.0), 38.0, F_ALPHA
	)
	flames.position = Vector3(0.0, 0.32, 0.0)
	handle.add_child(flames)
	var sparks: CPUParticles3D = _make_loop_particles(
		"spark", Color("#ff7b1c"), Color("#fff699"), Vector3(10, 0.66, 0.38),
		Vector4(0.18, 0.28, 0.8, 1.8), Vector3.UP, Vector3(0.0, 1.8, 0.0), 42.0, F_ALPHA | F_ALIGN
	)
	sparks.position = Vector3(0.0, 0.42, 0.0)
	handle.add_child(sparks)
	var orbit := Node3D.new()
	orbit.position = Vector3(0.0, 0.14, 0.0)
	handle.add_child(orbit)
	for i in 3:
		var ang: float = float(i) * (TAU / 3.0)
		var mi := MeshInstance3D.new()
		mi.mesh = get_mesh("tendril")
		var mat := ShaderMaterial.new()
		mat.shader = SH_SHELL
		mat.set_shader_parameter("main_color", Color("#ff5a18"))
		mat.set_shader_parameter("rim_color", Color("#ffe868"))
		mat.set_shader_parameter("outline_band", 0.24)
		mat.set_shader_parameter("solid_mode", 1.0)
		mat.set_shader_parameter("fade_alpha", 0.94)
		mi.material_override = mat
		mi.position = Vector3(cos(ang) * 0.42, 0.0, sin(ang) * 0.42)
		mi.scale = Vector3(0.55, 0.48, 0.55)
		mi.rotation.y = ang
		orbit.add_child(mi)
	return orbit


static func _build_freeze_loop(handle: Node3D) -> Node3D:
	var p: CPUParticles3D = _make_loop_particles(
		"smoke", Color("#6ce0ff"), Color.WHITE, Vector3(10, 1.05, 0.34),
		Vector4(0.26, 0.42, 0.18, 0.45), Vector3.UP, Vector3(0.0, -0.25, 0.0), 110.0, F_ALPHA
	)
	p.position = Vector3(0.0, 0.36, 0.0)
	handle.add_child(p)
	var orbit := Node3D.new()
	orbit.position = Vector3(0.0, 0.44, 0.0)
	handle.add_child(orbit)
	for i in 3:
		var ang: float = float(i) * (TAU / 3.0)
		var mi := MeshInstance3D.new()
		mi.mesh = get_mesh("shard")
		var mat := ShaderMaterial.new()
		mat.shader = SH_SHELL
		mat.set_shader_parameter("main_color", Color("#4cd4ff"))
		mat.set_shader_parameter("rim_color", Color.WHITE)
		mat.set_shader_parameter("fade_alpha", 0.90)
		mat.set_shader_parameter("solid_mode", 0.78)
		mat.set_shader_parameter("outline_band", 0.26)
		mi.material_override = mat
		mi.position = Vector3(cos(ang) * 0.42, 0.0, sin(ang) * 0.42)
		mi.scale = Vector3.ONE * 0.34
		mi.rotation = Vector3(-0.35, -ang, 0.2)
		orbit.add_child(mi)
	return orbit


static func _build_stun_loop(handle: Node3D) -> Node3D:
	var orbit := Node3D.new()
	orbit.position = Vector3(0.0, 1.08, 0.0)
	handle.add_child(orbit)
	for i in 3:
		var ang: float = float(i) * (TAU / 3.0)
		var mi := MeshInstance3D.new()
		mi.mesh = get_mesh("star3d")
		var mat := ShaderMaterial.new()
		mat.shader = SH_SHELL
		mat.set_shader_parameter("main_color", Color("#ffd426"))
		mat.set_shader_parameter("rim_color", Color("#fff9c4"))
		mat.set_shader_parameter("outline_band", 0.30)
		mat.set_shader_parameter("solid_mode", 1.0)
		mat.set_shader_parameter("fade_alpha", 1.0)
		mi.material_override = mat
		mi.position = Vector3(cos(ang) * 0.34, 0.0, sin(ang) * 0.34)
		mi.scale = Vector3.ONE * 0.26
		orbit.add_child(mi)
	return orbit


static func _build_curse_loop(handle: Node3D) -> Node3D:
	var p: CPUParticles3D = _make_loop_particles(
		"smoke", Color("#321259"), Color("#c874ff"), Vector3(11, 0.96, 0.32),
		Vector4(0.30, 0.46, 0.35, 0.9), Vector3.UP, Vector3(0.0, 0.7, 0.0), 42.0, F_ALPHA
	)
	p.position = Vector3(0.0, 0.30, 0.0)
	handle.add_child(p)
	var orbit := Node3D.new()
	orbit.position = Vector3(0.0, 0.06, 0.0)
	handle.add_child(orbit)
	var ring := MeshInstance3D.new()
	ring.mesh = get_mesh("ring")
	var mat := ShaderMaterial.new()
	mat.shader = SH_SHELL
	mat.set_shader_parameter("main_color", Color("#6e24d6"))
	mat.set_shader_parameter("rim_color", Color("#f09cff"))
	mat.set_shader_parameter("outline_band", 0.0)
	mat.set_shader_parameter("solid_mode", 1.0)
	mat.set_shader_parameter("fade_alpha", 0.92)
	ring.material_override = mat
	ring.scale = Vector3(0.60, 1.0, 0.60)
	orbit.add_child(ring)
	return orbit


static func _make_loop_particles(
	tex_name: String, col_a: Color, col_b: Color, amt_life_rad: Vector3,
	sc_vel: Vector4, dir: Vector3, grav: Vector3, spread: float, flags: int
) -> CPUParticles3D:
	var additive: bool = (flags & F_ADD) != 0
	var align_y: bool = (flags & F_ALIGN) != 0
	var p := CPUParticles3D.new()
	p.mesh = get_mesh("quad")
	var mat := ShaderMaterial.new()
	mat.shader = SH_PART_ADD if additive else SH_PART_ALPHA
	mat.set_shader_parameter("albedo_tex", get_tex(tex_name))
	mat.set_shader_parameter("billboard", 0 if align_y else 1)
	p.material_override = mat
	p.local_coords = false
	p.one_shot = false
	p.amount = int(amt_life_rad.x)
	p.lifetime = amt_life_rad.y
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = amt_life_rad.z
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = sc_vel.z
	p.initial_velocity_max = sc_vel.w
	p.gravity = grav
	p.scale_amount_min = sc_vel.x
	p.scale_amount_max = sc_vel.y
	p.particle_flag_align_y = align_y
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.65))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([col_b, col_a, Color(col_a.r, col_a.g, col_a.b, 0.0)])
	p.color_ramp = grad
	p.emitting = true
	return p


# --- Procedural soft textures ---------------------------------------------------------------------

static func _build_tex(kind: String) -> ImageTexture:
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var inv: float = 2.0 / float(sz - 1)
	for py in sz:
		var y: float = float(py) * inv - 1.0
		for px in sz:
			var x: float = float(px) * inv - 1.0
			var a: float = _sample_tex_alpha(kind, x, y)
			var lum: float = clampf(0.84 + a * 0.22, 0.0, 1.0)
			img.set_pixel(px, py, Color(lum, lum, lum, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


static func _sample_tex_alpha(kind: String, x: float, y: float) -> float:
	var r: float = sqrt(x * x + y * y)
	match kind:
		"circle":
			return pow(clampf(1.0 - r, 0.0, 1.0), 1.6)
		"star":
			var d: float = minf(absf(x) + absf(y) * 3.8, absf(y) + absf(x) * 3.8)
			var spk: float = clampf(1.0 - d * 1.12, 0.0, 1.0)
			var cr: float = pow(clampf(1.0 - r * 1.45, 0.0, 1.0), 1.8)
			return clampf(maxf(spk, cr), 0.0, 1.0)
		"spark":
			var sx: float = absf(x) * (2.6 + maxf(0.0, y) * 1.8)
			var sy: float = absf(y + 0.08) * 1.05
			return pow(clampf(1.0 - sqrt(sx * sx + sy * sy), 0.0, 1.0), 1.35)
		"leaf":
			var ly: float = y * 0.92
			var lx: float = absf(x) * (1.28 + 0.45 * ly * ly)
			var l1: float = 1.0 - Vector2(lx - 0.14, ly + 0.14).length() * 1.75
			var l2: float = 1.0 - Vector2(lx, ly - 0.22).length() * 1.7
			var stm: float = 1.0 - maxf(absf(x) * 9.0, absf(y - 0.62) * 3.5)
			return clampf(maxf(maxf(l1, l2), stm * 0.7) * 2.2, 0.0, 1.0)
		"shard":
			return clampf((1.0 - (absf(x) * 1.55 + absf(y) * 0.98)) * 2.8, 0.0, 1.0)
		"ring":
			return clampf(1.0 - absf(r - 0.68) / 0.24, 0.0, 1.0)
		"smoke":
			var b0: float = 1.0 - r * 1.25
			var b1: float = 1.0 - Vector2(x - 0.26, y + 0.12).length() * 1.55
			var b2: float = 1.0 - Vector2(x + 0.24, y + 0.10).length() * 1.60
			var b3: float = 1.0 - Vector2(x, y - 0.22).length() * 1.55
			return clampf(maxf(maxf(b0, b1), maxf(b2, b3)) * 1.6, 0.0, 1.0)
		"arrow":
			var hd: float = 1.0 - (absf(x) * 1.2 + maxf(0.0, y + 0.15) * 1.2)
			var sh: float = 1.0 - maxf(absf(x) * 3.6, absf(y - 0.35) * 2.0)
			return clampf(maxf(hd, sh) * 2.5, 0.0, 1.0)
		"zigzag":
			var zx: float = x - (0.28 if y < -0.15 else (-0.28 if y < 0.25 else 0.22))
			var my: float = 1.0 - smoothstep_f(0.75, 0.95, absf(y))
			return clampf((1.0 - absf(zx + y * 0.45) * 5.2) * my * 2.2, 0.0, 1.0)
		"bat":
			var ax: float = absf(x)
			var b_body: float = 1.0 - Vector2(ax * 3.8, (y - 0.05) * 2.4).length()
			var ear: float = 1.0 - Vector2((ax - 0.14) * 6.5, (y + 0.32) * 4.5).length()
			var wing_top: float = -0.32 + (ax - 0.48) * (ax - 0.48) * 1.4
			var wing_bot: float = 0.24 - absf(sin(ax * 7.5)) * 0.18 + ax * 0.12
			var wing: float = (
				(1.0 - smoothstep_f(0.82, 0.96, ax))
				* smoothstep_f(wing_top - 0.08, wing_top + 0.06, y)
				* (1.0 - smoothstep_f(wing_bot - 0.06, wing_bot + 0.08, y))
			)
			return clampf(maxf(maxf(b_body * 1.8, ear * 1.6), wing * 1.4), 0.0, 1.0)
		"drop":
			var dy: float = y - 0.12
			var w: float = 0.48 * clampf(0.65 + y * 0.55, 0.12, 0.85)
			var dd: float = sqrt((x / w) * (x / w) + dy * dy * 1.45)
			return clampf((1.0 - dd) * 2.6, 0.0, 1.0)
		"snowflake":
			var ang: float = atan2(y, x)
			var spk6: float = pow(absf(cos(ang * 3.0)), 6.0)
			var arm: float = spk6 * (1.0 - smoothstep_f(0.76, 0.95, r))
			var br: float = (1.0 - absf(r - 0.48) * 5.5) * pow(absf(cos(ang * 6.0)), 3.0)
			var core: float = 1.0 - r * 2.8
			return clampf(maxf(maxf(arm * 1.3, br), core) * 1.4, 0.0, 1.0)
		"glitch_bar":
			var b_main: float = (1.0 - smoothstep_f(0.72, 0.88, absf(x))) * (
				1.0 - smoothstep_f(0.16, 0.26, absf(y))
			)
			var b_off: float = (1.0 - smoothstep_f(0.45, 0.58, absf(x - 0.24))) * (
				1.0 - smoothstep_f(0.10, 0.18, absf(y + 0.34))
			)
			return clampf(maxf(b_main, b_off * 0.85), 0.0, 1.0)
		"heart":
			var hx: float = absf(x) * 1.18
			var hy: float = -y * 1.18 + 0.12
			var q: float = hx * hx + (hy - sqrt(hx) * 0.58) * (hy - sqrt(hx) * 0.58)
			return clampf((0.52 - q) * 4.5, 0.0, 1.0)
	return clampf(1.0 - r, 0.0, 1.0)


# --- Procedural ArrayMesh generators --------------------------------------------------------------

static func _st_quad(
	st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
	u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2
) -> void:
	_st_tri(st, p0, p1, p2, u0, u1, u2)
	_st_tri(st, p0, p2, p3, u0, u2, u3)


static func _st_tri(
	st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3,
	u0: Vector2, u1: Vector2, u2: Vector2
) -> void:
	var n: Vector3 = (p1 - p0).cross(p2 - p0).normalized()
	st.set_normal(n if n.length_squared() >= 0.001 else Vector3.UP)
	st.set_uv(u0)
	st.add_vertex(p0)
	st.set_uv(u1)
	st.add_vertex(p1)
	st.set_uv(u2)
	st.add_vertex(p2)


static func _build_quad_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_quad(
		st, Vector3(-0.5, -0.5, 0.0), Vector3(0.5, -0.5, 0.0),
		Vector3(0.5, 0.5, 0.0), Vector3(-0.5, 0.5, 0.0),
		Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0)
	)
	return st.commit()


static func _build_ring_mesh(r_in: float, r_out: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var a0: float = u0 * TAU
		var a1: float = u1 * TAU
		_st_quad(
			st, Vector3(cos(a0) * r_in, 0.0, sin(a0) * r_in),
			Vector3(cos(a1) * r_in, 0.0, sin(a1) * r_in),
			Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out),
			Vector3(cos(a0) * r_out, 0.0, sin(a0) * r_out),
			Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0)
		)
	return st.commit()


static func _build_beam_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rot_i in 2:
		var off: Vector3 = Vector3(0.5, 0.0, 0.0) if rot_i == 0 else Vector3(0.0, 0.5, 0.0)
		_st_quad(
			st, -off, Vector3(0.0, 0.0, -1.0) - off, Vector3(0.0, 0.0, -1.0) + off, off,
			Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
		)
	return st.commit()


static func _build_bolt_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = [
		Vector3.ZERO, Vector3(0.14, 0.06, -0.14), Vector3(-0.16, -0.05, -0.29),
		Vector3(0.18, 0.08, -0.45), Vector3(-0.15, -0.06, -0.62), Vector3(0.14, 0.05, -0.78),
		Vector3(-0.08, -0.02, -0.90), Vector3(0.0, 0.0, -1.0),
	]
	for p_axis in 2:
		var side: Vector3 = Vector3(0.09, 0.0, 0.0) if p_axis == 0 else Vector3(0.0, 0.09, 0.0)
		for i in pts.size() - 1:
			var u0: float = float(i) / float(pts.size() - 1)
			var u1: float = float(i + 1) / float(pts.size() - 1)
			_st_quad(
				st, pts[i] - side, pts[i + 1] - side, pts[i + 1] + side, pts[i] + side,
				Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0)
			)
	return st.commit()


static func _build_arc_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var u0: float = float(i) / 16.0
		var u1: float = float(i + 1) / 16.0
		var a0: float = lerpf(-1.45, 1.45, u0)
		var a1: float = lerpf(-1.45, 1.45, u1)
		var w0: float = 0.05 + sin(u0 * PI) * 0.24
		var w1: float = 0.05 + sin(u1 * PI) * 0.24
		_st_quad(
			st, Vector3(cos(a0) * (1.0 - w0), 0.0, sin(a0) * (1.0 - w0)),
			Vector3(cos(a1) * (1.0 - w1), 0.0, sin(a1) * (1.0 - w1)),
			Vector3(cos(a1) * (1.0 + w1 * 0.4), 0.08, sin(a1) * (1.0 + w1 * 0.4)),
			Vector3(cos(a0) * (1.0 + w0 * 0.4), 0.08, sin(a0) * (1.0 + w0 * 0.4)),
			Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0)
		)
	return st.commit()


static func _build_sphere_mesh(rad: float, lon: int, lat: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in lat:
		var v0: float = float(j) / float(lat)
		var v1: float = float(j + 1) / float(lat)
		for i in lon:
			var u0: float = float(i) / float(lon)
			var u1: float = float(i + 1) / float(lon)
			_st_quad(
				st, _sph(u0, v0, rad), _sph(u1, v0, rad), _sph(u1, v1, rad), _sph(u0, v1, rad),
				Vector2(u0, 1.0 - v0), Vector2(u1, 1.0 - v0),
				Vector2(u1, 1.0 - v1), Vector2(u0, 1.0 - v1)
			)
	st.generate_normals()
	return st.commit()


static func _sph(u: float, v: float, rad: float) -> Vector3:
	var th: float = v * PI
	var ph: float = u * TAU
	return Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph)) * rad


static func _build_wave_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 8:
		var v0: float = float(j) / 8.0
		var v1: float = float(j + 1) / 8.0
		for i in 10:
			var u0: float = float(i) / 10.0
			var u1: float = float(i + 1) / 10.0
			_st_quad(
				st, _wave_pt(u0, v0), _wave_pt(u1, v0), _wave_pt(u1, v1), _wave_pt(u0, v1),
				Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)
			)
	st.generate_normals()
	return st.commit()


static func _wave_pt(u: float, v: float) -> Vector3:
	var arch: float = 0.68 + 0.32 * sin(u * PI)
	var y: float = sin(minf(v * 2.15, 1.85)) * 0.84 * arch
	var z: float = (0.35 - v * 0.72 - maxf(0.0, v - 0.55) * 0.55) * arch
	return Vector3((u - 0.5) * 1.22, y, z)


static func _build_rock_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 5:
		var v0: float = float(j) / 5.0
		var v1: float = float(j + 1) / 5.0
		for i in 7:
			var u0: float = float(i) / 7.0
			var u1: float = float(i + 1) / 7.0
			_st_quad(
				st, _rock_pt(u0, v0), _rock_pt(u1, v0), _rock_pt(u1, v1), _rock_pt(u0, v1),
				Vector2(u0, 1.0 - v0), Vector2(u1, 1.0 - v0),
				Vector2(u1, 1.0 - v1), Vector2(u0, 1.0 - v1)
			)
	return st.commit()


static func _rock_pt(u: float, v: float) -> Vector3:
	var ph: float = u * TAU
	var th: float = v * PI
	var r: float = 0.32 + 0.08 * sin(ph * 3.0 + th * 2.0) * cos(th * 3.0)
	return Vector3(sin(th) * cos(ph) * r, cos(th) * r * 0.88, sin(th) * sin(ph) * r)


static func _build_shard_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip: Vector3 = Vector3(0.0, 0.0, -0.55)
	var tail: Vector3 = Vector3(0.0, 0.0, 0.35)
	var ring: Array[Vector3] = [
		Vector3(0.14, 0.0, 0.0), Vector3(0.0, 0.14, 0.0),
		Vector3(-0.14, 0.0, 0.0), Vector3(0.0, -0.14, 0.0),
	]
	for i in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		_st_tri(st, tip, a, b, Vector2(0.5, 1.0), Vector2(0.0, 0.5), Vector2(1.0, 0.5))
		_st_tri(st, tail, b, a, Vector2(0.5, 0.0), Vector2(1.0, 0.5), Vector2(0.0, 0.5))
	return st.commit()


static func _build_arrow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip: Vector3 = Vector3(0.0, 0.0, -0.60)
	var hl: Vector3 = Vector3(-0.42, 0.0, -0.02)
	var hr: Vector3 = Vector3(0.42, 0.0, -0.02)
	var ht: Vector3 = Vector3(0.0, 0.12, -0.02)
	var hb: Vector3 = Vector3(0.0, -0.12, -0.02)
	for pair: Array in [[hl, ht], [ht, hr], [hr, hb], [hb, hl]]:
		_st_tri(st, tip, pair[0], pair[1], Vector2(0.5, 1.0), Vector2(0.0, 0.55), Vector2(1.0, 0.55))
	var sl: float = 0.15
	var st_h: float = 0.09
	var z0: float = -0.02
	var z1: float = 0.52
	var f0: Array[Vector3] = [
		Vector3(-sl, st_h, z0), Vector3(sl, st_h, z0),
		Vector3(sl, -st_h, z0), Vector3(-sl, -st_h, z0),
	]
	var f1: Array[Vector3] = [
		Vector3(-sl, st_h, z1), Vector3(sl, st_h, z1),
		Vector3(sl, -st_h, z1), Vector3(-sl, -st_h, z1),
	]
	for i in 4:
		var ni: int = (i + 1) % 4
		_st_quad(
			st, f0[i], f0[ni], f1[ni], f1[i],
			Vector2(0.0, 0.5), Vector2(1.0, 0.5), Vector2(1.0, 0.0), Vector2(0.0, 0.0)
		)
	_st_quad(
		st, f1[3], f1[2], f1[1], f1[0],
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 0.2), Vector2(0.0, 0.2)
	)
	return st.commit()


static func _build_tendril_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 8:
		var v0: float = float(j) / 8.0
		var v1: float = float(j + 1) / 8.0
		var r0: float = lerpf(0.14, 0.015, v0)
		var r1: float = lerpf(0.14, 0.015, v1)
		var c0: Vector3 = Vector3(sin(v0 * 3.8) * 0.14 * v0, v0 * 1.25, cos(v0 * 3.2) * 0.10 * v0)
		var c1: Vector3 = Vector3(sin(v1 * 3.8) * 0.14 * v1, v1 * 1.25, cos(v1 * 3.2) * 0.10 * v1)
		for i in 5:
			var u0: float = float(i) / 5.0
			var u1: float = float(i + 1) / 5.0
			var a0: float = u0 * TAU
			var a1: float = u1 * TAU
			_st_quad(
				st, c0 + Vector3(cos(a0) * r0, 0.0, sin(a0) * r0),
				c0 + Vector3(cos(a1) * r0, 0.0, sin(a1) * r0),
				c1 + Vector3(cos(a1) * r1, 0.0, sin(a1) * r1),
				c1 + Vector3(cos(a0) * r1, 0.0, sin(a0) * r1),
				Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)
			)
	st.generate_normals()
	return st.commit()


static func _build_pillar_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 20:
		var u0: float = float(i) / 20.0
		var u1: float = float(i + 1) / 20.0
		var a0: float = u0 * TAU
		var a1: float = u1 * TAU
		_st_quad(
			st, Vector3(cos(a0) * 0.55, 0.0, sin(a0) * 0.55),
			Vector3(cos(a1) * 0.55, 0.0, sin(a1) * 0.55),
			Vector3(cos(a1) * 0.42, 1.40, sin(a1) * 0.42),
			Vector3(cos(a0) * 0.42, 1.40, sin(a0) * 0.42),
			Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0)
		)
	st.generate_normals()
	return st.commit()


static func _build_cone_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r0: float = 0.09
	var r1: float = 0.42
	for i in 18:
		var u0: float = float(i) / 18.0
		var u1: float = float(i + 1) / 18.0
		var a0: float = u0 * TAU
		var a1: float = u1 * TAU
		_st_quad(
			st, Vector3(cos(a0) * r0, sin(a0) * r0, 0.0),
			Vector3(cos(a1) * r0, sin(a1) * r0, 0.0),
			Vector3(cos(a1) * r1, sin(a1) * r1, -1.0),
			Vector3(cos(a0) * r1, sin(a0) * r1, -1.0),
			Vector2(u0, 0.05), Vector2(u1, 0.05), Vector2(u1, 0.92), Vector2(u0, 0.92)
		)
	st.generate_normals()
	return st.commit()


static func _build_star3d_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var axes: Array[Array] = [
		[Vector3.RIGHT, Vector3.UP],
		[Vector3.FORWARD, Vector3.UP],
		[Vector3.RIGHT, Vector3.FORWARD],
	]
	for pair: Array in axes:
		var ax: Vector3 = pair[0]
		var ay: Vector3 = pair[1]
		for k in 4:
			var ang: float = float(k) * (PI * 0.5)
			var dir: Vector3 = ax * cos(ang) + ay * sin(ang)
			var perp: Vector3 = -ax * sin(ang) + ay * cos(ang)
			_st_tri(
				st, dir * 0.62, perp * 0.14, -perp * 0.14,
				Vector2(0.5, 0.95), Vector2(0.0, 0.5), Vector2(1.0, 0.5)
			)
	return st.commit()


static func _build_disc_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_quad(
		st, Vector3(-1.0, -1.0, 0.0), Vector3(1.0, -1.0, 0.0),
		Vector3(1.0, 1.0, 0.0), Vector3(-1.0, 1.0, 0.0),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
	)
	return st.commit()


static func _build_ribbon_arc_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 3:
		var v0: float = float(j) / 3.0
		var v1: float = float(j + 1) / 3.0
		for i in 18:
			var u0: float = float(i) / 18.0
			var u1: float = float(i + 1) / 18.0
			_st_quad(
				st, _arc_pt(u0, v0), _arc_pt(u1, v0), _arc_pt(u1, v1), _arc_pt(u0, v1),
				Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)
			)
	st.generate_normals()
	return st.commit()


static func _arc_pt(u: float, v: float) -> Vector3:
	var x: float = (u - 0.5) * 3.8
	var arch_y: float = sin(u * PI) * 0.58 + v * 1.32
	var z: float = sin(u * PI * 1.8) * 0.48 - cos(u * PI) * 0.25 + v * 0.14
	return Vector3(x, arch_y, z)


static func _build_pumpkin_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 10:
		var v0: float = float(j) / 10.0
		var v1: float = float(j + 1) / 10.0
		for i in 16:
			var u0: float = float(i) / 16.0
			var u1: float = float(i + 1) / 16.0
			_st_quad(
				st, _pump_pt(u0, v0), _pump_pt(u1, v0), _pump_pt(u1, v1), _pump_pt(u0, v1),
				Vector2(u0, 1.0 - v0), Vector2(u1, 1.0 - v0),
				Vector2(u1, 1.0 - v1), Vector2(u0, 1.0 - v1)
			)
	# Curved pumpkin stem on top
	for i in 5:
		var a0: float = float(i) / 5.0 * TAU
		var a1: float = float(i + 1) / 5.0 * TAU
		var b0 := Vector3(cos(a0) * 0.06, 0.28, sin(a0) * 0.06)
		var b1 := Vector3(cos(a1) * 0.06, 0.28, sin(a1) * 0.06)
		var t0 := Vector3(cos(a0) * 0.03 + 0.05, 0.45, sin(a0) * 0.03)
		var t1 := Vector3(cos(a1) * 0.03 + 0.05, 0.45, sin(a1) * 0.03)
		_st_quad(
			st, b0, b1, t1, t0,
			Vector2(0.0, 0.90), Vector2(1.0, 0.90), Vector2(1.0, 0.98), Vector2(0.0, 0.98)
		)
	st.generate_normals()
	return st.commit()


static func _pump_pt(u: float, v: float) -> Vector3:
	var th: float = v * PI
	var ph: float = (u - 0.5) * TAU
	var rib: float = 1.0 + 0.09 * cos(ph * 10.0) * sin(th)
	var r: float = 0.36 * rib
	return Vector3(sin(th) * sin(ph) * r, cos(th) * 0.30, sin(th) * cos(ph) * r)


static func _add_spire(
	st: SurfaceTool, base: Vector3, tip: Vector3, rad: float, sides: int
) -> void:
	var axis: Vector3 = (tip - base).normalized()
	var ref: Vector3 = Vector3.RIGHT if absf(axis.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var tx: Vector3 = axis.cross(ref).normalized()
	var tz: Vector3 = tx.cross(axis).normalized()
	var mid: Vector3 = base.lerp(tip, 0.68)
	for i in sides:
		var a0: float = float(i) / float(sides) * TAU
		var a1: float = float(i + 1) / float(sides) * TAU
		var d0: Vector3 = tx * cos(a0) + tz * sin(a0)
		var d1: Vector3 = tx * cos(a1) + tz * sin(a1)
		var p0: Vector3 = base + d0 * rad
		var p1: Vector3 = base + d1 * rad
		var m0: Vector3 = mid + d0 * (rad * 0.72)
		var m1: Vector3 = mid + d1 * (rad * 0.72)
		var u0: float = float(i) / float(sides)
		var u1: float = float(i + 1) / float(sides)
		_st_quad(
			st, p0, p1, m1, m0,
			Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.7), Vector2(u0, 0.7)
		)
		_st_tri(st, m0, m1, tip, Vector2(u0, 0.7), Vector2(u1, 0.7), Vector2(0.5, 1.0))


static func _build_crystal_cluster_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_spire(st, Vector3(0.0, 0.0, 0.0), Vector3(0.04, 1.18, -0.02), 0.19, 5)
	_add_spire(st, Vector3(-0.18, 0.0, 0.08), Vector3(-0.46, 0.80, 0.22), 0.14, 5)
	_add_spire(st, Vector3(0.18, 0.0, -0.06), Vector3(0.42, 0.68, -0.24), 0.13, 5)
	return st.commit()


static func _build_minion_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Faceted Nu-Nu crystal-golem dome body + front vacuum nozzle + twin horns
	var rings: Array[Vector2] = [
		Vector2(0.0, 0.22), Vector2(0.18, 0.26), Vector2(0.42, 0.23), Vector2(0.58, 0.12),
	]
	for j in rings.size() - 1:
		var y0: float = rings[j].x
		var r0: float = rings[j].y
		var y1: float = rings[j + 1].x
		var r1: float = rings[j + 1].y
		for i in 8:
			var a0: float = float(i) / 8.0 * TAU
			var a1: float = float(i + 1) / 8.0 * TAU
			_st_quad(
				st, Vector3(cos(a0) * r0, y0, sin(a0) * r0),
				Vector3(cos(a1) * r0, y0, sin(a1) * r0),
				Vector3(cos(a1) * r1, y1, sin(a1) * r1),
				Vector3(cos(a0) * r1, y1, sin(a0) * r1),
				Vector2(float(i) / 8.0, y0 * 1.5), Vector2(float(i + 1) / 8.0, y0 * 1.5),
				Vector2(float(i + 1) / 8.0, y1 * 1.5), Vector2(float(i) / 8.0, y1 * 1.5)
			)
	_add_spire(st, Vector3(0.0, 0.28, -0.18), Vector3(0.0, 0.30, -0.58), 0.09, 5)
	_add_spire(st, Vector3(-0.14, 0.44, 0.0), Vector3(-0.26, 0.78, 0.04), 0.06, 4)
	_add_spire(st, Vector3(0.14, 0.44, 0.0), Vector3(0.26, 0.78, 0.04), 0.06, 4)
	return st.commit()


static func _build_clock_hand_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := Vector3(0.0, -0.12, 0.0)
	var l := Vector3(-0.055, 0.18, 0.0)
	var r := Vector3(0.055, 0.18, 0.0)
	var t := Vector3(0.0, 0.88, 0.0)
	for z_sign: float in [1.0, -1.0]:
		var c := Vector3(0.0, 0.20, 0.035 * z_sign)
		var a1: Vector3 = l if z_sign > 0.0 else r
		var a2: Vector3 = r if z_sign > 0.0 else l
		_st_tri(st, b, a1, c, Vector2(0.5, 0.0), Vector2(0.0, 0.25), Vector2(0.5, 0.3))
		_st_tri(st, b, c, a2, Vector2(0.5, 0.0), Vector2(0.5, 0.3), Vector2(1.0, 0.25))
		_st_tri(st, c, a1, t, Vector2(0.5, 0.3), Vector2(0.0, 0.25), Vector2(0.5, 1.0))
		_st_tri(st, c, t, a2, Vector2(0.5, 0.3), Vector2(0.5, 1.0), Vector2(1.0, 0.25))
	return st.commit()


static func _build_wing_flare_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var feathers: Array[Vector4] = [
		Vector4(1.48, 0.96, 0.18, 0.05), Vector4(1.36, 0.62, 0.17, 0.22),
		Vector4(1.18, 0.28, 0.16, 0.42), Vector4(0.95, -0.04, 0.14, 0.64),
		Vector4(0.70, -0.28, 0.12, 0.84),
	]
	for f: Vector4 in feathers:
		var rt := Vector3(0.08, 0.05 - f.w * 0.20, 0.0)
		var tp := Vector3(f.x, f.y, -0.18 - f.w * 0.08)
		var md: Vector3 = rt.lerp(tp, 0.52)
		var up := Vector3(-0.08, f.z, 0.06)
		var u_r := Vector2(0.0, f.w)
		var u_m := Vector2(0.5, f.w)
		_st_tri(st, rt, md + up, tp, u_r, u_m, Vector2(1.0, 1.0))
		_st_tri(st, rt, tp, md - up * 0.65, u_r, Vector2(1.0, 1.0), u_m)
	st.generate_normals()
	return st.commit()


static func _build_heart3d_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector2] = []
	for i in 20:
		var a: float = float(i) / 20.0 * TAU
		var s: float = sin(a)
		var hx: float = 0.025 * 16.0 * s * s * s
		var hy: float = 0.025 * (
			13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)
		)
		pts.append(Vector2(hx, hy))
	var cf := Vector3(0.0, 0.02, 0.17)
	var cb := Vector3(0.0, 0.02, -0.17)
	for i in 20:
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[(i + 1) % 20]
		var v0 := Vector3(p0.x, p0.y, 0.0)
		var v1 := Vector3(p1.x, p1.y, 0.0)
		var u0 := Vector2(p0.x + 0.5, p0.y + 0.5)
		var u1 := Vector2(p1.x + 0.5, p1.y + 0.5)
		_st_tri(st, cf, v0, v1, Vector2(0.5, 0.55), u0, u1)
		_st_tri(st, cb, v1, v0, Vector2(0.5, 0.55), u1, u0)
	st.generate_normals()
	return st.commit()


static func _build_drop3d_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 8:
		var v0: float = float(j) / 8.0
		var v1: float = float(j + 1) / 8.0
		for i in 10:
			var u0: float = float(i) / 10.0
			var u1: float = float(i + 1) / 10.0
			_st_quad(
				st, _drop_pt(u0, v0), _drop_pt(u1, v0), _drop_pt(u1, v1), _drop_pt(u0, v1),
				Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)
			)
	st.generate_normals()
	return st.commit()


static func _drop_pt(u: float, v: float) -> Vector3:
	var ph: float = u * TAU
	var r: float = 0.22 * sin(v * PI) * pow(1.0 - v * 0.52, 0.85)
	var y: float = (v - 0.38) * 0.58
	return Vector3(cos(ph) * r, y, sin(ph) * r)


static func _build_whip_tentacle_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 12:
		var v0: float = float(j) / 12.0
		var v1: float = float(j + 1) / 12.0
		var r0: float = lerpf(0.13, 0.015, v0)
		var r1: float = lerpf(0.13, 0.015, v1)
		var c0 := Vector3(sin(v0 * 5.2) * 0.16 * v0, sin(v0 * 3.8) * 0.12 * v0, -v0)
		var c1 := Vector3(sin(v1 * 5.2) * 0.16 * v1, sin(v1 * 3.8) * 0.12 * v1, -v1)
		for i in 6:
			var a0: float = float(i) / 6.0 * TAU
			var a1: float = float(i + 1) / 6.0 * TAU
			_st_quad(
				st, c0 + Vector3(cos(a0) * r0, sin(a0) * r0, 0.0),
				c0 + Vector3(cos(a1) * r0, sin(a1) * r0, 0.0),
				c1 + Vector3(cos(a1) * r1, sin(a1) * r1, 0.0),
				c1 + Vector3(cos(a0) * r1, sin(a0) * r1, 0.0),
				Vector2(float(i) / 6.0, v0), Vector2(float(i + 1) / 6.0, v0),
				Vector2(float(i + 1) / 6.0, v1), Vector2(float(i) / 6.0, v1)
			)
	st.generate_normals()
	return st.commit()
