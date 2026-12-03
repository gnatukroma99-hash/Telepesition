extends Node
## Offscreen portrait baker and LRU texture cache (autoload: Portraits).
## Renders head-and-torso portraits via a reused 2x transparent SubViewport
## (Tubby3D / Legend3D in 3D mode, TubbyRig in 2D mode), then downsamples and
## un-premultiplies on the GPU into a target-size SubViewport (<= 1 readback/frame).

signal portrait_ready(key: String)

const MAX_CACHE_ENTRIES: int = 200
const DEFAULT_SIZE: int = 128
const MIN_SIZE: int = 32
const MAX_SIZE: int = 512
const SUPERSAMPLE: int = 2
const MAX_BAKE_SIZE: int = 512
const PLACEHOLDER_ALPHA: float = 0.35
const FADE_SEC: float = 0.15

const STAGE_IDLE: int = 0
const STAGE_BAKE: int = 1
const STAGE_POST: int = 2

const BIND_KEY_META: StringName = &"_portrait_bind_key"
const BIND_TWEEN_META: StringName = &"_portrait_bind_tween"

const CAM_FOV: float = 32.0
const TUBBY_CAM_POS: Vector3 = Vector3(0.0, 0.90, 2.08)
const TUBBY_CAM_TARGET: Vector3 = Vector3(0.0, 0.72, 0.0)
const PORTRAIT_YAW_DEG: float = 14.0
const LEGEND_YAW_DEG: float = 10.0
const LEGEND_SCALE: float = 0.86

const TUBBY_SCENE: PackedScene = preload("res://scenes/tubby_3d.tscn")
const POST_SHADER: Shader = preload("res://ui/portrait_post.gdshader")

var _cache: Dictionary = {}
var _lru_order: Array[String] = []
var _queue: Array[Dictionary] = []
var _queued_keys: Dictionary = {}
var _waiters: Dictionary = {}

var _job_stage: int = STAGE_IDLE
var _active_job: Dictionary = {}
var _active_setup_usec: int = 0

var _vp: SubViewport = null
var _post_vp: SubViewport = null
var _post_rect: TextureRect = null
var _post_mat: ShaderMaterial = null
var _stage_3d: Node3D = null
var _camera: Camera3D = null
var _env: Environment = null
var _mount_3d: Node3D = null
var _mount_2d: Node2D = null
var _tubby_3d: Tubby3D = null
var _legend_3d: Legend3D = null
var _rig_2d: TubbyRig = null

var _bake_count: int = 0
var _bake_total_usec: int = 0
var _bake_setup_total_usec: int = 0
var _bake_read_total_usec: int = 0


func _ready() -> void:
	set_process(false)
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)
	if GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.disconnect(_on_progress_reset)
	clear()


func _process(_delta: float) -> void:
	if not is_supported():
		set_process(false)
		return
	if _job_stage == STAGE_BAKE:
		_trigger_post_pass()
		return
	if _job_stage == STAGE_POST:
		_finish_active_job()
		return
	while not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		var key: String = str(job["key"])
		_queued_keys.erase(key)
		if _cache.has(key):
			_deliver_to_waiters(key, _cache[key] as Texture2D, false)
			continue
		_start_job(job)
		return
	_park_models()
	set_process(false)


func is_supported() -> bool:
	if DisplayServer.get_name().to_lower() == "headless":
		return false
	if OS.has_feature("headless"):
		return false
	if RenderingServer.get_video_adapter_name().is_empty():
		return false
	return true


func key_for(p: Dictionary, size_px: int = DEFAULT_SIZE) -> String:
	var sz: int = clampi(size_px, MIN_SIZE, MAX_SIZE)
	var mode: String = ("3d_" + Settings.quality) if Settings.graphics_3d else "2d"
	var small: bool = _uses_small_look(p, sz)
	var look: Dictionary = CreatureLook.details(p, small)
	# Resolve competing mutations in data order; canonicalize only the set actually shown.
	var mut_list: Array[String] = look["muts"]
	mut_list.sort()
	var parts: PackedStringArray = PackedStringArray([
		str(int(p.get("uid", 0))),
		str(int(p.get("e1", 0))),
		str(int(p.get("e2", 0))),
		str(int(p.get("tier", 0))),
		str(int(p.get("rar", 1))),
		str(int(p.get("v", 0))),
		"1" if bool(p.get("supreme", false)) else "0",
		str(p.get("fur", "")),
		str(p.get("fur_b", "")),
		str(p.get("fur2", "")),
		str(p.get("hair", "")),
		str(p.get("eye", "")),
		str(p.get("skin", "")),
		str(p.get("ant", "")),
		"1" if bool(p.get("hat", false)) else "0",
		"1" if bool(p.get("spooky", false)) else "0",
		str(p.get("tv", "")),
		str(p.get("wings", "")),
		str(int(p.get("ear_type", 0))),
		str(int(p.get("pat", 0))),
		str(p.get("art", "")),
		",".join(mut_list),
		"1" if small else "0",
		mode,
		str(sz),
	])
	return "|".join(parts)


func get_portrait(p: Dictionary, size_px: int = DEFAULT_SIZE) -> Texture2D:
	if p.is_empty():
		return null
	var sz: int = clampi(size_px, MIN_SIZE, MAX_SIZE)
	var key: String = key_for(p, sz)
	if _cache.has(key):
		_touch_lru(key)
		return _cache[key] as Texture2D
	if is_supported():
		_enqueue(key, p, sz)
	return null


func bind_portrait(
	target: TextureRect, p: Dictionary, size_px: int = DEFAULT_SIZE
) -> void:
	if not is_instance_valid(target):
		return
	if p.is_empty():
		_kill_target_tween(target)
		target.remove_meta(BIND_KEY_META)
		target.texture = null
		target.self_modulate.a = 1.0
		return
	var sz: int = clampi(size_px, MIN_SIZE, MAX_SIZE)
	var key: String = key_for(p, sz)
	target.set_meta(BIND_KEY_META, key)
	target.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _cache.has(key):
		_touch_lru(key)
		_kill_target_tween(target)
		target.texture = _cache[key] as Texture2D
		target.self_modulate.a = 1.0
		return
	_kill_target_tween(target)
	var e1: int = int(p.get("e1", 0))
	target.texture = UiIcons.element(e1)
	target.self_modulate.a = PLACEHOLDER_ALPHA
	if not is_supported():
		return
	var list: Array = _waiters.get(key, []) as Array
	if not list.has(target):
		list.append(target)
	_waiters[key] = list
	_enqueue(key, p, sz)


func clear() -> void:
	_cache.clear()
	_lru_order.clear()
	_queue.clear()
	_queued_keys.clear()
	_waiters.clear()
	_job_stage = STAGE_IDLE
	_active_job = {}
	if _vp != null and is_instance_valid(_vp):
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _post_vp != null and is_instance_valid(_post_vp):
		_post_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_park_models()
	set_process(false)


func cache_size() -> int:
	return _cache.size()


func pending_count() -> int:
	return _queue.size() + (1 if _job_stage != STAGE_IDLE else 0)


func avg_bake_ms() -> float:
	if _bake_count <= 0:
		return 0.0
	return (float(_bake_total_usec) / float(_bake_count)) / 1000.0


func avg_setup_ms() -> float:
	if _bake_count <= 0:
		return 0.0
	return (float(_bake_setup_total_usec) / float(_bake_count)) / 1000.0


func avg_readback_ms() -> float:
	if _bake_count <= 0:
		return 0.0
	return (float(_bake_read_total_usec) / float(_bake_count)) / 1000.0


func bake_count() -> int:
	return _bake_count


func reset_stats() -> void:
	_bake_count = 0
	_bake_total_usec = 0
	_bake_setup_total_usec = 0
	_bake_read_total_usec = 0


func _store_cached(key: String, tex: Texture2D) -> void:
	_cache[key] = tex
	_touch_lru(key)


func _touch_lru(key: String) -> void:
	var idx: int = _lru_order.find(key)
	if idx >= 0:
		_lru_order.remove_at(idx)
	_lru_order.append(key)
	while _lru_order.size() > MAX_CACHE_ENTRIES:
		var oldest: String = _lru_order.pop_front()
		_cache.erase(oldest)


func _enqueue(key: String, p: Dictionary, sz: int) -> void:
	if _cache.has(key) or _queued_keys.has(key):
		return
	if _job_stage != STAGE_IDLE and str(_active_job.get("key", "")) == key:
		return
	_queued_keys[key] = true
	_queue.append({"key": key, "data": _bake_data(p, sz), "size_px": sz})
	set_process(true)


func _uses_small_look(p: Dictionary, sz: int) -> bool:
	return sz < CreatureLook.SMALL_PORTRAIT_PX or bool(p.get(CreatureLook.SMALL_KEY, false))


func _bake_data(p: Dictionary, sz: int) -> Dictionary:
	var copy: Dictionary = p.duplicate(true)
	copy[CreatureLook.SMALL_KEY] = _uses_small_look(p, sz)
	return copy


func _ensure_viewport() -> void:
	if _vp != null and is_instance_valid(_vp):
		return
	_vp = SubViewport.new()
	_vp.name = "PortraitBakeViewport"
	var init_bake: int = clampi(DEFAULT_SIZE * SUPERSAMPLE, MIN_SIZE, MAX_BAKE_SIZE)
	_vp.size = Vector2i(init_bake, init_bake)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_vp.handle_input_locally = false
	_vp.gui_disable_input = true
	add_child(_vp)

	_stage_3d = Node3D.new()
	_stage_3d.name = "Stage3D"
	_vp.add_child(_stage_3d)

	_camera = Camera3D.new()
	_camera.fov = CAM_FOV
	_camera.near = 0.08
	_camera.far = 20.0
	_camera.current = true
	_stage_3d.add_child(_camera)

	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.97, 0.92)
	key_light.light_energy = 1.25
	key_light.rotation_degrees = Vector3(-34.0, 28.0, 0.0)
	key_light.shadow_enabled = false
	_stage_3d.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.light_color = Color(0.86, 0.90, 1.0)
	fill_light.light_energy = 0.35
	fill_light.rotation_degrees = Vector3(-18.0, -145.0, 0.0)
	fill_light.shadow_enabled = false
	_stage_3d.add_child(fill_light)

	var world_env := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_CLEAR_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.90, 0.88, 0.97)
	_env.ambient_light_energy = 0.78
	_env.glow_enabled = false
	world_env.environment = _env
	_stage_3d.add_child(world_env)

	_mount_3d = Node3D.new()
	_mount_3d.name = "Mount3D"
	_stage_3d.add_child(_mount_3d)

	_mount_2d = Node2D.new()
	_mount_2d.name = "Mount2D"
	_vp.add_child(_mount_2d)

	_post_vp = SubViewport.new()
	_post_vp.name = "PortraitPostViewport"
	_post_vp.size = Vector2i(DEFAULT_SIZE, DEFAULT_SIZE)
	_post_vp.transparent_bg = true
	_post_vp.disable_3d = true
	_post_vp.msaa_2d = Viewport.MSAA_DISABLED
	_post_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_post_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_post_vp.handle_input_locally = false
	_post_vp.gui_disable_input = true
	add_child(_post_vp)

	_post_rect = TextureRect.new()
	_post_rect.name = "PostRect"
	_post_rect.texture = _vp.get_texture()
	_post_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_post_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_post_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_post_rect.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	_post_rect.position = Vector2.ZERO
	_post_rect.size = Vector2(float(DEFAULT_SIZE), float(DEFAULT_SIZE))
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = POST_SHADER
	var init_step: float = 1.0 / float(DEFAULT_SIZE)
	_post_mat.set_shader_parameter("out_step", Vector2(init_step, init_step))
	_post_rect.material = _post_mat
	_post_vp.add_child(_post_rect)

	_apply_viewport_quality()


func _apply_viewport_quality() -> void:
	if _vp == null or not is_instance_valid(_vp):
		return
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.msaa_2d = Viewport.MSAA_DISABLED
	_vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	_vp.scaling_3d_scale = 1.0


func _ensure_tubby_3d() -> Tubby3D:
	if _tubby_3d == null or not is_instance_valid(_tubby_3d):
		_tubby_3d = TUBBY_SCENE.instantiate() as Tubby3D
		_tubby_3d.process_mode = Node.PROCESS_MODE_DISABLED
		_mount_3d.add_child(_tubby_3d)
	return _tubby_3d


func _ensure_legend_3d() -> Legend3D:
	if _legend_3d == null or not is_instance_valid(_legend_3d):
		_legend_3d = Legend3D.new()
		_legend_3d.process_mode = Node.PROCESS_MODE_DISABLED
		_mount_3d.add_child(_legend_3d)
	return _legend_3d


func _ensure_rig_2d() -> TubbyRig:
	if _rig_2d == null or not is_instance_valid(_rig_2d):
		_rig_2d = TubbyRig.new()
		_rig_2d.process_mode = Node.PROCESS_MODE_DISABLED
		_mount_2d.add_child(_rig_2d)
	return _rig_2d


func _park_models() -> void:
	if _tubby_3d != null and is_instance_valid(_tubby_3d):
		_tubby_3d.visible = false
	if _legend_3d != null and is_instance_valid(_legend_3d):
		_legend_3d.visible = false
	if _rig_2d != null and is_instance_valid(_rig_2d):
		_rig_2d.visible = false


func _start_job(job: Dictionary) -> void:
	var t0: int = Time.get_ticks_usec()
	_ensure_viewport()
	var sz: int = int(job["size_px"])
	var bake_sz: int = clampi(sz * SUPERSAMPLE, MIN_SIZE, MAX_BAKE_SIZE)
	var p: Dictionary = job["data"] as Dictionary
	if _vp.size != Vector2i(bake_sz, bake_sz):
		_vp.size = Vector2i(bake_sz, bake_sz)
	var use_3d: bool = Settings.graphics_3d
	_vp.disable_3d = not use_3d
	_stage_3d.visible = use_3d
	_mount_2d.visible = not use_3d
	_park_models()

	if use_3d:
		var is_leg: bool = Legend3D.model_path(p) != ""
		if is_leg:
			var leg: Legend3D = _ensure_legend_3d()
			leg.visible = true
			leg.setup(p, LEGEND_SCALE, 1.0)
			leg.rotation.y = deg_to_rad(LEGEND_YAW_DEG)
			_frame_legend_camera(leg)
		else:
			var t3d: Tubby3D = _ensure_tubby_3d()
			t3d.visible = true
			t3d.setup(p, 1.0, 1.0)
			t3d.rotation.y = deg_to_rad(PORTRAIT_YAW_DEG)
			_frame_tubby_camera(p)
	else:
		var rig: TubbyRig = _ensure_rig_2d()
		rig.visible = true
		var sc: float = float(bake_sz) / 184.0
		rig.position = Vector2(float(bake_sz) * 0.5, float(bake_sz) * 0.60)
		rig.setup(p, sc, 1.0)
		rig.t = 0.0
		rig.is_blinking = false
		rig.expr = "normal"
		rig.queue_redraw()

	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_active_job = job
	_job_stage = STAGE_BAKE
	_active_setup_usec = Time.get_ticks_usec() - t0


func _trigger_post_pass() -> void:
	var t0: int = Time.get_ticks_usec()
	if _vp != null and is_instance_valid(_vp):
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _post_vp == null or not is_instance_valid(_post_vp):
		var key: String = str(_active_job.get("key", ""))
		_job_stage = STAGE_IDLE
		_active_job = {}
		_waiters.erase(key)
		return
	var sz: int = int(_active_job.get("size_px", DEFAULT_SIZE))
	if _post_vp.size != Vector2i(sz, sz):
		_post_vp.size = Vector2i(sz, sz)
		if _post_rect != null and is_instance_valid(_post_rect):
			_post_rect.size = Vector2(float(sz), float(sz))
		if _post_mat != null:
			var step_px: float = 1.0 / float(sz)
			_post_mat.set_shader_parameter("out_step", Vector2(step_px, step_px))
	_post_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_job_stage = STAGE_POST
	_active_setup_usec += Time.get_ticks_usec() - t0


func _frame_tubby_camera(p: Dictionary) -> void:
	var look: Dictionary = CreatureLook.details(p)
	var has_tall_top: bool = look["hat"] or look["crown"] or "halo_glitch" in look["muts"]
	var tgt: Vector3 = TUBBY_CAM_TARGET
	var pos: Vector3 = TUBBY_CAM_POS
	if bool(look["ring"]):
		# The full portrait has to fit the crown and the rune ring at the feet.
		tgt.y = 0.62
		pos.z = 2.55
	elif has_tall_top:
		tgt.y += 0.05
		pos += Vector3(0.0, 0.05, 0.22)
	_camera.near = 0.08
	_camera.transform = Transform3D(Basis.looking_at(tgt - pos, Vector3.UP), pos)


func _frame_legend_camera(leg: Legend3D) -> void:
	if not leg.is_premium():
		_frame_tubby_camera(leg.data)
		return
	var body_pos: Vector3 = leg.anchor_position("body")
	var head_pos: Vector3 = leg.anchor_position("head")
	var has_hat: bool = bool(leg.data.get("hat", false))
	var torso_h: float = clampf(head_pos.y - body_pos.y, 0.46, 0.72)
	var tgt_y: float = lerpf(body_pos.y, head_pos.y, 0.58) + (0.06 if has_hat else 0.02)
	var tgt: Vector3 = Vector3(0.0, tgt_y, 0.0)
	var dist: float = clampf(torso_h * 2.65 + 0.50, 1.85, 2.22) + (0.14 if has_hat else 0.0)
	var pos: Vector3 = tgt + Vector3(0.0, dist * 0.06, dist)
	_camera.near = maxf(0.08, dist * 0.08)
	_camera.transform = Transform3D(Basis.looking_at(tgt - pos, Vector3.UP), pos)


func _finish_active_job() -> void:
	var t0: int = Time.get_ticks_usec()
	var key: String = str(_active_job.get("key", ""))
	_job_stage = STAGE_IDLE
	_active_job = {}
	if _post_vp != null and is_instance_valid(_post_vp):
		_post_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var vp_tex: ViewportTexture = _post_vp.get_texture()
		if vp_tex != null:
			var img: Image = vp_tex.get_image()
			if img != null and not img.is_empty():
				if img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				img.generate_mipmaps()
				var tex: ImageTexture = ImageTexture.create_from_image(img)
				_store_cached(key, tex)
				var read_usec: int = Time.get_ticks_usec() - t0
				_bake_count += 1
				_bake_setup_total_usec += _active_setup_usec
				_bake_read_total_usec += read_usec
				_bake_total_usec += _active_setup_usec + read_usec
				_deliver_to_waiters(key, tex, true)
				portrait_ready.emit(key)
				return
	_waiters.erase(key)


func _deliver_to_waiters(key: String, tex: Texture2D, animate: bool) -> void:
	if not _waiters.has(key):
		return
	var targets: Array = _waiters[key] as Array
	_waiters.erase(key)
	for item in targets:
		if not is_instance_valid(item) or not (item is TextureRect):
			continue
		var tr: TextureRect = item as TextureRect
		if str(tr.get_meta(BIND_KEY_META, "")) != key:
			continue
		_kill_target_tween(tr)
		tr.texture = tex
		if animate and tr.is_inside_tree():
			tr.self_modulate.a = 0.0
			var tw: Tween = tr.create_tween()
			tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(tr, "self_modulate:a", 1.0, FADE_SEC)
			tr.set_meta(BIND_TWEEN_META, tw)
		else:
			tr.self_modulate.a = 1.0


func _kill_target_tween(target: TextureRect) -> void:
	if not is_instance_valid(target) or not target.has_meta(BIND_TWEEN_META):
		return
	var old_tw: Variant = target.get_meta(BIND_TWEEN_META)
	if old_tw is Tween and (old_tw as Tween).is_valid():
		(old_tw as Tween).kill()
	target.remove_meta(BIND_TWEEN_META)


func _on_settings_changed(key: String) -> void:
	if key == "graphics_3d" or key == "quality":
		clear()
		_apply_viewport_quality()


func _on_progress_reset() -> void:
	clear()
