extends "res://tests/test_case.gd"

const SCREEN: PackedScene = preload("res://screens/goals.tscn")


## Shared deterministic visual fixture for this suite and the C smoke / shot scenes.
static func seed_fixture(rich: bool = false, empty: bool = false) -> void:
	var seen: Array[String] = []
	var tiers: Dictionary = {}
	var supremes: Array[String] = []
	if not empty:
		for key in CollectionBook.combo_keys():
			var e: Array[int] = CollectionBook.combo_elements(key)
			if e[0] == e[1] or key == "0_1" or (rich and (e[0] + e[1]) % 4 != 3):
				seen.append(CollectionBook.combo_entry(key))
				tiers[key] = 0 if e[0] == e[1] else (e[0] + e[1]) % 4 + 1
				if rich and CollectionBook.has_supreme(key):
					seen.append(CollectionBook.supreme_entry(key + "_4"))
					supremes.append(key)
					tiers[key] = 4
		for i in (6 if rich else 0):
			seen.append(CollectionBook.mutation_entry(str(GameData.MUTATIONS[i]["id"])))
		for i in (5 if rich else 1):
			seen.append(CollectionBook.variant_entry(i))
	var unlocked: Array[String] = []
	if rich:
		unlocked.assign(["first_win", "first_summon"])
	var today: String = HomeLife.today_key()
	GameData.goals_state.from_dict({
		"book": {"seen": seen, "tiers": tiers, "supremes": supremes, "claimed": 0},
		"daily": {"day": today, "streak": 5, "best_streak": 5, "quests": [
			{"kind": "summon", "goal": 2, "progress": 1, "claimed": false},
			{"kind": "pet", "goal": 3, "progress": 3, "claimed": false},
			{"kind": "battle", "goal": 3, "progress": 3, "claimed": true},
		]},
		"unlocked": unlocked, "counters": {"pets": 5},
	})
	GameData.goals_state.unlocked.append_array(
		Achievements.newly_unlocked(GameData.achievement_stats(), GameData.unlocked_achievements())
	)
	GameData.goals_state.publish(GameData)


func test_shared_rewards_and_streak_week() -> void:
	var reward := CurrencyRow.new()
	reward.set_reward({"custard": 150, "crystal": 0})
	add_child(reward)
	ok(not (reward._slots["crystal"] as Control).visible, "zero currency is hidden")
	reward.set_reward({"custard": 150, "crystal": 20})
	var crys_box: HBoxContainer = reward._slots["crystal"] as HBoxContainer
	eq((crys_box.get_child(1) as Label).text, "+20", "crystal count")
	ok(crys_box.visible, "positive currency visible")
	var strip: StreakStrip = load("res://ui/goals/streak_strip.tscn").instantiate()
	strip.set_state(10, true)
	add_child(strip)
	eq(strip._days.size(), 7, "seven days")
	eq(strip._labels[0].text, "День 8", "current streak week")
	ok(strip._checks[0].visible and not strip._checks[2].visible, "past checked, today ready")
	strip.set_state(10, false)
	ok(strip._checks[2].visible and not strip._checks[3].visible, "claim checks only today")
	strip.free()
	reward.free()


func test_segments_quest_states_and_claim_once() -> void:
	seed_fixture()
	var screen: GoalsScreen = _screen()
	eq(screen.segment, 0, "opens on quests")
	eq(screen.segment_badges[0].count, 2, "quest plus gift badge")
	eq(screen.segment_badges[1].count, 1, "first collection milestone badge")
	var cards: Array[GoalQuestCard] = screen.quests_panel.cards
	ok(not cards[0].claim_button.visible, "incomplete quest has no claim")
	ok(cards[1].claim_button.visible, "complete quest claim")
	eq(cards[2].state_label.text, "Получено", "claimed quest check")
	var expected: Dictionary = GameData.daily_quests()[1]["reward"] as Dictionary
	var before: Dictionary = {}
	for id: String in AfkRules.CURRENCIES:
		before[id] = GameData.currency(id)
	cards[1].claim_button.pressed.emit()
	cards[1].claim_button.pressed.emit()
	await _frames()
	for id: String in AfkRules.CURRENCIES:
		eq(
			GameData.currency(id), int(before[id]) + int(expected.get(id, 0)),
			"UI double press adds %s once" % id,
		)
	ok(not cards[1].claim_button.visible, "claimed button disappears")
	eq(screen.segment_badges[0].count, 1, "badge drops after claim")
	screen.select_segment(2)
	screen.on_hide()
	screen.hide()
	screen.show()
	screen.on_show()
	eq(screen.segment, 2, "segment survives tab changes")
	UiFx.cancel_custard_flights()
	screen.free()


func test_book_triangle_tiers_and_milestone() -> void:
	seed_fixture(true)
	var screen: GoalsScreen = _screen()
	ok(screen.book_panel == null, "book is not built on quests")
	screen.select_segment(1)
	await _frames()
	var book: GoalsBookPanel = screen.book_panel
	eq(book.cells.size(), CollectionBook.SPECIES_COUNT, "60 species cells")
	eq(book.hybrid_cells.size(), CollectionBook.COMBO_COUNT, "55 hybrid cells")
	eq(book.supreme_cells.size(), CollectionBook.SUPREME_COUNT, "5 supreme cells")
	for cell in book.cells:
		ok(cell.custom_minimum_size.x >= 56 and cell.custom_minimum_size.y >= 56,
			"touch size " + cell.entry_id)
		if cell.discovered:
			ok(cell.portrait.material == null, "discovered portrait " + cell.entry_id)
		else:
			ok(cell.portrait.material != null, "silhouette " + cell.entry_id)
		if cell.best_tier > 0 and not cell.is_supreme_species:
			eq(cell.tier_label.text, BookSamples.ROMAN[cell.best_tier], "best tier")
	var previous: int = GameData.milestones_claimed()
	var expected_ms: Dictionary = GameData.resolve_reward(
		CollectionBook.milestone_reward(previous + 1)
	)
	var before_crys: int = GameData.currency("crystal")
	book.claim_button.pressed.emit()
	await _frames()
	eq(GameData.milestones_claimed(), previous + 1, "one milestone claimed")
	eq(
		GameData.currency("crystal"), before_crys + int(expected_ms.get("crystal", 0)),
		"first milestone crystals",
	)
	book.cells[1].pressed.emit()
	ok(screen.detail.visible, "cell opens its card")
	ok(screen.handle_back() and not screen.detail.visible, "back closes card first")
	eq(screen.segment, 1, "back from card stays in book")
	ok(screen.handle_back() and screen.segment == 0, "next back returns to quests")
	ok(book._lazy.is_stopped(), "hidden book stops lazy requests")
	UiFx.cancel_custard_flights()
	screen.free()


func test_achievements_and_nav_badge() -> void:
	seed_fixture(true)
	var screen: GoalsScreen = _screen()
	screen.select_segment(2)
	eq(screen.achievements_panel.cards.size(), Achievements.LIST.size(), "all achievements")
	for card in screen.achievements_panel.cards:
		eq(card.unlocked, card.achievement_id in GameData.unlocked_achievements(), "unlock state")
		if card.unlocked:
			eq(card.theme_type_variation, &"RarityPlateR4", "unlocked gold card")
	var nav: NavBar = load("res://ui/nav_bar.tscn").instantiate()
	add_child(nav)
	eq(nav.goals_badge.count, GameData.claimable_count(), "nav badge uses shared count")
	GameData.claim_daily_gift()
	eq(nav.goals_badge.count, GameData.claimable_count(), "nav listens to goals_changed")
	eq(nav._icons["goals"].texture, UiIcons.get_icon("tab_goals"), "new medal icon")
	GameData.custard += 7
	await _frames()
	eq(screen.achievements_panel.cards[-1].progress_bar.value, GameData.custard,
		"currency achievement progress follows income while open")
	nav.free()
	screen.free()


func test_compact_primary_actions_and_hidden_work() -> void:
	seed_fixture()
	var screen: GoalsScreen = _screen()
	screen.size = Vector2(948, 302)
	screen.set_compact(true)
	await _frames()
	for button in screen._buttons:
		ok(button.size.y >= 56, "compact segment target")
	for card in screen.quests_panel.cards:
		ok(card.claim_button.custom_minimum_size.y >= 56, "compact quest claim target")
	var before: int = screen.get_child_count()
	screen.on_hide()
	screen.hide()
	GameData.goals_changed.emit()
	await _frames()
	eq(screen.get_child_count(), before, "hidden tab does not build content")
	ok(screen.book_panel == null, "hidden changes never build book")
	screen.free()


func test_samples_are_stable_and_do_not_allocate_uids() -> void:
	var next_uid: int = GameData.next_uid
	var sample: Dictionary = BookSamples.creature("0_8", 4, true)
	eq(sample, BookSamples.creature("0_8", 4, true), "stable Supreme sample")
	eq(GameData.next_uid, next_uid, "book samples never allocate real ids")
	var pure: Dictionary = BookSamples.creature("0_0", 0)
	eq(pure["fur"], GameData.FOUNDERS[0]["fur"], "pure founder look")
	eq(pure["fur2"], GameData.FOUNDERS[0]["fur2"], "founder second colour")
	ok(BookSamples.recipe("0_8").find("призыв") != -1, "undiscovered uses summon wording")
	ok(BookSamples.recipe("0_8").find("Скрести") == -1, "no breeding wording in Pedia")


func _screen() -> GoalsScreen:
	var screen: GoalsScreen = SCREEN.instantiate()
	screen.theme = UiWindow.get_theme_for_mode(GameData.night_mode)
	add_child(screen)
	screen.size = Vector2(1200, 640)
	screen.on_show()
	return screen


func _frames() -> void:
	for i in 5:
		await get_tree().process_frame
