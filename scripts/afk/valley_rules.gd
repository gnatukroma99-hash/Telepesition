class_name ValleyRules
extends RefCounted
## The Valley, the main screen (AFK-3, R01): the painted plate (16:9) and its buildings as entries.
## Places are in plate UV (0..1 of the picture's width and height). "tab" = the screen a building
## opens ("" = no entry yet: the Arena becomes the Турнир in AFK-4). Coach target of a building:
## "valley_" + id. The geometry may be tuned to the picture; ids, tabs and titles are the contract.

const PLATE_ASPECT: float = 16.0 / 9.0
const PLATES: Dictionary = {
	"day": "res://assets/afk/valley/day.jpg",
	"night": "res://assets/afk/valley/night.jpg",
	"winter": "res://assets/afk/valley/winter.jpg",
}
const BUILDINGS: Array[Dictionary] = [
	{
		"id": "summon", "tab": "summon", "title": "Портал призыва",
		"rect": Rect2(0.066, 0.201, 0.191, 0.389), "ribbon": Vector2(0.164, 0.628),
	},
	{
		"id": "supremes", "tab": "supremes", "title": "Храм Высших лег",
		"rect": Rect2(0.531, 0.097, 0.184, 0.320), "ribbon": Vector2(0.609, 0.447),
	},
	{
		"id": "campaign", "tab": "campaign", "title": "Поход",
		"rect": Rect2(0.852, 0.194, 0.133, 0.208), "ribbon": Vector2(0.897, 0.329),
	},
	{
		"id": "arena", "tab": "", "title": "Арена",
		"rect": Rect2(0.719, 0.382, 0.211, 0.264), "ribbon": Vector2(0.822, 0.675),
	},
	{
		"id": "home", "tab": "home", "title": "Супердом",
		"rect": Rect2(0.297, 0.479, 0.328, 0.354), "ribbon": Vector2(0.426, 0.854),
	},
	{
		"id": "goals", "tab": "goals", "title": "Доска заданий",
		"rect": Rect2(0.797, 0.715, 0.137, 0.208), "ribbon": Vector2(0.858, 0.944),
	},
]
## The idle chest stands right of the Супердом door (R01): its centre and width in plate UV.
const CHEST_AT: Vector2 = Vector2(0.609, 0.778)
const CHEST_WIDTH: float = 0.13
## Winter picture in these months (the night picture wins at night).
const WINTER_MONTHS: Array[int] = [12, 1, 2]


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
