class_name ValleyRules
extends RefCounted
## The Valley, the main screen (AFK-3, R01): the painted plate (16:9) and its buildings as entries.
## Places are in plate UV (0..1 of the picture's width and height). "tab" = the screen a building
## opens ("" = no entry yet: the Arena becomes the Турнир in AFK-4). Coach target of a building:
## "valley_" + id. The geometry may be tuned to the picture; ids, tabs and titles are the contract.

const PLATE_ASPECT: float = 16.0 / 9.0
const WALKER_CAP: int = 10
const DEFAULT_PAN: Vector2 = Vector2(0.0, 0.08)
const PLATES: Dictionary = {
	"day": "res://assets/afk/valley/day.jpg",
	"night": "res://assets/afk/valley/night.jpg",
	"winter": "res://assets/afk/valley/winter.jpg",
}
const BUILDINGS: Array[Dictionary] = [
	{
		"id": "summon", "tab": "summon", "title": "Портал призыва",
		"rect": Rect2(0.066, 0.201, 0.191, 0.389), "ribbon": Vector2(0.164, 0.622),
	},
	{
		"id": "supremes", "tab": "supremes", "title": "Храм Высших лег",
		"rect": Rect2(0.531, 0.097, 0.184, 0.320), "ribbon": Vector2(0.612, 0.440),
	},
	{
		"id": "campaign", "tab": "campaign", "title": "Поход",
		"rect": Rect2(0.852, 0.194, 0.133, 0.208), "ribbon": Vector2(0.896, 0.326),
	},
	{
		"id": "arena", "tab": "", "title": "Арена",
		"rect": Rect2(0.719, 0.382, 0.211, 0.264), "ribbon": Vector2(0.822, 0.675),
	},
	{
		"id": "home", "tab": "home", "title": "Супердом",
		"rect": Rect2(0.297, 0.479, 0.328, 0.354), "ribbon": Vector2(0.426, 0.852),
	},
	{
		"id": "goals", "tab": "goals", "title": "Доска заданий",
		"rect": Rect2(0.797, 0.715, 0.137, 0.208), "ribbon": Vector2(0.862, 0.935),
	},
]
## The idle chest stands right of the Супердом door (R01): its centre and width in plate UV.
const CHEST_AT: Vector2 = Vector2(0.606, 0.772)
const CHEST_WIDTH: float = 0.125
## Winter picture in these months (the night picture wins at night).
const WINTER_MONTHS: Array[int] = [12, 1, 2]
## Cobblestone walking polylines traced on the valley plates (plate UV, 0..1).
const WALK_PATHS: Array = [
	# 0: Portal steps -> SW cobblestone curve -> front road -> Супердом door
	[
		Vector2(0.215, 0.600), Vector2(0.242, 0.652), Vector2(0.205, 0.718),
		Vector2(0.190, 0.790), Vector2(0.228, 0.862), Vector2(0.320, 0.918),
		Vector2(0.425, 0.928), Vector2(0.468, 0.880), Vector2(0.465, 0.822),
	],
	# 1: Супердом door -> bottom road -> SE curve -> Arena entrance
	[
		Vector2(0.465, 0.822), Vector2(0.478, 0.895), Vector2(0.555, 0.932),
		Vector2(0.665, 0.916), Vector2(0.742, 0.860), Vector2(0.748, 0.790),
		Vector2(0.708, 0.728), Vector2(0.722, 0.680), Vector2(0.770, 0.646),
	],
	# 2: Winding stone trail behind Супердом up to the Temple steps
	[
		Vector2(0.585, 0.560), Vector2(0.598, 0.522), Vector2(0.562, 0.484),
		Vector2(0.562, 0.448), Vector2(0.590, 0.415),
	],
	# 3: Full foreground cobblestone promenade
	[
		Vector2(0.194, 0.775), Vector2(0.232, 0.868), Vector2(0.345, 0.925),
		Vector2(0.485, 0.934), Vector2(0.635, 0.924), Vector2(0.735, 0.868),
		Vector2(0.750, 0.792),
	],
]
## Warm windows & lanterns on the night plate (plate UV) for soft twinkling halos.
const NIGHT_LIGHTS: Array[Vector2] = [
	Vector2(0.196, 0.525), Vector2(0.175, 0.375), Vector2(0.207, 0.665),
	Vector2(0.272, 0.578), Vector2(0.354, 0.715), Vector2(0.533, 0.646),
	Vector2(0.463, 0.728), Vector2(0.625, 0.170), Vector2(0.610, 0.348),
	Vector2(0.780, 0.590), Vector2(0.848, 0.548), Vector2(0.805, 0.792),
	Vector2(0.924, 0.818),
]


static func variant(night: bool, month: int) -> String:
	if night:
		return "night"
	return "winter" if month in WINTER_MONTHS else "day"


static func plate_path(night: bool, month: int) -> String:
	return str(PLATES[variant(night, month)])


static func building(id: String) -> Dictionary:
	for b: Dictionary in BUILDINGS:
		if str(b["id"]) == id:
			return b
	return {}


## Buildings that open a screen (in BUILDINGS order).
static func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b: Dictionary in BUILDINGS:
		if str(b["tab"]) != "":
			out.append(b)
	return out


static func coach_id(building_id: String) -> String:
	return "valley_" + building_id


## Where the plate lies on a viewport of `view` size, covering it (no empty edges): the picture's
## rect. `pan` (-1..1 per axis) slides it inside the overflow, 0 = centred.
static func cover_rect(view: Vector2, pan: Vector2 = Vector2.ZERO) -> Rect2:
	if view.x <= 0.0 or view.y <= 0.0:
		return Rect2()
	var size: Vector2 = Vector2(view.x, view.x / PLATE_ASPECT)
	if size.y < view.y:
		size = Vector2(view.y * PLATE_ASPECT, view.y)
	var over: Vector2 = size - view
	var p: Vector2 = pan.clamp(-Vector2.ONE, Vector2.ONE)
	return Rect2(-over * 0.5 * (Vector2.ONE + p), size)


## Total UV length of a walking path polyline.
static func path_length(path_idx: int) -> float:
	if path_idx < 0 or path_idx >= WALK_PATHS.size():
		return 0.0
	var pts: Array = WALK_PATHS[path_idx]
	var total: float = 0.0
	for i in range(pts.size() - 1):
		total += (pts[i] as Vector2).distance_to(pts[i + 1] as Vector2)
	return total


## Position and tangent direction along path `path_idx` at arc distance `dist` in plate UV.
static func sample_path(path_idx: int, dist: float) -> Dictionary:
	if path_idx < 0 or path_idx >= WALK_PATHS.size():
		return {"pos": Vector2(0.465, 0.85), "dir": Vector2.RIGHT}
	var pts: Array = WALK_PATHS[path_idx]
	if pts.size() < 2:
		return {"pos": pts[0] as Vector2, "dir": Vector2.RIGHT}
	var rem: float = maxf(0.0, dist)
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg: float = a.distance_to(b)
		if seg <= 0.0001:
			continue
		if rem <= seg or i == pts.size() - 2:
			var t: float = clampf(rem / seg, 0.0, 1.0)
			return {"pos": a.lerp(b, t), "dir": (b - a) / seg}
		rem -= seg
	var last_a: Vector2 = pts[pts.size() - 2]
	var last_b: Vector2 = pts[pts.size() - 1]
	return {"pos": last_b, "dir": (last_b - last_a).normalized()}


## Perspective scale for a pet standing at plate UV y (smaller up the hill, bigger in front).
static func depth_scale(uv_y: float) -> float:
	var u: float = clampf((uv_y - 0.40) / 0.54, 0.0, 1.0)
	return lerpf(0.62, 1.12, u)


## Up to WALKER_CAP pets for the Valley: team first (in team order), then strongest of the roster.
static func walker_pets(roster: Array, team: Array, cap: int = WALKER_CAP) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var used: Dictionary = {}
	var by_uid: Dictionary = {}
	for p_v in roster:
		var p: Dictionary = p_v
		by_uid[int(p.get("uid", -1))] = p
	for uid_v in team:
		var uid: int = int(uid_v)
		if by_uid.has(uid) and not used.has(uid):
			out.append(by_uid[uid] as Dictionary)
			used[uid] = true
			if out.size() >= cap:
				return out
	var rest: Array[Dictionary] = []
	for p_v in roster:
		var p: Dictionary = p_v
		var uid: int = int(p.get("uid", -1))
		if not used.has(uid):
			rest.append(p)
	rest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: int = GameData.power(a)
		var pb: int = GameData.power(b)
		if pa != pb:
			return pa > pb
		return int(a.get("uid", 0)) < int(b.get("uid", 0))
	)
	for p: Dictionary in rest:
		if out.size() >= cap:
			break
		out.append(p)
	return out
