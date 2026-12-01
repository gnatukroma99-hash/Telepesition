class_name BattleLog
extends PanelContainer
## Pooled battle event feed: 3-4 lines on PC (2-3 compact), newest line last,
## 0.18 s slide + fade-in for the latest entry, progressive dimming for older entries,
## and semantic theme variations for crit/KO/super-effective/heal lines.

const POOL_SIZE: int = 4
const SLIDE_SEC: float = 0.18
const SLIDE_OFFSET_Y: float = 10.0
const AGE_ALPHAS: Array[float] = [1.0, 0.72, 0.50, 0.34]

var _max_lines: int = 3
var _entries: Array[Dictionary] = []
var _labels: Array[Label] = []
var _slide_tw: Tween = null
var _newest_idx: int = 0

@onready var _vbox: VBoxContainer = $Lines


func _ready() -> void:
	_build_pool()
	_sync_labels(false)


func _exit_tree() -> void:
	_kill_tween()


func set_max_lines(count: int) -> void:
	var clamped: int = clampi(count, 1, POOL_SIZE)
	if _max_lines == clamped:
		return
	_max_lines = clamped
	while _entries.size() > _max_lines:
		_entries.pop_front()
	if is_node_ready():
		_sync_labels(false)


func max_lines() -> int:
	return _max_lines


func line_count() -> int:
	return _entries.size()


func line_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for entry: Dictionary in _entries:
		out.append(str(entry["text"]))
	return out


func newest_label() -> Label:
	if _labels.is_empty():
		return null
	return _labels[clampi(_newest_idx, 0, _labels.size() - 1)]


func clear_log() -> void:
	_kill_tween()
	_entries.clear()
	_newest_idx = 0
	if is_node_ready():
		_sync_labels(false)


func push_line(text: String, kind: String = "normal", instant: bool = false) -> void:
	var clean: String = text.strip_edges()
	if clean.is_empty():
		return
	var resolved_kind: String = kind if not kind.is_empty() else classify_text(clean)
	_entries.append({"text": clean, "kind": resolved_kind})
	while _entries.size() > _max_lines:
		_entries.pop_front()
	if is_node_ready():
		_sync_labels(not instant)


static func classify_text(text: String) -> String:
	if text.find("КРИТ") != -1:
		return "crit"
	if text.find("СУПЕР") != -1:
		return "super"
	if text.find("Слабо") != -1:
		return "weak"
	if text.find("ПОБЕДА") != -1 or text.find("Ульта") != -1:
		return "ult"
	if (
		text.find("Поражение") != -1
		or text.find("выпускает") != -1
		or text.find("Твой выход") != -1
		or text.find("пал") != -1
	):
		return "ko"
	return "normal"


func _build_pool() -> void:
	if not _labels.is_empty():
		return
	for i in range(POOL_SIZE):
		var lbl := Label.new()
		lbl.name = "Line_%d" % i
		lbl.theme_type_variation = &"ChipLabel"
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.visible = false
		_vbox.add_child(lbl)
		_labels.append(lbl)


func _sync_labels(animate_newest: bool) -> void:
	_kill_tween()
	var n: int = _entries.size()
	_newest_idx = maxi(0, n - 1)
	for i in range(_labels.size()):
		var lbl: Label = _labels[i]
		if i < n:
			var entry: Dictionary = _entries[i]
			var age: int = (n - 1) - i
			lbl.text = str(entry["text"])
			lbl.tooltip_text = lbl.text
			lbl.theme_type_variation = _variation_for(str(entry["kind"]), age == 0)
			lbl.modulate = Color(1.0, 1.0, 1.0, AGE_ALPHAS[mini(age, AGE_ALPHAS.size() - 1)])
			lbl.visible = true
		else:
			lbl.text = ""
			lbl.tooltip_text = ""
			lbl.modulate = Color.WHITE
			lbl.visible = false
	_vbox.queue_sort()
	if animate_newest and n > 0 and is_inside_tree():
		var newest: Label = _labels[_newest_idx]
		newest.modulate.a = 0.0
		call_deferred("_animate_newest_line", newest)


func _animate_newest_line(lbl: Label) -> void:
	if not is_instance_valid(lbl) or not is_inside_tree() or not lbl.visible:
		return
	_kill_tween()
	var target_y: float = lbl.position.y
	lbl.position.y = target_y + SLIDE_OFFSET_Y
	lbl.modulate.a = 0.0
	_slide_tw = create_tween().set_parallel(true)
	_slide_tw.tween_property(
		lbl, "position:y", target_y, SLIDE_SEC
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide_tw.tween_property(
		lbl, "modulate:a", 1.0, SLIDE_SEC
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _variation_for(kind: String, is_newest: bool) -> StringName:
	match kind:
		"crit", "ult":
			return &"GoldLabel"
		"ko":
			return &"DangerLabel"
		"super", "heal":
			return &"SuccessLabel"
		"weak":
			return &"WarningLabel"
		_:
			return &"ChipLabel" if is_newest else &"DimLabel"


func _kill_tween() -> void:
	if _slide_tw != null and _slide_tw.is_valid():
		_slide_tw.kill()
	_slide_tw = null
