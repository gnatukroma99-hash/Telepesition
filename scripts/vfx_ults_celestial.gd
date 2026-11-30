class_name VfxUltsCelestial
extends RefCounted
## Ultimate VFX choreography for u_eclipse (Astral-Winky), u_supernova (Solar-Po), u_chrono (Cryo).

const F_ALPHA: int = VfxAssets.F_ALPHA
const F_ADD: int = VfxAssets.F_ADD
const F_ADD_ALIGN: int = VfxAssets.F_ADD_ALIGN
const SF_SOLID: int = VfxAssets.SF_SOLID
const SF_VFADE: int = VfxAssets.SF_VFADE
const MF_BEAM: int = VfxAssets.MF_BEAM
const MF_WIPE: int = VfxAssets.MF_WIPE


# --- 1. u_eclipse: Astral-Winky "Галактическое Затмение" ------------------------------------------

static func eclipse(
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
		# Frame the eclipse halo & tentacles behind the hero aligned with caster facing
		var caster_yaw: float = atan2(fwd.x, fwd.z)
		var halo_pt: Vector3 = c_scr - fwd * 0.88 + Vector3(0.0, 0.56, 0.0)
		fx.spawn_ult({
			"mesh": "disc", "shader": "eclipse",
			"p0": halo_pt, "p1": halo_pt + Vector3(0.0, 0.14, 0.0),
			"s0": Vector3(0.55, 0.55, 1.0), "s1": Vector3(1.65, 1.65, 1.0),
			"rot": Vector3(-0.04, caster_yaw, 0.0), "spin": Vector3(0.0, 0.0, -1.6),
			"dur": dur, "alpha": 1.0, "intensity": 1.55,
			"col_a": violet, "col_b": cyan, "col_c": magenta,
			"extra": {"rune_ring": 1.0, "hole_radius": 0.28},
		})
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": c_feet + Vector3(0.0, 0.06, 0.0), "p1": c_feet + Vector3(0.0, 0.08, 0.0),
			"s0": Vector3(0.55, 0.55, 1.0), "s1": Vector3(1.95, 1.95, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 1.3, 0.0),
			"dur": dur, "alpha": 0.95, "intensity": 1.55,
			"col_a": violet, "col_b": cyan, "col_c": magenta,
			"extra": {"mode": 0.0, "star_points": 6.0},
		})
		var t_cnt: int = 4 if fx.density() > 0.6 else 2
		for i in t_cnt:
			var ang: float = (float(i) - float(t_cnt - 1) * 0.5) * 0.62
			var base: Vector3 = c_scr - fwd * 0.52 + side * sin(ang) * 0.68
			var tip: Vector3 = base - fwd * 0.65 + side * sin(ang) * 1.25 + Vector3(0.0, 0.95, 0.0)
			var m: MeshInstance3D = fx.spawn_ult({
				"mesh": "whip_tentacle", "shader": "surface",
				"p0": base, "p1": base,
				"s0": Vector3(0.40, 0.40, 0.25), "s1": Vector3(0.95, 0.95, 1.30),
				"dur": dur, "alpha": 0.96, "intensity": 1.25,
				"col_a": violet, "col_b": cyan, "col_c": void_b,
				"extra": {"style": 2.0},
			})
			if m != null:
				VfxAssets.orient_along(m, base, tip)
		fx.emit_burst(
			halo_pt, "star", cyan, magenta, Vector3(26, dur * 0.88, 0.25),
			Vector4(0.16, 0.30, 0.2, 0.6), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 1.25, -4.8, 3.2), F_ADD
		)
		fx.emit_burst(
			c_feet + Vector3(0.0, 0.30, 0.0) - fwd * 0.45, "smoke", Color("#220b45"), violet,
			Vector3(14, dur * 0.85, 0.4), Vector4(0.28, 0.44, 0.4, 1.1),
			Vector3.UP, Vector3(0.0, 0.6, 0.0), Vector4(120.0, 0.65, 0.0, 2.0), F_ALPHA
		)
		fx.flash_light(halo_pt, cyan, 4.0, dur * 0.75, 6.5)

	elif phase == "release":
		var sky_pt: Vector3 = t_body + Vector3(0.0, 1.25, -0.55)
		fx.spawn_ult({
			"mesh": "disc", "shader": "eclipse",
			"p0": sky_pt, "p1": sky_pt,
			"s0": Vector3(0.55, 0.55, 1.0), "s1": Vector3(1.88, 1.88, 1.0),
			"rot": Vector3(-0.14, cam_yaw, 0.0), "spin": Vector3(0.0, 0.0, -1.2),
			"dur": dur * 1.12, "alpha": 1.0, "intensity": 1.75,
			"col_a": violet, "col_b": cyan, "col_c": magenta,
			"extra": {"rune_ring": 1.0, "hole_radius": 0.34},
		})
		var acc: MeshInstance3D = fx.spawn_mesh(
			"ring", sky_pt, sky_pt,
			Vector3(0.75, 1.0, 0.75), Vector3(2.25, 1.0, 2.25),
			cyan, magenta, Vector3(dur * 1.05, 1.18, 0.0),
			Vector3(0.0, 4.8, 0.0), MF_BEAM
		)
		if acc != null:
			acc.rotation = Vector3(0.45, cam_yaw, -0.32)
		var lash_n: int = 6 if fx.density() > 0.6 else 3
		for i in lash_n:
			var a: float = float(i) / float(lash_n) * TAU + 0.3
			var src: Vector3 = (
				c_scr + side * cos(a) * 0.35 if i < 2
				else sky_pt + Vector3(cos(a) * 0.62, sin(a) * 0.42, -0.05)
			)
			var dst: Vector3 = t_body + Vector3(cos(a) * 0.22, sin(a) * 0.18, 0.0)
			var dist: float = maxf(0.6, src.distance_to(dst))
			fx.schedule(float(i) * (dur * 0.07), func() -> void:
				var wh: MeshInstance3D = fx.spawn_ult({
					"mesh": "whip_tentacle", "shader": "surface",
					"p0": src, "p1": src,
					"s0": Vector3(1.05, 1.05, 0.22), "s1": Vector3(1.15, 1.15, dist * 1.04),
					"dur": dur * 0.78, "alpha": 0.98, "intensity": 1.25,
					"col_a": violet, "col_b": cyan, "col_c": void_b,
					"extra": {"style": 2.0},
				})
				if wh != null:
					VfxAssets.orient_along(wh, src, dst)
				var bm: MeshInstance3D = fx.spawn_mesh(
					"beam", src, src, Vector3(0.11, 0.11, dist), Vector3(0.05, 0.05, dist),
					cyan, magenta, Vector3(dur * 0.62, 1.25, 1.0), Vector3.ZERO, MF_BEAM | MF_WIPE
				)
				if bm != null:
					VfxAssets.orient_along(bm, src, dst)
			)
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
			"ring", t_body, t_body, Vector3(0.32, 1.0, 0.32), Vector3(2.55, 1.0, 2.55),
			cyan, star_w, Vector3(0.48, 1.18, 0.0), Vector3(0.0, 6.5, 0.0), MF_BEAM
		)
		if r1 != null:
			r1.rotation = Vector3(0.42, 0.2, -0.28)
		var r2: MeshInstance3D = fx.spawn_mesh(
			"ring", t_body, t_body, Vector3(0.28, 1.0, 0.28), Vector3(2.25, 1.0, 2.25),
			magenta, cyan, Vector3(0.54, 1.15, 0.0), Vector3(0.0, -5.5, 0.0), MF_BEAM
		)
		if r2 != null:
			r2.rotation = Vector3(-0.38, -0.3, 0.34)
		fx.spawn_mesh(
			"star3d", t_body, t_body, Vector3.ONE * 0.38, Vector3.ONE * 1.85,
			cyan, star_w, Vector3(0.36, 1.35, 0.0), Vector3(3.0, 9.0, 5.0), MF_BEAM
		)
		for i in 4:
			var a: float = float(i) * (PI * 0.5) + 0.4
			var off := Vector3(cos(a) * 0.68, 0.0, sin(a) * 0.68)
			var td: MeshInstance3D = fx.spawn_ult({
				"mesh": "whip_tentacle", "shader": "surface",
				"p0": t_feet + off, "p1": t_feet + off,
				"s0": Vector3(0.88, 0.88, 0.35), "s1": Vector3(1.05, 1.05, 1.55),
				"dur": 0.62, "alpha": 0.96, "intensity": 1.25,
				"col_a": violet, "col_b": cyan, "col_c": void_b,
				"extra": {"style": 2.0},
			})
			if td != null:
				VfxAssets.orient_along(td, t_feet + off, t_body + off * 0.6 + Vector3(0.0, 1.5, 0.0))
		fx.emit_burst(
			t_body, "star", magenta, cyan, Vector3(38, 0.72, 0.92),
			Vector4(0.20, 0.40, 2.8, 6.0), Vector3.UP, Vector3(0.0, -1.0, 0.0),
			Vector4(180.0, 0.35, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_body, "spark", cyan, star_w, Vector3(34, 0.52, 0.95),
			Vector4(0.18, 0.34, 3.8, 7.2), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 0.25, 0.0, 0.0), F_ADD_ALIGN
		)
		fx.emit_burst(
			t_body, "smoke", Color("#190833"), violet, Vector3(12, 0.68, 0.85),
			Vector4(0.26, 0.44, 1.4, 2.8), Vector3.UP, Vector3(0.0, 1.0, 0.0),
			Vector4(150.0, 0.55, 0.0, 2.5), F_ALPHA
		)
		fx.flash_light(t_body, cyan, 5.2, 0.42, 8.2)

	else:  # finale
		fx.spawn_ult({
			"mesh": "disc", "shader": "eclipse",
			"p0": t_body + Vector3(0.0, 0.92, -0.45), "p1": t_body + Vector3(0.0, 1.15, -0.45),
			"s0": Vector3(1.25, 1.25, 1.0), "s1": Vector3(1.52, 1.52, 1.0),
			"rot": Vector3(-0.12, cam_yaw, 0.0), "spin": Vector3(0.0, 0.0, -0.7),
			"dur": dur, "alpha": 0.72, "intensity": 1.28,
			"col_a": violet, "col_b": cyan, "col_c": magenta,
			"extra": {"rune_ring": 1.0, "hole_radius": 0.24},
		})
		fx.emit_burst(
			t_body, "star", cyan, magenta, Vector3(30, dur * 0.95, 0.25),
			Vector4(0.16, 0.30, 0.6, 1.6), Vector3.UP, Vector3(0.0, 0.45, 0.0),
			Vector4(130.0, 1.25, 0.0, 1.8), F_ADD
		)


# --- 2. u_supernova: Solar-Po "Сердце Сверхновой" -------------------------------------------------

static func supernova(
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
		# Align halo & wing flare to caster facing behind Solar-Po so face & real wings shine clear
		var caster_yaw: float = atan2(fwd.x, fwd.z)
		var heart_pos: Vector3 = c_scr + fwd * 0.34 - Vector3(0.0, 0.04, 0.0)
		var back_halo: Vector3 = c_scr - fwd * 0.76 + Vector3(0.0, 0.50, 0.0)
		fx.spawn_ult({
			"mesh": "heart3d", "shader": "surface",
			"p0": heart_pos, "p1": heart_pos + Vector3(0.0, 0.08, 0.0),
			"s0": Vector3.ONE * 0.30, "s1": Vector3.ONE * 0.54,
			"rot": Vector3(0.0, caster_yaw, 0.0), "spin": Vector3(0.0, 1.2, 0.0),
			"dur": dur, "alpha": 1.0, "intensity": 1.05,
			"col_a": Color("#ff2e86"), "col_b": gold, "col_c": cream,
			"extra": {"style": 3.0},
		})
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": back_halo, "p1": back_halo + Vector3(0.0, 0.14, 0.0),
			"s0": Vector3(0.50, 0.50, 1.0), "s1": Vector3(1.55, 1.55, 1.0),
			"rot": Vector3(0.0, caster_yaw, 0.0), "spin": Vector3(0.0, 0.0, 1.6),
			"dur": dur, "alpha": 0.78, "intensity": 1.08,
			"col_a": gold, "col_b": pink, "col_c": cream,
			"extra": {"mode": 1.0, "star_points": 8.0},
		})
		for w_sign: float in [1.0, -1.0]:
			fx.spawn_ult({
				"mesh": "wing_flare", "shader": "surface",
				"p0": c_scr - fwd * 0.68 + Vector3(0.0, 0.24, 0.0),
				"p1": c_scr - fwd * 0.74 + Vector3(0.0, 0.34, 0.0),
				"s0": Vector3(0.45 * w_sign, 0.45, 0.45),
				"s1": Vector3(1.22 * w_sign, 1.22, 1.05),
				"rot": Vector3(0.0, caster_yaw, -0.10 * w_sign),
				"spin": Vector3(0.0, 0.0, 0.14 * w_sign),
				"dur": dur, "alpha": 0.85, "intensity": 1.12,
				"col_a": gold, "col_b": pink, "col_c": cream,
				"extra": {"style": 3.0},
			})
		var drop_n: int = 5 if fx.density() > 0.6 else 3
		for i in drop_n:
			fx.spawn_ult({
				"mesh": "drop3d", "shader": "surface",
				"p0": c_feet + Vector3(0.0, 0.62, 0.0), "p1": c_feet + Vector3(0.0, 0.85, 0.0),
				"s0": Vector3.ONE * 0.40, "s1": Vector3.ONE * 0.62,
				"spin": Vector3(0.0, 3.0, 0.0), "dur": dur,
				"alpha": 0.96, "intensity": 1.12,
				"col_a": pink, "col_b": rose, "col_c": cream,
				"extra": {"style": 3.0},
				"orbit_rad": 1.38, "orbit_spd": 2.4, "orbit_ang": float(i) * (TAU / float(drop_n)),
			})
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": c_feet + Vector3(0.0, 0.08, 0.0), "p1": c_feet + Vector3(0.0, 0.10, 0.0),
			"s0": Vector3(0.55, 0.55, 1.0), "s1": Vector3(1.85, 1.85, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 1.4, 0.0),
			"dur": dur, "alpha": 0.88, "intensity": 1.15,
			"col_a": pink, "col_b": gold, "col_c": cream,
			"extra": {"mode": 0.0, "star_points": 5.0},
		})
		fx.emit_burst(
			back_halo, "star", gold, pink, Vector3(26, dur * 0.88, 0.25),
			Vector4(0.16, 0.28, 0.3, 0.8), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 1.25, -4.6, 3.0), F_ADD
		)
		fx.flash_light(back_halo, gold, 3.6, dur * 0.8, 7.0)

	elif phase == "release":
		var sun_p0: Vector3 = c_scr + Vector3(0.0, 0.45, 0.0)
		var sun_p1: Vector3 = t_body + Vector3(0.0, 1.32, -0.15)
		fx.spawn_ult({
			"mesh": "sphere", "shader": "surface",
			"p0": sun_p0, "p1": sun_p1,
			"s0": Vector3.ONE * 0.48, "s1": Vector3.ONE * 1.28,
			"spin": Vector3(1.2, 3.5, 0.8), "dur": dur * 1.05, "arc_h": 0.45,
			"alpha": 1.0, "intensity": 1.18,
			"col_a": Color("#ff9810"), "col_b": pink, "col_c": cream,
			"extra": {"style": 3.0},
		})
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": sun_p0, "p1": sun_p1,
			"s0": Vector3(0.68, 0.68, 1.0), "s1": Vector3(2.15, 2.15, 1.0),
			"rot": Vector3(-0.10, cam_yaw, 0.0), "spin": Vector3(0.0, 0.0, 2.2),
			"dur": dur * 1.08, "arc_h": 0.45, "alpha": 0.86, "intensity": 1.15,
			"col_a": gold, "col_b": pink, "col_c": cream,
			"extra": {"mode": 1.0, "star_points": 10.0},
		})
		var mid_sky: Vector3 = c_scr.lerp(sun_p1, 0.5) + Vector3(0.0, 0.25, -0.45)
		fx.spawn_ult({
			"mesh": "ribbon_arc", "shader": "aurora",
			"p0": mid_sky, "p1": mid_sky + Vector3(0.0, 0.18, 0.0),
			"s0": Vector3(0.75, 0.52, 0.85), "s1": Vector3(1.18, 0.86, 1.12),
			"rot": Vector3(0.14, cam_yaw * 0.6, 0.08),
			"dur": dur * 1.02, "alpha": 0.82, "intensity": 1.12,
			"col_a": gold, "col_b": butter, "col_c": pink,
			"extra": {"wave_speed": 3.0},
		})
		fx.emit_burst(
			sun_p1, "drop", pink, rose, Vector3(26, dur * 0.92, 0.32),
			Vector4(0.22, 0.38, 0.4, 1.2), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 1.15, -4.6, 3.8), F_ALPHA
		)
		fx.emit_burst(
			sun_p1, "star", gold, cream, Vector3(28, dur * 0.9, 0.3),
			Vector4(0.18, 0.34, 0.6, 1.8), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 0.95, -5.0, 2.8), F_ADD
		)
		fx.flash_light(sun_p1, butter, 4.4, dur * 0.85, 8.0)

	elif phase == "hit":
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": t_body + Vector3(0.0, 0.25, -0.25), "p1": t_body + Vector3(0.0, 0.35, -0.25),
			"s0": Vector3(0.55, 0.55, 1.0), "s1": Vector3(2.65, 2.65, 1.0),
			"rot": Vector3(-0.10, cam_yaw, 0.0), "spin": Vector3(0.0, 0.0, -1.8),
			"dur": maxf(0.62, dur), "alpha": 0.88, "intensity": 1.18,
			"col_a": gold, "col_b": pink, "col_c": cream,
			"extra": {"mode": 1.0, "star_points": 12.0},
		})
		fx.spawn_mesh(
			"sphere", t_body, t_body, Vector3.ONE * 0.42, Vector3.ONE * 1.95,
			Color("#ff9810"), pink, Vector3(0.46, 0.65, 0.0), Vector3(0.0, 4.5, 0.0)
		)
		var ray_n: int = 8 if fx.density() > 0.6 else 4
		for i in ray_n:
			var a: float = float(i) / float(ray_n) * TAU + 0.25
			var rdir := Vector3(cos(a) * 1.5, 0.58 + sin(a * 2.0) * 0.48, sin(a) * 0.7)
			var beam: MeshInstance3D = fx.spawn_mesh(
				"cone", t_body, t_body, Vector3(0.24, 0.24, 0.45), Vector3(0.56, 0.56, 2.55),
				gold if i % 2 == 0 else pink, cream,
				Vector3(0.50, 0.82, 0.0), Vector3.ZERO, SF_VFADE
			)
			if beam != null:
				VfxAssets.orient_along(beam, t_body, t_body + rdir)
		fx.spawn_mesh(
			"ring", t_feet + Vector3(0.0, 0.12, 0.0), t_feet + Vector3(0.0, 0.24, 0.0),
			Vector3(0.42, 1.0, 0.42), Vector3(2.55, 1.0, 2.55),
			gold, cream, Vector3(0.54, 0.95, 0.0), Vector3(0.0, 5.5, 0.0), MF_BEAM
		)
		var rp: MeshInstance3D = fx.spawn_mesh(
			"ring", t_body, t_body, Vector3(0.35, 1.0, 0.35), Vector3(2.15, 1.0, 2.15),
			pink, cream, Vector3(0.50, 0.92, 0.0), Vector3(0.0, -5.0, 0.0), MF_BEAM
		)
		if rp != null:
			rp.rotation = Vector3(0.42, 0.0, -0.34)
		fx.emit_burst(
			t_body, "drop", pink, rose, Vector3(34, 0.78, 0.92),
			Vector4(0.24, 0.44, 2.6, 5.4), Vector3.UP, Vector3(0.0, -3.2, 0.0),
			Vector4(150.0, 0.35, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_body, "star", gold, cream, Vector3(32, 0.68, 0.94),
			Vector4(0.20, 0.38, 3.0, 6.2), Vector3.UP, Vector3(0.0, -0.8, 0.0),
			Vector4(180.0, 0.30, 0.0, 0.0), F_ADD
		)
		fx.emit_burst(
			t_body, "heart", pink, butter, Vector3(16, 0.74, 0.88),
			Vector4(0.22, 0.38, 2.0, 4.2), Vector3.UP, Vector3(0.0, -1.4, 0.0),
			Vector4(140.0, 0.35, 0.0, 0.0), F_ALPHA
		)
		fx.flash_light(t_body + Vector3(0.0, 0.4, 0.0), butter, 5.2, 0.46, 8.5)

	else:  # finale
		fx.spawn_mesh(
			"pillar", t_feet, t_feet, Vector3(0.82, 0.82, 0.82), Vector3(1.45, 2.10, 1.45),
			gold, cream, Vector3(dur, 0.45, 0.0), Vector3(0.0, 2.0, 0.0), SF_VFADE
		)
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": t_body + Vector3(0.0, 1.15, -0.35), "p1": t_body + Vector3(0.0, 1.35, -0.35),
			"s0": Vector3(1.15, 1.15, 1.0), "s1": Vector3(1.48, 1.48, 1.0),
			"rot": Vector3(-0.32, cam_yaw, 0.0), "spin": Vector3(0.0, 0.0, 0.9),
			"dur": dur, "alpha": 0.72, "intensity": 1.12,
			"col_a": pink, "col_b": gold, "col_c": cream,
			"extra": {"mode": 0.0, "star_points": 5.0},
		})
		fx.emit_burst(
			t_body + Vector3(0.0, 0.8, 0.0), "drop", pink, rose, Vector3(22, dur * 0.95, 0.2),
			Vector4(0.18, 0.32, 0.4, 1.2), Vector3.DOWN, Vector3(0.0, -1.2, 0.0),
			Vector4(120.0, 1.25, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_body + side * 0.2, "star", gold, cream, Vector3(24, dur * 0.9, 0.25),
			Vector4(0.16, 0.30, 0.6, 1.6), Vector3.UP, Vector3(0.0, 0.6, 0.0),
			Vector4(140.0, 1.2, 0.0, 1.5), F_ADD
		)


# --- 3. u_chrono: Cryo-Walten "Хроно-Аврора" ------------------------------------------------------

static func chrono(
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
		var fwd: Vector3 = ctx["fwd"]
		# Place star glint above crown & snowflakes behind hero so Cryo-Walten's face shines clear
		var crown_pt: Vector3 = c_head + Vector3(0.0, 0.52, 0.0) - fwd * 0.18
		fx.spawn_mesh(
			"star3d", crown_pt, crown_pt + Vector3(0.0, 0.08, 0.0),
			Vector3.ONE * 0.18, Vector3.ONE * 0.52,
			cyan, ice_w, Vector3(dur * 0.85, 1.55, 0.0), Vector3(0.0, 0.0, 5.5), MF_BEAM
		)
		for i in 2:
			var fi: float = float(i)
			var ap: Vector3 = (
				c_feet.lerp(t_feet, 0.35 + fi * 0.3)
				+ Vector3(0.0, 1.55 + fi * 0.35, -0.75 - fi * 0.45)
			)
			fx.spawn_ult({
				"mesh": "ribbon_arc", "shader": "aurora",
				"p0": ap, "p1": ap + Vector3(0.0, 0.18, 0.0),
				"s0": Vector3(0.85, 0.55, 0.85), "s1": Vector3(1.42, 1.05, 1.18),
				"rot": Vector3(0.06, cam_yaw * 0.5 + fi * 0.25, -0.05 + fi * 0.10),
				"dur": dur * 1.12, "alpha": 0.90, "intensity": 1.18,
				"col_a": cyan, "col_b": mint, "col_c": lilac,
				"extra": {"wave_speed": 2.4 - fi * 0.6},
			})
		fx.spawn_ult({
			"mesh": "disc", "shader": "clock",
			"p0": c_feet + Vector3(0.0, 0.07, 0.0), "p1": c_feet + Vector3(0.0, 0.07, 0.0),
			"s0": Vector3(0.48, 0.48, 1.0), "s1": Vector3(1.85, 1.85, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 0.8, 0.0),
			"dur": dur, "alpha": 0.92, "intensity": 1.22,
			"col_a": cyan, "col_b": lilac, "col_c": ice_w,
			"extra": {"shatter": 0.0},
		})
		fx.emit_burst(
			c_feet + Vector3(0.0, 1.15, 0.0) - fwd * 0.55, "snowflake", cyan, ice_w,
			Vector3(24, dur * 0.95, 0.22), Vector4(0.14, 0.26, 0.3, 0.8),
			Vector3.UP, Vector3(0.0, -0.15, 0.0), Vector4(160.0, 1.35, 0.0, 1.2), F_ALPHA
		)
		fx.flash_light(crown_pt, cyan, 3.6, dur * 0.8, 7.2)

	elif phase == "release":
		var clk_pos: Vector3 = t_body + Vector3(0.0, 0.78, -0.58)
		var clk_rot := Vector3(-0.08, cam_yaw, 0.0)
		var rib_n: int = 3 if fx.density() > 0.6 else 2
		for i in rib_n:
			var fi: float = float(i) - 1.0
			var rp: Vector3 = (
				clk_pos + Vector3(fi * 0.45, 0.85 + absf(fi) * 0.22, -0.45 - absf(fi) * 0.35)
			)
			fx.spawn_ult({
				"mesh": "ribbon_arc", "shader": "aurora",
				"p0": rp, "p1": rp + Vector3(0.0, 0.14, 0.0),
				"s0": Vector3(1.05, 0.72, 0.95), "s1": Vector3(1.62, 1.18, 1.25),
				"rot": Vector3(0.04, cam_yaw * 0.6 + fi * 0.18, fi * 0.08),
				"dur": dur * 1.15, "alpha": 0.92, "intensity": 1.18,
				"col_a": cyan, "col_b": mint, "col_c": lilac,
				"extra": {"wave_speed": 2.8 + fi * 0.7},
			})
		fx.spawn_ult({
			"mesh": "disc", "shader": "clock",
			"p0": clk_pos, "p1": clk_pos,
			"s0": Vector3(0.55, 0.55, 1.0), "s1": Vector3(1.82, 1.82, 1.0),
			"rot": clk_rot, "spin": Vector3(0.0, 0.0, 0.25),
			"dur": dur * 1.08, "alpha": 1.0, "intensity": 1.25,
			"col_a": cyan, "col_b": lilac, "col_c": ice_w,
			"extra": {"shatter": 0.0},
		})
		# High-contrast golden-sapphire crystalline clock hands spinning visibly in front of dial
		var h_min: MeshInstance3D = fx.spawn_mesh(
			"clock_hand", clk_pos + Vector3(0.0, 0.0, 0.12), clk_pos + Vector3(0.0, 0.0, 0.12),
			Vector3(1.15, 1.32, 1.1), Vector3(1.25, 1.48, 1.1),
			Color("#1c3a8a"), Color("#ffe680"), Vector3(dur * 1.05, 1.0, 0.0),
			Vector3(0.0, 0.0, -7.8), SF_SOLID
		)
		if h_min != null:
			h_min.rotation = clk_rot
		var h_hr: MeshInstance3D = fx.spawn_mesh(
			"clock_hand", clk_pos + Vector3(0.0, 0.0, 0.16), clk_pos + Vector3(0.0, 0.0, 0.16),
			Vector3(1.38, 0.88, 1.1), Vector3(1.48, 0.98, 1.1),
			Color("#5e24b8"), Color("#fff0a8"), Vector3(dur * 1.05, 1.0, 0.0),
			Vector3(0.0, 0.0, 3.2), SF_SOLID
		)
		if h_hr != null:
			h_hr.rotation = clk_rot + Vector3(0.0, 0.0, 1.4)
		fx.spawn_mesh(
			"ring", t_feet + Vector3(0.0, 0.12, 0.0), t_feet + Vector3(0.0, 0.14, 0.0),
			Vector3(0.45, 1.0, 0.45), Vector3(1.95, 1.0, 1.95),
			cyan, lilac, Vector3(dur * 1.02, 1.15, 0.0), Vector3(0.0, -3.5, 0.0), MF_BEAM
		)
		fx.emit_burst(
			t_body + Vector3(0.0, 0.55, 0.0), "snowflake", cyan, ice_w,
			Vector3(34, dur * 1.05, 0.18), Vector4(0.18, 0.34, 0.25, 0.85),
			Vector3.UP, Vector3(0.0, -0.22, 0.0), Vector4(180.0, 1.35, 0.0, 1.8), F_ALPHA
		)
		fx.flash_light(clk_pos + Vector3(0.0, 0.0, 0.4), cyan, 4.0, dur * 0.85, 7.8)

	elif phase == "hit":
		var clk_pos: Vector3 = t_body + Vector3(0.0, 0.68, -0.45)
		fx.spawn_ult({
			"mesh": "disc", "shader": "clock",
			"p0": clk_pos, "p1": clk_pos,
			"s0": Vector3(1.82, 1.82, 1.0), "s1": Vector3(2.38, 2.38, 1.0),
			"rot": Vector3(-0.08, cam_yaw, 0.0), "spin": Vector3(0.0, 0.0, -0.6),
			"dur": 0.48, "alpha": 1.0, "intensity": 1.35,
			"col_a": cyan, "col_b": lilac, "col_c": ice_w,
			"extra": {"shatter": 0.15}, "shatter_anim": true,
		})
		var sh_n: int = 10 if fx.density() > 0.6 else 5
		for i in sh_n:
			var a: float = float(i) / float(sh_n) * TAU + 0.2
			var sp: Vector3 = t_body + Vector3(cos(a) * 0.28, 0.35 + sin(a) * 0.28, -0.15)
			var ep: Vector3 = t_body + Vector3(cos(a) * 2.15, 0.45 + sin(a) * 1.45, 0.45)
			var sh: MeshInstance3D = fx.spawn_mesh(
				"shard", sp, ep, Vector3.ONE * 0.92, Vector3.ONE * 0.68,
				cyan if i % 2 == 0 else lilac, ice_w,
				Vector3(0.56, 0.98, 0.18), Vector3(7.0, 9.0, 6.0), SF_SOLID
			)
			if sh != null:
				VfxAssets.orient_along(sh, sp, ep)
		fx.spawn_mesh(
			"ring", t_body, t_body, Vector3(0.35, 1.0, 0.35), Vector3(2.55, 1.0, 2.55),
			cyan, ice_w, Vector3(0.50, 0.85, 0.0), Vector3(0.0, 5.5, 0.0), MF_BEAM
		)
		var r2: MeshInstance3D = fx.spawn_mesh(
			"ring", t_body, t_body, Vector3(0.28, 1.0, 0.28), Vector3(2.15, 1.0, 2.15),
			lilac, mint, Vector3(0.52, 0.82, 0.0), Vector3(0.0, -5.0, 0.0), MF_BEAM
		)
		if r2 != null:
			r2.rotation = Vector3(0.45, 0.2, -0.35)
		fx.spawn_mesh(
			"star3d", t_body, t_body, Vector3.ONE * 0.35, Vector3.ONE * 1.65,
			cyan, ice_w, Vector3(0.36, 1.25, 0.0), Vector3(2.0, 8.0, 6.0), MF_BEAM
		)
		fx.emit_burst(
			t_body, "shard", cyan, ice_w, Vector3(34, 0.72, 0.94),
			Vector4(0.22, 0.40, 3.0, 6.2), Vector3.UP, Vector3(0.0, -3.4, 0.0),
			Vector4(175.0, 0.35, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_body, "snowflake", lilac, ice_w, Vector3(30, 0.82, 0.90),
			Vector4(0.20, 0.38, 2.2, 4.8), Vector3.UP, Vector3(0.0, -1.6, 0.0),
			Vector4(180.0, 0.45, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_body, "star", mint, ice_w, Vector3(26, 0.56, 0.94),
			Vector4(0.18, 0.32, 3.2, 6.4), Vector3.UP, Vector3.ZERO,
			Vector4(180.0, 0.30, 0.0, 0.0), F_ADD
		)
		fx.flash_light(t_body + Vector3(0.0, 0.35, 0.0), ice_w, 5.0, 0.44, 8.5)

	else:  # finale
		fx.spawn_ult({
			"mesh": "ribbon_arc", "shader": "aurora",
			"p0": t_body + Vector3(0.0, 1.25, -0.65), "p1": t_body + Vector3(0.0, 1.45, -0.65),
			"s0": Vector3(1.35, 0.90, 1.05), "s1": Vector3(1.55, 1.05, 1.15),
			"rot": Vector3(0.05, cam_yaw * 0.5, 0.04),
			"dur": dur, "alpha": 0.88, "intensity": 1.18,
			"col_a": cyan, "col_b": mint, "col_c": lilac,
			"extra": {"wave_speed": 1.8},
		})
		fx.emit_burst(
			t_body + Vector3(0.0, 1.15, 0.0), "snowflake", cyan, ice_w,
			Vector3(34, dur * 0.98, 0.16), Vector4(0.16, 0.30, 0.35, 1.0),
			Vector3.DOWN, Vector3(0.0, -0.9, 0.0), Vector4(120.0, 1.45, 0.0, 0.0), F_ALPHA
		)
