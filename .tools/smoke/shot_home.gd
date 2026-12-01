extends "res://__smoke/smoke_base.gd"
## Review shots + partial-update verification for Супердом (screens/home.* + ui/{hero_panel,creature_card,team_slot}.*).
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

	_populate_fifty_pets()
	_mount_home()
	await _apply_mode(true, Vector2i(1280, 820), 1.0, false)
	await frames(8)

	await _verify_partial_updates_and_layout()

	# 1. 1280x820 Night — hero (Supreme Legend) + team + top of roster grid
	_home.set_hero_idx(0)
	_scroll.scroll_vertical = 0
	await frames(6)
	await _shot("home_1280_night")

	# 2. 1280x820 Night scrolled — team + 4-col grid of 50 pets with selected card highlighted
	_home.set_hero_idx(3)
	await frames(4)
	_scroll.scroll_vertical = 470
	await frames(4)
	await _shot("home_1280_night_grid")

	# 3. 1280x820 Day — hero + team + top cards
	_home.set_hero_idx(0)
	_scroll.scroll_vertical = 0
	await _apply_mode(false, Vector2i(1280, 820), 1.0, false)
	await frames(6)
	await _shot("home_1280_day")

	# 4. 1600x900 Night — wide desktop (with 1 empty team slot to inspect empty slot style)
	var third_uid: int = int(GameData.team[2])
	GameData.team_remove(third_uid)
	_home.set_hero_idx(1)
	_scroll.scroll_vertical = 0
	await _apply_mode(true, Vector2i(1600, 900), 1.0, false)
	await frames(6)
	await _shot("home_1600_night")
	GameData.team_add(third_uid)
	await frames(2)

	# 5. Compact — 1600x720 with content_scale_factor 1.5 and set_compact(true)
	_home.set_hero_idx(0)
	_scroll.scroll_vertical = 0
	await _apply_mode(true, Vector2i(1600, 720), 1.5, true)
	await frames(6)
	_check_button_sizes(56.0, "compact")
	await _shot("home_compact_night")

	_scroll.scroll_vertical = 420
	await frames(4)
	await _shot("home_compact_grid")

	# 5b. Strict compact — 1280x820 with content_scale_factor 1.5 (~853x547 logical)
	_scroll.scroll_vertical = 0
	await _apply_mode(true, Vector2i(1280, 820), 1.5, true)
	await frames(6)
	_check_button_sizes(56.0, "compact_853")
	await _shot("home_compact_853")

	_scroll.scroll_vertical = 420
	await frames(4)
	await _shot("home_compact_853_team")

	# 6. Release dialog on 1280x820 Night
	await _apply_mode(true, Vector2i(1280, 820), 1.0, false)
	_scroll.scroll_vertical = 0
	var outsider_idx: int = _find_outsider_idx()
	_home.set_hero_idx(outsider_idx)
	await frames(4)
	_home.open_release_dialog(GameData.roster[outsider_idx])
	await frames(4)
	await _shot("home_release_dialog")
	_home.handle_back()
	await frames(2)

	_stage.queue_free()
	await frames(4)
	finish()


func _populate_fifty_pets() -> void:
	GameData.roster.clear()
	GameData.team.clear()
	GameData.custard = 450

	var uid_seq: int = 100
	# 0: Supreme Legend (R5, mega + unique + stat passives + mutations + art)
	var leg: Dictionary = GameData.make_supreme_demo("0_8_4")
	leg["uid"] = uid_seq
	leg["xp"] = 850
	uid_seq += 1
	GameData.roster.append(leg)

	# 1: Second Supreme Legend
	var leg2: Dictionary = GameData.make_supreme_demo("8_9_4")
	leg2["uid"] = uid_seq
	leg2["lvl"] = 60
	uid_seq += 1
	GameData.roster.append(leg2)

	# 2-4: Founders with varied rarities & mutations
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

	# Fill up to 50 pets with varied wilds, rarities 1..4, and mutations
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


func _verify_partial_updates_and_layout() -> void:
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

	# 1) custard_changed partial update
	GameData.custard = 10
	await frames(3)
	var mut_btns: Array[Button] = find_buttons(_home, "Мутировать")
	check(not mut_btns.is_empty() and mut_btns[0].disabled, "Mutate button disabled when custard < 30")
	GameData.custard = 450
	await frames(3)
	check(not mut_btns.is_empty() and not mut_btns[0].disabled, "Mutate button enabled when custard >= 30")

	# 2) team_changed partial update
	var rm_uid: int = int(GameData.team[2])
	GameData.team_remove(rm_uid)
	await frames(3)
	GameData.team_add(rm_uid)
	await frames(3)

	# 3) roster_changed partial update
	GameData.mutate_existing(GameData.roster[2])
	await frames(3)

	# 4) handle_browse
	var before_idx: int = _home.hero_idx
	_home.handle_browse(1)
	await frames(2)
	check(_home.hero_idx == before_idx + 1, "handle_browse(1) advances hero_idx")
	_home.handle_browse(-1)
	await frames(2)
	check(_home.hero_idx == before_idx, "handle_browse(-1) returns hero_idx")

	# Confirm ZERO node rebuilds across custard/team/roster/browse updates
	var same_hero: bool = _home.get_node("Content/HeroPanel").get_instance_id() == hero_id
	var same_view: bool = _home.hero_view.get_instance_id() == view_id
	var same_slots: bool = (
		_home.get_node("Content/TeamCard/TeamVBox/TeamSlotsRow/Slot0").get_instance_id() == slot_ids[0]
		and _home.get_node("Content/TeamCard/TeamVBox/TeamSlotsRow/Slot1").get_instance_id() == slot_ids[1]
		and _home.get_node("Content/TeamCard/TeamVBox/TeamSlotsRow/Slot2").get_instance_id() == slot_ids[2]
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

	_check_button_sizes(48.0, "normal")
	_check_no_emoji()


func _find_cards() -> Array[Node]:
	var grid: GridContainer = _home.get_node("Content/RosterSection/RosterGrid") as GridContainer
	var out: Array[Node] = []
	for c in grid.get_children():
		if c is CreatureCard and (c as Control).visible:
			out.append(c)
	return out


func _find_outsider_idx() -> int:
	for i in range(GameData.roster.size()):
		if not GameData.is_in_team(int(GameData.roster[i]["uid"])):
			return i
	return 1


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
