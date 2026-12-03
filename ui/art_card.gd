class_name ArtCard
extends Control
## The printed legend face. The shader shares one draw for the illustration and foil rim.

const FOIL_SHADER: Shader = preload("res://shaders/holo_foil.gdshader")
const FADE_IN: float = 0.10
const FADE_OUT: float = 0.20

static var _fallback_template: ShaderMaterial
static var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
static var _frame_styles: Dictionary = {}
static var _textures: Dictionary = {}

var _sheet: TextureRect
var _banner: Label
var _marks: Array[Panel] = []
var _mark_icons: Array[TextureRect] = []
var _lock: Panel
var _crown: Panel
var _template: ShaderMaterial
var _foil: ShaderMaterial
var _frame: StyleBoxFlat
var _phase: float = _rng.randf()
var _ink: Color = Color.WHITE
var _rarity: int = 5
var _locked: bool = false
var _compact: bool = false
var _interactive: bool = true
var _crop_y: float = 0.42
var _touch_id: int = -1
var _hover_target: float = 0.0
var _hover: float = 0.0


static func new_holo_template() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FOIL_SHADER
	return mat


static func load_art(path: String) -> Texture2D:
	if _textures.has(path):
		return _textures[path] as Texture2D
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_textures[path] = tex
	return tex


## Upgrade a full-rect art slot without changing the host scene's layout or sibling order.
static func replace_slot(slot: TextureRect) -> ArtCard:
	var host: Node = slot.get_parent()
	var index: int = slot.get_index()
	var card := ArtCard.new()
	card.name = &"ArtCard"
	card.hide()
	host.remove_child(slot)
	slot.queue_free()
	host.add_child(card)
	host.move_child(card, index)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return card


func _init() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	_sheet = _make_icon(&"Foil", null)
	_sheet.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	_banner = Label.new()
	_banner.name = &"NameBanner"
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.max_lines_visible = 2
	_banner.clip_text = true
	_banner.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_banner)

	for i: int in range(2):
		var plate: Panel = _make_plate(StringName("Element%d" % (i + 1)), null)
		_marks.append(plate)
		_mark_icons.append(plate.get_child(0) as TextureRect)
	_crown = _make_plate(&"CrownSeal", UiIcons.get_icon("crown"))
	_lock = _make_plate(&"LockSeal", UiIcons.get_icon("lock"))
	_lock.hide()
	set_process(false)


func _ready() -> void:
	# The ink stays light on the printed dark banner in both album themes.
	theme = UiWindow.get_theme_for_mode(true)
	resized.connect(_layout_face)
	visibility_changed.connect(_on_visibility_changed)
	mouse_exited.connect(_on_mouse_exited)
	set_process(false)
	_layout_face()


func bind(
	data: Dictionary, tex: Texture2D, locked: bool = false, template: ShaderMaterial = null
) -> void:
	_set_template(template)
	_locked = locked
	if locked:
		_clear_pointer()
	_rarity = 5 if bool(data.get("supreme", false)) else clampi(int(data.get("rar", 1)), 1, 5)
	_ink = UiTokens.rarity_color(_rarity)
	_frame = _get_frame_style(_rarity, _ink, _locked)
	_sheet.texture = tex
	_banner.text = GameData.display_name(data)
	var e1: int = int(data.get("e1", -1))
	var e2: int = int(data.get("e2", e1))
	_bind_element(0, e1)
	_bind_element(1, e2 if e2 != e1 else -1)
	_crown.visible = _rarity == 5 and not _locked
	_lock.visible = _locked
	_foil.set_shader_parameter(&"rarity_ink", _ink)
	_foil.set_shader_parameter(&"locked", _locked)
	_update_name_style()
	_layout_face()
	queue_redraw()


func set_compact(on: bool) -> void:
	if on == _compact:
		return
	_compact = on
	_update_name_style()
	_layout_face()


func set_crop_focus(y: float) -> void:
	_crop_y = clampf(y, 0.0, 1.0)
	_update_crop()


func set_interactive(on: bool) -> void:
	_interactive = on
	mouse_filter = MOUSE_FILTER_PASS if on else MOUSE_FILTER_IGNORE
	if not on:
		_clear_pointer()


## Non-interactive battle cards advance with their cut-in's clock, including app pause.
func set_sweep_time(seconds: float) -> void:
	if _foil != null:
		_foil.set_shader_parameter(&"sweep_time", seconds)


## The alternate baked portrait uses the same phase without printing card chrome over it.
func make_portrait_foil() -> ShaderMaterial:
	var mat: ShaderMaterial = _template.duplicate() as ShaderMaterial
	mat.set_shader_parameter(&"phase", _phase)
	mat.set_shader_parameter(&"framed", false)
	return mat


func _draw() -> void:
	if _frame != null:
		draw_style_box(_frame, Rect2(Vector2.ZERO, size))


func _gui_input(event: InputEvent) -> void:
	if not _interactive or _locked or _foil == null:
		return
	# Both touch and mouse emulation are enabled by the project/defaults. Use the real source.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed and _touch_id == -1:
			_touch_id = touch.index
			_aim(touch.position)
		elif touch.index == _touch_id:
			_touch_id = -1
			_set_hover(0.0)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if drag.index == _touch_id:
			_aim(drag.position)
	elif event is InputEventMouseMotion and _touch_id == -1:
		var motion: InputEventMouseMotion = event
		_aim(motion.position)
	# Never accept the event: the button, swipe host or ScrollContainer still needs it.


func _process(delta: float) -> void:
	var duration: float = FADE_IN if _hover_target > _hover else FADE_OUT
	_hover = move_toward(_hover, _hover_target, delta / duration)
	_foil.set_shader_parameter(&"hover", _hover)
	if _hover == _hover_target:
		set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_clear_pointer()


func _aim(point: Vector2) -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	_foil.set_shader_parameter(&"pointer_uv", (point / size).clamp(Vector2.ZERO, Vector2.ONE))
	_set_hover(1.0)


func _set_hover(value: float) -> void:
	_hover_target = value
	set_process(_hover != _hover_target)


func _on_mouse_exited() -> void:
	if _touch_id == -1:
		_set_hover(0.0)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_clear_pointer()


func _clear_pointer() -> void:
	_touch_id = -1
	_hover = 0.0
	_hover_target = 0.0
	if _foil != null:
		_foil.set_shader_parameter(&"hover", 0.0)
	set_process(false)


func _set_template(template: ShaderMaterial) -> void:
	if template == null:
		if _fallback_template == null:
			_fallback_template = new_holo_template()
		template = _fallback_template
	if _template == template:
		return
	_template = template
	_foil = template.duplicate() as ShaderMaterial
	_foil.set_shader_parameter(&"phase", _phase)
	_foil.set_shader_parameter(&"hover", _hover)
	_sheet.material = _foil


func _update_name_style() -> void:
	_banner.theme_type_variation = (
		&"OutlinedLabel" if _compact or _locked or size.x < 242.0
		else StringName("NameLabelR%d" % _rarity)
	)


func _layout_face() -> void:
	_update_name_style()
	var medal: float = 27.0 if _compact else 34.0
	var margin: float = 13.0
	for i: int in range(_marks.size()):
		_place(_marks[i], Vector2(margin + i * (medal + 5.0), margin), Vector2.ONE * medal)
	_place(_crown, Vector2(size.x - medal - margin, margin), Vector2.ONE * medal)
	var lock_side: float = 44.0 if _compact else 54.0
	var lock_pos := Vector2(size.x * 0.5, size.y * 0.45) - Vector2.ONE * lock_side * 0.5
	_place(_lock, lock_pos, Vector2.ONE * lock_side)
	var title_w: float = maxf(1.0, size.x - 30.0)
	var font: Font = _banner.get_theme_font(&"font")
	var font_px: int = _banner.get_theme_font_size(&"font_size")
	var title_h: float = 42.0 if _compact or _locked else 48.0
	if font.get_string_size(_banner.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px).x > title_w:
		title_h = maxf(title_h, 2.0 * _banner.get_line_height() + 5.0)
	_place(_banner, Vector2(15.0, size.y - title_h - 15.0), Vector2(title_w, title_h))
	if _foil != null:
		_foil.set_shader_parameter(&"banner_height", title_h + 17.0)
		_update_crop()
	queue_redraw()


func _update_crop() -> void:
	if _foil == null or _sheet.texture == null or size.x < 1.0 or size.y < 1.0:
		return
	var tex_size: Vector2 = _sheet.texture.get_size()
	var aspect: float = size.aspect() / tex_size.aspect()
	var crop := Vector2(minf(aspect, 1.0), minf(1.0 / aspect, 1.0))
	var focus_y: float = clampf(_crop_y, crop.y * 0.5, 1.0 - crop.y * 0.5)
	_foil.set_shader_parameter(&"card_size", size)
	_foil.set_shader_parameter(&"crop_scale", crop)
	_foil.set_shader_parameter(&"crop_center", Vector2(0.5, focus_y))


func _bind_element(i: int, element: int) -> void:
	var plate: Panel = _marks[i]
	plate.visible = element >= 0 and element < GameData.ELEMENTS.size()
	if not plate.visible:
		return
	plate.theme_type_variation = StringName("ElementChip_" + UiTokens.element_id(element))
	_mark_icons[i].texture = UiIcons.element(element)


func _make_plate(node_name: StringName, tex: Texture2D) -> Panel:
	# Panel (not Container) keeps medallions compact while reusing the album's styles.
	var plate := Panel.new()
	plate.name = node_name
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.theme_type_variation = &"HudPanel"
	add_child(plate)
	var icon: TextureRect = _make_icon(&"Icon", tex)
	plate.add_child(icon)
	icon.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	icon.offset_left = 5.0
	icon.offset_top = 5.0
	icon.offset_right = -5.0
	icon.offset_bottom = -5.0
	return plate


static func _make_icon(node_name: StringName, tex: Texture2D) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = node_name
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return icon


static func _place(node: Control, at: Vector2, extent: Vector2) -> void:
	node.position = at
	node.size = extent.max(Vector2.ZERO)


static func _get_frame_style(rarity: int, ink: Color, locked: bool) -> StyleBoxFlat:
	var key: int = rarity * 2 + int(locked)
	if _frame_styles.has(key):
		return _frame_styles[key] as StyleBoxFlat
	var sty := StyleBoxFlat.new()
	sty.bg_color = ink.darkened(0.86)
	sty.border_color = ink.darkened(0.38) if locked else ink.lightened(0.38)
	sty.set_border_width_all(2)
	sty.set_corner_radius_all(12)
	sty.shadow_color = Color(0.025, 0.009, 0.06, 0.60)
	sty.shadow_size = 3
	sty.shadow_offset = Vector2(0.0, 3.0)
	_frame_styles[key] = sty
	return sty
