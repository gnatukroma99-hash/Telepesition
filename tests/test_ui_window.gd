extends "res://tests/test_case.gd"
## Unit tests for UiWindow pure layout/scaling and safe-area margin math.

const UI_WINDOW_SCRIPT: GDScript = preload("res://ui/ui_window.gd")


func test_screen_diagonal_inches() -> void:
	near(
		UI_WINDOW_SCRIPT.screen_diagonal_inches(Vector2i(1920, 1080), 96),
		22.9469, 0.05, "23 inch desktop monitor diagonal"
	)
	near(
		UI_WINDOW_SCRIPT.screen_diagonal_inches(Vector2i(2400, 1080), 400),
		6.5795, 0.05, "6.6 inch phone diagonal"
	)
	eq(UI_WINDOW_SCRIPT.screen_diagonal_inches(Vector2i(1920, 1080), 0), 0.0, "dpi 0 returns 0")
	eq(UI_WINDOW_SCRIPT.screen_diagonal_inches(Vector2i(0, 1080), 96), 0.0, "zero size returns 0")


func test_layout_profile_desktop_and_tablet() -> void:
	var desk: Dictionary = UI_WINDOW_SCRIPT.compute_layout_profile(
		Vector2i(1920, 1080), 96, false
	)
	eq(bool(desk["compact"]), false, "desktop is not compact")
	near(float(desk["scale"]), 1.0, 0.001, "desktop scale is 1.0")

	var tablet: Dictionary = UI_WINDOW_SCRIPT.compute_layout_profile(
		Vector2i(2048, 1536), 264, true
	)
	eq(bool(tablet["compact"]), false, "9.7 inch tablet is not compact")
	near(float(tablet["scale"]), 1.0, 0.001, "tablet scale is 1.0")


func test_layout_profile_phone_and_overrides() -> void:
	var phone: Dictionary = UI_WINDOW_SCRIPT.compute_layout_profile(
		Vector2i(2400, 1080), 400, true
	)
	eq(bool(phone["compact"]), true, "6.6 inch phone triggers compact")
	ok(
		float(phone["scale"]) >= 1.3 and float(phone["scale"]) <= 1.5,
		"phone scale in 1.3..1.5 (got %.2f)" % float(phone["scale"])
	)

	var small_phone: Dictionary = UI_WINDOW_SCRIPT.compute_layout_profile(
		Vector2i(1920, 1080), 440, true
	)
	eq(bool(small_phone["compact"]), true, "5.0 inch phone triggers compact")
	ok(
		float(small_phone["scale"]) > float(phone["scale"]),
		"smaller phone gets larger scale (%.2f > %.2f)"
		% [float(small_phone["scale"]), float(phone["scale"])]
	)

	var forced: Dictionary = UI_WINDOW_SCRIPT.compute_layout_profile(
		Vector2i(1920, 1080), 96, false, true, 1.5
	)
	eq(bool(forced["compact"]), true, "force_compact works on desktop")
	near(float(forced["scale"]), 1.5, 0.001, "force_scale overrides scale")

	var mobile_nodpi: Dictionary = UI_WINDOW_SCRIPT.compute_layout_profile(
		Vector2i(2400, 1080), 0, true
	)
	eq(bool(mobile_nodpi["compact"]), true, "mobile with dpi=0 falls back to compact")
	ok(float(mobile_nodpi["scale"]) >= 1.3, "mobile with dpi=0 falls back to >= 1.3 scale")


func test_safe_area_margin_math() -> void:
	var none_m: Vector4i = UI_WINDOW_SCRIPT.compute_safe_margins(
		Rect2i(0, 0, 1280, 820), Vector2i(0, 0), Vector2i(1280, 820), Vector2(1280.0, 820.0)
	)
	eq(none_m, Vector4i.ZERO, "full safe area yields zero margins")

	var notch_m: Vector4i = UI_WINDOW_SCRIPT.compute_safe_margins(
		Rect2i(120, 0, 2220, 1032), Vector2i(0, 0), Vector2i(2400, 1080), Vector2(1200.0, 540.0)
	)
	eq(notch_m.x, 60, "left notch scaled 0.5x -> 60")
	eq(notch_m.y, 0, "top margin is 0")
	eq(notch_m.z, 30, "right inset (2400 - 2340 = 60) scaled 0.5x -> 30")
	eq(notch_m.w, 24, "bottom bar (1080 - 1032 = 48) scaled 0.5x -> 24")

	var invalid_m: Vector4i = UI_WINDOW_SCRIPT.compute_safe_margins(
		Rect2i(0, 0, 0, 0), Vector2i(0, 0), Vector2i(1280, 820), Vector2(1280.0, 820.0)
	)
	eq(invalid_m, Vector4i.ZERO, "empty safe area yields zero margins")

	var clamped_m: Vector4i = UI_WINDOW_SCRIPT.compute_safe_margins(
		Rect2i(800, 0, 480, 820), Vector2i(0, 0), Vector2i(1280, 820), Vector2(1280.0, 820.0)
	)
	eq(clamped_m.x, 320, "excessive inset clamped to 25% of viewport width")


func test_parse_safe_area_arg() -> void:
	eq(
		UI_WINDOW_SCRIPT.parse_safe_area_arg("96,0,96,0"),
		Vector4i(96, 0, 96, 0),
		"valid safe area arg parsed"
	)
	eq(
		UI_WINDOW_SCRIPT.parse_safe_area_arg(" 12 , 24 , 36 , 48 "),
		Vector4i(12, 24, 36, 48),
		"spaces around numbers trimmed"
	)
	eq(
		UI_WINDOW_SCRIPT.parse_safe_area_arg("0,0,0,0"),
		Vector4i.ZERO,
		"all zeros valid"
	)
	eq(
		UI_WINDOW_SCRIPT.parse_safe_area_arg("-1,0,0,0"),
		Vector4i(-1, -1, -1, -1),
		"negative number rejected"
	)
	eq(
		UI_WINDOW_SCRIPT.parse_safe_area_arg("10,20,30"),
		Vector4i(-1, -1, -1, -1),
		"fewer than 4 values rejected"
	)
	eq(
		UI_WINDOW_SCRIPT.parse_safe_area_arg("10,abc,30,40"),
		Vector4i(-1, -1, -1, -1),
		"non-integer rejected"
	)
	eq(
		UI_WINDOW_SCRIPT.parse_safe_area_arg(""),
		Vector4i(-1, -1, -1, -1),
		"empty string rejected"
	)


func test_symmetric_horizontal_safe_margins() -> void:
	eq(
		UI_WINDOW_SCRIPT.symmetrize_horizontal(Vector4i(96, 8, 12, 24)),
		Vector4i(96, 8, 96, 24),
		"symmetrize_horizontal mirrors larger left inset to right"
	)
	eq(
		UI_WINDOW_SCRIPT.symmetrize_horizontal(Vector4i(0, 10, 72, 16)),
		Vector4i(72, 10, 72, 16),
		"symmetrize_horizontal mirrors larger right inset to left"
	)
	var sym_m: Vector4i = UI_WINDOW_SCRIPT.compute_safe_margins(
		Rect2i(120, 0, 2220, 1032),
		Vector2i(0, 0),
		Vector2i(2400, 1080),
		Vector2(1200.0, 540.0),
		true
	)
	eq(sym_m, Vector4i(60, 0, 60, 24), "phone compute_safe_margins makes left == right == max(l,r)")
