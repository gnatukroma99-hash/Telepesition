class_name VfxUlts
extends RefCounted
## Dispatcher, legend_aura, and safe anchor helpers for Supreme Legend ultimate VFX.

const F_ALPHA: int = VfxAssets.F_ALPHA
const F_ADD: int = VfxAssets.F_ADD
const F_ADD_ALIGN: int = VfxAssets.F_ADD_ALIGN
const SF_SOLID: int = VfxAssets.SF_SOLID
const SF_VFADE: int = VfxAssets.SF_VFADE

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
			VfxUltsCelestial.eclipse(fx, phase, ctx, dur)
		"u_carnival":
			VfxUltsPrimal.carnival(fx, phase, ctx, dur, hit_idx)
		"u_supernova":
			VfxUltsCelestial.supernova(fx, phase, ctx, dur)
		"u_army":
			VfxUltsPrimal.army(fx, phase, ctx, dur, hit_idx)
		"u_chrono":
			VfxUltsCelestial.chrono(fx, phase, ctx, dur)
		_:
			VfxUltsCelestial.eclipse(fx, phase, ctx, dur)


static func play_aura(fx: BattleVFX3D.FxPool, caster: Node3D, col: Color, dur: float) -> void:
	if not is_instance_valid(caster):
		return
	var feet: Vector3 = _anchor(caster, "root", Vector3.ZERO)
	var body: Vector3 = _anchor(caster, "screen", Vector3(0.0, 0.62, 0.0))
	var bright: Color = col.lerp(Color.WHITE, 0.52)
	var accent: Color = col.lerp(Color("#ffe680"), 0.35)
	var d: float = maxf(0.45, dur)
	var track_off := Vector3(0.0, 0.06, 0.0)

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
		"pillar", feet, feet, Vector3(0.66, 0.55, 0.66), Vector3(1.18, 1.78, 1.18),
		col, bright, Vector3(d * 0.92, 0.48, 0.0), Vector3(0.0, 4.2, 0.0), SF_VFADE
	)
	for i in 2:
		var y_end: float = 0.95 + float(i) * 0.48
		fx.spawn_mesh(
			"ring" if i == 1 else "ring_wide",
			feet + Vector3(0.0, 0.08, 0.0), feet + Vector3(0.0, y_end, 0.0),
			Vector3(1.02 - float(i) * 0.22, 1.0, 1.02 - float(i) * 0.22),
			Vector3(0.64 + float(i) * 0.40, 1.0, 0.64 + float(i) * 0.40),
			col if i == 0 else bright, Color.WHITE,
			Vector3(d * 0.85, 0.85, 0.0), Vector3(0.0, 5.5 if i == 0 else -6.5, 0.0), SF_SOLID
		)
	# Rising streaks + swirling celestial sparkles (kept low/wide so the hero face stays clear)
	fx.emit_burst(
		feet + Vector3(0.0, 0.22, 0.0), "spark", col, bright,
		Vector3(24, d * 0.82, 0.22), Vector4(0.14, 0.26, 1.6, 3.2),
		Vector3.UP, Vector3(0.0, 1.2, 0.0), Vector4(28.0, 0.72, 0.0, 2.2), F_ADD_ALIGN
	)
	fx.emit_burst(
		feet + Vector3(0.0, 0.36, 0.0), "star", col, bright, Vector3(20, d * 0.85, 0.35),
		Vector4(0.14, 0.26, 0.6, 1.5), Vector3.UP, Vector3(0.0, 0.5, 0.0),
		Vector4(95.0, 0.82, -0.4, 3.4), F_ALPHA
	)
	if fx.density() > 0.6:
		fx.emit_burst(
			feet + Vector3(0.0, 0.42, 0.0), "star", accent, Color.WHITE, Vector3(14, d * 0.75, 0.45),
			Vector4(0.12, 0.22, 0.8, 1.8), Vector3.UP, Vector3(0.0, 0.7, 0.0),
			Vector4(120.0, 0.78, 0.0, -2.8), F_ADD
		)
	fx.flash_light(body + Vector3(0.0, 0.25, 0.0), bright, 3.6, minf(0.65, d * 0.7), 6.2)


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
	var flat_d := Vector3(t_feet.x - c_feet.x, 0.0, t_feet.z - c_feet.z)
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
