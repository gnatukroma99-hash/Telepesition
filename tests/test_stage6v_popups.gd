extends "res://tests/test_case.gd"

const MAIN: PackedScene = preload("res://scenes/Main.tscn")
const RESULT: PackedScene = preload("res://ui/battle_result.tscn")
const TOAST: PackedScene = preload("res://ui/achievement_toast.tscn")
const LADDER: PackedScene = preload("res://ui/trials_panel.tscn")
const REVEAL: PackedScene = preload("res://ui/reveal_overlay.tscn")

var _today: String = "2040-02-10"
var _old_day: Callable


func test_star_flags_captions_and_skip() -> void:
	var card: BattleResult = RESULT.instantiate()
	add_child(card)
	card.bind({"won": true, "result": {
		"stars": 2, "star_flags": [true, false, true], "en_count": 1,
	}})
	card.finish_animations()
	eq(card._star_icons[0].texture, UiIcons.get_icon("star"), "win earned")
	eq(card._star_icons[1].texture, UiIcons.get_icon("star_empty"), "loss of fighter stays empty")
	eq(card._star_icons[2].texture, UiIcons.get_icon("star"), "speed earned independently")
	eq(card._star_labels[2].text, "За 4 хода", "boss caption")
	eq(card._tweens.size(), 0, "skip stops the complete animation sequence")
	card.bind({"won": false, "result": {"star_flags": [false, false, false]}})
	card.finish_animations()
	for icon in card._star_icons:
		eq(icon.texture, UiIcons.get_icon("star_empty"), "defeat earns no stars")
	card.queue_free()
	await get_tree().process_frame


func test_practice_hides_stars_and_best() -> void:
	var card: BattleResult = RESULT.instantiate()
	add_child(card)
	card.bind({"won": true, "is_practice": true, "result": {
		"star_flags": [true, true, true], "best_stars": 3, "new_best": true,
	}})
	ok(not card._stars_box.visible and not card._best_row.visible, "practice has no stars")
	card.queue_free()
	await get_tree().process_frame


func test_trial_record_and_ladder_refresh() -> void:
	var summary: Dictionary = {"turns": 2, "pl_lost": 0, "pl_count": 3, "en_count": 1}
	var result: Dictionary = GameData.apply_battle_result(true, [], [1], 0, summary)
	var card: BattleResult = RESULT.instantiate()
	add_child(card)
	card.bind({"won": true, "result": result})
	card.finish_animations()
	ok(card._best_row.visible and card._record_lbl.visible, "new trial best announced")
	for icon in card._best_icons:
		eq(icon.texture, UiIcons.get_icon("star"), "best result has three stars")
	var ladder: TrialsPanel = LADDER.instantiate()
	add_child(ladder)
	ladder.open_panel()
	for icon in ladder._trial_rows[0]._star_icons:
		eq(icon.texture, UiIcons.get_icon("star"), "ladder reads the saved best")
	result = GameData.apply_battle_result(true, [], [1], 0)
	card.bind({"won": true, "result": result})
	card.finish_animations()
	ok(not card._record_lbl.visible, "slower repeat is not a new record")
	ladder.refresh()
	eq(GameData.trial_stars(0), 3, "repeat preserves best")
	ladder.queue_free()
	card.queue_free()
	UiFx.cancel_custard_flights()
	await get_tree().process_frame


func test_toast_queue_collapse_and_dismiss() -> void:
	var toast: AchievementToast = TOAST.instantiate()
	add_child(toast)
	toast.enqueue("first_win")
	toast.enqueue("first_hybrid")
	await get_tree().process_frame
	await get_tree().process_frame
	eq(toast._name.text, "Первая победа", "first plaque")
	ok(toast._card.size.y < 160.0, "first plaque settles to its text height")
	eq(toast._queue.size(), 1, "two arrivals queue separately")
	toast.dismiss()
	eq(toast._name.text, "Первый гибрид", "dismiss advances queue")
	toast.clear()
	for id: String in ["first_win", "first_hybrid", "flawless"]:
		toast.enqueue(id)
	await get_tree().process_frame
	await get_tree().process_frame
	eq(toast._title.text, "Новые достижения: 3", "same-frame burst collapses")
	eq(toast._reward.text, "+100 пузи-крема", "burst sums actual awards")
	eq(toast._queue.size(), 0, "single aggregate plaque")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	toast._on_tap(tap)
	ok(not toast._card.visible, "tap dismisses")
	toast.queue_free()
	await get_tree().process_frame


func test_toast_pause_safe_margins_and_input() -> void:
	var toast: AchievementToast = TOAST.instantiate()
	add_child(toast)
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	toast.size = Vector2(900, 480)
	toast.set_safe_margins(Vector4i(80, 20, 60, 10))
	toast.set_top_edge(90.0)
	toast.set_compact(true)
	toast.enqueue("first_win")
	await get_tree().process_frame
	await get_tree().process_frame
	toast.set_paused(true)
	ok(not toast._tween.is_running(), "app pause stops the toast clock")
	toast._set_reveal(1.0)
	var rect: Rect2 = toast._card.get_rect()
	ok(rect.position.x >= 80.0 and rect.end.x <= 840.0, "inside horizontal safe margins")
	ok(rect.position.y >= 90.0, "below top bar")
	eq(toast.mouse_filter, Control.MOUSE_FILTER_IGNORE, "outside plaque passes input through")
	toast.set_paused(false)
	ok(toast._tween.is_running(), "resume continues the same plaque")
	toast.clear()
	toast.queue_free()
	await get_tree().process_frame


func test_first_launch_minute_rollover_and_back_claim() -> void:
	_clock()
	GameData.life_state.last_seen = 0
	var main: Control = MAIN.instantiate()
	add_child(main)
	await get_tree().process_frame
	ok(not main.daily_gift_dialog.visible, "first launch does not interrupt Home")
	ok(GameData.daily_gift_ready(), "first gift waits in Goals")
	ok(main.get_screen("goals") != null, "goals registration preserved")
	_today = "2040-02-11"
	main._day_clock.timeout.emit()
	ok(main.daily_gift_dialog.visible, "minute clock opens the next day")
	var before: int = GameData.custard
	var amount: int = int(GameData.daily_gift()["custard"])
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(not main.daily_gift_dialog.visible and not main.quit_dialog.visible, "Android back claims")
	eq(GameData.custard, before + amount, "back credits gift once")
	main.daily_gift_dialog.claim_button.pressed.emit()
	eq(GameData.custard, before + amount, "second press has no effect")
	await _cleanup(main)


func test_startup_offline_precedes_daily_gift() -> void:
	_clock()
	GameData.life_state.mark_seen()
	GameData.life_state.pending_custard = 11
	var main: Control = MAIN.instantiate()
	add_child(main)
	ok(main.offline_dialog.visible, "offline gift comes first")
	ok(not main.daily_gift_dialog.visible, "daily waits")
	main.offline_dialog.claim_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	ok(main.daily_gift_dialog.visible, "daily opens after offline claim")
	GameData.life_state.pending_custard = 5
	main._show_offline_reward()
	ok(main.offline_dialog.visible and not main.daily_gift_dialog.visible,
		"a new offline reward keeps priority over an already open daily gift")
	main.offline_dialog.claim_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	main.daily_gift_dialog.set_compact(true)
	ok(main.daily_gift_dialog.claim_button.custom_minimum_size.y >= 56.0, "compact touch target")
	var joy := InputEventJoypadButton.new()
	joy.button_index = JOY_BUTTON_DPAD_DOWN
	joy.pressed = true
	Input.parse_input_event(joy)
	Input.flush_buffered_events()
	await get_tree().process_frame
	eq(get_viewport().gui_get_focus_owner(), main.daily_gift_dialog.claim_button, "claim has focus")
	var back := InputEventKey.new()
	back.physical_keycode = KEY_ESCAPE
	back.pressed = true
	Input.parse_input_event(back)
	Input.flush_buffered_events()
	ok(not main.daily_gift_dialog.visible, "Escape claims the daily gift")
	await _cleanup(main)


func test_gift_defers_battle_reveal_and_resume() -> void:
	_clock()
	GameData.life_state.last_seen = 0
	var main: Control = MAIN.instantiate()
	add_child(main)
	await get_tree().process_frame
	var units: Array = GameData.team_units()
	main._launch_arena_battle(units, GameData.generate_enemies(units))
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	_today = "2040-02-11"
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	ok(main._daily_pending and not main.daily_gift_dialog.visible, "resume defers during battle")
	main.get_screen("arena").call("clear_arena")
	main._show_tab("lab")
	var lab: ScreenBase = main.get_screen("lab")
	lab.call("show_reveal", GameData.roster[0], false)
	main._return_retry.timeout.emit()
	ok(not main.daily_gift_dialog.visible, "reveal also defers gift")
	var reveal: RevealOverlay = lab.call("get_reveal_overlay")
	reveal.close()
	main._return_retry.timeout.emit()
	ok(main.daily_gift_dialog.visible, "deferred gift opens when clear")
	main.daily_gift_dialog.claim_button.pressed.emit()
	await _cleanup(main)


func test_reveal_discovery_only_for_latest_new_creature() -> void:
	_clock()
	var parents: Array = [GameData.roster[0], GameData.roster[1]]
	var child: Dictionary = GameData.breed(parents[0], parents[1], false)
	for attempt in 5:
		if bool(GameData.discovery_of(int(child["uid"])).get("combo", false)):
			break
		child = GameData.breed(parents[0], parents[1], false)
	ok(not child.is_empty(), "real breed succeeds")
	var reveal: RevealOverlay = REVEAL.instantiate()
	add_child(reveal)
	reveal.show_reveal(child, parents[0], parents[1], 10, true)
	var badge: Label = reveal._result_card.get_node("CardVBox/HeaderRow/NewBadge")
	ok(badge.visible, "first combination is new")
	child["tier"] = int(child["tier"]) + 1
	child["muts"] = ["horns"]
	child["v"] = 2
	GameData.goals_state.book.seen.erase("m:horns")
	GameData.goals_state.book.seen.erase("v:2")
	GameData.goals_state.book.record(child, true)
	reveal.show_reveal(child, parents[0], parents[1], 10, true)
	var line: Label = reveal._info_vb.get_node("DiscoveryLabel")
	ok(not badge.visible, "a better tier is not a new combination")
	ok("Новая ступень!" in line.text, "tier discovery line")
	ok("Новая мутация:" in line.text and "Новый окрас: Неон" in line.text,
		"mutation and colour discovery lines")
	reveal.show_reveal(parents[0], {}, {}, 10, true)
	ok(not badge.visible, "an existing founder has no discovery plaque")
	ok(not line.visible, "discovery details do not leak into the next reveal")
	reveal.close()
	reveal.queue_free()
	await get_tree().process_frame
	GameData.goals_state.read_day = _old_day


func _clock() -> void:
	_today = "2040-02-10"
	_old_day = GameData.goals_state.read_day
	GameData.goals_state.read_day = func() -> String: return _today


func _cleanup(main: Control) -> void:
	main.queue_free()
	await get_tree().process_frame
	UiFx.cancel_custard_flights()
	GameData.goals_state.read_day = _old_day
