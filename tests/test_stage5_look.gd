extends "res://tests/test_case.gd"
## Stage 5 shared rules (orchestrator): CreatureLook tier details and the OKLab ColorMix helpers.


func _p(tier: int, muts: Array = [], uid: int = 2, extra: Dictionary = {}) -> Dictionary:
	var p: Dictionary = {
		"uid": uid, "tier": tier, "rar": 1, "muts": muts,
		"wings": "cosmic" if tier >= 3 else "none",
	}
	p.merge(extra, true)
	return p


func test_tier_signals() -> void:
	var d1: Dictionary = CreatureLook.details(_p(1))
	ok(not d1["shine"] and d1["back"] == "none" and not d1["crown"], "tier I: no extras")
	eq(int(d1["large"]), 0, "tier I: 0 big details")
	var d2: Dictionary = CreatureLook.details(_p(2))
	ok(d2["shine"] and d2["back"] == "none" and not d2["crown"], "tier II: shiny screen only")
	var d3w: Dictionary = CreatureLook.details(_p(3, [], 2))
	var d3c: Dictionary = CreatureLook.details(_p(3, [], 3))
	eq(d3w["back"], "wings", "tier III even uid: wings")
	eq(d3c["back"], "cloak", "tier III odd uid: cloak")
	ok(not d3w["crown"] and not d3w["ring"], "tier III: no crown, no ring")
	eq(d3w["wing_key"], "cosmic", "tier III wings use the data palette")
	var d4: Dictionary = CreatureLook.details(_p(4, [], 2))
	ok(d4["crown"] and d4["ring"] and d4["shine"], "tier IV: crown + small ring + shine")
	eq(d4["back"], "wings", "tier IV without big mutations keeps the tier III back piece")
	eq(int(d4["large"]), 3, "tier IV: 3 big details")


func test_big_mutations_respect_the_limit() -> void:
	var d: Dictionary = CreatureLook.details(_p(4, ["tentacles", "crystal_spikes"], 2))
	eq(int(d["large"]), 3, "tier IV + 2 big mutations: still 3 big details")
	ok(d["crown"] and d["ring"], "tier IV signal always wins")
	eq((d["muts"] as Array).size(), 1, "one big mutation fits next to crown + ring")
	eq(d["back"], "none", "no back piece when the slot went to a mutation")
	var d3: Dictionary = CreatureLook.details(_p(3, ["tentacles", "twin_tail", "horns"], 3))
	eq(d3["back"], "cloak", "tier III keeps its signal")
	eq((d3["muts"] as Array).size(), 3, "tier III: both big mutations + the small one")
	eq(int(d3["large"]), 3, "tier III: cloak + 2 big mutations")


func test_bat_wings_take_the_back_slot() -> void:
	var d3: Dictionary = CreatureLook.details(_p(3, ["wings_bat", "tentacles"], 3))
	eq(d3["back"], "wings", "bat wings replace the tier III cloak")
	eq(d3["wing_key"], "bat_flame", "bat wings palette")
	eq(int(d3["large"]), 2, "bat wings share the back slot")
	var d1: Dictionary = CreatureLook.details(_p(1, ["wings_bat"]))
	eq(d1["back"], "wings", "tier I with bat wings")
	eq(int(d1["large"]), 1, "bat wings count once")


func test_small_portraits_skip_ring_and_cloak() -> void:
	var d4: Dictionary = CreatureLook.details(_p(4, [], 3), true)
	ok(d4["crown"] and not d4["ring"], "small tier IV: crown stays, ring hidden")
	eq(d4["back"], "none", "small tier IV odd uid: the cloak is hidden")
	eq(int(d4["large"]), 1, "small tier IV odd uid: only the crown")
	var d3: Dictionary = CreatureLook.details(_p(3, [], 2, {CreatureLook.SMALL_KEY: true}))
	eq(d3["back"], "wings", "small tier III keeps wings (the data key works too)")


func test_supreme_and_extras() -> void:
	var sup: Dictionary = {
		"uid": 7, "tier": 4, "rar": 4, "supreme": true, "wings": "astral", "hat": true,
		"muts": ["tentacles", "halo_glitch"],
	}
	var d: Dictionary = CreatureLook.details(sup)
	ok(d["crown"] and d["back"] == "wings", "supreme: crown + its own wings")
	eq(d["wing_key"], "astral", "supreme wings keep their palette")
	eq(int(d["large"]), 3, "supreme: 3 big details")
	ok(d["glow"] and d["shine"], "supreme: glow + shiny screen")
	ok(not d["hat"], "no hat under a crown")
	var leg: Dictionary = CreatureLook.details(
		_p(2, ["s_hp", "horns", "horns"], 2, {"rar": 4, "hat": true})
	)
	ok(leg["glow"] and leg["hat"], "legendary rarity glows; a hat without a crown stays")
	eq((leg["muts"] as Array).size(), 1, "stat mutations and duplicates are skipped")


func test_limit_holds_for_every_combination() -> void:
	var all: Array[String] = []
	all.append_array(CreatureLook.LARGE_MUTS)
	all.append_array(CreatureLook.SMALL_MUTS)
	var bad: int = 0
	var no_signal: int = 0
	var cases: int = 0
	for tier: int in range(5):
		for sup: bool in [false, true]:
			for i: int in range(-1, all.size()):
				for j: int in range(-1, all.size()):
					var muts: Array = []
					if i >= 0:
						muts.append(all[i])
					if j >= 0:
						muts.append(all[j])
					for uid: int in [2, 3]:
						for small: bool in [false, true]:
							var p: Dictionary = {
								"uid": uid, "tier": tier, "supreme": sup, "muts": muts,
								"rar": 4 if sup else 2, "wings": "astral" if sup else "none",
							}
							var d: Dictionary = CreatureLook.details(p, small)
							cases += 1
							if _count_large(d) != int(d["large"]) or int(d["large"]) > 3:
								bad += 1
							if not small and not sup and not _has_signal(d, tier):
								no_signal += 1
	eq(bad, 0, "big details counted right and never above 3 (%d cases)" % cases)
	eq(no_signal, 0, "every full-size tier III / IV shows its tier signal")


func test_oklab_roundtrip_and_mix() -> void:
	var cols: Array[Color] = [
		Color("#ff5a3c"), Color("#2fb35a"), Color("#7c3aed"), Color("#ffe28a"),
		Color("#1e1538"), Color.WHITE, Color.BLACK,
	]
	var worst: float = 0.0
	for c: Color in cols:
		var back: Color = ColorMix.from_oklab(ColorMix.to_oklab(c), c.a)
		var err: float = maxf(absf(back.r - c.r), maxf(absf(back.g - c.g), absf(back.b - c.b)))
		worst = maxf(worst, err)
	ok(worst < 0.002, "OKLab round trip error %.5f" % worst)
	var red := Color(1.0, 0.0, 0.0)
	var green := Color(0.0, 1.0, 0.0)
	var rgb_mid: Color = red.lerp(green, 0.5)
	var lab_mid: Color = ColorMix.mix(red, green, 0.5)
	ok(
		ColorMix.to_oklab(lab_mid).x > ColorMix.to_oklab(rgb_mid).x + 0.1,
		"red + green in OKLab is brighter than the RGB brown"
	)
	ok(
		lab_mid.r > 0.7 and lab_mid.g > 0.55 and lab_mid.b < 0.3,
		"red + green in OKLab is a warm yellow: %s" % lab_mid
	)
	near(ColorMix.to_oklab(ColorMix.mix(red, green, 0.0)).x, 0.628, 0.003, "t = 0 gives a")
	var l_red: float = ColorMix.to_oklab(red).x
	ok(ColorMix.to_oklab(ColorMix.lighten(red, 0.4)).x > l_red, "lighten raises L")
	ok(ColorMix.to_oklab(ColorMix.darken(red, 0.3)).x < l_red, "darken lowers L")
	ok(ColorMix.chroma(red) > ColorMix.chroma(rgb_mid), "pure red is more colourful than brown")


func _count_large(d: Dictionary) -> int:
	var n: int = int(d["crown"]) + int(d["ring"]) + int(d["back"] != "none")
	for m: String in d["muts"] as Array:
		if m in CreatureLook.LARGE_MUTS and m != "wings_bat":
			n += 1
	return n


func _has_signal(d: Dictionary, tier: int) -> bool:
	if tier == 3:
		return d["back"] != "none"
	if tier == 4:
		return bool(d["crown"]) and bool(d["ring"])
	return true
