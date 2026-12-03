extends "res://tests/test_case.gd"


func test_draw_plan_matches_creature_look() -> void:
	var rig := TubbyRig.new()
	add_child(rig)
	var mutations: Array[Array] = [
		[], ["claws"], ["wings_bat", "tentacles"], ["tentacles", "crystal_spikes"],
		["twin_tail", "horns"], ["eyes3", "halo_glitch"], ["pumpkin", "custard_aura"],
	]
	var mismatches: int = 0
	for tier: int in range(5):
		for muts: Array in mutations:
			for uid: int in [2, 3]:
				var p: Dictionary = founder(2)
				p.merge({"uid": uid, "tier": tier, "wings": "aurora", "muts": muts}, true)
				rig.setup(p)
				if rig.drawn_extras() != CreatureLook.details(p):
					mismatches += 1
	var supreme: Dictionary = GameData.make_supreme_demo("8_9_4")
	rig.setup(supreme)
	eq(rig.drawn_extras(), CreatureLook.details(supreme), "Supreme draws its own wing palette")
	eq(mismatches, 0, "all 70 non-Supreme combinations use only the shared detail set")
	rig.free()


func test_small_rules_and_read_only_plan() -> void:
	var p: Dictionary = founder(2)
	p.merge({"uid": 3, "tier": 4}, true)
	var rig := TubbyRig.new()
	add_child(rig)
	rig.setup(p)
	var full: Dictionary = rig.drawn_extras()
	_check_tier_four(full, true, "cloak")
	ok(not full["hat"], "a crown takes precedence over a cow-print hat")
	full["ring"] = false
	ok(bool(rig.drawn_extras()["ring"]), "callers cannot mutate the draw plan")
	p[CreatureLook.SMALL_KEY] = true
	rig.setup(p)
	_check_tier_four(rig.drawn_extras(), false, "none")
	p["uid"] = 2
	rig.setup(p)
	_check_tier_four(rig.drawn_extras(), false, "wings")
	rig.free()


func _check_tier_four(look: Dictionary, has_ring: bool, back: String) -> void:
	ok(look["crown"] and look["shine"], "tier IV keeps its crown and screen shine")
	eq(look["ring"], has_ring, "tier IV ring follows its portrait size")
	eq(look["back"], back, "small portraits only suppress the cloak, not wings")


func test_zone_colors_with_fallback() -> void:
	var rig := TubbyRig.new()
	var p: Dictionary = founder(0)
	p["hair"] = "#ffe061"
	p["fur_b"] = "#49c932"
	rig.setup(p)
	var zoned: Dictionary = rig.zone_colors()
	eq(zoned["body"], Color(str(p["fur"])), "body stays parent A")
	eq(zoned["ears"], Color("#49c932"), "ears use parent B")
	eq(zoned["tail"], Color("#49c932"), "tail uses parent B")
	eq(zoned["hair"], Color("#ffe061"), "hair is its own data color")
	p.erase("fur_b")
	rig.setup(p)
	var fallback: Dictionary = rig.zone_colors()
	eq(fallback["ears"], fallback["body"], "founders / old data use body color for ears")
	eq(fallback["tail"], fallback["body"], "founders / old data use body color for tails")
	rig.free()


func test_glow_lifecycle_and_shared_resources() -> void:
	var rig := TubbyRig.new()
	var second := TubbyRig.new()
	add_child(rig)
	add_child(second)
	var p: Dictionary = founder(4)
	rig.setup(p)
	ok(rig.get_node_or_null("RigGlow") == null, "ordinary rigs have no glow child")
	p["rar"] = 4
	rig.setup(p)
	second.setup(p)
	var glow: TubbyRigGlow = rig.get_node_or_null("RigGlow") as TubbyRigGlow
	ok(glow != null, "legendary rig has a glow child")
	if glow != null:
		var mat: CanvasItemMaterial = glow.material as CanvasItemMaterial
		ok(mat != null and mat.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD, "additive material")
		ok(glow.show_behind_parent, "glow is behind the body")
		ok(glow.texture != null and glow.texture == second._glow.texture, "radial texture is shared")
		rig.setup(GameData.make_supreme_demo("8_9_4"))
		eq(rig._glow, glow, "repeated glowing setup reuses the child")
		glow.pose(Transform2D.IDENTITY, 0.8, 2.0, 0.0)
		ok(glow.self_modulate.a > 0.0, "living rig glows")
		glow.pose(Transform2D.IDENTITY, 0.8, 2.0, 1.0)
		near(glow.self_modulate.a, 0.0, 0.001, "glow vanishes with KO dissolve")
	rig.setup(founder(0))
	ok(rig.get_node_or_null("RigGlow") == null, "non-glowing setup removes the old glow")
	rig.free()
	second.free()
