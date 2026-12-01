class_name RarityChanceBar
extends VBoxContainer
## Single 5-segment rarity probability bar + compact % legend.
## Reuses all nodes and redraws only when chances or theme change.

const SHORT_NAMES: Dictionary = {
	1: "Обычн.",
	2: "Редк.",
	3: "Эпич.",
	4: "Лег.",
	5: "Высш.",
}

const BAR_HEIGHT_NORMAL: float = 20.0
const BAR_HEIGHT_COMPACT: float = 16.0
const MIN_VISIBLE_PCT: float = 0.05

var _chances: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
var _compact: bool = false
var _built: bool = false

var _bar_canvas: Control
var _legend_flow: HFlowContainer
var _legend_items: Array[HBoxContainer] = []
var _legend_labels: Array[Label] = []


func _ready() -> void:
	_ensure_ui()
	if not GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.connect(_on_night_changed)


func _exit_tree() -> void:
	if GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.disconnect(_on_night_changed)


func set_chances(rarity_map: Dictionary) -> void:
	_ensure_ui()
	var total: float = 0.0
	for i in range(5):
		var v: float = maxf(0.0, float(rarity_map.get(i + 1, 0.0)))
		_chances[i] = v
		total += v
	if total > 0.0001:
		for i in range(5):
			_chances[i] = _chances[i] / total
	_refresh_legend()
	_bar_canvas.queue_redraw()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_ensure_ui()
	var h: float = BAR_HEIGHT_COMPACT if _compact else BAR_HEIGHT_NORMAL
	_bar_canvas.custom_minimum_size = Vector2(0.0, h)
	add_theme_constant_override("separation", 6 if _compact else 8)
	_legend_flow.add_theme_constant_override("h_separation", 8 if _compact else 12)
	_legend_flow.add_theme_constant_override("v_separation", 4)
	_bar_canvas.queue_redraw()


func _ensure_ui() -> void:
	if _built:
		return
	_built = true
	add_theme_constant_override("separation", 8)

	_bar_canvas = _SegmentCanvas.new()
	_bar_canvas.name = "BarCanvas"
	_bar_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_canvas.custom_minimum_size = Vector2(0.0, BAR_HEIGHT_NORMAL)
	_bar_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	_bar_canvas.owner_bar = self
	add_child(_bar_canvas)

	_legend_flow = HFlowContainer.new()
	_legend_flow.name = "LegendFlow"
	_legend_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_legend_flow.add_theme_constant_override("h_separation", 12)
	_legend_flow.add_theme_constant_override("v_separation", 4)
	add_child(_legend_flow)

	_legend_items.clear()
	_legend_labels.clear()
	for r_i: int in range(1, 6):
		var row := HBoxContainer.new()
		row.name = "LegendR%d" % r_i
		row.add_theme_constant_override("separation", 4)
		row.mouse_filter = Control.MOUSE_FILTER_PASS

		var ic := TextureRect.new()
		ic.name = "Icon"
		ic.texture = UiIcons.rarity(r_i)
		ic.custom_minimum_size = Vector2(18.0, 18.0)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)

		var lbl := Label.new()
		lbl.name = "PctLabel"
		lbl.theme_type_variation = &"ChipLabel"
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(lbl)

		_legend_flow.add_child(row)
		_legend_items.append(row)
		_legend_labels.append(lbl)


func _refresh_legend() -> void:
	var tip_lines: PackedStringArray = PackedStringArray()
	var shown_any: bool = false
	for i in range(5):
		var r_i: int = i + 1
		var pct: float = _chances[i] * 100.0
		var full_name: String = str(GameData.RARITIES[r_i]["n"])
		var short_name: String = str(SHORT_NAMES.get(r_i, full_name))
		var row: HBoxContainer = _legend_items[i]
		var lbl: Label = _legend_labels[i]
		var show_item: bool = pct >= MIN_VISIBLE_PCT
		row.visible = show_item
		if show_item:
			shown_any = true
			var pct_str: String = ("%.1f%%" % pct) if pct < 10.0 else ("%.0f%%" % pct)
			lbl.text = "%s %s" % [short_name, pct_str]
			row.tooltip_text = "%s: %.1f%%" % [full_name, pct]
			tip_lines.append("%s: %.1f%%" % [full_name, pct])
	if not shown_any and not _legend_items.is_empty():
		_legend_items[0].visible = true
		_legend_labels[0].text = "%s 0%%" % str(SHORT_NAMES[1])
	var full_tip: String = "Шансы редкости:\n" + "\n".join(tip_lines)
	_bar_canvas.tooltip_text = full_tip


func _on_night_changed(_is_night: bool) -> void:
	if is_instance_valid(_bar_canvas):
		_bar_canvas.queue_redraw()


func _draw_bar(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 2.0:
		return
	var is_night: bool = GameData.night_mode
	var rad: float = minf(sz.y * 0.5, 10.0)
	var bg_col: Color = (
		UiTokens.col("bg", true).darkened(0.18) if is_night else UiTokens.col("surface_3", false)
	)
	var border_col: Color = UiTokens.col("border_strong", is_night)

	var track_sb := StyleBoxFlat.new()
	track_sb.bg_color = bg_col
	track_sb.border_color = border_col
	track_sb.set_border_width_all(1)
	track_sb.set_corner_radius_all(int(rad))
	track_sb.anti_aliasing = true
	canvas.draw_style_box(track_sb, Rect2(Vector2.ZERO, sz))

	var pad: float = 2.0
	var inner_w: float = maxf(0.0, sz.x - pad * 2.0)
	var inner_h: float = maxf(0.0, sz.y - pad * 2.0)
	if inner_w <= 2.0 or inner_h <= 2.0:
		return

	var active: Array[int] = []
	for i in range(5):
		if _chances[i] >= 0.0005:
			active.append(i)
	if active.is_empty():
		return

	var inner_r: int = maxi(2, int(rad - 2.0))
	var x_cursor: float = pad
	var active_count: int = active.size()
	for idx in range(active_count):
		var i: int = active[idx]
		var frac: float = _chances[i]
		var seg_w: float = inner_w * frac
		if idx == active_count - 1:
			seg_w = maxf(0.0, (pad + inner_w) - x_cursor)
		if seg_w < 1.0:
			continue
		var rc: Color = UiTokens.rarity_color(i + 1)
		var seg_sb := StyleBoxFlat.new()
		seg_sb.bg_color = rc
		seg_sb.border_color = rc.lightened(0.32)
		seg_sb.border_width_top = 2
		seg_sb.border_blend = true
		seg_sb.anti_aliasing = true
		if idx == 0:
			seg_sb.corner_radius_top_left = inner_r
			seg_sb.corner_radius_bottom_left = inner_r
		if idx == active_count - 1:
			seg_sb.corner_radius_top_right = inner_r
			seg_sb.corner_radius_bottom_right = inner_r
		canvas.draw_style_box(seg_sb, Rect2(x_cursor, pad, seg_w, inner_h))
		if idx > 0:
			var div_col: Color = Color(0.08, 0.04, 0.16, 0.65) if is_night else Color(1, 1, 1, 0.72)
			canvas.draw_line(
				Vector2(x_cursor, pad + 1.0),
				Vector2(x_cursor, pad + inner_h - 1.0),
				div_col, 1.5
			)
		x_cursor += seg_w


class _SegmentCanvas extends Control:
	var owner_bar: RarityChanceBar

	func _draw() -> void:
		if is_instance_valid(owner_bar):
			owner_bar._draw_bar(self)
