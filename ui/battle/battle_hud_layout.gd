class_name BattleHudLayout
extends RefCounted
## Pure layout calculations for BattleArena: stage height budget, 2D fighter & platform
## coordinates as fractions of stage size, and non-overlapping Pokemon-style HP plate positions.

const STAGE_HEIGHT_RATIO: float = 0.55
const STAGE_COMPACT_RATIO: float = 0.48
const STAGE_HEIGHT_MIN: float = 340.0
const STAGE_HEIGHT_MAX: float = 540.0
const STAGE_COMPACT_MIN: float = 210.0
const STAGE_COMPACT_MAX: float = 290.0
const STAGE_COMPACT_CHROME: float = 316.0
const STAGE_PC_CHROME_3: float = 398.0
const STAGE_PC_CHROME_4: float = 420.0


static func compute_stage_budget(win_h: float, compact: bool) -> Dictionary:
	var log_lines: int = 2 if compact else (4 if win_h >= 870.0 else 3)
	var h: float
	if compact:
		var min_c: float = maxf(STAGE_COMPACT_MIN, ceilf(win_h * 0.45))
		var max_c: float = maxf(min_c, roundf(win_h * STAGE_COMPACT_RATIO))
		h = clampf(roundf(win_h - STAGE_COMPACT_CHROME), min_c, max_c)
	else:
		var chrome: float = STAGE_PC_CHROME_4 if log_lines >= 4 else STAGE_PC_CHROME_3
		var target_h: float = minf(roundf(win_h * STAGE_HEIGHT_RATIO), roundf(win_h - chrome))
		h = clampf(target_h, STAGE_HEIGHT_MIN, STAGE_HEIGHT_MAX)
	return {"height": h, "log_lines": log_lines}


static func compute_2d_layout(stage_sz: Vector2, fallback_h: float) -> Dictionary:
	var w: float = stage_sz.x if stage_sz.x > 100.0 else 960.0
	var h: float = stage_sz.y if stage_sz.y > 100.0 else fallback_h
	var base_s: float = clampf(h / 380.0, 0.62, 1.04)
	var pl_scale: float = base_s * 1.04
	var en_scale: float = base_s * 0.90
	var pl_y: float = clampf(h * 0.67, 92.0 * pl_scale, h - 86.0 * pl_scale)
	var en_y: float = clampf(h * 0.34, 72.0 * en_scale, h - 98.0 * en_scale)
	var pl_pos := Vector2(w * 0.22, pl_y)
	var en_pos := Vector2(w * 0.76, en_y)
	return {
		"pl_pos": pl_pos,
		"en_pos": en_pos,
		"pl_scale": pl_scale,
		"en_scale": en_scale,
		"pl_foot": pl_pos + Vector2(0.0, 88.0 * pl_scale),
		"en_foot": en_pos + Vector2(0.0, 88.0 * en_scale),
	}


static func fighter_2d_rect(pos: Vector2, rig_scale: float) -> Rect2:
	var half := Vector2(54.0, 92.0) * rig_scale
	return Rect2(pos - half, half * 2.0)


static func place_enemy_plate(
	st_sz: Vector2, p_sz: Vector2, rects: Dictionary, compact: bool
) -> Vector2:
	var pad: float = 8.0 if compact else 14.0
	var gap: float = 12.0 if compact else 20.0
	var en_f: Rect2 = rects.get("en", Rect2())
	var pl_f: Rect2 = rects.get("pl", Rect2())
	var pl_res: Rect2 = rects.get("pl_res", Rect2())
	var turn_r: Rect2 = rects.get("turn", Rect2())

	var left_of_en: float = (
		en_f.position.x - gap - p_sz.x if en_f.size.x > 0.0 else st_sz.x * 0.5 - p_sz.x
	)
	var max_x: float = clampf(left_of_en, pad, maxf(pad, st_sz.x - p_sz.x - pad))
	if turn_r.size.x > 0.0:
		var left_of_turn: float = turn_r.position.x - 14.0 - p_sz.x
		if left_of_turn >= pad:
			max_x = minf(max_x, left_of_turn)
	var x: float = max_x
	var max_y: float = maxf(pad, st_sz.y * 0.50 - p_sz.y - 4.0)
	var y: float = pad

	var pl_avoid: Rect2 = pl_f
	if pl_res.size.x > 0.0 and pl_res.size.y > 0.0:
		pl_avoid = pl_res if pl_avoid.size.x <= 0.0 else pl_avoid.merge(pl_res)
	var cand := Rect2(Vector2(x, y), p_sz)
	if pl_avoid.size.x > 0.0 and cand.intersects(pl_avoid.grow(4.0)):
		var left_of_pl: float = pl_avoid.position.x - 10.0 - p_sz.x
		var right_of_pl: float = pl_avoid.end.x + 10.0
		if left_of_pl >= pad:
			x = minf(max_x, left_of_pl)
		elif right_of_pl <= max_x:
			x = right_of_pl
		else:
			x = pad
	x = clampf(x, pad, max_x)
	y = clampf(y, pad, max_y)
	return Vector2(roundf(x), roundf(y))


static func place_player_plate(
	st_sz: Vector2, p_sz: Vector2, rects: Dictionary, compact: bool
) -> Vector2:
	var pad: float = 8.0 if compact else 14.0
	var gap: float = 12.0 if compact else 20.0
	var pl_f: Rect2 = rects.get("pl", Rect2())
	var en_f: Rect2 = rects.get("en", Rect2())

	var right_of_pl: float = pl_f.end.x + gap if pl_f.size.x > 0.0 else st_sz.x * 0.5
	var max_x: float = maxf(pad, st_sz.x - p_sz.x - pad)
	var min_x: float = clampf(right_of_pl, pad, max_x)
	var x: float = min_x
	var min_y: float = minf(st_sz.y * 0.50 + 4.0, maxf(pad, st_sz.y - p_sz.y - pad))
	var max_y: float = maxf(min_y, st_sz.y - p_sz.y - pad)
	var y: float = max_y

	var pref_x: float = maxf(min_x, en_f.position.x - 10.0) if en_f.size.x > 0.0 else max_x
	var right_x: float = clampf(pref_x, min_x, max_x)
	if en_f.size.x <= 0.0 or not Rect2(Vector2(right_x, y), p_sz).intersects(en_f.grow(2.0)):
		x = right_x
	elif not Rect2(Vector2(max_x, y), p_sz).intersects(en_f.grow(2.0)):
		x = max_x
	elif Rect2(Vector2(x, y), p_sz).intersects(en_f.grow(4.0)):
		var right_of_en: float = en_f.end.x + 12.0
		x = right_of_en if right_of_en <= max_x else max_x
	x = clampf(x, min_x, max_x)
	y = clampf(y, min_y, max_y)
	return Vector2(roundf(x), roundf(y))
