extends "res://__smoke/smoke_base.gd"
## Stage 3 review shots + verification for Супердом:
## HeroPanel (StatBars, showcase, rename, clickable chips), TeamSlots with portraits,
## SortFilterBar (rarity/level/new, fire filter, compact popup), pooled CreatureCards
## (portraits, slot badges, disabled_reason, read_only), MutateDialog (with lock),
## RenameDialog, and ReleaseDialog.
## Saves PNGs into --shots=<dir> as home_*.png.

const HOME_SCENE: PackedScene = preload("res://screens/home.tscn")

var _out_dir: String = ""
var _stage: Control
var _bg_rect: ColorRect
var _scroll: ScrollContainer
var _home: ScreenBase
var _theme_night: Theme
var _theme_day: Theme


func _ready() -> void:
	await get_tree().process_frame
	get_tree().root.gui_embed_subwindows = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_out_dir = a.substr(8)

	_theme_night = load("res://ui/theme.tres") as Theme
	_theme_day = load("res://ui/theme_light.tres") as Theme
	check(_theme_night != null and _theme_day != null, "night and day themes loaded")

	Settings.set_value("home_sort", "rarity")
	Settings.set_value("home_filter", -1)
	_populate_fifty_pets()
	_mount_home()
	await _apply_mode(true, Vector2i(1280, 820), 1.0, false)
	await _wait_portraits_baked()

	await _verify_partial_updates_and_features()

	# 1. 1280x820 Night — hero (Supreme Legend) + StatBars + team + top of roster grid
	_home.select_uid(int(GameData.roster[0]["uid"]))
	_scroll.scroll_vertical = 0
	await frames(6)
	await _shot("home_1280_night")

	# 2. 1280x820 Night scrolled — team + SortFilterBar + 4-col grid with baked portraits
	_home.set_hero_idx(3)
	await frames(4)
	_scroll.scroll_vertical = 560
	await frames(4)
	await _shot("home_1280_night_grid")

	# 3. 1280x820 Day — hero + team + top cards
	_home.select_uid(int(GameData.roster[0]["uid"]))
	_scroll.scroll_vertical = 0
	await _apply_mode(false, Vector2i(1280, 820), 1.0, false)
	await frames(6)
	await _shot("home_1280_day")

	# 4. 1600x900 Night — wide desktop with 1 empty team slot
	var third_uid: int = int(GameData.team[2])
	GameData.team_remove(third_uid)
	_home.select_uid(int(GameData.roster[1]["uid"]))
	_scroll.scroll_vertical = 0
	await _apply_mode(true, Vector2i(1600, 900), 1.0, false)
	await frames(6)
	await _shot("home_1600_night")
	GameData.team_add(third_uid)
	await frames(2)

	# 5. Sort by level (1280x820 Night)
	await _apply_mode(true, Vector2i(1280, 820), 1.0, false)
	var sort_bar: SortFilterBar = (
		_home.get_node("Content/RosterSection/SortFilterBar") as SortFilterBar
	)
	var lvl_btn: Button = sort_bar.find_child("SortBtn_level", true, false) as Button
	if lvl_btn != null:
		lvl_btn.pressed.emit()
	await frames(4)
	_scroll.scroll_vertical = 560
	await frames(4)
	await _shot("home_sort_level")

	# 6. Fire element filter (1280x820 Night)
	var fire_btn: Button = sort_bar.find_child("FilterEl_0", true, false) as Button
	if fire_btn != null:
		fire_btn.pressed.emit()
	await frames(4)
	_scroll.scroll_vertical = 520
	await frames(4)
	await _shot("home_filter_fire")
	# Reset back to rarity + all
	var all_btn: Button = sort_bar.find_child("FilterAllBtn", true, false) as Button
	if all_btn != null:
		all_btn.pressed.emit()
	var rar_btn: Button = sort_bar.find_child("SortBtn_rarity", true, false) as Button
	if rar_btn != null:
		rar_btn.pressed.emit()
	await frames(4)

	# 7. MutateDialog with lock on slot 0 (1280x820 Night)
	_scroll.scroll_vertical = 0
	var hero0_uid: int = int(GameData.roster[0]["uid"])
	_home.select_uid(hero0_uid)
	await frames(4)
	_home.open_mutate_dialog(hero0_uid)
	var mut_dlg: MutateDialog = _home.get_node("ModalLayer/MutateDialog") as MutateDialog
	mut_dlg.set_lock_index(0)
	await frames(4)
	_check_button_sizes(48.0, "mutate_dialog")
	await _shot("home_mutate_dialog")
	check(_home.handle_back(), "Esc closes MutateDialog")
	await frames(2)

	# 8. RenameDialog (1280x820 Night)
	_home.open_rename_dialog(hero0_uid)
	await frames(4)
	_check_button_sizes(48.0, "rename_dialog")
	await _shot("home_rename_dialog")
	check(_home.handle_back(), "Esc closes RenameDialog")
	await frames(2)

	# 9. Compact — 1600x720 with content_scale_factor 1.5 and set_compact(true)
	_home.select_uid(hero0_uid)
	_scroll.scroll_vertical = 0
	await _apply_mode(true, Vector2i(1600, 720), 1.5, true)
	await frames(6)
	_check_button_sizes(56.0, "compact")
	await _shot("home_compact_night")

	_scroll.scroll_vertical = 520
	await frames(4)
	await _shot("home_compact_grid")

	# 10. Strict compact — 1280x820 with content_scale_factor 1.5 (~853x547 logical)
	_scroll.scroll_vertical = 0
	await _apply_mode(true, Vector2i(1280, 820), 1.5, true)
	await frames(6)
	_check_button_sizes(56.0, "compact_853")
	await _shot("home_compact_853")

	_scroll.scroll_vertical = 480
	await frames(4)
	await _shot("home_compact_853_team")

	# 10b. Compact filter popup at 853x547
	sort_bar.open_popup()
	await frames(4)
	_check_button_sizes(56.0, "compact_filter_popup")
	await _shot("home_compact_filter_popup")
	check(_home.handle_back(), "Esc closes compact filter popup")
	await frames(2)

	# 11. Release dialog on 1280x820 Night
	await _apply_mode(true, Vector2i(1280, 820), 1.0, false)
	_scroll.scroll_vertical = 0
	var outsider_uid: int = _find_outsider_uid()
	_home.select_uid(outsider_uid)
	await frames(4)
	_home.open_release_dialog(GameData.get_by_uid(outsider_uid))
	await frames(4)
	await _shot("home_release_dialog")
	check(_home.handle_back(), "Esc closes ReleaseDialog")
	await frames(2)

	Settings.set_value("home_sort", "new")
	Settings.set_value("home_filter", -1)
	_stage.queue_free()
	await frames(4)
	finish()


func _wait_portraits_baked() -> void:
	if not Portraits.is_supported():
		await frames(6)
		return
	var guard: int = 0
	while Portraits.pending_count() > 0 and guard < 240:
		await get_tree().process_frame
		guard += 1
	await wait(0.25)
	print(
		"SMOKE info: portraits cached=%d pending=%d avg_ms=%.2f"
		% [Portraits.cache_size(), Portraits.pending_count(), Portraits.avg_bake_ms()]
	)


func _populate_fifty_pets() -> void:
	GameData.roster.clear()
	GameData.team.clear()
	GameData.custard = 450
	GameData.grant({"crystal": 300, "exp": 2000})

	var uid_seq: int = 100
	var leg: Dictionary = GameData.make_supreme_demo("0_8_4")
	leg["uid"] = uid_seq
	leg["xp"] = 850
	uid_seq += 1
	GameData.roster.append(leg)

	var leg2: Dictionary = GameData.make_supreme_demo("8_9_4")
	leg2["uid"] = uid_seq
	leg2["lvl"] = 60
	uid_seq += 1
	GameData.roster.append(leg2)

	for i in range(mini(5, GameData.FOUNDERS.size())):
		var f: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[i])
		f["uid"] = uid_seq
		f["lvl"] = 12 + i * 5
		f["xp"] = 60
		f["rar"] = clampi(1 + i, 1, 4)
		f["pass"] = GameData.roll_passives(int(f["rar"]))
		if i >= 2:
			f["muts"] = [GameData.MUTATIONS[i]["id"], GameData.MUTATIONS[i + 1]["id"]]
		uid_seq += 1
		GameData.roster.append(f)

	var idx: int = 0
	while GameData.roster.size() < 50:
		var w: Dictionary = GameData.make_wild(5 + (idx * 3) % 45, idx % 5)
		w["uid"] = uid_seq
		uid_seq += 1
		var rar: int = 1 + (idx % 4)
		w["rar"] = rar
		w["pass"] = GameData.roll_passives(rar)
		if idx % 3 == 0:
			w["muts"] = [GameData.MUTATIONS[idx % GameData.MUTATIONS.size()]["id"]]
		elif idx % 5 == 0:
			w["muts"] = [
				GameData.MUTATIONS[idx % GameData.MUTATIONS.size()]["id"],
				GameData.MUTATIONS[(idx + 3) % GameData.MUTATIONS.size()]["id"],
			]
		GameData.roster.append(w)
		idx += 1

	GameData.team = [
		int(GameData.roster[0]["uid"]),
		int(GameData.roster[2]["uid"]),
		int(GameData.roster[4]["uid"]),
	]


func _mount_home() -> void:
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(_stage)

	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/bg_sky.gdshader")
	_bg_rect.material = sky_mat
	_stage.add_child(_bg_rect)

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_stage.add_child(_scroll)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_theme_constant_override("margin_right", 18)
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 18)
	_scroll.add_child(pad)

	var holo_mat := ShaderMaterial.new()
	holo_mat.shader = load("res://shaders/holo_foil.gdshader")

	_home = HOME_SCENE.instantiate() as ScreenBase
	_home.setup_shell(null, holo_mat)
	pad.add_child(_home)
	_home.on_show()


func _apply_mode(is_night: bool, win_size: Vector2i, scale: float, compact: bool) -> void:
	get_tree().root.theme = _theme_night if is_night else _theme_day
	get_tree().root.size = win_size
	get_tree().root.content_scale_factor = scale
	var mat: ShaderMaterial = _bg_rect.material as ShaderMaterial
	mat.set_shader_parameter("night_mode", 1.0 if is_night else 0.0)
	mat.set_shader_parameter("top_col", UiTokens.col("sky_top", is_night))
	mat.set_shader_parameter("bot_col", UiTokens.col("sky_bottom", is_night))
	_home.set_compact(compact)
	await frames(4)


func _verify_partial_updates_and_features() -> void:
	var cards: Array[Node] = _find_cards()
	check(cards.size() == 50, "50 pooled CreatureCards created (%d)" % cards.size())
	var subviews: Array[Node] = find_all(_home, "SubViewportContainer")
	check(subviews.size() == 1, "exactly 1 CreatureView SubViewport on Home (%d)" % subviews.size())

	var hero_id: int = _home.get_node("Content/HeroPanel").get_instance_id()
	var view_id: int = _home.hero_view.get_instance_id()
	var slot_ids: Array[int] = [
		_home.get_node("Content/TeamCard/TeamVBox/TeamSlotsRow/Slot0").get_instance_id(),
		_home.get_node("Content/TeamCard/TeamVBox/TeamSlotsRow/Slot1").get_instance_id(),
		_home.get_node("Content/TeamCard/TeamVBox/TeamSlotsRow/Slot2").get_instance_id(),
	]
	var card_ids: Array[int] = []
	for c in cards:
		card_ids.append(c.get_instance_id())

	# 1) currency_changed partial update (crystals pay for Mutate)
	var prev_crys: int = GameData.currency("crystal")
	GameData.spend({"crystal": prev_crys})
	await frames(3)
	var mut_btns: Array[Button] = find_buttons(_home, "Мутировать")
	check(
		not mut_btns.is_empty() and mut_btns[0].disabled,
		"Mutate button disabled when crystals < 30"
	)
	GameData.grant({"crystal": maxi(300, prev_crys)})
	await frames(3)
	check(
		not mut_btns.is_empty() and not mut_btns[0].disabled,
		"Mutate button enabled when crystals >= 30"
	)

	# 2) team_changed partial update
	var rm_uid: int = int(GameData.team[2])
	GameData.team_remove(rm_uid)
	await frames(3)
	GameData.team_add(rm_uid)
	await frames(3)

	# 3) sort preserves selection & filter updates selection when hidden
	var sort_bar: SortFilterBar = (
		_home.get_node("Content/RosterSection/SortFilterBar") as SortFilterBar
	)
	var leg2_uid: int = int(GameData.roster[1]["uid"])
	_home.select_uid(leg2_uid)
	await frames(2)
	var lvl_btn: Button = sort_bar.find_child("SortBtn_level", true, false) as Button
	lvl_btn.pressed.emit()
	await frames(3)
	check(Settings.get_value("home_sort", "") == "level", "SortFilterBar persists home_sort")
	var selected_cards: Array[CreatureCard] = []
	for c in _find_cards():
		var cc: CreatureCard = c as CreatureCard
		if cc.button_pressed:
			selected_cards.append(cc)
	check(
		selected_cards.size() == 1 and selected_cards[0].uid == leg2_uid,
		"selection survives sorting"
	)

	# Filter to fire (el 0): leg2 is 8_9 so hidden -> selects first visible fire creature
	var fire_btn: Button = sort_bar.find_child("FilterEl_0", true, false) as Button
	fire_btn.pressed.emit()
	await frames(3)
	check(int(Settings.get_value("home_filter", -1)) == 0, "SortFilterBar persists home_filter")
	var fire_cards: Array[Node] = _find_cards()
	check(fire_cards.size() > 0 and fire_cards.size() < 50, "fire filter narrows grid")
	check(
		(fire_cards[0] as CreatureCard).button_pressed,
		"filter hiding selection picks first visible"
	)

	# select_uid of hidden creature clears filter and selects it
	_home.select_uid(leg2_uid)
	await frames(3)
	check(_find_cards().size() == 50, "select_uid of filtered-out creature clears filter")
	var rar_btn: Button = sort_bar.find_child("SortBtn_rarity", true, false) as Button
	rar_btn.pressed.emit()
	await frames(3)

	# 4) MutateDialog lock keeps locked mutation
	var test_uid: int = int(GameData.roster[4]["uid"])
	var test_p: Dictionary = GameData.get_by_uid(test_uid)
	var keep_id: String = str(test_p["muts"][0])
	_home.open_mutate_dialog(test_uid)
	var mut_dlg: MutateDialog = _home.get_node("ModalLayer/MutateDialog") as MutateDialog
	mut_dlg.set_lock_index(0)
	await frames(2)
	var prev_lbl: Label = mut_dlg.find_child("PreviewLabel", true, false) as Label
	check(
		prev_lbl != null and prev_lbl.text.find("останется") != -1,
		"MutateDialog preview shows locked keep/replace text"
	)
	var mut_ok: Button = mut_dlg.find_child("MutateConfirmBtn", true, false) as Button
	mut_ok.pressed.emit()
	await frames(3)
	check(str(test_p["muts"][0]) == keep_id, "MutateDialog lock 0 keeps slot 0 mutation")
	mut_dlg.close_dialog()
	await frames(2)

	# 5) RenameDialog updates display_name and resets cleanly
	var orig_nm: String = str(test_p["name"])
	_home.open_rename_dialog(test_uid)
	var ren_dlg: RenameDialog = _home.get_node("ModalLayer/RenameDialog") as RenameDialog
	var nick_in: LineEdit = ren_dlg.find_child("NickInput", true, false) as LineEdit
	nick_in.text = "Звёздочка"
	var save_btn: Button = ren_dlg.find_child("RenameSaveBtn", true, false) as Button
	save_btn.pressed.emit()
	await frames(3)
	check(GameData.display_name(test_p) == "Звёздочка", "RenameDialog sets nickname")
	_home.open_rename_dialog(test_uid)
	var reset_btn: Button = ren_dlg.find_child("ResetNameBtn", true, false) as Button
	reset_btn.pressed.emit()
	await frames(3)
	check(GameData.display_name(test_p) == orig_nm, "RenameDialog resets nickname")

	# 6) CreatureCard hooks: set_disabled_reason + set_read_only
	var probe_card: CreatureCard = cards[1] as CreatureCard
	probe_card.set_disabled_reason("Второй родитель")
	check(
		probe_card.disabled and probe_card.tooltip_text == "Второй родитель",
		"CreatureCard.set_disabled_reason disables card and sets tooltip"
	)
	probe_card.set_disabled_reason("")
	check(not probe_card.disabled, "CreatureCard.set_disabled_reason('') re-enables card")
	probe_card.set_read_only(true)
	check(
		not probe_card.toggle_mode and not probe_card.disabled,
		"CreatureCard.set_read_only(true) disables toggle without greying out"
	)
	probe_card.set_read_only(false)

	# 7) handle_browse
	_home.set_hero_idx(0)
	await frames(2)
	var before_idx: int = _home.hero_idx
	_home.handle_browse(1)
	await frames(2)
	check(_home.hero_idx == before_idx + 1, "handle_browse(1) advances hero_idx")
	_home.handle_browse(-1)
	await frames(2)
	check(_home.hero_idx == before_idx, "handle_browse(-1) returns hero_idx")

	# 8) Confirm ZERO node rebuilds across all updates
	var same_hero: bool = _home.get_node("Content/HeroPanel").get_instance_id() == hero_id
	var same_view: bool = _home.hero_view.get_instance_id() == view_id
	var team_row: Node = _home.get_node("Content/TeamCard/TeamVBox/TeamSlotsRow")
	var same_slots: bool = (
		team_row.get_node("Slot0").get_instance_id() == slot_ids[0]
		and team_row.get_node("Slot1").get_instance_id() == slot_ids[1]
		and team_row.get_node("Slot2").get_instance_id() == slot_ids[2]
	)
	var cards_after: Array[Node] = _find_cards()
	var same_cards: bool = cards_after.size() == card_ids.size()
	if same_cards:
		for i in range(card_ids.size()):
			if cards_after[i].get_instance_id() != card_ids[i]:
				same_cards = false
				break
	check(same_hero and same_view, "HeroPanel & CreatureView instance ids preserved")
	check(same_slots, "TeamSlot instance ids preserved")
	check(same_cards, "all 50 CreatureCard pool instance ids preserved")

	# 9) 50-pet frame time check after portraits baked
	var t0: int = Time.get_ticks_usec()
	for _i in 30:
		await get_tree().process_frame
	var avg_ms: float = float(Time.get_ticks_usec() - t0) / 30000.0
	print("SMOKE info: Home 50 pets avg frame time = %.2f ms" % avg_ms)

	_check_button_sizes(48.0, "normal")
	_check_no_emoji()


func _find_cards() -> Array[Node]:
	var grid: GridContainer = _home.get_node("Content/RosterSection/RosterGrid") as GridContainer
	var out: Array[Node] = []
	for c in grid.get_children():
		if c is CreatureCard and (c as Control).visible:
			out.append(c)
	return out


func _find_outsider_uid() -> int:
	for p_v in GameData.roster:
		var p: Dictionary = p_v
		var u: int = int(p["uid"])
		if not GameData.is_in_team(u):
			return u
	return int(GameData.roster[1]["uid"])


func _check_button_sizes(min_px: float, mode_tag: String) -> void:
	var small: PackedStringArray = []
	for n in find_all(_home, "Button"):
		var b: Button = n as Button
		if b.is_visible_in_tree():
			if b.size.x < min_px - 0.5 or b.size.y < min_px - 0.5:
				small.append("%s(%dx%d)" % [b.name, int(b.size.x), int(b.size.y)])
	check(small.is_empty(), "%s buttons >= %dpx %s" % [mode_tag, int(min_px), small])


func _check_no_emoji() -> void:
	var bad: PackedStringArray = []
	for t in ui_texts(_home):
		for i in range(t.length()):
			var cp: int = t.unicode_at(i)
			if cp >= 0x1F300 or (cp >= 0x2600 and cp <= 0x27BF):
				bad.append(t)
				break
	check(bad.is_empty(), "no emoji in Home UI texts %s" % [bad])


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(_out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
