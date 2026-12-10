class_name CoachOverlay
extends Control
## Nonmodal guidance: the shader and finger pass every pointer event through.

## Refresh ticks (0.2 s each) after a tab or target change that keep scrolling the target into
## view: a screen shown for the first time builds and sorts its cards a few frames later.
const SCROLL_TICKS: int = 5

var target: Control
var target_id: String = ""
var hole_rect: Rect2
var bubble: PanelContainer
var next_button: Button
var skip_button: Button
var header: Label
var title: Label
var body: Label
var finger: Control
var _finger_art: Sprite2D
var _finger_angle: float = 0.0
var _shell: Control
var _step: int = -1
var _shade: ColorRect
var _material: ShaderMaterial
var _scrolls: Array[ScrollContainer] = []
var _refresh_left: float = 0.0
var _scroll_ticks: int = 0
var _last_tab: String = ""
var _presented: bool = false
var _fade: Tween
var _settle: Tween
var _bob: Tween
var _bob_offset: float = 0.0
var _finger_base: Vector2
var _pad_active: bool = false
var _focus_target: Control
var _old_top: NodePath
var _old_next: NodePath
var _last_rect: Rect2
var _last_size: Vector2
var _heading: BoxContainer
var _actions: BoxContainer


func _ready() -> void:
	name = "CoachOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	visible = false
	modulate.a = 0.0
	resized.connect(refresh)
	UiWindow.compact_changed.connect(_on_compact)
	UiWindow.safe_margins_changed.connect(_on_safe)
	_bob = create_tween().set_loops()
	_bob.tween_property(self, "_bob_offset", 10.0, 0.333).set_trans(Tween.TRANS_SINE)
	_bob.tween_property(self, "_bob_offset", 0.0, 0.333).set_trans(Tween.TRANS_SINE)
	_bob.pause()


func attach(shell: Control) -> void:
	_shell = shell
	set_step(GameData.tutorial_step)


func set_step(step: int) -> void:
	_step = step
	_restore_focus_links()
	var data: Dictionary = TutorialSteps.step(step)
	if data.is_empty():
		_set_presented(false)
		set_process(false)
		return
	set_process(true)
	header.text = TutorialSteps.header(step)
	title.text = str(data["title"])
	body.text = str(data["text"])
	next_button.text = str(data["button"])
	next_button.visible = not next_button.text.is_empty()
	if _settle != null and _settle.is_valid():
		_settle.kill()
	_material.set_shader_parameter("dim", 0.45)
	_settle = create_tween()
	_settle.tween_interval(2.0)
	_settle.tween_method(_set_dim, 0.45, 0.25, 0.8)
	if not _presented:
		_settle.pause()
	target = null
	refresh()


func is_showing() -> bool:
	return _presented


func refresh() -> void:
	_refresh_left = 0.0
	_last_rect = Rect2()
	_last_size = Vector2.ZERO
	if is_instance_valid(_shell):
		_process(0.0)


func _on_compact(_on: bool) -> void:
	refresh()


func _on_safe(_safe: Vector4i) -> void:
	refresh()


func _process(delta: float) -> void:
	if not is_instance_valid(_shell) or _step >= TutorialSteps.DONE:
		return
	_refresh_left -= delta
	if _refresh_left <= 0.0 or _last_tab != _shell.current_tab:
		if _last_tab != _shell.current_tab:
			_scroll_ticks = SCROLL_TICKS
		_refresh_left = 0.2
		_last_tab = _shell.current_tab
		_resolve_target()
		if _scroll_ticks > 0:
			_scroll_ticks -= 1
			_scroll_into_view(target)
	var allowed: bool = is_instance_valid(target) and target.is_visible_in_tree()
	allowed = allowed and not _blocked()
	if allowed:
		hole_rect = _visible_target_rect()
		allowed = hole_rect.has_area()
	_set_presented(allowed)
	if not allowed:
		return
	if hole_rect != _last_rect or size != _last_size:
		_layout()
		_last_rect = hole_rect
		_last_size = size
	finger.position = _finger_base + Vector2(0.0, -1.0).rotated(_finger_angle) * _bob_offset
	if _shell.gamepad_nav.active != _pad_active:
		_pad_active = _shell.gamepad_nav.active
		if _pad_active:
			_focus_guidance()


func _blocked() -> bool:
	var arena_screen: ScreenBase = _shell.get_screen("campaign")
	var result: Control = arena_screen.result_panel
	return is_instance_valid(_shell.splash) or _shell._app_paused \
		or _shell.is_transitioning() or _shell.gamepad_nav.modal() != null \
		or _shell._is_battle_playing() \
		or (is_instance_valid(result) and result.is_visible_in_tree())


func _resolve_target() -> void:
	theme = UiWindow.get_theme_for_mode(GameData.night_mode)
	target_id = TutorialSteps.route_target(_step, _shell.current_tab)
	var found: Control = CoachTarget.find(get_tree(), target_id)
	if found != null and target_id == "legends" and found.get_child_count() > 0:
		found = found.get_child(0) as Control
	if found == target:
		return
	_restore_focus_links()
	target = found
	_scrolls.clear()
	_last_rect = Rect2()
	if target == null:
		return
	var parent: Node = target.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			_scrolls.append(parent as ScrollContainer)
		parent = parent.get_parent()
	_scroll_ticks = SCROLL_TICKS
	_scroll_into_view.call_deferred(target)
	if _presented:
		_bind_focus_links()
		if _shell.gamepad_nav.active:
			_focus_guidance()


func _scroll_into_view(ctrl: Control) -> void:
	if not is_instance_valid(ctrl) or ctrl != target or not ctrl.is_visible_in_tree():
		return
	# Not sorted into its container yet (an empty grid, a card added this frame): scrolling now
	# lands on a wrong spot, so a later refresh tick retries.
	if not ctrl.get_global_rect().has_area():
		return
	for scroll: ScrollContainer in _scrolls:
		if is_instance_valid(scroll) and not scroll.get_global_rect().encloses(
			ctrl.get_global_rect()
		):
			scroll.ensure_control_visible(ctrl)


func _visible_target_rect() -> Rect2:
	var rect: Rect2 = target.get_global_rect()
	for scroll: ScrollContainer in _scrolls:
		rect = rect.intersection(scroll.get_global_rect())
	return rect.intersection(_safe_rect())


func _safe_rect() -> Rect2:
	var safe: Vector4i = UiWindow.safe_margins
	return Rect2(Vector2(safe.x + 12.0, safe.y + 12.0),
		size - Vector2(safe.x + safe.z + 24.0, safe.y + safe.w + 24.0))


func _set_presented(on: bool) -> void:
	if _presented == on:
		return
	_presented = on
	if _fade != null and _fade.is_valid():
		_fade.kill()
	next_button.disabled = not on
	skip_button.disabled = not on
	if on:
		visible = true
		_bob.play()
		if _settle != null and _settle.is_valid():
			_settle.play()
		_bind_focus_links()
		_pad_active = _shell.gamepad_nav.active
		if _pad_active:
			_focus_guidance()
	else:
		_bob.pause()
		if _settle != null and _settle.is_valid():
			_settle.pause()
		_restore_focus_links()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 1.0 if on else 0.0, 0.12)
	if not on:
		_fade.tween_callback(hide)


func _build() -> void:
	_shade = ColorRect.new()
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/coach_hole.gdshader")
	_shade.material = _material
	add_child(_shade)
	finger = Control.new()
	finger.name = "CoachFinger"
	finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	finger.size = Vector2(64.0, 64.0)
	finger.custom_minimum_size = Vector2(64.0, 64.0)
	add_child(finger)
	_finger_art = Sprite2D.new()
	_finger_art.texture = UiIcons.get_icon("finger")
	_finger_art.position = Vector2(32.0, 32.0)
	if _finger_art.texture != null:
		var tsz: Vector2 = _finger_art.texture.get_size()
		if tsz.x > 0.0 and tsz.y > 0.0:
			_finger_art.scale = Vector2(64.0 / tsz.x, 64.0 / tsz.y)
	finger.add_child(_finger_art)
	bubble = PanelContainer.new()
	bubble.name = "CoachBubble"
	bubble.theme_type_variation = &"TooltipPanel"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.resized.connect(_invalidate_layout)
	add_child(bubble)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 8)
	bubble.add_child(column)
	_heading = BoxContainer.new()
	_heading.vertical = true
	_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_heading)
	header = _label(_heading, &"GoldLabel")
	title = _label(_heading, &"TitleLabel")
	body = _label(column, &"Label")
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_actions = BoxContainer.new()
	_actions.vertical = true
	_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_actions.add_theme_constant_override("separation", 8)
	column.add_child(_actions)
	next_button = _button(_actions, "", &"PrimaryButton")
	next_button.pressed.connect(_advance)
	skip_button = _button(_actions, TutorialSteps.SKIP_TEXT, &"GhostButton")
	skip_button.pressed.connect(GameData.skip_tutorial)


func _label(parent: Control, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, variation: StringName) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.theme_type_variation = variation
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	return button


func _layout() -> void:
	var safe: Rect2 = _safe_rect()
	var compact: bool = UiWindow.compact
	_heading.vertical = not (compact and _step == 0)
	_heading.add_theme_constant_override("separation", 10 if compact and _step == 0 else 4)
	_actions.vertical = not compact
	title.theme_type_variation = &"SubtitleLabel" if compact else &"TitleLabel"
	var height: float = 56.0 if compact else 48.0
	next_button.custom_minimum_size.y = height
	skip_button.custom_minimum_size.y = height
	var width: float = minf(360.0 if compact else 390.0, safe.size.x)
	bubble.custom_minimum_size.x = width
	bubble.size = Vector2(width, bubble.get_combined_minimum_size().y)
	var bh: float = bubble.size.y
	var gap: float = 12.0 if compact else 20.0
	var center: Vector2 = hole_rect.get_center()
	var pos: Vector2 = Vector2(center.x - width * 0.5, hole_rect.end.y + gap)
	if pos.y + bh > safe.end.y:
		pos.y = hole_rect.position.y - bh - gap
	if pos.y < safe.position.y:
		pos.y = clampf(center.y - bh * 0.5, safe.position.y, safe.end.y - bh)
		pos.x = hole_rect.end.x + gap
		if pos.x + width > safe.end.x:
			pos.x = hole_rect.position.x - width - gap
	pos.x = clampf(pos.x, safe.position.x, maxf(safe.position.x, safe.end.x - width))
	pos.y = clampf(pos.y, safe.position.y, maxf(safe.position.y, safe.end.y - bh))
	bubble.position = pos
	_place_finger(safe)
	_material.set_shader_parameter("canvas_size", size)
	var hole: Rect2 = hole_rect.grow(5.0)
	_material.set_shader_parameter("hole", Vector4(hole.position.x, hole.position.y,
		hole.size.x, hole.size.y))


func _place_finger(safe: Rect2) -> void:
	var center: Vector2 = hole_rect.get_center()
	var pad: float = 10.0
	var inner: Rect2 = safe.grow(-pad)
	var candidates: Array[Vector2] = [
		Vector2(hole_rect.end.x + 6.0, center.y - 32.0),
		Vector2(hole_rect.position.x - 70.0, center.y - 32.0),
		Vector2(center.x - 32.0, hole_rect.position.y - 78.0),
		Vector2(center.x - 32.0, hole_rect.end.y + 6.0),
		Vector2(hole_rect.end.x - 84.0, hole_rect.position.y - 78.0),
	]
	var angles: Array[float] = [-PI * 0.5, PI * 0.5, PI, 0.0, PI]
	var placed: bool = false
	for i: int in candidates.size():
		var rect: Rect2 = Rect2(candidates[i], Vector2(64.0, 64.0))
		if inner.encloses(rect) and not rect.intersects(bubble.get_global_rect()):
			_finger_base = candidates[i]
			_finger_angle = angles[i]
			placed = true
			break
	if not placed:
		_finger_base = Vector2(hole_rect.end.x - 70.0, hole_rect.position.y + 8.0)
		_finger_angle = -PI * 0.5
	var max_x: float = maxf(inner.position.x, inner.end.x - 64.0)
	var max_y: float = maxf(inner.position.y, inner.end.y - 64.0)
	_finger_base.x = clampf(_finger_base.x, inner.position.x, max_x)
	_finger_base.y = clampf(_finger_base.y, inner.position.y, max_y)
	_finger_art.rotation = _finger_angle
	finger.position = _finger_base


func _set_dim(value: float) -> void:
	_material.set_shader_parameter("dim", value)


func _invalidate_layout() -> void:
	_last_size = Vector2.ZERO


## The bubble button finishes only the steps that have one (TutorialSteps "button"); the others
## finish by doing the action.
func _advance() -> void:
	if not str(TutorialSteps.step(_step).get("button", "")).is_empty():
		GameData.set_tutorial_step(_step + 1)


func _bind_focus_links() -> void:
	_restore_focus_links()
	for button: Button in [next_button, skip_button]:
		button.focus_neighbor_top = NodePath()
		button.focus_neighbor_bottom = NodePath()
		button.focus_neighbor_left = NodePath()
		button.focus_neighbor_right = NodePath()
		button.focus_next = NodePath()
		button.focus_previous = NodePath()
	var first: Button = next_button if next_button.visible else skip_button
	var last: Button = skip_button
	next_button.focus_neighbor_bottom = next_button.get_path_to(last)
	next_button.focus_neighbor_right = next_button.get_path_to(last)
	next_button.focus_next = next_button.get_path_to(last)
	last.focus_neighbor_top = last.get_path_to(first)
	last.focus_neighbor_left = last.get_path_to(first)
	last.focus_previous = last.get_path_to(first)
	if is_instance_valid(target) and target.focus_mode == Control.FOCUS_ALL:
		_focus_target = target
		_old_top = target.focus_neighbor_top
		_old_next = target.focus_next
		target.focus_neighbor_top = target.get_path_to(first)
		target.focus_next = target.get_path_to(first)
		first.focus_neighbor_top = first.get_path_to(target)
		first.focus_previous = first.get_path_to(target)
		last.focus_neighbor_bottom = last.get_path_to(target)
		last.focus_next = last.get_path_to(target)
	else:
		last.focus_neighbor_bottom = last.get_path_to(first)
		last.focus_next = last.get_path_to(first)


func _restore_focus_links() -> void:
	if is_instance_valid(_focus_target):
		_focus_target.focus_neighbor_top = _old_top
		_focus_target.focus_next = _old_next
	_focus_target = null


func _focus_guidance() -> void:
	if is_instance_valid(target) and target.focus_mode == Control.FOCUS_ALL \
		and (not target is BaseButton or not (target as BaseButton).disabled):
		target.grab_focus()
	else:
		(next_button if next_button.visible else skip_button).grab_focus()


func _exit_tree() -> void:
	_restore_focus_links()
	if UiWindow.compact_changed.is_connected(_on_compact):
		UiWindow.compact_changed.disconnect(_on_compact)
	if UiWindow.safe_margins_changed.is_connected(_on_safe):
		UiWindow.safe_margins_changed.disconnect(_on_safe)
