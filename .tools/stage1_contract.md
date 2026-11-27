# Stage 1 contract (orchestrator-owned; implementers follow it EXACTLY, the orchestrator's tests call these names)

Spec: .tools/spec_ru.txt lines 100-111 (Этап 1 — игровая петля) + rules lines 20-31.
Godot 4.3, GDScript, explicit types for Variant values, no 4.4+ features, Russian UI text, no stubs/TODO.
gdlint must stay at 0 problems (C:\Users\HomePC\godot-tools\gdtoolkit-venv\Scripts\gdlint.exe), never gdformat.

## 1. GameData — scripts/game_data.gd (owner: agent A)
Keep every existing public member working (get_by_uid, make_founder_instance, make_supreme_demo, roll_passives,
calc_stats, get_skills_for, eff_of, breed, mutate_existing, save_game, load_game, new_game, _migrate_save,
_normalize_creature, all constants). New / changed:

```
signal creature_leveled_up(uid: int, new_lvl: int)   # emitted once per level gained (animated in stage 4)
const SAVE_VERSION: int = 2
const MAX_LVL: int = 60
const TEAM_SIZE: int = 3
const PITY_EVERY: int = 30
const TRIALS: Array = [...]  # exactly 5 dicts in ladder order: {"key": String (SUPREME_LEGENDS key),
                             #   "lvl": int, "reward": int}; lvl = 20, 28, 35, 42, 50
var save_path: String = SAVE_PATH  # save_game()/load_game() MUST use this (tests redirect it)
var trials_done: Array = []        # ints: TRIALS indices cleared at least once
var pity_count: int = 0            # breedings in a row whose child had rar < 4

func xp_to_next(lvl: int) -> int   # 20 + lvl * lvl * 2; returns 0 when lvl >= MAX_LVL
func add_xp(p: Dictionary, amount: int) -> int
    # adds XP to creature p, levels up as many times as needed, caps at MAX_LVL (xp = 0 at cap);
    # returns levels gained; emits creature_leveled_up(uid, new_lvl) for each level
func battle_rewards(won: bool, enemy_levels: Array) -> Dictionary
    # pure (no side effects): {"custard": int, "xp": int}. XP per participant scales with enemy levels
    # (≈1-2 wins per level around lvl 12, ≈4-6 wins per level around lvl 50); loss XP = round(30% of win XP).
    # custard: win ≈ 95 at average enemy lvl 12, grows with level; loss ≈ 15-25% of the win amount.
func apply_battle_result(won: bool, player_uids: Array, enemy_levels: Array, trial_index: int = -1) -> Dictionary
    # NOT called for practice battles. Gives custard; XP via add_xp to every player uid that is in the roster;
    # wins += 1 on a win; trial win: first clear appends to trials_done and pays TRIALS[i]["reward"]
    # on top, replays pay battle custard only; saves once. Returns
    # {"won": bool, "custard": int, "xp": int, "level_ups": Array of {"uid": int, "from": int, "to": int},
    #  "trial_index": int, "trial_passed": bool, "first_clear": bool}
func team_units() -> Array         # creature dicts in team order; uids missing from roster are skipped
func is_in_team(uid: int) -> bool
func team_add(uid: int) -> bool    # false if unknown uid, already in team or team already has TEAM_SIZE
func team_remove(uid: int) -> bool
func team_move(uid: int, delta: int) -> bool  # -1 = earlier (fights sooner), +1 = later; false at the edge
func can_release(uid: int) -> bool # false if unknown, in team, or the last creature in the roster
func release_refund(p: Dictionary) -> int     # small custard refund by rarity (rar 1 < 2 < 3 < 4 < 5), > 0
func release(uid: int) -> int      # if can_release: removes it, adds refund, keeps lab_pair valid & distinct,
                                   # saves; returns refund (0 = refused, nothing changed)
func set_lab_slot(slot: int, uid: int) -> bool  # false if unknown uid or the OTHER slot holds the same uid
func breed_preview(a: Dictionary, b: Dictionary, mutagen: bool) -> Dictionary
    # exact probabilities from the same rules as breed() (integrate over e-pick, tier bump, variant, pity):
    # {"pairs": Array of [lo, hi] reachable from the parents' own elements (sorted, unique),
    #  "wild_chance": float (chance that e2 becomes a random element),
    #  "tiers": Dictionary tier(int) -> probability,
    #  "rarity": Dictionary 1..5 (int) -> probability, sums to 1.0 (5 = Высш. лега); include the wild-element
    #            branch too, so it matches breed() statistically,
    #  "supreme_key": String (SUPREME_LEGENDS key matching one of "pairs" at some tier; "" if none),
    #  "supreme_chance": float, "recipe_hint": String (Russian, e.g. "До Астрал-Винки нужна IV ступень"; ""),
    #  "pity_left": int (breedings until the guaranteed Legendary; 1 = the next one is guaranteed)}
func breed(a, b, mutagen) -> Dictionary  # signature/behaviour unchanged + pity: if pity_count >= PITY_EVERY - 1
    # and the child is not a Высш. лега, its rar becomes max(rar, 4); afterwards pity_count = 0 if rar >= 4
    # else pity_count + 1. Must still refuse (return {}) without enough custard and append the child to roster.
func make_wild(lvl: int, tier: int) -> Dictionary  # random hybrid, NOT added to roster, uid < 0, built by the
    # same construction code as bred hybrids (names, colours, passives by rarity), tier 0..4
func generate_enemies(team_units: Array) -> Array  # 3 wild creatures; level = avg team lvl ±2 (1..MAX_LVL);
    # tier suited to the level; tuned so the STARTING team wins 55-75% (tests/test_balance.gd measures it)
func expected_tier(lvl: int) -> int  # design curve: the tier (0..4) a player's team is expected to have at
    # this level. generate_enemies: enemy tier follows the TEAM's average tier (supreme = 4), never above
    # expected_tier(avg lvl) -> no walls for teams behind the curve, breeding ahead of the curve pays off.
func trial_unlocked(index: int) -> bool  # index 0 always; index i only if i - 1 is in trials_done
func trial_enemies(index: int) -> Array  # enemy team of TRIALS[index]; the boss (make_supreme_demo(key) at
    # TRIALS lvl) fights LAST; escorts allowed
```
Save v2: write "version": 2, "trials_done", "pity_count". Migration v0/v1 -> v2 fills defaults, drops team
uids missing from the roster, keeps max TEAM_SIZE team members, makes lab_pair valid and distinct.
Fixtures (read-only): .tools/smoke/fixtures/legacy_save_v0.json (original code), .tools/smoke/fixtures/save_v1.json
(stage 0 code: 12 creatures, custard 742, night_mode false, team of 2).

## 2. BattleRules — scripts/battle_rules.gd (owner: agent B, NEW file)
```
class_name BattleRules
extends RefCounted
## Pure battle rules: no nodes, no awaits, no GameData writes; all randomness through the rng argument.
const CRIT_BASE: float = 0.06
const CRIT_PASSIVE: float = 0.14   # s_crit
const CRIT_MULT: float = 1.5
const THORNS_PCT: float = 0.18     # u_thorns: share of PHYSICAL damage returned to the attacker
const CLEANSE_CH: float = 0.45     # u_cleanse at end of turn
const BREAK_CH: float = 0.30       # u_break on hit
const STAB_BONUS: float = 0.18     # s_stab: skill element is one of the attacker's elements
const VS_BONUS: float = 0.25       # s_vs_*: defender has that element
const ACC_BONUS: float = 0.12      # s_acc
static func make_fighter(p: Dictionary) -> Dictionary
    # keys at least: p, st, max, hp, status (""|burn|curse|freeze|stun), status_turns, skills, locked,
    # barrier, first, rev, time_loop, def_mod, mag_mod
static func has_passive(f: Dictionary, id: String) -> bool
static func hit_chance(a: Dictionary, sk: Dictionary) -> float   # sk.acc/100 (+ACC_BONUS with s_acc), <= 1.0
static func crit_chance(a: Dictionary) -> float                  # CRIT_BASE (+ CRIT_PASSIVE with s_crit)
static func damage_mult(a: Dictionary, d: Dictionary, sk: Dictionary) -> float
    # deterministic: type effectiveness × (1 + STAB_BONUS) × (1 + VS_BONUS) when applicable
static func base_damage(a: Dictionary, d: Dictionary, sk: Dictionary) -> float
    # deterministic damage (roll = 1.0, no crit, no first-strike/barrier consumption):
    # ((2*lvl/5 + 2) * pw * atk / def) / 48 + 3, then × damage_mult and deterministic modifiers
    # (s_res, u_exec, u_berserk, def_mod / mag_mod, mega modifiers); atk = Сила (st[1]) for "p",
    # Магия (st[3]) × mag_mod for "m"; def = Защита (st[2]) × def_mod
static func choose_ai_skill(me: Dictionary, foe: Dictionary, rng: RandomNumberGenerator) -> int
    # never a locked skill; favours higher expected damage (effective hits); heals when HP < 35% of max;
    # never heals at full HP
static func a_moves_first(a: Dictionary, b: Dictionary, sk_a: Dictionary, sk_b: Dictionary,
        rng: RandomNumberGenerator) -> bool
    # higher priority first (skill "pri" + 1 for u_first on its first attack); equal -> higher speed;
    # equal speed -> coin flip
static func resolve_skill(a: Dictionary, d: Dictionary, sk: Dictionary, rng: RandomNumberGenerator) -> Array
    # a uses sk on d: mutates both, returns event dicts
static func end_of_turn(f: Dictionary, other: Dictionary, rng: RandomNumberGenerator) -> Array
    # f's end-of-turn: DoT, regen, summon, cleanse, ailment countdown
static func simulate_battle(pl_units: Array, en_units: Array, rng: RandomNumberGenerator,
        max_turns: int = 300) -> Dictionary
    # instant battle, both sides use choose_ai_skill, SAME turn flow as BattleArena (oath locks, faint ->
    # next fighter, end_of_turn); returns {"won": bool, "turns": int, "pl_alive": int, "en_alive": int}
```
Events: Dictionary with "type" (String) and "text" (Russian log line) plus fields. Minimum set:
"skip" {who: "a"|"d", reason}, "miss", "dodge", "hit" {dmg: int, crit: bool, mult: float},
"heal" {who, amount}, "thorns" {dmg} (to the attacker), "drain" {amount} (to the attacker),
"status" {who, status, turns}, "status_end" {who, status}, "cleanse" {who, status}, "dot" {who, dmg},
"regen" {who, amount}, "break" {who}, "mega" {id, text}, "revive" {who}.
In end_of_turn events "who" is "self" (f) or "other".
Mechanics: keep EVERY existing one with the same numbers (freeze/stun skip chances, u_dodge, m_eclipse,
u_exec, u_berserk, u_barrier, m_immortal, m_oath locks + penalties, m_summon, m_mirror, m_time, u_vamp,
on-hit statuses, u_regen, DoT 10%, s_res, u_first) and ADD (spec): u_thorns, u_cleanse, u_break,
s_crit + crits for everyone (×1.5), accuracy/misses (skill "acc" + s_acc), s_stab, all s_vs_*, "drain"
of «Вихрь клевера» (heal 35% of damage dealt), m_time lowers BOTH def_mod and mag_mod, ailments last
2-3 turns (status_turns), smarter AI, priority/speed turn order bug fixed.

## 3. BattleArena — scripts/battle_arena.gd (owner: agent B, wave 2)
```
signal battle_finished(won: bool, reward: int)   # unchanged; exactly once per battle
var last_result: Dictionary = {}                 # apply_battle_result() output; {} for practice
func start_battle(player_units: Array, enemy_units: Array, practice: bool = false,
        trial_index: int = -1) -> void
```
All logic through BattleRules; on the end: practice -> nothing paid; otherwise
last_result = GameData.apply_battle_result(won, uids of player creatures, enemy levels, trial_index).

## 4. main.gd (owner: agent B, wave 2) — functional UI for the loop
Keep the current code-built style (stage 2 moves UI to scenes/theme, stage 3 redesigns screens): add only
what the loop needs. All text Russian, no tech words, DON'T add new emoji (stage 2 replaces them with icons);
min button height 48. Use only the GameData API of section 1 and the BattleArena API of section 3.
- Супердом: a "Команда" block above the creature list: 3 slots in fight order (name + level, or «Пусто»),
  per slot «Раньше» / «Позже» (team_move) and «Убрать» (team_remove); clicking a slot selects that creature.
  Hero panel: level and XP («Ур. 12 · опыт 34/308», at MAX_LVL «Ур. 60 · максимум») + a ProgressBar;
  button «В команду» / «Убрать из команды» (disabled «Команда полная» when 3/3); button «Отпустить»
  (disabled with the reason when in team / last) -> ConfirmationDialog with Russian texts
  («%s уйдёт из Супердома. Вернётся %d пузи-крема.», OK «Отпустить», Cancel «Оставить»).
  Creature cards: mark team members («в команде»).
- Лаборатория: slot changing goes through set_lab_slot (never the same creature in both slots — skip it).
  Preview block from breed_preview(): possible element pairs (ELEMENTS names), tier chances (I-IV),
  rarity chances in % for all 5 rarities, recipe_hint, «До гарантированной Легендарной: N».
  Refresh it when parents or the mutagen toggle change.
- Арена: normal battle = GameData.team_units() vs GameData.generate_enemies(team); empty team -> message
  «Команда пуста — добавь персонажей в Супердоме» + button «В Супердом» instead of a battle. On
  battle_finished show a result block from arena.last_result: custard, XP per fighter, level-ups
  («Тинки-Винки: ур. 13!»), trial passed; buttons «Ещё бой» and «В Супердом». Practice battles: result
  without rewards.
- Высш. леги: «Испытания» ladder above the legend cards: 5 rows — «Испытание N: <legend name>»,
  «Рекомендуемый уровень: L», reward, status «Пройдено» / «Доступно» / «Закрыто — пройди предыдущее»,
  button «Начать испытание» (enabled if trial_unlocked) -> arena with
  start_battle(GameData.team_units(), GameData.trial_enemies(i), false, i). Keep legend cards + practice.
- HUD custard always current (_update_hud after every change). Never two battle_finished connections.
