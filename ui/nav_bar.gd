class_name NavBar
extends PanelContainer
## Bottom AFK navigation bar (R01/R06): 5 round gold medallions on a dark purple strip with
## gold trim and corner ornaments, active glow + scale, leader portrait, and valley_badges dots.

signal tab_selected(tab: String)

const TABS: Array[Dictionary] = [
	{"id": "valley", "icon": "nav_valley", "full": "Долина", "short": "Долина"},
	{"id": "home", "icon": "medal_helmet", "full": "Питомцы", "short": "Питомцы"},
	{"id": "campaign", "icon": "medal_shield", "full": "Поход", "short": "Поход"},
	{"id": "summon", "icon": "icon_crystal", "full": "Призыв", "short": "Призыв"},
	{"id": "goals", "icon": "tab_goals", "full": "Задания", "short": "Задания"},
]
const ACTIVE_MEDAL_SCALE: float = 1.18
const MEDAL_PX_NORMAL: float = 56.0
const MEDAL_PX_COMPACT: float = 48.0
const BTN_MIN_NORMAL: Vector2 = Vector2(116.0, 84.0)
const BTN_MIN_COMPACT: Vector2 = Vector2(96.0, 74.0)
const PORTRAIT_BAKE_PX: int = 128

var goals_badge: GoalBadge
var _buttons: Dictionary = {}
var _stacks: Dictionary = {}
var _medals: Dictionary = {}
var _medal_frames: Dictionary = {}
var _icons: Dictionary = {}
var _glows: Dictionary = {}
var _labels: Dictionary = {}
var _plates: Dictionary = {}
var _dots: Dictionary = {}
var _tweens: Dictionary = {}
var _active_tab: String = "valley"
var _compact: bool = false
var _home_portrait_key: String = ""
var _home_clip: Panel
var _home_portrait: TextureRect
var _badges_dirty: bool = false

@onready var _row: HBoxContainer = $Row


func _ready() -> void:
	_build_buttons()
	set_active_tab(_active_tab, false)
	_apply_compact()
	goals_badge = GoalBadge.new()
	goals_badge.name = "ClaimableBadge"
	var goals_btn: Button = get_button("goals")
	goals_btn.add_child(goals_badge)
	goals_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	goals_badge.offset_left = 4.0
	goals_badge.offset_top = 0.0
	goals_badge.offset_right = 36.0
	goals_badge.offset_bottom = 26.0
	_connect_signals()
	_update_goals_badge()
	refresh_badges()
	_refresh_leader_portrait()
	resized.connect(queue_redraw)
	_row.resized.connect(queue_redraw)


func _exit_tree() -> void:
	_kill_all_tweens()
	_disconnect_signals()


func _draw() -> void:
	if size.x <= 4.0 or size.y <= 4.0:
		return
	var strip_top: float = 16.0 if not _compact else 13.0
	var strip_h: float = maxf(24.0, size.y - strip_top)
	var span_w: float = minf(size.x, _row_content_width() + (64.0 if not _compact else 28.0))
	var x0: float = maxf(0.0, (size.x - span_w) * 0.5)
	var x1: float = minf(size.x, x0 + span_w)
	var r := Rect2(x0, strip_top, x1 - x0, strip_h)

	# Soft drop shadow above the ornamental strip
	draw_rect(
		Rect2(r.position.x - 4.0, r.position.y - 4.0, r.size.x + 8.0, 7.0),
		Color(0.05, 0.02, 0.10, 0.42),
	)
	# Deep royal purple-brown vertical gradient fill
	var pts := PackedVector2Array([
		Vector2(r.position.x + 12.0, r.position.y),
		Vector2(r.end.x - 12.0, r.position.y),
		Vector2(r.end.x, r.position.y + 12.0),
		Vector2(r.end.x, r.end.y),
		Vector2(r.position.x, r.end.y),
		Vector2(r.position.x, r.position.y + 12.0),
	])
	var top_c := Color("#2f1a47")
	var bot_c := Color("#1a0d2b")
	var cols := PackedColorArray([top_c, top_c, top_c, bot_c, bot_c, top_c])
	draw_polygon(pts, cols)

	# Ornate gold rim along the top & angled shoulders
	var rim_pts := PackedVector2Array([
		Vector2(r.position.x, r.end.y),
		Vector2(r.position.x, r.position.y + 12.0),
		Vector2(r.position.x + 12.0, r.position.y),
		Vector2(r.end.x - 12.0, r.position.y),
		Vector2(r.end.x, r.position.y + 12.0),
		Vector2(r.end.x, r.end.y),
	])
	draw_polyline(rim_pts, Color("#231338"), 5.0, true)
	draw_polyline(rim_pts, Color("#e4b756"), 2.8, true)
	draw_line(
		Vector2(r.position.x + 14.0, r.position.y + 2.0),
		Vector2(r.end.x - 14.0, r.position.y + 2.0),
		Color(1.0, 0.94, 0.72, 0.42),
		1.2,
		true,
	)

	# Painted R16 gold corner flourishes flanking the strip
	var c_sz: float = 28.0 if not _compact else 22.0
	var c_bl: Texture2D = UiKit.tex("corner_bl")
	var c_br: Texture2D = UiKit.tex("corner_br")
	if c_bl != null:
		draw_texture_rect(
			c_bl, Rect2(r.position.x + 3.0, r.end.y - c_sz - 2.0, c_sz, c_sz), false
		)
	if c_br != null:
		draw_texture_rect(
			c_br, Rect2(r.end.x - c_sz - 3.0, r.end.y - c_sz - 2.0, c_sz, c_sz), false
		)


func set_active_tab(tab: String, animate: bool = true) -> void:
	_active_tab = tab
	for cfg: Dictionary in TABS:
		var tab_id: String = str(cfg["id"])
		if not _buttons.has(tab_id):
			continue
		var btn: Button = _buttons[tab_id] as Button
		var medal: Control = _medals[tab_id] as Control
		var glow: TextureRect = _glows[tab_id] as TextureRect
		var lbl: Label = _labels[tab_id] as Label
		var is_active: bool = tab_id == tab
		btn.set_pressed_no_signal(is_active)
		lbl.theme_type_variation = &"DarkPlateGoldLabel" if is_active else &"DarkPlateLabel"
		var target_scale: Vector2 = (
			Vector2.ONE * ACTIVE_MEDAL_SCALE if is_active else Vector2.ONE
		)
		_animate_tab_state(tab_id, medal, glow, target_scale, is_active, animate)


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()
	queue_redraw()


func get_button(tab: String) -> Button:
	if _buttons.has(tab):
		return _buttons[tab] as Button
	return null


func has_red_dot(tab: String) -> bool:
	var dot: TextureRect = _dots.get(tab) as TextureRect
	return is_instance_valid(dot) and dot.visible


func refresh_badges() -> void:
	_badges_dirty = false
	var b: Dictionary = GameData.valley_badges()
	_set_dot("valley", false)
	_set_dot("home", bool(b.get("home", false)))
	_set_dot("campaign", bool(b.get("campaign", false)) or bool(b.get("chest", false)))
	_set_dot("summon", bool(b.get("summon", false)))
	_set_dot("goals", bool(b.get("goals", false)))


func press_neighbor(direction: int) -> void:
	for i in range(TABS.size()):
		if str(TABS[i]["id"]) == _active_tab:
			var next: int = wrapi(i + direction, 0, TABS.size())
			var button: Button = get_button(str(TABS[next]["id"]))
			if is_instance_valid(button) and not button.disabled:
				button.pressed.emit()
			return


func _build_buttons() -> void:
	var glow_tex: Texture2D = ThemeKitBoxes.warm_glow_tex(96)
	var dot_tex: Texture2D = UiKit.tex("dot_red")
	for cfg: Dictionary in TABS:
		var tab_id: String = str(cfg["id"])
		var btn := Button.new()
		btn.name = "Nav_" + tab_id
		btn.theme_type_variation = &"NavButton"
		btn.toggle_mode = true
		btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.custom_minimum_size = BTN_MIN_NORMAL
		btn.tooltip_text = str(cfg["full"])
		btn.pressed.connect(func() -> void: _on_tab_pressed(tab_id))
		CoachTarget.tag(btn, CoachTarget.tab_id(tab_id))

		var stack := VBoxContainer.new()
		stack.set_anchors_preset(Control.PRESET_FULL_RECT)
		stack.grow_horizontal = Control.GROW_DIRECTION_END
		stack.grow_vertical = Control.GROW_DIRECTION_END
		stack.alignment = BoxContainer.ALIGNMENT_END
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_theme_constant_override("separation", -4)
		btn.add_child(stack)
		stack.minimum_size_changed.connect(_sync_tab_btn_size.bind(tab_id))

		var medal_slot := CenterContainer.new()
		medal_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		medal_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		medal_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(medal_slot)

		var medal := Control.new()
		medal.name = "Medal"
		medal.custom_minimum_size = Vector2(MEDAL_PX_NORMAL, MEDAL_PX_NORMAL)
		medal.pivot_offset = Vector2(MEDAL_PX_NORMAL * 0.5, MEDAL_PX_NORMAL * 0.5)
		medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		medal_slot.add_child(medal)

		var glow := TextureRect.new()
		glow.name = "ActiveGlow"
		glow.texture = glow_tex
		glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glow.set_anchors_preset(Control.PRESET_FULL_RECT)
		glow.offset_left = -12.0
		glow.offset_top = -6.0
		glow.offset_right = 12.0
		glow.offset_bottom = 6.0
		glow.visible = false
		glow.modulate.a = 0.0
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		medal.add_child(glow)

		var frame := TextureRect.new()
		frame.name = "Frame"
		frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		medal.add_child(frame)

		var icon_rect: TextureRect = _populate_medal(tab_id, medal, frame)

		var dot := TextureRect.new()
		dot.name = "RedDot"
		dot.texture = dot_tex
		dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		dot.offset_left = -18.0
		dot.offset_top = -2.0
		dot.offset_right = 2.0
		dot.offset_bottom = 18.0
		dot.visible = false
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		medal.add_child(dot)

		var plate := PanelContainer.new()
		plate.name = "LabelPlate"
		plate.theme_type_variation = &"DarkPlatePanel"
		plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(plate)

		var lbl := Label.new()
		lbl.name = "Title"
		lbl.text = str(cfg["full"])
		lbl.theme_type_variation = &"DarkPlateLabel"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(lbl)

		_row.add_child(btn)
		_buttons[tab_id] = btn
		_stacks[tab_id] = stack
		_medals[tab_id] = medal
		_medal_frames[tab_id] = frame
		_icons[tab_id] = icon_rect
		_glows[tab_id] = glow
		_labels[tab_id] = lbl
		_plates[tab_id] = plate
		_dots[tab_id] = dot


func _populate_medal(tab_id: String, medal: Control, frame: TextureRect) -> TextureRect:
	var icon_rect := TextureRect.new()
	icon_rect.name = "Icon"
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match tab_id:
		"valley":
			frame.texture = UiKit.tex("medal_empty")
			icon_rect.texture = UiKit.tex("nav_valley")
			_anchor_inset(icon_rect, 0.16)
			medal.add_child(icon_rect)
		"home":
			frame.texture = UiKit.tex("medal_helmet")
			_home_clip = Panel.new()
			_home_clip.name = "PortraitClip"
			_home_clip.theme_type_variation = &"CircleMaskPanel"
			_home_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
			_home_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_anchor_inset(_home_clip, 0.16)
			_home_clip.visible = false
			medal.add_child(_home_clip)
			_home_portrait = icon_rect
			_home_portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
			_home_clip.add_child(_home_portrait)
		"campaign":
			frame.texture = UiKit.tex("medal_shield")
			icon_rect.texture = UiKit.tex("medal_shield")
			icon_rect.visible = false
			medal.add_child(icon_rect)
		"summon":
			frame.texture = UiKit.tex("medal_empty")
			icon_rect.texture = UiKit.tex("icon_crystal")
			_anchor_inset(icon_rect, 0.21)
			medal.add_child(icon_rect)
		"goals":
			frame.texture = UiKit.tex("medal_empty")
			icon_rect.texture = UiIcons.get_icon("tab_goals")
			_anchor_inset(icon_rect, 0.21)
			medal.add_child(icon_rect)
	return icon_rect


func _anchor_inset(ctrl: Control, inset: float) -> void:
	ctrl.anchor_left = inset
	ctrl.anchor_top = inset
	ctrl.anchor_right = 1.0 - inset
	ctrl.anchor_bottom = 1.0 - inset
	ctrl.offset_left = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_bottom = 0.0


func _on_tab_pressed(tab_id: String) -> void:
	set_active_tab(_active_tab, false)
	tab_selected.emit(tab_id)


func _animate_tab_state(
	tab_id: String,
	medal: Control,
	glow: TextureRect,
	target_scale: Vector2,
	is_active: bool,
	animate: bool,
) -> void:
	if _tweens.has(tab_id):
		var old_tw: Variant = _tweens[tab_id]
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
		_tweens.erase(tab_id)
	var m_px: float = MEDAL_PX_COMPACT if _compact else MEDAL_PX_NORMAL
	medal.pivot_offset = Vector2(m_px * 0.5, m_px * 0.5)
	var target_glow: float = 1.0 if is_active else 0.0
	if not animate or not medal.is_inside_tree():
		medal.scale = target_scale
		glow.modulate.a = target_glow
		glow.visible = is_active
		return
	if is_active:
		glow.visible = true
	var tw: Tween = medal.create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK if is_active else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(medal, "scale", target_scale, UiTokens.T_HOVER + 0.04)
	tw.tween_property(glow, "modulate:a", target_glow, UiTokens.T_HOVER + 0.04)
	if not is_active:
		tw.chain().tween_callback(func() -> void: glow.visible = false)
	_tweens[tab_id] = tw


func _sync_tab_btn_size(tab_id: String) -> void:
	var btn: Button = _buttons.get(tab_id) as Button
	var stack: VBoxContainer = _stacks.get(tab_id) as VBoxContainer
	if not is_instance_valid(btn) or not is_instance_valid(stack):
		return
	var base: Vector2 = BTN_MIN_COMPACT if _compact else BTN_MIN_NORMAL
	var s_min: Vector2 = stack.get_combined_minimum_size()
	btn.custom_minimum_size = Vector2(maxf(base.x, s_min.x), maxf(base.y, s_min.y))


func _apply_compact() -> void:
	var m_px: float = MEDAL_PX_COMPACT if _compact else MEDAL_PX_NORMAL
	_row.add_theme_constant_override("separation", 6 if _compact else 12)
	for cfg: Dictionary in TABS:
		var tab_id: String = str(cfg["id"])
		if not _labels.has(tab_id):
			continue
		var lbl: Label = _labels[tab_id] as Label
		lbl.text = str(cfg["short"]) if _compact else str(cfg["full"])
		var medal: Control = _medals[tab_id] as Control
		medal.custom_minimum_size = Vector2(m_px, m_px)
		medal.pivot_offset = Vector2(m_px * 0.5, m_px * 0.5)
		_sync_tab_btn_size(tab_id)


func _row_content_width() -> float:
	var btn_w: float = (BTN_MIN_COMPACT.x if _compact else BTN_MIN_NORMAL.x)
	var sep: float = 6.0 if _compact else 12.0
	return float(TABS.size()) * btn_w + float(TABS.size() - 1) * sep


func _set_dot(tab_id: String, on: bool) -> void:
	var dot: TextureRect = _dots.get(tab_id) as TextureRect
	if is_instance_valid(dot):
		dot.visible = on


func _update_goals_badge() -> void:
	if is_instance_valid(goals_badge):
		goals_badge.set_count(GameData.claimable_count())
	_queue_badges()


func _queue_badges() -> void:
	if _badges_dirty:
		return
	_badges_dirty = true
	refresh_badges.call_deferred()


func _refresh_leader_portrait() -> void:
	var frame: TextureRect = _medal_frames.get("home") as TextureRect
	if not is_instance_valid(frame) or not is_instance_valid(_home_clip):
		return
	var team: Array = GameData.team_units()
	var leader: Dictionary = {}
	if not team.is_empty():
		leader = team[0] as Dictionary
	elif not GameData.roster.is_empty():
		leader = GameData.roster[0] as Dictionary
	if leader.is_empty():
		_home_portrait_key = ""
		frame.texture = UiKit.tex("medal_helmet")
		_home_clip.visible = false
		return
	_home_portrait_key = Portraits.key_for(leader, PORTRAIT_BAKE_PX)
	var tex: Texture2D = Portraits.get_portrait(leader, PORTRAIT_BAKE_PX)
	if tex != null:
		frame.texture = UiKit.tex("medal_empty")
		_home_portrait.texture = tex
		_home_clip.visible = true
	else:
		frame.texture = UiKit.tex("medal_helmet")
		_home_clip.visible = false


func _on_portrait_ready(key: String) -> void:
	if key == _home_portrait_key and not key.is_empty():
		_refresh_leader_portrait()


func _on_team_or_roster_changed() -> void:
	_refresh_leader_portrait()
	_queue_badges()


func _on_currency_changed(_id: String, _val: int) -> void:
	_queue_badges()


func _on_unit_changed(_uid: int, _val: int) -> void:
	_queue_badges()


func _on_night_changed(_is_night: bool) -> void:
	queue_redraw()


func _connect_signals() -> void:
	if not GameData.goals_changed.is_connected(_update_goals_badge):
		GameData.goals_changed.connect(_update_goals_badge)
	if not GameData.chest_changed.is_connected(_queue_badges):
		GameData.chest_changed.connect(_queue_badges)
	if not GameData.campaign_changed.is_connected(_queue_badges):
		GameData.campaign_changed.connect(_queue_badges)
	if not GameData.roster_changed.is_connected(_on_team_or_roster_changed):
		GameData.roster_changed.connect(_on_team_or_roster_changed)
	if not GameData.team_changed.is_connected(_on_team_or_roster_changed):
		GameData.team_changed.connect(_on_team_or_roster_changed)
	if not GameData.progress_reset.is_connected(_on_team_or_roster_changed):
		GameData.progress_reset.connect(_on_team_or_roster_changed)
	if not GameData.currency_changed.is_connected(_on_currency_changed):
		GameData.currency_changed.connect(_on_currency_changed)
	if not GameData.creature_leveled_up.is_connected(_on_unit_changed):
		GameData.creature_leveled_up.connect(_on_unit_changed)
	if not GameData.creature_ascended.is_connected(_on_unit_changed):
		GameData.creature_ascended.connect(_on_unit_changed)
	if not GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.connect(_on_night_changed)
	if not Portraits.portrait_ready.is_connected(_on_portrait_ready):
		Portraits.portrait_ready.connect(_on_portrait_ready)


func _disconnect_signals() -> void:
	if GameData.goals_changed.is_connected(_update_goals_badge):
		GameData.goals_changed.disconnect(_update_goals_badge)
	if GameData.chest_changed.is_connected(_queue_badges):
		GameData.chest_changed.disconnect(_queue_badges)
	if GameData.campaign_changed.is_connected(_queue_badges):
		GameData.campaign_changed.disconnect(_queue_badges)
	if GameData.roster_changed.is_connected(_on_team_or_roster_changed):
		GameData.roster_changed.disconnect(_on_team_or_roster_changed)
	if GameData.team_changed.is_connected(_on_team_or_roster_changed):
		GameData.team_changed.disconnect(_on_team_or_roster_changed)
	if GameData.progress_reset.is_connected(_on_team_or_roster_changed):
		GameData.progress_reset.disconnect(_on_team_or_roster_changed)
	if GameData.currency_changed.is_connected(_on_currency_changed):
		GameData.currency_changed.disconnect(_on_currency_changed)
	if GameData.creature_leveled_up.is_connected(_on_unit_changed):
		GameData.creature_leveled_up.disconnect(_on_unit_changed)
	if GameData.creature_ascended.is_connected(_on_unit_changed):
		GameData.creature_ascended.disconnect(_on_unit_changed)
	if GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.disconnect(_on_night_changed)
	if Portraits.portrait_ready.is_connected(_on_portrait_ready):
		Portraits.portrait_ready.disconnect(_on_portrait_ready)


func _kill_all_tweens() -> void:
	for tab_id: String in _tweens:
		var tw: Variant = _tweens[tab_id]
		if tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()
	_tweens.clear()
