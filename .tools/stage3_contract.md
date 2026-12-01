# Stage 3 contract — «Экраны» — orchestrator-owned
User spec: `.tools/spec_ru.txt` lines 126-155 (stage 3) + line 177 (Lab reveal sequence, built now). Every screen must
answer at once «что у меня есть и что делать дальше». Style stays «коллекционные карточки в ночном небе» from stage 2
(premium mobile collectible-card quality, our cute style). The user said «интерфейсы фигня» before stage 2: every
screen you touch must look clearly better than now — look at your own screenshots and iterate.

Rules (all agents): Godot 4.3 API only (no typed Dictionary[...], no @export_tool_button, no .uid reliance),
explicit types (`var x: float = d["k"]`, never `:=` from Dictionary/untyped Array), GL Compatibility, 60 FPS on a mid
phone (no nodes created per frame, pool/reuse, nothing heavy in _process), Russian UI text, NO emoji, no technical
words in UI, no stubs/TODO, gdlint 0 with NO new `gdlint: disable`, NEVER gdformat, do not commit, touch ONLY your
files (ask the orchestrator through your report for anything else), headless runs print 0 ERROR/WARNING, never
break saves (smoke_3_legacy), keep every existing mechanic. Theme variations only (no add_theme_*_override for
styles/sizes/fonts; DATA colours such as rarity/element/ult colours may be set in code). Readable text >= 16
(BadgeLabel 14 for digits only), touch targets >= 48 (>= 56 compact). Day + night themes, normal + compact
(phone preview: `-- --ui-compact --ui-scale=1.5`; strictest case 1280x820 x1.5 = ~853x547 logical).
Skills (reference; the spec wins): C:\Users\HomePC\godot-tools\skills\awesome-gamedev-agent-skills\skills\godot\
godot-ui-control, ...\disciplines\game-ui-ux, godotprompter\skills\{godot-ui,responsive-ui,hud-system,
mobile-development,input-handling,tween-animation,godot-code-review}.
Verify with `.tools/check.ps1` (isolated temp copy, parallel-safe; read its header; `-Scenes <one>`, `-ShotFilter
<prefix>`, `-Keep`). NEVER pipe check.ps1 into `Select-Object -First N` (it kills the harness and orphans Godot):
redirect to a file (`*> file`) and filter with Select-String. Read your PNGs.

## 0. What exists (stage 2 — read the code before changing it)
ScreenBase (screens/screen_base.gd): screens created once, shown/hidden, `navigate_requested(tab)`, on_show/on_hide/
refresh/handle_back/handle_browse/set_compact. GameData signals custard_changed/roster_changed/team_changed/
night_mode_changed/progress_reset; `GameData.display_name(p)` + creature field `nick` (normalized, "" = none) were
added by the orchestrator. UiTokens, theme variations (ui/theme_gen.gd -> theme.tres/theme_light.tres, regenerate
`Godot --headless --path . --script res://ui/theme_gen_run.gd`), UiIcons (62 SVG), IconChip, RarityStars,
`UiFx.show_tooltip(ctrl)`, UiWindow.compact/compact_changed, Settings.get_value/set_value (persisted),
CreatureView.show_creature(p, facing) (facing 1.0 / -1.0, pedestal + shadow), BattleArena.abort_battle().

## 1. Owners and phases
Phase 1 (parallel): D (data), P (portraits/theme/icons), B (battle UI). Phase 2 starts when D and P report
«PHASE 1 DONE» (orchestrator relays): A (arena flow + shell), H (home), L (lab), G (legends); B continues.

| owner | files (exclusive) |
|---|---|
| D | scripts/game_data.gd, scripts/battle_rules.gd (names in texts only), scripts/settings.gd, tests/test_stage3_data.gd (new), existing tests/test_*.gd that cover changed GameData behaviour, .tools/smoke/smoke_9_consts.*, .tools/smoke/fixtures/old_game_data.gd (refresh from HEAD only if smoke_9 needs it; never touch the save fixtures) |
| P | ui/portrait_cache.gd (new autoload `Portraits`), project.godot (phase 1: ONLY the Portraits autoload line), ui/ui_tokens.gd, ui/theme_gen.gd, ui/theme_gen_run.gd, ui/theme.tres, ui/theme_light.tres, ui/skin/*, assets/icons/* (new ids), ui/ui_icons.gd, ui/icon_chip.*, ui/rarity_stars.*, tests/test_portraits.gd (new), tests/test_theme.gd, tests/test_icons.gd, .tools/smoke/shot_theme.*, shot_icons.*, shot_portraits.* (new) |
| B | scripts/battle_arena.gd, ui/battle/* (new: hp_plate, skill_button, battle_log, turn_indicator, platform_2d …), scripts/ult_button.gd, scripts/energy_gauge.gd, scripts/fx_manager.gd, scripts/battle_stage_3d.gd (screen-anchor helpers only), .tools/smoke/smoke_6_*, smoke_7_*, shot_arena_a.*, shot_arena_ult.*, shot_battle3d.*, shot_cutscenes.*, shot_battle_ui.* (new) |
| A | scripts/main.gd, scenes/Main.tscn, screens/screen_base.gd, screens/arena.*, ui/battle_result.*, ui/trial_row.*, ui/arena_prep.* + ui/trials_panel.* (new), ui/top_bar.*, ui/nav_bar.*, ui/settings_panel.*, ui/ui_fx.gd, ui/ui_window.gd, project.godot (phase 2), tests/test_ui_window.gd, tests/test_gamedata_signals.gd, .tools/smoke/smoke_1..4_*, smoke_8_ui.*, shot_ui.*, shot_stage0.*, shot_stage1.*, shot_arena_flow.* (new) |
| H | screens/home.*, ui/hero_panel.*, ui/creature_card.*, ui/team_slot.*, ui/stat_bars.*, ui/mutate_dialog.*, ui/rename_dialog.*, ui/sort_filter_bar.* (new), scripts/creature_view.gd, .tools/smoke/smoke_5_3d.*, shot_3d.*, shot_home.* |
| L | screens/lab.*, ui/creature_picker.*, ui/mutagen_toggle.*, ui/rarity_chance_bar.*, ui/reveal_overlay.* (new), .tools/smoke/shot_l_screens.* (keep only lab shots there), shot_reveal.* (new) |
| G | screens/legends.*, ui/legend_card.*, ui/legend_detail.* (new), .tools/smoke/shot_legends.* |
Smoke/test edits outside your files: only lines your change broke (a renamed button text, a moved node) — say so
in the report. Shared components are consumed read-only by others (CreatureCard = H; IconChip/RarityStars = P;
TrialRow = A).

## 2. Shared interfaces (names are FINAL; values may be tuned by the owner)
### 2.1 GameData (D) — every mutator saves and emits the existing signals
- `const NICK_MAX: int = 16`; `rename(uid: int, nick: String) -> bool`: strip, collapse inner whitespace, keep only
  letters (any script), digits, space and `-'.,`; cut to NICK_MAX; empty or equal to the creature's name -> nick "".
  false for an unknown uid. Emits roster_changed. Old saves without `nick` load unchanged (SAVE_VERSION stays 2).
- `mutate_preview(p: Dictionary, lock_idx: int = -1) -> Dictionary` = {"cost": int, "can_afford": bool, "mode":
  "add"|"reroll_both"|"reroll_one", "keep": String (mutation id or ""), "replace": Array (ids that will change)}.
- `mutate_existing(p: Dictionary, lock_idx: int = -1) -> String` (name of the first NEW mutation, "" if not
  affordable). < 2 mutations: add one (unchanged). 2 + no lock: two DISTINCT new ones (old code could collapse to
  one). lock 0/1: keep muts[lock_idx], the other becomes a random mutation different from both current ones. Same
  cost MUTATE_COST.
- `const SORT_KEYS: Array = ["rarity", "level", "new"]`; `sorted_roster(sort_key: String, el_filter: int = -1) ->
  Array` (references into roster). rarity: rar desc, tier desc, lvl desc, uid asc; level: lvl desc, rar desc, uid asc;
  new: uid desc. el_filter >= 0 keeps creatures with e1 or e2 == el_filter.
- `signal lab_pair_changed`, emitted by set_lab_slot, apply_recipe_to_lab, load_game/new_game/reset.
- `breed_preview(...)` gains "pair_chances": Dictionary "lo_hi" -> float (sums to 1.0); every existing field and
  value stays identical (tests compare preview vs real breeding). Factor the math into `_pair_dist(a, b, mutagen)` /
  `_tier_dist(a, b, mutagen)` shared with recipe_parents.
- `legend_progress(key: String) -> Dictionary` = {"key", "e_lo", "e_hi", "need_tier", "owned": bool (a supreme with
  this key in the roster), "best_tier": int (max tier of roster creatures whose element pair == {e_lo, e_hi}; -1 if
  none), "best_uid": int (-1), "has_lo": bool, "has_hi": bool}.
- `recipe_parents(key: String, mutagen: bool = true) -> Array` = [uid_a, uid_b] (distinct) or [] when the roster lacks
  e_lo or e_hi. Exact search over roster pairs (both orders) maximising P(pair == {lo,hi}) * P(tier == need), then
  P(pair == {lo,hi}), then tier sum, then levels, then lower uids. <= 20 ms for 200 creatures (measure).
- `apply_recipe_to_lab(key: String) -> bool`: lab_pair = recipe_parents(key); false (no change) when [].
- `apply_battle_result(...)` gains "fighters": Array (team order) of {"uid", "name" (display_name), "xp_gain",
  "lvl_from", "xp_from", "lvl_to", "xp_to"}; existing keys unchanged.
- Battle log texts built in BattleRules/BattleArena use `GameData.display_name`.
- Settings keys used by H (persisted through Settings.get_value/set_value; D makes sure both persist):
  "home_sort" (String, default "new"), "home_filter" (int, default -1).

### 2.2 Portraits (P) — autoload `Portraits` = ui/portrait_cache.gd (extends Node, NO class_name)
- `bind_portrait(target: TextureRect, p: Dictionary, size_px: int = 128) -> void`: cached texture at once; otherwise a
  placeholder (element icon of e1, alpha 0.35) and the real portrait crossfades in (0.15 s) when baked, only if the
  target is still valid and still bound to the same key (pooled cards rebind freely; latest bind wins).
- `get_portrait(p, size_px = 128) -> Texture2D` (null if not baked yet; queues a bake), `key_for(p, size_px) -> String`
  (uid + visual signature: every appearance field, muts, tier, v, supreme, art, graphics mode, size — NOT nick),
  `signal portrait_ready(key: String)`, `is_supported() -> bool` (false on the headless/dummy renderer: placeholders
  only, no errors, no bakes), `clear()`.
- Bake: offscreen SubViewport (transparent, own world, UPDATE_ONCE) with the same model CreatureView shows for the
  current mode (Tubby3D / legend models in 3D, TubbyRig in 2D), head-and-torso framing (face large, readable at 64
  px), no pedestal. Budget: <= 1 bake per frame, reuse the bake viewport/model (no node churn per bake), LRU 200.
  Clears on Settings graphics_3d/quality change and progress_reset. Measure avg bake ms; home with 50 pets must stay
  < 16.6 ms/frame after baking.

### 2.3 Theme, icons, chips (P) — both themes, all states
- ProgressBar: HpBarHigh, HpBarMid, HpBarLow (HP > 50 % / > 20 % / else).
- PanelContainer: TurnPlayerChip, TurnEnemyChip. Panel: ReserveDotAlive, ReserveDotActive, ReserveDotFainted (~14 px).
- Button: ToggleCardButton (large toggle card; pressed = accent ring + glow), SlotButton (large clickable showcase
  slot, hover/focus ring), ChipButton (ChipPanel look, clickable).
- Label: TagGoodLabel, TagBadLabel (small bold tags with a background, for x2 / x0.5 on skills).
- Icons (same style as stage 2, added to UiIcons.IDS): rename sort filter flag dna capsule heart unlock eye retry
  target recipe hourglass.
- IconChip `set_clickable(on: bool)`: click or tap shows its tooltip (UiFx.show_tooltip), hand cursor; hover tooltip
  unchanged.

### 2.4 Shell, routing, surrender (A) — consumers: B, H, L, G
- ScreenBase virtual `can_leave(next_tab: String) -> bool` (default true). A screen returning false asks the user and
  later emits `navigate_requested(next_tab)` itself if confirmed.
- main `request_tab(tab: String)` = user navigation (NavBar, Esc/back) through can_leave. `_show_tab(tab)` stays the
  programmatic force switch (smoke API; abandons a battle silently as today).
- Routing: LabScreen `signal view_creature_requested(uid: int)` -> HomeScreen `select_uid(uid: int)` + request_tab
  ("home"); main no longer jumps to home after breeding. LegendsScreen `practice_requested(sup_key)` (exists) ->
  arena practice; LegendsScreen `signal recipe_requested(sup_key: String)` -> GameData.apply_recipe_to_lab + lab tab.
  LegendsScreen `trial_requested` is removed (trials move to the arena).
- BattleArena (B): `is_active() -> bool`, `surrender() -> void` (clean abort, NO rewards, nothing saved, time scale
  restored), `signal battle_surrendered`. Keep the smoke API: busy, over, pl_team, en_team, pi, ei, pl_hp_lbl,
  en_hp_lbl, pl_bar, en_bar, log_lbl (= label of the newest log line), _on_player_skill, _refresh_stage, fx, stage,
  moves_box, ult_btn, last_result, start_battle, abort_battle, restore_battle_speed.

### 2.5 Shared components
- CreatureCard (H): existing bind/set_selected/set_in_team/set_compact/card_pressed + new `set_disabled_reason(text:
  String)` ("" = enabled; else dimmed, not pressable, tooltip = text) and `set_read_only(on: bool)` (not toggleable,
  no selection). Portrait via Portraits.bind_portrait. L (picker) and A (prep) use it as is.
- Overlay entry points (for smoke_8_ui scans and shots): HomeScreen `open_mutate_dialog(uid)`, `open_rename_dialog
  (uid)`; LabScreen `open_picker(slot: int)`, `show_reveal(child: Dictionary, instant: bool = false)`; LegendsScreen
  `open_detail(sup_key: String)`; ArenaScreen `show_prep()`, `open_trials()`, `ask_surrender(next_tab: String)`.
  Every overlay closes on Esc (handle_back returns true) and on its close button.

## 3. Tasks
### D (phase 1, fast): data API of 2.1 + tests/test_stage3_data.gd (rename sanitising/limit/reset/old save; mutate
preview modes, lock keeps the id, distinct reroll, cost; sorted_roster orders + filter; legend_progress; recipe_parents
on crafted rosters incl. [] and distinctness, preview with them has supreme_chance > 0 when tiers allow;
pair_chances sum 1 and old preview fields unchanged; apply_battle_result fighters agree with add_xp; lab_pair_changed).
Run -Tests -Lint -Smoke. Report «PHASE 1 DONE» with the final signatures, then stay available for change requests.
### P (phase 1): theme/icons/IconChip of 2.3 FIRST (others build on them), then Portraits of 2.2. Update test_theme,
test_icons; tests/test_portraits.gd (key changes with mutations, not with nick; LRU; headless = no errors); shot_icons,
shot_theme; shot_portraits = contact sheet of ~20 creatures (founders, hybrids of every tier, all 5 legends) in 3D and
2D on night/day -> .tools/shots/portraits_*.png. Report «PHASE 1 DONE» with bake ms and frame times.
### B (phase 1 + 2): battle screen (spec 145-149)
Split battle_arena.gd (ends < 900 lines) into ui/battle/ components. Stage ~55 % of the window height on PC;
compact: the whole battle (stage, plates, log, skills, ult) fits 853x547 logical without scrolling, stage >= 45 %.
2D fallback: fighter positions as fractions of the stage size (player bottom-left, enemy top-right, recomputed on
resize) + a platform ellipse with soft shadow under each. HpPlate (HudPanel) BESIDE its fighter (Pokémon layout:
enemy plate left of the enemy in the upper half, player plate right of the player in the lower half; from the
active fighter's screen anchor — 3D camera overview / 2D rig position — clamped into the stage, never over the
fighter's body; tween 0.2 s on swaps; hidden during ult cutscenes): display name, «Ур. N», element icons, HP bar
HpBarHigh/Mid/Low, «hp/max», status icon + remaining turns badge, one reserve dot per team member (alive/active/
fainted). SkillButton: element colour + icon (heal icon for heals), name, «Сила N», «Точн. N %» (BattleRules.hit_chance
vs the current enemy), TagGood/TagBad «×2» «×4» «×0.5» «×0.25» «×0» vs the current enemy (BattleRules type
effectiveness), lock icon + disabled for locked skills, hotkey badge 1-4 on PC, tooltip (hover / long-press) with what
the skill does (status chance, «Ходит первым», heal). Turn indicator «Твой ход» (TurnPlayerChip, gentle pulse while
waiting for input) / «Ход соперника» (TurnEnemyChip while the enemy's action plays). BattleLog: 3-4 lines (compact
2-3), new line slides + fades in 0.18 s, older lines dim, crit/KO/×2 lines tinted, pooled labels. Space / stage tap
fast-forward unchanged. is_active/surrender/battle_surrendered of 2.4. Smoke_6/7 updated for the new layout + new
checks: plates beside and not overlapping their fighter (3D and 2D, 1280x820 and compact), status turns shown, x2
tag vs a weak enemy, locked skill, <= 4 log lines with the newest last, surrender leaves no coroutines/time scale.
shot_battle_ui: night/day, 1280x820, 1600x900, compact; status with turns, x2/x0.5 tags, locked skill, full log,
enemy's turn, both modes 3D/2D -> .tools/shots/bui_*.png. Carry-over to fix if cheap: enemy plate covering the enemy
on the narrow phone stage (now solved by the layout), 2D damage numbers vs the moving 3D camera (stage 4 otherwise).
### A (phase 2): arena flow + shell (spec 144, 150, 151)
Arena tab shows the PREP screen (no auto-start): left «Твоя команда» (3 read-only CreatureCards in team order or an
empty-team notice with a «В Супердом» button), right «Соперники» (generated once with GameData.generate_enemies and
kept until fought or the team changes; level, elements, rarity), «В бой» (PrimaryButton, Enter/Space), «Испытания»
(TrialsPanel: TrialRow list moved here from Legends — lock/check status, recommended level, reward; picking one
shows that trial's enemies in the prep with a «Испытание N» header), «Сменить команду» (-> home). Battle starts with
exactly the shown enemies. Result (BattleResult): «Победа»/«Поражение»/«Тренировка», custard reward counting up over
~0.6 s (gold, custard icon), one row per fighter with portrait, name, «+N опыта» and an XP bar filling from xp_from to
xp_to through level-ups («Новый уровень!» badge), first trial clear line, buttons «Ещё бой» (normal -> prep with
new enemies; trial -> prep of the same trial if lost, else a normal prep; practice -> same practice) and «В
Супердом». Surrender: NavBar/Esc during an active battle -> themed confirm «Сдаться? Бой закончится без награды.»
[«Сдаться» DangerButton] [«Продолжить бой»]; practice: «Выйти из тренировки?». Routing + request_tab of 2.4.
smoke_1..4 updated to the prep flow (programmatic API unchanged), smoke_8_ui scans extended to prep, trials panel,
surrender dialog, result and every overlay entry point of 2.5 (night/day, normal/compact). shot_arena_flow: prep
(night/day/compact, trial selected, empty team), trials panel, surrender dialog, result win mid-count + final with a
level-up, loss, practice -> .tools/shots/aflow_*.png. shot_ui keeps working.
### H (phase 2): Супердом (spec 128-136)
Hero section: large showcase ~40 % of the width on its platform with shadow (CreatureView), ◀ ▶ + «N / M» under it,
wheel/swipe/←→; info on the right: display name in rarity colour + rename IconButton, rarity plate + stars, element
chips, level + XP bar, StatBars (5 rows: stat icon, name, bar on a fixed scale comparable across creatures, number),
mega passive plate (name, effect, «Уязвимость: …» in warning colour), passive and mutation chips (clickable: tooltip
with the description), actions «В команду»/«Убрать из команды», «Мутировать» (cost), «Отпустить» (refund shown),
«Переименовать». MutateDialog: current mutations as chips with a lock toggle each (when 2), the preview sentence
from mutate_preview («Добавится новая мутация» / «Обе мутации сменятся» / «"X" останется, "Y" сменится»), cost,
confirm/cancel; the new chip pops in after mutating. RenameDialog: LineEdit (NICK_MAX, placeholder = original name),
«Сохранить», «Вернуть имя», «Отмена», Enter/Esc. List: team slots on top (portrait, name, level, order controls),
then SortFilterBar (SegmentButtons «Редкость» «Уровень» «Новые» + element filter «Все» + 10 element toggles; compact:
a popup) persisted via Settings, then the pooled CreatureCard grid (portrait, rarity frame, name, level, element
icons, team mark with the slot number, selection highlight). Browse follows the visible order; the selection survives
sorting; a filter that hides it selects the first visible. select_uid(uid). Compact: two columns still readable
(showcase left), chips only for passives. shot_home updated (night/day, 1280/1600/compact, mutate dialog with a lock,
rename dialog, sort by level, fire filter, portraits baked) -> .tools/shots/home_*.png.
### L (phase 2): Лаборатория (spec 138-142 + 177)
Two parent SlotButtons centred in their halves, showcases facing each other (CreatureView facing), name/rarity/tier
under each; a click opens CreaturePicker (overlay grid of CreatureCards with the same sort/filter, the other parent
disabled with «Второй родитель», cancel). Between them the preview panel: possible child element pairs as chips with
% (pair_chances), tier «Ступень III» (+ bump chance), RarityChanceBar (one bar of 5 rarity-coloured segments + %
legend), recipe hint, pity counter («Гарантия Легендарной через N»). Mutagen = MutagenToggle (ToggleCardButton:
icon, «Мутаген», short effect lines, «+15»). Big «Скрестить» with custard icon + cost; disabled with «Не хватает N»
when short (keep). RevealOverlay (line 177, 2.5-4 s, click/Space skips to the end): parents slide together, a heart/DNA
between them, a capsule wobbles 3 times (stronger for rarer), glows in the rarity colour (rays + full-screen flash for
Легендарная/Высшая; softer with Settings.reduce_shake), opens -> the child (CreatureView play_happy) + a card: name,
rarity plate + stars, element chips, mutation chips; a Высшая лега shows its art with the holo shader and
Settings.vibrate(40). Then «В команду» (disabled «Команда заполнена» when full), «Посмотреть»
(view_creature_requested), «Ещё раз» (same parents + mutagen; disabled with the shortfall). Stay in the lab.
shot_l_screens (lab only: night/day/compact, picker open, mutagen on/off, short of custard) + shot_reveal (wobble,
glow for rarity 2 and 5, final card for a normal child and a legend) -> .tools/shots/lab_*.png, reveal_*.png.
### G (phase 2): Высшие легенды (spec 153-155)
Header + «Модель | Арт» segments (keep). Trials ladder removed (A shows it on the arena). Grid of legend cards (2-3
columns, compact 2): not owned -> darkened silhouette (art or portrait) with a lock, recipe and progress chip («Есть:
II ступень» / «Нет нужных стихий»); owned -> full colour with a holo highlight, crown, name in rarity colour. Click ->
LegendDetail overlay: big art (holo if owned), name, elements, bio, mega passive plate (effect + vulnerability), ult
line, recipe progress (tiers 0..IV track with the best owned tier, has_lo/has_hi chips), «Подставить рецепт в
Лабораторию» (recipe_requested; disabled with a hint when recipe_parents is empty), «Тренировочный бой» («без наград»,
practice_requested), close. shot_legends (grid night/day/compact, model/art, owned + not owned, detail of both) ->
.tools/shots/legends_*.png.

## 4. Acceptance (orchestrator)
check.ps1 -Frames 300 -WinFrames 120 -Smoke -Tests -Lint -Shots all PASS with 0 errors/warnings; smoke_8_ui scans 0
issues on every screen and overlay; review of every new PNG; old save loads; every existing flow still works; 50 pets
< 16.6 ms/frame. Report: what you did, files, how verified (commands + PNG paths), risks, change requests for other
owners. End with RESULT: PASS or RESULT: FAIL.
