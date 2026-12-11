class_name SkillButton
extends Button
## Battle skill button: element colour & icon (heal icon for heals, lock icon when locked),
## skill name, power & BattleRules.hit_chance accuracy, effectiveness tag (x4/x2/x0.5/x0.25/x0)
## against the active enemy, PC hotkey badge 1-4, and rich hover / long-press tooltip.

const HEIGHT_NORMAL: float = 66.0
const HEIGHT_COMPACT: float = 76.0

var skill_index: int = 0
var is_locked: bool = false
var eff_text: String = ""

var _compact: bool = false

@onready var icon_rect: TextureRect = $Margin/VBox/TopRow/IconRect
@onready var name_lbl: Label = $Margin/VBox/TopRow/NameLabel
@onready var eff_tag: Label = $Margin/VBox/TopRow/EffTag
@onready var key_badge: Label = $Margin/VBox/TopRow/KeyBadge
@onready var meta_lbl: Label = $Margin/VBox/MetaRow/MetaLabel
@onready var _margin: MarginContainer = $Margin
@onready var _vbox: VBoxContainer = $Margin/VBox
@onready var _top_row: HBoxContainer = $Margin/VBox/TopRow
@onready var _meta_row: HBoxContainer = $Margin/VBox/MetaRow
@onready var _target_icon: TextureRect = $Margin/VBox/MetaRow/TargetIcon


func _ready() -> void:
	text = ""
	_apply_compact()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	if is_node_ready():
		_apply_compact()


func bind_skill(
	sk: Dictionary,
	idx: int,
	attacker: Dictionary,
	defender: Dictionary,
	flags: Dictionary
) -> void:
	if not is_node_ready():
		return
	skill_index = idx
	is_locked = bool(flags.get("locked", false))
	var is_busy: bool = bool(flags.get("busy", false))
	var auto_on: bool = bool(flags.get("auto", false))
	var is_queued: bool = bool(flags.get("queued", false))
	var el_i: int = int(sk.get("e", -1))
	var is_heal: bool = str(sk.get("k", "p")) == "s"
	var pw: int = int(sk.get("pw", 0))
	var acc_pct: int = int(round(BattleRules.hit_chance(attacker, sk) * 100.0))
	var eff: float = _calc_effectiveness(sk, defender) if not is_heal and pw > 0 else 1.0

	theme_type_variation = (
		StringName("SkillButton_" + UiTokens.element_id(el_i)) if el_i >= 0 else &""
	)
	# The plate and its text dim together (a see-through text on the painted plate lost its contrast).
	var dim: float = 1.0
	if auto_on:
		disabled = is_locked
		dim = 0.62 if is_locked else (1.0 if is_queued else 0.84)
	else:
		disabled = is_busy or is_locked
		dim = 0.7 if disabled else 1.0
	modulate = Color(dim, dim, dim, 1.0)

	var ic: Texture2D = UiIcons.element(el_i) if el_i >= 0 else UiIcons.get_icon("swords")
	if is_locked:
		ic = UiIcons.get_icon("lock")
	elif is_heal:
		ic = UiIcons.get_icon("heal")
	icon_rect.texture = ic
	icon_rect.visible = ic != null

	name_lbl.text = str(sk.get("n", ""))
	_apply_eff_tag(eff, is_heal or is_locked)
	_apply_meta(sk, is_heal, pw, acc_pct)

	var show_key: bool = not _compact and not Platform.is_phone() and not is_locked
	key_badge.text = str(idx + 1)
	key_badge.visible = show_key

	tooltip_text = _build_tooltip(sk, idx, acc_pct, eff, is_heal)


func _apply_compact() -> void:
	custom_minimum_size = Vector2(
		float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN),
		HEIGHT_COMPACT if _compact else HEIGHT_NORMAL
	)
	var mx: int = 16 if _compact else 20
	var my: int = 6 if _compact else 8
	_margin.add_theme_constant_override("margin_left", mx)
	_margin.add_theme_constant_override("margin_right", mx)
	_margin.add_theme_constant_override("margin_top", my)
	_margin.add_theme_constant_override("margin_bottom", my)
	_vbox.add_theme_constant_override("separation", 1 if _compact else 2)
	_top_row.add_theme_constant_override("separation", 4 if _compact else 6)
	var ic_px: float = 18.0 if _compact else 24.0
	icon_rect.custom_minimum_size = Vector2(ic_px, ic_px)
	# In compact mode move icon + eff_tag to the stats row so the full button width goes to the name
	var target_row: HBoxContainer = _meta_row if _compact else _top_row
	if icon_rect.get_parent() != target_row:
		icon_rect.reparent(target_row, false)
	target_row.move_child(icon_rect, 0)
	if eff_tag.get_parent() != target_row:
		eff_tag.reparent(target_row, false)
	if _compact:
		target_row.move_child(eff_tag, target_row.get_child_count() - 1)
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.clip_text = false
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		name_lbl.max_lines_visible = 2
		meta_lbl.clip_text = false
		meta_lbl.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	else:
		target_row.move_child(eff_tag, target_row.get_child_count() - 2)
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.max_lines_visible = 1
		meta_lbl.clip_text = true
		meta_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _apply_meta(sk: Dictionary, is_heal: bool, pw: int, acc_pct: int) -> void:
	if is_locked:
		_target_icon.visible = false
		meta_lbl.text = "Заблокировано"
		return
	if is_heal:
		_target_icon.visible = false
		var heal_pct: int = int(round(float(sk.get("heal", 0.35)) * 100.0))
		meta_lbl.text = "Лечение" if _compact else "Лечение · +%d%% HP" % heal_pct
		return
	var tgt_tex: Texture2D = UiIcons.get_icon("target")
	_target_icon.texture = tgt_tex
	_target_icon.visible = tgt_tex != null and not _compact
	if _compact:
		meta_lbl.text = "%d · %d%%" % [pw, acc_pct]
	else:
		meta_lbl.text = "Сила %d · Точн. %d%%" % [pw, acc_pct]


func _apply_eff_tag(eff: float, hide_tag: bool) -> void:
	if hide_tag:
		eff_text = ""
		eff_tag.text = ""
		eff_tag.visible = false
		return
	if eff <= 0.01:
		eff_text = "×0"
		eff_tag.theme_type_variation = &"TagBadLabel"
	elif eff >= 3.5:
		eff_text = "×4"
		eff_tag.theme_type_variation = &"TagGoodLabel"
	elif eff >= 1.5:
		eff_text = "×2"
		eff_tag.theme_type_variation = &"TagGoodLabel"
	elif eff <= 0.3:
		eff_text = "×0.25"
		eff_tag.theme_type_variation = &"TagBadLabel"
	elif eff <= 0.6:
		eff_text = "×0.5"
		eff_tag.theme_type_variation = &"TagBadLabel"
	else:
		eff_text = ""
		eff_tag.text = ""
		eff_tag.visible = false
		return
	eff_tag.text = eff_text
	eff_tag.visible = true


func _calc_effectiveness(sk: Dictionary, defender: Dictionary) -> float:
	if defender.is_empty():
		return 1.0
	var eff: float = BattleRules.type_eff(defender, sk)
	var sk_e: int = int(sk.get("e", -1))
	if BattleRules.has_passive(defender, "m_eclipse"):
		if sk_e >= 0 and eff < 1.0:
			return 0.0
		if sk_e < 0:
			return 2.0
	return eff


func _build_tooltip(
	sk: Dictionary, idx: int, acc_pct: int, eff: float, is_heal: bool
) -> String:
	var parts: PackedStringArray = PackedStringArray([str(sk.get("n", ""))])
	var el_i: int = int(sk.get("e", -1))
	if el_i >= 0 and el_i < GameData.ELEMENTS.size():
		parts.append("Стихия: " + str(GameData.ELEMENTS[el_i]["n"]))
	if is_heal:
		var heal_pct: int = int(round(float(sk.get("heal", 0.35)) * 100.0))
		parts.append("Восстанавливает %d%% HP" % heal_pct)
	else:
		parts.append("Сила: %d · Точность: %d%%" % [int(sk.get("pw", 0)), acc_pct])
		if eff <= 0.01:
			parts.append("Поглощается текущим соперником (×0)")
		elif eff >= 1.5:
			parts.append("Эффективно против текущего соперника (%s)" % eff_text)
		elif eff <= 0.6:
			parts.append("Слабо против текущего соперника (%s)" % eff_text)
	if int(sk.get("pri", 0)) > 0:
		parts.append("Ходит первым")
	var st_id: String = str(sk.get("st", ""))
	if not st_id.is_empty():
		var st_n: String = str(GameData.STATUS_NAMES.get(st_id, st_id))
		var ch_pct: int = int(round(float(sk.get("ch", 0.0)) * 100.0))
		parts.append("Шанс недуга «%s»: %d%%" % [st_n, ch_pct])
	if float(sk.get("drain", 0.0)) > 0.0:
		parts.append("Поглощает часть урона в HP")
	if is_locked:
		parts.append("Навык заблокирован на этот ход")
	elif not _compact and not Platform.is_phone():
		parts.append("Клавиша: %d" % (idx + 1))
	return "\n".join(parts)
