class_name GamepadNav
extends Node
## Owns input mode, focus scope and controller bindings for the main shell.

const AXIS_PRESS: float = 0.55
const AXIS_RELEASE: float = 0.35
const BUTTON_ACTIONS: Dictionary = {
	&"ui_accept": JOY_BUTTON_A, &"ui_back": JOY_BUTTON_B,
	&"tab_prev": JOY_BUTTON_LEFT_SHOULDER, &"tab_next": JOY_BUTTON_RIGHT_SHOULDER,
	&"battle_ult": JOY_BUTTON_Y, &"battle_fast": JOY_BUTTON_X,
	&"settings_toggle": JOY_BUTTON_START,
}

var active: bool = false
var _shell: Control
var _layers: Array[Node] = []
var _scrolls: Array[ScrollContainer] = []
var _modal: Node
var _scope: Node
var _screen: Control
var _fallback: Button
var _battle: BattleArena
var _reveal_hint: Label
var _reveal_skip: Button
var _turn_grid: Control
var _axes: Dictionary = {}
var _mouse_down: bool = false
var _fingers: Dictionary = {}
var _pressed_focus: BaseButton
var _pressed_variation: StringName
var _pressed_alias: StringName
var _quiet_outline := StyleBoxEmpty.new()


static func register_actions() -> void:
	for key in BUTTON_ACTIONS:
		var action: StringName = key
		var button := InputEventJoypadButton.new()
		button.button_index = BUTTON_ACTIONS[action]
		_add_binding(action, button)
	for i in range(2):
		var motion := InputEventJoypadMotion.new()
		motion.axis = JOY_AXIS_TRIGGER_LEFT if i == 0 else JOY_AXIS_TRIGGER_RIGHT
		motion.axis_value = 1.0
		_add_binding(&"browse_prev" if i == 0 else &"browse_next", motion)


static func _add_binding(action: StringName, event: InputEvent) -> void:
	event.device = -1
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


func attach(shell: Control) -> void:
	_shell = shell
	add_to_group(&"gamepad_nav")
	register_actions()
	get_tree().node_added.connect(_watch)
	get_tree().node_removed.connect(_unwatch)
	shell.get_viewport().gui_focus_changed.connect(_focus_changed)
	_watch_branch(shell)


func _exit_tree() -> void:
	Settings.last_joypad_device = -1


func set_screen(screen: Control, fallback: Button) -> void:
	_screen = screen
	_fallback = fallback
	_scope = null


func focus_turn(grid: Control) -> void:
	_turn_grid = grid
	if active:
		_sync_focus.call_deferred()


func modal() -> Node:
	_refresh_layers()
	return _modal


func _input(event: InputEvent) -> void:
	var fresh_axis: bool = _observe_input(event)
	_refresh_layers()
	var root: Viewport = get_viewport()
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		if motion.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and not fresh_axis:
			root.set_input_as_handled()
			return
	if active:
		_sync_focus()
	_shell.call("_input", event)
	# During the reveal animation there is no button yet; A uses the existing skip path.
	if _modal is RevealOverlay and event is InputEventJoypadButton:
		var reveal: RevealOverlay = _modal as RevealOverlay
		var button: InputEventJoypadButton = event
		if (button.pressed and button.button_index == JOY_BUTTON_A
			and reveal.get_phase() != RevealOverlay.Phase.FINAL and not reveal.is_app_paused()):
			reveal.skip_to_result()
			root.set_input_as_handled()
	elif _modal is SummonResults and event is InputEventJoypadButton:
		var results: SummonResults = _modal as SummonResults
		var button: InputEventJoypadButton = event
		if button.pressed and button.button_index == JOY_BUTTON_A and results.is_bulk_flipping():
			results.reveal_all()
			root.set_input_as_handled()


func _unhandled_input(_event: InputEvent) -> void:
	if _modal != null:
		get_viewport().set_input_as_handled()


func _observe_input(event: InputEvent) -> bool:
	var fresh_axis: bool = false
	var joy_motion: bool = false
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		var axis_key := Vector2i(motion.device, motion.axis)
		var strength: float = absf(motion.axis_value)
		joy_motion = strength >= AXIS_PRESS
		if strength < AXIS_RELEASE:
			_axes.erase(axis_key)
		elif strength >= AXIS_PRESS and not _axes.has(axis_key):
			_axes[axis_key] = true
			fresh_axis = true
	if joy_motion or (event is InputEventJoypadButton and event.is_pressed()):
		Settings.last_joypad_device = event.device
		_set_active(true)
	elif event is InputEventKey and event.is_pressed():
		Settings.last_joypad_device = -1
		var key: InputEventKey = event
		if key.keycode in [KEY_TAB, KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN]:
			_set_active(true)
	elif event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		_observe_pointer(event)
	return fresh_axis


func _set_active(on: bool) -> void:
	if active == on:
		return
	active = on
	if active:
		_restore_pressed_style()
	for scroll in _scrolls:
		scroll.follow_focus = on


func _observe_pointer(event: InputEvent) -> void:
	_set_active(false)
	Settings.last_joypad_device = -1
	_turn_grid = null
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			_mouse_down = mouse.pressed
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed:
			_fingers[touch.index] = true
		else:
			_fingers.erase(touch.index)
	var owner: Control = _focus_owner()
	if _pointer_is_held():
		_clear_pointer_focus(owner)
	else:
		_clear_pointer_focus.call_deferred(owner)


func _pointer_is_held() -> bool:
	return _mouse_down or not _fingers.is_empty()


func _process(_delta: float) -> void:
	_refresh_layers()
	if active:
		_sync_focus()


func _watch_branch(node: Node) -> void:
	_watch(node)
	for child in node.get_children():
		_watch_branch(child)


func _watch(node: Node) -> void:
	if not _shell.is_ancestor_of(node):
		return
	if node is ScrollContainer:
		var scroll: ScrollContainer = node
		_scrolls.append(scroll)
		scroll.follow_focus = active
	elif node is BattleArena:
		_battle = node
	elif node is SplashScreen:
		_layers.append(node)
	elif node is Window and not (node as Window).unfocusable:
		var window: Window = node
		_layers.append(window)
		window.gui_focus_changed.connect(_focus_changed)
		window.window_input.connect(_window_input.bind(window))
	elif node is PanelContainer:
		var panel: PanelContainer = node
		if panel.theme_type_variation == &"OverlayPanel" or panel is BattleResult:
			_layers.append(panel)
		if panel is RevealOverlay:
			_add_reveal_skip(panel as RevealOverlay)


func _unwatch(node: Node) -> void:
	if node is ScrollContainer:
		_scrolls.erase(node)
	if node == _battle:
		_battle = null
	if node is Window and _layers.has(node):
		var window: Window = node
		window.gui_focus_changed.disconnect(_focus_changed)
		window.window_input.disconnect(_window_input.bind(window))
	_layers.erase(node)


func _window_input(event: InputEvent, window: Window) -> void:
	_observe_input(event)
	if event.is_action_pressed(&"ui_back"):
		_shell.call("back_pressed")
		window.set_input_as_handled()
	elif active:
		_sync_focus()


func _refresh_layers() -> void:
	var top: Node
	var result: Node
	var order: int = -2147483648
	for layer in _layers:
		if layer is Window:
			if (layer as Window).visible:
				top = layer
				order = 2147483647
			continue
		var panel: Control = layer as Control
		if not panel.is_visible_in_tree():
			continue
		if panel is BattleResult:
			result = panel
			continue
		var canvas: CanvasLayer = panel.get_canvas_layer_node()
		var priority: int = canvas.layer if canvas != null else 0
		if priority > order or (priority == order and panel.is_greater_than(top)):
			top = panel
			order = priority
	_modal = top
	_sync_reveal_skip()
	var scope: Node = top if top != null else (result if result != null else _screen)
	if scope != _scope:
		_scope = scope
		if active:
			_assign_focus()
		else:
			_clear_pointer_focus(_focus_owner())
	if is_instance_valid(_battle):
		var enabled: bool = _modal == null
		if _battle.is_processing_input() != enabled:
			_battle.set_process_input(enabled)


func _add_reveal_skip(reveal: RevealOverlay) -> void:
	# Mount to the existing hint so the button follows the reveal's safe-area layout.
	_reveal_hint = reveal.find_child("SkipHint", true, false) as Label
	if _reveal_hint == null:
		return
	_reveal_skip = Button.new()
	_reveal_skip.name = "ControllerRevealSkip"
	_reveal_skip.text = "Пропустить"
	_reveal_skip.theme_type_variation = &"PrimaryButton"
	_reveal_skip.visible = false
	_reveal_hint.add_child(_reveal_skip)
	_reveal_skip.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_reveal_skip.offset_left = -96.0
	_reveal_skip.offset_right = 96.0
	_reveal_skip.offset_top = -28.0
	_reveal_skip.offset_bottom = 28.0
	_reveal_skip.pressed.connect(reveal.skip_to_result)


func _sync_reveal_skip() -> void:
	if not is_instance_valid(_reveal_skip):
		return
	var show: bool = active and _modal is RevealOverlay and _reveal_hint.is_visible_in_tree()
	if _reveal_skip.visible != show:
		_reveal_hint.self_modulate.a = 0.0 if show else 1.0
		_reveal_skip.visible = show


func _focus_viewport() -> Viewport:
	return _scope as Window if _scope is Window else get_viewport()


func _focus_owner() -> Control:
	return _focus_viewport().gui_get_focus_owner()


func _focus_changed(control: Control) -> void:
	if control is LineEdit:
		control.theme_type_variation = &"" if active else &"PointerLineEdit"
	if not active:
		if _pointer_is_held():
			_clear_pointer_focus(control)
		else:
			_clear_pointer_focus.call_deferred(control)
	elif is_instance_valid(_modal) and not _modal.is_ancestor_of(control):
		_sync_focus.call_deferred()


func _clear_pointer_focus(control: Control) -> void:
	if active:
		return
	if not _pointer_is_held():
		_restore_pressed_style()
	if not is_instance_valid(control):
		return
	# Keep caret / soft keyboard focus without the controller outline.
	if control is LineEdit:
		control.theme_type_variation = &"PointerLineEdit"
	elif control is BaseButton and _pointer_is_held():
		_hide_pressed_outline(control as BaseButton)
	elif not control is TextEdit:
		control.release_focus()


func _hide_pressed_outline(button: BaseButton) -> void:
	if button == _pressed_focus:
		return
	_restore_pressed_style()
	var th: Theme = UiWindow.get_theme_for_mode(GameData.night_mode)
	if th == null:
		return
	# BaseButton cancels a press on focus exit. Suppress its outline until pointer-up.
	var original: StringName = button.theme_type_variation
	var base: StringName = original if not original.is_empty() else button.get_class()
	var alias := StringName("Pointer_" + base)
	for night in [true, false]:
		var palette: Theme = UiWindow.get_theme_for_mode(night)
		if palette != null and not palette.has_stylebox(&"focus", alias):
			palette.set_type_variation(alias, base)
			palette.set_stylebox(&"focus", alias, _quiet_outline)
	_pressed_focus = button
	_pressed_variation = original
	_pressed_alias = alias
	button.theme_type_variation = alias


func _restore_pressed_style() -> void:
	if is_instance_valid(_pressed_focus) and _pressed_focus.theme_type_variation == _pressed_alias:
		_pressed_focus.theme_type_variation = _pressed_variation
	_pressed_focus = null


func _sync_focus() -> void:
	if not active or not is_instance_valid(_scope):
		return
	var owner: Control = _focus_owner()
	if owner is LineEdit:
		owner.theme_type_variation = &""
	if is_instance_valid(_turn_grid) and _modal == null and _scope.is_ancestor_of(_turn_grid):
		var next: Control = _first_control(_turn_grid, false)
		_turn_grid = null
		if next != null:
			next.grab_focus()
			return
	if not _usable(owner) or (_modal != null and not _scope.is_ancestor_of(owner)):
		_assign_focus()


func _assign_focus() -> void:
	if not is_instance_valid(_scope):
		return
	var target: Control
	if _scope is ConfirmationDialog:
		target = (_scope as ConfirmationDialog).get_cancel_button()
	if target == null:
		target = _first_control(_scope, true)
	if target == null and _modal == null:
		target = _fallback
	if is_instance_valid(target):
		target.grab_focus()
	elif _focus_owner() != null:
		_focus_owner().release_focus()


static func _usable(control: Control) -> bool:
	if not is_instance_valid(control) or not control.is_visible_in_tree():
		return false
	if control.focus_mode != Control.FOCUS_ALL or control.is_queued_for_deletion():
		return false
	return not control is BaseButton or not (control as BaseButton).disabled


static func _first_control(root: Node, prefer_primary: bool) -> Control:
	var first: Control
	for child in root.get_children():
		if child is CanvasLayer or child is Window or child.is_queued_for_deletion():
			continue
		if child is Control and not (child as Control).is_visible_in_tree():
			continue
		var candidate: Control = child as Control
		if not (candidate is BaseButton or candidate is LineEdit) or not _usable(candidate):
			candidate = _first_control(child, prefer_primary)
		if candidate != null:
			if not prefer_primary or candidate.theme_type_variation == &"PrimaryButton":
				return candidate
			if first == null:
				first = candidate
	return first
