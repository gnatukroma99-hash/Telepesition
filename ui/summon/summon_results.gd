class_name SummonResults
extends PanelContainer
## ×10 summon results overlay (R05, 2 rows of 5 cards):
## opens with ten face-down cards glowing in their rarity colour; tap a card to flip it,
## «Открыть все» flips the rest with a short stagger, then «Ещё ×10» (when affordable) + «Готово».
## Tapping a flipped card opens the ×1 view (no capsule). Fits 853 (safe 96), 1600x720, 1280x820.

signal card_pressed(pet: Dictionary)
signal summon_again_requested(kind: String, count: int)
signal closed

const CARD_COUNT: int = 10
const BULK_STAGGER_SEC: float = 0.045
const CARD_SCRIPT: GDScript = preload("res://ui/summon/summon_result_card.gd")
const BTN_SCRIPT: GDScript = preload("res://ui/summon/summon_button.gd")

var _kind: String = "normal"
var _pets: Array[Dictionary] = []
var _cards: Array[SummonResultCard] = []
var _bulk_queue: Array[int] = []
var _bulk_t: float = 0.0
var _glow_t: float = 0.0
var _compact: bool = false
var _app_paused: bool = false

var _again_btn: SummonActionButton

@onready var _safe_pad: MarginContainer = $SafePad
@onready var _main_vbox: VBoxContainer = $SafePad/MainVBox
@onready var _title_lbl: Label = $SafePad/MainVBox/HeaderRow/TitleLabel
@onready var _banner_lbl: Label = $SafePad/MainVBox/HeaderRow/BannerLabel
@onready var _grid: GridContainer = $SafePad/MainVBox/GridCenter/CardsGrid
@onready var _actions_row: HBoxContainer = $SafePad/MainVBox/ActionsRow
@onready var _open_all_btn: Button = $SafePad/MainVBox/ActionsRow/OpenAllBtn
@onready var _done_btn: Button = $SafePad/MainVBox/ActionsRow/DoneBtn


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)
	_build_cards()
	_build_again_button()

	_open_all_btn.pressed.connect(_on_open_all_pressed)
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


func _process(delta: float) -> void:
	if not visible or _app_paused:
		set_process(false)
		return
	var dt: float = minf(delta, 0.05)
	_glow_t += dt

	if not _bulk_queue.is_empty():
		_bulk_t += dt
		while _bulk_t >= BULK_STAGGER_SEC and not _bulk_queue.is_empty():
			_bulk_t -= BULK_STAGGER_SEC
			var idx: int = _bulk_queue.pop_front()
			_cards[idx].flip_open(false)

	var any_anim: bool = not _bulk_queue.is_empty()
	var any_glow: bool = false
	for i in range(_pets.size()):
		var card: SummonResultCard = _cards[i]
		if card.step_flip(dt):
			any_anim = true
		if not card.is_face_up() or card.is_high_rarity():
			any_glow = true
			card.set_glow_phase(_glow_t)

	if _open_all_btn.visible and not is_revealing():
		_refresh_actions()
	if not any_anim and not any_glow:
		set_process(false)


func show_results(pets: Array[Dictionary], kind: String, instant: bool = false) -> void:
	_kind = kind if SummonRules.is_kind(kind) else "normal"
	_pets = pets.duplicate()
	_bulk_queue.clear()
	_bulk_t = 0.0
	_glow_t = 0.0
	_app_paused = false
	_sync_theme()

	_title_lbl.text = "Призыв ×%d" % _pets.size()
	_banner_lbl.text = str(SummonRules.KIND_NAMES.get(_kind, "Обычный призыв"))

	var best_rar: int = 1
	for i in range(CARD_COUNT):
		var card: SummonResultCard = _cards[i]
		if i < _pets.size():
			var p: Dictionary = _pets[i]
			var uid: int = int(p.get("uid", -1))
			var is_new: bool = bool(GameData.discovery_of(uid).get("combo", false))
			card.bind_pet(p, is_new, instant)
			best_rar = maxi(best_rar, AfkRules.rarity_of(p))
			card.visible = true
		else:
			card.visible = false

	visible = true
	_refresh_actions()
	_apply_safe_margins(UiWindow.safe_margins)
	_sync_layout()
	set_process(true)
	if instant:
		Sfx.play("reveal_%d" % best_rar)
	else:
		Sfx.play("card_flip")


func flip_all(instant: bool = false) -> void:
	if not visible:
		return
	if instant:
		reveal_all()
		return
	if not _bulk_queue.is_empty():
		reveal_all()
		return
	_bulk_queue.clear()
	for i in range(_pets.size()):
		if not _cards[i].is_face_up() and not _cards[i].is_flipping():
			_bulk_queue.append(i)
	if _bulk_queue.is_empty():
		reveal_all()
		return
	var first_i: int = _bulk_queue.pop_front()
	_cards[first_i].flip_open(false)
	_bulk_t = 0.0
	set_process(true)


func reveal_all() -> void:
	if not visible:
		return
	_bulk_queue.clear()
	for i in range(_pets.size()):
		_cards[i].flip_open(true)
	_refresh_actions()


func set_shot_state(mode: String) -> void:
	if not visible:
		return
	_bulk_queue.clear()
	for i in range(_pets.size()):
		if mode == "backs":
			_cards[i].set_face_down()
		elif mode == "half":
			if i in [0, 2, 3, 6, 8]:
				_cards[i].flip_open(true)
			else:
				_cards[i].set_face_down()
		else:
			_cards[i].flip_open(true)
	_refresh_actions()


func close() -> void:
	if not visible:
		return
	_bulk_queue.clear()
	set_process(false)
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func is_revealing() -> bool:
	if not visible:
		return false
	for i in range(_pets.size()):
		if not _cards[i].is_face_up():
			return true
	return false


func is_bulk_flipping() -> bool:
	return visible and not _bulk_queue.is_empty()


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
	if visible:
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
		card.card_flipped.connect(_on_card_flipped)
		_grid.add_child(card)
		_cards.append(card)


func _build_again_button() -> void:
	_again_btn = BTN_SCRIPT.new() as SummonActionButton
	_again_btn.name = "SummonAgain10Btn"
	_again_btn.pressed.connect(_on_again_pressed)
	_actions_row.add_child(_again_btn)
	_actions_row.move_child(_again_btn, 1)


func _refresh_actions() -> void:
	if not is_node_ready():
		return
	var unflipped: bool = is_revealing()
	_open_all_btn.visible = unflipped
	var can_again: bool = (not unflipped) and GameData.can_summon(_kind, 10)
	_again_btn.visible = can_again
	if can_again:
		_again_btn.setup("Ещё ×10", GameData.summon_cost(_kind, 10), _kind == "star")
	_done_btn.visible = not unflipped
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
	var bh: float = 68.0 if _compact else 78.0
	_open_all_btn.custom_minimum_size = Vector2(188.0, bh)
	_done_btn.custom_minimum_size = Vector2(156.0, bh)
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


func _on_open_all_pressed() -> void:
	flip_all(false)


func _on_card_flipped(_card: SummonResultCard) -> void:
	_refresh_actions()
	set_process(true)


func _on_card_chosen(pet: Dictionary) -> void:
	card_pressed.emit(pet)


func _on_again_pressed() -> void:
	summon_again_requested.emit(_kind, 10)
