extends ScreenBase
## Супердом screen: persistent hero inspector, team deck slots, sort/filter bar,
## pooled roster grid, and mutate/rename/release dialogs.

const CREATURE_CARD_SCENE: PackedScene = preload("res://ui/creature_card.tscn")
const FOUR_COL_MIN_WIDTH: float = 1180.0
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
var _selected_uid: int = -1
var _pending_release_uid: int = -1
var _pending_happy_uid: int = -1
var _celebrate_close_uid: int = -1
var _visible_roster: Array = []
var _card_pool: Array[CreatureCard] = []
var _team_slots: Array[TeamSlot] = []

@onready var _hero_panel: HeroPanel = $Content/HeroPanel
@onready var _team_icon: TextureRect = $Content/TeamCard/TeamVBox/TeamHeader/TeamIcon
@onready var _team_title: Label = $Content/TeamCard/TeamVBox/TeamHeader/TeamTitle
@onready var _team_hint: Label = $Content/TeamCard/TeamVBox/TeamHeader/TeamHint
@onready var _team_power_icon: TextureRect = (
	$Content/TeamCard/TeamVBox/TeamHeader/TeamPowerChip/TeamPowerRow/TeamPowerIcon
)
@onready var _team_power_lbl: Label = (
	$Content/TeamCard/TeamVBox/TeamHeader/TeamPowerChip/TeamPowerRow/TeamPowerLabel
)
@onready var _team_slots_row: GridContainer = $Content/TeamCard/TeamVBox/TeamSlotsRow
@onready var _yard: YardCard = $Content/YardCard
@onready var _roster_icon: TextureRect = $Content/RosterSection/RosterHeader/RosterIcon
@onready var _roster_count_lbl: Label = (
	$Content/RosterSection/RosterHeader/RosterCountChip/RosterCountLabel
)
@onready var _sort_bar: SortFilterBar = $Content/RosterSection/SortFilterBar
@onready var _empty_filter_box: PanelContainer = $Content/RosterSection/EmptyFilterBox
@onready var _clear_filter_btn: Button = (
	$Content/RosterSection/EmptyFilterBox/EmptyFilterRow/ClearFilterBtn
)
@onready var _roster_grid: GridContainer = $Content/RosterSection/RosterGrid
@onready var _mutate_dialog: MutateDialog = $ModalLayer/MutateDialog
@onready var _rename_dialog: RenameDialog = $ModalLayer/RenameDialog
@onready var _postcard_dialog: PostcardDialog = $ModalLayer/PostcardDialog
@onready var _ascend_overlay: AscendOverlay = $ModalLayer/AscendOverlay
@onready var _release_dialog: ConfirmationDialog = $ReleaseDialog


func _ready() -> void:
	screen_id = "home"
	_team_slots = [
		$Content/TeamCard/TeamVBox/TeamSlotsRow/Slot0 as TeamSlot,
		$Content/TeamCard/TeamVBox/TeamSlotsRow/Slot1 as TeamSlot,
		$Content/TeamCard/TeamVBox/TeamSlotsRow/Slot2 as TeamSlot,
	]
	_team_icon.texture = UiIcons.get_icon("team")
	_team_power_icon.texture = UiIcons.get_icon("swords")
	_roster_icon.texture = UiIcons.get_icon("tab_home")
	for ctrl: Control in [
		$Content/TeamCard as Control,
		$Content/TeamCard/TeamVBox/TeamHeader/TeamPowerChip as Control,
		$Content/RosterSection/RosterHeader/RosterCountChip as Control,
		_empty_filter_box,
		_clear_filter_btn,
	]:
		ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
	CoachTarget.tag($Content/TeamCard as Control, "team")
	_hero_panel.set_holo_material(holo_mat)
	_yard.pet_rewarded.connect(_on_yard_pet_rewarded)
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
	_yard.set_home_active(true)
	_flush_queued = false
	_update_grid_columns()
	if _dirty or _dirty_flags != DIRTY_NONE:
		_dirty = false
		_apply_dirty_updates()


func on_hide() -> void:
	super.on_hide()
	_yard.set_home_active(false)
	_close_all_overlays()


func on_app_paused() -> void:
	_yard.set_app_paused(true)


func on_app_resumed() -> void:
	_yard.set_app_paused(false)


func _on_yard_pet_rewarded(uid: int) -> void:
	if uid == _selected_uid:
		_schedule_partial(DIRTY_HERO)


func refresh() -> void:
	_dirty_flags = DIRTY_ALL
	_dirty = false
	_apply_dirty_updates()


func set_hero_idx(idx: int) -> void:
	if _visible_roster.is_empty() and not GameData.roster.is_empty():
		_rebuild_visible_roster()
	var cnt: int = _visible_roster.size()
	if cnt == 0:
		hero_idx = 0
		return
	var clamped: int = clampi(idx, 0, cnt - 1)
	var next_uid: int = int(_visible_roster[clamped]["uid"])
	if hero_idx == clamped and _selected_uid == next_uid and (_dirty_flags & DIRTY_HERO) == 0:
		return
	hero_idx = clamped
	_selected_uid = next_uid
	_schedule_partial(DIRTY_HERO)


func select_uid(uid: int) -> void:
	var target: Dictionary = GameData.get_by_uid(uid)
	if target.is_empty():
		return
	if _visible_roster.is_empty() and not GameData.roster.is_empty():
		_rebuild_visible_roster()
	var vis_idx: int = _find_uid_in(_visible_roster, uid)
	if vis_idx >= 0:
		_selected_uid = uid
		hero_idx = vis_idx
		_schedule_partial(DIRTY_HERO)
		return
	# Creature is currently hidden by the active element filter: reset filter so it is visible.
	_selected_uid = uid
	if is_instance_valid(_sort_bar) and _sort_bar.get_el_filter() >= 0:
		var sk: String = _sort_bar.get_sort_key()
		_sort_bar.set_state(sk, -1)
		if _sort_bar.persist:
			Settings.set_value("home_filter", -1)
	_schedule_partial(DIRTY_ROSTER | DIRTY_HERO)


func open_mutate_dialog(uid: int) -> void:
	var p: Dictionary = GameData.get_by_uid(uid)
	if p.is_empty() or not is_instance_valid(_mutate_dialog):
		return
	_close_all_overlays()
	_mutate_dialog.open_for(p)


func open_rename_dialog(uid: int) -> void:
	var p: Dictionary = GameData.get_by_uid(uid)
	if p.is_empty() or not is_instance_valid(_rename_dialog):
		return
	_close_all_overlays()
	_rename_dialog.open_for(p)


func open_postcard_dialog(uid: int) -> void:
	if _postcard_dialog.state == PostcardDialog.State.RENDERING:
		return
	var p: Dictionary = GameData.get_by_uid(uid)
	if p.is_empty():
		return
	_close_all_overlays()
	_postcard_dialog.open_for(p, show_art_mode)


func open_ascend_overlay(uid: int) -> void:
	var p: Dictionary = GameData.get_by_uid(uid)
	if p.is_empty() or not is_instance_valid(_ascend_overlay):
		return
	_close_all_overlays()
	_ascend_overlay.open_for(uid)


func handle_browse(dir: int) -> bool:
	if _has_open_overlay():
		return false
	var cnt: int = _visible_roster.size()
	if cnt <= 1:
		return false
	set_hero_idx(posmod(hero_idx + dir, cnt))
	return true


func handle_back() -> bool:
	for dlg: Node in [_ascend_overlay, _postcard_dialog, _rename_dialog, _mutate_dialog, _sort_bar]:
		if is_instance_valid(dlg) and bool(dlg.call("handle_back")):
			return true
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
	_close_all_overlays()
	_pending_release_uid = uid
	var refund_txt: String = HeroPanel.format_refund(GameData.release_refund(p))
	_release_dialog.title = "Отпустить персонажа"
	_release_dialog.dialog_text = "%s уйдёт из Супердома. %s." % [
		GameData.display_name(p), refund_txt,
	]
	_release_dialog.ok_button_text = "Отпустить"
	_release_dialog.cancel_button_text = "Оставить"
	_release_dialog.popup_centered()


func _has_open_overlay() -> bool:
	for dlg: Control in [_ascend_overlay, _postcard_dialog, _rename_dialog, _mutate_dialog]:
		if is_instance_valid(dlg) and dlg.visible:
			return true
	if is_instance_valid(_sort_bar) and _sort_bar.is_popup_open():
		return true
	return is_instance_valid(_release_dialog) and _release_dialog.visible


func _close_all_overlays() -> void:
	if is_instance_valid(_ascend_overlay) and _ascend_overlay.visible:
		_ascend_overlay.close_overlay()
	if is_instance_valid(_postcard_dialog) and _postcard_dialog.visible:
		_postcard_dialog.close_dialog()
	if is_instance_valid(_rename_dialog) and _rename_dialog.visible:
		_rename_dialog.close_dialog()
	if is_instance_valid(_mutate_dialog) and _mutate_dialog.visible:
		_mutate_dialog.close_dialog()
	if is_instance_valid(_sort_bar) and _sort_bar.is_popup_open():
		_sort_bar.close_popup()
	if is_instance_valid(_release_dialog) and _release_dialog.visible:
		_release_dialog.hide()
		_pending_release_uid = -1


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
	if not _hero_panel.rename_requested.is_connected(_on_rename_requested):
		_hero_panel.rename_requested.connect(_on_rename_requested)
	if not _hero_panel.postcard_requested.is_connected(open_postcard_dialog):
		_hero_panel.postcard_requested.connect(open_postcard_dialog)
	if not _hero_panel.ascend_requested.is_connected(open_ascend_overlay):
		_hero_panel.ascend_requested.connect(open_ascend_overlay)
	if not _hero_panel.art_mode_toggled.is_connected(_on_art_mode_toggled):
		_hero_panel.art_mode_toggled.connect(_on_art_mode_toggled)
	if not _hero_panel.team_action_requested.is_connected(_on_team_action_requested):
		_hero_panel.team_action_requested.connect(_on_team_action_requested)
	if not _hero_panel.release_requested.is_connected(_on_release_requested):
		_hero_panel.release_requested.connect(_on_release_requested)
	if not _sort_bar.changed.is_connected(_on_sort_filter_changed):
		_sort_bar.changed.connect(_on_sort_filter_changed)
	if not _clear_filter_btn.pressed.is_connected(_on_clear_filter_pressed):
		_clear_filter_btn.pressed.connect(_on_clear_filter_pressed)
	if not _mutate_dialog.mutated.is_connected(_on_dialog_mutated):
		_mutate_dialog.mutated.connect(_on_dialog_mutated)
	if not _mutate_dialog.closed.is_connected(_on_mutate_dialog_closed):
		_mutate_dialog.closed.connect(_on_mutate_dialog_closed)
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
	if not GameData.currency_changed.is_connected(_on_currency_changed):
		GameData.currency_changed.connect(_on_currency_changed)
	if not GameData.creature_leveled_up.is_connected(_on_creature_leveled_up):
		GameData.creature_leveled_up.connect(_on_creature_leveled_up)
	if not GameData.team_changed.is_connected(_on_team_changed):
		GameData.team_changed.connect(_on_team_changed)
	if not GameData.roster_changed.is_connected(_on_roster_changed):
		GameData.roster_changed.connect(_on_roster_changed)
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)


func _disconnect_data_signals() -> void:
	if GameData.currency_changed.is_connected(_on_currency_changed):
		GameData.currency_changed.disconnect(_on_currency_changed)
	if GameData.creature_leveled_up.is_connected(_on_creature_leveled_up):
		GameData.creature_leveled_up.disconnect(_on_creature_leveled_up)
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


func _rebuild_visible_roster() -> void:
	var sk: String = _sort_bar.get_sort_key() if is_instance_valid(_sort_bar) else "new"
	var ef: int = _sort_bar.get_el_filter() if is_instance_valid(_sort_bar) else -1
	_visible_roster = GameData.sorted_roster(sk, ef)
	if _visible_roster.is_empty():
		hero_idx = 0
		if GameData.get_by_uid(_selected_uid).is_empty():
			_selected_uid = int(GameData.roster[0]["uid"]) if not GameData.roster.is_empty() else -1
		return
	var found_idx: int = _find_uid_in(_visible_roster, _selected_uid)
	if found_idx >= 0:
		hero_idx = found_idx
	else:
		hero_idx = 0
		_selected_uid = int(_visible_roster[0]["uid"])


func _find_uid_in(arr: Array, uid: int) -> int:
	if uid < 0:
		return -1
	for i in range(arr.size()):
		if int(arr[i]["uid"]) == uid:
			return i
	return -1


func _current_hero() -> Dictionary:
	if not _visible_roster.is_empty():
		hero_idx = clampi(hero_idx, 0, _visible_roster.size() - 1)
		_selected_uid = int(_visible_roster[hero_idx]["uid"])
		return _visible_roster[hero_idx]
	if _selected_uid >= 0:
		var found: Dictionary = GameData.get_by_uid(_selected_uid)
		if not found.is_empty():
			return found
	if not GameData.roster.is_empty():
		_selected_uid = int(GameData.roster[0]["uid"])
		return GameData.roster[0]
	return {}


func _apply_dirty_updates() -> void:
	var flags: int = _dirty_flags
	_dirty_flags = DIRTY_NONE
	if flags == DIRTY_NONE:
		return
	if GameData.roster.is_empty():
		_visible_roster.clear()
		_selected_uid = -1
		hero_idx = 0
		_hero_panel.visible = false
		_apply_team_update()
		_apply_roster_update()
		return
	_hero_panel.visible = true
	if (flags & DIRTY_ROSTER) != 0 or _visible_roster.is_empty():
		_rebuild_visible_roster()
	if (flags & DIRTY_ROSTER) != 0:
		_apply_roster_update()
	if (flags & DIRTY_HERO) != 0:
		_apply_hero_update()
		_sync_card_selection()
		_flush_pending_happy()
	if (flags & DIRTY_TEAM) != 0:
		_apply_team_update()
		if (flags & DIRTY_HERO) == 0:
			var cur_p: Dictionary = _current_hero()
			if not cur_p.is_empty():
				_hero_panel.update_team_and_release(cur_p)
				_hero_panel.refresh_ascend_entry(cur_p)
		if (flags & DIRTY_ROSTER) == 0:
			_sync_card_team_marks()
	if (flags & DIRTY_CUSTARD) != 0 and (flags & DIRTY_HERO) == 0:
		_hero_panel.update_currencies()
	if is_instance_valid(_mutate_dialog) and _mutate_dialog.visible:
		_mutate_dialog.refresh_state()


func _apply_hero_update() -> void:
	var p: Dictionary = _current_hero()
	if p.is_empty():
		return
	var total: int = _visible_roster.size() if not _visible_roster.is_empty() else 1
	var idx: int = hero_idx if not _visible_roster.is_empty() else 0
	_hero_panel.bind(p, idx, total, show_art_mode)


func _apply_team_update() -> void:
	var t_units: Array = GameData.team_units()
	_team_title.text = "Команда (%d/%d)" % [t_units.size(), GameData.TEAM_SIZE]
	_update_team_power()
	for slot_i in range(_team_slots.size()):
		if slot_i < t_units.size():
			var tu: Dictionary = t_units[slot_i]
			_team_slots[slot_i].bind(slot_i, tu, slot_i > 0, slot_i < t_units.size() - 1)
		else:
			_team_slots[slot_i].bind(slot_i, {}, false, false)


func _update_team_power() -> void:
	if is_instance_valid(_team_power_lbl):
		_team_power_lbl.text = "Сила команды %s" % CurrencyRow.format_amount(GameData.team_power())


func _apply_roster_update() -> void:
	var visible_cnt: int = _visible_roster.size()
	var total_cnt: int = GameData.roster.size()
	var is_filtered: bool = is_instance_valid(_sort_bar) and _sort_bar.get_el_filter() >= 0
	_roster_count_lbl.text = (
		"%d / %d" % [visible_cnt, total_cnt] if is_filtered else str(total_cnt)
	)
	_empty_filter_box.visible = visible_cnt == 0 and total_cnt > 0
	_roster_grid.visible = visible_cnt > 0

	while _card_pool.size() < visible_cnt:
		var card: CreatureCard = CREATURE_CARD_SCENE.instantiate() as CreatureCard
		card.set_compact(_compact)
		card.card_pressed.connect(_on_creature_selected)
		_roster_grid.add_child(card)
		_card_pool.append(card)
	for i in range(_card_pool.size()):
		var card: CreatureCard = _card_pool[i]
		if i < visible_cnt:
			var u: Dictionary = _visible_roster[i]
			card.visible = true
			card.bind(u)
			card.set_selected(int(u["uid"]) == _selected_uid)
		else:
			card.visible = false
			card.uid = -1
			card.set_selected(false)


func _sync_card_selection() -> void:
	var visible_cnt: int = _visible_roster.size()
	for i in range(mini(visible_cnt, _card_pool.size())):
		var card: CreatureCard = _card_pool[i]
		card.set_selected(card.uid == _selected_uid)


func _sync_card_team_marks() -> void:
	var visible_cnt: int = _visible_roster.size()
	for i in range(mini(visible_cnt, _card_pool.size())):
		var card: CreatureCard = _card_pool[i]
		if card.visible and card.uid >= 0:
			var team_idx: int = GameData.team.find(card.uid)
			card.set_in_team(team_idx >= 0, team_idx + 1 if team_idx >= 0 else 0)


func _apply_compact_state() -> void:
	_hero_panel.set_compact(_compact)
	_yard.set_compact(_compact)
	_team_hint.visible = not _compact
	_sort_bar.set_compact(_compact)
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_clear_filter_btn.custom_minimum_size = Vector2(148.0, btn_h)
	for slot in _team_slots:
		slot.set_compact(_compact)
	for card in _card_pool:
		card.set_compact(_compact)
	_mutate_dialog.set_compact(_compact)
	_rename_dialog.set_compact(_compact)
	_postcard_dialog.set_compact(_compact)
	_ascend_overlay.set_compact(_compact)
	_configure_release_dialog()
	_update_grid_columns()


func _update_grid_columns() -> void:
	var vp_w: float = get_viewport_rect().size.x
	var avail_w: float = vp_w if vp_w > 0.0 else size.x
	var safe_w: float = avail_w - float(UiWindow.safe_margins.x + UiWindow.safe_margins.z) - 48.0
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
	var tile_w: float = (
		CreatureCard.MIN_SIZE_COMPACT.x if _compact else CreatureCard.MIN_SIZE_NORMAL.x
	) + 12.0
	var cols: int = clampi(floori(maxf(safe_w, tile_w * 2.0) / tile_w), 2, 8)
	if _roster_grid.columns != cols:
		_roster_grid.columns = cols


func _on_currency_changed(id: String, _value: int) -> void:
	if id in ["custard", "exp", "crystal"]:
		_schedule_partial(DIRTY_CUSTARD)


func _on_creature_leveled_up(uid: int, new_lvl: int) -> void:
	for card: CreatureCard in _card_pool:
		if card.visible and card.uid == uid:
			card.update_level(new_lvl)
			break
	for slot: TeamSlot in _team_slots:
		if slot.uid == uid:
			slot.update_level(new_lvl)
			_update_team_power()
			break


func _on_team_changed() -> void:
	_schedule_partial(DIRTY_TEAM)


func _on_roster_changed() -> void:
	_schedule_partial(DIRTY_ROSTER | DIRTY_HERO | DIRTY_TEAM | DIRTY_CUSTARD)


func _on_progress_reset() -> void:
	hero_idx = 0
	_selected_uid = -1
	show_art_mode = false
	_pending_release_uid = -1
	_pending_happy_uid = -1
	_celebrate_close_uid = -1
	_close_all_overlays()
	if is_instance_valid(_hero_panel):
		_hero_panel.reset_visual_cache()
	_schedule_partial(DIRTY_ALL)


func _on_sort_filter_changed(_sort_key: String, _el_filter: int) -> void:
	_schedule_partial(DIRTY_ROSTER | DIRTY_HERO)


func _on_clear_filter_pressed() -> void:
	var sk: String = _sort_bar.get_sort_key()
	_sort_bar.set_state(sk, -1)
	if _sort_bar.persist:
		Settings.set_value("home_filter", -1)
	_schedule_partial(DIRTY_ROSTER | DIRTY_HERO)


func _on_hero_browse(dir: int) -> void:
	handle_browse(dir)


func _on_creature_selected(uid: int) -> void:
	select_uid(uid)


func _on_mutate_requested(uid: int) -> void:
	open_mutate_dialog(uid)


func _on_rename_requested(uid: int) -> void:
	open_rename_dialog(uid)


func _on_dialog_mutated(uid: int, new_name: String) -> void:
	if uid == _selected_uid:
		_pending_happy_uid = uid
		_celebrate_close_uid = uid
		if (_dirty_flags & DIRTY_HERO) == 0:
			_flush_pending_happy()
		if is_instance_valid(fx) and not new_name.is_empty():
			var center: Vector2 = _hero_panel.get_showcase_center()
			fx.burst(center, Color("#a855f7"), 30, 240.0)
			fx.pop_text(center + Vector2(0.0, -40.0), new_name, Color("#a8ff60"), true)


func _on_mutate_dialog_closed() -> void:
	if _celebrate_close_uid == _selected_uid and _celebrate_close_uid >= 0:
		_celebrate_close_uid = -1
		if is_instance_valid(hero_view):
			hero_view.play("happy")
	else:
		_celebrate_close_uid = -1


func _flush_pending_happy() -> void:
	if _pending_happy_uid < 0:
		return
	var uid: int = _pending_happy_uid
	_pending_happy_uid = -1
	if uid == _selected_uid and is_instance_valid(hero_view):
		hero_view.play("happy")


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
	var origin: Vector2 = (
		_hero_panel.get_showcase_center()
		if is_instance_valid(_hero_panel)
		else get_viewport_rect().size * 0.5
	)
	var target: Dictionary = GameData.get_by_uid(uid)
	var expected_custard: int = (
		int(GameData.release_refund(target).get("custard", 0)) if not target.is_empty() else 0
	)
	UiFx.reserve_custard_flight(expected_custard)
	var got: Dictionary = GameData.release(uid)
	if got.is_empty():
		UiFx.cancel_reserved_custard_flight()
	else:
		UiFx.fly_reward(origin, got)


func _on_release_canceled() -> void:
	_pending_release_uid = -1
