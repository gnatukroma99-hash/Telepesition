class_name ThemeKit
extends RefCounted
## Applies the AFK-3 painted UI kit (R16, UiKit) onto both day and night themes,
## scaling nine-patch margins cleanly for normal and compact/phone layouts.

const NAME_RARITY_NIGHT: Dictionary = {
	1: Color("#e2e8f0"),
	2: Color("#60a5fa"),
	3: Color("#c084fc"),
	4: Color("#fbbf24"),
	5: Color("#f472b6"),
}

const NAME_RARITY_DAY: Dictionary = {
	1: Color("#3f4a5a"),
	2: Color("#1d4ed8"),
	3: Color("#7e22ce"),
	4: Color("#a15200"),
	5: Color("#be185d"),
}

const DARK_GOLD_TXT: Color = Color("#361b08")
const GOLD_OUTLINE: Color = Color("#fff5cc")
const BRONZE_TXT: Color = Color("#fff9ee")
const BRONZE_OUTLINE: Color = Color("#2a1205")
const CRIMSON_OUTLINE: Color = Color("#3b0712")
const DARK_PLATE_BG: Color = Color(0.16, 0.09, 0.25, 0.92)
const GOLD_RIM: Color = Color("#d9aa4e")
const ELEMENT_COUNT: int = 10
const FS_BTN: int = 18
const FS_BTN_PRIMARY: int = 20


static func apply(th: Theme, is_night: bool, compact: bool = false) -> void:
	if th == null:
		return
	var was_blocked: bool = th.is_blocking_signals()
	th.set_block_signals(true)
	var f_reg: Font = UiTokens.font("regular")
	var f_semi: Font = UiTokens.font("semibold")
	var f_bold: Font = UiTokens.font("extrabold")
	th.default_font = f_reg
	th.default_font_size = UiTokens.FS_BODY
	var focus_sb: StyleBoxFlat = _focus_box(is_night)
	_apply_base_controls(th, is_night, compact, f_reg, f_semi, f_bold, focus_sb)
	_apply_panel_variations(th, is_night, compact)
	_apply_button_variations(th, is_night, compact, f_semi, f_bold, focus_sb)
	_apply_label_variations(th, is_night, f_reg, f_semi, f_bold)
	_apply_bar_variations(th, is_night, compact, f_bold)
	_apply_rarity_families(th, is_night, compact, f_semi, f_bold, focus_sb)
	_apply_element_families(th, is_night, compact, f_bold, focus_sb)
	th.set_block_signals(was_blocked)
	if not was_blocked:
		th.emit_changed()


## Creates a kit title banner (plate_winged or ribbon) with a centered readable title label.
static func make_title_banner(
	text: String, piece: String = "plate_winged", compact: bool = false
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "TitleBanner"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.theme_type_variation = (
		&"RibbonBannerPanel" if piece == "ribbon" else &"WingedPlatePanel"
	)
	var lbl := Label.new()
	lbl.name = "BannerLabel"
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.theme_type_variation = &"BannerTitleCompactLabel" if compact else &"BannerTitleLabel"
	panel.add_child(lbl)
	return panel


static func _c(key: String, is_night: bool) -> Color:
	return UiTokens.col(key, is_night)


static func _flat_sb(
	bg: Color,
	radius: int,
	bcol: Color,
	bw: int,
	pad_h: float = 0.0,
	pad_v: float = 0.0,
	sh_size: int = 0,
	sh_off: Vector2 = Vector2.ZERO,
	sh_col: Color = Color.TRANSPARENT,
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bcol
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 10
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	if sh_size > 0:
		sb.shadow_size = sh_size
		sb.shadow_offset = sh_off
		sb.shadow_color = sh_col
	return sb


static func _focus_box(is_night: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color("#ffe066") if is_night else Color("#b45309")
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(UiTokens.R_S + 2)
	sb.set_expand_margin_all(1.0)
	sb.shadow_size = 3
	sb.shadow_color = Color("#192454") if is_night else Color("#fff7e0")
	sb.anti_aliasing = true
	return sb


static func _ensure_var(th: Theme, vname: String, base: String) -> void:
	th.add_type(vname)
	th.set_type_variation(vname, base)


static func _set_btn_colors(
	th: Theme, vname: String, normal: Color, hover: Color, pressed: Color, disabled: Color
) -> void:
	th.set_color("font_color", vname, normal)
	th.set_color("font_hover_color", vname, hover)
	th.set_color("font_pressed_color", vname, pressed)
	th.set_color("font_hover_pressed_color", vname, pressed)
	th.set_color("font_focus_color", vname, normal)
	th.set_color("font_disabled_color", vname, disabled)


static func _set_btn_common(
	th: Theme,
	vname: String,
	fnt: Font,
	outline_col: Color,
	outline_sz: int,
	icon_max: int,
	fs: int = FS_BTN,
) -> void:
	th.set_font("font", vname, fnt)
	th.set_font_size("font_size", vname, fs)
	th.set_color("font_outline_color", vname, outline_col)
	th.set_constant("outline_size", vname, outline_sz)
	th.set_constant("h_separation", vname, UiTokens.SP_1)
	th.set_constant("icon_max_width", vname, icon_max)
	th.set_color("icon_normal_color", vname, Color.WHITE)
	th.set_color("icon_hover_color", vname, Color.WHITE)
	th.set_color("icon_pressed_color", vname, Color.WHITE)
	th.set_color("icon_hover_pressed_color", vname, Color.WHITE)
	th.set_color("icon_focus_color", vname, Color.WHITE)
	th.set_color("icon_disabled_color", vname, Color(1.0, 1.0, 1.0, 0.45))


static func _apply_base_controls(
	th: Theme,
	is_night: bool,
	compact: bool,
	f_reg: Font,
	f_semi: Font,
	f_bold: Font,
	focus_sb: StyleBoxFlat,
) -> void:
	var b_sc: float = 0.38 if compact else 0.44
	var b_ph: float = 16.0 if compact else 20.0
	var b_pv: float = 15.0 if compact else 14.0
	var btn_n: StyleBoxTexture = ThemeKitBoxes.kit_box("btn_gold", b_sc, b_ph, b_pv)
	var btn_h: StyleBoxTexture = ThemeKitBoxes.kit_box(
		"btn_gold", b_sc, b_ph, b_pv, Color(1.12, 1.10, 1.04)
	)
	var btn_p: StyleBoxTexture = ThemeKitBoxes.kit_box(
		"btn_gold", b_sc, b_ph, b_pv, Color(0.84, 0.80, 0.76), 2.0
	)
	var btn_d: StyleBoxTexture = ThemeKitBoxes.desaturated_box(
		"btn_gold", b_sc, b_ph, b_pv, is_night
	)
	var dis_on_gold: Color = Color("#2f2824") if not is_night else Color("#d8d0e4")
	_set_btn_common(th, "Button", f_bold, GOLD_OUTLINE, 2, 24, FS_BTN)
	_set_btn_colors(th, "Button", DARK_GOLD_TXT, DARK_GOLD_TXT, DARK_GOLD_TXT, dis_on_gold)
	th.set_stylebox("normal", "Button", btn_n)
	th.set_stylebox("hover", "Button", btn_h)
	th.set_stylebox("pressed", "Button", btn_p)
	th.set_stylebox("hover_pressed", "Button", btn_p)
	th.set_stylebox("disabled", "Button", btn_d)
	th.set_stylebox("focus", "Button", focus_sb)

	_set_btn_common(th, "OptionButton", f_bold, GOLD_OUTLINE, 2, 24, FS_BTN)
	_set_btn_colors(th, "OptionButton", DARK_GOLD_TXT, DARK_GOLD_TXT, DARK_GOLD_TXT, dis_on_gold)
	th.set_stylebox("normal", "OptionButton", btn_n)
	th.set_stylebox("hover", "OptionButton", btn_h)
	th.set_stylebox("pressed", "OptionButton", btn_p)
	th.set_stylebox("disabled", "OptionButton", btn_d)
	th.set_stylebox("focus", "OptionButton", focus_sb)

	th.set_font("font", "Label", f_reg)
	th.set_font_size("font_size", "Label", UiTokens.FS_BODY)
	th.set_color("font_color", "Label", _c("text", is_night))
	th.set_color("font_outline_color", "Label", UiTokens.OUTLINE)
	th.set_constant("outline_size", "Label", 0)

	th.set_color("default_color", "RichTextLabel", _c("text", is_night))
	th.set_font("normal_font", "RichTextLabel", f_reg)
	th.set_font("bold_font", "RichTextLabel", f_bold)

	var p_sc: float = 0.26 if compact else 0.34
	var p_ph: float = 16.0 if compact else 24.0
	var p_pv: float = 14.0 if compact else 20.0
	th.set_stylebox(
		"panel", "PanelContainer", ThemeKitBoxes.parchment_box(is_night, p_sc, p_ph, p_pv)
	)
	th.set_stylebox(
		"panel", "Panel", ThemeKitBoxes.parchment_box(is_night, p_sc, 0.0, 0.0)
	)

	var tip_sc: float = 0.20 if compact else 0.24
	_ensure_var(th, "TooltipPanel", "PanelContainer")
	th.set_stylebox(
		"panel", "TooltipPanel", ThemeKitBoxes.parchment_box(is_night, tip_sc, 16.0, 12.0)
	)
	_ensure_var(th, "TooltipLabel", "Label")
	th.set_font("font", "TooltipLabel", f_semi)
	th.set_font_size("font_size", "TooltipLabel", UiTokens.FS_BODY)
	th.set_color("font_color", "TooltipLabel", _c("text", is_night))

	var sep_col: Color = GOLD_RIM
	sep_col.a = 0.55 if is_night else 0.65
	var hsep := StyleBoxLine.new()
	hsep.color = sep_col
	hsep.thickness = 2
	th.set_stylebox("separator", "HSeparator", hsep)
	var vsep := StyleBoxLine.new()
	vsep.color = sep_col
	vsep.thickness = 2
	vsep.vertical = true
	th.set_stylebox("separator", "VSeparator", vsep)

	var txt_c: Color = _c("text", is_night)
	var dis_txt: Color = _c("text_faint", is_night)
	dis_txt.a = 0.58
	for tog_t: String in ["CheckBox", "CheckButton"]:
		_set_btn_colors(th, tog_t, txt_c, txt_c, txt_c, dis_txt)
		th.set_constant("outline_size", tog_t, 0)
		th.set_constant("icon_max_width", tog_t, 0)

	var in_bg: Color = Color("#180f2e") if is_night else Color("#fbf3e0")
	var in_n: StyleBoxFlat = _flat_sb(in_bg, UiTokens.R_S, _c("border", is_night), 2, 14.0, 10.0)
	th.set_stylebox("normal", "LineEdit", in_n)
	th.set_color("font_color", "LineEdit", txt_c)
	th.set_color("font_placeholder_color", "LineEdit", _c("text_faint", is_night))


static func _apply_panel_variations(th: Theme, is_night: bool, compact: bool) -> void:
	var c_sc: float = 0.26 if compact else 0.34
	var c_ph: float = 16.0 if compact else 24.0
	var c_pv: float = 14.0 if compact else 22.0
	_ensure_var(th, "CardPanel", "PanelContainer")
	th.set_stylebox("panel", "CardPanel", ThemeKitBoxes.parchment_box(is_night, c_sc, c_ph, c_pv))

	var i_sc: float = 0.20 if compact else 0.25
	var i_ph: float = 12.0 if compact else 16.0
	var i_pv: float = 10.0 if compact else 14.0
	var i_tint: Color = Color.WHITE if is_night else Color(0.95, 0.90, 0.81)
	_ensure_var(th, "InnerPanel", "PanelContainer")
	th.set_stylebox(
		"panel", "InnerPanel",
		ThemeKitBoxes.parchment_box(is_night, i_sc, i_ph, i_pv, 0.78, i_tint),
	)

	var s_sc: float = 0.22 if compact else 0.28
	var s_tint: Color = Color.WHITE if is_night else Color(0.93, 0.88, 0.79)
	_ensure_var(th, "ShowcasePanel", "PanelContainer")
	th.set_stylebox(
		"panel", "ShowcasePanel",
		ThemeKitBoxes.parchment_box(is_night, s_sc, 10.0, 10.0, 0.68, s_tint),
	)

	_ensure_var(th, "OverlayPanel", "PanelContainer")
	th.set_stylebox(
		"panel", "OverlayPanel", _flat_sb(_c("overlay", is_night), 0, Color.TRANSPARENT, 0)
	)

	_ensure_var(th, "TopBarPanel", "PanelContainer")
	var tb_ph: float = 8.0 if compact else 14.0
	var tb_pv: float = 4.0 if compact else 6.0
	th.set_stylebox(
		"panel", "TopBarPanel",
		ThemeKitBoxes.dark_gradient_box(0.60 if is_night else 0.46, tb_ph, tb_pv),
	)

	_ensure_var(th, "NavBarPanel", "PanelContainer")
	var nav_empty := StyleBoxEmpty.new()
	th.set_stylebox("panel", "NavBarPanel", nav_empty)

	var chip_bg: Color = Color("#2a1945") if is_night else Color("#f4e5c3")
	var chip_b: Color = GOLD_RIM if is_night else Color("#b5832e")
	_ensure_var(th, "ChipPanel", "PanelContainer")
	th.set_stylebox(
		"panel", "ChipPanel", _flat_sb(chip_bg, UiTokens.R_L, chip_b, 2, 12.0, 5.0)
	)

	_ensure_var(th, "DarkPlatePanel", "PanelContainer")
	var dp_sh := Color(0.05, 0.02, 0.10, 0.55)
	th.set_stylebox(
		"panel", "DarkPlatePanel",
		_flat_sb(DARK_PLATE_BG, UiTokens.R_L, GOLD_RIM, 2, 10.0, 4.0, 6, Vector2(0, 2), dp_sh),
	)

	var hud_bg: Color = Color(0.11, 0.06, 0.21, 0.88) if is_night else Color(0.97, 0.93, 0.83, 0.94)
	_ensure_var(th, "HudPanel", "PanelContainer")
	var hud_sh: Color = _c("shadow", is_night)
	th.set_stylebox(
		"panel", "HudPanel",
		_flat_sb(hud_bg, UiTokens.R_S, GOLD_RIM, 2, 12.0, 8.0, 8, Vector2(0, 3), hud_sh),
	)

	_ensure_var(th, "WingedPlatePanel", "PanelContainer")
	var wp_sc: float = 0.24 if compact else 0.30
	var wp_ph: float = 44.0 if compact else 56.0
	var wp_pv: float = 10.0 if compact else 13.0
	th.set_stylebox(
		"panel", "WingedPlatePanel", ThemeKitBoxes.kit_box("plate_winged", wp_sc, wp_ph, wp_pv)
	)

	_ensure_var(th, "RibbonBannerPanel", "PanelContainer")
	var rb_sc: float = 0.25 if compact else 0.32
	th.set_stylebox(
		"panel", "RibbonBannerPanel",
		ThemeKitBoxes.kit_box("ribbon", rb_sc, 42.0 if compact else 54.0, 10.0 if compact else 14.0),
	)

	_ensure_var(th, "CircleMaskPanel", "Panel")
	th.set_stylebox("panel", "CircleMaskPanel", _flat_sb(Color.WHITE, 999, Color.TRANSPARENT, 0))


static func _apply_button_variations(
	th: Theme, is_night: bool, compact: bool, f_semi: Font, f_bold: Font, focus_sb: StyleBoxFlat
) -> void:
	var dis_dark: Color = Color("#2f2824") if not is_night else Color("#d8d0e4")
	var dis_light: Color = Color("#e5e0ec") if is_night else Color("#f2ece4")

	# PrimaryButton = chunky winged gold button (btn_gold_big, 60-64 px normal / >= 56 compact)
	var p_sc: float = 0.32 if compact else 0.38
	var p_ph: float = 28.0 if compact else 38.0
	var p_pv: float = 15.0 if compact else 17.0
	_ensure_var(th, "PrimaryButton", "Button")
	_set_btn_common(th, "PrimaryButton", f_bold, GOLD_OUTLINE, 2, 24, FS_BTN_PRIMARY)
	_set_btn_colors(th, "PrimaryButton", DARK_GOLD_TXT, DARK_GOLD_TXT, DARK_GOLD_TXT, dis_dark)
	th.set_stylebox("normal", "PrimaryButton", ThemeKitBoxes.kit_box("btn_gold_big", p_sc, p_ph, p_pv))
	th.set_stylebox(
		"hover", "PrimaryButton",
		ThemeKitBoxes.kit_box("btn_gold_big", p_sc, p_ph, p_pv, Color(1.13, 1.10, 1.04)),
	)
	th.set_stylebox(
		"pressed", "PrimaryButton",
		ThemeKitBoxes.kit_box("btn_gold_big", p_sc, p_ph, p_pv, Color(0.84, 0.80, 0.76), 2.0),
	)
	th.set_stylebox(
		"disabled", "PrimaryButton",
		ThemeKitBoxes.desaturated_box("btn_gold_big", p_sc, p_ph, p_pv, is_night),
	)
	th.set_stylebox("focus", "PrimaryButton", focus_sb)

	# GhostButton / secondary = chunky painted bronze button (btn_bronze)
	var g_sc: float = 0.36 if compact else 0.42
	var g_ph: float = 16.0 if compact else 20.0
	var g_pv: float = 15.0 if compact else 14.0
	_ensure_var(th, "GhostButton", "Button")
	_set_btn_common(th, "GhostButton", f_bold, BRONZE_OUTLINE, 4, 24, FS_BTN)
	_set_btn_colors(th, "GhostButton", BRONZE_TXT, Color.WHITE, BRONZE_TXT, dis_light)
	th.set_stylebox(
		"normal", "GhostButton",
		ThemeKitBoxes.kit_box("btn_bronze", g_sc, g_ph, g_pv, Color(0.92, 0.88, 0.84)),
	)
	th.set_stylebox(
		"hover", "GhostButton",
		ThemeKitBoxes.kit_box("btn_bronze", g_sc, g_ph, g_pv, Color(1.08, 1.05, 1.00)),
	)
	th.set_stylebox(
		"pressed", "GhostButton",
		ThemeKitBoxes.kit_box("btn_bronze", g_sc, g_ph, g_pv, Color(0.78, 0.74, 0.70), 2.0),
	)
	th.set_stylebox(
		"disabled", "GhostButton",
		ThemeKitBoxes.desaturated_box("btn_bronze", g_sc, g_ph, g_pv, is_night),
	)
	th.set_stylebox("focus", "GhostButton", focus_sb)

	# DangerButton = chunky ruby-crimson button (btn_red.png in btn_bronze family)
	_ensure_var(th, "DangerButton", "Button")
	_set_btn_common(th, "DangerButton", f_bold, CRIMSON_OUTLINE, 4, 24, FS_BTN)
	_set_btn_colors(th, "DangerButton", Color("#fff8f8"), Color.WHITE, Color("#ffe4e8"), dis_light)
	th.set_stylebox(
		"normal", "DangerButton", ThemeKitBoxes.crimson_button_box(g_sc, g_ph, g_pv)
	)
	th.set_stylebox(
		"hover", "DangerButton",
		ThemeKitBoxes.crimson_button_box(g_sc, g_ph, g_pv, Color(1.14, 1.08, 1.08)),
	)
	th.set_stylebox(
		"pressed", "DangerButton",
		ThemeKitBoxes.crimson_button_box(g_sc, g_ph, g_pv, Color(0.82, 0.78, 0.78), 2.0),
	)
	th.set_stylebox(
		"disabled", "DangerButton",
		ThemeKitBoxes.desaturated_box("btn_bronze", g_sc, g_ph, g_pv, is_night),
	)
	th.set_stylebox("focus", "DangerButton", focus_sb)

	# IconButton = compact gold button
	var ic_sc: float = 0.28 if compact else 0.34
	_ensure_var(th, "IconButton", "Button")
	_set_btn_common(th, "IconButton", f_bold, GOLD_OUTLINE, 2, 32, FS_BTN)
	_set_btn_colors(th, "IconButton", DARK_GOLD_TXT, DARK_GOLD_TXT, DARK_GOLD_TXT, dis_dark)
	th.set_stylebox("normal", "IconButton", ThemeKitBoxes.kit_box("btn_gold", ic_sc, 8.0, 8.0))
	th.set_stylebox(
		"hover", "IconButton",
		ThemeKitBoxes.kit_box("btn_gold", ic_sc, 8.0, 8.0, Color(1.12, 1.10, 1.04)),
	)
	th.set_stylebox(
		"pressed", "IconButton",
		ThemeKitBoxes.kit_box("btn_gold", ic_sc, 8.0, 8.0, Color(0.84, 0.80, 0.76), 2.0),
	)
	th.set_stylebox(
		"disabled", "IconButton", ThemeKitBoxes.desaturated_box("btn_gold", ic_sc, 8.0, 8.0, is_night)
	)
	th.set_stylebox("focus", "IconButton", focus_sb)

	# MedallionButton = round gold medallion (medal_empty) for settings / time / close
	_ensure_var(th, "MedallionButton", "Button")
	_set_btn_common(th, "MedallionButton", f_bold, BRONZE_OUTLINE, 2, 28)
	_set_btn_colors(th, "MedallionButton", BRONZE_TXT, Color.WHITE, BRONZE_TXT, dis_light)
	th.set_stylebox("normal", "MedallionButton", ThemeKitBoxes.medallion_box(10.0))
	th.set_stylebox(
		"hover", "MedallionButton", ThemeKitBoxes.medallion_box(10.0, Color(1.12, 1.10, 1.04))
	)
	th.set_stylebox(
		"pressed", "MedallionButton",
		ThemeKitBoxes.medallion_box(10.0, Color(0.86, 0.82, 0.78), 2.0),
	)
	th.set_stylebox(
		"disabled", "MedallionButton", ThemeKitBoxes.medallion_box(10.0, Color(0.7, 0.7, 0.75, 0.7))
	)
	th.set_stylebox("focus", "MedallionButton", focus_sb)

	# NavButton = transparent hit target (NavBar draws medallions + glow + plate)
	_ensure_var(th, "NavButton", "Button")
	_set_btn_common(th, "NavButton", f_bold, BRONZE_OUTLINE, 2, 28)
	var nav_empty := StyleBoxEmpty.new()
	var nav_hov_bg := Color(1.0, 0.92, 0.65, 0.10)
	var nav_hov: StyleBoxFlat = _flat_sb(nav_hov_bg, UiTokens.R_M, Color.TRANSPARENT, 0)
	th.set_stylebox("normal", "NavButton", nav_empty)
	th.set_stylebox("hover", "NavButton", nav_hov)
	th.set_stylebox("pressed", "NavButton", nav_empty)
	th.set_stylebox("hover_pressed", "NavButton", nav_hov)
	th.set_stylebox("disabled", "NavButton", nav_empty)
	th.set_stylebox("focus", "NavButton", focus_sb)

	_ensure_var(th, "ClearHitButton", "Button")
	_set_btn_common(th, "ClearHitButton", f_bold, BRONZE_OUTLINE, 2, 24)
	th.set_stylebox("normal", "ClearHitButton", nav_empty)
	th.set_stylebox("hover", "ClearHitButton", nav_hov)
	th.set_stylebox("pressed", "ClearHitButton", nav_empty)
	th.set_stylebox("disabled", "ClearHitButton", nav_empty)
	th.set_stylebox("focus", "ClearHitButton", focus_sb)

	_apply_toggle_buttons(th, is_night, compact, f_semi, f_bold, focus_sb, dis_light)


static func _apply_toggle_buttons(
	th: Theme,
	is_night: bool,
	compact: bool,
	f_semi: Font,
	f_bold: Font,
	focus_sb: StyleBoxFlat,
	dis_light: Color,
) -> void:
	var s_sc: float = 0.25 if compact else 0.32
	var s_ph: float = 12.0 if compact else 14.0
	var s_pv: float = 10.0 if compact else 11.0
	var seg_n: StyleBoxTexture = ThemeKitBoxes.kit_box(
		"btn_bronze", s_sc, s_ph, s_pv, Color(0.82, 0.77, 0.73)
	)
	var seg_h: StyleBoxTexture = ThemeKitBoxes.kit_box(
		"btn_bronze", s_sc, s_ph, s_pv, Color(0.98, 0.94, 0.89)
	)
	var seg_p: StyleBoxTexture = ThemeKitBoxes.kit_box("btn_gold", s_sc, s_ph, s_pv)
	var seg_d: StyleBoxTexture = ThemeKitBoxes.desaturated_box(
		"btn_bronze", s_sc, s_ph, s_pv, is_night
	)
	var ch_n: StyleBoxTexture = ThemeKitBoxes.kit_box(
		"btn_bronze", 0.28, 12.0, 7.0, Color(0.84, 0.79, 0.75)
	)
	var ch_h: StyleBoxTexture = ThemeKitBoxes.kit_box(
		"btn_bronze", 0.28, 12.0, 7.0, Color(1.0, 0.96, 0.92)
	)
	var ch_p: StyleBoxTexture = ThemeKitBoxes.kit_box("btn_gold", 0.28, 12.0, 7.0)
	for vname: String in ["SegmentButton", "ChipButton"]:
		_ensure_var(th, vname, "Button")
		var is_seg: bool = vname == "SegmentButton"
		_set_btn_common(
			th, vname, f_bold if is_seg else f_semi,
			Color(0.20, 0.10, 0.03, 0.50), 0, 24, FS_BTN if is_seg else UiTokens.FS_BODY,
		)
		_set_btn_colors(th, vname, Color("#fffaf0"), Color.WHITE, DARK_GOLD_TXT, dis_light)
		th.set_stylebox("normal", vname, seg_n if is_seg else ch_n)
		th.set_stylebox("hover", vname, seg_h if is_seg else ch_h)
		th.set_stylebox("pressed", vname, seg_p if is_seg else ch_p)
		th.set_stylebox("hover_pressed", vname, seg_p if is_seg else ch_p)
		th.set_stylebox("disabled", vname, seg_d)
		th.set_stylebox("focus", vname, focus_sb)

	var tc_sc: float = 0.28 if compact else 0.36
	var tc_n: StyleBoxTexture = ThemeKitBoxes.parchment_box(is_night, tc_sc, 14.0, 10.0)
	var tc_h: StyleBoxTexture = ThemeKitBoxes.parchment_box(
		is_night, tc_sc, 14.0, 10.0, 1.0, Color(1.08, 1.06, 1.02)
	)
	var tc_p: StyleBoxTexture = ThemeKitBoxes.rarity_card_box(4, is_night, tc_sc, 14.0, 10.0)
	var tc_d: StyleBoxTexture = ThemeKitBoxes.desaturated_box(
		"panel_parchment", tc_sc, 14.0, 10.0, is_night
	)
	for vname: String in ["ToggleCardButton", "SlotButton"]:
		_ensure_var(th, vname, "Button")
		_set_btn_common(th, vname, f_semi, UiTokens.OUTLINE, 0, 24)
		var txt: Color = _c("text", is_night)
		_set_btn_colors(th, vname, txt, txt, txt, dis_light)
		th.set_stylebox("normal", vname, tc_n)
		th.set_stylebox("hover", vname, tc_h)
		th.set_stylebox("pressed", vname, tc_p)
		th.set_stylebox("hover_pressed", vname, tc_p)
		th.set_stylebox("disabled", vname, tc_d)
		th.set_stylebox("focus", vname, focus_sb)


static func _apply_label_variations(
	th: Theme, is_night: bool, f_reg: Font, f_semi: Font, f_bold: Font
) -> void:
	var txt: Color = _c("text", is_night)
	var sh: Color = _c("shadow", is_night)
	_set_label_var(th, "HeadingLabel", f_bold, UiTokens.FS_HEAD, txt, sh, 2)
	_set_label_var(th, "TitleLabel", f_bold, UiTokens.FS_TITLE, txt, sh, 1)
	_set_label_var(th, "SubtitleLabel", f_semi, UiTokens.FS_SUB, txt)
	_set_label_var(th, "DimLabel", f_reg, UiTokens.FS_BODY, _c("text_dim", is_night))
	var gold_col: Color = UiTokens.GOLD if is_night else Color("#8f4b00")
	_set_label_var(
		th, "GoldLabel", f_bold, UiTokens.FS_BODY, gold_col,
		UiTokens.OUTLINE if is_night else Color.TRANSPARENT, 1 if is_night else 0,
	)
	_set_label_var(th, "ChipLabel", f_semi, UiTokens.FS_BODY, txt)
	_ensure_var(th, "BadgeLabel", "Label")
	th.set_font("font", "BadgeLabel", f_bold)
	th.set_font_size("font_size", "BadgeLabel", UiTokens.FS_BADGE)
	th.set_color("font_color", "BadgeLabel", Color.WHITE if is_night else txt)
	th.set_color("font_outline_color", "BadgeLabel", UiTokens.OUTLINE)
	th.set_constant("outline_size", "BadgeLabel", 3 if is_night else 0)

	for pair: Array in [
		["SuccessLabel", "success"], ["DangerLabel", "danger"],
		["WarningLabel", "warning"], ["InfoLabel", "info"],
	]:
		_set_label_var(th, str(pair[0]), f_semi, UiTokens.FS_BODY, _c(str(pair[1]), is_night))

	_ensure_var(th, "OutlinedLabel", "Label")
	th.set_font("font", "OutlinedLabel", f_bold)
	th.set_font_size("font_size", "OutlinedLabel", UiTokens.FS_BODY)
	th.set_color("font_color", "OutlinedLabel", Color("#ffffff"))
	th.set_color("font_outline_color", "OutlinedLabel", UiTokens.OUTLINE)
	th.set_constant("outline_size", "OutlinedLabel", 5)

	# Title label on parchment ribbons/plates (always dark brown on warm parchment)
	for cfg: Array in [
		["BannerTitleLabel", UiTokens.FS_TITLE], ["BannerTitleCompactLabel", UiTokens.FS_SUB],
	]:
		var bname: String = str(cfg[0])
		_ensure_var(th, bname, "Label")
		th.set_font("font", bname, f_bold)
		th.set_font_size("font_size", bname, int(cfg[1]))
		th.set_color("font_color", bname, DARK_GOLD_TXT)
		th.set_color("font_outline_color", bname, GOLD_OUTLINE)
		th.set_constant("outline_size", bname, 2)

	# Crisp labels on dark purple-gold plates (TopBar / NavBar) in both day & night
	_ensure_var(th, "DarkPlateLabel", "Label")
	th.set_font("font", "DarkPlateLabel", f_bold)
	th.set_font_size("font_size", "DarkPlateLabel", UiTokens.FS_BODY)
	th.set_color("font_color", "DarkPlateLabel", Color("#fff6e3"))
	th.set_color("font_outline_color", "DarkPlateLabel", UiTokens.OUTLINE)
	th.set_constant("outline_size", "DarkPlateLabel", 3)

	_ensure_var(th, "DarkPlateGoldLabel", "Label")
	th.set_font("font", "DarkPlateGoldLabel", f_bold)
	th.set_font_size("font_size", "DarkPlateGoldLabel", UiTokens.FS_BODY)
	th.set_color("font_color", "DarkPlateGoldLabel", Color("#ffd84d"))
	th.set_color("font_outline_color", "DarkPlateGoldLabel", UiTokens.OUTLINE)
	th.set_constant("outline_size", "DarkPlateGoldLabel", 3)

	# Labels inside painted gold / bronze / element buttons (the plates stay light at night too):
	# the same pairs as the SkillButton_* button text, so they read on every plate.
	var on_out: Color = BRONZE_OUTLINE if is_night else GOLD_OUTLINE
	var on_dim: Color = Color("#f6e9d2") if is_night else Color("#4a2c12")
	for cfg: Array in [
		["OnPlateLabel", f_bold, BRONZE_TXT if is_night else DARK_GOLD_TXT, 4 if is_night else 2],
		["OnPlateDimLabel", f_semi, on_dim, 3 if is_night else 2],
	]:
		var on_name: String = str(cfg[0])
		_ensure_var(th, on_name, "Label")
		th.set_font("font", on_name, cfg[1] as Font)
		th.set_font_size("font_size", on_name, UiTokens.FS_BODY)
		th.set_color("font_color", on_name, cfg[2] as Color)
		th.set_color("font_outline_color", on_name, on_out)
		th.set_constant("outline_size", on_name, int(cfg[3]))


static func _set_label_var(
	th: Theme,
	vname: String,
	fnt: Font,
	fs: int,
	col: Color,
	sh_col: Color = Color.TRANSPARENT,
	sh_y: int = 0,
) -> void:
	_ensure_var(th, vname, "Label")
	th.set_font("font", vname, fnt)
	th.set_font_size("font_size", vname, fs)
	th.set_color("font_color", vname, col)
	th.set_color("font_shadow_color", vname, sh_col)
	th.set_constant("shadow_offset_y", vname, sh_y)


static func _apply_bar_variations(
	th: Theme, is_night: bool, compact: bool, f_bold: Font
) -> void:
	var b_sc: float = 0.28 if compact else 0.34
	var bg_sb: StyleBoxTexture = ThemeKitBoxes.bar_empty_box(b_sc)
	th.set_font("font", "ProgressBar", f_bold)
	th.set_font_size("font_size", "ProgressBar", UiTokens.FS_BODY)
	th.set_color("font_color", "ProgressBar", Color.WHITE)
	th.set_color("font_outline_color", "ProgressBar", UiTokens.OUTLINE)
	th.set_constant("outline_size", "ProgressBar", 4)
	th.set_stylebox("background", "ProgressBar", bg_sb)
	th.set_stylebox("fill", "ProgressBar", ThemeKitBoxes.bar_fill_box(b_sc, Color("#ffce47")))

	var bars: Dictionary = {
		"XpBar": Color("#48c6ff") if is_night else Color("#2aa8f2"),
		"HpBarPlayer": Color("#34d975") if is_night else Color("#22c55e"),
		"HpBarEnemy": Color("#f43f5e") if is_night else Color("#e11d48"),
		"HpBarHigh": Color("#34d975") if is_night else Color("#22c55e"),
		"HpBarMid": Color("#fbbf24") if is_night else Color("#eab308"),
		"HpBarLow": Color("#f43f5e") if is_night else Color("#e11d48"),
		"EnergyBar": Color("#c084fc") if is_night else Color("#a855f7"),
		"StatBar": Color("#ffb938") if is_night else Color("#e89b1e"),
	}
	for vname: String in bars:
		_ensure_var(th, vname, "ProgressBar")
		th.set_stylebox("background", vname, bg_sb)
		th.set_stylebox("fill", vname, ThemeKitBoxes.bar_fill_box(b_sc, bars[vname] as Color))


static func _apply_rarity_families(
	th: Theme, is_night: bool, compact: bool, f_semi: Font, f_bold: Font, focus_sb: StyleBoxFlat
) -> void:
	var name_map: Dictionary = NAME_RARITY_NIGHT if is_night else NAME_RARITY_DAY
	var r_sc: float = 0.28 if compact else 0.36
	var r_ph: float = 12.0 if compact else 16.0
	var r_pv: float = 10.0 if compact else 14.0
	var surf: Color = _c("surface", is_night)
	var txt: Color = _c("text", is_night)
	var dis_txt: Color = _c("text_faint", is_night)
	dis_txt.a = 0.58

	for rar in range(1, 6):
		var rc: Color = UiTokens.rarity_color(rar)
		var cp_name: String = "CardPanelR%d" % rar
		_ensure_var(th, cp_name, "PanelContainer")
		th.set_stylebox(
			"panel", cp_name, ThemeKitBoxes.rarity_card_box(rar, is_night, r_sc, r_ph, r_pv)
		)

		var rp_name: String = "RarityPlateR%d" % rar
		_ensure_var(th, rp_name, "PanelContainer")
		var plate_bg: Color = surf.lerp(rc, 0.30 if is_night else 0.16)
		var plate_b: Color = rc if is_night else rc.darkened(0.18)
		th.set_stylebox("panel", rp_name, _flat_sb(plate_bg, UiTokens.R_L, plate_b, 2, 12.0, 5.0))

		var cb_name: String = "CardButtonR%d" % rar
		_ensure_var(th, cb_name, "Button")
		_set_btn_common(th, cb_name, f_semi, UiTokens.OUTLINE, 0, 24)
		_set_btn_colors(th, cb_name, txt, txt, txt, dis_txt)
		th.set_stylebox(
			"normal", cb_name, ThemeKitBoxes.rarity_card_box(rar, is_night, r_sc, 10.0, 10.0)
		)
		th.set_stylebox(
			"hover", cb_name,
			ThemeKitBoxes.rarity_card_box(rar, is_night, r_sc, 10.0, 10.0, Color(1.10, 1.08, 1.04)),
		)
		th.set_stylebox(
			"pressed", cb_name,
			ThemeKitBoxes.rarity_card_box(rar, is_night, r_sc, 10.0, 10.0, Color(0.92, 0.90, 0.88), 2.0),
		)
		th.set_stylebox(
			"hover_pressed", cb_name,
			ThemeKitBoxes.rarity_card_box(rar, is_night, r_sc, 10.0, 10.0, Color(1.06, 1.04, 1.0)),
		)
		th.set_stylebox(
			"disabled", cb_name,
			ThemeKitBoxes.desaturated_rarity_card_box(rar, is_night, r_sc, 10.0, 10.0),
		)
		th.set_stylebox("focus", cb_name, focus_sb)

		var nl_name: String = "NameLabelR%d" % rar
		_set_label_var(
			th, nl_name, f_bold, UiTokens.FS_SUB, name_map[rar] as Color,
			_c("shadow", is_night) if is_night else Color.TRANSPARENT, 1 if is_night else 0,
		)


static func _apply_element_families(
	th: Theme, is_night: bool, compact: bool, f_bold: Font, focus_sb: StyleBoxFlat
) -> void:
	var surf: Color = _c("surface", is_night)
	var sk_sc: float = 0.30 if compact else 0.38
	var dis_txt: Color = Color("#b8b2c4") if is_night else Color("#574e46")
	var sk_dis: StyleBoxTexture = ThemeKitBoxes.desaturated_box(
		"btn_bronze", sk_sc, 14.0, 10.0, is_night
	)

	for i in range(ELEMENT_COUNT):
		var eid: String = UiTokens.element_id(i)
		var ec: Color = UiTokens.element_color(i)
		var chip_name: String = "ElementChip_%s" % eid
		_ensure_var(th, chip_name, "PanelContainer")
		var chip_bg: Color = surf.lerp(ec, 0.28 if is_night else 0.16)
		var chip_b: Color = ec if is_night else ec.darkened(0.24)
		th.set_stylebox("panel", chip_name, _flat_sb(chip_bg, UiTokens.R_L, chip_b, 2, 12.0, 5.0))

		var sk_name: String = "SkillButton_%s" % eid
		_ensure_var(th, sk_name, "Button")
		var sk_txt: Color = BRONZE_TXT if is_night else DARK_GOLD_TXT
		var sk_out: Color = BRONZE_OUTLINE if is_night else GOLD_OUTLINE
		_set_btn_common(th, sk_name, f_bold, sk_out, 3 if is_night else 2, 24, FS_BTN)
		_set_btn_colors(th, sk_name, sk_txt, sk_txt, sk_txt, dis_txt)
		th.set_stylebox(
			"normal", sk_name, ThemeKitBoxes.element_button_box(eid, ec, is_night, sk_sc, 14.0, 10.0)
		)
		th.set_stylebox(
			"hover", sk_name,
			ThemeKitBoxes.element_button_box(
				eid, ec, is_night, sk_sc, 14.0, 10.0, Color(1.14, 1.12, 1.06)
			),
		)
		th.set_stylebox(
			"pressed", sk_name,
			ThemeKitBoxes.element_button_box(
				eid, ec, is_night, sk_sc, 14.0, 10.0, Color(0.84, 0.80, 0.78), 2.0
			),
		)
		th.set_stylebox("disabled", sk_name, sk_dis)
		th.set_stylebox("focus", sk_name, focus_sb)
