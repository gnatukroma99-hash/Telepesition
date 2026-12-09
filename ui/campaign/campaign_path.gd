class_name CampaignPath
extends Control
## Winding 20-stage chapter path drawn over the painted chapter backdrop (R09_pohod):
## - Cleared stages: gold medallion with checkmark
## - Next stage: large glowing pulsing medallion with team leader's portrait
## - Locked stages: muted carved stone disc
## - Stage 10 (guard) & stage 20 (final / Supreme Legend): larger crowned medallions;
##   chapters with a Supreme boss show the Supreme's portrait inside stage 20.
## Zero per-frame node allocations; pulses via lightweight _process only when active & visible.

signal current_stage_tapped

const FONT_BOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")

## Normalized (0..1) 3-row winding S-curve for stages 1..20 (bottom-left -> top-right).
const STAGE_UV: Array[Vector2] = [
	Vector2(0.08, 0.84), Vector2(0.21, 0.80), Vector2(0.35, 0.85), Vector2(0.49, 0.81),
	Vector2(0.63, 0.85), Vector2(0.77, 0.80), Vector2(0.90, 0.77),
	Vector2(0.90, 0.52), Vector2(0.76, 0.48), Vector2(0.62, 0.52), Vector2(0.48, 0.47),
	Vector2(0.34, 0.52), Vector2(0.20, 0.48), Vector2(0.09, 0.46),
	Vector2(0.11, 0.21), Vector2(0.25, 0.17), Vector2(0.40, 0.21), Vector2(0.55, 0.17),
	Vector2(0.71, 0.21), Vector2(0.88, 0.19),
]

var _chapter: int = 1
var _cleared: int = 0
var _compact: bool = false
var _pulse_t: float = 0.0
var _has_active_here: bool = false
var _active_idx: int = -1
var _supreme_key: String = ""
var _node_centers: Array[Vector2] = []

var _leader_rect: TextureRect
var _supreme_rect: TextureRect
var _crown_tex: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_crown_tex = UiIcons.get_icon("crown")
	_leader_rect = _make_portrait_rect("LeaderPortrait")
	_supreme_rect = _make_portrait_rect("SupremePortrait")
	add_child(_leader_rect)
	add_child(_supreme_rect)
	resized.connect(_recompute_layout)
	set_process(false)
	_recompute_layout()


func _process(delta: float) -> void:
	if not visible or not _has_active_here:
		set_process(false)
		return
	_pulse_t = fmod(_pulse_t + delta * 3.0, TAU)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not _has_active_here or _active_idx < 0 or _active_idx >= _node_centers.size():
		return
	var pos: Vector2 = Vector2(-999.0, -999.0)
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			pos = mb.position
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			pos = st.position
	if pos.x >= 0.0 and pos.distance_to(_node_centers[_active_idx]) <= 36.0:
		current_stage_tapped.emit()
		accept_event()


func bind(chapter: int, cleared: int, leader: Dictionary) -> void:
	_chapter = clampi(chapter, 1, CampaignRules.CHAPTERS)
	_cleared = clampi(cleared, 0, CampaignRules.TOTAL)
	var first_s: int = CampaignRules.first_stage_of(_chapter)
	var next_s: int = GameData.campaign_next()
	var done: bool = _cleared >= CampaignRules.TOTAL
	_has_active_here = (
		not done and next_s >= first_s and next_s < first_s + CampaignRules.PER_CHAPTER
	)
	_active_idx = next_s - first_s if _has_active_here else -1
	_supreme_key = str(CampaignRules.chapter_info(_chapter).get("sup", ""))

	if is_instance_valid(_leader_rect):
		_leader_rect.visible = _has_active_here and not leader.is_empty()
		if _leader_rect.visible:
			Portraits.bind_portrait(_leader_rect, leader, 96)
	if is_instance_valid(_supreme_rect):
		var show_sup: bool = not _supreme_key.is_empty() and _active_idx != CampaignRules.FINAL_INDEX
		_supreme_rect.visible = show_sup
		if show_sup:
			Portraits.bind_portrait(_supreme_rect, GameData.make_supreme_demo(_supreme_key), 96)

	set_process(_has_active_here and visible)
	_recompute_layout()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_recompute_layout()


func stage_count() -> int:
	return CampaignRules.PER_CHAPTER


func active_index() -> int:
	return _active_idx


func _make_portrait_rect(node_name: String) -> TextureRect:
	var tr := TextureRect.new()
	tr.name = node_name
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.visible = false
	return tr


func _recompute_layout() -> void:
	_node_centers.clear()
	var w: float = maxf(size.x, 320.0)
	var h: float = maxf(size.y, 180.0)
	var pad_x: float = 18.0 if _compact else 26.0
	var pad_top: float = 24.0 if _compact else 30.0
	var pad_bot: float = 24.0 if _compact else 30.0
	var usable_w: float = maxf(100.0, w - pad_x * 2.0)
	var usable_h: float = maxf(100.0, h - pad_top - pad_bot)
	for uv: Vector2 in STAGE_UV:
		_node_centers.append(Vector2(pad_x + uv.x * usable_w, pad_top + uv.y * usable_h))
	_layout_portraits()
	queue_redraw()


func _layout_portraits() -> void:
	if _node_centers.size() < CampaignRules.PER_CHAPTER:
		return
	if is_instance_valid(_leader_rect) and _leader_rect.visible and _active_idx >= 0:
		var sz: float = 34.0 if _compact else 42.0
		var c: Vector2 = _node_centers[_active_idx]
		_leader_rect.position = c - Vector2(sz * 0.5, sz * 0.52)
		_leader_rect.size = Vector2(sz, sz)
	if is_instance_valid(_supreme_rect) and _supreme_rect.visible:
		var sz_s: float = 34.0 if _compact else 42.0
		var cs: Vector2 = _node_centers[CampaignRules.FINAL_INDEX]
		_supreme_rect.position = cs - Vector2(sz_s * 0.5, sz_s * 0.5)
		_supreme_rect.size = Vector2(sz_s, sz_s)


func _draw() -> void:
	if _node_centers.size() < CampaignRules.PER_CHAPTER:
		return
	var first_s: int = CampaignRules.first_stage_of(_chapter)
	_draw_trail(first_s)
	for i in range(CampaignRules.PER_CHAPTER):
		var s: int = first_s + i
		var c: Vector2 = _node_centers[i]
		var is_cleared: bool = s < _cleared
		var is_current: bool = i == _active_idx
		var kind: String = CampaignRules.boss_kind(s)
		_draw_stage_node(c, s, is_cleared, is_current, kind)


func _draw_trail(first_s: int) -> void:
	for i in range(CampaignRules.PER_CHAPTER - 1):
		var a: Vector2 = _node_centers[i]
		var b: Vector2 = _node_centers[i + 1]
		var s_next: int = first_s + i + 1
		var lit: bool = s_next <= _cleared
		var mid: Vector2 = (a + b) * 0.5 + Vector2(0.0, -5.0 if i % 2 == 0 else 5.0)
		var pts := PackedVector2Array([a, mid, b])
		draw_polyline(pts, Color(0.14, 0.08, 0.22, 0.62), 9.0 if _compact else 11.0, true)
		var road_col: Color = (
			Color("#f3c65f") if lit else Color(0.84, 0.78, 0.70, 0.62)
		)
		draw_polyline(pts, road_col, 4.5 if _compact else 5.5, true)


func _draw_stage_node(
	c: Vector2, stage: int, is_cleared: bool, is_current: bool, kind: String
) -> void:
	var is_boss: bool = not kind.is_empty()
	var base_r: float = (13.0 if _compact else 16.0)
	if is_boss:
		base_r = 19.0 if _compact else 23.0
	if is_current:
		base_r = 22.0 if _compact else 26.0

	# Shadow
	draw_circle(c + Vector2(0.0, 3.0), base_r + 1.5, Color(0.06, 0.02, 0.12, 0.45))

	if is_current:
		var pulse: float = 0.5 + 0.5 * sin(_pulse_t)
		draw_circle(c, base_r + 7.0 + pulse * 5.0, Color(1.0, 0.84, 0.25, 0.24 + pulse * 0.16))
		draw_arc(
			c, base_r + 4.0 + pulse * 3.5, 0.0, TAU, 36,
			Color(1.0, 0.94, 0.56, 0.72), 2.5, true
		)
		draw_circle(c, base_r, Color("#4b256e"))
		draw_arc(c, base_r, 0.0, TAU, 36, Color("#ffd23f"), 3.6, true)
		draw_arc(c, base_r + 1.8, 0.0, TAU, 36, Color("#231338"), 2.0, true)
	elif is_boss:
		var fill_b: Color = Color("#6b2880") if is_cleared else Color("#3c1d59")
		if kind == "supreme":
			fill_b = Color("#7d2066") if is_cleared else Color("#4a1847")
		draw_circle(c, base_r, fill_b)
		var rim_b: Color = Color("#ffd23f") if is_cleared else Color("#d49a38")
		draw_arc(c, base_r, 0.0, TAU, 36, rim_b, 3.2, true)
		draw_arc(c, base_r + 1.6, 0.0, TAU, 36, Color("#231338"), 1.8, true)
		if is_cleared and (kind != "supreme" or _supreme_key.is_empty()):
			_draw_check(c, base_r * 0.52, Color("#fff5c2"))
	elif is_cleared:
		draw_circle(c, base_r, Color("#e8a832"))
		draw_circle(c + Vector2(0.0, -1.5), base_r * 0.78, Color("#ffd966"))
		draw_arc(c, base_r, 0.0, TAU, 28, Color("#231338"), 2.0, true)
		_draw_check(c, base_r * 0.52, Color("#45210e"))
	else:
		draw_circle(c, base_r, Color(0.32, 0.27, 0.42, 0.88))
		draw_circle(c, base_r * 0.72, Color(0.44, 0.39, 0.54, 0.85))
		draw_arc(c, base_r, 0.0, TAU, 24, Color("#231338"), 1.8, true)

	# Crown mark above boss nodes (skull-free!)
	if is_boss and _crown_tex != null:
		var cw: float = 20.0 if _compact else 24.0
		var crown_rect := Rect2(c.x - cw * 0.5, c.y - base_r - cw * 0.74, cw, cw)
		draw_texture_rect(_crown_tex, crown_rect, false)

	# Stage number underneath (always >= 16 px font)
	var lbl: String = CampaignRules.label(stage)
	var fsz: int = 16
	var tw: float = FONT_BOLD.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var text_pos := Vector2(c.x - tw * 0.5, c.y + base_r + 15.0)
	var txt_col: Color = (
		Color("#fff3a1") if is_current
		else (Color("#fff8e8") if is_cleared or is_boss else Color("#d8d0e8"))
	)
	draw_string_outline(
		FONT_BOLD, text_pos, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 5, Color("#1f1030")
	)
	draw_string(FONT_BOLD, text_pos, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, txt_col)


func _draw_check(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array([
		c + Vector2(-r * 0.85, 0.0),
		c + Vector2(-r * 0.15, r * 0.72),
		c + Vector2(r * 0.95, -r * 0.68),
	])
	draw_polyline(pts, col, 3.0, true)
