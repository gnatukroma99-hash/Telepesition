extends "res://tests/test_case.gd"
## AFK-2 Summon ceremony tests: rarity jump sequences, tap skip + double-tap guard,
## ×10 face-down individual flip + «Открыть все», season banner in Oct/Dec with days_left,
## and new ceremony Sfx ids.

const LAB_SCENE: PackedScene = preload("res://screens/lab.tscn")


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


func test_jump_sequence_invariants_and_reproducibility() -> void:
	for uid in range(1, 80):
		var c_seq: Array[int] = SummonCeremony.jump_sequence(uid, 1)
		eq(c_seq, [1], "Common uid=%d never jumps" % uid)
		for rar in range(2, 6):
			var seq: Array[int] = SummonCeremony.jump_sequence(uid, rar)
			eq(seq, SummonCeremony.jump_sequence(uid, rar), "reproducible for uid=%d" % uid)
			ok(not seq.is_empty(), "non-empty sequence")
			ok(seq[0] >= 1 and seq[0] <= rar, "never starts above real rarity %d" % rar)
			eq(seq[seq.size() - 1], rar, "ends on real rarity %d" % rar)
			for i in range(1, seq.size()):
				ok(seq[i] > seq[i - 1], "strictly ascending jump step")
	var sup_jumps: bool = false
	for uid in range(1, 20):
		if SummonCeremony.jump_sequence(uid, 5).size() >= 2:
			sup_jumps = true
			break
	ok(sup_jumps, "Supreme Legend performs upgrade jumps")


func test_x1_tap_skip_and_second_tap_guard() -> void:
	without_achievement_rewards()
	var lab: ScreenBase = await _spawn_lab()
	var b1: SummonActionButton = lab.call("get_summon_button", 1)
	b1.pressed.emit()
	await get_tree().process_frame

	var rev: RevealOverlay = lab.call("get_reveal_overlay") as RevealOverlay
	ok(rev.is_open(), "x1 opens RevealOverlay")
	ok(rev.get_phase() != RevealOverlay.Phase.FINAL, "ceremony starts before FINAL")

	# Advance past SKIP_ARM_SEC then tap anywhere to skip straight to the card
	rev._seq_elapsed = 0.25
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = Vector2(200.0, 200.0)
	rev._input(tap)
	await get_tree().process_frame
	eq(rev.get_phase(), RevealOverlay.Phase.FINAL, "tap skips straight to FINAL card")
	ok(rev._skip_guard_t > 0.0, "second-tap guard armed after skip")

	# Immediate second tap must be absorbed and not close/retrigger anything
	rev._input(tap)
	await get_tree().process_frame
	ok(rev.is_open(), "accidental second tap does not close or trigger button")
	rev.close()
	await _drop(lab)


func test_x10_backs_single_flip_and_open_all() -> void:
	without_achievement_rewards()
	GameData.grant({"scroll": 20})
	var lab: ScreenBase = await _spawn_lab()
	var b10: SummonActionButton = lab.call("get_summon_button", 10)
	b10.pressed.emit()
	await get_tree().process_frame

	var res: SummonResults = lab.call("get_results_overlay") as SummonResults
	ok(res.is_open() and res.is_revealing(), "x10 opens face down")
	var cards: Array[SummonResultCard] = res.get_cards()
	eq(cards.size(), 10, "ten cards created")
	for i in range(10):
		ok(not cards[i].is_face_up(), "card %d starts face down" % i)

	# Tapping one back flips only that card (not the other 9)
	cards[2].pressed.emit()
	for _f in range(25):
		cards[2].step_flip(0.02)
	ok(cards[2].is_face_up(), "tapped card 2 flipped open")
	ok(not cards[0].is_face_up() and not cards[9].is_face_up(), "other cards stay face down")

	# Tapping a flipped card opens the x1 card view directly (no capsule)
	cards[2].pressed.emit()
	await get_tree().process_frame
	var rev: RevealOverlay = lab.call("get_reveal_overlay") as RevealOverlay
	ok(rev.is_open() and rev.get_phase() == RevealOverlay.Phase.FINAL, "flipped card inspects")
	rev.close()
	await get_tree().process_frame

	# «Открыть все» flips all remaining cards
	var open_btn: Button = res.find_child("OpenAllBtn", true, false) as Button
	ok(open_btn != null and open_btn.visible, "«Открыть все» visible while backs remain")
	open_btn.pressed.emit()
	for _step in range(50):
		res._process(0.03)
	ok(not res.is_revealing(), "all ten cards flipped after «Открыть все»")
	for i in range(10):
		ok(cards[i].is_face_up(), "card %d face up" % i)
	ok(not open_btn.visible, "«Открыть все» hidden once all open")
	var again10: Button = res.find_child("SummonAgain10Btn", true, false) as Button
	ok(again10 != null and again10.visible, "«Ещё ×10» appears once all open")
	res.close()
	await _drop(lab)


func test_season_banner_oct_dec_and_days_left() -> void:
	var old_m: int = Season.month_override
	var old_d: int = Season.day_override
	var lab: ScreenBase = await _spawn_lab()
	var banner: SeasonBanner = lab.get("_season_banner") as SeasonBanner

	Season.month_override = 6
	Season.day_override = 15
	lab.refresh()
	ok(not banner.visible, "no season banner in June")

	Season.month_override = 10
	Season.day_override = 20
	lab.refresh()
	ok(banner.visible, "Halloween banner visible in October on normal tab")
	eq(banner.title_label.text, Season.title(Season.HALLOWEEN), "October title")
	ok("12 дн." in banner.days_label.text, "October days_left (31-20+1=12)")

	lab.call("select_banner", "star")
	ok(not banner.visible, "season banner only on normal banner")

	lab.call("select_banner", "normal")
	Season.month_override = 12
	Season.day_override = 25
	lab.refresh()
	ok(banner.visible, "Winter banner visible in December on normal tab")
	eq(banner.title_label.text, Season.title(Season.WINTER), "December title")
	ok("7 дн." in banner.days_label.text, "December days_left (31-25+1=7)")

	Season.month_override = old_m
	Season.day_override = old_d
	await _drop(lab)


func test_ceremony_sfx_ids_registered() -> void:
	for id: String in ["capsule_jump", "capsule_crack", "card_flip", "star_stamp"]:
		ok(id in SfxBank.IDS, "Sfx id registered: " + id)
