class_name GoalsBookDetail
extends PanelContainer

var close_button: Button
var _title: Label
var _description: Label
var _first: TextureRect
var _second: TextureRect
var _portrait: TextureRect
var _source: Control


func _ready() -> void:
	theme_type_variation = &"OverlayPanel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	var card: PanelContainer = GoalsUi.panel(center, &"CardPanel")
	card.custom_minimum_size.x = 360
	var column: VBoxContainer = GoalsUi.column(card, 12)
	_title = GoalsUi.label(column, "", &"TitleLabel")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line: HBoxContainer = GoalsUi.row(column, 16)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	_first = GoalsUi.icon(line, null, 32)
	_portrait = GoalsUi.icon(line, null, 108)
	_second = GoalsUi.icon(line, null, 32)
	_description = GoalsUi.label(column, "", &"ChipLabel")
	_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_button = GoalsUi.button(column, "Понятно", &"GhostButton")
	close_button.custom_minimum_size.y = 56
	close_button.pressed.connect(close)
	hide()


func open_cell(cell: BookCell) -> void:
	_source = cell
	var e: Array[int] = CollectionBook.combo_elements(cell.combo_key)
	_title.text = BookSamples.pair_name(cell.combo_key)
	_first.texture = UiIcons.element(e[0])
	_second.texture = UiIcons.element(e[1])
	_portrait.texture = cell.portrait.texture
	_portrait.material = cell.portrait.material
	_description.text = BookSamples.recipe(cell.combo_key)
	if cell.discovered:
		_description.text = "Основатель" if cell.best_tier == 0 else (
			"Лучшая ступень: " + BookSamples.ROMAN[cell.best_tier]
		)
		if cell.supreme:
			_description.text += "\nВысшая лега уже в коллекции"
	show()
	Portraits.bind_portrait(_portrait,
		BookSamples.creature(cell.combo_key, cell.best_tier, cell.supreme), 128)
	close_button.grab_focus()


func close() -> void:
	hide()
	if is_instance_valid(_source) and _source.is_visible_in_tree():
		_source.grab_focus()
