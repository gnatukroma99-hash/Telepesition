extends "res://tests/test_case.gd"
## AFK-3 UI kit tests for Поход (R09), Battle HUD (R10), Victory/Defeat (R11),
## Chest popup (R12), and Пузипедия kit frames.

const ARENA_SCENE: PackedScene = preload("res://screens/arena.tscn")
const CHEST_SCENE: PackedScene = preload("res://ui/chest/chest_dialog.tscn")
const RESULT_SCENE: PackedScene = preload("res://ui/battle_result.tscn")
const GOALS_SCENE: PackedScene = preload("res://screens/goals.tscn")


func _frames(n: int = 3) -> void:
	for _i in n:
		await get_tree().process_frame


func test_backdrop_per_chapter_and_arena_get_backdrop() -> void:
	for ch in range(1, CampaignRules.CHAPTERS + 1):
		var path: String = CampaignMap.backdrop_path_for(ch)
		ok(not path.is_empty(), "chapter %d resolves backdrop path" % ch)
		ok(CampaignMap.load_backdrop_texture(ch) != null, "chapter %d loads painted backdrop" % ch)

	GameData.afk.cleared = CampaignRules.TOTAL - 1
	var scr: ScreenBase = ARENA_SCENE.instantiate() as ScreenBase
	add_child(scr)
	await _frames()
	var bd: Control = scr.get_backdrop()
	ok(bd != null, "ArenaScreen.get_backdrop() returns backdrop control")
	scr.campaign_map.show_chapter(1)
	var tex1: Texture2D = (bd.get_node("ChapterTexture") as TextureRect).texture
	ok(tex1 != null, "chapter 1 texture applied to shell backdrop")
	scr.campaign_map.show_chapter(4)
	var tex4: Texture2D = (bd.get_node("ChapterTexture") as TextureRect).texture
	ok(tex4 != null and tex4 != tex1, "chapter 4 swaps shell backdrop texture")
	scr.campaign_map.show_chapter(12)
	ok((bd.get_node("ChapterTexture") as TextureRect).texture != null, "chapter 12 uses fallback")
	bd.queue_free()
	scr.queue_free()
	await _frames()


func test_path_node_states_and_boss_markers() -> void:
	GameData.afk.cleared = 69  # stage 4-10 (guard boss) is current!
	var scr: ScreenBase = ARENA_SCENE.instantiate() as ScreenBase
	add_child(scr)
	await _frames()
	scr.show_prep()
	await _frames()
	var pv: CampaignPath = scr.campaign_map.path_view
	eq(pv.node_state(0), "cleared", "stage 4-1 is cleared")
	eq(pv.node_state(8), "cleared", "stage 4-9 is cleared")
	eq(pv.node_state(9), "current", "stage 4-10 is current")
	eq(pv.node_state(10), "locked", "stage 4-11 is locked")
	ok(pv.is_boss_node(CampaignRules.GUARD_INDEX), "stage 10 is guard boss node")
	ok(pv.is_boss_node(CampaignRules.FINAL_INDEX), "stage 20 is final boss node")
	ok(not pv.is_boss_node(0), "stage 1 is not a boss node")
	eq(scr.campaign_map._ribbon.kit_piece(), "ribbon", "map title uses UiKit ribbon")
	scr.queue_free()
	await _frames()


func test_battle_r10_team_strip_stage_badge_and_medallions() -> void:
	var saved_3d: bool = Settings.graphics_3d
	Settings.set_graphics_3d(false)
	GameData.afk.auto_battle = false
	var arena := BattleArena.new()
	arena.size = Vector2(1240.0, 700.0)
	add_child(arena)
	arena.init_arena(null)
	await _frames()

	arena.start_battle(GameData.team_units(), GameData.campaign_enemies(7), false, 7)
	await _frames()
	var strip: BattleTeamStrip = arena.stage.get_node_or_null(
		BattleArenaView.TEAM_STRIP_NAME
	) as BattleTeamStrip
	ok(strip != null and strip.visible, "R10 team portraits strip visible in battle")
	eq(strip.slot_count(), GameData.team_units().size(), "team strip matches player team size")
	var badge: CampaignRibbon = arena.stage.get_node_or_null(
		BattleArenaView.STAGE_BADGE_NAME
	) as CampaignRibbon
	ok(badge != null and badge.visible, "top stage label visible in Поход battle")
	ok(badge._title.find("1-8") != -1, "stage badge displays 1-8 (got '%s')" % badge._title)
	eq(arena.auto_btn._medal_rect.texture, UiKit.tex("medal_empty"), "auto uses medal_empty")
	eq(arena.speed_btn._medal_rect.texture, UiKit.tex("medal_empty"), "speed uses medal_empty")

	# Practice hides the campaign stage label
	arena.start_battle([GameData.make_supreme_demo("2_6_4")], GameData.campaign_enemies(0), true, -1)
	await _frames()
	ok(badge != null and not badge.visible, "practice battle hides stage label")

	arena.abort_battle()
	arena.queue_free()
	Settings.set_graphics_3d(saved_3d)
	await _frames()


func test_victory_gold_reward_slots_and_defeat() -> void:
	var card: BattleResult = RESULT_SCENE.instantiate() as BattleResult
	add_child(card)
	await _frames()
	eq(card._ribbon.kit_piece(), "ribbon_wide", "victory uses UiKit ribbon_wide")
	card.bind({
		"won": true, "is_practice": false,
		"result": {
			"won": true, "stage": 19, "label": "1-20", "first_clear": true,
			"reward": {"custard": 180, "exp": 210, "crystal": 40, "scroll": 1, "star_scroll": 1},
			"chapter_done": true, "next_label": "2-1",
			"stars": 3, "star_flags": [true, true, true], "en_count": 3,
		},
	})
	card.finish_animations()
	UiFx.cancel_custard_flights()
	eq(card.visible_reward_slot_count(), 5, "all 5 currency reward slots visible")
	eq(card._star_kit_icons[0].texture, UiKit.tex("star_full"), "earned star uses UiKit star_full")
	var cust_slot: Dictionary = card._reward_slots["custard"]
	eq((cust_slot["icon"] as TextureRect).texture, UiKit.currency_icon("custard"), "kit custard icon")
	eq((cust_slot["label"] as Label).text, "+180", "reward slot counts up to +180")
	ok(card._next_btn.theme_type_variation == &"PrimaryButton", "Next uses PrimaryButton (big gold)")

	card.bind({
		"won": false, "is_practice": false,
		"result": {"won": false, "stage": 7, "label": "1-8", "reward": {}, "stars": 0},
	})
	card.finish_animations()
	eq(card._ribbon._tone, "slate", "defeat uses calmer slate ribbon tone")
	eq(card._star_kit_icons[0].texture, UiKit.tex("star_empty"), "defeat star is empty")
	card.queue_free()
	await _frames()


func test_chest_popup_art_fill_bar_and_texts() -> void:
	GameData.afk.chest_min = 462.0
	GameData.afk.chest_since = AfkState.device_unix()
	var dlg: ChestDialog = CHEST_SCENE.instantiate() as ChestDialog
	add_child(dlg)
	await _frames()
	dlg.open_dialog()
	ok(dlg._chest_icon.texture == ChestDialog.CHEST_ART, "chest uses assets/afk/valley/chest.png")
	ok(
		dlg._fill_lbl.text.find("Копится 7 ч 42 мин из 12 ч") != -1,
		"chest fill text matches R12 (got '%s')" % dlg._fill_lbl.text
	)
	ok(dlg._fast_btn.text.find("1/1") != -1, "free fast loot shows 1/1")
	eq(dlg._claim_btn.theme_type_variation, &"PrimaryButton", "Забрать uses big gold PrimaryButton")
	dlg.queue_free()
	await _frames()


func test_pedia_kit_frames_and_detail() -> void:
	var sup: Dictionary = GameData._build_supreme(9901, "2_6_4", [28, 28, 28, 28, 28], [])
	var hyb: Dictionary = GameData._build_hybrid(9902, 0, 1, {
		"tier": 3, "v": 0, "rar": 3, "lvl": 1, "genes": [20, 20, 20, 20, 20], "muts": [],
	})
	for p in [sup, hyb]:
		GameData.roster.append(p)
		GameData.goals_state.book.record(p)

	var screen: GoalsScreen = GOALS_SCENE.instantiate() as GoalsScreen
	add_child(screen)
	screen.size = Vector2(1240.0, 680.0)
	screen.on_show()
	screen.select_segment(1)
	await _frames()
	var book: GoalsBookPanel = screen.book_panel
	eq(book.supreme_cells[0].kit_frame_piece(), "frame_supreme", "Supreme cell uses frame_supreme")
	eq(book.hybrid_cells[1].kit_frame_piece(), "frame_epic", "Tier III hybrid uses frame_epic")
	book.supreme_cells[0].pressed.emit()
	await _frames()
	ok(screen.detail.visible, "detail opens")
	eq(screen.detail._ribbon.kit_piece(), "plate_winged", "detail uses UiKit plate_winged")
	screen.detail.close()
	screen.queue_free()
	await _frames()
