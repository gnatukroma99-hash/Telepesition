# AFK-1 contract — «Idle-ядро» — orchestrator-owned
User spec: `.tools/spec_afk_ru.md` (read sections 1-6, AFK-1 is in section 6). This folder is the separate game
«Телепузтопия AFK» (branch `afk`): an idle RPG like AFK Arena, cute. Breeding is gone; pets come from a SUMMON; the
team fights the stages of the ПОХОД (campaign) in AUTO battle; an idle CHEST fills by itself; pets level up for
resources (опыт + пузи-крем). The phone (landscape) is the main platform.

References (look at them with the read tool; their text is garbage, the creatures are not ours — use our models):
`.tools/refs/afk/` R01_dolina (style), R02_portal, R03_kapsula, R04_karta_prizyva, R05_prizyv_x10, R06_pitomcy,
R07_kartochka, R08_voznesenie, R09_pohod, R10_boy, R12_sunduk, R13_bashnya, R14_turnir, R15_doska, R16_nabor (UI kit),
R17_znachok, R18_glava_01..08. Style: painted backgrounds, ornate gold frames with small gems, gold ribbons, round gold
buttons, rarity-coloured frames, warm glow, readable. Cute over epic. Do not copy the pictures, take the mood/layout.

Rules (all agents): Godot 4.3 API only, explicit types (`var x: float = d["k"]`, never `:=` from Dictionary/untyped
Array), GL Compatibility, 60 FPS on a mid phone (nothing heavy in _process, no nodes created per frame, pool/reuse,
particle counts via GraphicsQuality.particle_count(), half particles with Platform.is_phone()). Russian UI text, NO
emoji, no technical words in UI, no stubs/TODO, gdlint 0 with NO new `gdlint: disable` (max 100 chars per line, tab =
4, max 20 public methods and 6 returns per function), NEVER gdformat, files < 1000 lines (game_data.gd is a legacy
exception and orchestrator-only; do not grow scripts/tubby_rig.gd 918 / scripts/tubby_3d.gd 939 / ui/theme_gen.gd 980),
do not commit, touch ONLY your files (anything else: say it in your report). Headless runs print 0 ERROR/WARNING. Keep
every existing mechanic that is not removed here (battle flow and cut-scenes, sounds, gamepad focus, Android back one
level, app pause, touch scrolling, the yard, favourites, postcards, seasons, splash). Theme variations only (no
add_theme_*_override for styles/sizes/fonts); one-off art may draw itself in `_draw()` or use LabelSettings. Text >= 16,
touch targets >= 48 (>= 56 compact); on the phone the primary action stays visible without scrolling. Day + evening +
night, normal + compact (`-- --ui-compact --ui-scale=1.5`), phone simulation `--phone`. Numbers: CurrencyRow.format_amount.

Sandbox (you run as agent `worker`): project-relative paths only; files only with the file tools; logs go to
`.tools/logs/`; checks only as `& .tools/check.ps1 <flags> *> .tools/logs/<you>_<name>.log`, then read the log with the
read/grep tools (quick lint: `& .tools/check.ps1 -Lint -LintPaths a.gd,ui/b *> .tools/logs/<you>_lint.log`, ~2 s;
`-Scenes a,b`, `-ShotFilter a,b`; read the harness header). `-Tests` takes ~15 min: run it at the end, not after every
edit. Godot only through the harness (experiments: a probe smoke scene `.tools/smoke/probe_<you>_<name>.tscn`; you cannot
delete files: list probes and dead files in your report, the orchestrator deletes them). The three agents work in the
same folder at the same time: never edit another agent's files, re-read a shared file right before you edit it, and do
not "fix" the others' unfinished work — report it. Smoke and shot scenes share one save during a full check: never
assume roster contents, build what you need (the AFK new game has only 3 founders in the team; summon or use
`GameData.make_summoned(rar, rng)`). Look at your PNGs (read tool) and iterate until it looks premium. New icons: add
`assets/icons/<id>.svg` (64x64 viewBox, fill + #231338 outline like the others), load with `UiIcons.get_icon("<id>")`,
do NOT edit ui/ui_icons.gd or tests/test_icons.gd — list new ids in your report. If you need something from the
internet, end the report with `NEED FROM INTERNET: <what and why>`.

## 0. What exists (read before changing)
- main.gd (orchestrator): shell = sky, TopBar, ContentScroll with the screens, NavBar; tabs `TAB_ORDER` = "home",
  "lab", "arena", "supremes", "goals". The tab ids stay; the labels are now «Супердом», «Призыв» (id "lab"), «Поход»
  (id "arena"), «Высш. леги», «Цели». Modals: "ShellModals" CanvasLayer 30, GamepadNav tracks PanelContainers with
  `theme_type_variation == &"OverlayPanel"`. Back: `back_pressed()` -> screens' `handle_back()`.
- Screens extend ScreenBase (screens/screen_base.gd): on_show/on_hide/refresh/handle_back/can_leave/on_app_paused/
  on_app_resumed/uses_viewport_height/set_compact, `navigate_requested(tab)`.
- Battles: BattleArena (scripts/battle_arena.gd) turn loop, `start_battle(player_units, enemy_units, practice,
  p_trial_index)`, `_on_player_skill(idx)`, `_finish_battle(won)` (today it calls the OLD
  `GameData.apply_battle_result`), BattleRules.choose_ai_skill(me, foe, rng) (returns ULT_ACTION when the ult is
  ready), Settings.battle_speed (BATTLE_SPEEDS [1, 2] today), BattleTally summary, BattleStars.
- Old things that are going away (do not use them in new code; the orchestrator deletes them at the end): breeding
  (GameData.breed, breed_preview, breed_cost, lab_pair, set_lab_slot, recipe_parents, apply_recipe_to_lab,
  legend_progress, mutagen), trials (TRIALS, trials_done, trial_*), battle XP (xp_to_next, add_xp, battle_rewards,
  apply_battle_result, generate_enemies), the offline gift (OfflineDialog, life_state.pending_custard).

## 1. Shared rules, written by the orchestrator (FINAL, tested in tests/test_afk_*.gd; do not edit)
- `AfkRules` (scripts/afk/afk_rules.gd): CURRENCIES ["custard", "exp", "scroll", "star_scroll", "crystal"], NAMES
  (Пузи-крем, Опыт, Свиток призыва, Звёздный свиток, Кристаллы), ICONS (UiIcons ids: custard, exp, scroll, star_scroll,
  crystal), MAX_LVL 200, stars (start by rarity 1..5 = 1..5 stars, `stars_of(p)`, `level_cap(p)`: 1★ 20, 2★ 40, 3★ 60,
  4★ 80, 5★ 120), `level_cost(lvl)`, `cost_range(a, b)`, `release_refund(p)`, chest: `loot_per_min(cleared)`,
  `rates_per_hour(cleared)` {"custard", "exp", "crystal" per hour, "scroll_minutes"}, CHEST_CAP_MIN 720,
  FAST_LOOT_MIN 120, `fast_cost(used)` (0 free, 50, 100, -1 none), `resolve(raw, cleared)` (raw rewards may carry
  "loot_min" = minutes of chest loot), `power_of_stats(stats)`.
- `CampaignRules` (scripts/afk/campaign_rules.gd): 12 chapters x 20 stages (TOTAL 240), stage s is 0-based, `label(s)`
  «3-12», `chapter_of(s)` 1..12, `index_in_chapter(s)` 0..19, `chapter_name(c)`, `chapter_backdrop(c)` (a res:// jpg
  for chapters 1-8, "" for 9-12: show the night sky there), `boss_kind(s)` "" | "guard" (stage 10) | "final" | "supreme"
  (stage 20 of chapters 4/6/8/10/12, CHAPTER_LIST[c-1]["sup"] = the Supreme key), `stage_level(s)`,
  `first_clear_reward(s)` (raw), `speed_unlocked(speed, cleared)` (x3 from 40 cleared), FINAL_INDEX 19, GUARD_INDEX 9.
- `SummonRules` (scripts/afk/summon_rules.gd): KINDS ["normal", "star"], KIND_NAMES, RATES, PITY {"normal": 30,
  "star": 50}, PITY_RARITY (4 / 5), TEN_MIN_RARITY 3, COUNTS [1, 10], `cost(kind, count)`, `rate_lines(kind)`
  [{"rar", "name", "pct"}].
- `AfkState` (scripts/afk/afk_state.gd) = `GameData.afk`: `cleared`, `pity`, `summons`, `auto_battle` (save the
  toggle: set it and call `GameData.save_game()`), wallet (use GameData.currency()).
- GameData (orchestrator wiring; do not edit game_data.gd):
  - signals `currency_changed(id, value)` (custard too), `campaign_changed`, `chest_changed`, plus the old ones
    (`custard_changed`, `roster_changed`, `creature_leveled_up(uid, lvl)`, `goals_changed`, ...).
  - wallet: `currency(id)`, `can_afford(cost)`, `spend(cost)`, `grant(raw) -> added`, `resolve_reward(raw)`,
    `buy_scrolls(count)` (300 crystals each).
  - levels: `level_cap(p)`, `power(p)`, `team_power()`, `level_up_cost(p, times)` {"exp", "custard", "levels"},
    `affordable_levels(p, times)`, `level_up(uid, times) -> levels gained` (emits creature_leveled_up only — NOT
    roster_changed; saves).
  - summon: `summon_cost(kind, count)`, `can_summon(kind, count)`, `pity_left(kind)`, `summon(kind, count) ->
    Array[Dictionary]` (new level-1 pets, already in the roster; [] if short), `discovery_of(uid)` ({"combo", "tier",
    "muts", "variant"} for the pets of the latest summon; "combo" true = «Новое!»), `make_summoned(rar, rng)`.
  - Поход: `campaign_cleared()`, `campaign_next()`, `campaign_done()`, `campaign_enemies(stage = -1)` (boss last,
    deterministic, enemies have "boss": bool), `apply_stage_result(won, summary) -> {"won", "stage", "label",
    "first_clear", "reward" (resolved, already added), "chapter_done", "next_label", "stars", "star_flags", ...}`.
  - chest: `chest_pending()` {"custard", "exp", "scroll", "crystal", "minutes", "full"}, `chest_rates()`,
    `claim_chest() -> added` ({} nothing whole yet), `fast_loot_info()` {"free_left", "paid_left", "cost", "loot"},
    `fast_loot() -> added` ({} not possible).
  - goals: `daily_quests()` (each view has "reward" resolved), `daily_gift()` (resolved + "day"), `claim_quest(i)`,
    `claim_daily_gift()`, `claim_milestone()` (all return what was added), `Achievements.reward(id)` (raw; resolve it
    with GameData.resolve_reward for display), DailyQuests.gift_for(day) (raw).
  - release: `release_refund(p)` {"exp", "custard", "crystal"}, `release(uid) -> added` ({} refused).
  - mutate costs crystals: `MUTATE_COST` 30, `MUTATE_CURRENCY` "crystal"; `mutate_preview(p)` has "currency".
- `CurrencyRow` (ui/currency_row.gd, HBoxContainer built in code): `set_reward(d)` «+N», `set_amounts(d)`,
  `set_price(cost)` (red when the wallet is short), `set_icon_px(px)`, `set_short(on)`, `is_empty()`, static
  `format_amount(v, short)` «12 480» / «12,5 тыс.». Use it for every currency display.
- Icons (registered): exp (violet flask), scroll, star_scroll, crystal, chest. Assets: `assets/afk/chapters/ch01..08.jpg`
  (chapter backdrops, 1920x1080), `assets/afk/summon/lab_room.jpg` (painted lab room 1920x1080),
  `assets/afk/summon/rune_circle.jpg` (gold rune circle on BLACK, 1024x1024: draw it with an additive
  CanvasItemMaterial so the black disappears).
- Tutorial (orchestrator, scripts/tutorial_steps.gd + ui/coach/intro_flow.gd): steps "battle" (tab "arena", target
  "fight"), "chest" ("arena", "chest"), "summon" ("lab", "summon"), "level" ("home", "level_up"), "goal" ("supremes",
  "legends"). Tag your controls with `CoachTarget.tag(control, "<id>")` exactly as listed in your task.
- Known failing at the start (orchestrator's, ignore them; do not edit): tests/test_stage6g_intro.gd,
  tests/test_breeding.gd, smokes smoke_4_loop_ui, smoke_8_ui, smoke_10_mobile, smoke_12_back_touch, smoke_19_intro,
  smoke_2_restart, smoke_3_legacy, smoke_9_consts. Everything else must stay green (or be updated by its owner below).

## 2. Owners
| owner | files (exclusive) |
|---|---|
| P Поход + battle + chest | screens/arena.gd + .tscn, ui/arena_prep.* and ui/trials_panel.* and ui/trial_row.* (stop using them; list for deletion), new ui/campaign/*.gd + .tscn, new ui/chest/*.gd + .tscn, ui/battle_result.gd + .tscn, scripts/battle_arena.gd, ui/battle/battle_arena_view.gd, ui/battle/battle_hud_layout.gd, ui/battle/skill_button.gd, ui/ult_button.gd, scripts/settings.gd (only BATTLE_SPEEDS) + ui/settings_panel.gd (only a speed row if it lists speeds), new assets/icons/auto.svg (+ others you need), tests/test_stage4_battle.gd, tests/test_stage6g_battle_season.gd, new tests/test_afk1_campaign.gd (if tests/test_stage6v_popups.gd needs a battle-result change, tell E in your report); smokes/shots: smoke_1_main, smoke_5_3d, smoke_6_battle3d, smoke_7_ults, smoke_11_pause, smoke_18_stars_popups, smoke_20_quips_season, shot_arena_a, shot_arena_flow, shot_arena_ult, shot_battle_ui, shot_battle_beats, shot_battle3d, shot_stage5_arena2d, shot_stage6v_stars, shot_stage6g_quips, shot_stage1, new smoke_22_campaign, new shot_afk1_campaign |
| S Призыв + legends | screens/lab.gd + .tscn (becomes the summon screen), new ui/summon/*.gd + .tscn, ui/reveal_overlay.gd + .tscn, ui/reveal_fx.gd, ui/creature_picker.* and ui/mutagen_toggle.* (stop using; list for deletion), screens/legends.gd + .tscn, ui/legend_card.gd + .tscn, ui/legend_detail.gd + .tscn, scripts/gamepad_nav.gd (only the RevealOverlay / summon results parts), new tests/test_afk1_summon.gd, smokes/shots: shot_reveal, shot_stage6v_lab (turn into the summon screen shot), shot_legends, shot_l_screens, new smoke_23_summon, new shot_afk1_summon |
| E economy + goals UI | ui/top_bar.gd + .tscn, ui/hero_panel.gd + .tscn, screens/home.gd + .tscn, ui/creature_card.gd + .tscn, ui/team_slot.gd + .tscn, ui/mutate_dialog.gd + .tscn, ui/goals/*.gd + .tscn, screens/goals.gd + .tscn, ui/daily_gift_dialog.gd + .tscn, ui/achievement_toast.gd + .tscn, ui/ui_fx.gd (custard flights may become currency flights), tests/test_stage6v_goals_ui.gd, tests/test_stage6v_popups.gd, tests/test_stage6g_cards.gd, tests/test_stage6b_yard.gd, tests/test_stage5_cards.gd, new tests/test_afk1_economy.gd, smokes/shots: smoke_14_yard, smoke_16_goals_data, smoke_17_goals_tab, smoke_21_cards, shot_home, shot_ui, shot_icons, shot_stage6v_goals, shot_stage6v_popups, shot_stage6g_cards, shot_stage6b_yard, shot_stage5_cards, shot_mobile, new smoke_24_economy, new shot_afk1_economy |
Anything not listed (main.gd, nav_bar.gd, game_data.gd, scripts/afk/*, goals rules, tutorial, ui/coach/*, the
orchestrator's tests) is the orchestrator's: report what you need there.

## 3. Tasks
### P — Поход, auto battle, battle result, chest (refs R09_pohod, R10_boy, R12_sunduk, R18_glava_*)
1. The Поход screen (screens/arena.gd + .tscn, tab id "arena") replaces the prep panel and the trials:
   - The chapter map (new ui/campaign/): the current chapter's backdrop (CampaignRules.chapter_backdrop; "" = the sky)
     filling the screen behind everything, soft dark gradient at the bottom for readability; a gold ribbon «Глава 2 ·
     Цветочный лес» and «8 из 20»; the 20 stage nodes of the chapter on a winding path drawn over the picture
     (cleared: gold coin with a check; the next stage: big, glowing, pulsing, with the team leader's portrait from
     the Portraits cache; locked: dim; stage 10 and 20 bigger with a crown/skull-free boss mark; the Supreme final
     shows the Supreme's portrait); small arrows to look at earlier chapters (read only); all 240 cleared = «Поход
     пройден!».
   - The next stage card: «Этап 2-8», the 3 enemies (portraits, level, element icons, boss mark), «Сила команды
     4 520 · Соперники 4 100» (GameData.team_power() vs the sum of GameData.power(enemy)), the first-clear reward
     (CurrencyRow.set_reward(GameData.resolve_reward(CampaignRules.first_clear_reward(stage)))), the team (3 small
     portraits + «Команда» = navigate to "home"), and the big gold button «В бой · 2-8» (CoachTarget "fight").
   - The chest button (new ui/chest/chest_button.gd, bottom-left over the map like R09): the chest icon, a fill bar
     and «7 ч 42 мин» / «Сундук полон!», a red dot when there is >= 1 hour of loot or a free fast loot; it refreshes
     once a minute (a Timer, not _process); tap = ChestDialog. CoachTarget "chest".
2. Поход battles: `GameData.campaign_enemies()` for the next stage; when the battle ends the arena calls
   `GameData.apply_stage_result(won, summary)` (summary = the BattleTally summary) instead of apply_battle_result.
   Practice battles from the legends screen stay exactly as they are (no rewards). Replace `p_trial_index` with a
   campaign stage index (or a mode) as you see fit; keep the API simple.
3. AUTO: a round «Авто» toggle on the battle HUD (state = GameData.afk.auto_battle, saved on toggle). On: after a short
   pause (~0.35 s at x1, scaled by speed) the arena plays BattleRules.choose_ai_skill(player, enemy, rng) for the
   player (ult included); the skill buttons stay visible but dimmed; tapping a skill or the ult while auto is on
   plays it on the next turn (manual override) without turning auto off. Off: the old manual flow. Auto never acts
   during cut-scenes, pause, KO swaps or when the battle is over. SPEED: a round «×1/×2/×3» button cycles
   Settings.battle_speed; add 3 to Settings.BATTLE_SPEEDS; x3 only when `CampaignRules.speed_unlocked(3,
   GameData.campaign_cleared())` (else 1 <-> 2 and a short hint «×3 откроется после главы 2»). Both buttons >= 56 px on
   the phone, never covering the fighters or the ult button.
4. The battle result (ui/battle_result.gd + .tscn), AFK version (R11 idea: big gold ribbon): win = «Победа!», the
   stars of `result["stars"]`, the reward row (CurrencyRow.set_reward(result["reward"]) with count-up), on
   `chapter_done` a banner «Открыта глава 3 · Пузи-фабрика», buttons «Дальше · 2-9» (primary: the next stage right
   away, same auto/speed) and «На карту»; loss = «Поражение», the hint «Улучши питомцев или поменяй команду», buttons
   «Улучшить» (go to "home"), «Ещё раз» (same stage) and «На карту». Remove the XP bars and level-up rows.
5. The chest dialog (new ui/chest/chest_dialog.gd + .tscn, class ChestDialog, an OverlayPanel modal; R12): title
   «Добыча похода», a big chest (the "chest" icon art drawn large with a soft glow, or your own drawn chest), the fill
   bar «Добыча за 7 ч 42 мин из 12 ч», what waits (CurrencyRow.set_reward of chest_pending()), the rates («+1 800 в
   час» for custard and exp, «1 свиток за 6 ч», crystals per hour), «Забрать» (primary; disabled with «Пока пусто»
   when nothing whole is waiting) and «Быстрый поход» («Бесплатно» or the crystal price, «осталось 2 из 3 сегодня»;
   disabled when none is left or crystals are short; it gives 2 hours of loot at once) and a close button. API:
   `open_dialog()`, `refresh()`, `handle_back() -> bool`, `set_compact(on)`, `set_safe_margins(margins: Vector4i)`,
   signals `claimed(reward: Dictionary, origin: Vector2)` and `closed`. Claiming plays a reward burst (UiFx custard
   flight for custard via the existing UiFx API, a short pop for the rest). Self-contained: the orchestrator will also
   open it from main.gd when the player returns after a long absence.
6. Remove the trials and the prep panel from the screen (list the dead files). Keep surrender, pause, Android back,
   the gamepad, the 2D/3D stages, the quips, the cut-scenes.
7. Tests (tests/test_afk1_campaign.gd): the map binds every chapter; the next stage card; a Поход battle calls
   apply_stage_result (win advances, loss does not); auto plays turns by itself; x3 locked before 40 cleared; the chest
   dialog claim and fast loot; the result buttons. Smoke smoke_22_campaign: new game -> fight 1-1 in auto at x2 ->
   result -> «Дальше» -> 1-2 -> claim the chest. Shots shot_afk1_campaign: map chapter 1 and 4 (day/night, normal +
   compact + phone), battle HUD with auto/speed, win result with rewards, loss result, chest dialog, chest button.

### S — Призыв (summon screen + results) and the legends (refs R02_portal, R03_kapsula, R04_karta_prizyva, R05_prizyv_x10)
1. The summon screen (screens/lab.gd + .tscn rewritten, tab id "lab"): the painted lab room (assets/afk/summon/
   lab_room.jpg, cover-fit, gently darkened) with the rune circle (additive, slowly turning, soft glow, a warm light
   in its centre) as the portal; two banners as big tabs «Обычный призыв» and «Звёздный призыв» (with their scroll
   icons); for the open banner: a short line what it gives («Все редкости» / «Эпические и выше»), «Шансы» (a small
   modal: SummonRules.rate_lines(kind) as «Легендарная 3,5 %» rows with rarity colours + the guarantees: «Десять за
   раз: хотя бы один Эпический», «Легендарный не позже 30-го призыва», «Высшая лега не позже 50-го звёздного»), the
   pity line «Легендарный не позже чем через 27» / «Высшая лега не позже чем через 50» (GameData.pity_left), the
   balance of the banner's scroll and of crystals (CurrencyRow), two big gold buttons «Призыв ×1» and «Призыв ×10»
   with their price (CurrencyRow.set_price(GameData.summon_cost(kind, n))) — disabled when short; under the normal
   banner a small «Купить свиток · 300» (GameData.buy_scrolls(1); disabled when crystals < 300). CoachTarget "summon" =
   the normal ×10 button. Remove every breeding control (parents, picker, mutagen, preview, recipe hints).
2. Results: ×1 -> RevealOverlay adapted to summons (title «Новый питомец!», the rarity with its colour and stars
   (AfkRules.stars_of), «Новое!» when GameData.discovery_of(uid)["combo"], buttons «Ещё раз» (the same kind and count,
   only when affordable) and «Готово», «Рассмотреть» -> the pet on the home screen (signal view_creature_requested
   stays); remove breed wording and the custard/breed-cost refresh). ×10 -> new ui/summon/summon_results.gd (+ .tscn),
   an OverlayPanel: ten cards in 2 rows of 5 (portrait from Portraits, frame in the rarity colour
   GameData.RARITIES[r]["c"], stars, name, «Новое!» ribbon), the cards appear one by one (~0.08 s, a tap shows all),
   Legendary and Supreme cards glow gold/pink; tapping a card opens the RevealOverlay for that pet; buttons «Ещё ×10»
   (when affordable) and «Готово». Fits 1600x720 without scrolling.
3. The legends screen (Храм Высших лег; screens/legends.gd, ui/legend_card.*, ui/legend_detail.*): replace the breeding
   recipe and progress (legend_progress, recipe_parents, apply_recipe_to_lab, signal recipe_requested go away) with
   «Где найти»: «Звёздный призыв — 4 %», «Обычный призыв — 0,5 %», «Босс главы N Похода» (the chapter whose
   CHAPTER_LIST "sup" is this key, with its name), and owned / not owned («Есть в Супердоме: 2» / a silhouette). Keep the
   practice battle («Тренировочный бой») and the 3D model view.
4. Tests (tests/test_afk1_summon.gd): buttons disabled when short; x1 opens the reveal; x10 opens the results with ten
   cards; «Ещё раз» spends again; buy scroll; pity line updates; the legends detail shows where to find. Smoke
   smoke_23_summon: open the tab, x10, open a card, close, x1, done. Shots shot_afk1_summon: the summon screen (both
   banners, day/night, normal + compact + phone), the rates modal, the x10 results, the x1 reveal, a legend detail.

### E — economy UI (top bar, levels, rewards everywhere) (refs R06_pitomcy, R07_kartochka, R15_doska, R16_nabor)
1. Top bar (ui/top_bar.gd + .tscn): currency pills for custard, exp, scroll and crystal (+ star scroll only when > 0),
   icon + amount (CurrencyRow.format_amount, short on the phone), a count-up on change (GameData.currency_changed);
   tooltips with the names; keep the API the shell and UiFx use (`set_custard`, `hold_custard_at`,
   `get_displayed_custard`, `get_custard_target_global_pos`, `pulse_custard_icon`, settings/time buttons). Fits 1600x720.
2. Pet detail (ui/hero_panel.gd + .tscn), R07: «Ур. 12 / 40» (GameData.level_cap), the stars row (AfkRules.stars_of
   filled out of AfkRules.max_stars(rar)), «Сила 4 520» (GameData.power), the price of one level
   (CurrencyRow.set_price(GameData.level_up_cost(p, 1))), «Улучшить» (one level; CoachTarget "level_up") and
   «Улучшить ×N» (N = GameData.affordable_levels(p, 10), shown when N >= 2); at the cap «Предел уровня» + «Звёзды
   поднимут предел» (stars come later); remove the XP bar. On a level up: «+1 ур.» pop, a little hop of the model,
   stats/power refresh (listen to GameData.creature_leveled_up; roster cards update their level labels without a
   rebuild). Release: the full refund («Вернётся 1 250 опыта, 980 пузи-крема и 5 кристаллов»). Mutate: the price in
   crystals (ui/mutate_dialog.*; GameData.MUTATE_CURRENCY).
3. Home (screens/home.gd + .tscn): «Сила команды 12 480» on the team card; the release dialog texts; the yard keeps
   working (petting now gives exp to the wallet: show «+N опыта»).
4. Rewards everywhere use CurrencyRow: quest cards (view["reward"]), the 7-day strip
   (GameData.resolve_reward(DailyQuests.gift_for(day))), achievement cards and the toast
   (GameData.resolve_reward(Achievements.reward(id)); a burst sums them), the Pedia milestones, the daily gift dialog,
   screens/goals.gd claim flows (custard flies with the existing UiFx flight; other currencies get a pop; nothing may
   double count), ui/goals/reward_line.* replaced (list for deletion). Pedia texts that mention breeding, recipes or
   mutagen get summon wording.
5. Tests (tests/test_afk1_economy.gd): top bar values follow currency_changed; level up buttons, prices, cap state,
   ×N count; release text; quest/achievement/gift rows show resolved rewards; claim adds exactly once. Smoke
   smoke_24_economy: claim the gift, level a pet x1 and xN, release a summoned pet, claim a quest. Shots
   shot_afk1_economy: top bar (normal, compact, phone), pet detail (normal + at the cap), goals tab (quests, achievements,
   Pedia), daily gift dialog, achievement toast.

## 4. Done = all green
`& .tools/check.ps1 -Frames 300 -WinFrames 120 -Smoke -Tests -Lint -Shots` green except the known-failing list above;
your new smoke + shots + tests green; PNGs reviewed. Report: Что сделано / Файлы / Как проверить / Решения и риски /
dead files to delete / new icon ids / anything you need from the orchestrator.
