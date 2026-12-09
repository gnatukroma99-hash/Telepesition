class_name HomeLifeState
extends RefCounted
## Device clock and the last visit. Clock callables are replaceable in tests. (AFK: the idle chest
## replaced the offline custard; a return only measures how long the player was away.)

var read_hour: Callable = _device_hour
var read_unix: Callable = _device_unix
var read_day: Callable = HomeLife.today_key
var last_seen: int = 0
## Seconds between the previous visit and the latest return (0 on a first launch or when the clock
## moved back).
var away_sec: int = 0


func phase_for(mode: String) -> String:
	return HomeLife.day_phase(int(read_hour.call())) if mode == "auto" else mode


func mark_seen() -> int:
	last_seen = int(read_unix.call())
	return last_seen


func record_return() -> void:
	var previous: int = last_seen
	var now: int = mark_seen()
	away_sec = maxi(0, now - previous) if previous > 0 else 0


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


static func _device_hour() -> int:
	return int(Time.get_time_dict_from_system()["hour"])


static func _device_unix() -> int:
	return int(Time.get_unix_time_from_system())
