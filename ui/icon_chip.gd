class_name IconChip
extends PanelContainer
## Compact icon + optional text pill styled via theme_type_variation.

const DEFAULT_ICON_SIZE: int = 24
const MIN_CHIP_HEIGHT: int = 32
const TOUCH_DRAG_SLOP_PX: float = 18.0

var _icon_size: int = DEFAULT_ICON_SIZE
var _clickable: bool = false
var _touch_active: bool = false
var _touch_index: int = -1
var _touch_pos: Vector2 = Vector2.ZERO
var _touch_canceled: bool = false


func _ready() -> void:
	_ensure_nodes()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SCROLL_BEGIN:
		_touch_canceled = true


func _gui_input(event: InputEvent) -> void:
	if not _clickable or tooltip_text.strip_edges().is_empty():
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if (
			mb.device != InputEvent.DEVICE_ID_EMULATION
			and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
		):
			UiFx.show_tooltip(self)
			accept_event()
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.device != InputEvent.DEVICE_ID_EMULATION:
			if st.pressed:
				_touch_active = true
				_touch_index = st.index
				_touch_pos = st.position
				_touch_canceled = false
			elif _touch_active and st.index == _touch_index:
				_touch_active = false
				if not _touch_canceled and st.position.distance_to(_touch_pos) <= TOUCH_DRAG_SLOP_PX:
					UiFx.show_tooltip(self)
					accept_event()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		if _touch_active and sd.index == _touch_index:
			if sd.position.distance_to(_touch_pos) > TOUCH_DRAG_SLOP_PX:
				_touch_canceled = true


func set_clickable(on: bool) -> void:
	_clickable = on
	mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW
	)


func is_clickable() -> bool:
	return _clickable


func setup(
	icon: Texture2D,
	text: String,
	tooltip: String = "",
	variation: StringName = &"ChipPanel",
) -> void:
	_ensure_nodes()
	theme_type_variation = variation if variation != &"" else &"ChipPanel"
	tooltip_text = tooltip
	var icon_rect: TextureRect = _icon_rect()
	icon_rect.texture = icon
	icon_rect.visible = icon != null
	icon_rect.custom_minimum_size = Vector2(_icon_size, _icon_size)
	var lbl: Label = _text_label()
	lbl.text = text
	lbl.visible = not text.is_empty()


func set_icon_size(px: int) -> void:
	_icon_size = maxi(px, 12)
	_ensure_nodes()
	_icon_rect().custom_minimum_size = Vector2(_icon_size, _icon_size)


func _ensure_nodes() -> void:
	if custom_minimum_size.y < float(MIN_CHIP_HEIGHT):
		custom_minimum_size = Vector2(
			maxf(custom_minimum_size.x, float(MIN_CHIP_HEIGHT)),
			float(MIN_CHIP_HEIGHT),
		)
	var hbox: HBoxContainer = get_node_or_null("HBox") as HBoxContainer
	if hbox == null:
		hbox = HBoxContainer.new()
		hbox.name = "HBox"
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hbox)
	if hbox.get_node_or_null("Icon") == null:
		var icon_rect := TextureRect.new()
		icon_rect.name = "Icon"
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.custom_minimum_size = Vector2(_icon_size, _icon_size)
		icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(icon_rect)
	if hbox.get_node_or_null("Text") == null:
		var lbl := Label.new()
		lbl.name = "Text"
		lbl.theme_type_variation = &"ChipLabel"
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(lbl)


func _icon_rect() -> TextureRect:
	return get_node("HBox/Icon") as TextureRect


func _text_label() -> Label:
	return get_node("HBox/Text") as Label
