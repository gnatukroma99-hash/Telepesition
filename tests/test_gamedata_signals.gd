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


func test_summon_release_mutate_emit() -> void:
	_connect_all()
	var pets: Array[Dictionary] = GameData.summon("normal", 1)
	ok(not pets.is_empty(), "summon succeeded")
	eq(_roster_count, 1, "summon emits roster_changed")
	var child: Dictionary = pets[0]

	_clear_counts()
	GameData.grant({"crystal": GameData.MUTATE_COST})
	var mn: String = GameData.mutate_existing(child)
	ok(mn != "", "mutate_existing succeeded")
	eq(_roster_count, 1, "mutate_existing emits roster_changed")

	_clear_counts()
	GameData.grant({"exp": 5000, "custard": 5000})
	_clear_counts()
	GameData.level_up(int(child["uid"]), 3)
	ok(_custard_events.size() >= 1, "level_up spends custard (custard_changed)")
	_clear_counts()
	var refund: Dictionary = GameData.release(int(child["uid"]))
	ok(not refund.is_empty(), "release succeeded")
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


func test_apply_stage_result_emits() -> void:
	_connect_all()
	var campaign: Array = [0]
	var cb: Callable = func() -> void: campaign[0] += 1
	GameData.campaign_changed.connect(cb)
	var res: Dictionary = GameData.apply_stage_result(true, {})
	ok(bool(res["first_clear"]), "stage cleared")
	ok(int(res["reward"].get("custard", 0)) > 0, "the first clear pays custard")
	ok(_custard_events.size() >= 1, "apply_stage_result emits custard_changed")
	eq(int(campaign[0]), 1, "apply_stage_result emits campaign_changed")
	GameData.campaign_changed.disconnect(cb)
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
	GameData.summon("normal", 10)
	GameData.apply_stage_result(true, {})
	var roster_before: int = GameData.roster.size()
	ok(roster_before > GameData.START_FOUNDERS.size(), "progress modified before reset")

	_connect_all()
	GameData.reset_progress()
	eq(GameData.custard, int(AfkRules.START_WALLET["custard"]), "reset_progress restores custard")
	eq(GameData.roster.size(), GameData.START_FOUNDERS.size(), "reset_progress: starting roster")
	eq(GameData.team.size(), GameData.TEAM_SIZE, "reset_progress restores default team")
	eq(GameData.wins, 0, "reset_progress clears wins")
	eq(GameData.campaign_cleared(), 0, "reset_progress clears the Поход")
	eq(GameData.afk.summons, 0, "reset_progress clears summons")
	eq(GameData.currency("scroll"), int(AfkRules.START_WALLET["scroll"]), "starting scrolls")
	ok(FileAccess.file_exists(GameData.save_path), "reset_progress writes fresh save")

	eq(_custard_events.size(), 1, "reset_progress emits custard_changed")
	eq(_roster_count, 1, "reset_progress emits roster_changed")
	eq(_team_count, 1, "reset_progress emits team_changed")
	eq(_night_events.size(), 1, "reset_progress emits night_mode_changed")
	eq(_reset_count, 1, "reset_progress emits progress_reset")
	_disconnect_all()