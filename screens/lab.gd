extends ScreenBase
## Портал призыва (tab id "summon"): painted alchemy room with rotating additive rune portal,
## «Обычный призыв» / «Звёздный призыв» banners, pity counter, scroll + crystal balance,
## «Шансы» modal, «Купить свиток · 300», gold «Призыв ×1» & «Призыв ×10» buttons,
## RevealOverlay (x1 & inspect) and SummonResults (x10).

signal view_creature_requested(uid: int)

const REVEAL_SCENE: PackedScene = preload("res://ui/reveal_overlay.tscn")
const RESULTS_SCENE: PackedScene = preload("res://ui/summon/summon_results.tscn")
const RATES_SCENE: PackedScene = preload("res://ui/summon/summon_rates_dialog.tscn")
const ACTION_BTN_SCRIPT: GDScript = preload("res://ui/summon/summon_button.gd")

var _kind: String = "normal"
var _banner_group: ButtonGroup
var _balance_row: CurrencyRow
var _btn_x1: SummonActionButton
var _btn_x10: SummonActionButton
var _season_banner: SeasonBanner

var _overlay_layer: CanvasLayer
var _rates_dialog: SummonRatesDialog
var _results: SummonResults
var _reveal: RevealOverlay

@onready var _backdrop: SummonPortalBackdrop = $PortalFrame/Backdrop
@onready var _content_pad: MarginContainer = $PortalFrame/ContentPad
@onready var _main_vbox: VBoxContainer = $PortalFrame/ContentPad/MainVBox
@onready var _normal_tab: Button = $PortalFrame/ContentPad/MainVBox/TopRow/BannerTabs/NormalTabBtn
@onready var _star_tab: Button = $PortalFrame/ContentPad/MainVBox/TopRow/BannerTabs/StarTabBtn
@onready var _balance_box: HBoxContainer = (
	$PortalFrame/ContentPad/MainVBox/TopRow/BalancePlate/BalanceBox
)
@onready var _zero_scroll_box: HBoxContainer = (
	$PortalFrame/ContentPad/MainVBox/TopRow/BalancePlate/BalanceBox/ZeroScrollBox
)
@onready var _zero_scroll_icon: TextureRect = (
	$PortalFrame/ContentPad/MainVBox/TopRow/BalancePlate/BalanceBox/ZeroScrollBox/Icon
)
@onready var _zero_crystal_box: HBoxContainer = (
	$PortalFrame/ContentPad/MainVBox/TopRow/BalancePlate/BalanceBox/ZeroCrystalBox
)
@onready var _zero_crystal_icon: TextureRect = (
	$PortalFrame/ContentPad/MainVBox/TopRow/BalancePlate/BalanceBox/ZeroCrystalBox/Icon
)
@onready var _rates_btn: Button = $PortalFrame/ContentPad/MainVBox/TopRow/RatesBtn
@onready var _info_card: SummonBannerCard = $PortalFrame/ContentPad/MainVBox/StageRow/InfoCard
@onready var _info_vbox: VBoxContainer = (
	$PortalFrame/ContentPad/MainVBox/StageRow/InfoCard/InfoVBox
)
@onready var _banner_icon: TextureRect = (
	$PortalFrame/ContentPad/MainVBox/StageRow/InfoCard/InfoVBox/BannerTitleRow/BannerIcon
)
@onready var _banner_title: Label = (
	$PortalFrame/ContentPad/MainVBox/StageRow/InfoCard/InfoVBox/BannerTitleRow/BannerTitle
)
@onready var _desc_lbl: Label = (
	$PortalFrame/ContentPad/MainVBox/StageRow/InfoCard/InfoVBox/DescLabel
)
@onready var _pity_icon: TextureRect = (
	$PortalFrame/ContentPad/MainVBox/StageRow/InfoCard/InfoVBox/PityRow/PityIcon
)
@onready var _pity_lbl: Label = (
	$PortalFrame/ContentPad/MainVBox/StageRow/InfoCard/InfoVBox/PityRow/PityLabel
)
@onready var _buy_btn: Button = (
	$PortalFrame/ContentPad/MainVBox/StageRow/InfoCard/InfoVBox/BuyScrollBtn
)
@onready var _action_row: HBoxContainer = $PortalFrame/ContentPad/MainVBox/ActionRow


func _ready() -> void:
	screen_id = "summon"
	_setup_controls()
	_build_overlays()
	_connect_signals()
	_apply_compact()
	refresh()


func _exit_tree() -> void:
	if GameData.currency_changed.is_connected(_on_data_changed_currency):
		GameData.currency_changed.disconnect(_on_data_changed_currency)
	if GameData.roster_changed.is_connected(_on_data_changed):
		GameData.roster_changed.disconnect(_on_data_changed)
	if GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.disconnect(_on_progress_reset)
	if GameData.night_mode_changed.is_connected(_on_theme_changed):
		GameData.night_mode_changed.disconnect(_on_theme_changed)


func uses_viewport_height() -> bool:
	return true


func setup_shell(fx_mgr: FXManager, holo: ShaderMaterial) -> void:
	super.setup_shell(fx_mgr, holo)
	if is_instance_valid(_reveal):
		_reveal.holo_mat = holo_mat


func on_show() -> void:
	super.on_show()
	_backdrop.set_animating(true)
	refresh()


func on_hide() -> void:
	super.on_hide()
	_backdrop.set_animating(false)
	if is_instance_valid(_reveal) and _reveal.is_open():
		_reveal.close()
	if is_instance_valid(_results) and _results.is_open():
		_results.close()
	if is_instance_valid(_rates_dialog) and _rates_dialog.is_open():
		_rates_dialog.close()


func on_app_paused() -> void:
	_backdrop.set_animating(false)
	if is_instance_valid(_reveal):
		_reveal.on_app_paused()
	if is_instance_valid(_results):
		_results.on_app_paused()


func on_app_resumed() -> void:
	if _is_shown and visible:
		_backdrop.set_animating(true)
	if is_instance_valid(_reveal):
		_reveal.on_app_resumed()
	if is_instance_valid(_results):
		_results.on_app_resumed()


func handle_back() -> bool:
	if is_instance_valid(_reveal) and _reveal.handle_back():
		return true
	if is_instance_valid(_results) and _results.handle_back():
		return true
	if is_instance_valid(_rates_dialog) and _rates_dialog.handle_back():
		return true
	return false


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func select_banner(kind: String) -> void:
	if not SummonRules.is_kind(kind):
		return
	_kind = kind
	_normal_tab.set_pressed_no_signal(_kind == "normal")
	_star_tab.set_pressed_no_signal(_kind == "star")
	_backdrop.set_banner_kind(_kind)
	refresh()


func current_banner() -> String:
	return _kind


func refresh() -> void:
	if not is_node_ready():
		return
	var is_star: bool = _kind == "star"
	var scroll_id: String = str(SummonRules.CURRENCY[_kind])
	var scroll_amt: int = GameData.currency(scroll_id)
	var crystal_amt: int = GameData.currency("crystal")

	_backdrop.set_banner_kind(_kind)
	_banner_icon.texture = UiIcons.get_icon(scroll_id)
	_banner_title.text = str(SummonRules.KIND_NAMES[_kind])
	_desc_lbl.text = "Эпические и выше" if is_star else "Все редкости"

	var left: int = GameData.pity_left(_kind)
	_pity_icon.texture = UiIcons.rarity(5 if is_star else 4)
	_pity_lbl.text = (
		"Высшая лега не позже чем через %d" % left if is_star
		else "Легендарный не позже чем через %d" % left
	)

	var bal: Dictionary = {}
	if scroll_amt > 0:
		bal[scroll_id] = scroll_amt
	if crystal_amt > 0:
		bal["crystal"] = crystal_amt
	_balance_row.set_amounts(bal)
	_balance_row.visible = not bal.is_empty()
	_zero_scroll_icon.texture = UiIcons.get_icon(scroll_id)
	_zero_scroll_box.visible = scroll_amt <= 0
	_zero_crystal_box.visible = crystal_amt <= 0

	_buy_btn.visible = not is_star
	var price_s: String = CurrencyRow.format_amount(AfkRules.CRYSTALS_PER_SCROLL)
	_buy_btn.text = "Купить свиток · %s" % price_s
	_buy_btn.disabled = crystal_amt < AfkRules.CRYSTALS_PER_SCROLL

	_btn_x1.setup("Призыв ×1", GameData.summon_cost(_kind, 1), is_star)
	_btn_x1.disabled = not GameData.can_summon(_kind, 1)
	_btn_x10.setup("Призыв ×10", GameData.summon_cost(_kind, 10), is_star)
	_btn_x10.disabled = not GameData.can_summon(_kind, 10)
	_season_banner.set_allowed(not is_star)
	_info_card.set_banner(_kind, Season.current())


func show_reveal(pet: Dictionary, instant: bool = false) -> void:
	if not is_instance_valid(_reveal) or pet.is_empty():
		return
	_reveal.set_compact(_compact)
	_reveal.show_summon(pet, _kind, 1, instant, false)


func get_reveal_overlay() -> RevealOverlay:
	return _reveal


func get_results_overlay() -> SummonResults:
	return _results


func get_rates_dialog() -> SummonRatesDialog:
	return _rates_dialog


func get_summon_button(count: int) -> SummonActionButton:
	return _btn_x10 if count >= 10 else _btn_x1


func _setup_controls() -> void:
	_normal_tab.icon = UltButton.sized_icon(UiIcons.get_icon("scroll"), 22)
	_star_tab.icon = UltButton.sized_icon(UiIcons.get_icon("star_scroll"), 22)
	_rates_btn.icon = UltButton.sized_icon(UiIcons.get_icon("info"), 20)
	_buy_btn.icon = UltButton.sized_icon(UiIcons.get_icon("crystal"), 20)
	_zero_crystal_icon.texture = UiIcons.get_icon("crystal")

	_banner_group = ButtonGroup.new()
	_normal_tab.button_group = _banner_group
	_star_tab.button_group = _banner_group
	_normal_tab.set_pressed_no_signal(true)

	_balance_row = CurrencyRow.new()
	_balance_row.name = "BalanceRow"
	_balance_box.add_child(_balance_row)
	_balance_box.move_child(_balance_row, 0)

	_season_banner = SeasonBanner.new()
	_season_banner.name = "SeasonBanner"
	_info_vbox.add_child(_season_banner)
	_info_vbox.move_child(_season_banner, 3)

	_btn_x1 = ACTION_BTN_SCRIPT.new() as SummonActionButton
	_btn_x1.name = "Summon1Btn"
	_btn_x1.tooltip_text = "Призвать одного питомца"
	_action_row.add_child(_btn_x1)

	_btn_x10 = ACTION_BTN_SCRIPT.new() as SummonActionButton
	_btn_x10.name = "Summon10Btn"
	_btn_x10.tooltip_text = "Призвать десять питомцев (гарантия от Эпической)"
	_action_row.add_child(_btn_x10)

	CoachTarget.tag(_btn_x10, "summon")


func _build_overlays() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "SummonOverlays"
	_overlay_layer.layer = 20
	add_child(_overlay_layer)

	_rates_dialog = RATES_SCENE.instantiate() as SummonRatesDialog
	_overlay_layer.add_child(_rates_dialog)

	_results = RESULTS_SCENE.instantiate() as SummonResults
	_results.card_pressed.connect(_on_result_card_pressed)
	_results.summon_again_requested.connect(_perform_summon)
	_overlay_layer.add_child(_results)

	_reveal = REVEAL_SCENE.instantiate() as RevealOverlay
	_reveal.holo_mat = holo_mat
	_reveal.view_creature_requested.connect(_on_view_creature_requested)
	_reveal.summon_again_requested.connect(_perform_summon)
	_overlay_layer.add_child(_reveal)


func _connect_signals() -> void:
	_normal_tab.toggled.connect(_on_normal_toggled)
	_star_tab.toggled.connect(_on_star_toggled)
	_rates_btn.pressed.connect(_on_rates_pressed)
	_buy_btn.pressed.connect(_on_buy_scroll_pressed)
	_btn_x1.pressed.connect(_perform_summon_current.bind(1))
	_btn_x10.pressed.connect(_perform_summon_current.bind(10))

	if not GameData.currency_changed.is_connected(_on_data_changed_currency):
		GameData.currency_changed.connect(_on_data_changed_currency)
	if not GameData.roster_changed.is_connected(_on_data_changed):
		GameData.roster_changed.connect(_on_data_changed)
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)
	if not GameData.night_mode_changed.is_connected(_on_theme_changed):
		GameData.night_mode_changed.connect(_on_theme_changed)


func _perform_summon_current(count: int) -> void:
	_perform_summon(_kind, count)


func _perform_summon(kind: String, count: int) -> void:
	if not GameData.can_summon(kind, count):
		refresh()
		return
	var pets: Array[Dictionary] = GameData.summon(kind, count)
	if pets.is_empty():
		refresh()
		return
	_backdrop.pulse_portal()
	refresh()
	if count >= 10 and pets.size() > 1:
		if is_instance_valid(_reveal) and _reveal.is_open():
			_reveal.close()
		_results.set_compact(_compact)
		_results.show_results(pets, kind, false)
	else:
		_reveal.set_compact(_compact)
		_reveal.show_summon(pets[0], kind, 1, false, true)


func _on_result_card_pressed(pet: Dictionary) -> void:
	if pet.is_empty():
		return
	_reveal.set_compact(_compact)
	_reveal.show_summon(pet, _kind, 1, true, false)


func _on_view_creature_requested(uid: int) -> void:
	if is_instance_valid(_results) and _results.is_open():
		_results.close()
	view_creature_requested.emit(uid)


func _on_normal_toggled(on: bool) -> void:
	if on and _kind != "normal":
		select_banner("normal")


func _on_star_toggled(on: bool) -> void:
	if on and _kind != "star":
		select_banner("star")


func _on_rates_pressed() -> void:
	_rates_dialog.set_compact(_compact)
	_rates_dialog.open_rates(_kind)


func _on_buy_scroll_pressed() -> void:
	if GameData.buy_scrolls(1):
		Sfx.play("tap")
		refresh()


func _on_data_changed_currency(_id: String, _val: int) -> void:
	request_refresh()


func _on_data_changed() -> void:
	request_refresh()


func _on_progress_reset() -> void:
	_kind = "normal"
	if is_node_ready():
		_normal_tab.set_pressed_no_signal(true)
		_star_tab.set_pressed_no_signal(false)
	request_refresh()


func _on_theme_changed(_is_night: bool) -> void:
	if is_instance_valid(_backdrop):
		_backdrop.queue_redraw()


func _apply_compact() -> void:
	if not is_node_ready():
		return
	var bh: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_normal_tab.custom_minimum_size = Vector2(174.0 if _compact else 196.0, bh)
	_star_tab.custom_minimum_size = Vector2(174.0 if _compact else 196.0, bh)
	_rates_btn.custom_minimum_size = Vector2(108.0 if _compact else 118.0, bh)
	_buy_btn.custom_minimum_size = Vector2(0.0, bh)
	_info_card.custom_minimum_size = Vector2(308.0 if _compact else 368.0, 0.0)
	_info_card.set_compact(_compact)
	_info_vbox.add_theme_constant_override("separation", 5 if _compact else 10)
	_main_vbox.add_theme_constant_override("separation", 6 if _compact else 12)
	var px: int = 12 if _compact else 20
	var py: int = 6 if _compact else 14
	_content_pad.add_theme_constant_override("margin_left", px)
	_content_pad.add_theme_constant_override("margin_right", px)
	_content_pad.add_theme_constant_override("margin_top", py)
	_content_pad.add_theme_constant_override("margin_bottom", py)
	_balance_row.set_icon_px(18.0 if _compact else 22.0)
	_balance_row.set_short(_compact)
	_btn_x1.set_compact(_compact)
	_btn_x10.set_compact(_compact)
	_season_banner.set_compact(_compact)
	_backdrop.set_compact(_compact)
	_backdrop.set_center_ratio(Vector2(0.68, 0.50) if _compact else Vector2(0.64, 0.48))
	if is_instance_valid(_rates_dialog):
		_rates_dialog.set_compact(_compact)
	if is_instance_valid(_results):
		_results.set_compact(_compact)
	if is_instance_valid(_reveal):
		_reveal.set_compact(_compact)
