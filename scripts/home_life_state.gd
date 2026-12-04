class_name HomeLifeState
extends RefCounted
## Device clock and persisted home rewards. Clock callables are replaceable in tests.

var read_hour: Callable = _device_hour
var read_unix: Callable = _device_unix
var read_day: Callable = HomeLife.today_key
var last_seen: int = 0
var pending_custard: int = 0


func phase_for(mode: String) -> String:
	return HomeLife.day_phase(int(read_hour.call())) if mode == "auto" else mode


func mark_seen() -> int:
	last_seen = int(read_unix.call())
	return last_seen


func record_return(team_units: Array) -> void:
	var previous: int = last_seen
	var now: int = mark_seen()
	if previous <= 0 or now - previous < HomeLife.OFFLINE_MIN_SEC:
		return
	var avg: float = _average_level(team_units)
	var cap: int = HomeLife.offline_custard(HomeLife.OFFLINE_CAP_SEC, avg)
	var earned: int = HomeLife.offline_custard(now - previous, avg)
	# Lowering the team level must not take back custard already offered.
	pending_custard = maxi(pending_custard, mini(cap, pending_custard + earned))


func take_pending_custard() -> int:
	var amount: int = pending_custard
	pending_custard = 0
	return amount


func pet(p: Dictionary, next_level_xp: int, grant_xp: Callable, save: Callable) -> int:
	if p.is_empty() or next_level_xp <= 0:
		return 0
	var today: String = str(read_day.call())
	if str(p.get("pet_day", "")) >= today:
		return 0
	var xp: int = HomeLife.pet_xp(next_level_xp)
	p["pet_day"] = today
	grant_xp.call(p, xp)
	save.call()
	return xp


static func _average_level(units: Array) -> float:
	if units.is_empty():
		return 1.0
	var total: float = 0.0
	for p: Dictionary in units:
		total += float(p.get("lvl", 1))
	return total / float(units.size())


static func _device_hour() -> int:
	return int(Time.get_time_dict_from_system()["hour"])


static func _device_unix() -> int:
	return int(Time.get_unix_time_from_system())
