# Stage 7 contract — «Сборка APK» (first build) — orchestrator-owned
User spec: `.tools/spec_ru.txt` lines 211-224. Goal: an APK that installs on an Android phone and plays with a finger
as comfortably as with a mouse on a PC. The phone is the main platform. The orchestrator owns the export preset,
the launcher icons, project.godot, the APK build script, the build itself and the user's Android instructions.

Rules (all agents): Godot 4.3 API only (no typed Dictionary[...], no @export_tool_button, no .uid reliance),
explicit types (`var x: float = d["k"]`, never `:=` from Dictionary/untyped Array), GL Compatibility, 60 FPS on a mid
phone (no nodes created per frame, pool/reuse, nothing heavy in _process), Russian UI text, NO emoji, no technical
words in UI, no stubs/TODO, gdlint 0 with NO new `gdlint: disable`, NEVER gdformat, files < 1000 lines, do not
commit, touch ONLY your files (ask the orchestrator through your report for anything else), headless runs print
0 ERROR/WARNING, never break saves (smoke_3_legacy), keep every existing mechanic and look. Theme variations only (no
add_theme_*_override for styles/sizes/fonts). Readable text >= 16, touch targets >= 48 (>= 56 compact). Day + night,
normal + compact (phone preview: `-- --ui-compact --ui-scale=1.5`; strictest 1280x820 x1.5 = ~853x547 logical).
Verify with `.tools/check.ps1` (isolated temp copy, parallel-safe; read its header; `-Scenes a,b` and `-ShotFilter
a,b` take comma lists; `-Keep`). NEVER pipe check.ps1 into `Select-Object -First N` (it kills the harness and
orphans Godot): redirect to a file (`*> file`) and filter with Select-String. Read your PNGs.

## 0. What exists (read the code before changing it)
- Back: action `ui_back` (Esc) -> `main._input` -> `main._handle_back() -> bool`: UiFx.hide_tooltip() ->
  settings_panel.handle_back() -> current screen handle_back() -> tab history (`_tab_history`, can_leave) -> false on
  Home. handle_back() exists in home, lab, legends, arena, creature_picker, mutate_dialog, rename_dialog,
  reveal_overlay, settings_panel, sort_filter_bar, trials_panel. Arena: surrender_dialog (ConfirmationDialog).
- Safe area: `UiWindow.safe_margins` (Vector4i l,t,r,b, viewport px) + `safe_margins_changed`; main._apply_safe_margins.
  Real phones: DisplayServer.get_display_safe_area() on viewport resize. NEW (orchestrator): user arg
  `--safe-area=L,T,R,B` simulates a cutout / system bars on a computer (headless and windowed), used as given.
- NEW (orchestrator) `Platform.is_phone()` (scripts/platform.gd): "mobile" feature or the `--phone` user arg;
  `Platform.force_phone(on)` / `Platform.clear_force()` for tests. Gameplay/visual phone decisions use it. Device
  APIs (Input.vibrate_handheld, window mode, the system safe area) keep OS.has_feature("mobile").
- NEW (orchestrator) `ScreenBase.on_app_paused()` / `on_app_resumed()` virtuals (empty by default).
- NEW (orchestrator) `GraphicsQuality.particle_scale()` = vfx_density() x 0.5 on phones; `particle_count(base) ->
  int` = maxi(1, roundi(base x particle_scale())).
- project.godot (orchestrator only): `application/config/quit_on_go_back=false`, `import_etc2_astc=true`,
  `input_devices/pointing/emulate_touch_from_mouse=true` (already), orientation sensor landscape (already).
- Settings: quality (phones default "medium"), vibration (row shown on phones), reduce_shake, Settings.vibrate(ms).

## 1. Owners
| owner | files (exclusive) |
|---|---|
| S shell | scripts/main.gd, scenes/Main.tscn, screens/screen_base.gd, scripts/settings.gd, ui/settings_panel.*, ui/ui_window.gd, ui/ui_fx.gd, ui/top_bar.*, ui/nav_bar.*, new ui/quit_dialog.* (if you make one), new assets/icons/<id>.svg + ui/ui_icons.gd + tests/test_icons.gd (new icon only), tests/test_settings.gd, tests/test_ui_window.gd, new tests/test_stage7_shell.gd, .tools/smoke/smoke_1_main.*, smoke_8_ui.*, new smoke_10_mobile.*, new shot_mobile.* |
| B battle+fx | scripts/graphics_quality.gd, tests/test_graphics_quality.gd, scripts/battle_vfx_3d.gd, vfx_assets.gd, vfx_skills.gd, vfx_ults*.gd, ult_cutin.gd, legend_look.gd, battle_choreo_3d.gd, fx_manager.gd, battle_arena.gd, ult_button.gd, ui/battle/*, screens/arena.*, ui/battle_result.*, ui/arena_prep.*, ui/trials_panel.*, ui/trial_row.*, new tests/test_stage7_fx.gd, new .tools/smoke/smoke_11_pause.*, smoke_6_*/smoke_7_*/shot_arena_*/shot_battle*/shot_cutscenes/shot_vfx/shot_ults_vfx (only lines your change broke) |
| U screens | screens/home.*, screens/lab.*, screens/legends.*, ui/hero_panel.*, ui/creature_card.*, ui/team_slot.*, ui/stat_bars.*, ui/legend_card.*, ui/legend_detail.*, ui/creature_picker.*, ui/mutagen_toggle.*, ui/rarity_chance_bar.*, ui/mutate_dialog.*, ui/rename_dialog.*, ui/sort_filter_bar.*, ui/icon_chip.* (touch only), ui/reveal_overlay.* + new split file(s), new .tools/smoke/smoke_12_back_touch.*, shot_home/shot_l_screens/shot_reveal/shot_legends (only lines your change broke) |
Shared files: nobody else edits project.godot, export_presets.cfg, scripts/platform.gd. Need a change outside your
files? Say it in your report; the orchestrator relays.

## 2. S — shell and system
2.1 Android back: `_notification(NOTIFICATION_WM_GO_BACK_REQUEST)` ONLY in main.gd (every node gets it) -> the same
  path as Esc. Public `func back_pressed() -> void`: `_handle_back()`; nothing consumed it (Home) -> quit dialog.
  At most one back step per frame (a double tap never skips two levels in one frame).
2.2 Quit dialog «Выйти?» (spec wording; a short line under it is fine): buttons «Выйти» and «Остаться» (safe default
  and focus). Look like the existing surrender dialog / settings confirm overlay, both themes, compact. Back/Esc while
  open = «Остаться». «Выйти» -> GameData.save_game(), Settings.save_settings(), then quit through ONE overridable
  point (e.g. `var quit_handler: Callable`) so smoke tests intercept it. iOS/Xogot has no app exit: never open it there
  (`OS.get_name() == "iOS"` -> back on Home does nothing).
2.3 App pause/resume in main `_notification`: NOTIFICATION_APPLICATION_PAUSED -> UiFx.hide_tooltip(),
  GameData.save_game(), Settings.save_settings(), on_app_paused() on EVERY screen; NOTIFICATION_APPLICATION_RESUMED ->
  safe-area recheck, on_app_resumed() on every screen. NOTIFICATION_WM_CLOSE_REQUEST (PC window X) -> save. Pause twice
  or resume without pause = harmless. Check that every progress change already saves at once (GameData mutators,
  breeding before the reveal, battle rewards at the battle end) so a system kill in the background loses nothing;
  report gaps outside your files.
2.4 FPS + battery: Settings `battery_saver: bool` (key "battery_saver", default false, persisted),
  `func target_fps() -> int` (30 if battery_saver else 60); `Engine.max_fps` applied at load and on change; headless
  stays uncapped (0) so checks keep their speed (unit-test target_fps()). Settings row «Экономия батареи» on every
  platform, explained in plain words (e.g. «Плавность чуть ниже, заряд держится дольше»; no "FPS"/"кадры"). Icon:
  an existing one if it fits, else a new SVG in the existing icon style (see assets/icons, ui/ui_icons.gd,
  tests/test_icons.gd). smoke_8_ui «50 pets» frame time: windowed runs are now capped at 60, so measure CPU/process
  time, not wall time, and keep reporting it.
2.5 Safe area: on real phones make horizontal margins symmetric (left = right = max(l, r)) so turning the phone 180
  degrees never puts UI under the cutout; recheck on RESUMED / FOCUS_IN and every 1 s on a real phone (emit only on
  change). `--safe-area` stays as given. The shell margin must cover top bar, content, nav bar, tooltips, settings
  panel, quit dialog. List in your report every overlay that sits OUTSIDE the shell margin (B/U fix theirs).
2.6 Platform.is_phone() in your files for gameplay/visual checks (Settings.default_quality, settings rows: fullscreen
  hidden and vibration shown on phones). Device APIs stay on OS.has_feature("mobile").
2.7 Checks. smoke_10_mobile (new): settings open -> back closes; tooltip -> back hides; Lab -> Arena (prep) -> back ->
  Lab -> back -> Home -> back -> quit dialog -> back -> closed and the game still runs; the same through an Esc
  InputEventKey and through `get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)`; «Выйти» ->
  saved + quit handler called once; APPLICATION_PAUSED -> save file rewritten + every screen notified, RESUMED;
  battery saver -> target_fps 30/60 and persisted; `--safe-area` margins reach the shell (UiWindow test hook). shot_mobile
  (new, windowed): phone-like compact window with `--phone --safe-area=96,0,96,0`, every tab + quit dialog + settings
  panel, day and night -> .tools/shots/mobile_*.png. smoke_8_ui scans the quit dialog and the new row. Unit tests:
  target_fps, UiWindow.parse_safe_area_arg, symmetric margins.

## 3. B — battle and effects
3.1 Particles: every emitter and custom-drawn particle set in your files takes its count from
  GraphicsQuality.particle_count() / particle_scale() when the effect is built (refresh on Settings.changed("quality")
  where pools already do): VFX pools, FXManager bursts, VfxAssets ambient emitters, skill/ult VFX, ult cut-in, legend
  look, HP plate sparks... Beams, rings, flashes and other non-particle layers stay. Unit test (test_stage7_fx) with
  Platform.force_phone(true/false) + every quality: phone = half (min 1). Shots with `-- --phone`: same effects, lighter.
3.2 Battle pause: ArenaScreen.on_app_paused() -> the running battle freezes completely (turns, timers, tweens,
  cut-scenes, damage numbers, camera); on_app_resumed() -> continues from the same point after 2 rendered frames (the
  first frame after the background has a huge delta: nothing may fast-forward). The battle speed (Engine.time_scale)
  is kept and restored exactly. Pick the mechanism after reading the flow (SceneTreeTimer defaults to
  process_always=true; Engine.time_scale = 0 only if every awaited timer/tween scales with it and nothing divides by
  delta). Must still survive tab switches mid-animation, surrender, fast taps.
3.3 Back in the Arena: trials panel -> closes; battle running -> «Сдаться?» (existing); surrender dialog open -> back
  closes it (keep fighting); battle result -> back = its main continue action; prep -> false (main goes to the
  previous tab). Never two levels at once.
3.4 Safe area: battle HUD (plates, skills, ult, log, turn chip), result and trials stay inside UiWindow.safe_margins
  unless they already live inside the shell margin (check). Check with `--ui-compact --ui-scale=1.5
  --safe-area=96,0,96,0`.
3.5 Key hints on skill/ult buttons: Platform.is_phone() (none on phones; `--phone` hides them on PC).
3.6 Checks. smoke_11_pause (new): normal battle -> pause (arena.on_app_paused()) -> 180 frames: turn, HP, energy, log
  lines identical -> resume -> the battle finishes, 0 errors; the same at battle speed 2x (time_scale exact after
  resume and after the battle); pause during an ult cut-scene; one run through
  `get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED / _RESUMED)` (needs S's main code: if
  main does not react yet, print an info line and skip only that part). Arena back steps (3.3) via main._handle_back().

## 4. U — screens, reveal, touch
4.1 Split ui/reveal_overlay.gd (998 lines) FIRST: move a self-contained part (capsule/rays/particles drawing or the
  final card) into a new file; behaviour and shot_reveal PNGs identical.
4.2 Particles in the reveal (sparkles, dots, rays as particles) and any other particle set in your files:
  GraphicsQuality.particle_count()/particle_scale(). The bred pet must be saved BEFORE the reveal starts (verify).
  on_app_paused()/on_app_resumed() in LabScreen: freeze/continue the reveal the same way as B's battle (2 frames) if
  cheap, otherwise leave it running; no fast-forward glitch.
4.3 Back everywhere in your screens: Home (rename, mutate, release confirm, sort/filter dropdown), Lab (picker; reveal:
  first back skips the animation, second back closes the final card like its close action), Legends (detail -> grid).
  Every open window closes on back, never two levels at once, nothing left half-open.
4.4 Touch: a finger drag that starts on a card in the Home grid, the legends grid and the lab picker scrolls the list
  and does NOT press the card; a tap presses it; long press shows the chip tooltip (exists). Godot 4.3 hint: a
  ScrollContainer sees the drag only if the pressed child lets mouse events pass (mouse_filter PASS); BaseButton drops
  its press on NOTIFICATION_SCROLL_BEGIN. Fix every scroll list in your files the same way.
4.5 Rename dialog on phones: while the field has focus and DisplayServer.virtual_keyboard_get_height() > 0, move the
  dialog so the field and the OK button stay above the keyboard; Enter submits. PC unchanged.
4.6 Safe area: legend detail, picker, reveal (incl. final card), mutate/rename dialogs keep buttons and text inside
  UiWindow.safe_margins unless they already live inside the shell margin (check). Check with `--ui-compact
  --ui-scale=1.5 --safe-area=96,0,96,0`.
4.7 Checks. smoke_12_back_touch (new): open each of your overlays -> main._handle_back() -> closed (reveal two-step);
  emulated touch (Input.parse_input_event InputEventScreenTouch / InputEventScreenDrag; emulate_mouse_from_touch is on
  by default) on the Home grid, legends grid, lab picker: drag scrolls + no press, tap presses; pause/resume during
  the reveal. Rerun shot_reveal, shot_home, shot_l_screens, shot_legends.

## 5. Report (each agent)
What changed (file:line), how you verified (exact check.ps1 commands + results), PNGs you read, open issues, anything
needed outside your files. End with RESULT: PASS or RESULT: FAIL. Do NOT commit.
