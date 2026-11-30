extends "res://tests/test_case.gd"
## Graphics modes: the setting persists, invalid values are ignored, presets grow with the level,
## viewports get MSAA / 3D scale. Settings.quality is changed directly (no save) and restored.

const TEST_PATH: String = "user://tests_tmp_settings_quality.cfg"
const LEVELS: Array[String] = ["low", "medium", "high", "ultra"]


func _fresh() -> Node:
	var s: Node = load("res://scripts/settings.gd").new()
	s.settings_path = TEST_PATH
	return s


func test_quality_setting_persists() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	var s: Node = _fresh()
	s.load_settings()
	eq(s.quality, "high", "a computer starts on the high mode")
	var got: Array = []
	s.changed.connect(func(k: String) -> void: got.append(k))
	s.set_quality("ultra")
	eq(got, ["quality"], "changed(quality) emitted once")
	s.set_quality("fantastic")
	eq(s.quality, "ultra", "unknown mode ignored")
	var s2: Node = _fresh()
	s2.load_settings()
	eq(s2.quality, "ultra", "mode survives a restart")
	eq(s2.get_value("quality"), "ultra", "get_value(quality)")
	s2.set_value("quality", "low")
	eq(s2.quality, "low", "set_value(quality)")
	s.free()
	s2.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func test_presets_grow_with_the_level() -> void:
	var saved: String = Settings.quality
	var prev: Dictionary = {}
	for q: String in LEVELS:
		Settings.quality = q
		var cur: Dictionary = {
			"msaa": int(GraphicsQuality.msaa()), "scale": GraphicsQuality.scale_3d(),
			"vfx": GraphicsQuality.vfx_density(), "post": GraphicsQuality.post_level(),
			"spring": GraphicsQuality.spring_level(), "world": GraphicsQuality.world_detail(),
			"glow": GraphicsQuality.glow_strength(),
		}
		for k: String in prev:
			ok(float(cur[k]) >= float(prev[k]), "%s does not drop from the level below to %s" % [k, q])
		eq(GraphicsQuality.glow(), q in ["high", "ultra"], "glow only on high/ultra (%s)" % q)
		eq(GraphicsQuality.shadows(), q in ["high", "ultra"], "sun shadows only on high/ultra (%s)" % q)
		ok(GraphicsQuality.display_name() != "", "Russian name for %s" % q)
		prev = cur
	Settings.quality = "low"
	var light: bool = GraphicsQuality.msaa() == Viewport.MSAA_DISABLED
	ok(GraphicsQuality.scale_3d() < 1.0 and light, "low is light")
	Settings.quality = "ultra"
	ok(GraphicsQuality.scale_3d() > 1.0, "ultra supersamples")
	var vp := SubViewport.new()
	GraphicsQuality.apply_to_viewport(vp)
	eq(vp.msaa_3d, GraphicsQuality.msaa(), "viewport MSAA applied")
	near(vp.scaling_3d_scale, GraphicsQuality.scale_3d(), 0.001, "viewport 3D scale applied")
	vp.free()
	Settings.quality = saved
