extends "res://__smoke/smoke_base.gd"
## Visual contact sheets for all SVG icons + IconChip / RarityStars on night and day surfaces.

const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")
const RARITY_STARS_SCENE: PackedScene = preload("res://ui/rarity_stars.tscn")

const NIGHT_BG := Color("#1e123c")
const NIGHT_TILE := Color("#2b1c54")
const NIGHT_TEXT := Color("#ede6ff")
const NIGHT_DIM := Color("#b7a7e0")

const DAY_BG := Color("#f4eefc")
const DAY_TILE := Color("#e5daf7")
const DAY_TEXT := Color("#231338")
const DAY_DIM := Color("#533d78")

var out_dir: String = ""
var canvas: Control = null


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	await frames(2)

	var n_icons: int = UiIcons.IDS.size()
	_build_overview_sheet(true, "Night — all %d icons (52 px) + IconChip & RarityStars" % n_icons)
	await frames(3)
	await _shot("icons_night_64")

	_build_overview_sheet(false, "Day — all %d icons (52 px) + IconChip & RarityStars" % n_icons)
	await frames(3)
	await _shot("icons_day_64")

	_build_sizes_sheet(0, 38, true, "Night — scale check 24 / 32 / 48 / 64 px (1/2)")
	await frames(3)
	await _shot("icons_sizes_night_a")

	_build_sizes_sheet(38, n_icons, true, "Night — scale check 24 / 32 / 48 / 64 px (2/2)")
	await frames(3)
	await _shot("icons_sizes_night_b")

	_build_small_day_sheet("Day — small-size readability 24 px & 32 px (all %d icons)" % n_icons)
	await frames(3)
	await _shot("icons_small_day")

	_build_stage3_icons_sheet()
	await frames(3)
	await _shot("icons_stage3_new")

	_clear_canvas()
	var n_svg: int = 0
	for f: String in DirAccess.get_files_at("res://assets/icons"):
		if f.ends_with(".svg"):
			n_svg += 1
	check(
		n_icons == n_svg and n_icons >= 76,
		"%d icons in UiIcons.IDS = %d SVG files in assets/icons" % [n_icons, n_svg]
	)
	finish()


func _clear_canvas() -> void:
	if canvas != null and is_instance_valid(canvas):
		canvas.queue_free()
		canvas = null


func _make_root(night: bool, title: String) -> VBoxContainer:
	_clear_canvas()
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(canvas)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = NIGHT_BG if night else DAY_BG
	canvas.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	canvas.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var hdr := Label.new()
	hdr.text = title
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", NIGHT_TEXT if night else DAY_TEXT)
	vbox.add_child(hdr)
	return vbox


func _tile_box(night: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = NIGHT_TILE if night else DAY_TILE
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


func _icon_rect(tex: Texture2D, px: int) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(px, px)
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tr


func _build_overview_sheet(night: bool, title: String) -> void:
	var vbox: VBoxContainer = _make_root(night, title)
	var grid := GridContainer.new()
	grid.columns = 13
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(grid)

	var sb: StyleBoxFlat = _tile_box(night)
	var cap_col: Color = NIGHT_DIM if night else DAY_DIM
	for id: String in UiIcons.IDS:
		var cell := PanelContainer.new()
		cell.add_theme_stylebox_override("panel", sb)
		cell.custom_minimum_size = Vector2(90, 82)
		grid.add_child(cell)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 3)
		cell.add_child(cv)

		cv.add_child(_icon_rect(UiIcons.get_icon(id), 52))

		var lbl := Label.new()
		lbl.text = id
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", cap_col)
		cv.add_child(lbl)

	# Bottom component demo strip: IconChip & RarityStars (2 clean rows)
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", sb)
	vbox.add_child(strip)

	var strip_v := VBoxContainer.new()
	strip_v.add_theme_constant_override("separation", 8)
	strip.add_child(strip_v)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	row1.alignment = BoxContainer.ALIGNMENT_CENTER
	strip_v.add_child(row1)

	var demos: Array = [
		[UiIcons.get_icon("custard"), "1 250", "Пузи-крем", &"ChipPanel"],
		[UiIcons.element(0), "Пламя", "Стихия: Пламя", &"ElementChip_fire"],
		[UiIcons.element(4), "Лёд", "Стихия: Лёд", &"ElementChip_ice"],
		[UiIcons.element(9), "Космос", "Стихия: Космос", &"ElementChip_star"],
		[UiIcons.stat(0), "94", "Здоровье", &"ChipPanel"],
		[UiIcons.stat(1), "82", "Атака", &"ChipPanel"],
		[UiIcons.get_icon("mutation"), "", "Только иконка (tooltip)", &"ChipPanel"],
		[UiIcons.status("burn"), "", "Ожог (tooltip)", &"ChipPanel"],
	]
	for d in demos:
		var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
		row1.add_child(chip)
		chip.setup(d[0] as Texture2D, String(d[1]), String(d[2]), d[3] as StringName)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 20)
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	strip_v.add_child(row2)
	for rar: int in [1, 2, 3, 4, 5]:
		var rs_box := HBoxContainer.new()
		rs_box.add_theme_constant_override("separation", 6)
		row2.add_child(rs_box)
		rs_box.add_child(_icon_rect(UiIcons.rarity(rar), 24))
		var rs: RarityStars = RARITY_STARS_SCENE.instantiate() as RarityStars
		rs_box.add_child(rs)
		rs.set_rarity(rar)
		rs.set_star_size(22)


func _build_sizes_sheet(start_idx: int, end_idx: int, night: bool, title: String) -> void:
	var vbox: VBoxContainer = _make_root(night, title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(grid)

	var sb: StyleBoxFlat = _tile_box(night)
	var cap_col: Color = NIGHT_TEXT if night else DAY_TEXT
	var sizes: Array[int] = [24, 32, 48, 64]
	for i in range(start_idx, mini(end_idx, UiIcons.IDS.size())):
		var id: String = UiIcons.IDS[i]
		var tex: Texture2D = UiIcons.get_icon(id)

		var cell := PanelContainer.new()
		cell.add_theme_stylebox_override("panel", sb)
		cell.custom_minimum_size = Vector2(300, 78)
		grid.add_child(cell)

		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.add_theme_constant_override("separation", 8)
		cell.add_child(row)

		var lbl := Label.new()
		lbl.text = id
		lbl.custom_minimum_size = Vector2(88, 0)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", cap_col)
		row.add_child(lbl)

		for px: int in sizes:
			row.add_child(_icon_rect(tex, px))


func _build_small_day_sheet(title: String) -> void:
	var vbox: VBoxContainer = _make_root(false, title)
	var grid := GridContainer.new()
	grid.columns = 13
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(grid)

	var sb: StyleBoxFlat = _tile_box(false)
	for id: String in UiIcons.IDS:
		var tex: Texture2D = UiIcons.get_icon(id)
		var cell := PanelContainer.new()
		cell.add_theme_stylebox_override("panel", sb)
		cell.custom_minimum_size = Vector2(90, 66)
		grid.add_child(cell)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 4)
		cell.add_child(cv)

		var pair := HBoxContainer.new()
		pair.alignment = BoxContainer.ALIGNMENT_CENTER
		pair.add_theme_constant_override("separation", 8)
		cv.add_child(pair)
		pair.add_child(_icon_rect(tex, 24))
		pair.add_child(_icon_rect(tex, 32))

		var lbl := Label.new()
		lbl.text = id
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", DAY_DIM)
		cv.add_child(lbl)


func _build_stage3_icons_sheet() -> void:
	var new_ids: Array[String] = [
		"rename", "sort", "filter", "flag", "dna",
		"capsule", "heart", "unlock", "eye", "retry",
		"target", "recipe", "hourglass",
	]
	var vbox: VBoxContainer = _make_root(
		true, "Stage 3 — 13 new icons (24 / 32 / 48 / 64 px, Night & Day)"
	)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	vbox.add_child(cols)
	for night: bool in [true, false]:
		var bg_p := PanelContainer.new()
		var bg_sb := StyleBoxFlat.new()
		bg_sb.bg_color = NIGHT_BG if night else DAY_BG
		bg_sb.set_corner_radius_all(14)
		bg_sb.set_content_margin_all(10)
		bg_p.add_theme_stylebox_override("panel", bg_sb)
		bg_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(bg_p)

		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 8)
		g.add_theme_constant_override("v_separation", 6)
		bg_p.add_child(g)
		var sb: StyleBoxFlat = _tile_box(night)
		var cap_col: Color = NIGHT_TEXT if night else DAY_TEXT
		for id: String in new_ids:
			var tex: Texture2D = UiIcons.get_icon(id)
			var cell := PanelContainer.new()
			cell.add_theme_stylebox_override("panel", sb)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g.add_child(cell)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			cell.add_child(row)
			var l := Label.new()
			l.text = id
			l.custom_minimum_size = Vector2(74, 0)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_font_size_override("font_size", 12)
			l.add_theme_color_override("font_color", cap_col)
			row.add_child(l)
			for px: int in [24, 32, 48, 64]:
				row.add_child(_icon_rect(tex, px))


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
