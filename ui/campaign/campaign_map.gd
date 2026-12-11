class_name CampaignMap
extends Control
## The Поход chapter map screen: painted chapter backdrop (or night sky for chapters 9-12),
## readability gradient scrim, ornate gold chapter ribbon with chapter-browsing arrows and
## progress badge, winding 20-stage path, bottom-left idle ChestButton, and right StageCard.

signal fight_pressed
signal chest_pressed
signal change_team_pressed
signal chapter_changed(chapter: int)

const NARROW_WIDTH_PX: float = 920.0
## Closest existing paintings for chapters 9-12 until dedicated art arrives in AFK-5.
const FALLBACK_BACKDROPS: Dictionary = {
	9: "res://assets/afk/chapters/ch02.jpg",
	10: "res://assets/afk/chapters/ch05.jpg",
	11: "res://assets/afk/chapters/ch04.jpg",
	12: "res://assets/afk/chapters/ch08.jpg",
}

static var _bg_cache: Dictionary = {}

var _compact: bool = false
var _narrow: bool = false
var _viewed_chapter: int = 1
var _external_backdrop: bool = false

@onready var path_view: CampaignPath = %CampaignPath
@onready var chest_button: ChestButton = %ChestButton
@onready var stage_card: StageCard = %StageCard
@onready var _backdrop: TextureRect = $Backdrop
@onready var _scrim: Control = $Scrim
@onready var _pad: MarginContainer = $Pad
@onready var _main_vbox: VBoxContainer = $Pad/MainVBox
@onready var _top_strip: HBoxContainer = $Pad/MainVBox/TopStrip
@onready var _map_col: VBoxContainer = $Pad/MainVBox/BodySplit/MapCol
@onready var _left_spacer: Control = $Pad/MainVBox/TopStrip/LeftSpacer
@onready var _prev_btn: Button = %PrevChapterBtn
@onready var _ribbon: CampaignRibbon = %ChapterRibbon
@onready var _next_btn: Button = %NextChapterBtn
@onready var _prog_icon: TextureRect = %ProgressIcon
@onready var _prog_lbl: Label = %ProgressLabel


func _ready() -> void:
	_prev_btn.icon = UltButton.sized_icon(UiIcons.get_icon("arrow_left"), 22)
	_next_btn.icon = UltButton.sized_icon(UiIcons.get_icon("arrow_right"), 22)
	var kit_star: Texture2D = UiKit.tex("star_full")
	_prog_icon.texture = kit_star if kit_star != null else UiIcons.get_icon("star")
	_ribbon.set_piece("ribbon")
	_prev_btn.pressed.connect(_on_prev_chapter)
	_next_btn.pressed.connect(_on_next_chapter)
	path_view.current_stage_tapped.connect(_on_current_tapped)
	chest_button.pressed.connect(func() -> void: chest_pressed.emit())
	stage_card.fight_pressed.connect(func() -> void: fight_pressed.emit())
	stage_card.change_team_pressed.connect(func() -> void: change_team_pressed.emit())
	stage_card.jump_to_current_pressed.connect(_jump_to_current_chapter)
	_scrim.draw.connect(_draw_scrim)
	resized.connect(_on_resized)
	_apply_compact()
	_jump_to_current_chapter()


func can_start_fight() -> bool:
	return is_instance_valid(stage_card) and stage_card.can_start_fight()


func get_viewed_chapter() -> int:
	return _viewed_chapter


func set_external_backdrop(on: bool) -> void:
	_external_backdrop = on
	if is_node_ready():
		_apply_backdrop(_viewed_chapter)


## Painted backdrop path for any chapter 1..12 (uses closest existing chapter art for 9..12).
static func backdrop_path_for(chapter: int) -> String:
	var ch: int = clampi(chapter, 1, CampaignRules.CHAPTERS)
	var path: String = CampaignRules.chapter_backdrop(ch)
	if not path.is_empty():
		return path
	return str(FALLBACK_BACKDROPS.get(ch, "res://assets/afk/chapters/ch08.jpg"))


static func load_backdrop_texture(chapter: int) -> Texture2D:
	var path: String = backdrop_path_for(chapter)
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = _bg_cache.get(path, null) as Texture2D
	if tex == null:
		tex = load(path) as Texture2D
		if tex != null:
			_bg_cache[path] = tex
	return tex


static func backdrop_modulate(chapter: int, night: bool) -> Color:
	var is_dark_ch: bool = chapter in [9, 11]
	if night:
		return Color(0.62, 0.64, 0.84, 1.0) if is_dark_ch else Color(0.76, 0.78, 0.92, 1.0)
	return Color(0.80, 0.80, 0.94, 1.0) if is_dark_ch else Color.WHITE


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	if is_node_ready():
		_apply_compact()
		refresh()


func show_chapter(chapter: int) -> void:
	var max_ch: int = _max_unlocked_chapter()
	_viewed_chapter = clampi(chapter, 1, max_ch)
	refresh()


func jump_to_current() -> void:
	_viewed_chapter = _max_unlocked_chapter()
	refresh()


func refresh() -> void:
	if not is_node_ready():
		return
	var max_ch: int = _max_unlocked_chapter()
	_viewed_chapter = clampi(_viewed_chapter, 1, max_ch)
	var cleared: int = GameData.campaign_cleared()
	var done: bool = GameData.campaign_done()
	var ch_name: String = CampaignRules.chapter_name(_viewed_chapter)

	_apply_backdrop(_viewed_chapter)
	_ribbon.set_text("Глава %d · %s" % [_viewed_chapter, ch_name])
	_ribbon.set_tone("gold")

	var ch_first: int = CampaignRules.first_stage_of(_viewed_chapter)
	var ch_done_n: int = clampi(cleared - ch_first, 0, CampaignRules.PER_CHAPTER)
	_prog_lbl.text = (
		"Поход пройден!" if done and _viewed_chapter == CampaignRules.CHAPTERS
		else "%d из %d" % [ch_done_n, CampaignRules.PER_CHAPTER]
	)

	_prev_btn.disabled = _viewed_chapter <= 1
	_next_btn.disabled = _viewed_chapter >= max_ch
	_prev_btn.visible = max_ch > 1
	_next_btn.visible = max_ch > 1

	var team_units: Array = GameData.team_units()
	var leader: Dictionary = team_units[0] if not team_units.is_empty() else {}
	path_view.bind(_viewed_chapter, cleared, leader)
	chest_button.refresh()

	if done:
		stage_card.bind_all_done(team_units)
	elif _viewed_chapter < max_ch:
		stage_card.bind_cleared_chapter(_viewed_chapter, team_units)
	else:
		var next_s: int = GameData.campaign_next()
		stage_card.bind_active(next_s, team_units, GameData.campaign_enemies(next_s))
	_scrim.queue_redraw()


func _max_unlocked_chapter() -> int:
	if GameData.campaign_done():
		return CampaignRules.CHAPTERS
	return CampaignRules.chapter_of(GameData.campaign_next())


func _apply_backdrop(chapter: int) -> void:
	chapter_changed.emit(chapter)
	if _external_backdrop:
		_backdrop.visible = false
		_backdrop.texture = null
		_scrim.visible = false
		return
	_scrim.visible = true
	var tex: Texture2D = load_backdrop_texture(chapter)
	_backdrop.texture = tex
	_backdrop.visible = tex != null
	_backdrop.modulate = backdrop_modulate(chapter, GameData.night_mode)


func _on_prev_chapter() -> void:
	if _viewed_chapter > 1:
		Sfx.play("tab")
		show_chapter(_viewed_chapter - 1)


func _on_next_chapter() -> void:
	if _viewed_chapter < _max_unlocked_chapter():
		Sfx.play("tab")
		show_chapter(_viewed_chapter + 1)


func _jump_to_current_chapter() -> void:
	_viewed_chapter = _max_unlocked_chapter()
	refresh()


func _on_current_tapped() -> void:
	if can_start_fight():
		fight_pressed.emit()


func _on_resized() -> void:
	var want_narrow: bool = _compute_narrow()
	if want_narrow != _narrow:
		_narrow = want_narrow
		_apply_compact()


func _compute_narrow() -> bool:
	if not _compact:
		return false
	var w: float = size.x if size.x > 0.0 else get_viewport_rect().size.x
	return w > 0.0 and w < NARROW_WIDTH_PX


func _apply_compact() -> void:
	_narrow = _compute_narrow()
	var pad_x: int = 6 if _narrow else (8 if _compact else 14)
	var pad_y: int = 4 if _compact else 10
	_pad.add_theme_constant_override("margin_left", pad_x)
	_pad.add_theme_constant_override("margin_right", pad_x)
	_pad.add_theme_constant_override("margin_top", pad_y)
	_pad.add_theme_constant_override("margin_bottom", pad_y)
	var top_inside_map: bool = _compact and not _narrow
	var target_parent: Node = _map_col if top_inside_map else _main_vbox
	if is_instance_valid(_top_strip) and _top_strip.get_parent() != target_parent:
		_top_strip.reparent(target_parent, false)
		target_parent.move_child(_top_strip, 0)
	if is_instance_valid(_left_spacer):
		_left_spacer.visible = not top_inside_map
	var nav_sz: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_prev_btn.custom_minimum_size = Vector2(nav_sz, nav_sz)
	_next_btn.custom_minimum_size = Vector2(nav_sz, nav_sz)
	_ribbon.set_compact(_compact)
	path_view.set_compact(_compact)
	chest_button.set_compact(_compact)
	stage_card.set_compact(_compact)
	stage_card.set_narrow(_narrow)


func _draw_scrim() -> void:
	var w: float = _scrim.size.x
	var h: float = _scrim.size.y
	if w < 10.0 or h < 10.0:
		return
	var top_h: float = minf(110.0, h * 0.24)
	var bot_h: float = minf(180.0, h * 0.36)
	var steps: int = 12
	for i in range(steps):
		var t_top: float = 1.0 - float(i) / float(steps)
		var y0: float = top_h * float(i) / float(steps)
		var y1: float = top_h * float(i + 1) / float(steps)
		_scrim.draw_rect(
			Rect2(0.0, y0, w, y1 - y0 + 0.5),
			Color(0.07, 0.04, 0.16, 0.42 * t_top * t_top), true
		)
		var t_bot: float = float(i + 1) / float(steps)
		var by0: float = h - bot_h + bot_h * float(i) / float(steps)
		var by1: float = h - bot_h + bot_h * float(i + 1) / float(steps)
		_scrim.draw_rect(
			Rect2(0.0, by0, w, by1 - by0 + 0.5),
			Color(0.07, 0.04, 0.16, 0.54 * t_bot * t_bot), true
		)
