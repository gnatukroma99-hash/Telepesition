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
const CUP_SIZE_PX: float = 30.0
const CUP_FLIGHT_SEC: float = 0.44
const CUP_STAGGER_SEC: float = 0.055
const MAX_CUP_POOL: int = 16
const MAX_POP_POOL: int = 8
const POP_FLIGHT_SEC: float = 0.85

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

var _top_bar: TopBar = null
var _flight_layer: CanvasLayer = null
var _cup_pool: Array[TextureRect] = []
var _active_cups: Array[Dictionary] = []
var _pop_pool: Array[PanelContainer] = []
var _active_pops: Array[Dictionary] = []
var _pending_custard_val: int = -1
var _pending_custard_queued: bool = false
var _flight_reserved_amount: int = 0
var _active_batches: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_tooltip_overlay()
	var tree: SceneTree = get_tree()
	if tree != null:
		if not tree.node_added.is_connected(_on_node_added):
			tree.node_added.connect(_on_node_added)
		_scan_tree(tree.root)


func _exit_tree() -> void:
	cancel_custard_flights()
	var tree: SceneTree = get_tree()
	if tree != null and tree.node_added.is_connected(_on_node_added):
		tree.node_added.disconnect(_on_node_added)


func _process(delta: float) -> void:
	if not _active_cups.is_empty():
		_step_custard_cups(delta)
	if not _active_pops.is_empty():
		_step_reward_pops(delta)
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


func register_top_bar(bar: TopBar) -> void:
	_top_bar = bar


func unregister_top_bar(bar: TopBar) -> void:
	if _top_bar == bar:
		_top_bar = null


func notify_custard_changed(new_value: int) -> void:
	_pending_custard_val = new_value
	if not _pending_custard_queued:
		_pending_custard_queued = true
		call_deferred("_flush_pending_custard")


func reserve_custard_flight(amount: int) -> void:
	if amount > 0:
		_flight_reserved_amount += amount


func cancel_reserved_custard_flight() -> void:
	if _flight_reserved_amount <= 0:
		return
	_flight_reserved_amount = 0
	if _active_batches == 0 and is_instance_valid(_top_bar):
		_top_bar.set_custard(GameData.custard, false)


func cancel_custard_flights() -> void:
	_flight_reserved_amount = 0
	_active_batches = 0
	_pending_custard_val = -1
	for item: Dictionary in _active_cups:
		var cup: TextureRect = item["node"] as TextureRect
		if is_instance_valid(cup):
			cup.visible = false
	_active_cups.clear()
	for pop_item: Dictionary in _active_pops:
		var chip: PanelContainer = pop_item["node"] as PanelContainer
		if is_instance_valid(chip):
			chip.visible = false
	_active_pops.clear()


func is_custard_flight_active() -> bool:
	return _active_batches > 0 or _flight_reserved_amount > 0 or not _active_cups.is_empty()


func get_active_cup_count() -> int:
	return _active_cups.size()


## Contract 2.2: Fly custard cups along a curved arc to the top bar counter;
## when they land, the counter counts up over 0.5 s with an icon pulse.
func fly_custard(from_global: Vector2, amount: int) -> void:
	_flight_reserved_amount = maxi(0, _flight_reserved_amount - maxi(0, amount))
	if amount <= 0 or not is_inside_tree():
		if is_instance_valid(_top_bar):
			_top_bar.set_custard(GameData.custard, true)
		return
	_ensure_flight_layer()
	var to_global: Vector2 = _custard_target_pos()
	if is_instance_valid(_top_bar) and _active_batches == 0:
		if _top_bar.get_displayed_custard() >= GameData.custard:
			_top_bar.hold_custard_at(maxi(0, GameData.custard - amount))
	var count: int = clampi(3 + int(amount / 45), 4, 7)
	var batch: Dictionary = {"remaining": count, "counted": false}
	_active_batches += 1
	var vp: Viewport = get_viewport()
	var vp_sz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 820.0)
	var mid: Vector2 = (from_global + to_global) * 0.5
	var span: Vector2 = to_global - from_global
	var perp := Vector2(-span.y, span.x).normalized()
	if perp.y > 0.0:
		perp = -perp
	var arc_lift: float = clampf(span.length() * 0.24, 48.0, 125.0)
	for i in range(count):
		var cup: TextureRect = _acquire_cup()
		var spread := Vector2(randf_range(-22.0, 22.0), randf_range(-14.0, 14.0))
		var p0: Vector2 = from_global + spread
		var ctrl_off: Vector2 = perp * arc_lift + Vector2(randf_range(-28.0, 28.0), -12.0)
		var p1: Vector2 = mid + ctrl_off
		p1.x = clampf(p1.x, 32.0, maxf(32.0, vp_sz.x - 32.0))
		p1.y = clampf(p1.y, 34.0, maxf(34.0, vp_sz.y - 34.0))
		cup.position = p0 - Vector2(CUP_SIZE_PX * 0.5, CUP_SIZE_PX * 0.5)
		cup.scale = Vector2(0.4, 0.4)
		cup.rotation = randf_range(-0.35, 0.35)
		cup.modulate.a = 0.0
		cup.visible = true
		_active_cups.append({
			"node": cup,
			"p0": p0,
			"p1": p1,
			"p2": to_global,
			"delay": float(i) * CUP_STAGGER_SEC,
			"elapsed": 0.0,
			"dur": CUP_FLIGHT_SEC + randf_range(-0.03, 0.04),
			"spin": randf_range(-3.2, 3.2),
			"batch": batch,
		})


## Reward feedback for multi-currency grants: custard flies to TopBar, other currencies pop.
func fly_reward(from_global: Vector2, reward: Dictionary) -> void:
	var custard_amt: int = int(reward.get("custard", 0))
	if custard_amt > 0:
		fly_custard(from_global, custard_amt)
	else:
		cancel_reserved_custard_flight()
	var others: Dictionary = {}
	for id: String in AfkRules.CURRENCIES:
		if id == "custard":
			continue
		var v: int = int(reward.get(id, 0))
		if v > 0:
			others[id] = v
	if not others.is_empty():
		pop_reward(from_global, others, custard_amt <= 0)


## Floating "+N" icon badges for non-custard currencies (or any currency dict).
func pop_reward(from_global: Vector2, reward: Dictionary, play_sfx: bool = true) -> void:
	if not is_inside_tree() or reward.is_empty():
		return
	var entries: Array[Dictionary] = []
	for id: String in AfkRules.CURRENCIES:
		var v: int = int(reward.get(id, 0))
		if v > 0:
			entries.append({"id": id, "amount": v})
	if entries.is_empty():
		return
	_ensure_flight_layer()
	if play_sfx:
		Sfx.play("coins")
	var vp: Viewport = get_viewport()
	var vp_sz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 820.0)
	var th: Theme = UiWindow.get_theme_for_mode(GameData.night_mode)
	for i: int in range(entries.size()):
		var entry: Dictionary = entries[i]
		var id: String = str(entry["id"])
		var amt: int = int(entry["amount"])
		var chip: PanelContainer = _acquire_pop_chip()
		chip.theme = th
		var row: HBoxContainer = chip.get_child(0) as HBoxContainer
		var icon: TextureRect = row.get_child(0) as TextureRect
		var lbl: Label = row.get_child(1) as Label
		icon.texture = UiIcons.get_icon(str(AfkRules.ICONS[id]))
		lbl.text = "+" + CurrencyRow.format_amount(amt, Platform.is_phone())
		chip.reset_size()
		var sz: Vector2 = chip.get_combined_minimum_size()
		chip.size = sz
		chip.pivot_offset = sz * 0.5
		var spread_x: float = (float(i) - float(entries.size() - 1) * 0.5) * 96.0
		var start_pos := Vector2(
			clampf(from_global.x + spread_x - sz.x * 0.5, 16.0, maxf(16.0, vp_sz.x - sz.x - 16.0)),
			clampf(from_global.y - sz.y * 0.5 - 12.0, 40.0, maxf(40.0, vp_sz.y - sz.y - 24.0))
		)
		chip.position = start_pos
		chip.scale = Vector2(0.7, 0.7)
		chip.modulate.a = 0.0
		chip.visible = true
		_active_pops.append({
			"node": chip,
			"start": start_pos,
			"delay": float(i) * 0.06,
			"elapsed": 0.0,
			"dur": POP_FLIGHT_SEC,
		})
		if is_instance_valid(_top_bar):
			_top_bar.pulse_currency_icon(id)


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
		call_deferred("_register_by_id", node.get_instance_id())


func _register_by_id(id: int) -> void:
	var obj: Object = instance_from_id(id)
	if obj is Control and is_instance_valid(obj):
		register_control(obj as Control)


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
		if child == _tip_layer or child == _flight_layer:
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


func _flush_pending_custard() -> void:
	_pending_custard_queued = false
	if _active_batches > 0 or _flight_reserved_amount > 0:
		return
	if _pending_custard_val >= 0 and is_instance_valid(_top_bar):
		_top_bar.set_custard(_pending_custard_val, true)
	_pending_custard_val = -1


func _ensure_flight_layer() -> void:
	if is_instance_valid(_flight_layer):
		return
	_flight_layer = CanvasLayer.new()
	_flight_layer.name = "UiFxCustardLayer"
	_flight_layer.layer = 115
	add_child(_flight_layer)


func _custard_target_pos() -> Vector2:
	if is_instance_valid(_top_bar):
		return _top_bar.get_custard_target_global_pos()
	var vp: Viewport = get_viewport()
	if vp != null:
		return Vector2(vp.get_visible_rect().size.x - 160.0, 36.0)
	return Vector2(1100.0, 36.0)


func _acquire_cup() -> TextureRect:
	for cup: TextureRect in _cup_pool:
		if is_instance_valid(cup) and not cup.visible:
			return cup
	if _cup_pool.size() < MAX_CUP_POOL:
		var tr := TextureRect.new()
		tr.name = "CustardCup_%d" % _cup_pool.size()
		tr.texture = UiIcons.get_icon("custard")
		tr.custom_minimum_size = Vector2(CUP_SIZE_PX, CUP_SIZE_PX)
		tr.size = Vector2(CUP_SIZE_PX, CUP_SIZE_PX)
		tr.pivot_offset = Vector2(CUP_SIZE_PX * 0.5, CUP_SIZE_PX * 0.5)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.visible = false
		_flight_layer.add_child(tr)
		_cup_pool.append(tr)
		return tr
	return _cup_pool[0]


func _step_custard_cups(delta: float) -> void:
	var kept: Array[Dictionary] = []
	var live_target: Vector2 = _custard_target_pos()
	for item: Dictionary in _active_cups:
		var cup: TextureRect = item["node"] as TextureRect
		if not is_instance_valid(cup):
			_finish_cup_item(item)
			continue
		var delay: float = float(item["delay"])
		if delay > 0.0:
			item["delay"] = delay - delta
			kept.append(item)
			continue
		var el: float = float(item["elapsed"]) + delta
		var dur: float = maxf(0.05, float(item["dur"]))
		item["elapsed"] = el
		var raw_u: float = clampf(el / dur, 0.0, 1.0)
		var u: float = raw_u * raw_u * (3.0 - 2.0 * raw_u)
		var p0: Vector2 = item["p0"] as Vector2
		var p1: Vector2 = item["p1"] as Vector2
		var p2: Vector2 = live_target
		var inv: float = 1.0 - u
		var pos: Vector2 = inv * inv * p0 + 2.0 * inv * u * p1 + u * u * p2
		cup.position = pos - Vector2(CUP_SIZE_PX * 0.5, CUP_SIZE_PX * 0.5)
		var sc: float = (
			lerpf(0.45, 1.18, clampf(raw_u / 0.25, 0.0, 1.0))
			if raw_u < 0.25
			else lerpf(1.18, 0.80, (raw_u - 0.25) / 0.75)
		)
		cup.scale = Vector2.ONE * sc
		cup.rotation += float(item["spin"]) * delta
		cup.modulate.a = clampf(raw_u / 0.14, 0.0, 1.0)
		if raw_u >= 1.0:
			cup.visible = false
			_finish_cup_item(item)
		else:
			kept.append(item)
	_active_cups = kept


func _finish_cup_item(item: Dictionary) -> void:
	var batch: Dictionary = item["batch"] as Dictionary
	if not bool(batch["counted"]):
		batch["counted"] = true
		Sfx.play("coins")
		if is_instance_valid(_top_bar):
			_top_bar.set_custard(GameData.custard, true)
	elif is_instance_valid(_top_bar):
		_top_bar.pulse_custard_icon()
	var rem: int = int(batch["remaining"]) - 1
	batch["remaining"] = rem
	if rem <= 0:
		_active_batches = maxi(0, _active_batches - 1)
		if _active_batches == 0 and _flight_reserved_amount == 0:
			_pending_custard_val = -1
			if is_instance_valid(_top_bar) and _top_bar.get_displayed_custard() != GameData.custard:
				_top_bar.set_custard(GameData.custard, true)


func _acquire_pop_chip() -> PanelContainer:
	for chip: PanelContainer in _pop_pool:
		if is_instance_valid(chip) and not chip.visible:
			return chip
	if _pop_pool.size() < MAX_POP_POOL:
		var chip := PanelContainer.new()
		chip.name = "RewardPop_%d" % _pop_pool.size()
		chip.theme_type_variation = &"ChipPanel"
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.visible = false
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 5)
		chip.add_child(row)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(22.0, 22.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var lbl := Label.new()
		lbl.theme_type_variation = &"GoldLabel"
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)
		_flight_layer.add_child(chip)
		_pop_pool.append(chip)
		return chip
	return _pop_pool[0]


func _step_reward_pops(delta: float) -> void:
	var kept: Array[Dictionary] = []
	for item: Dictionary in _active_pops:
		var chip: PanelContainer = item["node"] as PanelContainer
		if not is_instance_valid(chip):
			continue
		var delay: float = float(item["delay"])
		if delay > 0.0:
			item["delay"] = delay - delta
			kept.append(item)
			continue
		var el: float = float(item["elapsed"]) + delta
		var dur: float = maxf(0.1, float(item["dur"]))
		item["elapsed"] = el
		var u: float = clampf(el / dur, 0.0, 1.0)
		var start_pos: Vector2 = item["start"] as Vector2
		var rise: float = 48.0 * (1.0 - pow(1.0 - u, 2.0))
		chip.position = Vector2(start_pos.x, start_pos.y - rise)
		var sc: float = (
			lerpf(0.7, 1.08, clampf(u / 0.18, 0.0, 1.0))
			if u < 0.18
			else lerpf(1.08, 1.0, clampf((u - 0.18) / 0.18, 0.0, 1.0))
		)
		chip.scale = Vector2.ONE * sc
		var alpha: float = (
			clampf(u / 0.15, 0.0, 1.0)
			if u < 0.65
			else clampf((1.0 - u) / 0.35, 0.0, 1.0)
		)
		chip.modulate.a = alpha
		if u >= 1.0:
			chip.visible = false
		else:
			kept.append(item)
	_active_pops = kept
