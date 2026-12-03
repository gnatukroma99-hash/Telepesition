extends "res://tests/test_case.gd"

const TUBBY_SCENE: PackedScene = preload("res://scenes/tubby_3d.tscn")


func test_all_45_pairs_keep_their_founder_zones() -> void:
	var pairs: int = 0
	for lo: int in range(GameData.FOUNDERS.size()):
		var a: Dictionary = GameData.FOUNDERS[lo]
		for hi: int in range(lo + 1, GameData.FOUNDERS.size()):
			var b: Dictionary = GameData.FOUNDERS[hi]
			var p: Dictionary = HybridPalette.palette(lo, hi, 0)
			var label: String = "%d + %d" % [lo, hi]
			eq(p["fur"], a["fur"], label + " body")
			eq(p["fur_b"], b["fur"], label + " ears/tail")
			near(ColorMix.chroma(Color(p["fur"])), ColorMix.chroma(Color(a["fur"])), 0.001, label)
			near(ColorMix.chroma(Color(p["fur_b"])), ColorMix.chroma(Color(b["fur"])), 0.001, label)
			eq(p["fur2"], b["fur"], label + " screen accent")
			eq(p["hair"], b["hair"], label + " hair")
			eq(p["eye"], b["eye"], label + " eyes")
			eq(p["skin"], a["skin"], label + " skin")
			pairs += 1
	eq(pairs, 45, "all unordered founder pairs covered")


func test_variant_tints_apply_to_both_zones() -> void:
	var base: Dictionary = HybridPalette.palette(0, 2, 0)
	var pastel: Dictionary = HybridPalette.palette(0, 2, 1)
	var dark: Dictionary = HybridPalette.palette(0, 2, 5)
	var glitch: Dictionary = HybridPalette.palette(0, 2, 6)
	for key: String in ["fur", "fur_b", "fur2", "hair"]:
		var original := Color(str(base[key]))
		var pale := Color(str(pastel[key]))
		var dusk := Color(str(dark[key]))
		near(ColorMix.to_oklab(pale).x, ColorMix.to_oklab(ColorMix.lighten(original, 0.42)).x,
			0.003, key + " goes pastel")
		near(ColorMix.to_oklab(dusk).x, ColorMix.to_oklab(ColorMix.darken(original, 0.35)).x,
			0.003, key + " darkens")
	eq(glitch["fur"], "#1e1538", "glitch keeps the dark base")
	for key: String in ["fur_b", "fur2", "hair"]:
		eq(glitch[key], "#00f0ff", "glitch has cyan " + key)
	# Variant looks from before stage 5 survive the zone palette (and so the v3 migration).
	eq(dark["eye"], "#ff2a5f", "variant 5 keeps red eyes")
	eq(dark["skin"], "#e8e0f0", "variant 5 keeps pale skin")
	eq(HybridPalette.palette(0, 2, 3)["skin"], "#e8e0f0", "variant 3 keeps pale skin")
	eq(base["eye"], GameData.FOUNDERS[2]["eye"], "other variants take parent B's eyes")


func test_new_hybrid_uses_the_zone_palette() -> void:
	var cfg: Dictionary = {"v": 0, "tier": 2, "rar": 2, "lvl": 15, "genes": [], "muts": []}
	var child: Dictionary = GameData._build_hybrid(11, 0, 2, cfg)
	var p: Dictionary = HybridPalette.palette(0, 2, 0)
	for key: String in p:
		eq(child[key], p[key], "new hybrid uses palette " + key)


func test_portrait_key_accounts_for_zone_color_and_selected_mutations() -> void:
	var p: Dictionary = founder(0)
	p["tier"] = 4
	p["muts"] = ["tentacles", "crystal_spikes"]
	var base: String = Portraits.key_for(p, 128)
	var other: Dictionary = p.duplicate(true)
	other["fur_b"] = "#49c932"
	ok(Portraits.key_for(other, 128) != base, "ear and tail colour changes the key")
	other = p.duplicate(true)
	other["muts"] = ["crystal_spikes", "tentacles"]
	ok(Portraits.key_for(other, 128) != base, "big mutations compete for one slot in data order")
	other = p.duplicate(true)
	other[CreatureLook.SMALL_KEY] = true
	ok(Portraits.key_for(other, 128) != base, "explicit small look changes the key")
	eq(Portraits.key_for(other, 96), Portraits.key_for(p, 96), "both 96 px portraits are small")


func test_portrait_bake_copy_uses_the_120px_boundary() -> void:
	var p: Dictionary = founder(0)
	p.merge({"uid": 5, "tier": 4, "muts": []}, true)
	var small: Dictionary = Portraits._bake_data(p, 119)
	var full: Dictionary = Portraits._bake_data(p, 120)
	var small_look: Dictionary = CreatureLook.details(small)
	var full_look: Dictionary = CreatureLook.details(full)
	ok(small[CreatureLook.SMALL_KEY] and not full[CreatureLook.SMALL_KEY], "119 is small; 120 is full")
	ok(not p.has(CreatureLook.SMALL_KEY), "source creature is not modified")
	ok(not small_look["ring"] and small_look["back"] == "none", "no ring or cloak in small bake")
	ok(full_look["ring"] and full_look["back"] == "cloak", "ring and cloak in full bake")
	(small["muts"] as Array).append("tentacles")
	eq(p["muts"], [], "bake copy does not share mutable fields with the roster")


func test_3d_parts_use_the_resolved_look() -> void:
	var p: Dictionary = founder(0)
	var cases: Array = [
		[1, 2, [], "cosmic"], [2, 2, ["eyes3"], "radiant"],
		[3, 2, [], "emerald"], [3, 3, [], "cosmic"],
		[3, 3, ["wings_bat", "claws"], "cosmic"],
		[4, 3, [], "cosmic"], [4, 2, ["tentacles", "crystal_spikes"], "cosmic"],
		[4, 3, ["wings_bat", "twin_tail"], "cosmic"],
	]
	for spec: Array in cases:
		p.merge({"tier": spec[0], "uid": spec[1], "muts": spec[2], "wings": spec[3], "hat": true}, true)
		_check_resolved_parts(p)
		_check_resolved_parts(Portraits._bake_data(p, 96))
	_check_resolved_parts(GameData.make_supreme_demo("2_6_4"))


func test_3d_uses_separate_body_ears_tail_and_hair_materials() -> void:
	var p: Dictionary = founder(0)
	p.merge(HybridPalette.palette(0, 2, 0), true)
	p.merge({"ear_type": 2, "pat": 4, "muts": ["twin_tail"]}, true)
	var t: Tubby3D = TUBBY_SCENE.instantiate() as Tubby3D
	add_child(t)
	t.setup(p)
	var body: Array[Color] = _part_colors(t, "body")
	var ear: Array[Color] = _part_colors(t, "ears_2")
	eq(body, [Color(p["fur"])], "body stays red")
	ok(Color(p["fur_b"]) in ear and Color(p["skin"]) in ear, "outer ears green, inner ears skin")
	for part: String in ["tail", "mut_twin_tail", "hair"]:
		eq(_part_colors(t, part), [Color(p["fur_b"])], part + " stays green")
	t.setup(founder(0))
	eq(_part_colors(t, "tail"), [Color(p["fur"])], "founder tail falls back to primary fur")
	ok(Color(p["fur"]) in _part_colors(t, "ears_0"), "founder ears fall back to primary fur")
	t.free()


func test_arena_backdrop_tracks_opponent_in_2d_only() -> void:
	var previous_3d: bool = Settings.graphics_3d
	Settings.set_graphics_3d(false)
	var fx := FXManager.new()
	add_child(fx)
	var arena := BattleArena.new()
	arena.size = Vector2(1240, 720)
	add_child(arena)
	arena.init_arena(fx)
	await get_tree().process_frame
	arena.start_battle([founder(9)], [founder(0), founder(1), founder(2)], true)
	var bg: ArenaBackdrop2D = arena.stage_host.get_node_or_null("ArenaBackdrop2D") as ArenaBackdrop2D
	ok(bg != null, "2D arena has one landscape behind the stage")
	if bg != null:
		_check_backdrop(arena, bg, fx)
	Settings.set_graphics_3d(true)
	ok(not arena.stage_host.has_node("ArenaBackdrop2D"), "3D removes the 2D landscape")
	arena.free()
	fx.free()
	Settings.set_graphics_3d(previous_3d)


func _check_resolved_parts(p: Dictionary) -> void:
	var t: Tubby3D = TUBBY_SCENE.instantiate() as Tubby3D
	add_child(t)
	t.setup(p)
	var look: Dictionary = CreatureLook.details(p)
	var label: String = "tier %d, uid %d, %s" % [p["tier"], p["uid"], p["muts"]]
	var parts: PackedStringArray = t.visible_parts()
	for name_part: String in ["crown", "ring", "hat"]:
		var mesh_name: String = "rune_ring" if name_part == "ring" else name_part
		eq(mesh_name in parts, look[name_part], label + " " + name_part)
	eq("cloak" in parts, look["back"] == "cloak", label + " cloak")
	var wings: Array[String] = []
	var muts: Array[String] = []
	for part: String in parts:
		if part.begins_with("wings_") or part == "mut_wings_bat":
			wings.append(part)
		if part.begins_with("mut_"):
			muts.append(part)
	var expected_wings: Array[String] = []
	var expected_muts: Array[String] = []
	if look["back"] == "wings":
		var wing: String = "mut_wings_bat" if "wings_bat" in look["muts"] else "wings_" + look["wing_key"]
		expected_wings.append(wing)
	for mutation: String in look["muts"] as Array:
		if mutation == "claws":
			expected_muts.append_array(["mut_claws_l", "mut_claws_r"])
		else:
			expected_muts.append("mut_" + mutation)
	muts.sort()
	expected_muts.sort()
	eq(wings, expected_wings, label + " one wing pair at most")
	eq(muts, expected_muts, label + " selected mutations only")
	var shine: Variant = t._screen_mat.get_shader_parameter("tier_shine")
	eq(shine, look["shine"], label + " screen shine")
	if t._n_rune_ring != null:
		ok(t._n_rune_ring.scale.x < 0.7, label + " small rune ring")
	t.free()


func _part_colors(model: Tubby3D, part: String) -> Array[Color]:
	var colors: Array[Color] = []
	var node: MeshInstance3D = model._kit_root.find_child(part, true, false) as MeshInstance3D
	if node == null:
		return colors
	for i: int in range(node.mesh.get_surface_count()):
		var mat: ShaderMaterial = node.get_surface_override_material(i) as ShaderMaterial
		colors.append(mat.get_shader_parameter("albedo_color"))
	return colors


func _check_backdrop(arena: BattleArena, bg: ArenaBackdrop2D, fx: FXManager) -> void:
	eq(arena.stage_host.get_child(0), bg, "full-width backdrop is behind the shaken canvas")
	eq(bg.mouse_filter, Control.MOUSE_FILTER_IGNORE, "background cannot consume touch input")
	var fire: Color = UiTokens.element_color(0)
	var water: Color = UiTokens.element_color(1)
	eq(bg.current_tint(), fire, "initial tint comes from opponent, not player")
	var mat: ShaderMaterial = bg.material as ShaderMaterial
	var original_haze: Color = mat.get_shader_parameter("haze")
	arena.ei = 1
	arena._refresh_stage()
	eq(bg.current_tint(), fire, "swap starts without a jump")
	bg._tint_tween.custom_step(ArenaBackdrop2D.TINT_DURATION * 0.5)
	ok(bg.current_tint() != fire and bg.current_tint() != water, "hue blends between opponents")
	bg._tint_tween.custom_step(ArenaBackdrop2D.TINT_DURATION)
	eq(bg.current_tint(), water, "new opponent is blue")
	ok(mat.get_shader_parameter("haze") != original_haze, "actual landscape colors change")
	arena.ei = 2
	arena._refresh_stage()
	bg._tint_tween.custom_step(ArenaBackdrop2D.TINT_DURATION + 0.1)
	eq(bg.current_tint(), UiTokens.element_color(2), "third opponent is green")

	fx.add_trauma(0.85)
	fx._step_shake(0.02)
	bg._process(0.02)
	var offset: Vector2 = mat.get_shader_parameter("shake")
	ok(offset.length() > 0.0, "shake is received in stage UV units")
	ok(offset.is_equal_approx(fx.get_shake_offset() / bg.size), "parallax uses wrapper offset")
	var old_theme: bool = GameData.night_mode
	GameData.night_mode = not old_theme
	eq(mat.get_shader_parameter("night"), not old_theme, "runtime theme change reaches the shader")
	GameData.night_mode = old_theme
