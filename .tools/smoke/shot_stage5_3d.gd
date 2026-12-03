extends "res://__smoke/smoke_base.gd"
## Full 3D silhouettes and a pair of real portrait bakes of the same tier IV hybrid.

const TUBBY: PackedScene = preload("res://scenes/tubby_3d.tscn")
const SKY: Shader = preload("res://shaders/bg_sky.gdshader")

var _out_dir: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out_dir = arg.substr(8)
	await frames(2)
	DisplayServer.window_set_size(Vector2i(1280, 820))
	UiWindow.set_override(false, 1.0)
	GameData.night_mode = true
	Settings.set_graphics_3d(true)
	seed(5003)
	var stage := Control.new()
	get_tree().root.add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sky := ColorRect.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SKY
	sky_mat.set_shader_parameter("top_col", Color("#101029"))
	sky_mat.set_shader_parameter("bot_col", Color("#30213e"))
	sky_mat.set_shader_parameter("aurora_col", Color("#3a627d"))
	sky.material = sky_mat
	stage.add_child(sky)
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var content := VBoxContainer.new()
	stage.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 48.0
	content.offset_right = -48.0
	content.offset_top = 28.0
	content.offset_bottom = -26.0
	content.add_child(_label("Коллекция Телепузтопии", &"TitleLabel"))
	_gap(content, 10.0)
	var line := HBoxContainer.new()
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(line)
	var pets: Array[Dictionary] = _lineup()
	for i: int in range(pets.size()):
		if i > 0:
			_gap(line, 9.0)
		_add_creature_card(line, pets[i])

	_gap(content, 14.0)
	content.add_child(_label("Два портрета · ступень IV", &"SubtitleLabel"))
	await _add_portrait_pair(content, pets.back())
	await frames(8)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	check(img.save_png(_out_dir.path_join("stage5_3d_tiers.png")) == OK, "stage5_3d_tiers.png")
	stage.queue_free()
	await frames(2)
	finish()


func _lineup() -> Array[Dictionary]:
	var pets: Array[Dictionary] = [
		_demo(0, 2, 1, 91, [], {"ant": "circle", "tv": "classic", "ear_type": 2}),
		_demo(4, 5, 2, 92, ["horns"], {"ant": "arrow", "tv": "classic", "ear_type": 3}),
		_demo(1, 3, 3, 94, ["wings_bat", "claws"], {"ant": "moon", "tv": "heart", "ear_type": 2}),
		_demo(3, 9, 3, 95, ["tentacles"], {"ant": "curly", "tv": "wave", "ear_type": 0}),
		_demo(1, 7, 4, 97, [], {"ant": "star", "tv": "aurora", "hat": true, "ear_type": 1}),
	]
	return pets


func _demo(lo: int, hi: int, tier: int, uid: int, muts: Array, design: Dictionary) -> Dictionary:
	var cfg: Dictionary = {
		"v": 0, "tier": tier, "rar": tier, "lvl": 18, "genes": [18, 18, 18, 18, 18], "muts": muts,
	}
	var p: Dictionary = GameData._build_hybrid(uid, lo, hi, cfg)
	p.merge({"hat": false, "pat": 1 + uid % 4}, true)
	p.merge(design, true)
	return p


func _add_creature_card(row: HBoxContainer, p: Dictionary) -> void:
	var tier: int = p["tier"]
	var card := PanelContainer.new()
	card.theme_type_variation = StringName("CardPanelR%d" % tier)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(card)
	var box := VBoxContainer.new()
	card.add_child(box)
	var cap: String = ["", "I", "II", "III", "IV"][tier]
	box.add_child(_label("Ступень " + cap, &"ChipLabel"))
	var mount := SubViewportContainer.new()
	mount.stretch = true
	mount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mount.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(mount)
	_render_creature(mount, p)
	box.add_child(_label(str(p["name"]), StringName("NameLabelR%d" % tier)))
	var elements := HBoxContainer.new()
	elements.alignment = BoxContainer.ALIGNMENT_CENTER
	for col: String in ["e1", "e2"]:
		var icon: TextureRect = _image(22)
		icon.texture = UiIcons.element(int(p[col]))
		elements.add_child(icon)
	box.add_child(elements)


func _render_creature(host: SubViewportContainer, p: Dictionary) -> void:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.gui_disable_input = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	host.add_child(vp)
	_add_light(vp, 1.02, Color("#fff1e3"), Vector3(-36.0, 23.0, 0.0))
	_add_light(vp, 0.27, Color("#bfdcff"), Vector3(-18.0, -116.0, 0.0))
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 1.28
	vp.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.19, 2.7), Vector3(0.0, 0.59, 0.0))
	camera.make_current()
	var double_setup: bool = int(p["tier"]) == 4
	var t: Tubby3D = TUBBY.instantiate() as Tubby3D
	vp.add_child(t)
	if double_setup:
		t.setup(GameData.roster[0])
	t.setup(p)
	t.rotation.y = deg_to_rad(-28.0 if int(p["tier"]) == 1 else 22.0)


func _add_light(parent: Node, energy: float, color: Color, angles: Vector3) -> void:
	var light := DirectionalLight3D.new()
	light.light_energy = energy
	light.light_color = color
	light.rotation_degrees = angles
	parent.add_child(light)


func _add_portrait_pair(content: VBoxContainer, p: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(row)
	var icons: Array[TextureRect] = []
	for px: int in [96, 256]:
		if px == 256:
			_gap(row, 44.0)
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_END
		row.add_child(box)
		var image: TextureRect = _image(px)
		box.add_child(image)
		box.add_child(_label("%d × %d" % [px, px], &"ChipLabel"))
		Portraits.bind_portrait(image, p, px)
		icons.append(image)
	for i: int in range(90):
		if Portraits.pending_count() == 0:
			break
		await frames(1)
	check(Portraits.pending_count() == 0, "portraits are baked")
	check(_is_baked_size(icons[0], 96), "small bake is 96 px")
	check(_is_baked_size(icons[1], 256), "full bake is 256 px")


func _is_baked_size(image: TextureRect, px: int) -> bool:
	return image.texture is ImageTexture and image.texture.get_size() == Vector2(px, px)


func _label(text: String, type_name: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = type_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _image(px: int) -> TextureRect:
	var image := TextureRect.new()
	image.custom_minimum_size = Vector2(px, px)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image


func _gap(box: BoxContainer, px: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(px, px)
	box.add_child(gap)
