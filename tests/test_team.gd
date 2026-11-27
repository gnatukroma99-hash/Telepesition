extends "res://tests/test_case.gd"
## Team slots (3, order = who fights first) and releasing creatures.


func _outsider() -> Dictionary:
	for p in GameData.roster:
		if not GameData.is_in_team(int(p["uid"])):
			return p
	return {}


func test_team_slots() -> void:
	eq(GameData.TEAM_SIZE, 3, "three slots")
	eq(GameData.team.size(), 3, "a new game starts with a full team")
	var outsider: int = int(_outsider()["uid"])
	ok(not GameData.team_add(outsider), "a full team refuses a 4th")
	var first: int = int(GameData.team[0])
	ok(not GameData.team_add(first), "no duplicates")
	ok(not GameData.team_add(999999), "unknown uid refused")
	ok(GameData.team_remove(first), "remove works")
	ok(not GameData.is_in_team(first), "removed")
	ok(GameData.team_add(outsider), "a free slot accepts")
	eq(int(GameData.team[GameData.team.size() - 1]), outsider, "added to the end")
	ok(GameData.team_move(outsider, -1), "move earlier")
	eq(int(GameData.team[GameData.team.size() - 2]), outsider, "one step earlier")
	ok(not GameData.team_move(int(GameData.team[0]), -1), "the first can't move earlier")
	var last: int = int(GameData.team[GameData.team.size() - 1])
	ok(not GameData.team_move(last, 1), "the last can't move later")
	var units: Array = GameData.team_units()
	eq(units.size(), GameData.team.size(), "team_units size")
	for i in units.size():
		eq(int(units[i]["uid"]), int(GameData.team[i]), "team_units order %d" % i)


func test_hybrids_can_join() -> void:
	GameData.custard = 1000
	var child: Dictionary = GameData.breed(GameData.roster[0], GameData.roster[1], false)
	GameData.team_remove(int(GameData.team[0]))
	ok(GameData.team_add(int(child["uid"])), "a bred hybrid can join the team")


func test_release_rules() -> void:
	var member: int = int(GameData.team[0])
	ok(not GameData.can_release(member), "a team member can't be released")
	eq(GameData.release(member), 0, "release refused")
	var outsider: Dictionary = _outsider()
	var uid: int = int(outsider["uid"])
	ok(GameData.can_release(uid), "an outsider can be released")
	var refund: int = GameData.release_refund(outsider)
	var c0: int = GameData.custard
	var n: int = GameData.roster.size()
	eq(GameData.release(uid), refund, "release returns the refund")
	eq(GameData.custard, c0 + refund, "refund paid")
	eq(GameData.roster.size(), n - 1, "creature removed")
	ok(GameData.get_by_uid(uid).is_empty(), "uid gone")


func test_release_repairs_lab_and_keeps_last() -> void:
	var lab_uid: int = -1
	for u in GameData.lab_pair:
		if not GameData.is_in_team(int(u)):
			lab_uid = int(u)
	ok(lab_uid != -1, "a lab creature outside the team exists")
	if lab_uid != -1:
		ok(GameData.release(lab_uid) > 0, "lab creature released")
		ok(int(GameData.lab_pair[0]) != int(GameData.lab_pair[1]), "lab pair distinct")
		for u in GameData.lab_pair:
			ok(not GameData.get_by_uid(int(u)).is_empty(), "lab slot points to a creature")
	GameData.team.clear()
	while GameData.roster.size() > 1:
		GameData.roster.pop_back()
	ok(not GameData.can_release(int(GameData.roster[0]["uid"])), "the last one stays")


func test_refund_grows_with_rarity() -> void:
	var last: int = 0
	for r: int in [1, 2, 3, 4, 5]:
		var p: Dictionary = (GameData.roster[0] as Dictionary).duplicate(true)
		p["rar"] = r
		var refund: int = GameData.release_refund(p)
		ok(refund > last, "refund for rarity %d (%d) > %d" % [r, refund, last])
		last = refund
