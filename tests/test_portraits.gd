extends "res://tests/test_case.gd"
## Unit tests for the Portraits autoload (ui/portrait_cache.gd).


func _sample_pet(uid: int = 101) -> Dictionary:
	return {
		"uid": uid,
		"name": "По",
		"nick": "",
		"e1": 0,
		"e2": 0,
		"tier": 0,
		"v": 0,
		"rar": 2,
		"lvl": 12,
		"xp": 0,
		"fur": "#e5253c",
		"fur2": "#6ec6ff",
		"hair": "#e5253c",
		"eye": "#a61c2e",
		"skin": "#ffe8dc",
		"ant": "circle",
		"hat": false,
		"spooky": false,
		"tv": "classic",
		"wings": "none",
		"ear_type": 0,
		"pat": 0,
		"art": "",
		"supreme": false,
		"muts": [],
	}


func _dummy_tex(col: Color = Color.RED) -> ImageTexture:
	var img: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(col)
	return ImageTexture.create_from_image(img)


func test_headless_unsupported_and_placeholder_safe() -> void:
	Portraits.clear()
	eq(Portraits.is_supported(), false, "headless/dummy renderer reports is_supported() == false")
	var p: Dictionary = _sample_pet(1)
	eq(Portraits.get_portrait(p, 128), null, "get_portrait returns null when uncached in headless")
	eq(Portraits.pending_count(), 0, "headless queues 0 bakes")

	var tr := TextureRect.new()
	add_child(tr)
	Portraits.bind_portrait(tr, p, 128)
	eq(tr.texture, UiIcons.element(0), "bind_portrait sets e1 element icon placeholder")
	ok(
		absf(tr.self_modulate.a - Portraits.PLACEHOLDER_ALPHA) < 0.01,
		"placeholder alpha is 0.35",
	)
	eq(Portraits.pending_count(), 0, "bind_portrait queues 0 bakes in headless")

	Portraits.bind_portrait(tr, {}, 128)
	ok(tr.texture == null, "empty pet clears texture")
	ok(absf(tr.self_modulate.a - 1.0) < 0.01, "empty pet restores alpha to 1.0")
	tr.queue_free()


func test_key_changes_with_visuals_not_nick() -> void:
	var prev_3d: bool = Settings.graphics_3d
	var prev_q: String = Settings.quality
	var p: Dictionary = _sample_pet(7)
	var base: String = Portraits.key_for(p, 128)
	ok(not base.is_empty(), "key_for returns non-empty string")

	# Non-visual fields must NOT change key
	var p_nick: Dictionary = p.duplicate(true)
	p_nick["nick"] = "Пушок"
	eq(Portraits.key_for(p_nick, 128), base, "nick does not affect portrait key")

	var p_lvl: Dictionary = p.duplicate(true)
	p_lvl["lvl"] = 45
	p_lvl["xp"] = 999
	eq(Portraits.key_for(p_lvl, 128), base, "lvl/xp do not affect portrait key")

	# Every visual / identity field MUST change key
	var changes: Array = [
		["uid", 8],
		["e1", 3],
		["e2", 5],
		["tier", 3],
		["rar", 4],
		["v", 3],
		["supreme", true],
		["fur", "#112233"],
		["fur2", "#445566"],
		["hair", "#778899"],
		["eye", "#aabbcc"],
		["skin", "#ddeeff"],
		["ant", "star"],
		["hat", true],
		["spooky", true],
		["tv", "galaxy"],
		["wings", "cosmic"],
		["ear_type", 2],
		["pat", 3],
		["art", "res://assets/art/astral_winky.png"],
		["muts", ["horns"]],
	]
	for ch in changes:
		var q: Dictionary = p.duplicate(true)
		q[ch[0]] = ch[1]
		ok(
			Portraits.key_for(q, 128) != base,
			"changing visual field '%s' changes portrait key" % str(ch[0]),
		)

	# Mutation order independence vs mutation change
	var m1: Dictionary = p.duplicate(true)
	m1["muts"] = ["horns", "claws"]
	var m2: Dictionary = p.duplicate(true)
	m2["muts"] = ["claws", "horns"]
	var m3: Dictionary = p.duplicate(true)
	m3["muts"] = ["horns", "eyes3"]
	eq(Portraits.key_for(m1, 128), Portraits.key_for(m2, 128), "muts order normalized")
	ok(Portraits.key_for(m1, 128) != Portraits.key_for(m3, 128), "different muts produce new key")

	# Size and graphics mode / quality affect key
	ok(Portraits.key_for(p, 64) != base, "size_px changes key")
	Settings.graphics_3d = not prev_3d
	var mode_key: String = Portraits.key_for(p, 128)
	ok(mode_key != base, "graphics_3d mode changes key")
	Settings.graphics_3d = true
	Settings.quality = "low"
	var q_low: String = Portraits.key_for(p, 128)
	Settings.quality = "ultra"
	var q_ultra: String = Portraits.key_for(p, 128)
	ok(q_low != q_ultra, "quality setting changes 3D portrait key")

	Settings.graphics_3d = prev_3d
	Settings.quality = prev_q


func test_lru_eviction_and_touch() -> void:
	Portraits.clear()
	var total: int = Portraits.MAX_CACHE_ENTRIES + 15
	for i in range(total):
		var p: Dictionary = _sample_pet(1000 + i)
		Portraits._store_cached(Portraits.key_for(p, 128), _dummy_tex())
	eq(Portraits.cache_size(), Portraits.MAX_CACHE_ENTRIES, "LRU caps at MAX_CACHE_ENTRIES (200)")

	# Entry 0..14 should have been evicted, entry 15 is currently the oldest survivor
	var evicted_p: Dictionary = _sample_pet(1000)
	var oldest_p: Dictionary = _sample_pet(1015)
	var second_oldest_p: Dictionary = _sample_pet(1016)
	eq(Portraits.get_portrait(evicted_p, 128), null, "oldest evicted entry is gone")
	ok(Portraits.get_portrait(oldest_p, 128) != null, "touching oldest survivor keeps it in LRU")

	# Adding one more entry should now evict 1016 (not 1015, which was just touched)
	var extra_p: Dictionary = _sample_pet(9999)
	Portraits._store_cached(Portraits.key_for(extra_p, 128), _dummy_tex())
	eq(Portraits.cache_size(), Portraits.MAX_CACHE_ENTRIES, "cache size remains capped at 200")
	ok(Portraits.get_portrait(oldest_p, 128) != null, "recently touched entry survived eviction")
	eq(Portraits.get_portrait(second_oldest_p, 128), null, "untouched LRU entry was evicted")
	Portraits.clear()


func test_bind_cached_rebind_and_invalidation() -> void:
	Portraits.clear()
	var pa: Dictionary = _sample_pet(201)
	var pb: Dictionary = _sample_pet(202)
	pb["e1"] = 4
	var key_a: String = Portraits.key_for(pa, 128)
	var key_b: String = Portraits.key_for(pb, 128)
	var tex_a: ImageTexture = _dummy_tex(Color.RED)
	var tex_b: ImageTexture = _dummy_tex(Color.BLUE)

	var tr := TextureRect.new()
	add_child(tr)

	# Cached portrait applies immediately with alpha 1.0
	Portraits._store_cached(key_b, tex_b)
	Portraits.bind_portrait(tr, pb, 128)
	eq(tr.texture, tex_b, "cached bind sets texture immediately")
	ok(absf(tr.self_modulate.a - 1.0) < 0.01, "cached bind sets alpha 1.0")

	# Simulate pooled card: first bound to A, then rebound to B before A delivers
	Portraits._waiters[key_a] = [tr]
	Portraits.bind_portrait(tr, pb, 128)
	Portraits._deliver_to_waiters(key_a, tex_a, false)
	eq(tr.texture, tex_b, "stale delivery for previous key does not overwrite latest bind")

	# Simulate freed waiter: no error on delivery
	var dead := TextureRect.new()
	add_child(dead)
	dead.set_meta(Portraits.BIND_KEY_META, key_a)
	Portraits._waiters[key_a] = [dead]
	dead.free()
	Portraits._deliver_to_waiters(key_a, tex_a, false)
	ok(true, "delivery to freed TextureRect causes no error")

	# Clearing signals: progress_reset and Settings.changed
	Portraits._store_cached(key_a, tex_a)
	ok(Portraits.cache_size() > 0, "cache populated before progress_reset")
	GameData.progress_reset.emit()
	eq(Portraits.cache_size(), 0, "progress_reset clears Portraits cache")

	Portraits._store_cached(key_a, tex_a)
	Settings.changed.emit("graphics_3d")
	eq(Portraits.cache_size(), 0, "Settings graphics_3d change clears cache")

	Portraits._store_cached(key_a, tex_a)
	Settings.changed.emit("quality")
	eq(Portraits.cache_size(), 0, "Settings quality change clears cache")

	tr.queue_free()
	Portraits.clear()


func test_post_shader_and_stats_reset() -> void:
	ok(Portraits.POST_SHADER != null, "GPU post-pass shader loads cleanly in headless")
	Portraits.reset_stats()
	eq(Portraits.bake_count(), 0, "reset_stats zeroes bake_count")
	ok(absf(Portraits.avg_bake_ms()) < 0.001, "reset_stats zeroes avg_bake_ms")
	ok(absf(Portraits.avg_setup_ms()) < 0.001, "reset_stats zeroes avg_setup_ms")
	ok(absf(Portraits.avg_readback_ms()) < 0.001, "reset_stats zeroes avg_readback_ms")
