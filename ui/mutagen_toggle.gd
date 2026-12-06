class_name MutagenToggle
extends Button
## ToggleCardButton for Пузи-мутаген, with a free dose count or the custard surcharge.

signal mutagen_toggled(enabled: bool)

var _compact: bool = false
var _built: bool = false

var _icon_rect: TextureRect
var _title_lbl: Label
var _state_lbl: Label
var _desc_lbl: Label
var _cost_icon: TextureRect
var _cost_lbl: Label


func _ready() -> void:
	_ensure_ui()
	if not toggled.is_connected(_on_toggled):
		toggled.connect(_on_toggled)
	GameData.goals_changed.connect(_sync_labels)
	_sync_labels()
	_apply_compact()


func _exit_tree() -> void:
	if GameData.goals_changed.is_connected(_sync_labels):
		GameData.goals_changed.disconnect(_sync_labels)


func set_enabled(on: bool) -> void:
	_ensure_ui()
	set_pressed_no_signal(on)
	_sync_labels()


func is_enabled() -> bool:
	return button_pressed


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func _ensure_ui() -> void:
	if _built:
		return
	_built = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	toggle_mode = true
	theme_type_variation = &"ToggleCardButton"
	text = ""

	var margin := MarginContainer.new()
	margin.name = "ContentMargin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.name = "HBox"
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 12)
	margin.add_child(hbox)

	_icon_rect = TextureRect.new()
	_icon_rect.name = "MutagenIcon"
	_icon_rect.texture = UiIcons.get_icon("mutagen")
	_icon_rect.custom_minimum_size = Vector2(34.0, 34.0)
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_icon_rect)

	var text_col := VBoxContainer.new()
	text_col.name = "TextCol"
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_col.add_theme_constant_override("separation", 2)
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(text_col)

	var top_row := HBoxContainer.new()
	top_row.name = "TopRow"
	top_row.add_theme_constant_override("separation", 8)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_child(top_row)

	_title_lbl = Label.new()
	_title_lbl.name = "TitleLabel"
	_title_lbl.theme_type_variation = &"SubtitleLabel"
	_title_lbl.text = "Мутаген"
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(_title_lbl)

	_state_lbl = Label.new()
	_state_lbl.name = "StateLabel"
	_state_lbl.theme_type_variation = &"SuccessLabel"
	_state_lbl.text = "Вкл"
	_state_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_state_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(_state_lbl)

	_desc_lbl = Label.new()
	_desc_lbl.name = "DescLabel"
	_desc_lbl.theme_type_variation = &"DimLabel"
	_desc_lbl.text = "78% мутация · выше ступень и редкость"
	_desc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_child(_desc_lbl)

	var cost_chip := PanelContainer.new()
	cost_chip.name = "CostChip"
	cost_chip.theme_type_variation = &"ChipPanel"
	cost_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(cost_chip)

	var cost_hb := HBoxContainer.new()
	cost_hb.name = "CostHBox"
	cost_hb.add_theme_constant_override("separation", 5)
	cost_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_chip.add_child(cost_hb)

	_cost_icon = TextureRect.new()
	_cost_icon.name = "CostIcon"
	_cost_icon.texture = UiIcons.get_icon("custard")
	_cost_icon.custom_minimum_size = Vector2(20.0, 20.0)
	_cost_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cost_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cost_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cost_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_hb.add_child(_cost_icon)

	_cost_lbl = Label.new()
	_cost_lbl.name = "CostLabel"
	_cost_lbl.theme_type_variation = &"GoldLabel"
	_cost_lbl.text = "+%d" % GameData.MUTAGEN_COST
	_cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_hb.add_child(_cost_lbl)


func _sync_labels() -> void:
	if not _built:
		return
	var doses: int = GameData.mutagen_doses
	_cost_lbl.text = "×%d" % doses if doses > 0 else "+%d" % GameData.MUTAGEN_COST
	_cost_icon.texture = UiIcons.get_icon("mutagen" if doses > 0 else "custard")
	var cost_text: String = (
		"Бесплатный мутаген: %d" % doses if doses > 0
		else "Пузи-мутаген (+%d пузи-крема)" % GameData.MUTAGEN_COST
	)
	tooltip_text = cost_text + ". 78% шанс мутации, выше шанс следующей ступени и высокой редкости."
	if button_pressed:
		_state_lbl.text = "Вкл"
		_state_lbl.theme_type_variation = &"SuccessLabel"
	else:
		_state_lbl.text = "Выкл"
		_state_lbl.theme_type_variation = &"DimLabel"


func _apply_compact() -> void:
	if not _built:
		return
	var min_h: float = 58.0 if _compact else 70.0
	custom_minimum_size = Vector2(210.0 if _compact else 300.0, min_h)
	_title_lbl.theme_type_variation = &"ChipLabel" if _compact else &"SubtitleLabel"
	_desc_lbl.visible = not _compact
	_desc_lbl.text = "78% мутация · выше ступень и редкость"
	var ic_px: float = 26.0 if _compact else 34.0
	_icon_rect.custom_minimum_size = Vector2(ic_px, ic_px)


func _on_toggled(on: bool) -> void:
	_sync_labels()
	mutagen_toggled.emit(on)
