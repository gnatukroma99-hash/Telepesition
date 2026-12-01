extends "res://tests/test_case.gd"
## Verifies UiTokens, Nunito fonts, and both generated themes (night + day).

const ELEMENT_IDS: Array[String] = [
	"fire", "water", "leaf", "bolt", "ice",
	"wind", "earth", "light", "shadow", "star",
]

const EXPECTED_PALETTE_KEYS: Array[String] = [
	"sky_top", "sky_bottom", "bg", "surface", "surface_2", "surface_3",
	"border", "border_strong", "text", "text_dim", "text_faint",
	"accent", "accent_hover", "accent_pressed", "on_accent", "focus",
	"success", "danger", "warning", "info", "overlay", "shadow",
]


func _expected_variations() -> Dictionary:
	var out: Dictionary = {
		"CardPanel": "PanelContainer",
		"InnerPanel": "PanelContainer",
		"TopBarPanel": "PanelContainer",
		"NavBarPanel": "PanelContainer",
		"ChipPanel": "PanelContainer",
		"HudPanel": "PanelContainer",
		"OverlayPanel": "PanelContainer",
		"ShowcasePanel": "PanelContainer",
		"TooltipPanel": "PanelContainer",
		"TurnPlayerChip": "PanelContainer",
		"TurnEnemyChip": "PanelContainer",
		"SelectionFrame": "Panel",
		"ReserveDotAlive": "Panel",
		"ReserveDotActive": "Panel",
		"ReserveDotFainted": "Panel",
		"PrimaryButton": "Button",
		"DangerButton": "Button",
		"GhostButton": "Button",
		"IconButton": "Button",
		"NavButton": "Button",
		"SegmentButton": "Button",
		"ToggleCardButton": "Button",
		"SlotButton": "Button",
		"ChipButton": "Button",
		"HeadingLabel": "Label",
		"TitleLabel": "Label",
		"SubtitleLabel": "Label",
		"DimLabel": "Label",
		"GoldLabel": "Label",
		"ChipLabel": "Label",
		"BadgeLabel": "Label",
		"SuccessLabel": "Label",
		"DangerLabel": "Label",
		"WarningLabel": "Label",
		"InfoLabel": "Label",
		"OutlinedLabel": "Label",
		"TagGoodLabel": "Label",
		"TagBadLabel": "Label",
		"TooltipLabel": "Label",
		"XpBar": "ProgressBar",
		"HpBarPlayer": "ProgressBar",
		"HpBarEnemy": "ProgressBar",
		"HpBarHigh": "ProgressBar",
		"HpBarMid": "ProgressBar",
		"HpBarLow": "ProgressBar",
		"EnergyBar": "ProgressBar",
		"StatBar": "ProgressBar",
	}
	for rar in range(1, 6):
		out["CardPanelR%d" % rar] = "PanelContainer"
		out["RarityPlateR%d" % rar] = "PanelContainer"
		out["CardButtonR%d" % rar] = "Button"
		out["NameLabelR%d" % rar] = "Label"
	for eid in ELEMENT_IDS:
		out["ElementChip_%s" % eid] = "PanelContainer"
		out["SkillButton_%s" % eid] = "Button"
	return out


func test_tokens_and_fonts() -> void:
	eq(UiTokens.NIGHT.size(), EXPECTED_PALETTE_KEYS.size(), "NIGHT palette key count")
	eq(UiTokens.DAY.size(), EXPECTED_PALETTE_KEYS.size(), "DAY palette key count")
	for key in EXPECTED_PALETTE_KEYS:
		ok(UiTokens.NIGHT.has(key), "NIGHT has %s" % key)
		ok(UiTokens.DAY.has(key), "DAY has %s" % key)
		ok(UiTokens.col(key, true) != Color.MAGENTA, "col night %s" % key)
		ok(UiTokens.col(key, false) != Color.MAGENTA, "col day %s" % key)

	for rar in range(1, 6):
		var rc: Color = UiTokens.rarity_color(rar)
		eq(rc, Color(str(GameData.RARITIES[rar]["c"])), "rarity_color %d" % rar)

	for el in range(10):
		eq(UiTokens.element_id(el), ELEMENT_IDS[el], "element_id %d" % el)
		eq(
			UiTokens.element_color(el),
			Color(str(GameData.ELEMENTS[el]["c"])),
			"element_color %d" % el
		)

	for kind in ["regular", "semibold", "extrabold"]:
		var f: Font = UiTokens.font(kind)
		ok(f != null and f != ThemeDB.fallback_font, "font %s loads" % kind)
		if f != null:
			ok(f.has_char("Т".unicode_at(0)), "font %s has Cyrillic T" % kind)
			ok(f.has_char("Ё".unicode_at(0)), "font %s has Cyrillic Yo upper" % kind)
			ok(f.has_char("ё".unicode_at(0)), "font %s has Cyrillic yo lower" % kind)


func test_themes_load_and_have_all_variations() -> void:
	var expected: Dictionary = _expected_variations()
	var paths: Array[String] = ["res://ui/theme.tres", "res://ui/theme_light.tres"]
	for path in paths:
		var th: Theme = load(path) as Theme
		ok(th != null, "theme loads: %s" % path)
		if th == null:
			continue
		ok(th.default_font != null, "%s has default_font" % path)
		ok(th.default_font_size >= 16, "%s default_font_size >= 16" % path)
		for var_name in expected:
			var want_base: String = str(expected[var_name])
			var got_base: String = str(th.get_type_variation_base(StringName(var_name)))
			eq(got_base, want_base, "%s variation %s base" % [path, var_name])


func test_theme_font_sizes_minimum_16() -> void:
	var paths: Array[String] = ["res://ui/theme.tres", "res://ui/theme_light.tres"]
	for path in paths:
		var th: Theme = load(path) as Theme
		ok(th != null, "theme loads for size check: %s" % path)
		if th == null:
			continue
		ok(th.default_font_size >= 16, "%s default_font_size >= 16" % path)
		for type_name in th.get_type_list():
			for item_name in th.get_font_size_list(type_name):
				var sz: int = th.get_font_size(item_name, type_name)
				if type_name == "BadgeLabel":
					eq(sz, UiTokens.FS_BADGE, "%s BadgeLabel font_size == 14" % path)
				else:
					ok(
						sz >= UiTokens.FS_BODY,
						"%s %s.%s size %d >= 16" % [path, type_name, item_name, sz]
					)


func test_night_and_day_differ() -> void:
	var night: Theme = load("res://ui/theme.tres") as Theme
	var day: Theme = load("res://ui/theme_light.tres") as Theme
	ok(night != null and day != null, "both themes load")
	if night == null or day == null:
		return
	var n_txt: Color = night.get_color("font_color", "Label")
	var d_txt: Color = day.get_color("font_color", "Label")
	ok(n_txt.get_luminance() > 0.7, "night label text is light")
	ok(d_txt.get_luminance() < 0.2, "day label text is dark")
	for rar in range(1, 6):
		var v: String = "NameLabelR%d" % rar
		var nc: Color = night.get_color("font_color", v)
		var dc: Color = day.get_color("font_color", v)
		ok(
			dc.get_luminance() < nc.get_luminance(),
			"%s day shade darker than night" % v
		)


func test_button_icon_max_width() -> void:
	var text_buttons: Array[String] = [
		"Button", "PrimaryButton", "DangerButton", "GhostButton", "SegmentButton",
		"ToggleCardButton", "SlotButton", "ChipButton",
	]
	for rar in range(1, 6):
		text_buttons.append("CardButtonR%d" % rar)
	for eid in ELEMENT_IDS:
		text_buttons.append("SkillButton_%s" % eid)

	for path in ["res://ui/theme.tres", "res://ui/theme_light.tres"]:
		var th: Theme = load(path) as Theme
		ok(th != null, "theme loads for icon_max_width: %s" % path)
		if th == null:
			continue
		for tb in text_buttons:
			eq(
				th.get_constant("icon_max_width", tb), 24,
				"%s %s icon_max_width == 24" % [path, tb]
			)
		eq(th.get_constant("icon_max_width", "NavButton"), 28, "%s NavButton == 28" % path)
		eq(th.get_constant("icon_max_width", "IconButton"), 32, "%s IconButton == 32" % path)
		eq(th.get_constant("icon_max_width", "CheckButton"), 0, "%s CheckButton == 0" % path)
		eq(th.get_constant("icon_max_width", "CheckBox"), 0, "%s CheckBox == 0" % path)
		var tog: Texture2D = th.get_icon("checked", "CheckButton")
		ok(tog != null and tog.get_width() >= 50 and tog.get_height() >= 28, "%s toggle size" % path)
		var chk: Texture2D = th.get_icon("checked", "CheckBox")
		ok(chk != null and chk.get_width() >= 26 and chk.get_height() >= 26, "%s check size" % path)


func test_stage3_variation_states() -> void:
	var btn_states: Array[String] = [
		"normal", "hover", "pressed", "hover_pressed", "disabled", "focus",
	]
	for path in ["res://ui/theme.tres", "res://ui/theme_light.tres"]:
		var th: Theme = load(path) as Theme
		ok(th != null, "theme loads for stage3 states: %s" % path)
		if th == null:
			continue
		for bvar in ["ToggleCardButton", "SlotButton", "ChipButton"]:
			for st in btn_states:
				ok(th.has_stylebox(st, bvar), "%s %s has stylebox %s" % [path, bvar, st])
		for pbar in ["HpBarHigh", "HpBarMid", "HpBarLow"]:
			ok(th.has_stylebox("fill", pbar), "%s %s has fill" % [path, pbar])
		for pvar in [
			"TurnPlayerChip", "TurnEnemyChip",
			"ReserveDotAlive", "ReserveDotActive", "ReserveDotFainted",
		]:
			ok(th.has_stylebox("panel", pvar), "%s %s has panel" % [path, pvar])
		for lvar in ["TagGoodLabel", "TagBadLabel"]:
			ok(th.has_stylebox("normal", lvar), "%s %s has normal bg" % [path, lvar])
			ok(th.has_color("font_color", lvar), "%s %s has font_color" % [path, lvar])
