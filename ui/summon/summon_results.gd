class_name SummonResults
extends PanelContainer
## ×10 summon results overlay (2 rows of 5 cards):
## cards pop in one by one (~0.08 s, tap or A/Space reveals all immediately),
## Legendary & Supreme cards pulse gold/pink, tapping any card opens RevealOverlay.
## Fits 1600x720 phone landscape and 853x547 compact without scrolling.

signal card_pressed(pet: Dictionary)
signal summon_again_requested(kind: String, count: int)
signal closed

const CARD_COUNT: int = 10
const STAGGER_SEC: float = 0.08
const POP_DUR: float = 0.18
const SKIP_ARM_SEC: float = 0.06
const CARD_SCRIPT: GDScript = preload("res://ui/summon/summon_result_card.gd")
const BTN_SCRIPT: GDScript = preload("res://ui/summon/summon_button.gd")

var _kind: String = "normal"
var _pets: Array[Dictionary] = []
var _cards: Array[SummonResultCard] = []
var _revealed: int = 0
var _stagger_t: float = 0.0
var _elapsed: float = 0.0
var _glow_t: float = 0.0
var _pop_progress: PackedFloat32Array = PackedFloat32Array()
var _has_high_rar: bool = false
var _compact: bool = false
var _app_paused: bool = false

var _again_btn: SummonActionButton

@onready var _safe_pad: MarginContainer = $SafePad
@onready var _main_vbox: VBoxContainer = $SafePad/MainVBox
@onready var _header_row: HBoxContainer = $SafePad/MainVBox/HeaderRow
@onready var _title_lbl: Label = $SafePad/MainVBox/HeaderRow/TitleLabel
@onready var _banner_lbl: Label = $SafePad/MainVBox/HeaderRow/BannerLabel
@onready var _skip_btn: Button = $SafePad/MainVBox/HeaderRow/SkipAllBtn
@onready var _grid_center: CenterContainer = $SafePad/MainVBox/GridCenter
@onready var _grid: GridContainer = $SafePad/MainVBox/GridCenter/CardsGrid
@onready var _actions_row: HBoxContainer = $SafePad/MainVBox/ActionsRow
@onready var _done_btn: Button = $SafePad/MainVBox/ActionsRow/DoneBtn


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)
	_pop_progress.resize(CARD_COUNT)
	_pop_progress.fill(1.0)
	_build_cards()
	_build_again_button()

	_skip_btn.pressed.connect(reveal_all)
	_done_btn.pressed.connect(close)
	if not GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.connect(_on_night_changed)
	if not GameData.currency_changed.is_connected(_on_currency_changed):
		GameData.currency_changed.connect(_on_currency_changed)
	if not UiWindow.safe_margins_changed.is_connected(_apply_safe_margins):
		UiWindow.safe_margins_changed.connect(_apply_safe_margins)
	if not resized.is_connected(_sync_layout):
		resized.connect(_sync_layout)
	var vp_node: Viewport = get_viewport()
	if vp_node != null and not vp_node.size_changed.is_connected(_sync_layout):
		vp_node.size_changed.connect(_sync_layout)
	_sync_theme()
	_apply_safe_margins(UiWindow.safe_margins)
	_apply_compact()


func _exit_tree() -> void:
	set_process(false)
	if GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.disconnect(_on_night_changed)
	if GameData.currency_changed.is_connected(_on_currency_changed):
		GameData.currency_changed.disconnect(_on_currency_changed)
	if UiWindow.safe_margins_changed.is_connected(_apply_safe_margins):
		UiWindow.safe_margins_changed.disconnect(_apply_safe_margins)
	var vp_node: Viewport = get_viewport()
	if vp_node != null and vp_node.size_changed.is_connected(_sync_layout):
		vp_node.size_changed.disconnect(_sync_layout)


func _input(event: InputEvent) -> void:
	if not visible or _app_paused or not is_revealing() or _elapsed < SKIP_ARM_SEC:
		return
	var skip: bool = false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		skip = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		skip = st.pressed and st.device != InputEvent.DEVICE_ID_EMULATION
	elif event is InputEventKey:
		var ke: InputEventKey = event
		skip = ke.pressed and not ke.echo and (
			ke.keycode == KEY_SPACE or event.is_action_pressed("ui_accept")
		)
	if skip:
		reveal_all()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible or _app_paused:
		set_process(false)
		return
	var dt: float = minf(delta, 0.05)
	_elapsed += dt
	_glow_t += dt

	if _revealed < _pets.size():
		_stagger_t += dt
		while _stagger_t >= STAGGER_SEC and _revealed < _pets.size():
			_stagger_t -= STAGGER_SEC
			_reveal_card(_revealed, false)
			_revealed += 1
		if _revealed >= _pets.size():
			_on_all_revealed()

	var any_popping: bool = false
	for i in range(_pets.size()):
		if _pop_progress[i] < 1.0:
			any_popping = true
			_pop_progress[i] = minf(1.0, _pop_progress[i] + dt / POP_DUR)
			_apply_card_pop(i, _pop_progress[i])
		if _has_high_rar and _cards[i].is_high_rarity() and _cards[i].visible:
			_cards[i].set_glow_phase(_glow_t)

	if not is_revealing() and not any_popping and not _has_high_rar:
		set_process(false)


func show_results(pets: Array[Dictionary], kind: String, instant: bool = false) -> void:
	_kind = kind if SummonRules.is_kind(kind) else "normal"
	_pets = pets.duplicate()
	_sync_theme()
	_app_paused = false
	_elapsed = 0.0
	_stagger_t = 0.0
	_glow_t = 0.0
	_revealed = 0
	_has_high_rar = false

	_title_lbl.text = "Призыв ×%d" % _pets.size()
	_banner_lbl.text = str(SummonRules.KIND_NAMES.get(_kind, "Обычный призыв"))

	var best_rar: int = 1
	for i in range(CARD_COUNT):
		var card: SummonResultCard = _cards[i]
		if i < _pets.size():
			var p: Dictionary = _pets[i]
			var uid: int = int(p.get("uid", -1))
			var disc: Dictionary = GameData.discovery_of(uid)
			var is_new: bool = bool(disc.get("combo", false))
			card.bind_pet(p, is_new)
			var r: int = AfkRules.rarity_of(p)
			best_rar = maxi(best_rar, r)
			if r >= 4:
				_has_high_rar = true
			card.visible = true
			card.disabled = not instant
			_pop_progress[i] = 1.0 if instant else 0.0
			card.modulate = Color.WHITE if instant else Color(1.0, 1.0, 1.0, 0.0)
			card.scale = Vector2.ONE if instant else Vector2(0.76, 0.76)
		else:
			card.visible = false

	visible = true
	_refresh_actions()
	_apply_safe_margins(UiWindow.safe_margins)
	_sync_layout()
	if instant:
		_revealed = _pets.size()
		_skip_btn.visible = false
		set_process(_has_high_rar)
	else:
		_skip_btn.visible = _pets.size() > 1
		if not _pets.is_empty():
			_reveal_card(0, false)
			_revealed = 1
			if _revealed >= _pets.size():
				_on_all_revealed()
		set_process(true)
	Sfx.play("reveal_%d" % best_rar)


func reveal_all() -> void:
	if not visible:
		return
	for i in range(_pets.size()):
		_reveal_card(i, true)
	_revealed = _pets.size()
	_on_all_revealed()


func close() -> void:
	if not visible:
		return
	set_process(false)
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func is_revealing() -> bool:
	return visible and _revealed < _pets.size()


func get_cards() -> Array[SummonResultCard]:
	return _cards


func handle_back() -> bool:
	if not visible:
		return false
	if is_revealing():
		reveal_all()
		return true
	close()
	return true


func on_app_paused() -> void:
	_app_paused = true
	set_process(false)


func on_app_resumed() -> void:
	_app_paused = false
	if visible and (is_revealing() or _has_high_rar):
		set_process(true)


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()
	if visible:
		_sync_layout()


func _build_cards() -> void:
	for i in range(CARD_COUNT):
		var card: SummonResultCard = CARD_SCRIPT.new() as SummonResultCard
		card.name = "Card%d" % (i + 1)
		card.pet_chosen.connect(_on_card_chosen)
		_grid.add_child(card)
		_cards.append(card)


func _build_again_button() -> void:
	_again_btn = BTN_SCRIPT.new() as SummonActionButton
	_again_btn.name = "SummonAgain10Btn"
	_again_btn.pressed.connect(_on_again_pressed)
	_actions_row.add_child(_again_btn)
	_actions_row.move_child(_again_btn, 0)


func _reveal_card(idx: int, instant: bool) -> void:
	if idx < 0 or idx >= _cards.size():
		return
	var card: SummonResultCard = _cards[idx]
	card.disabled = false
	if instant:
		_pop_progress[idx] = 1.0
		card.scale = Vector2.ONE
		card.modulate = Color.WHITE
	else:
		_pop_progress[idx] = 0.01
		_apply_card_pop(idx, 0.01)


func _apply_card_pop(idx: int, u: float) -> void:
	var card: SummonResultCard = _cards[idx]
	card.pivot_offset = card.size * 0.5
	var c1: float = 1.70158
	var ease_v: float = 1.0 + (c1 + 1.0) * pow(u - 1.0, 3.0) + c1 * pow(u - 1.0, 2.0)
	var sc: float = lerpf(0.76, 1.0, ease_v)
	card.scale = Vector2(sc, sc)
	card.modulate = Color(1.0, 1.0, 1.0, clampf(u * 1.6, 0.0, 1.0))


func _on_all_revealed() -> void:
	_skip_btn.visible = false
	for i in range(_pets.size()):
		_cards[i].disabled = false


func _refresh_actions() -> void:
	if not is_node_ready():
		return
	var can_again: bool = GameData.can_summon(_kind, 10)
	_again_btn.visible = can_again
	if can_again:
		_again_btn.setup("Ещё ×10", GameData.summon_cost(_kind, 10), _kind == "star")
	_done_btn.theme_type_variation = &"Button" if can_again else &"PrimaryButton"


func _sync_layout() -> void:
	if not is_node_ready() or not visible:
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 4.0 or vp.y <= 4.0:
		vp = size
	if vp.x <= 4.0 or vp.y <= 4.0:
		return
	var m: Vector4i = UiWindow.safe_margins
	var pad_x: float = 8.0 if _compact else 36.0
	var pad_y: float = 8.0 if _compact else 20.0
	var avail_w: float = maxf(240.0, vp.x - float(m.x + m.z) - pad_x * 2.0)
	var avail_h: float = maxf(200.0, vp.y - float(m.y + m.w) - pad_y * 2.0)

	var h_sep: float = 6.0 if _compact else 14.0
	var v_sep: float = 6.0 if _compact else 14.0
	var header_h: float = 56.0 if _compact else 52.0
	var actions_h: float = 68.0 if _compact else 78.0
	var vbox_sep: float = 8.0 if _compact else 14.0
	var grid_h: float = maxf(150.0, avail_h - header_h - actions_h - vbox_sep * 2.0)

	var max_card_w: float = floorf((minf(avail_w, 1080.0) - h_sep * 4.0) / 5.0)
	var max_card_h: float = floorf((grid_h - v_sep) / 2.0)
	var card_w: float = clampf(max_card_w, 56.0, 196.0)
	var card_h: float = clampf(minf(max_card_h, floorf(card_w * 1.35)), 96.0, 236.0)
	card_w = minf(card_w, maxf(56.0, floorf(card_h * 1.24)))

	_grid.add_theme_constant_override("h_separation", int(h_sep))
	_grid.add_theme_constant_override("v_separation", int(v_sep))
	for card: SummonResultCard in _cards:
		card.custom_minimum_size = Vector2(card_w, card_h)
	position = Vector2.ZERO
	size = vp


func _apply_safe_margins(m: Vector4i) -> void:
	if not is_instance_valid(_safe_pad):
		return
	var px: int = 8 if _compact else 36
	var py: int = 8 if _compact else 20
	_safe_pad.add_theme_constant_override("margin_left", m.x + px)
	_safe_pad.add_theme_constant_override("margin_right", m.z + px)
	_safe_pad.add_theme_constant_override("margin_top", m.y + py)
	_safe_pad.add_theme_constant_override("margin_bottom", m.w + py)
	if visible:
		_sync_layout()


func _apply_compact() -> void:
	if not is_node_ready():
		return
	var bh: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_skip_btn.custom_minimum_size = Vector2(148.0, bh)
	_done_btn.custom_minimum_size = Vector2(156.0, 64.0 if _compact else 74.0)
	_again_btn.set_compact(_compact)
	_main_vbox.add_theme_constant_override("separation", 8 if _compact else 14)
	for card: SummonResultCard in _cards:
		card.set_compact(_compact)
	_apply_safe_margins(UiWindow.safe_margins)


func _sync_theme() -> void:
	var th: Theme = UiWindow.get_theme_for_mode(GameData.night_mode)
	if th != null:
		theme = th


func _on_night_changed(_is_night: bool) -> void:
	_sync_theme()


func _on_currency_changed(_id: String, _val: int) -> void:
	if visible:
		_refresh_actions()


func _on_card_chosen(pet: Dictionary) -> void:
	if is_revealing():
		reveal_all()
		return
	card_pressed.emit(pet)


func _on_again_pressed() -> void:
	summon_again_requested.emit(_kind, 10)
