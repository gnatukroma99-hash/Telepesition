extends "res://__smoke/smoke_base.gd"
## AFK-1 Summon smoke: open lab tab -> x10 -> open a card -> close -> x1 -> done.


func _ready() -> void:
	GameData.new_game()
	GameData.grant({"scroll": 5})
	var main = await spawn_main()
	main._show_tab("lab")
	await frames(4)

	var lab: ScreenBase = main.get_screen("lab")
	check(lab != null, "lab screen exists")
	if lab == null:
		finish()
		return

	var b10: SummonActionButton = lab.call("get_summon_button", 10)
	check(b10 != null and not b10.disabled, "x10 button ready")
	var roster0: int = GameData.roster.size()
	b10.pressed.emit()
	await frames(4)

	var res: SummonResults = lab.call("get_results_overlay") as SummonResults
	check(res != null and res.is_open(), "x10 results opened")
	check(GameData.roster.size() == roster0 + 10, "x10 added 10 pets")
	res.reveal_all()
	await frames(2)

	var cards: Array[SummonResultCard] = res.get_cards()
	check(cards.size() == 10 and cards[0].visible, "10 cards visible")
	cards[0].pressed.emit()
	await frames(3)

	var rev: RevealOverlay = lab.call("get_reveal_overlay") as RevealOverlay
	check(rev != null and rev.is_open(), "tapping card opened RevealOverlay")
	check(lab.handle_back(), "back closed card RevealOverlay")
	check(not rev.is_open() and res.is_open(), "returned to x10 results")
	check(lab.handle_back(), "back closed x10 results")
	check(not res.is_open(), "x10 results closed")

	var b1: SummonActionButton = lab.call("get_summon_button", 1)
	check(b1 != null and not b1.disabled, "x1 button ready")
	b1.pressed.emit()
	await frames(4)
	check(rev.is_open(), "x1 opened RevealOverlay")
	check(GameData.roster.size() == roster0 + 11, "x1 added 1 pet")
	rev.skip_to_result()
	await frames(3)
	check(rev.get_phase() == RevealOverlay.Phase.FINAL, "x1 reached FINAL")
	var done_btns: Array[Button] = find_buttons(rev, "Готово")
	check(not done_btns.is_empty(), "Готово button present")
	if not done_btns.is_empty():
		done_btns[0].pressed.emit()
		await frames(2)
	check(not rev.is_open(), "Готово closed RevealOverlay")

	main.queue_free()
	await frames(2)
	finish()
