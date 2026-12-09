extends "res://__smoke/smoke_base.gd"
## AFK-1 economy smoke: claim the daily gift, level a pet x1 and xN, release a summoned pet,
## and claim a quest, checking TopBar, Home, HeroPanel and GoalsScreen end to end.


func _ready() -> void:
	await _run_economy_tests()
	GameData.new_game()
	var main: Control = await spawn_main()
	await frames(4)

	# 1. Claim the daily gift through the Goals tab
	main.call("_show_tab_internal", "goals", false, false)
	await frames(4)
	var goals: GoalsScreen = main.call("get_screen", "goals") as GoalsScreen
	check(GameData.daily_gift_ready(), "daily gift is ready on new game")
	var gift_rew: Dictionary = GameData.daily_gift()
	var before_gift: Dictionary = _snapshot_wallet()
	goals.quests_panel.gift_button.pressed.emit()
	await frames(4)
	check(not GameData.daily_gift_ready(), "daily gift marked claimed")
	for id: String in AfkRules.CURRENCIES:
		var add_v: int = int(gift_rew.get(id, 0))
		check(
			GameData.currency(id) == int(before_gift[id]) + add_v,
			"daily gift added %s once" % id,
		)

	# 2. Level a pet x1 and xN on Home
	main.call("_show_tab_internal", "home", false, false)
	await frames(4)
	var home: ScreenBase = main.call("get_screen", "home") as ScreenBase
	var hero: HeroPanel = home.get_node("Content/HeroPanel") as HeroPanel
	var starter: Dictionary = GameData.roster[0]
	var starter_uid: int = int(starter["uid"])
	home.select_uid(starter_uid)
	await frames(3)
	var power_before: int = GameData.team_power()
	hero._level_up_btn.pressed.emit()
	await frames(3)
	check(int(starter["lvl"]) == 2, "x1 level up reached level 2")
	check(GameData.team_power() > power_before, "team power increased after x1")
	var multi_n: int = GameData.affordable_levels(starter, 10)
	check(multi_n >= 2 and hero._level_up_multi_btn.visible, "xN button available")
	hero._level_up_multi_btn.pressed.emit()
	await frames(3)
	check(int(starter["lvl"]) == 2 + multi_n, "xN level up applied %d levels" % multi_n)
	check(
		home._team_power_lbl.text.find(CurrencyRow.format_amount(GameData.team_power())) != -1,
		"team card shows updated team power",
	)

	# 3. Release a summoned pet (and get full refund)
	var pulled: Array[Dictionary] = GameData.summon("normal", 1)
	check(pulled.size() == 1, "summoned a pet to release")
	var rel_uid: int = int(pulled[0]["uid"])
	GameData.level_up(rel_uid, 2)
	var rel_pet: Dictionary = GameData.get_by_uid(rel_uid)
	var expected_ref: Dictionary = GameData.release_refund(rel_pet)
	var before_rel: Dictionary = _snapshot_wallet()
	home.select_uid(rel_uid)
	await frames(3)
	home.open_release_dialog(rel_pet)
	check(
		home._release_dialog.dialog_text.find(HeroPanel.format_refund(expected_ref)) != -1,
		"release dialog text shows full refund",
	)
	home._release_dialog.confirmed.emit()
	await frames(4)
	check(GameData.get_by_uid(rel_uid).is_empty(), "released pet removed from roster")
	for id: String in AfkRules.CURRENCIES:
		var add_v: int = int(expected_ref.get(id, 0))
		check(
			GameData.currency(id) == int(before_rel[id]) + add_v,
			"release refunded %s" % id,
		)

	# 4. Complete and claim a daily quest
	var q0: Dictionary = GameData.goals_state.daily.quests[0]
	q0["progress"] = int(q0["goal"])
	q0["claimed"] = false
	GameData.goals_state.publish(GameData)
	main.call("_show_tab_internal", "goals", false, false)
	await frames(4)
	var q_rew: Dictionary = GameData.daily_quests()[0]["reward"] as Dictionary
	var before_q: Dictionary = _snapshot_wallet()
	goals.quests_panel.cards[0].claim_button.pressed.emit()
	await frames(4)
	for id: String in AfkRules.CURRENCIES:
		var add_v: int = int(q_rew.get(id, 0))
		check(
			GameData.currency(id) == int(before_q[id]) + add_v,
			"quest claim added %s once" % id,
		)

	await wait(1.4)
	var top_bar: TopBar = main.get("top_bar") as TopBar
	for id: String in AfkRules.CURRENCIES:
		check(
			top_bar.get_displayed_currency(id) == GameData.currency(id),
			"top bar synced %s" % id,
		)

	UiFx.cancel_custard_flights()
	main.queue_free()
	await frames(4)
	finish()


func _snapshot_wallet() -> Dictionary:
	var out: Dictionary = {}
	for id: String in AfkRules.CURRENCIES:
		out[id] = GameData.currency(id)
	return out


func _run_economy_tests() -> void:
	var suite: Node = load("res://tests/test_afk1_economy.gd").new()
	add_child(suite)
	for method: Dictionary in suite.get_method_list():
		var m_name: String = str(method["name"])
		if not m_name.begins_with("test_"):
			continue
		GameData.new_game()
		suite.get("fails").clear()
		await suite.call(m_name)
		var errors: PackedStringArray = suite.get("fails")
		check(errors.is_empty(), m_name + ": " + "; ".join(errors))
	suite.free()
