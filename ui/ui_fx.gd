extends Node
## Global UI micro-interactions autoload (UiFx):
## - Center pivot (kept on resize) + hover (1.03) & press (0.96) scale + pointer cursor
##   on every BaseButton and any Control in group "ui_hover".
## - Real touchscreen taps never leave sticky hover; PC mouse is NOT treated as touch
##   even with emulate_touch_from_mouse=true.
## - Long-press (0.4 s) on touch shows the Control's tooltip_text in a themed popup.

const HOOK_META: StringName = &"_uifx_hooked"
const TWEEN_META: StringName = &"_uifx_tween"
const HOVER_META: StringName = &"_uifx_hovered"
const PRESS_META: StringName = &"_uifx_pressed"
const LONG_PRESS_MOVE_PX: float = 18.0

var _last_input_touch: bool = false
var _touch_active: bool = false
var _touch_index: int = -1
var _touch_pos: Vector2 = Vector2.ZERO
var _touch_target: Control = null
var _touch_elapsed: float = 0.0
var _touch_tooltip_shown: bool = false

var _tip_layer: CanvasLayer = null
var _tip_panel: PanelContainer = null
var _tip_label: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_tooltip_overlay()
	var tree: SceneTree = get_tree()
	if tree != null:
		if not tree.node_added.is_connected(_on_node_added):
			tree.node_added.connect(_on_node_added)
		_scan_tree(tree.root)


func _exit_tree() -> void:
	var tree: SceneTree = get_tree()
	if tree != null and tree.node_added.is_connected(_on_node_added):
		tree.node_added.disconnect(_on_node_added)


func _process(delta: float) -> void:
	if not _touch_active or _touch_tooltip_shown:
		return
	if not is_instance_valid(_touch_target) or not _touch_target.is_visible_in_tree():
		_cancel_long_press()
		return
	_touch_elapsed += delta
	if _touch_elapsed >= UiTokens.LONG_PRESS_SEC:
		_touch_tooltip_shown = true
		show_tooltip(_touch_target)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.device != InputEvent.DEVICE_ID_EMULATION:
			_last_input_touch = true
			_handle_real_touch(st)
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		if sd.device != InputEvent.DEVICE_ID_EMULATION and _touch_active and sd.index == _touch_index:
			if sd.position.distance_to(_touch_pos) > LONG_PRESS_MOVE_PX:
				_cancel_long_press()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.device != InputEvent.DEVICE_ID_EMULATION:
			_last_input_touch = false
			if mb.pressed and is_tooltip_visible():
				hide_tooltip()
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if mm.device != InputEvent.DEVICE_ID_EMULATION:
			_last_input_touch = false


func is_tooltip_visible() -> bool:
	return is_instance_valid(_tip_panel) and _tip_panel.visible


func show_tooltip(ctrl: Control) -> void:
	if not is_instance_valid(ctrl):
		return
	var txt: String = ctrl.tooltip_text.strip_edges()
	if txt.is_empty():
		return
	_ensure_tooltip_overlay()
	_tip_panel.theme = UiWindow.get_theme_for_mode(GameData.night_mode)
	_tip_label.text = txt
	var vp: Viewport = get_viewport()
	var vp_w: float = vp.get_visible_rect().size.x if vp != null else 1280.0
	var sm: Vector4i = UiWindow.safe_margins
	var avail_w: float = vp_w - float(sm.x + sm.z)
	var max_w: float = minf(360.0, maxf(180.0, avail_w - 32.0))
	var max_text_w: float = maxf(120.0, max_w - 32.0)
	var fnt: Font = _tip_label.get_theme_font("font")
	var fsz: int = _tip_label.get_theme_font_size("font_size")
	var measured_w: float = 0.0
	if fnt != null:
		measured_w = fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	if measured_w > max_text_w or txt.find("\n") != -1:
		_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_tip_label.custom_minimum_size = Vector2(max_text_w, 0.0)
	else:
		_tip_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_tip_label.custom_minimum_size = Vector2.ZERO
	_tip_label.size = Vector2.ZERO
	_tip_panel.size = Vector2.ZERO
	_tip_panel.visible = true
	call_deferred("_position_tooltip", ctrl)


func hide_tooltip() -> bool:
	if not is_instance_valid(_tip_panel) or not _tip_panel.visible:
		return false
	_tip_panel.visible = false
	return true


func register_control(ctrl: Control) -> void:
	if not is_instance_valid(ctrl) or ctrl.has_meta(HOOK_META):
		return
	if not _should_hook(ctrl):
		return
	ctrl.set_meta(HOOK_META, true)
	ctrl.set_meta(HOVER_META, false)
	ctrl.set_meta(PRESS_META, false)
	ctrl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_sync_pivot(ctrl)
	ctrl.resized.connect(_on_ctrl_resized.bind(ctrl))
	ctrl.mouse_entered.connect(_on_ctrl_mouse_entered.bind(ctrl))
	ctrl.mouse_exited.connect(_on_ctrl_mouse_exited.bind(ctrl))
	if ctrl is BaseButton:
		var btn: BaseButton = ctrl
		btn.button_down.connect(_on_ctrl_down.bind(ctrl))
		btn.button_up.connect(_on_ctrl_up.bind(ctrl))
	else:
		ctrl.gui_input.connect(_on_hover_ctrl_gui_input.bind(ctrl))


func _should_hook(node: Node) -> bool:
	if not (node is Control):
		return false
	if node is BaseButton:
		return true
	return node.is_in_group("ui_hover")


func _scan_tree(root: Node) -> void:
	if root == null:
		return
	if _should_hook(root):
		register_control(root as Control)
	for child in root.get_children():
		_scan_tree(child)


func _on_node_added(node: Node) -> void:
	if _should_hook(node):
		call_deferred("register_control", node as Control)


func _sync_pivot(ctrl: Control) -> void:
	if is_instance_valid(ctrl) and ctrl.size.x > 0.0 and ctrl.size.y > 0.0:
		ctrl.pivot_offset = ctrl.size * 0.5


func _on_ctrl_resized(ctrl: Control) -> void:
	_sync_pivot(ctrl)


func _is_disabled(ctrl: Control) -> bool:
	return ctrl is BaseButton and (ctrl as BaseButton).disabled


func _on_ctrl_mouse_entered(ctrl: Control) -> void:
	if not is_instance_valid(ctrl):
		return
	if _last_input_touch:
		ctrl.set_meta(HOVER_META, false)
		return
	ctrl.set_meta(HOVER_META, true)
	if _is_disabled(ctrl) or bool(ctrl.get_meta(PRESS_META, false)):
		return
	_tween_scale(ctrl, Vector2.ONE * UiTokens.HOVER_SCALE, UiTokens.T_HOVER)


func _on_ctrl_mouse_exited(ctrl: Control) -> void:
	if not is_instance_valid(ctrl):
		return
	ctrl.set_meta(HOVER_META, false)
	if bool(ctrl.get_meta(PRESS_META, false)):
		return
	_tween_scale(ctrl, Vector2.ONE, UiTokens.T_HOVER)


func _on_ctrl_down(ctrl: Control) -> void:
	if not is_instance_valid(ctrl) or _is_disabled(ctrl):
		return
	ctrl.set_meta(PRESS_META, true)
	_tween_scale(ctrl, Vector2.ONE * UiTokens.PRESS_SCALE, UiTokens.T_PRESS)


func _on_ctrl_up(ctrl: Control) -> void:
	if not is_instance_valid(ctrl):
		return
	ctrl.set_meta(PRESS_META, false)
	if _last_input_touch:
		ctrl.set_meta(HOVER_META, false)
		_tween_scale(ctrl, Vector2.ONE, UiTokens.T_PRESS)
		return
	var target: Vector2 = (
		Vector2.ONE * UiTokens.HOVER_SCALE
		if bool(ctrl.get_meta(HOVER_META, false)) and not _is_disabled(ctrl)
		else Vector2.ONE
	)
	_tween_scale(ctrl, target, UiTokens.T_PRESS)


func _on_hover_ctrl_gui_input(event: InputEvent, ctrl: Control) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_on_ctrl_down(ctrl)
			else:
				_on_ctrl_up(ctrl)


func _tween_scale(ctrl: Control, target: Vector2, duration: float) -> void:
	if not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	_sync_pivot(ctrl)
	if ctrl.has_meta(TWEEN_META):
		var old_tw: Variant = ctrl.get_meta(TWEEN_META)
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	var tw: Tween = ctrl.create_tween()
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", target, duration)
	ctrl.set_meta(TWEEN_META, tw)


func _handle_real_touch(st: InputEventScreenTouch) -> void:
	if st.pressed:
		if is_tooltip_visible():
			hide_tooltip()
		_touch_active = true
		_touch_index = st.index
		_touch_pos = st.position
		_touch_elapsed = 0.0
		_touch_tooltip_shown = false
		_touch_target = _find_tooltip_control_at(st.position)
	elif st.index == _touch_index:
		_cancel_long_press()


func _cancel_long_press() -> void:
	_touch_active = false
	_touch_index = -1
	_touch_target = null
	_touch_elapsed = 0.0
	_touch_tooltip_shown = false


func _find_tooltip_control_at(pos: Vector2) -> Control:
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return null
	return _pick_tooltip_recursive(tree.root, pos)


func _pick_tooltip_recursive(node: Node, pos: Vector2) -> Control:
	var best: Control = null
	var children: Array[Node] = node.get_children()
	for i in range(children.size() - 1, -1, -1):
		var child: Node = children[i]
		if child == _tip_layer:
			continue
		if child is CanvasItem and not (child as CanvasItem).visible:
			continue
		var sub: Control = _pick_tooltip_recursive(child, pos)
		if sub != null:
			return sub
		if child is Control:
			var c: Control = child
			if c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
				if not c.tooltip_text.strip_edges().is_empty():
					best = c
					break
	return best


func _ensure_tooltip_overlay() -> void:
	if is_instance_valid(_tip_layer):
		return
	_tip_layer = CanvasLayer.new()
	_tip_layer.name = "UiFxTooltipLayer"
	_tip_layer.layer = 120
	add_child(_tip_layer)

	_tip_panel = PanelContainer.new()
	_tip_panel.name = "TouchTooltip"
	_tip_panel.theme_type_variation = &"TooltipPanel"
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_panel.visible = false
	_tip_layer.add_child(_tip_panel)

	_tip_label = Label.new()
	_tip_label.name = "Label"
	_tip_label.theme_type_variation = &"TooltipLabel"
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tip_label.custom_minimum_size = Vector2.ZERO
	_tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_panel.add_child(_tip_label)


func _position_tooltip(ctrl: Control) -> void:
	if not is_instance_valid(_tip_panel) or not _tip_panel.visible or not is_instance_valid(ctrl):
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_sz: Vector2 = vp.get_visible_rect().size
	var sm: Vector4i = UiWindow.safe_margins
	var avail_w: float = vp_sz.x - float(sm.x + sm.z)
	var max_w: float = minf(360.0, maxf(180.0, avail_w - 32.0))
	_tip_panel.reset_size()
	var tip_sz: Vector2 = _tip_panel.get_combined_minimum_size()
	tip_sz.x = minf(tip_sz.x, max_w)
	_tip_panel.size = tip_sz

	var min_x: float = float(sm.x) + 12.0
	var max_x: float = maxf(min_x, vp_sz.x - float(sm.z) - tip_sz.x - 12.0)
	var min_y: float = float(sm.y) + 12.0
	var max_y: float = maxf(min_y, vp_sz.y - float(sm.w) - tip_sz.y - 12.0)
	var rect: Rect2 = ctrl.get_global_rect()
	var x: float = clampf(rect.position.x + (rect.size.x - tip_sz.x) * 0.5, min_x, max_x)
	var y: float = rect.position.y - tip_sz.y - 10.0
	if y < min_y:
		y = rect.position.y + rect.size.y + 10.0
	y = clampf(y, min_y, max_y)
	_tip_panel.position = Vector2(x, y)
