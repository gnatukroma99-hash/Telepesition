extends Control
## Main shell for Телепузтопия: sky, top bar, persistent tab screens, bottom nav, FX overlay.

const HOME_SCENE: PackedScene = preload("res://screens/home.tscn")
const LAB_SCENE: PackedScene = preload("res://screens/lab.tscn")
const ARENA_SCENE: PackedScene = preload("res://screens/arena.tscn")
const LEGENDS_SCENE: PackedScene = preload("res://screens/legends.tscn")

var sky_rect: ColorRect
var fx: FXManager
var custard_lbl: Label
var gfx_btn: Button
var quality_btn: GraphicsSelector
var theme_btn: Button
var content_box: Control
var current_tab: String = ""
var holo_mat: ShaderMaterial

var arena: BattleArena:
	get:
		return _arena_screen.arena if is_instance_valid(_arena_screen) else null

var hero_idx: int:
	get:
		return _home_screen.hero_idx if is_instance_valid(_home_screen) else 0
	set(value):
		if is_instance_valid(_home_screen):
			_home_screen.set_hero_idx(value)

var hero_view: CreatureView:
	get:
		return _home_screen.hero_view if is_instance_valid(_home_screen) else null

var _scroll: ScrollContainer
var _screens: Dictionary = {}
var _home_screen: ScreenBase
var _lab_screen: ScreenBase
var _arena_screen: ScreenBase
var _legends_screen: ScreenBase


func _ready() -> void:
	_setup_shaders()
	_build_root_layout()
	_connect_global_signals()
	_show_tab("home")


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)
	if GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.disconnect(_on_custard_changed)
	if GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.disconnect(_on_night_mode_changed)
	if GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.disconnect(_on_progress_reset)


func _input(event: InputEvent) -> void:
	if current_tab == "home" and event is InputEventMouseMotion:
		var hv: CreatureView = hero_view
		if is_instance_valid(hv):
			var mm: InputEventMouseMotion = event
			hv.look_at_screen_point(mm.global_position)


func _connect_global_signals() -> void:
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	if not GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.connect(_on_custard_changed)
	if not GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.connect(_on_night_mode_changed)
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)


func _setup_shaders() -> void:
	var holo_sh: Shader = load("res://shaders/holo_foil.gdshader")
	holo_mat = ShaderMaterial.new()
	holo_mat.shader = holo_sh


func _build_root_layout() -> void:
	sky_rect = ColorRect.new()
	sky_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/bg_sky.gdshader")
	sky_rect.material = sky_mat
	add_child(sky_rect)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	# Top Bar
	var top := PanelContainer.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color("#5b21b6")
	tsb.content_margin_left = 18
	tsb.content_margin_right = 18
	tsb.content_margin_top = 10
	tsb.content_margin_bottom = 10
	top.add_theme_stylebox_override("panel", tsb)
	vbox.add_child(top)

	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 12)
	top.add_child(th)

	var title := Label.new()
	title.text = "✨ Телепузтопия"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(title)

	custard_lbl = Label.new()
	custard_lbl.add_theme_font_size_override("font_size", 20)
	custard_lbl.add_theme_color_override("font_color", Color("#ffd23f"))
	th.add_child(custard_lbl)

	gfx_btn = Button.new()
	gfx_btn.custom_minimum_size = Vector2(60, 42)
	gfx_btn.pressed.connect(_toggle_graphics)
	th.add_child(gfx_btn)

	quality_btn = GraphicsSelector.new()
	th.add_child(quality_btn)

	theme_btn = Button.new()
	theme_btn.custom_minimum_size = Vector2(74, 42)
	theme_btn.pressed.connect(_toggle_night)
	th.add_child(theme_btn)

	# Main Scroll Content Area
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(_scroll)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_theme_constant_override("margin_right", 18)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 18)
	_scroll.add_child(pad)

	content_box = VBoxContainer.new()
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_theme_constant_override("separation", 14)
	pad.add_child(content_box)

	# Bottom Touch Navigation Bar
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	vbox.add_child(nav)
	var nav_items: Array = [
		["home", "🏠 Супердом"], ["lab", "🧪 Лаборатория"],
		["arena", "⚔️ Арена"], ["supremes", "👑 Высш. леги"],
	]
	for item: Array in nav_items:
		var b: Button = _make_btn(str(item[1]), Vector2(0, 56), true)
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_show_tab.bind(str(item[0])))
		nav.add_child(b)

	# Global VFX overlay
	fx = FXManager.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx)

	_build_screens()
	_apply_sky()
	_update_gfx_btn()
	_update_hud()


func _build_screens() -> void:
	_home_screen = HOME_SCENE.instantiate()
	_lab_screen = LAB_SCENE.instantiate()
	_arena_screen = ARENA_SCENE.instantiate()
	_legends_screen = LEGENDS_SCENE.instantiate()

	_screens = {
		"home": _home_screen,
		"lab": _lab_screen,
		"arena": _arena_screen,
		"supremes": _legends_screen,
	}
	for tab_k in _screens:
		var scr: ScreenBase = _screens[tab_k]
		scr.screen_id = str(tab_k)
		scr.setup_shell(fx, holo_mat)
		scr.visible = false
		scr.process_mode = Node.PROCESS_MODE_DISABLED
		scr.navigate_requested.connect(_show_tab)
		content_box.add_child(scr)

	_lab_screen.creature_bred.connect(_on_creature_bred)
	_legends_screen.trial_requested.connect(_start_trial)
	_legends_screen.practice_requested.connect(_start_practice)


func _on_creature_bred(uid: int) -> void:
	var target_idx: int = maxi(0, GameData.roster.size() - 1)
	for i in range(GameData.roster.size()):
		if int(GameData.roster[i]["uid"]) == uid:
			target_idx = i
			break
	if is_instance_valid(_home_screen):
		_home_screen.set_hero_idx(target_idx)


func _apply_sky() -> void:
	if sky_rect and sky_rect.material is ShaderMaterial:
		var m: ShaderMaterial = sky_rect.material
		m.set_shader_parameter("night_mode", 1.0 if GameData.night_mode else 0.0)
		m.set_shader_parameter(
			"top_col", Color("#1b113d") if GameData.night_mode else Color("#5bc8ff")
		)
		m.set_shader_parameter(
			"bot_col", Color("#442470") if GameData.night_mode else Color("#c2f0b8")
		)
	if theme_btn:
		theme_btn.text = "🌙 Ночь" if GameData.night_mode else "☀️ День"


func _update_gfx_btn() -> void:
	if gfx_btn:
		gfx_btn.text = "3D" if Settings.graphics_3d else "2D"
	if is_instance_valid(quality_btn):
		quality_btn.sync_from_settings()


func _toggle_graphics() -> void:
	Settings.set_graphics_3d(not Settings.graphics_3d)
	_update_gfx_btn()


func _on_settings_changed(key: String) -> void:
	if key == "graphics_3d":
		_update_gfx_btn()


func _on_custard_changed(_value: int) -> void:
	_update_hud()


func _on_night_mode_changed(_is_night: bool) -> void:
	_apply_sky()


func _on_progress_reset() -> void:
	_update_hud()
	_apply_sky()


func _toggle_night() -> void:
	GameData.night_mode = not GameData.night_mode
	GameData.save_game()
	_apply_sky()


func _update_hud() -> void:
	if is_instance_valid(custard_lbl):
		custard_lbl.text = "🥤 %d пузи-крема" % GameData.custard


func _clear_content() -> void:
	if is_instance_valid(_arena_screen):
		_arena_screen.clear_arena()


func _activate_tab_node(tab: String) -> ScreenBase:
	var prev_tab: String = current_tab
	if prev_tab != tab and _screens.has(prev_tab):
		var prev_scr: ScreenBase = _screens[prev_tab]
		prev_scr.on_hide()
		prev_scr.visible = false
		prev_scr.process_mode = Node.PROCESS_MODE_DISABLED
	current_tab = tab
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = 0
	_update_hud()
	if not _screens.has(tab):
		return null
	var next_scr: ScreenBase = _screens[tab]
	next_scr.process_mode = Node.PROCESS_MODE_INHERIT
	next_scr.visible = true
	return next_scr


func _show_tab(tab: String) -> void:
	var next_scr: ScreenBase = _activate_tab_node(tab)
	if next_scr != null:
		next_scr.on_show()


func _start_trial(trial_idx: int) -> void:
	_activate_tab_node("arena")
	if is_instance_valid(_arena_screen):
		_arena_screen.mark_shown()
		_arena_screen.start_trial(trial_idx)


func _start_practice(sup_k: String) -> void:
	_activate_tab_node("arena")
	if is_instance_valid(_arena_screen):
		_arena_screen.mark_shown()
		_arena_screen.start_practice(sup_k)


func _launch_arena_battle(
	my_team: Array, enemies: Array, practice: bool = false, trial_idx: int = -1
) -> void:
	_activate_tab_node("arena")
	if is_instance_valid(_arena_screen):
		_arena_screen.mark_shown()
		_arena_screen.launch_battle(my_team, enemies, practice, trial_idx)


func _make_btn(txt: String, min_size: Vector2, expand: bool = false) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_size
	if expand:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b
