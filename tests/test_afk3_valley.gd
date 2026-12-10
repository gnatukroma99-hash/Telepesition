extends "res://tests/test_case.gd"
## AFK-3 phase 1 (orchestrator): the Valley rules (pictures, entries, cover fit), the red dots
## (GameData.valley_badges), the shell with «Долина» as the main screen (start, «Назад», history,
## backdrop), the new nav order and the tutorial route to the temple.

const MAIN: PackedScene = preload("res://scenes/Main.tscn")
const NAV_ORDER: Array[String] = ["valley", "home", "campaign", "summon", "goals"]


func _frames(n: int = 4) -> void:
	for i in n:
		await get_tree().process_frame


func test_valley_rules() -> void:
	eq(ValleyRules.variant(false, 6), "day", "June day")
	eq(ValleyRules.variant(true, 6), "night", "June night")
	eq(ValleyRules.variant(false, 12), "winter", "December day")
	eq(ValleyRules.variant(false, 1), "winter", "January day")
	eq(ValleyRules.variant(true, 1), "night", "night wins over winter")
	for v: String in ValleyRules.PLATES:
		ok(ResourceLoader.exists(str(ValleyRules.PLATES[v])), "plate %s is in the project" % v)
	var tabs: Array[String] = []
	for b: Dictionary in ValleyRules.entries():
		tabs.append(str(b["tab"]))
		var r: Rect2 = b["rect"]
		var rib: Vector2 = b["ribbon"]
		ok(Rect2(0, 0, 1, 1).encloses(r), "%s inside the plate" % b["id"])
		ok(Rect2(0, 0, 1, 1).has_point(rib), "%s ribbon inside the plate" % b["id"])
		ok(str(b["title"]) != "", "%s has a title" % b["id"])
		eq(str(b["id"]), str(b["tab"]), "%s: the building id is the tab id" % b["id"])
	tabs.sort()
	eq(tabs, ["campaign", "goals", "home", "summon", "supremes"], "every screen has a building")
	eq(str(ValleyRules.building("arena")["tab"]), "", "the Arena waits for the Турнир (AFK-4)")
	ok(ValleyRules.building("nope").is_empty(), "unknown building")
	eq(ValleyRules.coach_id("supremes"), "valley_supremes", "coach id")
	var views: Array[Vector2] = [
		Vector2(1280, 820), Vector2(1920, 1080), Vector2(1600, 720), Vector2(800, 1000),
	]
	for view: Vector2 in views:
		var r0: Rect2 = ValleyRules.cover_rect(view)
		ok(r0.encloses(Rect2(Vector2.ZERO, view)), "cover fills %s" % view)
		near(r0.size.x / r0.size.y, ValleyRules.PLATE_ASPECT, 0.001, "keeps 16:9 on %s" % view)
		ok(r0.size.x <= view.x + 0.5 or r0.size.y <= view.y + 0.5, "no larger than needed on %s" % view)
		for pan: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(5, -5)]:
			ok(ValleyRules.cover_rect(view, pan).encloses(Rect2(Vector2.ZERO, view)), "pan keeps it covered")
	var top: Rect2 = ValleyRules.cover_rect(Vector2(1600, 720), Vector2(0, -1))
	eq(top.position.y, 0.0, "pan -1 shows the top edge")
	var bottom: Rect2 = ValleyRules.cover_rect(Vector2(1600, 720), Vector2(0, 1))
	near(bottom.end.y, 720.0, 0.01, "pan +1 shows the bottom edge")
	eq(ValleyRules.cover_rect(Vector2.ZERO), Rect2(), "empty view")


func test_valley_badges() -> void:
	GameData.new_game()
	# A lambda keeps a copy of a local int: the clock lives in an array the test can move.
	var now: Array[int] = [1_800_000_000]
	GameData.afk.read_unix = func() -> int: return now[0]
	GameData.claim_chest()
	var b: Dictionary = GameData.valley_badges()
	eq(b.keys().size(), 5, "five dots")
	for k: String in ["home", "summon", "campaign", "chest", "goals"]:
		ok(b.has(k), "dot %s" % k)
	ok(bool(b["summon"]), "start scrolls light the portal")
	ok(bool(b["home"]), "the start wallet buys a level")
	ok(not bool(b["chest"]), "an empty chest is dark")
	ok(GameData.campaign_enemy_power() > 0, "the next stage has a power")
	eq(GameData.campaign_enemy_power(), GameData.campaign_enemy_power(), "cached power is stable")
	var strong: bool = GameData.team_power() >= GameData.campaign_enemy_power()
	eq(bool(b["campaign"]), strong, "campaign dot rule")
	now[0] += 59 * 60
	ok(not bool(GameData.valley_badges()["chest"]), "59 minutes: no dot yet")
	now[0] += 60
	ok(bool(GameData.valley_badges()["chest"]), "an hour of loot lights the chest")
	GameData.afk.reset_wallet({})
	GameData.custard = 0
	b = GameData.valley_badges()
	ok(not bool(b["summon"]), "no scrolls, no portal dot")
	ok(not bool(b["home"]), "nothing to pay with, no home dot")
	eq(bool(b["goals"]), GameData.claimable_count() > 0, "goals dot = claimable rewards")
	GameData.afk.read_unix = AfkState.device_unix
	GameData.new_game()


func test_shell_starts_in_the_valley() -> void:
	GameData.new_game()
	GameData.set_tutorial_step(TutorialSteps.DONE)
	var main = MAIN.instantiate()
	add_child(main)
	await _frames()
	# An earlier test's save can bring the return chest or the daily gift: «Назад» would close them.
	main._chest_pending = false
	main._daily_pending = false
	main.chest_dialog.hide()
	main.daily_gift_dialog.hide()
	eq(main.current_tab, "valley", "the game opens in the Valley")
	var ids: Array[String] = []
	for cfg: Dictionary in NavBar.TABS:
		ids.append(str(cfg["id"]))
		ok(main.get_screen(str(cfg["id"])) != null, "nav tab %s has a screen" % cfg["id"])
	eq(ids, NAV_ORDER, "nav: Долина, Питомцы, Поход, Призыв, Задания")
	ok(main.nav_bar.get_button("supremes") == null, "the temple is not a nav tab")
	var valley: ScreenBase = main.get_screen("valley")
	var backdrop: Control = valley.get_backdrop()
	ok(backdrop != null and backdrop.get_parent() == main.backdrop_slot, "the Valley's backdrop")
	ok(backdrop.is_visible_in_tree(), "backdrop shown in the Valley")
	for b: Dictionary in ValleyRules.entries():
		var entry: Control = valley.call("get_entry", str(b["id"]))
		ok(entry != null and entry.is_visible_in_tree(), "%s entry shown" % b["id"])
		eq(CoachTarget.find(get_tree(), ValleyRules.coach_id(str(b["id"]))), entry, "%s tagged" % b["id"])
	var temple: Button = valley.call("get_entry", "supremes")
	temple.pressed.emit()
	await _frames()
	eq(main.current_tab, "supremes", "the temple opens the legends")
	ok(not backdrop.visible, "backdrop hidden off the Valley")
	main.back_pressed()
	await _frames(2)
	eq(main.current_tab, "valley", "«Назад» returns to the Valley")
	main.request_tab("home")
	await _frames(2)
	main.request_tab("summon")
	await _frames(2)
	main.back_pressed()
	await _frames(2)
	eq(main.current_tab, "home", "«Назад» walks the history")
	main.back_pressed()
	await _frames(2)
	eq(main.current_tab, "valley", "then the Valley")
	main.back_pressed()
	await _frames(2)
	ok(main.quit_dialog.visible, "«Назад» in the Valley asks «Выйти?»")
	main.quit_dialog.handle_back()
	await _frames(2)
	(valley.call("get_chest_button") as BaseButton).pressed.emit()
	await _frames(2)
	ok(main.chest_dialog.visible, "the Valley chest opens the chest")
	main.chest_dialog.handle_back()
	main.free()
	await _frames(2)


func test_tutorial_goes_through_the_valley() -> void:
	GameData.new_game()
	GameData.set_tutorial_step(4)
	var main = MAIN.instantiate()
	add_child(main)
	await _frames()
	main.request_tab("summon")
	main.start_coach()
	await _frames(12)
	eq(main.coach.target_id, "tab_valley", "the temple step points at «Долина»")
	main.request_tab("valley")
	await _frames(12)
	eq(main.coach.target_id, "valley_supremes", "then at the temple")
	main.free()
	GameData.set_tutorial_step(TutorialSteps.DONE)
	await _frames(2)
