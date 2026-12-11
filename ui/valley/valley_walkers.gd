class_name ValleyWalkers
extends Control
## Up to 10 pets walking along the cobblestone paths of the Valley (R01):
## team first, then strongest of the roster; walk, pause, turn, sit, hop; depth-scaled and
## Y-sorted; tapping a pet makes it hop with a floating heart. Drawn in a single custom pass
## using baked Portraits (zero extra child nodes, zero per-frame allocations -> 60 FPS on phones).

signal pet_tapped(uid: int)

enum State { WALK, PAUSE, SIT, HOP }

const PORTRAIT_PX: int = 96
const BASE_PET_FRAC: float = 0.068
const HEART_POOL: int = 12

var _plate: Rect2 = Rect2()
var _walkers: Array[Dictionary] = []
var _order: Array[int] = []
var _hearts: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _shadow_tex: GradientTexture2D
var _heart_tex: Texture2D
var _clock: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_rng.seed = 314159
	_shadow_tex = _build_shadow()
	_heart_tex = UiIcons.get_icon("heart")
	if not Portraits.portrait_ready.is_connected(_on_portrait_ready):
		Portraits.portrait_ready.connect(_on_portrait_ready)
	for _i in range(HEART_POOL):
		_hearts.append({"life": 0.0, "max_life": 0.85, "uv": Vector2.ZERO, "rise": 0.0})


func _exit_tree() -> void:
	if Portraits.portrait_ready.is_connected(_on_portrait_ready):
		Portraits.portrait_ready.disconnect(_on_portrait_ready)


func set_plate_rect(rect: Rect2) -> void:
	_plate = rect
	queue_redraw()


func sync_roster() -> void:
	var pets: Array[Dictionary] = ValleyRules.walker_pets(GameData.roster, GameData.team)
	var by_uid: Dictionary = {}
	for w: Dictionary in _walkers:
		by_uid[int(w["uid"])] = w

	var next: Array[Dictionary] = []
	for i in range(pets.size()):
		var p: Dictionary = pets[i]
		var uid: int = int(p.get("uid", -1))
		var w: Dictionary
		if by_uid.has(uid):
			w = by_uid[uid] as Dictionary
			w["pet"] = p
		else:
			w = _make_walker(p, i)
		_refresh_walker_texture(w)
		next.append(w)

	_walkers = next
	_order.clear()
	for i in range(_walkers.size()):
		_order.append(i)
	queue_redraw()


func walker_count() -> int:
	return _walkers.size()


func walker_uvs() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for w: Dictionary in _walkers:
		out.append(w["uv"] as Vector2)
	return out


func step(dt: float) -> void:
	_clock += dt
	for w: Dictionary in _walkers:
		_step_walker(w, dt)
	for h: Dictionary in _hearts:
		var life: float = float(h["life"])
		if life > 0.0:
			h["life"] = maxf(0.0, life - dt)
			h["rise"] = float(h["rise"]) + dt * 42.0
	if not _walkers.is_empty():
		_sort_order()
		queue_redraw()


## Hit-tests walking pets front-to-back; if hit, triggers hop + heart and returns pet uid (-1 none).
func try_tap(local_pos: Vector2) -> int:
	if _plate.size.x <= 4.0 or _walkers.is_empty():
		return -1
	_sort_order()
	for idx_i in range(_order.size() - 1, -1, -1):
		var w: Dictionary = _walkers[_order[idx_i]]
		var box: Rect2 = _walker_screen_rect(w)
		if box.grow(10.0).has_point(local_pos):
			_trigger_hop(w, true)
			var uid: int = int(w["uid"])
			pet_tapped.emit(uid)
			return uid
	return -1


func _make_walker(p: Dictionary, slot: int) -> Dictionary:
	# Spread walkers evenly across all 4 cobblestone paths (left, right-Arena, temple, foreground).
	var path_order: Array[int] = [0, 1, 3, 2, 1, 0, 3, 1, 0, 2]
	var frac_order: Array[float] = [0.22, 0.72, 0.48, 0.55, 0.42, 0.62, 0.78, 0.90, 0.84, 0.25]
	var path_idx: int = path_order[slot % path_order.size()]
	var length: float = maxf(0.05, ValleyRules.path_length(path_idx))
	var start_frac: float = frac_order[slot % frac_order.size()]
	var dist: float = start_frac * length
	var sample: Dictionary = ValleyRules.sample_path(path_idx, dist)
	var dir_sign: float = 1.0 if (slot % 2 == 0) else -1.0
	var dir_v: Vector2 = (sample["dir"] as Vector2) * dir_sign
	return {
		"uid": int(p.get("uid", -1)),
		"pet": p,
		"tex": null,
		"path": path_idx,
		"length": length,
		"dist": dist,
		"dir_sign": dir_sign,
		"facing": -1.0 if dir_v.x < -0.05 else 1.0,
		"uv": sample["pos"] as Vector2,
		"speed": _rng.randf_range(0.032, 0.048),
		"state": State.WALK if (slot % 4 != 2) else State.PAUSE,
		"state_t": _rng.randf_range(1.6, 4.2),
		"bob_phase": _rng.randf_range(0.0, TAU),
		"hop_t": 0.0,
		"hop_dur": 0.45,
	}


func _step_walker(w: Dictionary, dt: float) -> void:
	var st: int = int(w["state"])
	w["state_t"] = float(w["state_t"]) - dt
	if st == State.HOP:
		var ht: float = float(w["hop_t"]) + dt / maxf(0.1, float(w["hop_dur"]))
		w["hop_t"] = ht
		if ht >= 1.0:
			w["hop_t"] = 0.0
			w["state"] = State.WALK
			w["state_t"] = _rng.randf_range(2.2, 5.0)
		return
	if st == State.WALK:
		var spd: float = float(w["speed"])
		var dist: float = float(w["dist"]) + float(w["dir_sign"]) * spd * dt
		var length: float = float(w["length"])
		if dist <= 0.0:
			dist = 0.0
			w["dir_sign"] = 1.0
			w["state"] = State.PAUSE
			w["state_t"] = _rng.randf_range(0.9, 2.2)
		elif dist >= length:
			dist = length
			w["dir_sign"] = -1.0
			w["state"] = State.PAUSE
			w["state_t"] = _rng.randf_range(0.9, 2.2)
		w["dist"] = dist
		var sample: Dictionary = ValleyRules.sample_path(int(w["path"]), dist)
		w["uv"] = sample["pos"] as Vector2
		var dv: Vector2 = (sample["dir"] as Vector2) * float(w["dir_sign"])
		if absf(dv.x) > 0.08:
			w["facing"] = -1.0 if dv.x < 0.0 else 1.0
		w["bob_phase"] = fmod(float(w["bob_phase"]) + dt * 9.5, TAU)
		if float(w["state_t"]) <= 0.0:
			var roll: float = _rng.randf()
			if roll < 0.42:
				w["state"] = State.PAUSE
				w["state_t"] = _rng.randf_range(1.0, 2.5)
			elif roll < 0.72:
				w["state"] = State.SIT
				w["state_t"] = _rng.randf_range(2.0, 4.0)
			else:
				_trigger_hop(w, false)
	elif float(w["state_t"]) <= 0.0:
		if st == State.PAUSE and _rng.randf() < 0.35:
			w["dir_sign"] = -float(w["dir_sign"])
			w["facing"] = -float(w["facing"])
		w["state"] = State.WALK
		w["state_t"] = _rng.randf_range(2.6, 6.2)


func _trigger_hop(w: Dictionary, with_heart: bool) -> void:
	w["state"] = State.HOP
	w["hop_t"] = 0.0
	w["hop_dur"] = 0.46 if with_heart else 0.38
	w["state_t"] = 0.5
	if with_heart:
		_spawn_heart(w["uv"] as Vector2)
		Sfx.play("pet")


func _spawn_heart(uv: Vector2) -> void:
	for h: Dictionary in _hearts:
		if float(h["life"]) <= 0.0:
			h["life"] = 0.85
			h["max_life"] = 0.85
			h["uv"] = uv
			h["rise"] = 0.0
			return


func _sort_order() -> void:
	# Insertion sort on <= 10 elements: zero allocations!
	for i in range(1, _order.size()):
		var key_i: int = _order[i]
		var key_y: float = (_walkers[key_i]["uv"] as Vector2).y
		var j: int = i - 1
		while j >= 0 and (_walkers[_order[j]]["uv"] as Vector2).y > key_y:
			_order[j + 1] = _order[j]
			j -= 1
		_order[j + 1] = key_i


func _walker_screen_rect(w: Dictionary) -> Rect2:
	var uv: Vector2 = w["uv"] as Vector2
	var foot: Vector2 = _plate.position + uv * _plate.size
	var px: float = _plate.size.x * BASE_PET_FRAC * ValleyRules.depth_scale(uv.y)
	return Rect2(foot.x - px * 0.5, foot.y - px * 0.92, px, px)


func _draw() -> void:
	if _plate.size.x <= 4.0:
		return
	for idx: int in _order:
		_draw_walker(_walkers[idx])
	if _heart_tex != null:
		for h: Dictionary in _hearts:
			var life: float = float(h["life"])
			if life <= 0.0:
				continue
			var u: float = clampf(life / float(h["max_life"]), 0.0, 1.0)
			var uv: Vector2 = h["uv"] as Vector2
			var foot: Vector2 = _plate.position + uv * _plate.size
			var px: float = _plate.size.x * BASE_PET_FRAC * ValleyRules.depth_scale(uv.y)
			var h_sz: float = maxf(18.0, px * 0.34)
			var hp: Vector2 = Vector2(foot.x, foot.y - px * 1.02 - float(h["rise"]))
			draw_texture_rect(
				_heart_tex, Rect2(hp - Vector2(h_sz * 0.5, h_sz * 0.5), Vector2(h_sz, h_sz)),
				false, Color(1.0, 1.0, 1.0, minf(1.0, u * 1.5))
			)


func _draw_walker(w: Dictionary) -> void:
	var uv: Vector2 = w["uv"] as Vector2
	var foot: Vector2 = _plate.position + uv * _plate.size
	var px: float = _plate.size.x * BASE_PET_FRAC * ValleyRules.depth_scale(uv.y)
	var st: int = int(w["state"])

	var hop_y: float = 0.0
	var tilt: float = 0.0
	var sx: float = 1.0
	var sy: float = 1.0
	if st == State.WALK:
		var bp: float = float(w["bob_phase"])
		hop_y = absf(sin(bp)) * px * 0.11
		tilt = sin(bp) * 0.10
		sy = 1.0 + absf(sin(bp)) * 0.05
		sx = 1.0 / sy
	elif st == State.SIT:
		sx = 1.10
		sy = 0.84
		hop_y = -px * 0.05
	elif st == State.HOP:
		var ht: float = clampf(float(w["hop_t"]), 0.0, 1.0)
		var arc: float = sin(ht * PI)
		hop_y = arc * px * 0.42
		sy = 1.0 + arc * 0.14 - (1.0 - arc) * 0.08
		sx = 1.0 / sy
	else:
		var br: float = sin(_clock * 2.6 + float(w["bob_phase"])) * 0.025
		sy = 1.0 + br
		sx = 1.0 - br

	# Ground shadow ellipse under feet
	if _shadow_tex != null:
		var sh_k: float = clampf(1.0 - hop_y / maxf(px, 1.0), 0.55, 1.0)
		var sw: float = px * 0.62 * sh_k
		var sh: float = px * 0.22 * sh_k
		draw_texture_rect(
			_shadow_tex, Rect2(foot.x - sw * 0.5, foot.y - sh * 0.45, sw, sh),
			false, Color(0.08, 0.12, 0.06, 0.44 * sh_k)
		)

	var tex: Texture2D = w["tex"] as Texture2D
	if tex == null:
		return
	var face: float = float(w["facing"])
	var pivot := Vector2(foot.x, foot.y - hop_y)
	draw_set_transform(pivot, tilt, Vector2(sx * face, sy))
	draw_texture_rect(tex, Rect2(-px * 0.5, -px * 0.94, px, px), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _refresh_walker_texture(w: Dictionary) -> void:
	var p: Dictionary = w["pet"] as Dictionary
	var tex: Texture2D = Portraits.get_portrait(p, PORTRAIT_PX)
	if tex != null:
		w["tex"] = tex
	elif w["tex"] == null:
		w["tex"] = UiIcons.element(int(p.get("e1", 0)))


func _on_portrait_ready(_key: String) -> void:
	var changed: bool = false
	for w: Dictionary in _walkers:
		var p: Dictionary = w["pet"] as Dictionary
		var tex: Texture2D = Portraits.get_portrait(p, PORTRAIT_PX)
		if tex != null and w["tex"] != tex:
			w["tex"] = tex
			changed = true
	if changed:
		queue_redraw()


func _build_shadow() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.60, 1.0])
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.48), Color(1, 1, 1, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 48
	tex.height = 48
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex
