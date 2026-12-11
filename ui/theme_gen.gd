@tool
extends ProgrammaticTheme
## Generates ui/theme.tres (night) and ui/theme_light.tres (day) from UiTokens.
## Run headless:
##   Godot --headless --path . --script res://ui/theme_gen_run.gd

const VERBOSITY: int = Verbosity.QUIET

const NAME_RARITY_NIGHT: Dictionary = {
	1: Color("#cbd5e1"),
	2: Color("#60a5fa"),
	3: Color("#c084fc"),
	4: Color("#fbbf24"),
	5: Color("#f472b6"),
}

const NAME_RARITY_DAY: Dictionary = {
	1: Color("#475569"),
	2: Color("#1d4ed8"),
	3: Color("#7e22ce"),
	4: Color("#b45309"),
	5: Color("#be185d"),
}

const ELEMENT_COUNT: int = 10

var _is_night: bool = true
var _f_reg: Font
var _f_semi: Font
var _f_bold: Font
var _focus_ring: Dictionary = {}
var _btn_base: Dictionary = {}


func setup_night() -> void:
	_is_night = true
	set_save_path("res://ui/theme.tres")


func setup_day() -> void:
	_is_night = false
	set_save_path("res://ui/theme_light.tres")


func _save_theme(theme: Theme) -> void:
	ThemeKit.apply(theme, _is_night, false)
	super._save_theme(theme)


func define_theme() -> void:
	_f_reg = UiTokens.font("regular")
	_f_semi = UiTokens.font("semibold")
	_f_bold = UiTokens.font("extrabold")

	define_default_font(_f_reg)
	define_default_font_size(UiTokens.FS_BODY)

	_focus_ring = stylebox_flat({
		"draw_center": false,
		"border_color": Color("#a5f3fc") if _is_night else Color("#0752a4"),
		"border_": border_width(4),
		"corner_": corner_radius(UiTokens.R_S + 2),
		"expand_": expand_margins(1),
		"shadow_size": 3,
		"shadow_color": Color("#192454") if _is_night else Color("#f0fdff"),
		"anti_aliasing": true,
		"anti_aliasing_size": 1.0,
	})

	_define_base_controls()
	_define_panel_variations()
	_define_button_variations()
	_define_label_variations()
	_define_bar_variations()
	_define_rarity_families()
	_define_element_families()


func _c(key: String) -> Color:
	return UiTokens.col(key, _is_night)


func _skin(filename: String) -> Texture2D:
	var path: String = "res://ui/skin/" + filename
	var res: Resource = ResourceLoader.load(path)
	return res as Texture2D


func _flat(
	bg: Color,
	radius: int,
	bcol: Color,
	bw: int,
	margins: Array = [],
	sh_size: int = 0,
	sh_off: Vector2 = Vector2.ZERO,
	sh_col: Color = Color.TRANSPARENT
) -> Dictionary:
	var d: Dictionary = {
		"bg_color": bg,
		"border_color": bcol,
		"corner_detail": 10,
		"anti_aliasing": true,
		"anti_aliasing_size": 1.0,
	}
	d.merge(border_width(bw), true)
	d.merge(corner_radius(radius), true)
	if margins.size() == 4:
		d.merge(content_margins(
			int(margins[0]), int(margins[1]), int(margins[2]), int(margins[3])
		), true)
	elif margins.size() == 2:
		d.merge(content_margins(
			int(margins[0]), int(margins[1]), int(margins[0]), int(margins[1])
		), true)
	elif margins.size() == 1:
		d.merge(content_margins(int(margins[0])), true)
	if sh_size > 0:
		d["shadow_size"] = sh_size
		d["shadow_offset"] = sh_off
		d["shadow_color"] = _c("shadow") if sh_col.a <= 0.001 else sh_col
	return stylebox_flat(d)


func _disabled_bg() -> Color:
	return Color(0.12, 0.09, 0.19, 0.72) if _is_night else Color(0.87, 0.85, 0.91, 0.85)


func _disabled_border() -> Color:
	var b: Color = _c("border")
	return Color(b.r, b.g, b.b, 0.30)


func _disabled_text() -> Color:
	var t: Color = _c("text_faint")
	return Color(t.r, t.g, t.b, 0.58)


func _btn_text_cols(col: Color, dis: Color) -> Dictionary:
	return {
		"font_color": col, "font_hover_color": col, "font_pressed_color": col,
		"font_hover_pressed_color": col, "font_focus_color": col, "font_disabled_color": dis,
	}


func _define_base_controls() -> void:
	_define_base_button()
	_define_base_label_and_richtext()
	_define_base_panels_and_tooltips()
	_define_base_progress_and_separators()
	_define_base_toggles_and_menus()
	_define_base_scroll_and_input()
	_define_base_windows()


func _define_base_button() -> void:
	var btn_normal: Dictionary = _flat(
		_c("surface_2"), UiTokens.R_S, _c("border"), 2, [16, 10], 4, Vector2(0, 2)
	)
	btn_normal["border_width_bottom"] = 3
	var btn_hover: Dictionary = inherit(btn_normal, {
		"bg_color": _c("surface_3"),
		"border_color": _c("border_strong"),
		"shadow_size": 6,
		"shadow_offset": Vector2(0, 3),
	})
	var btn_pressed: Dictionary = inherit(btn_normal, {
		"bg_color": _c("surface") if _is_night else _c("surface_3").darkened(0.06),
		"border_color": _c("accent"),
		"border_width_bottom": 2,
		"shadow_size": 1,
		"shadow_offset": Vector2(0, 1),
	})
	var btn_disabled: Dictionary = _flat(
		_disabled_bg(), UiTokens.R_S, _disabled_border(), 1, [16, 10]
	)
	var dis_col: Color = _disabled_text()
	_btn_base = inherit(_btn_text_cols(_c("text"), dis_col), {
		"font": _f_semi, "font_size": UiTokens.FS_BODY,
		"icon_normal_color": Color.WHITE, "icon_hover_color": Color.WHITE,
		"icon_pressed_color": Color.WHITE, "icon_hover_pressed_color": Color.WHITE,
		"icon_focus_color": Color.WHITE, "icon_disabled_color": Color(1.0, 1.0, 1.0, 0.38),
		"font_outline_color": UiTokens.OUTLINE, "outline_size": 0,
		"h_separation": UiTokens.SP_1, "icon_max_width": 24,
		"normal": btn_normal, "hover": btn_hover, "pressed": btn_pressed,
		"disabled": btn_disabled, "focus": _focus_ring,
	})
	define_style("Button", _btn_base)


func _define_base_label_and_richtext() -> void:
	define_style("Label", {
		"font": _f_reg,
		"font_size": UiTokens.FS_BODY,
		"font_color": _c("text"),
		"font_shadow_color": Color.TRANSPARENT,
		"font_outline_color": UiTokens.OUTLINE,
		"line_spacing": 4,
		"outline_size": 0,
		"shadow_offset_x": 0,
		"shadow_offset_y": 0,
		"shadow_outline_size": 0,
		"normal": stylebox_empty({}),
	})
	define_style("RichTextLabel", {
		"normal_font": _f_reg,
		"bold_font": _f_bold,
		"italics_font": _f_reg,
		"bold_italics_font": _f_bold,
		"mono_font": _f_reg,
		"normal_font_size": UiTokens.FS_BODY,
		"bold_font_size": UiTokens.FS_BODY,
		"italics_font_size": UiTokens.FS_BODY,
		"bold_italics_font_size": UiTokens.FS_BODY,
		"mono_font_size": UiTokens.FS_BODY,
		"default_color": _c("text"),
		"font_selected_color": _c("on_accent"),
		"selection_color": _c("accent"),
		"font_outline_color": UiTokens.OUTLINE,
		"font_shadow_color": Color.TRANSPARENT,
		"line_separation": 4,
		"outline_size": 0,
		"normal": stylebox_empty({}),
		"focus": _focus_ring,
	})


func _define_base_panels_and_tooltips() -> void:
	var surf: Color = _c("surface")
	var panel_bg: Color = Color(surf.r, surf.g, surf.b, 0.94 if _is_night else 0.97)
	var base_panel: Dictionary = _flat(
		panel_bg, UiTokens.R_M, _c("border"), 2, [UiTokens.SP_2], 10, Vector2(0, 4)
	)
	define_style("PanelContainer", {"panel": base_panel})
	define_style("Panel", {
		"panel": inherit(base_panel, {"content_": content_margins(0)}),
	})

	var tip_bg: Color = Color("#1b1136") if _is_night else Color("#fcfaff")
	var tip_box: Dictionary = _flat(
		tip_bg, UiTokens.R_S, _c("border_strong"), 2, [14, 10], 12, Vector2(0, 4)
	)
	define_variant_style("TooltipPanel", "PanelContainer", {"panel": tip_box})
	define_variant_style("TooltipLabel", "Label", {
		"font": _f_reg,
		"font_size": UiTokens.FS_BODY,
		"font_color": _c("text"),
		"shadow_offset_x": 0,
		"shadow_offset_y": 0,
	})


func _define_base_progress_and_separators() -> void:
	var track_bg: Color = _c("bg").darkened(0.20) if _is_night else _c("surface_3")
	var track: Dictionary = _flat(track_bg, UiTokens.R_S, _c("border"), 1, [2])
	var fill_box: Dictionary = _make_bar_fill(_c("accent"))
	define_style("ProgressBar", {
		"font": _f_bold,
		"font_size": UiTokens.FS_BODY,
		"font_color": Color.WHITE if _is_night else _c("text"),
		"font_outline_color": UiTokens.OUTLINE if _is_night else Color("#fcfaff"),
		"outline_size": 3,
		"background": track,
		"fill": fill_box,
	})

	var sep_col: Color = _c("border")
	sep_col.a = 0.55
	define_style("HSeparator", {
		"separation": UiTokens.SP_1,
		"separator": stylebox_line({"color": sep_col, "thickness": 2}),
	})
	define_style("VSeparator", {
		"separation": UiTokens.SP_1,
		"separator": stylebox_line({"color": sep_col, "thickness": 2, "vertical": true}),
	})


func _define_base_toggles_and_menus() -> void:
	var suffix: String = "night" if _is_night else "day"
	var toggle_normal: Dictionary = stylebox_flat({
		"draw_center": false,
		"content_": content_margins(8, 8, 8, 8),
	})
	var s2: Color = _c("surface_2")
	var toggle_hover: Dictionary = _flat(
		Color(s2.r, s2.g, s2.b, 0.65), UiTokens.R_S, _c("border"), 1, [8, 8]
	)
	var toggle_dis: Dictionary = stylebox_flat({
		"draw_center": false,
		"content_": content_margins(8, 8, 8, 8),
	})
	var dis_col: Color = _disabled_text()

	var toggle_common: Dictionary = inherit(_btn_text_cols(_c("text"), dis_col), {
		"font": _f_semi, "font_size": UiTokens.FS_BODY,
		"check_v_offset": 0, "icon_max_width": 0,
		"normal": toggle_normal, "hover": toggle_hover, "pressed": toggle_normal,
		"hover_pressed": toggle_hover, "disabled": toggle_dis, "focus": _focus_ring,
	})

	define_style("CheckBox", inherit(toggle_common, {
		"h_separation": 10,
		"checked": _skin("check_on.svg"),
		"unchecked": _skin("check_off_%s.svg" % suffix),
		"checked_disabled": _skin("check_on_disabled.svg"),
		"unchecked_disabled": _skin("check_off_disabled.svg"),
		"radio_checked": _skin("radio_on.svg"),
		"radio_unchecked": _skin("radio_off_%s.svg" % suffix),
		"radio_checked_disabled": _skin("radio_on_disabled.svg"),
		"radio_unchecked_disabled": _skin("radio_off_disabled.svg"),
	}))

	var t_on: Texture2D = _skin("toggle_on.svg")
	var t_off: Texture2D = _skin("toggle_off_%s.svg" % suffix)
	var t_on_d: Texture2D = _skin("toggle_on_disabled.svg")
	var t_off_d: Texture2D = _skin("toggle_off_disabled.svg")
	define_style("CheckButton", inherit(toggle_common, {
		"h_separation": 12,
		"checked": t_on,
		"unchecked": t_off,
		"checked_disabled": t_on_d,
		"unchecked_disabled": t_off_d,
		"checked_mirrored": t_on,
		"unchecked_mirrored": t_off,
		"checked_disabled_mirrored": t_on_d,
		"unchecked_disabled_mirrored": t_off_d,
	}))

	define_style("OptionButton", inherit(_btn_base, {
		"arrow": _skin("arrow_down_%s.svg" % suffix),
		"arrow_margin": 10,
		"modulate_arrow": 0,
	}))

	var menu_panel: Dictionary = _flat(
		_c("surface_2") if _is_night else _c("surface"),
		UiTokens.R_S, _c("border_strong"), 2, [6, 6], 14, Vector2(0, 6)
	)
	var menu_hover: Dictionary = _flat(
		_c("accent"), UiTokens.SP_1, Color.TRANSPARENT, 0, [10, 6]
	)
	var sep_col: Color = _c("border")
	sep_col.a = 0.55
	var menu_sep: Dictionary = stylebox_line({"color": sep_col, "thickness": 2})
	define_style("PopupMenu", {
		"font": _f_semi,
		"font_size": UiTokens.FS_BODY,
		"font_separator": _f_bold,
		"font_separator_size": UiTokens.FS_BODY,
		"font_color": _c("text"),
		"font_hover_color": _c("on_accent"),
		"font_disabled_color": dis_col,
		"font_separator_color": _c("text_dim"),
		"font_accelerator_color": _c("text_dim"),
		"h_separation": UiTokens.SP_1,
		"v_separation": UiTokens.SP_1,
		"item_start_padding": 12,
		"item_end_padding": 12,
		"checked": _skin("check_on.svg"),
		"unchecked": _skin("check_off_%s.svg" % suffix),
		"radio_checked": _skin("radio_on.svg"),
		"radio_unchecked": _skin("radio_off_%s.svg" % suffix),
		"submenu": _skin("arrow_right_%s.svg" % suffix),
		"panel": menu_panel,
		"hover": menu_hover,
		"separator": menu_sep,
		"labeled_separator_left": menu_sep,
		"labeled_separator_right": menu_sep,
	})


func _define_base_scroll_and_input() -> void:
	var track_c: Color = _c("bg") if _is_night else _c("surface_3")
	track_c.a = 0.55
	var v_scroll: Dictionary = _flat(track_c, 8, Color.TRANSPARENT, 0, [4, 2])
	var h_scroll: Dictionary = _flat(track_c, 8, Color.TRANSPARENT, 0, [2, 4])
	var grab: Dictionary = _flat(_c("border"), 8, UiTokens.OUTLINE, 1, [4, 4])
	var grab_hi: Dictionary = _flat(_c("border_strong"), 8, UiTokens.OUTLINE, 1, [4, 4])
	var grab_pr: Dictionary = _flat(_c("accent"), 8, UiTokens.OUTLINE, 1, [4, 4])
	define_style("VScrollBar", {
		"scroll": v_scroll,
		"scroll_focus": _focus_ring,
		"grabber": grab,
		"grabber_highlight": grab_hi,
		"grabber_pressed": grab_pr,
	})
	define_style("HScrollBar", {
		"scroll": h_scroll,
		"scroll_focus": _focus_ring,
		"grabber": grab,
		"grabber_highlight": grab_hi,
		"grabber_pressed": grab_pr,
	})
	define_style("ScrollContainer", {"panel": stylebox_empty({})})

	var input_bg: Color = _c("bg") if _is_night else _c("surface")
	var input_normal: Dictionary = _flat(input_bg, UiTokens.R_S, _c("border"), 2, [14, 10])
	var input_ro: Dictionary = _flat(
		_disabled_bg(), UiTokens.R_S, _disabled_border(), 1, [14, 10]
	)
	define_style("LineEdit", {
		"font": _f_reg,
		"font_size": UiTokens.FS_BODY,
		"font_color": _c("text"),
		"font_uneditable_color": _disabled_text(),
		"font_selected_color": _c("on_accent"),
		"font_placeholder_color": _c("text_faint"),
		"caret_color": _c("focus"),
		"selection_color": _c("accent"),
		"clear_button_color": _c("text_dim"),
		"clear_button_color_pressed": _c("text"),
		"caret_width": 2,
		"minimum_character_width": 4,
		"normal": input_normal,
		"focus": _focus_ring,
		"read_only": input_ro,
	})
	define_variant_style("PointerLineEdit", "LineEdit", {"focus": stylebox_empty({})})


func _define_base_windows() -> void:
	var win_frame: Dictionary = _flat(
		_c("surface"),
		UiTokens.R_M, _c("border_strong"), 2, [0], 20, Vector2(0, 8)
	)
	win_frame["expand_"] = expand_margins(2, 42, 2, 2)
	var win_unfoc: Dictionary = inherit(win_frame, {
		"border_color": _c("border"),
		"shadow_size": 10,
	})
	define_style("Window", {
		"title_font": _f_bold,
		"title_font_size": UiTokens.FS_SUB,
		"title_color": _c("text"),
		"title_outline_modulate": UiTokens.OUTLINE,
		"title_outline_size": 0,
		"title_height": 40,
		"close_h_offset": 26,
		"close_v_offset": 22,
		"close": _skin("win_close.svg"),
		"close_pressed": _skin("win_close_pressed.svg"),
		"embedded_border": win_frame,
		"embedded_unfocused_border": win_unfoc,
	})
	var dlg_panel: Dictionary = _flat(
		_c("surface"), 0, Color.TRANSPARENT, 0, [UiTokens.SP_3]
	)
	dlg_panel["corner_radius_bottom_left"] = UiTokens.R_M - 2
	dlg_panel["corner_radius_bottom_right"] = UiTokens.R_M - 2
	define_style("AcceptDialog", {
		"panel": dlg_panel,
		"buttons_separation": UiTokens.SP_2,
	})


func _define_panel_variations() -> void:
	var surf: Color = _c("surface")
	var card_bg: Color = Color(surf.r, surf.g, surf.b, 0.96 if _is_night else 0.98)
	var card_box: Dictionary = _flat(
		card_bg, UiTokens.R_M, _c("border"), 2, [UiTokens.SP_2], 14, Vector2(0, 6)
	)
	card_box["border_width_bottom"] = 3
	define_variant_style("CardPanel", "PanelContainer", {"panel": card_box})

	var inner_bg: Color = _c("bg").lightened(0.04) if _is_night else _c("surface_2")
	inner_bg.a = 0.85 if _is_night else 0.92
	define_variant_style("InnerPanel", "PanelContainer", {
		"panel": _flat(inner_bg, UiTokens.R_S, _c("border"), 1, [12, 10]),
	})

	var bar_bg: Color = Color(surf.r, surf.g, surf.b, 0.94 if _is_night else 0.96)
	var top_bar: Dictionary = _flat(
		bar_bg, UiTokens.R_M, _c("border_strong"), 0, [UiTokens.SP_2, 10], 10, Vector2(0, 4)
	)
	top_bar["corner_radius_top_left"] = 0
	top_bar["corner_radius_top_right"] = 0
	top_bar["border_width_bottom"] = 2
	define_variant_style("TopBarPanel", "PanelContainer", {"panel": top_bar})

	var nav_bar: Dictionary = _flat(
		bar_bg, UiTokens.R_M, _c("border_strong"), 0, [12, UiTokens.SP_1], 10, Vector2(0, -4)
	)
	nav_bar["corner_radius_bottom_left"] = 0
	nav_bar["corner_radius_bottom_right"] = 0
	nav_bar["border_width_top"] = 2
	define_variant_style("NavBarPanel", "PanelContainer", {"panel": nav_bar})

	define_variant_style("ChipPanel", "PanelContainer", {
		"panel": _flat(_c("surface_2"), UiTokens.R_L, _c("border"), 2, [12, 6]),
	})

	var hud_bg: Color = Color(0.08, 0.04, 0.18, 0.84) if _is_night else Color(0.98, 0.96, 1.0, 0.92)
	var hud_b: Color = Color("#9d7ee6") if _is_night else Color("#523f75")
	define_variant_style("HudPanel", "PanelContainer", {
		"panel": _flat(hud_bg, UiTokens.R_S, hud_b, 2, [12, 8], 10, Vector2(0, 3)),
	})

	define_variant_style("OverlayPanel", "PanelContainer", {
		"panel": _flat(_c("overlay"), 0, Color.TRANSPARENT, 0, [0]),
	})

	var show_bg: Color = Color("#160c30") if _is_night else _c("surface_2")
	var show_box: Dictionary = _flat(
		show_bg, UiTokens.R_M, _c("border_strong"), 3, [UiTokens.SP_1], 8, Vector2(0, 3)
	)
	show_box["border_blend"] = true
	define_variant_style("ShowcasePanel", "PanelContainer", {"panel": show_box})

	var acc: Color = _c("accent")
	var sel_frame: Dictionary = stylebox_flat({
		"draw_center": false,
		"border_color": _c("focus") if _is_night else acc,
		"border_": border_width(3),
		"corner_": corner_radius(UiTokens.R_M),
		"shadow_size": 10,
		"shadow_color": Color(acc.r, acc.g, acc.b, 0.45),
		"anti_aliasing": true,
		"anti_aliasing_size": 1.0,
	})
	define_variant_style("SelectionFrame", "Panel", {"panel": sel_frame})

	var tp_c: Color = Color("#22c55e") if _is_night else Color("#059669")
	var tp_box: Dictionary = _flat(
		surf.lerp(tp_c, 0.32 if _is_night else 0.16), UiTokens.R_L,
		Color("#34d399") if _is_night else tp_c, 2, [16, 6],
		10 if _is_night else 6, Vector2(0, 2), Color(tp_c.r, tp_c.g, tp_c.b, 0.42)
	)
	define_variant_style("TurnPlayerChip", "PanelContainer", {"panel": tp_box})

	var te_c: Color = Color("#f43f5e") if _is_night else Color("#d91b42")
	var te_box: Dictionary = _flat(
		surf.lerp(te_c, 0.32 if _is_night else 0.15), UiTokens.R_L,
		Color("#ff5c7c") if _is_night else te_c, 2, [16, 6],
		10 if _is_night else 6, Vector2(0, 2), Color(te_c.r, te_c.g, te_c.b, 0.42)
	)
	define_variant_style("TurnEnemyChip", "PanelContainer", {"panel": te_box})

	var dot_a: Color = Color("#34d399") if _is_night else Color("#10b981")
	var dot_alive: Dictionary = _flat(
		dot_a, 10, UiTokens.OUTLINE if _is_night else Color("#047857"), 2, [0],
		4 if _is_night else 0, Vector2.ZERO, Color(dot_a.r, dot_a.g, dot_a.b, 0.45)
	)
	define_variant_style("ReserveDotAlive", "Panel", {"panel": dot_alive})

	var dot_g: Color = UiTokens.GOLD if _is_night else Color("#f59e0b")
	var dot_act: Dictionary = _flat(
		dot_g, 10, Color("#fff7cc") if _is_night else Color("#92400e"), 2, [0],
		8 if _is_night else 4, Vector2.ZERO, Color(dot_g.r, dot_g.g, dot_g.b, 0.65)
	)
	define_variant_style("ReserveDotActive", "Panel", {"panel": dot_act})

	var dot_f_bg: Color = Color("#2a1e47") if _is_night else Color("#d4cbe6")
	var dot_f_b: Color = Color("#57408f") if _is_night else Color("#9c8bc0")
	define_variant_style("ReserveDotFainted", "Panel", {
		"panel": _flat(dot_f_bg, 10, dot_f_b, 2, [0]),
	})


func _define_button_variations() -> void:
	var dis_col: Color = _disabled_text()
	var btn_dis: Dictionary = _flat(
		_disabled_bg(), UiTokens.R_S, _disabled_border(), 1, [20, 12]
	)

	var acc: Color = _c("accent")
	var pri_n: Dictionary = _flat(
		acc, UiTokens.R_S, acc.darkened(0.28), 2, [20, 12],
		10, Vector2(0, 4), Color(acc.r, acc.g, acc.b, 0.40)
	)
	pri_n["border_width_bottom"] = 4
	var pri_h: Dictionary = inherit(pri_n, {
		"bg_color": _c("accent_hover"),
		"border_color": acc.lightened(0.25),
		"shadow_size": 14,
	})
	var pri_p: Dictionary = inherit(pri_n, {
		"bg_color": _c("accent_pressed"),
		"border_width_bottom": 2,
		"shadow_size": 2,
		"shadow_offset": Vector2(0, 1),
	})
	var on_acc: Color = _c("on_accent")
	var on_acc_cols: Dictionary = inherit(_btn_base, _btn_text_cols(on_acc, dis_col))
	define_variant_style("PrimaryButton", "Button", inherit(on_acc_cols, {
		"font": _f_bold,
		"normal": pri_n, "hover": pri_h, "pressed": pri_p, "disabled": btn_dis,
	}))

	var dng_bg: Color = Color("#d91b42")
	var dng_n: Dictionary = _flat(
		dng_bg, UiTokens.R_S, Color("#881337"), 2, [20, 12],
		10, Vector2(0, 4), Color(0.88, 0.11, 0.28, 0.36)
	)
	dng_n["border_width_bottom"] = 4
	var dng_h: Dictionary = inherit(dng_n, {
		"bg_color": Color("#f43f5e"), "border_color": Color("#fda4af"), "shadow_size": 14,
	})
	var dng_p: Dictionary = inherit(dng_n, {
		"bg_color": Color("#9f1239"), "border_width_bottom": 2,
		"shadow_size": 2, "shadow_offset": Vector2(0, 1),
	})
	define_variant_style("DangerButton", "Button", inherit(on_acc_cols, {
		"font": _f_bold,
		"normal": dng_n, "hover": dng_h, "pressed": dng_p, "disabled": btn_dis,
	}))

	var s2: Color = _c("surface_2")
	var ghost_n: Dictionary = stylebox_flat({
		"draw_center": false,
		"corner_": corner_radius(UiTokens.R_S),
		"content_": content_margins(14, 10, 14, 10),
	})
	var ghost_h: Dictionary = _flat(
		Color(s2.r, s2.g, s2.b, 0.65), UiTokens.R_S, _c("border"), 1, [14, 10]
	)
	var ghost_p: Dictionary = _flat(
		_c("surface_3"), UiTokens.R_S, _c("border_strong"), 1, [14, 10]
	)
	define_variant_style("GhostButton", "Button", inherit(_btn_base, {
		"font_color": _c("text_dim"),
		"font_hover_color": _c("text"),
		"font_pressed_color": _c("text"),
		"font_focus_color": _c("text"),
		"normal": ghost_n,
		"hover": ghost_h,
		"pressed": ghost_p,
		"disabled": ghost_n,
	}))

	var icon_n: Dictionary = _flat(
		_c("surface_2"), UiTokens.R_S, _c("border"), 2, [10, 10], 4, Vector2(0, 2)
	)
	icon_n["border_width_bottom"] = 3
	var icon_h: Dictionary = inherit(icon_n, {
		"bg_color": _c("surface_3"),
		"border_color": _c("border_strong"),
		"shadow_size": 6,
	})
	var icon_p: Dictionary = inherit(icon_n, {
		"bg_color": _c("surface_2").lerp(acc, 0.35),
		"border_color": acc,
		"border_width_bottom": 2,
		"shadow_size": 1,
	})
	var icon_d: Dictionary = _flat(
		_disabled_bg(), UiTokens.R_S, _disabled_border(), 1, [10, 10]
	)
	define_variant_style("IconButton", "Button", inherit(_btn_base, {
		"icon_max_width": 32,
		"normal": icon_n,
		"hover": icon_h,
		"pressed": icon_p,
		"disabled": icon_d,
	}))

	var nav_n: Dictionary = stylebox_flat({
		"draw_center": false,
		"corner_": corner_radius(UiTokens.R_S),
		"content_": content_margins(12, 10, 12, 8),
	})
	var nav_h: Dictionary = _flat(
		Color(s2.r, s2.g, s2.b, 0.65), UiTokens.R_S, Color.TRANSPARENT, 0, [12, 10, 12, 8]
	)
	var nav_act_bg: Color = _c("surface_2").lerp(acc, 0.28 if _is_night else 0.16)
	var nav_stripe: Color = acc.lightened(0.34) if _is_night else acc
	var nav_p: Dictionary = _flat(
		nav_act_bg, UiTokens.R_S, nav_stripe, 0, [12, 10, 12, 8]
	)
	nav_p["border_width_top"] = 4
	nav_p["corner_radius_top_left"] = 4
	nav_p["corner_radius_top_right"] = 4
	var nav_act_col: Color = acc.lightened(0.45) if _is_night else acc
	define_variant_style("NavButton", "Button", inherit(_btn_base, {
		"font": _f_bold,
		"icon_max_width": 28,
		"font_color": _c("text_dim"),
		"font_hover_color": _c("text"),
		"font_pressed_color": nav_act_col,
		"font_hover_pressed_color": nav_act_col,
		"font_focus_color": _c("text"),
		"normal": nav_n,
		"hover": nav_h,
		"pressed": nav_p,
		"hover_pressed": nav_p,
		"disabled": nav_n,
	}))

	var seg_n: Dictionary = _flat(
		_c("surface_2"), UiTokens.R_S, _c("border"), 2, [14, 10]
	)
	var seg_h: Dictionary = inherit(seg_n, {
		"bg_color": _c("surface_3"),
		"border_color": _c("border_strong"),
	})
	var seg_p: Dictionary = _flat(
		acc, UiTokens.R_S, acc.lightened(0.20), 2, [14, 10],
		6, Vector2(0, 2), Color(acc.r, acc.g, acc.b, 0.35)
	)
	var seg_d: Dictionary = _flat(
		_disabled_bg(), UiTokens.R_S, _disabled_border(), 1, [14, 10]
	)
	define_variant_style("SegmentButton", "Button", inherit(_btn_base, {
		"font_color": _c("text_dim"), "font_hover_color": _c("text"),
		"font_pressed_color": on_acc, "font_hover_pressed_color": on_acc,
		"normal": seg_n, "hover": seg_h, "pressed": seg_p,
		"hover_pressed": seg_p, "disabled": seg_d,
	}))

	var card_foc: Dictionary = inherit(_focus_ring, {
		"corner_": corner_radius(UiTokens.R_M + 2),
		"expand_": expand_margins(1),
	})
	var tc_n: Dictionary = _flat(
		_c("surface_2"), UiTokens.R_M, _c("border"), 2, [16, 12], 8, Vector2(0, 3)
	)
	tc_n["border_width_bottom"] = 3
	var tc_h: Dictionary = inherit(tc_n, {
		"bg_color": _c("surface_3"), "border_color": _c("border_strong"),
		"shadow_size": 12, "shadow_offset": Vector2(0, 4),
	})
	var tc_p: Dictionary = _flat(
		_c("surface_2").lerp(acc, 0.30 if _is_night else 0.16), UiTokens.R_M,
		acc.lightened(0.32) if _is_night else acc, 3, [16, 12],
		18, Vector2(0, 3), Color(acc.r, acc.g, acc.b, 0.62 if _is_night else 0.38)
	)
	tc_p["border_blend"] = true
	var tc_d: Dictionary = _flat(_disabled_bg(), UiTokens.R_M, _disabled_border(), 1, [16, 12])
	define_variant_style("ToggleCardButton", "Button", inherit(_btn_base, {
		"normal": tc_n, "hover": tc_h, "pressed": tc_p,
		"hover_pressed": tc_p, "disabled": tc_d, "focus": card_foc,
	}))

	var sl_bg: Color = Color("#160c30") if _is_night else _c("surface_2")
	var sl_ring: Color = _c("focus") if _is_night else acc
	var sl_n: Dictionary = _flat(
		sl_bg, UiTokens.R_M, _c("border_strong"), 2, [12, 12], 10, Vector2(0, 4)
	)
	sl_n["border_width_bottom"] = 3
	var sl_h: Dictionary = _flat(
		Color("#1f1242") if _is_night else _c("surface_3"), UiTokens.R_M, sl_ring,
		3, [12, 12], 16, Vector2(0, 5), Color(sl_ring.r, sl_ring.g, sl_ring.b, 0.42)
	)
	sl_h["border_blend"] = true
	var sl_p: Dictionary = inherit(sl_h, {
		"bg_color": Color("#1a0f38") if _is_night else _c("surface_2").lerp(acc, 0.14),
		"shadow_size": 6, "shadow_offset": Vector2(0, 2),
	})
	var sl_d: Dictionary = _flat(_disabled_bg(), UiTokens.R_M, _disabled_border(), 1, [12, 12])
	define_variant_style("SlotButton", "Button", inherit(_btn_base, {
		"normal": sl_n, "hover": sl_h, "pressed": sl_p,
		"hover_pressed": sl_p, "disabled": sl_d, "focus": card_foc,
	}))

	var ch_n: Dictionary = _flat(
		_c("surface_2"), UiTokens.R_L, _c("border"), 2, [12, 6], 3, Vector2(0, 1)
	)
	var ch_h: Dictionary = inherit(ch_n, {
		"bg_color": _c("surface_3"), "border_color": _c("border_strong"),
		"shadow_size": 6, "shadow_offset": Vector2(0, 2),
	})
	var ch_p: Dictionary = _flat(
		acc, UiTokens.R_L, acc.lightened(0.24), 2, [12, 6],
		6, Vector2(0, 2), Color(acc.r, acc.g, acc.b, 0.40)
	)
	var ch_d: Dictionary = _flat(_disabled_bg(), UiTokens.R_L, _disabled_border(), 1, [12, 6])
	var ch_foc: Dictionary = inherit(_focus_ring, {"corner_": corner_radius(UiTokens.R_L + 2)})
	define_variant_style("ChipButton", "Button", inherit(_btn_base, {
		"font_pressed_color": on_acc, "font_hover_pressed_color": on_acc,
		"normal": ch_n, "hover": ch_h, "pressed": ch_p,
		"hover_pressed": ch_p, "disabled": ch_d, "focus": ch_foc,
	}))


func _define_label_variations() -> void:
	define_variant_style("HeadingLabel", "Label", {
		"font": _f_bold, "font_size": UiTokens.FS_HEAD, "font_color": _c("text"),
		"font_shadow_color": _c("shadow"), "shadow_offset_y": 2,
	})
	define_variant_style("TitleLabel", "Label", {
		"font": _f_bold, "font_size": UiTokens.FS_TITLE, "font_color": _c("text"),
		"font_shadow_color": _c("shadow"), "shadow_offset_y": 1,
	})
	define_variant_style("SubtitleLabel", "Label", {
		"font": _f_semi, "font_size": UiTokens.FS_SUB, "font_color": _c("text"),
	})
	define_variant_style("DimLabel", "Label", {
		"font": _f_reg, "font_size": UiTokens.FS_BODY, "font_color": _c("text_dim"),
	})
	var gold_col: Color = UiTokens.GOLD if _is_night else Color("#9a5600")
	define_variant_style("GoldLabel", "Label", {
		"font": _f_bold, "font_size": UiTokens.FS_BODY, "font_color": gold_col,
		"font_shadow_color": UiTokens.OUTLINE if _is_night else Color.TRANSPARENT,
		"shadow_offset_y": 1 if _is_night else 0,
	})
	define_variant_style("ChipLabel", "Label", {
		"font": _f_semi, "font_size": UiTokens.FS_BODY, "font_color": _c("text"),
	})
	define_variant_style("BadgeLabel", "Label", {
		"font": _f_bold, "font_size": UiTokens.FS_BADGE,
		"font_color": _c("on_accent") if _is_night else _c("text"),
		"font_outline_color": UiTokens.OUTLINE, "outline_size": 3 if _is_night else 0,
	})
	for pair in [
		["SuccessLabel", "success"], ["DangerLabel", "danger"],
		["WarningLabel", "warning"], ["InfoLabel", "info"],
	]:
		define_variant_style(str(pair[0]), "Label", {
			"font": _f_semi, "font_size": UiTokens.FS_BODY, "font_color": _c(str(pair[1])),
		})
	define_variant_style("OutlinedLabel", "Label", {
		"font": _f_bold, "font_size": UiTokens.FS_BODY, "font_color": Color("#ffffff"),
		"font_outline_color": UiTokens.OUTLINE, "outline_size": 5,
		"font_shadow_color": Color(0.14, 0.07, 0.22, 0.65), "shadow_offset_y": 2,
	})
	var tg_bg: Color = Color("#065f46") if _is_night else Color("#dcfce7")
	var tg_b: Color = Color("#34d399") if _is_night else Color("#16a34a")
	define_variant_style("TagGoodLabel", "Label", {
		"font": _f_bold, "font_size": UiTokens.FS_BODY,
		"font_color": Color("#ecfdf5") if _is_night else Color("#14532d"),
		"font_outline_color": UiTokens.OUTLINE, "outline_size": 2 if _is_night else 0,
		"normal": _flat(tg_bg, UiTokens.R_S, tg_b, 2, [8, 2]),
	})
	var tb_bg: Color = Color("#881337") if _is_night else Color("#ffe4e6")
	var tb_b: Color = Color("#ff5c7c") if _is_night else Color("#e11d48")
	define_variant_style("TagBadLabel", "Label", {
		"font": _f_bold, "font_size": UiTokens.FS_BODY,
		"font_color": Color("#ffe4e6") if _is_night else Color("#881337"),
		"font_outline_color": UiTokens.OUTLINE, "outline_size": 2 if _is_night else 0,
		"normal": _flat(tb_bg, UiTokens.R_S, tb_b, 2, [8, 2]),
	})


func _make_bar_fill(col: Color) -> Dictionary:
	var f: Dictionary = _flat(col, UiTokens.R_S, col.lightened(0.35), 0)
	f["border_width_top"] = 2
	f["border_blend"] = true
	return f


func _define_bar_variations() -> void:
	var bars: Dictionary = {
		"XpBar": Color("#38bdf8") if _is_night else Color("#0284c7"),
		"HpBarPlayer": Color("#22c55e") if _is_night else Color("#16a34a"),
		"HpBarEnemy": Color("#f43f5e") if _is_night else Color("#e11d48"),
		"HpBarHigh": Color("#22c55e") if _is_night else Color("#16a34a"),
		"HpBarMid": Color("#f59e0b") if _is_night else Color("#d97706"),
		"HpBarLow": Color("#f43f5e") if _is_night else Color("#e11d48"),
		"EnergyBar": Color("#a855f7") if _is_night else Color("#9333ea"),
		"StatBar": Color("#8769cc") if _is_night else Color("#7c3aed"),
	}
	for var_name in bars:
		var col: Color = bars[var_name]
		define_variant_style(str(var_name), "ProgressBar", {
			"fill": _make_bar_fill(col),
		})


func _define_rarity_families() -> void:
	var name_map: Dictionary = NAME_RARITY_NIGHT if _is_night else NAME_RARITY_DAY
	var surf: Color = _c("surface")
	var surf2: Color = _c("surface_2")
	var card_dis: Dictionary = _flat(
		_disabled_bg(), UiTokens.R_M, _disabled_border(), 1, [12, 12]
	)
	var card_focus: Dictionary = inherit(_focus_ring, {
		"corner_": corner_radius(UiTokens.R_M + 2),
		"expand_": expand_margins(1),
	})

	for rar in range(1, 6):
		var rc: Color = UiTokens.rarity_color(rar)
		var hi_rar: bool = rar >= 4
		var tint: float = (0.04 + float(rar) * 0.024) if _is_night else (0.02 + float(rar) * 0.018)
		var bg: Color = surf.lerp(rc, tint)
		bg.a = 0.96 if _is_night else 0.98
		var bw: int = 2 if rar == 1 else (5 if rar == 5 else (4 if rar == 4 else 3))
		var sh_sz: int = 10 + rar * 2 + (6 if hi_rar else 0)
		var sh_col: Color = (
			Color(rc.r, rc.g, rc.b, 0.48 if rar == 4 else 0.58) if hi_rar
			else (_c("shadow") if rar <= 2 else Color(rc.r, rc.g, rc.b, 0.25))
		)

		var b_col: Color = rc.lightened(0.14) if (hi_rar and _is_night) else rc
		var cp: Dictionary = _flat(
			bg, UiTokens.R_M, b_col, bw, [UiTokens.SP_2], sh_sz, Vector2(0, 5), sh_col
		)
		cp["border_width_bottom"] = bw + 1
		if hi_rar:
			cp["border_blend"] = true
			cp["border_width_top"] = bw + 1
		define_variant_style("CardPanelR%d" % rar, "PanelContainer", {"panel": cp})

		var plate_bg: Color = surf.lerp(rc, 0.30 if _is_night else 0.17)
		var plate_b: Color = rc if _is_night else rc.darkened(0.15)
		var plate: Dictionary = _flat(
			plate_bg, UiTokens.R_L, plate_b, 2, [12, 5],
			8 if hi_rar else 0, Vector2(0, 2), Color(rc.r, rc.g, rc.b, 0.42)
		)
		if hi_rar:
			plate["border_blend"] = true
		define_variant_style("RarityPlateR%d" % rar, "PanelContainer", {"panel": plate})

		var cb_n: Dictionary = inherit(cp, {"content_": content_margins(12, 12, 12, 12)})
		var cb_h: Dictionary = inherit(cb_n, {
			"bg_color": surf2.lerp(rc, tint + 0.07),
			"border_color": rc.lightened(0.22),
			"shadow_size": sh_sz + 6,
			"shadow_offset": Vector2(0, 7),
			"shadow_color": Color(rc.r, rc.g, rc.b, 0.50 if hi_rar else 0.34),
		})
		var sel_b: Color = rc.lightened(0.38) if _is_night else rc
		var cb_p: Dictionary = inherit(cb_n, {
			"bg_color": surf2.lerp(rc, tint + 0.14),
			"border_color": sel_b,
			"border_": border_width(4),
			"border_blend": true,
			"shadow_size": 22,
			"shadow_offset": Vector2(0, 3),
			"shadow_color": Color(rc.r, rc.g, rc.b, 0.68),
		})
		define_variant_style("CardButtonR%d" % rar, "Button", inherit(_btn_base, {
			"normal": cb_n,
			"hover": cb_h,
			"pressed": cb_p,
			"hover_pressed": cb_p,
			"disabled": card_dis,
			"focus": card_focus,
		}))

		var n_col: Color = name_map[rar]
		define_variant_style("NameLabelR%d" % rar, "Label", {
			"font": _f_bold,
			"font_size": UiTokens.FS_SUB,
			"font_color": n_col,
			"font_shadow_color": _c("shadow") if _is_night else Color.TRANSPARENT,
			"shadow_offset_y": 1 if _is_night else 0,
		})


func _define_element_families() -> void:
	var surf: Color = _c("surface")
	var surf2: Color = _c("surface_2")
	var dis_col: Color = _disabled_text()
	var sk_dis: Dictionary = _flat(
		_disabled_bg(), UiTokens.R_S, _disabled_border(), 1, [14, 10]
	)

	for i in range(ELEMENT_COUNT):
		var eid: String = UiTokens.element_id(i)
		var ec: Color = UiTokens.element_color(i)

		var chip_bg: Color = surf.lerp(ec, 0.28 if _is_night else 0.18)
		var chip_b: Color = ec if _is_night else ec.darkened(0.24)
		define_variant_style("ElementChip_%s" % eid, "PanelContainer", {
			"panel": _flat(chip_bg, UiTokens.R_L, chip_b, 2, [12, 6]),
		})

		var sk_bg: Color = surf.lerp(ec, 0.34) if _is_night else surf.lerp(ec, 0.22)
		var sk_b: Color = ec if _is_night else ec.darkened(0.22)
		var sk_n: Dictionary = _flat(
			sk_bg, UiTokens.R_S, sk_b, 2, [14, 10],
			8, Vector2(0, 3), Color(ec.r, ec.g, ec.b, 0.32 if _is_night else 0.22)
		)
		sk_n["border_width_bottom"] = 4
		var sk_h: Dictionary = inherit(sk_n, {
			"bg_color": surf2.lerp(ec, 0.46) if _is_night else surf.lerp(ec, 0.32),
			"border_color": ec.lightened(0.22) if _is_night else ec.darkened(0.10),
			"shadow_size": 12,
		})
		var sk_p: Dictionary = inherit(sk_n, {
			"bg_color": surf.lerp(ec, 0.22) if _is_night else surf.lerp(ec, 0.38),
			"border_width_bottom": 2,
			"shadow_size": 2,
			"shadow_offset": Vector2(0, 1),
		})
		var sk_txt: Color = Color.WHITE if _is_night else UiTokens.OUTLINE
		define_variant_style("SkillButton_%s" % eid, "Button", inherit(
			inherit(_btn_base, _btn_text_cols(sk_txt, dis_col)),
			{
				"font": _f_bold, "font_outline_color": UiTokens.OUTLINE,
				"outline_size": 2 if _is_night else 0,
				"normal": sk_n, "hover": sk_h, "pressed": sk_p, "disabled": sk_dis,
			}
		))
