class_name FXManager
extends Control

# Native Godot 4 VFX: CPUParticles2D bursts, floating damage numbers,
# screen shake, and Mega-Passive cut-in banners!

func burst(pos: Vector2, col: Color, amount: int = 26, spread_speed: float = 240.0) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = amount
	p.lifetime = 0.75
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = spread_speed * 0.45
	p.initial_velocity_max = spread_speed
	p.gravity = Vector2(0, 260)
	p.scale_amount_min = 4.0
	p.scale_amount_max = 10.0
	p.color = col
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.1).timeout.connect(p.queue_free)

func pop_text(pos: Vector2, txt: String, col: Color = Color.WHITE, big: bool = false) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 36 if big else 26)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color("#1b0c2b"))
	lbl.add_theme_constant_override("outline_size", 6)
	add_child(lbl)
	lbl.reset_size()
	lbl.position = pos - lbl.size * 0.5
	lbl.pivot_offset = lbl.size * 0.5
	var tw := lbl.create_tween().set_parallel(true)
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
	var orig := target.position
	var tw := target.create_tween()
	for i in range(6):
		var off := Vector2(randf_range(-strength, strength), randf_range(-strength, strength))
		tw.tween_property(target, "position", orig + off, 0.04)
	tw.tween_property(target, "position", orig, 0.04)

func show_mega_seal(title: String, col: Color = Color("#f59e0b")) -> void:
	var ov := ColorRect.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.color = Color(col.r, col.g, col.b, 0.28)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ov)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1e0e36")
	sb.border_color = col
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(28)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	ov.add_child(panel)

	var lbl := Label.new()
	lbl.text = "👑 " + title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.add_theme_color_override("font_color", Color("#ffd23f"))
	panel.add_child(lbl)

	ov.modulate.a = 0.0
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
	var tw := ov.create_tween()
	tw.tween_property(
		panel, "scale", Vector2(1.06, 1.06), 0.22
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "scale", Vector2(1.0, 1.0), 0.12)
	tw.tween_interval(0.75)
	tw.tween_property(ov, "modulate:a", 0.0, 0.28)
	tw.tween_callback(ov.queue_free)
