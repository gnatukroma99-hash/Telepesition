class_name CreatureView
extends SubViewportContainer
## Hosts a single creature inside a transparent SubViewport:
## 3D showcase (Tubby3D on a small pedestal) or 2D fallback (TubbyRig),
## following Settings.graphics_3d live.

const CAM_POS: Vector3 = Vector3(0.0, 1.05, 2.65)
const CAM_TARGET: Vector3 = Vector3(0.0, 0.56, 0.0)
# Premium legends: camera fits the real merged AABB (including wide wings & accessories) so
# nothing is cropped even in narrow cards.
const LEGEND_SCALE: float = 0.86
const CAM_FOV: float = 34.0
const LOOK_PLANE_Z: float = 1.2

var _viewport: SubViewport
var _stage_3d: Node3D
var _camera: Camera3D
var _env: Environment
var _mount_3d: Node3D
var _mount_2d: Node2D
var _ped_node: MeshInstance3D
var _ring_node: MeshInstance3D
var _shadow_node: MeshInstance3D
var _ped_mesh: CylinderMesh
var _ring_mesh: CylinderMesh
var _ring_mat: StandardMaterial3D
var _shadow_mesh: QuadMesh
var _plat_2d: Node2D
var _creature: Node
var _data: Dictionary = {}
var _facing: float = 1.0
var _using_3d: bool = true


func _init() -> void:
	stretch = true


func _ready() -> void:
	_ensure_viewport()
	if not tree_exiting.is_connected(_on_tree_exiting):
		tree_exiting.connect(_on_tree_exiting)
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	# show_creature() before entering the tree already built the creature: do not build it twice.
	if not _data.is_empty() and not is_instance_valid(_creature):
		_apply_mode_and_creature()
	elif _using_3d and is_instance_valid(_creature):
		_frame_camera()


func _enter_tree() -> void:
	if is_instance_valid(_ped_node) and _ped_mesh != null:
		_ped_node.mesh = _ped_mesh
	if is_instance_valid(_ring_node) and _ring_mesh != null:
		_ring_node.mesh = _ring_mesh
	if is_instance_valid(_shadow_node) and _shadow_mesh != null:
		_shadow_node.mesh = _shadow_mesh


func _on_tree_exiting() -> void:
	# Work around Godot 4.3 headless dummy renderer mesh_get_surface_count error on teardown.
	if is_instance_valid(_ped_node):
		_ped_node.mesh = null
	if is_instance_valid(_ring_node):
		_ring_node.mesh = null
	if is_instance_valid(_shadow_node):
		_shadow_node.mesh = null


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)


func show_creature(p: Dictionary, facing: float = 1.0) -> void:
	_ensure_viewport()
	_data = p
	_facing = facing
	_apply_mode_and_creature()


func creature() -> Node:
	return _creature


func look_at_screen_point(global_pos: Vector2) -> void:
	if not is_instance_valid(_creature) or _viewport == null:
		return
	var sz: Vector2 = size
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var vp_sz: Vector2 = Vector2(_viewport.size)
	if vp_sz.x <= 0.0 or vp_sz.y <= 0.0:
		return
	var local_pos: Vector2 = global_pos - global_position
	var vp_pt := Vector2(
		local_pos.x / sz.x * vp_sz.x,
		local_pos.y / sz.y * vp_sz.y
	)
	if not _using_3d and _creature is TubbyRig:
		(_creature as TubbyRig).look_at_point(vp_pt)
		return
	if not _using_3d or _camera == null or not (_creature is Tubby3D):
		return
	var origin: Vector3 = _camera.project_ray_origin(vp_pt)
	var dir: Vector3 = _camera.project_ray_normal(vp_pt)
	var world_pt: Vector3 = Vector3(0.0, 0.65, LOOK_PLANE_Z)
	if absf(dir.z) > 0.001:
		var dist: float = clampf((LOOK_PLANE_Z - origin.z) / dir.z, 0.3, 6.0)
		world_pt = origin + dir * dist
	world_pt.x = clampf(world_pt.x, -1.8, 1.8)
	world_pt.y = clampf(world_pt.y, -0.3, 1.8)
	(_creature as Tubby3D).look_at_point(world_pt)


func play(action: String) -> void:
	if not is_instance_valid(_creature):
		return
	if _creature is Tubby3D:
		var t3d: Tubby3D = _creature
		if action == "attack":
			t3d.play_attack()
		elif action == "hit":
			t3d.play_hit()
		elif action == "happy":
			t3d.play_happy()
		elif action == "ko":
			t3d.play_ko()
		elif action == "enter":
			t3d.play_enter()
	elif _creature is TubbyRig:
		var rig: TubbyRig = _creature
		if action == "attack":
			rig.play_attack()
		elif action == "hit":
			rig.play_hit()
		elif action == "happy":
			rig.play_happy()
		elif action == "ko":
			rig.play_ko()
		elif action == "enter":
			rig.play_enter()


func _ensure_viewport() -> void:
	if _viewport != null:
		return
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_viewport.handle_input_locally = false
	add_child(_viewport)

	_stage_3d = Node3D.new()
	_viewport.add_child(_stage_3d)
	_build_3d_stage()

	_mount_2d = Node2D.new()
	_viewport.add_child(_mount_2d)
	_plat_2d = _Platform2D.new()
	_mount_2d.add_child(_plat_2d)

	_using_3d = Settings.graphics_3d
	_apply_quality()
	_sync_stage_visibility()


func _build_3d_stage() -> void:
	_camera = Camera3D.new()
	_camera.fov = CAM_FOV
	_camera.near = 0.1
	_camera.far = 20.0
	_camera.transform = Transform3D(
		Basis.looking_at(CAM_TARGET - CAM_POS, Vector3.UP), CAM_POS
	)
	_camera.current = true
	_stage_3d.add_child(_camera)

	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.96, 0.90)
	key_light.light_energy = 1.25
	key_light.rotation_degrees = Vector3(-38.0, 32.0, 0.0)
	key_light.shadow_enabled = false
	_stage_3d.add_child(key_light)

	var world_env := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_CLEAR_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.88, 0.85, 0.96)
	_env.ambient_light_energy = 0.72
	_env.glow_bloom = 0.14
	_env.glow_hdr_threshold = 0.96
	world_env.environment = _env
	_stage_3d.add_child(world_env)

	_build_platform()

	_mount_3d = Node3D.new()
	_stage_3d.add_child(_mount_3d)


func _build_platform() -> void:
	_ped_mesh = CylinderMesh.new()
	_ped_mesh.top_radius = 0.50
	_ped_mesh.bottom_radius = 0.56
	_ped_mesh.height = 0.065
	_ped_mesh.radial_segments = 32
	_ped_mesh.rings = 1
	_ped_node = MeshInstance3D.new()
	_ped_node.mesh = _ped_mesh
	_ped_node.position = Vector3(0.0, -0.032, 0.0)
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color(0.20, 0.14, 0.36, 0.94)
	ped_mat.roughness = 0.55
	ped_mat.metallic = 0.16
	ped_mat.rim_enabled = true
	ped_mat.rim = 0.42
	_ped_node.material_override = ped_mat
	_stage_3d.add_child(_ped_node)

	_ring_mesh = CylinderMesh.new()
	_ring_mesh.top_radius = 0.53
	_ring_mesh.bottom_radius = 0.54
	_ring_mesh.height = 0.016
	_ring_mesh.radial_segments = 32
	_ring_mesh.rings = 1
	_ring_node = MeshInstance3D.new()
	_ring_node.mesh = _ring_mesh
	_ring_node.position = Vector3(0.0, -0.008, 0.0)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color("#8769cc")
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color("#8769cc")
	_ring_mat.emission_energy_multiplier = 0.55
	_ring_mat.roughness = 0.35
	_ring_node.material_override = _ring_mat
	_stage_3d.add_child(_ring_node)

	_shadow_mesh = QuadMesh.new()
	_shadow_mesh.size = Vector2(0.84, 0.84)
	_shadow_node = MeshInstance3D.new()
	_shadow_node.mesh = _shadow_mesh
	_shadow_node.position = Vector3(0.0, 0.003, 0.0)
	_shadow_node.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([
		Color(0.05, 0.02, 0.12, 0.56),
		Color(0.05, 0.02, 0.12, 0.24),
		Color(0.05, 0.02, 0.12, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var sh_mat := StandardMaterial3D.new()
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.albedo_texture = tex
	_shadow_node.material_override = sh_mat
	_stage_3d.add_child(_shadow_node)


func _sync_stage_visibility() -> void:
	if _viewport == null:
		return
	_viewport.disable_3d = not _using_3d
	_stage_3d.visible = _using_3d
	_mount_2d.visible = not _using_3d


func _apply_mode_and_creature() -> void:
	_using_3d = Settings.graphics_3d
	_apply_quality()
	_sync_stage_visibility()
	if _data.is_empty():
		return
	var want_3d: bool = _using_3d
	var want_legend: bool = want_3d and Legend3D.model_path(_data) != ""
	var same_kind: bool = is_instance_valid(_creature) and (
		(want_3d and want_legend and _creature is Legend3D)
		or (want_3d and not want_legend and _creature is Tubby3D and not (_creature is Legend3D))
		or (not want_3d and _creature is TubbyRig)
	)
	if not same_kind:
		if is_instance_valid(_creature):
			if _creature is Node3D:
				(_creature as Node3D).visible = false
			_creature.queue_free()
		_creature = null
		if want_3d:
			var inst: Tubby3D = Legend3D.spawn(_data)
			_mount_3d.add_child(inst)
			_creature = inst
		else:
			var rig := TubbyRig.new()
			_mount_2d.add_child(rig)
			_creature = rig
	_update_platform_accent(_data)
	if want_3d and _creature is Tubby3D:
		var is_leg: bool = _creature is Legend3D and want_legend
		(_creature as Tubby3D).setup(_data, LEGEND_SCALE if is_leg else 1.0, _facing)
		_frame_camera()
	elif not want_3d and _creature is TubbyRig:
		var rig: TubbyRig = _creature
		var dims: Vector2 = _effective_size()
		var sc: float = minf(dims.x, dims.y) / 228.0
		rig.position = Vector2(dims.x * 0.5, dims.y * 0.52)
		rig.setup(_data, sc, _facing)
		_sync_platform_2d(dims, sc)


func _apply_quality() -> void:
	if _viewport != null:
		GraphicsQuality.apply_to_viewport(_viewport)
	if _env != null:
		_env.glow_enabled = GraphicsQuality.glow()
		_env.glow_intensity = 0.42 * GraphicsQuality.glow_strength()


func _frame_camera() -> void:
	if _camera == null:
		return
	var pos: Vector3 = CAM_POS
	var tgt: Vector3 = CAM_TARGET
	if is_instance_valid(_creature) and _creature is Legend3D and (_creature as Legend3D).is_premium():
		var leg: Legend3D = _creature as Legend3D
		var box: AABB = _transformed_aabb(leg.local_bounds(), leg.transform)
		var dims: Vector2 = _effective_size()
		var aspect: float = maxf(dims.x / maxf(dims.y, 1.0), 0.2)
		var tan_v: float = tan(deg_to_rad(CAM_FOV) * 0.5)
		var tan_h: float = tan_v * aspect
		var half_w: float = maxf(box.size.x * 0.5, 0.4)
		var half_h: float = maxf(box.size.y * 0.5, 0.5)
		var half_d: float = box.size.z * 0.5
		var dist: float = maxf(
			half_h * 1.12 / tan_v,
			half_w * 1.10 / tan_h
		) + half_d
		tgt = box.get_center()
		pos = tgt + Vector3(0.0, dist * 0.08, dist)
		_camera.near = maxf(0.1, dist * 0.12)
	else:
		_camera.near = 0.1
	_camera.transform = Transform3D(Basis.looking_at(tgt - pos, Vector3.UP), pos)


func _transformed_aabb(box: AABB, xf: Transform3D) -> AABB:
	var out := AABB(xf * box.get_endpoint(0), Vector3.ZERO)
	for i in range(1, 8):
		out = out.expand(xf * box.get_endpoint(i))
	return out


func _effective_size() -> Vector2:
	if size.x > 0.0 and size.y > 0.0:
		return size
	if custom_minimum_size.x > 0.0 and custom_minimum_size.y > 0.0:
		return custom_minimum_size
	return Vector2(220.0, 220.0)


func _on_resized() -> void:
	if _using_3d:
		_frame_camera()
		return
	if not _using_3d and is_instance_valid(_creature) and _creature is TubbyRig:
		var rig: TubbyRig = _creature
		var dims: Vector2 = _effective_size()
		var sc: float = minf(dims.x, dims.y) / 228.0
		rig.rig_scale = sc
		# Set the whole basis: assigning `scale` to a mirrored rig re-composes it upside down.
		var pos := Vector2(dims.x * 0.5, dims.y * 0.52)
		rig.transform = Transform2D(0.0, Vector2(sc * _facing, sc), 0.0, pos)
		_sync_platform_2d(dims, sc)


func _update_platform_accent(p: Dictionary) -> void:
	var rar: int = clampi(int(p.get("rar", 1)), 1, 5)
	var accent: Color = UiTokens.rarity_color(rar)
	if _ring_mat != null:
		_ring_mat.albedo_color = accent
		_ring_mat.emission = accent
		_ring_mat.emission_energy_multiplier = 0.72 if rar >= 4 else 0.45
	if is_instance_valid(_plat_2d):
		(_plat_2d as _Platform2D).accent_color = accent
		_plat_2d.queue_redraw()


func _sync_platform_2d(dims: Vector2, sc: float) -> void:
	if not is_instance_valid(_plat_2d):
		return
	var p2d: _Platform2D = _plat_2d as _Platform2D
	p2d.position = Vector2(dims.x * 0.5, dims.y * 0.52 + 64.0 * sc)
	p2d.radius_x = 58.0 * sc
	p2d.radius_y = 18.0 * sc
	p2d.queue_redraw()


func _on_settings_changed(key: String) -> void:
	if key == "graphics_3d":
		_apply_mode_and_creature()
	elif key == "quality":
		_apply_quality()


class _Platform2D extends Node2D:
	var radius_x: float = 56.0
	var radius_y: float = 16.0
	var accent_color: Color = Color("#8769cc")

	func _draw() -> void:
		var pts: int = 32
		# Outer soft floor drop shadow
		_draw_ellipse(
			Vector2(0.0, 5.0), radius_x * 1.12, radius_y * 1.15,
			Color(0.04, 0.02, 0.12, 0.34), pts
		)
		# Platform rim (rarity accent)
		var rim_col := Color(accent_color.r, accent_color.g, accent_color.b, 0.78)
		_draw_ellipse(Vector2(0.0, 2.0), radius_x * 1.03, radius_y * 1.06, rim_col, pts)
		# Platform top disc
		_draw_ellipse(
			Vector2.ZERO, radius_x * 0.96, radius_y * 0.94,
			Color(0.20, 0.14, 0.36, 0.94), pts
		)
		# Contact shadow directly under the creature's feet
		_draw_ellipse(
			Vector2(0.0, -1.0), radius_x * 0.62, radius_y * 0.56,
			Color(0.04, 0.02, 0.10, 0.45), pts
		)

	func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color, segs: int) -> void:
		var poly := PackedVector2Array()
		poly.resize(segs)
		for i in range(segs):
			var ang: float = TAU * float(i) / float(segs)
			poly[i] = center + Vector2(cos(ang) * rx, sin(ang) * ry)
		draw_colored_polygon(poly, col)
