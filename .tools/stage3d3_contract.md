# Stage 3D-3 contract — «Высшие легенды», PREMIUM — orchestrator-owned
User: «для высш лег моделки эффекты и все должно быть совсем на другом уровне и их атаки это целые кат сцены как
в honkai star rail», «это должно быть совсем премиум». Decisions: bespoke premium Blender models with a skeleton
for the 5 legends (<= 20k tris each); HSR-like ULTIMATE on an ENERGY gauge (~every 3 turns) = full 5-8 s cutscene
(camera choreography, VFX, the legend's art splash, slow-mo, flashes), tap to skip; legends' normal attacks = short
cinematics 1.5-2.5 s. Ordinary creatures stay on the modular kit (Tubby3D).
Rules (all agents): as in .tools/stage3d2_contract.md — Godot 4.3 API only (no typed Dictionary[...]), explicit
types, GL Compatibility (phones, 60 FPS), Russian UI text, no emoji, no stubs/TODO left behind, gdlint 0 with NO
new `gdlint: disable`, NEVER gdformat, do not commit, touch only your files, headless runs print 0 ERROR/WARNING.
Quality bar: premium mobile gacha (Honkai: Star Rail / Genshin), but our cute Teletubby-anime style. Iterate on
screenshots until it really looks premium — the user judges by the look.

## 0. The five legends — the ARTS are canon (assets/art/<slug>.jpg): match silhouette, colours, outfit, mood
| key | slug | name | look (from the art) |
|---|---|---|---|
| 8_9_4 | astral_winky | Астрал-Винки Затмение | violet plush fur, long wavy lavender->cyan hair, triangle antenna, glitch halo ring with runes, big feathered cosmic wings (cyan->violet, star specks), 4 black tentacles from the back, dark-blue royal cape with gold trim + clasp, galaxy spiral belly screen, black-sclera eyes with cyan star pupils, paw pads, floats |
| 0_8_4 | inferno_po | Инферно-По Кошмар | crimson fur with black patches/gloves/boots, long fiery orange-red hair, glowing red ring antenna, curved demon horns, bat wings with flame pattern, white mummy bandages around torso/legs, black high-collar ragged cape, cracked fire belly screen, black-sclera red eyes, fang smirk, floating jack-o'-lantern companion, flame-tipped tail |
| 0_3_4 | solar_po | Солар-По Сверхновая | golden fur fading to pink limbs with star sparkles, long wavy pink-gold hair, star-loop antenna + small gold crown above, radiant feathered wings (gold->pink), crimson cape with gold star clasp, glowing heart belly screen, starry golden eyes, floating pink custard drops, soft rune ring, floats |
| 2_6_4 | cave_dipsy | Кейв-Дипси Титан | broad heavy titan: green fur with brown spots, long green hair with red streaks, cow-print top hat with horns, glowing green cross antenna, torn glowing green/black wings, purple tattered cape with gold trim, gold chain necklace, cracked red glitch belly screen, glowing red claws (hands + feet), violet glowing eyes, menacing grin, wide crouched stance |
| 4_7_4 | cryo_walten | Крио-Уолтен Аврора | icy white fur with cyan limbs, very long flowing white hair, twin heart-curl antenna, floating ice crown, third-eye gem on the forehead, ice crystal spikes on the shoulders, aurora feathered wings (cyan->lilac), white cape with gold trim + high collar, aurora belly screen, cyan starry eyes, fluffy tail, calm noble pose, floats |

## 1. Owner R (Blender): shared base — tools/blender/legend_base.py -> assets/models/legends/legend_base.glb
- A Python MODULE imported by every legend script (`sys.path.insert(0, <tools/blender>)`): base body, armature,
  weighting utils, animation library, material slots, vertex-colour masks, export, preview renders (contact sheets).
  Headless + Blender-MCP safe like tools/blender/build_tubby_kit.py (read it).
- Proportions: premium chibi-elegant, taller and slimmer than founders: ~1.30 m to the head crown (without antenna/
  hair/crown), head ~38 % of height, longer limbs, round paw hands/feet with pads, egg torso with a belly screen
  frame. Front = glTF +Z (Blender -Y), feet at y = 0, origin at ground centre, transforms applied.
- ONE armature object "rig"; bone names EXACT (base set; legend scripts may ADD bones, never rename/remove):
  root, hips, spine, chest, neck, head, ear_l, ear_r, ant_1, ant_2,
  shoulder_l, arm_l, forearm_l, hand_l, shoulder_r, arm_r, forearm_r, hand_r,
  thigh_l, shin_l, foot_l, thigh_r, shin_r, foot_r, tail_1, tail_2, tail_3,
  hair_f_1, hair_f_2, hair_l_1, hair_l_2, hair_l_3, hair_r_1, hair_r_2, hair_r_3, hair_b_1, hair_b_2, hair_b_3, hair_b_4,
  cape_l_1..3, cape_c_1..3, cape_r_1..3, wing_l_1..3, wing_r_1..3, screen, fx_hand_l, fx_hand_r, fx_head.
  Chains (hair_*, cape_*, wing_*, tail_*, ant_*) point along the chain (bone +Y towards the child) — Godot runs
  spring physics on them.
- Meshes, all skinned to "rig" (<= 4 influences, smooth joints, gradient weights along chains): "body", "face"
  (face patch, UV 0..1 over the face area like the kit, 100 % head), "screen_face" (UV 0..1), "screen_frame", plus
  bespoke parts. Vertex colour attribute "Col" (exported as COLOR_0) = masks: R = 2nd-colour mix (hair tips, limb
  gradients, wing gradients), G = sparkle/emissive mask, B = extra crevice shadow, A = 1.
- Material slot names (only these): fur, fur2, hair, hair2, skin, pad, eye, face, screen, dark, gold, accent, glow,
  cape, cape2, wing, wing2, membrane, bandage, metal, crystal, pumpkin, claw, halo.
- Animation library = Blender actions, 30 fps, exported as glTF animations with EXACT names: idle (loop 2.4 s,
  first pose == last), intro (1.2 s signature entrance), attack (0.9 s: anticipation -> paw strike ->
  follow-through), cast (1.0 s: gather -> arms up -> release), hit (0.45 s), ko (0.9 s, slump/kneel), victory (1.6 s
  pose + hold), ult_charge (1.6 s power-up: arms spread, head up, rises), ult_release (1.2 s: huge release pose +
  hold), dash (0.3 s lunge pose). Anime timing: strong anticipation, overshoot, holds. Key only body bones (root..feet,
  head, ears); NOT hair/cape/wing/tail/antenna chains (procedural in Godot) except optional wing flaps in ult clips.
- Budget: base body <= 7k tris. Previews .tools/shots/legend_base_front.png, _3q.png, _poses.png (contact sheet of
  every clip's key poses). Publish a quick first version early (names/bones/clips right), then refine.

## 2. Owners L1..L5 (Blender, after R): tools/blender/legends/build_<slug>.py -> assets/models/legends/<slug>.glb
- Import legend_base; per-legend proportions (Cave-Dipsy broad/heavy, Cryo tall/noble, Astral/Solar/Cryo
  floating); model every bespoke part of §0 at premium quality: long sculpted hair (tapered curved clumps with
  volume, ombre via Col.R), wings (layered feathers or membranes), capes with folds + gold trim, accessories (halo,
  crowns, horns, top hat with cow print, pumpkin, bandages, claws, crystals, tentacles, chain, star clasp, custard
  drops...). Everything skinned to the rig (add bone chains for tentacles etc.); optional bespoke clip overrides
  (same names). <= 20k tris, <= 100 bones, no textures, slots by name.
- Previews: .tools/shots/legend_<slug>_front.png, _3q.png, _poses.png and _vs_art.png (render next to the art);
  compare with the art and iterate >= 3 times. check.ps1 import must be 0 errors.

## 3. Owner G (Godot): Legend3D — scripts/legend_3d.gd, scripts/legend_springs.gd, shaders/hair_toon.gdshader,
##    additive uniforms in shaders/toon|tubby_face|outline.gdshader (defaults = today's look), scripts/creature_view.gd
Skeleton exists (scripts/legend_3d.gd). Fixed API:
```
class_name Legend3D extends Tubby3D
static func model_path(p: Dictionary) -> String   # res://assets/models/legends/<slug>.glb if it exists, else ""
static func spawn(p: Dictionary) -> Tubby3D        # Legend3D for supremes with a model, else a Tubby3D (caller adds + setup)
func play_clip(clip: String, blend: float = 0.12, clip_speed: float = 1.0) -> float  # seconds; one-shots return to idle
func clip_length(clip: String) -> float
func set_wind(strength: float, dir: Vector3 = Vector3.BACK) -> void  # hair/cape/wings blown (power-up, cutscenes)
func set_eye_glow(amount: float) -> void
func bone_position(bone: String) -> Vector3        # world position of a rig bone (VFX anchors); falls back to anchors
func is_premium() -> bool
```
Inherited Tubby3D API must keep working on legends: setup, play_attack/hit/happy/ko/cast (-> clips + face
expressions), set_expression, look_at_point (neck/head bones + eye gaze), anchor_position (bones), play_dissolve,
reset_dissolve, set_glow, set_status_tint, set_idle_paused, visible_parts.
- Materials by slot: legend colours from GameData.SUPREME_LEGENDS + a per-slug palette (capes, wings ... as in the
  art); toon with Col masks (R -> 2nd colour, G -> sparkle emission, B -> shadow); hair_toon with an anime
  "angel ring" highlight band; skinned outline; face options for legends (lashes, star pupils, black sclera, fangs,
  glowing eyes, third eye) — every new uniform defaults to today's Tubby3D look.
- Motion: AnimationPlayer advanced manually in _process (deterministic order), then the procedural layer: spring
  chains (hair, cape, tail, antenna, wings, tentacles, companions) with gravity, inertia from movement, wind;
  head/eye look-at; blink; floating legends hover. No per-frame allocations; <= 3 legends at 60 FPS on phones.
- Factory used by the stage (owner C) and CreatureView (you): legends look premium in battle, Супердом,
  Лаборатория, Высш. леги. Until a <slug>.glb exists, use legend_base.glb with the legend's colours (so the whole
  pipeline works before the bespoke models land).
- Review scene .tools/smoke/shot_legends.gd: each legend front/3-4/close-up face + clip key poses.

## 4. Owner U (Godot): ultimate rules — scripts/battle_rules.gd, scripts/game_data.gd, tests/test_ults.gd
Skeleton exists: GameData.ULTS (designed by the orchestrator — tune numbers only for balance and report),
GameData.supreme_key(p), BattleRules.ULT_ACTION / ENERGY_* / ult_ready / ult_skill, fighters' "energy"/"ult".
- Energy (supremes only): start 50 (practice: 100 — start_battle passes practice), +25 after the fighter's own
  action (not for the ult itself), +15 when damaged by an attack, max 100 = ult ready.
- ULT_ACTION (= 100) as the skill index: valid only when ready (otherwise behaves as skill 0); acts before any
  skill; cannot miss, be dodged or absorbed; empties the energy; element = the most effective of ULTS.els vs the
  target; hits = ULTS.hits (each a "hit" event with "ult": true, "hit_index"), then status 100 % / heal % /
  defence break; passives like m_immortal still apply.
- Events: first {"type": "ult", "id", "name", "who": "a", "text"} then the hits and follow-ups.
- AI uses the ult when ready (trial bosses too); simulate_battle handles ults.
- Balance: tests/test_balance.gd must still pass (trials 35-70 % for an on-curve team) — report the new numbers.

## 5. Owner C (Godot): cutscenes — scripts/battle_stage_3d.gd (split it under 1000 lines and drop the temporary
##    max-file-lines disable), scripts/battle_cutscene_3d.gd, scripts/ult_cutin.gd, shaders/stage_post.gdshader,
##    scripts/battle_camera_3d.gd (additions)
Stage API additions (skeleton exists):
```
func play_ult(side: String, ult: Dictionary, hits: int) -> Dictionary  # {"hit_times": [s, ...], "end": s} from now
func skip_cutscene() -> void       # jump to the end state of the running cutscene (the arena shows the results)
func cutscene_active() -> bool
```
- Ultimate 5-8 s (x 1/speed), bespoke per legend: letterbox in + background dim/desaturate + slow-mo -> low-angle
  close-up, eye glow, wind in hair/cape, aura (ult_charge, vfx "charge") -> 2D cut-in (ult_cutin.gd: slanted panel
  with the legend's art, the ult name in big type, element streaks, speed lines; 0.9-1.2 s) -> wide dramatic shot
  (ult_release, vfx "release") -> impact: slow-mo 0.3, white flash, radial blur / chromatic split (stage_post),
  shockwave, trauma; hits at hit_times (vfx "hit") -> finale hold (vfx "finale"), letterbox out, overview.
- Legend normal attacks (actor is a Legend3D): 1.5-2.5 s mini-cinematic (close-up, attack/cast/dash clip, bigger
  effect, impact); play_attack keeps returning the impact delay.
- Legend entrance when it appears (battle start / swap): intro clip + aura + close-up within intro_time / set_active.
- Fighters via Legend3D.spawn (legends at ~1.12 scale). Robust as in 3D-2: arena never awaits, freeable any time,
  time scale restored, overlays removed on free/skip.

## 6. Owner V (Godot): ultimate effects — scripts/vfx_ults.gd (new), shaders/vfx_ult_*.gdshader, API in
##    scripts/battle_vfx_3d.gd (skeleton methods exist)
```
func ult_effect(ult_id: String, phase: String, caster: Node3D, target: Node3D, dur: float) -> void  # "charge"|"release"|"hit"|"finale"
func legend_aura(caster: Node3D, col: Color, dur: float) -> void
```
Bespoke per ult (GameData.ULTS ids): u_eclipse «Галактическое Затмение» (galaxy screen opens a black-hole eclipse,
void tentacles, star rain, eclipse corona), u_carnival «Кошмарный Карнавал» (pumpkin spirits circle and burst three
times, flame rain, bat swarm), u_supernova «Сердце Сверхновой» (heart screen charges a miniature sun, wings flare,
supernova blast with custard drops), u_army «Армия Ну-Ну» (green crystal minions burst from the ground in waves,
cave crystals erupt, quake ring), u_chrono «Хроно-Аврора» (time freezes: aurora ribbons, giant ice clock face, shatter
into crystals). Layered (core + glow + particles + rings), anticipation -> payoff; <= 600 live particles in an ult.
Showcase .tools/smoke/shot_ults_vfx.gd.

## 7. Owner A (Godot): arena — scripts/battle_arena.gd
- Ult button for the player's active legend: round portrait of the art with a radial energy gauge + the ult name;
  pulses/glows when ready, disabled otherwise; click/tap or key Q -> _on_player_skill(BattleRules.ULT_ACTION).
  Enemy legends: small energy gauge on their HP plate. Practice battles: legends start full.
- Flow: "ult" event -> 3D: r = stage.play_ult(side, ult, hits); at each hit time pop a bigger number at the target
  and apply display HP; wait r.end. 2D fallback: fx.show_mega_seal(ult name) + numbers. Skip: tap/click on the stage
  or Space during a cutscene -> stage.skip_cutscene(); the arena's skippable wait continues at once (remaining hits
  applied instantly). Keep every smoke name of 3D-2.

## 9. Graphics modes (user: «несколько режимов графики, чтобы на ПК можно было включить красивее»)
Settings.quality = "low" | "medium" | "high" | "ultra" (default: "medium" on phones, "high" on PC), plus the existing
«Классика 2D» (Settings.graphics_3d = false). scripts/graphics_quality.gd (orchestrator) is the single source of
the presets — read it, never hard-code levels. All Godot 4.3 Compatibility features (MSAA, 3D scaling, glow,
shadows, adjustments). Every 3D viewport/effect follows Settings.changed("quality") LIVE (no restart):
| | low | medium | high | ultra |
|---|---|---|---|---|
| MSAA / 3D scale | off / 0.75 | 2x / 1.0 | 4x / 1.0 | 4x / 1.5 (supersampling) |
| glow (bloom on emissive, runes, VFX, eyes) | - | - | soft | rich |
| sun shadows (fighters on the ground) | - (blobs) | - (blobs) | 2048 | 4096 soft |
| VFX density / ult post FX | 0.5 / off | 0.8 / light | 1.0 / full | 1.35 / full |
| springs (hair, capes, wings...) | main chains, 30 Hz | all | all | all + extra detail |
| world extras | - | - | grass tufts | dense grass + more flowers |
Owners: GraphicsQuality + Settings (orchestrator, done); top-bar «Графика» selector in scripts/main.gd (A; keep
the «3D»/«2D» toggle button as is for the smoke tests); stage/world/cutscene post + shadows/glow/grass (C); VFX
density (V); Legend3D springs + CreatureView viewports (G). Shaders' light() must use ATTENUATION so shadows show.

## 8. Verification
check.ps1 -Frames 300 -WinFrames 120 -Smoke -Tests -Lint (+ -Shots -ShotFilter <your shot scene>). Orchestrator
tests: tests/test_ults.gd (energy, readiness, ult events, never misses, AI), tests/test_legend3d.gd (factory, clips,
bones, tris, API on legends), tests/test_battle_stage3d.gd (+ play_ult/skip), .tools/smoke/smoke_7_ults (practice
ult + skip, trial boss ult, legends in every screen), .tools/smoke/shot_ults (each ult at key moments). Report:
what you did, files, verification, screenshots, risks, RESULT: PASS/FAIL.
