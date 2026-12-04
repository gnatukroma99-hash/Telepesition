class_name YardActor
extends RefCounted
## Position is a fraction across an assigned lane. Neighbors can greet without crossing lanes.

enum State { IDLE, WALK, SIT, SLEEP, MEET, WAVE, PET }

var uid: int
var model: Node
var look_key: String
var display_name: String
var state: State = State.IDLE
var left: float = 0.0
var right: float = 1.0
var x: float = 0.5
var target: float = 0.5
var facing: float = 1.0
var remaining: float = 0.0
var pace: float = 1.0
var feet: Vector2
var feedback: YardPetFx
var sleep_clock: float = 0.0


func _init(id: int) -> void:
	uid = id


static func sleep_chance(phase: String) -> float:
	return 0.21 * float(HomeLife.SLEEP_WEIGHT[phase])


func set_lane(lo: float, hi: float) -> void:
	left = lo
	right = hi
	x = clampf(x, lo, hi)
	target = clampf(target, lo, hi)


func init_state(index: int, phase: String, rng: RandomNumberGenerator) -> void:
	pace = rng.randf_range(0.8, 1.15)
	x = lerpf(left, right, rng.randf_range(0.28, 0.72))
	target = x
	facing = 1.0 if index % 2 == 0 else -1.0
	var first: State = State.IDLE
	if index != 0:
		first = State.SLEEP if rng.randf() < sleep_chance(phase) else State.SIT
	enter(first, rng.randf_range(1.7, 5.0) if first != State.SLEEP else rng.randf_range(6.0, 13.0))


func enter(next: State, seconds: float) -> void:
	state = next
	remaining = seconds
	if next == State.SLEEP:
		sleep_clock = 0.0


func begin_walk(to: float, meeting: bool = false) -> void:
	target = clampf(to, left, right)
	if absf(target - x) > 0.001:
		facing = 1.0 if target > x else -1.0
	enter(State.MEET if meeting else State.WALK, 0.0)


func can_meet() -> bool:
	return state == State.IDLE or state == State.WALK


func advance(dt: float, speed: float, phase: String, rng: RandomNumberGenerator) -> void:
	if state == State.WALK or state == State.MEET:
		x = move_toward(x, target, speed * pace * dt)
		if is_equal_approx(x, target) and state == State.WALK:
			enter(State.SIT, rng.randf_range(1.6, 3.6))
		return
	if state == State.SLEEP:
		sleep_clock += dt
	remaining -= dt
	if remaining > 0.0:
		return
	match state:
		State.IDLE:
			var edge: float = right if x < (left + right) * 0.5 else left
			begin_walk(lerpf(x, edge, rng.randf_range(0.55, 1.0)))
		State.SIT:
			if rng.randf() < sleep_chance(phase):
				var weight: float = HomeLife.SLEEP_WEIGHT[phase]
				enter(State.SLEEP, rng.randf_range(4.0, 7.0) * sqrt(weight))
			else:
				enter(State.IDLE, rng.randf_range(0.8, 2.5))
		State.SLEEP, State.WAVE, State.PET:
			enter(State.IDLE, rng.randf_range(1.0, 3.2))
