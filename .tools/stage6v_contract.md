# Stage 6В contract — «Коллекция и цели» — orchestrator-owned
User spec: `.tools/spec_ru.txt` lines 199-203 (read them). Goal: reasons to come back every day and to fill the
book: the Пузипедия, three daily quests with a login-streak gift, achievements with a pop-up plaque, 1-3 stars for a
battle (kept for the Trials and shown on the ladder). Style: «коллекционные карточки в ночном небе», cute, premium,
calm. The phone (landscape) is the main platform.

Rules (all agents): Godot 4.3 API only, explicit types (`var x: float = d["k"]`, never `:=` from Dictionary/untyped
Array), GL Compatibility, 60 FPS on a mid phone (nothing heavy in _process, no nodes created per frame, pool/reuse,
particle counts via GraphicsQuality.particle_count(), half particles with Platform.is_phone()). Russian UI text, NO
emoji, no technical words in UI, no stubs/TODO, gdlint 0 with NO new `gdlint: disable` (max 100 chars per line, tab =
4, max 20 public methods and 6 returns per function), NEVER gdformat, files < 1000 lines (game_data.gd is a legacy
exception: new logic goes into new files, game_data.gd gets wiring only), do not commit, touch ONLY your files
(anything else: say it in your report), headless runs print 0 ERROR/WARNING, never break saves (old saves load; new
keys get defaults; an old build must still load a new save; smoke_2_restart / smoke_3_legacy stay green), keep every
existing mechanic and every stage 4/5/6А/6Б behaviour (battle flow, sounds, gamepad focus, Android back one level,
app pause, touch scrolling, the yard, the offline gift). Theme variations only (no add_theme_*_override for styles/
sizes/fonts). Text >= 16, touch targets >= 48 (>= 56 compact); on the phone the primary actions stay visible without
scrolling. Day + evening + night, normal + compact (`-- --ui-compact --ui-scale=1.5`), phone simulation `--phone`.

Sandbox (you run as agent `worker`): project-relative paths only; files only with the file tools; logs go to
`.tools/logs/`; checks only as `& .tools/check.ps1 <flags> *> .tools/logs/<you>_<name>.log`, then read the log with
the read/grep tools (quick lint: `& .tools/check.ps1 -Lint -LintPaths a.gd,ui/b *> .tools/logs/<you>_lint.log`, ~2 s;
`-Scenes a,b`, `-ShotFilter a,b`; read the harness header). Godot only through the harness (experiments: a probe smoke
scene `.tools/smoke/probe_<you>_<name>.tscn`, delete it when done). The three agents work in the same folder at the
same time: never edit another agent's files, re-read a shared file right before you edit it, and do not "fix" the
others' unfinished work — report it. Smoke and shot scenes share one save during a full check: never assume roster
contents, build what you need. Look at your PNGs (read tool) and iterate until it looks premium. If you need something
from the internet, end the report with `NEED FROM INTERNET: <what and why>`.

## 0. What exists (read before changing)
- Tabs: main.gd `TAB_ORDER` + `_screens`, NavBar.TABS (ui/nav_bar.gd). The orchestrator already registered a 5th tab
  `"goals"` («Цели», icon "trophy" for now) with a placeholder `screens/goals.gd/.tscn` (ScreenBase) that C replaces.
- Battles: BattleArena (scripts/battle_arena.gd) runs a turn loop: `BattleRules.resolve_turn(pl, en, idx, e_idx, rng)`
  -> events (each tagged "actor"/"target" "pl"/"en"; "hit" has "crit" and "skill_e", "ult" marks an ultimate) ->
  `check_faints` -> `_finish_battle(won)` calls `GameData.apply_battle_result(won, uids, en_lvls, trial_index)` (not for
  practice: `is_practice`) and stores `last_result`; ui/battle_result.gd shows it. Trials ladder: ui/trials_panel.gd +
  ui/trial_row.gd (`GameData.TRIALS`, `trials_done`).
- Lab: screens/lab.gd breeds with `GameData.breed(a, b, mutagen)` (cost BREED_COST 10 + MUTAGEN_COST 15 with the
  mutagen toggle ui/mutagen_toggle.gd), then ui/reveal_overlay.gd `show_reveal(...)`. Hero panel «Мутация» ->
  `GameData.mutate_existing`. Petting: `GameData.pet(uid)` (6Б). XP: `add_xp` emits `creature_leveled_up`.
- main.gd: offline gift flow (`_show_offline_reward`, deferral while a battle or the reveal runs, `_return_retry`),
  `_day_clock` minute timer, app pause/resume, back routing, modals on the "ShellModals" CanvasLayer (layer 30).
- Save: game_data.gd `save_game` / `load_game` / `_migrate_save` (SAVE_VERSION 3), JSON in user://.

## 1. Shared rules, already written by the orchestrator (FINAL, tested in tests/test_stage6v_rules.gd; do not edit)
- `RuPlural.pick(n, one, few, many)` / `RuPlural.count(n, ...)` -> «3 дня», «10 ходов» (use it for every number+noun).
- `BattleStars`: `turn_limit(enemy_count)` (3 per enemy + 1: three enemies 10 turns, a lone boss 4),
  `flags(summary) -> [won, no losses, fast]`, `count(summary)`, `labels(enemy_count)` («Победа», «Без потерь»,
  «За 10 ходов»), `MAX_STARS`.
- `BattleTally` (RefCounted): `begin(pl_count, en_count)`, `note_turn(events, enemy_hp_after)`, `summary(won, pl_team)
  -> {won, turns, pl_count, en_count, pl_lost, crits, ults, ko_elements}`.
- `CollectionBook`: 72 entries = 55 combinations (`combo_keys()` "lo_hi", table order) + 10 mutations + 7 variants;
  entry keys `"c:lo_hi"`, `"m:<mutation id>"`, `"v:<0-6>"` (`entries_of(p)`, `all_entries()`, `combo_entry/
  mutation_entry/variant_entry`, `combo_elements(key)`, `tier_of(p)`, `has_supreme(key)`), `percent(n)`,
  `milestones_reached(n)` (every 10, 7 milestones), `milestone_reward(i) -> {custard, mutagen, at}`.
- `DailyQuests`: `generate(day_key, team_elements) -> 3 quests {kind, el, goal, progress, claimed}`, `add_event(quests,
  event, data) -> indices completed now` (events "battle" = tally summary + "stars", "breed" {mutagen}, "mutate",
  "pet", "level_up" {levels}), `can_claim`, `is_complete`, `reward(q) -> {custard, mutagen}`, `text(q)` (the quest line),
  `POOL` (kind -> goal/reward/group), login streak `next_streak(last_day, today, streak)`, `gift_for(streak)`
  (7-day growing cycle), `previous_day(key)`.
- `Achievements`: `LIST` (28: id, n, d, stat, goal, custard, icon), `STAT_KEYS`, `by_id`, `newly_unlocked(stats,
  unlocked)`, `progress(a, stats) -> [current, goal]`.
- Day keys are HomeLife.today_key() ("YYYY-MM-DD", device local calendar). Practice battles never count for anything.

## 2. Shared interfaces (names are FINAL; D implements them, C and S call them)
GameData (wiring in game_data.gd, logic in new files):
- `signal goals_changed` — quests, streak, gift, book, milestones, achievements or mutagen doses changed.
- `signal achievement_unlocked(id: String)` — once per new achievement, after its custard was added.
- `var mutagen_doses: int` (read-only for UI) — free «Пузи-мутаген» doses from rewards; `breed_cost(mutagen: bool) ->
  int` (with a dose the mutagen part is free); `breed(a, b, true)` uses a dose when there is one, else pays custard.
- `refresh_day() -> bool` — call on start, on resume and from the minute clock: on a new local day rolls the streak
  (DailyQuests.next_streak) and today's quests (DailyQuests.generate with the team's elements), then checks the
  achievements; returns true when today's gift has just become ready. Also the first call after loading an old save
  grants the achievements it already meets (each one through `achievement_unlocked`).
- `daily_quests() -> Array[Dictionary]` copies of today's 3 quests + "text", "custard", "mutagen", "done" (complete);
  `claim_quest(i: int) -> Dictionary` ({custard, mutagen} added, or {} when not complete / claimed).
- `login_streak() -> int`, `daily_gift_ready() -> bool`, `daily_gift() -> Dictionary` ({custard, mutagen, day} for
  today, day = 1-7 in the cycle), `claim_daily_gift() -> Dictionary` ({} when not ready).
- `collection_count() -> int`, `collection_has(entry: String) -> bool`, `combo_tier(key: String) -> int` (highest tier
  owned for "lo_hi", -1 = not discovered), `combo_supreme(key: String) -> bool` (its Supreme Legend was obtained),
  `milestones_ready() -> int`, `milestones_claimed() -> int`, `claim_milestone() -> Dictionary` (the next one).
- `discovery_of(uid: int) -> Dictionary` — what the most recently bred creature brought, for the reveal: {"combo":
  bool (new combination), "tier": bool (new best tier of an already known combination), "muts": Array[String] (new
  mutation ids), "variant": bool}; {} for any other uid or when nothing is new.
- `unlocked_achievements() -> Array[String]`, `achievement_stats() -> Dictionary` (all Achievements.STAT_KEYS).
- `trial_stars(index: int) -> int` (best 0-3), `claimable_count() -> int` (claimable quests + ready milestones + the
  gift; the nav badge).
- `apply_battle_result(won, player_uids, enemy_levels, trial_index = -1, summary: Dictionary = {})`: the result also
  has "stars" (0-3), "star_flags" (Array[bool] x3), "turn_limit", "en_count", "best_stars" (trial best after this
  battle, -1 outside the trials) and "new_best" (bool). An empty summary (old callers, tests) = 1 star for a win and
  only the win counts for quests/achievements.
Shared widgets (C implements, S embeds): `RewardLine` (ui/goals/reward_line.gd + .tscn): `set_reward(custard: int,
mutagen: int)` (custard icon + number, mutagen icon + number, the mutagen part hidden at 0), `set_compact(on)`.
`StreakStrip` (ui/goals/streak_strip.gd + .tscn): `set_state(streak: int, gift_ready: bool)` — the 7 days of the
current week of the streak, each with its gift (RewardLine); past days checked, today highlighted (a soft glow while
the gift is ready, a check once claimed), later days dimmed; `set_compact(on)`; no buttons inside.

## 3. Owners
| owner | files (exclusive) |
|---|---|
| D data | scripts/game_data.gd (wiring + save keys only), new scripts/goals_state.gd (+ more new scripts/goals_*.gd if needed for the 20-public-methods limit), scripts/battle_arena.gd (the tally only), screens/lab.gd (cost via breed_cost only), ui/mutagen_toggle.gd (+ .tscn), tests/test_save.gd + tests/fixtures/* (only if needed), .tools/smoke/smoke_9_consts.gd (only if GameData constants change), new tests/test_stage6v_goals.gd, new .tools/smoke/smoke_16_goals_data.*, new .tools/smoke/shot_stage6v_lab.* |
| C goals tab | screens/goals.gd + screens/goals.tscn, new ui/goals/*.gd + .tscn (reward_line, streak_strip, quest rows, the book, achievement cards...), new shaders/goals_*.gdshader, ui/nav_bar.gd (+ .tscn) (tab icon + badge), new assets/icons/tab_goals.svg (+ its .import is generated) + ui/ui_icons.gd (IDS) + tests/test_icons.gd (list), .tools/smoke/smoke_base.gd (TABS list only), new tests/test_stage6v_goals_ui.gd, new .tools/smoke/smoke_17_goals_tab.*, new .tools/smoke/shot_stage6v_goals.* |
| S stars + pop-ups | ui/battle_result.gd + .tscn (stars), ui/trials_panel.gd + ui/trial_row.gd (+ .tscn) (ladder stars), screens/arena.gd (only if the ladder/result needs it), new ui/achievement_toast.gd (+ .tscn), new ui/daily_gift_dialog.gd (+ .tscn), scripts/main.gd (refresh_day calls, the gift flow, the toast layer; the "goals" tab registration stays), ui/reveal_overlay.gd (+ .tscn) («Новое!»), new tests/test_stage6v_popups.gd, new .tools/smoke/smoke_18_stars_popups.*, new .tools/smoke/shot_stage6v_stars.*, new .tools/smoke/shot_stage6v_popups.* |

## 4. Tasks
### D — data, events, saves, mutagen doses
1. GoalsState (new file, RefCounted, like HomeLifeState): the book (seen entries, best tier per combination, Supreme
   combinations, milestones claimed), today's quests + their day key, login streak (last login day, streak, best
   streak, gift claimed day), achievements unlocked, counters (pets, crits, ults, win streak + best, solo wins = won
   with ONE fighter against >= 3 enemies, flawless wins, three-star wins, quests done, legends = rar >= 4 obtained,
   supremes, top tier), trial best stars (5), mutagen doses; `to_dict()` / `from_dict()`; a clock seam
   (`read_day: Callable`, default HomeLife.today_key) for tests. Section 2 API in GameData delegates to it.
2. Hooks: breed (book + "breed" event + counters; store the discovery for `discovery_of`), mutate_existing (book +
   "mutate"), pet (every call: counter + "pet"), add_xp level-ups ("level_up"), apply_battle_result with the summary
   (stars, trial best, win streak (a loss resets it), "battle" event with "stars", counters), new_game (the 10 founders
   fill the book silently), reset_progress (everything resets). After every change: check the achievements (credit
   the custard, emit `achievement_unlocked` per id), emit `goals_changed`, save.
3. Save: one new key "goals" (GoalsState.to_dict()). A save without it = an old save: build the book from the
   current roster and the counters that can be known (bred, wins, legends, supremes, top tier); first milestone is
   then claimable. SAVE_VERSION stays 3. Unknown/garbage values are normalised (like `_normalize_creature`).
4. BattleArena: a BattleTally per real battle: `begin` on start, `note_turn(events, int(en["hp"]))` after every
   resolve_turn (the ult path too if it is separate), `summary(won, pl_team)` -> `apply_battle_result(..., summary)`.
   Practice: no tally, nothing counted. No change to the battle flow, timing or visuals.
5. Lab: `screens/lab.gd` cost through `GameData.breed_cost(use_mutagen)`; the mutagen toggle shows the free doses
   (e.g. a chip «×2» and the tooltip «Бесплатный мутаген: 2») instead of «+15» while there are doses.
6. Tests (test_stage6v_goals): book from founders / breed / mutate, discovery_of flags, milestone claims, quests
   generate once per day + progress from each event + claim once + day change, streak (next day, gap, clock back,
   first launch), gift claim once per day, achievements (unlock once, custard credited, signal once, retro grant for
   an old save), stars + trial best + new_best, win streak reset, solo win, mutagen dose used before custard, save
   round trip + old save without "goals" + an old build loading a new save (unknown keys ignored), practice counts
   nothing. smoke_16_goals_data: real breed -> discovery, real battle through BattleArena (autoplay) -> stars and
   quest progress, restart keeps everything. shot_stage6v_lab: the mutagen toggle with and without doses.
### C — the «Цели» tab
1. Header «Цели» + three segment buttons «Задания» / «Пузипедия» / «Достижения» (SegmentButton), each with a small
   badge when something there can be claimed; opens on «Задания»; remembers the last segment while the app runs.
2. «Задания»: StreakStrip with «Серия входов: N дней» (and «Забрать» when the gift is ready and was not claimed, e.g.
   after the very first launch); three quest cards: an icon for the kind, the text, a progress bar «1/3», RewardLine,
   «Забрать» when complete (custard cups fly to the top bar counter as in the offline dialog), a check when claimed;
   «Новые задания через 5 ч 12 мин» (until local midnight).
3. «Пузипедия»: «Открыто N из 72 · P %» with a progress bar and the milestone track (next reward, «Забрать награду»
   when ready); the combination table: a triangle of 55 cells with the 10 element icons on both axes (cell a<=b);
   a discovered cell = a portrait (Portraits autoload) of a deterministic sample creature of that pair at its best
   tier (build it yourself in ui/goals/: palette from HybridPalette, founder look for pure tier 0, the Supreme demo
   when the Supreme was obtained) + a tier badge I-IV (crown when the Supreme was obtained); undiscovered = a dark
   silhouette of the sample + «?». Tap a cell -> a small card: name of the pair, the elements, the best tier, or for
   undiscovered «Скрести Пламя и Тень». Then 10 mutation chips (name + effect; «?» undiscovered) and 7 colour swatches
   (name + a sample; «?»). The table must stay readable on the phone (cells >= 48 px; horizontal scroll only if it
   really does not fit). Portraits bake lazily; nothing is rebuilt per frame; hidden tab = no work.
4. «Достижения»: «Открыто N из 28»; cards with the icon, name, description, progress bar n/goal, reward; unlocked ones
   in gold with a check, locked ones calm and dim; unlocked first or in LIST order (pick one, keep it stable).
5. NavBar: a new icon assets/icons/tab_goals.svg in the same style as the other tab_*.svg (fill + #231338 outline;
   a medal with a ribbon or a star book), registered in UiIcons.IDS; a small badge with `claimable_count()` on the
   «Цели» button (listens to goals_changed), readable in compact mode.
6. Tests (test_stage6v_goals_ui): segments + badges, quest card states (in progress / complete / claimed), claim flow
   adds custard once, the table has 55 cells in the right places, discovered vs silhouette, tier badge, milestone
   claim, achievements list states, nav badge count, compact sizes >= 56. smoke_17_goals_tab: open the tab, switch
   segments, claim a quest and a milestone, back key, gamepad focus, tab switching mid-claim, 50-pet save frame time
   with the tab open. shot_stage6v_goals: each segment, day + night, normal + compact, an empty book and a rich one.
### S — stars, ladder, pop-ups, reveal, shell flow
1. Battle result: three stars pop in one by one (soft sound from the bank, light particles), each with its caption
   from BattleStars.labels(en_count); unearned stars dim (star_empty). Trials: «Лучший результат» + the best stars,
   «Новый рекорд!» on new_best. Practice: no stars. Must stay readable in compact and not push the primary buttons
   off screen.
2. Trials ladder: the best stars of each trial (three small icons) on its row; refreshes after a battle.
3. Achievement toast: a plaque sliding down from the top (below the top bar, inside the safe margins): icon,
   «Достижение!», the name, «+N пузи-крема»; ~2.8 s, tap to dismiss early; one at a time from a queue; three or more
   arriving in the same frame collapse into one «Новые достижения: N · +X пузи-крема». Never blocks input elsewhere,
   shows above battles and the reveal, pauses with the app.
4. Daily gift dialog («Подарок дня»): «Серия входов: N дней», the StreakStrip (C), big «Забрать» (adds the gift, cups
   fly to the counter). Opens when `refresh_day()` says the gift is ready: on start (after the offline dialog if both
   are due), on resume, and when the day changes while playing; never on the very first launch (then the gift waits
   in «Цели»), never on top of a running battle or the reveal (defer like the offline dialog); Android back and Esc =
   «Забрать»; gamepad focus on «Забрать».
5. Reveal: when `GameData.discovery_of(uid)` has something, a «Новое!» plaque on the result phase (combination), and
   small lines «Новая ступень!», «Новая мутация: X», «Новый окрас: Y». Tasteful, readable, no layout jumps.
6. main.gd: `refresh_day()` on start (after the UI is built), on resume and in the minute clock; the toast layer;
   the gift dialog flow and back routing. Keep the "goals" tab registration.
7. Tests (test_stage6v_popups): star states + captions, best/new best, ladder stars, toast queue + collapse + dismiss,
   gift dialog open/defer/never first launch/claim once/back = claim, reveal «Новое!» only when new. smoke_18:
   a real won battle -> stars on the result, a trial result -> ladder stars, a forced new day -> gift dialog -> claim,
   achievement toast after a first win, app pause/resume. Shots: shot_stage6v_stars (result 1/2/3 stars, trial best,
   ladder), shot_stage6v_popups (toast single + collapsed, gift dialog day + night, reveal «Новое!»), normal + compact.

## 5. Done = all green
Your checks (0 errors / 0 warnings): `-Tests` (211 + new, balance unchanged 64 % / 61 %), `-Lint`, your shots, and the
smoke scenes your files touch (D: smoke_1_main, smoke_2_restart, smoke_3_legacy, smoke_4_loop_ui, smoke_6_battle3d,
smoke_16; C: smoke_1_main, smoke_8_ui, smoke_10_mobile, smoke_12_back_touch, smoke_17; S: smoke_1_main,
smoke_4_loop_ui, smoke_11_pause, smoke_12_back_touch, smoke_15_return, smoke_18). Report: what changed (file:line),
API, numbers, PNGs looked at, open issues, then `RESULT: PASS` or `RESULT: FAIL`. Do NOT commit.
