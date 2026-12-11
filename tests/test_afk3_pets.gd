extends "res://tests/test_case.gd"

const HOME_SCENE: PackedScene = preload("res://screens/home.tscn")
const GOALS_SCENE: PackedScene = preload("res://screens/goals.tscn")


func test_creature_card_rarity_frames_and_stars() -> void:
	var rng := make_rng(301)
	for rar: int in range(1, 6):
		var p: Dictionary = GameData.make_summoned(rar, rng)
		p["stars"] = mini(AfkRules.max_stars(rar), AfkRules.start_stars(rar) + 1)
		var card: CreatureCard = load("res://ui/creature_card.tscn").instantiate() as CreatureCard
		add_child(card)
		card.bind(p)
		eq(card.get_rarity_frame_texture(), UiKit.rarity_frame(rar),
			"rarity %d uses matching kit frame" % rar)
		ok(card._rarity_frame.texture != null, "nine-patch frame texture assigned for r%d" % rar)
		eq(card._stars.get_filled_count(), AfkRules.stars_of(p),
			"card shows pet stars for r%d" % rar)
		card.free()


func test_home_team_slots_hero_pedestal_and_level_buttons() -> void:
	GameData.grant({"custard": 5000, "exp": 5000})
	var home: ScreenBase = HOME_SCENE.instantiate() as ScreenBase
	add_child(home)
	home.on_show()
	await _frames(3)

	var hero: HeroPanel = home.get_node("Content/HeroPanel") as HeroPanel
	ok(is_instance_valid(hero._pedestal), "hero panel mounts glowing pedestal")
	ok(is_instance_valid(hero._name_ribbon), "hero panel mounts gold name ribbon")
	ok(is_instance_valid(hero._level_plate), "hero panel mounts winged level plate")
	ok(not hero._cost_row.is_empty(), "level-up cost CurrencyRow shown")
	ok(not hero._level_up_btn.disabled, "level-up button enabled")
	ok(hero._level_up_multi_btn.visible, "multi level-up button visible")
	eq(home._team_slots.size(), 3, "three team slots")
	ok(is_instance_valid(home._team_slots[0]._portrait_rim), "team slot has kit portrait frame")
	eq(
		home._team_slots[0]._stars.get_filled_count(),
		AfkRules.stars_of(GameData.team_units()[0]),
		"team slot displays real pet stars",
	)
	home.free()


func test_quests_board_renders_and_claims_once() -> void:
	GameData.refresh_day()
	var q0: Dictionary = GameData.goals_state.daily.quests[0]
	q0["progress"] = int(q0["goal"])
	q0["claimed"] = false
	GameData.goals_state.publish(GameData)

	var goals: GoalsScreen = GOALS_SCENE.instantiate() as GoalsScreen
	add_child(goals)
	goals.on_show()
	await _frames(3)

	ok(is_instance_valid(goals._title_ribbon), "goals screen uses kit title ribbon")
	ok(is_instance_valid(goals.quests_panel._board), "quests sit on painted wooden board")
	var card0: GoalQuestCard = goals.quests_panel.cards[0]
	ok(card0.claim_button.visible, "completed quest claim button visible")
	var expected: Dictionary = GameData.daily_quests()[0]["reward"] as Dictionary
	var before: Dictionary = {}
	for id: String in AfkRules.CURRENCIES:
		before[id] = GameData.currency(id)
	card0.claim_button.pressed.emit()
	card0.claim_button.pressed.emit()
	await _frames(3)
	for id: String in AfkRules.CURRENCIES:
		eq(
			GameData.currency(id), int(before[id]) + int(expected.get(id, 0)),
			"quest board claim adds %s once" % id,
		)
	ok(not card0.claim_button.visible, "claim button hides after claim")
	UiFx.cancel_custard_flights()
	goals.free()


func _frames(count: int = 2) -> void:
	for _i in count:
		await get_tree().process_frame
