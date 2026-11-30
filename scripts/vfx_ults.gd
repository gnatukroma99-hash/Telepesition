class_name VfxUlts
extends RefCounted
## Bespoke layered 3D ultimate effects for the 5 Supreme Legends + legend_aura.

const F_ALPHA: int = VfxAssets.F_ALPHA
const F_ADD: int = VfxAssets.F_ADD
const F_ALIGN: int = VfxAssets.F_ALIGN
const F_ADD_ALIGN: int = VfxAssets.F_ADD_ALIGN

const SF_SOLID: int = VfxAssets.SF_SOLID
const SF_VFADE: int = VfxAssets.SF_VFADE
const MF_BEAM: int = VfxAssets.MF_BEAM
const MF_WIPE: int = VfxAssets.MF_WIPE

static var _hit_counts: Dictionary = {}


static func play(
	fx: BattleVFX3D.FxPool, ult_id: String, phase: String,
	caster: Node3D, target: Node3D, dur: float
) -> void:
	if phase == "charge" or phase == "release":
		_hit_counts[ult_id] = 0
	var hit_idx: int = int(_hit_counts.get(ult_id, 0))
	if phase == "hit":
		_hit_counts[ult_id] = hit_idx + 1
	var ctx: Dictionary = _build_ctx(caster, target)
	match ult_id:
		"u_eclipse":
			_ult_eclipse(fx, phase, ctx, dur)
		"u_carnival":
			_ult_carnival(fx, phase, ctx, dur, hit_idx)
		"u_supernova":
			_ult_supernova(fx, phase, ctx, dur)
		"u_army":
			_ult_army(fx, phase, ctx, dur, hit_idx)
		"u_chrono":
			_ult_chrono(fx, phase, ctx, dur)
		_:
			_ult_eclipse(fx, phase, ctx, dur)


static func play_aura(fx: BattleVFX3D.FxPool, caster: Node3D, col: Color, dur: float) -> void:
	if not is_instance_valid(caster):
		return
	var feet: Vector3 = _anchor(caster, "root", Vector3.ZERO)
	var body: Vector3 = _anchor(caster, "screen", Vector3(0.0, 0.62, 0.0))
	var bright: Color = col.lerp(Color.WHITE, 0.52)
	var accent: Color = col.lerp(Color("#ffe680"), 0.35)
	var d: float = maxf(0.45, dur)
	var track_off: Vector3 = Vector3(0.0, 0.06, 0.0)

	# Ground royal rune seal tracking the legend
	fx.spawn_ult({
		"mesh": "disc", "shader": "sigil",
		"p0": feet + track_off, "p1": feet + track_off,
		"s0": Vector3(0.42, 0.42, 1.0), "s1": Vector3(1.52, 1.52, 1.0),
		"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 1.4, 0.0),
		"dur": d, "alpha": 0.95, "intensity": 1.55,
		"col_a": col, "col_b": accent, "col_c": Color.WHITE,
		"extra": {"mode": 0.0, "star_points": 6.0},
		"track_node": caster, "track_off": track_off,
	})
	# Vertical energy veil + counter-rotating rising rings
	fx.spawn_mesh(
		"pillar", feet, feet, Vector3(0.68, 0.55, 0.68), Vector3(1.22, 1.85, 1.22),
		col, bright, Vector3(d * 0.92, 0.68, 0.0), Vector3(0.0, 4.2, 0.0), SF_VFADE
	)
	for i in 2:
		var y_end: float = 1.05 + float(i) * 0.45
		fx.spawn_mesh(
			"ring_wide", feet + Vector3(0.0, 0.08, 0.0), feet + Vector3(0.0, y_end, 0.0),
			Vector3(1.05 - float(i) * 0.25, 1.0, 1.05 - float(i) * 0.25),
			Vector3(0.62 + float(i) * 0.42, 1.0, 0.62 + float(i) * 0.42),
			col if i == 0 else bright, Color.WHITE,
			Vector3(d * 0.85, 0.92, 0.0), Vector3(0.0, 5.5 if i == 0 else -6.5, 0.0), SF_SOLID
		)
	# Rising streaks + swirling celestial sparkles
	fx.emit_burst(
		feet + Vector3(0.0, 0.22, 0.0), "spark", col, bright,
		Vector3(26, d * 0.82, 0.22), Vector4(0.16, 0.30, 1.8, 3.6),
		Vector3.UP, Vector3(0.0, 1.4, 0.0), Vector4(24.0, 0.55, 0.0, 2.2), F_ADD_ALIGN
	)
	fx.emit_burst(
		body, "star", col, bright, Vector3(24, d * 0.88, 0.35),
		Vector4(0.16, 0.30, 0.8, 2.0), Vector3.UP, Vector3(0.0, 0.7, 0.0),
		Vector4(95.0, 0.62, -0.8, 3.8), F_ALPHA
	)
	if fx.density() > 0.6:
		fx.emit_burst(
			body, "star", accent, Color.WHITE, Vector3(16, d * 0.75, 0.45),
			Vector4(0.14, 0.24, 1.0, 2.2), Vector3.UP, Vector3(0.0, 0.9, 0.0),
			Vector4(120.0, 0.48, 0.0, -3.0), F_ADD
		)
	fx.flash_light(body + Vector3(0.0, 0.25, 0.0), bright, 3.8, minf(0.65, d * 0.7), 6.2)


# --- Anchor & staging helpers ---------------------------------------------------------------------

static func _anchor(node: Node3D, bone: String, fallback_off: Vector3) -> Vector3:
	if not is_instance_valid(node):
		return Vector3.ZERO
	if node is Legend3D:
		return (node as Legend3D).bone_position(bone)
	if node is Tubby3D:
		var t: Tubby3D = node as Tubby3D
		if bone == "root" or bone == "feet":
			return t.anchor_position("feet")
		if bone == "fx_head":
			return t.anchor_position("head")
		return t.anchor_position("body")
	return node.global_position + fallback_off


static func _build_ctx(caster: Node3D, target: Node3D) -> Dictionary:
	var has_c: bool = is_instance_valid(caster)
	var has_t: bool = is_instance_valid(target)
	var c_feet: Vector3 = _anchor(caster, "root", Vector3.ZERO) if has_c else Vector3(-1.5, 0.1, 0.6)
	var t_feet: Vector3 = _anchor(target, "root", Vector3.ZERO) if has_t else Vector3(1.5, 0.1, -0.6)
	var c_scr: Vector3 = (
		_anchor(caster, "screen", Vector3(0.0, 0.56, 0.0)) if has_c
		else c_feet + Vector3(0.0, 0.56, 0.0)
	)
	var c_head: Vector3 = (
		_anchor(caster, "fx_head", Vector3(0.0, 1.08, 0.0)) if has_c
		else c_feet + Vector3(0.0, 1.08, 0.0)
	)
	var t_body: Vector3 = (
		_anchor(target, "screen", Vector3(0.0, 0.58, 0.0)) if has_t
		else t_feet + Vector3(0.0, 0.58, 0.0)
	)
	var flat_d: Vector3 = Vector3(t_feet.x - c_feet.x, 0.0, t_feet.z - c_feet.z)
	var fwd: Vector3 = flat_d.normalized() if flat_d.length_squared() > 0.001 else Vector3.RIGHT
	var side: Vector3 = fwd.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.01:
		side = Vector3.BACK
	var cam_yaw: float = 0.22 if t_feet.x >= c_feet.x else -0.22
	return {
		"caster": caster if has_c else null, "target": target if has_t else null,
		"c_feet": c_feet, "c_screen": c_scr, "c_head": c_head,
		"t_feet": t_feet, "t_body": t_body, "fwd": fwd, "side": side,
		"cam_yaw": cam_yaw,
	}


# --- 1. u_eclipse: Astral-Winky "Галактическое Затмение" ------------------------------------------

static func _ult_eclipse(
	fx: BattleVFX3D.FxPool, phase: String, ctx: Dictionary, dur: float
) -> void:
	var void_b := Color("#080316")
	var violet := Color("#7c5cff")
	var cyan := Color("#00f0ff")
	var magenta := Color("#e066ff")
	var star_w := Color("#f0fbff")
	var c_feet: Vector3 = ctx["c_feet"]
	var c_scr: Vector3 = ctx["c_screen"]
	var t_feet: Vector3 = ctx["t_feet"]
	var t_body: Vector3 = ctx["t_body"]
	var fwd: Vector3 = ctx["fwd"]
	var side: Vector3 = ctx["side"]
	var cam_yaw: float = float(ctx["cam_yaw"])

	if phase == "charge":
		var belly: Vector3 = c_scr + fwd * 0.24 + Vector3(0.0, 0.04, 0.22)
		# Galaxy belly-screen miniature black-hole vortex opening
		fx.spawn_ult({
			"mesh": "disc", "shader": "eclipse",
			"p0": belly, "p1": belly + Vector3(0.0, 0.08, 0.0),
			"s0": Vector3(0.24, 0.24, 1.0), "s1": Vector3(0.92, 0.92, 1.0),
			"rot": Vector3(-0.08, -cam_yaw, 0.0), "spin": Vector3(0.0, 0.0, -1.6),
			"dur": dur, "alpha": 1.0, "intensity": 1.65,
			"col_a": violet, "col_b": cyan, "col_c": magenta,
			"extra": {"rune_ring": 1.0, "hole_radius": 0.28},
		})
		# Ground cosmic rune circle under Astral-Winky
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": c_feet + Vector3(0.0, 0.06, 0.0), "p1": c_feet + Vector3(0.0, 0.08, 0.0),
			"s0": Vector3(0.55, 0.55, 1.0), "s1": Vector3(1.85, 1.85, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 1.3, 0.0),
			"dur": dur, "alpha": 0.95, "intensity": 1.6,
			"col_a": violet, "col_b": cyan, "col_c": magenta,
			"extra": {"mode": 0.0, "star_points": 6.0},
		})
		# 4 shadowy cosmic tentacles unfurling behind caster
		var t_cnt: int = 4 if fx.density() > 0.6 else 2
		for i in t_cnt:
			var ang: float = (float(i) - float(t_cnt - 1) * 0.5) * 0.55
			var base: Vector3 = c_scr - fwd * 0.15 + side * sin(ang) * 0.42
			var tip: Vector3 = base - fwd * 0.5 + side * sin(ang) * 1.1 + Vector3(0.0, 0.85, 0.0)
			var m: MeshInstance3D = fx.spawn_ult({
				"mesh": "whip_tentacle", "shader": "surface",
				"p0": base, "p1": base,
				"s0": Vector3(0.45, 0.45, 0.25), "s1": Vector3(1.15, 1.15, 1.45),
				"dur": dur, "alpha": 0.96, "intensity": 1.25,
				"col_a": violet, "col_b": cyan, "col_c": void_b,
				"extra": {"style": 2.0},
			})
			if m != null:
				VfxAssets.orient_along(m, base, tip)
		fx.emit_burst(
			belly, "star", cyan, magenta, Vector3(30, dur * 0.88, 0.25),
			Vector4(0.18, 0.34, 0.2, 0.6), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 1.05, -5.8, 3.6), F_ADD
		)
		fx.emit_burst(
			c_scr, "smoke", Color("#220b45"), violet, Vector3(18, dur * 0.85, 0.4),
			Vector4(0.32, 0.52, 0.5, 1.4), Vector3.UP, Vector3(0.0, 0.9, 0.0),
			Vector4(120.0, 0.45, 0.0, 2.2), F_ALPHA
		)
		fx.flash_light(belly, cyan, 4.2, dur * 0.75, 6.5)

	elif phase == "release":
		var sky_pt: Vector3 = t_body + Vector3(0.0, 1.25, -0.55)
		# Monumental black-hole eclipse with blazing cyan-magenta corona & rune ring
		fx.spawn_ult({
			"mesh": "disc", "shader": "eclipse",
			"p0": sky_pt, "p1": sky_pt,
			"s0": Vector3(0.55, 0.55, 1.0), "s1": Vector3(1.88, 1.88, 1.0),
			"rot": Vector3(-0.14, cam_yaw, 0.0), "spin": Vector3(0.0, 0.0, -1.2),
			"dur": dur * 1.12, "alpha": 1.0, "intensity": 1.75,
			"col_a": violet, "col_b": cyan, "col_c": magenta,
			"extra": {"rune_ring": 1.0, "hole_radius": 0.34},
		})
		# Tilted glowing accretion ring slicing across the black hole
		var acc: MeshInstance3D = fx.spawn_mesh(
			"ring_wide", sky_pt, sky_pt,
			Vector3(0.75, 1.0, 0.75), Vector3(2.25, 1.0, 2.25),
			cyan, magenta, Vector3(dur * 1.05, 1.55, 0.0),
			Vector3(0.0, 4.8, 0.0), MF_BEAM
		)
		if acc != null:
			acc.rotation = Vector3(0.45, cam_yaw, -0.32)
		# Void tentacles lashing from eclipse & caster onto target
		var lash_n: int = 6 if fx.density() > 0.6 else 3
		for i in lash_n:
			var a: float = float(i) / float(lash_n) * TAU + 0.3
			var src: Vector3 = (
				c_scr + side * cos(a) * 0.45 if i < 2
				else sky_pt + Vector3(cos(a) * 1.15, sin(a) * 0.55, 0.1)
			)
			var dst: Vector3 = t_body + Vector3(cos(a) * 0.22, sin(a) * 0.18, 0.0)
			var dist: float = maxf(0.6, src.distance_to(dst))
			var delay: float = float(i) * (dur * 0.07)
			fx.schedule(delay, func() -> void:
				var wh: MeshInstance3D = fx.spawn_ult({
					"mesh": "whip_tentacle", "shader": "surface",
					"p0": src, "p1": src,
					"s0": Vector3(1.15, 1.15, 0.22), "s1": Vector3(1.25, 1.25, dist * 1.06),
					"dur": dur * 0.78, "alpha": 0.98, "intensity": 1.35,
					"col_a": violet, "col_b": cyan, "col_c": void_b,
					"extra": {"style": 2.0},
				})
				if wh != null:
					VfxAssets.orient_along(wh, src, dst)
				var bm: MeshInstance3D = fx.spawn_mesh(
					"beam", src, src, Vector3(0.14, 0.14, dist), Vector3(0.06, 0.06, dist),
					cyan, magenta, Vector3(dur * 0.62, 1.65, 1.0), Vector3.ZERO, MF_BEAM | MF_WIPE
				)
				if bm != null:
					VfxAssets.orient_along(bm, src, dst)
			)
		# Star rain cascading down from the eclipse
		fx.emit_burst(
			sky_pt + Vector3(0.0, 0.25, 0.25), "star", cyan, star_w,
			Vector3(38, dur * 0.95, 0.2), Vector4(0.18, 0.36, 2.2, 4.4),
			(t_body - sky_pt).normalized(), Vector3(0.0, -3.6, 0.0),
			Vector4(48.0, 1.15, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			sky_pt + Vector3(0.0, 0.2, 0.2), "spark", magenta, cyan,
			Vector3(32, dur * 0.85, 0.3), Vector4(0.18, 0.34, 3.6, 6.2),
			(t_body - sky_pt).normalized(), Vector3(0.0, -2.5, 0.0),
			Vector4(42.0, 0.95, 0.0, 0.0), F_ADD_ALIGN
		)
		fx.flash_light(sky_pt, violet, 4.8, dur * 0.8, 7.5)

	elif phase == "hit":
		# Eclipse implosion crater + double tilted cosmic shockwaves
		fx.spawn_ult({
			"mesh": "disc", "shader": "eclipse",
			"p0": t_feet + Vector3(0.0, 0.08, 0.0), "p1": t_feet + Vector3(0.0, 0.08, 0.0),
			"s0": Vector3(0.45, 0.45, 1.0), "s1": Vector3(2.35, 2.35, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, -2.4, 0.0),
			"dur": maxf(0.65, dur), "alpha": 1.0, "intensity": 1.85,
			"col_a": violet, "col_b": cyan, "col_c": magenta,
			"extra": {"rune_ring": 1.0, "hole_radius": 0.38},
		})
		var r1: MeshInstance3D = fx.spawn_mesh(
			"ring_wide", t_body, t_body, Vector3(0.32, 1.0, 0.32), Vector3(2.65, 1.0, 2.65),
			cyan, star_w, Vector3(0.48, 1.85, 0.0), Vector3(0.0, 6.5, 0.0), MF_BEAM
		)
		if r1 != null:
			r1.rotation = Vector3(0.42, 0.2, -0.28)
		var r2: MeshInstance3D = fx.spawn_mesh(
			"ring_wide", t_body, t_body, Vector3(0.28, 1.0, 0.28), Vector3(2.35, 1.0, 2.35),
			magenta, cyan, Vector3(0.54, 1.75, 0.0), Vector3(0.0, -5.5, 0.0), MF_BEAM
		)
		if r2 != null:
			r2.rotation = Vector3(-0.38, -0.3, 0.34)
		fx.spawn_mesh(
			"star3d", t_body, t_body, Vector3.ONE * 0.42, Vector3.ONE * 2.15,
			cyan, star_w, Vector3(0.36, 1.95, 0.0), Vector3(3.0, 9.0, 5.0), MF_BEAM
		)
		# Rising void tendrils around impact
		for i in 4:
			var a: float = float(i) * (PI * 0.5) + 0.4
			var off: Vector3 = Vector3(cos(a) * 0.62, 0.0, sin(a) * 0.62)
			var td: MeshInstance3D = fx.spawn_ult({
				"mesh": "whip_tentacle", "shader": "surface",
				"p0": t_feet + off, "p1": t_feet + off,
				"s0": Vector3(0.95, 0.95, 0.35), "s1": Vector3(1.15, 1.15, 1.65),
				"dur": 0.62, "alpha": 0.96, "intensity": 1.35,
				"col_a": violet, "col_b": cyan, "col_c": void_b,
				"extra": {"style": 2.0},
			})
			if td != null:
				VfxAssets.orient_along(td, t_feet + off, t_body + off * 0.6 + Vector3(0.0, 1.5, 0.0))
		fx.emit_burst(
			t_body, "star", magenta, cyan, Vector3(36, 0.72, 0.92),
			Vector4(0.22, 0.44, 2.6, 5.8), Vector3.UP, Vector3(0.0, -1.2, 0.0),
			Vector4(180.0, 0.35, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_body, "spark", cyan, star_w, Vector3(34, 0.52, 0.95),
			Vector4(0.20, 0.38, 3.8, 7.2), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 0.25, 0.0, 0.0), F_ADD_ALIGN
		)
		fx.emit_burst(
			t_body, "smoke", Color("#190833"), violet, Vector3(20, 0.78, 0.88),
			Vector4(0.42, 0.68, 1.2, 2.8), Vector3.UP, Vector3(0.0, 1.2, 0.0),
			Vector4(150.0, 0.45, 0.0, 2.5), F_ALPHA
		)
		fx.flash_light(t_body, cyan, 6.2, 0.42, 8.2)

	else:  # finale
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": t_body + Vector3(0.0, 0.45, -0.35), "p1": t_body + Vector3(0.0, 0.75, -0.35),
			"s0": Vector3(1.65, 1.65, 1.0), "s1": Vector3(2.05, 2.05, 1.0),
			"rot": Vector3(-0.12, cam_yaw, 0.0), "spin": Vector3(0.0, 0.0, 0.8),
			"dur": dur, "alpha": 0.72, "intensity": 1.35,
			"col_a": violet, "col_b": cyan, "col_c": magenta,
			"extra": {"mode": 0.0, "star_points": 6.0},
		})
		fx.emit_burst(
			t_body, "star", cyan, magenta, Vector3(28, dur * 0.95, 0.25),
			Vector4(0.16, 0.30, 0.5, 1.5), Vector3.UP, Vector3(0.0, 0.45, 0.0),
			Vector4(130.0, 1.25, 0.0, 1.8), F_ADD
		)


# --- 2. u_carnival: Inferno-Po "Кошмарный Карнавал" (3 hits) --------------------------------------

static func _ult_carnival(
	fx: BattleVFX3D.FxPool, phase: String, ctx: Dictionary, dur: float, hit_idx: int
) -> void:
	var obsidian := Color("#16070d")
	var crimson := Color("#d9142c")
	var flame := Color("#ff4614")
	var pumpkin_o := Color("#ff8c18")
	var hot_gold := Color("#ffea66")
	var c_feet: Vector3 = ctx["c_feet"]
	var c_scr: Vector3 = ctx["c_screen"]
	var t_feet: Vector3 = ctx["t_feet"]
	var t_body: Vector3 = ctx["t_body"]

	if phase == "charge":
		# Jagged infernal circus ground seal
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": c_feet + Vector3(0.0, 0.06, 0.0), "p1": c_feet + Vector3(0.0, 0.08, 0.0),
			"s0": Vector3(0.55, 0.55, 1.0), "s1": Vector3(1.85, 1.85, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, -1.8, 0.0),
			"dur": dur, "alpha": 0.96, "intensity": 1.65,
			"col_a": crimson, "col_b": pumpkin_o, "col_c": hot_gold,
			"extra": {"mode": 2.0, "star_points": 8.0},
		})
		# 3 orbiting carved Jack-o'-Lantern pumpkin spirits!
		for i in 3:
			var ang: float = float(i) * (TAU / 3.0)
			fx.spawn_ult({
				"mesh": "pumpkin3d", "shader": "surface",
				"p0": c_scr + Vector3(0.0, 0.25, 0.0), "p1": c_scr + Vector3(0.0, 0.42, 0.0),
				"s0": Vector3.ONE * 0.35, "s1": Vector3.ONE * 0.92,
				"spin": Vector3(0.0, 2.2, 0.0), "dur": dur,
				"alpha": 1.0, "intensity": 1.35,
				"col_a": pumpkin_o, "col_b": hot_gold, "col_c": obsidian,
				"extra": {"style": 0.0},
				"orbit_rad": 0.92, "orbit_spd": 3.4, "orbit_ang": ang,
			})
		# Rising bat swarm silhouettes + hellfire sparks
		fx.emit_burst(
			c_scr, "bat", obsidian, crimson, Vector3(24, dur * 0.92, 0.28),
			Vector4(0.28, 0.44, 1.2, 2.6), Vector3.UP, Vector3(0.0, 0.9, 0.0),
			Vector4(110.0, 0.65, 0.0, 4.2), F_ALPHA
		)
		fx.emit_burst(
			c_feet + Vector3(0.0, 0.2, 0.0), "spark", flame, hot_gold,
			Vector3(30, dur * 0.85, 0.25), Vector4(0.18, 0.32, 2.2, 4.4),
			Vector3.UP, Vector3(0.0, 2.8, 0.0), Vector4(55.0, 0.55, 0.0, 2.8), F_ADD_ALIGN
		)
		fx.flash_light(c_scr, flame, 4.4, dur * 0.75, 6.8)

	elif phase == "release":
		# 3 pumpkin spirits swoop in to circle the target with flame ribbons
		for i in 3:
			var ang: float = float(i) * (TAU / 3.0) + 0.5
			fx.spawn_ult({
				"mesh": "pumpkin3d", "shader": "surface",
				"p0": c_scr.lerp(t_body, 0.35) + Vector3(0.0, 0.55, 0.0),
				"p1": t_body + Vector3(0.0, 0.48, 0.0),
				"s0": Vector3.ONE * 0.72, "s1": Vector3.ONE * 1.10,
				"spin": Vector3(0.0, 4.2, 0.0), "dur": dur * 1.05, "arc_h": 0.45,
				"alpha": 1.0, "intensity": 1.45,
				"col_a": pumpkin_o, "col_b": hot_gold, "col_c": obsidian,
				"extra": {"style": 0.0},
				"orbit_rad": 1.08, "orbit_spd": 5.2, "orbit_ang": ang,
			})
		# Infernal crown ring locking around target
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": t_feet + Vector3(0.0, 0.08, 0.0), "p1": t_feet + Vector3(0.0, 0.08, 0.0),
			"s0": Vector3(0.65, 0.65, 1.0), "s1": Vector3(2.05, 2.05, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 2.5, 0.0),
			"dur": dur * 1.1, "alpha": 0.96, "intensity": 1.7,
			"col_a": crimson, "col_b": pumpkin_o, "col_c": hot_gold,
			"extra": {"mode": 2.0, "star_points": 8.0},
		})
		# Rain of flames from the sky
		var rain_n: int = 5 if fx.density() > 0.6 else 3
		for i in rain_n:
			var fi: float = float(i) - float(rain_n - 1) * 0.5
			var sp: Vector3 = t_body + Vector3(fi * 0.55 - 0.6, 2.8 + absf(fi) * 0.25, fi * 0.25)
			var ep: Vector3 = t_feet + Vector3(fi * 0.42, 0.14, fi * 0.22)
			fx.schedule(float(i) * (dur * 0.11), func() -> void:
				var meteor: MeshInstance3D = fx.spawn_mesh(
					"shard", sp, ep, Vector3(0.55, 0.55, 1.35), Vector3(0.75, 0.75, 1.55),
					flame, hot_gold, Vector3(dur * 0.52, 0.98, 0.0), Vector3(0.0, 0.0, 9.0), SF_SOLID
				)
				if meteor != null:
					VfxAssets.orient_along(meteor, sp, ep)
				fx.emit_burst(
					sp.lerp(ep, 0.5), "smoke", crimson, pumpkin_o, Vector3(8, 0.45, 0.7),
					Vector4(0.28, 0.46, 0.8, 1.8), Vector3.UP, Vector3(0.0, 1.8, 0.0),
					Vector4(90.0, 0.25, 0.0, 0.0), F_ALPHA
				)
			)
		# Bat swarm tornado sweeping toward target
		fx.emit_burst(
			c_scr.lerp(t_body, 0.55) + Vector3(0.0, 0.35, 0.0), "bat", obsidian, crimson,
			Vector3(32, dur * 1.0, 0.32), Vector4(0.28, 0.48, 1.8, 3.6),
			(t_body - c_scr).normalized(), Vector3(0.0, 0.6, 0.0),
			Vector4(65.0, 0.85, 0.0, 4.8), F_ALPHA
		)
		fx.emit_burst(
			t_body + Vector3(0.0, 1.2, 0.0), "spark", pumpkin_o, hot_gold,
			Vector3(32, dur * 0.92, 0.22), Vector4(0.18, 0.34, 3.2, 5.8),
			Vector3(0.2, -1.0, 0.0).normalized(), Vector3(0.0, -3.0, 0.0),
			Vector4(48.0, 1.05, 0.0, 0.0), F_ADD_ALIGN
		)
		fx.flash_light(t_body + Vector3(0.0, 0.8, 0.0), pumpkin_o, 4.8, dur * 0.8, 7.2)

	elif phase == "hit":
		# 3-hit crescendo: each hit dives a glowing pumpkin spirit from a new angle & detonates!
		var sc: float = 1.0 + float(mini(hit_idx, 2)) * 0.22
		var dir_ang: float = float(hit_idx) * 2.15 + 0.5
		var dive_src: Vector3 = t_body + Vector3(cos(dir_ang) * 1.35, 1.15, sin(dir_ang) * 1.15)
		fx.spawn_ult({
			"mesh": "pumpkin3d", "shader": "surface",
			"p0": dive_src, "p1": t_body,
			"s0": Vector3.ONE * (0.75 * sc), "s1": Vector3.ONE * (1.42 * sc),
			"spin": Vector3(0.0, 7.0, 0.0), "dur": 0.34,
			"alpha": 1.0, "intensity": 1.65,
			"col_a": pumpkin_o, "col_b": hot_gold, "col_c": obsidian,
			"extra": {"style": 0.0},
		})
		# Hellfire explosion pillar + molten ground shockwave
		fx.spawn_mesh(
			"pillar", t_feet, t_feet,
			Vector3(0.55, 0.55, 0.55) * sc, Vector3(1.48, 2.05, 1.48) * sc,
			crimson, hot_gold, Vector3(0.46, 0.88, 0.0), Vector3(0.0, 7.0, 0.0), SF_VFADE
		)
		fx.spawn_mesh(
			"ring_wide", t_feet + Vector3(0.0, 0.1, 0.0), t_feet + Vector3(0.0, 0.26, 0.0),
			Vector3(0.35, 1.0, 0.35) * sc, Vector3(2.10, 1.0, 2.10) * sc,
			flame, hot_gold, Vector3(0.44, 1.75, 0.0), Vector3(0.0, -6.0, 0.0), MF_BEAM
		)
		fx.spawn_mesh(
			"star3d", t_body, t_body, Vector3.ONE * (0.35 * sc), Vector3.ONE * (1.55 * sc),
			pumpkin_o, hot_gold, Vector3(0.32, 1.85, 0.0), Vector3(4.0, 8.0, 6.0), MF_BEAM
		)
		fx.emit_burst(
			t_body, "smoke", crimson, pumpkin_o, Vector3(18, 0.58, 0.90),
			Vector4(0.34 * sc, 0.58 * sc, 1.6, 3.4), Vector3.UP, Vector3(0.0, 2.4, 0.0),
			Vector4(130.0, 0.32, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_body, "spark", flame, hot_gold, Vector3(28, 0.50, 0.94),
			Vector4(0.18 * sc, 0.34 * sc, 3.4, 6.8), Vector3.UP, Vector3(0.0, 2.6, 0.0),
			Vector4(145.0, 0.25, 0.0, 0.0), F_ADD_ALIGN
		)
		fx.emit_burst(
			t_body + Vector3(0.0, 0.2, 0.0), "bat", obsidian, crimson, Vector3(14, 0.65, 0.88),
			Vector4(0.26, 0.42, 2.2, 4.4), Vector3.UP, Vector3(0.0, 1.1, 0.0),
			Vector4(140.0, 0.3, 0.0, 2.8), F_ALPHA
		)
		fx.flash_light(t_body, pumpkin_o, 5.2 + float(mini(hit_idx, 2)) * 0.6, 0.34, 7.6)

	else:  # finale
		fx.emit_burst(
			t_feet + Vector3(0.0, 0.2, 0.0), "spark", flame, hot_gold,
			Vector3(30, dur * 0.95, 0.18), Vector4(0.16, 0.30, 1.2, 2.8),
			Vector3.UP, Vector3(0.0, 1.8, 0.0), Vector4(75.0, 1.25, 0.0, 2.4), F_ADD_ALIGN
		)
		fx.emit_burst(
			t_body, "bat", obsidian, crimson, Vector3(16, dur * 0.9, 0.3),
			Vector4(0.24, 0.38, 1.2, 2.6), Vector3.UP, Vector3(0.0, 0.8, 0.0),
			Vector4(120.0, 0.85, 0.0, 3.2), F_ALPHA
		)


# --- 3. u_supernova: Solar-Po "Сердце Сверхновой" -------------------------------------------------

static func _ult_supernova(
	fx: BattleVFX3D.FxPool, phase: String, ctx: Dictionary, dur: float
) -> void:
	var gold := Color("#ffb700")
	var butter := Color("#ffea78")
	var pink := Color("#ff5ca8")
	var rose := Color("#ffa2d4")
	var cream := Color("#fffef2")
	var c_feet: Vector3 = ctx["c_feet"]
	var c_scr: Vector3 = ctx["c_screen"]
	var t_feet: Vector3 = ctx["t_feet"]
	var t_body: Vector3 = ctx["t_body"]
	var fwd: Vector3 = ctx["fwd"]
	var side: Vector3 = ctx["side"]
	var cam_yaw: float = float(ctx["cam_yaw"])

	if phase == "charge":
		var heart_pos: Vector3 = c_scr + fwd * 0.20 + Vector3(0.0, 0.06, 0.22)
		# Heart screen charges a glowing heart -> miniature sun!
		fx.spawn_ult({
			"mesh": "heart3d", "shader": "surface",
			"p0": heart_pos, "p1": heart_pos + Vector3(0.0, 0.16, 0.0),
			"s0": Vector3.ONE * 0.42, "s1": Vector3.ONE * 1.12,
			"rot": Vector3(0.0, -cam_yaw, 0.0), "spin": Vector3(0.0, 2.8, 0.0),
			"dur": dur, "alpha": 1.0, "intensity": 1.55,
			"col_a": pink, "col_b": gold, "col_c": cream,
			"extra": {"style": 3.0},
		})
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": heart_pos, "p1": heart_pos + Vector3(0.0, 0.16, 0.0),
			"s0": Vector3(0.32, 0.32, 1.0), "s1": Vector3(1.18, 1.18, 1.0),
			"rot": Vector3(0.0, -cam_yaw, 0.0), "spin": Vector3(0.0, 0.0, 1.8),
			"dur": dur, "alpha": 0.96, "intensity": 1.75,
			"col_a": gold, "col_b": pink, "col_c": cream,
			"extra": {"mode": 1.0, "star_points": 8.0},
		})
		# Radiant solar wings flaring wide behind Solar-Po!
		for w_sign: float in [1.0, -1.0]:
			fx.spawn_ult({
				"mesh": "wing_flare", "shader": "surface",
				"p0": c_scr + Vector3(0.0, 0.12, -0.18),
				"p1": c_scr + Vector3(0.0, 0.22, -0.22),
				"s0": Vector3(0.45 * w_sign, 0.45, 0.45),
				"s1": Vector3(1.38 * w_sign, 1.38, 1.25),
				"rot": Vector3(0.0, -cam_yaw * 0.5, -0.10 * w_sign),
				"spin": Vector3(0.0, 0.0, 0.18 * w_sign),
				"dur": dur, "alpha": 0.96, "intensity": 1.48,
				"col_a": gold, "col_b": pink, "col_c": cream,
				"extra": {"style": 3.0},
			})
		# Floating pink custard drops orbiting Solar-Po + soft pastel rune ring
		var drop_n: int = 5 if fx.density() > 0.6 else 3
		for i in drop_n:
			fx.spawn_ult({
				"mesh": "drop3d", "shader": "surface",
				"p0": c_scr + Vector3(0.0, 0.08, 0.0), "p1": c_scr + Vector3(0.0, 0.34, 0.0),
				"s0": Vector3.ONE * 0.45, "s1": Vector3.ONE * 0.72,
				"spin": Vector3(0.0, 3.0, 0.0), "dur": dur,
				"alpha": 0.96, "intensity": 1.42,
				"col_a": pink, "col_b": rose, "col_c": cream,
				"extra": {"style": 3.0},
				"orbit_rad": 0.88, "orbit_spd": 2.8, "orbit_ang": float(i) * (TAU / float(drop_n)),
			})
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": c_feet + Vector3(0.0, 0.08, 0.0), "p1": c_feet + Vector3(0.0, 0.12, 0.0),
			"s0": Vector3(0.55, 0.55, 1.0), "s1": Vector3(1.78, 1.78, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 1.5, 0.0),
			"dur": dur, "alpha": 0.92, "intensity": 1.5,
			"col_a": pink, "col_b": gold, "col_c": cream,
			"extra": {"mode": 0.0, "star_points": 5.0},
		})
		fx.emit_burst(
			heart_pos, "star", gold, pink, Vector3(30, dur * 0.88, 0.25),
			Vector4(0.18, 0.34, 0.3, 0.8), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 1.05, -5.2, 3.2), F_ADD
		)
		fx.flash_light(heart_pos, gold, 4.6, dur * 0.8, 7.0)

	elif phase == "release":
		var sun_p0: Vector3 = c_scr + Vector3(0.0, 0.45, 0.0)
		var sun_p1: Vector3 = t_body + Vector3(0.0, 1.25, -0.15)
		# Miniature sun rockets skyward above the target & swells brilliantly!
		fx.spawn_mesh(
			"sphere", sun_p0, sun_p1, Vector3.ONE * 0.45, Vector3.ONE * 1.48,
			gold, cream, Vector3(dur * 1.05, 0.98, 0.48), Vector3(2.0, 5.0, 1.5), SF_SOLID
		)
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": sun_p0, "p1": sun_p1,
			"s0": Vector3(0.65, 0.65, 1.0), "s1": Vector3(2.25, 2.25, 1.0),
			"rot": Vector3(-0.10, cam_yaw, 0.0), "spin": Vector3(0.0, 0.0, 2.4),
			"dur": dur * 1.08, "arc_h": 0.48, "alpha": 1.0, "intensity": 1.85,
			"col_a": gold, "col_b": pink, "col_c": cream,
			"extra": {"mode": 1.0, "star_points": 10.0},
		})
		# Golden-pink aurora ribbons sweeping from caster to sun
		var mid_sky: Vector3 = c_scr.lerp(sun_p1, 0.5) + Vector3(0.0, 0.35, -0.35)
		fx.spawn_ult({
			"mesh": "ribbon_arc", "shader": "aurora",
			"p0": mid_sky, "p1": mid_sky + Vector3(0.0, 0.2, 0.0),
			"s0": Vector3(0.75, 0.55, 0.85), "s1": Vector3(1.22, 0.92, 1.15),
			"rot": Vector3(0.18, cam_yaw * 0.6, 0.08),
			"dur": dur * 1.02, "alpha": 0.88, "intensity": 1.55,
			"col_a": gold, "col_b": butter, "col_c": pink,
			"extra": {"wave_speed": 3.2},
		})
		fx.emit_burst(
			sun_p1, "drop", pink, rose, Vector3(24, dur * 0.92, 0.32),
			Vector4(0.22, 0.38, 0.4, 1.2), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 1.15, -4.6, 3.8), F_ALPHA
		)
		fx.emit_burst(
			sun_p1, "star", gold, cream, Vector3(28, dur * 0.9, 0.3),
			Vector4(0.20, 0.36, 0.6, 1.8), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 0.95, -5.0, 2.8), F_ADD
		)
		fx.flash_light(sun_p1, butter, 5.2, dur * 0.85, 8.0)

	elif phase == "hit":
		# Glorious Supernova detonation: golden rays, pink custard drops, double rings!
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": t_body + Vector3(0.0, 0.15, -0.15), "p1": t_body + Vector3(0.0, 0.25, -0.15),
			"s0": Vector3(0.55, 0.55, 1.0), "s1": Vector3(2.85, 2.85, 1.0),
			"rot": Vector3(-0.10, cam_yaw, 0.0), "spin": Vector3(0.0, 0.0, -2.0),
			"dur": maxf(0.62, dur), "alpha": 1.0, "intensity": 1.95,
			"col_a": gold, "col_b": pink, "col_c": cream,
			"extra": {"mode": 1.0, "star_points": 12.0},
		})
		fx.spawn_mesh(
			"sphere", t_body, t_body, Vector3.ONE * 0.45, Vector3.ONE * 2.45,
			gold, cream, Vector3(0.46, 0.92, 0.0), Vector3(0.0, 4.5, 0.0)
		)
		# 6 blazing golden supernova sunbeams radiating outward
		var ray_n: int = 6 if fx.density() > 0.6 else 4
		for i in ray_n:
			var a: float = float(i) / float(ray_n) * TAU + 0.25
			var rdir: Vector3 = Vector3(cos(a) * 1.4, 0.65 + sin(a * 2.0) * 0.55, sin(a) * 0.8)
			var beam: MeshInstance3D = fx.spawn_mesh(
				"cone", t_body, t_body, Vector3(0.32, 0.32, 0.45), Vector3(0.72, 0.72, 2.55),
				gold if i % 2 == 0 else pink, cream,
				Vector3(0.48, 0.85, 0.0), Vector3.ZERO, SF_VFADE
			)
			if beam != null:
				VfxAssets.orient_along(beam, t_body, t_body + rdir)
		# Double tilted shockwave rings (gold + pink)
		fx.spawn_mesh(
			"ring_wide", t_feet + Vector3(0.0, 0.12, 0.0), t_feet + Vector3(0.0, 0.24, 0.0),
			Vector3(0.42, 1.0, 0.42), Vector3(2.75, 1.0, 2.75),
			gold, cream, Vector3(0.54, 1.85, 0.0), Vector3(0.0, 5.5, 0.0), MF_BEAM
		)
		var rp: MeshInstance3D = fx.spawn_mesh(
			"ring_wide", t_body, t_body, Vector3(0.35, 1.0, 0.35), Vector3(2.35, 1.0, 2.35),
			pink, cream, Vector3(0.50, 1.65, 0.0), Vector3(0.0, -5.0, 0.0), MF_BEAM
		)
		if rp != null:
			rp.rotation = Vector3(0.42, 0.0, -0.34)
		# Pink custard drops + golden stars + blazing streaks!
		fx.emit_burst(
			t_body, "drop", pink, rose, Vector3(32, 0.78, 0.92),
			Vector4(0.24, 0.44, 2.6, 5.4), Vector3.UP, Vector3(0.0, -3.2, 0.0),
			Vector4(150.0, 0.35, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_body, "star", gold, cream, Vector3(34, 0.68, 0.94),
			Vector4(0.22, 0.42, 3.0, 6.2), Vector3.UP, Vector3(0.0, -0.8, 0.0),
			Vector4(180.0, 0.30, 0.0, 0.0), F_ADD
		)
		fx.emit_burst(
			t_body, "heart", pink, butter, Vector3(14, 0.74, 0.88),
			Vector4(0.22, 0.38, 2.0, 4.2), Vector3.UP, Vector3(0.0, -1.4, 0.0),
			Vector4(140.0, 0.35, 0.0, 0.0), F_ALPHA
		)
		fx.flash_light(t_body + Vector3(0.0, 0.4, 0.0), butter, 6.4, 0.46, 8.8)

	else:  # finale
		fx.spawn_mesh(
			"pillar", t_feet, t_feet, Vector3(0.85, 0.85, 0.85), Vector3(1.55, 2.15, 1.55),
			gold, cream, Vector3(dur, 0.52, 0.0), Vector3(0.0, 2.0, 0.0), SF_VFADE
		)
		fx.emit_burst(
			t_body + Vector3(0.0, 0.8, 0.0), "drop", pink, rose, Vector3(18, dur * 0.95, 0.2),
			Vector4(0.18, 0.32, 0.4, 1.2), Vector3.DOWN, Vector3(0.0, -1.2, 0.0),
			Vector4(120.0, 1.25, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_body + side * 0.2, "star", gold, cream, Vector3(24, dur * 0.9, 0.25),
			Vector4(0.16, 0.30, 0.6, 1.6), Vector3.UP, Vector3(0.0, 0.6, 0.0),
			Vector4(140.0, 1.2, 0.0, 1.5), F_ADD
		)


# --- 4. u_army: Cave-Dipsy "Армия Ну-Ну" (4 hits) -------------------------------------------------

static func _ult_army(
	fx: BattleVFX3D.FxPool, phase: String, ctx: Dictionary, dur: float, hit_idx: int
) -> void:
	var emerald := Color("#26f26a")
	var cave_dark := Color("#16281c")
	var glitch_r := Color("#ff1e4d")
	var glitch_p := Color("#ff5c8a")
	var c_feet: Vector3 = ctx["c_feet"]
	var c_scr: Vector3 = ctx["c_screen"]
	var t_feet: Vector3 = ctx["t_feet"]
	var t_body: Vector3 = ctx["t_body"]
	var fwd: Vector3 = ctx["fwd"]
	var side: Vector3 = ctx["side"]

	if phase == "charge":
		# Seismic emerald-and-red quake fissure beneath Cave-Dipsy
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": c_feet + Vector3(0.0, 0.06, 0.0), "p1": c_feet + Vector3(0.0, 0.06, 0.0),
			"s0": Vector3(0.45, 0.45, 1.0), "s1": Vector3(1.95, 1.95, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 0.6, 0.0),
			"dur": dur, "alpha": 0.98, "intensity": 1.6,
			"col_a": emerald, "col_b": glitch_r, "col_c": Color("#d8ffe2"),
			"extra": {"mode": 2.0, "star_points": 7.0},
		})
		# 5 jagged glowing emerald cave crystals erupting around Cave-Dipsy
		var cr_n: int = 5 if fx.density() > 0.6 else 3
		for i in cr_n:
			var a: float = (float(i) - float(cr_n - 1) * 0.5) * 0.72 + PI * 0.5
			var pos: Vector3 = c_feet + side * sin(a) * 0.95 - fwd * cos(a) * 0.55
			fx.spawn_ult({
				"mesh": "crystal_cluster", "shader": "surface",
				"p0": pos - Vector3(0.0, 0.55, 0.0), "p1": pos,
				"s0": Vector3(0.65, 0.25, 0.65), "s1": Vector3(0.95, 1.15, 0.95),
				"rot": Vector3(0.15, a * 1.4, -0.12), "dur": dur,
				"alpha": 1.0, "intensity": 1.35,
				"col_a": emerald, "col_b": glitch_r, "col_c": cave_dark,
				"extra": {"style": 1.0},
			})
		# Glitch-red sparks tearing out of Cave-Dipsy's cracked screen
		fx.emit_burst(
			c_scr + fwd * 0.18, "glitch_bar", glitch_r, glitch_p,
			Vector3(24, dur * 0.85, 0.32), Vector4(0.24, 0.42, 1.6, 3.6),
			fwd, Vector3.ZERO, Vector4(120.0, 0.42, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			c_feet + Vector3(0.0, 0.16, 0.0), "shard", emerald, Color("#b8ffce"),
			Vector3(22, dur * 0.88, 0.42), Vector4(0.18, 0.34, 2.0, 4.2),
			Vector3.UP, Vector3(0.0, -4.5, 0.0), Vector4(95.0, 0.68, 0.0, 0.0), F_ALPHA
		)
		fx.flash_light(c_scr, emerald, 4.4, dur * 0.75, 6.8)

	elif phase == "release":
		# Staggered wave of cave crystals + Nu-Nu crystal minions erupting from ground!
		var wave_n: int = 4 if fx.density() > 0.6 else 3
		for i in wave_n:
			var frac: float = 0.18 + float(i) * 0.23
			var lane: float = (1.0 if i % 2 == 0 else -1.0) * 0.52
			var pt: Vector3 = c_feet.lerp(t_feet, frac) + side * lane
			var rush_end: Vector3 = t_body + side * (lane * 0.35)
			fx.schedule(float(i) * (dur * 0.12), func() -> void:
				fx.spawn_ult({
					"mesh": "crystal_cluster", "shader": "surface",
					"p0": pt - Vector3(0.0, 0.45, 0.0), "p1": pt,
					"s0": Vector3(0.65, 0.20, 0.65), "s1": Vector3(0.95, 1.25, 0.95),
					"rot": Vector3(0.22, float(i) * 1.1, 0.12 * lane),
					"dur": dur * 0.85, "alpha": 1.0, "intensity": 1.38,
					"col_a": emerald, "col_b": glitch_r, "col_c": cave_dark,
					"extra": {"style": 1.0},
				})
				var mn: MeshInstance3D = fx.spawn_ult({
					"mesh": "minion3d", "shader": "surface",
					"p0": pt - Vector3(0.0, 0.35, 0.0), "p1": rush_end,
					"s0": Vector3.ONE * 0.85, "s1": Vector3.ONE * 1.15,
					"dur": dur * 0.62, "arc_h": 0.55,
					"alpha": 1.0, "intensity": 1.45,
					"col_a": emerald, "col_b": glitch_r, "col_c": cave_dark,
					"extra": {"style": 1.0},
				})
				if mn != null:
					VfxAssets.orient_along(mn, pt, rush_end)
				fx.emit_burst(
					pt + Vector3(0.0, 0.18, 0.0), "glitch_bar", glitch_r, glitch_p,
					Vector3(10, 0.42, 0.88), Vector4(0.22, 0.38, 1.8, 3.8),
					Vector3.UP, Vector3.ZERO, Vector4(120.0, 0.25, 0.0, 0.0), F_ALPHA
				)
			)
		fx.emit_burst(
			c_feet.lerp(t_feet, 0.5) + Vector3(0.0, 0.22, 0.0), "smoke",
			Color("#364838"), emerald, Vector3(22, dur * 0.95, 0.35),
			Vector4(0.35, 0.56, 1.4, 2.8), Vector3.UP, Vector3(0.0, -1.0, 0.0),
			Vector4(85.0, 0.85, 0.0, 0.0), F_ALPHA
		)
		var l_pos: Vector3 = c_feet.lerp(t_feet, 0.6) + Vector3(0.0, 0.5, 0.0)
		fx.flash_light(l_pos, emerald, 4.6, dur * 0.8, 7.2)

	elif phase == "hit":
		# 4-hit barrage: alternating waves of Nu-Nu minions + erupting cave crystals + quake ring!
		var sc: float = 0.96 + float(mini(hit_idx, 3)) * 0.16
		var is_last: bool = hit_idx >= 3
		var minions_n: int = 4 if is_last else 2
		var base_ang: float = float(hit_idx) * 1.65 + 0.35
		for i in minions_n:
			var a: float = base_ang + float(i) * (TAU / float(minions_n))
			var sp: Vector3 = t_feet + Vector3(cos(a) * 1.18, -0.25, sin(a) * 1.18)
			var mn: MeshInstance3D = fx.spawn_ult({
				"mesh": "minion3d", "shader": "surface",
				"p0": sp, "p1": t_body + Vector3(cos(a) * 0.22, 0.05, sin(a) * 0.22),
				"s0": Vector3.ONE * (0.90 * sc), "s1": Vector3.ONE * (1.22 * sc),
				"dur": 0.36, "arc_h": 0.48, "alpha": 1.0, "intensity": 1.52,
				"col_a": emerald, "col_b": glitch_r, "col_c": cave_dark,
				"extra": {"style": 1.0},
			})
			if mn != null:
				VfxAssets.orient_along(mn, sp, t_body)
			# Erupting cave crystal spike behind each minion
			var cp: Vector3 = t_feet + Vector3(cos(a + 0.45) * 0.88, 0.0, sin(a + 0.45) * 0.88)
			fx.spawn_ult({
				"mesh": "crystal_cluster", "shader": "surface",
				"p0": cp - Vector3(0.0, 0.5, 0.0), "p1": cp,
				"s0": Vector3(0.65, 0.22, 0.65) * sc, "s1": Vector3(1.02, 1.32, 1.02) * sc,
				"rot": Vector3(0.18 * sin(a), a, -0.18 * cos(a)),
				"dur": 0.56, "alpha": 1.0, "intensity": 1.42,
				"col_a": emerald, "col_b": glitch_r, "col_c": cave_dark,
				"extra": {"style": 1.0},
			})
		# Seismic quake ground ring + glitch-red cross slash
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": t_feet + Vector3(0.0, 0.07, 0.0), "p1": t_feet + Vector3(0.0, 0.07, 0.0),
			"s0": Vector3(0.45, 0.45, 1.0) * sc, "s1": Vector3(2.15, 2.15, 1.0) * sc,
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 1.4, 0.0),
			"dur": 0.48, "alpha": 0.98, "intensity": 1.7,
			"col_a": emerald, "col_b": glitch_r, "col_c": Color("#e0ffe8"),
			"extra": {"mode": 2.0, "star_points": 8.0},
		})
		var sl: MeshInstance3D = fx.spawn_mesh(
			"arc", t_body, t_body, Vector3(0.5, 1.0, 0.5) * sc, Vector3(1.65, 1.0, 1.65) * sc,
			glitch_r, glitch_p, Vector3(0.28, 1.85, 0.0), Vector3(0.0, 10.0, 0.0), MF_BEAM
		)
		if sl != null:
			sl.rotation = Vector3(0.65 if hit_idx % 2 == 0 else -0.65, base_ang, 0.4)
		fx.emit_burst(
			t_body, "glitch_bar", glitch_r, glitch_p, Vector3(22, 0.44, 0.94),
			Vector4(0.24 * sc, 0.42 * sc, 2.8, 5.8), Vector3.UP, Vector3.ZERO,
			Vector4(175.0, 0.25, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_feet + Vector3(0.0, 0.16, 0.0), "shard", emerald, Color("#b8ffce"),
			Vector3(20, 0.54, 0.92), Vector4(0.20 * sc, 0.36 * sc, 2.6, 5.2),
			Vector3.UP, Vector3(0.0, -7.8, 0.0), Vector4(105.0, 0.35, 0.0, 0.0), F_ALPHA
		)
		var l_col: Color = glitch_r if hit_idx % 2 == 1 else emerald
		fx.flash_light(t_body, l_col, 4.8 + float(mini(hit_idx, 3)) * 0.45, 0.30, 7.2)

	else:  # finale
		for i in 3:
			var a: float = float(i) * (TAU / 3.0) + 0.4
			var cp: Vector3 = t_feet + Vector3(cos(a) * 1.02, 0.0, sin(a) * 1.02)
			fx.spawn_ult({
				"mesh": "crystal_cluster", "shader": "surface",
				"p0": cp, "p1": cp - Vector3(0.0, 0.65, 0.0),
				"s0": Vector3(0.95, 1.15, 0.95), "s1": Vector3(0.75, 0.35, 0.75),
				"rot": Vector3(0.12, a, -0.10), "dur": dur,
				"alpha": 0.92, "intensity": 1.25,
				"col_a": emerald, "col_b": glitch_r, "col_c": cave_dark,
				"extra": {"style": 1.0},
			})
		fx.emit_burst(
			t_body, "glitch_bar", glitch_r, emerald, Vector3(20, dur * 0.88, 0.25),
			Vector4(0.18, 0.32, 0.8, 2.2), Vector3.UP, Vector3(0.0, 0.6, 0.0),
			Vector4(140.0, 0.95, 0.0, 1.5), F_ADD
		)


# --- 5. u_chrono: Cryo-Walten "Хроно-Аврора" ------------------------------------------------------

static func _ult_chrono(
	fx: BattleVFX3D.FxPool, phase: String, ctx: Dictionary, dur: float
) -> void:
	var cyan := Color("#24e8ff")
	var mint := Color("#32ffb8")
	var lilac := Color("#c87eff")
	var ice_w := Color("#effbff")
	var c_feet: Vector3 = ctx["c_feet"]
	var c_head: Vector3 = ctx["c_head"]
	var t_feet: Vector3 = ctx["t_feet"]
	var t_body: Vector3 = ctx["t_body"]
	var cam_yaw: float = float(ctx["cam_yaw"])

	if phase == "charge":
		# Third-eye / crown frost star flare
		fx.spawn_mesh(
			"star3d", c_head + Vector3(0.0, 0.08, 0.16), c_head + Vector3(0.0, 0.12, 0.16),
			Vector3.ONE * 0.22, Vector3.ONE * 0.82,
			cyan, ice_w, Vector3(dur * 0.85, 1.75, 0.0), Vector3(0.0, 0.0, 5.5), MF_BEAM
		)
		# Sweeping aurora borealis curtains arching across the sky
		for i in 2:
			var fi: float = float(i)
			var ap: Vector3 = (
				c_feet.lerp(t_feet, 0.35 + fi * 0.3)
				+ Vector3(0.0, 1.45 + fi * 0.35, -0.75 - fi * 0.45)
			)
			fx.spawn_ult({
				"mesh": "ribbon_arc", "shader": "aurora",
				"p0": ap, "p1": ap + Vector3(0.0, 0.18, 0.0),
				"s0": Vector3(0.85, 0.55, 0.85), "s1": Vector3(1.42, 1.12, 1.18),
				"rot": Vector3(0.06, cam_yaw * 0.5 + fi * 0.25, -0.05 + fi * 0.10),
				"dur": dur * 1.12, "alpha": 0.92, "intensity": 1.65,
				"col_a": cyan, "col_b": mint, "col_c": lilac,
				"extra": {"wave_speed": 2.4 - fi * 0.6},
			})
		# Time-freeze crystalline clock dial opening under caster's feet
		fx.spawn_ult({
			"mesh": "disc", "shader": "clock",
			"p0": c_feet + Vector3(0.0, 0.07, 0.0), "p1": c_feet + Vector3(0.0, 0.07, 0.0),
			"s0": Vector3(0.48, 0.48, 1.0), "s1": Vector3(1.75, 1.75, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 0.8, 0.0),
			"dur": dur, "alpha": 0.92, "intensity": 1.45,
			"col_a": cyan, "col_b": lilac, "col_c": ice_w,
			"extra": {"shatter": 0.0},
		})
		fx.emit_burst(
			c_feet + Vector3(0.0, 0.85, 0.0), "snowflake", cyan, ice_w,
			Vector3(30, dur * 0.95, 0.22), Vector4(0.18, 0.34, 0.3, 0.9),
			Vector3.UP, Vector3(0.0, -0.15, 0.0), Vector4(160.0, 1.15, 0.0, 1.2), F_ALPHA
		)
		fx.flash_light(c_head, cyan, 4.2, dur * 0.8, 7.2)

	elif phase == "release":
		var clk_pos: Vector3 = t_body + Vector3(0.0, 0.72, -0.58)
		var clk_rot := Vector3(-0.08, cam_yaw, 0.0)
		# Sky-spanning northern lights ribbons behind the giant clock!
		var rib_n: int = 3 if fx.density() > 0.6 else 2
		for i in rib_n:
			var fi: float = float(i) - 1.0
			var rp: Vector3 = (
				clk_pos + Vector3(fi * 0.45, 0.82 + absf(fi) * 0.25, -0.45 - absf(fi) * 0.35)
			)
			fx.spawn_ult({
				"mesh": "ribbon_arc", "shader": "aurora",
				"p0": rp, "p1": rp + Vector3(0.0, 0.14, 0.0),
				"s0": Vector3(1.05, 0.75, 0.95), "s1": Vector3(1.62, 1.25, 1.25),
				"rot": Vector3(0.04, cam_yaw * 0.6 + fi * 0.18, fi * 0.08),
				"dur": dur * 1.15, "alpha": 0.94, "intensity": 1.65,
				"col_a": cyan, "col_b": mint, "col_c": lilac,
				"extra": {"wave_speed": 2.8 + fi * 0.7},
			})
		# GIANT CRYSTALLINE ICE CLOCK FACE behind the target!
		fx.spawn_ult({
			"mesh": "disc", "shader": "clock",
			"p0": clk_pos, "p1": clk_pos,
			"s0": Vector3(0.55, 0.55, 1.0), "s1": Vector3(1.82, 1.82, 1.0),
			"rot": clk_rot, "spin": Vector3(0.0, 0.0, 0.25),
			"dur": dur * 1.08, "alpha": 1.0, "intensity": 1.65,
			"col_a": cyan, "col_b": lilac, "col_c": ice_w,
			"extra": {"shatter": 0.0},
		})
		# Spinning crystalline MINUTE hand (fast) + HOUR hand (counter-spin!)
		var h_min: MeshInstance3D = fx.spawn_mesh(
			"clock_hand", clk_pos + Vector3(0.0, 0.0, 0.08), clk_pos + Vector3(0.0, 0.0, 0.08),
			Vector3(1.35, 1.48, 1.2), Vector3(1.55, 1.68, 1.2),
			cyan, ice_w, Vector3(dur * 1.05, 0.98, 0.0),
			Vector3(0.0, 0.0, -7.8), SF_SOLID
		)
		if h_min != null:
			h_min.rotation = clk_rot
		var h_hr: MeshInstance3D = fx.spawn_mesh(
			"clock_hand", clk_pos + Vector3(0.0, 0.0, 0.12), clk_pos + Vector3(0.0, 0.0, 0.12),
			Vector3(1.65, 1.02, 1.2), Vector3(1.85, 1.18, 1.2),
			lilac, ice_w, Vector3(dur * 1.05, 0.98, 0.0),
			Vector3(0.0, 0.0, 3.2), SF_SOLID
		)
		if h_hr != null:
			h_hr.rotation = clk_rot + Vector3(0.0, 0.0, 1.4)
		# Suspended crystalline snow & time rings
		fx.spawn_mesh(
			"ring_wide", t_feet + Vector3(0.0, 0.12, 0.0), t_feet + Vector3(0.0, 0.14, 0.0),
			Vector3(0.45, 1.0, 0.45), Vector3(1.95, 1.0, 1.95),
			cyan, lilac, Vector3(dur * 1.02, 1.45, 0.0), Vector3(0.0, -3.5, 0.0), MF_BEAM
		)
		fx.emit_burst(
			t_body + Vector3(0.0, 0.55, 0.0), "snowflake", cyan, ice_w,
			Vector3(34, dur * 1.05, 0.18), Vector4(0.18, 0.36, 0.25, 0.85),
			Vector3.UP, Vector3(0.0, -0.22, 0.0), Vector4(180.0, 1.35, 0.0, 1.8), F_ALPHA
		)
		fx.flash_light(clk_pos + Vector3(0.0, 0.0, 0.4), cyan, 4.8, dur * 0.85, 7.8)

	elif phase == "hit":
		# THE ICE CLOCK SHATTERS into glittering 3D crystal shards & diamond snow!
		var clk_pos: Vector3 = t_body + Vector3(0.0, 0.68, -0.45)
		fx.spawn_ult({
			"mesh": "disc", "shader": "clock",
			"p0": clk_pos, "p1": clk_pos,
			"s0": Vector3(1.82, 1.82, 1.0), "s1": Vector3(2.38, 2.38, 1.0),
			"rot": Vector3(-0.08, cam_yaw, 0.0), "spin": Vector3(0.0, 0.0, -0.6),
			"dur": 0.48, "alpha": 1.0, "intensity": 2.0,
			"col_a": cyan, "col_b": lilac, "col_c": ice_w,
			"extra": {"shatter": 0.15}, "shatter_anim": true,
		})
		# 8 radial 3D ice crystal shards blasting outward from the shattering clock!
		var sh_n: int = 8 if fx.density() > 0.6 else 5
		for i in sh_n:
			var a: float = float(i) / float(sh_n) * TAU + 0.2
			var sp: Vector3 = t_body + Vector3(cos(a) * 0.28, 0.35 + sin(a) * 0.28, -0.15)
			var ep: Vector3 = t_body + Vector3(cos(a) * 2.15, 0.45 + sin(a) * 1.45, 0.45)
			var sh: MeshInstance3D = fx.spawn_mesh(
				"shard", sp, ep, Vector3.ONE * 0.92, Vector3.ONE * 0.65,
				cyan if i % 2 == 0 else lilac, ice_w,
				Vector3(0.56, 0.98, 0.18), Vector3(7.0, 9.0, 6.0), SF_SOLID
			)
			if sh != null:
				VfxAssets.orient_along(sh, sp, ep)
		# Glacial shockwave rings + vertical aurora prism flash
		fx.spawn_mesh(
			"ring_wide", t_body, t_body, Vector3(0.35, 1.0, 0.35), Vector3(2.65, 1.0, 2.65),
			cyan, ice_w, Vector3(0.50, 1.85, 0.0), Vector3(0.0, 5.5, 0.0), MF_BEAM
		)
		var r2: MeshInstance3D = fx.spawn_mesh(
			"ring_wide", t_body, t_body, Vector3(0.28, 1.0, 0.28), Vector3(2.25, 1.0, 2.25),
			lilac, mint, Vector3(0.52, 1.65, 0.0), Vector3(0.0, -5.0, 0.0), MF_BEAM
		)
		if r2 != null:
			r2.rotation = Vector3(0.45, 0.2, -0.35)
		fx.spawn_mesh(
			"star3d", t_body, t_body, Vector3.ONE * 0.40, Vector3.ONE * 2.05,
			cyan, ice_w, Vector3(0.36, 1.95, 0.0), Vector3(2.0, 8.0, 6.0), MF_BEAM
		)
		fx.emit_burst(
			t_body, "shard", cyan, ice_w, Vector3(34, 0.72, 0.94),
			Vector4(0.22, 0.42, 3.0, 6.2), Vector3.UP, Vector3(0.0, -3.4, 0.0),
			Vector4(175.0, 0.35, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_body, "snowflake", lilac, ice_w, Vector3(30, 0.82, 0.90),
			Vector4(0.22, 0.40, 2.2, 4.8), Vector3.UP, Vector3(0.0, -1.6, 0.0),
			Vector4(180.0, 0.45, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_body, "star", mint, ice_w, Vector3(26, 0.56, 0.94),
			Vector4(0.18, 0.34, 3.2, 6.4), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 0.30, 0.0, 0.0), F_ADD
		)
		fx.flash_light(t_body + Vector3(0.0, 0.35, 0.0), ice_w, 6.2, 0.44, 8.5)

	else:  # finale
		fx.spawn_ult({
			"mesh": "ribbon_arc", "shader": "aurora",
			"p0": t_body + Vector3(0.0, 1.35, -0.65), "p1": t_body + Vector3(0.0, 1.55, -0.65),
			"s0": Vector3(1.35, 0.95, 1.05), "s1": Vector3(1.55, 1.08, 1.15),
			"rot": Vector3(0.05, cam_yaw * 0.5, 0.04),
			"dur": dur, "alpha": 0.78, "intensity": 1.45,
			"col_a": cyan, "col_b": mint, "col_c": lilac,
			"extra": {"wave_speed": 1.8},
		})
		fx.emit_burst(
			t_body + Vector3(0.0, 1.15, 0.0), "snowflake", cyan, ice_w,
			Vector3(32, dur * 0.98, 0.16), Vector4(0.16, 0.30, 0.35, 1.0),
			Vector3.DOWN, Vector3(0.0, -0.9, 0.0), Vector4(120.0, 1.45, 0.0, 0.0), F_ALPHA
		)
