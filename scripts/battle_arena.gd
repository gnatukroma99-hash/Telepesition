class_name BattleArena
extends VBoxContainer

signal battle_finished(won: bool, reward: int)

const MEGA_COLORS: Dictionary = {
	"m_immortal": "#9333ea",
	"m_summon": "#3b82f6",
	"m_oath": "#f59e0b",
	"m_eclipse": "#7c3aed",
	"m_mirror": "#00e5ff",
	"m_time": "#22d3ee",
}

var fx: FXManager
var pl_team: Array = []
var en_team: Array = []
var pi: int = 0
var ei: int = 0
var busy: bool = false
var over: bool = false
var is_practice: bool = false
var trial_index: int = -1
var last_result: Dictionary = {}

var stage: Control
var pl_rig: TubbyRig
var en_rig: TubbyRig
var pl_hp_lbl: Label
var en_hp_lbl: Label
var pl_bar: ProgressBar
var en_bar: ProgressBar
var log_lbl: Label
var moves_box: GridContainer

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func init_arena(p_fx: FXManager) -> void:
	fx = p_fx
	add_theme_constant_override("separation", 12)
	_build_ui()


func start_battle(
	player_units: Array, enemy_units: Array, practice: bool = false, p_trial_index: int = -1
) -> void:
	_rng.randomize()
	trial_index = p_trial_index
	last_result = {}
	pl_team.clear()
	en_team.clear()
	for u in player_units:
		pl_team.append(BattleRules.make_fighter(u))
	for u in enemy_units:
		en_team.append(BattleRules.make_fighter(u))
	pi = 0
	ei = 0
	busy = false
	over = false
	is_practice = practice
	if pl_team.is_empty() or en_team.is_empty():
		over = true
		return
	BattleRules.apply_oath_locks(pl_team[pi], en_team[ei])
	_refresh_stage()
	log_lbl.text = "Бой начался! Вперёд, %s!" % pl_team[pi]["p"]["name"]
	_refresh_moves()


func _build_ui() -> void:
	stage = Control.new()
	stage.custom_minimum_size = Vector2(0, 340)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	add_child(stage)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#241442")
	stage.add_child(bg)

	en_hp_lbl = Label.new()
	en_hp_lbl.position = Vector2(20, 14)
	en_hp_lbl.add_theme_font_size_override("font_size", 18)
	stage.add_child(en_hp_lbl)

	en_bar = ProgressBar.new()
	en_bar.position = Vector2(20, 44)
	en_bar.size = Vector2(280, 18)
	en_bar.show_percentage = false
	stage.add_child(en_bar)

	pl_hp_lbl = Label.new()
	pl_hp_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	pl_hp_lbl.offset_left = -310
	pl_hp_lbl.offset_top = -66
	pl_hp_lbl.offset_right = -20
	pl_hp_lbl.add_theme_font_size_override("font_size", 18)
	stage.add_child(pl_hp_lbl)

	pl_bar = ProgressBar.new()
	pl_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	pl_bar.offset_left = -310
	pl_bar.offset_top = -36
	pl_bar.offset_right = -20
	pl_bar.offset_bottom = -18
	pl_bar.show_percentage = false
	stage.add_child(pl_bar)

	pl_rig = TubbyRig.new()
	pl_rig.position = Vector2(210, 210)
	stage.add_child(pl_rig)

	en_rig = TubbyRig.new()
	en_rig.position = Vector2(720, 160)
	stage.add_child(en_rig)

	log_lbl = Label.new()
	log_lbl.text = "Нажми «Начать бой» или выбери Высш. легу для тест-боя!"
	log_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_lbl.add_theme_font_size_override("font_size", 18)
	add_child(log_lbl)

	moves_box = GridContainer.new()
	moves_box.columns = 2
	moves_box.add_theme_constant_override("h_separation", 10)
	moves_box.add_theme_constant_override("v_separation", 10)
	add_child(moves_box)


func _format_status(f: Dictionary) -> String:
	var st_id: String = str(f.get("status", ""))
	if st_id == "":
		return ""
	var st_name: String = str(GameData.STATUS_NAMES.get(st_id, st_id))
	var turns: int = int(f.get("status_turns", 0))
	if turns > 0:
		return " · %s (%d)" % [st_name, turns]
	return " · %s" % st_name


func _refresh_stage() -> void:
	if pl_team.is_empty() or en_team.is_empty():
		return
	var pl: Dictionary = pl_team[pi]
	var en: Dictionary = en_team[ei]
	pl_rig.setup(pl["p"], 1.05, 1.0)
	en_rig.setup(en["p"], 0.92, -1.0)
	var pl_rar: String = GameData.RARITIES[int(pl["p"]["rar"])]["n"]
	var en_rar: String = GameData.RARITIES[int(en["p"]["rar"])]["n"]
	pl_hp_lbl.text = "%s (%s) · %d/%d HP%s" % [
		pl["p"]["name"], pl_rar, pl["hp"], pl["max"], _format_status(pl)
	]
	en_hp_lbl.text = "%s (%s) · %d/%d HP%s" % [
		en["p"]["name"], en_rar, en["hp"], en["max"], _format_status(en)
	]
	pl_bar.max_value = pl["max"]
	pl_bar.value = pl["hp"]
	en_bar.max_value = en["max"]
	en_bar.value = en["hp"]


func _refresh_moves() -> void:
	for c in moves_box.get_children():
		c.queue_free()
	if over or pl_team.is_empty():
		return
	var pl: Dictionary = pl_team[pi]
	for i in range(pl["skills"].size()):
		var sk: Dictionary = pl["skills"][i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 56)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var locked: bool = int(pl["locked"]) == i
		btn.disabled = busy or locked
		var kind_txt: String = "леч." if sk["k"] == "s" else "сила %d" % sk["pw"]
		btn.text = ("🔒 " if locked else "") + "%s (%s)" % [sk["n"], kind_txt]
		btn.pressed.connect(_on_player_skill.bind(i))
		moves_box.add_child(btn)


func _alive_in_tree() -> bool:
	return is_inside_tree() and not is_queued_for_deletion()


func _wait(sec: float) -> bool:
	if not _alive_in_tree():
		return false
	await get_tree().create_timer(sec).timeout
	return _alive_in_tree()


func _on_player_skill(idx: int) -> void:
	if busy or over:
		return
	busy = true
	_refresh_moves()
	var pl: Dictionary = pl_team[pi]
	var en: Dictionary = en_team[ei]
	var e_idx: int = BattleRules.choose_ai_skill(en, pl, _rng)
	var events: Array = BattleRules.resolve_turn(pl, en, idx, e_idx, _rng)
	if not await _play_events(events):
		return
	var f_res: Dictionary = BattleRules.check_faints(pl_team, en_team, pi, ei)
	pi = int(f_res["pi"])
	ei = int(f_res["ei"])
	for sw_v in f_res["events"]:
		var sw: Dictionary = sw_v
		log_lbl.text = str(sw["text"])
	if bool(f_res["over"]):
		over = true
		_finish_battle(bool(f_res["won"]))
		_refresh_stage()
		_refresh_moves()
	else:
		BattleRules.apply_oath_locks(pl_team[pi], en_team[ei])
		busy = false
		_refresh_stage()
		_refresh_moves()


func _play_events(events: Array) -> bool:
	var last_actor: String = ""
	var actor_did_hit: bool = false
	for ev_v in events:
		if not _alive_in_tree():
			return false
		var ev: Dictionary = ev_v
		var actor: String = str(ev.get("actor", "pl"))
		if actor != last_actor:
			last_actor = actor
			actor_did_hit = false
		var delay: float = _present_event(ev, actor_did_hit)
		if str(ev["type"]) == "hit":
			actor_did_hit = true
		_refresh_stage()
		if delay > 0.0 and not await _wait(delay):
			return false
	return _alive_in_tree()


func _rig_for_side(side: String) -> TubbyRig:
	return pl_rig if side == "pl" else en_rig


func _event_rig(ev: Dictionary) -> TubbyRig:
	var actor: String = str(ev.get("actor", "pl"))
	var target: String = str(ev.get("target", "en"))
	var who: String = str(ev.get("who", "a"))
	if str(ev.get("phase", "skill")) == "eot":
		return _rig_for_side(actor if who == "self" else target)
	return _rig_for_side(actor if who == "a" else target)


func _present_event(ev: Dictionary, after_hit: bool) -> float:
	var ev_type: String = str(ev["type"])
	var actor_rig: TubbyRig = _rig_for_side(str(ev.get("actor", "pl")))
	var target_rig: TubbyRig = _rig_for_side(str(ev.get("target", "en")))
	log_lbl.text = str(ev.get("text", ""))
	if ev_type == "hit":
		_present_hit(ev, actor_rig, target_rig)
		return 0.55
	if ev_type == "heal":
		return _present_heal(ev, actor_rig, after_hit)
	if ev_type == "mega":
		_present_mega(ev, actor_rig, target_rig)
		return 0.45
	return _present_minor(ev, ev_type, actor_rig, target_rig)


func _present_hit(ev: Dictionary, actor_rig: TubbyRig, target_rig: TubbyRig) -> void:
	actor_rig.play_attack()
	var sk_e: int = int(ev.get("skill_e", -1))
	var e_col: Color = Color("#ffd23f") if sk_e < 0 else Color(GameData.ELEMENTS[sk_e]["c"])
	fx.burst(target_rig.global_position, e_col, 24, 240.0)
	fx.shake(stage, 10.0)
	target_rig.play_hit()
	var idmg: int = int(ev["dmg"])
	var crit: bool = bool(ev.get("crit", false))
	var mult: float = float(ev.get("mult", 1.0))
	var big: bool = crit or mult > 1.2
	var txt: String = ("-%d!" if crit else "-%d") % idmg
	fx.pop_text(target_rig.global_position, txt, Color("#ffd23f") if big else Color.WHITE, big)


func _present_heal(ev: Dictionary, actor_rig: TubbyRig, after_hit: bool) -> float:
	var rig: TubbyRig = _event_rig(ev)
	var is_skill_heal: bool = not after_hit and str(ev.get("who", "a")) == "a"
	if is_skill_heal:
		actor_rig.play_attack()
		fx.burst(rig.global_position, Color("#22c55e"), 18, 160.0)
	fx.pop_text(rig.global_position, "+%d" % int(ev["amount"]), Color("#7dffcf"))
	return 0.55 if is_skill_heal else 0.25


func _present_mega(ev: Dictionary, actor_rig: TubbyRig, target_rig: TubbyRig) -> void:
	var mid: String = str(ev.get("id", ""))
	var col: Color = Color(str(MEGA_COLORS.get(mid, "#a855f7")))
	fx.show_mega_seal(str(ev["text"]), col)
	if mid == "m_summon":
		fx.burst(target_rig.global_position, Color("#60a5fa"), 18, 190.0)
		fx.pop_text(target_rig.global_position, "-%d" % int(ev.get("dmg", 0)), Color("#60a5fa"))
	elif mid == "m_oath" or mid == "m_mirror":
		fx.pop_text(
			actor_rig.global_position, "-%d" % int(ev.get("dmg", 0)), Color("#ff4f6d"), true
		)


func _present_minor(
	ev: Dictionary, ev_type: String, actor_rig: TubbyRig, target_rig: TubbyRig
) -> float:
	if ev_type == "skip":
		return 0.45
	if ev_type == "miss":
		actor_rig.play_attack()
		fx.pop_text(target_rig.global_position, "ПРОМАХ", Color("#cbd5e1"))
		return 0.45
	if ev_type == "dodge":
		actor_rig.play_attack()
		fx.pop_text(target_rig.global_position, "УКЛОН", Color("#cbd5e1"))
		return 0.45
	if ev_type == "drain":
		fx.pop_text(actor_rig.global_position, "+%d" % int(ev["amount"]), Color("#7dffcf"))
		return 0.25
	if ev_type == "thorns":
		actor_rig.play_hit()
		fx.pop_text(actor_rig.global_position, "-%d" % int(ev["dmg"]), Color("#ff4f6d"))
		return 0.25
	return _present_status_or_eot(ev, ev_type, target_rig)


func _present_status_or_eot(ev: Dictionary, ev_type: String, target_rig: TubbyRig) -> float:
	if ev_type == "break":
		fx.pop_text(target_rig.global_position, "ЗАЩ↓", Color("#fb923c"))
		return 0.25
	if ev_type == "status":
		var st_id: String = str(ev.get("status", ""))
		var st_n: String = str(GameData.STATUS_NAMES.get(st_id, st_id))
		fx.pop_text(_event_rig(ev).global_position, st_n, Color("#c084fc"))
		return 0.25
	if ev_type == "dot":
		var dm: int = int(ev["dmg"])
		fx.pop_text(_event_rig(ev).global_position, "-%d ДОТ" % dm, Color("#ff4f8b"))
		return 0.25
	if ev_type == "regen":
		fx.pop_text(_event_rig(ev).global_position, "+%d" % int(ev["amount"]), Color("#7dffcf"))
		return 0.2
	if ev_type == "revive":
		return 0.3
	return 0.2


func _finish_battle(won: bool) -> void:
	if is_practice:
		last_result = {}
		if won:
			log_lbl.text = "ПОБЕДА в тест-бое! (без награды)"
			fx.burst(pl_rig.global_position, Color("#ffd23f"), 42, 320.0)
		else:
			log_lbl.text = "Поражение в тест-бое (без награды)."
		battle_finished.emit(won, 0)
		return
	var player_uids: Array = []
	for f_v in pl_team:
		var f: Dictionary = f_v
		var uid: int = int(f["p"].get("uid", 0))
		if uid > 0:
			player_uids.append(uid)
	var enemy_levels: Array = []
	for f_v in en_team:
		var f: Dictionary = f_v
		enemy_levels.append(int(f["p"].get("lvl", 1)))
	last_result = GameData.apply_battle_result(won, player_uids, enemy_levels, trial_index)
	var rw: int = int(last_result.get("custard", 0))
	var xp_g: int = int(last_result.get("xp", 0))
	var lvl_txt: String = ""
	if not last_result.get("level_ups", []).is_empty():
		lvl_txt = " Повышение уровня!"
	if won:
		if bool(last_result.get("first_clear", false)):
			log_lbl.text = "ПОБЕДА В ИСПЫТАНИИ! +%d пузи-крема · +%d опыта!%s" % [rw, xp_g, lvl_txt]
		else:
			log_lbl.text = "ПОБЕДА! +%d пузи-крема · +%d опыта!%s" % [rw, xp_g, lvl_txt]
		fx.burst(pl_rig.global_position, Color("#ffd23f"), 42, 320.0)
	else:
		log_lbl.text = "Поражение… +%d пузи-крема · +%d опыта.%s" % [rw, xp_g, lvl_txt]
	battle_finished.emit(won, rw)
