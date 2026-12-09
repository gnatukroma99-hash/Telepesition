extends "res://tests/test_case.gd"
## AFK-1 Campaign (Поход), Auto Battle, Speed x3 Lock, Chest Dialog & Battle Result tests.

const MAP_SCENE: PackedScene = preload("res://ui/campaign/campaign_map.tscn")
const CHEST_SCENE: PackedScene = preload("res://ui/chest/chest_dialog.tscn")
const RESULT_SCENE: PackedScene = preload("res://ui/battle_result.tscn")


func _make_map() -> CampaignMap:
	var m: CampaignMap = MAP_SCENE.instantiate() as CampaignMap
	add_child(m)
	m.size = Vector2(1240.0, 680.0)
	return m


func test_map_binds_every_chapter_and_stage_card() -> void:
	GameData.afk.cleared = CampaignRules.TOTAL - 1
	var m: CampaignMap = _make_map()
	await get_tree().process_frame
	for ch in range(1, CampaignRules.CHAPTERS + 1):
		m.show_chapter(ch)
		eq(m.get_viewed_chapter(), ch, "map shows chapter %d" % ch)
		eq(m.path_view.stage_count(), CampaignRules.PER_CHAPTER, "chapter %d has 20 nodes" % ch)
		var expected_bg: bool = not CampaignRules.chapter_backdrop(ch).is_empty()
		eq(m._backdrop.visible, expected_bg, "chapter %d backdrop visibility" % ch)

	# Active stage card check on fresh progress (stage 1-1)
	GameData.new_game()
	m.jump_to_current()
	await get_tree().process_frame
	eq(m.get_viewed_chapter(), 1, "jumps back to chapter 1")
	ok(m.can_start_fight(), "can start fight with default 3-pet team")
	ok(m.stage_card._fight_btn.text.find("1-1") != -1, "fight button shows 1-1")
	ok(m.stage_card._power_lbl.text.find("Сила команды") != -1, "stage card shows team power")
	ok(not m.stage_card._reward_row.is_empty(), "stage card shows first-clear reward")
	ok(CoachTarget.find(get_tree(), "fight") != null, "CoachTarget 'fight' tagged")
	ok(CoachTarget.find(get_tree(), "chest") != null, "CoachTarget 'chest' tagged")
	m.queue_free()


func test_campaign_battle_win_and_loss_apply_stage_result() -> void:
	Settings.set_graphics_3d(false)
	GameData.afk.auto_battle = false
	var arena := BattleArena.new()
	add_child(arena)
	arena.init_arena(null)
	await get_tree().process_frame

	# Win scenario: boost player unit so it wins stage 1-1 quickly
	var pl_units: Array = GameData.team_units()
	pl_units[0]["lvl"] = 30
	var en_units: Array = GameData.campaign_enemies(0)
	var before_cleared: int = GameData.campaign_cleared()
	arena.start_battle(pl_units, en_units, false, 0)
	arena._finish_battle(true)
	var t0: int = Time.get_ticks_msec()
	while not arena.over and Time.get_ticks_msec() - t0 < 5000:
		await get_tree().process_frame
	eq(GameData.campaign_cleared(), before_cleared + 1, "win advances campaign_cleared")
	ok(bool(arena.last_result.get("won", false)), "last_result records win")
	ok(bool(arena.last_result.get("first_clear", false)), "last_result records first_clear")
	ok(not (arena.last_result.get("reward", {}) as Dictionary).is_empty(), "win grants reward")

	# Loss scenario: does not advance campaign_cleared
	var after_win: int = GameData.campaign_cleared()
	arena.start_battle(pl_units, GameData.campaign_enemies(after_win), false, after_win)
	arena._finish_battle(false)
	t0 = Time.get_ticks_msec()
	while not arena.over and Time.get_ticks_msec() - t0 < 5000:
		await get_tree().process_frame
	eq(GameData.campaign_cleared(), after_win, "loss does not advance campaign_cleared")
	ok(not bool(arena.last_result.get("won", true)), "last_result records loss")
	arena.queue_free()


func test_auto_plays_turns_and_speed_x3_lock() -> void:
	Settings.set_graphics_3d(false)
	var saved_spd: int = Settings.battle_speed
	Settings.set_battle_speed(1)
	GameData.afk.cleared = 10
	GameData.afk.auto_battle = true

	var arena := BattleArena.new()
	add_child(arena)
	arena.init_arena(null)
	await get_tree().process_frame

	# x3 locked before 40 cleared stages
	eq(arena.effective_battle_speed(), 1, "starts at x1")
	arena.cycle_battle_speed()
	eq(arena.effective_battle_speed(), 2, "cycles 1 -> 2")
	arena.cycle_battle_speed()
	eq(arena.effective_battle_speed(), 1, "x3 locked before 40 cleared: cycles 2 -> 1")
	ok(arena._speed_hint_lbl.visible, "shows x3 unlock hint when locked")

	# Unlock x3 at 40 cleared stages
	GameData.afk.cleared = CampaignRules.SPEED3_AT
	arena.cycle_battle_speed()
	eq(arena.effective_battle_speed(), 2, "cycles 1 -> 2 when unlocked")
	arena.cycle_battle_speed()
	eq(arena.effective_battle_speed(), 3, "cycles 2 -> 3 at 40 cleared")
	arena.cycle_battle_speed()
	eq(arena.effective_battle_speed(), 1, "cycles 3 -> 1")

	# Auto battle plays a turn by itself
	Settings.set_battle_speed(2)
	var pl_units: Array = GameData.team_units()
	var en_units: Array = GameData.campaign_enemies(0)
	arena.start_battle(pl_units, en_units, false, 0)
	var hp_en_0: int = int(arena.en_team[0]["hp"])
	var hp_pl_0: int = int(arena.pl_team[0]["hp"])
	var saw_busy: bool = false
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000:
		if arena.busy:
			saw_busy = true
		if (
			int(arena.en_team[0]["hp"]) < hp_en_0
			or int(arena.pl_team[0]["hp"]) < hp_pl_0
			or arena.over
		):
			break
		await get_tree().process_frame
	ok(saw_busy or arena.over, "auto battle triggers turn automatically")
	ok(
		int(arena.en_team[0]["hp"]) < hp_en_0
		or int(arena.pl_team[0]["hp"]) < hp_pl_0
		or arena.over,
		"auto battle resolves damage on its own"
	)

	arena.abort_battle()
	arena.queue_free()
	Settings.set_battle_speed(saved_spd)


func test_chest_dialog_claim_and_fast_loot() -> void:
	var dlg: ChestDialog = CHEST_SCENE.instantiate() as ChestDialog
	add_child(dlg)
	await get_tree().process_frame
	dlg.open_dialog()
	ok(dlg.visible, "chest dialog opens")
	ok(not dlg._claim_btn.disabled, "new game has 1h chest loot to claim")

	var got_rewards: Array = []
	dlg.claimed.connect(func(r: Dictionary, _o: Vector2) -> void: got_rewards.append(r))

	var cust_before: int = GameData.currency("custard")
	var exp_before: int = GameData.currency("exp")
	dlg._claim_btn.pressed.emit()
	eq(got_rewards.size(), 1, "claim emits claimed signal")
	ok(GameData.currency("custard") > cust_before, "claim adds custard")
	ok(GameData.currency("exp") > exp_before, "claim adds exp")
	ok(dlg._claim_btn.disabled, "claim button disabled right after emptying")
	eq(dlg._claim_btn.text, "Пока пусто", "empty chest button reads Пока пусто")

	# Free fast loot
	ok(not dlg._fast_btn.disabled, "free fast loot enabled")
	ok(dlg._fast_btn.text.find("Бесплатно") != -1, "free fast loot says Бесплатно")
	var cust_mid: int = GameData.currency("custard")
	dlg._fast_btn.pressed.emit()
	eq(got_rewards.size(), 2, "fast loot emits claimed signal")
	ok(GameData.currency("custard") > cust_mid, "fast loot grants 2h custard")
	ok(dlg._fast_btn.text.find("50") != -1, "second fast loot costs 50 crystals")

	ok(dlg.handle_back(), "handle_back closes chest dialog")
	ok(not dlg.visible, "chest dialog hidden after handle_back")
	dlg.queue_free()


func test_battle_result_buttons_win_loss_and_chapter_done() -> void:
	var card: BattleResult = RESULT_SCENE.instantiate() as BattleResult
	add_child(card)
	await get_tree().process_frame

	var events: Array[String] = []
	card.next_stage_pressed.connect(func() -> void: events.append("next"))
	card.again_pressed.connect(func() -> void: events.append("again"))
	card.home_pressed.connect(func() -> void: events.append("home"))
	card.back_pressed.connect(func() -> void: events.append("map"))

	# Win with chapter_done
	card.bind({
		"won": true,
		"is_practice": false,
		"result": {
			"won": true, "stage": 19, "label": "1-20", "first_clear": true,
			"reward": {"custard": 180, "exp": 200, "crystal": 40, "scroll": 1, "star_scroll": 1},
			"chapter_done": true, "next_label": "2-1",
			"stars": 3, "star_flags": [true, true, true], "en_count": 3,
		},
	})
	card.finish_animations()
	ok(card._next_btn.visible, "win shows Next button")
	ok(card._next_btn.text.find("2-1") != -1, "Next button shows 2-1")
	ok(card._map_btn.visible, "win shows Map button")
	ok(not card._upgrade_btn.visible, "win hides Upgrade button")
	ok(card._chapter_banner.visible, "chapter_done banner visible")
	ok(card._chapter_lbl.text.find("Цветочный лес") != -1, "banner names chapter 2")
	card._next_btn.pressed.emit()
	card._map_btn.pressed.emit()

	# Loss
	card.bind({
		"won": false,
		"is_practice": false,
		"result": {
			"won": false, "stage": 20, "label": "2-1", "first_clear": false,
			"reward": {}, "chapter_done": false, "next_label": "2-1",
			"stars": 0, "star_flags": [false, false, false], "en_count": 3,
		},
	})
	ok(card._loss_hint_lbl.visible, "loss shows upgrade hint")
	ok(card._upgrade_btn.visible, "loss shows Upgrade button")
	ok(card._again_btn.visible, "loss shows Again button")
	ok(card._map_btn.visible, "loss shows Map button")
	ok(not card._next_btn.visible, "loss hides Next button")
	card._upgrade_btn.pressed.emit()
	card._again_btn.pressed.emit()

	eq(events, ["next", "map", "home", "again"], "all battle result buttons emit right signals")
	ok(card._team_row.visible, "battle result shows team pets showcase")
	card.queue_free()


func test_2d_battle_backdrop_chapters_and_practice() -> void:
	var saved_3d: bool = Settings.graphics_3d
	Settings.set_graphics_3d(false)
	GameData.afk.auto_battle = false
	var arena := BattleArena.new()
	add_child(arena)
	arena.init_arena(null)
	await get_tree().process_frame

	var pl_units: Array = GameData.team_units()
	# Chapter 1 (stage 0) has painted backdrop
	arena.start_battle(pl_units, GameData.campaign_enemies(0), false, 0)
	var bg: ArenaBackdrop2D = arena.stage_host.get_node_or_null(
		BattleArenaView.BACKDROP_2D
	) as ArenaBackdrop2D
	ok(bg != null and bg.has_chapter_backdrop(), "2D chapter 1 Поход shows painted backdrop")

	# Chapter 9 (stage 160) has no painted backdrop -> procedural sky
	arena.start_battle(pl_units, GameData.campaign_enemies(160), false, 160)
	ok(bg != null and not bg.has_chapter_backdrop(), "2D chapter 9 keeps procedural sky")

	# Practice battle keeps procedural sky
	arena.start_battle(pl_units, GameData.campaign_enemies(0), true, 0)
	ok(bg != null and not bg.has_chapter_backdrop(), "2D practice battle keeps procedural sky")

	arena.abort_battle()
	arena.queue_free()
	Settings.set_graphics_3d(saved_3d)
