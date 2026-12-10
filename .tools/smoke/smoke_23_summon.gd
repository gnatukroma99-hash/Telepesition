extends "res://__smoke/smoke_base.gd"
## AFK-2 Summon smoke: ×1 skip -> ×10 «Открыть все» -> card inspect -> «Ещё ×10» -> «Готово».


func _ready() -> void:
	GameData.new_game()
	GameData.grant({"scroll": 20})
	var main = await spawn_main()
	main._show_tab("summon")
	await frames(4)

	var lab: ScreenBase = main.get_screen("summon")
	check(lab != null, "lab screen exists")
	if lab == null:
		finish()
		return

	# 1) ×1 summon with tap skip -> «Готово»
	var b1: SummonActionButton = lab.call("get_summon_button", 1)
	check(b1 != null and not b1.disabled, "x1 button ready")
	var roster0: int = GameData.roster.size()
	b1.pressed.emit()
	await frames(4)

	var rev: RevealOverlay = lab.call("get_reveal_overlay") as RevealOverlay
	check(rev != null and rev.is_open(), "x1 opened RevealOverlay")
	check(GameData.roster.size() == roster0 + 1, "x1 added 1 pet")
	check(rev.get_phase() != RevealOverlay.Phase.FINAL, "x1 ceremony started before FINAL")
	rev.skip_to_result()
	await frames(3)
	check(rev.get_phase() == RevealOverlay.Phase.FINAL, "skip reached FINAL card")
	var done_x1: Array[Button] = find_buttons(rev, "Готово")
	check(not done_x1.is_empty(), "Готово button present on x1 card")
	if not done_x1.is_empty():
		done_x1[0].pressed.emit()
		await frames(2)
	check(not rev.is_open(), "Готово closed x1 RevealOverlay")

	# 2) ×10 summon -> ten face-down backs -> «Открыть все» -> inspect card -> «Ещё ×10» -> «Готово»
	var b10: SummonActionButton = lab.call("get_summon_button", 10)
	check(b10 != null and not b10.disabled, "x10 button ready")
	b10.pressed.emit()
	await frames(4)

	var res: SummonResults = lab.call("get_results_overlay") as SummonResults
	check(res != null and res.is_open() and res.is_revealing(), "x10 opened face down")
	check(GameData.roster.size() == roster0 + 11, "x10 added 10 pets")

	var open_all: Array[Button] = find_buttons(res, "Открыть все")
	check(not open_all.is_empty(), "«Открыть все» button present")
	if not open_all.is_empty():
		open_all[0].pressed.emit()
		await wait(0.85)
		await frames(4)
	check(not res.is_revealing(), "«Открыть все» flipped all 10 cards")

	var cards: Array[SummonResultCard] = res.get_cards()
	cards[0].pressed.emit()
	await frames(3)
	check(rev.is_open() and rev.get_phase() == RevealOverlay.Phase.FINAL, "tapping card opens x1 view")
	check(lab.handle_back(), "back closed card view")
	check(not rev.is_open() and res.is_open(), "returned to x10 results")

	var again10: Button = res.find_child("SummonAgain10Btn", true, false) as Button
	check(again10 != null and again10.visible, "«Ещё ×10» visible")
	if again10 != null:
		again10.pressed.emit()
		await frames(4)
		check(GameData.roster.size() == roster0 + 21, "«Ещё ×10» summoned 10 more pets")
		check(res.is_revealing(), "second x10 starts face down")
		res.reveal_all()
		await frames(2)

	var done_x10: Array[Button] = find_buttons(res, "Готово")
	check(not done_x10.is_empty(), "Готово button present on x10 results")
	if not done_x10.is_empty():
		done_x10[0].pressed.emit()
		await frames(2)
	check(not res.is_open(), "Готово closed x10 results")

	main.queue_free()
	await frames(2)
	finish()
