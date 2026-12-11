class_name KitRibbon
extends Control
## Painted R16 kit banner (ribbon / ribbon_wide / plate_winged) with crisp centered text.

const FONT_BOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")

var _piece: String = "ribbon"
var _scale_k: float = 0.36
var _title: String = ""
var _subtitle: String = ""
var _compact: bool = false

var _built: bool = false
var _bg: NinePatchRect
var _pad: MarginContainer
var _vbox: VBoxContainer
var _title_lbl: Label
var _sub_lbl: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	_ensure_built()
	_apply()


func get_title_label() -> Label:
	_ensure_built()
	return _title_lbl


func get_subtitle_label() -> Label:
	_ensure_built()
	return _sub_lbl


func setup(piece: String, title_text: String, subtitle_text: String = "", k: float = 0.36) -> void:
	_piece = piece
	_title = title_text
	_subtitle = subtitle_text
	_scale_k = k
	_ensure_built()
	_rebuild_bg()
	_apply()


func set_text(title_text: String, subtitle_text: String = "") -> void:
	_title = title_text
	_subtitle = subtitle_text
	_ensure_built()
	_apply()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_ensure_built()
	_rebuild_bg()
	_apply()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_bg = UiKit.nine(_piece, _effective_scale())
	_bg.name = "KitBg"
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_pad = MarginContainer.new()
	_pad.name = "Pad"
	_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pad)

	_vbox = VBoxContainer.new()
	_vbox.name = "VBox"
	_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_vbox.add_theme_constant_override("separation", 0)
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.add_child(_vbox)

	_title_lbl = Label.new()
	_title_lbl.name = "Title"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.clip_text = true
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.name = "Subtitle"
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sub_lbl.clip_text = true
	_sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_child(_sub_lbl)


func _rebuild_bg() -> void:
	if not is_instance_valid(_bg):
		return
	var k: float = _effective_scale()
	var fresh: NinePatchRect = UiKit.nine(_piece, k)
	_bg.texture = fresh.texture
	_bg.patch_margin_left = fresh.patch_margin_left
	_bg.patch_margin_top = fresh.patch_margin_top
	_bg.patch_margin_right = fresh.patch_margin_right
	_bg.patch_margin_bottom = fresh.patch_margin_bottom
	fresh.free()


func _effective_scale() -> float:
	return _scale_k * (0.84 if _compact else 1.0)


func _apply() -> void:
	var k: float = _effective_scale()
	var m: Array = UiKit.margins(_piece)
	var pad_h: int = maxi(28, roundi(float(m[0]) * k * 0.92))
	var pad_top: int = maxi(10, roundi(float(m[1]) * k * 0.72))
	var pad_bot: int = maxi(10, roundi(float(m[3]) * k * 0.65))
	var base_min_h: float = 46.0 if _compact else 52.0
	if _piece == "ribbon" or _piece == "ribbon_wide":
		pad_top = 12 if _compact else 16
		pad_bot = 10 if _compact else 12
		base_min_h = 48.0 if _compact else 56.0
	elif _piece == "plate_winged":
		pad_h = 42 if _compact else 52
		pad_top = 9 if _compact else 11
		pad_bot = 9 if _compact else 11
		base_min_h = 42.0 if _compact else 48.0
	_pad.add_theme_constant_override("margin_left", pad_h)
	_pad.add_theme_constant_override("margin_right", pad_h)
	_pad.add_theme_constant_override("margin_top", pad_top)
	_pad.add_theme_constant_override("margin_bottom", pad_bot)

	var ts := LabelSettings.new()
	ts.font = FONT_BOLD
	ts.font_size = 17 if _compact else 20
	ts.font_color = Color("#45210e")
	ts.outline_size = 2
	ts.outline_color = Color("#fff6dc")
	_title_lbl.label_settings = ts
	_title_lbl.text = _title

	var ss := LabelSettings.new()
	ss.font = FONT_BOLD
	ss.font_size = 16
	ss.font_color = Color("#6b3818")
	ss.outline_size = 2
	ss.outline_color = Color("#fff6dc")
	_sub_lbl.label_settings = ss
	_sub_lbl.text = _subtitle
	_sub_lbl.visible = not _subtitle.is_empty()

	var text_w: float = FONT_BOLD.get_string_size(
		_title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts.font_size
	).x
	if not _subtitle.is_empty():
		text_w = maxf(text_w, FONT_BOLD.get_string_size(
			_subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, ss.font_size
		).x)
	var min_w: float = text_w + float(pad_h * 2 + 16)
	var min_h: float = float(ts.font_size + pad_top + pad_bot + (20 if _sub_lbl.visible else 4))
	custom_minimum_size = Vector2(maxf(min_w, float(pad_h * 2 + 56)), maxf(min_h, base_min_h))
