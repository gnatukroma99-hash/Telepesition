# Stage 5 contract — «Персонажи и арты» — orchestrator-owned
User spec: `.tools/spec_ru.txt` lines 178-187 (read them first). Goal: a readable silhouette at any size and a smaller
gap between the flat 2D rig and the painted Supreme Legend arts. KEEP the character design: shapes, founder colours,
antennas, screens. The spec was written for the 2D rig (`scripts/tubby_rig.gd` = the «2D» model mode in Settings);
the default mode is 3D (Tubby3D; Supreme Legends use the sculpted Legend3D). Tier rules apply to the 2D rig AND
Tubby3D (not Legend3D). Style: «коллекционные карточки в ночном небе», premium, cute; the phone is the main platform.

Rules (all agents): Godot 4.3 API only (no typed Dictionary[...], no @export_tool_button, no .uid reliance, no
`instance uniform` in canvas_item shaders — 4.3 supports it only in spatial shaders), explicit types
(`var x: float = d["k"]`, never `:=` from Dictionary/untyped Array), GL Compatibility (desktop and mobile), 60 FPS
on a mid phone (no nodes created per frame, pool/reuse, nothing heavy in _process/_draw, generated textures built
once and cached), Russian UI text, NO emoji, no technical words in UI, no stubs/TODO, gdlint 0 with NO new
`gdlint: disable`, NEVER gdformat, files < 1000 lines (split before you cross it; game_data.gd is a legacy exception:
put new code in new files), do not commit, touch ONLY your files (anything else: say it in your report), headless
runs print 0 ERROR/WARNING, never break saves (smoke_3_legacy, migration fixtures), keep every existing mechanic and
every stage 4 behaviour (inertia idle, antenna spring, gaze, hit flash, KO/enter, status looks, numbers, cut-ins).
Theme variations only (no add_theme_*_override for styles/sizes/fonts; DATA colours such as element/rarity colours
may be set in code). Readable text >= 16, touch targets >= 48 (>= 56 compact). Day + night, normal + compact
(`-- --ui-compact --ui-scale=1.5`), phone simulation `--phone`. Stage 7 rules stay: back closes one level, app pause
freezes the battle, safe area (UiWindow.safe_margins).
Verify with `.tools/check.ps1` (isolated temp copy; read its header; `-Scenes a,b`, `-ShotFilter a,b`). NEVER pipe
check.ps1 into `Select-Object -First N`: redirect to a file (`*> file`) and filter with Select-String. SHADER ERROR
shows only in windowed runs (-WinFrames / -Shots). Look at your PNGs and iterate until it looks premium.

## 0. What exists (read before changing)
- 2D rig: `scripts/tubby_rig.gd` (692) + `tubby_rig_draw.gd` (134) + `rig_overlay_2d.gd` (204). `_draw()` order:
  1 rune ring (tier >= 3 or rar >= 4; 82 px at tier IV / supreme, else 68), 2 tentacles, 3 wings (data "wings" !=
  "none", or wings_bat, or tier >= 3), 4 cape (tier >= 3 or supreme), 5 tail (+ twin_tail), 6 crystal spikes,
  7 legs + torso, 8 TV screen, 9 arms (+ claws), 10 antenna, 11 ears, 12 head/face/hair, 13 cow-print hat,
  14 front mutations (horns, eyes3, halo_glitch, pumpkin, custard_aura) + supreme crown. Fills are
  draw_colored_polygon (no AA), outlines hide the edges. Colours from data: fur, fur2, hair, eye, skin.
- 3D: `scripts/tubby_3d.gd` (780) + `tubby_3d_kit.gd` (269): toon materials "fur" (fur + fur2 pattern), "fur2",
  "hair", "skin"; parts incl. rune ring, crown, cloak, wings (cosmic / bat), mutations. Legend3D: not this stage.
- Data: `scripts/game_data.gd` `_build_hybrid()` (~line 1390): `fur = f1.fur.lerp(f2.fur, 0.35)` in RGB (red +
  green = brown), "fur2" = f2.fur, "hair" = f1.hair, "eye" = f2.eye, "skin" = f1.skin. These keys are STORED in the
  save (SAVE_VERSION 2, `_migrate_save()`), so old hybrids keep the brown unless migrated.
- Portraits: `ui/portrait_cache.gd` (autoload Portraits; in-memory cache keyed by visual data + size + mode; 2D bakes
  a TubbyRig, 3D a Tubby3D in a SubViewport; DEFAULT_SIZE 128). Every list (home cards, team slots, lab picker, prep,
  result, legend cards) already uses baked portraits: the spec item «Производительность» is DONE since stage 3 —
  keep it so (no live rigs in lists).
- Cards / holo: `shaders/holo_foil.gdshader` (15 lines, TIME-only wave). ONE ShaderMaterial made in
  `scripts/main.gd` (`holo_mat`) and handed to screens via `setup_shell` -> hero_panel, legend_card (legends grid),
  legend_detail (profile), reveal_overlay (legend reveal art), lab. `ui/legend_card.gd`: art on top, name + element
  chips + recipe BELOW the art. `ui/legend_detail.gd`: profile overlay. `ui/reveal_overlay.gd`: reveal modal (art
  square left, info right). `ui/fx/mega_cutin.gd`: slanted stripe with the art. No shared rarity frame exists.
- Arena: the 3D mode already has a horizon tinted by the enemy element + vignette (battle_world_3d.gd,
  battle_stage_3d.gd) -> keep. The 2D mode has no own background: `ui/battle/platform_2d.gd` draws a floor veil and
  platforms over the app sky gradient -> the spec item «Фон арены» is for the 2D mode.
- project.godot: rendering_method gl_compatibility (also mobile); no msaa_2d setting.

## 1. Shared, already written by the orchestrator (FINAL, tested in tests/test_stage5_look.gd; do not edit)
- `scripts/creature_look.gd` — `CreatureLook.details(p: Dictionary, small: bool = false) -> Dictionary`, the ONLY
  source of which extras a creature shows (2D rig AND Tubby3D must draw exactly this):
  "shine" (tier II+ / supreme: shiny screen), "back" ("none" | "wings" | "cloak"), "wing_key" (palette, "bat_flame"
  for the bat-wing mutation), "crown", "ring" (SMALL rune ring), "hat" (never under a crown), "muts" (visual
  mutations to draw), "glow" (legendary rarity rar >= 4 and supremes: soft additive glow), "large" (<= 3).
  Rules: II shine; III wings OR cloak (by uid parity; bat wings take that slot); IV crown + small ring, the free
  slot goes to a big mutation first, else the III back piece; supremes: crown + their wings + big mutations, ring
  if a slot is left; max 3 big details (crown, ring, back piece, big mutations); `small` (or data key
  `CreatureLook.SMALL_KEY` = "look_small") hides the ring and the cloak. `CreatureLook.SMALL_PORTRAIT_PX` = 120.
- `scripts/color_mix.gd` — `ColorMix.to_oklab / from_oklab / mix(a, b, t) / lighten(c, k) / darken(c, k) /
  chroma(c)`: perceptual blends. Never mix hues in raw RGB (`Color.lerp` between two different hues); shading a
  colour with `darkened()/lightened()` stays fine (the spec itself asks for `fur.darkened(0.18)`).
- Data keys (M writes, R and M read): hybrids get "fur" (body, head, arms, legs = parent A), NEW "fur_b" (ears and
  tail = parent B), "hair" (= parent B), "fur2" (screen accent etc. = parent B, as today), "skin" (A), "eye" (B).
  Readers use `data.get("fur_b", data["fur"])`, so founders, supremes and old data look exactly as before.

## 2. Owners
| owner | files (exclusive) |
|---|---|
| R 2D rig | scripts/tubby_rig.gd, scripts/tubby_rig_draw.gd, scripts/rig_overlay_2d.gd, new scripts/tubby_rig_*.gd (e.g. shading/glow helpers), new shaders/rig_*.gdshader if needed, project.godot (ONLY a `rendering/anti_aliasing/quality/msaa_2d` line if your test proves it works and is cheap), tests/test_stage4_rig.gd (only lines your change breaks), new tests/test_stage5_rig.gd, .tools/smoke/shot_rig2d.*, new .tools/smoke/shot_stage5_rig.* |
| M data + 3D + portraits + 2D arena backdrop | scripts/game_data.gd (palette call + migration only), new scripts/hybrid_palette.gd, scripts/tubby_3d.gd, scripts/tubby_3d_kit.gd, shaders/tubby_screen.gdshader / toon shaders (only what the shine or "fur_b" needs), ui/portrait_cache.gd, ui/battle/platform_2d.gd, ui/battle/battle_arena_view.gd (backdrop only), new ui/battle/arena_backdrop_2d.gd, new shaders/arena_backdrop_2d.gdshader, tests/test_save*.gd + tests/fixtures/* (new v2 fixture), tests/test_tubby3d.gd, new tests/test_stage5_colors.gd, .tools/smoke/shot_3d.*, .tools/smoke/shot_portraits.*, new .tools/smoke/shot_stage5_3d.*, new .tools/smoke/shot_stage5_arena2d.* |
| K cards + holo | new ui/art_card.gd (+ .tscn if useful), shaders/holo_foil.gdshader, scripts/main.gd (holo template only), ui/legend_card.gd (+ .tscn), ui/legend_detail.gd, ui/reveal_overlay.gd (art part only), ui/fx/mega_cutin.gd (art part only), scripts/ult_cutin.gd or wherever the ult cut-in shows the art (art part only, check first), ui/hero_panel.gd (holo only), screens/legends.gd / screens/lab.gd / screens/home.gd (only the holo hand-over lines if that API changes), new tests/test_stage5_cards.gd, .tools/smoke/shot_legends.*, .tools/smoke/shot_reveal.*, new .tools/smoke/shot_stage5_cards.* |

## 3. Tasks
### R — 2D rig (spec: noise, volume, anti-aliasing; small portraits)
1. Draw ONLY what `CreatureLook.details(data, small)` returns (`small` = `bool(data.get(CreatureLook.SMALL_KEY,
   false))`). Shine (II+): a subtle animated sheen sweeping across the TV screen every ~3 s. Ring: SMALL (about half
   today's radius, behind the body, slow spin, thin lines). Back piece: wings (palette `wing_key`) OR cape, never
   both. Crown only when `crown`. Hat only when `hat`. Mutations only from `muts`.
2. Zone colours: ears + tail use `fur_b` (fallback fur), hair uses `hair`. Where the rig blends two different hues
   (e.g. the wing palette fallback) use ColorMix.
3. Volume: ONE shadow tone — a cel crescent in the part's own colour `.darkened(0.18)` on the lower-right of the body,
   head, arms and legs (clipped to the part: Geometry2D.intersect_polygons of the part and an offset copy, or an
   equivalent cheap shape; precompute what you can, nothing allocated per frame that can be cached). A light
   highlight oval on the upper-left of the head. Soft glow for `glow` creatures: a SEPARATE layer (child CanvasItem
   with a CanvasItemMaterial, blend_mode ADD) drawing a soft radial glow (texture generated once, static cache) in
   the rarity / element colour behind the body; it breathes with the idle, pauses with the rig.
4. Anti-aliasing: prove whether MSAA 2D works in GL Compatibility on Godot 4.3 — render a filled polygon with NO
   outline (main viewport AND a SubViewport like the portrait bake), read the pixels across an edge and count
   intermediate values with msaa_2d off vs 4x; put the numbers in your report. If it works and is cheap, enable it
   (project.godot line) and say where. If not, keep anti-aliased outlines and make sure there are NO gaps between
   fill and outline at 1x, 0.5x (small portraits) and in compact mode (zoomed crops in your shot).
5. Keep `_draw()` cheap: 6 fighters in battle and the 2D portrait bake (today ~0.56 ms) must not get noticeably
   slower; measure and report (wall time with Engine.max_fps = 0; Performance.TIME_PROCESS is the worst frame).
6. Tests (test_stage5_rig): the rig draws exactly the CreatureLook set (expose a read-only helper such as
   `drawn_extras() -> Dictionary` for tests), small hides ring + cape, fur_b used for ears/tail with fallback, glow
   layer exists only for `glow`, blend mode ADD, no per-frame allocations you can avoid. Shot shot_stage5_rig: all 10
   founders; hybrids tier I-IV with 0/1/2 mutations (incl. bat wings, tentacles); a legendary with glow; a supreme in
   2D; small (96 px) vs large (256 px) side by side; day + night; zoomed edge crops.
### M — data colours, 3D, portraits, 2D arena backdrop
1. `scripts/hybrid_palette.gd` (class_name HybridPalette): `static func palette(lo: int, hi: int, v: int) ->
   Dictionary` with fur / fur_b / fur2 / hair / eye / skin by zones (see section 1; A = founder `lo`, B = founder
   `hi`); variant tints via ColorMix (v1 pastel ~lighten 0.42, v5 darker ~darken 0.35, v6 as today), applied to both
   zones so a variant still reads as one creature. `_build_hybrid` uses it. A red + green hybrid must read red body +
   green ears/tail/hair, no brown anywhere.
2. Saves: SAVE_VERSION 3. `_migrate_save` recolours existing non-supreme hybrids from (e1, e2, v) with the palette
   (only the palette keys; founders, supremes, names, stats, mutations untouched). Add a v2 fixture + test; old v0/v1
   fixture tests and smoke_3_legacy keep passing. Pure-element founders keep their exact colours.
3. Tubby3D: drive the tier/mutation parts from `CreatureLook.details` (small ring, crown, cloak OR wings, hat,
   mutations), ears + tail use a "fur_b" material (fallback fur), tier II+ screen shine (a sheen in the screen shader
   or an animated highlight; cheap). Respect `look_small`. Keep stage 4 springs/animations and the safe double setup.
4. Portraits: bakes with size_px < `CreatureLook.SMALL_PORTRAIT_PX` set `look_small` on the baked copy (2D and 3D);
   add "fur_b" (and anything else the look now depends on) to `key_for`; keep bake costs (report 2D/3D numbers).
   Confirm every list uses portraits (spec «Производительность») and report where.
5. 2D arena backdrop (spec «Фон арены»), used only when the arena shows the 2D rigs: one shader on one Control
   behind the fighters — sky gradient with a horizon, 2-3 soft hill layers, slight parallax (layers shift by different
   factors with the shake wrapper offset and a very slow drift), tinted to the OPPONENT's element (smooth blend when
   the next opponent enters), vignette at the edges, day + night look, compact OK; platforms/floor veil sit on its
   ground; 1 draw call; hidden in 3D mode. Shots in both themes with 3 different opponent elements.
6. Tests (test_stage5_colors): palette zones for all 45 pairs (no brown: OKLab chroma of fur and fur_b near the
   founders'), variants, migration v2 -> v3, key_for changes with fur_b, look_small set below 120 px, 3D parts match
   CreatureLook, backdrop tint follows the opponent element. Shots: shot_stage5_3d (tier I-IV, mutations, small vs
   large bake, red+green hybrid), shot_stage5_arena2d.
### K — collectible cards and holo
1. `ui/art_card.gd` (class_name ArtCard): ONE shared «коллекционная карточка» for Supreme Legend arts: the art fills
   the card, a rarity frame (StyleBox or NinePatch; rarity/supreme colours from existing data/theme), the name on a
   banner OVER the bottom of the art, element icons (UiIcons) over a top corner, optional small tier/crown mark.
   Scales from the grid card to the big profile art; text >= 16; compact OK. Locked legends keep today's silhouette
   look inside the same frame.
2. Use it in: the legends grid card (legend_card: the art becomes an ArtCard; don't print the name twice), the profile
   (legend_detail), the legend reveal (reveal_overlay final card), the mega-passive cut-in (mega_cutin stripe shows a
   small ArtCard), and the ult cut-in if it shows the art. Hero panel: only if it shows a supreme art.
3. Holo (spec): every card has its own random `phase` (per-card ShaderMaterial instances sharing one Shader; main.gd
   keeps a template, cards duplicate it), the sheen is stronger on the frame and weaker on the drawing, and on mouse
   hover the highlight follows the cursor (uniform pointer + hover fade; on touch: follows the finger while pressed,
   otherwise the slow automatic sweep). No per-frame allocations; <= ~12 holo cards on screen stay cheap.
4. Tests (test_stage5_cards): phases differ per card, materials not shared, pointer uniform follows hover, frame
   colours by rarity, name/elements present, locked look, mouse_filter correct (cards must still scroll lists:
   PASS where the stage 7 touch rules need it). Shots: legends grid art/model, profile, reveal final card, mega
   cut-in, hover highlight at 2 cursor positions, day + night, compact.

## 4. Done = all green
Your own checks (0 errors / 0 warnings): `-Tests` (148 + new, balance unchanged 64 % / 61 %), `-Lint`, your shots,
plus the smoke scenes your files touch (R: smoke_5_3d, smoke_6_battle3d, smoke_8_ui; M: smoke_2_restart,
smoke_3_legacy, smoke_5_3d, smoke_6_battle3d, smoke_8_ui (50 pets avg <= 7 ms); K: smoke_1_main, smoke_7_ults,
smoke_8_ui, smoke_12_back_touch). Report: what changed (file:line), API, numbers, PNGs you looked at, open issues,
then `RESULT: PASS` or `RESULT: FAIL`. Do NOT commit.
