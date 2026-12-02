class_name VfxSkills
extends RefCounted
## Signature 3D skill effects (all 13 GameData.SKILLS) and element impact presets for BattleVFX3D.

const F_ALPHA: int = VfxAssets.F_ALPHA
const F_ADD: int = VfxAssets.F_ADD
const F_ALIGN: int = VfxAssets.F_ALIGN
const F_ADD_ALIGN: int = VfxAssets.F_ADD_ALIGN

const SF_NONE: int = VfxAssets.SF_NONE
const SF_SOLID: int = VfxAssets.SF_SOLID
const SF_VFADE: int = VfxAssets.SF_VFADE
const SF_FOAM: int = VfxAssets.SF_FOAM
const MF_BEAM: int = VfxAssets.MF_BEAM
const MF_WIPE: int = VfxAssets.MF_WIPE


static func play(
	vfx: BattleVFX3D, skill_id: String, col: Color,
	from_pos: Vector3, to_pos: Vector3, tr: float
) -> void:
	match skill_id:
		"hoof":
			_fx_hoof(vfx, to_pos, col)
		"dash":
			_fx_dash(vfx, from_pos, to_pos, tr, col)
		"snack":
			vfx.heal(to_pos)
		"fire_hit":
			_fx_fire_scooter(vfx, from_pos, to_pos, tr, col)
		"water_hit":
			_fx_water_wave(vfx, from_pos, to_pos, tr, col)
		"leaf_hit":
			_fx_clover_vortex(vfx, from_pos, to_pos, tr, col)
		"bolt_hit":
			_fx_antenna_bolt(vfx, from_pos, to_pos, tr, col)
		"ice_hit":
			_fx_yeti_blizzard(vfx, from_pos, to_pos, tr, col)
		"wind_hit":
			_fx_wind_arrow(vfx, from_pos, to_pos, tr, col)
		"earth_hit":
			_fx_cave_rockfall(vfx, to_pos, tr, col)
		"light_hit":
			_fx_flashlight_beam(vfx, from_pos, to_pos, tr, col)
		"shadow_hit":
			_fx_shadow_whisper(vfx, from_pos, to_pos, tr, col)
		"star_hit":
			_fx_supernova(vfx, from_pos, to_pos, tr, col)
		_:
			_fx_default_proj(vfx, from_pos, to_pos, tr, col)


static func play_impact(
	vfx: BattleVFX3D, pos: Vector3, element: int, st: int,
	col: Color, bright: Color, sc: float
) -> void:
	var cnt: int = 10 + st * 8
	match element:
		0:  # fire: sparks up + flame puffs
			vfx.fx.emit_burst(
				pos, "spark", col, Color("#ffe066"), Vector3(cnt, 0.52, 0.9),
				Vector4(0.18 * sc, 0.32 * sc, 1.8, 3.8), Vector3.UP, Vector3(0.0, 3.0, 0.0),
				Vector4(80.0, 0.22, 0.0, 0.0), F_ALPHA | F_ALIGN
			)
			vfx.fx.emit_burst(
				pos, "smoke", Color("#ff4618"), Color("#ffd24a"), Vector3(6 + st * 3, 0.5, 0.85),
				Vector4(0.24 * sc, 0.38 * sc, 0.8, 1.8), Vector3.UP, Vector3(0.0, 1.8, 0.0),
				Vector4(110.0, 0.25, 0.0, 0.0), F_ALPHA
			)
		1:  # water: drops with gravity
			vfx.fx.emit_burst(
				pos, "circle", col, Color("#dff8ff"), Vector3(cnt + 4, 0.56, 0.92),
				Vector4(0.15 * sc, 0.28 * sc, 2.2, 4.2), Vector3.UP, Vector3(0.0, -7.2, 0.0),
				Vector4(88.0, 0.2, 0.0, 0.0), F_ALPHA
			)
		2:  # leaf: flora leaves on spiral
			vfx.fx.emit_burst(
				pos, "leaf", col, Color("#9dffb0"), Vector3(cnt + 2, 0.66, 0.88),
				Vector4(0.22 * sc, 0.34 * sc, 1.2, 2.4), Vector3.UP, Vector3(0.0, 0.6, 0.0),
				Vector4(115.0, 0.3, -1.0, 4.8), F_ALPHA
			)
		3:  # bolt: electric zigzags
			vfx.fx.emit_burst(
				pos, "zigzag", col, Color("#fff7b8"), Vector3(8 + st * 5, 0.38, 0.95),
				Vector4(0.22 * sc, 0.36 * sc, 1.8, 3.6), Vector3.UP, Vector3.ZERO,
				Vector4(180.0, 0.18, 0.0, 0.0), F_ALPHA
			)
			vfx.fx.emit_burst(
				pos, "spark", col, Color("#fff7b8"), Vector3(cnt, 0.34, 0.95),
				Vector4(0.16 * sc, 0.26 * sc, 2.6, 5.0), Vector3.UP, Vector3.ZERO,
				Vector4(180.0, 0.12, 0.0, 0.0), F_ADD_ALIGN
			)
		4:  # ice: shards + frost mist
			vfx.fx.emit_burst(
				pos, "shard", col, Color("#e8fbff"), Vector3(cnt, 0.56, 0.92),
				Vector4(0.20 * sc, 0.34 * sc, 1.8, 3.6), Vector3.UP, Vector3(0.0, -3.5, 0.0),
				Vector4(150.0, 0.2, 0.0, 0.0), F_ALPHA
			)
			vfx.fx.emit_burst(
				pos, "smoke", Color("#9eeeff"), Color.WHITE, Vector3(6 + st * 2, 0.52, 0.85),
				Vector4(0.26 * sc, 0.40 * sc, 0.5, 1.2), Vector3.UP, Vector3(0.0, -0.4, 0.0),
				Vector4(160.0, 0.24, 0.0, 0.0), F_ALPHA
			)
		5:  # wind: crossed arcs + fast streaks
			for i in 2:
				var a: MeshInstance3D = vfx.fx.spawn_mesh(
					"arc", pos, pos, Vector3(0.42, 1.0, 0.42) * sc, Vector3(1.05, 1.0, 1.05) * sc,
					Color("#14b89a"), Color("#c8fff3"), Vector3(0.34, 0.88, 0.0),
					Vector3(0.0, 9.0 - float(i) * 18.0, 0.0), SF_SOLID
				)
				if a != null:
					a.rotation = Vector3(0.55 if i == 0 else -0.55, float(i) * 1.4, 0.35)
			vfx.fx.emit_burst(
				pos, "spark", col, bright, Vector3(cnt, 0.38, 0.92),
				Vector4(0.18 * sc, 0.30 * sc, 2.5, 4.8), Vector3.UP, Vector3.ZERO,
				Vector4(160.0, 0.2, 0.0, 2.2), F_ALPHA | F_ALIGN
			)
		6:  # earth: pebbles + dust
			vfx.fx.emit_burst(
				pos, "shard", col, Color("#f0cfa0"), Vector3(cnt, 0.58, 0.94),
				Vector4(0.18 * sc, 0.30 * sc, 2.2, 4.2), Vector3.UP, Vector3(0.0, -9.0, 0.0),
				Vector4(86.0, 0.22, 0.0, 0.0), F_ALPHA
			)
			vfx.fx.emit_burst(
				pos, "smoke", Color("#c9b08a"), Color("#efe3cc"), Vector3(8 + st * 3, 0.52, 0.9),
				Vector4(0.28 * sc, 0.44 * sc, 1.0, 2.2), Vector3.UP, Vector3(0.0, -1.2, 0.0),
				Vector4(110.0, 0.25, 0.0, 0.0), F_ALPHA
			)
		7:  # light: golden rays + stars
			for i in 3:
				var ray: MeshInstance3D = vfx.fx.spawn_mesh(
					"shard", pos, pos, Vector3(0.32 * sc, 0.32 * sc, 0.5 * sc),
					Vector3(0.22 * sc, 0.22 * sc, 1.55 * sc),
					Color("#ffc830"), Color("#fff7c2"), Vector3(0.34, 0.92, 0.0),
					Vector3.ZERO, SF_SOLID
				)
				if ray != null:
					ray.rotation = Vector3(float(i) * 0.9 - 0.8, float(i) * 2.1, 0.4)
			vfx.fx.emit_burst(
				pos, "star", Color("#ffc830"), Color("#fff7c2"), Vector3(cnt + 2, 0.54, 0.9),
				Vector4(0.20 * sc, 0.34 * sc, 1.6, 3.4), Vector3.UP, Vector3.ZERO,
				Vector4(180.0, 0.2, 0.0, 0.0), F_ALPHA
			)
		8:  # shadow: dark purple smoke + violet sparks
			vfx.fx.emit_burst(
				pos, "smoke", Color("#2a104f"), Color("#bf6cff"), Vector3(cnt, 0.62, 0.88),
				Vector4(0.32 * sc, 0.50 * sc, 1.0, 2.2), Vector3.UP, Vector3(0.0, 1.0, 0.0),
				Vector4(150.0, 0.28, 0.0, 2.0), F_ALPHA
			)
			vfx.fx.emit_burst(
				pos, "star", col, Color("#ff9cf5"), Vector3(8 + st * 4, 0.48, 0.9),
				Vector4(0.15 * sc, 0.26 * sc, 1.4, 2.8), Vector3.UP, Vector3.ZERO,
				Vector4(180.0, 0.2, 0.0, 0.0), F_ALPHA
			)
		9:  # star: cosmos stars
			vfx.fx.emit_burst(
				pos, "star", col, Color("#ffe047"), Vector3(cnt + 4, 0.62, 0.92),
				Vector4(0.22 * sc, 0.38 * sc, 1.8, 3.8), Vector3.UP, Vector3(0.0, -0.6, 0.0),
				Vector4(180.0, 0.22, 0.0, 0.0), F_ALPHA
			)
		_:  # neutral (-1)
			vfx.fx.emit_burst(
				pos, "spark", col, Color("#fff5c0"), Vector3(cnt, 0.42, 0.92),
				Vector4(0.18 * sc, 0.30 * sc, 2.2, 4.4), Vector3.UP, Vector3(0.0, -2.2, 0.0),
				Vector4(170.0, 0.16, 0.0, 0.0), F_ALPHA | F_ALIGN
			)
			vfx.fx.emit_burst(
				pos, "star", col, Color("#fff8d6"), Vector3(6 + st * 4, 0.46, 0.9),
				Vector4(0.18 * sc, 0.30 * sc, 1.2, 2.5), Vector3.UP, Vector3.ZERO,
				Vector4(160.0, 0.2, 0.0, 0.0), F_ALPHA
			)


# --- Signature skill choreography -----------------------------------------------------------------

static func _fx_hoof(vfx: BattleVFX3D, to_pos: Vector3, col: Color) -> void:
	var feet: Vector3 = Vector3(to_pos.x, maxf(0.15, to_pos.y - 0.36), to_pos.z)
	var amber: Color = Color("#ff9e2c")
	vfx.fx.spawn_mesh(
		"ring", feet, feet + Vector3(0.0, 0.05, 0.0),
		Vector3(0.32, 1.0, 0.32), Vector3(1.62, 1.0, 1.62),
		amber, Color("#fff0a8"), Vector3(0.38, 0.95, 0.0), Vector3(0.0, 3.0, 0.0), SF_SOLID
	)
	vfx.fx.spawn_mesh(
		"ring", feet + Vector3(0.0, 0.06, 0.0), feet + Vector3(0.0, 0.56, 0.0),
		Vector3(0.24, 1.0, 0.24), Vector3(1.08, 1.0, 1.08),
		col, Color.WHITE, Vector3(0.30, 0.88, 0.0), Vector3(0.0, -4.0, 0.0), SF_SOLID
	)
	vfx.fx.emit_burst(
		feet + Vector3(0.0, 0.08, 0.0), "smoke", Color("#ebddc2"), Color.WHITE,
		Vector3(14, 0.44, 0.92), Vector4(0.22, 0.38, 1.5, 2.8),
		Vector3.UP, Vector3(0.0, -1.6, 0.0), Vector4(86.0, 0.26, 0.0, 0.0), F_ALPHA
	)
	vfx.fx.emit_burst(
		to_pos, "spark", amber, Color("#fff3a0"), Vector3(14, 0.34, 0.95),
		Vector4(0.18, 0.30, 2.2, 4.0), Vector3.UP, Vector3(0.0, -2.0, 0.0),
		Vector4(150.0, 0.14, 0.0, 0.0), F_ALPHA | F_ALIGN
	)


static func _fx_dash(
	vfx: BattleVFX3D, from_pos: Vector3, to_pos: Vector3, tr: float, col: Color
) -> void:
	var dir: Vector3 = to_pos - from_pos
	var dist: float = maxf(0.35, dir.length())
	var side: Vector3 = dir.normalized().cross(Vector3.UP).normalized()
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	for i in 5:
		var fi: float = float(i) - 2.0
		var off: Vector3 = side * (fi * 0.20) + Vector3(0.0, (absf(fi) - 1.0) * 0.14, 0.0)
		var b: MeshInstance3D = vfx.fx.spawn_mesh(
			"beam", from_pos + off, from_pos + off,
			Vector3(0.10, 0.10, dist * 0.95), Vector3(0.04, 0.04, dist * 1.12),
			col, Color("#fff6cc"), Vector3(tr * 1.05, 1.55, 1.0), Vector3.ZERO, MF_BEAM | MF_WIPE
		)
		if b != null:
			VfxAssets.orient_along(b, from_pos + off, to_pos + off)
	vfx.fx.emit_burst(
		from_pos.lerp(to_pos, 0.42), "spark", col, Color("#fff8d6"), Vector3(18, tr * 1.1, 0.8),
		Vector4(0.18, 0.32, 3.2, 5.5), dir.normalized(), Vector3.ZERO,
		Vector4(24.0, 0.35, 0.0, 0.0), F_ALPHA | F_ALIGN
	)


static func _fx_fire_scooter(
	vfx: BattleVFX3D, from_pos: Vector3, to_pos: Vector3, tr: float, col: Color
) -> void:
	var g_from: Vector3 = Vector3(from_pos.x, maxf(0.18, from_pos.y - 0.32), from_pos.z)
	var g_to: Vector3 = Vector3(to_pos.x, maxf(0.18, to_pos.y - 0.32), to_pos.z)
	var dist: float = maxf(0.4, g_from.distance_to(g_to))
	var red_f: Color = Color("#ff3a14")
	var gold_f: Color = Color("#ffcf33")
	var track: MeshInstance3D = vfx.fx.spawn_mesh(
		"beam", g_from, g_from, Vector3(0.36, 0.12, dist), Vector3(0.48, 0.08, dist),
		red_f, gold_f, Vector3(tr * 1.35, 0.92, 0.0), Vector3.ZERO, SF_SOLID
	)
	if track != null:
		VfxAssets.orient_along(track, g_from, g_to)
	for i in 4:
		var frac: float = float(i + 1) / 4.0
		var pt: Vector3 = g_from.lerp(g_to, frac)
		vfx.fx.schedule(tr * frac * 0.68, func() -> void:
			vfx.fx.emit_burst(
				pt + Vector3(0.0, 0.14, 0.0), "smoke", red_f, gold_f,
				Vector3(8, 0.44, 0.88), Vector4(0.24, 0.42, 1.4, 2.8),
				Vector3.UP, Vector3(0.0, 2.2, 0.0), Vector4(36.0, 0.18, 0.0, 0.0), F_ALPHA
			)
			vfx.fx.emit_burst(
				pt + Vector3(0.0, 0.18, 0.0), "spark", col, gold_f,
				Vector3(8, 0.38, 0.88), Vector4(0.18, 0.30, 2.0, 3.8),
				Vector3.UP, Vector3(0.0, 2.6, 0.0), Vector4(48.0, 0.16, 0.0, 0.0), F_ADD_ALIGN
			)
		)
	vfx.fx.schedule(tr * 0.82, func() -> void:
		vfx.fx.spawn_mesh(
			"ring", g_to, g_to + Vector3(0.0, 0.35, 0.0),
			Vector3(0.35, 1.0, 0.35), Vector3(1.45, 1.0, 1.45),
			red_f, gold_f, Vector3(0.38, 0.94, 0.0), Vector3(0.0, 5.0, 0.0), SF_SOLID
		)
		vfx.fx.spawn_mesh(
			"light", to_pos, to_pos, Vector3.ONE, Vector3.ONE, col, col, Vector3(0.26, 3.4, 0.0)
		)
	)


static func _fx_water_wave(
	vfx: BattleVFX3D, from_pos: Vector3, to_pos: Vector3, tr: float, col: Color
) -> void:
	var g_from: Vector3 = Vector3(from_pos.x, maxf(0.14, from_pos.y - 0.36), from_pos.z)
	var g_to: Vector3 = Vector3(to_pos.x, maxf(0.14, to_pos.y - 0.36), to_pos.z)
	var ocean: Color = Color("#1876ff")
	var wave: MeshInstance3D = vfx.fx.spawn_mesh(
		"wave", g_from, g_to, Vector3(0.76, 0.65, 0.76), Vector3(1.38, 1.38, 1.22),
		ocean, Color("#8ceeff"), Vector3(tr * 1.05, 0.96, 0.0),
		Vector3.ZERO, SF_SOLID | SF_FOAM
	)
	if wave != null:
		VfxAssets.orient_along(wave, g_from, g_to)
	vfx.fx.emit_burst(
		g_from.lerp(g_to, 0.5) + Vector3(0.0, 0.34, 0.0), "circle", col, Color("#dff8ff"),
		Vector3(16, tr * 1.1, 0.55), Vector4(0.16, 0.28, 1.6, 3.0),
		(g_to - g_from).normalized() + Vector3(0.0, 0.45, 0.0), Vector3(0.0, -5.5, 0.0),
		Vector4(45.0, 0.35, 0.0, 0.0), F_ALPHA
	)
	vfx.fx.schedule(tr * 0.92, func() -> void:
		vfx.fx.spawn_mesh(
			"ring", g_to + Vector3(0.0, 0.08, 0.0), g_to + Vector3(0.0, 0.55, 0.0),
			Vector3(0.45, 1.0, 0.45), Vector3(1.45, 1.0, 1.45),
			ocean, Color("#e8fbff"), Vector3(0.38, 0.90, 0.0), Vector3(0.0, 4.0, 0.0), SF_SOLID
		)
		vfx.fx.emit_burst(
			to_pos, "circle", col, Color.WHITE, Vector3(20, 0.56, 0.92),
			Vector4(0.16, 0.30, 2.4, 4.4), Vector3.UP, Vector3(0.0, -7.2, 0.0),
			Vector4(68.0, 0.25, 0.0, 0.0), F_ALPHA
		)
	)


static func _fx_clover_vortex(
	vfx: BattleVFX3D, from_pos: Vector3, to_pos: Vector3, tr: float, col: Color
) -> void:
	var feet: Vector3 = Vector3(to_pos.x, maxf(0.16, to_pos.y - 0.36), to_pos.z)
	var emerald: Color = Color("#1fa84a")
	var lime: Color = Color("#8dff85")
	var flight: float = maxf(0.14, tr * 0.68)
	vfx.fx.spawn_mesh(
		"sphere", from_pos, to_pos, Vector3.ONE * 0.30, Vector3.ONE * 0.44,
		emerald, lime, Vector3(flight, 0.96, 0.24), Vector3(3.0, 9.0, 2.0), SF_SOLID
	)
	vfx.fx.emit_burst(
		from_pos.lerp(to_pos, 0.45), "leaf", col, lime, Vector3(14, flight * 1.1, 0.55),
		Vector4(0.20, 0.32, 1.8, 3.4), (to_pos - from_pos).normalized(), Vector3(0.0, 0.4, 0.0),
		Vector4(36.0, 0.28, 0.0, 4.2), F_ALPHA
	)
	vfx.fx.schedule(flight * 0.72, func() -> void:
		for i in 2:
			var y0: float = 0.14 + float(i) * 0.36
			var a: MeshInstance3D = vfx.fx.spawn_mesh(
				"arc", feet + Vector3(0.0, y0, 0.0), feet + Vector3(0.0, y0 + 0.62, 0.0),
				Vector3(0.70, 1.0, 0.70), Vector3(1.12, 1.0, 1.12),
				emerald, lime, Vector3(tr * 1.25, 0.92, 0.0),
				Vector3(0.0, 11.5 - float(i) * 2.5, 0.0), SF_SOLID
			)
			if a != null:
				a.rotation.x = 0.26 if i == 0 else -0.26
		vfx.fx.emit_burst(
			to_pos, "leaf", col, lime, Vector3(24, tr * 1.35, 0.48),
			Vector4(0.24, 0.36, 0.8, 1.8), Vector3.UP, Vector3(0.0, 1.2, 0.0),
			Vector4(95.0, 0.52, -1.8, 5.5), F_ALPHA
		)
		vfx.fx.emit_burst(
			to_pos, "star", lime, Color("#fff8b8"), Vector3(12, tr * 1.15, 0.55),
			Vector4(0.14, 0.24, 0.9, 2.0), Vector3.UP, Vector3(0.0, 1.4, 0.0),
			Vector4(110.0, 0.4, 0.0, 3.0), F_ADD
		)
	)


static func _fx_antenna_bolt(
	vfx: BattleVFX3D, from_pos: Vector3, to_pos: Vector3, tr: float, col: Color
) -> void:
	var ant_pos: Vector3 = from_pos + Vector3(0.0, 0.76, 0.0)
	var dist: float = maxf(0.4, ant_pos.distance_to(to_pos))
	var main_b: MeshInstance3D = vfx.fx.spawn_mesh(
		"bolt", ant_pos, ant_pos, Vector3(1.0, 1.0, dist), Vector3(0.55, 0.55, dist),
		col, Color("#fff9c8"), Vector3(maxf(0.26, tr * 1.05), 0.98, 0.0),
		Vector3(0.0, 0.0, 12.0), SF_SOLID
	)
	if main_b != null:
		VfxAssets.orient_along(main_b, ant_pos, to_pos)
	var fork_b: MeshInstance3D = vfx.fx.spawn_mesh(
		"bolt", ant_pos, ant_pos, Vector3(0.72, 0.72, dist), Vector3(0.32, 0.32, dist),
		col, Color("#fff6b0"), Vector3(maxf(0.22, tr * 0.9), 1.65, 0.0),
		Vector3(0.0, 0.0, -16.0), MF_BEAM
	)
	if fork_b != null:
		VfxAssets.orient_along(fork_b, ant_pos, to_pos + Vector3(0.0, 0.12, 0.0))
		fork_b.rotate_object_local(Vector3.FORWARD, 1.25)
	vfx.fx.emit_burst(
		to_pos, "zigzag", col, Color("#fff8c4"), Vector3(14, 0.42, 0.92),
		Vector4(0.24, 0.38, 1.6, 3.4), Vector3.UP, Vector3.ZERO,
		Vector4(180.0, 0.22, 0.0, 0.0), F_ALPHA
	)
	vfx.fx.emit_burst(
		ant_pos, "star", col, Color("#fff8c4"), Vector3(10, 0.30, 0.95),
		Vector4(0.16, 0.28, 1.0, 2.2), Vector3.UP, Vector3.ZERO,
		Vector4(180.0, 0.15, 0.0, 0.0), F_ALPHA
	)
	var lcol: Color = col.lerp(Color.WHITE, 0.4)
	vfx.fx.spawn_mesh(
		"light", to_pos, to_pos, Vector3.ONE, Vector3.ONE, lcol, lcol, Vector3(0.24, 3.6, 0.0)
	)


static func _fx_yeti_blizzard(
	vfx: BattleVFX3D, from_pos: Vector3, to_pos: Vector3, tr: float, col: Color
) -> void:
	var ice_w: Color = Color("#e6fbff")
	var dir: Vector3 = to_pos - from_pos
	var side: Vector3 = dir.normalized().cross(Vector3.UP).normalized()
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	for i in 5:
		var fi: float = float(i) - 2.0
		var sp: Vector3 = from_pos + side * (fi * 0.28) + Vector3(0.0, 0.28 + absf(fi) * 0.14, 0.0)
		var ep: Vector3 = to_pos + side * (fi * 0.18) + Vector3(0.0, fi * 0.06, 0.0)
		vfx.fx.schedule(float(i) * (tr * 0.09), func() -> void:
			var sh: MeshInstance3D = vfx.fx.spawn_mesh(
				"shard", sp, ep, Vector3.ONE * 0.72, Vector3.ONE * 0.92,
				col, ice_w, Vector3(tr * 0.78, 0.96, 0.15), Vector3(0.0, 0.0, 8.0), SF_SOLID
			)
			if sh != null:
				VfxAssets.orient_along(sh, sp, ep)
		)
	vfx.fx.emit_burst(
		from_pos.lerp(to_pos, 0.45), "smoke", col, ice_w, Vector3(16, tr * 1.35, 0.45),
		Vector4(0.30, 0.48, 2.2, 4.2), dir.normalized(), Vector3(0.0, -0.5, 0.0),
		Vector4(32.0, 0.55, 0.0, 0.0), F_ALPHA
	)
	vfx.fx.emit_burst(
		to_pos, "shard", col, ice_w, Vector3(16, 0.56, 0.72),
		Vector4(0.18, 0.30, 1.4, 2.8), Vector3.UP, Vector3(0.0, -1.8, 0.0),
		Vector4(145.0, 0.35, 0.0, 0.0), F_ALPHA
	)


static func _fx_wind_arrow(
	vfx: BattleVFX3D, from_pos: Vector3, to_pos: Vector3, tr: float, col: Color
) -> void:
	var jade: Color = Color("#12b89a")
	var mint: Color = Color("#c8fff3")
	var arrow: MeshInstance3D = vfx.fx.spawn_mesh(
		"arrow", from_pos, to_pos, Vector3(0.75, 0.75, 1.10), Vector3(0.95, 0.95, 1.28),
		jade, mint, Vector3(tr * 0.96, 0.98, 0.0), Vector3(0.0, 0.0, 8.0), SF_SOLID
	)
	if arrow != null:
		VfxAssets.orient_along(arrow, from_pos, to_pos)
	for i in 3:
		var pt: Vector3 = from_pos.lerp(to_pos, 0.25 + float(i) * 0.28)
		var arc: MeshInstance3D = vfx.fx.spawn_mesh(
			"arc", pt, pt + (to_pos - from_pos).normalized() * 0.28,
			Vector3(0.45, 1.0, 0.45), Vector3(0.82, 1.0, 0.82),
			jade, mint, Vector3(tr * 1.1, 0.86, 0.0), Vector3(0.0, 10.0, 4.0), SF_SOLID
		)
		if arc != null:
			arc.rotation.x = 0.45 * float(i - 1)
	vfx.fx.emit_burst(
		from_pos.lerp(to_pos, 0.5), "spark", col, mint, Vector3(16, tr * 1.1, 0.72),
		Vector4(0.18, 0.30, 3.0, 5.2), (to_pos - from_pos).normalized(), Vector3.ZERO,
		Vector4(28.0, 0.3, 0.0, 0.0), F_ALPHA | F_ALIGN
	)


static func _fx_cave_rockfall(vfx: BattleVFX3D, to_pos: Vector3, tr: float, col: Color) -> void:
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
		vfx.fx.schedule(float(i) * (tr * 0.12), func() -> void:
			vfx.fx.spawn_mesh(
				"rock", sp, ep, Vector3.ONE * sc, Vector3.ONE * sc,
				col, rim, Vector3(tr * 0.68, 1.0, 0.0), Vector3(4.5, 6.0, 3.5), SF_SOLID
			)
		)
	vfx.fx.schedule(tr * 0.72, func() -> void:
		vfx.fx.emit_burst(
			feet + Vector3(0.0, 0.12, 0.0), "smoke", Color("#d8c29d"), Color("#f7ecd6"),
			Vector3(16, 0.56, 0.92), Vector4(0.30, 0.50, 1.6, 3.0),
			Vector3.UP, Vector3(0.0, -1.5, 0.0), Vector4(84.0, 0.35, 0.0, 0.0), F_ALPHA
		)
		vfx.fx.emit_burst(
			to_pos, "shard", col, rim, Vector3(14, 0.58, 0.92),
			Vector4(0.16, 0.26, 2.2, 4.0), Vector3.UP, Vector3(0.0, -8.5, 0.0),
			Vector4(95.0, 0.25, 0.0, 0.0), F_ALPHA
		)
	)


static func _fx_flashlight_beam(
	vfx: BattleVFX3D, from_pos: Vector3, to_pos: Vector3, tr: float, col: Color
) -> void:
	var dist: float = maxf(0.4, from_pos.distance_to(to_pos))
	var gold: Color = Color("#ffc830")
	var cream: Color = Color("#fff7c2")
	var cone: MeshInstance3D = vfx.fx.spawn_mesh(
		"cone", from_pos, from_pos, Vector3(0.75, 0.75, dist), Vector3(1.12, 1.12, dist),
		gold, cream, Vector3(maxf(0.36, tr * 1.2), 0.78, 0.0), Vector3.ZERO, SF_SOLID | SF_VFADE
	)
	if cone != null:
		VfxAssets.orient_along(cone, from_pos, to_pos)
	var core: MeshInstance3D = vfx.fx.spawn_mesh(
		"beam", from_pos, from_pos, Vector3(0.16, 0.16, dist), Vector3(0.24, 0.24, dist),
		gold, Color.WHITE, Vector3(maxf(0.34, tr * 1.15), 1.65, 1.0), Vector3.ZERO, MF_BEAM | MF_WIPE
	)
	if core != null:
		VfxAssets.orient_along(core, from_pos, to_pos)
	for i in 3:
		var pt: Vector3 = from_pos.lerp(to_pos, 0.25 + float(i) * 0.30)
		var r: MeshInstance3D = vfx.fx.spawn_mesh(
			"ring", pt, pt, Vector3(0.24, 1.0, 0.24), Vector3(0.62, 1.0, 0.62),
			gold, cream, Vector3(tr * 0.95, 0.85, 0.0), Vector3(0.0, 0.0, 4.0), SF_SOLID
		)
		if r != null:
			VfxAssets.orient_along(r, from_pos, to_pos)
			r.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	vfx.fx.emit_burst(
		to_pos, "star", gold, cream, Vector3(16, 0.48, 0.85),
		Vector4(0.18, 0.32, 1.5, 3.0), Vector3.UP, Vector3.ZERO,
		Vector4(160.0, 0.25, 0.0, 0.0), F_ALPHA
	)
	vfx.fx.spawn_mesh(
		"light", to_pos, to_pos, Vector3.ONE, Vector3.ONE, col, col, Vector3(0.32, 3.4, 0.0)
	)


static func _fx_shadow_whisper(
	vfx: BattleVFX3D, from_pos: Vector3, to_pos: Vector3, tr: float, col: Color
) -> void:
	var feet: Vector3 = Vector3(to_pos.x, maxf(0.14, to_pos.y - 0.36), to_pos.z)
	var dark_p: Color = Color("#2d1154")
	var mag: Color = Color("#d878ff")
	var flight: float = maxf(0.14, tr * 0.68)
	vfx.fx.spawn_mesh(
		"sphere", from_pos, to_pos, Vector3.ONE * 0.34, Vector3.ONE * 0.50,
		dark_p, mag, Vector3(flight, 0.96, 0.16), Vector3(4.0, -7.0, 3.0), SF_SOLID
	)
	vfx.fx.emit_burst(
		from_pos.lerp(to_pos, 0.42), "smoke", dark_p, mag, Vector3(12, flight * 1.15, 0.55),
		Vector4(0.24, 0.40, 1.4, 2.8), (to_pos - from_pos).normalized(), Vector3(0.0, 0.5, 0.0),
		Vector4(32.0, 0.26, 0.0, 1.8), F_ALPHA
	)
	vfx.fx.schedule(flight * 0.72, func() -> void:
		vfx.fx.spawn_mesh(
			"ring", feet + Vector3(0.0, 0.04, 0.0), feet + Vector3(0.0, 0.06, 0.0),
			Vector3(0.35, 1.0, 0.35), Vector3(1.32, 1.0, 1.32),
			col, mag, Vector3(tr * 1.35, 0.90, 0.0), Vector3(0.0, -4.5, 0.0), SF_SOLID
		)
		for i in 5:
			var ang: float = float(i) * (TAU / 5.0) + 0.3
			var off: Vector3 = Vector3(cos(ang) * 0.42, 0.0, sin(ang) * 0.42)
			var td: MeshInstance3D = vfx.fx.spawn_mesh(
				"tendril", feet + off - Vector3(0.0, 0.45, 0.0), feet + off,
				Vector3(0.55, 0.25, 0.55), Vector3(0.88, 1.15, 0.88),
				dark_p, mag, Vector3(tr * 1.30, 0.96, 0.0), Vector3(0.0, 1.8, 0.0), SF_SOLID
			)
			if td != null:
				td.rotation.y = ang
		vfx.fx.emit_burst(
			feet + Vector3(0.0, 0.28, 0.0), "smoke", dark_p, mag, Vector3(16, tr * 1.40, 0.55),
			Vector4(0.34, 0.54, 0.8, 2.0), Vector3.UP, Vector3(0.0, 1.4, 0.0),
			Vector4(68.0, 0.45, 0.0, 2.2), F_ALPHA
		)
	)


static func _fx_supernova(
	vfx: BattleVFX3D, from_pos: Vector3, to_pos: Vector3, tr: float, col: Color
) -> void:
	var apex: Vector3 = to_pos + Vector3(0.0, 0.92, 0.0)
	var gold: Color = Color("#ffd43b")
	var cyan: Color = Color("#48e5ff")
	var launch_t: float = maxf(0.14, tr * 0.52)
	vfx.fx.spawn_mesh(
		"star3d", from_pos, apex, Vector3.ONE * 0.36, Vector3.ONE * 0.72,
		col, gold, Vector3(launch_t, 0.96, 0.22), Vector3(3.0, 9.0, 6.0), SF_SOLID
	)
	vfx.fx.emit_burst(
		from_pos.lerp(apex, 0.45), "star", cyan, gold, Vector3(14, launch_t * 1.15, 0.55),
		Vector4(0.16, 0.28, 1.8, 3.6), (apex - from_pos).normalized(), Vector3.ZERO,
		Vector4(28.0, 0.22, 0.0, 0.0), F_ALPHA
	)
	vfx.fx.schedule(launch_t * 0.78, func() -> void:
		vfx.fx.spawn_mesh(
			"sphere", apex, apex, Vector3.ONE * 0.18, Vector3.ONE * 0.78,
			col, gold, Vector3(tr * 0.58, 0.94, 0.0), Vector3(3.0, 6.0, 2.0), SF_SOLID
		)
		vfx.fx.spawn_mesh(
			"star3d", apex, apex, Vector3.ONE * 0.26, Vector3.ONE * 1.25,
			gold, Color("#fff5c2"), Vector3(tr * 0.58, 0.96, 0.0),
			Vector3(2.0, 8.0, 5.0), SF_SOLID
		)
		vfx.fx.emit_burst(
			apex, "star", cyan, col, Vector3(18, tr * 0.56, 0.4),
			Vector4(0.18, 0.30, 0.2, 0.5), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 0.85, -5.5, 2.5), F_ALPHA
		)
	)
	vfx.fx.schedule(tr * 0.88, func() -> void:
		vfx.fx.spawn_mesh(
			"sphere", to_pos + Vector3(0.0, 0.28, 0.0), to_pos + Vector3(0.0, 0.28, 0.0),
			Vector3.ONE * 0.35, Vector3.ONE * 1.95, col, gold,
			Vector3(0.46, 0.86, 0.0), Vector3(0.0, 4.0, 0.0)
		)
		vfx.fx.spawn_mesh(
			"ring", to_pos + Vector3(0.0, 0.2, 0.0), to_pos + Vector3(0.0, 0.2, 0.0),
			Vector3(0.35, 1.0, 0.35), Vector3(2.05, 1.0, 2.05),
			gold, col, Vector3(0.48, 0.94, 0.0), Vector3(0.0, 6.0, 0.0), SF_SOLID
		)
		vfx.fx.emit_burst(
			to_pos + Vector3(0.0, 0.3, 0.0), "star", col, gold, Vector3(26, 0.65, 0.94),
			Vector4(0.22, 0.40, 2.2, 4.8), Vector3.UP, Vector3(0.0, -1.2, 0.0),
			Vector4(180.0, 0.22, 0.0, 0.0), F_ALPHA
		)
		var lpos: Vector3 = to_pos + Vector3(0.0, 0.4, 0.0)
		vfx.fx.spawn_mesh(
			"light", lpos, lpos, Vector3.ONE, Vector3.ONE, gold, gold, Vector3(0.38, 4.2, 0.0)
		)
	)


static func _fx_default_proj(
	vfx: BattleVFX3D, from_pos: Vector3, to_pos: Vector3, tr: float, col: Color
) -> void:
	vfx.fx.spawn_mesh(
		"sphere", from_pos, to_pos, Vector3.ONE * 0.38, Vector3.ONE * 0.50,
		col, Color.WHITE, Vector3(tr, 0.96, 0.18), Vector3(4.0, 5.0, 0.0), SF_SOLID
	)
	vfx.fx.emit_burst(
		from_pos.lerp(to_pos, 0.45), "spark", col, Color.WHITE, Vector3(14, tr * 1.1, 0.6),
		Vector4(0.16, 0.28, 2.4, 4.4), (to_pos - from_pos).normalized(), Vector3.ZERO,
		Vector4(26.0, 0.2, 0.0, 0.0), F_ALPHA | F_ALIGN
	)
