# AFK-3 contract — «Долина и стиль AFK» — orchestrator-owned
User spec: `.tools/spec_afk_ru.md` (sections 5, 6 «AFK-3»). AFK-1/AFK-2 are done. Read `.tools/afk1_contract.md`
«Rules (all agents)» and «Sandbox» again — they all still apply: Godot 4.3, explicit types, GL Compatibility, 60 FPS on
a mid phone, Russian UI without emoji or technical words, no stubs/TODO, gdlint 0 without new `gdlint: disable`, never
gdformat, files < 1000 lines (split before you reach it), touch ONLY your files, theme variations (no ad-hoc colours
where a variation exists), text >= 16, touch >= 48 (>= 56 compact), day/evening/night, normal + compact + phone,
CurrencyRow.format_amount for numbers, logs in `.tools/logs/`, checks only through `.tools/check.ps1`, probes
`.tools/smoke/probe_<you>_*`, never assume roster contents in smokes/shots (build what you need), list dead files and
new icon ids in the report. Changes for this stage: FOUR agents (N, S, E, P) share the folder; N owns ui/ui_icons.gd,
tests/test_icons.gd and ui/theme_gen.gd (keep theme_gen.gd under 1000 lines: put the kit styles in new
ui/theme_kit*.gd files); the others still add icons only as new `assets/icons/<id>.svg` and list them.

Goal of the stage: the game must LOOK like a premium mobile gacha (AFK Arena): painted gold-and-gems UI everywhere,
one system, living and clickable. Cute over epic. Compare your screens with the references side by side and iterate
until a stranger would believe they come from the same game as R01.

References (`.tools/refs/afk/`, look at them with the read tool; their text is garbage and their creatures are not
ours — take mood, layout and materials, never copy): R01_dolina (Valley hub, nav row at the bottom), plate_valley_*
(the clean pictures we use), R06_pitomcy (pets grid), R07_kartochka (pet detail), R09_pohod (chapter map), R10_boy
(battle), R12_sunduk (idle chest popup), R15_doska (quest board), R16_nabor (the UI kit we cut), R17_znachok (icon).
R11 (victory) does not exist: make it from the R16 pieces in the same style (big ribbon «Победа!», three stars, reward
slots in gold frames, «Дальше» big gold button).

## 0. Done by the orchestrator in phase 1 (FINAL API; do not edit these files, ask instead)
- Art (`.tools/afk3_assets.py`, from the user's originals): `assets/afk/valley/{day,night,winter}.jpg` (2400x1350,
  16:9, no text/characters/UI), `assets/afk/valley/chest.png` (the cupcake chest, transparent), `assets/afk/ui/*.png`
  = the R16 kit cut into transparent pieces (mipmapped; the canvas filter is now linear with mipmaps, so a piece can
  be drawn much smaller than its file), `assets/app_icon/*` = the new app icon (R17).
- `UiKit` (ui/ui_kit.gd): `tex(piece)`, `rarity_frame(rar 1..5)`, `currency_icon(id)` (custard, exp, scroll,
  star_scroll, crystal), `margins(piece)`, `box(piece, scale = 0.5, content = -1) -> StyleBoxTexture` (nine-patch;
  scale shrinks the painted corners: StyleBoxTexture draws margins at texture size), `nine(piece, scale) ->
  NinePatchRect`, `icon_rect(piece, px) -> TextureRect`. Pieces (UiKit.PIECES): frame_common / frame_rare /
  frame_epic / frame_legendary / frame_supreme (card frames, ~0.72 aspect, inside transparent), ribbon (scroll banner),
  ribbon_wide (big winged banner), panel_parchment, plate_winged (title plate), bar_empty + bar_fill (gold bar),
  btn_gold_big (winged primary), btn_bronze (secondary), btn_gold (small), medal_shield / medal_helmet / medal_bag /
  medal_star (round gold medallions with a painted icon), medal_empty (the same medallion, bare purple face, for our
  own icon on top), nav_valley (round painted Супердом for «Долина»), icon_custard / icon_exp / icon_scroll /
  icon_star_scroll / icon_crystal, star_full, star_empty, dot_red (notification dot), corner_bl / corner_br (gold
  corner ornaments), gem_red / gem_purple / gem_blue / gem_white / gem_gold. N may tune `UiKit.MARGINS` numbers
  (only N; the function names stay).
- Tab ids are now: "valley" (Долина, NEW main screen), "home" (Питомцы = screens/home.gd), "campaign" (Поход =
  screens/arena.gd; was "arena"), "summon" (Призыв = screens/lab.gd; was "lab"), "goals" (Задания), "supremes"
  (Храм Высших лег = screens/legends.gd; no nav button any more: the Valley's temple opens it). File names did not
  change. CoachTarget tab ids follow: "tab_valley", "tab_home", "tab_campaign", "tab_summon", "tab_goals".
- Shell (scripts/main.gd): starts in "valley" (`Main.MAIN_TAB`); «Назад» walks the tab history back to the Valley and
  there asks «Выйти?»; opening the Valley clears the history. `NavBar.TABS` order: valley, home, campaign, summon,
  goals. `main.open_chest()` opens the shell's ChestDialog. `main.backdrop_slot` = a full-window layer between the sky
  and the shell: `ScreenBase.get_backdrop() -> Control` (virtual, default null) — a screen that returns a control gets
  it put there once at start (mouse ignored, full rect) and shown only while that screen is open (fades in with the
  screen change). The bars and the content area are drawn OVER it, so a backdrop is seen through the content area and
  through any transparent part of the bars.
- `ValleyRules` (scripts/afk/valley_rules.gd): PLATES, BUILDINGS (id = tab: summon «Портал призыва», supremes «Храм
  Высших лег», campaign «Поход», home «Супердом», goals «Доска заданий»; "arena" «Арена» has tab "" = no entry until
  the Турнир in AFK-4), each with "rect" (hotspot) and "ribbon" (label centre) in plate UV, CHEST_AT / CHEST_WIDTH,
  `variant(night, month)` (night > winter months 12/1/2 > day), `plate_path`, `entries()`, `coach_id(id)` =
  "valley_<id>", `cover_rect(view, pan) -> Rect2` (the plate covering a view; pan -1..1 per axis slides inside the
  overflow). S may tune the geometry numbers and add fields; ids, tabs, titles, functions stay.
- GameData: `valley_badges() -> {"home", "summon", "campaign", "chest", "goals"} -> bool` (home = a team pet can take a
  level or a star now; summon = scrolls for a summon; campaign = team power >= the next stage's enemy power; chest =
  an hour of loot or a full chest; goals = a reward to claim). The nav's «Поход» lights for campaign OR chest.
  `campaign_enemy_power()` (cached per stage). Call valley_badges on GameData signals or on a 1 s timer while shown,
  never per frame. Signals to listen to: chest_changed, goals_changed, roster_changed, team_changed,
  campaign_changed, creature_leveled_up, creature_ascended, currency_changed, night_mode_changed.
- Tutorial: the temple step routes «Долина» -> CoachTarget "valley_supremes" (TutorialSteps.VALLEY_ONLY).
- screens/valley.gd is a WORKING BASE (plate as backdrop, buttons over the buildings, plain ribbons, red dots, chest
  with a bar) for S to turn into R01. Its API used by the shell/tests stays: `class_name ValleyScreen`, signal
  `chest_requested`, `get_entry(id) -> Control` (the building's pressable control, tagged "valley_<id>"),
  `get_chest_button()` (tagged "valley_chest"), `plate_rect()`, `get_backdrop()`, `uses_viewport_height() == true`.
- Tests of phase 1 (orchestrator's): tests/test_afk3_valley.gd, tests/test_afk3_kit.gd.

## 1. Owners (exclusive)
| owner | files |
|---|---|
| N shell & theme | ui/theme_gen.gd (+ new ui/theme_kit*.gd if it grows; it is 980 lines now), ui/theme_gen_run.gd, ui/ui_tokens.gd, ui/top_bar.gd + .tscn, ui/nav_bar.gd + .tscn, ui/currency_row.gd, ui/icon_chip.gd, ui/ui_icons.gd + assets/icons (only ADD), ui/rarity_stars.gd, ui/settings_panel.gd + .tscn, ui/quit_dialog.gd + .tscn, ui/daily_gift_dialog.gd + .tscn, ui/achievement_toast.gd + .tscn, ui/splash/*, `UiKit.MARGINS` numbers, export_presets icon lines are the orchestrator's (already set); tests: test_theme.gd, test_icons.gd, test_stage7_shell.gd, test_ui_window.gd (only if your change needs it), new tests/test_afk3_shell.gd; shots: shot_theme, shot_ui, shot_icons, shot_mobile, new shot_afk3_shell |
| S Valley + temple + portal | screens/valley.gd + .tscn (rewrite freely, keep the API above), new ui/valley/*, scripts/afk/valley_rules.gd (geometry numbers / new fields only), screens/legends.gd + .tscn, ui/legend_card.gd + .tscn, ui/legend_detail.gd + .tscn, screens/lab.gd + .tscn and ui/summon/* (only restyle to the kit), ui/reveal_overlay.gd (only restyle), new tests/test_afk3_valley_ui.gd; smokes/shots: new smoke_26_valley, new shot_afk3_valley, shot_legends, shot_afk2_summon (update) |
| E Питомцы + карточка + задания | screens/home.gd + .tscn, ui/creature_card.gd + .tscn, ui/team_slot.gd + .tscn, ui/sort_filter_bar.gd, ui/hero_panel.gd + .tscn (875 lines: new UI goes to new files), ui/stat_bars.gd, ui/home/*, ui/ascend/*, ui/rename_dialog.gd, ui/mutate_dialog.gd, screens/goals.gd + .tscn, ui/goals/{quests_panel, quest_card, streak_strip, achievements_panel, achievement_card, goal_badge, goals_ui, focus_panel}.gd; tests: test_afk1_economy, test_stage5_cards, test_afk2_ascend_ui, test_stage6v_goals_ui (not its Pedia parts), new tests/test_afk3_pets.gd; smokes/shots: smoke_24_economy, smoke_25_ascend, smoke_14_yard, smoke_17_goals_tab (not its Pedia parts), shot_home, shot_afk1_economy, shot_afk2_ascend, new shot_afk3_pets, new shot_afk3_quests |
| P Поход + бой + победа + сундук + Пузипедия | screens/arena.gd + .tscn, ui/campaign/*, ui/chest/*, ui/battle_result.gd + .tscn, the LOOK of ui/battle/* (hp_plate, battle_hud_btn, battle_hud_layout, skill_button, turn_indicator, platform_2d, arena_backdrop_2d; not the battle rules or the presenter's logic), ui/goals/book_*, ui/goals/species_*; tests: test_afk1_campaign, test_afk2_pedia, new tests/test_afk3_campaign_ui.gd; smokes/shots: smoke_22_campaign, smoke_17_goals_tab (Pedia parts), shot_afk1_campaign, shot_afk2_pedia, shot_battle_ui, new shot_afk3_campaign |
Everything else (main.gd, game_data.gd, scripts/afk/*, coach, tutorial, the integration smokes 1-12/15/19, the
orchestrator's tests, export_presets.cfg, project.godot) is the orchestrator's: report what you need there.

## 2. Tasks
### N — the shell and the one look (R16, R01 top and bottom)
1. Theme from the kit for both themes (day and night; evening follows day): Button = btn_gold box (dark brown text
   with a light outline or the theme's readable pair), PrimaryButton = btn_gold_big (the big winged one, for the main
   action of a screen), GhostButton/secondary = btn_bronze, Danger stays red but in the same shape family; pressed =
   slightly darker + 2 px down, hover = brighter, disabled = desaturated (still readable). CardPanel/InnerPanel/
   OverlayPanel/ShowcasePanel = panel_parchment in the day (dark text), a dark purple panel with the gold trim at night
   (light text) — every label variation must stay readable on its panel in both. ProgressBar/XpBar/StatBar = bar_empty
   + bar_fill (keep HP bar colours meaningful). Scale the boxes for compact and phone (UiKit.box scale). Keep every
   variation name; tests and other agents rely on them.
2. Top bar (R01 top): left = the team leader's portrait in a round gold frame (medal_empty + portrait; tap = «Питомцы»)
   with «Сила команды» + GameData.team_power() on a dark plate; right = currency pills (kit icons; custard, exp,
   scroll, crystal; tap = a tooltip with what it is for) and the settings medallion; the day/night control stays
   reachable. Over a backdrop (the Valley) the bar is a soft dark gradient, not an opaque slab. Numbers count up with
   the existing custard flight.
3. Nav (R01 bottom): 5 round gold medallions on a dark purple strip with a gold trim: Долина (medal_empty +
   nav_valley), Питомцы (medal_empty + the team leader's portrait; medal_helmet until it is baked), Поход
   (medal_shield), Призыв (medal_empty + icon_crystal), Задания (medal_empty + icon_scroll); the name under each on a
   small plate; the active one bigger with a warm glow; red dots (dot_red) from GameData.valley_badges() (home, campaign
   or chest, summon, goals; keep the goals count badge if it still reads). Keep the NavBar API (tab_selected,
   set_active_tab, set_compact, get_button(tab), press_neighbor, goals_badge, TABS ids/order, CoachTarget tags).
   Compact/phone: medallions >= 56 px touch, labels >= 16.
4. Currency icons everywhere: UiIcons ids custard / exp / scroll / star_scroll / crystal return the kit icons
   (CurrencyRow, IconChip, rewards all follow); RarityStars uses star_full / star_empty.
5. Shell modals (settings, «Выйти?», daily gift, achievement toast, splash) in the kit: plate_winged or ribbon titles,
   parchment/dark panels, gold buttons.
6. Tests tests/test_afk3_shell.gd: every variation resolves to a kit box in both themes, the nav has 5 medallions in
   order with ids/coach tags, red dots follow valley_badges, the top bar shows team power and the leader, currency
   icons come from the kit. Shots shot_afk3_shell: the Valley with the bars (day, night), another screen with the
   bars, settings, «Выйти?», daily gift, a toast; phone 1600x720 + normal 1280x820 + compact 853 + 2560x1440.

### S — the Valley (R01), the temple, the portal in the kit
1. The Valley: the plate covers the window (backdrop); on 16:9 and 16:10 all entries are visible at once; on wider
   phones (20:9, 2400x1080 -> 1600x720 logical) the picture can be dragged (vertical and horizontal pan inside the
   overflow, soft inertia and bounds; a drag never presses a building) and opens framed on the Супердом with all
   ribbons reachable. Every building: a kit ribbon with its title (ValleyRules title) near it, a press = soft glow +
   bounce + sound, then the screen; red dots on the ribbons from valley_badges (pulse gently). The Arena: no ribbon
   yet, a press only wobbles it. The chest (assets/afk/valley/chest.png) at CHEST_AT: idle bob, sparkles when there
   is loot, the kit bar + «3 ч 20 мин» under it, a red dot from valley_badges["chest"], press = `chest_requested`.
2. Pets walk on the paths: up to 10 pets (team first, then the strongest of the roster; fewer if the roster is small)
   walk along polylines you trace on the cobblestone paths of the plate (put them in ValleyRules as plate UV), pause,
   turn, sit, hop; scale by depth (smaller up the hill), sorted by y; a tap on a pet = a hop and a heart. Use the
   cheapest look that stays cute (baked Portraits / the 2D rig the yard uses); measure: the Valley holds 60 FPS with 10
   pets on a phone-like setting (report the frame ms like shot_stage6v_goals does).
3. Day / evening / night / winter: the night plate at night (warm windows; add a few twinkling lights), the winter
   plate in winter months (falling snow, few particles), an evening tint in the evening. Switching is live.
4. Temple «Храм Высших лег» (screens/legends.gd): kit look (plate_winged title, frame_supreme cards, gold buttons),
   back returns to the Valley. Summon screen: banners and buttons in the kit look (keep everything that works).
5. Tests tests/test_afk3_valley_ui.gd: entries open their screens, the Arena has no entry, drag vs tap, pan bounds,
   the chest opens the chest, dots follow valley_badges, walkers count (min(10, roster)), plate per variant. Smoke
   smoke_26_valley (real touches: tap each building, drag, back). Shots shot_afk3_valley: day, night, winter, evening;
   phone 1600x720 (default + panned), normal 1280x820, compact 853, 2560x1440; the temple; the summon screen.

### E — Питомцы (R06), the pet card (R07), the quest board (R15)
1. Питомцы: the roster grid as R06 — portrait cards in the rarity frame (UiKit.rarity_frame), stars at the bottom
   (kit stars), a level badge, the element icon(s), the favourite heart; the team on top in gold slots; sort/filter
   in the kit look; the yard stays (Супердом) but in the kit frame.
2. The pet card (hero panel, R07): the pet on a glowing round pedestal, a gold name ribbon, stars row, rarity badge,
   «Ур. 37 / 80», stat rows with icons in a parchment panel, «Улучшить ×1 / ×N» as gold buttons with the cost
   (kit icons), the «Вознести» entry; the ascension overlay and picker in the kit look.
3. Задания (R15): the daily quests as paper notes pinned on a painted wooden board (draw the board from kit pieces +
   theme colours; no new art), progress bars (kit bar), reward icons, «Забрать» gold buttons; the login streak strip of
   7 days with growing gifts; achievements in the same style; the Pedia tab stays P's.
4. Tests tests/test_afk3_pets.gd (rarity frame per card, stars, team slots, the card's buttons/costs, quests board
   claim). Shots shot_afk3_pets + shot_afk3_quests: phone + normal + compact, day and night, rich roster and new game.

### P — Поход (R09), battle (R10), victory (R11), chest (R12), Пузипедия
1. The chapter map (R09): the chapter painting as the screen backdrop (ScreenBase.get_backdrop, the chapter's
   assets/afk/chapters picture; chapters 9-12 have none yet: use the closest existing one, say so), the winding path
   of round stage nodes (cleared = gold stars, current = glowing with a small flag and the team leader, boss nodes
   bigger with a dark silhouette), the chapter title on a kit ribbon, the stage card in the kit look, «В бой» = the big
   gold button, the chest button with its fill.
2. Battle (R10): round gold-framed portraits of our team at the bottom with green HP and yellow energy bars, the
   stage label at the top, speed/auto buttons as gold medallion buttons; keep every battle behaviour.
3. Victory (R11, no reference — build from R16): big ribbon «Победа!» with three stars, reward slots in gold frames
   with counting numbers (kit currency icons), «Дальше» big gold, «На карту»; defeat in the same family, calmer.
4. Chest popup (R12): the big chest picture (assets/afk/valley/chest.png), the fill bar «Копится 7 ч 42 мин из 12 ч»,
   rates per hour with kit icons, «Забрать» big gold, «Быстрый поход 1/1».
5. Пузипедия: kit frames for the cells (rarity frames / frame_supreme for the Supremes), the detail in the kit look.
6. Tests tests/test_afk3_campaign_ui.gd (backdrop per chapter, node states, victory rewards, chest texts). Shots
   shot_afk3_campaign: map (early chapter, a boss node current), battle mid-fight, victory, defeat, chest popup, Pedia;
   phone + normal + compact, day and night.

## 3. Done = all green
Your tests, smokes and shots green (`& .tools/check.ps1 -Smoke -Scenes <yours> -Shots -ShotFilter <yours>` and
`-Tests`), lint of your files clean, PNGs reviewed side by side with the references (premium, nothing cut on 1600x720
/ 1280x820 / 853 compact / 2560x1440, everything pressable by a finger). The theme (N) changes while you work: take
your final shots at the end and re-check them. Report in Russian: Что сделано / Файлы / Как проверить / Решения и
риски / dead files to delete / new icon ids / what you need from the orchestrator.
