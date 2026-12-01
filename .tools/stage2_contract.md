# Stage 2 contract — «Основа интерфейса» — orchestrator-owned
User spec: `.tools/spec_ru.txt` lines 112-125 (stage 2, items 1-12). User feedback: «интерфейсы фигня» -> this stage
must be a REAL visual upgrade, not a refactor: style «коллекционные карточки в ночном небе» (dark violet base, soft
rounding, bright colour only where it means something). Stage 3 (lines 126-155) redesigns each screen in depth —
do NOT do stage 3 items unless listed below, but build everything so stage 3 only changes your files locally.

Rules (all agents): Godot 4.3 API only (no typed Dictionary[...], no @export_tool_button, no .uid reliance),
explicit types (`var x: float = d["k"]`, never `:=` from Dictionary/untyped Array), GL Compatibility, 60 FPS on a
mid phone (no nodes created per frame, pool/reuse), Russian UI text, NO emoji anywhere in UI, no technical words
in UI, no stubs/TODO, gdlint 0 with NO new `gdlint: disable`, NEVER gdformat, do not commit, touch ONLY your files
(ask the orchestrator through your report for anything else), headless runs print 0 ERROR/WARNING, never break
saves (smoke_3_legacy), keep every existing mechanic and content. Scripts live next to their scenes (`ui/`,
`screens/`); `class_name` for components, NO class_name on autoload scripts.
Skills to read (as reference, the spec wins on conflicts): C:\Users\HomePC\godot-tools\skills\
awesome-gamedev-agent-skills\skills\godot\godot-ui-control, ...\disciplines\game-ui-ux, godotprompter\skills\
{godot-ui,responsive-ui,hud-system,mobile-development,input-handling,tween-animation,godot-code-review}.
Verify with `.tools/check.ps1` (isolated temp copy, parallel-safe; read its header). Look at your own screenshots
(read the PNGs) and iterate until it looks premium (mobile gacha / collectible-card game quality, our cute style).

## 0. Addons (verified by the orchestrator in Godot 4.3)
- ThemeGen (Inspiaaa/ThemeGen, MIT): `addons/theme_gen/` (programmatic_theme.gd + LICENSE.md only; NOT the
  save_sync plugin). Loads in Godot 4.3. ProgrammaticTheme extends EditorScript but has no editor-only calls, so
  a headless runner can instantiate it and call `_run()`.
- TweenFX (EvilBunnyMan/TweenFX, MIT): `addons/TweenFX/` — loads in 4.3 ONLY with its autoload `TweenFX`
  registered (plugin.gd adds it). Use for short UI juice (pulse of the currency, card pop-in, press) where it
  fits; our own tweens are fine where TweenFX does not fit.
- Simple GUI Transitions: NOT usable (uses `@export_tool_button`, Godot 4.4+, parse error in 4.3) -> screen
  transitions are our own code (W). Source clones: C:\Users\HomePC\AppData\Local\Temp\claude\
  C--Users-HomePC-telepuzishion\c43d07cb-f19c-4392-b57f-2eeb25a7e994\scratchpad\addons_probe\{ThemeGen,TweenFX}.

## 1. Owners and phases
Phase 1 (parallel): W-A (split), S (style), I (icons). Phase 2 (after W-A, parallel): W-B (shell), H (home),
L (lab/arena/legends). S and I stay available for change requests.

| owner | files (exclusive) |
|---|---|
| W | scripts/main.gd, scenes/Main.tscn, screens/screen_base.gd, ui/top_bar.*, ui/nav_bar.*, ui/settings_panel.*, ui/ui_fx.gd, ui/ui_window.gd, scripts/settings.gd, scripts/game_data.gd (signals/reset only), scripts/graphics_selector.gd, default_bus_layout.tres, project.godot, addons/TweenFX/, .tools/smoke/smoke_1..4_*, smoke_8_ui.*, shot_ui.*, shot_stage0/1.*, tests/test_gamedata_signals.gd, tests/test_settings.gd, tests/test_ui_window.gd. Phase A only: creates screens/{home,lab,arena,legends}.{tscn,gd} then hands them over. |
| S | addons/theme_gen/, ui/ui_tokens.gd, ui/theme_gen.gd, ui/theme_gen_run.gd, ui/theme.tres, ui/theme_light.tres, ui/skin/*, assets/fonts/*, .tools/smoke/shot_theme.*, tests/test_theme.gd |
| I | assets/icons/*.svg, ui/ui_icons.gd, ui/icon_chip.{tscn,gd}, ui/rarity_stars.{tscn,gd}, .tools/smoke/shot_icons.*, tests/test_icons.gd |
| H | screens/home.{tscn,gd}, ui/creature_card.*, ui/hero_panel.*, ui/team_slot.*, .tools/smoke/smoke_5_3d.*, shot_3d.* |
| L | screens/lab.*, screens/arena.*, screens/legends.*, ui/legend_card.*, ui/trial_row.*, ui/battle_result.*, scripts/battle_arena.gd, scripts/ult_button.gd, scripts/energy_gauge.gd, scripts/fx_manager.gd, .tools/smoke/smoke_6_*, smoke_7_*, shot_arena_*, shot_battle3d.*, shot_cutscenes.*, shot_legends.* |
Smoke edits: only lines your change broke (e.g. a button text you changed); say so in the report.

## 2. Shared interfaces (names are FINAL; values may be tuned by the owner)
### 2.1 UiTokens — ui/ui_tokens.gd (S), `class_name UiTokens extends RefCounted`, consts + static funcs only
SP_1..SP_4 = 8/16/24/32 (8 px grid); R_S/R_M/R_L = 12/20/28; FS_BADGE 14 (digits/hotkeys inside badges ONLY),
FS_BODY 16 (minimum for readable text), FS_SUB 20, FS_TITLE 26, FS_HEAD 34; TOUCH_MIN 48, TOUCH_MIN_COMPACT 56;
HOVER_SCALE 1.03, PRESS_SCALE 0.96, T_PRESS 0.08, T_HOVER 0.12, T_SCREEN 0.18, LONG_PRESS_SEC 0.4;
GOLD #ffd23f (ONLY currency and rewards), OUTLINE #231338.
`NIGHT` and `DAY` palettes: Dictionary with EXACTLY these keys: sky_top, sky_bottom, bg, surface, surface_2,
surface_3, border, border_strong, text, text_dim, text_faint, accent, accent_hover, accent_pressed, on_accent,
focus, success, danger, warning, info, overlay, shadow.
`static func col(key: String, night: bool = true) -> Color`, `rarity_color(rar: int) -> Color` (GameData.RARITIES),
`element_color(el: int) -> Color` and `element_id(el: int) -> String` (GameData.ELEMENTS index), `font(kind:
String) -> Font` with kind "regular" | "semibold" | "extrabold".

### 2.2 Theme variations — ui/theme.tres (night, default) + ui/theme_light.tres (day), same names in both (S)
Base types styled with all states (normal/hover/pressed/disabled/focus; focus = visible ring): Button, Label,
PanelContainer, Panel, ProgressBar, CheckBox, CheckButton, OptionButton, PopupMenu, VScrollBar, HScrollBar,
ScrollContainer, LineEdit, TooltipPanel, TooltipLabel, AcceptDialog/ConfirmationDialog (Window), HSeparator,
VSeparator, RichTextLabel. Default font Nunito Regular 16; buttons SemiBold; titles ExtraBold.
- PanelContainer: CardPanel, CardPanelR1..CardPanelR5 (rarity border), InnerPanel, TopBarPanel, NavBarPanel,
  ChipPanel, ElementChip_<el_id> (10: fire water leaf bolt ice wind earth light shadow star), RarityPlateR1..R5,
  HudPanel (over the 3D stage, semi-transparent), OverlayPanel (modal dim), ShowcasePanel (creature stage).
- Panel: SelectionFrame (transparent, accent ring).
- Button: PrimaryButton, DangerButton, GhostButton, IconButton (square, >= TOUCH_MIN), NavButton (toggle; pressed
  = active tab), SegmentButton (toggle segments), SkillButton_<el_id> (10), CardButtonR1..CardButtonR5 (a whole
  clickable card: rarity border; pressed = selected glow; used with toggle_mode for selection).
- Label: HeadingLabel 34, TitleLabel 26, SubtitleLabel 20, DimLabel, GoldLabel, ChipLabel, BadgeLabel 14,
  SuccessLabel, DangerLabel, WarningLabel, InfoLabel, OutlinedLabel (light text + dark outline, over 3D),
  NameLabelR1..R5 (rarity colour, readable on BOTH themes: darker shades in the day theme).
- ProgressBar: XpBar, HpBarPlayer, HpBarEnemy, EnergyBar, StatBar.
Code may still set DATA colours that have no variation (e.g. ult colour); everything else comes from the theme.
No `add_theme_*_override` for styles/sizes/fonts in new or touched code.

### 2.3 Icons — assets/icons/<id>.svg (I) + ui/ui_icons.gd `class_name UiIcons`
One style: 64x64 viewBox, chunky friendly shapes, flat fills + one highlight, outline #231338 (stroke ~4 at 64,
round joins/caps), readable at 24 px, no text inside icons. Required ids (UiIcons.IDS):
custard; tab_home tab_lab tab_arena tab_legends; el_fire el_water el_leaf el_bolt el_ice el_wind el_earth
el_light el_shadow el_star; rar_1..rar_5; st_burn st_stun st_freeze st_curse; mutation crown lock day night
settings; star star_empty; stat_hp stat_atk stat_def stat_mag stat_spd; arrow_left arrow_right close check team
release art model sound music fullscreen vibration shake speed reset trophy swords heal mutagen breed xp passive
ult info warning.
API: `static func get_icon(id: String) -> Texture2D` (cached; null if missing), `element(el: int)`,
`rarity(rar: int)`, `status(st_id: String)`, `stat(i: int)` (0 hp,1 atk,2 def,3 mag,4 spd).
Components (I): `IconChip` (ui/icon_chip.tscn, root PanelContainer `ChipPanel` or `ElementChip_<id>`):
`setup(icon: Texture2D, text: String, tooltip: String = "", variation: StringName = &"ChipPanel")`, text may be
empty (icon-only chip, still >= 32 px tall, tooltip via hover/long-press); `RarityStars` (ui/rarity_stars.tscn):
`set_rarity(rar: int)` shows rar filled stars of 5 (rarity is never shown by colour only).

### 2.4 ScreenBase — screens/screen_base.gd (W), `class_name ScreenBase extends Control`
`signal navigate_requested(tab: String)`; `var screen_id: String`; virtual: `on_show()`, `on_hide()`, `refresh()`,
`handle_back() -> bool` (true = consumed), `handle_browse(dir: int) -> bool`, `set_compact(on: bool)`.
Screens are instanced ONCE by the shell and only shown/hidden. Hidden screens: `process_mode = DISABLED`, no 3D
rendering (CreatureView already uses UPDATE_WHEN_VISIBLE). Screens listen to GameData signals and update only the
affected nodes; coalesce with one deferred refresh per frame; a hidden screen marks itself dirty and refreshes in
`on_show()`. Components expose `bind(data)`.

### 2.5 GameData signals (W): custard_changed(value: int), roster_changed(), team_changed(),
night_mode_changed(is_night: bool), progress_reset(). Emitted by every mutator (custard setter, breed, release,
mutate_existing, apply_battle_result, team_add/remove/move, load_game, new_game). `reset_progress()` deletes the
save, starts a new game, saves, emits all of them. Unit tests for every emitter.

### 2.6 Settings (W): new keys with typed vars + persistence: battle_speed (1|2), sound, music, fullscreen,
vibration, reduce_shake (battle_camera_3d already reads "reduce_shake"). Helpers: `shake_scale() -> float`,
`vibrate(ms: int)` (mobile + setting), audio = mute of buses "Music"/"SFX" in default_bus_layout.tres (stage 6A
adds sounds to these buses).

### 2.7 Autoloads (W): `UiFx` (ui/ui_fx.gd), `UiWindow` (ui/ui_window.gd), `TweenFX` (addon).
UiFx: every BaseButton (and any Control in group "ui_hover") gets pivot at centre (kept on resize), hover scale
1.03 + theme hover highlight, press 0.96 and back, CURSOR_POINTING_HAND; long-press 0.4 s on touch shows the
control's tooltip_text in a themed popup (PC: native tooltip, `gui/timers/tooltip_delay_sec` 0.4); hover never
sticks after a tap on a touchscreen (note: project has emulate_touch_from_mouse=true — on PC mouse is NOT touch).
UiWindow: `compact: bool`, `signal compact_changed(on: bool)`, min window 1024x640 (desktop), F11 + Settings
fullscreen (persisted), safe-area margins (mobile) from DisplayServer.get_display_safe_area(), small screen =
diagonal < 7" (screen_get_size / screen_get_dpi) -> root content_scale_factor 1.3-1.5 + compact. Test override:
user args `--ui-compact` and `--ui-scale=<f>` (after `--`).

## 3. Tasks
### W-A (phase 1, FIRST, fast): split without visual change
main.gd -> shell + screens/{home,lab,arena,legends}.{tscn,gd} (extends ScreenBase), moving the current render
code as-is (it may still rebuild its own content in refresh()). Screens created once; `_show_tab` shows/hides.
GameData signals + reset_progress, Settings keys, ScreenBase, InputMap actions (ui_back Esc, toggle_fullscreen F11,
browse_prev/next Left/Right, battle_skill_1..4 keys 1-4, battle_ult Q, battle_fast Space). Keep the smoke API on
main: current_tab, _show_tab, fx, sky_rect, custard_lbl, arena, hero_idx, hero_view, quality_btn, _apply_sky,
_toggle_night, _toggle_graphics, _update_hud, _start_practice, _start_trial, _launch_arena_battle, _clear_content
(properties may proxy to screens). Leaving the arena tab abandons a running battle exactly as today (stage 3 adds
«Сдаться?»). Full check green -> report «PHASE A DONE» and stop.
### W-B (phase 2): shell
TopBar (title as a logo label, custard chip icon+number GoldLabel pulsing on change, day/night IconButton that
shows ONE icon of the current mode, settings IconButton); NavBar (4 NavButtons icon+label; active = accent,
icon 1.15x, 4 px top stripe; compact = icon + short label «Дом/Лаба/Арена/Леги»); transitions slide+fade 0.18 s
(direction by tab order, safe under rapid clicks); SettingsPanel modal (OverlayPanel+CardPanel): Скорость боя
x1/x2 (SegmentButton), Звук, Музыка, Полный экран (PC only), Вибрация (phone only), Меньше тряски, Модели
объёмные/плоские (the old 3D/2D button), Графика (GraphicsSelector), Сбросить прогресс (DangerButton, two
confirmations) — all persisted; day/night swaps theme on get_tree().root (covers popups/tooltips) + sky colours
from UiTokens; Esc: close tooltip/popup/settings -> previous tab -> nothing on home; during an active battle Esc
does nothing (stage 3). ←/→ browse on home even after clicking a button. Theme assigned in project.godot
gui/theme/custom and Main.tscn root once S delivers.
Smoke `smoke_8_ui` (new): screens instanced once (same instance ids after 20 tab switches + custard/roster/team
changes), nav active state, transitions end, settings persist, reset twice-confirmed, F11 flag, compact mode
(--ui-compact), scans of the whole visible tree on every tab (night+day, normal+compact): no emoji in any
Label/Button/RichTextLabel text or tooltip, every readable text >= 16 (BadgeLabel exempt), every visible
BaseButton >= 48x48 (>= 56 compact), nothing outside the viewport. 50 pets on home: avg frame time logged.
Shot `shot_ui`: every tab x {1280x820, window 1600x900, window 1800x760, compact 1600x720 --ui-scale=1.5} x night,
plus day for 1280x820, settings panel open, a tooltip, a confirm dialog -> .tools/shots/ui_*.png.
### S (phase 1): theme, tokens, fonts
ThemeGen in addons/theme_gen; ui/theme_gen.gd extends ProgrammaticTheme with setup_night/setup_day from UiTokens;
ui/theme_gen_run.gd (extends SceneTree) regenerates both .tres headless:
`Godot --headless --path . --script res://ui/theme_gen_run.gd`. Fonts: Nunito (OFL, Cyrillic) Regular/SemiBold/
ExtraBold (static TTFs or the variable font + FontVariation .tres) + OFL.txt in assets/fonts/. Every variation
in 2.2 with all states, both themes; soft shadows on cards, rarity glow on CardButtonR4/R5, collectible-card look.
shot_theme: a gallery of every variation and base control on night and day -> .tools/shots/theme_*.png.
test_theme: both themes load, contain every variation of 2.2, text font sizes >= 16 except BadgeLabel, fonts load.
### I (phase 1): icons + icon components
All ids of 2.3 as hand-written SVG; UiIcons; IconChip; RarityStars. shot_icons: contact sheet of all icons at
24/32/48/64 px on night + day surfaces -> .tools/shots/icons_*.png; also rasterise the SVGs with PhotoCraft CLI
(C:\Users\HomePC\AppData\Local\Programs\PhotoCraft\photocraft-0.16.0-windows-x64-portable\photocraft-cli.exe,
`commands`/`convert`; PhotoCraft has no SVG writer) into .tools/shots/icons_photocraft.png as a second renderer
check. test_icons: every id exists, loads as Texture2D, 64x64 viewBox, uses #231338.
### H (phase 2): Супердом in scenes
CreatureCard (CardButtonR<n>, toggle = selected): name NameLabelR<n>, RarityStars, level badge, element icons,
mutation icon+count, team icon; `bind(p)`, `set_selected(on)`, `signal card_pressed(uid: int)`. HeroPanel
(CardPanelR<n>): showcase (CreatureView or holo art) in ShowcasePanel, name NameLabelR<n>, RarityPlateR<n> with
stars + rarity name, element chips, level + XpBar, 5 stats as IconChips (stat_*), bio, mega passive as a plate,
other passives/mutations as IconChips with tooltips (compact: chips only), actions ◀ ▶ (IconButton arrows),
Мутировать (cost with custard icon), Модель/Арт, В команду/Убрать, Отпустить (themed confirm). TeamSlot x3 with
order controls. Roster grid of pooled CreatureCards (3-4 columns by width, 2 in compact). Partial updates only
(custard -> buttons' enabled state; team -> slots + team marks; roster -> grid pool). ←/→ (handle_browse), swipe
on the showcase, mouse wheel over the showcase.
### L (phase 2): Лаборатория, Арена, Высш. леги + battle UI
Lab: two parent showcases + parent name/rarity + «Сменить», mutagen as a CheckButton with the mutagen icon,
preview in InnerPanel (element chips for pairs, tiers, rarity chances as RarityPlate chips with %, recipe hint,
pity counter), «Скрестить» PrimaryButton with custard icon + cost; disabled and showing how much custard is
missing when short. Arena: hosts BattleArena per battle; BattleResult scene (themed, rewards in GoldLabel with
custard icon, «Ещё бой» Primary, «В Супердом»); empty-team notice. BattleArena: HP plates HudPanel + HpBar*
+ OutlinedLabel, skill buttons SkillButton_<el> with element icon (heal icon for heal skills), lock icon when
locked, hotkey badge 1-4 (PC), keys 1-4 / Q / Space via InputMap, battle speed = Engine.time_scale while a
battle presents (Settings.battle_speed; ALWAYS restored to 1.0 when the battle ends, the screen hides or the node
exits), Space or a tap on the stage outside cutscenes fast-forwards the current turn (x2.5 on top), cutscene skip
unchanged, compact layout: the whole battle fits 1215x547 without scrolling. UltButton/EnergyGauge restyled
(EnergyBar). fx_manager: no emoji (icons), reduce_shake. Settings.vibrate on the player's KO and ult impacts.
Legends: header, segmented «Модель | Арт» (SegmentButton), trials ladder rows (trophy icon, recommended level,
reward GoldLabel + custard icon, status chip with lock/check), legend cards (CardPanelR5, showcase, name with
crown icon, recipe, passive chips, ult line, «Тест-бой за …»).

## 4. Acceptance (orchestrator)
check.ps1 -Frames 300 -WinFrames 120 -Smoke -Tests -Lint -Shots all PASS (0 errors/warnings except the known
smoke_1 exit warning); smoke_8_ui scans PASS; review of ui_*/theme_*/icons_* PNGs; old save loads; every existing
button/flow still works; 60 FPS with 50 pets. Report: what you did, files, how verified (commands + PNG paths),
risks, change requests for other owners. End with RESULT: PASS or RESULT: FAIL.
