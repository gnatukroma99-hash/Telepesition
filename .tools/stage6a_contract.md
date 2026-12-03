# Stage 6А contract — «Звук и отдача» — orchestrator-owned
User spec: `.tools/spec_ru.txt` lines 188-193 (read them). Goal: every action answers with a short, pleasant sound;
two music moods with a 1 s crossfade; a light buzz on hits; the game is fully playable with a gamepad on PC.
Style: cute and soft («коллекционные карточки в ночном небе»), never harsh, shrill or loud; UI sounds must not tire
on the 100th press. The phone is the main platform.

Rules (all agents): Godot 4.3 API only (no typed Dictionary[...], no 4.4+ APIs such as AudioStreamWAV.load_from_file),
explicit types (`var x: float = d["k"]`, never `:=` from Dictionary/untyped Array), GL Compatibility, 60 FPS on a mid
phone: no audio synthesis on the main thread beyond ~2 ms per frame (render in WorkerThreadPool or spread over
frames, cache the results), no nodes created per frame. Russian UI text, NO emoji, no technical words in UI, no
stubs/TODO, gdlint 0 with NO new `gdlint: disable`, NEVER gdformat, files < 1000 lines, do not commit, touch ONLY
your files (anything else: say it in your report), headless runs print 0 ERROR/WARNING, never break saves or
settings files, keep every existing mechanic and every stage 4/5 behaviour. Theme variations only (no
add_theme_*_override for styles/sizes/fonts). Text >= 16, touch targets >= 48 (>= 56 compact). Stage 7 rules stay:
Android back closes one level, app pause freezes the battle, safe area, touch scrolling of lists keeps working.
Verify with `.tools/check.ps1` (isolated temp copy with its own user://; read its header; `-Scenes a,b`,
`-ShotFilter a,b`). NEVER pipe check.ps1 into `Select-Object -First N`: redirect to a file (`*> file`) and filter with
Select-String. SHADER ERROR shows only in windowed runs. Look at your PNGs.

## 0. What exists (read before changing)
- Buses: `default_bus_layout.tres` = Master, Music, SFX. `scripts/settings.gd`: toggles sound / music / vibration
  (user://settings.cfg); `apply_audio()` mutes the Music / SFX buses; `Settings.vibrate(ms)` calls
  Input.vibrate_handheld only on mobile and only when vibration is on. `ui/settings_panel.gd` shows the toggles.
  The Android preset already has the VIBRATE permission.
- Vibration today: ui/battle/battle_presenter.gd:225 own-fighter KO 120 ms, :500 ult hit 55 ms; ui/reveal_overlay.gd:546
  supreme / rarity-5 reveal 40 ms. Nothing on regular hits or crits.
- No sounds, no music, no AudioStreamPlayer anywhere.
- Input map (project.godot): ui_back (Esc), browse_prev / browse_next (Left / Right -> current screen
  handle_browse(dir)), battle_skill_1..4 (1-4, numpad), battle_ult (Q), battle_fast (Space), toggle_fullscreen (F11).
  scripts/main.gd `_input` routes ui_back -> back_pressed() and browse -> the screen. scripts/battle_arena.gd
  `_is_key_action()` uses `event.is_action_pressed(action)`, so joypad events added to these actions work in battle
  without touching battle_arena.gd. Godot's built-in ui_accept / ui_cancel / ui_left.. already include joypad A / B /
  D-pad / left stick. ui/theme_gen.gd has a focus ring style (`_focus_ring`).
- Battle: BattleArena.start_battle / _finish_battle / abort_battle, signal battle_finished(won, reward); events are
  played by ui/battle/battle_presenter.gd (hits with element / crit / miss / effectiveness, heals, statuses, KO,
  swaps, level up, ult hits). Result: ui/battle_result.gd (reward count-up). UiFx.fly_custard (cups fly to the top
  bar), TopBar.set_custard (count-up). Reveal: ui/reveal_overlay.gd (rarity 1-5, supreme). NavBar (ui/nav_bar.gd)
  emits tab_selected -> main.request_tab.

## 1. Owners
| owner | files (exclusive) |
|---|---|
| A audio | new scripts/audio/*.gd (synth, sound bank, Sfx autoload, music), project.godot (ONLY the `Sfx=` autoload line, after Settings), default_bus_layout.tres (only if needed), new assets/sfx/README.txt + assets/music/README.txt (Russian: list of ids, how to replace a sound), sound + vibration call sites in ui/battle/battle_presenter.gd, scripts/battle_arena.gd (music switching only), ui/reveal_overlay.gd, ui/ui_fx.gd, ui/battle_result.gd, ui/top_bar.gd (count-up tick only, if used), new tests/test_stage6a_audio.gd, new .tools/smoke/smoke_13_audio.*, new .tools/smoke/shot_stage6a_sounds.* |
| G gamepad + rumble | scripts/settings.gd (vibrate(): joypad rumble), new scripts/gamepad_nav.gd, scripts/main.gd (input routing + focus), ui/nav_bar.gd, ui/battle/battle_arena_view.gd (skill grid focus only), ui/theme_gen.gd + the theme file it generates (focus ring only), ui/settings_panel.gd (labels only), new tests/test_stage6a_gamepad.gd, new .tools/smoke/shot_stage6a_focus.* |

## 2. Tasks
### A — sounds and music
1. Synth `scripts/audio/sfx_synth.gd` (class_name SfxSynth), sfxr style: wave (square / saw / sine / triangle /
   noise), base frequency + slide + delta slide, vibrato, arpeggio, duty + sweep, envelope (attack / sustain / punch /
   decay), low-pass + high-pass with sweep, phaser, repeat, volume -> mono 16-bit AudioStreamWAV. Deterministic for a
   seed. Peak about -3 dBFS, no DC offset, no click at the start or the end (short fades).
2. Sound bank `scripts/audio/sfx_bank.gd`: a recipe for every id: tap, tab, hit (no element), hit_<id> for the 10
   GameData.ELEMENTS ids (fire, water, leaf, bolt, ice, wind, earth, light, shadow, star; each recognisably its
   element), crit, miss, heal, faint, victory, defeat, coins, level_up, reveal_1 .. reveal_5 (fanfare, longer and
   higher for rarer; 5 = Высшая лега). Soft and cute, not harsh 8-bit: low-passed, no clicks; tap / tab quiet.
3. Autoload `Sfx` (`scripts/audio/sfx.gd`): `play(id: String, opts: Dictionary = {}) -> void` (opts "pitch",
   "volume_db"); random pitch +-8 % per play; a pool of AudioStreamPlayers on the SFX bus (reuse; all busy -> steal
   the oldest); a minimum interval per id (about 40 ms) so multi-hits and fast-forward never stack into noise;
   `.ogg` override: `res://assets/sfx/<id>.ogg` replaces the synth sound when present (checked once, cached). Global
   UI hook: every BaseButton press plays "tap"; NavBar tabs play "tab" instead (detect them without editing
   nav_bar.gd); never two sounds for one press.
4. Music `Sfx.play_music(slot: String)`: slots "home" (calm) and "battle" (upbeat), 1 s crossfade between two
   players on the Music bus; `res://assets/music/<slot>.ogg` (looped) when present, else a procedural loop rendered
   with the same synth (cute melody + bass, soft percussion for battle; seamless loop of 15-30 s), quieter than the
   sound effects. Music off -> nothing rendered or played; turning it on starts the current slot. App pause
   (NOTIFICATION_APPLICATION_PAUSED / RESUMED) -> music pauses, then fades back in.
5. Performance: rendering off the main thread (WorkerThreadPool) or spread over frames, cached in memory, and the
   PCM cached in user://audio_cache/ keyed by a hash of recipe + version (second launch loads instantly; broken or
   old cache files are ignored). UI sounds first so the first tap already sounds. No startup hitch. Report the
   render times (desktop) and an estimate for a phone.
6. Call sites (and vibration per the spec through Settings.vibrate): a hit -> hit_<element> ("hit" without an
   element) + 20 ms; a crit -> crit + 40 ms; miss -> miss; heal -> heal; KO -> faint (own fighter KO 40 ms instead of
   120); ult hits like hits (20 / 40 ms instead of 55); victory / defeat jingles when the result appears; level up ->
   level_up; custard cups landing / count-up -> coins (throttled, not once per cup per frame); reveal ->
   reveal_<rarity> (supreme -> reveal_5), the legend / rarity-5 reveal keeps 40 ms; battle start ->
   play_music("battle"); result, abort, leaving the arena -> play_music("home"). Normal pitch at every battle speed.
7. Tests (test_stage6a_audio): every id renders (length in range, peak <= -1 dBFS, no NaN, no click at the ends,
   deterministic), pitch jitter within +-8 %, pool reuse and steal, per-id interval, override precedence (a seam is
   fine), crossfade 1 s, music off -> no music player active, cache hit on a second load. smoke_13_audio: every sound
   through Sfx headless, music home -> battle -> home, app pause / resume. shot_stage6a_sounds: a PNG sheet with the
   waveform + envelope of every sound and music loop, and every sound exported as .wav into `<shots>/sounds/` so the
   user can listen on the PC.
### G — gamepad, rumble, focus
1. Input: register joypad events in code at startup (InputMap.action_add_event; no project.godot edits): B -> ui_back;
   LB / RB -> new actions tab_prev / tab_next (behave exactly like tapping the neighbouring NavBar tab); LT / RT ->
   browse_prev / browse_next; Y -> battle_ult; X -> battle_fast; Start -> open / close the settings panel; A and the
   D-pad / left stick stay Godot's built-in ui_accept / focus navigation. Keyboard bindings unchanged.
2. Gamepad mode = the last input came from a joypad (or keyboard arrows / Tab). In that mode there is always a
   visible focused control: after a tab change, when an overlay opens or closes (settings, quit dialog, rename /
   release / mutate dialogs, legend detail, reveal, battle result, lab picker) and at the start of the player's
   battle turn, focus goes to the sensible primary control of the topmost visible layer. Do it generically from
   main.gd / gamepad_nav.gd (find the topmost visible layer and its primary or first focusable button) instead of
   editing every screen; ScrollContainers follow focus. Mouse or touch input -> focus released, the ring never shows
   for touch users. Android back unchanged.
3. Focus ring: clearly visible on day and night themes and on every button type (cards, chips, skill buttons, nav
   tabs, toggles).
4. Rumble: `Settings.vibrate(ms)`: mobile -> vibrate_handheld(ms) as now; desktop with a connected joypad that sent
   the last input -> Input.start_joy_vibration(device, weak, strong, ms / 1000.0), magnitudes from ms (20 ms light,
   40 ms stronger); all off when Settings.vibration is false. Settings panel: the vibration toggle text covers both
   (short, >= 16 px, fits compact).
5. Tests (test_stage6a_gamepad): the joypad events exist; simulated joypad B -> back one level; LB / RB switch tabs;
   Y / X act in battle; focus appears in gamepad mode on every tab and overlay and disappears on mouse / touch; skill
   grid focus at turn start; the vibrate decision (mobile / joypad / off) through a test seam.
   shot_stage6a_focus: the focus ring on Home, Lab, Arena prep, battle skills, Legends grid, settings panel and a
   dialog, normal + compact, day + night.

## 3. Done = all green
Your checks (0 errors / 0 warnings): `-Tests` (172 + new, balance unchanged 64 % / 61 %), `-Lint`, your shots, and the
smoke scenes your files touch (A: smoke_1_main, smoke_4_loop_ui, smoke_6_battle3d, smoke_7_ults, smoke_11_pause,
smoke_13_audio; G: smoke_1_main, smoke_8_ui, smoke_10_mobile, smoke_11_pause, smoke_12_back_touch). Report: what
changed (file:line), API, numbers, PNGs looked at, open issues, then `RESULT: PASS` or `RESULT: FAIL`. Do NOT commit.
