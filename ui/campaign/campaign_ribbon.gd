class_name CampaignRibbon
extends Control
## Ornate painted-style gold parchment ribbon banner (R09 / R11 / R12) with folded tails,
## warm bevelled border, gem accents and crisp centered text. Drawn via _draw() + LabelSettings.

const FONT_BOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")

var _title: String = ""
var _subtitle: String = ""
var _tone: String = "gold"
var _compact: bool = false

var _pad: MarginContainer
var _vbox: VBoxContainer
var _title_lbl: Label
var _sub_lbl: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	_build_labels()
	_apply_style()


func set_text(title_text: String, subtitle_text: String = "") -> void:
	_title = title_text
	_subtitle = subtitle_text
	if is_node_ready():
		_title_lbl.text = _title
		_sub_lbl.text = _subtitle
		_sub_lbl.visible = not _subtitle.is_empty()
		_update_min_size()
		queue_redraw()


## Tone: "gold" (campaign/chest/victory) or "slate" (defeat) or "sky" (practice).
func set_tone(tone: String) -> void:
	if _tone == tone:
		return
	_tone = tone
	if is_node_ready():
		_apply_style()
		queue_redraw()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	if is_node_ready():
		_apply_style()
		queue_redraw()


func _build_labels() -> void:
	_pad = MarginContainer.new()
	_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.add_theme_constant_override("margin_left", 42)
	_pad.add_theme_constant_override("margin_right", 42)
	_pad.add_theme_constant_override("margin_top", 6)
	_pad.add_theme_constant_override("margin_bottom", 12)
	add_child(_pad)

	_vbox = VBoxContainer.new()
	_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_theme_constant_override("separation", 0)
	_pad.add_child(_vbox)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.text = _title
	_vbox.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_lbl.text = _subtitle
	_sub_lbl.visible = not _subtitle.is_empty()
	_vbox.add_child(_sub_lbl)


func _apply_style() -> void:
	if is_instance_valid(_pad):
		var mx: int = 28 if _compact else 42
		_pad.add_theme_constant_override("margin_left", mx)
		_pad.add_theme_constant_override("margin_right", mx)
	var ts := LabelSettings.new()
	ts.font = FONT_BOLD
	ts.font_size = 18 if _compact else 23
	if _tone == "slate":
		ts.font_color = Color("#f5eefc")
		ts.outline_size = 4
		ts.outline_color = Color("#241438")
	elif _tone == "sky":
		ts.font_color = Color("#fff9ec")
		ts.outline_size = 4
		ts.outline_color = Color("#1e315c")
	else:
		ts.font_color = Color("#45210e")
		ts.outline_size = 2
		ts.outline_color = Color("#fff5d6")
	_title_lbl.label_settings = ts

	var ss := LabelSettings.new()
	ss.font = FONT_BOLD
	ss.font_size = 16
	ss.font_color = Color("#6b3818") if _tone == "gold" else Color("#dfd3f5")
	ss.outline_size = 2 if _tone == "gold" else 3
	ss.outline_color = Color("#fff5d6") if _tone == "gold" else Color("#241438")
	_sub_lbl.label_settings = ss
	_update_min_size()


func _update_min_size() -> void:
	var fsz: int = 18 if _compact else 23
	var w_title: float = FONT_BOLD.get_string_size(
		_title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz
	).x
	var w_sub: float = 0.0
	if not _subtitle.is_empty():
		w_sub = FONT_BOLD.get_string_size(
			_subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 16
		).x
	var content_w: float = maxf(w_title, w_sub)
	var extra_w: float = 64.0 if _compact else 88.0
	var min_w: float = maxf(180.0 if _compact else 300.0, content_w + extra_w)
	var h: float = (42.0 if _compact else 54.0) + (26.0 if not _subtitle.is_empty() else 0.0)
	custom_minimum_size = Vector2(min_w, h)


func _palette() -> Dictionary:
	if _tone == "slate":
		return {
			"body": Color("#533d7a"), "body_hi": Color("#6d529c"),
			"tail": Color("#382659"), "rim": Color("#c9b0f2"),
			"ink": Color("#231338"), "gem": Color("#fb7185"),
		}
	if _tone == "sky":
		return {
			"body": Color("#2d63b8"), "body_hi": Color("#4682db"),
			"tail": Color("#1d4485"), "rim": Color("#9bd4ff"),
			"ink": Color("#17254a"), "gem": Color("#67e8f9"),
		}
	return {
		"body": Color("#f6dc9c"), "body_hi": Color("#fff0c4"),
		"tail": Color("#d4a257"), "rim": Color("#d8972c"),
		"ink": Color("#4a2510"), "gem": Color("#e84aa0"),
	}


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 60.0 or h < 24.0:
		return
	var pal: Dictionary = _palette()
	var body_col: Color = pal["body"]
	var hi_col: Color = pal["body_hi"]
	var tail_col: Color = pal["tail"]
	var rim_col: Color = pal["rim"]
	var ink_col: Color = pal["ink"]
	var gem_col: Color = pal["gem"]

	var tail_w: float = 28.0
	var body_l: float = 20.0
	var body_r: float = w - 20.0
	var body_t: float = 6.0
	var body_b: float = h - 8.0

	# Soft drop shadow
	draw_rect(
		Rect2(body_l + 2.0, body_t + 5.0, body_r - body_l, body_b - body_t),
		Color(0.08, 0.03, 0.14, 0.34), true
	)

	# Left & right ribbon tails with V-notch
	var l_tail := PackedVector2Array([
		Vector2(2.0, body_t + 6.0), Vector2(body_l + 6.0, body_t + 6.0),
		Vector2(body_l + 6.0, body_b + 3.0), Vector2(2.0, body_b + 3.0),
		Vector2(tail_w * 0.44, (body_t + body_b) * 0.5 + 4.5),
	])
	var r_tail := PackedVector2Array([
		Vector2(w - 2.0, body_t + 6.0), Vector2(body_r - 6.0, body_t + 6.0),
		Vector2(body_r - 6.0, body_b + 3.0), Vector2(w - 2.0, body_b + 3.0),
		Vector2(w - tail_w * 0.44, (body_t + body_b) * 0.5 + 4.5),
	])
	for tail: PackedVector2Array in [l_tail, r_tail]:
		draw_colored_polygon(tail, tail_col)
		var closed := PackedVector2Array(tail)
		closed.append(tail[0])
		draw_polyline(closed, ink_col, 2.2, true)

	# Main bevelled ribbon plate
	var plate := Rect2(body_l, body_t, body_r - body_l, body_b - body_t)
	draw_rect(plate, body_col, true)
	draw_rect(Rect2(body_l + 3.0, body_t + 3.0, plate.size.x - 6.0, plate.size.y * 0.44), hi_col, true)
	draw_rect(plate.grow(-2.5), rim_col, false, 2.5)
	draw_rect(plate, ink_col, false, 2.6)

	# Top & bottom diamond gems at center
	var cx: float = w * 0.5
	_draw_gem(Vector2(cx, body_t), 7.5, gem_col, rim_col, ink_col)
	_draw_gem(Vector2(cx, body_b), 6.5, gem_col, rim_col, ink_col)


func _draw_gem(c: Vector2, r: float, fill: Color, rim: Color, ink: Color) -> void:
	var outer := PackedVector2Array([
		c + Vector2(0.0, -r - 2.5), c + Vector2(r + 2.5, 0.0),
		c + Vector2(0.0, r + 2.5), c + Vector2(-r - 2.5, 0.0),
	])
	var inner := PackedVector2Array([
		c + Vector2(0.0, -r), c + Vector2(r, 0.0),
		c + Vector2(0.0, r), c + Vector2(-r, 0.0),
	])
	draw_colored_polygon(outer, rim)
	var out_line := PackedVector2Array(outer)
	out_line.append(outer[0])
	draw_polyline(out_line, ink, 1.8, true)
	draw_colored_polygon(inner, fill)
	draw_circle(c + Vector2(-r * 0.25, -r * 0.25), r * 0.22, Color(1.0, 1.0, 1.0, 0.72))
