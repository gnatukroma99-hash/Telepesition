class_name ValleyScreen
extends ScreenBase
## Долина, the main screen (AFK-3, R01): the painted valley (day / night / winter) as the
## shell's backdrop, its buildings as entries (ValleyRules), red dots from
## GameData.valley_badges(), the idle chest by the Супердом. Buildings are tagged for the coach
## as "valley_<id>".

signal chest_requested

const RIBBON_PX: float = 44.0
const DOT_PX: float = 22.0

var _backdrop: TextureRect
var _plate_path: String = ""
var _hotspots: Dictionary = {}
var _ribbons: Dictionary = {}
var _dots: Dictionary = {}
var _chest_btn: TextureButton
var _chest_bar: ProgressBar
var _chest_lbl: Label
var _chest_dot: TextureRect
var _tick: Timer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_backdrop = TextureRect.new()
	_backdrop.name = "ValleyBackdrop"
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.resized.connect(_layout)
	for b: Dictionary in ValleyRules.entries():
		_build_entry(b)
	_build_chest()
	_tick = Timer.new()
	_tick.wait_time = 1.0
	_tick.timeout.connect(_refresh_live)
	add_child(_tick)
	resized.connect(_layout)
	for sig: Signal in [
		GameData.chest_changed, GameData.goals_changed, GameData.roster_changed,
		GameData.team_changed, GameData.campaign_changed,
	]:
		sig.connect(_on_data_changed)
	for sig2: Signal in [
		GameData.creature_leveled_up, GameData.creature_ascended, GameData.currency_changed,
	]:
		sig2.connect(_on_data_changed.unbind(2))
	GameData.night_mode_changed.connect(_on_night_changed)
	_apply_plate()


func get_backdrop() -> Control:
	return _backdrop


func uses_viewport_height() -> bool:
	return true


func on_show() -> void:
	super.on_show()
	_apply_plate()
	_refresh_live()
	_tick.start()
	_layout.call_deferred()


func on_hide() -> void:
	super.on_hide()
	_tick.stop()


func refresh() -> void:
	_refresh_live()
	_layout()


## The building's entry button (tests, coach).
func get_entry(id: String) -> Control:
	return _hotspots.get(id) as Control


func get_chest_button() -> Control:
	return _chest_btn


## Where the plate lies, in this screen's coordinates.
func plate_rect() -> Rect2:
	if not is_instance_valid(_backdrop) or not _backdrop.is_inside_tree():
		return Rect2()
	var r: Rect2 = ValleyRules.cover_rect(_backdrop.size)
	var to_local: Transform2D = (
		get_global_transform().affine_inverse() * _backdrop.get_global_transform()
	)
	return Rect2(to_local * r.position, to_local.basis_xform(r.size))


func _build_entry(b: Dictionary) -> void:
	var id: String = str(b["id"])
	var hot := Button.new()
	hot.name = "Entry_" + id
	hot.flat = true
	hot.focus_mode = Control.FOCUS_ALL
	hot.tooltip_text = str(b["title"])
	hot.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	hot.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	hot.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	hot.pressed.connect(func() -> void: navigate_requested.emit(str(b["tab"])))
	CoachTarget.tag(hot, ValleyRules.coach_id(id))
	add_child(hot)
	_hotspots[id] = hot
	var ribbon := PanelContainer.new()
	ribbon.name = "Ribbon_" + id
	ribbon.theme_type_variation = &"ChipPanel"
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.text = str(b["title"])
	lbl.theme_type_variation = &"ChipLabel"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ribbon.add_child(lbl)
	add_child(ribbon)
	_ribbons[id] = ribbon
	_dots[id] = _make_dot(ribbon)


func _build_chest() -> void:
	_chest_btn = TextureButton.new()
	_chest_btn.name = "ValleyChest"
	_chest_btn.texture_normal = load("res://assets/afk/valley/chest.png") as Texture2D
	_chest_btn.ignore_texture_size = true
	_chest_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_chest_btn.tooltip_text = "Сундук"
	_chest_btn.pressed.connect(func() -> void: chest_requested.emit())
	CoachTarget.tag(_chest_btn, ValleyRules.coach_id("chest"))
	add_child(_chest_btn)
	_chest_bar = ProgressBar.new()
	_chest_bar.name = "ChestBar"
	_chest_bar.show_percentage = false
	_chest_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chest_bar)
	_chest_lbl = Label.new()
	_chest_lbl.name = "ChestTime"
	_chest_lbl.theme_type_variation = &"ChipLabel"
	_chest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chest_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chest_lbl)
	_chest_dot = _make_dot(_chest_btn)


func _make_dot(parent: Control) -> TextureRect:
	var dot := TextureRect.new()
	dot.texture = load("res://assets/afk/ui/dot_red.png") as Texture2D
	dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dot.offset_left = -DOT_PX * 0.7
	dot.offset_right = DOT_PX * 0.3
	dot.offset_top = -DOT_PX * 0.3
	dot.offset_bottom = DOT_PX * 0.7
	dot.visible = false
	parent.add_child(dot)
	return dot


func _apply_plate() -> void:
	var path: String = ValleyRules.plate_path(GameData.night_mode, Season.month())
	if path != _plate_path:
		_plate_path = path
		_backdrop.texture = load(path) as Texture2D


func _on_night_changed(_is_night: bool) -> void:
	_apply_plate()


func _on_data_changed() -> void:
	if _is_shown:
		_refresh_live()


func _refresh_live() -> void:
	var badges: Dictionary = GameData.valley_badges()
	for id: String in _dots:
		(_dots[id] as TextureRect).visible = bool(badges.get(id, false))
	var chest: Dictionary = GameData.chest_pending()
	var minutes: float = float(chest.get("minutes", 0.0))
	_chest_bar.max_value = AfkRules.CHEST_CAP_MIN
	_chest_bar.value = minutes
	_chest_lbl.text = _chest_time(minutes)
	_chest_dot.visible = bool(badges.get("chest", false))


func _chest_time(minutes: float) -> String:
	var m: int = int(minutes)
	return "%d ч %02d мин" % [m / 60, m % 60]


func _layout() -> void:
	var plate: Rect2 = plate_rect()
	if plate.size.x <= 0.0:
		return
	for b: Dictionary in ValleyRules.entries():
		var id: String = str(b["id"])
		var r: Rect2 = b["rect"]
		var hot: Control = _hotspots[id]
		hot.position = plate.position + r.position * plate.size
		hot.size = r.size * plate.size
		var ribbon: Control = _ribbons[id]
		var rs: Vector2 = ribbon.get_combined_minimum_size()
		rs.y = maxf(rs.y, RIBBON_PX)
		var at: Vector2 = plate.position + (b["ribbon"] as Vector2) * plate.size - rs * 0.5
		ribbon.size = rs
		ribbon.position = at.clamp(Vector2.ZERO, (size - rs).max(Vector2.ZERO))
	var cw: float = ValleyRules.CHEST_WIDTH * plate.size.x
	var cc: Vector2 = plate.position + ValleyRules.CHEST_AT * plate.size
	_chest_btn.size = Vector2(cw, cw)
	_chest_btn.position = cc - _chest_btn.size * 0.5
	_chest_bar.size = Vector2(cw, 12.0)
	_chest_bar.position = Vector2(cc.x - cw * 0.5, cc.y + cw * 0.5)
	_chest_lbl.size = Vector2(cw * 1.4, _chest_lbl.get_combined_minimum_size().y)
	_chest_lbl.position = Vector2(cc.x - cw * 0.7, _chest_bar.position.y + 14.0)
