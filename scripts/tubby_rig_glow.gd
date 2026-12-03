class_name TubbyRigGlow
extends Sprite2D
## One additive draw behind the rig; both resources are shared by all glowing rigs.

static var _radial: GradientTexture2D
static var _additive: CanvasItemMaterial

var tint: Color = Color.WHITE


func _init() -> void:
	if _radial == null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.32, 0.62, 0.84, 1.0])
		ramp.colors = PackedColorArray([
			Color.WHITE, Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.30),
			Color(1, 1, 1, 0.06), Color(1, 1, 1, 0),
		])
		_radial = GradientTexture2D.new()
		_radial.width = 96
		_radial.height = 96
		_radial.gradient = ramp
		_radial.fill = GradientTexture2D.FILL_RADIAL
		_radial.fill_from = Vector2(0.5, 0.5)
		_radial.fill_to = Vector2(1.0, 0.5)
		_additive = CanvasItemMaterial.new()
		_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	texture = _radial
	material = _additive
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	show_behind_parent = true


func pose(rig_xf: Transform2D, t: float, bob: float, dissolve: float) -> void:
	var pulse: float = sin(t * 2.2)
	var breath: float = 1.0 + pulse * 0.035
	transform = rig_xf * Transform2D(0.0, Vector2(2.55, 2.48) * breath, 0.0, Vector2(0, bob * 0.55))
	self_modulate = Color(tint, (0.46 + pulse * 0.065) * (1.0 - dissolve))
