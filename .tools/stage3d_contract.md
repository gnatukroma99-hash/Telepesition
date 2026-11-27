# Stage 3D-1 contract — 3D creatures (2.5D like Honkai: Star Rail) — orchestrator-owned
User decisions: 2.5D = 3D cel-shaded creatures + 3D stages, UI stays 2D. Models built in Blender (MCP / script).
Keep the founders' design: shapes, colours, antennas, belly TV screens (spec rule: don't change characters).
The 2D rig (scripts/tubby_rig.gd) stays as the fallback «Классика 2D». Godot 4.3, GL Compatibility (phones!).
Rules as always: explicit types, no 4.4+ features, Russian UI text, no emoji in new UI, no stubs/TODO,
gdlint 0, never gdformat, don't commit. Reference for every part/variant: scripts/tubby_rig.gd (_draw*).

## Style
Chibi toy proportions like the 2D rig: big round head (~45% of height) with a skin-coloured face oval
(Teletubby face), pointy cat-like ears with skin-coloured inner side, spiky hair fringe in "hair" colour,
egg-shaped body, short pill arms/legs, rounded TV screen on the belly, antenna on top of the head.
Cel shading (2 tones + soft rim) + dark outline #231338 (inverted hull) — like the 2D outlines.
Anime eyes are drawn by a FACE SHADER on a face patch (eye colour, pupils, highlights, blink, gaze,
expressions normal/happy/hurt/ko, spooky/starry variants) — no textures needed.

## 1. Kit — owner M (Blender): tools/blender/build_tubby_kit.py -> assets/models/tubby_kit.glb
- Reproducible Python generator: runs headless
  `"C:\Users\HomePC\AppData\Local\Programs\Blender\blender-5.2.3-windows-x64\blender.exe" --background
  --factory-startup --python tools/blender/build_tubby_kit.py -- <out.glb>` and also from Blender MCP.
  Put an empty `tools/.gdignore` so Godot skips tools/.
- Units: metres, character ~1.0 m tall standing on the ground (feet at y = 0). Front faces Blender -Y
  (= glTF/Godot +Z, towards the default camera). Apply transforms/modifiers on export; smooth normals.
- ONE hierarchy, ALL variant parts modelled IN PLACE (Godot hides what a creature doesn't use).
  Every object's ORIGIN = its joint/pivot (arms at shoulders, legs at hips, head at neck, each antenna at
  its base on top of the head, wings at the upper back ...). Object names are FIXED:
```
tubby                          (empty, origin at ground centre)
  body                         (origin ~ hips)
    screen                     (TV frame + bezel)
      screen_face              (flat surface of the TV, UV 0..1 over the visible screen)
    arm_l, arm_r               (origin at shoulders)
      mut_claws_l / mut_claws_r  (under the arms)
    leg_l, leg_r               (origin at hips)
    tail                       (the default tail/side piece the 2D rig draws, if any; origin at attach)
    mut_twin_tail, mut_tentacles, mut_crystal_spikes, mut_wings_bat, mut_custard_aura
    wings_cosmic, wings_bat_flame, wings_radiant, wings_emerald, wings_aurora   (origin upper back)
    cloak                      (origin at shoulders)
    head                       (origin at neck)
      face                     (patch on the front of the head, UV 0..1 = face area, for the face shader)
      hair                     (fringe/bangs)
      ears_0, ears_1, ears_2, ears_3          (pair per ear_type as the 2D rig draws them)
      ant_circle, ant_loop, ant_triangle, ant_dipstick, ant_curly, ant_arrow, ant_cross, ant_double,
      ant_star, ant_heart, ant_bolt, ant_moon, ant_crown, ant_twin           (origin at the base)
      hat, crown
      mut_horns, mut_halo_glitch, mut_eyes3, mut_pumpkin
  rune_ring                    (small ring around the body/feet for tier IV, origin at centre)
```
- Material SLOT names (Godot recolours by slot name; give them simple preview colours):
  fur, fur2, hair, skin, eye, screen, face, accent (element colour), dark (#231338-like details),
  gold, glow (emissive parts: halo, aura, runes). Use only these names.
- Phone budget: whole character with its typical visible parts <= 6k triangles; no textures, no
  animations in the glb (Godot animates procedurally).
- Show the look: Blender renders (EEVEE, front + 3/4) of the base character with a few variants into
  C:\Users\HomePC\telepuzishion\.tools\shots\kit_*.png.

## 2. Tubby3D — owner G1: scenes/tubby_3d.tscn + scripts/tubby_3d.gd + shaders
Skeleton with the public API already exists (orchestrator) — implement it, keep names/signatures:
```
class_name Tubby3D extends Node3D
func setup(p: Dictionary, p_scale: float = 1.0, p_facing: float = 1.0) -> void
    # instance the kit (PackedScene cached), show only this creature's parts (mapping derived from
    # tubby_rig.gd: ear_type, ant, tv, wings/tier, hat, muts (max 2), supreme extras), recolour by slot,
    # face/screen/pattern params; p_facing 1 = turned towards screen right, -1 = left; random idle phase
    # only once per node (no phase jump on re-setup)
func set_expression(e: String, dur: float = 0.8) -> void   # normal | happy | hurt | ko
func play_attack() -> void
func play_hit() -> void
func play_happy() -> void
func play_ko() -> void
func look_at_point(world_pos: Vector3) -> void   # eyes (face shader) + small head turn; clear_look()
func clear_look() -> void
func anchor_position(kind: String = "head") -> Vector3   # world position for FX: head | body | feet
func visible_parts() -> PackedStringArray        # names of the kit parts shown (tests use it)
```
- Shaders: shaders/toon.gdshader (albedo, 2-tone ramp, rim, flash_amount/flash_color for hits,
  tint for statuses, pattern id for "pat"), shaders/outline.gdshader (inverted hull, #231338, shared
  material), shaders/tubby_face.gdshader, shaders/tubby_screen.gdshader (classic, heart, wave,
  cracked_fire, aurora, cracked_red, galaxy). All must compile in GL Compatibility (check -WinFrames).
- Procedural animation (no per-frame allocations): idle bob with phase lag body / head (-0.12 s) /
  ears + antenna (-0.22) / tail (-0.3), breathing (body Y 0.97-1.03, X/Z inverse), blink, antenna on a
  damped spring (stiffness ~180, damping ~12) reacting to head motion and hits, gaze, expressions.

## 3. Settings + CreatureView + screens — owner G2
- scripts/settings.gd autoload `Settings` (after GameData in project.godot): ConfigFile
  `var settings_path: String = "user://settings.cfg"`, `var graphics_3d: bool = true`,
  `signal changed(key: String)`, `func set_graphics_3d(on: bool) -> void` (saves + emits), loads on start.
- scripts/creature_view.gd `class_name CreatureView extends SubViewportContainer` (stretch = true):
  own SubViewport (transparent_bg, own_world_3d), Camera3D, key DirectionalLight3D + ambient,
  a small round platform + soft blob shadow under the feet. 3D mode hosts scenes/tubby_3d.tscn,
  2D mode hosts the existing TubbyRig in the same viewport (follows Settings.graphics_3d, live switch).
  API: `show_creature(p: Dictionary, facing: float = 1.0) -> void`, `creature() -> Node` (Tubby3D or
  TubbyRig), `look_at_screen_point(global_pos: Vector2) -> void` (3D: projects into the viewport and
  calls look_at_point; 2D: no-op), `play(action: String) -> void` (attack | hit | happy | ko).
- main.gd: use CreatureView where screens show a creature now (Супердом hero, Лаборатория parents —
  turned towards each other, Высш. леги «Модель» mode). The arena keeps TubbyRig (3D battle = 3D-2).
  Супердом hero: eyes follow the mouse. Top bar: text button «3D» / «2D» toggling Settings.graphics_3d
  and re-rendering the current tab. Keep the names my smoke tests use (see stage 1 contract section 4).

## 4. Orchestrator checks
tests/test_tubby3d.gd (every founder/legend + random hybrids: parts by data, colours, no errors),
tests/test_settings.gd, smoke (screens in 3D and 2D, live toggle), windowed lineup screenshots for review.
