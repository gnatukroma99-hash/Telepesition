# AFK-2 contract — «Призыв как в гаче» — orchestrator-owned
User spec: `.tools/spec_afk_ru.md` (sections 4.3, 4.4, 4.9, 6 «AFK-2»). AFK-1 is done (`.tools/afk1_contract.md`:
read its «Rules (all agents)» and «Sandbox» blocks again — they all still apply: Godot 4.3, explicit types, GL
Compatibility, 60 FPS on a mid phone, Russian UI without emoji or technical words, no stubs/TODO, gdlint 0 without new
`gdlint: disable`, never gdformat, files < 1000 lines, touch ONLY your files, theme variations only, text >= 16, touch
>= 48 (>= 56 compact), day/evening/night, normal + compact + phone, CurrencyRow.format_amount for numbers, logs in
`.tools/logs/`, checks only through `.tools/check.ps1`, probes `.tools/smoke/probe_<you>_*`, list dead files and new
icon ids in the report, never assume roster contents in smokes/shots (build what you need)).
User's choice for stars (asked 2026-12-09): **«Повтор + корм», like AFK Arena** (R08 has the two slot kinds).

References (`.tools/refs/afk/`, look at them with the read tool; their text is garbage, the creatures are not ours):
R02_portal (summon portal), R03_kapsula (capsule over the rune circle, «Нажми, чтобы пропустить»), R04_karta_prizyva
(the golden card of a new pet), R05_prizyv_x10 (ten cards, flip), R08_voznesenie (ascension: «Материал» and «Корм»
slots on the left, the card in the middle, the next-star card on the right, «Вознести» + «Вознести лучшего»),
R16_nabor (UI kit). Cute over epic; take the mood and layout, never copy.

## 0. What exists now (AFK-1, read before changing)
- Summon: screens/lab.gd (tab id "lab", label «Призыв»): painted lab room + additive rune circle portal
  (ui/summon/portal_backdrop.gd), banners «Обычный призыв» / «Звёздный призыв», rates dialog, ×1 -> RevealOverlay
  (ui/reveal_overlay.gd 761 lines + ui/reveal_fx.gd), ×10 -> ui/summon/summon_results.gd (+ summon_result_card.gd),
  SeasonBanner (ui/season_banner.gd) on the info card. Sounds: Sfx ids reveal_1..reveal_5 (per rarity).
- Pets: home screen (screens/home.gd) roster grid of CreatureCard, HeroPanel (ui/hero_panel.gd, 833 lines — near the
  limit, put new UI in new files) with levels, «Улучшить ×N», stars row (AfkRules.stars_of of max_stars), «Предел
  уровня» + «Звёзды поднимут предел» at the cap.
- Goals tab (screens/goals.gd): quests, achievements, Пузипедия (ui/goals/book_panel.gd + book_cell/book_detail/
  book_samples) with 72 entries (55 combinations + 10 mutations + 7 colours) and milestones.

## 1. Shared rules, written by the orchestrator (FINAL, tested in tests/test_afk2_ascend.gd; do not edit)
- `AscendRules` (scripts/afk/ascend_rules.gd): every star costs «Материал» (pets of the same species = the same
  element pair, of the target's rarity or LOWER; a Supreme Legend counts as its pair, so any pet of its pair feeds it;
  a Supreme never feeds a hybrid) and «Корм» (pets of the target's rarity or HIGHER; Legendary+ for a Supreme; a
  Supreme is never Корм). `next_cost(p)` {"material": m, "fodder": f} (today 1 + 1 for every star; numbers may
  still change: always read them, never hard-code slot counts) or {} at the top star, `can_gain_star(p)`,
  `preview(p)` {"stars", "cap", "cap_before", "bonus_pct"}, `is_material`, `is_fodder`, `fodder_min_rarity(p)`,
  `species_key(p)`, `cheaper(a, b)` (sort order: rarity, stars, level, mutations, age). Stars: start by rarity
  (1★..5★), up to start + 3, never above 7★; level caps 1★ 20, 2★ 40, 3★ 60, 4★ 80, 5★ 120, 6★ 160, 7★ 200
  (AfkRules.level_cap); every star above the start gives +12 % to all stats (AfkRules.STAR_BONUS).
- GameData (do not edit game_data.gd):
  - signal `creature_ascended(uid, stars)` (then `roster_changed`).
  - `ascend_blocked()` (team + favourites: never used), `ascend_cost(uid)`, `ascend_candidates(uid)`
    {"material": Array[Dictionary], "fodder": Array[Dictionary]} cheapest first (a pet may be in both lists; the team
    and the favourites are never offered), `ascend_auto_pick(uid)` {"material": uids, "fodder": uids} or {} (not
    enough pets), `can_ascend(uid, material_uids, fodder_uids)`, `ascend(uid, material_uids, fodder_uids)` ->
    {"stars", "cap", "cap_before", "refund" (the used pets' levels come back, already added), "used" (the pets that
    are gone)} or {} (invalid), `ascend_best(uid)` = auto pick + ascend.
- Пузипедия (`CollectionBook`, `GoalsBook`): 60 species = 55 element combinations ("c:lo_hi") + 5 Supreme Legends
  ("s:lo_hi_4", their own species; a Supreme does NOT open the hybrid of its pair), + 10 mutations + 7 colours =
  TOTAL 77 entries. New: `SPECIES_COUNT` 60, `SUPREME_COUNT` 5, `supreme_entry(key)`, `supreme_keys()` (Поход order:
  2_6_4, 0_3_4, 4_7_4, 0_8_4, 8_9_4), `species_entry(p)`. GoalsBook: `seen`, `tiers` (hybrids only), `supremes`
  (combo key -> true), `discovery_of(uid)["combo"]` = «Новое!» for a new species (a new Supreme too).
- Achievements: 39 now (+ «Первое вознесение», «Шесть звёзд», «Семь звёзд», «Мастер вознесения»; stats "ascends",
  "max_stars"); «Коллекционер» 39, «Вся Пузипедия» 77. The goals UI is data-driven: nothing to do for them.
- `Season`: `days_left()` (days of the event month left, today included), `day_override` (1-31 for tests/shots, 0 =
  calendar), plus the old `current()`, `title()`, `hint()`, `featured_mutation()`, `month_override`. The season's
  bonus already applies to every summon in October and December (GameData.make_summoned).
- Known failing at the start (orchestrator's, ignore): none expected; if an old test of yours breaks because of the
  77-entry Pedia or the new achievements, fix it if it is your file, else report it.

## 2. Owners (exclusive)
| owner | files |
|---|---|
| S summon ceremony | screens/lab.gd + .tscn, ui/summon/* (+ new files there), ui/reveal_overlay.gd + .tscn, ui/reveal_fx.gd, ui/season_banner.gd, scripts/gamepad_nav.gd (only the summon/reveal parts), scripts/audio/sfx_bank.gd (only ADD new ids + recipes; keep the old ones), tests/test_afk1_summon.gd, new tests/test_afk2_summon.gd, tests/test_stage6a_audio.gd (only if your new sounds need it); smokes/shots: smoke_23_summon, shot_afk1_summon, shot_reveal, new shot_afk2_summon |
| E ascension | new ui/ascend/*.gd + .tscn, ui/hero_panel.gd + .tscn (stars row, the «Вознести» entry, the cap texts only), ui/creature_card.gd + .tscn, ui/team_slot.gd + .tscn, screens/home.gd + .tscn (opening/closing the ascension, back), tests/test_afk1_economy.gd, tests/test_stage5_cards.gd, new tests/test_afk2_ascend_ui.gd; smokes/shots: smoke_24_economy, shot_afk1_economy, new smoke_25_ascend, new shot_afk2_ascend |
| P Пузипедия | ui/goals/book_panel.gd + .tscn, ui/goals/book_cell.*, ui/goals/book_detail.*, ui/goals/book_samples.*, new ui/goals/species_*.gd + .tscn, tests/test_stage6v_goals_ui.gd (only its Pedia parts), new tests/test_afk2_pedia.gd; smokes/shots: smoke_17_goals_tab (only its Pedia parts), shot_stage6v_goals, new shot_afk2_pedia |
Everything else (main.gd, game_data.gd, scripts/afk/*, goals rules, achievements, season.gd, tutorial, ui/coach/*,
the orchestrator's tests) is the orchestrator's: report what you need there.

## 3. Tasks
### S — the summon ceremony (R02, R03, R04, R05) and the season banner
1. ×1 ceremony (new ui/summon/summon_ceremony.gd or similar; reveal_overlay.gd is already 761 lines): over the
   portal's rune circle a capsule (drawn or simple art; cute, our TV-tummy motif) appears glowing in a START colour
   and may «jump» up to the real rarity: e.g. a Legendary may start blue (Редкая), jump to purple (Эпическая), then
   to gold (Легендарная). Each jump = flash + small shake + rising sound; the number of jumps per pet is random but
   reproducible (seed it with the pet uid); a Common never jumps; the final colour is always the real one
   (GameData.RARITIES[r]["c"]). Then the capsule cracks and the pet's card appears (R04): a gold card with a
   hologram shine, the portrait, rarity name in its colour, the stars stamped in one by one, «Новое!» ribbon when
   GameData.discovery_of(uid)["combo"]. Then the existing result actions («Ещё раз», «Готово», «Рассмотреть»).
   A tap anywhere skips straight to the card (and a second tap on the card does not trigger a button by accident).
   «Нажми, чтобы пропустить» hint at the bottom. Legendary and Supreme get the big moment (rays, more particles via
   GraphicsQuality.particle_count, half on Platform.is_phone()); the jump must read without words.
2. ×10 (R05): ten cards face down in the existing layout (fits 853 logical width with 96 px safe margins, 1600x720,
   1280x820), each back glowing in its rarity colour (the hint); tap a card = flip it (a bigger flash for
   Legendary+); «Открыть все» flips the rest at once (short stagger); then «Ещё ×10» (when affordable) and «Готово».
   A tap on a flipped card opens the ×1 card view for that pet (no capsule). ×10 opens fully in two taps.
3. Portal (R02): bring the summon screen closer to R02 (living portal: soft pulsing glow, slow particles, the banner
   cards look like R02), keep everything that works (rates, pity line, buy scroll, CoachTarget "summon").
4. Season banner: in October and December the normal banner shows the season (Season.title / hint, «Ещё N дн.» from
   Season.days_left(), its own colours: pumpkin orange / icy blue, a little drawn decor: leaves or snow), outside
   them nothing seasonal. Shots pin Season.month_override and Season.day_override.
5. Sounds: add new Sfx ids (capsule jump, card flip, ...) to scripts/audio/sfx_bank.gd (IDS + recipe), keep
   reveal_1..5 for the final rarity.
6. Tests tests/test_afk2_summon.gd: the jump sequence ends on the real rarity and never starts above it; a Common
   never jumps; a tap skips to the card; ×10: tapping one back flips only it, «Открыть все» flips all ten; the
   season banner only in October/December with the days left. Smoke smoke_23_summon (updated): ×1 with skip, ×10
   with «Открыть все», «Ещё ×10», «Готово». Shots shot_afk2_summon: capsule mid-jump (Legendary), the card (Epic +
   Supreme with «Новое!»), ×10 backs, ×10 half flipped, ×10 all open, season banners (Oct, Dec), phone 1600x720 +
   normal 1280x820 + compact 853, day and night. Look at every PNG and iterate until it is premium.

### E — ascension (R08)
1. New ui/ascend/ (an OverlayPanel so GamepadNav and back treat it as a modal): title ribbon «Вознесение питомца»;
   left: the slots «Материал» (GameData.ascend_cost(uid)["material"] of them) and «Корм» ("fodder") as round gold
   frames (empty = silhouette + «+», filled = the portrait + a small remove mark); middle: the pet's card (portrait,
   name, stars, «Ур. 57 / 80»); right: the next star (AscendRules.preview: the stars +1 glowing, «+12 % ко всем
   характеристикам», «Предел уровня 80 → 120»). Bottom: «Вознести» (big gold; enabled only when
   GameData.can_ascend) and «Вознести лучшего» (fills the slots with GameData.ascend_auto_pick, then a short
   confirmation: which pets go and what comes back («Вернётся 1 250 опыта и 980 пузи-крема»), «Вознести» /
   «Отмена»; disabled when ascend_auto_pick is {}). At the top star: «Высшая звезда» and no buttons.
2. Tapping a slot opens a picker (a sheet with CreatureCard-like cells, cheapest first) from
   GameData.ascend_candidates(uid): "material" for a material slot, "fodder" for a fodder slot; a pet already chosen
   in another slot is marked and cannot be chosen twice; an empty list says what is needed («Нужен питомец того же
   вида» / «Нужен питомец редкости «Эпическая» или выше»). Favourites and the team are never offered (GameData
   already filters them) — say so in a small hint.
3. The moment: on success the card flashes, the new star stamps in, «+1 ★» pop, the cap text counts up, a sound
   (existing Sfx ids), then the overlay is ready for the next star. The used pets leave the slots.
4. Hero panel: a «Вознести» entry next to the stars (with a small red dot when GameData.ascend_auto_pick(uid) is not
   empty; compute it only when the panel shows a pet or the roster changes, never per frame); at the level cap the
   texts become «Предел уровня» + «Вознеси, чтобы поднять предел» with the entry highlighted; at the top star no
   entry. Roster cards and team slots show the stars (AfkRules.stars_of) if they do not yet.
5. Back (Android/Esc) closes the picker, then the confirmation, then the overlay. Gamepad focus works in all of them.
6. Tests tests/test_afk2_ascend_ui.gd: the overlay opens from the hero panel; slot counts follow ascend_cost;
   the picker lists only candidates (no favourites/team); «Вознести» disabled until valid; ascending adds a star and
   removes the used pets; «Вознести лучшего» + confirm ascends; the top star state; the cap texts on the hero panel.
   Smoke smoke_25_ascend (real buttons): fill by picker, ascend, ascend best, back. Shots shot_afk2_ascend: empty,
   filled, the confirmation, the picker, just ascended, top star, hero panel at the cap; phone + normal + compact,
   day and night.

### P — Пузипедия on 60 species
1. ui/goals/book_panel.gd (+ new ui/goals/species_*.gd as needed): the species as a grid of portrait cells: the 55
   combinations in CollectionBook.combo_keys() order and the 5 Supreme Legends (supreme_keys(), gold frames, a
   crown); a discovered cell shows the portrait (the best tier owned: GoalsBook.tiers; the Supreme its own art),
   an undiscovered one a dark silhouette with «?». Counters «Виды 34 / 60», «Мутации 6 / 10», «Окрасы 4 / 7» and the
   overall progress with the milestones (as now: every 10 entries a reward, GameData.claim_milestone()).
2. Tapping a species opens a detail: the name (as the game names that pair; the Supreme's name), the two elements
   with their icons, «Ступень III» (best owned) or «Ещё не найден», where to find it: hybrids «Обычный призыв»,
   «Звёздный призыв» (Epic+ only, so pairs found there are Epic or better), Supreme Legends «Звёздный призыв — 4 %»
   (shared by the five), «Обычный призыв — 0,5 %», «Босс главы N Похода · <chapter name>» (CampaignRules), and
   «Есть в Супердоме: N» (pets of that species in GameData.roster). Mutations and colours keep their rows/details.
3. It must fit 1600x720 phone, 1280x820 and compact 853 (cells scale; the grid scrolls by finger, a tap opens the
   detail, a drag never opens it), gamepad focus walks the cells, back closes the detail.
4. Tests tests/test_afk2_pedia.gd: 60 species cells (5 Supreme), discovered vs silhouette, the detail texts for a
   hybrid and for a Supreme, the counters, milestones still claim once. Smoke smoke_17_goals_tab (its Pedia parts).
   Shots shot_afk2_pedia: an early book (few found), a rich book (most found, a Supreme found), a hybrid detail, a
   Supreme detail; phone + normal + compact, day and night.

## 4. Done = all green
Your new tests, smoke and shots green; `& .tools/check.ps1 -Smoke -Scenes <yours> -Shots -ShotFilter <yours>` and the
lint of your files clean; the whole `-Tests` run at the end; PNGs reviewed. Report in Russian: Что сделано / Файлы /
Как проверить / Решения и риски / dead files to delete / new icon ids / what you need from the orchestrator.
