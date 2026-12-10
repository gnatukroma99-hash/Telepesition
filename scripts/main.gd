extends Control
## Main shell for Телепузтопия: sky, TopBar, persistent screens with transitions,
## NavBar, SettingsPanel modal, FX overlay, and keyboard/back/compact routing.

const TOP_BAR_SCENE: PackedScene = preload("res://ui/top_bar.tscn")
const NAV_BAR_SCENE: PackedScene = preload("res://ui/nav_bar.tscn")
const SETTINGS_PANEL_SCENE: PackedScene = preload("res://ui/settings_panel.tscn")
const QUIT_DIALOG_SCENE: PackedScene = preload("res://ui/quit_dialog.tscn")
const CHEST_DIALOG_SCENE: PackedScene = preload("res://ui/chest/chest_dialog.tscn")
## Coming back after this long with at least CHEST_RETURN_MIN minutes of loot opens the chest.
const CHEST_RETURN_MIN: float = 10.0
const TOAST_SCENE: PackedScene = preload("res://ui/achievement_toast.tscn")
const DAILY_GIFT_SCENE: PackedScene = preload("res://ui/daily_gift_dialog.tscn")
const HOME_SCENE: PackedScene = preload("res://screens/home.tscn")
const LAB_SCENE: PackedScene = preload("res://screens/lab.tscn")
const ARENA_SCENE: PackedScene = preload("res://screens/arena.tscn")
const LEGENDS_SCENE: PackedScene = preload("res://screens/legends.tscn")
const GOALS_SCENE: PackedScene = preload("res://screens/goals.tscn")
const VALLEY_SCENE: PackedScene = preload("res://screens/valley.tscn")

## The main screen: «Назад» ends here and asks «Выйти?»; opening it forgets the tab history.
const MAIN_TAB: String = "valley"
## Nav order (slide direction of the screen change); "supremes" opens from the Valley's temple.
const TAB_ORDER: Array[String] = ["valley", "home", "campaign", "summon", "goals", "supremes"]
const SLIDE_PX: float = 48.0

var sky_rect: ColorRect
var fx: FXManager
var top_bar: TopBar
var nav_bar: NavBar
var settings_panel: SettingsPanel
var quit_dialog: QuitDialog
## The idle chest shown when the player comes back («Пока тебя не было» of the AFK version).
var chest_dialog: ChestDialog
var achievement_toast: AchievementToast
var daily_gift_dialog: DailyGiftDialog
var gamepad_nav: GamepadNav
var quit_handler: Callable = Callable()
var custard_lbl: Label
var quality_btn: GraphicsSelector
var content_box: Control
var current_tab: String = ""
var holo_mat: ShaderMaterial
## -1 = real running scene only, 0 = disabled, 1 = explicit preview/test launch.
var intro_autostart: int = -1
var splash: SplashScreen
var coach: CoachOverlay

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

## Full-window layer between the sky and the shell: the current screen's painted backdrop
## (ScreenBase.get_backdrop), shown under the content area and the bars.
var backdrop_slot: Control
var _safe_pad: MarginContainer
var _scroll: ScrollContainer
var _content_pad: MarginContainer
var _screens: Dictionary = {}
var _home_screen: ScreenBase
var _lab_screen: ScreenBase
var _arena_screen: ScreenBase
var _legends_screen: ScreenBase
var _goals_screen: ScreenBase
var _valley_screen: ScreenBase
var _backdrops: Dictionary = {}
var _tab_history: Array[String] = []
var _transition_tween: Tween
var _transition_target: ScreenBase
var _last_back_frame: int = -1
var _app_paused: bool = false
var _day_clock: Timer
var _return_retry: Timer
var _daily_pending: bool = false
var _chest_pending: bool = false
var _intro: IntroFlow


func _ready() -> void:
	_refresh_day_phase()
	_setup_shaders()
	_build_root_layout()
	# The last child sees input before the screen, including battle hotkeys.
	set_process_input(false)
	gamepad_nav = GamepadNav.new()
	add_child(gamepad_nav)
	gamepad_nav.attach(self)
	_connect_global_signals()
	_apply_safe_margins(UiWindow.safe_margins)
	_apply_compact(UiWindow.compact)
	_show_tab_internal(MAIN_TAB, false, false)
	_day_clock = _make_timer(60.0, _on_minute)
	_day_clock.start()
	_return_retry = _make_timer(0.25, _show_return_rewards)
	_intro = IntroFlow.new()
	add_child(_intro)
	_intro.attach(self)
	_record_return()


func show_splash() -> void:
	_intro.show_splash()


func start_coach() -> void:
	_intro.start_coach()


func _exit_tree() -> void:
	_snap_transition()
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)
	if GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.disconnect(_on_custard_changed)
	if GameData.day_phase_changed.is_connected(_on_day_phase_changed):
		GameData.day_phase_changed.disconnect(_on_day_phase_changed)
	if GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.disconnect(_on_progress_reset)
	if UiWindow.compact_changed.is_connected(_apply_compact):
		UiWindow.compact_changed.disconnect(_apply_compact)
	if UiWindow.safe_margins_changed.is_connected(_apply_safe_margins):
		UiWindow.safe_margins_changed.disconnect(_apply_safe_margins)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			back_pressed()
		NOTIFICATION_APPLICATION_PAUSED:
			_on_app_paused()
		NOTIFICATION_APPLICATION_RESUMED:
			_on_app_resumed()
		NOTIFICATION_WM_CLOSE_REQUEST:
			GameData.save_game()
			Settings.save_settings()


func _input(event: InputEvent) -> void:
	if is_instance_valid(splash):
		splash.capture(event)
		return
	if event.is_action_pressed("ui_back"):
		back_pressed()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and _route_gamepad_shortcut(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("browse_prev") or event.is_action_pressed("browse_next"):
		if _handle_browse_input(event):
			get_viewport().set_input_as_handled()
		return
	if current_tab == "home" and event is InputEventMouseMotion:
		var hv: CreatureView = hero_view
		if is_instance_valid(hv):
			var mm: InputEventMouseMotion = event
			hv.look_at_screen_point(mm.global_position)


func _route_gamepad_shortcut(event: InputEventJoypadButton) -> bool:
	var overlay: Node = gamepad_nav.modal()
	if event.is_action_pressed(&"settings_toggle"):
		if settings_panel.visible:
			settings_panel.close_panel()
		elif not quit_dialog.visible and not _gift_visible() and not overlay is Window:
			open_settings()
		return true
	if event.is_action_pressed(&"tab_prev") or event.is_action_pressed(&"tab_next"):
		if overlay == null:
			var direction: int = -1 if event.is_action_pressed(&"tab_prev") else 1
			nav_bar.press_neighbor(direction)
		return true
	return false


static func can_quit_app(os_name: String = OS.get_name()) -> bool:
	return os_name != "iOS"


func back_pressed() -> void:
	var frame: int = Engine.get_process_frames()
	if frame == _last_back_frame:
		return
	_last_back_frame = frame
	if _handle_back():
		return
	if can_quit_app():
		open_quit_dialog()


func open_quit_dialog() -> void:
	if not can_quit_app() or _gift_visible():
		return
	if is_instance_valid(quit_dialog):
		quit_dialog.open_dialog()


func get_screen(tab: String) -> ScreenBase:
	if _screens.has(tab):
		return _screens[tab] as ScreenBase
	return null


## The idle chest (the Valley's chest): the shell's ChestDialog, not over the daily gift.
func open_chest() -> void:
	if is_instance_valid(chest_dialog) and not _gift_visible():
		UiFx.hide_tooltip()
		chest_dialog.open_dialog()


func is_transitioning() -> bool:
	return _transition_tween != null and _transition_tween.is_valid()


func open_settings() -> void:
	if is_instance_valid(settings_panel) and not _gift_visible():
		settings_panel.open_panel()


func _connect_global_signals() -> void:
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	if not GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.connect(_on_custard_changed)
	if not GameData.day_phase_changed.is_connected(_on_day_phase_changed):
		GameData.day_phase_changed.connect(_on_day_phase_changed)
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)
	if not UiWindow.compact_changed.is_connected(_apply_compact):
		UiWindow.compact_changed.connect(_apply_compact)
	if not UiWindow.safe_margins_changed.is_connected(_apply_safe_margins):
		UiWindow.safe_margins_changed.connect(_apply_safe_margins)


func _setup_shaders() -> void:
	holo_mat = ArtCard.new_holo_template()


func _build_root_layout() -> void:
	sky_rect = ColorRect.new()
	sky_rect.name = "SkyBackground"
	sky_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/bg_sky.gdshader")
	sky_rect.material = sky_mat
	add_child(sky_rect)

	backdrop_slot = Control.new()
	backdrop_slot.name = "BackdropSlot"
	backdrop_slot.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop_slot)

	_safe_pad = MarginContainer.new()
	_safe_pad.name = "SafeArea"
	_safe_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_safe_pad)

	var vbox := VBoxContainer.new()
	vbox.name = "ShellVBox"
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 0)
	_safe_pad.add_child(vbox)

	# Top Bar
	top_bar = TOP_BAR_SCENE.instantiate() as TopBar
	top_bar.time_cycle_pressed.connect(_cycle_time_mode)
	top_bar.settings_pressed.connect(open_settings)
	vbox.add_child(top_bar)
	custard_lbl = top_bar.custard_lbl

	# Main Scroll Content Area
	_scroll = ScrollContainer.new()
	_scroll.name = "ContentScroll"
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.resized.connect(_sync_content_size)
	vbox.add_child(_scroll)

	_content_pad = MarginContainer.new()
	_content_pad.name = "ContentPad"
	_content_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_pad.add_theme_constant_override("margin_left", UiTokens.SP_2)
	_content_pad.add_theme_constant_override("margin_right", UiTokens.SP_2)
	_content_pad.add_theme_constant_override("margin_top", UiTokens.SP_2)
	_content_pad.add_theme_constant_override("margin_bottom", UiTokens.SP_2)
	_scroll.add_child(_content_pad)

	content_box = Control.new()
	content_box.name = "ContentStage"
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.mouse_filter = Control.MOUSE_FILTER_PASS
	content_box.clip_contents = true
	content_box.resized.connect(_sync_content_size)
	_content_pad.add_child(content_box)

	# Bottom Navigation Bar
	nav_bar = NAV_BAR_SCENE.instantiate() as NavBar
	nav_bar.tab_selected.connect(request_tab)
	vbox.add_child(nav_bar)

	# Settings Modal Overlay
	var modals := CanvasLayer.new()
	modals.name = "ShellModals"
	modals.layer = 30
	add_child(modals)
	settings_panel = SETTINGS_PANEL_SCENE.instantiate() as SettingsPanel
	settings_panel.progress_reset_confirmed.connect(_on_reset_confirmed)
	settings_panel.tutorial_requested.connect(start_coach)
	modals.add_child(settings_panel)
	quality_btn = settings_panel.quality_btn

	# Exit Confirmation Overlay
	quit_dialog = QUIT_DIALOG_SCENE.instantiate() as QuitDialog
	quit_dialog.quit_confirmed.connect(_on_quit_confirmed)
	modals.add_child(quit_dialog)
	chest_dialog = CHEST_DIALOG_SCENE.instantiate() as ChestDialog
	chest_dialog.closed.connect(_on_return_chest_closed)
	modals.add_child(chest_dialog)
	chest_dialog.hide()
	daily_gift_dialog = DAILY_GIFT_SCENE.instantiate() as DailyGiftDialog
	daily_gift_dialog.claimed.connect(_claim_daily_gift)
	modals.add_child(daily_gift_dialog)
	var toasts := CanvasLayer.new()
	toasts.name = "AchievementLayer"
	toasts.layer = 40
	add_child(toasts)
	achievement_toast = TOAST_SCENE.instantiate() as AchievementToast
	toasts.add_child(achievement_toast)
	GameData.achievement_unlocked.connect(achievement_toast.enqueue)
	top_bar.resized.connect(_sync_toast_edge)

	# Global VFX overlay (above everything)
	fx = FXManager.new()
	fx.name = "FXOverlay"
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx)

	_build_screens()
	_apply_sky()
	_update_hud()


func _build_screens() -> void:
	_home_screen = HOME_SCENE.instantiate() as ScreenBase
	_lab_screen = LAB_SCENE.instantiate() as ScreenBase
	_arena_screen = ARENA_SCENE.instantiate() as ScreenBase
	_legends_screen = LEGENDS_SCENE.instantiate() as ScreenBase
	_goals_screen = GOALS_SCENE.instantiate() as ScreenBase
	_valley_screen = VALLEY_SCENE.instantiate() as ScreenBase

	_screens = {
		"valley": _valley_screen,
		"home": _home_screen,
		"summon": _lab_screen,
		"campaign": _arena_screen,
		"supremes": _legends_screen,
		"goals": _goals_screen,
	}
	for tab_k in _screens:
		var scr: ScreenBase = _screens[tab_k]
		scr.screen_id = str(tab_k)
		scr.setup_shell(fx, holo_mat)
		scr.visible = false
		scr.process_mode = Node.PROCESS_MODE_DISABLED
		scr.navigate_requested.connect(_show_tab)
		scr.minimum_size_changed.connect(_on_screen_min_size_changed.bind(str(tab_k)))
		content_box.add_child(scr)
		var backdrop: Control = scr.get_backdrop()
		if backdrop != null:
			backdrop.visible = false
			backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
			backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			backdrop_slot.add_child(backdrop)
			_backdrops[str(tab_k)] = backdrop

	_valley_screen.connect("chest_requested", open_chest)
	if _lab_screen.has_signal("view_creature_requested"):
		_lab_screen.connect("view_creature_requested", _on_view_creature_requested)
	_legends_screen.practice_requested.connect(_start_practice)


func _on_screen_min_size_changed(tab_id: String) -> void:
	if tab_id == current_tab:
		_sync_content_size()


func _sync_content_size() -> void:
	if not is_instance_valid(content_box) or not _screens.has(current_tab):
		return
	var scr: ScreenBase = _screens[current_tab]
	var w: float = content_box.size.x
	var min_h: float = scr.get_combined_minimum_size().y
	var target_h: float = min_h
	if scr.uses_viewport_height() and is_instance_valid(_scroll) and is_instance_valid(_content_pad):
		var pad_v: float = float(
			_content_pad.get_theme_constant("margin_top")
			+ _content_pad.get_theme_constant("margin_bottom")
		)
		var avail_h: float = maxf(0.0, _scroll.size.y - pad_v)
		if avail_h > 0.0:
			target_h = avail_h
	content_box.custom_minimum_size.y = target_h
	scr.size = Vector2(w, target_h)


func _on_view_creature_requested(uid: int) -> void:
	if is_instance_valid(_home_screen) and _home_screen.has_method("select_uid"):
		_home_screen.call("select_uid", uid)
	request_tab("home")


func _apply_sky() -> void:
	var is_night: bool = GameData.night_mode
	UiWindow.apply_theme(is_night)
	var active_theme: Theme = UiWindow.get_theme_for_mode(is_night)
	if active_theme != null:
		theme = active_theme
		settings_panel.theme = active_theme
		quit_dialog.theme = active_theme
		chest_dialog.theme = active_theme
		achievement_toast.theme = active_theme
		daily_gift_dialog.theme = active_theme
	if sky_rect and sky_rect.material is ShaderMaterial:
		var m: ShaderMaterial = sky_rect.material
		m.set_shader_parameter("night_mode", 1.0 if is_night else 0.0)
		m.set_shader_parameter("evening", GameData.day_phase == "evening")
		m.set_shader_parameter("top_col", UiTokens.col("sky_top", is_night))
		m.set_shader_parameter("bot_col", UiTokens.col("sky_bottom", is_night))
		m.set_shader_parameter("snow", Season.snow_amount(Season.current()))


func _apply_safe_margins(m: Vector4i) -> void:
	if is_instance_valid(_safe_pad):
		_safe_pad.add_theme_constant_override("margin_left", m.x)
		_safe_pad.add_theme_constant_override("margin_top", m.y)
		_safe_pad.add_theme_constant_override("margin_right", m.z)
		_safe_pad.add_theme_constant_override("margin_bottom", m.w)
	if is_instance_valid(settings_panel):
		settings_panel.set_safe_margins(m)
	if is_instance_valid(quit_dialog):
		quit_dialog.set_safe_margins(m)
	if is_instance_valid(chest_dialog):
		chest_dialog.set_safe_margins(m)
	if is_instance_valid(achievement_toast):
		achievement_toast.set_safe_margins(m)
		_sync_toast_edge.call_deferred()
	if is_instance_valid(daily_gift_dialog):
		daily_gift_dialog.set_safe_margins(m)
	call_deferred("_sync_content_size")


func _apply_compact(on: bool) -> void:
	if is_instance_valid(top_bar):
		top_bar.set_compact(on)
	if is_instance_valid(nav_bar):
		nav_bar.set_compact(on)
	if is_instance_valid(settings_panel):
		settings_panel.set_compact(on)
	if is_instance_valid(quit_dialog):
		quit_dialog.set_compact(on)
	if is_instance_valid(chest_dialog):
		chest_dialog.set_compact(on)
	if is_instance_valid(achievement_toast):
		achievement_toast.set_compact(on)
		_sync_toast_edge.call_deferred()
	if is_instance_valid(daily_gift_dialog):
		daily_gift_dialog.set_compact(on)
	if is_instance_valid(_content_pad):
		var pad_px: int = UiTokens.SP_1 if on else UiTokens.SP_2
		_content_pad.add_theme_constant_override("margin_left", pad_px)
		_content_pad.add_theme_constant_override("margin_right", pad_px)
		_content_pad.add_theme_constant_override("margin_top", pad_px)
		_content_pad.add_theme_constant_override("margin_bottom", pad_px)
	for tab_k in _screens:
		var scr: ScreenBase = _screens[tab_k]
		if is_instance_valid(scr):
			scr.set_compact(on)
	call_deferred("_sync_content_size")


func _toggle_graphics() -> void:
	Settings.set_graphics_3d(not Settings.graphics_3d)
	if is_instance_valid(settings_panel):
		settings_panel.sync_from_settings()


func _on_settings_changed(key: String) -> void:
	if key == "graphics_3d" and is_instance_valid(settings_panel):
		settings_panel.sync_from_settings()
	if key == "time_mode":
		top_bar.set_time_mode(Settings.time_mode)
		_refresh_day_phase()


func _on_custard_changed(value: int) -> void:
	if is_instance_valid(top_bar):
		UiFx.notify_custard_changed(value)


func _on_day_phase_changed(_phase: String) -> void:
	_apply_sky()


func _on_progress_reset() -> void:
	UiFx.cancel_custard_flights()
	chest_dialog.hide()
	daily_gift_dialog.hide()
	achievement_toast.clear()
	_daily_pending = false
	_chest_pending = false
	GameData.refresh_day()
	_return_retry.stop()
	_update_hud()
	_apply_sky()
	if is_instance_valid(_intro):
		_intro.on_progress_reset.call_deferred()


func _on_reset_confirmed() -> void:
	_tab_history.clear()
	_show_tab_internal(MAIN_TAB, false, false)


## Legacy smoke/preview entry point; the actual toolbar cycles all three modes.
func _toggle_night() -> void:
	Settings.set_value("time_mode", "day" if GameData.night_mode else "night")
	_refresh_day_phase()
	GameData.save_game()


func _cycle_time_mode() -> void:
	var modes: Array[String] = Settings.TIME_MODES
	Settings.set_value("time_mode", modes[(modes.find(Settings.time_mode) + 1) % modes.size()])


func _refresh_day_phase() -> void:
	if not _app_paused:
		GameData.day_phase = GameData.life_state.phase_for(Settings.time_mode)


func _on_minute() -> void:
	if _app_paused:
		return
	_refresh_day_phase()
	_refresh_goals_day()
	_show_return_rewards()


func _refresh_goals_day(first_launch: bool = false) -> void:
	if GameData.refresh_day() and not first_launch:
		_daily_pending = true


func _sync_toast_edge() -> void:
	if is_instance_valid(achievement_toast) and is_instance_valid(top_bar):
		achievement_toast.set_top_edge(top_bar.get_global_rect().end.y)


func _make_timer(seconds: float, callback: Callable) -> Timer:
	var timer := Timer.new()
	timer.wait_time = seconds
	timer.timeout.connect(callback)
	add_child(timer)
	return timer


func _record_return() -> void:
	var first_launch: bool = GameData.life_state.last_seen <= 0
	GameData.life_state.record_return()
	_refresh_goals_day(first_launch)
	var away: int = GameData.life_state.away_sec
	var loot_min: float = float(GameData.chest_pending().get("minutes", 0.0))
	if not first_launch and away >= HomeLife.OFFLINE_MIN_SEC and loot_min >= CHEST_RETURN_MIN:
		_chest_pending = true
	GameData.save_game()
	_show_return_rewards()


## After a return: the chest first, then the daily gift. Both wait while a battle plays or another
## modal is open (the retry timer) and never open while the application is paused.
func _show_return_rewards() -> void:
	if _app_paused:
		_return_retry.stop()
		return
	if not _chest_pending:
		_show_daily_gift()
		return
	# A return can fill the chest while yesterday's gift dialog was left open: the chest goes first,
	# the gift comes back after it (it is still pending).
	if daily_gift_dialog.visible:
		daily_gift_dialog.hide()
	if chest_dialog.visible:
		chest_dialog.refresh()
	elif _is_battle_playing() or gamepad_nav.modal() != null:
		if _return_retry.is_stopped():
			_return_retry.start()
		return
	else:
		UiFx.hide_tooltip()
		chest_dialog.open_dialog()
	_chest_pending = false
	_return_retry.stop()


func _on_return_chest_closed() -> void:
	_show_return_rewards.call_deferred()


func _show_daily_gift() -> void:
	if not _daily_pending or not GameData.daily_gift_ready():
		_daily_pending = false
		_return_retry.stop()
		return
	if daily_gift_dialog.visible:
		daily_gift_dialog.refresh()
	elif _is_battle_playing() or gamepad_nav.modal() != null:
		if _return_retry.is_stopped():
			_return_retry.start()
		return
	else:
		UiFx.hide_tooltip()
		daily_gift_dialog.open_dialog()
	_return_retry.stop()


func _gift_visible() -> bool:
	return chest_dialog.visible or daily_gift_dialog.visible


func _claim_daily_gift(origin: Vector2) -> void:
	_daily_pending = false
	UiFx.reserve_custard_flight(int(GameData.daily_gift().get("custard", 0)))
	var reward: Dictionary = GameData.claim_daily_gift()
	if reward.is_empty():
		UiFx.cancel_reserved_custard_flight()
	else:
		reward.erase("day")
		UiFx.fly_reward(origin, reward)
	_show_return_rewards.call_deferred()


func _is_battle_playing() -> bool:
	var battle: BattleArena = arena
	return is_instance_valid(battle) and (battle.is_active() or battle._celebrating)

func _update_hud() -> void:
	if is_instance_valid(top_bar) and not UiFx.is_custard_flight_active():
		top_bar.set_custard(GameData.custard, false)


func _clear_content() -> void:
	if is_instance_valid(_arena_screen):
		_arena_screen.clear_arena()


func _snap_transition() -> void:
	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
	_transition_tween = null
	if is_instance_valid(_transition_target):
		_transition_target.position.x = 0.0
		_transition_target.modulate.a = 1.0
	_transition_target = null
	for bd: Control in _backdrops.values():
		bd.modulate.a = 1.0


func _play_transition(scr: ScreenBase, prev_tab: String, next_tab: String) -> void:
	_snap_transition()
	if not is_instance_valid(scr) or prev_tab == "" or prev_tab == next_tab:
		scr.position.x = 0.0
		scr.modulate.a = 1.0
		return
	var backdrop: Control = _backdrops.get(next_tab) as Control
	var prev_idx: int = TAB_ORDER.find(prev_tab)
	var next_idx: int = TAB_ORDER.find(next_tab)
	var dir: float = 1.0 if next_idx >= prev_idx else -1.0
	scr.position.x = dir * SLIDE_PX
	scr.modulate.a = 0.0
	_transition_target = scr
	_transition_tween = create_tween()
	_transition_tween.set_parallel(true)
	_transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_transition_tween.tween_property(scr, "position:x", 0.0, UiTokens.T_SCREEN)
	_transition_tween.tween_property(scr, "modulate:a", 1.0, UiTokens.T_SCREEN)
	if backdrop != null:
		backdrop.modulate.a = 0.0
		_transition_tween.tween_property(backdrop, "modulate:a", 1.0, UiTokens.T_SCREEN)
	_transition_tween.finished.connect(_on_transition_finished, CONNECT_ONE_SHOT)


func _on_transition_finished() -> void:
	_transition_tween = null
	if is_instance_valid(_transition_target):
		_transition_target.position.x = 0.0
		_transition_target.modulate.a = 1.0
	_transition_target = null
	for bd: Control in _backdrops.values():
		bd.modulate.a = 1.0


func _activate_tab_node(tab: String, record_history: bool = true) -> ScreenBase:
	_snap_transition()
	var prev_tab: String = current_tab
	if prev_tab != tab and _screens.has(prev_tab):
		var prev_scr: ScreenBase = _screens[prev_tab]
		prev_scr.on_hide()
		prev_scr.visible = false
		prev_scr.process_mode = Node.PROCESS_MODE_DISABLED
		prev_scr.position.x = 0.0
		prev_scr.modulate.a = 1.0
		if record_history:
			if tab == MAIN_TAB:
				_tab_history.clear()
			elif prev_tab != "":
				_tab_history.append(prev_tab)
	current_tab = tab
	for bd_tab: String in _backdrops:
		(_backdrops[bd_tab] as Control).visible = bd_tab == tab
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = 0
	if is_instance_valid(nav_bar):
		nav_bar.set_active_tab(tab, prev_tab != "")
	_update_hud()
	if not _screens.has(tab):
		return null
	var next_scr: ScreenBase = _screens[tab]
	next_scr.process_mode = Node.PROCESS_MODE_INHERIT
	next_scr.visible = true
	gamepad_nav.set_screen(next_scr, nav_bar.get_button(tab))
	return next_scr


func _show_tab_internal(tab: String, record_history: bool, animate: bool) -> void:
	var prev_tab: String = current_tab
	var next_scr: ScreenBase = _activate_tab_node(tab, record_history)
	if next_scr != null:
		next_scr.on_show()
		_sync_content_size()
		call_deferred("_sync_content_size")
		if animate:
			_play_transition(next_scr, prev_tab, tab)


func request_tab(tab: String) -> void:
	if not _screens.has(tab) or tab == current_tab:
		return
	if _screens.has(current_tab):
		var cur_scr: ScreenBase = _screens[current_tab]
		if is_instance_valid(cur_scr) and not cur_scr.can_leave(tab):
			return
	_show_tab(tab)


func _show_tab(tab: String) -> void:
	_show_tab_internal(tab, true, current_tab != "" and current_tab != tab)


func _start_practice(sup_k: String) -> void:
	var prev_tab: String = current_tab
	_activate_tab_node("campaign", true)
	if is_instance_valid(_arena_screen):
		_arena_screen.mark_shown()
		_arena_screen.start_practice(sup_k)
		_sync_content_size()
		call_deferred("_sync_content_size")
		if prev_tab != "" and prev_tab != "campaign":
			_play_transition(_arena_screen, prev_tab, "campaign")


func _launch_arena_battle(
	my_team: Array, enemies: Array, practice: bool = false, trial_idx: int = -1
) -> void:
	_activate_tab_node("campaign", false)
	if is_instance_valid(_arena_screen):
		_arena_screen.mark_shown()
		_arena_screen.launch_battle(my_team, enemies, practice, trial_idx)
		_sync_content_size()
		call_deferred("_sync_content_size")


func _on_quit_confirmed() -> void:
	GameData.save_game()
	Settings.save_settings()
	if quit_handler.is_valid():
		quit_handler.call()
		return
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.quit()


func _on_app_paused() -> void:
	if _app_paused:
		return
	_app_paused = true
	achievement_toast.set_paused(true)
	if is_instance_valid(splash):
		splash.set_app_paused(true)
	if is_instance_valid(coach):
		coach.refresh()
	UiFx.hide_tooltip()
	GameData.save_game()
	Settings.save_settings()
	for tab_k in _screens:
		var scr: ScreenBase = _screens[tab_k]
		if is_instance_valid(scr):
			scr.on_app_paused()


func _on_app_resumed() -> void:
	UiWindow.refresh_safe_margins()
	if not _app_paused:
		_refresh_day_phase()
		_refresh_goals_day()
		_show_return_rewards()
		return
	_app_paused = false
	achievement_toast.set_paused(is_instance_valid(splash))
	if is_instance_valid(splash):
		splash.set_app_paused(false)
	_refresh_day_phase()
	if is_instance_valid(_day_clock):
		_day_clock.start()
	for tab_k in _screens:
		var scr: ScreenBase = _screens[tab_k]
		if is_instance_valid(scr):
			scr.on_app_resumed()
	_record_return()


func _handle_back() -> bool:
	if is_instance_valid(splash):
		splash.dismiss()
		return true
	if chest_dialog.handle_back() or daily_gift_dialog.handle_back():
		return true
	if UiFx.hide_tooltip() or (is_instance_valid(quit_dialog) and quit_dialog.handle_back()):
		return true
	if is_instance_valid(settings_panel) and settings_panel.handle_back():
		return true
	if _screens.has(current_tab):
		var cur_scr: ScreenBase = _screens[current_tab]
		if is_instance_valid(cur_scr) and cur_scr.handle_back():
			return true
	return _navigate_back_tab()


func _navigate_back_tab() -> bool:
	if current_tab == MAIN_TAB:
		return false
	var target: String = MAIN_TAB
	var pop_idx: int = -1
	for i in range(_tab_history.size() - 1, -1, -1):
		var cand: String = _tab_history[i]
		if cand != current_tab and _screens.has(cand):
			target = cand
			pop_idx = i
			break
	if _screens.has(current_tab):
		var cur_scr_leave: ScreenBase = _screens[current_tab]
		if is_instance_valid(cur_scr_leave) and not cur_scr_leave.can_leave(target):
			return true
	if pop_idx >= 0:
		_tab_history.resize(pop_idx)
	else:
		_tab_history.clear()
	_show_tab_internal(target, false, true)
	return true


func _handle_browse_input(event: InputEvent) -> bool:
	if gamepad_nav.modal() != null:
		return false
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return false
	if not _screens.has(current_tab):
		return false
	var cur_scr: ScreenBase = _screens[current_tab]
	if not is_instance_valid(cur_scr):
		return false
	var dir: int = -1 if event.is_action_pressed("browse_prev") else 1
	return cur_scr.handle_browse(dir)
