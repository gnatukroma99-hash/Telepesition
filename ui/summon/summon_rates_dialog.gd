class_name SummonRatesDialog
extends PanelContainer
## Modal showing SummonRules.rate_lines(kind) with rarity colours and the three AFK guarantees.

signal closed

const MAX_CARD_W_NORMAL: float = 560.0
const MAX_CARD_W_COMPACT: float = 540.0

var _kind: String = "normal"
var _compact: bool = false

@onready var _safe_pad: MarginContainer = $SafePad
@onready var _card: PanelContainer = $SafePad/Center/Card
@onready var _vbox: VBoxContainer = $SafePad/Center/Card/VBox
@onready var _title_lbl: Label = $SafePad/Center/Card/VBox/HeaderRow/TitleLabel
@onready var _close_btn: Button = $SafePad/Center/Card/VBox/HeaderRow/CloseBtn
@onready var _banner_lbl: Label = $SafePad/Center/Card/VBox/BannerLabel
@onready var _scroll: ScrollContainer = $SafePad/Center/Card/VBox/BodyScroll
@onready var _rates_box: VBoxContainer = $SafePad/Center/Card/VBox/BodyScroll/BodyVBox/RatesBox
@onready var _ok_btn: Button = $SafePad/Center/Card/VBox/OkBtn


static func format_pct(pct: float) -> String:
	var raw: String = "%.1f" % pct
	if raw.ends_with(".0"):
		raw = raw.substr(0, raw.length() - 2)
	return raw.replace(".", ",") + " %"


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_close_btn.icon = UltButton.sized_icon(UiIcons.get_icon("close"), 22)
	_close_btn.pressed.connect(close)
	_ok_btn.pressed.connect(close)
	if not GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.connect(_on_night_changed)
	if not UiWindow.safe_margins_changed.is_connected(_apply_safe_margins):
		UiWindow.safe_margins_changed.connect(_apply_safe_margins)
	if not resized.is_connected(_update_bounds):
		resized.connect(_update_bounds)
	_sync_theme()
	_apply_safe_margins(UiWindow.safe_margins)
	_apply_compact()


func _exit_tree() -> void:
	if GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.disconnect(_on_night_changed)
	if UiWindow.safe_margins_changed.is_connected(_apply_safe_margins):
		UiWindow.safe_margins_changed.disconnect(_apply_safe_margins)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if is_instance_valid(_card) and not _card.get_global_rect().has_point(mb.global_position):
				close()
				accept_event()


func open_rates(kind: String) -> void:
	_kind = kind if SummonRules.is_kind(kind) else "normal"
	_sync_theme()
	_populate()
	visible = true
	_scroll.scroll_vertical = 0
	call_deferred("_update_bounds")


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func handle_back() -> bool:
	if not visible:
		return false
	close()
	return true


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()
	call_deferred("_update_bounds")


func _populate() -> void:
	_title_lbl.text = "Шансы призыва"
	_banner_lbl.text = str(SummonRules.KIND_NAMES.get(_kind, "Обычный призыв"))
	for c in _rates_box.get_children():
		_rates_box.remove_child(c)
		c.queue_free()

	var lines: Array[Dictionary] = SummonRules.rate_lines(_kind)
	lines.reverse()
	for entry: Dictionary in lines:
		var rar: int = int(entry["rar"])
		var rname: String = str(entry["name"])
		var pct: float = float(entry["pct"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(22.0, 22.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = UiIcons.rarity(rar)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)

		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
		name_lbl.text = rname
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(name_lbl)

		var pct_lbl := Label.new()
		pct_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
		pct_lbl.text = format_pct(pct)
		pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pct_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(pct_lbl)

		_rates_box.add_child(row)


func _sync_theme() -> void:
	var th: Theme = UiWindow.get_theme_for_mode(GameData.night_mode)
	if th != null:
		theme = th


func _on_night_changed(_is_night: bool) -> void:
	_sync_theme()


func _apply_safe_margins(m: Vector4i) -> void:
	if not is_instance_valid(_safe_pad):
		return
	_safe_pad.add_theme_constant_override("margin_left", m.x + 12)
	_safe_pad.add_theme_constant_override("margin_top", m.y + 10)
	_safe_pad.add_theme_constant_override("margin_right", m.z + 12)
	_safe_pad.add_theme_constant_override("margin_bottom", m.w + 10)
	if visible:
		_update_bounds()


func _apply_compact() -> void:
	if not is_node_ready():
		return
	var bh: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_close_btn.custom_minimum_size = Vector2(bh, bh)
	_ok_btn.custom_minimum_size = Vector2(148.0, bh)
	_vbox.add_theme_constant_override("separation", 8 if _compact else 12)


func _update_bounds() -> void:
	if not is_node_ready() or not visible:
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var m: Vector4i = UiWindow.safe_margins
	var safe_w: float = maxf(280.0, vp.x - float(m.x + m.z) - 32.0)
	var safe_h: float = maxf(220.0, vp.y - float(m.y + m.w) - 24.0)
	var max_w: float = MAX_CARD_W_COMPACT if _compact else MAX_CARD_W_NORMAL
	_card.custom_minimum_size = Vector2(minf(max_w, safe_w), 0.0)
	var body_max_h: float = maxf(120.0, safe_h - (160.0 if _compact else 188.0))
	var content_h: float = _scroll.get_child(0).get_combined_minimum_size().y + 6.0
	_scroll.custom_minimum_size = Vector2(0.0, minf(body_max_h, content_h))
