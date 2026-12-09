class_name GoalsBookPanel
extends VBoxContainer
## Header stays fixed while the collection scrolls. The portrait timer runs only on demand.

signal milestone_claim_requested(origin: Vector2)
signal cell_selected(cell: BookCell)

const CELL: PackedScene = preload("res://ui/goals/book_cell.tscn")

var cells: Array[BookCell] = []
var claim_button: Button
var table: GridContainer
var scroll: ScrollContainer
var reward_line: CurrencyRow
var _count: Label
var _progress: ProgressBar
var _next: Label
var _track: Array[Label] = []
var _layout: GridContainer
var _scroll_content: VBoxContainer
var _extras: VBoxContainer
var _mut_grid: GridContainer
var _var_grid: GridContainer
var _mutations: Array[Label] = []
var _variants: Array[Label] = []
var _swatches: Array[TextureRect] = []
var _lazy: Timer
var _variant_pending: Array[bool] = []


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_header()
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	add_child(scroll)
	_scroll_content = GoalsUi.column(scroll, 12)
	_layout = GridContainer.new()
	_layout.mouse_filter = Control.MOUSE_FILTER_PASS
	_layout.columns = 2
	_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout.add_theme_constant_override("h_separation", 16)
	_layout.add_theme_constant_override("v_separation", 16)
	_scroll_content.add_child(_layout)
	_build_table()
	_build_extras()
	_lazy = Timer.new()
	_lazy.wait_time = 0.05
	_lazy.timeout.connect(_bake_next_visible)
	add_child(_lazy)
	visibility_changed.connect(_schedule_bakes)
	scroll.get_v_scroll_bar().value_changed.connect(_scroll_changed)
	scroll.get_h_scroll_bar().value_changed.connect(_scroll_changed)
	scroll.resized.connect(_schedule_bakes)
	resized.connect(_fit_columns)


func refresh() -> void:
	var n: int = GameData.collection_count()
	_count.text = "Открыто %d из 72 · %d %%" % [n, CollectionBook.percent(n)]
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
	for cell in cells:
		cell.bind(cell.combo_key, GameData.combo_tier(cell.combo_key),
			GameData.combo_supreme(cell.combo_key))
	_refresh_extras()
	_fit_columns()
	_schedule_bakes()


func set_compact(on: bool) -> void:
	claim_button.custom_minimum_size.y = 56 if on else 48
	reward_line.set_icon_px(18.0 if on else 22.0)
	reward_line.set_short(on or Platform.is_phone())


func _build_header() -> void:
	var panel: PanelContainer = GoalsUi.panel(self, &"InnerPanel")
	var row: HBoxContainer = GoalsUi.row(panel, 16)
	var info: VBoxContainer = GoalsUi.column(row, 3)
	_count = GoalsUi.label(info, "", &"SubtitleLabel")
	_progress = GoalsUi.bar(info)
	_progress.max_value = CollectionBook.TOTAL
	var track: HBoxContainer = GoalsUi.row(info)
	for i in CollectionBook.MILESTONE_COUNT:
		var point: Label = GoalsUi.label(track, str((i + 1) * 10))
		point.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_track.append(point)
	var reward_info: VBoxContainer = GoalsUi.column(row, 3)
	reward_info.size_flags_horizontal = Control.SIZE_SHRINK_END
	_next = GoalsUi.label(reward_info, "", &"DimLabel")
	reward_line = GoalsUi.reward(reward_info)
	claim_button = GoalsUi.button(row, "Забрать награду")
	claim_button.pressed.connect(_claim)


func _build_table() -> void:
	var panel: PanelContainer = GoalsUi.panel(_layout, &"ShowcasePanel")
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var column: VBoxContainer = GoalsUi.column(panel)
	GoalsUi.label(column, "Сочетания стихий", &"SubtitleLabel")
	table = GridContainer.new()
	table.mouse_filter = Control.MOUSE_FILTER_PASS
	table.columns = 11
	table.add_theme_constant_override("h_separation", 3)
	table.add_theme_constant_override("v_separation", 3)
	column.add_child(table)
	for row in 11:
		for col in 11:
			if row > 0 and col >= row:
				var cell: BookCell = CELL.instantiate()
				cell.combo_key = CollectionBook.combo_key(row - 1, col - 1)
				cell.name = "Pair_" + cell.combo_key
				table.add_child(cell)
				cell.pressed.connect(_select.bind(cell))
				cells.append(cell)
			else:
				var holder := CenterContainer.new()
				holder.custom_minimum_size = Vector2(56, 56)
				table.add_child(holder)
				var el: int = col - 1 if row == 0 else row - 1
				if (row == 0 or col == 0) and el >= 0:
					GoalsUi.icon(holder, UiIcons.element(el), 26)
					holder.tooltip_text = str(GameData.ELEMENTS[el]["n"])
	GoalsUi.label(column, "Нажми на портрет, чтобы узнать сочетание")


func _build_extras() -> void:
	_extras = GoalsUi.column(_layout, 12)
	var column: VBoxContainer = _extras
	column.custom_minimum_size.x = 240
	var note: PanelContainer = GoalsUi.panel(column, &"InnerPanel")
	var text: VBoxContainer = GoalsUi.column(note, 4)
	GoalsUi.label(text, "Каждое открытие остаётся", &"GoldLabel")
	var hint: Label = GoalsUi.label(
		text, "Призывай питомцев, открывай сочетания стихий, мутации и новые окрасы."
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GoalsUi.label(column, "Мутации · 10", &"SubtitleLabel")
	_mut_grid = _extra_grid(column)
	for mutation: Dictionary in GameData.MUTATIONS:
		var chip: PanelContainer = GoalsUi.panel(_mut_grid, &"ChipPanel", true)
		var label: Label = GoalsUi.label(chip, "")
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_mutations.append(label)
	GoalsUi.label(_scroll_content, "Окрасы · 7", &"SubtitleLabel")
	_var_grid = _extra_grid(_scroll_content)
	for i in CollectionBook.VARIANT_COUNT:
		var panel: PanelContainer = GoalsUi.panel(_var_grid, &"InnerPanel", true)
		var sample: VBoxContainer = GoalsUi.column(panel, 4)
		var portrait: TextureRect = GoalsUi.icon(sample, null, 48)
		portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_swatches.append(portrait)
		var label: Label = GoalsUi.label(sample, "")
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_variants.append(label)
		_variant_pending.append(true)
	_extras.resized.connect(_fit_extras)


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
		var material := ShaderMaterial.new()
		material.shader = BookCell.SILHOUETTE
		_swatches[i].material = null if known else material
		_variant_pending[i] = true


func _fit_columns() -> void:
	var columns: int = 2 if size.x >= 960 else 1
	if _layout.columns != columns:
		_layout.columns = columns
	_fit_extras()


func _fit_extras() -> void:
	var available: float = size.x
	if _layout.columns == 2:
		available -= table.get_combined_minimum_size().x + 32.0
	var columns: int = 2 if available >= 340 else 1
	if _mut_grid.columns != columns:
		_mut_grid.columns = columns
	var swatches: int = 7 if size.x >= 840 else 4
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
	for cell in cells:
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
