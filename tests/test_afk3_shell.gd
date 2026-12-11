extends "res://tests/test_case.gd"
## AFK-3 shell & theme tests (N): kit boxes in both themes, compact scaling,
## 5-medallion NavBar + CoachTarget + valley_badges red dots, TopBar leader/power/tooltips,
## kit currency icons + RarityStars, and shell modal kit banners.

const MAIN_SCENE: PackedScene = preload("res://scenes/Main.tscn")
const TOP_BAR_SCENE: PackedScene = preload("res://ui/top_bar.tscn")
const NAV_BAR_SCENE: PackedScene = preload("res://ui/nav_bar.tscn")
const SETTINGS_SCENE: PackedScene = preload("res://ui/settings_panel.tscn")
const QUIT_SCENE: PackedScene = preload("res://ui/quit_dialog.tscn")
const GIFT_SCENE: PackedScene = preload("res://ui/daily_gift_dialog.tscn")
const TOAST_SCENE: PackedScene = preload("res://ui/achievement_toast.tscn")


func _frames(n: int = 3) -> void:
	for i in n:
		await get_tree().process_frame


func test_kit_variations_resolve_to_stylebox_texture_in_both_themes() -> void:
	var btn_vars: Array[String] = [
		"Button", "PrimaryButton", "GhostButton", "DangerButton", "IconButton",
		"MedallionButton", "SegmentButton", "ChipButton", "ToggleCardButton", "SlotButton",
	]
	for rar in range(1, 6):
		btn_vars.append("CardButtonR%d" % rar)
	var panel_vars: Array[String] = [
		"PanelContainer", "CardPanel", "InnerPanel", "ShowcasePanel", "TooltipPanel",
		"TopBarPanel", "WingedPlatePanel", "RibbonBannerPanel",
	]
	for rar in range(1, 6):
		panel_vars.append("CardPanelR%d" % rar)
	var bar_vars: Array[String] = [
		"ProgressBar", "XpBar", "StatBar", "HpBarPlayer", "HpBarEnemy",
		"HpBarHigh", "HpBarMid", "HpBarLow", "EnergyBar",
	]

	for is_night: bool in [true, false]:
		var mode: String = "night" if is_night else "day"
		var th: Theme = UiWindow.get_theme_for_mode(is_night)
		ok(th != null, "%s theme loaded" % mode)
		if th == null:
			continue
		for bv: String in btn_vars:
			for st: String in ["normal", "hover", "pressed", "disabled"]:
				var sb: StyleBox = th.get_stylebox(st, bv)
				ok(sb is StyleBoxTexture, "%s %s.%s is StyleBoxTexture" % [mode, bv, st])
				if sb is StyleBoxTexture:
					ok(
						(sb as StyleBoxTexture).texture != null,
						"%s %s.%s has texture" % [mode, bv, st],
					)
			var norm: StyleBox = th.get_stylebox("normal", bv)
			var pres: StyleBox = th.get_stylebox("pressed", bv)
			if bv in ["Button", "PrimaryButton", "GhostButton", "DangerButton", "IconButton"]:
				ok(
					pres.content_margin_top >= norm.content_margin_top + 1.5,
					"%s %s pressed shifts down 2 px" % [mode, bv],
				)
		for pv: String in panel_vars:
			var psb: StyleBox = th.get_stylebox("panel", pv)
			ok(psb is StyleBoxTexture, "%s %s.panel is StyleBoxTexture" % [mode, pv])
			if psb is StyleBoxTexture:
				ok((psb as StyleBoxTexture).texture != null, "%s %s has texture" % [mode, pv])
		for barv: String in bar_vars:
			ok(
				th.get_stylebox("background", barv) is StyleBoxTexture,
				"%s %s.background is StyleBoxTexture" % [mode, barv],
			)
			ok(
				th.get_stylebox("fill", barv) is StyleBoxTexture,
				"%s %s.fill is StyleBoxTexture" % [mode, barv],
			)
		var card_day: StyleBoxTexture = (
			UiWindow.get_theme_for_mode(false).get_stylebox("panel", "CardPanel") as StyleBoxTexture
		)
		var card_night: StyleBoxTexture = (
			UiWindow.get_theme_for_mode(true).get_stylebox("panel", "CardPanel") as StyleBoxTexture
		)
		ok(card_day.texture != card_night.texture, "day & night CardPanel use distinct textures")


func test_compact_scales_kit_boxes() -> void:
	UiWindow.set_override(false, 1.0)
	var norm_sb: StyleBoxTexture = (
		UiWindow.get_theme_for_mode(false).get_stylebox("normal", "PrimaryButton") as StyleBoxTexture
	)
	var norm_margin: float = norm_sb.texture_margin_left
	UiWindow.set_override(true, 1.5)
	var comp_sb: StyleBoxTexture = (
		UiWindow.get_theme_for_mode(false).get_stylebox("normal", "PrimaryButton") as StyleBoxTexture
	)
	ok(
		comp_sb.texture_margin_left < norm_margin,
		"compact PrimaryButton shrinks texture margins (%.1f < %.1f)"
		% [comp_sb.texture_margin_left, norm_margin],
	)
	UiWindow.clear_override()


func test_theme_kit_apply_under_50ms() -> void:
	var th_n := Theme.new()
	var th_d := Theme.new()
	var t0: int = Time.get_ticks_usec()
	ThemeKit.apply(th_n, true, false)
	ThemeKit.apply(th_d, false, false)
	var ms_norm: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var t1: int = Time.get_ticks_usec()
	ThemeKit.apply(th_n, true, true)
	ThemeKit.apply(th_d, false, true)
	var ms_comp: float = float(Time.get_ticks_usec() - t1) / 1000.0
	print("TEST info: ThemeKit.apply both themes normal=%.2f ms compact=%.2f ms" % [ms_norm, ms_comp])
	ok(ms_norm < 50.0, "ThemeKit.apply normal both themes < 50 ms (got %.2f ms)" % ms_norm)
	ok(ms_comp < 50.0, "ThemeKit.apply compact both themes < 50 ms (got %.2f ms)" % ms_comp)


func test_nav_bar_medallions_order_coach_tags_and_red_dots() -> void:
	GameData.new_game()
	var now: Array[int] = [1_800_000_000]
	GameData.afk.read_unix = func() -> int: return now[0]
	GameData.claim_chest()
	var nav: NavBar = NAV_BAR_SCENE.instantiate() as NavBar
	add_child(nav)
	await _frames(2)

	var want_order: Array[String] = ["valley", "home", "campaign", "summon", "goals"]
	var got_order: Array[String] = []
	for cfg: Dictionary in NavBar.TABS:
		var tid: String = str(cfg["id"])
		got_order.append(tid)
		var btn: Button = nav.get_button(tid)
		ok(btn != null, "NavBar has button for %s" % tid)
		eq(btn.theme_type_variation, &"NavButton", "%s keeps NavButton variation" % tid)
		eq(CoachTarget.find(get_tree(), CoachTarget.tab_id(tid)), btn, "%s coach tag" % tid)
	eq(got_order, want_order, "NavBar.TABS order matches R01")

	nav.set_compact(true)
	for tid: String in want_order:
		var btn: Button = nav.get_button(tid)
		ok(
			btn.custom_minimum_size.y >= float(UiTokens.TOUCH_MIN_COMPACT),
			"compact %s touch height >= 56" % tid,
		)

	nav.refresh_badges()
	var b: Dictionary = GameData.valley_badges()
	eq(nav.has_red_dot("valley"), false, "valley has no red dot")
	eq(nav.has_red_dot("home"), bool(b["home"]), "home dot matches valley_badges")
	eq(
		nav.has_red_dot("campaign"),
		bool(b["campaign"]) or bool(b["chest"]),
		"campaign dot matches campaign or chest",
	)
	eq(nav.has_red_dot("summon"), bool(b["summon"]), "summon dot matches valley_badges")
	eq(nav.has_red_dot("goals"), bool(b["goals"]), "goals dot matches valley_badges")

	# Chest fills after 1 hour -> campaign dot lights up on chest_changed
	GameData.afk.reset_wallet({})
	GameData.custard = 0
	nav.refresh_badges()
	eq(nav.has_red_dot("summon"), false, "empty scrolls clears summon dot")
	eq(nav.has_red_dot("home"), false, "empty wallet clears home dot")
	now[0] += 65 * 60
	GameData.chest_changed.emit()
	await _frames(2)
	eq(nav.has_red_dot("campaign"), true, "full hour chest lights campaign nav dot")

	GameData.afk.read_unix = AfkState.device_unix
	nav.queue_free()


func test_top_bar_leader_power_tooltips_and_navigation() -> void:
	GameData.new_game()
	GameData.set_tutorial_step(TutorialSteps.DONE)
	var main: Control = MAIN_SCENE.instantiate() as Control
	add_child(main)
	await _frames(4)
	main._chest_pending = false
	main._daily_pending = false
	main.chest_dialog.hide()
	main.daily_gift_dialog.hide()

	var bar: TopBar = main.top_bar
	eq(bar.title_lbl.text, "Сила команды", "TopBar shows team power title")
	eq(
		bar.power_lbl.text, CurrencyRow.format_amount(GameData.team_power(), false),
		"TopBar displays exact GameData.team_power()",
	)
	ok(bar.leader_btn != null, "TopBar has clickable leader medallion")
	eq(main.current_tab, "valley", "starts on valley")
	bar.leader_btn.pressed.emit()
	await _frames(3)
	eq(main.current_tab, "home", "tapping leader medallion opens Питомцы")

	# Currency tap opens tooltip explaining purpose
	UiFx.hide_tooltip()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	bar._on_chip_input(ev, bar.custard_chip)
	eq(UiFx.is_tooltip_visible(), true, "tapping currency pill shows tooltip")
	ok(bar.custard_chip.tooltip_text.find("уров") != -1, "custard tooltip explains use")
	UiFx.hide_tooltip()
	main.queue_free()


func test_currency_icons_and_stars_come_from_kit() -> void:
	for id: String in AfkRules.CURRENCIES:
		eq(
			UiIcons.get_icon(id), UiKit.currency_icon(id),
			"UiIcons.get_icon(%s) returns kit icon" % id,
		)
	var row := CurrencyRow.new()
	add_child(row)
	row.set_amounts({"custard": 100, "exp": 200, "scroll": 3, "crystal": 50})
	for id: String in ["custard", "exp", "scroll", "crystal"]:
		var slot: HBoxContainer = row._slots[id] as HBoxContainer
		var icon: TextureRect = slot.get_child(0) as TextureRect
		eq(icon.texture, UiKit.currency_icon(id), "CurrencyRow %s uses kit icon" % id)
	row.queue_free()

	var stars: RarityStars = (load("res://ui/rarity_stars.tscn") as PackedScene).instantiate()
	add_child(stars)
	stars.set_rarity(3)
	eq((stars.get_child(0) as TextureRect).texture, UiKit.tex("star_full"), "filled kit star")
	eq((stars.get_child(4) as TextureRect).texture, UiKit.tex("star_empty"), "empty kit star")
	stars.queue_free()


func test_shell_modals_have_kit_structure() -> void:
	var sp: SettingsPanel = SETTINGS_SCENE.instantiate() as SettingsPanel
	var qd: QuitDialog = QUIT_SCENE.instantiate() as QuitDialog
	var gd: DailyGiftDialog = GIFT_SCENE.instantiate() as DailyGiftDialog
	var at: AchievementToast = TOAST_SCENE.instantiate() as AchievementToast
	add_child(sp)
	add_child(qd)
	add_child(gd)
	add_child(at)
	await _frames(2)
	ok(sp._title_banner.theme_type_variation == &"WingedPlatePanel", "Settings uses plate_winged")
	ok(sp._close_btn.theme_type_variation == &"MedallionButton", "Settings close is medallion")
	ok(qd.get_card().theme_type_variation == &"CardPanel", "QuitDialog card uses CardPanel")
	ok(gd._medal_frame.texture == UiKit.tex("medal_empty"), "DailyGift icon uses medal_empty")
	ok(at._medal_frame.texture == UiKit.tex("medal_empty"), "Toast icon uses medal_empty")
	sp.queue_free()
	qd.queue_free()
	gd.queue_free()
	at.queue_free()
