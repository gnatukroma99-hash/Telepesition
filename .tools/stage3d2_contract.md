# Stage 3D-2 contract — 3D battle stage (2.5D like Honkai: Star Rail) — orchestrator-owned
Goal: the arena battle is shown on a real 3D stage: Teletubby-land meadow, both teams on platforms, an HSR-like
camera that follows every action, a signature effect for every skill, statuses and KO visible on the models.
UI stays 2D on top (HP plates, log, skill buttons — their redesign is stage 3). 2D rig arena stays as the
fallback «Классика 2D» (Settings.graphics_3d), switchable live, even mid-battle.

Rules (all agents): Godot 4.3 (no 4.4+ API: no typed Dictionary[...], no @export_tool_button ...), GDScript with
explicit types, renderer GL Compatibility (phones, 60 FPS), Russian UI text, no emoji in new text, no stubs/TODO
left behind, gdlint 0 (C:\Users\HomePC\godot-tools\gdtoolkit-venv\Scripts\gdlint.exe), NEVER run gdformat, do not
commit, touch ONLY your own files (list per owner below). Never rename characters/lore. Headless runs must print
0 ERROR/WARNING lines (dummy renderer; see CreatureView._on_tree_exiting for the PrimitiveMesh teardown workaround).
Reference code: scripts/tubby_3d.gd (creature API), scripts/creature_view.gd (SubViewport pattern),
scripts/battle_arena.gd + scripts/battle_rules.gd (events), scripts/game_data.gd (ELEMENTS, SKILLS, STATUS_NAMES).
Skills (examples only): C:\Users\HomePC\godot-tools\skills\awesome-gamedev-agent-skills, ...\godotprompter.

## 1. World layout (metres; creature ~1.0 m tall at scale 1; +X right, +Z towards the camera, Y up)
- Battle area: flat circle r <= 4.5 m around the origin. Player team on the LEFT/front, enemies RIGHT/back, so on
  screen the player is bottom-left and the enemy upper-right (spec stage 3).
- Slots (feet positions = platform tops): active fighter = slot 0, reserves = slots 1, 2.
  PL: (-1.55, 0, 0.65), (-2.85, 0, 0.05), (-2.75, 0, 1.45)
  EN: ( 1.55, 0, -0.65), ( 2.85, 0, -1.35), ( 2.95, 0, 0.0)
  Active scale 1.0, reserve scale 0.82. Every fighter faces the opposing active slot, turned ~25° towards the
  camera so faces stay readable (Tubby3D.setup already adds rotation.y = 20°·facing — compensate).
- Overview camera (tune by screenshots): pos ~(0, 1.75, 5.7), look at ~(0, 0.55, -0.1), fov ~38. The stage
  viewport is wide (~1240 x 420, aspect ~3:1). Player active bottom-left, enemy active upper-right, all six visible.
- Lore landmarks far away: Супердом (grass dome house) back-left, windmill back-right, rolling hills around.

## 2. Owner E (Blender): tools/blender/build_arena_kit.py -> assets/models/arena_kit.glb
Same pipeline as tools/blender/build_tubby_kit.py (read it first): reproducible generator, headless
`"C:\Users\HomePC\AppData\Local\Programs\Blender\blender-5.2.3-windows-x64\blender.exe" --background --factory-startup
--python tools/blender/build_arena_kit.py -- C:\Users\HomePC\telepuzishion\assets\models\arena_kit.glb`, also runs
from Blender MCP without wiping prefs. Y-up glTF, metres, transforms applied, smooth normals where round, no
textures, no animations. Everything placed IN ITS FINAL WORLD POSITION (Godot instantiates the scene once).
Object names FIXED (S recolours by material slot and animates named nodes):
```
arena                     (empty at origin)
  ground                  meadow disc r~16 m, flat (+-2 cm) for r <= 4.6 m, gentle undulation outside; grass + grass2 patches
  battle_ring             thin rune circle on the ground r~3.7 m (1 cm above ground), slot rune
  platform_pl_0 .. platform_pl_2, platform_en_0 .. platform_en_2
                          round pads at the slot positions of §1 (origin = TOP centre = where feet stand;
                          active r 0.62, reserves r 0.50, height ~0.12, top at y = 0.12 -> creatures stand at y 0.12),
                          slots stone (body) + rune (inset glowing ring on the top)
  hills_far               ring of soft rolling hills r 12..32 m, 2..7 m high, LOW in front of the camera (+Z side)
  superdome               Супердом: grass-covered dome house half in a hill (~(-9, 0, -15)), round windows, round door;
                          slots grass, dome_trim, window (emissive at night), metal, dark
  windmill                the Teletubby pinwheel windmill on a hill (~(10, 0, -17)); slots stone, metal
    windmill_rotor        pinwheel blades, origin at the hub, spins around its local Z; slots petal, petal2, gold
  speaker                 the periscope "voice trumpet" sticking out of the ground near the ring edge (back-left); metal, dark
  crystals                4 element crystal clusters on the back half of the ring edge (r~4.3 m); slot crystal
  flowers                 big cartoon flowers around the edge, MERGED into 1-3 objects (draw calls!); petal, petal2, flower_center, leaf
  rocks                   a few rounded rocks merged; stone
  trees                   3-6 round "lollipop" trees on the hills, merged; leaf, wood
  cloud_0 .. cloud_4      puffy clouds high and far (y 9..16, behind the battle), slot cloud (S drifts them)
```
Material slot names (only these): grass, grass2, sand, stone, rune, crystal, dome_trim, window, metal, wood, leaf,
petal, petal2, flower_center, gold, cloud, dark. Give pleasant preview colours (Teletubby-land: bright green
grass, white/grey stone, pastel flowers). Budget: whole kit <= 18k triangles. Nothing may intrude into the
battle area (r <= 4.6) except ring, platforms and the low crystals/speaker at the edge.
Previews: EEVEE renders from the overview camera of §1 (+ one wide shot) into .tools/shots/arena_kit_*.png and
inspect them. Publish a FIRST simple version quickly (all names/slots/pivots right, simple shapes) so S can
integrate, then refine shapes. Run `.tools\check.ps1` (import must be 0 errors) before reporting.
Files: tools/blender/build_arena_kit.py, assets/models/arena_kit.glb (+ .import made by Godot), .tools/shots/arena_kit_*.png.

## 3. Owner S: the stage — scripts/battle_stage_3d.gd (+ battle_camera_3d.gd, battle_world_3d.gd,
##    shaders/arena_sky.gdshader, shaders/env_toon.gdshader, shaders/stage_vignette.gdshader)
The orchestrator wrote a working SKELETON of battle_stage_3d.gd with the FIXED public API below (tests and the
arena already use it). Replace the internals freely, keep names/signatures/semantics.
```
class_name BattleStage3D extends SubViewportContainer
var speed: float = 1.0                       # animation speed multiplier (stage-2 setting); every duration / speed
func setup_battle(pl_units: Array, en_units: Array, pi: int = 0, ei: int = 0) -> void
     # creature dicts (fighter["p"]); builds all fighters on slots (index < pi / < ei = already fainted -> not shown),
     # tints the world by the enemy active element, starts the intro shot. May be called again (full rebuild).
func intro_time() -> float                   # remaining intro seconds (0 when finished/cut)
func set_active(side: String, idx: int) -> float     # fighter idx leaps from its reserve slot to slot 0
func play_attack(actor: String, skill: Dictionary, outcome: String, crit: bool = false, big: bool = false) -> float
     # outcome "hit" | "miss" | "dodge" | "absorb". Starts the WHOLE choreography (camera, lunge or cast, skill
     # effect, impact reaction, hit-stop, return). Returns seconds from now until the IMPACT moment.
func impact_recover_time() -> float          # seconds from the impact until the action is visually done
func play_heal(side: String, from_skill: bool) -> float
func play_drain(to_side: String) -> float    # life motes from the other active fighter to to_side
func play_thorns(side: String) -> float      # side = attacker hurt by thorns
func play_skip(side: String, reason: String) -> float   # "freeze" | "stun"
func play_dot(side: String, status_id: String) -> float
func play_regen(side: String) -> float
func play_revive(side: String) -> float
func play_break(side: String) -> float
func play_status_applied(side: String, status_id: String) -> float
func set_status_visual(side: String, status_id: String) -> void  # persistent look of side's ACTIVE fighter, "" = none; idempotent
func play_mega(side: String, mega_id: String, col: Color) -> float  # aura burst + camera beat (2D banner stays in FXManager)
func play_ko(side: String) -> float          # KO face, tilt + sink, dissolve with stars
func play_victory(side: String) -> float     # winners cheer, camera orbit (arena does not wait for it)
func screen_point(side: String, anchor: String = "head") -> Vector2  # GLOBAL canvas pos of the active fighter anchor
func add_trauma(amount: float) -> void       # camera shake 0..1
func active_fighter(side: String) -> Tubby3D
func fighter_count(side: String) -> int      # fighters still shown for side (not fainted)
func camera_shot() -> String                 # "intro"|"overview"|"attack_pl"|"attack_en"|"impact"|"ko"|"swap"|"victory"
```
Robustness (tested): the arena NEVER awaits stage coroutines — it waits the returned durations on its own timers.
Sequence everything with tweens/timers owned by the stage; after any internal `await` re-check
`is_inside_tree()`. A new play_* call may interrupt the previous shot (and cuts the intro). The stage can be freed
at any moment (tab switch, 3D/2D toggle) -> no errors, Engine.time_scale restored to 1.0 (also in _exit_tree).
World (battle_world_3d.gd): instance arena_kit.glb (push_warning once + a plain ground disc if it fails to load),
materials by slot: env_toon.gdshader = 2-tone cel + soft rim, NO outline, distance tint towards the horizon colour
(cheap fake fog; no Environment fog/glow/SSAO — Compatibility). Rune/crystal = emissive in the ENEMY element
colour (GameData.ELEMENTS[e1].c); platforms' rune ring = own team's active element. Sky: arena_sky.gdshader (sky
shader or inverted sphere, cheap): day gradient + sun, night violet + stars + moon (GameData.night_mode, follow it
live with a 0.5 s blend), horizon tinted 25-35 % by the enemy element. Clouds drift, windmill_rotor spins. Blob
shadows under fighters (no real-time shadows). Light: one DirectionalLight3D + ambient colour, warm by day, cool at night.
Vignette: 2D overlay (stage_vignette.gdshader) on the container, mouse_filter IGNORE.
Camera (battle_camera_3d.gd): shots with smooth blends (cubic), idle drift (tiny breathing sway), trauma shake
(offset = max * trauma² * noise(t), decay ~1.5/s, Settings.get_value("reduce_shake", false) -> x0.35), generic
`play_shot(keys: Array)` of {pos, look, fov, dur} keyframes (3D-3 ult cutscenes will reuse it). Shots: intro sweep
from the enemy team to the player team (~1.4 s) -> overview; attack_pl = over the player's shoulder looking at the
enemy; attack_en = over the enemy's shoulder looking at the player; impact = quick push towards the target +
trauma by damage size; ko = slow push-in on the fainted; swap = frame the newcomer landing; victory = slow orbit
around the winners.
Choreography (x 1/speed; start values from spec stage 4, tune by eye):
- skill k "p" (hoof, dash, fire_hit, wind_hit, earth_hit): windup 0.14 s (lean back, squash 0.92) -> dash to
  ~0.75 m in front of the target 0.16 s ease-in with vfx.dash_trail (dash/wind faster) -> IMPACT -> hit-stop 70 ms
  (crit 120 ms) via Engine.time_scale = 0.05 restored by a real-time timer -> hold 0.08 -> jump back 0.28 s ease-out back.
- skill k "m" (water, leaf, bolt, ice, light, shadow, star): Tubby3D.play_cast + vfx.charge 0.30 s ->
  vfx.skill_effect travel 0.25-0.35 s -> IMPACT -> hit-stop -> recover.
- miss: the effect flies past / lands beside, target unhurt; dodge: target blinks sideways (0.25 m) and back;
  absorb (m_eclipse): vfx.shield on the target, no hurt reaction.
- IMPACT (hit): vfx.impact(strength 1, crit or big -> 2), target play_hit + knock-back 0.15 m, camera impact shot +
  trauma (0.25 .. 0.6 by crit/big). Reserves of the target's team flinch, the attacker's reserves cheer on crits.
- heal: sparkles + Tubby3D.set_glow pulse; ko: play_ko -> 0.35 s -> vfx.ko_stars + play_dissolve(0.5) -> hidden;
  set_active: newcomer jumps (arc 0.45 s) from its reserve platform to slot 0, vfx.landing_dust, small trauma.
- statuses on the active fighter (set_status_visual): burn = vfx loop sparks + warm tint, freeze = blue tint +
  Tubby3D.set_idle_paused(true) + frost loop, stun = stars orbiting the head, curse = purple smoke loop.
- victory: winners play_happy (2-3 hops, staggered), vfx.confetti, camera victory orbit.
Fighters look at the opponent (Tubby3D.look_at_point), reserves look at the action.
Files: scripts/battle_stage_3d.gd, scripts/battle_camera_3d.gd, scripts/battle_world_3d.gd,
shaders/arena_sky.gdshader, shaders/env_toon.gdshader, shaders/stage_vignette.gdshader.

## 4. Owner V: effects — scripts/battle_vfx_3d.gd (+ shaders/vfx_*.gdshader) and Tubby3D additions
The orchestrator wrote a SKELETON of battle_vfx_3d.gd (API below, trivial bodies) and minimal Tubby3D additions.
Implement for real, keep names/signatures. World-space positions; pool nodes (no per-hit allocations after warm-up);
CPUParticles3D (GL Compatibility; no GPUParticles), additive billboard quads/ribbons with own shaders, soft
textures generated in code once (Image: soft circle, 4-point star, spark streak, leaf, shard, ring, smoke puff) and
cached in static vars. Every particle: colour ramp to transparent + scale curve shrinking. <= ~400 live particles
in the worst moment; <= 1 pooled OmniLight3D flash for big impacts.
```
class_name BattleVFX3D extends Node3D
func charge(pos: Vector3, element: int, dur: float) -> void            # gathering glow before a magic skill
func skill_effect(skill_id: String, element: int, from_pos: Vector3, to_pos: Vector3, travel: float) -> void
func dash_trail(node: Node3D, element: int, dur: float) -> void         # trail following a lunging fighter
func impact(pos: Vector3, element: int, strength: int) -> void          # 0 small, 1 normal, 2 big (crit / x2)
func shield(pos: Vector3, col: Color) -> void                           # absorbed hit
func heal(pos: Vector3) -> void
func drain(from_pos: Vector3, to_pos: Vector3, dur: float) -> void
func status_burst(pos: Vector3, status_id: String) -> void
func status_loop(target: Node3D, status_id: String) -> Node3D           # persistent, follows target; returns a handle
func stop_loop(handle: Node3D) -> void
func debuff(pos: Vector3) -> void                                       # defence break: arrows down
func revive(pos: Vector3) -> void
func ko_stars(pos: Vector3) -> void
func landing_dust(pos: Vector3) -> void
func mega_aura(pos: Vector3, col: Color) -> void
func confetti(pos: Vector3) -> void
func active_count() -> int                                              # live effect nodes (tests / budget)
```
Element -1 = neutral (white-gold). Impact presets per element (spec stage 4): fire sparks up, water drops with
gravity, flora leaves on a spiral, bolt zigzags, ice shards, wind arcs, earth pebbles, light rays, shadow smoke,
cosmos stars. Signature skill_effect per skill id (GameData.SKILLS):
hoof = stomp shock ring at the target; dash = speed lines; fire_hit «Огненный самокат» = fire trail along the
ground + flame burst; water_hit «Волна Супердома» = a wave rolling from attacker to target + splash; leaf_hit «Вихрь
клевера» = clover-leaf vortex around the target; bolt_hit «Разряд антенны» = zigzag lightning from the attacker's
antenna to the target; ice_hit «Буран Йети» = blizzard volley of snow + ice shards; wind_hit «Стрела ветра» = wind
arrow with arcs; earth_hit «Обвал Кейва» = rocks falling on the target; light_hit «Луч фонарика» = straight beam from
the attacker's belly screen; shadow_hit «Шёпот Тени» = dark tendrils/smoke rising under the target; star_hit
«Сверхновая» = a star gathers above the target and explodes (big flash). Unknown id -> element default projectile.
Tubby3D additions in scripts/tubby_3d.gd (+ a `dissolve` uniform in toon/tubby_face/tubby_screen/outline shaders;
noise edge with a glowing rim; keep everything else intact, tests/test_tubby3d.gd must stay green):
```
func play_cast(dur: float = 0.3) -> void      # charge pose: lean back, arms up, glow, back to rest
func play_dissolve(dur: float = 0.5) -> void  # fade out with noise, then hidden
func reset_dissolve() -> void                 # fully visible again (setup() also resets)
func set_idle_paused(on: bool) -> void        # freeze: idle bob/breath/blink/antenna stop; actions still work
func set_glow(amount: float) -> void          # 0..1 emission boost of the whole creature
```
Showcase for review: windowed scene .tools/smoke/shot_vfx.gd/.tscn (yours) that fires every skill effect, impact
preset and status loop in a row and saves screenshots .tools/shots/vfx_*.png; inspect them.
Files: scripts/battle_vfx_3d.gd, shaders/vfx_*.gdshader, scripts/tubby_3d.gd (additions), shaders/toon.gdshader,
shaders/tubby_face.gdshader, shaders/tubby_screen.gdshader, shaders/outline.gdshader (dissolve only),
.tools/smoke/shot_vfx.*.

## 5. Owner A: integration — scripts/battle_arena.gd only
- Mode by Settings.graphics_3d. 3D: BattleStage3D as the FIRST child of `stage` (full rect, mouse_filter
  IGNORE), HUD labels/bars above it; no TubbyRig nodes. 2D: today's background + rigs (fallback, unchanged look).
- Live switch: listen to Settings.changed("graphics_3d") -> rebuild the visuals of the running battle (free the
  3D stage or the rigs, build the other, refresh); battle state, busy/over and battle_finished are NOT affected
  (exactly one emit per battle). The orchestrator already made main._toggle_graphics skip re-rendering the arena.
- Stage height ~52 % of the window height, clamped 340..520 px, updated on resize (spec stage 3: not a fixed 340).
- HP plates next to their fighters in BOTH modes: player plate bottom-LEFT, enemy plate top-RIGHT (carry-over bug:
  the enemy name hung above the player's fighter). Keep the label/bar nodes and their names.
- Event mapping in 3D (sides via actor/target/who exactly like _event_rig does today; the skill dict of the actor
  = pl["skills"][idx] / en["skills"][e_idx] of this turn):
  hit -> d = play_attack(actor, skill, "hit", crit, big) ; wait d ; numbers at screen_point(target) ; wait impact_recover_time()
  miss / dodge -> play_attack(actor, skill, "miss"/"dodge") ; wait d ; «ПРОМАХ»/«УКЛОН» ; wait recover
  mega m_eclipse (absorb) -> play_attack(actor, skill, "absorb") + seal ; heal after hit / vamp -> play_heal(side, false)
  heal from a support skill -> play_heal(actor, true) ; drain -> play_drain(actor) ; thorns -> play_thorns(actor)
  skip -> play_skip ; dot -> play_dot ; regen -> play_regen ; revive -> play_revive ; break -> play_break ;
  status -> play_status_applied ; other megas -> play_mega(owner side, id, MEGA_COLORS) + fx.show_mega_seal ;
  after every event _refresh_stage() also calls set_status_visual for both active fighters.
- KO / swap / end: after the turn's events, for each side whose active fighter has hp <= 0: play_ko and wait
  (2D: set_expression("ko") + 0.45 s). Then swap events -> set_active(side, new idx) and wait. Battle end ->
  play_victory(winner side) without waiting (2D: winner play_happy), battle_finished emitted as today.
- 2D FX in 3D mode: numbers/labels via fx.pop_text at stage.screen_point(...); no 2D bursts and no fx.shake in 3D
  (3D effects + camera trauma replace them). 2D mode keeps today's behaviour.
- Keep for smoke tests: busy, over, pl_team, en_team, pi, ei, pl_hp_lbl, en_hp_lbl, last_result, trial_index,
  is_practice, stage (Control), fx, _on_player_skill, _refresh_stage, start_battle(...), battle_finished. Do not
  block input during the intro (a tap cuts it). Texts unchanged.
Files: scripts/battle_arena.gd.

## 6. Verification
`powershell -NoProfile -ExecutionPolicy Bypass -File .tools\check.ps1 -Frames 300 -WinFrames 120 -Smoke -Tests -Lint`
(+ `-Shots -ShotFilter shot_vfx` for your own windowed screenshot scene only; `-Smoke -Scenes smoke_6_battle3d.tscn`
for one smoke scene). Shot scenes follow .tools/smoke/shot_3d.gd (extends res://__smoke/smoke_base.gd, reads
`--shots=<dir>`, saves PNGs there). Orchestrator tests that
must pass: tests/test_battle_stage3d.gd (API, layout, durations, interruption/free safety, time scale),
.tools/smoke/smoke_6_battle3d (full battles in 3D, live 3D<->2D toggle mid-battle, tab switch mid-battle, legends
practice, trial), .tools/smoke/shot_battle3d (overview day/night, attack, magic mid-flight, impact, KO + swap,
victory, element tints, 2D fallback) + all existing tests/smoke. Report: what you did, files, how you verified,
risks — and RESULT: PASS/FAIL.
