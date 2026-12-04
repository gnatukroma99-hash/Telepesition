# Stage 6Б contract — «Живой Супердом» — orchestrator-owned
User spec: `.tools/spec_ru.txt` lines 194-198 (read them). Goal: the Superdome feels alive — a little yard where pets
stroll, sit, doze and wave; they love being petted; the sky follows the real clock; coming back is rewarded.
Style: «коллекционные карточки в ночном небе», cute, premium, calm. The phone is the main platform.

Rules (all agents): Godot 4.3 API only, explicit types (`var x: float = d["k"]`, never `:=` from Dictionary/untyped
Array), GL Compatibility, 60 FPS on a mid phone (nothing heavy in _process, no nodes created per frame, pool/reuse,
particle counts via GraphicsQuality.particle_count(), half particles with Platform.is_phone()). Russian UI text, NO
emoji, no technical words in UI, no stubs/TODO, gdlint 0 with NO new `gdlint: disable`, NEVER gdformat, files < 1000
lines (game_data.gd is a legacy exception: put new logic in new files), do not commit, touch ONLY your files (anything
else: say it in your report), headless runs print 0 ERROR/WARNING, never break saves (old saves load; add new keys
with defaults; smoke_2_restart / smoke_3_legacy / the fixtures stay green), keep every existing mechanic and every
stage 4/5/6А behaviour (battle animations, sounds, gamepad focus, Android back one level, app pause, touch scrolling).
Theme variations only (no add_theme_*_override for styles/sizes/fonts). Text >= 16, touch targets >= 48 (>= 56
compact); on the phone the primary actions stay visible without scrolling. Day + night (and now evening), normal +
compact (`-- --ui-compact --ui-scale=1.5`), phone simulation `--phone`.
Verify with `.tools/check.ps1` (isolated temp copy with its own user://; read its header; `-Scenes a,b`,
`-ShotFilter a,b`). NEVER pipe check.ps1 into `Select-Object -First N`: redirect to a file (`*> file`) and filter with
Select-String. SHADER ERROR shows only in windowed runs. Smoke and shot scenes share one save during a full check:
never assume roster contents, build what you need. Look at your PNGs and iterate until it looks premium.

## 0. What exists (read before changing)
- Home (screens/home.gd + home.tscn): Content VBox = HeroPanel (big model + details; a horizontal swipe on the model
  browses pets), TeamCard (3 slots), RosterSection (header, sort/filter, RosterGrid of baked portraits). Hero model =
  CreatureView (3D SubViewport or 2D rig).
- Day/night: `GameData.night_mode` (bool, stored in the SAVE) + signal `night_mode_changed`; main.gd `_toggle_night()`
  (top bar sun/moon button, ui/top_bar.gd `night_toggle_pressed`, `set_night_mode`), `_apply_sky()` switches the
  light/dark theme (UiWindow.apply_theme) and the sky shader `shaders/bg_sky.gdshader` (night_mode, top_col, bot_col
  from UiTokens). Many nodes listen to night_mode_changed (arena backdrop, platforms, 3D stage...).
- Models: TubbyRig (2D) and Tubby3D share set_expression(e, dur) (2D: normal/happy/hurt/ko; 3D EXPR_IDS normal,
  happy, hurt, ko in shaders/tubby_face.gdshader; after `dur` the face returns to normal), play_happy(jumps),
  play_attack/hit/ko/enter, set_status_look, look_at_point, set_idle_paused; Tubby3D.anchor_position(name).
  No walk, sit, sleep or wave.
- Economy: custard win reward 35 + 5 * avg enemy level (battle_rewards), breeding 10. No offline income.
  XP: GameData.xp_to_next(lvl) = 20 + 2 lvl^2 (0 at MAX_LVL 60), GameData.add_xp(p, amount) emits
  creature_leveled_up(uid, lvl). Sfx autoload (scripts/audio/): Sfx.play(id), bank ids in scripts/audio/sfx_bank.gd.
- Settings (scripts/settings.gd, user://settings.cfg) + ui/settings_panel.gd rows; Settings.vibrate(ms).

## 1. Shared, already written by the orchestrator (FINAL, tested in tests/test_stage6b_life.gd; do not edit)
`scripts/home_life.gd` — `HomeLife`:
- `day_phase(hour) -> "day" | "evening" | "night"` (day 07-17, evening 18-21, night 22-06), `phase_now()`,
  `is_dark(phase)` (evening and night use the dark theme), `PHASES`, `SLEEP_WEIGHT` {day 1, evening 2, night 4}.
- `offline_custard(elapsed_sec, team_avg_lvl) -> int` (0 under OFFLINE_MIN_SEC = 10 min, capped at OFFLINE_CAP_SEC =
  8 h; per hour 4 + 0.5 * avg team level).
- `pet_xp(GameData.xp_to_next(lvl)) -> int` (5 % of the level, at least 3), `today_key()`, `day_key_of(date)`.

## 2. Shared interfaces (names are FINAL; owners implement them, the others call them)
T (GameData, new logic in a new file such as scripts/home_life_state.gd called from game_data.gd):
- `GameData.day_phase: String` + `signal day_phase_changed(phase: String)`. In «Авто» it follows HomeLife.phase_now()
  (checked about once a minute and on app resume); `night_mode` stays the dark-theme flag (= HomeLife.is_dark(phase)),
  so every existing night_mode listener keeps working. Manual День / Ночь set day_phase "day" / "night".
- `GameData.pet(uid: int) -> int`: the first petting of a creature per local day (HomeLife.today_key(), stored per
  creature as "pet_day") grants HomeLife.pet_xp(xp_to_next(lvl)) through add_xp and returns it (0 otherwise or at
  the max level); saves.
- `Sfx.play("pet")`: a new soft, happy «boop» sound in the bank (and in assets/sfx/README.txt).
R (TubbyRig AND Tubby3D, same names):
- `set_expression("sleep", dur)` closed peaceful eyes; for every expression `dur <= 0` = hold until the next
  set_expression (today's callers pass dur > 0 and keep their behaviour).
- `set_pose(pose: String)`: "stand" | "sit" | "sleep" (sleep = sitting, slumped a little, sleep face, slower deeper
  breath); 0.3 s eased transitions; play_happy / play_wave work from any pose (sleep wakes up first).
- `set_walk(speed: float)`: 0 = stop, > 0 = a cute walk cycle (small hop steps, body sway, arm swing) at that speed
  factor; the caller moves the node.
- `set_facing(dir: float)`: -1 left, 1 right (2D: mirror; 3D: turn toward that side, keep the face readable).
- `play_wave(dur: float = 1.2)`: wave the arm on the camera side.
- `anchor_position("head")`: 2D gets the same helper as 3D (local/global point above the head for Zzz and hearts).
Battle, reveal and home hero behaviour must not change (stage 4/5 rig tests stay green).

## 3. Owners
| owner | files (exclusive) |
|---|---|
| R poses | scripts/tubby_rig.gd, scripts/tubby_rig_draw.gd, scripts/rig_overlay_2d.gd, scripts/tubby_rig_shapes.gd, scripts/tubby_3d.gd, scripts/tubby_3d_kit.gd, shaders/tubby_face.gdshader, new tests/test_stage6b_rig.gd, new .tools/smoke/shot_stage6b_poses.* |
| Y yard | new ui/home/yard_*.gd (+ .tscn), new shaders/yard_*.gdshader, screens/home.gd + screens/home.tscn (yard placement only), ui/hero_panel.gd (a tap without a swipe on the hero model pets it), new tests/test_stage6b_yard.gd, new .tools/smoke/smoke_14_yard.*, new .tools/smoke/shot_stage6b_yard.* |
| T time + return | scripts/game_data.gd (wiring + save keys only), new scripts/home_life_state.gd (or similar), scripts/settings.gd (time_mode), scripts/main.gd (sky phase, minute check, offline popup flow), shaders/bg_sky.gdshader (evening), ui/top_bar.gd (time button), ui/settings_panel.gd (time row), new ui/offline_dialog.gd (+ .tscn), scripts/audio/sfx_bank.gd + assets/sfx/README.txt ("pet"), tests/test_save.gd + tests/fixtures/* (only if needed), new tests/test_stage6b_time.gd, new .tools/smoke/smoke_15_return.*, new .tools/smoke/shot_stage6b_time.*, .tools/smoke/smoke_9_consts.gd (only if you add GameData constants) |

## 4. Tasks
### R — poses and small animations (2D rig and Tubby3D)
Implement section 2 R in both models, cute and readable at yard size (characters ~90-140 px tall): sitting with
legs forward, sleeping with closed eyes and a slow breath, a bouncy walk, a friendly wave. Nothing allocated per
frame; idle cost unchanged. Tests (test_stage6b_rig): each pose/expression/facing/walk state is set and cleared,
dur <= 0 holds, battle actions unaffected. Shot shot_stage6b_poses: 2D and 3D, stand / sit / sleep / walk frames /
wave, facing both ways, day + night.
### Y — the yard (spec «Дворик», «Гладить» UI)
1. A card «Дворик» directly ABOVE the pet list (between TeamCard and RosterSection), full width: about 240 px tall
   (compact about 170 px). A soft hill with grass, a sky that follows GameData.day_phase (day / evening with a sunset
   / night with stars and a moon), gentle grass sway. 3D mode: ONE SubViewport with up to 5 Tubby3D on a small hill;
   2D mode: TubbyRig nodes. 3 actors when narrow / compact, up to 5 when wide; the team first, then random pets.
2. Simple state machine per actor: idle -> walk -> sit -> sleep (and waking up); weights from HomeLife.SLEEP_WEIGHT
   by phase (night: mostly asleep, a few still strolling). Meeting: two awake actors walk toward each other, face each
   other and both wave. Sleepers show floating «Zzz». Actors keep apart, stay on the hill, walk along its height,
   turn with set_facing, never all do the same thing at once.
3. Petting: a tap (not a drag: dragging over the yard still scrolls the page) on an actor -> wakes it if asleep,
   play_happy, hearts, Sfx.play("pet"), and `GameData.pet(uid)`; when it returns XP show «+N опыта» above the pet (a
   level-up shows «Ур. X!»). Later taps that day: happy + hearts only. The hero model in HeroPanel: a tap without a
   swipe pets the hero the same way (the swipe to browse must keep working).
4. Roster changes (new pet, release, team change, rename) update the actors without a full rebuild; the yard never
   shows released pets.
5. Performance: the yard renders only when it is on screen and the Home tab is visible (3D SubViewport update
   disabled otherwise, actors paused); app pause freezes it. Report the frame cost (desktop) of Home with the yard.
6. Tests (test_stage6b_yard): placement above the list, actor count by width, state machine transitions and phase
   weights (night sleeps more), meeting + wave, petting XP once a day (through GameData.pet), taps vs drags, hidden =
   paused. smoke_14_yard: Home with the yard in 2D and 3D, phase changes, petting, release a pet shown in the yard,
   tab switches, app pause. shot_stage6b_yard: day / evening / night, normal + compact, 2D + 3D, petting hearts,
   sleeping with Zzz, a meeting wave.
### T — time of day, coming back, petting data, sounds
1. Settings `time_mode`: "auto" (default, also for existing players) | "day" | "night" in settings.cfg. Settings
   panel row «Время суток» with Авто / День / Ночь. The top bar sun/moon button cycles Авто -> День -> Ночь with a
   clear icon for each (auto: a small clock or «А» mark) and a tooltip. Auto follows the clock (section 2 T).
2. Evening: dark theme with a sunset sky (bg_sky.gdshader: warm horizon, first stars); day and night look as today.
3. «Пока тебя не было»: save `last_seen` (unix seconds) on save / app pause / quit; on start and on app resume, if
   HomeLife.offline_custard(now - last_seen, average team level) > 0, show a small modal: title «Пока тебя не было»,
   text «Супердом накопил N пузи-крема», button «Забрать» (adds the custard, cups fly to the top bar). Never on the
   very first launch, never on top of a running battle or the reveal (defer until it ends), clock moved back ->
   nothing (and last_seen resets), Android back = «Забрать», gamepad focus on «Забрать». Saves stay loadable both ways.
4. `GameData.pet(uid)` + "pet_day" per creature + `Sfx "pet"` (section 2 T).
5. Tests (test_stage6b_time): mode cycle + persistence, auto follows a fake clock (test seam for the hour and the
   unix time), night_mode follows the phase, evening sky params, offline amounts (min, cap, clock back, first
   launch), deferral during a battle, pet once per day + level up + max level, save round trip with the new keys.
   smoke_15_return: start with an old last_seen -> dialog -> «Забрать» -> custard added once; resume path; back key.
   shot_stage6b_time: the top bar in each mode, the settings row, the evening sky on Home, the dialog day + night,
   normal + compact.

## 5. Done = all green
Your checks (0 errors / 0 warnings): `-Tests` (187 + new, balance unchanged 64 % / 61 %), `-Lint`, your shots, and
the smoke scenes your files touch (R: smoke_5_3d, smoke_6_battle3d, smoke_8_ui; Y: smoke_1_main, smoke_4_loop_ui,
smoke_8_ui (50 pets avg <= 7.5 ms with the yard), smoke_12_back_touch, smoke_14_yard; T: smoke_1_main,
smoke_2_restart, smoke_3_legacy, smoke_10_mobile, smoke_11_pause, smoke_15_return). Report: what changed
(file:line), API, numbers, PNGs looked at, open issues, then `RESULT: PASS` or `RESULT: FAIL`. Do NOT commit.
