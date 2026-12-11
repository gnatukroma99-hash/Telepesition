extends "res://tests/test_case.gd"
## Unit tests for UiIcons, SVG assets, IconChip and RarityStars.

const REQUIRED_IDS: Array[String] = [
	"custard",
	"tab_home", "tab_lab", "tab_arena", "tab_legends", "tab_goals",
	"el_fire", "el_water", "el_leaf", "el_bolt", "el_ice",
	"el_wind", "el_earth", "el_light", "el_shadow", "el_star",
	"rar_1", "rar_2", "rar_3", "rar_4", "rar_5",
	"st_burn", "st_stun", "st_freeze", "st_curse",
	"mutation", "crown", "lock", "day", "night", "settings",
	"star", "star_empty",
	"stat_hp", "stat_atk", "stat_def", "stat_mag", "stat_spd",
	"arrow_left", "arrow_right", "close", "check", "team",
	"release", "art", "model", "sound", "music",
	"fullscreen", "vibration", "shake", "speed", "battery", "reset",
	"trophy", "swords", "heal", "mutagen", "breed",
	"xp", "passive", "ult", "info", "warning",
	"rename", "sort", "filter", "flag", "dna",
	"capsule", "heart", "unlock", "eye", "retry",
	"target", "recipe", "hourglass",
	"finger", "heart_outline", "postcard", "pumpkin",
	"exp", "scroll", "star_scroll", "crystal", "chest", "auto",
]


func test_required_ids_and_uniqueness() -> void:
	var seen: Dictionary = {}
	for id: String in UiIcons.IDS:
		ok(not seen.has(id), "duplicate id in UiIcons.IDS: %s" % id)
		seen[id] = true
	for req: String in REQUIRED_IDS:
		ok(seen.has(req), "missing required id in UiIcons.IDS: %s" % req)


func test_all_svgs_exist_load_and_match_style() -> void:
	var forbidden: Array[String] = [
		"<text", "<filter", "<mask", "<style", "lineargradient", "radialgradient",
	]
	for id: String in UiIcons.IDS:
		var path: String = "%s/%s.svg" % [UiIcons.ICON_DIR, id]
		ok(FileAccess.file_exists(path), "SVG file missing: %s" % path)
		var svg_text: String = FileAccess.get_file_as_string(path)
		ok(
			svg_text.find('viewBox="0 0 64 64"') != -1,
			"SVG %s missing viewBox 0 0 64 64" % id,
		)
		var low: String = svg_text.to_lower()
		ok(low.find("#231338") != -1, "SVG %s missing outline #231338" % id)
		for bad: String in forbidden:
			ok(low.find(bad) == -1, "SVG %s uses unsupported tag %s" % [id, bad])

		var tex: Texture2D = UiIcons.get_icon(id)
		ok(tex != null, "UiIcons.get_icon(%s) returned null" % id)
		if tex != null:
			if UiIcons.KIT_ICONS.has(id):
				eq(
					tex, UiKit.tex(str(UiIcons.KIT_ICONS[id])),
					"kit icon %s maps to UiKit" % id,
				)
			else:
				eq(tex.get_width(), 64, "SVG %s width" % id)
				eq(tex.get_height(), 64, "SVG %s height" % id)
			ok(UiIcons.get_icon(id) == tex, "UiIcons.get_icon(%s) is cached" % id)


func test_missing_icon_returns_null() -> void:
	eq(UiIcons.get_icon(""), null, "empty id returns null")
	eq(UiIcons.get_icon("nonexistent_icon_xyz"), null, "missing id returns null")


func test_helpers_map_elements_rarities_statuses_stats() -> void:
	for i in GameData.ELEMENTS.size():
		var el_dict: Dictionary = GameData.ELEMENTS[i]
		var el_id: String = str(el_dict["id"])
		var tex: Texture2D = UiIcons.element(i)
		ok(tex != null, "UiIcons.element(%d) non-null" % i)
		eq(tex, UiIcons.get_icon("el_" + el_id), "element %d maps to el_%s" % [i, el_id])
	eq(UiIcons.element(-1), null, "element(-1) returns null")
	eq(UiIcons.element(99), null, "element(99) returns null")

	for rar_key in GameData.RARITIES.keys():
		var rar: int = int(rar_key)
		var tex: Texture2D = UiIcons.rarity(rar)
		ok(tex != null, "UiIcons.rarity(%d) non-null" % rar)
		eq(tex, UiIcons.get_icon("rar_%d" % rar), "rarity %d maps to rar_%d" % [rar, rar])
	eq(UiIcons.rarity(0), null, "rarity(0) returns null")
	eq(UiIcons.rarity(6), null, "rarity(6) returns null")

	for st_key in GameData.STATUS_NAMES.keys():
		var st_id: String = str(st_key)
		var tex: Texture2D = UiIcons.status(st_id)
		ok(tex != null, "UiIcons.status(%s) non-null" % st_id)
		eq(tex, UiIcons.get_icon("st_" + st_id), "status %s maps to st_%s" % [st_id, st_id])
	eq(UiIcons.status(""), null, "status('') returns null")
	eq(UiIcons.status("unknown_status"), null, "status('unknown') returns null")

	var expected_stats: Array[String] = [
		"stat_hp", "stat_atk", "stat_def", "stat_mag", "stat_spd",
	]
	for i in expected_stats.size():
		var tex: Texture2D = UiIcons.stat(i)
		ok(tex != null, "UiIcons.stat(%d) non-null" % i)
		eq(tex, UiIcons.get_icon(expected_stats[i]), "stat %d maps to %s" % [i, expected_stats[i]])
	eq(UiIcons.stat(-1), null, "stat(-1) returns null")
	eq(UiIcons.stat(5), null, "stat(5) returns null")


func test_icon_chip_component() -> void:
	var scene: PackedScene = load("res://ui/icon_chip.tscn") as PackedScene
	ok(scene != null, "icon_chip.tscn loads")
	var chip: IconChip = scene.instantiate() as IconChip
	ok(chip != null, "icon_chip instantiates as IconChip")
	add_child(chip)

	var fire_tex: Texture2D = UiIcons.element(0)
	chip.setup(fire_tex, "Пламя", "Огненная стихия", &"ElementChip_fire")
	eq(chip.theme_type_variation, &"ElementChip_fire", "IconChip applies variation")
	eq(chip.tooltip_text, "Огненная стихия", "IconChip sets tooltip on root")
	var icon_node: TextureRect = chip.get_node("HBox/Icon") as TextureRect
	var lbl_node: Label = chip.get_node("HBox/Text") as Label
	eq(icon_node.texture, fire_tex, "IconChip sets icon texture")
	eq(icon_node.visible, true, "IconChip shows icon")
	eq(lbl_node.text, "Пламя", "IconChip sets text")
	eq(lbl_node.visible, true, "IconChip shows label when text non-empty")
	eq(lbl_node.theme_type_variation, &"ChipLabel", "IconChip label uses ChipLabel variation")

	chip.setup(fire_tex, "", "Только иконка")
	eq(chip.theme_type_variation, &"ChipPanel", "IconChip defaults to ChipPanel")
	eq(lbl_node.visible, false, "IconChip hides label when text empty")
	ok(chip.custom_minimum_size.y >= 32.0, "icon-only IconChip is at least 32 px tall")

	eq(chip.is_clickable(), false, "IconChip not clickable by default")
	eq(chip.mouse_default_cursor_shape, Control.CURSOR_ARROW, "default cursor is arrow")
	chip.set_clickable(true)
	eq(chip.is_clickable(), true, "IconChip set_clickable(true)")
	eq(
		chip.mouse_default_cursor_shape,
		Control.CURSOR_POINTING_HAND,
		"clickable IconChip uses hand cursor",
	)
	UiFx.hide_tooltip()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	chip._gui_input(ev)
	eq(UiFx.is_tooltip_visible(), true, "clicking clickable IconChip shows tooltip")
	UiFx.hide_tooltip()
	chip.set_clickable(false)
	eq(chip.mouse_default_cursor_shape, Control.CURSOR_ARROW, "non-clickable resets cursor")
	chip._gui_input(ev)
	eq(UiFx.is_tooltip_visible(), false, "non-clickable IconChip ignores click")
	chip.queue_free()


func test_rarity_stars_component() -> void:
	var scene: PackedScene = load("res://ui/rarity_stars.tscn") as PackedScene
	ok(scene != null, "rarity_stars.tscn loads")
	var stars: RarityStars = scene.instantiate() as RarityStars
	ok(stars != null, "rarity_stars instantiates as RarityStars")
	add_child(stars)

	stars.set_rarity(3)
	eq(stars.get_child_count(), 5, "RarityStars always has 5 star slots")
	var full_tex: Texture2D = UiIcons.get_icon("star")
	var empty_tex: Texture2D = UiIcons.get_icon("star_empty")
	for i in 5:
		var tr: TextureRect = stars.get_child(i) as TextureRect
		var want: Texture2D = full_tex if i < 3 else empty_tex
		eq(tr.texture, want, "star slot %d texture for rarity 3" % i)

	stars.set_star_size(28)
	var first_tr: TextureRect = stars.get_child(0) as TextureRect
	eq(first_tr.custom_minimum_size, Vector2(28, 28), "set_star_size updates min size")

	stars.set_rarity(9)
	eq((stars.get_child(4) as TextureRect).texture, full_tex, "rarity clamps to 5")
	stars.set_rarity(0)
	eq((stars.get_child(0) as TextureRect).texture, empty_tex, "rarity 0 shows all empty")
	stars.queue_free()
