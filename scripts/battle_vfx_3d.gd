class_name BattleVFX3D
extends Node3D
## Pooled 3D battle effects (CPUParticles3D + custom ArrayMesh shaders). All positions world-space.

const NEUTRAL_COLOR: Color = VfxAssets.NEUTRAL_COLOR
const POOL_ADD_SIZE: int = 28
const POOL_ALPHA_SIZE: int = 24
const POOL_BEAM_SIZE: int = 28
const POOL_SHELL_SIZE: int = 36
const POOL_ULT_SIZE: int = 24
const PARTICLE_BUDGET_HIGH: int = 580

const F_ALPHA: int = VfxAssets.F_ALPHA
const F_ADD: int = VfxAssets.F_ADD
const F_ALIGN: int = VfxAssets.F_ALIGN
const F_ADD_ALIGN: int = VfxAssets.F_ADD_ALIGN

const SF_NONE: int = VfxAssets.SF_NONE
const SF_SOLID: int = VfxAssets.SF_SOLID
const SF_VFADE: int = VfxAssets.SF_VFADE
const MF_BEAM: int = VfxAssets.MF_BEAM
const MF_WIPE: int = VfxAssets.MF_WIPE

var fx: FxPool = FxPool.new()
var _warmed: bool = false


class FxPool:
	extends RefCounted
	var _owner: Node3D = null
	var _pool_add: Array[Dictionary] = []
	var _pool_alpha: Array[Dictionary] = []
	var _pool_beam: Array[Dictionary] = []
	var _pool_shell: Array[Dictionary] = []
	var _pool_ult: Array[Dictionary] = []
	var _flash_light: OmniLight3D = null
	var _flash_t: float = 0.0
	var _flash_dur: float = 0.0
	var _flash_energy: float = 0.0
	var _trails: Array[Dictionary] = []
	var _delayed: Array[Dictionary] = []
	var _loops: Array[Dictionary] = []
	var _density: float = 1.0

	func warm_up(owner: Node3D) -> void:
		_owner = owner
		refresh_quality()
		VfxAssets.ensure_cached()
		for _i in POOL_ADD_SIZE:
			_pool_add.append(VfxAssets.make_particle_slot(owner, true))
		for _i in POOL_ALPHA_SIZE:
			_pool_alpha.append(VfxAssets.make_particle_slot(owner, false))
		for _i in POOL_BEAM_SIZE:
			_pool_beam.append(VfxAssets.make_mesh_slot(owner, true))
		for _i in POOL_SHELL_SIZE:
			_pool_shell.append(VfxAssets.make_mesh_slot(owner, false))
		for _i in POOL_ULT_SIZE:
			_pool_ult.append(VfxAssets.make_ult_slot(owner))
		_flash_light = OmniLight3D.new()
		_flash_light.visible = false
		_flash_light.shadow_enabled = false
		_flash_light.omni_range = 4.6
		_flash_light.omni_attenuation = 1.4
		owner.add_child(_flash_light)

	func refresh_quality() -> void:
		_density = GraphicsQuality.vfx_density()
		for entry: Dictionary in _loops:
			var h: Variant = entry.get("handle", null)
			if h != null and is_instance_valid(h):
				VfxAssets.refresh_loop_particles(h as Node3D)

	func density() -> float:
		return _density

	func step(dt: float) -> void:
		_step_particles(_pool_add, dt)
		_step_particles(_pool_alpha, dt)
		_step_meshes(_pool_beam, dt)
		_step_meshes(_pool_shell, dt)
		_step_ults(dt)
		_step_light(dt)
		_step_trails(dt)
		_step_delayed(dt)
		_step_loops(dt)

	func emit_burst(
		pos: Vector3, tex_name: String, col_a: Color, col_b: Color,
		amt_life_exp: Vector3, sc_vel: Vector4, dir: Vector3, grav: Vector3,
		spr_rad_acc: Vector4, flags: int = F_ADD
	) -> void:
		var additive: bool = (flags & F_ADD) != 0
		var align_y: bool = (flags & F_ALIGN) != 0
		var req: int = GraphicsQuality.particle_count(maxi(1, roundi(amt_life_exp.x)))
		var budget: int = maxi(
			30, roundi(float(PARTICLE_BUDGET_HIGH) * GraphicsQuality.particle_scale())
		)
		var room: int = maxi(1, budget - live_particles())
		var amount: int = clampi(req, 1, mini(req, room))
		var slot: Dictionary = _acquire(_pool_add if additive else _pool_alpha)
		var p: CPUParticles3D = slot["node"]
		var mat: ShaderMaterial = slot["mat"]
		var curve: Curve = slot["curve"]
		var grad: Gradient = slot["grad"]

		p.emitting = false
		p.global_position = pos
		p.rotation = Vector3.ZERO
		p.scale = Vector3.ONE
		mat.set_shader_parameter("albedo_tex", VfxAssets.get_tex(tex_name))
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

	func spawn_mesh(
		mesh_name: String, p0: Vector3, p1: Vector3, s0: Vector3, s1: Vector3,
		col: Color, col2: Color, params: Vector3,
		spin: Vector3 = Vector3.ZERO, mflags: int = SF_NONE
	) -> MeshInstance3D:
		if mesh_name == "light":
			flash_light(p0, col, params.y, params.x)
			return null
		var is_beam: bool = (mflags & MF_BEAM) != 0
		var slot: Dictionary = _acquire(_pool_beam if is_beam else _pool_shell)
		var mi: MeshInstance3D = slot["node"]
		var mat: ShaderMaterial = slot["mat"]
		mi.mesh = VfxAssets.get_mesh(mesh_name)
		mi.global_position = p0
		mi.rotation = Vector3.ZERO
		mi.scale = s0
		mat.set_shader_parameter("main_color", col)
		if is_beam:
			var wipe: bool = (mflags & MF_WIPE) != 0
			mat.set_shader_parameter("core_color", col2)
			mat.set_shader_parameter("intensity", params.y)
			mat.set_shader_parameter("fade_alpha", 1.0)
			mat.set_shader_parameter("ribbon_mode", params.z)
			mat.set_shader_parameter("wipe_head", 0.2 if wipe else 1.3)
			mat.set_shader_parameter("wipe_tail", -0.25)
			slot["arc_h"] = 0.0
			slot["base_alpha"] = 1.0
			slot["wipe"] = wipe
		else:
			var solid: bool = (mflags & SF_SOLID) != 0
			var vfade: bool = (mflags & SF_VFADE) != 0
			var foam: bool = (mflags & VfxAssets.SF_FOAM) != 0
			var is_flat: bool = (
				mesh_name == "ring" or mesh_name == "ring_wide"
				or mesh_name == "arc" or mesh_name == "beam"
			)
			mat.set_shader_parameter("rim_color", col2)
			mat.set_shader_parameter("fade_alpha", params.y)
			mat.set_shader_parameter("solid_mode", 0.85 if foam else (1.0 if solid else 0.0))
			mat.set_shader_parameter("outline_band", 0.0 if is_flat else (0.26 if solid else 0.12))
			mat.set_shader_parameter("vertical_fade", 1.0 if vfade else 0.0)
			mat.set_shader_parameter("crest_foam", 1.0 if foam else 0.0)
			slot["arc_h"] = params.z
			slot["base_alpha"] = params.y
			slot["wipe"] = false
		mi.visible = true
		slot["busy"] = true
		slot["t"] = 0.0
		slot["dur"] = maxf(0.1, params.x)
		slot["p0"] = p0
		slot["p1"] = p1
		slot["s0"] = s0
		slot["s1"] = s1
		slot["spin"] = spin
		return mi

	func spawn_ult(cfg: Dictionary) -> MeshInstance3D:
		var slot: Dictionary = _acquire(_pool_ult)
		var mi: MeshInstance3D = slot["node"]
		var sh_key: String = str(cfg.get("shader", "sigil"))
		var mats: Dictionary = slot["mats"]
		var mat: ShaderMaterial = mats.get(sh_key, mats["sigil"])
		mi.mesh = VfxAssets.get_mesh(str(cfg.get("mesh", "disc")))
		mi.material_override = mat
		var p0: Vector3 = cfg.get("p0", Vector3.ZERO)
		var p1: Vector3 = cfg.get("p1", p0)
		var s0: Vector3 = cfg.get("s0", Vector3.ONE)
		var s1: Vector3 = cfg.get("s1", s0)
		mi.global_position = p0
		mi.rotation = cfg.get("rot", Vector3.ZERO)
		mi.scale = s0
		mat.set_shader_parameter("color_a", cfg.get("col_a", Color.WHITE))
		mat.set_shader_parameter("color_b", cfg.get("col_b", Color.WHITE))
		mat.set_shader_parameter("color_c", cfg.get("col_c", Color.WHITE))
		mat.set_shader_parameter("progress", 0.05)
		var alpha: float = float(cfg.get("alpha", 1.0))
		mat.set_shader_parameter("fade_alpha", alpha)
		mat.set_shader_parameter("intensity", float(cfg.get("intensity", 1.45)))
		if cfg.has("extra"):
			var ex: Dictionary = cfg["extra"]
			for k: String in ex:
				mat.set_shader_parameter(k, ex[k])
		mi.visible = true
		slot["mat"] = mat
		slot["busy"] = true
		slot["t"] = 0.0
		slot["dur"] = maxf(0.12, float(cfg.get("dur", 0.6)))
		slot["p0"] = p0
		slot["p1"] = p1
		slot["s0"] = s0
		slot["s1"] = s1
		slot["spin"] = cfg.get("spin", Vector3.ZERO)
		slot["arc_h"] = float(cfg.get("arc_h", 0.0))
		slot["base_alpha"] = alpha
		slot["track_node"] = cfg.get("track_node", null)
		slot["track_off"] = cfg.get("track_off", Vector3.ZERO)
		slot["shatter_anim"] = bool(cfg.get("shatter_anim", false))
		slot["orbit_rad"] = float(cfg.get("orbit_rad", 0.0))
		slot["orbit_spd"] = float(cfg.get("orbit_spd", 0.0))
		slot["orbit_ang"] = float(cfg.get("orbit_ang", 0.0))
		return mi

	func flash_light(
		pos: Vector3, col: Color, energy: float, dur: float, light_range: float = 4.6
	) -> void:
		if _flash_light == null or not is_instance_valid(_flash_light):
			return
		_flash_light.global_position = pos
		_flash_light.light_color = col
		_flash_light.light_energy = energy
		_flash_light.omni_range = light_range
		_flash_light.visible = true
		_flash_energy = energy
		_flash_t = 0.0
		_flash_dur = maxf(0.08, dur)

	func schedule(delay: float, cb: Callable) -> void:
		if delay <= 0.001:
			cb.call()
			return
		_delayed.append({"t": delay, "cb": cb})

	func add_trail(node: Node3D, col: Color, dur: float) -> void:
		_trails.append({
			"node": node, "col": col, "t": 0.0, "dur": maxf(0.08, dur), "acc": 0.0,
		})

	func add_loop(target: Node3D, status_id: String) -> Node3D:
		var handle := Node3D.new()
		handle.name = "StatusLoop_" + status_id
		if is_instance_valid(target):
			target.add_child(handle)
		elif is_instance_valid(_owner):
			_owner.add_child(handle)
		var orbit: Node3D = VfxAssets.build_status_loop(handle, status_id)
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

	func active_count() -> int:
		var n: int = _trails.size()
		for pool: Array[Dictionary] in [
			_pool_add, _pool_alpha, _pool_beam, _pool_shell, _pool_ult
		]:
			for item: Dictionary in pool:
				if bool(item["busy"]):
					n += 1
		for entry: Dictionary in _loops:
			if is_instance_valid(entry["handle"]):
				n += 1
		return n

	func live_particles() -> int:
		var total: int = 0
		for item: Dictionary in _pool_add:
			if bool(item["busy"]):
				total += int(item["count"])
		for item: Dictionary in _pool_alpha:
			if bool(item["busy"]):
				total += int(item["count"])
		for entry: Dictionary in _loops:
			var h: Variant = entry.get("handle", null)
			if h != null and is_instance_valid(h):
				for ch: Node in (h as Node3D).get_children():
					if ch is CPUParticles3D:
						total += (ch as CPUParticles3D).amount
		return total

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
			var alpha_k: float = (
				clampf(u * 6.0, 0.0, 1.0) * (1.0 - VfxAssets.smoothstep_f(0.55, 1.0, u))
			)
			var mat: ShaderMaterial = item["mat"]
			mat.set_shader_parameter("fade_alpha", float(item["base_alpha"]) * alpha_k)
			if bool(item["wipe"]):
				mat.set_shader_parameter("wipe_head", clampf(u * 2.4, 0.1, 1.3))
				mat.set_shader_parameter("wipe_tail", clampf((u - 0.35) * 1.9, -0.25, 1.15))

	func _step_ults(dt: float) -> void:
		for item: Dictionary in _pool_ult:
			if not bool(item["busy"]):
				continue
			var t: float = float(item["t"]) + dt
			var dur: float = float(item["dur"])
			item["t"] = t
			var mi: MeshInstance3D = item["node"]
			if t >= dur:
				mi.visible = false
				item["busy"] = false
				item["track_node"] = null
				continue
			var u: float = clampf(t / dur, 0.0, 1.0)
			var eo: float = 1.0 - (1.0 - u) * (1.0 - u)
			var pos: Vector3 = (item["p0"] as Vector3).lerp(item["p1"] as Vector3, eo)
			var tn: Variant = item["track_node"]
			if tn != null and is_instance_valid(tn) and (tn as Node3D).is_inside_tree():
				pos = (tn as Node3D).global_position + (item["track_off"] as Vector3)
				item["p0"] = pos
				item["p1"] = pos
			var orb_r: float = float(item["orbit_rad"])
			if orb_r > 0.001:
				var ang: float = float(item["orbit_ang"]) + float(item["orbit_spd"]) * t
				pos += Vector3(cos(ang) * orb_r, sin(ang * 1.6) * 0.14, sin(ang) * orb_r)
			var ah: float = float(item["arc_h"])
			if ah > 0.001:
				pos.y += sin(u * PI) * ah
			mi.global_position = pos
			mi.scale = (item["s0"] as Vector3).lerp(item["s1"] as Vector3, eo)
			var spin: Vector3 = item["spin"]
			if spin.length_squared() > 0.0001:
				mi.rotation += spin * dt
			var mat: ShaderMaterial = item["mat"]
			mat.set_shader_parameter("progress", u)
			if bool(item["shatter_anim"]):
				mat.set_shader_parameter("shatter", clampf(u * 1.35, 0.0, 1.0))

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
			if float(tr["t"]) < 0.04:
				continue
			tr["acc"] = float(tr["acc"]) + dt
			if float(tr["acc"]) >= 0.032:
				tr["acc"] = 0.0
				var pos: Vector3 = (node as Node3D).global_position + Vector3(0.0, 0.22, 0.0)
				var col: Color = tr["col"]
				emit_burst(
					pos, "smoke", col, col.lerp(Color.WHITE, 0.55), Vector3(3, 0.14, 0.9),
					Vector4(0.10, 0.16, 0.3, 0.9), Vector3.UP, Vector3.ZERO,
					Vector4(120.0, 0.10, 0.0, 0.0), F_ALPHA
				)
				emit_burst(
					pos + Vector3(0.0, 0.12, 0.0), "spark", col, Color("#fff7b8"),
					Vector3(4, 0.16, 0.9), Vector4(0.12, 0.20, 0.8, 1.8), Vector3.UP, Vector3.ZERO,
					Vector4(140.0, 0.12, 0.0, 0.0), F_ALPHA | F_ALIGN
				)

	func _step_delayed(dt: float) -> void:
		for i in range(_delayed.size() - 1, -1, -1):
			var item: Dictionary = _delayed[i]
			item["t"] = float(item["t"]) - dt
			if float(item["t"]) <= 0.0:
				var cb: Callable = item["cb"]
				_delayed.remove_at(i)
				if is_instance_valid(_owner) and _owner.is_inside_tree():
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


func _ready() -> void:
	_warm_up()
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)


func _process(delta: float) -> void:
	if not _warmed:
		return
	fx.step(minf(delta, 0.05))


func charge(pos: Vector3, element: int, dur: float) -> void:
	if not _ensure_ready():
		return
	var d: float = maxf(0.15, dur)
	var col: Color = VfxAssets.element_color(element)
	var bright: Color = col.lerp(Color.WHITE, 0.42)
	fx.emit_burst(
		pos, "star", col, bright, Vector3(16, d * 0.9, 0.35),
		Vector4(0.16, 0.28, 0.1, 0.3), Vector3.UP, Vector3.ZERO,
		Vector4(180.0, 0.45, -3.5, 1.8), F_ADD
	)
	fx.spawn_mesh(
		"ring", pos - Vector3(0.0, 0.22, 0.0), pos - Vector3(0.0, 0.22, 0.0),
		Vector3(1.15, 1.0, 1.15), Vector3(0.28, 1.0, 0.28),
		col, bright, Vector3(d, 0.88, 0.0), Vector3(0.0, 5.0, 0.0), SF_SOLID
	)
	fx.spawn_mesh(
		"sphere", pos, pos, Vector3.ONE * 0.22, Vector3.ONE * 0.60,
		col, bright, Vector3(d, 0.68, 0.0), Vector3(0.0, 3.0, 0.0)
	)


func skill_effect(
	skill_id: String, element: int, from_pos: Vector3, to_pos: Vector3, travel: float
) -> void:
	if not _ensure_ready():
		return
	VfxSkills.play(
		self, skill_id, VfxAssets.element_color(element), from_pos, to_pos, maxf(0.16, travel)
	)


func dash_trail(node: Node3D, element: int, dur: float) -> void:
	if not _ensure_ready() or not is_instance_valid(node):
		return
	fx.add_trail(node, VfxAssets.element_color(element), dur)


func impact(pos: Vector3, element: int, strength: int) -> void:
	if not _ensure_ready():
		return
	var st: int = clampi(strength, 0, 2)
	var col: Color = VfxAssets.element_color(element)
	var bright: Color = col.lerp(Color.WHITE, 0.45)
	var sc: float = 0.65 + float(st) * 0.34
	fx.spawn_mesh(
		"ring", pos, pos, Vector3(0.22, 1.0, 0.22) * sc, Vector3(0.95, 1.0, 0.95) * sc,
		col, bright, Vector3(0.26 + float(st) * 0.07, 0.88, 0.0),
		Vector3(0.0, 3.0, 0.0), SF_SOLID
	)
	fx.spawn_mesh(
		"star3d", pos, pos, Vector3.ONE * (0.20 * sc), Vector3.ONE * (0.58 * sc),
		col, bright, Vector3(0.20 + float(st) * 0.04, 1.55, 0.0),
		Vector3(0.0, 6.0, 4.0), MF_BEAM
	)
	if st >= 2:
		fx.spawn_mesh(
			"ring", pos, pos, Vector3(0.18, 1.0, 0.18), Vector3(1.25, 1.0, 1.25),
			col, bright, Vector3(0.36, 1.35, 0.0), Vector3(0.0, -4.0, 0.0), MF_BEAM
		)
		fx.flash_light(pos, bright, 3.4, 0.26)
	VfxSkills.play_impact(self, pos, element, st, col, bright, sc)


func shield(pos: Vector3, col: Color) -> void:
	if not _ensure_ready():
		return
	var rim: Color = col.lerp(Color.WHITE, 0.6)
	fx.spawn_mesh(
		"sphere", pos, pos, Vector3.ONE * 0.45, Vector3.ONE * 1.28,
		col, rim, Vector3(0.46, 0.92, 0.0), Vector3(0.0, 3.5, 0.0)
	)
	fx.spawn_mesh(
		"ring", pos, pos, Vector3(0.45, 1.0, 0.45), Vector3(1.28, 1.0, 1.28),
		col, rim, Vector3(0.38, 0.86, 0.0), Vector3(0.0, 4.0, 0.0), SF_SOLID
	)
	fx.emit_burst(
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
	fx.spawn_mesh(
		"pillar", feet, feet, Vector3(0.62, 0.65, 0.62), Vector3(0.88, 1.22, 0.88),
		mint, gold, Vector3(0.62, 0.72, 0.0), Vector3(0.0, 3.0, 0.0), SF_VFADE
	)
	fx.spawn_mesh(
		"ring", feet + Vector3(0.0, 0.08, 0.0), feet + Vector3(0.0, 0.82, 0.0),
		Vector3(0.75, 1.0, 0.75), Vector3(0.48, 1.0, 0.48),
		mint, gold, Vector3(0.58, 0.90, 0.0), Vector3(0.0, 5.0, 0.0), SF_SOLID
	)
	fx.emit_burst(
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
		fx.schedule(delay, func() -> void:
			fx.spawn_mesh(
				"sphere", from_pos + off, to_pos + off * 0.4,
				Vector3.ONE * 0.24, Vector3.ONE * 0.16,
				mint, lime, Vector3(d * 0.72, 0.96, arc_h), Vector3(4.0, 5.0, 0.0), SF_SOLID
			)
		)
	fx.emit_burst(
		from_pos, "circle", mint, lime, Vector3(12, d * 0.75, 0.5),
		Vector4(0.15, 0.24, 1.8, 3.2), (to_pos - from_pos).normalized(), Vector3.ZERO,
		Vector4(35.0, 0.25, 0.0, 0.0), F_ALPHA
	)


func status_burst(pos: Vector3, status_id: String) -> void:
	if not _ensure_ready():
		return
	var col: Color = VfxAssets.status_color(status_id)
	if status_id == "burn":
		fx.emit_burst(
			pos, "smoke", Color("#ff4618"), Color("#ffd94a"), Vector3(14, 0.52, 0.85),
			Vector4(0.22, 0.36, 1.2, 2.4), Vector3.UP, Vector3(0.0, 2.2, 0.0),
			Vector4(65.0, 0.28, 0.0, 0.0), F_ALPHA
		)
		fx.spawn_mesh(
			"ring", pos, pos + Vector3(0.0, 0.3, 0.0), Vector3(0.35, 1.0, 0.35),
			Vector3(0.92, 1.0, 0.92), Color("#ff541f"), Color("#ffe066"),
			Vector3(0.38, 0.90, 0.0), Vector3(0.0, 4.0, 0.0), SF_SOLID
		)
	elif status_id == "freeze":
		fx.emit_burst(
			pos, "shard", col, Color.WHITE, Vector3(14, 0.58, 0.9),
			Vector4(0.18, 0.30, 1.1, 2.3), Vector3.UP, Vector3(0.0, -1.8, 0.0),
			Vector4(150.0, 0.25, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			pos, "smoke", col, Color("#e8fbff"), Vector3(10, 0.55, 0.75),
			Vector4(0.28, 0.44, 0.4, 1.0), Vector3.UP, Vector3(0.0, -0.4, 0.0),
			Vector4(140.0, 0.3, 0.0, 0.0), F_ALPHA
		)
	elif status_id == "curse":
		fx.emit_burst(
			pos, "smoke", Color("#3b1668"), Color("#c06eff"), Vector3(14, 0.62, 0.75),
			Vector4(0.32, 0.48, 0.6, 1.5), Vector3.UP, Vector3(0.0, 1.2, 0.0),
			Vector4(85.0, 0.32, 0.0, 1.5), F_ALPHA
		)
		fx.emit_burst(
			pos, "star", col, Color("#ff9cf5"), Vector3(10, 0.5, 0.85),
			Vector4(0.14, 0.24, 0.8, 1.8), Vector3.UP, Vector3(0.0, 0.8, 0.0),
			Vector4(120.0, 0.25, 0.0, 0.0), F_ADD
		)
	else:
		fx.emit_burst(
			pos + Vector3(0.0, 0.3, 0.0), "star", Color("#ffc818"), Color("#fff28c"),
			Vector3(14, 0.55, 0.9), Vector4(0.18, 0.30, 1.2, 2.4), Vector3.UP,
			Vector3(0.0, -1.2, 0.0), Vector4(140.0, 0.2, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			pos + Vector3(0.0, 0.25, 0.0), "zigzag", col, Color.WHITE, Vector3(6, 0.38, 0.9),
			Vector4(0.22, 0.34, 1.0, 2.0), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 0.2, 0.0, 0.0), F_ALPHA
		)


func status_loop(target: Node3D, status_id: String) -> Node3D:
	_warm_up()
	return fx.add_loop(target, status_id)


func stop_loop(handle: Node3D) -> void:
	fx.stop_loop(handle)


func debuff(pos: Vector3) -> void:
	if not _ensure_ready():
		return
	var col: Color = Color("#ff5822")
	var hot: Color = Color("#ffd266")
	for i in 4:
		var ang: float = float(i) * (TAU * 0.25) + 0.4
		var off: Vector3 = Vector3(cos(ang) * 0.44, 0.42, sin(ang) * 0.44)
		var m: MeshInstance3D = fx.spawn_mesh(
			"arrow", pos + off, pos + off - Vector3(0.0, 0.72, 0.0),
			Vector3.ONE * 0.44, Vector3.ONE * 0.38, col, hot,
			Vector3(0.54, 0.96, 0.0), Vector3.ZERO, SF_SOLID
		)
		if m != null:
			m.rotation_degrees = Vector3(-90.0, rad_to_deg(ang), 0.0)
	fx.spawn_mesh(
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
	fx.spawn_mesh(
		"pillar", feet, feet, Vector3(0.55, 0.75, 0.55), Vector3(1.12, 1.75, 1.12),
		gold, white_g, Vector3(0.72, 0.80, 0.0), Vector3(0.0, 4.0, 0.0), SF_VFADE
	)
	fx.spawn_mesh(
		"ring", feet + Vector3(0.0, 0.08, 0.0), feet + Vector3(0.0, 1.12, 0.0),
		Vector3(0.5, 1.0, 0.5), Vector3(1.25, 1.0, 1.25),
		gold, white_g, Vector3(0.65, 0.92, 0.0), Vector3(0.0, 6.0, 0.0), SF_SOLID
	)
	fx.emit_burst(
		pos, "star", gold, white_g, Vector3(24, 0.76, 0.65),
		Vector4(0.18, 0.32, 1.4, 3.0), Vector3.UP, Vector3(0.0, 0.8, 0.0),
		Vector4(60.0, 0.45, 0.0, 2.0), F_ALPHA
	)
	fx.flash_light(pos + Vector3(0.0, 0.3, 0.0), gold, 3.4, 0.42)


func ko_stars(pos: Vector3) -> void:
	if not _ensure_ready():
		return
	var gold: Color = Color("#ffd438")
	var pink: Color = Color("#ff72cc")
	fx.emit_burst(
		pos, "star", gold, Color("#fff7b8"), Vector3(18, 0.72, 0.88),
		Vector4(0.22, 0.36, 1.4, 2.8), Vector3.UP, Vector3(0.0, -2.4, 0.0),
		Vector4(145.0, 0.28, 0.0, 0.0), F_ALPHA
	)
	fx.emit_burst(
		pos, "circle", pink, gold, Vector3(12, 0.62, 0.8),
		Vector4(0.16, 0.26, 0.9, 1.9), Vector3.UP, Vector3(0.0, 0.8, 0.0),
		Vector4(160.0, 0.3, 0.0, 0.0), F_ADD
	)
	fx.spawn_mesh(
		"ring", pos, pos, Vector3(0.3, 1.0, 0.3), Vector3(1.18, 1.0, 1.18),
		gold, pink, Vector3(0.42, 0.85, 0.0), Vector3(0.0, 3.5, 0.0), SF_SOLID
	)


func landing_dust(pos: Vector3) -> void:
	if not _ensure_ready():
		return
	var dust_c: Color = Color("#e8dcc2")
	fx.emit_burst(
		pos + Vector3(0.0, 0.08, 0.0), "smoke", dust_c, Color("#fff8e8"),
		Vector3(12, 0.46, 0.92), Vector4(0.24, 0.38, 1.2, 2.2),
		Vector3.UP, Vector3(0.0, -1.0, 0.0), Vector4(88.0, 0.32, 0.0, 0.0), F_ALPHA
	)
	fx.spawn_mesh(
		"ring", pos + Vector3(0.0, 0.04, 0.0), pos + Vector3(0.0, 0.06, 0.0),
		Vector3(0.35, 1.0, 0.35), Vector3(1.05, 1.0, 1.05),
		dust_c, Color.WHITE, Vector3(0.32, 0.82, 0.0), Vector3.ZERO, SF_SOLID
	)


func mega_aura(pos: Vector3, col: Color) -> void:
	if not _ensure_ready():
		return
	var bright: Color = col.lerp(Color.WHITE, 0.48)
	var feet: Vector3 = pos - Vector3(0.0, 0.38, 0.0)
	fx.spawn_mesh(
		"pillar", feet, feet, Vector3(0.6, 0.72, 0.6), Vector3(1.22, 1.82, 1.22),
		col, bright, Vector3(0.72, 0.85, 0.0), Vector3(0.0, 5.5, 0.0), SF_VFADE
	)
	fx.spawn_mesh(
		"ring", feet + Vector3(0.0, 0.06, 0.0), feet + Vector3(0.0, 0.14, 0.0),
		Vector3(0.35, 1.0, 0.35), Vector3(1.65, 1.0, 1.65),
		col, bright, Vector3(0.56, 0.92, 0.0), Vector3(0.0, 6.0, 0.0), SF_SOLID
	)
	fx.spawn_mesh(
		"ring", feet + Vector3(0.0, 0.15, 0.0), feet + Vector3(0.0, 1.10, 0.0),
		Vector3(0.88, 1.0, 0.88), Vector3(0.62, 1.0, 0.62),
		bright, Color.WHITE, Vector3(0.64, 0.88, 0.0), Vector3(0.0, -5.0, 0.0), SF_SOLID
	)
	fx.emit_burst(
		pos, "star", col, bright, Vector3(24, 0.68, 0.85),
		Vector4(0.20, 0.34, 1.8, 3.6), Vector3.UP, Vector3(0.0, 1.2, 0.0),
		Vector4(75.0, 0.4, 0.0, 2.4), F_ALPHA
	)
	fx.flash_light(pos + Vector3(0.0, 0.2, 0.0), bright, 3.8, 0.42)


func confetti(pos: Vector3) -> void:
	if not _ensure_ready():
		return
	var palette: Array[Color] = [
		Color("#ff5fc8"), Color("#ffe047"), Color("#38e8ff"), Color("#5cff85"),
	]
	for c: Color in palette:
		fx.emit_burst(
			pos + Vector3(0.0, 0.75, 0.0), "shard", c, c.lerp(Color.WHITE, 0.25),
			Vector3(12, 1.15, 0.72), Vector4(0.13, 0.21, 2.2, 4.0),
			Vector3.UP, Vector3(0.0, -3.4, 0.0), Vector4(82.0, 0.35, 0.0, 0.8), F_ALPHA
		)


## Ultimate effect phase ("charge" | "release" | "hit" | "finale") of GameData.ULTS id.
func ult_effect(ult_id: String, phase: String, caster: Node3D, target: Node3D, dur: float) -> void:
	if not _ensure_ready():
		return
	VfxUlts.play(fx, ult_id, phase, caster, target, maxf(0.18, dur))


## Premium Supreme Legend power aura (entrances, cinematics, power-ups).
func legend_aura(caster: Node3D, col: Color, dur: float) -> void:
	if not _ensure_ready() or not is_instance_valid(caster):
		return
	VfxUlts.play_aura(fx, caster, col, maxf(0.25, dur))


func active_count() -> int:
	return fx.active_count()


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
	fx.warm_up(self)


func _on_settings_changed(key: String) -> void:
	if key == "quality":
		fx.refresh_quality()
