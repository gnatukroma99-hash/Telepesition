class_name SplashScreen
extends Control
## A cold-start greeting. All animation belongs to this short-lived layer.

signal dismissed

const TITLE: String = "Телепузтопия"
const GUARD_SEC: float = 0.25
const EXIT_SEC: float = 0.35
const COLORS: Array[Color] = [
	Color("#c9a1ff"), Color("#b5ed80"), Color("#ffe282"), Color("#ff93ad"),
]

var letters: Array[Label] = []
var hint: Label
var season_label: Label
var sky: ColorRect
var pet: TubbyRig
var closing: bool = false
var landed: bool = false
var _age: float = 0.0
var _title: Control
var _season_banner: PanelContainer
var _hint_banner: PanelContainer
var _pet_root: Node2D
var _tweens: Array[Tween] = []
var _paused: bool = false


func _ready() -> void:
	name = "SplashScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiWindow.get_theme_for_mode(true)
	_build()
	resized.connect(_fit)
	UiWindow.safe_margins_changed.connect(_on_safe_changed)
	_fit()
	_animate()


func _process(delta: float) -> void:
	if not _paused:
		_age += delta


func _input(event: InputEvent) -> void:
	capture(event)


func capture(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton \
		or event is InputEventScreenTouch or event is InputEventJoypadButton:
		if event.is_pressed() and not event.is_echo():
			dismiss()
		get_viewport().set_input_as_handled()


func dismiss() -> void:
	if closing or _paused or _age < GUARD_SEC:
		return
	closing = true
	_kill_tweens()
	var tw: Tween = create_tween().set_parallel(true)
	_tweens.append(tw)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_title, "position:y", _title.position.y - 90.0, EXIT_SEC)
	tw.tween_property(_pet_root, "position:y", size.y + 600.0, EXIT_SEC)
	tw.tween_property(self, "modulate:a", 0.0, EXIT_SEC)
	tw.finished.connect(_finish)


func set_app_paused(on: bool) -> void:
	_paused = on
	pet.set_idle_paused(on)
	for tw: Tween in _tweens:
		if tw.is_valid():
			if on:
				tw.pause()
			else:
				tw.play()


func _build() -> void:
	sky = ColorRect.new()
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/bg_sky.gdshader")
	mat.set_shader_parameter("night_mode", 1.0)
	mat.set_shader_parameter("evening", false)
	mat.set_shader_parameter("top_col", UiTokens.col("sky_top", true))
	mat.set_shader_parameter("bot_col", UiTokens.col("sky_bottom", true))
	mat.set_shader_parameter("snow", Season.snow_amount(Season.current()))
	sky.material = mat
	add_child(sky)
	var plate_path: String = str(ValleyRules.PLATES.get("night", ""))
	if ResourceLoader.exists(plate_path):
		var valley_bg := TextureRect.new()
		valley_bg.texture = load(plate_path) as Texture2D
		valley_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		valley_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		valley_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		valley_bg.modulate = Color(0.82, 0.78, 0.94, 0.52)
		valley_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(valley_bg)
	_title = Control.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	for i: int in TITLE.length():
		var letter: Label = _label(TITLE[i], 92, COLORS[i % COLORS.size()])
		letter.label_settings.outline_size = 12
		_title.add_child(letter)
		letters.append(letter)
	_season_banner = ThemeKit.make_title_banner(Season.title(Season.current()), "plate_winged", true)
	season_label = _season_banner.get_node("BannerLabel") as Label
	season_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_season_banner)
	var has_season: bool = not season_label.text.is_empty()
	_season_banner.visible = has_season
	season_label.visible = has_season
	# Mouse-to-touch emulation also reports a touchscreen on desktop.
	var touch: bool = Platform.is_phone() or (DisplayServer.is_touchscreen_available() \
		and not bool(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse")))
	var hint_txt: String = "Коснись экрана" if touch else "Нажми любую клавишу"
	_hint_banner = ThemeKit.make_title_banner(hint_txt, "ribbon", true)
	hint = _hint_banner.get_node("BannerLabel") as Label
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_banner.modulate.a = 0.0
	add_child(_hint_banner)
	_pet_root = Node2D.new()
	add_child(_pet_root)
	pet = TubbyRig.new()
	_pet_root.add_child(pet)
	var team: Array = GameData.team_units()
	var leader: Dictionary = team[0] if not team.is_empty() else GameData.roster[9]
	pet.setup(leader)
	pet.set_pose("stand")


func _label(text: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: LabelSettings = LabelSettings.new()
	style.font = UiTokens.font("extrabold")
	style.font_size = font_size
	style.font_color = color
	style.outline_color = UiTokens.OUTLINE
	style.outline_size = 4
	label.label_settings = style
	return label


func _on_safe_changed(_margins: Vector4i) -> void:
	_fit()


func _fit() -> void:
	if letters.is_empty() or closing:
		return
	var safe: Vector4i = UiWindow.safe_margins
	var width: float = size.x - safe.x - safe.z - 64.0
	var font: Font = UiTokens.font("extrabold")
	var natural: float = font.get_string_size(TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, 92).x
	var fs: int = int(minf(92.0, 92.0 * width / (natural + 24.0)))
	var x: float = 0.0
	for letter: Label in letters:
		letter.label_settings.font_size = fs
		letter.label_settings.outline_size = maxi(5, int(fs * 0.12))
		letter.position.x = x
		letter.size = Vector2.ZERO
		letter.pivot_offset = letter.get_minimum_size() * 0.5
		x += font.get_string_size(letter.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var short_h: bool = size.y < 540.0
	var title_y: float = safe.y + (size.y - safe.y - safe.w) * (0.12 if short_h else 0.16)
	_title.position = Vector2(safe.x + (size.x - safe.x - safe.z - x) * 0.5, title_y)
	var title_h: float = font.get_height(fs)
	var avail_w: float = size.x - safe.x - safe.z
	var s_min: Vector2 = _season_banner.get_combined_minimum_size()
	var s_w: float = minf(avail_w - 32.0, maxf(240.0, s_min.x))
	var s_h: float = maxf(44.0, s_min.y)
	_season_banner.position = Vector2(
		safe.x + (avail_w - s_w) * 0.5, title_y + title_h + (2.0 if short_h else 10.0)
	)
	_season_banner.size = Vector2(s_w, s_h)
	var rig_size: float = clampf(size.y / 360.0, 1.15, 2.6)
	var below_title: float = (_season_banner.position.y + s_h + 6.0) if _season_banner.visible \
		else (title_y + title_h + 10.0)
	var pet_top: float = size.y - rig_size * 140.0
	var h_min: Vector2 = _hint_banner.get_combined_minimum_size()
	var h_w: float = minf(avail_w - 32.0, maxf(280.0, h_min.x))
	var h_h: float = maxf(48.0, h_min.y)
	var hint_y: float = clampf(
		lerpf(below_title, pet_top - h_h, 0.45),
		below_title + 4.0,
		maxf(below_title + 4.0, pet_top - h_h - 4.0)
	)
	_hint_banner.position = Vector2(safe.x + (avail_w - h_w) * 0.5, hint_y)
	_hint_banner.size = Vector2(h_w, h_h)
	_pet_root.scale = Vector2.ONE * rig_size
	_pet_root.position.x = size.x * 0.5
	if landed:
		_pet_root.position.y = size.y - rig_size * 35.0


func _animate() -> void:
	for i: int in letters.size():
		var letter: Label = letters[i]
		letter.position.y = -size.y * 0.5
		var tw: Tween = create_tween()
		_tweens.append(tw)
		tw.tween_interval(i * 0.07)
		tw.tween_property(letter, "position:y", 0.0, 0.44).set_trans(Tween.TRANS_BOUNCE)
		tw.tween_property(letter, "scale", Vector2(1.09, 0.89), 0.07)
		tw.tween_property(letter, "scale", Vector2.ONE, 0.10)
	_pet_root.position.y = size.y + 600.0
	var entrance: Tween = create_tween()
	_tweens.append(entrance)
	entrance.tween_interval(0.4)
	entrance.tween_property(_pet_root, "position:y", size.y - _pet_root.scale.y * 35.0, 0.8) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	entrance.tween_callback(_land)
	entrance.tween_callback(pet.look_at_point.bind(Vector2(size.x * 0.2, size.y * 0.6)))
	entrance.tween_interval(0.5)
	entrance.tween_callback(pet.look_at_point.bind(Vector2(size.x * 0.8, size.y * 0.6)))
	entrance.tween_interval(0.5)
	entrance.tween_callback(pet.clear_look)
	entrance.tween_callback(pet.play_wave.bind(1.8))


func _land() -> void:
	landed = true
	var pulse: Tween = create_tween().set_loops()
	_tweens.append(pulse)
	pulse.tween_property(_hint_banner, "modulate:a", 1.0, 0.65).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(_hint_banner, "modulate:a", 0.78, 0.8).set_trans(Tween.TRANS_SINE)


func _finish() -> void:
	hide()
	dismissed.emit()
	queue_free()


func _kill_tweens() -> void:
	for tw: Tween in _tweens:
		if tw.is_valid():
			tw.kill()
	_tweens.clear()


func _exit_tree() -> void:
	_kill_tweens()
	if UiWindow.safe_margins_changed.is_connected(_on_safe_changed):
		UiWindow.safe_margins_changed.disconnect(_on_safe_changed)
