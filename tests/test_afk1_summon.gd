extends "res://tests/test_case.gd"
## AFK-1 Summon screen, RevealOverlay, SummonResults, SummonRatesDialog and Legends «Где найти».

const LAB_SCENE: PackedScene = preload("res://screens/lab.tscn")
const LEGENDS_SCENE: PackedScene = preload("res://screens/legends.tscn")


func _spawn_lab() -> ScreenBase:
	var lab: ScreenBase = LAB_SCENE.instantiate() as ScreenBase
	add_child(lab)
	lab.on_show()
	await get_tree().process_frame
	return lab


func _drop(node: Node) -> void:
	if is_instance_valid(node):
		node.queue_free()
	await get_tree().process_frame


func test_buttons_disabled_when_short_and_buy_scroll() -> void:
	without_achievement_rewards()
	var lab: ScreenBase = await _spawn_lab()
	var b1: SummonActionButton = lab.call("get_summon_button", 1)
	var b10: SummonActionButton = lab.call("get_summon_button", 10)
	ok(not b1.disabled and not b10.disabled, "starting 10 scrolls enable x1 and x10")

	GameData.spend({"scroll": GameData.currency("scroll")})
	lab.refresh()
	ok(b1.disabled and b10.disabled, "x1 and x10 disabled when 0 scrolls")

	var buy_btn: Button = lab.find_child("BuyScrollBtn", true, false) as Button
	ok(buy_btn != null and buy_btn.disabled, "buy scroll disabled with 100 crystals")

	GameData.grant({"crystal": 300})
	lab.refresh()
	ok(not buy_btn.disabled, "buy scroll enabled at >= 300 crystals")
	var c0: int = GameData.currency("crystal")
	buy_btn.pressed.emit()
	await get_tree().process_frame
	eq(GameData.currency("scroll"), 1, "buying scroll grants 1 scroll")
	eq(GameData.currency("crystal"), c0 - AfkRules.CRYSTALS_PER_SCROLL, "300 crystals spent")
	ok(not b1.disabled and b10.disabled, "1 scroll enables x1 and keeps x10 disabled")

	lab.call("select_banner", "star")
	ok(not buy_btn.visible, "buy scroll hidden on star banner")
	ok(b1.disabled and b10.disabled, "star banner disabled at 0 star scrolls")
	await _drop(lab)


func test_x1_reveal_and_again_and_pity() -> void:
	without_achievement_rewards()
	var lab: ScreenBase = await _spawn_lab()
	var pity_lbl: Label = lab.find_child("PityLabel", true, false) as Label
	ok("30" in pity_lbl.text, "initial normal pity shows 30")

	var b1: SummonActionButton = lab.call("get_summon_button", 1)
	var before_roster: int = GameData.roster.size()
	var before_scrolls: int = GameData.currency("scroll")
	b1.pressed.emit()
	await get_tree().process_frame

	var rev: RevealOverlay = lab.call("get_reveal_overlay") as RevealOverlay
	ok(rev != null and rev.is_open(), "x1 opens RevealOverlay")
	eq(GameData.roster.size(), before_roster + 1, "x1 adds 1 pet to roster")
	eq(GameData.currency("scroll"), before_scrolls - 1, "x1 spends 1 scroll")
	var expected_pity: int = GameData.pity_left("normal")
	ok(str(expected_pity) in pity_lbl.text, "pity line updated to %d" % expected_pity)

	rev.skip_to_result()
	await get_tree().process_frame
	eq(rev.get_phase(), RevealOverlay.Phase.FINAL, "skip reaches FINAL")

	var again_btn: Button = rev.find_child("AgainBtn", true, false) as Button
	ok(again_btn != null and again_btn.visible, "«Ещё раз» visible when scrolls remain")
	again_btn.pressed.emit()
	await get_tree().process_frame
	eq(GameData.currency("scroll"), before_scrolls - 2, "«Ещё раз» spends another scroll")
	eq(GameData.roster.size(), before_roster + 2, "«Ещё раз» adds another pet")

	GameData.spend({"scroll": GameData.currency("scroll")})
	await get_tree().process_frame
	rev.skip_to_result()
	await get_tree().process_frame
	ok(not again_btn.visible, "«Ещё раз» hidden when scrolls are 0")
	rev.close()
	await _drop(lab)


func test_x10_results_and_card_inspect_and_rates() -> void:
	without_achievement_rewards()
	GameData.grant({"scroll": 10})
	var lab: ScreenBase = await _spawn_lab()
	var b10: SummonActionButton = lab.call("get_summon_button", 10)
	var before_scrolls: int = GameData.currency("scroll")
	b10.pressed.emit()
	await get_tree().process_frame

	var res: SummonResults = lab.call("get_results_overlay") as SummonResults
	ok(res != null and res.is_open(), "x10 opens SummonResults")
	eq(GameData.currency("scroll"), before_scrolls - 10, "x10 spends 10 scrolls")
	var cards: Array[SummonResultCard] = res.get_cards()
	eq(cards.size(), 10, "ten cards created")
	res.reveal_all()
	await get_tree().process_frame
	ok(not res.is_revealing(), "reveal_all completes stagger")

	cards[0].pressed.emit()
	await get_tree().process_frame
	var rev: RevealOverlay = lab.call("get_reveal_overlay") as RevealOverlay
	ok(rev.is_open(), "tapping a card opens RevealOverlay")
	eq(rev.get_phase(), RevealOverlay.Phase.FINAL, "card inspect opens directly on FINAL")
	var again_btn: Button = rev.find_child("AgainBtn", true, false) as Button
	ok(not again_btn.visible, "card inspect hides «Ещё раз»")
	ok(lab.handle_back(), "back closes RevealOverlay first")
	ok(not rev.is_open() and res.is_open(), "back returns to SummonResults")

	var again10: Button = res.find_child("SummonAgain10Btn", true, false) as Button
	ok(again10 != null and again10.visible, "«Ещё ×10» visible when 10 scrolls remain")
	again10.pressed.emit()
	await get_tree().process_frame
	eq(GameData.currency("scroll"), before_scrolls - 20, "«Ещё ×10» spends 10 more scrolls")
	ok(not again10.visible, "«Ещё ×10» hides when short")
	res.close()

	var rates_btn: Button = lab.find_child("RatesBtn", true, false) as Button
	rates_btn.pressed.emit()
	await get_tree().process_frame
	var dlg: SummonRatesDialog = lab.call("get_rates_dialog") as SummonRatesDialog
	ok(dlg != null and dlg.is_open(), "Шансы opens rates modal")
	var txts: String = _all_label_text(dlg)
	ok("3,5 %" in txts and "30-го" in txts and "50-го" in txts, "rates and guarantees shown")
	dlg.close()
	await _drop(lab)


func test_legends_where_to_find_and_owned_count() -> void:
	without_achievement_rewards()
	var leg_scr: ScreenBase = LEGENDS_SCENE.instantiate() as ScreenBase
	add_child(leg_scr)
	leg_scr.on_show()
	await get_tree().process_frame
	ok(not leg_scr.has_signal("recipe_requested"), "recipe_requested removed")
	ok(leg_scr.has_signal("practice_requested"), "practice_requested kept")

	# Two copies of Cave-Dipsy (boss of chapter 4 Огненные пещеры)
	var sup_a: Dictionary = GameData.make_supreme_demo("2_6_4")
	sup_a["uid"] = 901
	var sup_b: Dictionary = GameData.make_supreme_demo("2_6_4")
	sup_b["uid"] = 902
	GameData.roster.append(sup_a)
	GameData.roster.append(sup_b)
	leg_scr.refresh()
	await get_tree().process_frame

	leg_scr.call("open_detail", "2_6_4")
	await get_tree().process_frame
	var detail: LegendDetail = leg_scr.find_child("LegendDetail", true, false) as LegendDetail
	var txt: String = _all_label_text(detail)
	ok("Где найти" in txt, "Where to find header present")
	ok("Звёздный призыв — 4 %" in txt, "star summon rate shown")
	ok("Обычный призыв — 0,5 %" in txt, "normal summon rate shown")
	ok("Босс главы 4 Похода" in txt and "Огненные пещеры" in txt, "chapter 4 boss shown")
	ok("Есть в Супердоме: 2" in txt, "owned count shown")
	ok("рецепт" not in txt.to_lower(), "no breeding recipe wording")
	detail.close()
	await _drop(leg_scr)


func _all_label_text(root: Node) -> String:
	var parts: PackedStringArray = []
	for n in _collect(root):
		if n is Label:
			parts.append((n as Label).text)
	return "\n".join(parts)


func _collect(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	for c in root.get_children():
		out.append(c)
		out.append_array(_collect(c))
	return out
