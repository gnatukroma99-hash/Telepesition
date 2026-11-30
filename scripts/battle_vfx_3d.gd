# gdlint: disable=max-file-lines
class_name BattleVFX3D
extends Node3D
## Pooled 3D battle effects (CPUParticles3D + custom ArrayMesh shaders). All positions world-space.

const NEUTRAL_COLOR: Color = Color("#ffb838")
const POOL_ADD_SIZE: int = 16
const POOL_ALPHA_SIZE: int = 14
const POOL_BEAM_SIZE: int = 14
const POOL_SHELL_SIZE: int = 14
const PARTICLE_BUDGET: int = 380

const F_ALPHA: int = 0
const F_ADD: int = 1
const F_ALIGN: int = 2
const F_ADD_ALIGN: int = 3

const SF_NONE: int = 0
const SF_SOLID: int = 1
const SF_VFADE: int = 2
const SF_FOAM: int = 4

const SH_PART_ADD: Shader = preload("res://shaders/vfx_particle_add.gdshader")
const SH_PART_ALPHA: Shader = preload("res://shaders/vfx_particle_alpha.gdshader")
const SH_BEAM: Shader = preload("res://shaders/vfx_beam.gdshader")
const SH_SHELL: Shader = preload("res://shaders/vfx_shell.gdshader")

static var _tex_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}

var _warmed: bool = false
var _pool_add: Array[Dictionary] = []
var _pool_alpha: Array[Dictionary] = []
var _pool_beam: Array[Dictionary] = []
var _pool_shell: Array[Dictionary] = []
var _flash_light: OmniLight3D = null
var _flash_t: float = 0.0
var _flash_dur: float = 0.0
var _flash_energy: float = 0.0

var _trails: Array[Dictionary] = []
var _delayed: Array[Dictionary] = []
var _loops: Array[Dictionary] = []


func _ready() -> void:
	_warm_up()


func _process(delta: float) -> void:
	if not _warmed:
		return
	var dt: float = minf(delta, 0.05)
	_step_particles(_pool_add, dt)
	_step_particles(_pool_alpha, dt)
	_step_meshes(_pool_beam, dt)
	_step_meshes(_pool_shell, dt)
	_step_light(dt)
	_step_trails(dt)
	_step_delayed(dt)
	_step_loops(dt)


func charge(pos: Vector3, element: int, dur: float) -> void:
	if not _ensure_ready():
		return
	var d: float = maxf(0.15, dur)
	var col: Color = _element_color(element)
	var bright: Color = col.lerp(Color.WHITE, 0.42)
	_emit_burst(
		pos, "star", col, bright, Vector3(16, d * 0.9, 0.35),
		Vector4(0.16, 0.28, 0.1, 0.3), Vector3.UP, Vector3.ZERO,
		Vector4(180.0, 0.45, -3.5, 1.8), F_ADD
	)
	_spawn_shell(
		"ring", pos - Vector3(0.0, 0.22, 0.0), pos - Vector3(0.0, 0.22, 0.0),
		Vector3(1.15, 1.0, 1.15), Vector3(0.28, 1.0, 0.28),
		col, bright, Vector3(d, 0.88, 0.0), Vector3(0.0, 5.0, 0.0), SF_SOLID
	)
	_spawn_shell(
		"sphere", pos, pos, Vector3.ONE * 0.22, Vector3.ONE * 0.60,
		col, bright, Vector3(d, 0.68, 0.0), Vector3(0.0, 3.0, 0.0)
	)


func skill_effect(
	skill_id: String, element: int, from_pos: Vector3, to_pos: Vector3, travel: float
) -> void:
	if not _ensure_ready():
		return
	var tr: float = maxf(0.16, travel)
	var col: Color = _element_color(element)
	match skill_id:
		"hoof":
			_fx_hoof(to_pos, col)
		"dash":
			_fx_dash(from_pos, to_pos, tr, col)
		"snack":
			heal(to_pos)
		"fire_hit":
			_fx_fire_scooter(from_pos, to_pos, tr, col)
		"water_hit":
			_fx_water_wave(from_pos, to_pos, tr, col)
		"leaf_hit":
			_fx_clover_vortex(to_pos, tr, col)
		"bolt_hit":
			_fx_antenna_bolt(from_pos, to_pos, tr, col)
		"ice_hit":
			_fx_yeti_blizzard(from_pos, to_pos, tr, col)
		"wind_hit":
			_fx_wind_arrow(from_pos, to_pos, tr, col)
		"earth_hit":
			_fx_cave_rockfall(to_pos, tr, col)
		"light_hit":
			_fx_flashlight_beam(from_pos, to_pos, tr, col)
		"shadow_hit":
			_fx_shadow_whisper(to_pos, tr, col)
		"star_hit":
			_fx_supernova(to_pos, tr, col)
		_:
			_fx_default_proj(from_pos, to_pos, tr, col)


func dash_trail(node: Node3D, element: int, dur: float) -> void:
	if not _ensure_ready() or not is_instance_valid(node):
		return
	_trails.append({
		"node": node, "col": _element_color(element),
		"t": 0.0, "dur": maxf(0.08, dur), "acc": 0.04,
	})


func impact(pos: Vector3, element: int, strength: int) -> void:
	if not _ensure_ready():
		return
	var st: int = clampi(strength, 0, 2)
	var col: Color = _element_color(element)
	var bright: Color = col.lerp(Color.WHITE, 0.45)
	var sc: float = 0.65 + float(st) * 0.34
	_spawn_shell(
		"ring", pos, pos, Vector3(0.22, 1.0, 0.22) * sc, Vector3(0.95, 1.0, 0.95) * sc,
		col, bright, Vector3(0.26 + float(st) * 0.07, 0.88, 0.0),
		Vector3(0.0, 3.0, 0.0), SF_SOLID
	)
	_spawn_beam(
		"star3d", pos, pos, Vector3.ONE * (0.20 * sc), Vector3.ONE * (0.58 * sc),
		col, bright, Vector3(0.20 + float(st) * 0.04, 1.55, 0.0), Vector3(0.0, 6.0, 4.0)
	)
	if st >= 2:
		_spawn_beam(
			"ring", pos, pos, Vector3(0.18, 1.0, 0.18), Vector3(1.25, 1.0, 1.25),
			col, bright, Vector3(0.36, 1.35, 0.0), Vector3(0.0, -4.0, 0.0)
		)
		_trigger_light(pos, bright, 3.4, 0.26)
	_impact_element_particles(pos, element, st, col, bright, sc)


func shield(pos: Vector3, col: Color) -> void:
	if not _ensure_ready():
		return
	var rim: Color = col.lerp(Color.WHITE, 0.6)
	_spawn_shell(
		"sphere", pos, pos, Vector3.ONE * 0.45, Vector3.ONE * 1.28,
		col, rim, Vector3(0.46, 0.92, 0.0), Vector3(0.0, 3.5, 0.0)
	)
	_spawn_shell(
		"ring", pos, pos, Vector3(0.45, 1.0, 0.45), Vector3(1.28, 1.0, 1.28),
		col, rim, Vector3(0.38, 0.86, 0.0), Vector3(0.0, 4.0, 0.0), SF_SOLID
	)
	_emit_burst(
		pos, "star", col, rim, Vector3(14, 0.42, 0.9),
		Vector4(0.14, 0.24, 1.2, 2.4), Vector3.UP, Vector3.ZERO,
		Vector4(180.0, 0.35, 0.0, 0.0), F_ADD
	)


func heal(pos: Vector3) -> void:
	if not _ensure_ready():
		return
	var mint: Color = Color("#2ce88e")
	var gold: Color = Color("#d8ff96")
	var feet: Vector3 = pos - Vector3(0.0, 0.38, 0.0)
	_spawn_shell(
		"pillar", feet, feet, Vector3(0.62, 0.65, 0.62), Vector3(0.88, 1.22, 0.88),
		mint, gold, Vector3(0.62, 0.72, 0.0), Vector3(0.0, 3.0, 0.0), SF_VFADE
	)
	_spawn_shell(
		"ring", feet + Vector3(0.0, 0.08, 0.0), feet + Vector3(0.0, 0.82, 0.0),
		Vector3(0.75, 1.0, 0.75), Vector3(0.48, 1.0, 0.48),
		mint, gold, Vector3(0.58, 0.90, 0.0), Vector3(0.0, 5.0, 0.0), SF_SOLID
	)
	_emit_burst(
		pos, "star", mint, gold, Vector3(18, 0.68, 0.35),
		Vector4(0.16, 0.28, 0.9, 1.9), Vector3.UP, Vector3(0.0, 0.6, 0.0),
		Vector4(50.0, 0.42, 0.0, 1.6), F_ALPHA
	)


func drain(from_pos: Vector3, to_pos: Vector3, dur: float) -> void:
	if not _ensure_ready():
		return
	var d: float = maxf(0.22, dur)
	var mint: Color = Color("#2ce88e")
	var lime: Color = Color("#c8ff78")
	for i in 5:
		var delay: float = float(i) * (d * 0.11)
		var arc_h: float = 0.45 + float(i % 3) * 0.25
		var off: Vector3 = Vector3(
			sin(float(i) * 2.1) * 0.2, cos(float(i) * 1.7) * 0.16, cos(float(i) * 2.3) * 0.18
		)
		_schedule(delay, func() -> void:
			_spawn_shell(
				"sphere", from_pos + off, to_pos + off * 0.4,
				Vector3.ONE * 0.24, Vector3.ONE * 0.16,
				mint, lime, Vector3(d * 0.72, 0.96, arc_h), Vector3(4.0, 5.0, 0.0), SF_SOLID
			)
		)
	_emit_burst(
		from_pos, "circle", mint, lime, Vector3(12, d * 0.75, 0.5),
		Vector4(0.15, 0.24, 1.8, 3.2), (to_pos - from_pos).normalized(), Vector3.ZERO,
		Vector4(35.0, 0.25, 0.0, 0.0), F_ALPHA
	)


func status_burst(pos: Vector3, status_id: String) -> void:
	if not _ensure_ready():
		return
	var col: Color = _status_color(status_id)
	if status_id == "burn":
		_emit_burst(
			pos, "smoke", Color("#ff4618"), Color("#ffd94a"), Vector3(14, 0.52, 0.85),
			Vector4(0.22, 0.36, 1.2, 2.4), Vector3.UP, Vector3(0.0, 2.2, 0.0),
			Vector4(65.0, 0.28, 0.0, 0.0), F_ALPHA
		)
		_spawn_shell(
			"ring", pos, pos + Vector3(0.0, 0.3, 0.0), Vector3(0.35, 1.0, 0.35),
			Vector3(0.92, 1.0, 0.92), Color("#ff541f"), Color("#ffe066"),
			Vector3(0.38, 0.90, 0.0), Vector3(0.0, 4.0, 0.0), SF_SOLID
		)
	elif status_id == "freeze":
		_emit_burst(
			pos, "shard", col, Color.WHITE, Vector3(14, 0.58, 0.9),
			Vector4(0.18, 0.30, 1.1, 2.3), Vector3.UP, Vector3(0.0, -1.8, 0.0),
			Vector4(150.0, 0.25, 0.0, 0.0), F_ALPHA
		)
		_emit_burst(
			pos, "smoke", col, Color("#e8fbff"), Vector3(10, 0.55, 0.75),
			Vector4(0.28, 0.44, 0.4, 1.0), Vector3.UP, Vector3(0.0, -0.4, 0.0),
			Vector4(140.0, 0.3, 0.0, 0.0), F_ALPHA
		)
	elif status_id == "curse":
		_emit_burst(
			pos, "smoke", Color("#3b1668"), Color("#c06eff"), Vector3(14, 0.62, 0.75),
			Vector4(0.32, 0.48, 0.6, 1.5), Vector3.UP, Vector3(0.0, 1.2, 0.0),
			Vector4(85.0, 0.32, 0.0, 1.5), F_ALPHA
		)
		_emit_burst(
			pos, "star", col, Color("#ff9cf5"), Vector3(10, 0.5, 0.85),
			Vector4(0.14, 0.24, 0.8, 1.8), Vector3.UP, Vector3(0.0, 0.8, 0.0),
			Vector4(120.0, 0.25, 0.0, 0.0), F_ADD
		)
	else:
		_emit_burst(
			pos + Vector3(0.0, 0.3, 0.0), "star", Color("#ffc818"), Color("#fff28c"),
			Vector3(14, 0.55, 0.9), Vector4(0.18, 0.30, 1.2, 2.4), Vector3.UP,
			Vector3(0.0, -1.2, 0.0), Vector4(140.0, 0.2, 0.0, 0.0), F_ALPHA
		)
		_emit_burst(
			pos + Vector3(0.0, 0.25, 0.0), "zigzag", col, Color.WHITE, Vector3(6, 0.38, 0.9),
			Vector4(0.22, 0.34, 1.0, 2.0), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 0.2, 0.0, 0.0), F_ALPHA
		)


func status_loop(target: Node3D, status_id: String) -> Node3D:
	_warm_up()
	var handle := Node3D.new()
	handle.name = "StatusLoop_" + status_id
	if is_instance_valid(target):
		target.add_child(handle)
	else:
		add_child(handle)
	var orbit: Node3D = null
	if status_id == "burn":
		orbit = _build_burn_loop(handle)
	elif status_id == "freeze":
		orbit = _build_freeze_loop(handle)
	elif status_id == "stun":
		orbit = _build_stun_loop(handle)
	elif status_id == "curse":
		orbit = _build_curse_loop(handle)
	_loops.append({"handle": handle, "orbit": orbit, "kind": status_id, "t": 0.0})
	return handle


func stop_loop(handle: Node3D) -> void:
	for i in range(_loops.size() - 1, -1, -1):
		if _loops[i]["handle"] == handle or not is_instance_valid(_loops[i]["handle"]):
			_loops.remove_at(i)
	if is_instance_valid(handle):
		for ch in handle.get_children():
			if ch is CPUParticles3D:
				(ch as CPUParticles3D).emitting = false
		handle.queue_free()


func debuff(pos: Vector3) -> void:
	if not _ensure_ready():
		return
	var col: Color = Color("#ff5822")
	var hot: Color = Color("#ffd266")
	for i in 4:
		var ang: float = float(i) * (TAU * 0.25) + 0.4
		var off: Vector3 = Vector3(cos(ang) * 0.44, 0.42, sin(ang) * 0.44)
		var m: MeshInstance3D = _spawn_shell(
			"arrow", pos + off, pos + off - Vector3(0.0, 0.72, 0.0),
			Vector3.ONE * 0.44, Vector3.ONE * 0.38, col, hot,
			Vector3(0.54, 0.96, 0.0), Vector3.ZERO, SF_SOLID
		)
		if m != null:
			m.rotation_degrees = Vector3(-90.0, rad_to_deg(ang), 0.0)
	_spawn_shell(
		"ring", pos + Vector3(0.0, 0.22, 0.0), pos - Vector3(0.0, 0.35, 0.0),
		Vector3(0.86, 1.0, 0.86), Vector3(0.32, 1.0, 0.32),
		col, hot, Vector3(0.48, 0.88, 0.0), Vector3(0.0, -4.0, 0.0), SF_SOLID
	)


func revive(pos: Vector3) -> void:
	if not _ensure_ready():
		return
	var gold: Color = Color("#ffc828")
	var white_g: Color = Color("#fff8c4")
	var feet: Vector3 = pos - Vector3(0.0, 0.38, 0.0)
	_spawn_shell(
		"pillar", feet, feet, Vector3(0.55, 0.75, 0.55), Vector3(1.12, 1.75, 1.12),
		gold, white_g, Vector3(0.72, 0.80, 0.0), Vector3(0.0, 4.0, 0.0), SF_VFADE
	)
	_spawn_shell(
		"ring", feet + Vector3(0.0, 0.08, 0.0), feet + Vector3(0.0, 1.12, 0.0),
		Vector3(0.5, 1.0, 0.5), Vector3(1.25, 1.0, 1.25),
		gold, white_g, Vector3(0.65, 0.92, 0.0), Vector3(0.0, 6.0, 0.0), SF_SOLID
	)
	_emit_burst(
		pos, "star", gold, white_g, Vector3(24, 0.76, 0.65),
		Vector4(0.18, 0.32, 1.4, 3.0), Vector3.UP, Vector3(0.0, 0.8, 0.0),
		Vector4(60.0, 0.45, 0.0, 2.0), F_ALPHA
	)
	_trigger_light(pos + Vector3(0.0, 0.3, 0.0), gold, 3.4, 0.42)


func ko_stars(pos: Vector3) -> void:
	if not _ensure_ready():
		return
	var gold: Color = Color("#ffd438")
	var pink: Color = Color("#ff72cc")
	_emit_burst(
		pos, "star", gold, Color("#fff7b8"), Vector3(18, 0.72, 0.88),
		Vector4(0.22, 0.36, 1.4, 2.8), Vector3.UP, Vector3(0.0, -2.4, 0.0),
		Vector4(145.0, 0.28, 0.0, 0.0), F_ALPHA
	)
	_emit_burst(
		pos, "circle", pink, gold, Vector3(12, 0.62, 0.8),
		Vector4(0.16, 0.26, 0.9, 1.9), Vector3.UP, Vector3(0.0, 0.8, 0.0),
		Vector4(160.0, 0.3, 0.0, 0.0), F_ADD
	)
	_spawn_shell(
		"ring", pos, pos, Vector3(0.3, 1.0, 0.3), Vector3(1.18, 1.0, 1.18),
		gold, pink, Vector3(0.42, 0.85, 0.0), Vector3(0.0, 3.5, 0.0), SF_SOLID
	)


func landing_dust(pos: Vector3) -> void:
	if not _ensure_ready():
		return
	var dust_c: Color = Color("#e8dcc2")
	_emit_burst(
		pos + Vector3(0.0, 0.08, 0.0), "smoke", dust_c, Color("#fff8e8"),
		Vector3(12, 0.46, 0.92), Vector4(0.24, 0.38, 1.2, 2.2),
		Vector3.UP, Vector3(0.0, -1.0, 0.0), Vector4(88.0, 0.32, 0.0, 0.0), F_ALPHA
	)
	_spawn_shell(
		"ring", pos + Vector3(0.0, 0.04, 0.0), pos + Vector3(0.0, 0.06, 0.0),
		Vector3(0.35, 1.0, 0.35), Vector3(1.05, 1.0, 1.05),
		dust_c, Color.WHITE, Vector3(0.32, 0.82, 0.0), Vector3.ZERO, SF_SOLID
	)


func mega_aura(pos: Vector3, col: Color) -> void:
	if not _ensure_ready():
		return
	var bright: Color = col.lerp(Color.WHITE, 0.48)
	var feet: Vector3 = pos - Vector3(0.0, 0.38, 0.0)
	_spawn_shell(
		"pillar", feet, feet, Vector3(0.6, 0.72, 0.6), Vector3(1.22, 1.82, 1.22),
		col, bright, Vector3(0.72, 0.85, 0.0), Vector3(0.0, 5.5, 0.0), SF_VFADE
	)
	_spawn_shell(
		"ring", feet + Vector3(0.0, 0.06, 0.0), feet + Vector3(0.0, 0.14, 0.0),
		Vector3(0.35, 1.0, 0.35), Vector3(1.65, 1.0, 1.65),
		col, bright, Vector3(0.56, 0.92, 0.0), Vector3(0.0, 6.0, 0.0), SF_SOLID
	)
	_spawn_shell(
		"ring", feet + Vector3(0.0, 0.15, 0.0), feet + Vector3(0.0, 1.10, 0.0),
		Vector3(0.88, 1.0, 0.88), Vector3(0.62, 1.0, 0.62),
		bright, Color.WHITE, Vector3(0.64, 0.88, 0.0), Vector3(0.0, -5.0, 0.0), SF_SOLID
	)
	_emit_burst(
		pos, "star", col, bright, Vector3(24, 0.68, 0.85),
		Vector4(0.20, 0.34, 1.8, 3.6), Vector3.UP, Vector3(0.0, 1.2, 0.0),
		Vector4(75.0, 0.4, 0.0, 2.4), F_ALPHA
	)
	_trigger_light(pos + Vector3(0.0, 0.2, 0.0), bright, 3.8, 0.42)


func confetti(pos: Vector3) -> void:
	if not _ensure_ready():
		return
	var palette: Array[Color] = [
		Color("#ff5fc8"), Color("#ffe047"), Color("#38e8ff"), Color("#5cff85"),
	]
	for c: Color in palette:
		_emit_burst(
			pos + Vector3(0.0, 0.75, 0.0), "shard", c, c.lerp(Color.WHITE, 0.25),
			Vector3(12, 1.15, 0.72), Vector4(0.13, 0.21, 2.2, 4.0),
			Vector3.UP, Vector3(0.0, -3.4, 0.0), Vector4(82.0, 0.35, 0.0, 0.8), F_ALPHA
		)


func active_count() -> int:
	var n: int = _trails.size()
	for pool: Array[Dictionary] in [_pool_add, _pool_alpha, _pool_beam, _pool_shell]:
		for item: Dictionary in pool:
			if bool(item["busy"]):
				n += 1
	for entry: Dictionary in _loops:
		if is_instance_valid(entry["handle"]):
			n += 1
	return n


# --- Signature skill choreography -----------------------------------------------------------------

func _fx_hoof(to_pos: Vector3, col: Color) -> void:
	var feet: Vector3 = Vector3(to_pos.x, maxf(0.15, to_pos.y - 0.36), to_pos.z)
	var amber: Color = Color("#ff9e2c")
	_spawn_shell(
		"ring", feet, feet + Vector3(0.0, 0.05, 0.0),
		Vector3(0.32, 1.0, 0.32), Vector3(1.62, 1.0, 1.62),
		amber, Color("#fff0a8"), Vector3(0.38, 0.95, 0.0), Vector3(0.0, 3.0, 0.0), SF_SOLID
	)
	_spawn_shell(
		"ring", feet + Vector3(0.0, 0.06, 0.0), feet + Vector3(0.0, 0.56, 0.0),
		Vector3(0.24, 1.0, 0.24), Vector3(1.08, 1.0, 1.08),
		col, Color.WHITE, Vector3(0.30, 0.88, 0.0), Vector3(0.0, -4.0, 0.0), SF_SOLID
	)
	_emit_burst(
		feet + Vector3(0.0, 0.08, 0.0), "smoke", Color("#ebddc2"), Color.WHITE,
		Vector3(14, 0.44, 0.92), Vector4(0.22, 0.38, 1.5, 2.8),
		Vector3.UP, Vector3(0.0, -1.6, 0.0), Vector4(86.0, 0.26, 0.0, 0.0), F_ALPHA
	)
	_emit_burst(
		to_pos, "spark", amber, Color("#fff3a0"), Vector3(14, 0.34, 0.95),
		Vector4(0.18, 0.30, 2.2, 4.0), Vector3.UP, Vector3(0.0, -2.0, 0.0),
		Vector4(150.0, 0.14, 0.0, 0.0), F_ALPHA | F_ALIGN
	)


func _fx_dash(from_pos: Vector3, to_pos: Vector3, tr: float, col: Color) -> void:
	var dir: Vector3 = to_pos - from_pos
	var dist: float = maxf(0.35, dir.length())
	var side: Vector3 = dir.normalized().cross(Vector3.UP).normalized()
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	for i in 5:
		var fi: float = float(i) - 2.0
		var off: Vector3 = side * (fi * 0.20) + Vector3(0.0, (absf(fi) - 1.0) * 0.14, 0.0)
		var b: MeshInstance3D = _spawn_beam(
			"beam", from_pos + off, from_pos + off,
			Vector3(0.10, 0.10, dist * 0.95), Vector3(0.04, 0.04, dist * 1.12),
			col, Color("#fff6cc"), Vector3(tr * 1.05, 1.55, 1.0), Vector3.ZERO, true
		)
		if b != null:
			_orient_along(b, from_pos + off, to_pos + off)
	_emit_burst(
		from_pos.lerp(to_pos, 0.42), "spark", col, Color("#fff8d6"), Vector3(18, tr * 1.1, 0.8),
		Vector4(0.18, 0.32, 3.2, 5.5), dir.normalized(), Vector3.ZERO,
		Vector4(24.0, 0.35, 0.0, 0.0), F_ALPHA | F_ALIGN
	)


func _fx_fire_scooter(from_pos: Vector3, to_pos: Vector3, tr: float, col: Color) -> void:
	var g_from: Vector3 = Vector3(from_pos.x, maxf(0.18, from_pos.y - 0.32), from_pos.z)
	var g_to: Vector3 = Vector3(to_pos.x, maxf(0.18, to_pos.y - 0.32), to_pos.z)
	var dist: float = maxf(0.4, g_from.distance_to(g_to))
	var red_f: Color = Color("#ff3a14")
	var gold_f: Color = Color("#ffcf33")
	var track: MeshInstance3D = _spawn_shell(
		"beam", g_from, g_from, Vector3(0.36, 0.12, dist), Vector3(0.48, 0.08, dist),
		red_f, gold_f, Vector3(tr * 1.35, 0.92, 0.0), Vector3.ZERO, SF_SOLID
	)
	if track != null:
		_orient_along(track, g_from, g_to)
	for i in 4:
		var frac: float = float(i + 1) / 4.0
		var pt: Vector3 = g_from.lerp(g_to, frac)
		_schedule(tr * frac * 0.68, func() -> void:
			_emit_burst(
				pt + Vector3(0.0, 0.14, 0.0), "smoke", red_f, gold_f,
				Vector3(8, 0.44, 0.88), Vector4(0.24, 0.42, 1.4, 2.8),
				Vector3.UP, Vector3(0.0, 2.2, 0.0), Vector4(36.0, 0.18, 0.0, 0.0), F_ALPHA
			)
			_emit_burst(
				pt + Vector3(0.0, 0.18, 0.0), "spark", col, gold_f,
				Vector3(8, 0.38, 0.88), Vector4(0.18, 0.30, 2.0, 3.8),
				Vector3.UP, Vector3(0.0, 2.6, 0.0), Vector4(48.0, 0.16, 0.0, 0.0), F_ADD_ALIGN
			)
		)
	_schedule(tr * 0.82, func() -> void:
		_spawn_shell(
			"ring", g_to, g_to + Vector3(0.0, 0.35, 0.0),
			Vector3(0.35, 1.0, 0.35), Vector3(1.45, 1.0, 1.45),
			red_f, gold_f, Vector3(0.38, 0.94, 0.0), Vector3(0.0, 5.0, 0.0), SF_SOLID
		)
		_trigger_light(to_pos, col, 3.4, 0.26)
	)


func _fx_water_wave(from_pos: Vector3, to_pos: Vector3, tr: float, col: Color) -> void:
	var g_from: Vector3 = Vector3(from_pos.x, maxf(0.14, from_pos.y - 0.36), from_pos.z)
	var g_to: Vector3 = Vector3(to_pos.x, maxf(0.14, to_pos.y - 0.36), to_pos.z)
	var ocean: Color = Color("#1876ff")
	var wave: MeshInstance3D = _spawn_shell(
		"wave", g_from, g_to, Vector3(0.76, 0.65, 0.76), Vector3(1.38, 1.38, 1.22),
		ocean, Color("#8ceeff"), Vector3(tr * 1.05, 0.96, 0.0),
		Vector3.ZERO, SF_SOLID | SF_FOAM
	)
	if wave != null:
		_orient_along(wave, g_from, g_to)
	_emit_burst(
		g_from.lerp(g_to, 0.5) + Vector3(0.0, 0.34, 0.0), "circle", col, Color("#dff8ff"),
		Vector3(16, tr * 1.1, 0.55), Vector4(0.16, 0.28, 1.6, 3.0),
		(g_to - g_from).normalized() + Vector3(0.0, 0.45, 0.0), Vector3(0.0, -5.5, 0.0),
		Vector4(45.0, 0.35, 0.0, 0.0), F_ALPHA
	)
	_schedule(tr * 0.92, func() -> void:
		_spawn_shell(
			"ring", g_to + Vector3(0.0, 0.08, 0.0), g_to + Vector3(0.0, 0.55, 0.0),
			Vector3(0.45, 1.0, 0.45), Vector3(1.45, 1.0, 1.45),
			ocean, Color("#e8fbff"), Vector3(0.38, 0.90, 0.0), Vector3(0.0, 4.0, 0.0), SF_SOLID
		)
		_emit_burst(
			to_pos, "circle", col, Color.WHITE, Vector3(20, 0.56, 0.92),
			Vector4(0.16, 0.30, 2.4, 4.4), Vector3.UP, Vector3(0.0, -7.2, 0.0),
			Vector4(68.0, 0.25, 0.0, 0.0), F_ALPHA
		)
	)


func _fx_clover_vortex(to_pos: Vector3, tr: float, col: Color) -> void:
	var feet: Vector3 = Vector3(to_pos.x, maxf(0.16, to_pos.y - 0.36), to_pos.z)
	var emerald: Color = Color("#1fa84a")
	var lime: Color = Color("#8dff85")
	for i in 2:
		var y0: float = 0.14 + float(i) * 0.36
		var a: MeshInstance3D = _spawn_shell(
			"arc", feet + Vector3(0.0, y0, 0.0), feet + Vector3(0.0, y0 + 0.62, 0.0),
			Vector3(0.70, 1.0, 0.70), Vector3(1.12, 1.0, 1.12),
			emerald, lime, Vector3(tr * 1.35, 0.92, 0.0),
			Vector3(0.0, 11.5 - float(i) * 2.5, 0.0), SF_SOLID
		)
		if a != null:
			a.rotation.x = 0.26 if i == 0 else -0.26
	_emit_burst(
		to_pos, "leaf", col, lime, Vector3(28, tr * 1.45, 0.45),
		Vector4(0.24, 0.36, 0.8, 1.8), Vector3.UP, Vector3(0.0, 1.2, 0.0),
		Vector4(95.0, 0.52, -1.8, 5.5), F_ALPHA
	)
	_emit_burst(
		to_pos, "star", lime, Color("#fff8b8"), Vector3(12, tr * 1.2, 0.55),
		Vector4(0.14, 0.24, 0.9, 2.0), Vector3.UP, Vector3(0.0, 1.4, 0.0),
		Vector4(110.0, 0.4, 0.0, 3.0), F_ADD
	)


func _fx_antenna_bolt(from_pos: Vector3, to_pos: Vector3, tr: float, col: Color) -> void:
	var ant_pos: Vector3 = from_pos + Vector3(0.0, 0.76, 0.0)
	var dist: float = maxf(0.4, ant_pos.distance_to(to_pos))
	var main_b: MeshInstance3D = _spawn_shell(
		"bolt", ant_pos, ant_pos, Vector3(1.0, 1.0, dist), Vector3(0.55, 0.55, dist),
		col, Color("#fff9c8"), Vector3(maxf(0.26, tr * 1.05), 0.98, 0.0),
		Vector3(0.0, 0.0, 12.0), SF_SOLID
	)
	if main_b != null:
		_orient_along(main_b, ant_pos, to_pos)
	var fork_b: MeshInstance3D = _spawn_beam(
		"bolt", ant_pos, ant_pos, Vector3(0.72, 0.72, dist), Vector3(0.32, 0.32, dist),
		col, Color("#fff6b0"), Vector3(maxf(0.22, tr * 0.9), 1.65, 0.0),
		Vector3(0.0, 0.0, -16.0)
	)
	if fork_b != null:
		_orient_along(fork_b, ant_pos, to_pos + Vector3(0.0, 0.12, 0.0))
		fork_b.rotate_object_local(Vector3.FORWARD, 1.25)
	_emit_burst(
		to_pos, "zigzag", col, Color("#fff8c4"), Vector3(14, 0.42, 0.92),
		Vector4(0.24, 0.38, 1.6, 3.4), Vector3.UP, Vector3.ZERO,
		Vector4(180.0, 0.22, 0.0, 0.0), F_ALPHA
	)
	_emit_burst(
		ant_pos, "star", col, Color("#fff8c4"), Vector3(10, 0.30, 0.95),
		Vector4(0.16, 0.28, 1.0, 2.2), Vector3.UP, Vector3.ZERO,
		Vector4(180.0, 0.15, 0.0, 0.0), F_ALPHA
	)
	_trigger_light(to_pos, col.lerp(Color.WHITE, 0.4), 3.6, 0.24)


func _fx_yeti_blizzard(from_pos: Vector3, to_pos: Vector3, tr: float, col: Color) -> void:
	var ice_w: Color = Color("#e6fbff")
	var dir: Vector3 = to_pos - from_pos
	var side: Vector3 = dir.normalized().cross(Vector3.UP).normalized()
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	for i in 5:
		var fi: float = float(i) - 2.0
		var sp: Vector3 = from_pos + side * (fi * 0.28) + Vector3(0.0, 0.28 + absf(fi) * 0.14, 0.0)
		var ep: Vector3 = to_pos + side * (fi * 0.18) + Vector3(0.0, fi * 0.06, 0.0)
		_schedule(float(i) * (tr * 0.09), func() -> void:
			var sh: MeshInstance3D = _spawn_shell(
				"shard", sp, ep, Vector3.ONE * 0.72, Vector3.ONE * 0.92,
				col, ice_w, Vector3(tr * 0.78, 0.96, 0.15), Vector3(0.0, 0.0, 8.0), SF_SOLID
			)
			if sh != null:
				_orient_along(sh, sp, ep)
		)
	_emit_burst(
		from_pos.lerp(to_pos, 0.45), "smoke", col, ice_w, Vector3(16, tr * 1.35, 0.45),
		Vector4(0.30, 0.48, 2.2, 4.2), dir.normalized(), Vector3(0.0, -0.5, 0.0),
		Vector4(32.0, 0.55, 0.0, 0.0), F_ALPHA
	)
	_emit_burst(
		to_pos, "shard", col, ice_w, Vector3(16, 0.56, 0.72),
		Vector4(0.18, 0.30, 1.4, 2.8), Vector3.UP, Vector3(0.0, -1.8, 0.0),
		Vector4(145.0, 0.35, 0.0, 0.0), F_ALPHA
	)


func _fx_wind_arrow(from_pos: Vector3, to_pos: Vector3, tr: float, col: Color) -> void:
	var jade: Color = Color("#12b89a")
	var mint: Color = Color("#c8fff3")
	var arrow: MeshInstance3D = _spawn_shell(
		"arrow", from_pos, to_pos, Vector3(0.75, 0.75, 1.10), Vector3(0.95, 0.95, 1.28),
		jade, mint, Vector3(tr * 0.96, 0.98, 0.0), Vector3(0.0, 0.0, 8.0), SF_SOLID
	)
	if arrow != null:
		_orient_along(arrow, from_pos, to_pos)
	for i in 3:
		var pt: Vector3 = from_pos.lerp(to_pos, 0.25 + float(i) * 0.28)
		var arc: MeshInstance3D = _spawn_shell(
			"arc", pt, pt + (to_pos - from_pos).normalized() * 0.28,
			Vector3(0.45, 1.0, 0.45), Vector3(0.82, 1.0, 0.82),
			jade, mint, Vector3(tr * 1.1, 0.86, 0.0), Vector3(0.0, 10.0, 4.0), SF_SOLID
		)
		if arc != null:
			arc.rotation.x = 0.45 * float(i - 1)
	_emit_burst(
		from_pos.lerp(to_pos, 0.5), "spark", col, mint, Vector3(16, tr * 1.1, 0.72),
		Vector4(0.18, 0.30, 3.0, 5.2), (to_pos - from_pos).normalized(), Vector3.ZERO,
		Vector4(28.0, 0.3, 0.0, 0.0), F_ALPHA | F_ALIGN
	)


func _fx_cave_rockfall(to_pos: Vector3, tr: float, col: Color) -> void:
	var feet: Vector3 = Vector3(to_pos.x, maxf(0.14, to_pos.y - 0.36), to_pos.z)
	var rim: Color = Color("#f0c98d")
	var offsets: Array[Vector3] = [
		Vector3.ZERO, Vector3(-0.42, 0.0, 0.22), Vector3(0.40, 0.0, -0.20),
		Vector3(0.18, 0.0, 0.38), Vector3(-0.26, 0.0, -0.32),
	]
	for i in offsets.size():
		var off: Vector3 = offsets[i]
		var sp: Vector3 = feet + off + Vector3(0.0, 2.35 + float(i % 2) * 0.35, 0.0)
		var ep: Vector3 = feet + off + Vector3(0.0, 0.14, 0.0)
		var sc: float = 0.92 if i == 0 else (0.58 + float(i % 3) * 0.14)
		_schedule(float(i) * (tr * 0.12), func() -> void:
			_spawn_shell(
				"rock", sp, ep, Vector3.ONE * sc, Vector3.ONE * sc,
				col, rim, Vector3(tr * 0.68, 1.0, 0.0), Vector3(4.5, 6.0, 3.5), SF_SOLID
			)
		)
	_schedule(tr * 0.72, func() -> void:
		_emit_burst(
			feet + Vector3(0.0, 0.12, 0.0), "smoke", Color("#d8c29d"), Color("#f7ecd6"),
			Vector3(16, 0.56, 0.92), Vector4(0.30, 0.50, 1.6, 3.0),
			Vector3.UP, Vector3(0.0, -1.5, 0.0), Vector4(84.0, 0.35, 0.0, 0.0), F_ALPHA
		)
		_emit_burst(
			to_pos, "shard", col, rim, Vector3(14, 0.58, 0.92),
			Vector4(0.16, 0.26, 2.2, 4.0), Vector3.UP, Vector3(0.0, -8.5, 0.0),
			Vector4(95.0, 0.25, 0.0, 0.0), F_ALPHA
		)
	)


func _fx_flashlight_beam(from_pos: Vector3, to_pos: Vector3, tr: float, col: Color) -> void:
	var dist: float = maxf(0.4, from_pos.distance_to(to_pos))
	var gold: Color = Color("#ffc830")
	var cream: Color = Color("#fff7c2")
	var cone: MeshInstance3D = _spawn_shell(
		"cone", from_pos, from_pos, Vector3(0.75, 0.75, dist), Vector3(1.12, 1.12, dist),
		gold, cream, Vector3(maxf(0.36, tr * 1.2), 0.72, 0.0), Vector3.ZERO, SF_VFADE
	)
	if cone != null:
		_orient_along(cone, from_pos, to_pos)
	var core: MeshInstance3D = _spawn_beam(
		"beam", from_pos, from_pos, Vector3(0.16, 0.16, dist), Vector3(0.24, 0.24, dist),
		gold, Color.WHITE, Vector3(maxf(0.34, tr * 1.15), 1.65, 1.0), Vector3.ZERO, true
	)
	if core != null:
		_orient_along(core, from_pos, to_pos)
	for i in 3:
		var pt: Vector3 = from_pos.lerp(to_pos, 0.25 + float(i) * 0.30)
		var r: MeshInstance3D = _spawn_shell(
			"ring", pt, pt, Vector3(0.24, 1.0, 0.24), Vector3(0.62, 1.0, 0.62),
			gold, cream, Vector3(tr * 0.95, 0.85, 0.0), Vector3(0.0, 0.0, 4.0), SF_SOLID
		)
		if r != null:
			_orient_along(r, from_pos, to_pos)
			r.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	_emit_burst(
		to_pos, "star", gold, cream, Vector3(16, 0.48, 0.85),
		Vector4(0.18, 0.32, 1.5, 3.0), Vector3.UP, Vector3.ZERO,
		Vector4(160.0, 0.25, 0.0, 0.0), F_ALPHA
	)
	_trigger_light(to_pos, col, 3.4, 0.32)


func _fx_shadow_whisper(to_pos: Vector3, tr: float, col: Color) -> void:
	var feet: Vector3 = Vector3(to_pos.x, maxf(0.14, to_pos.y - 0.36), to_pos.z)
	var dark_p: Color = Color("#2d1154")
	var mag: Color = Color("#d878ff")
	_spawn_shell(
		"ring", feet + Vector3(0.0, 0.04, 0.0), feet + Vector3(0.0, 0.06, 0.0),
		Vector3(0.35, 1.0, 0.35), Vector3(1.32, 1.0, 1.32),
		col, mag, Vector3(tr * 1.4, 0.90, 0.0), Vector3(0.0, -4.5, 0.0), SF_SOLID
	)
	for i in 5:
		var ang: float = float(i) * (TAU / 5.0) + 0.3
		var off: Vector3 = Vector3(cos(ang) * 0.42, 0.0, sin(ang) * 0.42)
		var td: MeshInstance3D = _spawn_shell(
			"tendril", feet + off - Vector3(0.0, 0.45, 0.0), feet + off,
			Vector3(0.55, 0.25, 0.55), Vector3(0.88, 1.15, 0.88),
			dark_p, mag, Vector3(tr * 1.35, 0.96, 0.0), Vector3(0.0, 1.8, 0.0), SF_SOLID
		)
		if td != null:
			td.rotation.y = ang
	_emit_burst(
		feet + Vector3(0.0, 0.28, 0.0), "smoke", dark_p, mag, Vector3(18, tr * 1.45, 0.55),
		Vector4(0.34, 0.54, 0.8, 2.0), Vector3.UP, Vector3(0.0, 1.4, 0.0),
		Vector4(68.0, 0.45, 0.0, 2.2), F_ALPHA
	)


func _fx_supernova(to_pos: Vector3, tr: float, col: Color) -> void:
	var apex: Vector3 = to_pos + Vector3(0.0, 0.92, 0.0)
	var gold: Color = Color("#ffd43b")
	var cyan: Color = Color("#48e5ff")
	_spawn_shell(
		"sphere", apex, apex, Vector3.ONE * 0.18, Vector3.ONE * 0.78,
		col, gold, Vector3(tr * 0.96, 0.94, 0.0), Vector3(3.0, 6.0, 2.0), SF_SOLID
	)
	_spawn_shell(
		"star3d", apex, apex, Vector3.ONE * 0.26, Vector3.ONE * 1.25,
		gold, Color("#fff5c2"), Vector3(tr * 0.96, 0.96, 0.0),
		Vector3(2.0, 8.0, 5.0), SF_SOLID
	)
	_emit_burst(
		apex, "star", cyan, col, Vector3(18, tr * 0.92, 0.4),
		Vector4(0.18, 0.30, 0.2, 0.5), Vector3.UP, Vector3.ZERO,
		Vector4(180.0, 0.85, -5.5, 2.5), F_ALPHA
	)
	_schedule(tr * 0.88, func() -> void:
		_spawn_shell(
			"sphere", to_pos + Vector3(0.0, 0.28, 0.0), to_pos + Vector3(0.0, 0.28, 0.0),
			Vector3.ONE * 0.35, Vector3.ONE * 1.95, col, gold,
			Vector3(0.46, 0.86, 0.0), Vector3(0.0, 4.0, 0.0)
		)
		_spawn_shell(
			"ring", to_pos + Vector3(0.0, 0.2, 0.0), to_pos + Vector3(0.0, 0.2, 0.0),
			Vector3(0.35, 1.0, 0.35), Vector3(2.05, 1.0, 2.05),
			gold, col, Vector3(0.48, 0.94, 0.0), Vector3(0.0, 6.0, 0.0), SF_SOLID
		)
		_emit_burst(
			to_pos + Vector3(0.0, 0.3, 0.0), "star", col, gold, Vector3(26, 0.65, 0.94),
			Vector4(0.22, 0.40, 2.2, 4.8), Vector3.UP, Vector3(0.0, -1.2, 0.0),
			Vector4(180.0, 0.22, 0.0, 0.0), F_ALPHA
		)
		_trigger_light(to_pos + Vector3(0.0, 0.4, 0.0), gold, 4.2, 0.38)
	)


func _fx_default_proj(from_pos: Vector3, to_pos: Vector3, tr: float, col: Color) -> void:
	_spawn_shell(
		"sphere", from_pos, to_pos, Vector3.ONE * 0.34, Vector3.ONE * 0.46,
		col, Color.WHITE, Vector3(tr, 0.95, 0.18), Vector3(4.0, 5.0, 0.0), SF_SOLID
	)
	_emit_burst(
		from_pos.lerp(to_pos, 0.45), "spark", col, Color.WHITE, Vector3(14, tr * 1.1, 0.6),
		Vector4(0.16, 0.28, 2.4, 4.4), (to_pos - from_pos).normalized(), Vector3.ZERO,
		Vector4(26.0, 0.2, 0.0, 0.0), F_ALPHA | F_ALIGN
	)


# --- Element impact presets -----------------------------------------------------------------------

func _impact_element_particles(
	pos: Vector3, element: int, st: int, col: Color, bright: Color, sc: float
) -> void:
	var cnt: int = 10 + st * 8
	match element:
		0:  # fire: sparks up + flame puffs
			_emit_burst(
				pos, "spark", col, Color("#ffe066"), Vector3(cnt, 0.52, 0.9),
				Vector4(0.18 * sc, 0.32 * sc, 1.8, 3.8), Vector3.UP, Vector3(0.0, 3.0, 0.0),
				Vector4(80.0, 0.22, 0.0, 0.0), F_ALPHA | F_ALIGN
			)
			_emit_burst(
				pos, "smoke", Color("#ff4618"), Color("#ffd24a"), Vector3(6 + st * 3, 0.5, 0.85),
				Vector4(0.24 * sc, 0.38 * sc, 0.8, 1.8), Vector3.UP, Vector3(0.0, 1.8, 0.0),
				Vector4(110.0, 0.25, 0.0, 0.0), F_ALPHA
			)
		1:  # water: drops with gravity
			_emit_burst(
				pos, "circle", col, Color("#dff8ff"), Vector3(cnt + 4, 0.56, 0.92),
				Vector4(0.15 * sc, 0.28 * sc, 2.2, 4.2), Vector3.UP, Vector3(0.0, -7.2, 0.0),
				Vector4(88.0, 0.2, 0.0, 0.0), F_ALPHA
			)
		2:  # leaf: flora leaves on spiral
			_emit_burst(
				pos, "leaf", col, Color("#9dffb0"), Vector3(cnt + 2, 0.66, 0.88),
				Vector4(0.22 * sc, 0.34 * sc, 1.2, 2.4), Vector3.UP, Vector3(0.0, 0.6, 0.0),
				Vector4(115.0, 0.3, -1.0, 4.8), F_ALPHA
			)
		3:  # bolt: electric zigzags
			_emit_burst(
				pos, "zigzag", col, Color("#fff7b8"), Vector3(8 + st * 5, 0.38, 0.95),
				Vector4(0.22 * sc, 0.36 * sc, 1.8, 3.6), Vector3.UP, Vector3.ZERO,
				Vector4(180.0, 0.18, 0.0, 0.0), F_ALPHA
			)
			_emit_burst(
				pos, "spark", col, Color("#fff7b8"), Vector3(cnt, 0.34, 0.95),
				Vector4(0.16 * sc, 0.26 * sc, 2.6, 5.0), Vector3.UP, Vector3.ZERO,
				Vector4(180.0, 0.12, 0.0, 0.0), F_ADD_ALIGN
			)
		4:  # ice: shards + frost mist
			_emit_burst(
				pos, "shard", col, Color("#e8fbff"), Vector3(cnt, 0.56, 0.92),
				Vector4(0.20 * sc, 0.34 * sc, 1.8, 3.6), Vector3.UP, Vector3(0.0, -3.5, 0.0),
				Vector4(150.0, 0.2, 0.0, 0.0), F_ALPHA
			)
			_emit_burst(
				pos, "smoke", Color("#9eeeff"), Color.WHITE, Vector3(6 + st * 2, 0.52, 0.85),
				Vector4(0.26 * sc, 0.40 * sc, 0.5, 1.2), Vector3.UP, Vector3(0.0, -0.4, 0.0),
				Vector4(160.0, 0.24, 0.0, 0.0), F_ALPHA
			)
		5:  # wind: crossed arcs + fast streaks
			for i in 2:
				var a: MeshInstance3D = _spawn_shell(
					"arc", pos, pos, Vector3(0.42, 1.0, 0.42) * sc, Vector3(1.05, 1.0, 1.05) * sc,
					Color("#14b89a"), Color("#c8fff3"), Vector3(0.34, 0.88, 0.0),
					Vector3(0.0, 9.0 - float(i) * 18.0, 0.0), SF_SOLID
				)
				if a != null:
					a.rotation = Vector3(0.55 if i == 0 else -0.55, float(i) * 1.4, 0.35)
			_emit_burst(
				pos, "spark", col, bright, Vector3(cnt, 0.38, 0.92),
				Vector4(0.18 * sc, 0.30 * sc, 2.5, 4.8), Vector3.UP, Vector3.ZERO,
				Vector4(160.0, 0.2, 0.0, 2.2), F_ALPHA | F_ALIGN
			)
		6:  # earth: pebbles + dust
			_emit_burst(
				pos, "shard", col, Color("#f0cfa0"), Vector3(cnt, 0.58, 0.94),
				Vector4(0.18 * sc, 0.30 * sc, 2.2, 4.2), Vector3.UP, Vector3(0.0, -9.0, 0.0),
				Vector4(86.0, 0.22, 0.0, 0.0), F_ALPHA
			)
			_emit_burst(
				pos, "smoke", Color("#c9b08a"), Color("#efe3cc"), Vector3(8 + st * 3, 0.52, 0.9),
				Vector4(0.28 * sc, 0.44 * sc, 1.0, 2.2), Vector3.UP, Vector3(0.0, -1.2, 0.0),
				Vector4(110.0, 0.25, 0.0, 0.0), F_ALPHA
			)
		7:  # light: golden rays + stars
			for i in 3:
				var ray: MeshInstance3D = _spawn_shell(
					"shard", pos, pos, Vector3(0.32 * sc, 0.32 * sc, 0.5 * sc),
					Vector3(0.22 * sc, 0.22 * sc, 1.55 * sc),
					Color("#ffc830"), Color("#fff7c2"), Vector3(0.34, 0.92, 0.0),
					Vector3.ZERO, SF_SOLID
				)
				if ray != null:
					ray.rotation = Vector3(float(i) * 0.9 - 0.8, float(i) * 2.1, 0.4)
			_emit_burst(
				pos, "star", Color("#ffc830"), Color("#fff7c2"), Vector3(cnt + 2, 0.54, 0.9),
				Vector4(0.20 * sc, 0.34 * sc, 1.6, 3.4), Vector3.UP, Vector3.ZERO,
				Vector4(180.0, 0.2, 0.0, 0.0), F_ALPHA
			)
		8:  # shadow: dark purple smoke + violet sparks
			_emit_burst(
				pos, "smoke", Color("#2a104f"), Color("#bf6cff"), Vector3(cnt, 0.62, 0.88),
				Vector4(0.32 * sc, 0.50 * sc, 1.0, 2.2), Vector3.UP, Vector3(0.0, 1.0, 0.0),
				Vector4(150.0, 0.28, 0.0, 2.0), F_ALPHA
			)
			_emit_burst(
				pos, "star", col, Color("#ff9cf5"), Vector3(8 + st * 4, 0.48, 0.9),
				Vector4(0.15 * sc, 0.26 * sc, 1.4, 2.8), Vector3.UP, Vector3.ZERO,
				Vector4(180.0, 0.2, 0.0, 0.0), F_ALPHA
			)
		9:  # star: cosmos stars
			_emit_burst(
				pos, "star", col, Color("#ffe047"), Vector3(cnt + 4, 0.62, 0.92),
				Vector4(0.22 * sc, 0.38 * sc, 1.8, 3.8), Vector3.UP, Vector3(0.0, -0.6, 0.0),
				Vector4(180.0, 0.22, 0.0, 0.0), F_ALPHA
			)
		_:  # neutral (-1)
			_emit_burst(
				pos, "spark", col, Color("#fff5c0"), Vector3(cnt, 0.42, 0.92),
				Vector4(0.18 * sc, 0.30 * sc, 2.2, 4.4), Vector3.UP, Vector3(0.0, -2.2, 0.0),
				Vector4(170.0, 0.16, 0.0, 0.0), F_ALPHA | F_ALIGN
			)
			_emit_burst(
				pos, "star", col, Color("#fff8d6"), Vector3(6 + st * 4, 0.46, 0.9),
				Vector4(0.18 * sc, 0.30 * sc, 1.2, 2.5), Vector3.UP, Vector3.ZERO,
				Vector4(160.0, 0.2, 0.0, 0.0), F_ALPHA
			)


# --- Persistent status loop builders --------------------------------------------------------------

func _build_burn_loop(handle: Node3D) -> Node3D:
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
		mi.mesh = _get_mesh("tendril")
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


func _build_freeze_loop(handle: Node3D) -> Node3D:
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
		mi.mesh = _get_mesh("shard")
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


func _build_stun_loop(handle: Node3D) -> Node3D:
	var orbit := Node3D.new()
	orbit.position = Vector3(0.0, 1.08, 0.0)
	handle.add_child(orbit)
	for i in 3:
		var ang: float = float(i) * (TAU / 3.0)
		var mi := MeshInstance3D.new()
		mi.mesh = _get_mesh("star3d")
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


func _build_curse_loop(handle: Node3D) -> Node3D:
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
	ring.mesh = _get_mesh("ring")
	var mat := ShaderMaterial.new()
	mat.shader = SH_SHELL
	mat.set_shader_parameter("main_color", Color("#6e24d6"))
	mat.set_shader_parameter("rim_color", Color("#f09cff"))
	mat.set_shader_parameter("solid_mode", 1.0)
	mat.set_shader_parameter("fade_alpha", 0.92)
	ring.material_override = mat
	mat.set_shader_parameter("outline_band", 0.0)
	ring.scale = Vector3(0.60, 1.0, 0.60)
	orbit.add_child(ring)
	return orbit


func _make_loop_particles(
	tex_name: String, col_a: Color, col_b: Color, amt_life_rad: Vector3,
	sc_vel: Vector4, dir: Vector3, grav: Vector3, spread: float, flags: int
) -> CPUParticles3D:
	var additive: bool = (flags & F_ADD) != 0
	var align_y: bool = (flags & F_ALIGN) != 0
	var p := CPUParticles3D.new()
	p.mesh = _get_mesh("quad")
	var mat := ShaderMaterial.new()
	mat.shader = SH_PART_ADD if additive else SH_PART_ALPHA
	mat.set_shader_parameter("albedo_tex", _get_tex(tex_name))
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


# --- Pooling, warmup, and frame stepping ----------------------------------------------------------

func _ensure_ready() -> bool:
	if not is_inside_tree():
		return false
	if not _warmed:
		_warm_up()
	return true


func _warm_up() -> void:
	if _warmed:
		return
	_warmed = true
	_ensure_static_assets()
	for _i in POOL_ADD_SIZE:
		_pool_add.append(_create_particle_slot(true))
	for _i in POOL_ALPHA_SIZE:
		_pool_alpha.append(_create_particle_slot(false))
	for _i in POOL_BEAM_SIZE:
		_pool_beam.append(_create_mesh_slot(true))
	for _i in POOL_SHELL_SIZE:
		_pool_shell.append(_create_mesh_slot(false))
	_flash_light = OmniLight3D.new()
	_flash_light.visible = false
	_flash_light.shadow_enabled = false
	_flash_light.omni_range = 4.6
	_flash_light.omni_attenuation = 1.4
	add_child(_flash_light)


func _create_particle_slot(additive: bool) -> Dictionary:
	var p := CPUParticles3D.new()
	p.mesh = _get_mesh("quad")
	var mat := ShaderMaterial.new()
	mat.shader = SH_PART_ADD if additive else SH_PART_ALPHA
	mat.set_shader_parameter("albedo_tex", _get_tex("circle"))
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
	add_child(p)
	return {
		"node": p, "mat": mat, "curve": curve, "grad": grad,
		"busy": false, "left": 0.0, "count": 0,
	}


func _create_mesh_slot(is_beam: bool) -> Dictionary:
	var mi := MeshInstance3D.new()
	mi.mesh = _get_mesh("ring")
	var mat := ShaderMaterial.new()
	mat.shader = SH_BEAM if is_beam else SH_SHELL
	mi.material_override = mat
	mi.visible = false
	add_child(mi)
	return {
		"node": mi, "mat": mat, "busy": false, "t": 0.0, "dur": 0.3,
		"p0": Vector3.ZERO, "p1": Vector3.ZERO, "s0": Vector3.ONE, "s1": Vector3.ONE,
		"spin": Vector3.ZERO, "arc_h": 0.0, "base_alpha": 1.0, "wipe": false,
	}


func _acquire(pool: Array[Dictionary]) -> Dictionary:
	for item: Dictionary in pool:
		if not bool(item["busy"]):
			return item
	var oldest: Dictionary = pool[0]
	var min_left: float = 999.0
	for item: Dictionary in pool:
		var rem: float = float(
			item.get("left", float(item.get("dur", 0.3)) - float(item.get("t", 0.0)))
		)
		if rem < min_left:
			min_left = rem
			oldest = item
	return oldest


func _live_particle_total() -> int:
	var total: int = 0
	for item: Dictionary in _pool_add:
		if bool(item["busy"]):
			total += int(item["count"])
	for item: Dictionary in _pool_alpha:
		if bool(item["busy"]):
			total += int(item["count"])
	for entry: Dictionary in _loops:
		if is_instance_valid(entry["handle"]):
			total += 14
	return total


func _emit_burst(
	pos: Vector3, tex_name: String, col_a: Color, col_b: Color,
	amt_life_exp: Vector3, sc_vel: Vector4, dir: Vector3, grav: Vector3,
	spr_rad_acc: Vector4, flags: int = F_ADD
) -> void:
	var additive: bool = (flags & F_ADD) != 0
	var align_y: bool = (flags & F_ALIGN) != 0
	var req: int = int(amt_life_exp.x)
	var room: int = maxi(4, PARTICLE_BUDGET - _live_particle_total())
	var amount: int = clampi(req, 2, mini(req, room))
	var slot: Dictionary = _acquire(_pool_add if additive else _pool_alpha)
	var p: CPUParticles3D = slot["node"]
	var mat: ShaderMaterial = slot["mat"]
	var curve: Curve = slot["curve"]
	var grad: Gradient = slot["grad"]

	p.emitting = false
	p.global_position = pos
	p.rotation = Vector3.ZERO
	p.scale = Vector3.ONE
	mat.set_shader_parameter("albedo_tex", _get_tex(tex_name))
	mat.set_shader_parameter("billboard", 0 if align_y else 1)
	if additive:
		mat.set_shader_parameter("intensity", 1.45)
		mat.set_shader_parameter("core_hot", 0.35)
	else:
		mat.set_shader_parameter("outline_strength", 0.78)

	p.amount = amount
	p.lifetime = maxf(0.16, amt_life_exp.y)
	p.explosiveness = amt_life_exp.z
	p.randomness = 0.25
	p.emission_shape = (
		CPUParticles3D.EMISSION_SHAPE_SPHERE
		if spr_rad_acc.y > 0.01
		else CPUParticles3D.EMISSION_SHAPE_POINT
	)
	p.emission_sphere_radius = maxf(0.01, spr_rad_acc.y)
	p.direction = dir if dir.length_squared() > 0.0001 else Vector3.UP
	p.spread = spr_rad_acc.x
	p.initial_velocity_min = sc_vel.z
	p.initial_velocity_max = sc_vel.w
	p.gravity = grav
	p.radial_accel_min = spr_rad_acc.z
	p.radial_accel_max = spr_rad_acc.z
	p.tangential_accel_min = spr_rad_acc.w
	p.tangential_accel_max = spr_rad_acc.w
	p.angle_min = 0.0 if align_y else -180.0
	p.angle_max = 0.0 if align_y else 180.0
	p.angular_velocity_min = 0.0 if align_y else -120.0
	p.angular_velocity_max = 0.0 if align_y else 120.0
	p.scale_amount_min = sc_vel.x
	p.scale_amount_max = sc_vel.y
	p.particle_flag_align_y = align_y

	curve.clear_points()
	curve.add_point(Vector2(0.0, 0.85))
	curve.add_point(Vector2(0.18, 1.05))
	curve.add_point(Vector2(1.0, 0.0))

	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([col_b, col_a, Color(col_a.r, col_a.g, col_a.b, 0.0)])

	p.visible = true
	p.restart()
	p.emitting = true
	slot["busy"] = true
	slot["left"] = p.lifetime + 0.15
	slot["count"] = amount


func _spawn_beam(
	mesh_name: String, p0: Vector3, p1: Vector3, s0: Vector3, s1: Vector3,
	col: Color, core_col: Color, dur_int_rib: Vector3,
	spin: Vector3 = Vector3.ZERO, wipe: bool = false
) -> MeshInstance3D:
	var slot: Dictionary = _acquire(_pool_beam)
	var mi: MeshInstance3D = slot["node"]
	var mat: ShaderMaterial = slot["mat"]
	mi.mesh = _get_mesh(mesh_name)
	mi.global_position = p0
	mi.rotation = Vector3.ZERO
	mi.scale = s0
	mat.set_shader_parameter("main_color", col)
	mat.set_shader_parameter("core_color", core_col)
	mat.set_shader_parameter("intensity", dur_int_rib.y)
	mat.set_shader_parameter("fade_alpha", 1.0)
	mat.set_shader_parameter("ribbon_mode", dur_int_rib.z)
	mat.set_shader_parameter("wipe_head", 0.2 if wipe else 1.3)
	mat.set_shader_parameter("wipe_tail", -0.25)
	mi.visible = true
	slot["busy"] = true
	slot["t"] = 0.0
	slot["dur"] = maxf(0.1, dur_int_rib.x)
	slot["p0"] = p0
	slot["p1"] = p1
	slot["s0"] = s0
	slot["s1"] = s1
	slot["spin"] = spin
	slot["arc_h"] = 0.0
	slot["base_alpha"] = 1.0
	slot["wipe"] = wipe
	return mi


func _spawn_shell(
	mesh_name: String, p0: Vector3, p1: Vector3, s0: Vector3, s1: Vector3,
	col: Color, rim_col: Color, dur_alp_arc: Vector3,
	spin: Vector3 = Vector3.ZERO, sflags: int = SF_NONE
) -> MeshInstance3D:
	var solid: bool = (sflags & SF_SOLID) != 0
	var vfade: bool = (sflags & SF_VFADE) != 0
	var foam: bool = (sflags & SF_FOAM) != 0
	var slot: Dictionary = _acquire(_pool_shell)
	var mi: MeshInstance3D = slot["node"]
	var mat: ShaderMaterial = slot["mat"]
	mi.mesh = _get_mesh(mesh_name)
	mi.global_position = p0
	mi.rotation = Vector3.ZERO
	mi.scale = s0
	mat.set_shader_parameter("main_color", col)
	mat.set_shader_parameter("rim_color", rim_col)
	mat.set_shader_parameter("fade_alpha", dur_alp_arc.y)
	mat.set_shader_parameter("solid_mode", 0.85 if foam else (1.0 if solid else 0.0))
	var is_flat: bool = mesh_name == "ring" or mesh_name == "arc" or mesh_name == "beam"
	mat.set_shader_parameter("outline_band", 0.0 if is_flat else (0.26 if solid else 0.12))
	mat.set_shader_parameter("vertical_fade", 1.0 if vfade else 0.0)
	mat.set_shader_parameter("crest_foam", 1.0 if foam else 0.0)
	mi.visible = true
	slot["busy"] = true
	slot["t"] = 0.0
	slot["dur"] = maxf(0.1, dur_alp_arc.x)
	slot["p0"] = p0
	slot["p1"] = p1
	slot["s0"] = s0
	slot["s1"] = s1
	slot["spin"] = spin
	slot["arc_h"] = dur_alp_arc.z
	slot["base_alpha"] = dur_alp_arc.y
	slot["wipe"] = false
	return mi


func _orient_along(node: Node3D, from_pos: Vector3, to_pos: Vector3) -> void:
	var d: Vector3 = to_pos - from_pos
	if d.length_squared() < 0.0001:
		return
	var up: Vector3 = Vector3.RIGHT if absf(d.normalized().dot(Vector3.UP)) > 0.96 else Vector3.UP
	node.look_at(to_pos, up)


func _trigger_light(pos: Vector3, col: Color, energy: float, dur: float) -> void:
	if _flash_light == null or not is_instance_valid(_flash_light):
		return
	_flash_light.global_position = pos
	_flash_light.light_color = col
	_flash_light.light_energy = energy
	_flash_light.visible = true
	_flash_energy = energy
	_flash_t = 0.0
	_flash_dur = maxf(0.08, dur)


func _schedule(delay: float, cb: Callable) -> void:
	if delay <= 0.001:
		cb.call()
		return
	_delayed.append({"t": delay, "cb": cb})


func _step_particles(pool: Array[Dictionary], dt: float) -> void:
	for item: Dictionary in pool:
		if not bool(item["busy"]):
			continue
		var left: float = float(item["left"]) - dt
		item["left"] = left
		if left <= 0.0:
			var p: CPUParticles3D = item["node"]
			p.emitting = false
			p.visible = false
			item["busy"] = false
			item["count"] = 0


func _step_meshes(pool: Array[Dictionary], dt: float) -> void:
	for item: Dictionary in pool:
		if not bool(item["busy"]):
			continue
		var t: float = float(item["t"]) + dt
		var dur: float = float(item["dur"])
		item["t"] = t
		var mi: MeshInstance3D = item["node"]
		if t >= dur:
			mi.visible = false
			item["busy"] = false
			continue
		var u: float = clampf(t / dur, 0.0, 1.0)
		var eo: float = 1.0 - (1.0 - u) * (1.0 - u)
		var pos: Vector3 = (item["p0"] as Vector3).lerp(item["p1"] as Vector3, eo)
		var ah: float = float(item["arc_h"])
		if ah > 0.001:
			pos.y += sin(u * PI) * ah
		mi.global_position = pos
		mi.scale = (item["s0"] as Vector3).lerp(item["s1"] as Vector3, eo)
		var spin: Vector3 = item["spin"]
		if spin.length_squared() > 0.0001:
			mi.rotation += spin * dt
		var alpha_k: float = clampf(u * 6.0, 0.0, 1.0) * (1.0 - smoothstep_f(0.55, 1.0, u))
		var mat: ShaderMaterial = item["mat"]
		mat.set_shader_parameter("fade_alpha", float(item["base_alpha"]) * alpha_k)
		if bool(item["wipe"]):
			mat.set_shader_parameter("wipe_head", clampf(u * 2.4, 0.1, 1.3))
			mat.set_shader_parameter("wipe_tail", clampf((u - 0.35) * 1.9, -0.25, 1.15))


func _step_light(dt: float) -> void:
	if _flash_light == null or not _flash_light.visible:
		return
	_flash_t += dt
	if _flash_t >= _flash_dur:
		_flash_light.visible = false
		_flash_light.light_energy = 0.0
		return
	var u: float = _flash_t / _flash_dur
	_flash_light.light_energy = _flash_energy * (1.0 - u) * (1.0 - u)


func _step_trails(dt: float) -> void:
	for i in range(_trails.size() - 1, -1, -1):
		var tr: Dictionary = _trails[i]
		var node: Variant = tr["node"]
		tr["t"] = float(tr["t"]) + dt
		if not is_instance_valid(node) or float(tr["t"]) >= float(tr["dur"]):
			_trails.remove_at(i)
			continue
		tr["acc"] = float(tr["acc"]) + dt
		if float(tr["acc"]) >= 0.036:
			tr["acc"] = 0.0
			var pos: Vector3 = (node as Node3D).global_position + Vector3(0.0, 0.42, 0.0)
			var col: Color = tr["col"]
			_emit_burst(
				pos, "smoke", col, col.lerp(Color.WHITE, 0.55), Vector3(5, 0.28, 0.9),
				Vector4(0.20, 0.32, 0.4, 1.2), Vector3.UP, Vector3.ZERO,
				Vector4(140.0, 0.16, 0.0, 0.0), F_ALPHA
			)
			_emit_burst(
				pos, "spark", col, Color("#fff7b8"), Vector3(6, 0.24, 0.9),
				Vector4(0.18, 0.28, 0.8, 1.8), Vector3.UP, Vector3.ZERO,
				Vector4(150.0, 0.14, 0.0, 0.0), F_ALPHA | F_ALIGN
			)


func _step_delayed(dt: float) -> void:
	for i in range(_delayed.size() - 1, -1, -1):
		var item: Dictionary = _delayed[i]
		item["t"] = float(item["t"]) - dt
		if float(item["t"]) <= 0.0:
			var cb: Callable = item["cb"]
			_delayed.remove_at(i)
			if is_inside_tree():
				cb.call()


func _step_loops(dt: float) -> void:
	for i in range(_loops.size() - 1, -1, -1):
		var entry: Dictionary = _loops[i]
		if not is_instance_valid(entry["handle"]):
			_loops.remove_at(i)
			continue
		entry["t"] = float(entry["t"]) + dt
		var orb: Variant = entry["orbit"]
		if orb != null and is_instance_valid(orb):
			var n: Node3D = orb as Node3D
			var kind: String = str(entry["kind"])
			if kind == "stun":
				n.rotation.y += dt * 4.4
				n.position.y = 1.08 + sin(float(entry["t"]) * 5.0) * 0.04
			elif kind == "burn":
				n.rotation.y += dt * 3.0
				n.scale.y = 0.92 + sin(float(entry["t"]) * 12.0) * 0.14
			elif kind == "freeze":
				n.rotation.y += dt * 1.4
			elif kind == "curse":
				n.rotation.y -= dt * 2.2


func _element_color(element: int) -> Color:
	if element < 0 or element >= GameData.ELEMENTS.size():
		return NEUTRAL_COLOR
	return Color(str(GameData.ELEMENTS[element]["c"]))


func _status_color(status_id: String) -> Color:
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


# --- Static cached procedural textures & ArrayMeshes ----------------------------------------------

static func _ensure_static_assets() -> void:
	if _tex_cache.is_empty():
		for kind: String in [
			"circle", "star", "spark", "leaf", "shard", "ring", "smoke", "arrow", "zigzag",
		]:
			_tex_cache[kind] = _build_tex(kind)
	if _mesh_cache.is_empty():
		_mesh_cache["quad"] = _build_quad_mesh()
		_mesh_cache["ring"] = _build_ring_mesh(0.66, 1.0, 32)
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


static func _get_tex(kind: String) -> ImageTexture:
	_ensure_static_assets()
	return _tex_cache.get(kind, _tex_cache["circle"])


static func _get_mesh(kind: String) -> ArrayMesh:
	_ensure_static_assets()
	return _mesh_cache.get(kind, _mesh_cache["quad"])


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
	return clampf(1.0 - r, 0.0, 1.0)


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
	# Crisp 3D block arrow pointing along -Z (wide head + clear rectangular shaft)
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
