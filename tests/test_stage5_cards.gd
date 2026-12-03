extends "res://tests/test_case.gd"

const LEGEND_SCENE: PackedScene = preload("res://ui/legend_card.tscn")
const KEY: String = "8_9_4"


func test_per_card_materials_share_shader_and_keep_phase_on_refresh() -> void:
	var data: Dictionary = GameData.make_supreme_demo(KEY)
	var tex: Texture2D = ArtCard.load_art(str(data["art"]))
	var template: ShaderMaterial = ArtCard.new_holo_template()
	var first: ArtCard = _mount_card(data, tex, false, template)
	var second: ArtCard = _mount_card(data, tex, false, template)
	var a: ShaderMaterial = _foil(first)
	var b: ShaderMaterial = _foil(second)
	ok(a != b and a != template and b != template, "one material per card")
	ok(a.shader == b.shader and a.shader == template.shader, "one shared shader")
	var phase: float = a.get_shader_parameter(&"phase")
	ok(phase != float(b.get_shader_parameter(&"phase")), "separate sweep phases")
	first.bind(data, tex, true, template)
	first.bind(data, tex, false, template)
	ok(_foil(first) == a, "refresh reuses material")
	near(float(a.get_shader_parameter(&"phase")), phase, 0.00001, "refresh keeps phase")
	first.free()
	second.free()


func test_rarity_name_elements_and_lock() -> void:
	var data: Dictionary = GameData.make_supreme_demo(KEY)
	var tex: Texture2D = ArtCard.load_art(str(data["art"]))
	var card: ArtCard = _mount_card(data, tex)
	var name_label: Label = card.get_node("NameBanner") as Label
	eq(name_label.text, data["name"], "name printed over art")
	ok(name_label.get_theme_font_size(&"font_size") >= 16, "normal card type >= 16")
	ok(name_label.position.y >= card.size.y * 0.5, "banner sits over the bottom of the art")
	var one: TextureRect = card.get_node("Element1/Icon") as TextureRect
	var two: TextureRect = card.get_node("Element2/Icon") as TextureRect
	ok(one.texture == UiIcons.element(8) and two.texture == UiIcons.element(9), "both elements")
	ok((card.get_node("CrownSeal") as Control).visible, "owned supreme shows crown")
	ok(not _foil(card).get_shader_parameter(&"locked"), "owned art is not a silhouette")

	card.set_compact(true)
	ok(name_label.get_theme_font_size(&"font_size") >= 16, "compact card type >= 16")
	card.bind(data, tex, true)
	ok(_foil(card).get_shader_parameter(&"locked"), "locked art takes the silhouette branch")
	ok((card.get_node("LockSeal") as Control).visible, "silhouette has a lock")
	ok(not (card.get_node("CrownSeal") as Control).visible, "locked card hides crown")
	var color_a: Color = (card.get("_frame") as StyleBoxFlat).border_color
	card.bind(data, tex)
	ok((card.get("_frame") as StyleBoxFlat).border_color.v > color_a.v, "lock dims the rim")
	data["supreme"] = false
	data["e2"] = data["e1"]
	for rarity: int in range(1, 6):
		data["rar"] = rarity
		card.bind(data, tex)
		var ink: Color = UiTokens.rarity_color(rarity)
		var sty: StyleBoxFlat = card.get("_frame") as StyleBoxFlat
		eq(_foil(card).get_shader_parameter(&"rarity_ink"), ink, "foil uses rarity %d" % rarity)
		eq(sty.border_color, ink.lightened(0.38), "rim uses rarity %d" % rarity)
		ok(not two.is_visible_in_tree(), "same element printed just once")
	card.free()


func test_mouse_and_touch_follow_then_return_to_sweep() -> void:
	var data: Dictionary = GameData.make_supreme_demo(KEY)
	var card: ArtCard = _mount_card(data, ArtCard.load_art(str(data["art"])))
	var mat: ShaderMaterial = _foil(card)
	var mouse := InputEventMouseMotion.new()
	mouse.position = card.size * Vector2(0.2, 0.3)
	card._gui_input(mouse)
	_aimed_at(mat, Vector2(0.2, 0.3), "mouse enters near upper left")
	card._process(0.2)
	eq(mat.get_shader_parameter(&"hover"), 1.0, "hover fades in")
	mouse.position = card.size * Vector2(0.8, 0.65)
	card._gui_input(mouse)
	_aimed_at(mat, Vector2(0.8, 0.65), "mouse moves the highlight")
	card.mouse_exited.emit()
	card._process(0.25)
	eq(mat.get_shader_parameter(&"hover"), 0.0, "mouse exit fades out")
	ok(not card.is_processing(), "idle sweep needs no process callback")

	var press := InputEventScreenTouch.new()
	press.index = 3
	press.pressed = true
	press.position = card.size * Vector2(0.45, 0.4)
	card._gui_input(press)
	_aimed_at(mat, Vector2(0.45, 0.4), "finger down")
	card._process(0.2)
	var drag := InputEventScreenDrag.new()
	drag.index = 4
	drag.position = card.size * Vector2(0.65, 0.6)
	card._gui_input(drag)
	_aimed_at(mat, Vector2(0.45, 0.4), "other finger ignored")
	drag.index = 3
	card._gui_input(drag)
	_aimed_at(mat, Vector2(0.65, 0.6), "pressed finger drags the highlight")
	press.pressed = false
	card._gui_input(press)
	card._process(0.25)
	eq(mat.get_shader_parameter(&"hover"), 0.0, "release returns to automatic sweep")
	mouse.device = InputEvent.DEVICE_ID_EMULATION
	card._gui_input(mouse)
	_aimed_at(mat, Vector2(0.65, 0.6), "emulated mouse does not re-arm hover")
	card.free()


func test_grid_art_routes_input_through_button_and_keeps_baked_model() -> void:
	var tile: LegendCard = LEGEND_SCENE.instantiate() as LegendCard
	add_child(tile)
	tile.set_compact(true)
	tile.bind({"key": KEY, "art_mode": true, "progress": {"owned": true}})
	# Let UiFx finish deferred SceneTree registration before checking and freeing the tile.
	await get_tree().process_frame
	var card: ArtCard = tile.find_child("ArtCard", true, false) as ArtCard
	ok(is_instance_valid(card) and card.is_visible_in_tree(), "grid uses ArtCard")
	if card != null:
		eq(tile.mouse_filter, Control.MOUSE_FILTER_PASS, "grid button passes to the list")
		eq(card.mouse_filter, Control.MOUSE_FILTER_PASS, "art forwards touch and clicks")
		_check_decorations(card)
		ok(not (tile.find_child("TitleRow") as Control).visible, "no duplicate grid name")
		ok(not (tile.find_child("PortraitRect") as Control).visible, "art replaces portrait")
		tile.set_art_mode(false)
		ok(not card.visible, "model hides card face")
		ok((tile.find_child("PortraitRect") as Control).visible, "model uses baked portrait slot")
		ok((tile.find_child("TitleRow") as Control).visible, "model restores name")
		card.set_interactive(false)
		eq(card.mouse_filter, Control.MOUSE_FILTER_IGNORE, "cut-ins are click-through")
	tile.free()


func _check_decorations(root: Node) -> void:
	for child: Node in root.get_children():
		if child is Control:
			eq((child as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, str(child.name))
		_check_decorations(child)


func _mount_card(
	data: Dictionary, tex: Texture2D, locked: bool = false, template: ShaderMaterial = null
) -> ArtCard:
	var card := ArtCard.new()
	card.size = Vector2(230.0, 244.0)
	add_child(card)
	card.bind(data, tex, locked, template)
	return card


func _aimed_at(mat: ShaderMaterial, expected: Vector2, message: String) -> void:
	var point: Vector2 = mat.get_shader_parameter(&"pointer_uv")
	ok(point.is_equal_approx(expected), message)


func _foil(card: ArtCard) -> ShaderMaterial:
	return (card.get_node("Foil") as TextureRect).material as ShaderMaterial
