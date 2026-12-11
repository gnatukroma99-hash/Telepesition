class_name StatBars
extends VBoxContainer
## Five horizontal stat bars (icon, label, fixed-scale bar, value) for Супердом HeroPanel.
## Fixed per-stat scale is calibrated against GameData.calc_stats() at MAX_LVL = 60,
## supreme tier_m = 1.55, top founder bases (104/98/100/104/114), high genes (24),
## and typical variant/mutation multipliers (~1.12) so any two creatures are directly comparable.

const STAT_SCALES: Array[float] = [380.0, 340.0, 340.0, 360.0, 360.0]
const STAT_NAMES_NORMAL: Array[String] = ["Здоровье", "Сила", "Защита", "Магия", "Скорость"]
const STAT_NAMES_COMPACT: Array[String] = ["HP", "Сила", "Защ.", "Маг.", "Скор."]
const STAT_FULL: Array[String] = [
	"Здоровье (HP)",
	"Сила (физический урон)",
	"Защита (снижение урона)",
	"Магия (стихийный урон)",
	"Скорость (очерёдность хода)",
]

var _compact: bool = false
var _built: bool = false
var _tween: Tween
var _rows: Array[HBoxContainer] = []
var _name_lbls: Array[Label] = []
var _bars: Array[ProgressBar] = []
var _val_lbls: Array[Label] = []


func _ready() -> void:
	_ensure_built()
	_apply_compact_state()


func _exit_tree() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null


func bind(stats: Array, animate: bool = false) -> void:
	_ensure_built()
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null
	var do_anim: bool = animate and is_visible_in_tree()
	if do_anim:
		_tween = create_tween()
		_tween.set_parallel(true)
		_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in range(mini(5, stats.size())):
		var val: int = int(stats[i])
		var scale_max: float = STAT_SCALES[i]
		var target_v: float = clampf(float(val), 0.0, scale_max)
		_bars[i].max_value = scale_max
		if do_anim:
			_tween.tween_property(_bars[i], "value", target_v, 0.18)
		else:
			_bars[i].value = target_v
		_val_lbls[i].text = CurrencyRow.format_amount(val)
		_rows[i].tooltip_text = "%s: %s" % [STAT_FULL[i], CurrencyRow.format_amount(val)]


func set_compact(on: bool) -> void:
	_compact = on
	_ensure_built()
	_apply_compact_state()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_rows.clear()
	_name_lbls.clear()
	_bars.clear()
	_val_lbls.clear()
	for i in range(5):
		var row := HBoxContainer.new()
		row.name = "StatRow%d" % i
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(row)
		_rows.append(row)

		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.custom_minimum_size = Vector2(20.0, 20.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = UiIcons.stat(i)
		row.add_child(icon)

		var nm := Label.new()
		nm.name = "NameLabel"
		nm.theme_type_variation = &"DimLabel"
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(nm)
		_name_lbls.append(nm)

		var bar := ProgressBar.new()
		bar.name = "Bar"
		bar.theme_type_variation = &"StatBar"
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size = Vector2(80.0, 14.0)
		bar.min_value = 0.0
		bar.max_value = STAT_SCALES[i]
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
		_bars.append(bar)

		var val_lbl := Label.new()
		val_lbl.name = "ValueLabel"
		val_lbl.theme_type_variation = &"ChipLabel"
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val_lbl.custom_minimum_size = Vector2(44.0, 0.0)
		val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(val_lbl)
		_val_lbls.append(val_lbl)


func _apply_compact_state() -> void:
	add_theme_constant_override("separation", 4 if _compact else 6)
	var names: Array[String] = STAT_NAMES_COMPACT if _compact else STAT_NAMES_NORMAL
	var name_w: float = 52.0 if _compact else 86.0
	var bar_h: float = 12.0 if _compact else 14.0
	for i in range(mini(5, _name_lbls.size())):
		_name_lbls[i].text = names[i]
		_name_lbls[i].custom_minimum_size = Vector2(name_w, 0.0)
		_bars[i].custom_minimum_size = Vector2(72.0, bar_h)
