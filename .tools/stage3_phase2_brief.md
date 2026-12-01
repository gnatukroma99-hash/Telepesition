# Stage 3 phase 2 brief (A, H, L, G) — read right after `.tools/stage3_contract.md`

## Phase 1 status (all in the working tree)
- D DONE — the GameData API of contract §2.1 is final (scripts/game_data.gd):
  - `display_name(p)`, field `nick`, `rename(uid, nick)`, `NICK_MAX`.
  - `mutate_preview(p, lock_idx)` / `mutate_existing(p, lock_idx)`:
    - with 2 mutations and no lock, BOTH change to two distinct NEW ones;
    - lock 0/1 keeps that mutation in the same slot index.
  - `sorted_roster(sort_key, el_filter)` and `SORT_KEYS`.
  - `signal lab_pair_changed`. Emitted by set_lab_slot, apply_recipe_to_lab, load/new/reset, and by release when it changes lab_pair.
  - `breed_preview(...)["pair_chances"]`: "lo_hi" -> float, sums to 1.
  - `legend_progress(key)`; `recipe_parents(key, mutagen)` (~3 ms for 200 creatures); `apply_recipe_to_lab(key)`.
  - `apply_battle_result(...)["fighters"]`: team order, [{uid, name (display_name), xp_gain, lvl_from, xp_from, lvl_to, xp_to}]. At level 60 xp stays 0.
  - Settings, through Settings.get_value/set_value. Invalid values are rejected; `Settings.changed(key)` is emitted on change.
    - "home_sort": String "rarity"|"level"|"new", default "new";
    - "home_filter": int -1..9, default -1.
- P — DONE:
  - the theme variations of §2.3: HpBarHigh/Mid/Low, TurnPlayerChip/TurnEnemyChip, ReserveDotAlive/Active/Fainted, ToggleCardButton, SlotButton, ChipButton, TagGoodLabel/TagBadLabel;
  - 13 new icons: rename sort filter flag dna capsule heart unlock eye retry target recipe hourglass;
  - `IconChip.set_clickable(on)`.

  The Portraits autoload (ui/portrait_cache.gd) exists with the §2.2 API: `bind_portrait(target, p, size_px)`, `get_portrait`, `key_for`, `signal portrait_ready`, `is_supported`, `clear`. P is finishing its tests and shots. Headless runs (smoke/tests) show placeholders; windowed shots bake real portraits.
- B is still working on the battle screen. The BattleArena API of §2.4 (`is_active()`, `surrender()`, `signal battle_surrendered`, smoke API names) is final: code against the contract. B's files may be mid-change for a while.
- Every ScreenBase already has `fx` (FXManager) and `holo_mat` (the holo-foil ShaderMaterial used for legend art), passed in by main via setup_shell().

## Parallel work and cross-owner hooks
A, H, L and G (and B and P, who are finishing) edit the same tree at the same time. Each touches ONLY its own files (contract §1).

Create these hooks FIRST, in your first minutes, so the others can wire them. Each must have real behaviour.
- H:
  - `CreatureCard.set_disabled_reason(text)` and `set_read_only(on)` (§2.5);
  - `HomeScreen.select_uid(uid)`, `open_mutate_dialog(uid)`, `open_rename_dialog(uid)`;
  - `ui/sort_filter_bar.tscn` with `class_name SortFilterBar`:
    - `signal changed(sort_key: String, el_filter: int)`;
    - `set_state(sort_key: String, el_filter: int)`;
    - `set_compact(on: bool)`;
    - `var persist: bool = false` (true = reads and writes Settings "home_sort"/"home_filter").

    The home screen uses it with persist = true; L's picker instances it read-only with persist = false.
- L: LabScreen `signal view_creature_requested(uid: int)`, `open_picker(slot: int)`, `show_reveal(child: Dictionary, instant: bool = false)`.
- G: LegendsScreen `signal recipe_requested(sup_key: String)`, `open_detail(sup_key: String)`.
  - Keep the existing `trial_requested` signal DECLARED (unused) until the end: main.gd (A) disconnects it, and the orchestrator removes it after the merge.
- A:
  - `ScreenBase.can_leave(next_tab) -> bool` (virtual) and `main.request_tab(tab)`;
  - ArenaScreen `show_prep()`, `open_trials()`, `ask_surrender(next_tab)`;
  - the main wiring of the routes of §2.4. Today `main._on_creature_bred` sets the home hero; main must stop jumping to home after breeding.

Until another owner's hook exists, code against the contract name. Expect a missing-method failure in your check runs until then. Never stub or edit someone else's file.

## Rules recap (the contract's top section is binding)
- Godot 4.3 only, explicit types.
- No emoji. Russian UI. No technical words in the UI.
- Theme variations only: no add_theme_*_override for styles/sizes/fonts.
- Sizes:
  - text >= 16; BadgeLabel 14 only for digits;
  - touch targets >= 48, and >= 56 in compact.
- Support night + day, and normal + compact: `-- --ui-compact --ui-scale=1.5`. The strictest case is ~853x547 logical.
- 60 FPS on a mid phone: pool nodes, no per-frame allocations, at most ONE live CreatureView per screen state where possible (use Portraits for lists and grids).
- No stubs/TODO. gdlint 0 without new disables. NEVER gdformat. Do not commit. Old saves keep loading (smoke_3_legacy).
- Esc and the close button close your overlays: handle_back returns true while an overlay is open.
- Premium bar:
  - The user called the old UI «фигня»; stage 2 set the style «коллекционные карточки в ночном небе».
  - Look at the current screens first: `.tools/shots/ui_*.png`, `home_*.png`, `lscr_*.png` from stage 2, possibly stale.
  - Make your screen clearly better: clear hierarchy, 8 px grid, rarity/element colour only where it means something.
  - Every screen answers «что у меня есть и что делать дальше».

## Tools
- Godot:
  - console: `C:\Users\HomePC\Documents\Godot_v4.3-stable_win64_console.exe`;
  - windowed preview: `C:\Users\HomePC\Documents\Godot_v4.3-stable_win64.exe --path <project> -- --ui-compact --ui-scale=1.5`.
- gdlint: `C:\Users\HomePC\godot-tools\gdtoolkit-venv\Scripts\gdlint.exe`. NEVER gdformat.
- Harness:
  - Command: `powershell -NoProfile -ExecutionPolicy Bypass -File .tools\check.ps1 [-Smoke] [-Tests] [-Lint] [-Shots -ShotFilter <shot_name>] [-Scenes smoke_6_battle3d,smoke_8_ui] [-Keep]`. `-Scenes` takes a comma list, and ".tscn" is optional.
  - It runs on an isolated temp copy and is parallel-safe; read its header.
  - ALWAYS redirect to a file (`*> <file>`) and filter with Select-String. NEVER pipe it into `Select-Object -First N`: that kills the harness and orphans a Godot window.
  - Delete your `-Keep` temp dirs afterwards: `%TEMP%\tt_check_*` and `%APPDATA%\tt_check_*`.
- Failures in OTHER owners' files can show up in your runs while they work. Judge your own files and scenes.
- Read your PNGs in `.tools/shots/` and iterate until the screen looks premium.
- New shot scenes: copy the pattern of the existing `.tools/smoke/shot_*.gd` (smoke base, `--shots` dir, windowed).
- The PowerShell console garbles Cyrillic: read files with the file-read tool.

## Report
- what you did and which files;
- how you verified it: commands, results, PNG paths;
- risks;
- exact change requests for other owners;
- any smoke/test lines you edited outside your files.

End with RESULT: PASS or RESULT: FAIL.
