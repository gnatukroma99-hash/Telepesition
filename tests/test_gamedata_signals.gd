extends "res://tests/test_case.gd"
## Unit tests for GameData signals and reset_progress().

var _custard_events: Array = []
var _roster_count: int = 0
var _team_count: int = 0
var _night_events: Array = []
var _reset_count: int = 0


func _connect_all() -> void:
	_clear_counts()
	GameData.custard_changed.connect(_on_custard)
	GameData.roster_changed.connect(_on_roster)
	GameData.team_changed.connect(_on_team)
	GameData.night_mode_changed.connect(_on_night)
	GameData.progress_reset.connect(_on_reset)


func _disconnect_all() -> void:
	if GameData.custard_changed.is_connected(_on_custard):
		GameData.custard_changed.disconnect(_on_custard)
	if GameData.roster_changed.is_connected(_on_roster):
		GameData.roster_changed.disconnect(_on_roster)
	if GameData.team_changed.is_connected(_on_team):
		GameData.team_changed.disconnect(_on_team)
	if GameData.night_mode_changed.is_connected(_on_night):
		GameData.night_mode_changed.disconnect(_on_night)
	if GameData.progress_reset.is_connected(_on_reset):
		GameData.progress_reset.disconnect(_on_reset)


func _clear_counts() -> void:
	_custard_events.clear()
	_roster_count = 0
	_team_count = 0
	_night_events.clear()
	_reset_count = 0


func _on_custard(value: int) -> void:
	_custard_events.append(value)


func _on_roster() -> void:
	_roster_count += 1


func _on_team() -> void:
	_team_count += 1


func _on_night(is_night: bool) -> void:
	_night_events.append(is_night)


func _on_reset() -> void:
	_reset_count += 1


func test_custard_and_night_setters() -> void:
	_connect_all()
	var prev_c: int = GameData.custard
	GameData.custard = prev_c + 25
	eq(_custard_events.size(), 1, "custard setter emits once")
	eq(int(_custard_events[0]), prev_c + 25, "custard_changed carries new value")
	GameData.custard = prev_c + 25
	eq(_custard_events.size(), 1, "setting same custard value does not re-emit")

	var prev_n: bool = GameData.night_mode
	GameData.night_mode = not prev_n
	eq(_night_events.size(), 1, "night_mode setter emits once")
	eq(bool(_night_events[0]), not prev_n, "night_mode_changed carries new bool")
	GameData.night_mode = prev_n
	_disconnect_all()


func test_breed_release_mutate_emit() -> void:
	_connect_all()
	var a: Dictionary = GameData.roster[0]
	var b: Dictionary = GameData.roster[1]
	var child: Dictionary = GameData.breed(a, b, false)
	ok(not child.is_empty(), "breed succeeded")
	ok(_custard_events.size() >= 1, "breed emits custard_changed")
	eq(_roster_count, 1, "breed emits roster_changed")

	_clear_counts()
	var mn: String = GameData.mutate_existing(child)
	ok(mn != "", "mutate_existing succeeded")
	ok(_custard_events.size() >= 1, "mutate_existing emits custard_changed")
	eq(_roster_count, 1, "mutate_existing emits roster_changed")

	_clear_counts()
	var refund: int = GameData.release(int(child["uid"]))
	ok(refund > 0, "release succeeded")
	ok(_custard_events.size() >= 1, "release emits custard_changed")
	eq(_roster_count, 1, "release emits roster_changed")
	_disconnect_all()


func test_team_mutators_emit() -> void:
	_connect_all()
	var member: int = int(GameData.team[0])
	ok(GameData.team_move(member, 1), "team_move succeeded")
	eq(_team_count, 1, "team_move emits team_changed")

	_clear_counts()
	ok(GameData.team_remove(member), "team_remove succeeded")
	eq(_team_count, 1, "team_remove emits team_changed")

	_clear_counts()
	ok(GameData.team_add(member), "team_add succeeded")
	eq(_team_count, 1, "team_add emits team_changed")

	_clear_counts()
	ok(not GameData.team_add(member), "duplicate team_add returns false")
	eq(_team_count, 0, "failed team_add does not emit")
	_disconnect_all()


func test_apply_battle_result_emits() -> void:
	_connect_all()
	var uids: Array = [int(GameData.team[0])]
	var res: Dictionary = GameData.apply_battle_result(true, uids, [12, 12], -1)
	ok(int(res["custard"]) > 0, "battle paid custard")
	ok(_custard_events.size() >= 1, "apply_battle_result emits custard_changed")
	eq(_roster_count, 1, "apply_battle_result emits roster_changed")
	_disconnect_all()


func test_new_game_and_load_game_emit() -> void:
	_connect_all()
	GameData.new_game()
	eq(_custard_events.size(), 1, "new_game emits custard_changed")
	eq(_roster_count, 1, "new_game emits roster_changed")
	eq(_team_count, 1, "new_game emits team_changed")
	eq(_night_events.size(), 1, "new_game emits night_mode_changed")

	_clear_counts()
	GameData.load_game()
	eq(_custard_events.size(), 1, "load_game emits custard_changed")
	eq(_roster_count, 1, "load_game emits roster_changed")
	eq(_team_count, 1, "load_game emits team_changed")
	eq(_night_events.size(), 1, "load_game emits night_mode_changed")
	_disconnect_all()


func test_reset_progress_resets_and_emits_all() -> void:
	GameData.custard = 999
	GameData.wins = 7
	GameData.bred = 4
	GameData.trials_done = [0, 1]
	GameData.pity_count = 12
	GameData.breed(GameData.roster[0], GameData.roster[1], false)
	var roster_before: int = GameData.roster.size()
	ok(roster_before > GameData.FOUNDERS.size(), "progress modified before reset")

	_connect_all()
	GameData.reset_progress()
	eq(GameData.custard, 600, "reset_progress restores custard")
	eq(GameData.roster.size(), GameData.FOUNDERS.size(), "reset_progress restores founders roster")
	eq(GameData.team.size(), GameData.TEAM_SIZE, "reset_progress restores default team")
	eq(GameData.wins, 0, "reset_progress clears wins")
	eq(GameData.bred, 0, "reset_progress clears bred")
	eq(GameData.trials_done.size(), 0, "reset_progress clears trials_done")
	eq(GameData.pity_count, 0, "reset_progress clears pity_count")
	ok(FileAccess.file_exists(GameData.save_path), "reset_progress writes fresh save")

	eq(_custard_events.size(), 1, "reset_progress emits custard_changed")
	eq(_roster_count, 1, "reset_progress emits roster_changed")
	eq(_team_count, 1, "reset_progress emits team_changed")
	eq(_night_events.size(), 1, "reset_progress emits night_mode_changed")
	eq(_reset_count, 1, "reset_progress emits progress_reset")
	_disconnect_all()
