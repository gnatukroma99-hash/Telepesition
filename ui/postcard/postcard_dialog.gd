class_name PostcardDialog
extends PanelContainer

signal closed
signal finished(result: Dictionary)

enum State { IDLE, RENDERING, SAVED, FAILED }

var state: State = State.IDLE
var result: Dictionary = {}
var renderer: PostcardRender
var preview: TextureRect
var status_label: Label
var done_button: Button
var folder_button: Button
var _card: PanelContainer
var _safe: MarginContainer
var _compact: bool = false
var _generation: int = 0


func _ready() -> void:
	hide()
	theme_type_variation = &"OverlayPanel"
	mouse_filter = MOUSE_FILTER_STOP
	_build()
	resized.connect(_layout)
	UiWindow.safe_margins_changed.connect(_on_safe_changed)
	GameData.night_mode_changed.connect(_on_theme_changed)
	_layout()


func _exit_tree() -> void:
	if renderer != null:
		renderer.cancel()
	if UiWindow.safe_margins_changed.is_connected(_on_safe_changed):
		UiWindow.safe_margins_changed.disconnect(_on_safe_changed)
	if GameData.night_mode_changed.is_connected(_on_theme_changed):
		GameData.night_mode_changed.disconnect(_on_theme_changed)


func open_for(p: Dictionary, show_art: bool = false) -> void:
	if state == State.RENDERING or p.is_empty():
		return
	_generation += 1
	var job: int = _generation
	result = {}
	state = State.RENDERING
	theme = UiWindow.get_theme_for_mode(GameData.night_mode)
	preview.texture = null
	preview.hide()
	folder_button.hide()
	status_label.text = "Рисуем карточку…"
	done_button.text = "Закрыть"
	show()
	_layout()
	done_button.grab_focus()
	var image: Image = await renderer.render(p, show_art)
	if job != _generation or not visible:
		return
	result = CardExport.save(image, int(p.get("uid", -1)))
	state = State.SAVED if bool(result["ok"]) else State.FAILED
	if state == State.SAVED:
		preview.texture = ImageTexture.create_from_image(image)
		preview.show()
		status_label.text = (
			"Карточка сохранена в Галерею" if str(result["gallery"]) != ""
			else "Карточка сохранена"
		)
		folder_button.visible = CardExport.can_open_folder()
	else:
		status_label.text = "Не получилось сохранить карточку"
	done_button.text = "Готово"
	done_button.grab_focus()
	finished.emit(result)


func close_dialog() -> void:
	_generation += 1
	if renderer != null:
		renderer.cancel()
	state = State.IDLE
	preview.texture = null
	if visible:
		hide()
		closed.emit()


func handle_back() -> bool:
	if not visible:
		return false
	close_dialog()
	return true


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_layout()


func _build() -> void:
	if renderer == null:
		renderer = PostcardRender.new()
	add_child(renderer)
	_safe = MarginContainer.new()
	add_child(_safe)
	var center := CenterContainer.new()
	_safe.add_child(center)
	_card = PanelContainer.new()
	_card.theme_type_variation = &"CardPanel"
	center.add_child(_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_card.add_child(row)
	preview = TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(preview)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 280
	column.size_flags_vertical = SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 16)
	row.add_child(column)
	var title := Label.new()
	title.text = "Сохранить карточку"
	title.theme_type_variation = &"SubtitleLabel"
	column.add_child(title)
	status_label = Label.new()
	status_label.theme_type_variation = &"InfoLabel"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status_label)
	folder_button = Button.new()
	folder_button.text = "Открыть папку"
	folder_button.pressed.connect(_open_folder)
	column.add_child(folder_button)
	done_button = Button.new()
	done_button.text = "Готово"
	done_button.theme_type_variation = &"PrimaryButton"
	done_button.pressed.connect(close_dialog)
	column.add_child(done_button)


func _layout() -> void:
	var margins: Vector4i = UiWindow.safe_margins
	_safe.add_theme_constant_override("margin_left", margins.x + 16)
	_safe.add_theme_constant_override("margin_top", margins.y + 16)
	_safe.add_theme_constant_override("margin_right", margins.z + 16)
	_safe.add_theme_constant_override("margin_bottom", margins.w + 16)
	var h: float = clampf(size.y - margins.y - margins.w - 76, 140, 560)
	preview.custom_minimum_size = Vector2(h * 5.0 / 7.0, h)
	var target: float = 56.0 if _compact else 48.0
	done_button.custom_minimum_size.y = target
	folder_button.custom_minimum_size.y = target


func _open_folder() -> void:
	CardExport.open_folder()


func _on_safe_changed(_margins: Vector4i) -> void:
	_layout()


func _on_theme_changed(night: bool) -> void:
	theme = UiWindow.get_theme_for_mode(night)
