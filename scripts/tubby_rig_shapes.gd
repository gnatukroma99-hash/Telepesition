class_name TubbyRigShapes
extends RefCounted
## Shared ellipse meshes; per-rig scratch space for deformed silhouettes and strokes.

const STEPS: int = 32
const HALF: int = 16
const SHADE_START: int = 28 # -45 degrees: the crescent follows the lower-right half.

static var _unit: PackedVector2Array = PackedVector2Array()
static var _oval: ArrayMesh
static var _cel: ArrayMesh

var p3: PackedVector2Array = PackedVector2Array()
var p4: PackedVector2Array = PackedVector2Array()
var p5: PackedVector2Array = PackedVector2Array()
var p6: PackedVector2Array = PackedVector2Array()
var _loop: PackedVector2Array = PackedVector2Array()
var _closed: Array[PackedVector2Array] = []


func _init() -> void:
	if _oval == null:
		_build_meshes()
	p3.resize(3)
	p4.resize(4)
	p5.resize(5)
	p6.resize(6)
	_loop.resize(STEPS + 1)
	for n: int in 11:
		var points := PackedVector2Array()
		points.resize(n + 1)
		_closed.append(points)


func ellipse(rig: CanvasItem, c: Vector2, rad: Vector2, fill: Color, tilt: float = 0.0) -> void:
	rig.draw_mesh(_oval, null, Transform2D(tilt, rad, 0.0, c), fill)


func outlined_ellipse(
	rig: CanvasItem, c: Vector2, rad: Vector2, fill: Color, ink: Color, w: float, cel: bool = false
) -> void:
	rig.draw_mesh(_cel if cel else _oval, null, Transform2D(0.0, rad, 0.0, c), fill)
	for i: int in STEPS:
		_loop[i] = c + _unit[i] * rad
	_loop[STEPS] = _loop[0]
	rig.draw_polyline(_loop, ink, w, true)


func polygon(rig: CanvasItem, pts: PackedVector2Array, fill: Color, ink: Color, w: float) -> void:
	rig.draw_colored_polygon(pts, fill)
	outline(rig, pts, ink, w)


func outline(rig: CanvasItem, pts: PackedVector2Array, ink: Color, w: float) -> void:
	var n: int = pts.size()
	for i: int in n:
		_closed[n][i] = pts[i]
	_closed[n][n] = pts[0]
	rig.draw_polyline(_closed[n], ink, w, true)


static func _build_meshes() -> void:
	_unit.resize(STEPS)
	for i: int in STEPS:
		_unit[i] = Vector2.from_angle(float(i) * TAU / float(STEPS))
	_oval = _mesh(_unit, PackedColorArray(), Geometry2D.triangulate_polygon(_unit))

	# The two polygons partition the same ellipse. Outer samples are also used by
	# the stroke, and the inset moves toward the upper-left, always inside the fill.
	# Vertex colors multiply the fur, so the grey is exactly fur.darkened(0.18).
	var shade := PackedVector2Array()
	var lit := PackedVector2Array()
	var inset := PackedVector2Array()
	for i: int in range(HALF + 1):
		shade.append(_unit[(SHADE_START + i) % STEPS])
		lit.append(_unit[(SHADE_START + i + HALF) % STEPS])
		if i > 0 and i < HALF:
			inset.append(shade[i] - Vector2(0.28, 0.28) * sin(float(i) * PI / float(HALF)))
	lit.append_array(inset)
	inset.reverse()
	shade.append_array(inset)
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(lit)
	for i: int in Geometry2D.triangulate_polygon(shade):
		indices.append(lit.size() + i)
	var colors := PackedColorArray()
	colors.resize(lit.size() + shade.size())
	colors.fill(Color.WHITE)
	for i: int in range(lit.size(), colors.size()):
		colors[i] = Color.WHITE.darkened(0.18)
	lit.append_array(shade)
	_cel = _mesh(lit, colors, indices)


static func _mesh(
	pts: PackedVector2Array, colors: PackedColorArray, indices: PackedInt32Array
) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	arrays[Mesh.ARRAY_INDEX] = indices
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
