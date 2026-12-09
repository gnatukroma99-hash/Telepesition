class_name GoalsBookPanel
extends VBoxContainer
## AFK-2 Пузипедия on 60 species (55 element combinations + 5 Supreme Legends) + 10 mutations +
## 7 colours = 77 entries. Fixed progress & milestones header above a finger-scrollable grid.
## Lazy portrait baking runs only for visible cells.

signal milestone_claim_requested(origin: Vector2)
signal cell_selected(cell: BookCell)

const CELL: PackedScene = preload("res://ui/goals/book_cell.tscn")

var cells: Array[BookCell] = []
var hybrid_cells: Array[BookCell] = []
var supreme_cells: Array[BookCell] = []
var claim_button: Button
var table: GridContainer
var supreme_grid: GridContainer
var scroll: ScrollContainer
var reward_line: CurrencyRow

var _compact: bool = false
var _count: Label
var _species_counter: Label
var _mut_counter: Label
var _var_counter: Label
var _progress: ProgressBar
var _next: Label
var _track: Array[Label] = []
var _header_row: HBoxContainer
var _counters_row: HBoxContainer
var _scroll_content: VBoxContainer
var _sup_title: Label
var _hyb_title: Label
var _mut_title: Label
var _var_title: Label
var _mut_grid: GridContainer
var _var_grid: GridContainer
var _mutations: Array[Label] = []
var _variants: Array[Label] = []
var _swatches: Array[TextureRect] = []
var _lazy: Timer
var _variant_pending: Array[bool] = []


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_header()
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.scroll_deadzone = 12
	add_child(scroll)
	_scroll_content = GoalsUi.column(scroll, 12)
	_build_supremes_section()
	_build_hybrids_section()
	_build_extras()
	_lazy = Timer.new()
	_lazy.wait_time = 0.05
	_lazy.timeout.connect(_bake_next_visible)
	add_child(_lazy)
	visibility_changed.connect(_schedule_bakes)
	scroll.get_v_scroll_bar().value_changed.connect(_scroll_changed)
	scroll.resized.connect(_on_scroll_resized)
	resized.connect(_fit_columns)


func refresh() -> void:
	var counts: Dictionary = SpeciesInfo.category_counts()
	var n: int = int(counts["total"])
	var sp_n: int = int(counts["species"])
	var mut_n: int = int(counts["mutations"])
	var var_n: int = int(counts["variants"])

	_count.text = "Открыто %d из %d · %d %%" % [n, CollectionBook.TOTAL, CollectionBook.percent(n)]
	_species_counter.text = "Виды %d / %d" % [sp_n, CollectionBook.SPECIES_COUNT]
	_mut_counter.text = "Мутации %d / %d" % [mut_n, CollectionBook.MUTATION_COUNT]
	_var_counter.text = "Окрасы %d / %d" % [var_n, CollectionBook.VARIANT_COUNT]
	_progress.value = n

	var claimed: int = GameData.milestones_claimed()
	var reward: Dictionary = CollectionBook.milestone_reward(claimed + 1)
	_next.text = "За " + RuPlural.count(int(reward["at"]), "открытие", "открытия", "открытий")
	if claimed >= CollectionBook.MILESTONE_COUNT:
		_next.text = "Все награды получены"
	reward_line.visible = claimed < CollectionBook.MILESTONE_COUNT
	reward_line.set_reward(GameData.resolve_reward(reward))
	claim_button.visible = GameData.milestones_ready() > 0
	claim_button.disabled = not claim_button.visible

	for i in _track.size():
		_track[i].theme_type_variation = &"GoldLabel" if n >= (i + 1) * 10 else &"DimLabel"
		_track[i].text = str((i + 1) * 10)
		_track[i].modulate.a = 1.0 if i >= claimed else 0.5

	var sup_found: int = 0
	for cell in supreme_cells:
		var found: bool = GameData.collection_has(cell.entry_id)
		if found:
			sup_found += 1
		cell.bind_species(cell.entry_id, found, 4 if found else -1)
	_sup_title.text = "Высшие леги · %d / %d" % [sup_found, CollectionBook.SUPREME_COUNT]

	var hyb_found: int = 0
	for cell in hybrid_cells:
		var found: bool = GameData.collection_has(cell.entry_id)
		if found:
			hyb_found += 1
		var tier: int = GameData.combo_tier(cell.combo_key) if found else -1
		cell.bind_species(cell.entry_id, found, tier)
	_hyb_title.text = "Виды стихий · %d / %d" % [hyb_found, CollectionBook.COMBO_COUNT]

	_mut_title.text = "Мутации · %d / %d" % [mut_n, CollectionBook.MUTATION_COUNT]
	_var_title.text = "Окрасы · %d / %d" % [var_n, CollectionBook.VARIANT_COUNT]
	_refresh_extras()
	_fit_columns()
	_schedule_bakes()


func set_compact(on: bool) -> void:
	_compact = on
	if not is_node_ready():
		return
	add_theme_constant_override("separation", 6 if on else 10)
	claim_button.custom_minimum_size.y = 56.0 if on else 48.0
	reward_line.set_icon_px(18.0 if on else 22.0)
	reward_line.set_short(on or Platform.is_phone())
	_header_row.add_theme_constant_override("separation", 10 if on else 16)
	_counters_row.add_theme_constant_override("separation", 8 if on else 14)
	_fit_columns()


func _build_header() -> void:
	var panel: PanelContainer = GoalsUi.panel(self, &"InnerPanel")
	var vbox: VBoxContainer = GoalsUi.column(panel, 6)

	var top_line: HBoxContainer = GoalsUi.row(vbox, 12)
	_count = GoalsUi.label(top_line, "", &"SubtitleLabel")
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_counters_row = GoalsUi.row(top_line, 12)
	_counters_row.size_flags_horizontal = Control.SIZE_SHRINK_END
	_species_counter = GoalsUi.label(_counters_row, "Виды 0 / 60", &"GoldLabel")
	_mut_counter = GoalsUi.label(_counters_row, "Мутации 0 / 10", &"ChipLabel")
	_var_counter = GoalsUi.label(_counters_row, "Окрасы 0 / 7", &"ChipLabel")

	_header_row = GoalsUi.row(vbox, 14)
	var info: VBoxContainer = GoalsUi.column(_header_row, 2)
	_progress = GoalsUi.bar(info)
	_progress.max_value = CollectionBook.TOTAL
	var track: HBoxContainer = GoalsUi.row(info, 4)
	for i in CollectionBook.MILESTONE_COUNT:
		var point: Label = GoalsUi.label(track, str((i + 1) * 10))
		point.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_track.append(point)
	var reward_info: VBoxContainer = GoalsUi.column(_header_row, 2)
	reward_info.size_flags_horizontal = Control.SIZE_SHRINK_END
	_next = GoalsUi.label(reward_info, "", &"DimLabel")
	reward_line = GoalsUi.reward(reward_info)
	claim_button = GoalsUi.button(_header_row, "Забрать награду")
	claim_button.pressed.connect(_claim)


func _build_supremes_section() -> void:
	var panel: PanelContainer = GoalsUi.panel(_scroll_content, &"CardPanelR4")
	var col: VBoxContainer = GoalsUi.column(panel, 6)
	var hdr: HBoxContainer = GoalsUi.row(col, 6)
	GoalsUi.icon(hdr, UiIcons.get_icon("crown"), 22.0)
	_sup_title = GoalsUi.label(hdr, "Высшие леги · 0 / 5", &"GoldLabel")

	var sup_center := CenterContainer.new()
	sup_center.mouse_filter = Control.MOUSE_FILTER_PASS
	sup_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(sup_center)

	supreme_grid = GridContainer.new()
	supreme_grid.name = "SupremeGrid"
	supreme_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	supreme_grid.columns = CollectionBook.SUPREME_COUNT
	supreme_grid.add_theme_constant_override("h_separation", 10)
	supreme_grid.add_theme_constant_override("v_separation", 8)
	sup_center.add_child(supreme_grid)

	for sup_key: String in CollectionBook.supreme_keys():
		var cell: BookCell = CELL.instantiate() as BookCell
		cell.entry_id = CollectionBook.supreme_entry(sup_key)
		cell.combo_key = SpeciesInfo.combo_key_of(cell.entry_id)
		cell.supreme_key = sup_key
		cell.is_supreme_species = true
		cell.supreme = true
		cell.name = "Supreme_" + sup_key
		supreme_grid.add_child(cell)
		cell.pressed.connect(_select.bind(cell))
		supreme_cells.append(cell)


func _build_hybrids_section() -> void:
	var panel: PanelContainer = GoalsUi.panel(_scroll_content, &"ShowcasePanel")
	var col: VBoxContainer = GoalsUi.column(panel, 6)
	var hdr: HBoxContainer = GoalsUi.row(col, 8)
	_hyb_title = GoalsUi.label(hdr, "Виды стихий · 0 / 55", &"SubtitleLabel")
	_hyb_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tip: Label = GoalsUi.label(hdr, "Нажми на портрет", &"DimLabel")
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	table = GridContainer.new()
	table.name = "SpeciesGrid"
	table.mouse_filter = Control.MOUSE_FILTER_PASS
	table.columns = 11
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_theme_constant_override("h_separation", 6)
	table.add_theme_constant_override("v_separation", 6)
	col.add_child(table)

	for key: String in CollectionBook.combo_keys():
		var cell: BookCell = CELL.instantiate() as BookCell
		cell.entry_id = CollectionBook.combo_entry(key)
		cell.combo_key = key
		cell.name = "Pair_" + key
		table.add_child(cell)
		cell.pressed.connect(_select.bind(cell))
		hybrid_cells.append(cell)

	# Visual top-to-bottom order (5 Supreme Legends + 55 hybrids = 60 species) so cells[0] is
	# always visible at scroll_vertical == 0 for touch-scroll and gamepad entry.
	cells.clear()
	cells.append_array(supreme_cells)
	cells.append_array(hybrid_cells)


func _build_extras() -> void:
	_mut_title = GoalsUi.label(_scroll_content, "Мутации · 0 / 10", &"SubtitleLabel")
	_mut_grid = _extra_grid(_scroll_content)
	for _mutation: Dictionary in GameData.MUTATIONS:
		var chip: PanelContainer = GoalsUi.panel(_mut_grid, &"ChipPanel", true)
		var label: Label = GoalsUi.label(chip, "")
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_mutations.append(label)

	_var_title = GoalsUi.label(_scroll_content, "Окрасы · 0 / 7", &"SubtitleLabel")
	_var_grid = _extra_grid(_scroll_content)
	for _i in CollectionBook.VARIANT_COUNT:
		var panel: PanelContainer = GoalsUi.panel(_var_grid, &"InnerPanel", true)
		var sample: VBoxContainer = GoalsUi.column(panel, 4)
		var portrait: TextureRect = GoalsUi.icon(sample, null, 48.0)
		portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_swatches.append(portrait)
		var label: Label = GoalsUi.label(sample, "")
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_variants.append(label)
		_variant_pending.append(true)


func _extra_grid(parent: Node) -> GridContainer:
	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	return grid


func _refresh_extras() -> void:
	for i in _mutations.size():
		var m: Dictionary = GameData.MUTATIONS[i]
		var known: bool = GameData.collection_has(CollectionBook.mutation_entry(str(m["id"])))
		var effect: String = str(m["d"]).replace("HP", "Здоровье")
		_mutations[i].text = "%s\n%s" % [m["n"], effect] if known else "?  Неизвестная мутация"
		_mutations[i].theme_type_variation = &"GoldLabel" if known else &"DimLabel"
	for i in _variants.size():
		var known: bool = GameData.collection_has(CollectionBook.variant_entry(i))
		_variants[i].text = str(GameData.VARIANTS[i]["n"]) if known else "?"
		_variants[i].theme_type_variation = &"GoldLabel" if known else &"DimLabel"
		_swatches[i].material = null if known else BookCell._silhouette_material()
		_variant_pending[i] = true


func _on_scroll_resized() -> void:
	_fit_columns()
	_schedule_bakes()


func _fit_columns() -> void:
	if not is_instance_valid(table) or not is_instance_valid(scroll):
		return
	var avail_w: float = scroll.size.x if scroll.size.x > 80.0 else size.x
	if avail_w <= 80.0:
		avail_w = 780.0
	var inner_w: float = maxf(240.0, avail_w - 44.0)
	var gap: float = 6.0 if _compact else 8.0
	var target_px: float = 66.0 if _compact else 78.0
	var cols: int = clampi(int(floor((inner_w + gap) / (target_px + gap))), 4, 14)
	var cell_px: float = clampf(
		floorf((inner_w - gap * float(cols - 1)) / float(cols)),
		56.0, 92.0
	)
	if table.columns != cols:
		table.columns = cols
	table.add_theme_constant_override("h_separation", int(gap))
	table.add_theme_constant_override("v_separation", int(gap))
	for cell in hybrid_cells:
		cell.set_cell_size(cell_px)

	var sup_h: float = 64.0 if _compact else 92.0
	var sup_w: float = minf(124.0 if not _compact else 92.0, floorf((inner_w - 40.0) / 5.0))
	sup_w = maxf(56.0, sup_w)
	for cell in supreme_cells:
		cell.custom_minimum_size = Vector2(sup_w, sup_h)
	_scroll_content.add_theme_constant_override("separation", 8 if _compact else 12)

	var mut_cols: int = 3 if avail_w >= 1020.0 else (2 if avail_w >= 540.0 else 1)
	if _mut_grid.columns != mut_cols:
		_mut_grid.columns = mut_cols
	var swatches: int = 7 if avail_w >= 760.0 else 4
	if _var_grid.columns != swatches:
		_var_grid.columns = swatches


func _schedule_bakes() -> void:
	if not is_instance_valid(_lazy):
		return
	if is_visible_in_tree():
		_lazy.start()
	else:
		_lazy.stop()


func _scroll_changed(_value: float) -> void:
	_schedule_bakes()


func _bake_next_visible() -> void:
	if not is_visible_in_tree():
		_lazy.stop()
		return
	if Portraits.pending_count() > 0:
		return
	var area: Rect2 = scroll.get_global_rect()
	for cell in supreme_cells:
		if cell.needs_portrait() and area.intersects(cell.get_global_rect()):
			cell.bake_visible()
			return
	for cell in hybrid_cells:
		if cell.needs_portrait() and area.intersects(cell.get_global_rect()):
			cell.bake_visible()
			return
	for i in _swatches.size():
		if _variant_pending[i] and area.intersects(_swatches[i].get_global_rect()):
			_variant_pending[i] = false
			Portraits.bind_portrait(_swatches[i], BookSamples.creature("0_9", 1, false, i), 80)
			return
	_lazy.stop()


func _select(cell: BookCell) -> void:
	cell_selected.emit(cell)


func _claim() -> void:
	claim_button.disabled = true
	milestone_claim_requested.emit(reward_line.get_global_rect().get_center())
