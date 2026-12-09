extends "res://tests/test_case.gd"
## AFK-2 Пузипедия on 60 species (55 combinations + 5 Supreme Legends) + 10 mutations + 7 colours.

const SCREEN: PackedScene = preload("res://screens/goals.tscn")


func _open_pedia() -> GoalsScreen:
	var screen: GoalsScreen = SCREEN.instantiate() as GoalsScreen
	add_child(screen)
	screen.size = Vector2(1240.0, 680.0)
	screen.on_show()
	screen.select_segment(1)
	return screen


func _frames(count: int = 3) -> void:
	for _i in count:
		await get_tree().process_frame


func test_sixty_species_grid_and_silhouettes() -> void:
	var screen: GoalsScreen = _open_pedia()
	await _frames()
	var book: GoalsBookPanel = screen.book_panel
	eq(book.cells.size(), 60, "60 species cells total")
	eq(book.hybrid_cells.size(), 55, "55 hybrid cells in combo_keys order")
	eq(book.supreme_cells.size(), 5, "5 supreme cells in supreme_keys order")

	var combo_order: Array[String] = CollectionBook.combo_keys()
	for i in range(combo_order.size()):
		eq(book.hybrid_cells[i].combo_key, combo_order[i], "hybrid %d order" % i)
		ok(not book.hybrid_cells[i].is_supreme_species, "hybrid cell not supreme")

	var sup_order: Array[String] = CollectionBook.supreme_keys()
	for i in range(sup_order.size()):
		var cell: BookCell = book.supreme_cells[i]
		eq(cell.supreme_key, sup_order[i], "supreme %d order" % i)
		ok(cell.is_supreme_species, "supreme cell flagged")
		eq(cell.theme_type_variation, &"CardButtonR4", "supreme gold frame")
		ok(cell._crown.visible, "supreme crown visible")

	# On new game, 3 founders are discovered, all 5 Supremes are silhouettes with «?»
	var found_hyb: int = 0
	for cell in book.hybrid_cells:
		if cell.discovered:
			found_hyb += 1
			ok(cell.portrait.material == null and not cell._question.visible, "found hybrid clear")
		else:
			ok(cell.portrait.material != null and cell._question.visible, "unseen hybrid silhouette")
	eq(found_hyb, 3, "new game starts with 3 discovered founders")
	for cell in book.supreme_cells:
		ok(not cell.discovered and cell._question.visible, "unseen supreme shows ?")
		ok(cell.portrait.material != null, "unseen supreme uses silhouette")

	# Add a Supreme Legend to roster + book: opens only its own species, not the hybrid of its pair
	var sup_pet: Dictionary = GameData._build_supreme(9999, "2_6_4", [28, 28, 28, 28, 28], [])
	GameData.roster.append(sup_pet)
	GameData.goals_state.book.record(sup_pet)
	book.refresh()
	await _frames()
	var sup_cell: BookCell = book.supreme_cells[0]
	ok(sup_cell.discovered and not sup_cell._question.visible, "discovered supreme clears ?")
	ok(sup_cell.portrait.material == null, "discovered supreme clears silhouette")
	var pair_26_found: bool = GameData.collection_has(CollectionBook.combo_entry("2_6"))
	ok(not pair_26_found, "Supreme does not open hybrid of its pair")

	screen.queue_free()
	await _frames()


func test_species_detail_hybrid_and_supreme_texts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	# Build one Epic (tier 3) hybrid of pair 0_1 and add it to roster + book
	var hyb: Dictionary = GameData._build_hybrid(8801, 0, 1, {
		"tier": 3, "v": 0, "rar": 3, "lvl": 1, "genes": [20, 20, 20, 20, 20], "muts": [],
	})
	var hyb2: Dictionary = GameData._build_hybrid(8802, 0, 1, {
		"tier": 2, "v": 0, "rar": 2, "lvl": 1, "genes": [18, 18, 18, 18, 18], "muts": [],
	})
	var sup: Dictionary = GameData._build_supreme(8803, "2_6_4", [28, 28, 28, 28, 28], [])
	for p in [hyb, hyb2, sup]:
		GameData.roster.append(p)
		GameData.goals_state.book.record(p)

	var screen: GoalsScreen = _open_pedia()
	await _frames()
	var book: GoalsBookPanel = screen.book_panel

	# 1) Discovered hybrid detail (pair 0_1 -> index 1)
	var hyb_cell: BookCell = book.hybrid_cells[1]
	eq(hyb_cell.combo_key, "0_1", "cell 1 is 0_1")
	hyb_cell.pressed.emit()
	await _frames()
	ok(screen.detail.visible, "hybrid detail opens")
	eq(screen.detail.title_label.text, SpeciesInfo.species_name("c:0_1", 3), "hybrid name")
	eq(screen.detail.status_label.text, "Ступень III", "hybrid best tier III")
	ok(screen.detail.where_label.text.find("Обычный призыв") != -1, "hybrid normal summon")
	ok(screen.detail.where_label.text.find("Звёздный призыв") != -1, "hybrid star summon")
	eq(screen.detail.owned_label.text, "Есть в Супердоме: 2", "hybrid owned count 2")
	ok(screen.handle_back() and not screen.detail.visible, "back closes hybrid detail")

	# 2) Undiscovered hybrid detail (pair 1_2)
	var unseen_cell: BookCell = null
	for c in book.hybrid_cells:
		if not c.discovered:
			unseen_cell = c
			break
	ok(unseen_cell != null, "found an undiscovered hybrid")
	unseen_cell.pressed.emit()
	await _frames()
	eq(screen.detail.status_label.text, "Ещё не найден", "unseen hybrid status")
	eq(screen.detail.owned_label.text, "Есть в Супердоме: 0", "unseen hybrid owned 0")
	screen.detail.close()

	# 3) Supreme Legend detail (2_6_4 = Кейв-Дипси Титан, boss of chapter 4)
	var sup_cell: BookCell = book.supreme_cells[0]
	sup_cell.pressed.emit()
	await _frames()
	ok(screen.detail.visible, "supreme detail opens")
	eq(screen.detail.title_label.text, "Кейв-Дипси Титан", "supreme name")
	ok(screen.detail.where_label.text.find("Звёздный призыв — 4 %") != -1, "supreme star rate")
	ok(screen.detail.where_label.text.find("Обычный призыв — 0,5 %") != -1, "supreme normal rate")
	ok(
		screen.detail.where_label.text.find("Босс главы 4 Похода · Огненные пещеры") != -1,
		"supreme chapter 4 boss text: " + screen.detail.where_label.text
	)
	eq(screen.detail.owned_label.text, "Есть в Супердоме: 1", "supreme owned count 1")
	screen.detail.close()
	screen.queue_free()
	await _frames()


func test_counters_and_milestone_claims_once() -> void:
	# Seed 12 species + 3 mutations + 2 colours = 17 total -> 1 milestone ready (at 10)
	var seen: Array[String] = []
	var tiers: Dictionary = {}
	var combos: Array[String] = CollectionBook.combo_keys()
	for i in range(11):
		seen.append(CollectionBook.combo_entry(combos[i]))
		tiers[combos[i]] = 2
	seen.append(CollectionBook.supreme_entry("2_6_4"))
	for i in range(3):
		seen.append(CollectionBook.mutation_entry(str(GameData.MUTATIONS[i]["id"])))
	for i in range(2):
		seen.append(CollectionBook.variant_entry(i))
	GameData.goals_state.book.from_dict({
		"seen": seen, "tiers": tiers, "supremes": ["2_6"], "claimed": 0,
	})
	GameData.goals_state.publish(GameData)

	var screen: GoalsScreen = _open_pedia()
	await _frames()
	var book: GoalsBookPanel = screen.book_panel
	eq(book._species_counter.text, "Виды 12 / 60", "species counter")
	eq(book._mut_counter.text, "Мутации 3 / 10", "mutations counter")
	eq(book._var_counter.text, "Окрасы 2 / 7", "variants counter")
	ok(book._count.text.find("17 из 77") != -1, "total out of 77: " + book._count.text)
	ok(book.claim_button.visible and not book.claim_button.disabled, "milestone claim ready")

	var before_crys: int = GameData.currency("crystal")
	var expected: Dictionary = GameData.resolve_reward(CollectionBook.milestone_reward(1))
	book.claim_button.pressed.emit()
	book.claim_button.pressed.emit()
	await _frames()
	eq(GameData.milestones_claimed(), 1, "milestone claimed once on double press")
	eq(
		GameData.currency("crystal"), before_crys + int(expected.get("crystal", 0)),
		"milestone reward added exactly once"
	)
	ok(not book.claim_button.visible, "claim button hidden after claiming only ready milestone")
	UiFx.cancel_custard_flights()
	screen.queue_free()
	await _frames()
