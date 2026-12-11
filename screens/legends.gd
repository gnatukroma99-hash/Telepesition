extends ScreenBase
## Храм Высших лег: header with collection counter and «Модель | Арт» segmented toggle,
## responsive 2-3 column grid of collectible LegendCards (portraits / art, holo if owned,
## darkened silhouette + lock if not), and a shared LegendDetail overlay with ONE CreatureView.

signal practice_requested(sup_key: String)

const LEGEND_CARD_SCENE: PackedScene = preload("res://ui/legend_card.tscn")
const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")
const FONT_EXTRABOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")
const THREE_COL_MIN_WIDTH: float = 1040.0

var show_art_mode: bool = false

var _mode_group: ButtonGroup
var _legend_cards: Array[LegendCard] = []
var _cards_built: bool = false
var _count_chip: IconChip = null
var _title_plate_bg: NinePatchRect = null
var _title_ls: LabelSettings = null

@onready var _content: VBoxContainer = $Content
@onready var _back_btn: Button = $Content/HeaderRow/BackBtn
@onready var _title_plate: Control = $Content/HeaderRow/TitlePlate
@onready var _title_lbl: Label = $Content/HeaderRow/TitlePlate/TitleLabel
@onready var _count_host: HBoxContainer = $Content/HeaderRow/CountHost
@onready var _model_btn: Button = $Content/HeaderRow/ModeSegments/ModelBtn
@onready var _art_btn: Button = $Content/HeaderRow/ModeSegments/ArtBtn
@onready var _hint_lbl: Label = $Content/HintLabel
@onready var _legends_grid: GridContainer = $Content/LegendsGrid
@onready var _detail: LegendDetail = $DetailLayer/LegendDetail


func _ready() -> void:
	screen_id = "supremes"
	_back_btn.icon = UltButton.sized_icon(UiIcons.get_icon("arrow_left"), 20)
	_back_btn.pressed.connect(_on_back_pressed)
	_setup_title_plate()
	_model_btn.icon = UltButton.sized_icon(UiIcons.get_icon("model"), 22)
	_art_btn.icon = UltButton.sized_icon(UiIcons.get_icon("art"), 22)
	_model_btn.tooltip_text = "Показать модели Высших легенд"
	_art_btn.tooltip_text = "Показать коллекционные арты Высших легенд"
	_model_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_art_btn.mouse_filter = Control.MOUSE_FILTER_PASS

	_mode_group = ButtonGroup.new()
	_model_btn.button_group = _mode_group
	_art_btn.button_group = _mode_group
	_model_btn.set_pressed_no_signal(not show_art_mode)
	_art_btn.set_pressed_no_signal(show_art_mode)
	_model_btn.toggled.connect(_on_model_toggled)
	_art_btn.toggled.connect(_on_art_toggled)

	CoachTarget.tag(_legends_grid, "legends")
	_detail.practice_pressed.connect(_on_detail_practice_pressed)
	_detail.mode_toggle_requested.connect(set_art_mode)

	if not resized.is_connected(_update_grid_columns):
		resized.connect(_update_grid_columns)
	if not GameData.roster_changed.is_connected(_on_data_changed):
		GameData.roster_changed.connect(_on_data_changed)
	if not GameData.progress_reset.is_connected(_on_data_changed):
		GameData.progress_reset.connect(_on_data_changed)
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	_apply_compact()
	_update_grid_columns()


func _exit_tree() -> void:
	if GameData.roster_changed.is_connected(_on_data_changed):
		GameData.roster_changed.disconnect(_on_data_changed)
	if GameData.progress_reset.is_connected(_on_data_changed):
		GameData.progress_reset.disconnect(_on_data_changed)
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()
	_update_grid_columns()


func on_show() -> void:
	_is_shown = true
	_dirty = false
	_refresh_queued = false
	refresh()


func on_hide() -> void:
	super.on_hide()
	close_detail()


func handle_back() -> bool:
	if is_detail_open():
		close_detail()
		return true
	return false


func open_detail(sup_key: String) -> void:
	if not GameData.SUPREME_LEGENDS.has(sup_key):
		return
	if not is_node_ready():
		return
	_detail.set_compact(_compact)
	_detail.open_legend(sup_key, holo_mat, show_art_mode)


func close_detail() -> void:
	if is_instance_valid(_detail) and _detail.visible:
		_detail.close()


func is_detail_open() -> bool:
	return is_instance_valid(_detail) and _detail.visible


func refresh() -> void:
	_ensure_legend_cards()
	_refresh_cards_and_counter()
	_sync_mode_buttons()
	_update_grid_columns()
	if is_detail_open():
		_detail.refresh()


func set_art_mode(art_mode: bool) -> void:
	if show_art_mode == art_mode:
		return
	show_art_mode = art_mode
	_sync_mode_buttons()
	for card: LegendCard in _legend_cards:
		card.set_art_mode(show_art_mode)
	if is_instance_valid(_detail):
		_detail.set_art_mode(show_art_mode)


func _ensure_legend_cards() -> void:
	if _cards_built:
		return
	_cards_built = true
	for key_v in GameData.SUPREME_LEGENDS.keys():
		var card: LegendCard = LEGEND_CARD_SCENE.instantiate() as LegendCard
		card.card_pressed.connect(open_detail)
		_legends_grid.add_child(card)
		card.set_compact(_compact)
		_legend_cards.append(card)


func _refresh_cards_and_counter() -> void:
	var keys: Array = GameData.SUPREME_LEGENDS.keys()
	var owned_species: int = 0
	for i in range(mini(keys.size(), _legend_cards.size())):
		var key: String = str(keys[i])
		var count: int = LegendCard.owned_count_of(key)
		if count > 0:
			owned_species += 1
		_legend_cards[i].bind({
			"key": key,
			"holo": holo_mat,
			"art_mode": show_art_mode,
			"owned_count": count,
		})
	_update_count_chip(owned_species, keys.size())


func _update_count_chip(owned_count: int, total: int) -> void:
	if _count_chip == null:
		_count_chip = ICON_CHIP_SCENE.instantiate() as IconChip
		_count_chip.set_icon_size(18)
		_count_host.add_child(_count_chip)
	var label_txt: String = (
		"%d / %d" % [owned_count, total] if _compact
		else "Собрано: %d / %d" % [owned_count, total]
	)
	var variation: StringName = &"RarityPlateR5" if owned_count > 0 else &"ChipPanel"
	_count_chip.setup(
		UiIcons.get_icon("crown"),
		label_txt,
		"Высших легенд в твоём Супердоме: %d из %d" % [owned_count, total],
		variation
	)


func _update_grid_columns() -> void:
	if not is_node_ready():
		return
	var cols: int = 2
	if not _compact and size.x >= THREE_COL_MIN_WIDTH:
		cols = 3
	if _legends_grid.columns != cols:
		_legends_grid.columns = cols


func _sync_mode_buttons() -> void:
	if is_instance_valid(_model_btn):
		_model_btn.set_pressed_no_signal(not show_art_mode)
	if is_instance_valid(_art_btn):
		_art_btn.set_pressed_no_signal(show_art_mode)


func _on_model_toggled(pressed: bool) -> void:
	if pressed:
		set_art_mode(false)


func _on_art_toggled(pressed: bool) -> void:
	if pressed:
		set_art_mode(true)


func _on_detail_practice_pressed(sup_key: String) -> void:
	practice_requested.emit(sup_key)


func _on_data_changed() -> void:
	request_refresh()


func _on_settings_changed(key: String) -> void:
	if key == "graphics_3d" or key == "quality":
		request_refresh()


func _on_back_pressed() -> void:
	navigate_requested.emit("valley")


func _setup_title_plate() -> void:
	_title_plate_bg = UiKit.nine("plate_winged", 0.28)
	_title_plate_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_plate.add_child(_title_plate_bg)
	_title_plate.move_child(_title_plate_bg, 0)
	_title_ls = LabelSettings.new()
	_title_ls.font = FONT_EXTRABOLD
	_title_ls.font_size = 20
	_title_ls.font_color = Color("#3a1e0a")
	_title_ls.outline_size = 3
	_title_ls.outline_color = Color("#fff5d8")
	_title_lbl.label_settings = _title_ls


func _apply_compact() -> void:
	if not is_node_ready():
		return
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_back_btn.custom_minimum_size = Vector2(96.0 if _compact else 112.0, btn_h)
	_title_plate.custom_minimum_size = Vector2(
		240.0 if _compact else 308.0, 52.0 if _compact else 58.0
	)
	if _title_ls != null:
		_title_ls.font_size = 17 if _compact else 21
	_model_btn.custom_minimum_size = Vector2(116.0 if _compact else 124.0, btn_h)
	_art_btn.custom_minimum_size = Vector2(96.0 if _compact else 104.0, btn_h)
	_hint_lbl.visible = not _compact
	_content.add_theme_constant_override("separation", 10 if _compact else 14)
	var sep: int = 12 if _compact else 16
	_legends_grid.add_theme_constant_override("h_separation", sep)
	_legends_grid.add_theme_constant_override("v_separation", sep)
	for card: LegendCard in _legend_cards:
		card.set_compact(_compact)
	if is_instance_valid(_detail):
		_detail.set_compact(_compact)
	if _cards_built:
		_refresh_cards_and_counter()
