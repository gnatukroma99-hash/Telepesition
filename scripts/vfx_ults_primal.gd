class_name VfxUltsPrimal
extends RefCounted
## Multi-hit ultimate VFX choreography for u_carnival (Inferno-Po) and u_army (Cave-Dipsy).

const F_ALPHA: int = VfxAssets.F_ALPHA
const F_ADD: int = VfxAssets.F_ADD
const F_ADD_ALIGN: int = VfxAssets.F_ADD_ALIGN
const SF_SOLID: int = VfxAssets.SF_SOLID
const SF_VFADE: int = VfxAssets.SF_VFADE
const MF_BEAM: int = VfxAssets.MF_BEAM


# --- 1. u_carnival: Inferno-Po "Кошмарный Карнавал" (3 hits) --------------------------------------

static func carnival(
	fx: BattleVFX3D.FxPool, phase: String, ctx: Dictionary, dur: float, hit_idx: int
) -> void:
	var obsidian := Color("#16070d")
	var crimson := Color("#c40f24")
	var flame := Color("#ff3c0e")
	var pumpkin_o := Color("#ea5c0c")
	var hot_gold := Color("#ffdc4a")
	var c_feet: Vector3 = ctx["c_feet"]
	var c_scr: Vector3 = ctx["c_screen"]
	var t_feet: Vector3 = ctx["t_feet"]
	var t_body: Vector3 = ctx["t_body"]

	if phase == "charge":
		var fwd: Vector3 = ctx["fwd"]
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": c_feet + Vector3(0.0, 0.06, 0.0), "p1": c_feet + Vector3(0.0, 0.08, 0.0),
			"s0": Vector3(0.55, 0.55, 1.0), "s1": Vector3(1.95, 1.95, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, -1.6, 0.0),
			"dur": dur, "alpha": 0.90, "intensity": 1.15,
			"col_a": crimson, "col_b": flame, "col_c": hot_gold,
			"extra": {"mode": 2.0, "star_points": 8.0},
		})
		# Wide orbiting pumpkins & rear bat swirl so Inferno-Po's face and wings read clearly
		for i in 3:
			var ang: float = float(i) * (TAU / 3.0) + 0.55
			fx.spawn_ult({
				"mesh": "pumpkin3d", "shader": "surface",
				"p0": c_feet + Vector3(0.0, 0.58, 0.0), "p1": c_feet + Vector3(0.0, 0.72, 0.0),
				"s0": Vector3.ONE * 0.34, "s1": Vector3.ONE * 0.62,
				"rot": Vector3(0.0, 0.12 - float(i) * 0.12, 0.0),
				"spin": Vector3(0.0, 0.18, 0.0), "dur": dur,
				"alpha": 1.0, "intensity": 1.15,
				"col_a": pumpkin_o, "col_b": hot_gold, "col_c": obsidian,
				"extra": {"style": 0.0},
				"orbit_rad": 1.48, "orbit_spd": 2.1, "orbit_ang": ang,
			})
		fx.emit_burst(
			c_feet + Vector3(0.0, 0.78, 0.0) - fwd * 0.65, "bat", obsidian, crimson,
			Vector3(20, dur * 0.90, 0.30), Vector4(0.18, 0.30, 1.0, 2.2),
			Vector3.UP, Vector3(0.0, 0.7, 0.0), Vector4(110.0, 0.85, 0.0, 3.6), F_ALPHA
		)
		fx.emit_burst(
			c_feet + Vector3(0.0, 0.18, 0.0) - fwd * 0.30, "spark", flame, hot_gold,
			Vector3(26, dur * 0.85, 0.25), Vector4(0.16, 0.28, 2.0, 4.0),
			Vector3.UP, Vector3(0.0, 2.6, 0.0), Vector4(55.0, 0.78, 0.0, 2.6), F_ADD_ALIGN
		)
		fx.flash_light(c_scr, flame, 3.8, dur * 0.75, 6.8)

	elif phase == "release":
		for i in 3:
			var ang: float = float(i) * (TAU / 3.0) + 0.45
			fx.spawn_ult({
				"mesh": "pumpkin3d", "shader": "surface",
				"p0": c_scr.lerp(t_body, 0.35) + Vector3(0.0, 0.55, 0.0),
				"p1": t_body + Vector3(0.0, 0.48, 0.0),
				"s0": Vector3.ONE * 0.72, "s1": Vector3.ONE * 1.02,
				"rot": Vector3(0.0, 0.0, 0.0),
				"spin": Vector3(0.0, 0.22, 0.0), "dur": dur * 1.05, "arc_h": 0.45,
				"alpha": 1.0, "intensity": 1.18,
				"col_a": pumpkin_o, "col_b": hot_gold, "col_c": obsidian,
				"extra": {"style": 0.0},
				"orbit_rad": 1.08, "orbit_spd": 4.2, "orbit_ang": ang,
			})
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": t_feet + Vector3(0.0, 0.08, 0.0), "p1": t_feet + Vector3(0.0, 0.08, 0.0),
			"s0": Vector3(0.65, 0.65, 1.0), "s1": Vector3(2.05, 2.05, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 2.2, 0.0),
			"dur": dur * 1.1, "alpha": 0.90, "intensity": 1.18,
			"col_a": crimson, "col_b": flame, "col_c": hot_gold,
			"extra": {"mode": 2.0, "star_points": 8.0},
		})
		var rain_n: int = 6 if fx.density() > 0.6 else 3
		for i in rain_n:
			var fi: float = float(i) - float(rain_n - 1) * 0.5
			var sp: Vector3 = t_body + Vector3(fi * 0.48 - 0.7, 2.9 + absf(fi) * 0.25, fi * 0.22)
			var ep: Vector3 = t_feet + Vector3(fi * 0.40, 0.14, fi * 0.20)
			fx.schedule(float(i) * (dur * 0.09), func() -> void:
				var meteor: MeshInstance3D = fx.spawn_mesh(
					"cone", sp, ep, Vector3(0.36, 0.36, 1.35), Vector3(0.48, 0.48, 1.65),
					flame, hot_gold, Vector3(dur * 0.52, 0.96, 0.0), Vector3.ZERO, SF_SOLID
				)
				if meteor != null:
					VfxAssets.orient_along(meteor, sp, sp + (sp - ep))
				fx.emit_burst(
					sp.lerp(ep, 0.5), "smoke", crimson, pumpkin_o, Vector3(8, 0.45, 0.7),
					Vector4(0.24, 0.42, 0.8, 1.8), Vector3.UP, Vector3(0.0, 1.8, 0.0),
					Vector4(90.0, 0.25, 0.0, 0.0), F_ALPHA
				)
			)
		fx.emit_burst(
			c_scr.lerp(t_body, 0.55) + Vector3(0.0, 0.35, 0.0), "bat", obsidian, crimson,
			Vector3(32, dur * 1.0, 0.32), Vector4(0.28, 0.46, 1.8, 3.6),
			(t_body - c_scr).normalized(), Vector3(0.0, 0.6, 0.0),
			Vector4(65.0, 0.85, 0.0, 4.8), F_ALPHA
		)
		fx.emit_burst(
			t_body + Vector3(0.0, 1.2, 0.0), "spark", pumpkin_o, hot_gold,
			Vector3(36, dur * 0.92, 0.22), Vector4(0.18, 0.34, 3.4, 6.0),
			Vector3(0.2, -1.0, 0.0).normalized(), Vector3(0.0, -3.0, 0.0),
			Vector4(48.0, 1.05, 0.0, 0.0), F_ADD_ALIGN
		)
		fx.flash_light(t_body + Vector3(0.0, 0.8, 0.0), pumpkin_o, 4.2, dur * 0.8, 7.2)

	elif phase == "hit":
		var sc: float = 1.0 + float(mini(hit_idx, 2)) * 0.20
		var dir_ang: float = float(hit_idx) * 2.15 + 0.5
		var dive_src: Vector3 = t_body + Vector3(cos(dir_ang) * 1.45, 1.25, sin(dir_ang) * 0.95)
		fx.spawn_ult({
			"mesh": "pumpkin3d", "shader": "surface",
			"p0": dive_src, "p1": t_body + Vector3(0.0, 0.28, 0.32),
			"s0": Vector3.ONE * (0.78 * sc), "s1": Vector3.ONE * (1.28 * sc),
			"rot": Vector3(0.0, 0.0, 0.0),
			"spin": Vector3(0.0, 1.6, 0.0), "dur": 0.38,
			"alpha": 1.0, "intensity": 1.22,
			"col_a": pumpkin_o, "col_b": hot_gold, "col_c": obsidian,
			"extra": {"style": 0.0},
		})
		fx.spawn_mesh(
			"pillar", t_feet, t_feet,
			Vector3(0.55, 0.55, 0.55) * sc, Vector3(1.38, 1.95, 1.38) * sc,
			crimson, pumpkin_o, Vector3(0.46, 0.72, 0.0), Vector3(0.0, 7.0, 0.0), SF_VFADE
		)
		fx.spawn_mesh(
			"ring", t_feet + Vector3(0.0, 0.1, 0.0), t_feet + Vector3(0.0, 0.24, 0.0),
			Vector3(0.35, 1.0, 0.35) * sc, Vector3(2.15, 1.0, 2.15) * sc,
			flame, hot_gold, Vector3(0.44, 1.18, 0.0), Vector3(0.0, -6.0, 0.0), MF_BEAM
		)
		fx.spawn_mesh(
			"star3d", t_body, t_body, Vector3.ONE * (0.32 * sc), Vector3.ONE * (1.35 * sc),
			flame, hot_gold, Vector3(0.32, 1.28, 0.0), Vector3(4.0, 8.0, 6.0), MF_BEAM
		)
		fx.emit_burst(
			t_body, "smoke", crimson, pumpkin_o, Vector3(16, 0.58, 0.90),
			Vector4(0.28 * sc, 0.48 * sc, 1.6, 3.4), Vector3.UP, Vector3(0.0, 2.4, 0.0),
			Vector4(130.0, 0.32, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_body, "spark", flame, hot_gold, Vector3(30, 0.50, 0.94),
			Vector4(0.18 * sc, 0.34 * sc, 3.4, 6.8), Vector3.UP, Vector3(0.0, 2.6, 0.0),
			Vector4(145.0, 0.25, 0.0, 0.0), F_ADD_ALIGN
		)
		fx.emit_burst(
			t_body + Vector3(0.0, 0.2, 0.0), "bat", obsidian, crimson, Vector3(16, 0.65, 0.88),
			Vector4(0.26, 0.42, 2.2, 4.4), Vector3.UP, Vector3(0.0, 1.1, 0.0),
			Vector4(140.0, 0.3, 0.0, 2.8), F_ALPHA
		)
		fx.flash_light(t_body, pumpkin_o, 4.6 + float(mini(hit_idx, 2)) * 0.5, 0.34, 7.6)

	else:  # finale
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": t_feet + Vector3(0.0, 0.06, 0.0), "p1": t_feet + Vector3(0.0, 0.06, 0.0),
			"s0": Vector3(1.55, 1.55, 1.0), "s1": Vector3(1.85, 1.85, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 0.8, 0.0),
			"dur": dur, "alpha": 0.72, "intensity": 1.12,
			"col_a": crimson, "col_b": flame, "col_c": hot_gold,
			"extra": {"mode": 2.0, "star_points": 8.0},
		})
		fx.emit_burst(
			t_feet + Vector3(0.0, 0.2, 0.0), "spark", flame, hot_gold,
			Vector3(34, dur * 0.95, 0.18), Vector4(0.16, 0.30, 1.4, 3.0),
			Vector3.UP, Vector3(0.0, 1.8, 0.0), Vector4(75.0, 1.25, 0.0, 2.4), F_ADD_ALIGN
		)
		fx.emit_burst(
			t_body, "bat", obsidian, crimson, Vector3(18, dur * 0.9, 0.3),
			Vector4(0.24, 0.38, 1.2, 2.6), Vector3.UP, Vector3(0.0, 0.8, 0.0),
			Vector4(120.0, 0.85, 0.0, 3.2), F_ALPHA
		)


# --- 2. u_army: Cave-Dipsy "Армия Ну-Ну" (4 hits) -------------------------------------------------

static func army(
	fx: BattleVFX3D.FxPool, phase: String, ctx: Dictionary, dur: float, hit_idx: int
) -> void:
	var emerald := Color("#1ee35c")
	var cave_dark := Color("#0b2416")
	var glitch_r := Color("#ff143c")
	var glitch_p := Color("#ff476e")
	var c_feet: Vector3 = ctx["c_feet"]
	var c_scr: Vector3 = ctx["c_screen"]
	var t_feet: Vector3 = ctx["t_feet"]
	var t_body: Vector3 = ctx["t_body"]
	var fwd: Vector3 = ctx["fwd"]
	var side: Vector3 = ctx["side"]

	if phase == "charge":
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": c_feet + Vector3(0.0, 0.06, 0.0), "p1": c_feet + Vector3(0.0, 0.06, 0.0),
			"s0": Vector3(0.45, 0.45, 1.0), "s1": Vector3(1.95, 1.95, 1.0),
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 0.6, 0.0),
			"dur": dur, "alpha": 0.90, "intensity": 1.15,
			"col_a": emerald, "col_b": glitch_r, "col_c": Color("#b8ffd0"),
			"extra": {"mode": 2.0, "star_points": 7.0},
		})
		var cr_n: int = 5 if fx.density() > 0.6 else 3
		for i in cr_n:
			var a: float = (float(i) - float(cr_n - 1) * 0.5) * 0.72 + PI * 0.5
			var pos: Vector3 = c_feet + side * sin(a) * 1.42 - fwd * (0.48 + cos(a) * 0.48)
			fx.spawn_ult({
				"mesh": "crystal_cluster", "shader": "surface",
				"p0": pos - Vector3(0.0, 0.55, 0.0), "p1": pos,
				"s0": Vector3(0.55, 0.25, 0.55), "s1": Vector3(0.82, 0.98, 0.82),
				"rot": Vector3(0.15, a * 1.4, -0.12), "dur": dur,
				"alpha": 1.0, "intensity": 1.12,
				"col_a": emerald, "col_b": glitch_r, "col_c": cave_dark,
				"extra": {"style": 1.0},
			})
		# Emit glitch bars behind/around Cave-Dipsy rather than toward the front lens
		fx.emit_burst(
			c_feet + Vector3(0.0, 0.42, 0.0) - fwd * 0.48, "glitch_bar", glitch_r, glitch_p,
			Vector3(20, dur * 0.85, 0.32), Vector4(0.16, 0.30, 1.2, 2.8),
			Vector3.UP, Vector3.ZERO, Vector4(110.0, 0.72, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			c_feet + Vector3(0.0, 0.16, 0.0) - fwd * 0.25, "shard", emerald, Color("#b8ffce"),
			Vector3(20, dur * 0.88, 0.42), Vector4(0.16, 0.28, 1.8, 3.8),
			Vector3.UP, Vector3(0.0, -4.5, 0.0), Vector4(95.0, 0.88, 0.0, 0.0), F_ALPHA
		)
		fx.flash_light(c_scr, emerald, 3.8, dur * 0.75, 6.8)

	elif phase == "release":
		var wave_n: int = 4 if fx.density() > 0.6 else 3
		for i in wave_n:
			var frac: float = 0.18 + float(i) * 0.23
			var lane: float = (1.0 if i % 2 == 0 else -1.0) * 0.58
			var pt: Vector3 = c_feet.lerp(t_feet, frac) + side * lane
			var rush_end: Vector3 = t_body + side * (lane * 0.45)
			fx.schedule(float(i) * (dur * 0.12), func() -> void:
				fx.spawn_ult({
					"mesh": "crystal_cluster", "shader": "surface",
					"p0": pt - Vector3(0.0, 0.45, 0.0), "p1": pt,
					"s0": Vector3(0.55, 0.20, 0.55), "s1": Vector3(0.82, 1.02, 0.82),
					"rot": Vector3(0.22, float(i) * 1.1, 0.12 * lane),
					"dur": dur * 0.85, "alpha": 1.0, "intensity": 1.14,
					"col_a": emerald, "col_b": glitch_r, "col_c": cave_dark,
					"extra": {"style": 1.0},
				})
				var mn: MeshInstance3D = fx.spawn_ult({
					"mesh": "minion3d", "shader": "surface",
					"p0": pt - Vector3(0.0, 0.30, 0.0), "p1": rush_end,
					"s0": Vector3.ONE * 0.62, "s1": Vector3.ONE * 0.82,
					"dur": dur * 0.62, "arc_h": 0.58,
					"alpha": 1.0, "intensity": 1.18,
					"col_a": emerald, "col_b": glitch_r, "col_c": cave_dark,
					"extra": {"style": 1.0},
				})
				if mn != null:
					VfxAssets.orient_along(mn, pt, rush_end)
				fx.emit_burst(
					pt + Vector3(0.0, 0.18, 0.0), "glitch_bar", glitch_r, glitch_p,
					Vector3(10, 0.42, 0.88), Vector4(0.20, 0.34, 1.8, 3.8),
					Vector3.UP, Vector3.ZERO, Vector4(120.0, 0.25, 0.0, 0.0), F_ALPHA
				)
			)
		fx.emit_burst(
			c_feet.lerp(t_feet, 0.5) + Vector3(0.0, 0.22, 0.0), "smoke",
			Color("#1c3824"), emerald, Vector3(16, dur * 0.90, 0.35),
			Vector4(0.28, 0.44, 1.4, 2.6), Vector3.UP, Vector3(0.0, -1.0, 0.0),
			Vector4(85.0, 0.85, 0.0, 0.0), F_ALPHA
		)
		var l_pos: Vector3 = c_feet.lerp(t_feet, 0.6) + Vector3(0.0, 0.5, 0.0)
		fx.flash_light(l_pos, emerald, 4.0, dur * 0.8, 7.2)

	elif phase == "hit":
		var sc: float = 0.92 + float(mini(hit_idx, 3)) * 0.10
		var is_last: bool = hit_idx >= 3
		var minions_n: int = 4 if is_last else 2
		var base_ang: float = float(hit_idx) * 1.65 + 0.35
		for i in minions_n:
			var a: float = base_ang + float(i) * (TAU / float(minions_n))
			var sp: Vector3 = t_feet + Vector3(cos(a) * 1.32, -0.20, sin(a) * 1.32)
			var ep: Vector3 = t_body + Vector3(cos(a) * 0.48, 0.12, sin(a) * 0.48)
			var mn: MeshInstance3D = fx.spawn_ult({
				"mesh": "minion3d", "shader": "surface",
				"p0": sp, "p1": ep,
				"s0": Vector3.ONE * (0.64 * sc), "s1": Vector3.ONE * (0.80 * sc),
				"dur": 0.36, "arc_h": 0.52, "alpha": 1.0, "intensity": 1.18,
				"col_a": emerald, "col_b": glitch_r, "col_c": cave_dark,
				"extra": {"style": 1.0},
			})
			if mn != null:
				VfxAssets.orient_along(mn, sp, ep)
			var cp: Vector3 = t_feet + Vector3(cos(a + 0.45) * 1.05, 0.0, sin(a + 0.45) * 1.05)
			fx.spawn_ult({
				"mesh": "crystal_cluster", "shader": "surface",
				"p0": cp - Vector3(0.0, 0.5, 0.0), "p1": cp,
				"s0": Vector3(0.55, 0.22, 0.55) * sc, "s1": Vector3(0.84, 1.05, 0.84) * sc,
				"rot": Vector3(0.18 * sin(a), a, -0.18 * cos(a)),
				"dur": 0.56, "alpha": 1.0, "intensity": 1.14,
				"col_a": emerald, "col_b": glitch_r, "col_c": cave_dark,
				"extra": {"style": 1.0},
			})
		fx.spawn_ult({
			"mesh": "disc", "shader": "sigil",
			"p0": t_feet + Vector3(0.0, 0.07, 0.0), "p1": t_feet + Vector3(0.0, 0.07, 0.0),
			"s0": Vector3(0.45, 0.45, 1.0) * sc, "s1": Vector3(2.15, 2.15, 1.0) * sc,
			"rot": Vector3(-PI * 0.5, 0.0, 0.0), "spin": Vector3(0.0, 1.4, 0.0),
			"dur": 0.48, "alpha": 0.90, "intensity": 1.18,
			"col_a": emerald, "col_b": glitch_r, "col_c": Color("#c8ffd8"),
			"extra": {"mode": 2.0, "star_points": 8.0},
		})
		var sl: MeshInstance3D = fx.spawn_mesh(
			"arc", t_body, t_body, Vector3(0.5, 1.0, 0.5) * sc, Vector3(1.65, 1.0, 1.65) * sc,
			glitch_r, glitch_p, Vector3(0.28, 1.25, 0.0), Vector3(0.0, 10.0, 0.0), MF_BEAM
		)
		if sl != null:
			sl.rotation = Vector3(0.65 if hit_idx % 2 == 0 else -0.65, base_ang, 0.4)
		fx.emit_burst(
			t_body, "glitch_bar", glitch_r, glitch_p, Vector3(22, 0.44, 0.94),
			Vector4(0.20 * sc, 0.36 * sc, 2.8, 5.8), Vector3.UP, Vector3.ZERO,
			Vector4(175.0, 0.25, 0.0, 0.0), F_ALPHA
		)
		fx.emit_burst(
			t_feet + Vector3(0.0, 0.16, 0.0), "shard", emerald, Color("#b8ffce"),
			Vector3(20, 0.54, 0.92), Vector4(0.20 * sc, 0.34 * sc, 2.6, 5.2),
			Vector3.UP, Vector3(0.0, -7.8, 0.0), Vector4(105.0, 0.35, 0.0, 0.0), F_ALPHA
		)
		var l_col: Color = glitch_r if hit_idx % 2 == 1 else emerald
		fx.flash_light(t_body, l_col, 4.2 + float(mini(hit_idx, 3)) * 0.4, 0.30, 7.2)

	else:  # finale
		for i in 3:
			var a: float = float(i) * (TAU / 3.0) + 0.4
			var cp: Vector3 = t_feet + Vector3(cos(a) * 1.08, 0.0, sin(a) * 1.08)
			fx.spawn_ult({
				"mesh": "crystal_cluster", "shader": "surface",
				"p0": cp, "p1": cp - Vector3(0.0, 0.65, 0.0),
				"s0": Vector3(0.85, 1.05, 0.85), "s1": Vector3(0.68, 0.35, 0.68),
				"rot": Vector3(0.12, a, -0.10), "dur": dur,
				"alpha": 0.92, "intensity": 1.12,
				"col_a": emerald, "col_b": glitch_r, "col_c": cave_dark,
				"extra": {"style": 1.0},
			})
		fx.emit_burst(
			t_body, "glitch_bar", glitch_r, emerald, Vector3(22, dur * 0.88, 0.25),
			Vector4(0.18, 0.30, 0.8, 2.2), Vector3.UP, Vector3(0.0, 0.6, 0.0),
			Vector4(140.0, 0.95, 0.0, 1.5), F_ALPHA
		)
