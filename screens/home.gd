extends ScreenBase
## Супердом screen: persistent hero inspector, team deck slots, pooled roster grid.

const CREATURE_CARD_SCENE: PackedScene = preload("res://ui/creature_card.tscn")
const FOUR_COL_MIN_WIDTH: float = 1120.0
const TEAM_THREE_COL_MIN_WIDTH: float = 980.0
const TEAM_TWO_COL_MIN_WIDTH: float = 640.0

const DIRTY_NONE: int = 0
const DIRTY_CUSTARD: int = 1
const DIRTY_TEAM: int = 2
const DIRTY_HERO: int = 4
const DIRTY_ROSTER: int = 8
const DIRTY_ALL: int = DIRTY_CUSTARD | DIRTY_TEAM | DIRTY_HERO | DIRTY_ROSTER

var hero_idx: int = 0
var show_art_mode: bool = false

var hero_view: CreatureView:
	get:
		return _hero_panel.hero_view if is_instance_valid(_hero_panel) else null

var _dirty_flags: int = DIRTY_ALL
var _flush_queued: bool = false
var _pending_release_uid: int = -1
var _card_pool: Array[CreatureCard] = []
var _team_slots: Array[TeamSlot] = []

@onready var _hero_panel: HeroPanel = $Content/HeroPanel
@onready var _team_icon: TextureRect = $Content/TeamCard/TeamVBox/TeamHeader/TeamIcon
@onready var _team_title: Label = $Content/TeamCard/TeamVBox/TeamHeader/TeamTitle
@onready var _team_hint: Label = $Content/TeamCard/TeamVBox/TeamHeader/TeamHint
@onready var _team_slots_row: GridContainer = $Content/TeamCard/TeamVBox/TeamSlotsRow
@onready var _roster_icon: TextureRect = $Content/RosterSection/RosterHeader/RosterIcon
@onready var _roster_count_lbl: Label = (
	$Content/RosterSection/RosterHeader/RosterCountChip/RosterCountLabel
)
@onready var _roster_grid: GridContainer = $Content/RosterSection/RosterGrid
@onready var _release_dialog: ConfirmationDialog = $ReleaseDialog


func _ready() -> void:
	screen_id = "home"
	_team_slots = [
		$Content/TeamCard/TeamVBox/TeamSlotsRow/Slot0 as TeamSlot,
		$Content/TeamCard/TeamVBox/TeamSlotsRow/Slot1 as TeamSlot,
		$Content/TeamCard/TeamVBox/TeamSlotsRow/Slot2 as TeamSlot,
	]
	_team_icon.texture = UiIcons.get_icon("team")
	_roster_icon.texture = UiIcons.get_icon("tab_home")
	_hero_panel.set_holo_material(holo_mat)
	_configure_release_dialog()
	_connect_ui_signals()
	_connect_data_signals()
	_apply_compact_state()
	_update_grid_columns()


func _exit_tree() -> void:
	_disconnect_data_signals()
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_update_grid_columns):
		vp.size_changed.disconnect(_update_grid_columns)


func setup_shell(fx_mgr: FXManager, holo: ShaderMaterial) -> void:
	super.setup_shell(fx_mgr, holo)
	if is_instance_valid(_hero_panel):
		_hero_panel.set_holo_material(holo)


func on_show() -> void:
	_is_shown = true
	_flush_queued = false
	_update_grid_columns()
	if _dirty or _dirty_flags != DIRTY_NONE:
		_dirty = false
		_apply_dirty_updates()


func refresh() -> void:
	_dirty_flags = DIRTY_ALL
	_dirty = false
	_apply_dirty_updates()


func set_hero_idx(idx: int) -> void:
	var cnt: int = GameData.roster.size()
	var clamped: int = clampi(idx, 0, maxi(0, cnt - 1))
	if hero_idx == clamped and (_dirty_flags & DIRTY_HERO) == 0:
		return
	hero_idx = clamped
	_schedule_partial(DIRTY_HERO)


func handle_browse(dir: int) -> bool:
	var cnt: int = GameData.roster.size()
	if cnt <= 1:
		return false
	set_hero_idx(posmod(hero_idx + dir, cnt))
	return true


func handle_back() -> bool:
	if is_instance_valid(_release_dialog) and _release_dialog.visible:
		_release_dialog.hide()
		_pending_release_uid = -1
		return true
	return false


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	if is_node_ready():
		_apply_compact_state()


func open_release_dialog(p: Dictionary) -> void:
	var uid: int = int(p.get("uid", -1))
	if not GameData.can_release(uid):
		return
	_pending_release_uid = uid
	var refund: int = GameData.release_refund(p)
	_release_dialog.title = "Отпустить персонажа"
	_release_dialog.dialog_text = (
		"%s уйдёт из Супердома. Вернётся %d пузи-крема." % [str(p["name"]), refund]
	)
	_release_dialog.ok_button_text = "Отпустить"
	_release_dialog.cancel_button_text = "Оставить"
	_release_dialog.popup_centered()


func _configure_release_dialog() -> void:
	var ok_btn: Button = _release_dialog.get_ok_button()
	var cancel_btn: Button = _release_dialog.get_cancel_button()
	ok_btn.theme_type_variation = &"DangerButton"
	cancel_btn.theme_type_variation = &"GhostButton"
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	ok_btn.custom_minimum_size = Vector2(128.0, btn_h)
	cancel_btn.custom_minimum_size = Vector2(128.0, btn_h)


func _connect_ui_signals() -> void:
	if not resized.is_connected(_update_grid_columns):
		resized.connect(_update_grid_columns)
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_grid_columns):
		vp.size_changed.connect(_update_grid_columns)
	if not _hero_panel.browse_requested.is_connected(_on_hero_browse):
		_hero_panel.browse_requested.connect(_on_hero_browse)
	if not _hero_panel.mutate_requested.is_connected(_on_mutate_requested):
		_hero_panel.mutate_requested.connect(_on_mutate_requested)
	if not _hero_panel.art_mode_toggled.is_connected(_on_art_mode_toggled):
		_hero_panel.art_mode_toggled.connect(_on_art_mode_toggled)
	if not _hero_panel.team_action_requested.is_connected(_on_team_action_requested):
		_hero_panel.team_action_requested.connect(_on_team_action_requested)
	if not _hero_panel.release_requested.is_connected(_on_release_requested):
		_hero_panel.release_requested.connect(_on_release_requested)
	for slot in _team_slots:
		if not slot.slot_selected.is_connected(_on_creature_selected):
			slot.slot_selected.connect(_on_creature_selected)
		if not slot.move_requested.is_connected(_on_team_move_requested):
			slot.move_requested.connect(_on_team_move_requested)
		if not slot.remove_requested.is_connected(_on_team_remove_requested):
			slot.remove_requested.connect(_on_team_remove_requested)
	if not _release_dialog.confirmed.is_connected(_on_release_confirmed):
		_release_dialog.confirmed.connect(_on_release_confirmed)
	if not _release_dialog.canceled.is_connected(_on_release_canceled):
		_release_dialog.canceled.connect(_on_release_canceled)


func _connect_data_signals() -> void:
	if not GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.connect(_on_custard_changed)
	if not GameData.team_changed.is_connected(_on_team_changed):
		GameData.team_changed.connect(_on_team_changed)
	if not GameData.roster_changed.is_connected(_on_roster_changed):
		GameData.roster_changed.connect(_on_roster_changed)
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)


func _disconnect_data_signals() -> void:
	if GameData.custard_changed.is_connected(_on_custard_changed):
		GameData.custard_changed.disconnect(_on_custard_changed)
	if GameData.team_changed.is_connected(_on_team_changed):
		GameData.team_changed.disconnect(_on_team_changed)
	if GameData.roster_changed.is_connected(_on_roster_changed):
		GameData.roster_changed.disconnect(_on_roster_changed)
	if GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.disconnect(_on_progress_reset)


func _schedule_partial(flags: int) -> void:
	_dirty_flags |= flags
	mark_dirty()
	if not _is_shown or not is_visible_in_tree():
		return
	if _flush_queued:
		return
	_flush_queued = true
	call_deferred("_flush_partial")


func _flush_partial() -> void:
	if not _flush_queued:
		return
	_flush_queued = false
	if not is_inside_tree():
		return
	if not _is_shown or not is_visible_in_tree():
		mark_dirty()
		return
	_dirty = false
	_apply_dirty_updates()


func _apply_dirty_updates() -> void:
	var flags: int = _dirty_flags
	_dirty_flags = DIRTY_NONE
	if flags == DIRTY_NONE:
		return
	if GameData.roster.is_empty():
		_hero_panel.visible = false
		_apply_team_update()
		_apply_roster_update()
		return
	_hero_panel.visible = true
	hero_idx = clampi(hero_idx, 0, GameData.roster.size() - 1)
	if (flags & DIRTY_ROSTER) != 0:
		_apply_roster_update()
	if (flags & DIRTY_HERO) != 0:
		_apply_hero_update()
		_sync_card_selection()
	if (flags & DIRTY_TEAM) != 0:
		_apply_team_update()
		if (flags & DIRTY_HERO) == 0:
			_hero_panel.update_team_and_release(GameData.roster[hero_idx])
		if (flags & DIRTY_ROSTER) == 0:
			_sync_card_team_marks()
	if (flags & DIRTY_CUSTARD) != 0 and (flags & DIRTY_HERO) == 0:
		_hero_panel.update_custard(GameData.custard)


func _apply_hero_update() -> void:
	var total: int = GameData.roster.size()
	if total == 0:
		return
	hero_idx = clampi(hero_idx, 0, total - 1)
	var p: Dictionary = GameData.roster[hero_idx]
	_hero_panel.bind(p, hero_idx, total, show_art_mode)


func _apply_team_update() -> void:
	var t_units: Array = GameData.team_units()
	_team_title.text = "Команда (%d/%d)" % [t_units.size(), GameData.TEAM_SIZE]
	for slot_i in range(_team_slots.size()):
		if slot_i < t_units.size():
			var tu: Dictionary = t_units[slot_i]
			_team_slots[slot_i].bind(slot_i, tu, slot_i > 0, slot_i < t_units.size() - 1)
		else:
			_team_slots[slot_i].bind(slot_i, {}, false, false)


func _apply_roster_update() -> void:
	var total: int = GameData.roster.size()
	_roster_count_lbl.text = str(total)
	while _card_pool.size() < total:
		var card: CreatureCard = CREATURE_CARD_SCENE.instantiate() as CreatureCard
		card.set_compact(_compact)
		card.card_pressed.connect(_on_creature_selected)
		_roster_grid.add_child(card)
		_card_pool.append(card)
	var selected_uid: int = (
		int(GameData.roster[hero_idx]["uid"]) if total > 0 and hero_idx < total else -1
	)
	for i in range(_card_pool.size()):
		var card: CreatureCard = _card_pool[i]
		if i < total:
			var u: Dictionary = GameData.roster[i]
			card.visible = true
			card.bind(u)
			card.set_selected(int(u["uid"]) == selected_uid)
		else:
			card.visible = false
			card.uid = -1
			card.set_selected(false)


func _sync_card_selection() -> void:
	var total: int = GameData.roster.size()
	var selected_uid: int = (
		int(GameData.roster[hero_idx]["uid"]) if total > 0 and hero_idx < total else -1
	)
	for i in range(mini(total, _card_pool.size())):
		var card: CreatureCard = _card_pool[i]
		card.set_selected(card.uid == selected_uid)


func _sync_card_team_marks() -> void:
	var total: int = GameData.roster.size()
	for i in range(mini(total, _card_pool.size())):
		var card: CreatureCard = _card_pool[i]
		if card.visible and card.uid >= 0:
			card.set_in_team(GameData.is_in_team(card.uid))


func _apply_compact_state() -> void:
	_hero_panel.set_compact(_compact)
	_team_hint.visible = not _compact
	for slot in _team_slots:
		slot.set_compact(_compact)
	for card in _card_pool:
		card.set_compact(_compact)
	_configure_release_dialog()
	_update_grid_columns()


func _update_grid_columns() -> void:
	var vp_w: float = get_viewport_rect().size.x
	var avail_w: float = vp_w if vp_w > 0.0 else size.x
	if is_instance_valid(_team_slots_row):
		var team_cols: int = 3
		if avail_w < TEAM_TWO_COL_MIN_WIDTH:
			team_cols = 1
		elif avail_w < TEAM_THREE_COL_MIN_WIDTH:
			team_cols = 2
		if _team_slots_row.columns != team_cols:
			_team_slots_row.columns = team_cols
	if not is_instance_valid(_roster_grid):
		return
	var cols: int = 2
	if not _compact:
		cols = 4 if avail_w >= FOUR_COL_MIN_WIDTH else 3
	if _roster_grid.columns != cols:
		_roster_grid.columns = cols


func _on_custard_changed(_value: int) -> void:
	_schedule_partial(DIRTY_CUSTARD)


func _on_team_changed() -> void:
	_schedule_partial(DIRTY_TEAM)


func _on_roster_changed() -> void:
	_schedule_partial(DIRTY_ROSTER | DIRTY_HERO | DIRTY_TEAM | DIRTY_CUSTARD)


func _on_progress_reset() -> void:
	hero_idx = 0
	show_art_mode = false
	_pending_release_uid = -1
	if is_instance_valid(_release_dialog) and _release_dialog.visible:
		_release_dialog.hide()
	if is_instance_valid(_hero_panel):
		_hero_panel.reset_visual_cache()
	_schedule_partial(DIRTY_ALL)


func _on_hero_browse(dir: int) -> void:
	handle_browse(dir)


func _on_creature_selected(uid: int) -> void:
	for i in range(GameData.roster.size()):
		if int(GameData.roster[i]["uid"]) == uid:
			set_hero_idx(i)
			return


func _on_mutate_requested(uid: int) -> void:
	var p: Dictionary = GameData.get_by_uid(uid)
	if p.is_empty():
		return
	var center: Vector2 = _hero_panel.get_showcase_center()
	var mn: String = GameData.mutate_existing(p)
	if not mn.is_empty():
		if is_instance_valid(hero_view):
			hero_view.play("happy")
		if is_instance_valid(fx):
			fx.burst(center, Color("#a855f7"), 30, 240.0)
			fx.pop_text(center + Vector2(0.0, -40.0), mn, Color("#a8ff60"), true)


func _on_art_mode_toggled(on: bool) -> void:
	if show_art_mode == on:
		return
	show_art_mode = on
	_schedule_partial(DIRTY_HERO)


func _on_team_action_requested(uid: int) -> void:
	if GameData.is_in_team(uid):
		GameData.team_remove(uid)
	else:
		GameData.team_add(uid)


func _on_team_move_requested(uid: int, delta: int) -> void:
	GameData.team_move(uid, delta)


func _on_team_remove_requested(uid: int) -> void:
	GameData.team_remove(uid)


func _on_release_requested(uid: int) -> void:
	var p: Dictionary = GameData.get_by_uid(uid)
	if not p.is_empty():
		open_release_dialog(p)


func _on_release_confirmed() -> void:
	var uid: int = _pending_release_uid
	_pending_release_uid = -1
	_release_dialog.hide()
	if uid < 0:
		return
	var got: int = GameData.release(uid)
	if got > 0:
		hero_idx = clampi(hero_idx, 0, maxi(0, GameData.roster.size() - 1))
		if is_instance_valid(fx):
			fx.pop_text(get_viewport_rect().size * 0.5, "+%d пузи-крема" % got, UiTokens.GOLD)


func _on_release_canceled() -> void:
	_pending_release_uid = -1
