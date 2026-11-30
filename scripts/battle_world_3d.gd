class_name BattleWorld3D
extends Node3D
## 3D Teletubby-land battle environment: arena_kit.glb with env_toon materials,
## enemy-element crystals/runes/horizon tint, team-element platform rings,
## live day/night blend, drifting clouds, spinning windmill, and blob shadows.

const KIT_PATH: String = "res://assets/models/arena_kit.glb"
const SH_ENV_TOON_PATH: String = "res://shaders/env_toon.gdshader"
const SH_SKY_PATH: String = "res://shaders/arena_sky.gdshader"
const NIGHT_BLEND_SPEED: float = 2.0
const ELEMENT_BLEND_SPEED: float = 2.5
const CLOUD_WRAP_X: float = 38.0
const NEUTRAL_COLOR: Color = Color("#6be5ff")

const SLOT_PALETTE: Dictionary = {
	"grass": [Color("#4cd044"), Color("#1e5048"), 0.16, 0.22],
	"grass2": [Color("#70e24e"), Color("#296456"), 0.16, 0.26],
	"sand": [Color("#f0dc9e"), Color("#665d7c"), 0.15, 0.18],
	"stone": [Color("#eef1f8"), Color("#66709a"), 0.18, 0.28],
	"dome_trim": [Color("#f8f9fd"), Color("#7c84ae"), 0.20, 0.30],
	"window": [Color("#9ce6ff"), Color("#ffd369"), 0.24, 0.35],
	"metal": [Color("#c6d2e0"), Color("#6a789e"), 0.18, 0.46],
	"wood": [Color("#a46d44"), Color("#4d3948"), 0.14, 0.18],
	"leaf": [Color("#36be4a"), Color("#1c5848"), 0.16, 0.26],
	"petal": [Color("#ff84be"), Color("#ac5c98"), 0.20, 0.32],
	"petal2": [Color("#9e94ff"), Color("#6c62b8"), 0.20, 0.32],
	"flower_center": [Color("#ffd840"), Color("#c0984a"), 0.22, 0.26],
	"gold": [Color("#ffd038"), Color("#dca846"), 0.24, 0.58],
	"cloud": [Color("#ffffff"), Color("#70649e"), 0.54, 0.22],
	"dark": [Color("#2c2640"), Color("#161228"), 0.10, 0.14],
}

static var _kit_cache: PackedScene = null
static var _warned_load_fail: bool = false
static var _sh_env_toon: Shader = null
static var _sh_sky: Shader = null
static var _blob_mesh: QuadMesh = null
static var _blob_mat: StandardMaterial3D = null

var _sun: DirectionalLight3D = null
var _world_env: WorldEnvironment = null
var _env: Environment = null
var _sky_mat: ShaderMaterial = null
var _kit_root: Node3D = null
var _rotor: Node3D = null
var _clouds: Array[Dictionary] = []

var _slot_mats: Dictionary = {}
var _mat_rune_pl: ShaderMaterial = null
var _mat_rune_en: ShaderMaterial = null
var _mat_crystal_en: ShaderMaterial = null
var _all_env_mats: Array[ShaderMaterial] = []

var _prim_meshes: Array = []

var _night_mix: float = 0.0
var _pl_elem_cur: Color = Color("#ff5a3c")
var _pl_elem_tgt: Color = Color("#ff5a3c")
var _en_elem_cur: Color = Color("#7b4fc9")
var _en_elem_tgt: Color = Color("#7b4fc9")
var _time: float = 0.0
var _built: bool = false


func _ready() -> void:
	if not tree_exiting.is_connected(_on_tree_exiting):
		tree_exiting.connect(_on_tree_exiting)
	build()


func _enter_tree() -> void:
	restore_prim_meshes()


func _on_tree_exiting() -> void:
	clear_prim_meshes()


func build() -> void:
	if _built:
		return
	_built = true
	_ensure_shared_resources()
	_night_mix = 1.0 if GameData.night_mode else 0.0
	_build_lighting_and_sky()
	_build_materials()
	_build_arena_geometry()
	_apply_atmosphere(true)


func set_elements(pl_elem: int, en_elem: int, immediate: bool = false) -> void:
	_pl_elem_tgt = element_color(pl_elem)
	_en_elem_tgt = element_color(en_elem)
	if immediate:
		_pl_elem_cur = _pl_elem_tgt
		_en_elem_cur = _en_elem_tgt
		_apply_atmosphere(true)


func snap_night_mode() -> void:
	_night_mix = 1.0 if GameData.night_mode else 0.0
	_apply_atmosphere(true)


func current_night_mix() -> float:
	return _night_mix


func create_blob_shadow(parent: Node3D, radius: float = 0.44) -> MeshInstance3D:
	_ensure_shared_resources()
	var mi := MeshInstance3D.new()
	mi.mesh = _blob_mesh
	mi.material_override = _blob_mat
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mi.scale = Vector3(radius * 2.0, radius * 2.0, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_prim_meshes.append([mi, _blob_mesh])
	return mi


func clear_prim_meshes() -> void:
	for pair_v in _prim_meshes:
		var pair: Array = pair_v
		if is_instance_valid(pair[0]):
			(pair[0] as MeshInstance3D).mesh = null


func restore_prim_meshes() -> void:
	var kept: Array = []
	for pair_v in _prim_meshes:
		var pair: Array = pair_v
		if is_instance_valid(pair[0]):
			(pair[0] as MeshInstance3D).mesh = pair[1]
			kept.append(pair)
	_prim_meshes = kept


func _process(delta: float) -> void:
	if not _built:
		return
	var dt: float = minf(delta, 0.05)
	_time += dt

	if is_instance_valid(_rotor):
		_rotor.rotate_z(-dt * 0.92)

	for c_info: Dictionary in _clouds:
		var node: Node3D = c_info["node"]
		if not is_instance_valid(node):
			continue
		var spd: float = float(c_info["speed"])
		var base_y: float = float(c_info["base_y"])
		var phase: float = float(c_info["phase"])
		node.position.x += spd * dt
		if node.position.x > CLOUD_WRAP_X:
			node.position.x = -CLOUD_WRAP_X
		node.position.y = base_y + sin(_time * 0.45 + phase) * 0.22

	var target_night: float = 1.0 if GameData.night_mode else 0.0
	var need_atmo: bool = false
	if absf(_night_mix - target_night) > 0.0005:
		_night_mix = move_toward(_night_mix, target_night, dt * NIGHT_BLEND_SPEED)
		need_atmo = true

	var ew: float = minf(1.0, dt * ELEMENT_BLEND_SPEED)
	if not _pl_elem_cur.is_equal_approx(_pl_elem_tgt):
		_pl_elem_cur = _pl_elem_cur.lerp(_pl_elem_tgt, ew)
		need_atmo = true
	if not _en_elem_cur.is_equal_approx(_en_elem_tgt):
		_en_elem_cur = _en_elem_cur.lerp(_en_elem_tgt, ew)
		need_atmo = true

	if need_atmo:
		_apply_atmosphere(false)
	_update_emissive_pulse()


func _build_lighting_and_sky() -> void:
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = false
	add_child(_sun)

	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = _sh_sky
	_sky_mat.set_shader_parameter("element_strength", 0.34)

	var sky := Sky.new()
	sky.sky_material = _sky_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.fog_enabled = false
	_env.glow_enabled = false
	_env.ssao_enabled = false
	_env.ssr_enabled = false

	_world_env = WorldEnvironment.new()
	_world_env.environment = _env
	add_child(_world_env)


func _build_materials() -> void:
	_slot_mats.clear()
	_all_env_mats.clear()
	for slot_name: String in SLOT_PALETTE:
		var spec: Array = SLOT_PALETTE[slot_name]
		var mat: ShaderMaterial = _make_env_mat(
			spec[0] as Color, float(spec[2]), float(spec[3])
		)
		if slot_name == "cloud":
			mat.set_shader_parameter("fog_start", 48.0)
			mat.set_shader_parameter("fog_end", 130.0)
			mat.set_shader_parameter("fog_max", 0.22)
			mat.set_shader_parameter("cel_threshold", -0.28)
			mat.set_shader_parameter("cel_smoothness", 0.22)
		elif slot_name == "grass" or slot_name == "grass2":
			mat.set_shader_parameter("cel_smoothness", 0.09)
		_slot_mats[slot_name] = mat

	_mat_rune_pl = _make_env_mat(_pl_elem_cur, 0.24, 0.35)
	_mat_rune_pl.set_shader_parameter("emission_strength", 0.85)
	_mat_rune_en = _make_env_mat(_en_elem_cur, 0.24, 0.35)
	_mat_rune_en.set_shader_parameter("emission_strength", 0.85)
	_mat_crystal_en = _make_env_mat(_en_elem_cur, 0.22, 0.65)
	_mat_crystal_en.set_shader_parameter("emission_strength", 0.72)
	_mat_crystal_en.set_shader_parameter("cel_smoothness", 0.03)

	_slot_mats["rune"] = _mat_rune_en
	_slot_mats["crystal"] = _mat_crystal_en


func _make_env_mat(albedo: Color, ambient_b: float, rim_s: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _sh_env_toon
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("ambient_boost", ambient_b)
	mat.set_shader_parameter("rim_strength", rim_s)
	mat.set_shader_parameter("fog_start", 18.0)
	mat.set_shader_parameter("fog_end", 62.0)
	mat.set_shader_parameter("fog_max", 0.44)
	_all_env_mats.append(mat)
	return mat


func _build_arena_geometry() -> void:
	var kit_scene: PackedScene = _load_kit()
	if kit_scene != null:
		var inst: Node = kit_scene.instantiate()
		if inst is Node3D:
			_kit_root = inst as Node3D
			add_child(_kit_root)
			_apply_kit_materials_and_hooks(_kit_root)
			return
		inst.queue_free()
	_build_fallback_arena()


func _apply_kit_materials_and_hooks(node: Node) -> void:
	var nname: String = String(node.name)
	if nname == "windmill_rotor" and node is Node3D:
		_rotor = node as Node3D
	elif nname.begins_with("cloud_") and node is Node3D:
		var c3d: Node3D = node as Node3D
		var idx_s: String = nname.substr(6)
		var idx: int = int(idx_s) if idx_s.is_valid_int() else _clouds.size()
		_clouds.append({
			"node": c3d,
			"base_y": c3d.position.y,
			"speed": 0.42 + float(idx % 3) * 0.16,
			"phase": float(idx) * 1.35,
		})

	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mesh: Mesh = mi.mesh
		if mesh != null:
			var sc: int = mesh.get_surface_count()
			for si in range(sc):
				var src_mat: Material = mesh.surface_get_material(si)
				var slot: String = "stone"
				if src_mat != null and src_mat.resource_name != "":
					slot = src_mat.resource_name.to_lower().split(".")[0]
				var target_mat: ShaderMaterial = _resolve_slot_material(nname, slot)
				if target_mat != null:
					mi.set_surface_override_material(si, target_mat)

	for ch in node.get_children():
		_apply_kit_materials_and_hooks(ch)


func _resolve_slot_material(node_name: String, slot: String) -> ShaderMaterial:
	if slot == "rune":
		if node_name.begins_with("platform_pl_"):
			return _mat_rune_pl
		return _mat_rune_en
	if slot == "crystal":
		return _mat_crystal_en
	if _slot_mats.has(slot):
		return _slot_mats[slot] as ShaderMaterial
	return _slot_mats.get("stone") as ShaderMaterial


func _build_fallback_arena() -> void:
	var ground := CylinderMesh.new()
	ground.top_radius = 12.0
	ground.bottom_radius = 12.0
	ground.height = 0.12
	ground.radial_segments = 48
	_add_fallback_prim(ground, Vector3(0.0, -0.06, 0.0), _slot_mats["grass"] as ShaderMaterial)

	var ring := TorusMesh.new()
	ring.inner_radius = 3.58
	ring.outer_radius = 3.74
	ring.rings = 48
	ring.ring_segments = 8
	_add_fallback_prim(ring, Vector3(0.0, 0.01, 0.0), _mat_rune_en)

	for side: String in ["pl", "en"]:
		var slots: Array = BattleStage3D.SLOTS[side]
		var rune_mat: ShaderMaterial = _mat_rune_pl if side == "pl" else _mat_rune_en
		for i in slots.size():
			var r: float = 0.62 if i == 0 else 0.50
			var pad := CylinderMesh.new()
			pad.top_radius = r
			pad.bottom_radius = r + 0.05
			pad.height = BattleStage3D.PLATFORM_TOP
			pad.radial_segments = 32
			var pos: Vector3 = slots[i]
			_add_fallback_prim(
				pad,
				pos + Vector3(0.0, BattleStage3D.PLATFORM_TOP * 0.5, 0.0),
				_slot_mats["stone"] as ShaderMaterial
			)
			var pring := TorusMesh.new()
			pring.inner_radius = r - 0.08
			pring.outer_radius = r - 0.02
			pring.rings = 32
			pring.ring_segments = 8
			_add_fallback_prim(
				pring,
				pos + Vector3(0.0, BattleStage3D.PLATFORM_TOP + 0.005, 0.0),
				rune_mat
			)


func _add_fallback_prim(mesh: PrimitiveMesh, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_prim_meshes.append([mi, mesh])


func _apply_atmosphere(_snap: bool) -> void:
	var n: float = _night_mix

	# Directional sunlight (warm day) -> moonlight (cool night)
	_sun.light_color = Color(1.0, 0.96, 0.88).lerp(Color(0.68, 0.76, 1.0), n)
	_sun.light_energy = lerpf(1.22, 0.88, n)
	_sun.rotation_degrees = Vector3(-40.0, 26.0, 0.0).lerp(Vector3(-34.0, -24.0, 0.0), n)

	# Ambient color for Tubby3D & sky
	_env.ambient_light_color = Color(0.86, 0.91, 0.98).lerp(Color(0.46, 0.42, 0.68), n)
	_env.ambient_light_energy = lerpf(0.76, 0.62, n)

	# Sky shader
	_sky_mat.set_shader_parameter("night_mix", n)
	_sky_mat.set_shader_parameter("element_tint", _en_elem_cur)

	# Matching horizon fog color
	var base_hor: Color = Color(0.76, 0.92, 1.0).lerp(Color(0.38, 0.22, 0.56), n)
	var hor_tint: Color = base_hor.lerp(_en_elem_cur, lerpf(0.28, 0.34, n))
	var shadow_col: Color = Color(0.50, 0.66, 0.80).lerp(Color(0.28, 0.26, 0.52), n)
	var rim_col: Color = Color(1.0, 0.98, 0.90).lerp(Color(0.68, 0.78, 1.0), n)

	for mat: ShaderMaterial in _all_env_mats:
		mat.set_shader_parameter("horizon_color", hor_tint)
		mat.set_shader_parameter("shadow_tint", shadow_col)
		mat.set_shader_parameter("rim_color", rim_col)

	for slot_name: String in SLOT_PALETTE:
		var spec: Array = SLOT_PALETTE[slot_name]
		var day_c: Color = spec[0]
		var night_c: Color = spec[1]
		var mat: ShaderMaterial = _slot_mats[slot_name]
		mat.set_shader_parameter("albedo_color", day_c.lerp(night_c, n))

	# Clouds stay soft milky white in day and dreamy twilight lavender at night
	var cloud_mat: ShaderMaterial = _slot_mats["cloud"]
	cloud_mat.set_shader_parameter(
		"shadow_tint", Color(0.84, 0.91, 0.99).lerp(Color(0.36, 0.30, 0.56), n)
	)
	cloud_mat.set_shader_parameter("ambient_boost", lerpf(0.56, 0.30, n))

	# Superdome windows glow warm golden at night
	var win_mat: ShaderMaterial = _slot_mats["window"]
	win_mat.set_shader_parameter("emission_color", Color("#9ce6ff").lerp(Color("#ffcf6b"), n))
	win_mat.set_shader_parameter("emission_strength", lerpf(0.22, 1.55, n))

	# Gold gets subtle gleam
	var gold_mat: ShaderMaterial = _slot_mats["gold"]
	gold_mat.set_shader_parameter("emission_color", Color("#ffd65c"))
	gold_mat.set_shader_parameter("emission_strength", lerpf(0.10, 0.26, n))

	# Element runes and crystals stay richly saturated without clipping to white
	_mat_rune_pl.set_shader_parameter("albedo_color", _pl_elem_cur)
	_mat_rune_pl.set_shader_parameter("emission_color", _pl_elem_cur)
	_mat_rune_en.set_shader_parameter("albedo_color", _en_elem_cur)
	_mat_rune_en.set_shader_parameter("emission_color", _en_elem_cur)
	_mat_crystal_en.set_shader_parameter("albedo_color", _en_elem_cur)
	_mat_crystal_en.set_shader_parameter("emission_color", _en_elem_cur)
	_update_emissive_pulse()


func _update_emissive_pulse() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 2.4)
	var n: float = _night_mix
	var rune_e: float = lerpf(0.75, 1.05, n) + pulse * 0.16
	var crys_e: float = lerpf(0.62, 0.96, n) + (1.0 - pulse) * 0.18
	_mat_rune_pl.set_shader_parameter("emission_strength", rune_e)
	_mat_rune_en.set_shader_parameter("emission_strength", rune_e)
	_mat_crystal_en.set_shader_parameter("emission_strength", crys_e)


static func element_color(element: int) -> Color:
	if element < 0 or element >= GameData.ELEMENTS.size():
		return NEUTRAL_COLOR
	return Color(str(GameData.ELEMENTS[element]["c"]))


static func _load_kit() -> PackedScene:
	if _kit_cache != null:
		return _kit_cache
	if not FileAccess.file_exists(KIT_PATH) and not ResourceLoader.exists(KIT_PATH):
		return null
	var loaded: Resource = load(KIT_PATH)
	if loaded is PackedScene:
		_kit_cache = loaded as PackedScene
		return _kit_cache
	if not _warned_load_fail:
		_warned_load_fail = true
		push_warning("BattleWorld3D: failed to load %s, using fallback arena" % KIT_PATH)
	return null


static func _ensure_shared_resources() -> void:
	if _sh_env_toon == null:
		_sh_env_toon = load(SH_ENV_TOON_PATH) as Shader
	if _sh_sky == null:
		_sh_sky = load(SH_SKY_PATH) as Shader
	if _blob_mesh == null:
		_blob_mesh = QuadMesh.new()
		_blob_mesh.size = Vector2(1.0, 1.0)
	if _blob_mat == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		grad.colors = PackedColorArray([
			Color(0.06, 0.04, 0.14, 0.44),
			Color(0.06, 0.04, 0.14, 0.20),
			Color(0.06, 0.04, 0.14, 0.0),
		])
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.width = 64
		tex.height = 64
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		_blob_mat = StandardMaterial3D.new()
		_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_mat.albedo_texture = tex
		_blob_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_blob_mat.render_priority = -1
