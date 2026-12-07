class_name QuipBubble
extends Control
## Two arena-owned instances. Wall-clock lifetime stays readable at every battle speed.

const POP_SEC: float = 0.12
const FADE_SEC: float = 0.18
const INK: Color = Color("#231338")
const PAPER: Color = Color("#fff9eb")
const FONT: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")

var text: String = ""
var font_size: int = 20
var _born: int = 0
var _age: float = 0.0
var _follow: Callable
var _avoid: Array[Control] = []
var _paper: StyleBoxFlat = StyleBoxFlat.new()
var _tail: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _edge: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _tail_x: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	z_index = 30
	visible = false
	set_process(false)
	_paper.bg_color = PAPER
	_paper.border_color = INK
	_paper.set_border_width_all(2)
	_paper.set_corner_radius_all(14)
	_paper.shadow_color = Color(0.14, 0.07, 0.22, 0.20)
	_paper.shadow_size = 3
	_paper.shadow_offset = Vector2(0.0, 3.0)


func say(line: String, compact: bool, follow: Callable, avoid: Array[Control]) -> void:
	text = line
	font_size = 18 if compact else 20
	_follow = follow
	_avoid = avoid
	size = Vector2(ceilf(FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		+ 28.0, 42.0 if compact else 46.0)
	_born = Time.get_ticks_usec()
	_age = 0.0
	modulate.a = 1.0
	show()
	set_process(true)
	_update_anchor()
	queue_redraw()


func clear() -> void:
	hide()
	set_process(false)
	_follow = Callable()
	_avoid.clear()


func _process(_delta: float) -> void:
	_age = float(Time.get_ticks_usec() - _born) / 1000000.0
	if _age >= BattleQuips.SHOW_SEC or not is_visible_in_tree():
		clear()
		return
	modulate.a = clampf((BattleQuips.SHOW_SEC - _age) / FADE_SEC, 0.0, 1.0)
	_update_anchor()
	queue_redraw()


func _update_anchor() -> void:
	var point: Variant = _follow.call() if _follow.is_valid() else null
	if not point is Vector2:
		clear()
		return
	var anchor: Vector2 = point
	var bounds: Rect2 = (get_parent() as Control).get_global_rect().grow(-8.0)
	var ideal: Vector2 = _clamp_pos(anchor - Vector2(size.x * 0.5, size.y + 12.0), bounds)
	var pos: Vector2 = _pick_pos(ideal, bounds)
	global_position = pos.round()
	_tail_x = clampf(anchor.x - global_position.x, 18.0, size.x - 18.0)


func _clamp_pos(pos: Vector2, bounds: Rect2) -> Vector2:
	return Vector2(
		clampf(pos.x, bounds.position.x, maxf(bounds.position.x, bounds.end.x - size.x)),
		clampf(pos.y, bounds.position.y, maxf(bounds.position.y, bounds.end.y - size.y))
	)


func _pick_pos(ideal: Vector2, bounds: Rect2) -> Vector2:
	var blocks: Array[Rect2] = []
	for plate: Control in _avoid:
		if is_instance_valid(plate) and plate.is_visible_in_tree():
			blocks.append(plate.get_global_rect().grow(6.0))
	if blocks.is_empty() or _overlap_score(ideal, blocks) <= 0.0:
		return ideal
	var cands: Array[Vector2] = [ideal]
	for b: Rect2 in blocks:
		cands.append(Vector2(b.end.x, ideal.y))
		cands.append(Vector2(b.position.x - size.x, ideal.y))
		cands.append(Vector2(ideal.x, b.end.y))
		cands.append(Vector2(ideal.x, b.position.y - size.y - 10.0))
	for b1: Rect2 in blocks:
		for b2: Rect2 in blocks:
			if b1 != b2:
				cands.append(Vector2(b1.end.x, b2.end.y))
				cands.append(Vector2(b1.position.x - size.x, b2.end.y))
	var best: Vector2 = ideal
	var best_score: float = INF
	for raw: Vector2 in cands:
		var cand: Vector2 = _clamp_pos(raw, bounds)
		var score: float = _overlap_score(cand, blocks) * 1000.0 + cand.distance_to(ideal)
		if score < best_score:
			best_score = score
			best = cand
	return best


func _overlap_score(pos: Vector2, blocks: Array[Rect2]) -> float:
	var rect: Rect2 = Rect2(pos, size + Vector2(0.0, 9.0))
	var area: float = 0.0
	for b: Rect2 in blocks:
		var hit: Rect2 = rect.intersection(b)
		if hit.size.x > 0.0 and hit.size.y > 0.0:
			area += hit.size.x * hit.size.y
	return area


func _draw() -> void:
	var u: float = clampf(_age / POP_SEC, 0.0, 1.0)
	var pop: float = 1.0 - 0.18 * pow(1.0 - u, 3.0)
	var pivot: Vector2 = Vector2(_tail_x, size.y)
	draw_set_transform(pivot * (1.0 - pop), 0.0, Vector2.ONE * pop)
	draw_style_box(_paper, Rect2(Vector2.ZERO, size))
	_tail[0] = Vector2(_tail_x - 8.0, size.y - 3.0)
	_tail[1] = Vector2(_tail_x - 3.0, size.y + 9.0)
	_tail[2] = Vector2(_tail_x + 8.0, size.y - 3.0)
	draw_colored_polygon(_tail, PAPER)
	_edge[0] = Vector2(_tail_x - 8.0, size.y - 1.0)
	_edge[1] = _tail[1]
	_edge[2] = Vector2(_tail_x + 8.0, size.y - 1.0)
	draw_polyline(_edge, INK, 2.0, true)
	var baseline: float = (size.y - FONT.get_height(font_size)) * 0.5 + FONT.get_ascent(font_size)
	draw_string(FONT, Vector2(0.0, baseline), text, HORIZONTAL_ALIGNMENT_CENTER,
		size.x, font_size, INK)
