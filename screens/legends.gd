extends ScreenBase
## Высшие легенды screen: TitleLabel header, segmented «Модель | Арт» toggle (ButtonGroup),
## trials ladder (TrialRow pool), and Supreme Legend showcase cards (LegendCard pool).

signal trial_requested(trial_idx: int)
signal practice_requested(sup_key: String)

const TRIAL_ROW_SCENE: PackedScene = preload("res://ui/trial_row.tscn")
const LEGEND_CARD_SCENE: PackedScene = preload("res://ui/legend_card.tscn")

var show_art_mode: bool = false

var _mode_group: ButtonGroup
var _trial_rows: Array[TrialRow] = []
var _legend_cards: Array[LegendCard] = []
var _cards_built: bool = false

@onready var _header_icon: TextureRect = $Content/HeaderRow/HeaderIcon
@onready var _model_btn: Button = $Content/HeaderRow/ModeSegments/ModelBtn
@onready var _art_btn: Button = $Content/HeaderRow/ModeSegments/ArtBtn
@onready var _trials_icon: TextureRect = $Content/TrialsCard/TrialsVBox/TrialsHeader/TrialsIcon
@onready var _trials_list: VBoxContainer = $Content/TrialsCard/TrialsVBox/TrialsList
@onready var _legends_list: VBoxContainer = $Content/LegendsList


func _ready() -> void:
	screen_id = "supremes"
	_header_icon.texture = UiIcons.get_icon("tab_legends")
	_trials_icon.texture = UiIcons.get_icon("trophy")
	_model_btn.icon = UltButton.sized_icon(UiIcons.get_icon("model"), 22)
	_art_btn.icon = UltButton.sized_icon(UiIcons.get_icon("art"), 22)
	_model_btn.tooltip_text = "Показать живые модели Высших легенд"
	_art_btn.tooltip_text = "Показать коллекционные аниме-арты"

	_mode_group = ButtonGroup.new()
	_model_btn.button_group = _mode_group
	_art_btn.button_group = _mode_group
	_model_btn.set_pressed_no_signal(not show_art_mode)
	_art_btn.set_pressed_no_signal(show_art_mode)
	_model_btn.toggled.connect(_on_model_toggled)
	_art_btn.toggled.connect(_on_art_toggled)

	_ensure_trial_rows()
	if not GameData.roster_changed.is_connected(_on_data_changed):
		GameData.roster_changed.connect(_on_data_changed)
	if not GameData.progress_reset.is_connected(_on_data_changed):
		GameData.progress_reset.connect(_on_data_changed)
	_apply_compact()


func _exit_tree() -> void:
	if GameData.roster_changed.is_connected(_on_data_changed):
		GameData.roster_changed.disconnect(_on_data_changed)
	if GameData.progress_reset.is_connected(_on_data_changed):
		GameData.progress_reset.disconnect(_on_data_changed)


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func on_show() -> void:
	_is_shown = true
	_dirty = false
	_refresh_queued = false
	refresh()


func refresh() -> void:
	_ensure_trial_rows()
	_refresh_trials()
	_ensure_legend_cards()
	_sync_mode_buttons()


func set_art_mode(art_mode: bool) -> void:
	if show_art_mode == art_mode:
		return
	show_art_mode = art_mode
	_sync_mode_buttons()
	for card: LegendCard in _legend_cards:
		card.set_art_mode(show_art_mode)


func _ensure_trial_rows() -> void:
	if _trial_rows.size() == GameData.TRIALS.size():
		return
	for i in range(_trial_rows.size(), GameData.TRIALS.size()):
		var row: TrialRow = TRIAL_ROW_SCENE.instantiate() as TrialRow
		row.start_pressed.connect(func(idx: int) -> void: trial_requested.emit(idx))
		_trials_list.add_child(row)
		row.set_compact(_compact)
		_trial_rows.append(row)


func _refresh_trials() -> void:
	for i in range(GameData.TRIALS.size()):
		var tr_cfg: Dictionary = GameData.TRIALS[i]
		var t_key: String = str(tr_cfg["key"])
		var leg_cfg: Dictionary = GameData.SUPREME_LEGENDS.get(t_key, {})
		_trial_rows[i].bind({
			"index": i,
			"name": str(leg_cfg.get("name", t_key)),
			"lvl": int(tr_cfg["lvl"]),
			"reward": int(tr_cfg["reward"]),
			"done": GameData.trials_done.has(i),
			"open": GameData.trial_unlocked(i),
		})


func _ensure_legend_cards() -> void:
	if _cards_built:
		for card: LegendCard in _legend_cards:
			card.set_art_mode(show_art_mode)
		return
	_cards_built = true
	for key_v in GameData.SUPREME_LEGENDS.keys():
		var key: String = str(key_v)
		var card: LegendCard = LEGEND_CARD_SCENE.instantiate() as LegendCard
		card.practice_pressed.connect(func(k: String) -> void: practice_requested.emit(k))
		_legends_list.add_child(card)
		card.set_compact(_compact)
		card.bind({
			"key": key,
			"holo": holo_mat,
			"art_mode": show_art_mode,
		})
		_legend_cards.append(card)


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


func _on_data_changed() -> void:
	request_refresh()


func _apply_compact() -> void:
	if not is_node_ready():
		return
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_model_btn.custom_minimum_size = Vector2(124.0, btn_h)
	_art_btn.custom_minimum_size = Vector2(104.0, btn_h)
	for row: TrialRow in _trial_rows:
		row.set_compact(_compact)
	for card: LegendCard in _legend_cards:
		card.set_compact(_compact)
