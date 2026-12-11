class_name BattleArenaView
extends RefCounted
## UI construction, 2D/3D visual switching, responsive layout, and action bar refresh
## helpers for BattleArena (keeping BattleArena's public properties & methods intact).

const HP_PLATE_SCENE: PackedScene = preload("res://ui/battle/hp_plate.tscn")
const SKILL_BUTTON_SCENE: PackedScene = preload("res://ui/battle/skill_button.tscn")
const BATTLE_LOG_SCENE: PackedScene = preload("res://ui/battle/battle_log.tscn")
const TURN_INDICATOR_SCENE: PackedScene = preload("res://ui/battle/turn_indicator.tscn")
const BACKDROP_2D: NodePath = ^"ArenaBackdrop2D"
const STAGE_BADGE_NAME: NodePath = ^"BattleStageBadge"
const TEAM_STRIP_NAME: NodePath = ^"BattleTeamStrip"


static func build_ui(a: BattleArena) -> void:
	a.stage_host = Control.new()
	a.stage_host.name = "BattleStageHost"
	a.stage_host.custom_minimum_size = Vector2(0.0, BattleHudLayout.STAGE_HEIGHT_MIN)
	a.stage_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.stage_host.clip_contents = true
	a.stage_host.mouse_filter = Control.MOUSE_FILTER_PASS
	a.add_child(a.stage_host)

	a.stage = Control.new()
	a.stage.name = "BattleStage"
	a.stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	a.stage.resized.connect(a._on_stage_resized)
	a.stage.gui_input.connect(a._on_stage_gui_input)
	a.stage_host.add_child(a.stage)
	if is_instance_valid(a.fx):
		a.fx.set_shake_target(a.stage)

	a.en_plate = HP_PLATE_SCENE.instantiate() as HpPlate
	a.en_plate.name = "EnemyHpPlate"
	a.en_plate.configure(true)
	a.stage.add_child(a.en_plate)
	a.en_hp_lbl = a.en_plate.name_lbl
	a.en_bar = a.en_plate.hp_bar
	a.en_energy_bar = a.en_plate.energy_gauge.bar if a.en_plate.energy_gauge != null else null

	a.pl_plate = HP_PLATE_SCENE.instantiate() as HpPlate
	a.pl_plate.name = "PlayerHpPlate"
	a.pl_plate.configure(false)
	a.stage.add_child(a.pl_plate)
	a.pl_hp_lbl = a.pl_plate.name_lbl
	a.pl_bar = a.pl_plate.hp_bar

	a.turn_indicator = TURN_INDICATOR_SCENE.instantiate() as TurnIndicator
	a.turn_indicator.set_anchors_preset(Control.PRESET_CENTER_TOP)
	a.turn_indicator.grow_horizontal = Control.GROW_DIRECTION_BOTH
	a.turn_indicator.offset_top = 8.0
	a.stage.add_child(a.turn_indicator)

	var stage_badge := CampaignRibbon.new()
	stage_badge.name = &"BattleStageBadge"
	stage_badge.set_piece("plate_winged")
	stage_badge.set_compact(true)
	stage_badge.set_anchors_preset(Control.PRESET_CENTER_TOP)
	stage_badge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	stage_badge.offset_top = 4.0
	stage_badge.visible = false
	a.stage.add_child(stage_badge)

	var team_strip := BattleTeamStrip.new()
	team_strip.name = &"BattleTeamStrip"
	team_strip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	team_strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	team_strip.offset_left = 12.0
	team_strip.offset_bottom = -6.0
	team_strip.set_compact(a._compact)
	a.stage.add_child(team_strip)
	a.pl_plate.visibility_changed.connect(func() -> void:
		if is_instance_valid(team_strip):
			team_strip.visible = a.pl_plate.visible and not a.over
		if is_instance_valid(stage_badge):
			stage_badge.visible = (
				a.pl_plate.visible and not a.over and not a.is_practice and a.stage_index >= 0
			)
	)

	a.hud_controls = HBoxContainer.new()
	a.hud_controls.name = "BattleHudControls"
	a.hud_controls.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	a.hud_controls.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	a.hud_controls.offset_right = -10.0
	a.hud_controls.offset_top = 8.0
	a.hud_controls.add_theme_constant_override("separation", 6)
	a.stage.add_child(a.hud_controls)

	a.auto_btn = BattleHudBtn.new()
	a.auto_btn.name = "AutoBtn"
	a.auto_btn.configure(UiIcons.get_icon("auto"), "Авто", "green")
	a.auto_btn.pressed.connect(a.toggle_auto)
	a.auto_btn.set_compact(a._compact)
	a.hud_controls.add_child(a.auto_btn)

	a.speed_btn = BattleHudBtn.new()
	a.speed_btn.name = "SpeedBtn"
	a.speed_btn.configure(UiIcons.get_icon("speed"), "×1", "gold")
	a.speed_btn.pressed.connect(a.cycle_battle_speed)
	a.speed_btn.set_compact(a._compact)
	a.hud_controls.add_child(a.speed_btn)

	a._speed_hint_lbl = Label.new()
	a._speed_hint_lbl.name = "SpeedHintLabel"
	a._speed_hint_lbl.theme_type_variation = &"OutlinedLabel"
	a._speed_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a._speed_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	a._speed_hint_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	a._speed_hint_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	a._speed_hint_lbl.offset_right = -10.0
	a._speed_hint_lbl.offset_top = 66.0
	a._speed_hint_lbl.text = "×3 откроется после главы 2"
	a._speed_hint_lbl.visible = false
	a.stage.add_child(a._speed_hint_lbl)

	a._skip_lbl = Label.new()
	a._skip_lbl.theme_type_variation = &"OutlinedLabel"
	a._skip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a._skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	a._skip_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	a._skip_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	a._skip_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	a._skip_lbl.offset_right = -14.0
	a._skip_lbl.offset_bottom = -10.0
	a._skip_lbl.visible = false
	a.stage.add_child(a._skip_lbl)

	rebuild_visuals(a, true)

	a.battle_log = BATTLE_LOG_SCENE.instantiate() as BattleLog
	a.add_child(a.battle_log)
	a.battle_log.push_line("Выбери навык, чтобы начать ход.", "normal", true)

	var actions_row := HBoxContainer.new()
	actions_row.name = "ActionsRow"
	actions_row.add_theme_constant_override("separation", UiTokens.SP_1)
	a.add_child(actions_row)

	a.moves_box = GridContainer.new()
	a.moves_box.name = "MovesGrid"
	a.moves_box.columns = 4 if a._compact else 2
	a.moves_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.moves_box.add_theme_constant_override("h_separation", 6 if a._compact else UiTokens.SP_1)
	a.moves_box.add_theme_constant_override("v_separation", 6 if a._compact else UiTokens.SP_1)
	actions_row.add_child(a.moves_box)

	a._skill_buttons.clear()
	for i in range(BattleArena.MAX_SKILL_SLOTS):
		var btn: SkillButton = SKILL_BUTTON_SCENE.instantiate() as SkillButton
		btn.name = "SkillBtn_%d" % i
		btn.pressed.connect(a._on_player_skill.bind(i))
		a.moves_box.add_child(btn)
		btn.set_compact(a._compact)
		btn.visible = false
		a._skill_buttons.append(btn)

	a.ult_btn = UltButton.new()
	a.ult_btn.visible = false
	a.ult_btn.pressed.connect(a._on_player_skill.bind(BattleRules.ULT_ACTION))
	actions_row.add_child(a.ult_btn)
	a.ult_btn.set_compact(a._compact)


static func apply_compact(a: BattleArena) -> void:
	a.add_theme_constant_override("separation", 3 if a._compact else 6)
	if is_instance_valid(a.moves_box):
		a.moves_box.columns = 4 if a._compact else 2
		a.moves_box.add_theme_constant_override("h_separation", 6 if a._compact else UiTokens.SP_1)
		a.moves_box.add_theme_constant_override("v_separation", 6 if a._compact else UiTokens.SP_1)
	if is_instance_valid(a.ult_btn):
		a.ult_btn.set_compact(a._compact)
	if is_instance_valid(a.pl_plate):
		a.pl_plate.set_compact(a._compact)
	if is_instance_valid(a.en_plate):
		a.en_plate.set_compact(a._compact)
	if is_instance_valid(a.turn_indicator):
		a.turn_indicator.set_compact(a._compact)
	if is_instance_valid(a.auto_btn):
		a.auto_btn.set_compact(a._compact)
	if is_instance_valid(a.speed_btn):
		a.speed_btn.set_compact(a._compact)
	if is_instance_valid(a.hud_controls):
		a.hud_controls.offset_right = -8.0 if a._compact else -10.0
		a.hud_controls.offset_top = 6.0 if a._compact else 8.0
	if is_instance_valid(a._speed_hint_lbl):
		a._speed_hint_lbl.offset_top = 68.0 if a._compact else 76.0
	var team_strip: BattleTeamStrip = a.stage.get_node_or_null(TEAM_STRIP_NAME) as BattleTeamStrip
	if team_strip != null:
		team_strip.set_compact(a._compact)
	for btn: SkillButton in a._skill_buttons:
		btn.set_compact(a._compact)
	a._update_stage_height()
	refresh_hud_controls(a)
	a._refresh_moves()
	a.call_deferred("_layout_plates")


static func refresh_hud_controls(a: BattleArena) -> void:
	var auto_on: bool = a.is_auto_enabled()
	if is_instance_valid(a.auto_btn):
		a.auto_btn.set_active(auto_on)
		a.auto_btn.tooltip_text = (
			"Автобой включён (нажми навык, чтобы выбрать ход вручную)" if auto_on
			else "Включить автобой"
		)
	var spd: int = a.effective_battle_speed()
	if is_instance_valid(a.speed_btn):
		a.speed_btn.set_label("×%d" % spd)
		a.speed_btn.set_active(spd > 1)
		var x3_open: bool = CampaignRules.speed_unlocked(3, GameData.campaign_cleared())
		a.speed_btn.tooltip_text = (
			"Скорость боя: ×%d" % spd if x3_open
			else "Скорость боя: ×%d (×3 откроется после главы 2)" % spd
		)


static func update_stage_height(a: BattleArena) -> void:
	if not is_instance_valid(a.stage_host):
		return
	var vp: Viewport = a.get_viewport()
	var win_h: float = BattleArena.DEFAULT_WIN_HEIGHT
	if vp != null and vp.get_visible_rect().size.y > 0.0:
		win_h = vp.get_visible_rect().size.y
	var safe_v: float = float(UiWindow.safe_margins.y + UiWindow.safe_margins.w)
	var avail_h: float = maxf(240.0, win_h - safe_v)
	var budget: Dictionary = BattleHudLayout.compute_stage_budget(avail_h, a._compact)
	if is_instance_valid(a.battle_log):
		a.battle_log.set_max_lines(int(budget["log_lines"]))
	a.stage_host.custom_minimum_size = Vector2(0.0, float(budget["height"]))
	a._on_stage_resized()


static func rebuild_visuals(a: BattleArena, force: bool) -> void:
	var want_3d: bool = Settings.graphics_3d
	if a._visuals_built and not force and want_3d == a._is_3d:
		return
	if a._in_cutscene:
		a._cutscene_skipped = true
	if a._presenter != null:
		a._presenter.clear_2d_fx()
	for n in [a.stage_3d, a._platform_2d, a.pl_rig, a.en_rig]:
		if is_instance_valid(n):
			if n.get_parent() == a.stage:
				a.stage.remove_child(n)
			n.queue_free()
	a.stage_3d = null
	a._platform_2d = null
	a.pl_rig = null
	a.en_rig = null
	a._is_3d = want_3d
	a._visuals_built = true
	var backdrop: ArenaBackdrop2D = a.stage_host.get_node_or_null(BACKDROP_2D) as ArenaBackdrop2D
	if a._is_3d:
		if backdrop != null:
			a.stage_host.remove_child(backdrop)
			backdrop.queue_free()
		a.stage_3d = BattleStage3D.new()
		a.stage_3d.set_anchors_preset(Control.PRESET_FULL_RECT)
		a.stage_3d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		a.stage.add_child(a.stage_3d)
		a.stage.move_child(a.stage_3d, 0)
	else:
		if backdrop == null:
			backdrop = ArenaBackdrop2D.new()
			backdrop.name = &"ArenaBackdrop2D"
			backdrop.bind_shake(a.fx)
			a.stage_host.add_child(backdrop)
			a.stage_host.move_child(backdrop, 0)
		a._platform_2d = Platform2D.new()
		a._platform_2d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		a.stage.add_child(a._platform_2d)
		a.stage.move_child(a._platform_2d, 0)
		a.pl_rig = TubbyRig.new()
		a.en_rig = TubbyRig.new()
		a.stage.add_child(a.pl_rig)
		a.stage.add_child(a.en_rig)
		a.stage.move_child(a.pl_rig, 1)
		a.stage.move_child(a.en_rig, 2)
		layout_2d_rigs(a)
	a._sync_visuals_to_state()
	a._refresh_stage()
	a.call_deferred("_layout_plates")


static func layout_2d_rigs(a: BattleArena) -> void:
	if not is_instance_valid(a.stage) or a._using_3d():
		return
	var fallback_h: float = (
		a.stage_host.custom_minimum_size.y
		if is_instance_valid(a.stage_host) else BattleHudLayout.STAGE_HEIGHT_MIN
	)
	var lay: Dictionary = BattleHudLayout.compute_2d_layout(a.stage.size, fallback_h)
	a._pl_rig_scale = float(lay["pl_scale"])
	a._en_rig_scale = float(lay["en_scale"])
	# Set the whole basis: assigning `scale` to a mirrored rig re-composes it upside down.
	if is_instance_valid(a.pl_rig):
		a.pl_rig.rig_scale = a._pl_rig_scale
		var pl_sc := Vector2(a._pl_rig_scale * a.pl_rig.facing, a._pl_rig_scale)
		a.pl_rig.transform = Transform2D(0.0, pl_sc, 0.0, lay["pl_pos"] as Vector2)
	if is_instance_valid(a.en_rig):
		a.en_rig.rig_scale = a._en_rig_scale
		var en_sc := Vector2(a._en_rig_scale * a.en_rig.facing, a._en_rig_scale)
		a.en_rig.transform = Transform2D(0.0, en_sc, 0.0, lay["en_pos"] as Vector2)
	if is_instance_valid(a._platform_2d):
		a._platform_2d.set_platforms(
			lay["pl_foot"] as Vector2, lay["en_foot"] as Vector2, a._pl_rig_scale, a._en_rig_scale
		)
	if a._presenter != null:
		a._presenter.update_2d_gaze()


static func layout_plates(a: BattleArena, animate_side: String = "") -> void:
	if not is_instance_valid(a.stage) or not is_instance_valid(a.pl_plate):
		return
	if not is_instance_valid(a.en_plate):
		return
	var st_sz: Vector2 = a.stage.size
	if st_sz.x < 100.0 or st_sz.y < 100.0:
		return
	var rects: Dictionary = {
		"pl": a.fighter_stage_rect("pl"),
		"en": a.fighter_stage_rect("en"),
		"pl_res": a.stage_3d.overview_reserves_rect("pl") if a._using_3d() else Rect2(),
		"turn": _turn_indicator_rect(a, st_sz),
	}
	var en_sz: Vector2 = _plate_size(a.en_plate)
	var en_pos: Vector2 = BattleHudLayout.place_enemy_plate(st_sz, en_sz, rects, a._compact)
	a.en_plate.set_plate_position(
		en_pos, animate_side == "en", -22.0 if animate_side == "en" else 0.0
	)
	var pl_sz: Vector2 = _plate_size(a.pl_plate)
	var pl_pos: Vector2 = BattleHudLayout.place_player_plate(st_sz, pl_sz, rects, a._compact)
	a.pl_plate.set_plate_position(
		pl_pos, animate_side == "pl", 22.0 if animate_side == "pl" else 0.0
	)
	var strip: BattleTeamStrip = a.stage.get_node_or_null(TEAM_STRIP_NAME) as BattleTeamStrip
	if strip != null:
		var sw: float = strip.get_combined_minimum_size().x
		var sh: float = strip.get_combined_minimum_size().y
		var max_x: float = maxf(10.0, pl_pos.x - sw - 12.0)
		var sx: float = clampf(st_sz.x * 0.5 - sw * 0.5, 10.0, max_x)
		if a._using_3d():
			sx = clampf(12.0, 10.0, max_x)
		strip.set_anchors_preset(Control.PRESET_TOP_LEFT)
		strip.position = Vector2(roundf(sx), roundf(st_sz.y - sh - 6.0))


static func apply_2d_rigs(a: BattleArena, force: bool = false) -> void:
	if a.pl_team.is_empty() or a.en_team.is_empty():
		return
	var pl_p: Dictionary = a.pl_team[a.pi]["p"]
	var en_p: Dictionary = a.en_team[a.ei]["p"]
	if is_instance_valid(a.pl_rig) and (force or a.pl_rig.data != pl_p):
		a.pl_rig.setup(pl_p, a._pl_rig_scale, 1.0)
		a.pl_rig.set_expression("normal", 0.0)
	if is_instance_valid(a.en_rig) and (force or a.en_rig.data != en_p):
		a.en_rig.setup(en_p, a._en_rig_scale, -1.0)
		a.en_rig.set_expression("normal", 0.0)
	if is_instance_valid(a.pl_rig):
		a.pl_rig.set_status_look(str(a.pl_team[a.pi].get("status", "")))
	if is_instance_valid(a.en_rig):
		a.en_rig.set_status_look(str(a.en_team[a.ei].get("status", "")))
	var enemy_element: int = int(en_p.get("e1", -1))
	var backdrop: ArenaBackdrop2D = a.stage_host.get_node_or_null(BACKDROP_2D) as ArenaBackdrop2D
	if backdrop != null:
		backdrop.set_opponent_element(enemy_element)
		var bg_path: String = ""
		if not a.is_practice and a.stage_index >= 0:
			bg_path = CampaignRules.chapter_backdrop(CampaignRules.chapter_of(a.stage_index))
		backdrop.set_chapter_backdrop(bg_path)
	if is_instance_valid(a._platform_2d):
		a._platform_2d.set_elements(int(pl_p.get("e1", -1)), enemy_element)
	if a._presenter != null:
		a._presenter.update_2d_gaze()


static func update_ult_button(a: BattleArena, pl: Dictionary) -> void:
	_sync_r10_hud(a)
	if not is_instance_valid(a.ult_btn):
		return
	var ult: Dictionary = pl.get("ult", {})
	a.ult_btn.visible = not ult.is_empty() and not a.over
	if ult.is_empty():
		return
	var cur: int = a._shown_energy("pl")
	var mx: int = BattleRules.ENERGY_MAX
	var is_ready: bool = cur >= mx and not a.over
	var sup_cfg: Dictionary = GameData.SUPREME_LEGENDS.get(GameData.supreme_key(pl["p"]), {})
	var art_path: String = str(sup_cfg.get("art", pl["p"].get("art", "")))
	var ult_name: String = str(ult.get("n", "Ульта"))
	var ult_col: Color = Color(str(ult.get("col", "#f59e0b")))
	var auto_on: bool = a.is_auto_enabled()
	a.ult_btn.disabled = (a.over or not is_ready) if auto_on else (a.busy or a.over or not is_ready)
	a.ult_btn.set_auto_dim(auto_on, a._queued_override == BattleRules.ULT_ACTION)
	var energy_line: String = (
		"Энергия: %d/%d" % [cur, mx] if Platform.is_phone()
		else "Энергия: %d/%d (клавиша Q)" % [cur, mx]
	)
	a.ult_btn.tooltip_text = "%s\n%s\n%s" % [ult_name, str(ult.get("d", "")), energy_line]
	a.ult_btn.update_state(art_path, ult_name, float(cur) / float(mx), is_ready, ult_col)


static func refresh_moves(a: BattleArena) -> void:
	if not is_instance_valid(a.moves_box):
		return
	if a.over or a.pl_team.is_empty() or a.en_team.is_empty():
		a.moves_box.set_meta(&"turn_ready", false)
		for btn: SkillButton in a._skill_buttons:
			btn.visible = false
		if is_instance_valid(a.ult_btn):
			a.ult_btn.visible = false
		return
	var pl: Dictionary = a.pl_team[a.pi]
	var en: Dictionary = a.en_team[a.ei]
	var skills: Array = pl["skills"]
	var auto_on: bool = a.is_auto_enabled()
	for i in range(a._skill_buttons.size()):
		var btn: SkillButton = a._skill_buttons[i]
		if i < skills.size():
			btn.visible = true
			btn.bind_skill(
				skills[i] as Dictionary,
				i,
				pl,
				en,
				{
					"locked": int(pl["locked"]) == i,
					"busy": a.busy,
					"auto": auto_on,
					"queued": auto_on and a._queued_override == i,
				}
			)
		else:
			btn.visible = false
	update_ult_button(a, pl)
	var turn_ready: bool = not a.busy
	if turn_ready and not bool(a.moves_box.get_meta(&"turn_ready", false)) and a.is_inside_tree():
		a.get_tree().call_group(&"gamepad_nav", &"focus_turn", a.moves_box)
	a.moves_box.set_meta(&"turn_ready", turn_ready)


static func _sync_r10_hud(a: BattleArena) -> void:
	if not is_instance_valid(a.stage):
		return
	var stage_badge: CampaignRibbon = a.stage.get_node_or_null(STAGE_BADGE_NAME) as CampaignRibbon
	var show_stage: bool = (
		not a.over and not a.is_practice and a.stage_index >= 0
		and (not is_instance_valid(a.pl_plate) or a.pl_plate.visible)
	)
	if stage_badge != null:
		stage_badge.visible = show_stage
		if show_stage:
			var lbl: String = CampaignRules.label(a.stage_index)
			stage_badge.set_text(lbl if a._compact else "Этап %s" % lbl)
	if is_instance_valid(a.turn_indicator):
		a.turn_indicator.offset_top = (44.0 if a._compact else 48.0) if show_stage else 8.0
	var strip: BattleTeamStrip = a.stage.get_node_or_null(TEAM_STRIP_NAME) as BattleTeamStrip
	if strip != null:
		var show_strip: bool = (
			not a.over and not a.pl_team.is_empty()
			and (not is_instance_valid(a.pl_plate) or a.pl_plate.visible)
		)
		strip.visible = show_strip
		if show_strip:
			strip.update_team(a.pl_team, a.pi, a._shown_hp("pl"), a._shown_energy("pl"))


static func _plate_size(plate: HpPlate) -> Vector2:
	plate.reset_size()
	return plate.get_combined_minimum_size()


static func _turn_indicator_rect(a: BattleArena, st_sz: Vector2) -> Rect2:
	var out := Rect2()
	if is_instance_valid(a.turn_indicator):
		var sz: Vector2 = a.turn_indicator.get_combined_minimum_size().max(a.turn_indicator.size)
		out = Rect2(Vector2((st_sz.x - sz.x) * 0.5, a.turn_indicator.offset_top), sz)
	var badge: Control = (
		a.stage.get_node_or_null(STAGE_BADGE_NAME) as Control if is_instance_valid(a.stage) else null
	)
	if badge != null and badge.visible:
		var bsz: Vector2 = badge.get_combined_minimum_size().max(badge.size)
		var br := Rect2(Vector2((st_sz.x - bsz.x) * 0.5, badge.offset_top), bsz)
		out = br if out.size.x <= 0.0 else out.merge(br)
	return out
