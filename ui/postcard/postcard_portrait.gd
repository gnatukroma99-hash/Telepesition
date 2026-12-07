class_name PostcardPortrait
extends CreatureView
## The printed model is always 3D, without changing the player's graphics preference.
## Reuses CreatureView's stage, quality, framing and teardown.


func _apply_mode_and_creature() -> void:
	_using_3d = true
	_apply_quality()
	_sync_stage_visibility()
	if _data.is_empty():
		return
	if is_instance_valid(_creature):
		_creature.queue_free()
	var model: Tubby3D = Legend3D.spawn(_data)
	_mount_3d.add_child(model)
	_creature = model
	var legend: bool = model is Legend3D and Legend3D.model_path(_data) != ""
	model.setup(_data, LEGEND_SCALE if legend else 1.0, _facing)
	_update_platform_accent(_data)
	_frame_camera()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
