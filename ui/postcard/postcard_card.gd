class_name PostcardCard
extends Control
## A fixed-size print. Its typography and night colours do not follow the shell's UI scale.

const INK: Color = Color("#f7f2ff")
const DIM: Color = Color("#cbbde8")
const STAT_COLORS: Array[Color] = [
	Color("#fb7897"), Color("#ffb56e"), Color("#79c8ff"), Color("#cda1ff"), Color("#83dfbe"),
]

var data: Dictionary = {}
var rarity: int = 1
var frame_color: Color
var portrait: CreatureView
var art: TextureRect
var mutation_label: Label
var passive_label: Label
var _stats: Array = []
var _font: Font = UiTokens.font("semibold")
var _bold: Font = UiTokens.font("extrabold")
var _date: String
var _frame: TextureRect


func _init() -> void:
	custom_minimum_size = Vector2(CardExport.SIZE)
	size = Vector2(CardExport.SIZE)
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)


func bind(p: Dictionary, show_art: bool = false) -> void:
	data = p.duplicate(true)
	rarity = clampi(int(p.get("rar", 1)), 1, 5)
	frame_color = UiTokens.rarity_color(rarity)
	_stats = GameData.calc_stats(data)
	var stamp: Dictionary = Time.get_date_dict_from_system()
	_date = "%02d.%02d.%04d" % [stamp["day"], stamp["month"], stamp["year"]]
	for child in get_children():
		remove_child(child)
		child.queue_free()
	portrait = null
	art = null
	_frame = null
	if bool(p.get("supreme", false)):
		_build_foil()
	var texture: Texture2D = ArtCard.load_art(str(p.get("art", ""))) if show_art else null
	if texture != null and bool(p.get("supreme", false)):
		art = TextureRect.new()
		art.texture = texture
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var foil: ShaderMaterial = ArtCard.new_holo_template()
		foil.set_shader_parameter("framed", false)
		foil.set_shader_parameter("sweep_time", 1.3)
		art.material = foil
		_place(art, Rect2(58, 174, 604, 380))
	else:
		portrait = PostcardPortrait.new()
		_place(portrait, Rect2(58, 174, 604, 380))
		portrait.show_creature(data)
		# An offscreen parent has no visible texture consumer until the final readback.
		portrait._viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	mutation_label = _trait_label("Мутации", mutation_names(), Rect2(58, 806, 604, 62))
	passive_label = _trait_label("Пассивки", passive_names(), Rect2(58, 874, 604, 76))
	queue_redraw()


func mutation_names() -> PackedStringArray:
	var names: PackedStringArray = []
	for id: String in data.get("muts", []):
		var item: Dictionary = GameData.get_mut(id)
		if not item.is_empty():
			names.append(str(item["n"]))
	return names


func passive_names() -> PackedStringArray:
	var names: PackedStringArray = []
	var passives: Dictionary = data.get("pass", {})
	var mega: Dictionary = GameData.get_pass_mega(str(passives.get("m", "")))
	if not mega.is_empty():
		names.append(str(mega["n"]))
	for id: String in passives.get("u", []):
		var item: Dictionary = GameData.get_pass_uniq(id)
		if not item.is_empty():
			names.append(str(item["n"]))
	for id: String in passives.get("st", []):
		var item: Dictionary = GameData.get_pass_stat(id)
		if not item.is_empty():
			names.append(str(item["n"]))
	return names


func _build_foil() -> void:
	_frame = TextureRect.new()
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([Color("#2b1a4b"), Color("#14112d")])
	_frame.texture = gradient
	_frame.show_behind_parent = true
	var foil: ShaderMaterial = ArtCard.new_holo_template()
	foil.set_shader_parameter("card_size", Vector2(692, 980))
	foil.set_shader_parameter("rarity_ink", frame_color)
	foil.set_shader_parameter("banner_height", 0.0)
	foil.set_shader_parameter("sweep_time", 1.3)
	foil.set_shader_parameter("hover", 0.6)
	_frame.material = foil
	_place(_frame, Rect2(14, 14, 692, 980))


func _place(control: Control, rect: Rect2) -> void:
	control.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(control)
	control.position = rect.position
	control.size = rect.size


func _trait_label(title: String, names: PackedStringArray, rect: Rect2) -> Label:
	var label := Label.new()
	label.text = title + ": " + (" · ".join(names) if not names.is_empty() else "нет")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.label_settings = LabelSettings.new()
	label.label_settings.font = _font
	var font_px: int = 18
	while font_px > 16 and _font.get_multiline_string_size(
		label.text, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x, font_px
	).y > rect.size.y:
		font_px -= 1
	label.label_settings.font_size = font_px
	label.label_settings.font_color = DIM
	label.label_settings.line_spacing = 0.0
	_place(label, rect)
	return label


func _draw() -> void:
	if data.is_empty():
		return
	if _frame == null:
		_box(Rect2(14, 14, 692, 980), frame_color.darkened(0.64), frame_color, 4, 28)
	_box(Rect2(30, 30, 660, 948), Color("#17102d"), frame_color.lightened(0.2), 1, 18)
	_draw_sky()
	_draw_corners()
	_draw_header()
	_draw_details()
	_draw_stats()
	draw_line(Vector2(78, 950), Vector2(642, 950), Color("#564367"), 1.0, true)
	_text("Телепузтопия", Vector2(78, 973), 18, frame_color.lightened(0.6), true)
	_text(_date, Vector2(532, 973), 18, DIM)


func _draw_sky() -> void:
	_box(Rect2(46, 166, 628, 398), Color("#20153a"), Color("#4b3865"), 1, 18)
	for i in 78:
		var x: float = 64.0 + fmod(float(i * 173 + 37), 588.0)
		var y: float = 181.0 + fmod(float(i * 97 + 53), 360.0)
		var tint := Color(0.85, 0.83, 1.0, 0.20 + float(i % 4) * 0.09)
		draw_circle(Vector2(x, y), 1.0 + float(i % 3) * 0.5, tint)
		if i % 13 == 0:
			draw_line(Vector2(x - 4, y), Vector2(x + 4, y), tint, 1.0, true)
			draw_line(Vector2(x, y - 4), Vector2(x, y + 4), tint, 1.0, true)


func _draw_corners() -> void:
	var ink: Color = frame_color.lightened(0.55)
	for corner in [Vector2(40, 40), Vector2(680, 40), Vector2(40, 968), Vector2(680, 968)]:
		var direction := Vector2(1 if corner.x < 360 else -1, 1 if corner.y < 504 else -1)
		draw_line(corner, corner + Vector2(30 * direction.x, 0), ink, 2.0, true)
		draw_line(corner, corner + Vector2(0, 30 * direction.y), ink, 2.0, true)
		var center: Vector2 = corner + direction * 8
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(0, -4), center + Vector2(4, 0),
			center + Vector2(0, 4), center + Vector2(-4, 0),
		]), ink)


func _draw_header() -> void:
	var title: String = GameData.display_name(data)
	var font_px: int = 38
	while font_px > 24 and _bold.get_string_size(title, 0, -1, font_px).x > 588:
		font_px -= 1
	_center(title, 80, font_px, INK, true)
	var has_nick: bool = not str(data.get("nick", "")).strip_edges().is_empty()
	if has_nick:
		_center(str(data.get("name", "")), 108, 20, DIM)
	var label: String = "Высшая лега" if rarity == 5 else str(GameData.RARITIES[rarity]["n"])
	var label_width: float = _font.get_string_size(label, 0, -1, 21).x
	var left: float = (720.0 - label_width - rarity * 24.0 - 12.0) * 0.5
	for i in rarity:
		draw_texture_rect(UiIcons.get_icon("star"), Rect2(left + i * 24, 126, 22, 22), false)
	_text(label, Vector2(left + rarity * 24 + 12, 145), 21, frame_color.lightened(0.6))


func _draw_details() -> void:
	var e1: int = int(data.get("e1", 0))
	var e2: int = int(data.get("e2", e1))
	var elements: Array[int] = [e1]
	if e2 != e1:
		elements.append(e2)
	var x: float = 58.0
	for el in elements:
		draw_texture_rect(UiIcons.element(el), Rect2(x, 578, 26, 26), false)
		var text: String = str(GameData.ELEMENTS[el]["n"])
		_text(text, Vector2(x + 32, 599), 21, INK)
		x += 48 + _font.get_string_size(text, 0, -1, 21).x
	var tier: int = clampi(int(data.get("tier", 0)), 0, 4)
	var tier_text: String = "Основатель" if tier == 0 else "Ступень " + BookSamples.ROMAN[tier]
	_text(tier_text, Vector2(430, 599), 20, DIM)
	_text("Ур. %d" % int(data.get("lvl", 1)), Vector2(578, 599), 20, INK, true)


func _draw_stats() -> void:
	_box(Rect2(46, 620, 628, 174), Color("#251b3d"), Color("#4b3865"), 1, 14)
	var caps: Array[float] = StatBars.STAT_SCALES
	for i in 5:
		var y: float = 636.0 + i * 30.0
		draw_texture_rect(UiIcons.stat(i), Rect2(60, y, 22, 22), false)
		_text(StatBars.STAT_NAMES_NORMAL[i], Vector2(92, y + 18), 19, DIM)
		_box(Rect2(224, y + 7, 350, 9), Color("#120d24"), Color.TRANSPARENT, 0, 4)
		var width: float = clampf(float(_stats[i]) / caps[i], 0.02, 1.0) * 350.0
		_box(Rect2(224, y + 7, width, 9), STAT_COLORS[i], Color.TRANSPARENT, 0, 4)
		_text(str(_stats[i]), Vector2(602, y + 18), 20, INK, true)


func _box(rect: Rect2, fill: Color, border: Color, border_px: int, radius: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_px)
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)


func _text(text: String, at: Vector2, px: int, color: Color, bold: bool = false) -> void:
	draw_string(_bold if bold else _font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _center(text: String, y: float, px: int, color: Color, bold: bool = false) -> void:
	var font: Font = _bold if bold else _font
	var width: float = font.get_string_size(text, 0, -1, px).x
	_text(text, Vector2((720.0 - width) * 0.5, y), px, color, bold)
