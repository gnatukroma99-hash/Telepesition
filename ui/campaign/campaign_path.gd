class_name CampaignPath
extends Control
## Winding 20-stage chapter path drawn over the painted chapter backdrop (R09_pohod):
## - Cleared stages: gold coin medallion with UiKit gold stars
## - Next stage: glowing pulsing golden pedestal with a waving flag & team leader's portrait
## - Boss stages (10 guard, 20 final/Supreme): larger ornate medallion with dark boss silhouette
##   and golden crown (no skull)
## - Locked stages: muted carved stone disc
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
var _guard_rect: TextureRect
var _final_rect: TextureRect
var _crown_tex: Texture2D
var _star_tex: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_crown_tex = UiIcons.get_icon("crown")
	_star_tex = UiKit.tex("star_full")
	_leader_rect = _make_portrait_rect("LeaderPortrait")
	_guard_rect = _make_portrait_rect("GuardBossPortrait")
	_final_rect = _make_portrait_rect("FinalBossPortrait")
	add_child(_guard_rect)
	add_child(_final_rect)
	add_child(_leader_rect)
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

	_bind_boss_portrait(_guard_rect, first_s + CampaignRules.GUARD_INDEX, CampaignRules.GUARD_INDEX)
	_bind_boss_portrait(_final_rect, first_s + CampaignRules.FINAL_INDEX, CampaignRules.FINAL_INDEX)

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


## "cleared" | "current" | "locked" for stage index 0..19 of the viewed chapter.
func node_state(idx: int) -> String:
	var s: int = CampaignRules.first_stage_of(_chapter) + clampi(idx, 0, CampaignRules.PER_CHAPTER - 1)
	if idx == _active_idx:
		return "current"
	return "cleared" if s < _cleared else "locked"


func is_boss_node(idx: int) -> bool:
	return idx == CampaignRules.GUARD_INDEX or idx == CampaignRules.FINAL_INDEX


func _bind_boss_portrait(rect: TextureRect, stage_idx: int, local_idx: int) -> void:
	if not is_instance_valid(rect):
		return
	var is_cur: bool = local_idx == _active_idx
	var is_cleared: bool = stage_idx < _cleared
	rect.visible = not is_cur
	if not rect.visible:
		return
	var boss_unit: Dictionary = _boss_sample(stage_idx)
	if boss_unit.is_empty():
		rect.visible = false
		return
	Portraits.bind_portrait(rect, boss_unit, 96)
	var is_sup_clear: bool = (
		is_cleared and _supreme_key != "" and local_idx == CampaignRules.FINAL_INDEX
	)
	rect.material = null if is_sup_clear else BookCell._silhouette_material()


func _boss_sample(stage_idx: int) -> Dictionary:
	var enemies: Array = GameData.campaign_enemies(stage_idx)
	if enemies.is_empty():
		return {}
	return enemies[enemies.size() - 1] as Dictionary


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
	var pad_top: float = 26.0 if _compact else 32.0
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
	var sz: float = 34.0 if _compact else 44.0
	if is_instance_valid(_leader_rect) and _leader_rect.visible and _active_idx >= 0:
		var c: Vector2 = _node_centers[_active_idx]
		_leader_rect.position = c - Vector2(sz * 0.5, sz * 0.52)
		_leader_rect.size = Vector2(sz, sz)
	var bsz: float = 32.0 if _compact else 42.0
	if is_instance_valid(_guard_rect) and _guard_rect.visible:
		var cg: Vector2 = _node_centers[CampaignRules.GUARD_INDEX]
		_guard_rect.position = cg - Vector2(bsz * 0.5, bsz * 0.5)
		_guard_rect.size = Vector2(bsz, bsz)
	if is_instance_valid(_final_rect) and _final_rect.visible:
		var cf: Vector2 = _node_centers[CampaignRules.FINAL_INDEX]
		_final_rect.position = cf - Vector2(bsz * 0.5, bsz * 0.5)
		_final_rect.size = Vector2(bsz, bsz)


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
		var road_col: Color = Color("#f3c65f") if lit else Color(0.84, 0.78, 0.70, 0.62)
		draw_polyline(pts, road_col, 4.5 if _compact else 5.5, true)


func _draw_stage_node(
	c: Vector2, stage: int, is_cleared: bool, is_current: bool, kind: String
) -> void:
	var is_boss: bool = not kind.is_empty()
	var base_r: float = (13.0 if _compact else 16.0)
	if is_boss:
		base_r = 20.0 if _compact else 25.0
	if is_current:
		base_r = 22.0 if _compact else 27.0

	draw_circle(c + Vector2(0.0, 3.0), base_r + 1.5, Color(0.06, 0.02, 0.12, 0.48))

	if is_current:
		var pulse: float = 0.5 + 0.5 * sin(_pulse_t)
		draw_circle(c, base_r + 8.0 + pulse * 5.0, Color(1.0, 0.84, 0.25, 0.26 + pulse * 0.18))
		draw_arc(
			c, base_r + 4.5 + pulse * 3.5, 0.0, TAU, 36,
			Color(1.0, 0.94, 0.56, 0.78), 2.6, true
		)
		draw_circle(c, base_r, Color("#4b256e"))
		draw_arc(c, base_r, 0.0, TAU, 36, Color("#ffd23f"), 3.8, true)
		draw_arc(c, base_r + 1.8, 0.0, TAU, 36, Color("#231338"), 2.0, true)
		_draw_flag(c + Vector2(base_r * 0.76, -base_r * 0.40), pulse)
	elif is_boss:
		_draw_boss_ring(c, base_r, is_cleared, kind == "supreme")
	elif is_cleared:
		draw_circle(c, base_r, Color("#d48f22"))
		draw_circle(c + Vector2(0.0, -1.5), base_r * 0.80, Color("#ffd966"))
		draw_arc(c, base_r, 0.0, TAU, 28, Color("#231338"), 2.0, true)
		if _star_tex != null:
			var sw: float = base_r * 1.15
			draw_texture_rect(_star_tex, Rect2(c - Vector2(sw, sw) * 0.5, Vector2(sw, sw)), false)
	else:
		draw_circle(c, base_r, Color(0.32, 0.27, 0.42, 0.88))
		draw_circle(c, base_r * 0.72, Color(0.44, 0.39, 0.54, 0.85))
		draw_arc(c, base_r, 0.0, TAU, 24, Color("#231338"), 1.8, true)

	if is_boss and _crown_tex != null:
		var cw: float = 20.0 if _compact else 24.0
		var crown_rect := Rect2(c.x - cw * 0.5, c.y - base_r - cw * 0.72, cw, cw)
		draw_texture_rect(_crown_tex, crown_rect, false)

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


func _draw_boss_ring(c: Vector2, r: float, is_cleared: bool, is_sup: bool) -> void:
	# Ornate spiked dark-purple & gold boss medallion (R09 style, skull-free)
	var fill_b: Color = Color("#5b1f75") if is_sup else Color("#3b1a59")
	draw_circle(c, r + 2.5, Color(0.28, 0.08, 0.42, 0.55))
	draw_circle(c, r, fill_b)
	var rim_b: Color = Color("#ffd23f") if is_cleared or is_sup else Color("#d49a38")
	draw_arc(c, r, 0.0, TAU, 36, rim_b, 3.6, true)
	draw_arc(c, r + 1.8, 0.0, TAU, 36, Color("#231338"), 1.8, true)
	for side: float in [-1.0, 1.0]:
		var tip := c + Vector2(side * (r + 5.5), 0.0)
		var tri := PackedVector2Array([
			tip, c + Vector2(side * (r - 1.0), -4.5), c + Vector2(side * (r - 1.0), 4.5),
		])
		draw_colored_polygon(tri, rim_b)
	if is_cleared and _star_tex != null:
		var sw: float = 14.0 if _compact else 16.0
		draw_texture_rect(
			_star_tex, Rect2(c + Vector2(-sw * 0.5, r - sw * 0.7), Vector2(sw, sw)), false
		)


func _draw_flag(base: Vector2, pulse: float) -> void:
	var top: Vector2 = base + Vector2(0.0, -18.0 if _compact else -22.0)
	draw_line(base, top, Color("#4a230c"), 3.0, true)
	draw_line(base, top, Color("#ffd23f"), 1.6, true)
	var wave: float = (pulse - 0.5) * 2.5
	var penn := PackedVector2Array([
		top,
		top + Vector2(15.0, 3.5 + wave),
		top + Vector2(12.0, 7.0 + wave * 0.6),
		top + Vector2(15.0, 10.5 + wave * 0.3),
		top + Vector2(0.0, 12.0),
	])
	draw_colored_polygon(penn, Color("#fff2c2"))
	var outline := PackedVector2Array(penn)
	outline.append(penn[0])
	draw_polyline(outline, Color("#7c3f12"), 1.8, true)
	draw_circle(top, 2.6, Color("#ffd23f"))
