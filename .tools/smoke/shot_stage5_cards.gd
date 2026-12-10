extends "res://__smoke/smoke_base.gd"

const ASTRA: String = "8_9_4"
const SOLAR: String = "0_3_4"
const CRYO: String = "4_7_4"
const SHOT_MOUSE_ID: int = 37

var _out_dir: String
var _main: Control
var _legends: ScreenBase
var _scroll: ScrollContainer
var _previous_mouse: Vector2
var _measuring_hover: bool = false


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out_dir = arg.substr(8)
	Settings.set_graphics_3d(true)
	Settings.set_quality("high")
	_main = await spawn_main() as Control
	_legends = _main.call("get_screen", "supremes") as ScreenBase
	_scroll = _main.find_child("ContentScroll", true, false) as ScrollContainer
	var astra: Dictionary = GameData.make_supreme_demo(ASTRA)
	astra["uid"] = 91
	var solar: Dictionary = GameData.make_supreme_demo(SOLAR)
	solar["uid"] = 92
	GameData.roster.append(astra)
	GameData.roster.append(solar)
	GameData.roster_changed.emit()

	await _view(false, true)
	_main.call("_show_tab", "supremes")
	_legends.call("set_art_mode", true)
	await wait(0.35)
	await _shot("grid_art_night")
	_legends.call("set_art_mode", false)
	while Portraits.pending_count() > 0:
		await frames(2)
	await _shot("grid_model_night")
	_legends.call("set_art_mode", true)
	await _profile_hover()
	await _shot_reveal(astra, "reveal_night")
	await _shot_cutin(astra, "mega_night", false)

	await _view(true, false)
	_main.call("_show_tab", "supremes")
	_legends.call("set_art_mode", true)
	_scroll.scroll_vertical = 0
	await wait(0.35)
	await _shot("grid_art_day_compact")
	await _verify_touch()
	_legends.call("open_detail", CRYO)
	await frames(5)
	await _shot("profile_locked_day_compact")
	_legends.call("close_detail")
	await _shot_reveal(solar, "reveal_day_compact")
	await _shot_cutin(solar, "ult_day_compact", true)
	await _bench_twelve(astra)

	Platform.clear_force()
	UiWindow.clear_override()
	finish()


func _view(compact: bool, night: bool) -> void:
	DisplayServer.window_set_size(Vector2i(1280, 820))
	Platform.force_phone(compact)
	UiWindow.set_override(compact, 1.5 if compact else 1.0)
	GameData.night_mode = night
	UiWindow.apply_theme(night)
	_main.call("_apply_sky")
	await frames(6)


func _input(event: InputEvent) -> void:
	if _measuring_hover and event is InputEventMouseMotion and event.device != SHOT_MOUSE_ID:
		get_viewport().set_input_as_handled()


func _profile_hover() -> void:
	_legends.call("open_detail", ASTRA)
	await frames(5)
	var detail: LegendDetail = _legends.get_node("DetailLayer/LegendDetail") as LegendDetail
	var card: ArtCard = detail.find_child("ArtCard", true, false) as ArtCard
	if card == null:
		check(false, "profile mounts ArtCard")
		return
	_measuring_hover = true
	card.set_sweep_time(0.0)
	await _hover(card, Vector2(0.12, 0.25))
	var a: Image = await _shot("profile_hover_left_night")
	await _hover(card, Vector2(0.84, 0.60))
	var b: Image = await _shot("profile_hover_right_night")
	_check_foil_shift(card, a, b)
	card.set_sweep_time(-1.0)
	_mouse_at(Vector2(24.0, 24.0))
	_measuring_hover = false
	_legends.call("close_detail")


func _hover(card: ArtCard, uv: Vector2) -> void:
	# Re-aim after the layout settles and finish the fade before requesting the frame.
	await frames(2)
	_mouse_at(card.get_global_transform_with_canvas() * (card.size * uv))
	card._process(ArtCard.FADE_IN)
	var mat: ShaderMaterial = (card.get_node("Foil") as TextureRect).material as ShaderMaterial
	var pointer: Vector2 = mat.get_shader_parameter(&"pointer_uv")
	check(pointer.distance_to(uv) < 0.02, "GUI motion aims at %s, got %s" % [uv, pointer])
	check(float(mat.get_shader_parameter(&"hover")) > 0.99, "hover fully blended for frame")


func _mouse_at(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.device = SHOT_MOUSE_ID
	event.position = at
	event.global_position = at
	event.relative = at - _previous_mouse
	_previous_mouse = at
	get_viewport().push_input(event, true)


func _check_foil_shift(card: ArtCard, a: Image, b: Image) -> void:
	var frame_change: float = 0.0
	var art_change: float = 0.0
	for i: int in range(5):
		var left_y: float = card.size.y * (0.23 + 0.025 * i)
		var right_y: float = card.size.y * (0.54 + 0.025 * i)
		frame_change += _pixel_difference(card, a, b, Vector2(5.0, left_y))
		frame_change += _pixel_difference(card, a, b, Vector2(card.size.x - 5.0, right_y))
		art_change += _pixel_difference(card, a, b, Vector2(card.size.x * 0.27, left_y))
		art_change += _pixel_difference(card, a, b, Vector2(card.size.x * 0.72, right_y))
	check(frame_change > art_change and art_change > 0.01,
		"rendered hover shift is stronger on frame (%.3f) than art (%.3f)" % [
			frame_change / 10.0, art_change / 10.0,
		])


func _pixel_difference(card: ArtCard, a: Image, b: Image, pos: Vector2) -> float:
	var scale_to_image: Vector2 = Vector2(a.get_size()) / get_viewport().get_visible_rect().size
	var screen: Vector2 = (card.get_global_transform_with_canvas() * pos) * scale_to_image
	var at := Vector2i(screen)
	var d: Color = a.get_pixelv(at) - b.get_pixelv(at)
	return absf(d.r) + absf(d.g) + absf(d.b)


func _verify_touch() -> void:
	var grid: GridContainer = _legends.get_node("Content/LegendsGrid") as GridContainer
	var face: ArtCard = grid.get_child(0).find_child("ArtCard", true, false) as ArtCard
	var start: Vector2 = face.get_global_rect().get_center()
	_touch(start, true)
	await frames(2)
	_touch(start, false)
	await frames(3)
	check(_legends.call("is_detail_open"), "touch tap on art opens the profile")
	_main.call("_handle_back")
	check(not _legends.call("is_detail_open"), "back closes the profile")
	await frames(3)
	start = face.get_global_rect().get_center() + Vector2(40.0, 0.0)
	var old: int = _scroll.scroll_vertical
	_touch(start, true)
	await frames(1)
	check(int(face.get("_touch_id")) == 0, "art tracks the pressed finger")
	var pos: Vector2 = start
	for _i: int in range(10):
		var drag := InputEventScreenDrag.new()
		drag.relative = Vector2(0.0, -16.0)
		pos += drag.relative
		drag.position = pos
		_push_touch(drag)
		await frames(1)
	_touch(pos, false)
	await frames(3)
	check(int(face.get("_touch_id")) == -1, "art releases tracked finger after scroll")
	check(_scroll.scroll_vertical > old, "touch drag starting on art scrolls the list")
	check(not _legends.call("is_detail_open"), "drag does not open a profile")


func _touch(pos: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = pos
	event.pressed = pressed
	_push_touch(event)


func _push_touch(event: InputEvent) -> void:
	Input.parse_input_event(event.xformed_by(get_viewport().get_screen_transform()))


func _shot_reveal(legend: Dictionary, tag: String) -> void:
	_main.call("_show_tab", "summon")
	await wait(0.32)
	var lab: ScreenBase = _main.call("get_screen", "summon") as ScreenBase
	lab.call("show_reveal", legend, true)
	var reveal: RevealOverlay = lab.call("get_reveal_overlay") as RevealOverlay
	await frames(6)
	var art: Control = reveal.find_child("ArtCard", true, false) as Control
	check(art != null and art.is_visible_in_tree(), "final reveal uses ArtCard")
	await _shot(tag)
	_main.call("_handle_back")
	check(not reveal.is_open(), "back closes the reveal")


func _shot_cutin(data: Dictionary, tag: String, ult: bool) -> void:
	var cutin: Control = UltCutin.new() if ult else MegaCutin.new()
	_main.add_child(cutin)
	cutin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await frames(2)
	if ult:
		(cutin as UltCutin).play(GameData.ULTS[SOLAR], SOLAR, "en")
		(cutin as UltCutin)._elapsed = 0.48
		(cutin as UltCutin)._layout_labels(0.46)
	else:
		(cutin as MegaCutin).play("pl", data, "Затмение", Color("#7c5cff"))
		(cutin as MegaCutin).seek_for_preview(0.48)
	cutin.set_process(false)
	var art: Control = cutin.get_node("ArtCard") as Control
	check(art.is_visible_in_tree(), "cut-in uses ArtCard")
	await frames(3)
	await _shot(tag)
	cutin.queue_free()
	await frames(2)


func _bench_twelve(data: Dictionary) -> void:
	_main.hide()
	var cards: Array[ArtCard] = []
	var tex: Texture2D = ArtCard.load_art(str(data["art"]))
	var vsync: DisplayServer.VSyncMode = DisplayServer.window_get_vsync_mode()
	var fps: int = Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i: int in range(12):
		var card := ArtCard.new()
		card.position = Vector2(14.0 + float(i % 4) * 176.0, 14.0 + floorf(float(i) / 4.0) * 160.0)
		card.size = Vector2(166.0, 150.0)
		add_child(card)
		card.set_compact(true)
		card.set_interactive(false)
		card.bind(data, tex)
		cards.append(card)
	await frames(30)
	var start: int = Time.get_ticks_usec()
	var active: int = 0
	for card: ArtCard in cards:
		active += int(card.is_processing())
	await frames(90)
	var ms: float = float(Time.get_ticks_usec() - start) / 90000.0
	print("SMOKE info: 12 foil cards GL Compatibility avg %.2f ms; %d process callbacks" % [
		ms, active,
	])
	check(active == 0, "12 idle cards use shader time only")
	DisplayServer.window_set_vsync_mode(vsync)
	Engine.max_fps = fps


func _shot(tag: String) -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if not _out_dir.is_empty():
		var path: String = _out_dir.path_join("stage5_cards_" + tag + ".png")
		check(img.save_png(path) == OK, "saved %s" % path.get_file())
	return img
