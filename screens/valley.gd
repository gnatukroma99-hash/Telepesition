class_name ValleyScreen
extends ScreenBase
## Долина, the main screen (AFK-3, R01): painted valley backdrop (day / evening / night / winter),
## pannable on wide phones with soft inertia, up to 10 walking pets on cobblestone paths,
## painted R16 ribbons with pulsing red dots from GameData.valley_badges(), animated cupcake chest
## with kit progress bar & sparkles, and Arena wobble feedback.

signal chest_requested

const BACKDROP_SCRIPT: GDScript = preload("res://ui/valley/valley_backdrop.gd")
const WALKERS_SCRIPT: GDScript = preload("res://ui/valley/valley_walkers.gd")
const RIBBON_SCRIPT: GDScript = preload("res://ui/valley/valley_ribbon.gd")
const FX_SCRIPT: GDScript = preload("res://ui/valley/valley_fx.gd")
const FONT_EXTRABOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")
const DRAG_SLOP_PX: float = 14.0
const PAN_DAMPING: float = 7.5
const DOT_PX: float = 24.0

var _backdrop: ValleyBackdrop
var _walkers: ValleyWalkers
var _fx_layer: ValleyFx
var _hotspots: Dictionary = {}
var _ribbons: Dictionary = {}
var _chest_btn: TextureButton
var _chest_bar: ProgressBar
var _chest_lbl: Label
var _chest_dot: TextureRect
var _tick: Timer

var _pan: Vector2 = ValleyRules.DEFAULT_PAN
var _pan_vel: Vector2 = Vector2.ZERO
var _drag_active: bool = false
var _dragging: bool = false
var _drag_index: int = -1
var _drag_start: Vector2 = Vector2.ZERO
var _drag_prev: Vector2 = Vector2.ZERO
var _drag_suppress_until: int = -1
var _chest_has_loot: bool = false
var _chest_base_pos: Vector2 = Vector2.ZERO
var _anim_clock: float = 0.0
var _app_paused: bool = false


func _ready() -> void:
	screen_id = "valley"
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true

	_backdrop = BACKDROP_SCRIPT.new() as ValleyBackdrop
	_backdrop.name = "ValleyBackdrop"
	_backdrop.set_pan(_pan)
	_backdrop.resized.connect(_layout)

	_walkers = WALKERS_SCRIPT.new() as ValleyWalkers
	_walkers.name = "ValleyWalkers"
	_walkers.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_walkers)

	_fx_layer = FX_SCRIPT.new() as ValleyFx
	_fx_layer.name = "ValleyFx"
	_fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fx_layer)

	for b: Dictionary in ValleyRules.entries():
		_build_entry(b)
	_build_chest()

	_tick = Timer.new()
	_tick.wait_time = 1.0
	_tick.timeout.connect(_refresh_live)
	add_child(_tick)

	resized.connect(_layout)
	_connect_signals()
	_apply_atmosphere()
	_walkers.sync_roster()
	set_process(false)


func _exit_tree() -> void:
	set_process(false)
	for sig: Signal in [
		GameData.chest_changed, GameData.goals_changed, GameData.roster_changed,
		GameData.team_changed, GameData.campaign_changed,
	]:
		if sig.is_connected(_on_data_changed):
			sig.disconnect(_on_data_changed)
	if GameData.night_mode_changed.is_connected(_on_atmosphere_changed):
		GameData.night_mode_changed.disconnect(_on_atmosphere_changed)
	if GameData.day_phase_changed.is_connected(_on_phase_changed):
		GameData.day_phase_changed.disconnect(_on_phase_changed)


func get_backdrop() -> Control:
	return _backdrop


func uses_viewport_height() -> bool:
	return true


func on_show() -> void:
	super.on_show()
	_pan_vel = Vector2.ZERO
	_drag_active = false
	_dragging = false
	_apply_atmosphere()
	_walkers.sync_roster()
	_refresh_live()
	_tick.start()
	_backdrop.set_animating(not _app_paused)
	set_process(not _app_paused)
	_layout.call_deferred()


func on_hide() -> void:
	super.on_hide()
	_drag_active = false
	_dragging = false
	_tick.stop()
	_backdrop.set_animating(false)
	set_process(false)


func on_app_paused() -> void:
	_app_paused = true
	_tick.stop()
	_backdrop.set_animating(false)
	set_process(false)


func on_app_resumed() -> void:
	_app_paused = false
	if _is_shown and visible:
		_tick.start()
		_backdrop.set_animating(true)
		set_process(true)


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	for r_v in _ribbons.values():
		(r_v as ValleyRibbon).set_compact(_compact)
	_layout()


func refresh() -> void:
	_apply_atmosphere()
	_walkers.sync_roster()
	_refresh_live()
	_layout()


## The building's entry button (tests, coach).
func get_entry(id: String) -> Control:
	return _hotspots.get(id) as Control


func get_chest_button() -> Control:
	return _chest_btn


func get_walkers() -> ValleyWalkers:
	return _walkers


func get_walker_count() -> int:
	return _walkers.walker_count() if is_instance_valid(_walkers) else 0


func get_pan() -> Vector2:
	return _pan


func set_pan(next_pan: Vector2) -> void:
	_pan = next_pan.clamp(-Vector2.ONE, Vector2.ONE)
	_pan_vel = Vector2.ZERO
	if is_instance_valid(_backdrop):
		_backdrop.set_pan(_pan)
	_layout()


## Where the plate lies, in this screen's coordinates.
func plate_rect() -> Rect2:
	if not is_instance_valid(_backdrop) or not _backdrop.is_inside_tree():
		return Rect2()
	var r: Rect2 = ValleyRules.cover_rect(_backdrop.size, _pan)
	var to_local: Transform2D = (
		get_global_transform().affine_inverse() * _backdrop.get_global_transform()
	)
	return Rect2(to_local * r.position, to_local.basis_xform(r.size))


func _process(delta: float) -> void:
	if not visible or _app_paused:
		set_process(false)
		return
	var dt: float = minf(delta, 0.05)
	_anim_clock += dt

	if not _drag_active and _pan_vel.length_squared() > 0.0001:
		var next_p: Vector2 = (_pan + _pan_vel * dt).clamp(-Vector2.ONE, Vector2.ONE)
		if next_p.is_equal_approx(_pan):
			_pan_vel = Vector2.ZERO
		else:
			_pan = next_p
			_backdrop.set_pan(_pan)
			_layout()
		_pan_vel = _pan_vel.move_toward(Vector2.ZERO, PAN_DAMPING * dt * _pan_vel.length() + dt)

	_walkers.step(dt)
	_fx_layer.step(dt)
	for r_v in _ribbons.values():
		(r_v as ValleyRibbon).step_anim(dt)

	if is_instance_valid(_chest_btn):
		var bob: float = sin(_anim_clock * 3.0) * (3.5 if _chest_has_loot else 1.2)
		_chest_btn.position = Vector2(_chest_base_pos.x, _chest_base_pos.y + bob)
		if _chest_dot.visible:
			var sc: float = 1.0 + 0.12 * sin(_anim_clock * 4.2)
			_chest_dot.scale = Vector2(sc, sc)


func _input(event: InputEvent) -> void:
	if not _is_shown or not is_visible_in_tree() or _app_paused:
		return
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_handle_pointer_button(st.pressed, st.index, st.position, true)
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		if sd.device != InputEvent.DEVICE_ID_EMULATION:
			_handle_pointer_drag(sd.index, sd.position)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.device == InputEvent.DEVICE_ID_EMULATION or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		_handle_pointer_button(mb.pressed, -10, mb.position, false)
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if mm.device != InputEvent.DEVICE_ID_EMULATION and _drag_active and _drag_index == -10:
			_handle_pointer_drag(-10, mm.position)


func _handle_pointer_button(
	pressed: bool, idx: int, screen_pos: Vector2, is_touch: bool,
) -> void:
	var local_pos: Vector2 = get_global_transform().affine_inverse() * screen_pos
	if pressed:
		if Rect2(Vector2.ZERO, size).has_point(local_pos):
			_drag_active = true
			_dragging = false
			_drag_index = idx
			_drag_start = local_pos
			_drag_prev = local_pos
			_pan_vel = Vector2.ZERO
		return
	if not _drag_active or idx != _drag_index:
		return
	var was_drag: bool = _dragging
	_drag_active = false
	_dragging = false
	_drag_index = -1
	_handle_pointer_release(local_pos, was_drag, is_touch)


func _handle_pointer_release(local_pos: Vector2, was_drag: bool, is_touch: bool) -> void:
	if was_drag:
		_drag_suppress_until = Engine.get_process_frames() + 6
		get_viewport().set_input_as_handled()
		return
	if not Rect2(Vector2.ZERO, size).has_point(local_pos):
		return
	# Priority: ribbons & chest first, then walking pets, then building hotspots, then Arena.
	if _try_ribbon_or_chest_tap(local_pos, is_touch):
		return
	if _walkers.try_tap(local_pos) >= 0:
		_drag_suppress_until = Engine.get_process_frames() + 3
		get_viewport().set_input_as_handled()
		return
	if is_touch and _try_hotspot_tap(local_pos):
		return
	if _try_tap_arena(local_pos):
		get_viewport().set_input_as_handled()


func _handle_pointer_drag(idx: int, screen_pos: Vector2) -> void:
	if not _drag_active or idx != _drag_index:
		return
	var local_pos: Vector2 = get_global_transform().affine_inverse() * screen_pos
	if not _dragging:
		if local_pos.distance_to(_drag_start) <= DRAG_SLOP_PX:
			return
		_dragging = true
	_drag_suppress_until = Engine.get_process_frames() + 8
	var delta_px: Vector2 = local_pos - _drag_prev
	_drag_prev = local_pos
	var over: Vector2 = _overflow_px()
	if over.x <= 1.0 and over.y <= 1.0:
		return
	var d_pan := Vector2(
		(-delta_px.x * 2.0 / over.x) if over.x > 1.0 else 0.0,
		(-delta_px.y * 2.0 / over.y) if over.y > 1.0 else 0.0,
	)
	var next_p: Vector2 = (_pan + d_pan).clamp(-Vector2.ONE, Vector2.ONE)
	_pan_vel = (next_p - _pan) * 28.0
	_pan = next_p
	_backdrop.set_pan(_pan)
	_layout()
	get_viewport().set_input_as_handled()


func _try_ribbon_or_chest_tap(local_pos: Vector2, is_touch: bool) -> bool:
	if _chest_btn.get_rect().has_point(local_pos):
		if is_touch:
			_on_chest_pressed()
			_drag_suppress_until = Engine.get_process_frames() + 3
			get_viewport().set_input_as_handled()
		return true
	for b: Dictionary in ValleyRules.entries():
		var id: String = str(b["id"])
		var rib: Control = _ribbons[id]
		if rib.get_rect().has_point(local_pos):
			_on_entry_pressed(id, str(b["tab"]))
			_drag_suppress_until = Engine.get_process_frames() + 3
			get_viewport().set_input_as_handled()
			return true
	return false


func _try_hotspot_tap(local_pos: Vector2) -> bool:
	for b: Dictionary in ValleyRules.entries():
		var id: String = str(b["id"])
		var hot: Control = _hotspots[id]
		if hot.get_rect().has_point(local_pos):
			_on_entry_pressed(id, str(b["tab"]))
			_drag_suppress_until = Engine.get_process_frames() + 3
			get_viewport().set_input_as_handled()
			return true
	return false


func _try_tap_arena(local_pos: Vector2) -> bool:
	var arena_cfg: Dictionary = ValleyRules.building("arena")
	if arena_cfg.is_empty():
		return false
	var plate: Rect2 = plate_rect()
	if plate.size.x <= 4.0:
		return false
	var ar: Rect2 = arena_cfg["rect"] as Rect2
	var box := Rect2(plate.position + ar.position * plate.size, ar.size * plate.size)
	if not box.has_point(local_pos):
		return false
	_fx_layer.trigger_arena_wobble(box)
	Sfx.play("tap")
	return true


func _overflow_px() -> Vector2:
	if not is_instance_valid(_backdrop):
		return Vector2.ZERO
	var r: Rect2 = ValleyRules.cover_rect(_backdrop.size, Vector2.ZERO)
	return (r.size - _backdrop.size).max(Vector2.ZERO)


func _build_entry(b: Dictionary) -> void:
	var id: String = str(b["id"])
	var tab: String = str(b["tab"])
	var hot := Button.new()
	hot.name = "Entry_" + id
	hot.flat = true
	hot.focus_mode = Control.FOCUS_ALL
	hot.mouse_filter = Control.MOUSE_FILTER_PASS
	hot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hot.tooltip_text = str(b["title"])
	hot.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	hot.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	hot.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	hot.pressed.connect(_on_entry_pressed.bind(id, tab))
	hot.mouse_entered.connect(_on_entry_hover.bind(id, true))
	hot.mouse_exited.connect(_on_entry_hover.bind(id, false))
	CoachTarget.tag(hot, ValleyRules.coach_id(id))
	add_child(hot)
	_hotspots[id] = hot

	var ribbon: ValleyRibbon = RIBBON_SCRIPT.new() as ValleyRibbon
	ribbon.name = "Ribbon_" + id
	add_child(ribbon)
	ribbon.set_title(str(b["title"]))
	ribbon.set_compact(_compact)
	_ribbons[id] = ribbon


func _build_chest() -> void:
	_chest_btn = TextureButton.new()
	_chest_btn.name = "ValleyChest"
	_chest_btn.texture_normal = load("res://assets/afk/valley/chest.png") as Texture2D
	_chest_btn.ignore_texture_size = true
	_chest_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_chest_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_chest_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_chest_btn.tooltip_text = "Сундук добычи"
	_chest_btn.pressed.connect(_on_chest_pressed)
	CoachTarget.tag(_chest_btn, ValleyRules.coach_id("chest"))
	add_child(_chest_btn)

	_chest_bar = ProgressBar.new()
	_chest_bar.name = "ChestBar"
	_chest_bar.show_percentage = false
	_chest_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chest_bar.add_theme_stylebox_override("background", UiKit.box("bar_empty", 0.28, 2.0))
	_chest_bar.add_theme_stylebox_override("fill", UiKit.box("bar_fill", 0.28, 2.0))
	add_child(_chest_bar)

	var ls := LabelSettings.new()
	ls.font = FONT_EXTRABOLD
	ls.font_size = 16
	ls.font_color = Color("#fff6d6")
	ls.outline_size = 5
	ls.outline_color = Color("#2b1408")

	_chest_lbl = Label.new()
	_chest_lbl.name = "ChestTime"
	_chest_lbl.label_settings = ls
	_chest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chest_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chest_lbl)

	_chest_dot = UiKit.icon_rect("dot_red", DOT_PX)
	_chest_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_chest_dot.offset_left = -DOT_PX * 0.72
	_chest_dot.offset_right = DOT_PX * 0.28
	_chest_dot.offset_top = -DOT_PX * 0.10
	_chest_dot.offset_bottom = DOT_PX * 0.90
	_chest_dot.pivot_offset = Vector2(DOT_PX * 0.5, DOT_PX * 0.5)
	_chest_dot.visible = false
	_chest_btn.add_child(_chest_dot)


func _connect_signals() -> void:
	for sig: Signal in [
		GameData.chest_changed, GameData.goals_changed, GameData.roster_changed,
		GameData.team_changed, GameData.campaign_changed,
	]:
		sig.connect(_on_data_changed)
	for sig2: Signal in [
		GameData.creature_leveled_up, GameData.creature_ascended, GameData.currency_changed,
	]:
		sig2.connect(_on_data_changed.unbind(2))
	GameData.night_mode_changed.connect(_on_atmosphere_changed)
	GameData.day_phase_changed.connect(_on_phase_changed)


func _on_entry_hover(id: String, on: bool) -> void:
	if _ribbons.has(id):
		(_ribbons[id] as ValleyRibbon).set_hovered(on)


func _on_entry_pressed(id: String, tab: String) -> void:
	if Engine.get_process_frames() <= _drag_suppress_until:
		return
	if _ribbons.has(id):
		(_ribbons[id] as ValleyRibbon).trigger_bounce()
	if _hotspots.has(id):
		_fx_layer.flash_building((_hotspots[id] as Control).get_rect())
	Sfx.play("tap")
	navigate_requested.emit(tab)


func _on_chest_pressed() -> void:
	if Engine.get_process_frames() <= _drag_suppress_until:
		return
	Sfx.play("tap")
	chest_requested.emit()


func _apply_atmosphere() -> void:
	if is_instance_valid(_backdrop):
		_backdrop.set_atmosphere(GameData.night_mode, Season.month(), GameData.day_phase)


func _on_atmosphere_changed(_is_night: bool) -> void:
	_apply_atmosphere()


func _on_phase_changed(_phase: String) -> void:
	_apply_atmosphere()


func _on_data_changed() -> void:
	if _is_shown:
		_walkers.sync_roster()
		_refresh_live()


func _refresh_live() -> void:
	var badges: Dictionary = GameData.valley_badges()
	for id: String in _ribbons:
		(_ribbons[id] as ValleyRibbon).set_badge(bool(badges.get(id, false)))
	var chest: Dictionary = GameData.chest_pending()
	var minutes: float = float(chest.get("minutes", 0.0))
	_chest_has_loot = minutes >= 1.0
	_chest_bar.max_value = AfkRules.CHEST_CAP_MIN
	_chest_bar.value = minutes
	_chest_lbl.text = "Полон!" if bool(chest.get("full", false)) else _chest_time(minutes)
	_chest_dot.visible = bool(badges.get("chest", false))
	_fx_layer.set_chest_state(
		Rect2(_chest_base_pos, _chest_btn.size), _chest_has_loot
	)


func _chest_time(minutes: float) -> String:
	var m: int = int(minutes)
	return "%d ч %02d мин" % [m / 60, m % 60]


func _layout() -> void:
	var plate: Rect2 = plate_rect()
	if plate.size.x <= 0.0:
		return
	_walkers.set_plate_rect(plate)
	var pad: Vector2 = Vector2(8.0, 6.0)
	for b: Dictionary in ValleyRules.entries():
		var id: String = str(b["id"])
		var r: Rect2 = b["rect"] as Rect2
		var hot: Control = _hotspots[id]
		var raw_r := Rect2(plate.position + r.position * plate.size, r.size * plate.size)
		var view_r := Rect2(Vector2.ZERO, size)
		var clipped: Rect2 = raw_r.intersection(view_r)
		if clipped.size.x < 56.0 or clipped.size.y < 56.0:
			var c_pt: Vector2 = raw_r.get_center().clamp(
				Vector2(28.0, 28.0), (size - Vector2(28.0, 28.0)).max(Vector2(28.0, 28.0))
			)
			clipped = Rect2(c_pt - Vector2(28.0, 28.0), Vector2(56.0, 56.0))
		hot.position = clipped.position
		hot.size = clipped.size

		var ribbon: ValleyRibbon = _ribbons[id] as ValleyRibbon
		var rs: Vector2 = ribbon.get_combined_minimum_size()
		var at: Vector2 = plate.position + (b["ribbon"] as Vector2) * plate.size - rs * 0.5
		ribbon.size = rs
		ribbon.position = at.clamp(pad, (size - rs - pad).max(pad))

	var cw: float = maxf(68.0, ValleyRules.CHEST_WIDTH * plate.size.x)
	var cc: Vector2 = plate.position + ValleyRules.CHEST_AT * plate.size
	var bar_h: float = 18.0 if _compact else 20.0
	var lbl_h: float = _chest_lbl.get_combined_minimum_size().y
	var bottom_limit: float = size.y - cw * 0.44 - bar_h - lbl_h - 4.0
	if _pan.y >= -0.35:
		cc.y = minf(cc.y, maxf(cw * 0.5, bottom_limit))
	cc.x = clampf(cc.x, cw * 0.55, maxf(cw * 0.55, size.x - cw * 0.55))

	_chest_btn.size = Vector2(cw, cw)
	_chest_base_pos = cc - _chest_btn.size * 0.5
	_chest_btn.position = _chest_base_pos
	var bar_w: float = maxf(96.0, cw * 0.94)
	_chest_bar.size = Vector2(bar_w, bar_h)
	_chest_bar.position = Vector2(cc.x - bar_w * 0.5, cc.y + cw * 0.42)
	_chest_lbl.size = Vector2(maxf(120.0, cw * 1.45), lbl_h)
	_chest_lbl.position = Vector2(cc.x - _chest_lbl.size.x * 0.5, _chest_bar.position.y + bar_h + 1.0)
	_fx_layer.set_chest_state(Rect2(_chest_base_pos, _chest_btn.size), _chest_has_loot)
