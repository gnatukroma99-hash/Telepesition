class_name BattleTeamStrip
extends HBoxContainer
## R10-style bottom battle team strip: 3 round gold-framed portraits (UiKit medal_empty) of our
## team with live green HP and yellow energy bars underneath. Pooled (zero per-frame allocations).

const MAX_SLOTS: int = 3

var _compact: bool = false
var _slots: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 8)
	_build_slots()
	_apply_compact()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	if is_node_ready():
		_apply_compact()


func update_team(team: Array, active_idx: int, active_hp: int, active_energy: int) -> void:
	if not is_node_ready():
		return
	for i in range(_slots.size()):
		var slot: Dictionary = _slots[i]
		var root: VBoxContainer = slot["root"]
		if i >= team.size():
			root.visible = false
			continue
		root.visible = true
		var f: Dictionary = team[i]
		var p: Dictionary = f.get("p", {})
		var max_hp: int = maxi(1, int(f.get("max", 1)))
		var hp: int = clampi(active_hp if i == active_idx else int(f.get("hp", 0)), 0, max_hp)
		var has_ult: bool = not (f.get("ult", {}) as Dictionary).is_empty()
		var en_val: int = (
			active_energy if i == active_idx else int(f.get("energy", 0))
		) if has_ult else 0
		var en_ratio: float = (
			clampf(float(en_val) / float(BattleRules.ENERGY_MAX), 0.0, 1.0) if has_ult else 0.0
		)
		var hp_ratio: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
		var is_active: bool = i == active_idx and hp > 0
		var is_ko: bool = hp <= 0

		var uid_key: String = Portraits.key_for(p, 96)
		if str(slot["key"]) != uid_key:
			slot["key"] = uid_key
			Portraits.bind_portrait(slot["portrait"] as TextureRect, p, 96)

		var medal: TextureRect = slot["medal"]
		var glow: Control = slot["glow"]
		glow.visible = is_active
		if is_ko:
			root.modulate = Color(0.55, 0.52, 0.62, 0.72)
			medal.modulate = Color(0.70, 0.68, 0.76, 1.0)
		elif is_active:
			root.modulate = Color.WHITE
			medal.modulate = Color(1.08, 1.03, 0.92, 1.0)
		else:
			root.modulate = Color(0.92, 0.90, 0.96, 0.92)
			medal.modulate = Color.WHITE

		var bars: Control = slot["bars"]
		bars.set_meta(&"hp", hp_ratio)
		bars.set_meta(&"en", en_ratio)
		bars.set_meta(&"ult_ready", has_ult and en_val >= BattleRules.ENERGY_MAX)
		bars.queue_redraw()


func slot_count() -> int:
	var n: int = 0
	for slot: Dictionary in _slots:
		if (slot["root"] as Control).visible:
			n += 1
	return n


func _build_slots() -> void:
	for _i in range(MAX_SLOTS):
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 2)
		col.visible = false
		add_child(col)

		var ring := Control.new()
		ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(ring)

		var glow := Control.new()
		glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.draw.connect(_draw_active_glow.bind(glow))
		ring.add_child(glow)

		var medal := TextureRect.new()
		medal.texture = UiKit.tex("medal_empty")
		medal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		medal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		medal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.add_child(medal)

		var port := TextureRect.new()
		port.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		port.offset_left = 7.0
		port.offset_top = 7.0
		port.offset_right = -7.0
		port.offset_bottom = -7.0
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		port.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.add_child(port)

		var bars := Control.new()
		bars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.set_meta(&"hp", 1.0)
		bars.set_meta(&"en", 0.0)
		bars.set_meta(&"ult_ready", false)
		bars.draw.connect(_draw_bars.bind(bars))
		col.add_child(bars)

		_slots.append({
			"root": col, "ring": ring, "glow": glow, "medal": medal,
			"portrait": port, "bars": bars, "key": "",
		})


func _apply_compact() -> void:
	add_theme_constant_override("separation", 6 if _compact else 10)
	var r_px: float = 46.0 if _compact else 58.0
	var bw: float = 50.0 if _compact else 64.0
	var bh: float = 12.0 if _compact else 14.0
	var inset: float = 6.0 if _compact else 8.0
	for slot: Dictionary in _slots:
		(slot["ring"] as Control).custom_minimum_size = Vector2(r_px, r_px)
		var port: TextureRect = slot["portrait"]
		port.offset_left = inset
		port.offset_top = inset
		port.offset_right = -inset
		port.offset_bottom = -inset
		(slot["bars"] as Control).custom_minimum_size = Vector2(bw, bh)


func _draw_active_glow(ctrl: Control) -> void:
	var c: Vector2 = ctrl.size * 0.5
	var r: float = minf(ctrl.size.x, ctrl.size.y) * 0.5
	ctrl.draw_circle(c, r + 4.0, Color(1.0, 0.85, 0.30, 0.34))
	ctrl.draw_arc(c, r + 1.5, 0.0, TAU, 32, Color("#ffe380"), 2.4, true)


func _draw_bars(ctrl: Control) -> void:
	var w: float = ctrl.size.x
	var h: float = ctrl.size.y
	if w < 10.0 or h < 8.0:
		return
	var hp: float = float(ctrl.get_meta(&"hp", 1.0))
	var en: float = float(ctrl.get_meta(&"en", 0.0))
	var ready: bool = bool(ctrl.get_meta(&"ult_ready", false))
	var bar_h: float = floorf((h - 2.0) * 0.5)

	# Green HP bar (top)
	var r_hp := Rect2(0.0, 0.0, w, bar_h)
	ctrl.draw_rect(r_hp, Color("#1f1330"), true)
	if hp > 0.005:
		var hp_col: Color = (
			Color("#34d399") if hp > 0.5 else (Color("#f59e0b") if hp > 0.25 else Color("#fb5672"))
		)
		ctrl.draw_rect(Rect2(1.0, 1.0, maxf(2.0, (w - 2.0) * hp), bar_h - 2.0), hp_col, true)
	ctrl.draw_rect(r_hp, Color("#d49a38"), false, 1.2)

	# Yellow energy bar (bottom)
	var r_en := Rect2(0.0, bar_h + 2.0, w, bar_h)
	ctrl.draw_rect(r_en, Color("#1f1330"), true)
	if en > 0.005:
		var en_col: Color = Color("#fff282") if ready else Color("#facc15")
		ctrl.draw_rect(Rect2(1.0, r_en.position.y + 1.0, maxf(2.0, (w - 2.0) * en), bar_h - 2.0),
			en_col, true)
	ctrl.draw_rect(r_en, Color("#ffd23f") if ready else Color("#9e7a34"), false, 1.2)
