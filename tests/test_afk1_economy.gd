extends "res://tests/test_case.gd"

const TOP_BAR_SCENE: PackedScene = preload("res://ui/top_bar.tscn")
const HOME_SCENE: PackedScene = preload("res://screens/home.tscn")
const GOALS_SCENE: PackedScene = preload("res://screens/goals.tscn")
const DAILY_GIFT_SCENE: PackedScene = preload("res://ui/daily_gift_dialog.tscn")
const TOAST_SCENE: PackedScene = preload("res://ui/achievement_toast.tscn")


func test_top_bar_follows_currency_changed_and_star_scroll_visibility() -> void:
	var bar: TopBar = TOP_BAR_SCENE.instantiate() as TopBar
	add_child(bar)
	await _frames(2)
	eq(bar.get_displayed_custard(), GameData.currency("custard"), "initial custard")
	eq(bar.get_displayed_currency("exp"), GameData.currency("exp"), "initial exp")
	eq(bar.get_displayed_currency("scroll"), GameData.currency("scroll"), "initial scroll")
	eq(bar.get_displayed_currency("crystal"), GameData.currency("crystal"), "initial crystal")
	var star_chip: PanelContainer = bar._chips["star_scroll"] as PanelContainer
	ok(not star_chip.visible, "star scroll pill hidden at zero")

	GameData.grant({"exp": 350, "scroll": 3, "crystal": 75, "star_scroll": 2})
	await get_tree().create_timer(0.6).timeout
	eq(bar.get_displayed_currency("exp"), GameData.currency("exp"), "exp follows currency_changed")
	eq(
		bar.get_displayed_currency("scroll"), GameData.currency("scroll"),
		"scroll follows currency_changed",
	)
	eq(
		bar.get_displayed_currency("crystal"), GameData.currency("crystal"),
		"crystal follows currency_changed",
	)
	eq(
		bar.get_displayed_currency("star_scroll"), GameData.currency("star_scroll"),
		"star_scroll follows currency_changed",
	)
	ok(star_chip.visible, "star scroll pill visible when > 0")

	GameData.spend({"star_scroll": GameData.currency("star_scroll")})
	await get_tree().create_timer(0.6).timeout
	ok(not star_chip.visible, "star scroll pill hides again at zero")

	bar.set_compact(true)
	GameData.grant({"exp": 15000})
	bar.refresh_all(false)
	var exp_lbl: Label = bar._labels["exp"] as Label
	eq(
		exp_lbl.text, CurrencyRow.format_amount(GameData.currency("exp"), true),
		"compact bar uses short number format",
	)
	bar.free()


func test_hero_panel_level_up_prices_multi_and_cap_state() -> void:
	var home: ScreenBase = HOME_SCENE.instantiate() as ScreenBase
	add_child(home)
	home.on_show()
	await _frames(3)
	var hero: HeroPanel = home.get_node("Content/HeroPanel") as HeroPanel
	var pet: Dictionary = GameData.roster[0]
	var uid: int = int(pet["uid"])
	home.select_uid(uid)
	await _frames(3)

	var cap: int = GameData.level_cap(pet)
	eq(hero._level_lbl.text, "Ур. 1 / %d" % cap, "level and cap label")
	eq(hero._power_lbl.text, "Сила %s" % CurrencyRow.format_amount(GameData.power(pet)), "power")
	ok(not hero._cost_row.is_empty(), "level-up price CurrencyRow populated")
	ok(not hero._level_up_btn.disabled, "can afford 1 level with starter wallet")
	var aff10: int = GameData.affordable_levels(pet, 10)
	ok(aff10 >= 2, "starter wallet affords multiple levels")
	ok(hero._level_up_multi_btn.visible, "multi-level button shown when N >= 2")
	eq(hero._level_up_multi_btn.text, "Улучшить ×%d" % aff10, "multi button shows exact N")
	ok(not hero._cap_box.visible, "cap banner hidden below cap")

	var before_lvl: int = int(pet["lvl"])
	var before_pwr: int = GameData.power(pet)
	var card_count_before: int = home._card_pool.size()
	hero._level_up_btn.pressed.emit()
	await _frames(2)
	eq(int(pet["lvl"]), before_lvl + 1, "x1 level up increments by 1")
	ok(GameData.power(pet) > before_pwr, "power increases on level up")
	eq(home._card_pool.size(), card_count_before, "roster pool not rebuilt on level up")
	var card_lvl_text: String = ""
	for card: CreatureCard in home._card_pool:
		if card.uid == uid:
			card_lvl_text = card._level_lbl.text
	eq(card_lvl_text, "Ур. %d" % (before_lvl + 1), "roster card level label updated in place")

	var n_multi: int = GameData.affordable_levels(pet, 10)
	var lvl_before_multi: int = int(pet["lvl"])
	hero._level_up_multi_btn.pressed.emit()
	await _frames(2)
	eq(int(pet["lvl"]), lvl_before_multi + n_multi, "xN button raises by N levels")

	pet["lvl"] = cap
	home.select_uid(uid)
	hero.bind(pet, 0, GameData.roster.size(), false)
	await _frames(2)
	eq(hero._level_lbl.text, "Ур. %d / %d" % [cap, cap], "cap level text")
	ok(hero._cap_box.visible and not hero._upgrade_row.visible, "cap state replaces upgrade row")
	home.free()


func test_release_refund_text_and_mutate_crystal_cost() -> void:
	var refund_text: String = HeroPanel.format_refund({
		"exp": 1250, "custard": 980, "crystal": 5,
	})
	eq(refund_text, "Вернётся 1 250 опыта, 980 пузи-крема и 5 кристаллов", "full 3-part refund")
	eq(HeroPanel.format_refund({"crystal": 2}), "Вернётся 2 кристалла", "single crystal refund")

	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var extra: Dictionary = GameData.make_summoned(2, rng)
	GameData.roster.append(extra)
	GameData.roster_changed.emit()
	var uid: int = int(extra["uid"])
	GameData.level_up(uid, 3)

	var home: ScreenBase = HOME_SCENE.instantiate() as ScreenBase
	add_child(home)
	home.on_show()
	home.select_uid(uid)
	await _frames(3)
	home.open_release_dialog(extra)
	var expected_txt: String = HeroPanel.format_refund(GameData.release_refund(extra))
	ok(home._release_dialog.dialog_text.find(expected_txt) != -1, "release dialog shows full refund")
	home._release_dialog.hide()

	GameData.spend({"crystal": GameData.currency("crystal")})
	home.open_mutate_dialog(uid)
	await _frames(2)
	var dlg: MutateDialog = home.get_node("ModalLayer/MutateDialog") as MutateDialog
	ok(dlg._confirm_btn.disabled, "mutate disabled when crystals are 0")
	GameData.grant({"crystal": GameData.MUTATE_COST})
	dlg.refresh_state()
	ok(not dlg._confirm_btn.disabled, "mutate enabled with crystal cost")
	eq(dlg._cost_row.get_child(4).visible, true, "mutate CurrencyRow displays crystal slot")
	home.free()


func test_goals_rewards_rows_toast_and_claim_once() -> void:
	GameData.refresh_day()
	var gift_dlg: DailyGiftDialog = DAILY_GIFT_SCENE.instantiate() as DailyGiftDialog
	add_child(gift_dlg)
	await _frames(1)
	gift_dlg.refresh()
	ok(not gift_dlg._reward.is_empty(), "daily gift dialog shows resolved reward")
	gift_dlg.free()

	var toast: AchievementToast = TOAST_SCENE.instantiate() as AchievementToast
	add_child(toast)
	toast.enqueue("first_win")
	toast.enqueue("first_summon")
	toast.enqueue("flawless")
	await _frames(3)
	eq(toast._title.text, "Новые достижения: 3", "burst toast collapses")
	var expected_crystals: int = (
		int(GameData.resolve_reward(Achievements.reward("first_win")).get("crystal", 0))
		+ int(GameData.resolve_reward(Achievements.reward("first_summon")).get("crystal", 0))
		+ int(GameData.resolve_reward(Achievements.reward("flawless")).get("crystal", 0))
	)
	var crys_slot: HBoxContainer = toast._reward._slots["crystal"] as HBoxContainer
	var crys_lbl: Label = crys_slot.get_child(1) as Label
	eq(crys_lbl.text, "+" + CurrencyRow.format_amount(expected_crystals), "toast sums crystals")
	toast.clear()
	toast.free()

	var q0: Dictionary = GameData.goals_state.daily.quests[0]
	q0["progress"] = int(q0["goal"])
	q0["claimed"] = false
	GameData.goals_state.publish(GameData)

	var goals: GoalsScreen = GOALS_SCENE.instantiate() as GoalsScreen
	add_child(goals)
	goals.on_show()
	await _frames(3)
	var card0: GoalQuestCard = goals.quests_panel.cards[0]
	ok(not card0.reward_line.is_empty(), "quest card CurrencyRow populated")
	var expected_rew: Dictionary = GameData.daily_quests()[0]["reward"] as Dictionary
	var before_wallet: Dictionary = {}
	for id: String in AfkRules.CURRENCIES:
		before_wallet[id] = GameData.currency(id)
	card0.claim_button.pressed.emit()
	card0.claim_button.pressed.emit()
	await _frames(3)
	for id: String in AfkRules.CURRENCIES:
		var delta: int = int(expected_rew.get(id, 0))
		eq(
			GameData.currency(id), int(before_wallet[id]) + delta,
			"claim quest adds %s exactly once" % id,
		)
	UiFx.cancel_custard_flights()
	goals.free()


func _frames(count: int = 2) -> void:
	for _i in count:
		await get_tree().process_frame
