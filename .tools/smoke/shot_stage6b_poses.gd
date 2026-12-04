extends "res://__smoke/smoke_base.gd"

const WIDTH: float = 1192.0
const COLUMN: float = WIDTH / 6.0
const VIEW_HEIGHT: float = 212.0
const VIEW_SCALE: float = 2.05
const CAPTIONS: Array[String] = ["Стоит", "Сидит", "Дремлет", "Шаг влево", "Шаг вправо", "Машет"]
const VARIANTS: Array[int] = [0, 0, 0, 3, 3, 1]

var _out_dir: String = ""
var _stage: Control


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out_dir = arg.substr(8)
	get_window().size = Vector2i(1280, 820)
	await frames(2)
	await _take_sheet(false)
	await _take_sheet(true)
	finish()


func _take_sheet(night: bool) -> void:
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_stage)
	var sky := Color("#171630") if night else Color("#d9e9ee")
	var tile := Color("#272447") if night else Color("#f0f7f3")
	var ink := Color("#f9e6d5") if night else Color("#233e45")
	var soft := Color("#c9bad5") if night else Color("#43666e")
	var ground := Color("#302951") if night else Color("#dbece5")
	_rect(Rect2(0, 0, 1280, 820), sky)
	_label(Rect2(44, 31, WIDTH, 48), "Дворик", ink, 36, HORIZONTAL_ALIGNMENT_LEFT)
	var phase: String = "Ночь" if night else "День"
	_label(Rect2(44, 45, WIDTH, 30), phase, soft, 21, HORIZONTAL_ALIGNMENT_RIGHT)
	_rect(Rect2(44, 97, WIDTH, 2), Color(soft, 0.32))
	for row: int in 2:
		var top: float = 116.0 + float(row) * 321.0
		var title: String = "2D" if row == 0 else "3D"
		_label(Rect2(44, top, WIDTH, 34), title, ink, 23, HORIZONTAL_ALIGNMENT_LEFT)
		_rect(Rect2(44, top + 44.0, WIDTH, VIEW_HEIGHT), tile)
		_rect(Rect2(44, top + 44.0 + 165.0, WIDTH, 47.0), ground)
		for i: int in 6:
			var x: float = 44.0 + COLUMN * float(i)
			_label(Rect2(x, top + 266.0, COLUMN, 30.0), CAPTIONS[i], ink, 21)
			if i > 0:
				_rect(Rect2(x, top + 59.0, 1.0, 172.0), Color(soft, 0.16))
	_actors_2d(160.0 + 165.0, night)
	_actors_3d(481.0, night)
	await frames(3)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var output: String = "stage6b_poses_night.png" if night else "stage6b_poses_day.png"
	check(image.save_png(_out_dir.path_join(output)) == OK, output)
	_stage.queue_free()
	await frames(2)


func _actors_2d(baseline: float, night: bool) -> void:
	for i: int in 6:
		var rig := TubbyRig.new()
		rig.position = Vector2(44.0 + COLUMN * (float(i) + 0.5), baseline - 54.9)
		_stage.add_child(rig)
		rig.setup(_creature(i), 0.61)
		rig.t = 1.1
		_pose(rig, i, night)


func _actors_3d(top: float, night: bool) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(int(WIDTH), int(VIEW_HEIGHT))
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_2X
	_stage.add_child(viewport)
	var image := TextureRect.new()
	image.texture = viewport.get_texture()
	image.position = Vector2(44.0, top)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(image)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#b2a6d0") if night else Color("#edf7ee")
	world.environment.ambient_light_energy = 0.55 if night else 0.7
	viewport.add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-39, -18, 0)
	key.light_color = Color("#dcd5ff") if night else Color("#fff4dd")
	key.light_energy = 0.9 if night else 1.05
	viewport.add_child(key)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW_SCALE
	viewport.add_child(camera)
	camera.look_at_from_position(Vector3(0, 2.30, 8.2), Vector3(0, 0.58, 0))
	camera.make_current()
	for i: int in 6:
		var rig := Tubby3D.new()
		viewport.add_child(rig)
		var spacing: float = COLUMN * VIEW_SCALE / VIEW_HEIGHT
		rig.position.x = (float(i) - 2.5) * spacing
		rig.setup(_creature(i))
		rig._t = 1.1
		_pose(rig, i, night)


func _creature(index: int) -> Dictionary:
	return GameData.make_founder_instance(GameData.FOUNDERS[VARIANTS[index]])


func _pose(rig: Node, column: int, night: bool) -> void:
	rig.set_facing(-1.0 if column in [2, 3] or (column == 5 and night) else 1.0)
	var steps: int = 11
	match column:
		1:
			rig.set_pose("sit")
		2:
			rig.set_pose("sleep")
		3, 4:
			rig.set_walk(1.0)
			steps = 6 if column == 3 else 21
		5:
			rig.play_wave()
			steps = 8 if night else 11
	for _i: int in steps:
		rig._process(0.02 if column in [3, 4] else 0.03)
	rig.set_process(false)


func _rect(area: Rect2, col: Color) -> void:
	var item := ColorRect.new()
	item.color = col
	item.position = area.position
	item.size = area.size
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(item)


func _label(
	area: Rect2, text: String, col: Color, pixels: int,
	horizontal: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER
) -> void:
	var item := Label.new()
	var theme := Theme.new()
	theme.default_font_size = pixels
	theme.set_color("font_color", "Label", col)
	item.theme = theme
	item.text = text
	item.position = area.position
	item.size = area.size
	item.horizontal_alignment = horizontal
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stage.add_child(item)
