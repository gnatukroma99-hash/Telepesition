class_name RigOverlay2D
extends Node2D
## Unshaded 2D overlay child for TubbyRig: draws status effects (burn sparks,
## freeze ice/sparkles, stun orbiting stars, curse purple smoke) and KO dissolve
## stars without inheriting hit_flash.gdshader. Fixed pools, zero per-frame allocs.

const MAX_KO_STARS: int = 16
const MAX_FX: int = 12

var _status: String = ""
var _time: float = 0.0
var _anchor_off: Vector2 = Vector2.ZERO
var _head_bob: float = 0.0

var _ko_alive: int = 0
var _ko_pos: PackedVector2Array = PackedVector2Array()
var _ko_vel: PackedVector2Array = PackedVector2Array()
var _ko_life: PackedFloat32Array = PackedFloat32Array()
var _ko_max: PackedFloat32Array = PackedFloat32Array()
var _ko_sz: PackedFloat32Array = PackedFloat32Array()
var _ko_col: PackedColorArray = PackedColorArray()

var _fx_pos: PackedVector2Array = PackedVector2Array()
var _fx_vel: PackedVector2Array = PackedVector2Array()
var _fx_life: PackedFloat32Array = PackedFloat32Array()
var _fx_max: PackedFloat32Array = PackedFloat32Array()
var _fx_sz: PackedFloat32Array = PackedFloat32Array()
var _star_pts: PackedVector2Array = PackedVector2Array()
var _star_closed: PackedVector2Array = PackedVector2Array()
var _ring_pts: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	use_parent_material = false
	for arr in [_ko_pos, _ko_vel, _ko_life, _ko_max, _ko_sz, _ko_col]:
		arr.resize(MAX_KO_STARS)
	for arr in [_fx_pos, _fx_vel, _fx_life, _fx_max, _fx_sz]:
		arr.resize(MAX_FX)
	_ko_life.fill(0.0)
	_fx_life.fill(0.0)
	_star_pts.resize(8)
	_star_closed.resize(9)
	_ring_pts.resize(25)


func set_status(st: String) -> void:
	if _status == st:
		return
	_status = st
	_fx_life.fill(0.0)
	if st == "burn" or st == "curse" or st == "freeze":
		var cap: int = _fx_budget()
		for i in range(cap):
			_respawn_status_particle(i, true)
	queue_redraw()


func spawn_ko_stars(origin: Vector2, accent: Color) -> void:
	var n: int = mini(MAX_KO_STARS, maxi(8, GraphicsQuality.particle_count(16)))
	_ko_life.fill(0.0)
	for i in range(n):
		var ang: float = TAU * float(i) / float(n) + randf_range(-0.22, 0.22)
		_ko_pos[i] = origin + Vector2(randf_range(-42.0, 42.0), randf_range(-46.0, 52.0))
		_ko_vel[i] = Vector2(cos(ang) * randf_range(24.0, 62.0), randf_range(-88.0, -32.0))
		var ml: float = randf_range(0.55, 0.85)
		_ko_life[i] = ml
		_ko_max[i] = ml
		_ko_sz[i] = randf_range(7.0, 12.5)
		_ko_col[i] = ColorMix.mix(accent, Color("#fff7b2"), randf_range(0.35, 0.82))
	_ko_alive = n
	queue_redraw()


func clear_ko_stars() -> void:
	_ko_alive = 0
	_ko_life.fill(0.0)
	queue_redraw()


func step(dt: float, anchor_off: Vector2, head_bob: float) -> void:
	_anchor_off = anchor_off
	_head_bob = head_bob
	var dirty: bool = false
	if _status != "":
		_time += dt
		dirty = true
		if _status == "burn" or _status == "curse" or _status == "freeze":
			var cap: int = _fx_budget()
			for i in range(cap):
				_fx_life[i] -= dt
				if _fx_life[i] <= 0.0:
					_respawn_status_particle(i, false)
				else:
					var v: Vector2 = _fx_vel[i]
					if _status == "curse":
						v.x = sin(_time * 3.0 + float(i) * 1.4) * 18.0
					_fx_pos[i] = _fx_pos[i] + v * dt
	if _ko_alive > 0:
		dirty = true
		var live: int = 0
		for i in range(MAX_KO_STARS):
			if _ko_life[i] <= 0.0:
				continue
			_ko_life[i] -= dt
			if _ko_life[i] > 0.0:
				live += 1
				_ko_vel[i] = _ko_vel[i] * maxf(0.0, 1.0 - dt * 1.8)
				_ko_pos[i] = _ko_pos[i] + _ko_vel[i] * dt
		_ko_alive = live
	if dirty:
		queue_redraw()


func _fx_budget() -> int:
	return mini(MAX_FX, maxi(4, GraphicsQuality.particle_count(10)))


func _respawn_status_particle(i: int, prewarm: bool) -> void:
	if _status == "burn":
		_fx_pos[i] = Vector2(randf_range(-36.0, 36.0), randf_range(-10.0, 74.0))
		_fx_vel[i] = Vector2(randf_range(-16.0, 16.0), randf_range(-95.0, -55.0))
		_fx_max[i] = randf_range(0.45, 0.85)
		_fx_sz[i] = randf_range(3.5, 6.8)
	elif _status == "curse":
		_fx_pos[i] = Vector2(randf_range(-34.0, 34.0), randf_range(12.0, 82.0))
		_fx_vel[i] = Vector2(randf_range(-10.0, 10.0), randf_range(-52.0, -28.0))
		_fx_max[i] = randf_range(0.75, 1.25)
		_fx_sz[i] = randf_range(7.0, 13.5)
	else:
		_fx_pos[i] = Vector2(randf_range(-40.0, 40.0), randf_range(-55.0, 78.0))
		_fx_vel[i] = Vector2(0.0, randf_range(-8.0, 8.0))
		_fx_max[i] = randf_range(0.55, 1.05)
		_fx_sz[i] = randf_range(4.0, 7.5)
	_fx_life[i] = randf_range(0.05, _fx_max[i]) if prewarm else _fx_max[i]


func _draw() -> void:
	var cap: int = _fx_budget()
	if _status == "freeze":
		var base: Vector2 = _anchor_off + Vector2(0.0, 84.0)
		var ice_pts := PackedVector2Array([
			base + Vector2(-42, 8), base + Vector2(-34, -8), base + Vector2(-22, 6),
			base + Vector2(-8, -12), base + Vector2(6, 6), base + Vector2(24, -10),
			base + Vector2(36, 4), base + Vector2(44, 8),
		])
		draw_colored_polygon(ice_pts, Color(0.60, 0.90, 1.0, 0.42))
		draw_polyline(ice_pts, Color(0.88, 0.98, 1.0, 0.85), 2.0, true)
	elif _status == "stun":
		var hc := Vector2(0.0, -98.0 + _head_bob) + _anchor_off
		for k in range(25):
			var a: float = TAU * float(k) / 24.0
			_ring_pts[k] = hc + Vector2(cos(a) * 32.0, sin(a) * 10.5)
		draw_polyline(_ring_pts, Color(1.0, 0.88, 0.30, 0.42), 1.8, true)
		for i in range(3):
			var ang: float = _time * 3.8 + float(i) * (TAU / 3.0)
			var sp := hc + Vector2(cos(ang) * 32.0, sin(ang) * 10.5)
			var sc: float = 0.82 + 0.28 * (sin(ang) * 0.5 + 0.5)
			draw_circle(sp, 11.0 * sc, Color(1.0, 0.86, 0.25, 0.25))
			_draw_star4(sp, 10.5 * sc, Color("#ffe866"), Color("#3b1c5a"))
	if _status == "burn" or _status == "curse" or _status == "freeze":
		for i in range(cap):
			if _fx_life[i] <= 0.0:
				continue
			var u: float = clampf(_fx_life[i] / maxf(_fx_max[i], 0.01), 0.0, 1.0)
			var p: Vector2 = _fx_pos[i] + _anchor_off
			if _status == "burn":
				var r: float = _fx_sz[i] * (0.45 + 0.65 * u)
				draw_circle(p, r * 1.75, Color(1.0, 0.36, 0.08, u * 0.50))
				draw_circle(p, r * 0.95, Color(1.0, 0.92, 0.42, u * 0.96))
			elif _status == "curse":
				var fade: float = sin(u * PI)
				var r: float = _fx_sz[i] * (1.30 - 0.32 * u)
				draw_circle(p, r, Color(0.28, 0.08, 0.52, fade * 0.62))
				draw_circle(p + Vector2(-2, -2), r * 0.62, Color(0.78, 0.38, 1.0, fade * 0.58))
			else:
				var twk: float = sin(u * PI)
				_draw_star4(
					p, _fx_sz[i] * twk,
					Color(0.85, 0.98, 1.0, twk * 0.92), Color(0.32, 0.72, 0.98, twk * 0.7)
				)
	if _ko_alive > 0:
		for i in range(MAX_KO_STARS):
			if _ko_life[i] <= 0.0:
				continue
			var u: float = clampf(_ko_life[i] / maxf(_ko_max[i], 0.01), 0.0, 1.0)
			var c: Color = _ko_col[i]
			c.a = clampf(u * 1.25, 0.0, 1.0)
			var sr: float = _ko_sz[i] * (0.45 + 0.55 * u)
			draw_circle(_ko_pos[i], sr * 1.25, Color(1.0, 0.90, 0.45, c.a * 0.32))
			_draw_star4(_ko_pos[i], sr, c, Color(0.45, 0.25, 0.08, c.a * 0.85))


func _draw_star4(center: Vector2, rad: float, fill: Color, ol: Color) -> void:
	if rad < 0.8:
		return
	for k in range(8):
		var a: float = float(k) * PI * 0.25
		var rr: float = rad if k % 2 == 0 else rad * 0.38
		var pt := center + Vector2(cos(a) * rr, sin(a) * rr)
		_star_pts[k] = pt
		_star_closed[k] = pt
	_star_closed[8] = _star_pts[0]
	draw_colored_polygon(_star_pts, fill)
	draw_polyline(_star_closed, ol, 1.1, true)
