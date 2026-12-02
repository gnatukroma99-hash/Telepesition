class_name FXManager
extends Control
## Native Godot 4 VFX: CPUParticles2D bursts, floating damage numbers,
## screen shake (scaled by Settings.shake_scale), and Mega-Passive / Ult seal banners.


var _battle_paused: bool = false


func set_battle_paused(paused: bool) -> void:
	if _battle_paused == paused:
		return
	_battle_paused = paused
	process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT


func burst(pos: Vector2, col: Color, amount: int = 26, spread_speed: float = 240.0) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = GraphicsQuality.particle_count(amount)
	p.lifetime = 0.75
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = spread_speed * 0.45
	p.initial_velocity_max = spread_speed
	p.gravity = Vector2(0.0, 260.0)
	p.scale_amount_min = 4.0
	p.scale_amount_max = 10.0
	p.color = col
	add_child(p)
	p.emitting = true
	var tw: Tween = p.create_tween()
	tw.tween_interval(1.1)
	tw.tween_callback(p.queue_free)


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
	panel.theme_type_variation = &"CardPanelR5" if (col.r > 0.7 and col.b > 0.4) else &"CardPanelR4"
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
