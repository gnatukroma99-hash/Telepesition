class_name AchievementToast
extends Control
## Nonmodal, frame-batched achievement plaque. Only the plaque itself accepts taps.

const DURATION: float = 2.8

var _pending: Array[String] = []
var _queue: Array[Dictionary] = []
var _current: Dictionary = {}
var _flush_pending: bool = false
var _paused: bool = false
var _compact: bool = false
var _safe: Vector4i = Vector4i.ZERO
var _top_edge: float = 72.0
var _reveal: float = 0.0
var _tween: Tween

@onready var _card: PanelContainer = $Plaque
@onready var _medal: Control = $Plaque/Row/Medal
@onready var _medal_frame: TextureRect = $Plaque/Row/Medal/MedalFrame
@onready var _icon: TextureRect = $Plaque/Row/Medal/Icon
@onready var _title: Label = $Plaque/Row/Text/Title
@onready var _name: Label = $Plaque/Row/Text/Name
@onready var _reward: CurrencyRow = $Plaque/Row/Text/Reward


func _ready() -> void:
	_medal_frame.texture = UiKit.tex("medal_empty")
	_card.hide()
	_reward.alignment = BoxContainer.ALIGNMENT_BEGIN
	_card.gui_input.connect(_on_tap)
	resized.connect(_fit)
	_card.resized.connect(_place)
	_card.minimum_size_changed.connect(_queue_fit)
	set_safe_margins(UiWindow.safe_margins)
	set_compact(UiWindow.compact)


func enqueue(id: String) -> void:
	if Achievements.by_id(id).is_empty() or id in _pending:
		return
	_pending.append(id)
	if not _flush_pending:
		_flush_pending = true
		_flush.call_deferred()


func dismiss() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_card.hide()
	_current = {}
	_next()


func clear() -> void:
	_pending.clear()
	_queue.clear()
	dismiss()


func set_paused(on: bool) -> void:
	_paused = on
	if _tween != null and _tween.is_valid():
		if on:
			_tween.pause()
		else:
			_tween.play()


func set_safe_margins(margins: Vector4i) -> void:
	_safe = margins
	_fit()


func set_top_edge(edge: float) -> void:
	_top_edge = edge
	_place()


func set_compact(on: bool) -> void:
	_compact = on
	_medal.custom_minimum_size = Vector2(48, 48) if on else Vector2(56, 56)
	_reward.set_icon_px(18.0 if on else 20.0)
	_reward.set_short(on or Platform.is_phone())
	_fit()


func _flush() -> void:
	_flush_pending = false
	if _pending.size() >= 3:
		var total: Dictionary = {}
		for id: String in _pending:
			var resolved: Dictionary = GameData.resolve_reward(Achievements.reward(id))
			for cur_id: String in resolved:
				total[cur_id] = int(total.get(cur_id, 0)) + int(resolved[cur_id])
		_queue.append({"count": _pending.size(), "reward": total, "icon": "trophy"})
	else:
		for id: String in _pending:
			var item: Dictionary = Achievements.by_id(id).duplicate()
			item["reward"] = GameData.resolve_reward(Achievements.reward(id))
			_queue.append(item)
	_pending.clear()
	if _current.is_empty():
		_next()


func _next() -> void:
	if _queue.is_empty():
		return
	_current = _queue.pop_front()
	var count: int = int(_current.get("count", 1))
	_title.text = "Новые достижения: %d" % count if count >= 3 else "Достижение!"
	_name.text = str(_current.get("n", ""))
	_name.visible = count < 3
	var rew: Dictionary = _current.get("reward", {}) as Dictionary
	_reward.set_reward(rew)
	_reward.visible = not _reward.is_empty()
	_icon.texture = UiIcons.get_icon(str(_current.get("icon", "trophy")))
	_card.show()
	_reveal = 0.0
	_fit()
	_queue_fit()
	_tween = create_tween()
	_tween.tween_method(_set_reveal, 0.0, 1.0, 0.24).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_interval(DURATION - 0.48)
	_tween.tween_method(_set_reveal, 1.0, 0.0, 0.24)
	_tween.tween_callback(dismiss)
	if _paused:
		_tween.pause()


func _set_reveal(value: float) -> void:
	_reveal = value
	_place()


func _fit() -> void:
	if not is_node_ready():
		return
	var available: float = size.x - float(_safe.x + _safe.z) - 24.0
	_card.custom_minimum_size.x = minf(480.0 if _compact else 520.0, maxf(200.0, available))
	_card.size = Vector2(_card.custom_minimum_size.x, _card.get_combined_minimum_size().y)
	_place()


func _queue_fit() -> void:
	_fit.call_deferred()


func _place() -> void:
	if not is_node_ready():
		return
	_card.position = Vector2(
		float(_safe.x) + (size.x - float(_safe.x + _safe.z) - _card.size.x) * 0.5,
		maxf(float(_safe.y), _top_edge) + 8.0 - (1.0 - _reveal) * 24.0
	)
	_card.modulate.a = _reveal


func _on_tap(event: InputEvent) -> void:
	if _paused:
		return
	var tapped: bool = event is InputEventScreenTouch and event.pressed
	if event is InputEventMouseButton:
		tapped = event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if tapped:
		accept_event()
		dismiss()
