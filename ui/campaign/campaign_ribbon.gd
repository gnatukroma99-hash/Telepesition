class_name CampaignRibbon
extends Control
## Ornate painted ribbon / winged plate banner built from UiKit pieces ("ribbon", "ribbon_wide",
## "plate_winged") with crisp centered LabelSettings text. Used on Поход, ChestDialog, BattleResult
## and Пузипедия details.

const FONT_BOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")

var _title: String = ""
var _subtitle: String = ""
var _tone: String = "gold"
var _piece: String = "ribbon"
var _compact: bool = false

var _bg: NinePatchRect
var _pad: MarginContainer
var _vbox: VBoxContainer
var _title_lbl: Label
var _sub_lbl: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	_build_children()
	_apply_style()


func set_text(title_text: String, subtitle_text: String = "") -> void:
	_title = title_text
	_subtitle = subtitle_text
	if is_node_ready():
		_title_lbl.text = _title
		_sub_lbl.text = _subtitle
		_sub_lbl.visible = not _subtitle.is_empty()
		_update_min_size()


## Tone: "gold" (campaign/chest/victory), "slate" (defeat, calmer), or "sky" (practice).
func set_tone(tone: String) -> void:
	if _tone == tone:
		return
	_tone = tone
	if is_node_ready():
		_apply_style()


## Kit piece: "ribbon", "ribbon_wide", or "plate_winged".
func set_piece(piece: String) -> void:
	if _piece == piece:
		return
	_piece = piece
	if is_node_ready():
		_apply_style()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	if is_node_ready():
		_apply_style()


func kit_piece() -> String:
	return _piece


func _build_children() -> void:
	_bg = UiKit.nine(_piece, _piece_scale())
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_pad = MarginContainer.new()
	_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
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


func _piece_scale() -> float:
	if _piece == "ribbon_wide":
		return 0.22 if _compact else 0.28
	if _piece == "plate_winged":
		return 0.24 if _compact else 0.30
	return 0.22 if _compact else 0.27


func _apply_style() -> void:
	if is_instance_valid(_bg):
		var sc: float = _piece_scale()
		var fresh: NinePatchRect = UiKit.nine(_piece, sc)
		_bg.texture = fresh.texture
		_bg.patch_margin_left = fresh.patch_margin_left
		_bg.patch_margin_top = fresh.patch_margin_top
		_bg.patch_margin_right = fresh.patch_margin_right
		_bg.patch_margin_bottom = fresh.patch_margin_bottom
		fresh.free()
		if _tone == "slate":
			_bg.modulate = Color(0.68, 0.64, 0.88, 1.0)
		elif _tone == "sky":
			_bg.modulate = Color(0.76, 0.90, 1.0, 1.0)
		else:
			_bg.modulate = Color.WHITE

	var pad_x: int = _horiz_inset()
	var pad_top: int = 6 if _compact else 10
	var pad_bot: int = 8 if _compact else 12
	if is_instance_valid(_pad):
		_pad.add_theme_constant_override("margin_left", pad_x)
		_pad.add_theme_constant_override("margin_right", pad_x)
		_pad.add_theme_constant_override("margin_top", pad_top)
		_pad.add_theme_constant_override("margin_bottom", pad_bot)

	var ts := LabelSettings.new()
	ts.font = FONT_BOLD
	ts.font_size = (20 if _piece == "ribbon_wide" else 18) if _compact else (
		26 if _piece == "ribbon_wide" else 22
	)
	if _tone == "slate":
		ts.font_color = Color("#f7f2ff")
		ts.outline_size = 5
		ts.outline_color = Color("#231338")
	elif _tone == "sky":
		ts.font_color = Color("#fffdf5")
		ts.outline_size = 5
		ts.outline_color = Color("#1d3260")
	else:
		ts.font_color = Color("#4a230c")
		ts.outline_size = 3
		ts.outline_color = Color("#fff6dc")
	_title_lbl.label_settings = ts

	var ss := LabelSettings.new()
	ss.font = FONT_BOLD
	ss.font_size = 16
	ss.font_color = Color("#6b3614") if _tone == "gold" else Color("#e8dcf8")
	ss.outline_size = 2 if _tone == "gold" else 4
	ss.outline_color = Color("#fff6dc") if _tone == "gold" else Color("#231338")
	_sub_lbl.label_settings = ss
	_update_min_size()


func _horiz_inset() -> int:
	if _piece == "ribbon_wide":
		return 52 if _compact else 72
	if _piece == "plate_winged":
		return 40 if _compact else 56
	return 36 if _compact else 52


func _update_min_size() -> void:
	var fsz: int = (20 if _piece == "ribbon_wide" else 18) if _compact else (
		26 if _piece == "ribbon_wide" else 22
	)
	var w_title: float = FONT_BOLD.get_string_size(
		_title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz
	).x
	var w_sub: float = 0.0
	if not _subtitle.is_empty():
		w_sub = FONT_BOLD.get_string_size(_subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var content_w: float = maxf(w_title, w_sub)
	var extra_w: float = float(_horiz_inset() * 2 + 12)
	var min_floor: float = (
		(220.0 if _compact else 340.0) if _piece == "ribbon_wide"
		else (188.0 if _compact else 290.0)
	)
	var base_h: float = (
		(48.0 if _compact else 64.0) if _piece == "ribbon_wide"
		else (44.0 if _compact else 56.0)
	)
	var h: float = base_h + (22.0 if not _subtitle.is_empty() else 0.0)
	custom_minimum_size = Vector2(maxf(min_floor, content_w + extra_w), h)
