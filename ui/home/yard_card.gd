class_name YardCard
extends PanelContainer

signal pet_rewarded(uid: int)

const NORMAL_HEIGHT: float = 184.0
const COMPACT_HEIGHT: float = 124.0
const WIDE_WIDTH: float = 910.0
const PIXELS_PER_UNIT: float = 115.0
const PHASE_LABELS: Dictionary = {"day": "День", "evening": "Вечер", "night": "Ночь"}

var _actors: Array[YardActor] = []
var _actors_by_uid: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _roster_salt: int
var _phase: String = "night"
var _compact: bool = false
var _home_active: bool = false
var _app_paused: bool = false
var _running: bool = false
var _is_3d: bool = false
var _roster_dirty: bool = true
var _sync_queued: bool = false
var _clock: float = 0.0
var _meet_again: float = 5.0
var _meeting_left: YardActor
var _meeting_right: YardActor
var _gesture := YardGesture.new()
var _pressed_uid: int = -1
var _scroll: ScrollContainer
var _viewport: SubViewport
var _stage: Node3D
var _camera: Camera3D
var _light: DirectionalLight3D
var _env: Environment
var _shadow_texture: GradientTexture2D

@onready var _meadow: Control = $Column/Meadow
@onready var _material: ShaderMaterial = $Column/Meadow/Sky.material as ShaderMaterial
@onready var _view_3d: TextureRect = $Column/Meadow/View3D
@onready var _rigs: Node2D = $Column/Meadow/Actors2D
@onready var _effects: Node2D = $Column/Meadow/Effects
@onready var _shadows: Node2D = $Column/Meadow/Shadows
@onready var _phase_label: Label = $Column/Header/Phase


func _ready() -> void:
	_rng.randomize()
	_roster_salt = _rng.randi()
	$Column/Header/Icon.texture = UiIcons.get_icon("el_leaf")
	var frame: NinePatchRect = UiKit.nine("frame_common", 0.30)
	frame.name = "KitFrame"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_meadow.add_child(frame)
	_is_3d = Settings.graphics_3d
	_connect_meadow()
	GameData.roster_changed.connect(_mark_roster_dirty)
	GameData.team_changed.connect(_mark_roster_dirty)
	GameData.day_phase_changed.connect(_apply_phase)
	Settings.changed.connect(_on_settings_changed)
	_apply_phase(GameData.day_phase)
	var parent_node: Node = get_parent()
	while parent_node != null and not parent_node is ScrollContainer:
		parent_node = parent_node.get_parent()
	_scroll = parent_node as ScrollContainer
	if _scroll != null:
		_scroll.get_v_scroll_bar().value_changed.connect(_on_scroll_changed)
		_scroll.get_h_scroll_bar().value_changed.connect(_on_scroll_changed)
		_scroll.resized.connect(_queue_sync)
	set_process(false)
	_queue_sync()


func _connect_meadow() -> void:
	_meadow.resized.connect(_on_meadow_resized)
	_meadow.item_rect_changed.connect(_queue_sync)
	_meadow.gui_input.connect(_on_meadow_input)
	visibility_changed.connect(_sync_running)


static func actor_limit(width: float, compact: bool) -> int:
	return 3 if compact or width < WIDE_WIDTH else 5


func set_compact(on: bool) -> void:
	if _compact != on:
		_compact = on
		_meadow.custom_minimum_size.y = COMPACT_HEIGHT if on else NORMAL_HEIGHT
		_mark_roster_dirty()


func set_home_active(on: bool) -> void:
	_home_active = on
	if on and is_node_ready():
		_material.set_shader_parameter("snow", Season.snow_amount(Season.current()))
	_sync_running()
	_queue_sync()


func set_app_paused(on: bool) -> void:
	_app_paused = on
	_sync_running()


func _queue_sync() -> void:
	if not _sync_queued:
		_sync_queued = true
		_sync_running.call_deferred()


func _on_scroll_changed(_value: float) -> void:
	_queue_sync()


func _on_meadow_resized() -> void:
	_mark_roster_dirty()
	if _viewport != null:
		_resize_stage()
	_material.set_shader_parameter("panel_size", _meadow.size)


func _mark_roster_dirty() -> void:
	_roster_dirty = true
	_queue_sync()


func _is_on_screen() -> bool:
	if not (_home_active and not _app_paused and is_visible_in_tree()):
		return false
	var clip: Rect2 = get_viewport_rect()
	if _scroll != null:
		clip = clip.intersection(_scroll.get_global_rect())
	return clip.intersects(_meadow.get_global_rect())


func _sync_running() -> void:
	_sync_queued = false
	if not is_node_ready():
		return
	var should_run: bool = _is_on_screen()
	if should_run and _roster_dirty:
		_reconcile_roster()
	if should_run == _running:
		return
	_running = should_run
	set_process(_running)
	if not _running:
		_gesture.reset()
		_pressed_uid = -1
	for actor in _actors:
		_pause_actor(actor)
	_sync_viewport()


func _sync_viewport() -> void:
	if _viewport != null:
		_viewport.render_target_update_mode = (
			SubViewport.UPDATE_ALWAYS if _running and _is_3d else SubViewport.UPDATE_DISABLED
		)
	_view_3d.visible = _is_3d
	_shadows.visible = _is_3d
	_rigs.visible = not _is_3d


func _apply_phase(phase: String) -> void:
	_phase = phase
	_phase_label.text = str(PHASE_LABELS[phase])
	_material.set_shader_parameter("phase", HomeLife.PHASES.find(phase))
	_material.set_shader_parameter("snow", Season.snow_amount(Season.current()))
	_light_stage()


func _on_settings_changed(key: String) -> void:
	if key == "graphics_3d":
		_is_3d = Settings.graphics_3d
		if _running:
			_reconcile_roster()
		else:
			_mark_roster_dirty()
		_sync_viewport()
	elif key == "quality" and _viewport != null:
		_resize_stage()


func _desired_pets() -> Array[Dictionary]:
	var limit: int = actor_limit(_meadow.size.x, _compact)
	var wanted: Array[Dictionary] = []
	for item in GameData.team_units():
		var pet: Dictionary = item
		wanted.append(pet)
	var extra: Array[Dictionary] = []
	if wanted.size() < limit:
		for item in GameData.roster:
			var pet: Dictionary = item
			if not GameData.is_in_team(int(pet["uid"])):
				extra.append(pet)
		extra.sort_custom(_party_priority)
		for pet in extra:
			wanted.append(pet)
			if wanted.size() >= limit:
				break
	return wanted


func _party_priority(a: Dictionary, b: Dictionary) -> bool:
	return hash(int(a["uid"]) ^ _roster_salt) < hash(int(b["uid"]) ^ _roster_salt)


func _reconcile_roster() -> void:
	_roster_dirty = false
	if _is_3d and _viewport == null:
		_build_stage()
	var next: Array[YardActor] = []
	var wanted: Array[Dictionary] = _desired_pets()
	for i in wanted.size():
		var pet: Dictionary = wanted[i]
		var uid: int = int(pet["uid"])
		var actor: YardActor = _actors_by_uid.get(uid)
		var fresh: bool = actor == null
		if fresh:
			actor = YardActor.new(uid)
			actor.feedback = YardPetFx.new()
			_effects.add_child(actor.feedback)
			_actors_by_uid[uid] = actor
		_lane(actor, i, wanted.size())
		if fresh:
			actor.init_state(i, _phase, _rng)
		_bind_actor(actor, pet, i)
		next.append(actor)
	for actor in _actors:
		if actor not in next:
			if actor == _meeting_left or actor == _meeting_right:
				_cancel_meeting()
			_actors_by_uid.erase(actor.uid)
			actor.model.hide()
			actor.model.queue_free()
			actor.feedback.queue_free()
	_actors = next
	if _meeting_left != null and _actors.find(_meeting_right) != _actors.find(_meeting_left) + 1:
		_cancel_meeting()
	for i in _actors.size():
		_place(_actors[i])
		_pause_actor(_actors[i])
		if _is_3d:
			_position_shadow(i, _actors[i].feet)
	_sync_shadows()
	_sync_viewport()


func _lane(actor: YardActor, index: int, count: int) -> void:
	var width: float = maxf(1.0, _meadow.size.x)
	var span: float = 1.0 / float(count)
	var center: float = (float(index) + 0.5) * span
	var gutter: float = 98.0 if not _compact else 70.0
	var roam: float = maxf(0.005, (span - gutter / width) * 0.5)
	# Moving between slots is instant only on roster/layout changes; keep the old lane offset.
	var offset: float = center - (actor.left + actor.right) * 0.5
	actor.x += offset
	actor.target += offset
	actor.set_lane(center - roam, center + roam)


func _bind_actor(actor: YardActor, pet: Dictionary, slot: int) -> void:
	actor.display_name = GameData.display_name(pet)
	var look: String = "%s|%s|%s|%s|%s|%s" % [
		pet.get("e1"), pet.get("e2"), pet.get("rar"), pet.get("var"),
		pet.get("muts"), GameData.supreme_key(pet),
	]
	if is_instance_valid(actor.model) and (actor.model is Tubby3D) != _is_3d:
		actor.model.hide()
		actor.model.queue_free()
		actor.model = null
	if is_instance_valid(actor.model) and actor.look_key == look:
		return
	actor.look_key = look
	if _is_3d:
		var tubby: Tubby3D = actor.model as Tubby3D
		if tubby == null:
			tubby = Tubby3D.new()
			_stage.add_child(tubby)
		tubby.setup(pet, 1.0, actor.facing)
		actor.model = tubby
	else:
		var rig: YardRig2D = actor.model as YardRig2D
		if rig == null:
			rig = YardRig2D.new()
			rig.stagger(slot)
			_rigs.add_child(rig)
		rig.setup(pet, 0.55, actor.facing)
		actor.model = rig
	_apply_actor_state(actor)


func _pause_actor(actor: YardActor) -> void:
	var mode: ProcessMode = Node.PROCESS_MODE_INHERIT if _running else Node.PROCESS_MODE_DISABLED
	actor.model.process_mode = mode
	actor.model.set_idle_paused(not _running)
	actor.feedback.process_mode = mode


func _apply_actor_state(actor: YardActor) -> void:
	var pose: String = "stand"
	if actor.state == YardActor.State.SIT:
		pose = "sit"
	elif actor.state == YardActor.State.SLEEP:
		pose = "sleep"
	var walking: bool = actor.state == YardActor.State.WALK or actor.state == YardActor.State.MEET
	actor.model.set_pose(pose)
	actor.model.set_facing(actor.facing)
	actor.model.set_walk(actor.pace if walking else 0.0)
	if actor.state == YardActor.State.WAVE:
		actor.model.play_wave()
	if actor.state == YardActor.State.PET:
		actor.model.play_happy()
	actor.feedback.show_sleep(actor.sleep_clock if pose == "sleep" else -1.0)
	if actor.feedback.visible:
		_place_feedback(actor)


func _build_stage() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "YardViewport"
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.gui_disable_input = true
	add_child(_viewport)
	_view_3d.texture = _viewport.get_texture()
	_stage = Node3D.new()
	_viewport.add_child(_stage)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.position.z = 8.0
	_camera.far = 20.0
	_stage.add_child(_camera)
	_camera.make_current()
	_light = DirectionalLight3D.new()
	_light.rotation_degrees = Vector3(-31, 28, 0)
	_stage.add_child(_light)
	var sky_light := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_CLEAR_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky_light.environment = _env
	_stage.add_child(sky_light)
	_resize_stage()
	_light_stage()


func _resize_stage() -> void:
	var resolution: float = minf(1.0, GraphicsQuality.scale_3d())
	if Platform.is_phone():
		resolution = minf(0.9, resolution)
	_viewport.size = Vector2i((_meadow.size * resolution).round()).max(Vector2i(2, 2))
	_viewport.msaa_3d = (
		Viewport.MSAA_2X if not Platform.is_phone() and GraphicsQuality.rank() > 0
		else Viewport.MSAA_DISABLED
	)
	_camera.size = maxf(1.0, _meadow.size.y / PIXELS_PER_UNIT)


func _light_stage() -> void:
	if _light == null:
		return
	match _phase:
		"day":
			_light.light_color = Color("#fff0d7")
			_env.ambient_light_color = Color("#d8edff")
			_light.light_energy = 1.25
		"evening":
			_light.light_color = Color("#ffceb9")
			_env.ambient_light_color = Color("#d8ccff")
			_light.light_energy = 1.18
		_:
			_light.light_color = Color("#e7e6ff")
			_env.ambient_light_color = Color("#c6c6ff")
			_light.light_energy = 1.0
	_env.ambient_light_energy = 0.77


func _sync_shadows() -> void:
	for i in _shadows.get_child_count():
		(_shadows.get_child(i) as Sprite2D).visible = i < _actors.size()


func _position_shadow(index: int, point: Vector2) -> void:
	if _shadow_texture == null:
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(0.05, 0.09, 0.11, 0.46), Color(0.05, 0.09, 0.11, 0.0)])
		_shadow_texture = GradientTexture2D.new()
		_shadow_texture.gradient = grad
		_shadow_texture.width = 64
		_shadow_texture.height = 18
		_shadow_texture.fill = GradientTexture2D.FILL_RADIAL
		_shadow_texture.fill_from = Vector2(0.5, 0.5)
		_shadow_texture.fill_to = Vector2(1.0, 0.5)
	if index >= _shadows.get_child_count():
		var sprite := Sprite2D.new()
		sprite.texture = _shadow_texture
		_shadows.add_child(sprite)
	var shadow: Sprite2D = _shadows.get_child(index) as Sprite2D
	shadow.position = point
	shadow.scale = Vector2.ONE * (0.78 if _compact else 1.0)


func _place(actor: YardActor) -> void:
	var x: float = actor.x
	var hill: float = 0.81 - 0.10 * sin(x * PI) + 0.026 * sin(x * 10.0)
	actor.feet = Vector2(x, hill + 0.065) * _meadow.size
	var body_scale: float = _body_scale()
	if actor.model is TubbyRig:
		var rig: TubbyRig = actor.model as TubbyRig
		rig.rig_scale = 0.55 * body_scale
		var origin: Vector2 = actor.feet - Vector2(0.0, 92.0 * rig.rig_scale)
		rig.transform = Transform2D(
			Vector2(actor.facing * rig.rig_scale, 0.0), Vector2(0.0, rig.rig_scale), origin
		)
	else:
		var model: Tubby3D = actor.model as Tubby3D
		var centered: Vector2 = (actor.feet - _meadow.size * 0.5) / PIXELS_PER_UNIT
		model.position = Vector3(centered.x, -centered.y, 0.0)
		model.scale = Vector3.ONE * body_scale * (0.88 if _compact else 0.89)


func _body_scale() -> float:
	return 0.75 if _compact else 1.0


func _head(actor: YardActor) -> Vector2:
	if actor.model is TubbyRig:
		var rig: TubbyRig = actor.model as TubbyRig
		return _effects.to_local(rig.anchor_position("head"))
	var model: Tubby3D = actor.model as Tubby3D
	var projected: Vector2 = _camera.unproject_position(model.anchor_position("head"))
	return projected * _meadow.size / Vector2(_viewport.size)


func _process(delta: float) -> void:
	step_life(delta)


func step_life(delta: float) -> void:
	_clock = fmod(_clock + delta, 480.0)
	_material.set_shader_parameter("breeze", _clock)
	var speed: float = 48.0 / maxf(1.0, _meadow.size.x)
	for i in _actors.size():
		var actor: YardActor = _actors[i]
		var previous: YardActor.State = actor.state
		actor.advance(delta, speed, _phase, _rng)
		if actor.state != previous:
			_apply_actor_state(actor)
		if previous == YardActor.State.WALK or previous == YardActor.State.MEET:
			_place(actor)
			if _is_3d:
				_position_shadow(i, actor.feet)
		if actor.state == YardActor.State.SLEEP:
			actor.feedback.show_sleep(actor.sleep_clock)
		if actor.feedback.visible:
			_place_feedback(actor)
	_step_meeting(delta)


func _place_feedback(actor: YardActor) -> void:
	var anchor: Vector2 = _head(actor)
	actor.feedback.position = Vector2(anchor.x, maxf(anchor.y, 33.0))


func _step_meeting(delta: float) -> void:
	if _meeting_left != null:
		if is_equal_approx(_meeting_left.x, _meeting_left.target) and is_equal_approx(
			_meeting_right.x, _meeting_right.target
		):
			_meeting_left.enter(YardActor.State.WAVE, 1.30)
			_meeting_right.enter(YardActor.State.WAVE, 1.30)
			_apply_actor_state(_meeting_left)
			_apply_actor_state(_meeting_right)
			_meeting_left = null
			_meeting_right = null
		return
	_meet_again -= delta
	if _meet_again > 0.0:
		return
	_meet_again = _rng.randf_range(2.5, 5.0)
	var start: int = _rng.randi_range(0, maxi(0, _actors.size() - 2))
	for i in range(_actors.size() - 1):
		var j: int = posmod(start + i, _actors.size() - 1)
		if _begin_meeting(_actors[j], _actors[j + 1]):
			_meet_again = _rng.randf_range(10.0, 17.0)
			return


func _begin_meeting(a: YardActor, b: YardActor) -> bool:
	if _meeting_left != null or not a.can_meet() or not b.can_meet():
		return false
	_meeting_left = a
	_meeting_right = b
	a.facing = 1.0
	b.facing = -1.0
	a.begin_walk(a.right, true)
	b.begin_walk(b.left, true)
	_apply_actor_state(a)
	_apply_actor_state(b)
	return true


func _cancel_meeting() -> void:
	for actor: YardActor in [_meeting_left, _meeting_right]:
		if actor != null:
			actor.enter(YardActor.State.IDLE, 1.5)
			_apply_actor_state(actor)
	_meeting_left = null
	_meeting_right = null


func _actor_at(point: Vector2) -> int:
	var closest: float = INF
	var uid: int = -1
	for actor in _actors:
		var foot: Vector2 = actor.feet
		var radius: float = 30.0 if _compact else 37.0
		if absf(point.x - foot.x) > radius or point.y > foot.y + 10.0:
			continue
		if point.y >= _head(actor).y - 17.0 and absf(point.x - foot.x) < closest:
			closest = absf(point.x - foot.x)
			uid = actor.uid
	return uid


func _on_meadow_input(event: InputEvent) -> void:
	if not _running or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		_pointer(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		_gesture.track(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer(YardGesture.MOUSE, event.position, event.pressed, event.canceled)
	elif event is InputEventMouseMotion:
		_gesture.track(YardGesture.MOUSE, event.position)


func _pointer(id: int, point: Vector2, pressed: bool, canceled: bool) -> void:
	if pressed:
		if _gesture.begin(id, point):
			_pressed_uid = _actor_at(point)
	elif _gesture.pointer == id:
		var tap: bool = _gesture.end(id, point, canceled)
		if tap and _pressed_uid >= 0 and Rect2(Vector2.ZERO, _meadow.size).has_point(point):
			pet_actor(_pressed_uid)
		_pressed_uid = -1


func pet_actor(uid: int) -> void:
	var actor: YardActor = _actors_by_uid.get(uid)
	var pet: Dictionary = GameData.get_by_uid(uid)
	if actor == null or pet.is_empty() or not _running:
		return
	if actor == _meeting_left or actor == _meeting_right:
		_cancel_meeting()
	actor.enter(YardActor.State.PET, 1.20)
	_apply_actor_state(actor)
	_place_feedback(actor)
	var message: String = YardPetFx.award(pet)
	actor.feedback.burst(message)
	if not message.is_empty():
		pet_rewarded.emit(uid)
