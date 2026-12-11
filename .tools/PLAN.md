# HANDOFF / PLAN — Телепузтопия (read this first when continuing)

## AFK VERSION (this folder) — «Телепузтопия AFK», user 2026-12-08
- User: «сделай визуальный стиль цепляющим как в мобильных гача-играх (AFK Arena)… делай это как отдельная версия игры
  telepuzition:AFK… там будет не размножение, а призыв как в idle играх… буквально переделай в idle игру».
- Separate version: git worktree C:\Users\HomePC\telepuzishion-afk on branch `afk` (same repo; main game stays in
  C:\Users\HomePC\telepuzishion on `main`). project name «Телепузтопия AFK» (own user:// save on PC), Android package
  com.telepuztopia.afk, «Телепузтопия AFK», version 0.1 (code 1), same release key -> installs NEXT TO the main game.
  APKs: Downloads\telepuztopia-afk-0.1-<code>.apk. Fresh start (Android apps cannot read each other's saves).
- Concept art from the user (Gemini, Nano Banana Pro): Downloads\Gemini_Generated_Image_wekhqcwekhqcwekh.jpg (summon
  result: gold ornate card with gems + holo, radial rays, rune circle, ribbon «Новое!», 4 stars, gold name scroll,
  lab background) and ...(1).jpg (Ranhorn-like valley hub: Супердом hill house, Лаборатория tower, Храм Высших лег,
  Арена colosseum, Доска заданий, Поход path, cupcake chest with a timer, red dots, avatar + level, currency pill).
  Asset prompts for clean plates: Downloads\telepuztopia_gacha\prompts_assets.txt (valley day/winter/night, lab room,
  rune circle on black, card frame / ribbon / chest on #00FF00 for keying). Nano Banana is NOT reachable from
  OpenCode: opencode-antigravity-auth 2.1.2 disables every antigravity-* image model (tried, reverted, backup kept).
- SPEC: .tools/spec_afk_ru.md (= Downloads\telepuztopia_gacha\TZ_Telepuztopia_AFK.md), commit 4fa4d91. Decisions taken
  there (user may still change): team stays 3; summon 50/32/14/3.5/0.5 %, x10 >= Epic, Legendary pity 30; star summon
  60/36/4, Supreme pity 50; level caps by stars 20..200; 12 chapters x 20 stages, Supremes = bosses of ch. 4/6/8/10/12;
  chest 12 h + fast loot 2 h (1 free/day); tower 300; tournament vs 20 ghosts. Stages AFK-1 idle core, AFK-2 summon
  ceremony + stars, AFK-3 valley + AFK UI kit (needs the clean plates), AFK-4 tower + tournament, AFK-5 chapters +
  bosses (R18 backdrops), AFK-6 polish + 1.0. References R01-R18: prompts in Downloads\telepuztopia_gacha\prompts_ref.txt
  (R01 + R04 done), user generates them in Gemini; copy finished ones to .tools/refs/afk/ for the agents.
  NEXT: user reviews the ТЗ / makes references; AFK-1 can start right away (needs no new art).
- REFS (user 2026-12-08, Downloads\afk_referance, 33 Gemini pictures): renamed copies (1280 px) in .tools/refs/afk/
  (R01-R10, R12-R18_glava_01..08 + plate_* clean plates; .tools/refs/.gdignore), full-size named originals in
  Downloads\telepuztopia_gacha\originals. Missing: R11 (victory) and R18_glava_09..12 (user: «лимит закончился»).
- AFK-1 «Idle-ядро» DONE 2026-12-09 (delivery at the end of this block). Phase 1 (orchestrator) done: scripts/afk/{afk_rules,campaign_rules,summon_rules,
  afk_state}.gd + GameData AFK API (wallet/levels/summon/Поход/chest/release; save user://afk_save.json with
  "afk_version" 1 + "afk" block; a save without afk_version = fresh AFK game), goals rules reworked (DailyQuests AFK pool,
  raw rewards with "loot_min", Achievements 35 with reward dicts, CollectionBook milestones in crystals/scrolls,
  GoalsState.summoned, GoalsBook.begin_reveal), TutorialSteps 5 AFK steps + IntroFlow watchers, mutate costs 30
  crystals, CurrencyRow widget (ui/currency_row.gd), icons exp/scroll/star_scroll/crystal/chest, assets/afk/chapters/
  ch01-08.jpg + assets/afk/summon/{lab_room,rune_circle}.jpg (lossy import), nav labels «Призыв» (id lab) / «Поход»
  (id arena) — tab ids kept on purpose (≈200 references; rename with the AFK-3 navigation). Balance by simulation
  (tests/test_afk_balance.gd, 5 seeds, 4 visits/day): ch4 on day 2-4, ch6 day 4-8, worst stall before 5-1 ≤ 24 h;
  AFK-1 tops out around ch7-8 because of the 4★ level cap 80 (stars come in AFK-2). Old tests fixed (team, signals,
  save, stage3 data, 6v rules/goals, 6g rules); test_xp + test_balance deleted. Contract: .tools/afk1_contract.md
  (agents P Поход+battle+chest, S summon+legends, E economy+goals UI). Phase 3 (orchestrator): main.gd return flow ->
  ChestDialog, delete breeding/trials/mutagen/xp code + dead files, rewrite test_stage6g_intro + the integration smokes
  (smoke_2/3/4/8/9/10/12/19), full check, audit, merge into afk, APK telepuztopia-afk-0.1-<code>.apk.
  Branch afk-1 (phase 1 commit c41c1f0). Agents launched 2026-12-08 on google/antigravity-gemini-4-neon-xhigh (session
  moved to this folder first): P ses_daa63ed9fffeqfO2IdRegrvm1T, S ses_daa63c505ffeUf7e7aheXqRkcb,
  E ses_daa6398f7ffeeGnwxHnGNIb4s0 (continue a stuck one with subagent + the same sessionID).
  Audit: python -I .tools/audit_agents.py --since "2026-12-08 14:10" --project-only --subagents-only --code c41c1f0
  --out <scratch>
- AFK-1 phase 2 (agents) DONE: P = Поход map (ui/campaign: ribbon, path of 20 stage nodes, stage card, chapter
  backdrops), chest (ui/chest: ChestButton + ChestDialog), auto battle + speed x1/x2/x3 (x3 after 40 cleared), AFK battle
  result (centered card, team showcase, rewards, «Дальше · X-Y»), painted chapter backdrop in 2D battles; S = summon
  screen (screens/lab.gd: painted lab room + additive rune portal, banners, rates dialog, x1 reveal, x10 results
  ui/summon/*), legends «Где найти»; E = top bar currency pills, hero panel levels/stars/power/«Улучшить ×N», rewards
  everywhere via CurrencyRow, UiFx.fly_reward/pop_reward. Phase 3 (orchestrator) DONE: main.gd return flow = ChestDialog
  in ShellModals (away >= 10 min and >= 10 min of loot; chest first, then the daily gift), daily gift flies every
  currency, trial/recipe wiring removed; GameData breeding/trials/mutagen/battle-XP code deleted (game_data.gd 1854 ->
  ~1500 lines), GoalsState without doses/trial stars, HomeLifeState.away_sec instead of offline custard, coach bubble
  button data-driven, dead files deleted (arena_prep, trials_panel, trial_row, creature_picker, mutagen_toggle,
  rarity_chance_bar, offline_dialog, reward_line, test_breeding/test_xp/test_balance), integration smokes rewritten
  (smoke_2/3/4/8/9/12/15/19, shot_stage6b_time, shot_fx2d, shot_stage6g_season, test_stage6a_gamepad, test_stage6g_intro).
  Audit after phase 2: AUDIT OK (4 sessions, 710 calls, 0 outside/network/sensitive), CODE OK.
- AFK-1 full check 1 (commit 61cf64b) -> fix round on narrow compact 853x546 (1280x820 window at UiWindow 1.5):
  P = Поход map (TopStrip full width below 920 px, StageCard.set_narrow 324/376/416 px, ribbon font 18), compact battle
  (battle_hud_layout STAGE_COMPACT_RATIO 0.48, end.y 903 -> 695 of 853); S = x10 results sized from the viewport +
  safe margins (cards 104..748 inside 96..757), rune circle drawn in PortalBackdrop._draw_additive, finger tap/drag on
  LegendCard; E = StreakStrip compact (smaller cells, 3-currency days in 2 rows). Orchestrator: smoke_4 uses
  lab.get_summon_button(1), smoke_8 short nav labels + get_summon_button(10) + grouped scan issues. Commit f442b8b.
  Audit after the fix round: AUDIT OK (4 sessions, 786 calls, 0 outside/network/sensitive), CODE OK (162 files).
  Full check 2 (f442b8b): 4 failures, 1 real. REAL: tutorial step 5 «legends» on the first visit of
  «Высш. леги» - the coach scrolled before the grid was laid out and the screen stayed at the bottom
  (no bubble, no «Понятно»); fix in CoachOverlay (skip zero-rect targets, retry scroll for
  SCROLL_TICKS=5 refreshes after a tab/target change). Harness: a check run shares user:// between
  steps, so smoke_4 (no scrolls left by smoke_2/3) and smoke_6 (the level-30 team from smoke_4 won
  before the compact check; a hidden finished arena keeps its old layout) now start with
  GameData.new_game(); smoke_6 asserts the battle is live; shot_stage6g_intro waits up to 1.5 s for
  the coach; test_stage4_rig skips the first-draw hitch (passed alone, failed in the long suite).
  Commit 9762787; full check 3 on it: all green (301 tests, every smoke, gdlint 0, shots) except
  shot_stage6a_focus - my probe windows took the OS focus mid-shot; it passes alone.
- Check harness (user: the shot windows pop up over everything): windowed runs (winrun, shots) use a
  project.godot variant with window/size/no_focus=true + initial_position (100000,100000) + the
  first autoload __smoke/offscreen_window.gd and "--resolution 1x1": Godot clamps the 1x1 window into
  the bottom-right corner, the autoload parks it at (-20000,-20000) and gives it the project size
  before any other script. Verified: 0 foreground samples of 1576, viewport PNGs intact. Commit
  2330be2. Headless steps keep the plain project.godot.
- AFK-1 delivery: all shots with the off-screen harness 46/46 PASS; final audit AUDIT OK (4 sessions,
  786 calls, 0 outside/network/sensitive), CODE OK (166 files); afk-1 merged into afk and pushed;
  APK Downloads\telepuztopia-afk-0.1-1.apk (32.4 MB, com.telepuztopia.afk 0.1 code 1, v1-v3 signed,
  signer 74420b32...; first export failed under my parallel zip check, the build's retry passed);
  zip Downloads\telepuztopia_afk1.zip (git archive without .tools, fresh import + 120 frames clean);
  screens Downloads\telepuztopia_afk_0.1_screens (37 afk1_* + afk1_tutorial_step5_legends).
  NEXT: user plays the APK and says «дальше» -> AFK-2. Carry into AFK-2: stars/fodder rethink
  (exact-species dupes too rare), level cap 80 until stars, missing refs R11 + R18_glava_09..12,
  tab ids lab/arena kept until the AFK-3 navigation. Never run the project directly in the real folder
  (its user:// save is the PC AFK save): use check.ps1.
- AFK-2 «Призыв как в гаче» IN PROGRESS (user «дальше» 2026-12-09; branch afk-2 from afk 31870ff). User chose the
  stars rule «Повтор + корм, как в AFK Arena». Phase 1 (orchestrator): AscendRules (scripts/afk/ascend_rules.gd:
  material = same element pair with rarity <= target, a Supreme counts as its pair and never feeds a hybrid; fodder
  = rarity >= target, Legendary+ for a Supreme, a Supreme is never fodder; cost material 1 + fodder 1 for every
  star - double fodder for 6*/7* made 5-6 day walls), GameData ascend API (ascend_blocked/ascend_cost/ascend_candidates/ascend_auto_pick/
  can_ascend/ascend/ascend_best + signal creature_ascended; team + favourites never used; used pets' levels come
  back), Pedia 60 species (CollectionBook TOTAL 77, Supreme species "s:lo_hi_4", supreme_keys in Поход order),
  achievements 39 (+first_ascend, stars_6, stars_7, ascends_25; stats ascends/max_stars), Season.days_left +
  day_override, CampaignRules: the 3 enemies of a stage lead with different chapter elements (mono-pair stages were
  walls), chest exp/custard got a square term (+4 % at L20, +40 % at L190). Balance sim tests/test_afk2_balance.gd
  (60 days, 3 seeds; player ascends a «core» of the 3 pets with the most reachable stars, fights with the 3
  strongest at their cap): whole Поход in 23-28 days; worst stall before ch5 12.5-14 h, before ch9 24-48 h, before
  the end 38-58 h (limits in the test 24/48/72 h - the spec's «сутки» holds only to ch5, reported to the user); the
  AFK-1 sim (test_afk_balance) still passes. Tests tests/test_afk2_ascend.gd (+ test_stage6v_goals/rules updated
  for the 77-entry Pedia: a Supreme no longer sets its pair's hybrid tier). Contract
  .tools/afk2_contract.md: S summon ceremony (R02-R05 + season banner), E ascension (R08), P Pedia 60 species.
  Phase 1 commit 5a82056. Agents launched 2026-12-09 16:34 on google/antigravity-gemini-4-neon-xhigh in their AFK-1
  sessions (S ses_daa63c505ffeUf7e7aheXqRkcb, E ses_daa6398f7ffeeGnwxHnGNIb4s0, P ses_daa63ed9fffeqfO2IdRegrvm1T).
  Audit: python -I .tools/audit_agents.py --since "2026-12-09 16:30" --project-only --subagents-only --code 5a82056
  --out <scratch>\audit_afk2.txt. NEXT: review reports + PNGs, integration (smokes 4/8/12 may need the ceremony and
  the ascension overlay), full check, audit, version 0.2 code 2, APK/zip/screens, report.
- AFK-2 phase 2 DONE (commit 9e09361): S = capsule ceremony (ui/summon/summon_ceremony.gd jump_sequence seeded by
  uid, reveal_fx jump waves, card_frame_overlay hologram, stamped stars, skip guard 0.26 s), x10 face-down flip +
  «Открыть все», portal swirl + banner_card, season banner with days left, Sfx capsule_jump/capsule_crack/card_flip/
  star_stamp; E = ui/ascend/* (overlay, slot, picker, confirm, card, star_strip, entry button with red dot), hero panel
  cap texts, StarStrip up to 7* on creature cards and team slots; P = Pedia 60 species (species_info.gd, Supreme
  showcase + 55-species grid with silhouettes, detail with where to find + owned count). Agents' runs: 323 tests
  green. Audit: AUDIT OK (3 sessions, 258 calls, 0 outside/network/sensitive), CODE OK (52 files). Review: the
  compact/phone season banner line is cut after «· Чаще» (S fix after the full check). Version 0.2 code 2 in
  export_presets.cfg. Full check AFK-2 #1 on 9e09361 was cut by a server restart after 45 steps: all green
  (323 tests, smokes, first shots) except smoke_12 «finger tap on LegendCard opens detail» - harness: in compact the
  content scrolls under the NavBar and the tap went to the card centre, which a drag stopping 30 px lower put under
  the bar (the coach was not involved: no tutorial in that run). Fix: smoke_12 taps the card part above the NavBar
  (_tap_view/_tap_spot). Season banner compact/phone: title + days only (hint cut). Commit e2b1f8c; full check
  AFK-2 #2 on it: 77 steps, 323 tests, gdlint 0, all smokes and shots green except (a) smoke_12 legends tap again -
  an achievement toast (the full run's richer save unlocks one) covered the top of the list where the tap went;
  fix: clear the toast, tap the most visible card (commit 686258e; smoke_1..12 in order PASS); (b)
  shot_stage6v_goals: 1 of 14 «visible portraits settled» waits timed out once, the shot passed on the rerun
  (flaky; P's file). No game code changed after the full check, so no third full run.
- AFK-2 delivery: final audit AUDIT OK (3 sessions, 258 calls), CODE OK (55 files); APK
  Downloads\telepuztopia-afk-0.2-2.apk; zip Downloads\telepuztopia_afk2.zip; screens
  Downloads\telepuztopia_afk_0.2_screens (39). NEXT: user plays 0.2 and says «дальше» -> AFK-3 «Долина и стиль AFK»
  (R01 + assets prompts, R16 UI kit, new navigation and the tab-id rename lab/arena, all screens restyled, icon R17).
  Watch: shot_stage6v_goals portrait wait flake; late-chapter stalls up to 2.5 days (spec «сутки» only to ch5).
  APK built first try (v1-v3, signer 74420b32..., versionCode 2 / 0.2, 32.5 MB); zip 7.1 MB, fresh import + 120
  frames clean with a custom user dir. Caution: quick tests via t.ps1 in the real folder rewrite the PC AFK
  settings.cfg (Settings saves); prefer check.ps1 -Tests when that matters.
- AFK-3 «Долина и стиль AFK» started 2026-12-10 (user «дальше»), branch afk-3. The clean plates were already made
  by the user (Downloads\telepuztopia_gacha\originals\plate_*). Phase 1 (orchestrator, commit 1a + contract):
  .tools/afk3_assets.py (python -P -E; -I hides the user site with numpy/PIL) -> assets/afk/valley/{day,night,
  winter}.jpg 2400x1350 + chest.png, assets/afk/ui/* = R16 keyed + cut by XY-cut (35 pieces incl. medal_empty,
  nav_valley, ribbon_wide), app icons from R17 (clear corners; adaptive = badge on its blurred sky); kit/valley
  imports mipmapped, canvas filter linear+mipmaps, PC window icon icon_256. UiKit (ui/ui_kit.gd). Tab ids "lab" ->
  "summon", "arena" -> "campaign" (171 places, file names kept); new "valley" = MAIN_TAB (start, history clear,
  back -> «Выйти?»), "supremes" left the nav (Valley temple; tutorial routes tab_valley -> valley_supremes);
  ScreenBase.get_backdrop + main.backdrop_slot; main.open_chest; ValleyRules; GameData.valley_badges +
  campaign_enemy_power; base screens/valley.gd; tests test_afk3_valley/test_afk3_kit + gamepad/intro/rules fixes.
  Contract .tools/afk3_contract.md: N shell+theme (NEW agent), S Valley+temple+portal, E pets+card+quests, P
  Поход+battle+victory+chest+Pedia. Phase-1 commit f78f2e2. Agents launched 2026-12-10 13:56 (Neon xhigh):
  N ses_da030187cfferKEwOLw1B6o460 (new), S ses_daa63c505ffeUf7e7aheXqRkcb, E ses_daa6398f7ffeeGnwxHnGNIb4s0,
  P ses_daa63ed9fffeqfO2IdRegrvm1T. Audit: --since "2026-12-10 13:50" --code f78f2e2.
  ~15:00 all agents stopped on «Quota protection: over 90 % usage for gemini» (reset ~4 h); automation
  aut_2600cb672001npoWbOSghGBnEj at 19:02 resumes them (same sessions). Meanwhile (orchestrator): integration
  smokes fixed for the Valley start (smoke_8/9/10/19/21, smoke_base.TABS + "valley"), test_stage6v_goals Supreme
  flake fixed (species_entry), UiKit._scaled copies the Image (headless get_image is the texture's own Image: N
  found the in-place shrink), baked panel_night.png + btn_red.png (afk3_assets.py variants; N's ThemeKitBoxes
  picks them up). Told E: smoke_14_yard + smoke_17 «right bumper» are theirs. N's theme no longer loops pixels.
  My smokes 1/2/3/8/10/16/19/21 green after the fixes except smoke_8 UI scan: N's top bar LeaderRow sits at
  Y -17..85 (17 px above the window) on every screen -> TELL N on resume (keep the top bar inside the safe area).
  12-10 19:28 resumed all four (quota back). E and P reported DONE (349 tests); S finished (valley 10 walkers 3.05 ms
  phone-like, smoke_26 + shots green) but never reported; N fixed LeaderRow (smoke_8/10/17 green) and polished.
  12-11 ~08:20 S/P/N died on «Model unavailable: google/antigravity-gemini-4-neon-xhigh»: Neon is GONE from the
  model list (google provider now: gemini-3-flash, gemini-3.8-flash low/medium/high, claude-sonnet-4-6,
  claude-opus-4-6-thinking via Antigravity). ASK the user which model the agents use from AFK-4 on.
  Integration (orchestrator, took over N/P/E files): theme OnPlateLabel/OnPlateDimLabel (text inside painted
  plates: day dark + light outline, night cream + dark outline) used by SkillButton name/meta; SkillButton dims
  the whole button (modulate RGB) instead of fading only its text; StreakStrip splits 3-reward days in 2 rows in
  every mode (the gift dialog's week was wider than the card at 1280); probes deleted; version 0.3 code 3.
  Audit 12-11: AUDIT OK (4 sessions, 726 calls), only finding = my .tools/afk3_assets.py. check.ps1 -ShotFilter is a
  [string] comma list (an array is space-joined and matches nothing); -Scenes takes an array.
- AFK-3 full check #1 (commit f87a39d): 83 steps, 349 tests, gdlint 0; only red shot_stage6b_yard «actor count»
  (the shot did not open «Питомцы» after the Valley start) -> fixed + rerun PASS (da2a4e9); no game code changed
  after the check, so no second full run. One import crash (0xC0000005) during a shot run, the harness retry passed.
- AFK-3 DELIVERED 2026-12-11: APK Downloads\telepuztopia-afk-0.3-3.apk (v1-v3, signer 74420b32..., versionCode 3 /
  0.3, 38.6 MB), zip Downloads\telepuztopia_afk3.zip (12.1 MB, fresh import + 120 frames clean), screens
  Downloads\telepuztopia_afk_0.3_screens (65). NEXT: user plays 0.3, says «дальше» -> AFK-4 «Башня и Турнир»
  (spec 4.7/4.8, R13/R14; the Valley's Arena building gets its entry). BEFORE AFK-4: the user picks the agents'
  model (Neon gone). Carry-overs: late-chapter stalls up to 2.5 days; missing refs R11 (built from R16 instead) and
  R18_glava_09..12 (chapters 9-12 borrow ch02/ch05/ch04/ch08); long pet names cut on cards; 2560x1440 UI looks
  small next to the painted plates (readable); shot_stage6v_goals portrait-wait flake.

Orchestrator = Claude Opus (plans, writes contracts + tests, reviews, commits). Implementers = sub-agents.
User talks Russian; reply in Russian, concise. User's spec (stages 0-7): `.tools/spec_ru.txt`.
Workflow per stage: contract -> parallel implementers on DISJOINT files -> orchestrator tests/screenshots/
review -> commits (logic and formatting separate) -> push -> zip to Downloads -> report in the spec format
(Что сделано / Файлы / Как проверить / Решения и риски + tools used) -> wait for «дальше».

## Repo & machine
- Repo: C:\Users\HomePC\telepuzishion, branch main, remote
  git@github.com-telepuzishion:gnatukroma99-hash/Telepesition.git (deploy key ~/.ssh/telepuzishion_deploy,
  host alias in ~/.ssh/config). Push with `cmd /c "git push origin main 2>&1"` (PowerShell treats git stderr
  as an error otherwise).
- Godot 4.3 (target minimum): C:\Users\HomePC\Documents\Godot_v4.3-stable_win64(_console).exe
- Blender 5.2.3: C:\Users\HomePC\AppData\Local\Programs\Blender\blender-5.2.3-windows-x64\blender.exe
  (+ Blender MCP tools blender_lab_* in OpenCode).
- PhotoCraft 0.16.0 portable: C:\Users\HomePC\AppData\Local\Programs\PhotoCraft\photocraft-0.16.0-windows-x64-portable\
  (photocraft.exe, photocraft-cli.exe: convert|info|run|batch|droplet|commands|mcp|serve). Source/docs:
  C:\Users\HomePC\photocraft (docs/mcp.md). MCP not registered in OpenCode.
- gdlint 4.5: C:\Users\HomePC\godot-tools\gdtoolkit-venv\Scripts\gdlint.exe (NEVER gdformat without consent).
- Skills (reference for agents): C:\Users\HomePC\godot-tools\skills\{awesome-gamedev-agent-skills,godotprompter}.
- PowerShell gotcha: .NET [IO.File] uses the process cwd, not Set-Location -> always absolute paths.
- NEVER pipe check.ps1 (or Blender) into `Select-Object -First N`: it kills the harness mid-run and orphans a
  Godot window (empty logs, no timeout). Long runs: `check.ps1 ... *> <scratch log>` in the background, then filter.

## Agents / models (user: «в основном неон, если не справляется — опус на хай»)
- CURRENT (user 2026-12-07, stage 6Г): implementers = `google/antigravity-gemini-4-neon-xhigh` as agent `worker`
  (sandboxed like every third-party model). OmniAI Astra/Sol only if the user asks again.
- Implementers: `google/antigravity-gemini-4-neon-xhigh`, agent type `general`.
- Fallback: `claude-agent/opus#high`. So far Neon handled everything.
- SECURITY (user's choice after the OmniAI review, stage 6Б): every implementer on a third-party provider runs as
  agent `worker` (~/.config/opencode/agents/worker.md): file tools only inside the project; shell = ALLOWLIST
  (check harness, read-only git, output helpers) + deny rules for paths/env/path tricks; no web/MCP/subagents/
  git writes; plugin ~/.config/opencode/sandbox-plugins/worker-sandbox (listed in the global opencode.jsonc
  "plugins"; backup opencode.jsonc.before-worker-sandbox-*) rejects shell commands with `$` variables (except
  $_ $true $false $null), backticks, `::`, type literals, non-ASCII — OpenCode's scanner never checks pure
  expressions such as ${C:\file} or $env:X — and logs blocks to ~/.local/share/opencode/worker-sandbox.log.
  Verified with a compliant probe model (claude-agent/haiku) in 10 rounds: everything outside is blocked, the
  harness, git read, logs and file tools work. Contracts for worker agents: project-relative paths only, logs in
  .tools/logs/ (gitignored), checks only via `& .tools/check.ps1 <flags> *> .tools/logs/<n>.log` (quick lint:
  `-Lint -LintPaths a,b`, ~2 s), Godot only through the harness (experiments = probe smoke scenes), no internet:
  they end the report with `NEED FROM INTERNET: ...` and the orchestrator downloads it.
  Residual risk (told the user): GDScript the agents write runs in the harness with full user rights -> after
  EVERY stage, before the merge: `python -I .tools/audit_agents.py --since "<stage start>" --project-only
  --code <base commit> --out <scratch>` (tool calls outside / network / sensitive / guard blocks + code scan of the
  stage diff: network classes, OS.execute/env/system dirs, dynamic code, absolute paths, new scripts/binaries,
  autoload/plugin/export changes). Report AUDIT/CODE OK to the user; review every finding before merging.
- Stage 5 = TRIAL of `omniai/gpt-6.2-sol` instead of Neon (user: «если результаты не хуже, продолжим на Соле»).
  Verdict: not worse -> implementers from stage 6 on = `omniai/gpt-6.2-sol#xhigh` (#max was overloaded: «Service
  temporarily unavailable»). If OmniAI is down: ask the user (last time: «Ждать OmniAI», retry timer every 30 min).
- Last session ids (may not survive): A ses_de1ed31b9ffec3fDAgLQn5EPHt (battle/game_data/main/Settings/
  CreatureView), B ses_de1ecf2d7ffepmS51ChKvNpjFy (rig/fx/UI/Tubby3D+shaders), D ses_de1d6e167ffeWAvhmHx19gJrM9
  (game_data/balance), M ses_de1a2f32fffe1beIfCm4vX5SZ6 (Blender kit). New sessions need full context.

## Verification harness (.tools/check.ps1) — isolated temp copy + own user:// (never touches the real save)
`powershell -NoProfile -ExecutionPolicy Bypass -File .tools\check.ps1 -Frames 300 -WinFrames 120 -Smoke -Tests -Lint -Shots`
- -Frames: headless run; -WinFrames: windowed real renderer (only way to see SHADER ERROR); -Smoke: every
  .tools/smoke/smoke_*.tscn (headless); -Shots: .tools/smoke/shot_*.tscn windowed -> PNG in .tools/shots/;
  -Tests: tests/test_runner.tscn; -Lint: gdlint scripts tests. -Scenes takes ONE scene name when called via -File.
- tests/ (48, committed): damage, battle rules, breeding (preview vs real), xp, team, save migration (v0/v1
  fixtures), balance (200 battles, no walls, trials fairness), settings, tubby3d. User can run:
  Godot_v4.3-stable_win64_console.exe --headless --path . res://tests/test_runner.tscn
- smoke (local): smoke_1_main (tabs, battles, practice, tab switch mid-battle, breeding, fx centring, day mode),
  smoke_2_restart, smoke_3_legacy, smoke_4_loop_ui (stage 1 UI by button texts), smoke_5_3d (CreatureView 3D/2D
  + toggle), smoke_9_consts (formatting guard: refresh fixtures/old_game_data.gd from HEAD before lint passes).
  shots: shot_stage0, shot_stage1, shot_3d (3d_founders, 3d_legends_hybrids, 3d_faces, 3d_home/lab/supremes).

## Architecture now
- GameData (scripts/game_data.gd, autoload): data tables, economy, XP (20+lvl^2*2, cap 60, signal
  creature_leveled_up), team (3 ordered slots), release, breed + exact breed_preview + pity 30, wild enemies
  (expected_tier curve, enemy tier follows team tier), 5 trials (20/28/35/42/50), save v2 (save_path, migration
  v0/v1). gdlint disable max-public-methods/max-file-lines at line 1.
- BattleRules (scripts/battle_rules.gd): pure rules, resolve_turn/check_faints/simulate_battle, AI, events.
- BattleArena (scripts/battle_arena.gd): presentation of BattleRules events, 2D TubbyRig, last_result,
  start_battle(units, enemies, practice, trial_index).
- main.gd: whole UI built in code (stage 2 moves it to scenes/theme). Smoke tests rely on: _show_tab, _apply_sky,
  _toggle_night, _update_hud, current_tab, hero_idx, arena, fx, sky_rect, custard_lbl, tab ids home/lab/arena/
  supremes, texts «Скрестить», «Тест-бой», stage-1 button texts.
- Settings (scripts/settings.gd, autoload): user://settings.cfg, graphics_3d, load_settings/set_graphics_3d.
- 3D: assets/models/tubby_kit.glb (from tools/blender/build_tubby_kit.py, headless rebuild), Tubby3D
  (scripts/tubby_3d.gd + scenes/tubby_3d.tscn, same API as TubbyRig + look_at_point/anchor_position/
  visible_parts), shaders toon/outline/tubby_face/tubby_screen, CreatureView (SubViewport showcase, 3D or 2D).
  Arena still 2D (3D battle = 3D-2).

## Stage status
- 0 DONE (777ea3c). 1 DONE (da849d0): loop, BattleRules, balance (start 64%, normal 57-80%, trials 46-68%).
- 3D-1 DONE (07a6f84, zip Downloads\tubbytopia_stage3d1.zip), style approved («продолжай»).
- 3D-2 DONE (3D battle stage, see the 3D-2 section).
- 3D-3 DONE (merge dada751 on main, zip Downloads\tubbytopia_stage3d3.zip via git archive without .tools).
  Next: stage 2 after the user's «дальше». Carry-over: practice gives BOTH sides 100 energy (an enemy legend
  ults right after the player's ult); smoke_1 exit warning = pending await on a SceneTreeTimer at quit; Cave-
  Dipsy reads dark in Godot (by the art); 2D damage numbers vs moving 3D camera, white number on white flash,
  reserves near the camera as large as active fighters (stage 4).
- 2 DONE (merge 672ab52 on main, zip Downloads\tubbytopia_stage2.zip 3.6 MB / 359 entries, fresh-import check of
  the zip: import + 200 frames 0 errors). Final full check PASS: 9 smoke (smoke_8_ui scans W=0 H=0 L=0, 50 pets
  6.9 ms), 97 tests, 18 shot scenes, gdlint 0, all 0 warnings. Next: stage 3 after the user's «дальше» (screens in
  depth; stage 3 items deliberately left: prep screen, HP plates next to fighters + status turns, skill accuracy/
  x2 tags, turn indicator, log feed, result count-up, «Сдаться?», lab picker grid/reveal, home sort/filter/rename/
  stat bars/mini-portraits, legend silhouettes/detail). Then APK (stage 7 first build) right after stage 3.
  Carry-over: theme is set on Main.tscn + root window (NOT gui/theme/custom: a clean import logs 60 errors because
  the theme loads before fonts/SVGs are imported); ThemeGen patched to extend RefCounted (regenerate with
  `--headless --script res://ui/theme_gen_run.gd`); sound/music toggles mute buses Music/SFX (sounds = stage 6A);
  phone layout preview on PC: run with `-- --ui-compact --ui-scale=1.5`.
- 3 DONE (merge 359564c on main, zip Downloads\tubbytopia_stage3.zip 3.7 MB / 410 entries). Final full check PASS,
  all 0 errors/0 warnings: import/run/winrun, 9 smoke (smoke_8_ui scans A=0 H=0 L=0 G=0, compact primary actions
  above the fold, 50 pets 6.86 ms), 116 tests (balance 64 % / 61 % unchanged), 20 shot scenes, gdlint 0.
  Zip fresh import on this PC: 1-3 «Safe save failed» for EDITOR metadata in .godot/editor while importing the legend
  glbs (Windows Defender real-time scan holds the fresh file; check.ps1's fresh import never hits it); imported
  scenes complete, 200 frames 0 errors, reopening the same copy 0 errors -> harmless, mention to the user.
  NEXT: stage 7 first APK after the user's «дальше» (spec lines 211-224); then stage 4.
  Carry-over: ui/reveal_overlay.gd 998 lines (split before stage 4 touches the reveal); Tubby3D/Legend3D setup()
  twice in one frame frees meshes GLES3 still draws (make it safe); compact battle plate names ellipsize (OK);
  practice energy 100 both sides (user choice pending).
- 4 DONE (merge 099903b on main + 5a7d051 preset code 2). APK Downloads\telepuztopia-1.0-2.apk (30.2 MB, code 2,
  same key CN=Telepuztopia -> installs over code 1), zip Downloads\tubbytopia_stage4.zip (3.8 MB / 453 entries).
  Full check: import/run/winrun, 12 smoke, 148 tests (balance 64 % / 61 %), 26 shot scenes, gdlint 0, all 0/0 after
  the orchestrator fixed shot_arena_a (HP bars glide 0.35 s: wait 0.6 s after _prepare_deterministic_duel).
  Files now: tubby_rig 692 (+rig_overlay_2d 204, tubby_rig_draw 134), tubby_3d 780 (+tubby_3d_kit 269),
  battle_arena 722 (+ui/battle/battle_arena_view 311), battle_choreo_3d 747 (+battle_legend_choreo_3d 324).
  NEXT: stage 5 «персонажи и арты» (spec lines 178-190) after the user's «дальше»; APK -Bump (code 3) at its end.
  Carry-over: phone checklist + possible first-use shader hitches (user to report); practice energy 100 both sides
  (user choice pending); attack-follow camera can show a cut reserve at the frame edge (minor).
- 6Г DONE (merge cebd186 on main + 5439440 preset code 7). APK Downloads\telepuztopia-1.0-7.apk (30.5 MB, code 7,
  same key, permissions still only VIBRATE), zip Downloads\tubbytopia_stage6g.zip (4.0 MB / 570 entries). With 6Г the
  whole spec (stages 0-7) is done. NEXT: wait for the user (phone feedback: splash/tutorial on a fresh install, the
  gallery copy of a postcard on Android 10+, snow, quips, 2D mode pets upright now; practice energy 100 both sides is
  still the user's call). Implementers = Neon as `worker`.
- 6Г history (user «дальше» 2026-12-07). Branch wip/stage6g-agents, contract .tools/stage6g_contract.md.
  Orchestrator pre-work e9c8353 (base for the audit: 25534ac, stage start 2026-12-07 13:34; tests/test_stage6g_rules.gd
  17 tests green): Season (October = colour 3 «Хэллоуин» +20 weight ~25 %, Тыквенный дух weight 4 in random mutation
  picks; December = sky "snow" + Ледяные шипы weight 4; wild enemies unchanged; off-season picks bit-identical; the
  test runner + smoke_base pin month 6), BattleQuips (one line per turn, cooldown 3 turns, never on ult turns, own RNG,
  SHOW_SEC 0.8), TutorialSteps (team / battle / breed / goal) + CoachTarget tags (team, fight, breed, legends, tab_*),
  CardExport (user://cards/card_<uid>_<date>.png + Android copy to Pictures/Telepuztopia, open folder on desktop),
  GameData: favourites ("fav", can_release false, sorted_roster favourites first), tutorial_step (save key
  "tutorial", new game 0, old saves DONE), main._apply_sky sets "snow". Agents (worker, omniai/gpt-6-astra#max, probe
  OK): S splash + coach + settings row, B quips + snow + lab season banner, K heart + nick/breed + postcard dialog.
  Pre-work full check: everything green except test_save v2-migration diff (fav + tutorial keys) -> fixed in
  tests/test_save.gd. Agents launched ~13:50: S ses_dafae3c1affevj93zjHAlnUS1F, B ses_dafae117fffeJUwz0BgweFIi7G,
  K ses_dafade821ffeCbmAK5xwB2iSbU (follow-ups MUST pass the sessionID). ~14:00 all three hung on Astra HTTP 524
  retries (most files already written). USER 14:10: «используй нейончиков дальше вместо чат гпт» -> implementers from
  now on = `google/antigravity-gemini-4-neon-xhigh` as agent `worker` (probe OK «Gemini 4 Neon (XHigh)»). Switched
  the SAME sessions with a follow-up + model param: OpenCode logs "model-switched" and the pending retry continues on
  Neon with the full context (no abort tool needed). All three PASS on Neon (S 283 tests, B 283, K 7/7 own).
  Integration: registered icons finger / heart_outline / postcard / pumpkin (+ .import); postcard wording «Ступень» /
  «Основатель» / «Пассивки»; FOUND + FIXED an old 2D bug (since 6Б): a mirrored TubbyRig (Lab right parent, 2D
  battle enemy) stood upside down because CreatureView._on_resized and BattleArenaView set `scale` on a rig whose
  basis _apply_facing had mirrored (Godot re-composes rotation PI + scale (s,-s)) -> both set the whole Transform2D
  now + test_mirrored_2d_rigs_stay_upright. Full check (40 min): import retry, run, winrun, all smoke (smoke_8 0
  issues, 50 pets 6.91 ms), tests 284/284 (64 % / 61 %), lint 0, shots all PASS except shot_stage6a_focus first set
  (normal_night: 9 focus-owner checks) -> alone PASS + windowed/headless probes keep the focus on MutateBtn: the real
  mouse moving over the shot window releases the gamepad focus (environmental). Audit (--code 25534ac): AUDIT OK
  (595 calls, 0 outside/network/sensitive/blocks); CODE: 6 findings, all in orchestrator code (card_export gallery
  dir + open folder, rules-test PNG cleanup) - reviewed, intended. Old note: at integration register the new icon ids
  (ui/ui_icons.gd IDS + tests/test_icons.gd) and generate their .import in the real folder (`--import`).
  After 6Г: report + APK -Bump (code 7).
- 6В DONE (merge 1f0ea5e on main + 2e4a4eb preset code 6). APK Downloads\telepuztopia-1.0-6.apk (30.4 MB, code 6,
  same key), zip Downloads\tubbytopia_stage6v.zip (3.9 MB / 539 entries). Full check PASS (18 smoke incl.
  smoke_16_goals_data / 17_goals_tab / 18_stars_popups, all shots, lint 0, 50 pets 6.91 ms) + tests 242/242 twice
  (the gamepad battle-focus test is timing-sensitive: waits up to 20 s now and prints the focus owner on failure);
  balance 64 % / 61 %; audit (--code 61b9e50) AUDIT OK + CODE OK. Implementers were omniai/gpt-6-astra#max.
  NEXT: 6Г «Мелкие радости» (spec line 204+: заставка, обучение, реплики в бою, избранное и имена, открытка,
  сезонные события) after «дальше». Carry-over: split scripts/tubby_rig.gd (918) and scripts/tubby_3d.gd (939)
  before growing them; check.ps1 -Tests now takes ~5.5 min (default timeout 600 s); phone checks.
- 6В history (user «дальше» after 6Б). Branch wip/stage6v-agents, contract .tools/stage6v_contract.md.
  Orchestrator pre-work (FINAL, tests/test_stage6v_rules.gd, 211 tests green): RuPlural, BattleStars (3rd star =
  <= 3 * enemies + 1 turns; calibrated by a probe: ~50 % of on-curve wins are that fast, only ~15 % of wins have no
  losses), BattleTally (per-battle crits / ults / KO elements / losses), CollectionBook (72 entries = 55 combos + 10
  muts + 7 variants, milestone every 10: 60*i custard + 1-2 mutagen), DailyQuests (10 kinds in 3 groups, 3 per day
  deterministic from the day key, login streak 7-day growing gift 30..150 + mutagen), Achievements (28, custard
  rewards ~6000 total). 5th tab "goals" «Цели» registered (main.gd TAB_ORDER/_screens, NavBar.TABS, placeholder
  screens/goals.*). Design: mutagen becomes also free doses (rewards) used before custard; achievements credit
  custard at once + top toast; quests/milestones/gift are claimed. Agents (worker, Sol xhigh): D data
  (GoalsState + GameData wiring + BattleArena tally + Lab doses), C «Цели» tab (quests, Пузипедия table, achievements,
  nav badge, RewardLine/StreakStrip widgets), S stars (result + ladder), achievement toast, daily gift dialog, reveal
  «Новое!», main.gd flow. After 6В: report + APK -Bump (code 6).
  Pre-work commit 7f68b50 (base for the audit: 61b9e50, stage start 2026-12-04 15:25). Agents launched 15:26 as
  `worker` on omniai/gpt-6.2-sol#xhigh: D ses_dbec4fb6cffeLnFjK4xHyrSZtV, C ses_dbec4c539ffeeS3M66MGwsjii4,
  S ses_dbec495bbffeo2HcQf6fTsHqA7 (follow-ups MUST pass the sessionID).
  2026-12-05/06: OmniAI dropped the 6.2 models («Model "gpt-6.2-sol" is not supported by any configured account in
  this group», also gpt-6.2-astra and gpt-6; openai/gpt-6.2-sol direct = 401, no account). User chose «Astra 6
  xhigh or max» -> implementers = `omniai/gpt-6-astra#max` (probe OK, says «GPT-6 Astra"). Same three sessions
  relaunched on it 2026-12-06 ~19:30 (audit --since stays 2026-12-04 15:25: the failed runs made no tool calls).
  All three finished (~1 h). D: scripts/goals_state.gd (+ goals_book / goals_daily / goals_codec), GameData API +
  hooks, save key "goals" (SAVE_VERSION 3), BattleArena tally, Lab free doses. C: screens/goals.* + ui/goals/*
  (RewardLine, StreakStrip, quests, the 55-cell triangle with lazy portraits + silhouettes, achievements), nav
  badge, tab_goals.svg. S: result stars + trial best/new record, ladder stars, AchievementToast (layer 40, batch
  >= 3), DailyGiftDialog + main.gd flow (offline first, never first launch, defer battle/reveal), reveal «Новое!».
  Orchestrator fixes: old exact-custard tests (test_case.without_achievement_rewards(), smoke_1 counts the
  achievement custard). Full check: everything PASS except test_stage6a_gamepad battle focus (intermittent: D's
  and my run failed, C's and S's passed; a 4-run probe always refocused SkillBtn_0 after ~5.6 s) -> diagnostics
  added to the test message, re-running. Audit (--code 61b9e50): AUDIT OK (680 calls) + CODE OK (78 files).
- 6Б DONE (merge 8948314 on main + 62a514c preset code 5). APK Downloads\telepuztopia-1.0-5.apk (30.3 MB, code 5,
  same key), zip Downloads\tubbytopia_stage6b.zip (3.9 MB / 495 entries), pet.wav added to
  Downloads\telepuztopia_sounds. Full check PASS (15 smoke incl. smoke_13_audio / 14_yard / 15_return, 202 tests,
  64 % / 61 %, all shots, lint 0, 50 pets 6.88 ms); audit (--project-only --subagents-only --code 7365e31) AUDIT OK +
  CODE OK. Yard frame cost (desktop, 50 pets): 2D 7.12 ms / 3D 3.83 ms visible vs 5.70 / 2.30 frozen.
  NEXT: 6В «Коллекция и цели» (spec lines 199-203: Пузипедия, daily quests + login streak, 20-30 achievements,
  battle stars) after «дальше»; implementers = agent `worker` on omniai/gpt-6.2-sol#xhigh (new contract rules:
  project-relative paths, .tools/logs, harness only, NEED FROM INTERNET).
  Carry-over: SPLIT scripts/tubby_rig.gd (918 lines) and scripts/tubby_3d.gd (939) before anything else grows them
  (rule < 1000); the user's own top-level OmniAI sessions are NOT sandboxed (told the user); real phone checks.
- 6Б history (user «дальше» after 6А). Branch wip/stage6b-agents, contract .tools/stage6b_contract.md;
  orchestrator commit 960e9d7: shared scripts/home_life.gd (HomeLife: day 07-17 / evening 18-21 / night 22-06, sleep
  weights 1/2/4, offline custard 0 under 10 min, cap 8 h, 4 + 0.5 * team lvl per hour (8 h at lvl 20 = 112 vs a
  win 135), pet XP 5 % of xp_to_next min 3 once a day) + 3 tests (187 total). Yard goes ABOVE the pet list (between
  TeamCard and RosterSection). Agents on omniai/gpt-6.2-sol#xhigh: R poses (sit/sleep/walk/wave/facing, sleep face)
  ses_dbffe098affeLB2nLu76KGW2Oz, Y yard + petting UI ses_dbffde4b6ffe2jV5qtTKKX4iJw, T time mode (Авто/День/Ночь,
  evening sky) + «Пока тебя не было» + GameData.pet + Sfx "pet" ses_dbffdc72effenKUqZGKSDTXd0q.
  After 6Б: report + APK -Bump (code 5).
  All three PASS (202 tests). WIP aac0830. Model check (user asked): Astra is real OpenAI-class (resp_/encrypted
  reasoning ids, 5/5 blind tasks like Sol), identity not provable; Blender drones: Sol (AERIS, 479 parts,
  modifiers, but ~6 m scale + hidden V1) richer than Astra (Luma, 38 parts, realistic 0.44 m). Stay on Sol.
  Then the sandbox work above (worker agent + plugin + audit); audit of 6Б: AUDIT OK / CODE OK.
- 6А DONE (merge 9820139 on main + df99f21 preset code 4). APK Downloads\telepuztopia-1.0-4.apk (30.2 MB, code 4,
  same key), zip Downloads\tubbytopia_stage6a.zip (3.8 MB / 479 entries), 28 .wav in Downloads\telepuztopia_sounds
  for the user to listen. Full check PASS first try: 13 smoke, 184 tests (64 % / 61 %), 30 shot scenes, lint 0,
  50 pets 6.92 ms. A: 26 sounds 65-1237 ms (peaks -16..-3 dBFS), music home 20 s / battle 15.5 s at -18.4 dBFS
  (maybe quiet: user to judge), cold render desktop: all sfx 2.8 s, home 4.0 s, battle 1.2 s in WorkerThreadPool,
  cached in user://audio_cache (~0.1 s). Tab sound = theme_type_variation NavButton. G: GamepadNav (412 lines)
  intercepts input (main.set_process_input(false), forwards to main._input), releases focus on pointer input,
  disables BattleArena input while a modal is open, adds a controller «Пропустить» button to the reveal; vibration
  row now visible on PC (tooltip «Вибрация телефона и геймпада»). Orchestrator: smoke_10 asserts «Выйти» unfocused
  for touch/mouse/Esc paths and «Остаться» focused for a joypad-B chain.
  NEXT: 6Б «Живой Супердом» (spec lines 194-198: дворик, гладить, время суток, «пока тебя не было») after «дальше».
  Feedback to ask: sounds/music by ear, vibration strength, gamepad on PC.
- 6А history (user «дальше» after stage 5). Branch wip/stage6a-agents, contract .tools/stage6a_contract.md
  (eac3571). Audit: buses Music/SFX + Settings sound/music/vibration toggles + Settings.vibrate (mobile only) +
  VIBRATE permission existed; no sounds/music at all; battle keys go through actions (joypad events added in code
  work without touching battle_arena.gd). Agents on omniai/gpt-6.2-sol#xhigh: A sounds + music + call sites
  ses_dc2d54506ffeNkQ8MTuiudP4Wz, G gamepad + focus + joypad rumble ses_dc2d5280effe0btNOdBiy0mwzJ.
  After 6А: report + APK -Bump (code 4); A exports .wav to <shots>/sounds -> copy to Downloads for the user.
- 5 DONE (merge 7a25f2f on main + d4f0230 preset code 3). APK Downloads\telepuztopia-1.0-3.apk (30.2 MB, code 3,
  same key), zip Downloads\tubbytopia_stage5.zip (3.8 MB / 466 entries). Full check: everything 0/0 except
  smoke_9_consts (guard needed the deliberate SAVE_VERSION 3 -> CHANGED map) and shot_stage5_arena2d (read
  roster[8] -> builds founders); after the fixes all 12 smoke + that shot rerun green in full order.
  Sol trial verdict: not worse than Neon (complete work, strict file ownership, real measurements; 3 orchestrator
  fixes: variant eyes/skin in hybrid_palette, roster-dependent shot, smoke_9 guard). Provider: #max overloaded,
  one ~70 min outage; xhigh worked. -> stage 6 on omniai/gpt-6.2-sol#xhigh, Neon as the fallback.
  NEXT: stage 6 group 6А «Звук и отдача» (spec lines 190-193) after the user's «дальше»; report after EACH group
  (6А, 6Б, 6В, 6Г); APK -Bump at the end of each group? (ask/decide: at least at the end of stage 6).
  Carry-over: phone checks (heat, first-use shader hitches, new colours of old hybrids); practice energy 100 both
  sides (user choice pending).
- 5 history. Branch wip/stage5-agents, contract .tools/stage5_contract.md; orchestrator commit cba107f: shared
  scripts/creature_look.gd (CreatureLook.details: tier signal II shine / III wings|cloak by uid parity / IV crown +
  small ring, max 3 big extras, look_small < 120 px hides ring + cloak) + scripts/color_mix.gd (OKLab) + 7 tests
  (155 total). Agents on omniai/gpt-6.2-sol#max: R 2D rig ses_dc445380bffeMwneLGWX8RoKOY, M colours/3D/portraits/
  2D arena backdrop ses_dc44513eaffeh5EdxrXhqE7d0H, K ArtCard + holo ses_dc444f1f4ffeucYoxbcti1uD7m.
  Audit: «Производительность» (bake portraits) already done in stage 3; 3D arena already tinted + vignette.
  ~14:50: all three hit «Service temporarily unavailable» on #max (R/K twice); resumed in their sessions on
  omniai/gpt-6.2-sol#xhigh (max looks overloaded). Work so far is uncommitted in the tree (all 3 agents).
  xhigh failed too (R, K) -> OmniAI down; nothing written since 14:45. Automation aut_23bf8c888001IAgEtMD72fGxx1
  at 15:14 retries R first, then M/K; if it still fails -> ask the user (wait vs Neon / Opus high).
  15:18 still down -> user chose «Ждать OmniAI». Recurring automation aut_23c18634f001ESVB3d22swi8Ln every 30 min
  (first 15:59, expires 21:30): resume R, if alive resume M + K and delete the automation.
  16:00 OmniAI back: R alive (wrote files), M + K resumed on #xhigh, automation deleted. Down time ~70 min.
  All three DONE (R/M reported FAIL only for test_stage3_data SAVE_VERSION==2 -> orchestrator set it to 3).
  Orchestrator fix in M's hybrid_palette.gd: keep the old variant looks (v5 red eyes, v3/v5 pale skin) + test.
  172 tests OK, balance 64 % / 61 %. R: MSAA 2D does nothing in GL Compatibility 4.3 (0 intermediate pixels at
  4x) -> AA outlines kept, no gaps; 6 rigs 16.4 -> 14.4 ms, 2D bake 1.78 -> 1.83 ms. M: 2D bake 1.04 ms, 3D warm
  3.78 ms, 50 pets 6.91 ms. K: ArtCard in grid/profile/reveal/hero/mega + ult cut-in, 12 holo cards 1.45 ms.
  Full check was cut by a power outage (~17:00) -> WIP commit, rerun.
- 4 history (user «дальше» after stage 7). Branch wip/stage4-agents, contract .tools/stage4_contract.md
  (R rigs 2D+3D, E effects/UI juice, B battle integration in 2 phases). Audit: 3D beats/KO dissolve/status loops/
  victory happy/reveal (line 177) exist; missing: 2D rig items (inertia idle, antenna spring, gaze, phase jump,
  hit_flash COLOR bug, ko/enter/status), HP ghost bar, number kinds + camera follow, trauma shake wrapper, mega
  cut-in stripe, 10 element particle presets, custard count-up + coin flights, level-up/mutation happy, reserves size.
  After the stage: APK with `.tools\build_apk.ps1 -Bump` (code 2).
  Agents (Neon, fresh): R ses_dc9c3cb7affeZc3NQLpdwm5AMS, E ses_dc9c3b250ffeQy7ynR0l26uLq8,
  B ses_dc9c39580ffes9dVMko5ebQbEB (phase 2 = relay R + E «PHASE 1 DONE» APIs to B via its session).
  B phase 1 PASS (beat consts WINDUP 0.12 / DASH 0.08 / HITSTOP 0.07, crit 0.12 / RETURN 0.25 in battle_choreo_3d,
  hitstop scaled by time_scale, magic projectiles for all elements, stage_host (VBox child) -> stage (plain Control,
  shake wrapper), reserves RESERVE_SCALE 0.72 + moved back + _sync_reserve_platforms at runtime, play_victory /
  play_level_up with «Ур. X!»). Asked B to check brown puffs in the lower-left foreground of beats_3d_impact.png.
  R phase 1 PASS (2D inertia idle/antenna spring/gaze/phase/hit_flash fix/ko/enter/status overlay; 3D antenna
  inertia, phase, double setup() safe via retiring kits; reveal verified). R asked to split tubby_rig.gd (997) and
  tubby_3d.gd (982). R API relayed to B (phase 2, R part). E: numbers enlarged (damage 26 px, crit 31, eff 28,
  heal 23, weak/miss/status 21 at 1280x820; compact x0.8); E final check running -> relay E API to B.
  E PHASE 1 DONE (fx_manager pop_number/add_trauma/set_shake_target/play_mega_cutin/burst_element, ui/fx/
  floating_number.gd + mega_cutin.gd, scripts/particle_presets.gd, hp_plate ghost/pulse/heal, TopBar count-up,
  UiFx.fly_custard, home mutation happy) -> relayed to B. Orchestrator fixed smoke_4_loop_ui (wait 1.3 s for the
  refund flight before the HUD check; PASS). R got «Forbidden» (Neon quota?) at 12:53 AFTER finishing the split
  (tubby_rig 692 + rig_overlay_2d 204 + tubby_rig_draw 134; tubby_3d 780 + tubby_3d_kit 269; lint 0) -> orchestrator
  verifies R's checks itself. Asked B to split battle_arena.gd (990) / battle_choreo_3d.gd (979) to <= ~850.
  B also got «Forbidden» ~12:55 in the middle of phase 2 (R + E API integration, splits). User: «Ждать Neon».
  Automation aut_23664f079001BdGuCFjxxQOmPz fires at 17:10 (+02:00) -> resume B via its session (see the prompt).
  Orchestrator meanwhile: R split verified (148 tests, smoke_5_3d, shot_rig2d/3d/reveal, lint 0); B's partial phase 2
  already wires pop_number / add_trauma / set_shake_target / play_mega_cutin (awaited) / burst_element /
  look_at_point / play_enter (2D + 3D) / finish_attack / set_status_look / clear_cutins+particles. Fixed in B's
  ui/battle/battle_presenter.gd: pop_num passes `_anchor_at.bind(side, off)` (returns null when the arena is gone)
  instead of a lambda capturing the arena («Lambda capture at index 0 was freed» in smoke_6/11) -> tell B not to
  revert it. All 12 smoke + 148 tests green; WIP commit 3df1140. B left: verify phase 2 completeness (level-up «Ур. X!»
  via pop_number), brown puffs in beats_3d_impact, split battle_arena.gd (990) + battle_choreo_3d.gd (979), 2D
  sequences in shot_battle_beats/test_stage4_battle, report.
  17:44: automation fired, B resumed in its session with these 5 items (the anchor fix not to revert).
- 7 DONE (merge c4eb373 on main, 2026-12-02). APK Downloads\telepuztopia-1.0-1.apk (30.1 MB, code 1, signed
  CN=Telepuztopia SHA-256 74420b32..., 571 entries), zip Downloads\tubbytopia_stage7.zip (3.7 MB / 441 entries; fresh
  import: 1 «Safe save failed» (Defender, harmless as in stage 3), 200 frames 0 errors, reopen 0 errors).
  Full check: import/run/winrun, 12 smoke (numeric order now), 128 tests (balance 64 % / 61 %), 21 shot scenes,
  gdlint 0 (scripts/tests/ui/screens; .tools/smoke has 38 old+new long-line issues, never in lint scope).
  Final export once failed with «Не удалось распаковать временный невыровненный APK» (Defender held
  %LOCALAPPDATA%\Godot\tmpexport-unaligned*.apk while a zip check ran in parallel) -> build_apk.ps1 retries once.
  NEXT: stage 4 after the user's «дальше» (spec line 156); rebuild the APK at the end of EVERY later stage:
  `.tools\build_apk.ps1 -Bump -Out $env:USERPROFILE\Downloads\telepuztopia-1.0-<code>.apk` (commit the preset bump).
  Carry-over: the phone checklist (spec 219-224) is the user's (no device on adb, emulator needs admin: offer);
  Godot 4.3 GL Compatibility compiles shaders on first use -> possible first-time hitches on phones (consider a
  warm-up in stage 4/5); Tubby3D/Legend3D setup() twice in one frame (general fix still pending); compact battle
  plate names ellipsize (OK); practice energy 100 both sides (user choice pending).
- 7 history (user «дальше», 2026-12-02). Branch wip/stage7-agents, contract .tools/stage7_contract.md.
  Toolchain installed (user folders, no admin): JDK C:\Users\HomePC\AppData\Local\Programs\Temurin\jdk-17.0.21.1+2,
  Android SDK C:\Users\HomePC\AppData\Local\Android\Sdk (cmdline-tools latest, platform-tools, build-tools 34.0.0;
  Android SDK licenses accepted by sdkmanager), Godot 4.3 templates %APPDATA%\Godot\export_templates\4.3.stable
  (ONLY android_debug/release.apk + version.txt, range-downloaded from the 1 GB tpz), Godot debug keystore
  %APPDATA%\Godot\keystores\debug.keystore, editor_settings-4.3.tres java/android paths set (backup .bak_stage7).
  Release key (outside the repo): %USERPROFILE%\.android\telepuztopia\release.keystore + release.txt (keystore=,
  alias=telepuztopia, password=); the user must back it up. Build: `.tools\build_apk.ps1 [-Bump] [-Rev HEAD]`
  (temp copy, import, --export-release with GODOT_ANDROID_KEYSTORE_RELEASE_* env, apksigner + aapt2 checks).
  Version code: 1 for the first delivered APK; -Bump for every later delivered build.
  Orchestrator did: scripts/platform.gd (Platform.is_phone, --phone), ScreenBase.on_app_paused/resumed,
  GraphicsQuality.particle_scale/count, UiWindow --safe-area=L,T,R,B, project.godot quit_on_go_back=false +
  import_etc2_astc, export_presets.cfg, assets/app_icon (tools/make_app_icons.gd), README/instructions (todo).
  Agents (Neon, fresh sessions): S shell ses_dca3db9d0ffeuVCMcbAuE7zM8C, B battle+fx ses_dca3d9f3dffeVj0m1GXSBTDvQL,
  U screens+touch ses_dca3d8771ffeeg92JL2NE63650. No phone on adb; emulator impossible without admin (no WHPX /
  AEHD; i7-3930K VT-x on) -> offer to the user, phone checklist is the user's.
  Trial build (commit 0f1ab40, before agent work): 71 s, 30.0 MB, v1+v2+v3 signed (CN=Telepuztopia), package
  com.telepuztopia.game 1.0/1, minSdk 21 / target 34, label «Телепузтопия», VIBRATE, arm64-v8a only, GLES 3.0,
  screenOrientation userLandscape (11), 563 entries, no tests/. 4.3 template: adaptive icon = background +
  foreground only (no monochrome -> no Godot robot in themed icons; launcher option does not exist in 4.3),
  Android 12 splash uses our foreground, GodotAppMainTheme sets no cutout mode (system letterboxes the cutout).
  README_ANDROID.txt = the user's instructions (spec line 218).
  B PASS (particles via particle_count, battle pause = BattleArena subtree PROCESS_MODE_DISABLED + _process-driven
  _wait/_wait_skippable instead of SceneTreeTimers, 2-frame resume, arena back levels, key hints, compact skill
  buttons 74 px); review: Back on a PRACTICE result started a new practice (again_pressed) -> sent B a fix (Back on
  any result = prep, lost trial = prep with that trial; never a fight). U PASS (reveal split 805+339 ui/reveal_fx.gd,
  back everywhere, MOUSE_FILTER_PASS touch scrolling, rename above the keyboard, safe-area wrappers, smoke_12 58
  checks). U's workaround to REMOVE after S sets main.gd content_box PASS: screens/home.gd:69-70 and
  screens/legends.gd:39-40 (`if get_parent() is Control and ... "ContentStage": ... MOUSE_FILTER_PASS`).
  B fix done (BattleResult.back_pressed -> arena _close_result_to_prep; smoke_11 checks practice + lost trial).
  S PASS (main back_pressed + WM_GO_BACK_REQUEST + per-frame guard, ui/quit_dialog «Выйти?» (Остаться default,
  quit_handler hook, never on iOS), APPLICATION_PAUSED/RESUMED/WM_CLOSE save + screens notified, Settings
  battery_saver/target_fps/apply_fps (headless 0), «Экономия батареи» row + assets/icons/battery.svg, symmetric safe
  margins + 1 s poll on real phones, content_box/ContentPad PASS, smoke_10_mobile, shot_mobile 12 PNGs 1600x720 x1.5
  --phone --safe-area=96,0,96,0). Orchestrator: S had switched the smoke_8 50-pets metric to Performance.TIME_PROCESS
  = WORST frame of the previous second (207 ms) -> back to wall time with Engine.max_fps lifted for the sample;
  removed U's ContentStage workaround. Commit d65eb2c, full check running (full_check_s7.log in scratchpad).
- 3 history (user «дальше»). Branch wip/stage3-agents, contract .tools/stage3_contract.md + GameData.display_name/
  nick (c4559d1, 97 tests OK). Phase 1 (Neon xhigh): D data ses_dce990950ffeDEDvYMqkG5JaHY, P portraits/theme/icons
  ses_dce98ce1dffeyIujLyBhzbGc1e, B battle UI ses_dce9899f7ffepVSBep6JH91v49. Phase 2 after D+P «PHASE 1 DONE»:
  A (arena prep/result/surrender + main routing), H (home), L (lab + reveal), G (legends) = new sessions with
  the same preamble (read contract §1/§2/§3 <owner>, spec lines, tools, harness rules, report format).
  PAUSED: all three ended "Forbidden" (Neon quota) ~13:50. Partial work committed 81a88c1 (pushed): D = every §2.1
  function + tests/test_stage3_data.gd written (its own check: smoke 1-9 OK, tests/lint result unknown); P = theme
  variations + 13 icons + IconChip.set_clickable done, Portraits NOT started (no ui/portrait_cache.gd); B = ui/battle/
  components created but battle_arena.gd mid-split at 1330 lines (over the gdlint limit). Asked the user: wait for
  Neon or switch to Opus high. RESUME recipe: ping Neon; send each session «you were cut off by quota; your partial
  work is in the tree (git diff c4559d1 -- <your files>); continue your task from the same prompt, fix what you left
  broken»; if sessions expired, new sessions with the same prompts + that note.
  User chose «Ждать Neon» again. Orchestrator review of D's partial work (its own check log): smoke 1-9 OK, tests
  110/111 — only test_recipe_parents_performance_200 failed (32 ms > 20 ms, machine loaded by 3 checks); gdlint:
  game_data.gd _is_better_recipe_candidate max-returns. Logic reviewed OK (rename/sanitize, sorted_roster,
  legend_progress, recipe_parents bucket method is exact, mutate lock/distinct reroll). Relay to D on resume: compute
  p_pair/p_tier in closed form from (count lo, count hi, tier) or memoize per bucket pair instead of building
  _pair_dist/_tier_dist dictionaries ~2000 times, skip a-buckets with neither element, aim <= 10 ms idle; fix the
  max-returns lint. B's lint at cut-off: 16 problems (battle_arena.gd 1330 lines, hp_plate.gd definitions order, …).
  RESUMED 15:05 (user «продолжай», Neon ping OK): D, P, B continue in the same sessions with the notes above.
  D DONE (PHASE 1 DONE, 111 tests, recipe_parents ~3 ms, lint 0). P's Portraits API exists (finishing tests/shots).
  Phase 2 launched early (~15:45) with the shared brief .tools/stage3_phase2_brief.md (hooks first): A arena/shell
  ses_dce424b72ffeRBbq71PZBKYMjm, H home ses_dce422303ffe155BLx9tJW2Jeg, L lab+reveal ses_dce41f802ffeYFBSRY0OFZX2q6,
  G legends ses_dce41d3dcffeuz426Mw018y3j7. After merge: remove the unused LegendsScreen.trial_requested signal.
  P PHASE 1 DONE (115 tests; bake 3D ~11 ms, 2D ~0.6 ms; 50-pet home 1.8 ms mean after baking). Sent P a polish
  round: 3D portrait edges aliased (supersample/MSAA, fringe-free alpha) + legend framing too wide (wings shrink the
  face). check.ps1: -Scenes now takes a comma list (via -File it arrived as one string).
  P polish done (supersample 2x + MSAA, head-torso legend framing; looks right) but bake cost rose (3D 18 ms, 2D 6.9
  ms: GDScript per-byte un-premultiply loop). Speed fix (GPU post pass, blend_disabled shader) runs in a NEW session
  P2 ses_dce31a885ffeEphEryX0JFcafu (started without sessionID by mistake, then given full context).
  LESSON: follow-ups MUST pass sessionID (a review for B also went to a fresh session ses_dce2fb9c6ffe…, stopped
  before it touched anything).
  G DONE (legends grid: 0 CreatureViews, portraits/art, silhouettes + lock + progress chip; LegendDetail overlay with
  one lazy CreatureView, recipe track, recipe/practice buttons; shot_legends 12 PNGs reviewed = premium, accepted).
  G saw 4 `ERROR: Parameter "material" is null` (gles3 material_storage) in a windowed practice run -> asked B.
  Relayed to A: trials_panel.gd:89 GameData.SUPREMES -> SUPREME_LEGENDS. B review sent: log line cut at 1280,
  compact skill names ellipsized, enemy plate vs reserve heads at 1600/1800.
  H home reviewed (accepted; polish sent: 2-line card names, «Команда заполнена»). L DONE (lab accepted: facing
  parents, preview with pair %, RarityChanceBar, MutagenToggle, picker; reveal 2.5-3.5 s) -> polish sent: capsule
  looked like a Poké Ball (make an on-brand egg/TV capsule), flat opaque rays (radial falloff + additive), and a
  WARNING(leak) at exit of shot_reveal.
  H DONE (smoke_8_ui A=0 H=0 L=0 G=0, 50 pets 6.89 ms, shot_home 50 portraits avg 5.3 ms; StatBars fixed scales
  [380,340,340,360,360]; SortFilterBar compact popup; CreatureView rarity rim + 2D platform). A reviewed (prep, trials
  panel, result with per-fighter XP: good) -> polish to send with A's report: duplicate «Победа» chip next to the
  «Победа!» header, trial 5 name ellipsized in the trials panel.
  A DONE (prep/trials/surrender/result, routing, smoke_1/4/8 + shot_arena_flow, 115 tests, lint 0) -> sent: smoke_1
  exit WARNING(leak) is NEW (stage 2 had 0) find with --verbose; drop the duplicate «Победа» pill; wrap trial titles.
  Relayed A's request to B: arena tab now opens the prep, battle smokes/shots must start battles programmatically.
  PAUSED 15:55: Neon «Quota protection: over 90% usage, resets in ~4h» (soft_quota_threshold_percent). Snapshot
  115643a pushed. Pending on resume (same sessions, sessionID!): L reveal polish (capsule not Poké Ball, rays falloff,
  shot_reveal leak); A smoke_1 leak + «Победа» pill + trial title wrap; B finish (log width, compact skill names,
  plate vs reserves, material-null errors, battle smokes/shots -> programmatic start, surrender asserts); P2 GPU
  post-pass bake speed. Then orchestrator: full check, PNG review, remove LegendsScreen.trial_requested, commit,
  merge --no-ff, push, zip tubbytopia_stage3.zip, report; then stage 7 APK.
  Partial full check ~16:00 (cut by a server restart after smoke_9): import/run/winrun clean; smoke_1 + smoke_8 SCRIPT
  ERROR Array->Array[int] at ui/reveal_overlay.gd:942 (L); smoke_6 warning «non-equal opposite anchors» (B);
  smoke_1 warnings=0 that run; smoke_8 scans A=0 H=0 L=0 G=0, 50 pets 6.92 ms. Orchestrator removed
  LegendsScreen.trial_requested (7244f3d). RESUMED 19:30 (user «продолжай», Neon OK): L, A, B, P2 in their own
  sessions with the pending items + these findings.
  Quota protection hit again at 19:31 (ping had passed); an automation timer resumed L/A/B/P2 at 20:04 (Neon OK).
  P2 DONE: GPU post pass ui/portrait_post.gdshader (blend_disabled; 2x2 box downsample + un-premultiply + 2-ring
  alpha-edge bleed), MSAA dropped (no visible gain over 2x supersampling); 2D bake 0.56 ms, 3D 11.5 ms cold /
  3.05 ms warm (readback+finalize ~0.5 ms); 116 tests; PNGs identical (checked legends zoom).
  L DONE: Array[int] fix, TV-egg capsule with antenna + glowing screen (on-brand, reviewed OK), additive rays with
  radial falloff over a darkened backdrop, reveal rewritten as a _process state machine (no Tweens/awaits: that was
  the exit leak). Carry-over: ui/reveal_overlay.gd is at 998 lines -> split it before stage 4 polishes the reveal.
  A DONE: smoke_1 leak does not reproduce (3x --verbose 0 warnings; it was the reveal Tween leak L fixed), result
  status pill only for trials («Испытание N»), trial titles wrap. Waiting for B only, then the full check.
  B DONE (battle_arena.gd 881 lines; ui/battle/{hp_plate,skill_button,battle_log,turn_indicator,platform_2d,
  battle_hud_layout,battle_presenter}; smoke_6/7 0/0, 116 tests, lint 0; bui_* reviewed: full-width log, compact
  names wrap, «Ульта!» compact). Snapshot fd2b629 pushed. 4 `material is null` gles3 errors remain on the legends
  screen / LegendDetail (shot_legends, shot_arena_ult) -> G investigating (may edit portrait_cache.gd /
  creature_view.gd since P and H are idle). Full check #1 running (scratchpad full_check_stage3_a.log).
  G fixed it: LegendDetail called CreatureView.show_creature twice in one frame -> the 2nd Legend3D.setup()
  _clear_kit() (tubby_3d.gd:597-599) queue_free'd the fresh skinned meshes while GLES3 still had their override
  materials queued. Fix in ui/legend_detail.gd only (single bind point, _shown_model_key). Carry-over (stage 4/5):
  make Tubby3D/Legend3D setup() safe against two calls in one frame (hide + free next frame), any fast rebind can hit it.
  Full check #1 snapshot predates G's fix -> rerun shot_legends + shot_arena_ult myself after it.
  PC crashed ~20:45 (user «у меня пк вылетел продолжай»). Full check #1 had reached: import/run/winrun, smoke 1-9,
  116 tests, 16 shot scenes = all 0/0 except shot_legends + shot_arena_ult (the material-null errors G fixed).
  Commit afc1dc5 (G fix + check.ps1 -ShotFilter comma list). Catch-up run: -Lint + shots legends/arena_ult/theme/ui.
  Phone review: home + legends compact OK; prep «В бой» and lab «Скрестить» are below the fold in compact -> sent A
  (sticky action row, compact prep cards, smoke_8_ui CTA-visible check) and L (sticky action row, smaller slots).
- 2 history (user «прочитай PLAN и продолжай» = go). Branch wip/stage2-agents, contract
  .tools/stage2_contract.md (770ee96). Addons checked in 4.3: ThemeGen OK (headless runner), TweenFX OK only with
  its autoload, Simple GUI Transitions FAILS (@export_tool_button = 4.4+) -> own transitions.
  Phase 1 (Neon xhigh): W-A split main.gd -> shell + screens ses_dd23f708cffewPLO7C05ro0S2K; S theme/tokens/fonts
  ses_dd23f20d9ffeUC3MbdE3chMCr8; I icons + IconChip/RarityStars ses_dd23ed2eeffeSZ2OC1aYvlZtEG.
  Phase 2 after «PHASE A DONE»: W-B (same W session: top/nav bars, transitions, settings panel, UiFx, UiWindow,
  day/night theme, smoke_8_ui + shot_ui), H (home) and L (lab/arena/legends + battle UI) = new sessions.
- Phase 1 DONE + committed fd43d9d (pushed wip/stage2-agents): S theme night/day (ThemeGen patched to extend
  RefCounted so ui/theme_gen_run.gd regenerates headless), Nunito static TTFs, ui/skin; I 62 icons (PhotoCraft CLI
  rasterised all 62 = second renderer check), star_empty hollow; W-A split, smoke_1 leak warning gone, 92 tests.
  Review notes for later polish: day BadgeLabel looks fuzzy (outline on light chip); ProgressBar % text outline.
- Phase 2 sessions: W-B ses_dd23f708cffewPLO7C05ro0S2K, H ses_dd2231943ffeEgRUAPPp5hH9A1 (shot_home),
  L ses_dd222bb46ffeFDSnqHoSmTORpN (shot_l_screens). Then: full check + smoke_8_ui scans + review all PNGs,
  commit, merge --no-ff, push, zip Downloads\tubbytopia_stage2.zip, report.
- PAUSED (Neon quota out): W-B, H, L all ended "Forbidden" mid-work, no reports; a 1-line Neon ping also
  "Forbidden". User chose «Ждать Neon» (do NOT switch to Opus without asking). Partial unverified work committed
  b55ab79 on wip/stage2-agents (pushed; 36 files, +5.7k lines): W top_bar/nav_bar/settings_panel/ui_fx/
  smoke_8_ui/shot_ui/test_ui_window/TweenFX + main/project edits; H creature_card/hero_panel/team_slot + home;
  L battle_arena/energy_gauge/fx_manager/ult_button edits (no lab/arena/legends screen edits yet). check -Smoke
  -Tests -Lint at b55ab79: import 0/0, smoke_1_main FAILS with repeated "Trying to assign an array of type Array
  to Array[int]" (owner unknown; rest of that run not read).
  RESUMED (user «продолжай», Neon ping OK): W-B, H, L continue in the same sessions; L told to fix the smoke_1
  error = battle_arena.gd:572 ternary of untyped literals assigned to Array[int].
  RESUME recipe (if cut off again): ping Neon first; then send each of the 3 sessions: «you were cut off by quota; your
  partial work is in the tree (git diff fd43d9d -- <your files>); continue your task from the same prompt, fix
  what you left broken». If the sessions expired: new sessions with the same prompts + that note.
- Order agreed: 3D-2 (3D battle) -> 3D-3 (premium legends + ult cutscenes) -> 2 -> 3 -> 4 -> 5 -> 6 -> 7
  (APK: first build after stage 3, rebuild after each later stage).

## 3D-3 DONE (contract .tools/stage3d3_contract.md) — user: «дальше но это должно быть совсем премиум»
## + «несколько режимов графики, чтобы на ПК можно было включить красивее» (-> Settings.quality, §9)
- Base commit 7a37712: GameData.ULTS (5 ults designed by orchestrator) + supreme_key; BattleRules ULT_ACTION/
  ENERGY_*/action_skill/ult_ready/ult_skill + "ult" event; Settings.quality + scripts/graphics_quality.gd presets;
  skeletons Legend3D (spawn/play_clip/...), stage play_ult/skip_cutscene/cutscene_active (TEMP max-file-lines
  disable, C removes), VFX ult_effect/legend_aura (TEMP max-public-methods disable, V removes); tests
  test_graphics_quality + stage ultimate test (58 tests green).
- Agents (Neon xhigh): R ses_dd4129091ffewWu6G09XmFyxxB (Blender legend_base module + rig + clips), U
  ses_dd4125370ffeDKS1HyYp47P1M2 (rules/energy/AI/balance + tests/test_ults.gd), G ses_dd41208a7ffextAP0y9nKfRbZX
  (Legend3D, springs, hair/face shaders, CreatureView), C ses_dd411abc3ffewIrJPQ3x36Ulaj (cutscenes, cut-in, post,
  stage split, graphics modes on the stage), V ses_dd4116836ffevqrapqOCdtbkEu (ult VFX), A
  ses_dd41120e6ffeAVfZNnAJVLbz1j (arena ult button/gauges/skip + main «Графика» selector + legend cards).
- NEXT after R reports: launch L1..L5 (one Blender agent per legend: tools/blender/legends/build_<slug>.py ->
  assets/models/legends/<slug>.glb, §2). Then orchestrator: tests/test_legend3d.gd, smoke_7_ults, shot_ults.
- Legend slugs: 8_9_4 astral_winky, 0_8_4 inferno_po, 0_3_4 solar_po, 2_6_4 cave_dipsy, 4_7_4 cryo_walten.
- QUOTA OUT: all 6 agents ended with "Forbidden" mid-work (no reports). Their unverified partial work
  (+3.5k lines: rules/test_ults, cutscene/choreo/cutin/stage_post, vfx_ults + ult shaders, legend_springs +
  hair_toon, arena/main edits) is committed on branch wip/3d3-agents (main stays at the green base). R made no
  files (Blender base not started). Local checkout stays on wip/3d3-agents.
- LEGEND MODELS (user: «для примера для саб агентов сделай 1 моделку»): R never produced files and was stopped;
  the ORCHESTRATOR built tools/blender/legend_base.py (+ build_legend_base.py -> legend_base.glb, 5.2k tris) and
  the reference tools/blender/legends/build_astral_winky.py -> astral_winky.glb (20.2k tris, 70 bones), commit
  ed6cb97 on wip/3d3-agents. Lessons: Godot culls back faces -> MeshBuilder.finish recalculates normals (face/
  screen facing -Y); compare _vs_art.png renders. Sculptors (Neon): L-inferno ses_dd372a530ffeHd649IamLGbYHL,
  L-solar ses_dd372745cffe9h9jDNFmVr0DeJ, L-cave ses_dd372439affeLTtkqKLCrcbtbF, L-cryo
  ses_dd37216aaffe63S41aVTPFRqjA. G asked to fix "Parameter material is null" with real glbs, shot framing,
  glossy fur, springs on real chains.
- Neon quota ran out again (all 5 "Forbidden"); user chose «Агенты на Opus high» (claude-agent/opus#high):
  L-inferno ses_dd36ae90fffeJhk6uFOvz0Y64K, L-solar ses_dd36abe5effeNH9pe0tNlOfDgB, L-cave
  ses_dd36a9216ffeaIM0t7Kxitpujj, L-cryo ses_dd36a667cffe4F0SH8HKLXSL4w (Neon drafts of build_<slug>.py exist,
  unverified), G continues in its session on Opus.
- Wip branch commits so far: c57d357 (A), 993c620 (G), 2646cb8 (U), fe002b2 + ac9e891 (C), 9f193e2 (V), ed6cb97,
  + the PAUSE commit below.
- PAUSED AGAIN (user: Claude quota ~90 %): all 5 wrapped up with RESULT: PARTIAL; everything committed as WIP.
  - inferno_po: 19,914 tris / 75 bones, check.ps1 import 0 errors (1 warning unread), 3 art rounds. TODO: fuller
    hair tips + tail flame licks (thin spikes now), more visible high collar + cape, check reds in Godot.
  - solar_po: 19,950 / 58, 2 rounds, check.ps1 not run, latest previews unseen. TODO: bangs, side curls look
    like tentacles, torso too yellow vs the art; no tri headroom.
  - cave_dipsy: 21,600 tris (OVER 20k) / 58, check.ps1 not run. TODO: cut ~1.7k tris (claws, chain, hat band +
    spots, cape grid), bat-like wing lobes with a bigger black area, thicker hair locks + horns, wider cape and
    stance in all clips, 2 more art rounds.
  - cryo_walten: 19,040 / 64, previews STALE (last run had no --renders), check.ps1 not run, 2 rounds. TODO:
    re-render, rounder ears, bigger shoulder crystals, hair poking through the cape front edges.
  - G: fixed the null-material error (Godot 4.3 GLES3: surface-override materials on a skinned mesh set before
    it enters the tree, then freed -> Legend3D assigns materials on NOTIFICATION_ENTER_TREE, CreatureView builds
    once), model_path() skips mesh-less glbs, toon `matte` + `fuzz_strength` (default 0), softer legend fur,
    hair keeps only the angel ring, halo/rune_ring/crown/drops/pumpkin spin/hover about their own centre
    (pumpkin chain on a spring), CreatureView fits the card (legends 0.86). Import/60 frames/70 tests/shot_legends
    0 errors; legend_3d.gd 998 lines (split before adding more). NOT INSTALLED: the new shot_legends scene (3x2
    grid, back view, 2nd pose set, runtime checks) saved as .tools/wip/shot_legends_{head,board}_part.gd.txt;
    it still needs the old _verify_springs_and_quality/_clear_world/shot functions before replacing
    .tools/smoke/shot_legends.gd. Full check (-Frames 300 -Smoke -Lint) not run.
  - legend_base.py bugs to fix (orchestrator): build_screen glass is a flat fan (fur pokes through; use rings);
    render_previews/set_pose ignore author_clips overrides; ears get no fur_mask; membrane preview 2nd colour
    must be wing2 (not wing); deleting verts mid-build shifts the vertex ranges used for skinning later parts.
  - Resume: same session ids (Opus high or Neon after reset), then the orchestrator integration steps
    (tests/test_legend3d.gd, smoke_7_ults, shot_ults, full check, merge, zip, report).
- RESUMED on Neon xhigh (user: «запусти неончиков на экстра хай»). Orchestrator fixed legend_base.py: parts are
  tagged per vertex (int layer lb_part) and begin() plugs slots freed by deletions (verified: bmesh reuses freed
  slots mid-order, which mis-skinned the hair shell vs strands in astral/inferno/solar/cryo), screen glass =
  3 rings (+112 tris), author_clips registers clips for set_pose/render_previews, ears get fur_mask, membrane
  2nd preview colour wing2, export drops loose verts/edges. Rebuilt legend_base.glb (5,344) and astral_winky.glb
  (19,956: halo ring 33x6, hair shell 24x14). Sculptors continue in their sessions (TODOs above), G continues
  (install shot_legends, palettes vs art, split legend_3d.gd, CreatureView wing fit, full check), new agent T
  ses_dd28b25efffeJ8njRMPCIuCiwl writes tests/test_legend3d.gd (tris <= 20,000) + .tools/smoke/smoke_7_ults.
- ALL 5 LEGENDS DONE (Neon): astral 19,956 / inferno 18,616 / solar 18,356 / cave 18,036 / cryo 19,314 tris;
  T PASS (74 tests, smoke_7_ults 29 checks); G PASS (legend_3d 731 + legend_look 355 lines, CreatureView fits
  local_bounds, shot_legends 3x2 grid). legend_base: screen skinned hips/spine/chest, preview temp files prefixed.
  Full check PASS (all smoke/tests/13 shot scenes/gdlint; smoke_1 exit warning = pending await on a timer).
  Review found: ult CHARGE shots break with the real models (camera inside wings, face out of frame / seen from
  behind: cut_u_carnival_charge, cut_u_eclipse_charge) -> C ses_dd411abc3ffewIrJPQ3x36Ulaj (Neon) reframes all
  ult phases + legend cinematics from local_bounds()/bone_position("head"). After C: full check, review cut_*,
  merge wip -> main (--no-ff), push, zip Downloads\tubbytopia_stage3d3.zip, stage report, wait «дальше».
- RESUMED (user «продолжай»): check of wip/3d3-agents: ult_cutin.gd:61 Color.distance_to parse error broke the
  stage/arena/main chain (C), arena 1120 + main 1008 lines (A), vfx_ults 1082 + vfx_assets 1001 lines (V),
  trial 4 = 34 % (U), lint in legend_3d/choreo (G/C); smoke_9 ULTS fixture needs a refresh after U's tuning.
  All 6 agents resumed in their sessions with these fixes + the rest of their tasks.
- PAUSED earlier: user warned the Neon quota is at ~10 %; all 6 agents were told to wrap up. On resume: read their reports / `git status` + `git diff`, run check.ps1 -Tests -Lint -Smoke, commit
  what is green (WIP commits per area), then continue each agent via its session id (or new sessions with this
  contract if the ids expired). If Neon is still limited, ask the user before switching to Opus high.

## 3D-2 DONE (contract .tools/stage3d2_contract.md), zip Downloads\tubbytopia_stage3d2.zip. History below.
## 3D-2 history — user said «продолжай» (= 3D-1 style approved)
- Agents (Neon xhigh): E ses_dd4b58355ffe9R6NAT1qEzlP5t (Blender arena_kit.glb), S ses_dd4adf225ffeSR71DeBLVy5HaR
  (battle_stage_3d/camera/world + sky/env/vignette shaders), V ses_dd4ada3a3ffeeQ4fKCPmEceyRk (battle_vfx_3d +
  Tubby3D play_cast/dissolve/idle pause/glow), A ses_dd4ad58c8ffeF3OBDbihnQpOZ2 (battle_arena.gd integration).
- Orchestrator did: skeletons scripts/battle_stage_3d.gd + scripts/battle_vfx_3d.gd + Tubby3D additions,
  main._toggle_graphics no longer restarts a running battle, tests/test_battle_stage3d.gd (6 tests),
  .tools/smoke/smoke_6_battle3d (toggle mid-battle, plates, numbers), shot_battle3d (review frames),
  check.ps1 -ShotFilter. Hit-stop must restore the SAVED time scale (shots run battles at x8).
- Portrait baking moved to stage 3 (creature_card is its first consumer).
- Commits: bca24da (arena kit), 59cdece (VFX + Tubby3D fixes), faa1afd (stage), a96b10d (arena + main).
  Full check PASS (55 tests, smoke 1-6/9, 7 shot scenes, gdlint 0). Then V split battle_vfx_3d.gd into
  battle_vfx_3d (721) / vfx_assets (668) / vfx_skills (566), no gdlint disable, and capped set_glow (warm, no
  white-out); full check PASS again.
- Measured (desktop, overview, 6 fighters): 210 draw calls, ~40k tris, MSAA 2x, SubViewport 1244x426.
- For 3D-3: battle_stage_3d.gd is at 999 lines -> put ult cutscenes in a new file (e.g. battle_cutscene_3d.gd);
  camera has play_shot(keys) keyframes; Tubby3D has play_cast/set_glow/dissolve; VFX modules split.
- Carry-over to stage 4: 2D damage numbers stay fixed on screen while the 3D camera moves (should follow the
  fighter's screen point); white number on the white hit flash is hard to read; HP bar smoothing/ghost bar.
- Open question for the user: edge reserves (pl slot 2, en slot 2) stand closer to the camera and look as big
  as the active fighters; SLOTS (battle_stage_3d.gd) + platform positions (build_arena_kit.py) change together.

## 3D-2 plan (original)
3D battle stage in a SubViewport inside the 2D arena UI: arena ground/platforms + sky backdrop tinted by the
enemy element, HSR-like placement (player team left/front, enemies right/back; active fighter forward, reserves
behind), camera rig with presets (overview, attack follow, hit punch-in, KO), replay BattleRules events with
Tubby3D actions, 2D FX/numbers positioned via camera unproject (anchor_position), 2D fallback = current arena.
Also: portrait baking (SubViewport -> texture cache by uid) for creature cards. Keep smoke names in arena
(busy, over, pl_team, en_team, pi, ei, pl_hp_lbl, en_hp_lbl, _on_player_skill, _refresh_stage, fx, stage).

## 3D-3 «Высшие легенды» (user decisions)
- Premium bespoke Blender models for the 5 legends (own silhouettes/outfits, skeleton rig, <= ~20k tris each);
  ordinary creatures stay modular.
- HSR-like ULTIMATE with an ENERGY gauge (fills from hits, ready ~every 3-4 turns): full cutscene 5-8 s (camera
  choreography, VFX, the legend's art splash from assets/art, slow-mo, flashes), tap to skip; legends' normal
  attacks = short cinematic animations 1.5-2.5 s. Needs BattleRules (energy, ult per legend), ult button +
  gauge UI, cutscene system, balance re-check. User: «должно быть совсем на другом уровне».

## User feedback / preferences to honour
- «интерфейсы фигня» -> stage 2 must be a real visual upgrade; remove ALL emoji; icons made in PhotoCraft
  (consistent style, fill + #231338 outline), theme, fonts, cards.
- Orchestrator tests everything; Neon implements; Russian UI only; no tech words; personal project: never rename
  characters/lore.

## Carry-over / known issues
- Arena: enemy name label above the player's fighter, grey HP bars, auto-start (prep screen) -> stage 3.
- Lab breed button doesn't say how much custard is missing -> stage 3. Emoji everywhere -> stage 2.
- Export (stage 7) must exclude tests/ and .tools/ (tools/ has .gdignore).
- "ObjectDB instances leaked at exit" in smoke_1 = test artefact (0 orphan nodes verified).
- Dual-element hybrids have no heal skill (get_skills_for takes 2 element skills + 2 generic) — original design.

## Decisions made (keep consistent)
- Type effectiveness counts a pure element once (x2/x0.5); dual hybrids can reach x4.
- Enemy tier = team's average tier capped by expected_tier(level) (no walls; breeding ahead pays off).
- Trials fairness = 35-70% for an on-curve team (3 x make_wild(lvl, expected_tier(lvl))).
- Star field: independent per-cell hash (prompt's formula clustered stars).
- Contracts: .tools/stage1_contract.md, .tools/stage3d_contract.md (pattern to reuse for later stages).
