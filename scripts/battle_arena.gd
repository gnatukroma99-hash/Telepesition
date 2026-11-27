class_name BattleArena
extends VBoxContainer

signal battle_finished(won: bool, reward: int)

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

func init_arena(p_fx: FXManager) -> void:
	fx = p_fx
	add_theme_constant_override("separation", 12)
	_build_ui()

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

	# Enemy & Player HUD boxes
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

func start_battle(
	player_units: Array, enemy_units: Array, practice: bool = false, p_trial_index: int = -1
) -> void:
	trial_index = p_trial_index
	last_result = {}
	pl_team.clear()
	en_team.clear()
	for u in player_units:
		pl_team.append(_mk_fighter(u))
	for u in enemy_units:
		en_team.append(_mk_fighter(u))
	pi = 0
	ei = 0
	busy = false
	over = false
	is_practice = practice
	if pl_team.is_empty() or en_team.is_empty():
		over = true
		return
	_refresh_stage()
	_apply_oath_locks()
	log_lbl.text = "Бой начался! Вперёд, %s!" % pl_team[pi]["p"]["name"]
	_refresh_moves()

func _mk_fighter(p: Dictionary) -> Dictionary:
	var st := GameData.calc_stats(p)
	var ps: Dictionary = p.get("pass", {})
	var u: Array = ps.get("u", [])
	var m: String = ps.get("m", "")
	return {
		"p": p, "st": st, "max": st[0], "hp": st[0], "status": "",
		"skills": GameData.get_skills_for(p), "locked": -1,
		"barrier": "u_barrier" in u, "first": "u_first" in u,
		"rev": m == "m_immortal", "time_loop": m == "m_time", "def_mod": 1.0
	}

func _has_p(f: Dictionary, id: String) -> bool:
	var ps: Dictionary = f["p"].get("pass", {})
	return ps.get("m", "") == id or (id in ps.get("u", [])) or (id in ps.get("st", []))

func _refresh_stage() -> void:
	if pl_team.is_empty() or en_team.is_empty():
		return
	var pl: Dictionary = pl_team[pi]
	var en: Dictionary = en_team[ei]
	pl_rig.setup(pl["p"], 1.05, 1.0)
	en_rig.setup(en["p"], 0.92, -1.0)
	var pl_st: String = GameData.STATUS_NAMES.get(pl["status"], pl["status"])
	var en_st: String = GameData.STATUS_NAMES.get(en["status"], en["status"])
	var pl_rar: String = GameData.RARITIES[int(pl["p"]["rar"])]["n"]
	var en_rar: String = GameData.RARITIES[int(en["p"]["rar"])]["n"]
	pl_hp_lbl.text = "%s (%s) · %d/%d HP%s" % [
		pl["p"]["name"], pl_rar, pl["hp"], pl["max"],
		(" · " + pl_st) if pl_st != "" else ""
	]
	en_hp_lbl.text = "%s (%s) · %d/%d HP%s" % [
		en["p"]["name"], en_rar, en["hp"], en["max"],
		(" · " + en_st) if en_st != "" else ""
	]
	pl_bar.max_value = pl["max"]
	pl_bar.value = pl["hp"]
	en_bar.max_value = en["max"]
	en_bar.value = en["hp"]

func _apply_oath_locks() -> void:
	var pl: Dictionary = pl_team[pi]
	var en: Dictionary = en_team[ei]
	pl["locked"] = -1
	en["locked"] = -1
	for pair: Array in [[pl, en], [en, pl]]:
		if _has_p(pair[0], "m_oath"):
			var bi := -1
			var bp := -1
			for i in range(pair[1]["skills"].size()):
				var pw: int = pair[1]["skills"][i]["pw"]
				if pw > bp:
					bp = pw; bi = i
			pair[1]["locked"] = bi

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
		var locked: bool = pl["locked"] == i
		btn.disabled = busy or locked
		var kind_txt: String = "леч." if sk["k"] == "s" else "сила %d" % sk["pw"]
		btn.text = ("🔒 " if locked else "") + "%s (%s)" % [sk["n"], kind_txt]
		btn.pressed.connect(_on_player_skill.bind(i))
		moves_box.add_child(btn)

func _wait(sec: float) -> bool:
	if not is_inside_tree() or is_queued_for_deletion():
		return false
	await get_tree().create_timer(sec).timeout
	return is_inside_tree() and not is_queued_for_deletion()

func _on_player_skill(idx: int) -> void:
	if busy or over:
		return
	busy = true
	_refresh_moves()
	var pl: Dictionary = pl_team[pi]
	var en: Dictionary = en_team[ei]
	var p_sk: Dictionary = pl["skills"][idx]
	var e_sk: Dictionary = en["skills"][randi() % en["skills"].size()]
	var pl_pri: int = int(p_sk.get("pri", 0)) + (1 if pl["first"] else 0)
	var en_pri: int = int(e_sk.get("pri", 0)) + (1 if en["first"] else 0)
	var pl_first: bool = pl_pri >= en_pri and pl["st"][4] >= en["st"][4]
	if pl_first:
		await _execute_skill(pl, en, p_sk, pl_rig, en_rig)
		if not is_inside_tree() or is_queued_for_deletion():
			return
		if en["hp"] > 0:
			await _execute_skill(en, pl, e_sk, en_rig, pl_rig)
			if not is_inside_tree() or is_queued_for_deletion():
				return
	else:
		await _execute_skill(en, pl, e_sk, en_rig, pl_rig)
		if not is_inside_tree() or is_queued_for_deletion():
			return
		if pl["hp"] > 0:
			await _execute_skill(pl, en, p_sk, pl_rig, en_rig)
			if not is_inside_tree() or is_queued_for_deletion():
				return
	await _end_turn_ticks()
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_check_faints()
	if over:
		_refresh_stage()
		_refresh_moves()
	else:
		_apply_oath_locks()
		busy = false
		_refresh_stage()
		_refresh_moves()

func _execute_skill(
	a: Dictionary, d: Dictionary, sk: Dictionary, a_rig: TubbyRig, d_rig: TubbyRig
) -> void:
	if a["hp"] <= 0 or d["hp"] <= 0:
		return
	if a["status"] == "freeze" and randf() < 0.55:
		log_lbl.text = "%s заморожен и пропускает ход!" % a["p"]["name"]
		await _wait(0.55)
		return
	if a["status"] == "stun" and randf() < 0.35:
		log_lbl.text = "%s оглушён!" % a["p"]["name"]
		await _wait(0.55)
		return
	a_rig.play_attack()
	if sk["k"] == "s":
		var h := int(round(a["max"] * sk.get("heal", 0.35)))
		a["hp"] = mini(a["max"], a["hp"] + h)
		fx.burst(a_rig.global_position, Color("#22c55e"), 18, 160.0)
		fx.pop_text(a_rig.global_position, "+%d" % h, Color("#7dffcf"))
		log_lbl.text = "%s использует «%s» (+%d HP)!" % [a["p"]["name"], sk["n"], h]
		if _has_p(d, "m_oath"):
			var pen := maxi(1, int(round(a["max"] * 0.1)))
			a["hp"] = maxi(0, a["hp"] - pen)
			fx.show_mega_seal("Клятвенная Печать карает!", Color("#f59e0b"))
			fx.pop_text(a_rig.global_position, "-%d" % pen, Color("#ff4f6d"), true)
		_refresh_stage()
		await _wait(0.65)
		return

	if _has_p(d, "u_dodge") and randf() < 0.16:
		log_lbl.text = "%s мерцает и уклоняется!" % d["p"]["name"]
		a["first"] = false
		await _wait(0.55)
		return

	var dels := [d["p"]["e1"], d["p"]["e2"]]
	var mult := GameData.eff_of(sk["e"], dels)
	if _has_p(d, "m_eclipse") and sk["e"] >= 0 and mult < 1.0:
		fx.show_mega_seal("Затмение Экрана поглощает удар!", Color("#7c3aed"))
		var eh := maxi(1, int(round(d["max"] * 0.18)))
		d["hp"] = mini(d["max"], d["hp"] + eh)
		fx.pop_text(d_rig.global_position, "+%d" % eh, Color("#7dffcf"))
		a["first"] = false
		_refresh_stage()
		await _wait(0.7)
		return

	if _has_p(a, "m_eclipse") and mult < 1.5:
		mult = 1.5
	if _has_p(d, "m_eclipse") and sk["e"] < 0:
		mult = 2.0 # Counterplay!
	var atk_v: float = a["st"][1] if sk["k"] == "p" else a["st"][3]
	var def_v: float = maxf(1.0, float(d["st"][2]) * d["def_mod"])
	var dmg: float = (
		(((2.0 * a["p"]["lvl"] / 5.0 + 2.0) * sk["pw"] * atk_v / def_v) / 48.0 + 3.0)
		* mult * randf_range(0.88, 1.12)
	)
	if _has_p(d, "s_res"):
		dmg *= 0.88
	if a["first"]:
		dmg *= 1.2
	if _has_p(a, "u_exec") and float(d["hp"]) / float(d["max"]) < 0.35:
		dmg *= 1.35
	if _has_p(a, "u_berserk"):
		dmg *= 1.0 + (1.0 - float(a["hp"]) / float(a["max"])) * 0.4
	if d["barrier"]:
		dmg *= 0.5
		d["barrier"] = false
	if _has_p(d, "m_immortal"):
		dmg *= 0.4
	if _has_p(d, "m_oath") and (sk["pw"] <= 55 or sk.get("pri", 0) > 0):
		dmg *= 1.7
	if _has_p(d, "m_summon") and d["status"] in ["stun", "freeze"]:
		dmg *= 1.3
	var idmg := maxi(1, int(round(dmg)))
	a["first"] = false

	var e_col: Color = Color("#ffd23f") if sk["e"] < 0 else Color(GameData.ELEMENTS[int(sk["e"])]["c"])
	fx.burst(d_rig.global_position, e_col, 24, 240.0)
	fx.shake(stage, 10.0)
	d_rig.play_hit()

	if d["hp"] - idmg <= 0 and d["rev"]:
		d["rev"] = false
		d["hp"] = 1
		fx.show_mega_seal("Бессмертный Кошмар: выжил с 1 HP!", Color("#9333ea"))
		log_lbl.text = "%s выжил с 1 HP! (Уязвим к Ожогу/Проклятию ×2.5)" % d["p"]["name"]
	else:
		d["hp"] = maxi(0, d["hp"] - idmg)
		fx.pop_text(
			d_rig.global_position, "-%d" % idmg,
			Color("#ffd23f") if mult > 1.2 else Color.WHITE, mult > 1.2
		)
		log_lbl.text = "%s бьёт «%s» на %d урона!" % [a["p"]["name"], sk["n"], idmg]

	# On-hit status & vamp & mirror
	if _has_p(a, "u_vamp") and a["hp"] > 0:
		var vh := maxi(1, int(round(idmg * 0.18)))
		a["hp"] = mini(a["max"], a["hp"] + vh)
	if d["hp"] > 0 and d["status"] == "":
		if sk.has("st") and randf() < sk.get("ch", 0.2):
			d["status"] = sk["st"]
		elif _has_p(a, "u_burn") and randf() < 0.3:
			d["status"] = "burn"
		elif _has_p(a, "u_curse") and randf() < 0.3:
			d["status"] = "curse"
		elif _has_p(a, "u_stun") and randf() < 0.25:
			d["status"] = "stun"
		elif _has_p(a, "u_freeze") and randf() < 0.22:
			d["status"] = "freeze"
	if d["hp"] > 0 and a["hp"] > 0 and _has_p(d, "m_mirror") and randf() < 0.4:
		var rf := maxi(1, int(round(idmg * 0.5)))
		a["hp"] = maxi(0, a["hp"] - rf)
		d["hp"] = maxi(1, d["hp"] - int(round(d["max"] * 0.08)))
		fx.show_mega_seal("Зеркальный Глитч отражает %d!" % rf, Color("#00e5ff"))
	if d["hp"] > 0 and d["time_loop"] and float(d["hp"]) / float(d["max"]) < 0.25:
		d["time_loop"] = false
		d["status"] = ""
		d["hp"] = mini(d["max"], d["hp"] + int(round(d["max"] * 0.55)))
		d["def_mod"] = 0.65
		fx.show_mega_seal("Хроно-Петля Супердома! +55% HP", Color("#22d3ee"))

	_refresh_stage()
	await _wait(0.7)

func _end_turn_ticks() -> void:
	var pl: Dictionary = pl_team[pi]
	var en: Dictionary = en_team[ei]
	for pair: Array in [[pl, en, pl_rig, en_rig], [en, pl, en_rig, pl_rig]]:
		var x: Dictionary = pair[0]
		var y: Dictionary = pair[1]
		if x["hp"] <= 0:
			continue
		if x["status"] in ["burn", "curse"]:
			var dm := maxi(1, int(round(x["max"] * 0.1)))
			if _has_p(x, "m_immortal"):
				dm = int(round(dm * 2.5))
			x["hp"] = maxi(0, x["hp"] - dm)
			fx.pop_text(pair[2].global_position, "-%d ДОТ" % dm, Color("#ff4f8b"))
		if x["hp"] > 0 and _has_p(x, "u_regen"):
			x["hp"] = mini(x["max"], x["hp"] + maxi(1, int(round(x["max"] * 0.08))))
		var can_summon: bool = (
			x["hp"] > 0 and y["hp"] > 0 and _has_p(x, "m_summon")
			and not (x["status"] in ["stun", "freeze"])
		)
		if can_summon:
			var md := maxi(1, int(round(y["max"] * 0.12)))
			y["hp"] = maxi(0, y["hp"] - md)
			fx.show_mega_seal("Приспешники Ну-Ну атакуют!", Color("#3b82f6"))
			fx.burst(pair[3].global_position, Color("#60a5fa"), 18, 190.0)
			fx.pop_text(pair[3].global_position, "-%d" % md, Color("#60a5fa"))
			_refresh_stage()
			if not await _wait(0.6):
				return

func _check_faints() -> void:
	if en_team[ei]["hp"] <= 0:
		if ei + 1 < en_team.size():
			ei += 1
			log_lbl.text = "Соперник выпускает %s!" % en_team[ei]["p"]["name"]
		else:
			over = true
			if is_practice:
				log_lbl.text = "ПОБЕДА в тест-бое! (без награды)"
				fx.burst(pl_rig.global_position, Color("#ffd23f"), 42, 320.0)
				battle_finished.emit(true, 0)
			else:
				var rw := 95
				GameData.custard += rw
				GameData.wins += 1
				GameData.save_game()
				log_lbl.text = "ПОБЕДА! +%d пузи-крема!" % rw
				fx.burst(pl_rig.global_position, Color("#ffd23f"), 42, 320.0)
				battle_finished.emit(true, rw)
	if not over and pl_team[pi]["hp"] <= 0:
		if pi + 1 < pl_team.size():
			pi += 1
			log_lbl.text = "Твой выход, %s!" % pl_team[pi]["p"]["name"]
		else:
			over = true
			if is_practice:
				log_lbl.text = "Поражение в тест-бое (без награды)."
				battle_finished.emit(false, 0)
			else:
				GameData.custard += 15
				GameData.save_game()
				log_lbl.text = "Поражение… +15 пузи-крема за участие."
				battle_finished.emit(false, 15)
