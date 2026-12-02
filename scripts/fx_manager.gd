class_name FXManager
extends Control
## Native Godot 4 VFX overlay:
## - Pooled 2D element particle bursts (ParticlePresets) & soft plain bursts
## - Camera-anchored pooled floating numbers with guaranteed non-overlapping stacking
## - Trauma-based screen shake (trauma^2 * noise(t) * Settings.shake_scale())
## - Queued, awaitable Mega-Passive cut-in banner (MegaCutin)
## - Legacy burst / pop_text / shake / show_mega_seal preserved for compatibility

const TRAUMA_DECAY: float = 1.5
const SHAKE_MAX_OFFSET: Vector2 = Vector2(22.0, 16.0)
const SHAKE_NOISE_FREQ: float = 28.0
const NUMBER_JITTER_X: float = 16.0
const NUMBER_STACK_PAD: float = 4.0
const MAX_PARTICLE_POOL: int = 24
const MAX_NUMBER_POOL: int = 28

var _battle_paused: bool = false

# Trauma screen shake
var _noise: FastNoiseLite = null
var _trauma: float = 0.0
var _shake_t: float = 0.0
var _shake_target: Control = null
var _shake_base_pos: Vector2 = Vector2.ZERO
var _shake_last_offset: Vector2 = Vector2.ZERO

# Pooled CPUParticles2D (kept as direct children; latest burst moved to last child)
var _particle_pool: Array[Dictionary] = []

# Pooled FloatingNumber controls
var _number_pool: Array[FloatingNumber] = []

# Queued MegaCutin
var _mega_cutin: MegaCutin = null
var _cutin_queue: Array[Dictionary] = []
var _cutin_running: bool = false


class _CutinTicket:
	extends RefCounted
	signal done
	var finished: bool = false

	func complete() -> void:
		if finished:
			return
		finished = true
		done.emit()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_noise = FastNoiseLite.new()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 1.0
	_noise.seed = 4242


func _exit_tree() -> void:
	_restore_shake_target()
	_trauma = 0.0
	_shake_last_offset = Vector2.ZERO
	_flush_cutin_queue_on_exit()


func _process(delta: float) -> void:
	_step_shake(delta)
	_step_numbers(delta)
	_step_particles(delta)


func set_battle_paused(paused: bool) -> void:
	if _battle_paused == paused:
		return
	_battle_paused = paused
	process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT


## Contract 2.2: Floating battle number tracking a live screen anchor Callable every frame.
func pop_number(anchor: Callable, text: String, kind: String, big: bool = false) -> void:
	var num: FloatingNumber = _acquire_number()
	var jitter: float = randf_range(-NUMBER_JITTER_X, NUMBER_JITTER_X)
	num.activate(anchor, text, kind, big, jitter, 0.0)
	_resolve_number_overlap(num)
	move_child(num, -1)


## Contract 2.2: Add trauma in 0..1; decays at ~1.5/s; offset = max * trauma^2 * noise(t).
func add_trauma(amount: float) -> void:
	if amount <= 0.0:
		return
	if _trauma <= 0.0 and _is_valid_shake_target():
		_shake_base_pos = _shake_target.position
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


## Contract 2.2: Set the plain non-container wrapper Control to receive trauma shake.
func set_shake_target(wrapper: Control) -> void:
	_restore_shake_target()
	_shake_target = wrapper
	_shake_last_offset = Vector2.ZERO
	if _is_valid_shake_target():
		_shake_base_pos = _shake_target.position


## Contract 2.2: Queued, awaitable Mega-Passive cut-in banner (no overlap).
func play_mega_cutin(from_side: String, p: Dictionary, title: String, col: Color) -> void:
	if not is_inside_tree():
		return
	var ticket := _CutinTicket.new()
	_cutin_queue.append({
		"ticket": ticket,
		"side": from_side,
		"p": p,
		"title": title,
		"col": col,
	})
	if not _cutin_running:
		_drain_cutin_queue()
	if not ticket.finished:
		await ticket.done


## Contract 2.2: Pooled soft-textured 2D burst using one of the 10 element presets (0..9).
func burst_element(pos: Vector2, element_id: int, amount: int = -1) -> void:
	var entry: Dictionary = _acquire_particle_entry()
	var p: CPUParticles2D = entry["node"] as CPUParticles2D
	ParticlePresets.apply_preset(p, element_id, amount)
	p.position = pos
	move_child(p, -1)
	p.restart()
	p.emitting = true
	entry["busy"] = true
	entry["rem"] = p.lifetime + 0.16


## Plain soft burst using the shared pool and soft circle texture (backwards-compatible).
func burst(pos: Vector2, col: Color, amount: int = 26, spread_speed: float = 240.0) -> void:
	var entry: Dictionary = _acquire_particle_entry()
	var p: CPUParticles2D = entry["node"] as CPUParticles2D
	ParticlePresets.apply_plain(p, col, amount, spread_speed)
	p.position = pos
	move_child(p, -1)
	p.restart()
	p.emitting = true
	entry["busy"] = true
	entry["rem"] = p.lifetime + 0.16


func pop_text(pos: Vector2, txt: String, col: Color = Color.WHITE, big: bool = false) -> void:
	var lbl := Label.new()
	lbl.theme_type_variation = &"OutlinedLabel"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = txt
	if col != Color.WHITE:
		lbl.add_theme_color_override("font_color", col)
	add_child(lbl)
	lbl.reset_size()
	lbl.position = pos - lbl.size * 0.5
	lbl.pivot_offset = lbl.size * 0.5
	if big:
		lbl.scale = Vector2(1.45, 1.45)
	var tw: Tween = lbl.create_tween().set_parallel(true)
	tw.tween_property(
		lbl, "position:y", lbl.position.y - 75.0, 0.95
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.95).set_delay(0.25)
	tw.chain().tween_callback(lbl.queue_free)


func shake(target: Control, strength: float = 12.0) -> void:
	if (
		not is_instance_valid(target)
		or target.is_queued_for_deletion()
		or not target.is_inside_tree()
	):
		return
	var scaled: float = strength * Settings.shake_scale()
	if scaled <= 0.05:
		return
	var orig: Vector2 = target.position
	var tw: Tween = target.create_tween()
	for i in range(6):
		var off := Vector2(randf_range(-scaled, scaled), randf_range(-scaled, scaled))
		tw.tween_property(target, "position", orig + off, 0.04)
	tw.tween_property(target, "position", orig, 0.04)


func show_mega_seal(
	title: String, col: Color = Color("#f59e0b"), icon_id: String = "crown"
) -> void:
	var ov := ColorRect.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.color = Color(col.r, col.g, col.b, 0.24)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ov)

	var panel := PanelContainer.new()
	panel.theme_type_variation = (
		&"CardPanelR5" if (col.r > 0.7 and col.b > 0.4) else &"CardPanelR4"
	)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	ov.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", UiTokens.SP_1)
	panel.add_child(hbox)

	var icon_tex: Texture2D = UiIcons.get_icon(icon_id)
	if icon_tex != null:
		var tr := TextureRect.new()
		tr.texture = icon_tex
		tr.custom_minimum_size = Vector2(36.0, 36.0)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(tr)

	var lbl := Label.new()
	lbl.theme_type_variation = &"TitleLabel"
	lbl.text = title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(lbl)

	ov.modulate.a = 0.0
	await get_tree().process_frame
	while _battle_paused and is_inside_tree():
		await get_tree().process_frame
	if (
		not is_inside_tree()
		or not is_instance_valid(ov)
		or ov.is_queued_for_deletion()
		or not is_instance_valid(panel)
		or panel.is_queued_for_deletion()
	):
		return
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.5, 0.5)
	ov.modulate.a = 1.0
	var tw: Tween = ov.create_tween()
	tw.tween_property(
		panel, "scale", Vector2(1.06, 1.06), 0.22
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "scale", Vector2(1.0, 1.0), 0.12)
	tw.tween_interval(0.75)
	tw.tween_property(ov, "modulate:a", 0.0, 0.28)
	tw.tween_callback(ov.queue_free)


func get_trauma() -> float:
	return _trauma


func get_shake_offset() -> Vector2:
	return _shake_last_offset


func get_active_numbers() -> Array[FloatingNumber]:
	var out: Array[FloatingNumber] = []
	for n: FloatingNumber in _number_pool:
		if is_instance_valid(n) and n.active:
			out.append(n)
	return out


func get_particle_pool_size() -> int:
	_prune_particle_pool()
	return _particle_pool.size()


func get_active_particle_count() -> int:
	_prune_particle_pool()
	var cnt: int = 0
	for e: Dictionary in _particle_pool:
		if bool(e["busy"]):
			cnt += 1
	return cnt


func get_mega_cutin() -> MegaCutin:
	return _mega_cutin


func clear_cutins() -> void:
	_flush_cutin_queue_on_exit()


func clear_particles() -> void:
	_prune_particle_pool()
	for e: Dictionary in _particle_pool:
		var p: CPUParticles2D = e["node"] as CPUParticles2D
		if is_instance_valid(p):
			p.emitting = false
			p.restart()
			p.emitting = false
		e["busy"] = false
		e["rem"] = 0.0


func _step_shake(delta: float) -> void:
	if _trauma <= 0.0:
		return
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_shake_t += delta
	var sc: float = Settings.shake_scale()
	var sq: float = _trauma * _trauma
	var nx: float = _noise.get_noise_2d(17.3, _shake_t * SHAKE_NOISE_FREQ)
	var ny: float = _noise.get_noise_2d(91.7, _shake_t * SHAKE_NOISE_FREQ)
	_shake_last_offset = Vector2(
		SHAKE_MAX_OFFSET.x * sq * nx * sc,
		SHAKE_MAX_OFFSET.y * sq * ny * sc
	)
	if _is_valid_shake_target():
		_shake_target.position = _shake_base_pos + _shake_last_offset
	_trauma = maxf(0.0, _trauma - TRAUMA_DECAY * delta)
	if _trauma <= 0.0:
		_shake_last_offset = Vector2.ZERO
		_restore_shake_target()


func _is_valid_shake_target() -> bool:
	return (
		is_instance_valid(_shake_target)
		and not _shake_target.is_queued_for_deletion()
		and _shake_target.is_inside_tree()
	)


func _restore_shake_target() -> void:
	if _is_valid_shake_target():
		_shake_target.position = _shake_base_pos


func _step_numbers(delta: float) -> void:
	for n: FloatingNumber in _number_pool:
		if is_instance_valid(n) and n.active:
			n.step(delta)


func _acquire_number() -> FloatingNumber:
	var oldest: FloatingNumber = null
	var oldest_t: float = -1.0
	for n: FloatingNumber in _number_pool:
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		if not n.active:
			return n
		if n.elapsed > oldest_t:
			oldest_t = n.elapsed
			oldest = n
	if _number_pool.size() < MAX_NUMBER_POOL:
		var fresh := FloatingNumber.new()
		fresh.name = "FloatingNumber_%d" % _number_pool.size()
		add_child(fresh)
		_number_pool.append(fresh)
		return fresh
	return oldest


func _resolve_number_overlap(candidate: FloatingNumber) -> void:
	var pad_vec := Vector2(NUMBER_STACK_PAD, NUMBER_STACK_PAD)
	for _iter in range(20):
		var c_rect: Rect2 = candidate.get_visual_rect().grow_individual(
			pad_vec.x * 0.5, pad_vec.y * 0.5, pad_vec.x * 0.5, pad_vec.y * 0.5
		)
		var collided: bool = false
		var min_other_top: float = c_rect.position.y
		for other: FloatingNumber in _number_pool:
			if other == candidate or not is_instance_valid(other) or not other.active:
				continue
			var o_rect: Rect2 = other.get_visual_rect()
			if c_rect.intersects(o_rect):
				collided = true
				min_other_top = minf(min_other_top, o_rect.position.y)
		if not collided:
			return
		var cur_rect: Rect2 = candidate.get_visual_rect()
		var shift_y: float = (min_other_top - NUMBER_STACK_PAD) - cur_rect.end.y
		if shift_y >= -1.0:
			shift_y = -(cur_rect.size.y + NUMBER_STACK_PAD)
		candidate.set_stack_offset_y(candidate.stack_offset_y + shift_y)


func _step_particles(delta: float) -> void:
	var has_dead: bool = false
	for e: Dictionary in _particle_pool:
		var p: CPUParticles2D = e["node"] as CPUParticles2D
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			has_dead = true
			continue
		if not bool(e["busy"]):
			continue
		var rem: float = float(e["rem"]) - delta
		e["rem"] = rem
		if rem <= 0.0:
			p.emitting = false
			e["busy"] = false
	if has_dead:
		_prune_particle_pool()


func _prune_particle_pool() -> void:
	var kept: Array[Dictionary] = []
	for e: Dictionary in _particle_pool:
		var p: CPUParticles2D = e["node"] as CPUParticles2D
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			kept.append(e)
	_particle_pool = kept


func _acquire_particle_entry() -> Dictionary:
	_prune_particle_pool()
	var soonest: Dictionary = {}
	var min_rem: float = INF
	for e: Dictionary in _particle_pool:
		if not bool(e["busy"]):
			return e
		var r: float = float(e["rem"])
		if r < min_rem:
			min_rem = r
			soonest = e
	if _particle_pool.size() < MAX_PARTICLE_POOL:
		var p := CPUParticles2D.new()
		p.name = "FxBurst_%d" % _particle_pool.size()
		p.one_shot = true
		p.emitting = false
		add_child(p)
		var entry: Dictionary = {"node": p, "busy": false, "rem": 0.0}
		_particle_pool.append(entry)
		return entry
	var reused_p: CPUParticles2D = soonest["node"] as CPUParticles2D
	reused_p.emitting = false
	soonest["busy"] = false
	soonest["rem"] = 0.0
	return soonest


func _ensure_mega_cutin() -> MegaCutin:
	if not is_instance_valid(_mega_cutin):
		_mega_cutin = MegaCutin.new()
		_mega_cutin.name = "MegaCutinOverlay"
		add_child(_mega_cutin)
	return _mega_cutin


func _drain_cutin_queue() -> void:
	_cutin_running = true
	while not _cutin_queue.is_empty():
		var req: Dictionary = _cutin_queue.pop_front()
		var ticket: _CutinTicket = req["ticket"] as _CutinTicket
		if not is_inside_tree():
			ticket.complete()
			continue
		var cutin: MegaCutin = _ensure_mega_cutin()
		move_child(cutin, -1)
		cutin.play(
			str(req["side"]),
			req["p"] as Dictionary,
			str(req["title"]),
			req["col"] as Color
		)
		await cutin.finished
		ticket.complete()
	_cutin_running = false


func _flush_cutin_queue_on_exit() -> void:
	var pending: Array[Dictionary] = _cutin_queue.duplicate()
	_cutin_queue.clear()
	for req: Dictionary in pending:
		var ticket: _CutinTicket = req["ticket"] as _CutinTicket
		if ticket != null:
			ticket.complete()
	if is_instance_valid(_mega_cutin) and _mega_cutin.is_active():
		_mega_cutin.stop()
		_mega_cutin.finished.emit()
	_cutin_running = false
