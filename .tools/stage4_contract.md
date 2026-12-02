# Stage 4 contract — «Бой, анимации и эффекты» — orchestrator-owned
User spec: `.tools/spec_ru.txt` lines 156-177. Goal: every hit is felt: wind-up -> strike -> pause -> reaction ->
return. Numbers in the spec are starting values, tune by eye. Battle durations scale with the battle speed
(Engine.time_scale already does it; never use ignore_time_scale for battle beats). The spec was written for the 2D
rig (scripts/tubby_rig.gd = the «2D» model mode in Settings); the default mode is 3D (Tubby3D / Legend3D, 3D battle
stage, choreography, VFX pools, ult cut-scenes). Both modes get the spec behaviour; in 3D keep what already works
and tune it to the spec. Style: «коллекционные карточки в ночном небе», premium, cute; phone is the main platform.

Rules (all agents): Godot 4.3 API only (no typed Dictionary[...], no @export_tool_button, no .uid reliance),
explicit types (`var x: float = d["k"]`, never `:=` from Dictionary/untyped Array), GL Compatibility, 60 FPS on a mid
phone (no nodes created per frame, pool/reuse, nothing heavy in _process, particle counts via
GraphicsQuality.particle_count()), Russian UI text, NO emoji, no technical words in UI, no stubs/TODO, gdlint 0 with
NO new `gdlint: disable`, NEVER gdformat, files < 1000 lines (split before you cross it), do not commit, touch ONLY
your files (anything else: say it in your report), headless runs print 0 ERROR/WARNING, never break saves
(smoke_3_legacy), keep every existing mechanic. Theme variations only (no add_theme_*_override for
styles/sizes/fonts; DATA colours such as element/rarity colours may be set in code). Readable text >= 16, touch
targets >= 48 (>= 56 compact). Day + night, normal + compact (`-- --ui-compact --ui-scale=1.5`), phone simulation
`--phone` (half particles). Stage 7 rules stay: back closes one level, app pause freezes the battle
(BattleArena.set_app_paused), safe area (UiWindow.safe_margins).
Verify with `.tools/check.ps1` (isolated temp copy; `-Scenes a,b`, `-ShotFilter a,b`; read its header). NEVER pipe
check.ps1 into `Select-Object -First N`: redirect to a file (`*> file`) and filter with Select-String. Look at your
PNGs and iterate until it looks premium.

## 0. What exists (read before changing)
- 2D rig `scripts/tubby_rig.gd` (432 lines): one-sine idle, `setup()` sets `t = randf() * 6.28` on EVERY call (phase
  jump), play_attack/play_hit/play_happy (happy called only on victory in 2D), faces incl. "hurt"/"ko" (ko only via
  set_expression). `shaders/hit_flash.gdshader` writes `COLOR = tex` -> draw_* rigs turn solid white (spec bug).
- 3D: `scripts/tubby_3d.gd` (975 lines; breath, antenna SPRING consts, look_at_screen_point on Home, play_happy,
  play_ko, dissolve, set_idle_paused (freeze), `setup()` also re-randomises the phase at line ~156), legend_3d.gd +
  legend_springs.gd, creature_view.gd (play("attack"|"hit"|"happy"|"ko")). Rebuilding a Tubby3D/Legend3D twice in one
  frame frees meshes GLES3 still draws (`_clear_kit()`, ERROR material null) — fixed only in legend_detail.
- Battle: battle_arena.gd (`stage: Control` built in code, `_pop(side, txt, col, big, off)` -> fx.pop_text at a FIXED
  point, so numbers drift when the 3D camera moves; `_burst_2d`), ui/battle/battle_presenter.gd (event playback,
  `fx.shake(_a.stage, 10/14)` shakes a VBox child, `fx.show_mega_seal(text, col, "crown"|"ult")`),
  battle_choreo_3d.gd (wind-up / dash / hitstop / recover / KO / victory happy), battle_stage_3d.gd (SLOTS, camera,
  screen_point(side, anchor)), battle_vfx_3d.gd + vfx_skills.gd + vfx_ults*.gd (textured 3D VFX, status loops).
- FX: scripts/fx_manager.gd (burst = CPUParticles2D squares, pop_text, shake(target, strength), show_mega_seal),
  ui/battle/hp_plate.gd (ProgressBar, colours, no ghost bar), ui/top_bar.gd (set_custard: text + pulse, no count-up,
  no flying coins), ui/battle_result.gd (reward count-up).
- Reveal (spec line 177) was built in stage 3 (parents, heart/DNA, TV-egg capsule, rays/flash, holo art): verify only.

## 1. Owners
| owner | files (exclusive) |
|---|---|
| R rigs | scripts/tubby_rig.gd, shaders/hit_flash.gdshader, scripts/tubby_3d.gd, scripts/legend_3d.gd, scripts/legend_springs.gd, scripts/creature_view.gd, ui/reveal_overlay.gd + ui/reveal_fx.gd (verify line 177 only), tests/test_tubby3d.gd, tests/test_legend3d.gd, new tests/test_stage4_rig.gd, .tools/smoke/smoke_5_3d.*, shot_3d.*, shot_reveal.*, new shot_rig2d.* |
| E effects+UI | scripts/fx_manager.gd (split if it grows: new ui/fx/*), ui/battle/hp_plate.*, ui/top_bar.*, ui/ui_fx.gd, ui/battle_result.*, scripts/main.gd (custard display flow only), screens/home.gd (release refund flight + happy after a successful mutation), new scripts/particle_presets.gd (or ui/fx/particles.gd), new tests/test_stage4_fx.gd, new .tools/smoke/shot_fx2d.*, smoke_8_ui.* (only lines your change breaks) |
| B battle | scripts/battle_arena.gd, ui/battle/battle_presenter.gd, scripts/battle_choreo_3d.gd, scripts/battle_stage_3d.gd, scripts/battle_cutscene_3d.gd, scripts/battle_vfx_3d.gd, scripts/vfx_skills.gd, scripts/vfx_assets.gd, screens/arena.gd, tests/test_battle_stage3d.gd, new tests/test_stage4_battle.gd, .tools/smoke/smoke_6_*, smoke_7_*, smoke_11_pause.*, shot_battle3d.*, shot_arena_*.*, shot_cutscenes.*, shot_vfx.*, shot_battle_ui.*, new shot_battle_beats.* |

## 2. Shared interfaces (names are FINAL; R and E build them in phase 1, B integrates in phase 2)
### 2.1 R: rigs (2D TubbyRig and 3D Tubby3D/Legend3D, same names where it makes sense)
- `play_attack(crit: bool = false) -> float` (2D: wind-up back 10 px + squash 0.92 Y in 0.12 s -> dash 40 px in
  0.08 s ease-in; returns the seconds until the impact moment; the caller holds the hitstop and then calls
  `finish_attack()` -> return 0.25 s ease-out back). 3D attack movement stays in B's choreography.
- `play_hit(from_dir: float) -> void`: white flash 0.08 s (2D via the fixed shader, 3D via the existing glow/flash),
  knockback 18 px (3D: proportional) in 0.06 s, back in 0.2 s, «hurt» face.
- `play_ko() -> float`: ko face -> tilt 20 deg + drop 30 px -> dissolve 0.5 s with little stars; returns the total time.
- `play_enter(from_dir: float) -> float`: slides in from the side in 0.35 s with a jump and a landing squash; returns
  the duration.
- `play_happy(jumps: int = 2) -> void` (exists; jumps).
- `set_status_look(status_id: String) -> void` ("" = none, "burn" warm tint + sparks, "freeze" blue tint + idle stop,
  "stun" stars over the head, "curse" purple smoke; 3D: reuse the existing status loops, add the tint if missing).
- `look_at_point(global_pos: Vector2) -> void` for the 2D rig (pupils 2-3 px toward the point); 3D: in battle the
  fighters look at the opponent.
### 2.2 E: FXManager / UiFx / TopBar
- `FXManager.pop_number(anchor: Callable, text: String, kind: String, big: bool = false) -> void` — anchor returns the
  CURRENT screen point (re-read every frame, so numbers follow the moving 3D camera); kind: "damage", "crit", "heal",
  "miss", "effective", "weak", "status". Pop 1.5 -> 1.0 in 0.15 s, rise 60 px with a small random X; labels
  «Крит!», «Эффективно!» (x2), «Слабо…» (x0.5), «Промах»; consecutive numbers never overlap; readable over the white
  hit flash (dark outline + shadow).
- `FXManager.add_trauma(amount: float) -> void`, `FXManager.set_shake_target(wrapper: Control) -> void`: trauma 0..1,
  offset = max_offset * trauma^2 * noise(t), decay ~1.5/s, Settings.shake_scale() applied; the wrapper is a plain
  Control whose parent is NOT a container (B builds it).
- `FXManager.play_mega_cutin(from_side: String, p: Dictionary, title: String, col: Color) -> void` (await it; queue,
  no overlap): background dims to 50 %, a slanted stripe in the passive colour slides in from the owner's side in
  0.2 s with the legend's art (supreme legends) or a big portrait (Portraits), plus the title; holds 0.8 s; slides out.
  mouse_filter IGNORE everywhere.
- `FXManager.burst_element(pos: Vector2, element_id: int, amount: int = -1) -> void`: soft generated textures (blurred
  circle, star, spark via Image, cached), color_ramp to transparent, scale curve; presets for the 10 elements (fire
  sparks up, water drops with gravity, flora leaves on a spiral, lightning zigzags, ice shards, wind arcs, earth
  pebbles, light rays, shadow smoke, cosmos stars); pooled nodes; counts via GraphicsQuality.particle_count().
  The old `burst()` stays as a plain soft burst using the same textures.
- `UiFx.fly_custard(from_global: Vector2, amount: int) -> void`: a few custard cups fly along an arc to the top bar
  counter; the counter counts up over 0.5 s with an icon pulse when they land. Without a flight, custard changes
  count over 0.5 s too.

## 3. Tasks
### R (phase 1, then support)
R1 2D idle with inertia: body bob(t), head bob(t - 0.12), ears + antenna bob(t - 0.22), tail bob(t - 0.3); breathing
  scale Y 0.97..1.03, X opposite. R2 2D antenna on a damped spring (stiffness ~180, damping ~12) reacting to head
  motion, dash and hit; 3D: check the antenna spring reacts to dash/hit too. R3 gaze: 2D pupils 2-3 px toward the
  target (battle: the opponent; Home: the mouse); 3D battle fighters look at the opponent. R4 random phase only when
  the node is created (2D and 3D). R5 fix hit_flash.gdshader (texture x COLOR, then
  `COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, flash_amount)`; the glitch keeps working). R6 2.1 API in 2D and 3D
  (play_attack 2D beats, play_hit, play_ko, play_enter, play_happy jumps, set_status_look, look_at_point). R7 make
  Tubby3D/Legend3D setup() safe when called twice in one frame (no freed mesh still drawn). R8 verify the reveal
  against spec line 177 (parents approach, heart/DNA, capsule wobbles 3 times stronger for rare, rarity glow,
  legendary/supreme rays + full-screen flash, opens, creature plays happy, card; supreme art with holo); fix gaps.
R checks: test_stage4_rig (phase kept across setup, spring settles, gaze offset clamp, API durations), smoke_5_3d,
  shot_3d, shot_reveal, new shot_rig2d (2D frames: idle phases at 4 times, antenna after a hit, gaze left/right,
  hurt, ko sequence, enter, happy, 4 status looks, day + night). Report «PHASE 1 DONE» with the final API.
### E (phase 1, then support)
E1 HP plates: smooth decrease 0.35 s + a light ghost bar that catches up after 0.4 s; green > 50 %, yellow > 25 %,
  red below with a light pulse < 25 %; heal = green flash and a smooth rise. E2-E5 the 2.2 API (numbers, trauma shake,
  mega cut-in, element particles). E6 custard: count-up 0.5 s + pulse; flights from the battle result reward and the
  release refund on Home (`UiFx.fly_custard`); after a successful mutation the Home hero plays happy.
E checks: test_stage4_fx (number stacking never overlaps, trauma decay + shake_scale, cut-in queue order, presets
  for all 10 elements, pool reuse), new shot_fx2d (HP ghost sequence, every number kind incl. over a white flash,
  stacked numbers, cut-in frames from both sides incl. a legend art, 10 element bursts, coin flight frames, day +
  night, compact), smoke_8_ui. Report «PHASE 1 DONE» with the final API.
### B (phase 1 now; phase 2 after the orchestrator relays R and E «PHASE 1 DONE»)
Phase 1 (no R/E dependency): B1 3D attack beats to the spec (wind-up, dash, hitstop 70 ms / crit 120 ms, return
  0.25 s ease-out back; magic skills: projectile or beam in the element colour with an outline instead of the dash —
  check vfx_skills covers every element). B2 3D hit reaction timing (flash 0.08 s, knockback 0.06 s / back 0.2 s).
  B3 build the shake wrapper: stage container (container child) -> plain Control wrapper -> stage contents, so
  offsets never fight the VBox. B4 edge reserves no longer look as big as the active fighters (scale / place them
  back; keep the platforms consistent; check shots). B5 victory happy (exists) + level-up: the fighter who levels up
  plays happy with an extra jump while it is still on screen.
Phase 2: switch the battle to R's 2D rig API (2D beats with the hitstop in between, KO -> next fighter play_enter in
  both modes, set_status_look, look_at_point) and E's API (pop_number with the right kind from the events — crit,
  effective, weak, miss, heal, status — anchored to `_anchor_pos(side)`; add_trauma proportional to the HP fraction
  lost instead of fx.shake; play_mega_cutin awaited instead of show_mega_seal "crown"; burst_element for 2D hits).
  Keep pause/back/surrender/tab-switch safety (smoke_11_pause, smoke_1_main tab switch mid-battle).
B checks: test_stage4_battle (beat durations scale with time_scale, hitstop 70/120, enter after KO), smoke_6, smoke_7,
  smoke_11_pause, smoke_1_main, test_balance unchanged (64 % / 61 %), shots incl. new shot_battle_beats (frame
  sequences in 3D and 2D: wind-up, dash, impact, return, magic projectile, hit reaction, KO + enter, mega cut-in,
  numbers following the camera).

## 4. Report (each agent)
What changed (file:line), API delivered, how you verified (exact check.ps1 commands + results), PNGs you read, open
issues, anything needed outside your files. End with RESULT: PASS or RESULT: FAIL. Do NOT commit.
