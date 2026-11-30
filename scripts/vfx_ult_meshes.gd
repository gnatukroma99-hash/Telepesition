class_name VfxUltMeshes
extends RefCounted
## Procedural 3D ArrayMeshes dedicated to Supreme Legend ultimate effects.


static func populate(cache: Dictionary) -> void:
	cache["disc"] = _build_disc_mesh()
	cache["ribbon_arc"] = _build_ribbon_arc_mesh()
	cache["pumpkin3d"] = _build_pumpkin_mesh()
	cache["crystal_cluster"] = _build_crystal_cluster_mesh()
	cache["minion3d"] = _build_minion_mesh()
	cache["clock_hand"] = _build_clock_hand_mesh()
	cache["wing_flare"] = _build_wing_flare_mesh()
	cache["heart3d"] = _build_heart3d_mesh()
	cache["drop3d"] = _build_drop3d_mesh()
	cache["whip_tentacle"] = _build_whip_tentacle_mesh()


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
	var b := Vector3(0.0, -0.14, 0.0)
	var l := Vector3(-0.085, 0.22, 0.0)
	var r := Vector3(0.085, 0.22, 0.0)
	var t := Vector3(0.0, 0.92, 0.0)
	for z_sign: float in [1.0, -1.0]:
		var c := Vector3(0.0, 0.24, 0.048 * z_sign)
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
	for j in 14:
		var v0: float = float(j) / 14.0
		var v1: float = float(j + 1) / 14.0
		var r0: float = lerpf(0.11, 0.012, v0) * clampf(v0 * 6.0, 0.35, 1.0)
		var r1: float = lerpf(0.11, 0.012, v1) * clampf(v1 * 6.0, 0.35, 1.0)
		var c0 := Vector3(sin(v0 * 6.4) * 0.22 * v0, sin(v0 * 4.6) * 0.16 * v0, -v0)
		var c1 := Vector3(sin(v1 * 6.4) * 0.22 * v1, sin(v1 * 4.6) * 0.16 * v1, -v1)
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
