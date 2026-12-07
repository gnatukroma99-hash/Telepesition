# Stage 6Г contract — «Мелкие радости» — orchestrator-owned
User spec: `.tools/spec_ru.txt` lines 204-210 (read them). Goal: small joys around the core loop: an animated splash,
a first-launch tutorial with a bouncing finger, speech bubbles in battle, a heart for favourite pets (+ the own name over
the breed), a «Сохранить карточку» postcard PNG, seasonal events (October Halloween, December snow + ice). Style:
«коллекционные карточки в ночном небе», cute, premium, calm. The phone (landscape) is the main platform.

Rules (all agents): Godot 4.3 API only, explicit types (`var x: float = d["k"]`, never `:=` from Dictionary/untyped
Array), GL Compatibility, 60 FPS on a mid phone (nothing heavy in _process, no nodes created per frame, pool/reuse,
particle counts via GraphicsQuality.particle_count(), half particles with Platform.is_phone()). Russian UI text, NO
emoji, no technical words in UI, no stubs/TODO, gdlint 0 with NO new `gdlint: disable` (max 100 chars per line, tab =
4, max 20 public methods and 6 returns per function), NEVER gdformat, files < 1000 lines (game_data.gd is a legacy
exception and is orchestrator-only in this stage; do not grow scripts/tubby_rig.gd 918 / scripts/tubby_3d.gd 939 or
ui/theme_gen.gd 980 — use their API, report if you really need a change), do not commit, touch ONLY your files
(anything else: say it in your report), headless runs print 0 ERROR/WARNING, never break saves (old saves load; new keys
get defaults; an old build must still load a new save; smoke_2_restart / smoke_3_legacy stay green), keep every existing
mechanic and every stage 4/5/6А/6Б/6В behaviour (battle flow, sounds, gamepad focus, Android back one level, app pause,
touch scrolling, the yard, the offline gift, the daily gift, achievements toast, the «Цели» tab). Theme variations only
(no add_theme_*_override for styles/sizes/fonts); one-off art (the splash title, a speech bubble, the postcard) may draw
itself in `_draw()` (draw_string / draw_string_outline / draw_style_box) or use LabelSettings. Text >= 16, touch targets
>= 48 (>= 56 compact); on the phone the primary actions stay visible without scrolling. Day + evening + night, normal +
compact (`-- --ui-compact --ui-scale=1.5`), phone simulation `--phone`.

Sandbox (you run as agent `worker`): project-relative paths only; files only with the file tools; logs go to
`.tools/logs/`; checks only as `& .tools/check.ps1 <flags> *> .tools/logs/<you>_<name>.log`, then read the log with
the read/grep tools (quick lint: `& .tools/check.ps1 -Lint -LintPaths a.gd,ui/b *> .tools/logs/<you>_lint.log`, ~2 s;
`-Scenes a,b`, `-ShotFilter a,b`; read the harness header). `-Tests` takes ~6 min: run it at the end, not after every
edit. Godot only through the harness (experiments: a probe smoke scene `.tools/smoke/probe_<you>_<name>.tscn`, delete it
when done). The three agents work in the same folder at the same time: never edit another agent's files, re-read a shared
file right before you edit it, and do not "fix" the others' unfinished work — report it. Smoke and shot scenes share one
save during a full check: never assume roster contents, build what you need. Look at your PNGs (read tool) and iterate
until it looks premium. New icons: add `assets/icons/<id>.svg` (64x64 viewBox, fill + #231338 outline like the others),
load them with `UiIcons.get_icon("<id>")`, do NOT edit ui/ui_icons.gd or tests/test_icons.gd — list the new ids in your
report (the orchestrator registers them and generates the .import). If you need something from the internet, end the
report with `NEED FROM INTERNET: <what and why>`.

## 0. What exists (read before changing)
- main.gd: `_ready` builds the shell (sky_rect with shaders/bg_sky.gdshader, TopBar, ContentScroll with the screens,
  NavBar), "ShellModals" CanvasLayer 30 (settings, quit, offline dialog, daily gift), "AchievementLayer" 40 (toast,
  `achievement_toast.set_paused`), FX overlay; then `_record_return()` (offline gift + daily gift; they wait while
  `gamepad_nav.modal() != null` or a battle plays, retry timer 0.25 s). First launch = `GameData.life_state.last_seen <= 0`.
  Back: `back_pressed()` -> `_handle_back()`. Tabs: `TAB_ORDER`, `current_tab`, `request_tab`, `_show_tab`.
- GamepadNav (scripts/gamepad_nav.gd): `modal()` = the top visible layer among Windows and PanelContainers with
  `theme_type_variation == &"OverlayPanel"` under the shell (BattleResult is tracked separately); scope/focus follow it.
- Battles: BattleArena (scripts/battle_arena.gd) turn loop: `BattleRules.resolve_turn` -> events (tagged "actor"/"target"
  "pl"/"en", "phase") -> `_presenter.play_events(events, turn_skills)` (ui/battle/battle_presenter.gd shows damage
  numbers over 2D rigs or projected 3D anchors) -> KOs/swaps -> `_finish_battle`. `is_practice`, `is_active()`.
- Home: screens/home.gd + ui/hero_panel.gd (name label, rename pencil, ActionsRow: TeamBtn, MutateBtn, RenameBtn,
  ArtToggleBtn, ReleaseBtn) + ui/creature_card.gd (roster grid, lab picker) + RenameDialog (nicknames exist since stage 3:
  `GameData.rename`, `display_name(p)` = nick or own name; p["name"] is the breed name).
- Lab: screens/lab.gd (`_breed_btn` «Скрестить», preview, mutagen toggle). Legends: screens/legends.gd (LegendsGrid of
  LegendCards, LegendDetail). Yard: ui/home/yard_card.gd + shaders/yard_sky.gdshader. Settings: ui/settings_panel.gd.

## 1. Shared rules, already written by the orchestrator (FINAL, tested in tests/test_stage6g_rules.gd; do not edit)
- `Season` (scripts/season.gd): `current()` -> "" | "halloween" (October) | "winter" (December) from the device date;
  `month_override` (tests/shots; the test runner and smoke_base pin `NEUTRAL_MONTH` = June before each test/scene — set
  10 or 12 yourself to check a season, never rely on the real date), `title(s)` («Хэллоуин» / «Зимние чудеса»),
  `hint(s)`, `featured_mutation(s)`, `snow_amount(s)` (1.0 in December). GameData already applies it: breeding colour
  weights (+20 for «Хэллоуин», ~25 % instead of 10 %; the Lab preview uses the same weights), random mutation picks
  in breeding and «Мутировать» (the season's mutation weighs 4: Тыквенный дух in October, Ледяные шипы in December).
  Wild enemies never change. main.gd `_apply_sky()` already sets the sky material parameter "snow".
- `BattleQuips` (scripts/battle_quips.gd, RefCounted, one per battle): `begin(seed)`, `next_turn(events) -> {}` or
  {"trigger", "side": "pl"|"en", "index": event index, "text"} — at most one line per turn, never more often than once
  every `COOLDOWN_TURNS` (3) turns, never on an ultimate turn, own RNG (battle results never change). `SHOW_SEC` = 0.8,
  `LINES` («Ой!», «Ещё разочек!», «Бррр…», «Не попал!», «Горячо!», «Я ещё тут!»…).
- `TutorialSteps` (scripts/tutorial_steps.gd): 4 `STEPS` {id, tab, target, title, text, button}: "team" (home, target
  "team", «Дальше»), "battle" (arena, "fight"), "breed" (lab, "breed"), "goal" (supremes, "legends", «Понятно»);
  `DONE` = 4, `header(i)` «Шаг 1 из 4», `route_target(i, current_tab)` (the tab button "tab_<tab>" while another tab is
  open, else the step target), `SKIP_TEXT` «Пропустить обучение».
- `CoachTarget` (scripts/coach_target.gd): `tag(control, id)`, `find(tree, id)` (visible tagged control or null),
  `tab_id(tab)`. Already tagged: Home TeamCard "team", Arena prep «В бой» "fight", Lab «Скрестить» "breed", the legends
  grid "legends", NavBar buttons "tab_home" / "tab_lab" / "tab_arena" / "tab_supremes" / "tab_goals". Keep these tags.
- `CardExport` (scripts/card_export.gd): `SIZE` 720x1008, `save(image, uid) -> {ok, path, gallery}` (user://cards/
  card_<uid>_<date>.png; on Android also a copy in the phone gallery folder Pictures/Telepuztopia), `can_open_folder()`
  + `open_folder()` (desktop only). Never write files any other way.
- GameData (orchestrator wiring, do not edit game_data.gd): favourites `is_favorite(uid)`, `set_favorite(uid, on) ->
  bool` (saves, emits roster_changed), creature key "fav"; `can_release` is false for favourites (and `release` refuses);
  `sorted_roster(key, filter)` puts favourites first in every sort. Tutorial: `tutorial_step` (0..DONE; a new game = 0,
  an old save without the key = DONE), `signal tutorial_changed`, `tutorial_active()`, `set_tutorial_step(i)`,
  `skip_tutorial()`, `restart_tutorial()` (always emits); save key "tutorial" {"step"}.

## 2. Owners
| owner | files (exclusive) |
|---|---|
| S splash + tutorial | scripts/main.gd (splash + coach wiring, toast pause; keep everything else incl. the `_apply_sky` snow line), scripts/gamepad_nav.gd (only to treat the splash as a modal layer if needed), new ui/splash/*.gd + .tscn, new ui/coach/*.gd + .tscn, new shaders/coach_*.gdshader + shaders/splash_*.gdshader, new assets/icons/finger.svg (+ other new icons you need), ui/settings_panel.gd + .tscn (the tutorial row), new tests/test_stage6g_intro.gd, new .tools/smoke/smoke_19_intro.*, new .tools/smoke/shot_stage6g_intro.* |
| B quips + seasons | scripts/battle_arena.gd (the BattleQuips hook only), ui/battle/battle_presenter.gd (showing bubbles), new ui/battle/quip_bubble.gd (+ .tscn), shaders/bg_sky.gdshader (snow), shaders/yard_sky.gdshader + ui/home/yard_card.gd (snow in the yard), screens/lab.gd + screens/lab.tscn (the season banner; keep the "breed" tag), new ui/season_banner.gd (+ .tscn) if you want it separate, new tests/test_stage6g_battle_season.gd, new .tools/smoke/smoke_20_quips_season.*, new .tools/smoke/shot_stage6g_quips.*, new .tools/smoke/shot_stage6g_season.* |
| K favourites + names + postcard | ui/hero_panel.gd + .tscn, ui/creature_card.gd + .tscn, ui/team_slot.gd + .tscn (only if a badge is needed there), screens/home.gd + screens/home.tscn (wiring; keep the "team" tag), new ui/postcard/*.gd + .tscn, new assets/icons/heart_outline.svg / card icons if needed, new tests/test_stage6g_cards.gd, new .tools/smoke/smoke_21_cards.*, new .tools/smoke/shot_stage6g_cards.* |

## 3. Tasks
### S — splash and tutorial
1. Splash (`ui/splash/`, class SplashScreen): every cold start of the real game (only when Main is the running scene:
   `get_tree().current_scene == self` in main.gd; tests/smoke add Main as a child and never see it unless they call
   `main.show_splash()` or set `main.intro_autostart = 1` before adding Main; -1 = auto, 0 = never). Not on resume.
   Full-screen layer above everything (CanvasLayer 50): the night starry sky (bg_sky material forced to the night look,
   "snow" from Season so December snows), the title «Телепузтопия» letter by letter (each letter drops in with a soft
   bounce and squash, ~70 ms apart, all landed within ~1.3 s, warm Teletubby colours per letter with the #231338
   outline, sized to the safe width on the phone), a pet peeking from the bottom edge (2D TubbyRig of the team leader,
   Tinky-Winky on a new game; rises from below, looks around, waves — existing rig API only), the hint «Нажми любую
   клавишу» (PC / gamepad) or «Коснись экрана» (touch screens) pulsing after the title lands; in a seasonal month a
   small line with `Season.title()`. Any key / mouse button / touch / gamepad button / Android back / Esc after a 0.25 s
   guard dismisses: the title and the pet leave, the layer fades in ~0.35 s and frees itself. While visible:
   `gamepad_nav.modal()` returns it (the offline dialog and the daily gift wait, tab shortcuts do nothing, back
   dismisses it), the achievement toast is paused, the coach waits. Music/sounds as before. Cheap: tweens, no per-frame
   allocations; nothing left running after it is gone.
2. Coach (`ui/coach/`, class CoachOverlay) on CanvasLayer 25 (above the screens, below ShellModals 30): a dim layer with a
   rounded hole around the target (shader; ~0.45 dim easing to ~0.25 after 2 s so the game stays readable), a soft
   pulsing ring, a bouncing finger (assets/icons/finger.svg, ~64 px, bob ~10 px at ~1.5 Hz, pointing from the side with
   room), and the bubble (CardPanel or TooltipPanel variation): `TutorialSteps.header`, title, text, the step button
   («Дальше» / «Понятно», PrimaryButton) when the step has one, and «Пропустить обучение» (GhostButton). The bubble sits
   above/below the target inside the safe area and never covers it; compact: narrower, text >= 16, buttons >= 56. The
   dim, ring and finger ignore the mouse: the game stays fully usable; only the bubble buttons take input.
   Target = `CoachTarget.find(get_tree(), TutorialSteps.route_target(step, main.current_tab))`; for "legends" point at
   the grid's first card. Re-resolve at ~5 Hz and on tab changes / resizes; follow the rect each frame while shown
   (cheap); when the target changes and sits in a ScrollContainer partly hidden, scroll it into view once.
   Hidden (short fade) while: the splash is up, `gamepad_nav.modal() != null` (dialogs, settings, reveal, quit…), a
   battle plays or its result is open, a tab transition runs, the app is paused, or the target is not found.
3. Steps (save each change with `GameData.set_tutorial_step`): 0 "team" -> «Дальше» or a team change; 1 "battle" -> a
   real (not practice) battle starts; 2 "breed" -> a breed happened (`GameData.bred` grows; the reveal plays first);
   3 "goal" -> «Понятно» or the legend detail opens -> DONE. «Пропустить обучение» -> `GameData.skip_tutorial()`.
   Starts when `GameData.tutorial_active()` after the splash is gone (a new game; old saves are DONE), after «Сбросить
   прогресс», and from Settings: a row «Обучение» with «Пройти снова» (`GameData.restart_tutorial()`, the panel closes,
   the coach starts at step 1). Gamepad: when the step's target is a focusable button and the gamepad is in use, focus
   it; the bubble buttons must be reachable with the gamepad too (your design; prove it in a test).
4. main.gd stays < 1000 lines: put the flow in your new files, main.gd gets small hooks (`show_splash()`,
   `start_coach()`, `intro_autostart`, `splash`, `coach`).
5. Tests (test_stage6g_intro): splash letters + hint + seasonal line, input guard, every input type dismisses, back
   dismisses, it is a modal (the offline dialog waits), toast paused/resumed, freed after; coach routing (tab button ->
   target), each step's completion, skip, restart from settings, hidden under a modal / during a battle / result /
   reveal, progress persists, never autostarts as a child, gamepad focus and bubble buttons. smoke_19_intro: Main with
   `intro_autostart = 1` on a new game: splash -> a key -> step 1 «Дальше» -> Arena tab -> «В бой» -> autoplay -> close
   the result -> Lab -> «Скрестить» -> skip the reveal -> Супер-леги -> «Понятно» -> done and saved; an old save (DONE)
   gets the splash and no coach; restart from settings. shot_stage6g_intro: splash mid-drop + final (night, a day-time
   clock, December snow), each coach step, normal + compact, day + night.
### B — speech bubbles and seasons
1. QuipBubble (`ui/battle/quip_bubble.gd`): a small comic bubble (soft light fill, #231338 outline, a tail toward the
   fighter, dark bold text >= 18 normal / >= 16 compact), pops in (~0.12 s), holds, fades (~0.18 s): total
   `BattleQuips.SHOW_SEC`; pooled (one per side), never blocks input, never awaited by the battle flow, readable over
   day and night arenas, never under the HP plates.
2. Hook: one BattleQuips per battle (`begin` with a seed of your choice, not the battle RNG), `next_turn(events)` once per
   resolved turn (the ult path too: it returns {} there); the presenter shows the bubble when it plays the event at
   "index" (or right after it), above that side's active fighter (2D rig anchor / 3D anchor projected like the damage
   numbers); skip it if that fighter is knocked out by then; works in practice battles, 2D and 3D, all speeds; cleared
   on battle end, tab switch mid-battle, app pause.
3. Snow: `uniform float snow` in shaders/bg_sky.gdshader (main sets it): 2-3 parallax layers of soft flakes drifting down
   with a little sway, calm, visible on day / evening / night skies, cheap (cell hashes, no long loops). The yard: the
   same snow in shaders/yard_sky.gdshader (yard_card.gd sets "snow" from `Season.snow_amount(Season.current())`),
   optionally a light snow line on the meadow. 0 = exactly the old look.
4. Lab season banner: when `Season.current() != ""`, a calm banner/chip by the breeding preview: an icon (a pumpkin or a
   snowflake; add a new svg if needed), `Season.title()` + `Season.hint()`; one line + tooltip in compact; it must not
   push «Скрестить» below the fold on the phone (smoke_8_ui checks it) and refreshes on show.
5. Tests (test_stage6g_battle_season): bubble timing + pooling, presenter shows the scripted crit line over the hit side,
   cooldown in a real BattleArena autoplay battle (bubbles <= ceil(turns / 3)), no bubble on ult turns, KO skip, practice,
   same seed -> same battle result with bubbles; snow parameter 1 in December / 0 in June on the sky and the yard; the
   lab banner shows in October and December with the right text and hides in June, compact fold. smoke_20: a real 2D
   and a 3D battle with bubbles, December home + yard, October lab. Shots: shot_stage6g_quips (2D + 3D, normal +
   compact), shot_stage6g_season (snow on home day + night, the yard, lab banner October + December, normal + compact).
### K — favourites, names, postcard
1. Hero panel: a heart toggle next to the rename pencil (filled pink «heart» when on, an outline when off; tooltip «В
   избранное» / «Убрать из избранного»; >= 48 / 56 px) -> `GameData.set_favorite`. The name: the pet's own name big
   and, when a nick is set, the breed name (p["name"]) below it, smaller and dimmer («своё имя поверх породы»). Release
   for a favourite: disabled, «Отпустить (в избранном)», tooltip «Сними сердечко, чтобы отпустить». A «Сохранить
   карточку» button in the actions (icon + text; icon-only with a tooltip in compact if needed).
2. Creature cards (roster grid, lab picker, team slots if they reuse it): a small heart badge on favourites (not a tap
   target; tapping the card selects it as before); the nick shows with the breed where there is room. The roster grid
   re-sorts after a heart change (favourites first comes from `sorted_roster`) without losing the selected pet.
3. Postcard (`ui/postcard/`): PostcardCard 720x1008 — night-sky inner background, a rarity frame (rarity colours of
   CardPanelR1-5, ornamental corners; Высшая лега: the holo foil like ArtCard), the big portrait (3D CreatureView
   render or the legend art for a Supreme in art mode), name (+ breed), rarity stars + name, elements (icons + names),
   tier I-IV, level, the five stats with bars and numbers (`GameData.calc_stats`), mutations and passives by name,
   footer «Телепузтопия» + the date. PostcardDialog (OverlayPanel modal on the home screen): «Сохранить карточку» ->
   «Рисуем карточку…» -> an offscreen SubViewport of `CardExport.SIZE`, wait until the model is drawn, take the image,
   `CardExport.save(image, uid)`, free the viewport -> the preview + «Карточка сохранена» («Карточка сохранена в
   Галерею» when `gallery` != ""), «Готово» (focused for the gamepad) and «Открыть папку» when
   `CardExport.can_open_folder()`; failure -> «Не получилось сохранить карточку». Back / Esc closes; a second press
   while rendering is ignored; nothing keeps rendering afterwards.
4. Tests (test_stage6g_cards): heart toggle -> data + badge + grid order, release disabled + texts, breed subtitle only
   with a nick, postcard image = SIZE and not blank (pixel variety), the saved PNG loads, dialog states, back closes,
   double press renders once, frames for rarities 1-5 + a Supreme. smoke_21_cards: real home: heart -> first in the
   grid -> release refused; rename -> nick + breed; save a card -> file in user://cards; restart keeps the heart.
   Shots: shot_stage6g_cards (hero panel heart on/off + nick/breed, the grid with badges, normal + compact, day + night)
   and copy 6 finished postcards (rarities 1-5 + a Supreme, one renamed) into .tools/shots/ as PNGs.

## 4. Done = all green
Your checks (0 errors / 0 warnings): `-Tests` (259 + new, balance unchanged 64 % / 61 %), `-Lint`, your shots, and the
smoke scenes your files touch (S: smoke_1_main, smoke_10_mobile, smoke_11_pause, smoke_12_back_touch, smoke_15_return,
smoke_18_stars_popups, smoke_19; B: smoke_1_main, smoke_4_loop_ui, smoke_6_battle3d, smoke_8_ui, smoke_14_yard,
smoke_20; K: smoke_1_main, smoke_2_restart, smoke_3_legacy, smoke_8_ui, smoke_14_yard, smoke_21). Report: what changed
(file:line), API, numbers, PNGs looked at, new icon ids, open issues, then `RESULT: PASS` or `RESULT: FAIL`. Do NOT
commit.
