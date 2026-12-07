class_name PostcardRender
extends Node
## One export job. Three completed draws let the nested model viewport reach the printed card.

var viewport: SubViewport
var render_count: int = 0
var _generation: int = 0


func render(p: Dictionary, show_art: bool = false) -> Image:
	if viewport != null or p.is_empty():
		return null
	render_count += 1
	_generation += 1
	var job: int = _generation
	viewport = SubViewport.new()
	viewport.size = CardExport.SIZE
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var card := PostcardCard.new()
	viewport.add_child(card)
	card.bind(p, show_art)
	for frame in 3:
		await get_tree().process_frame
		if job != _generation:
			return null
		if Portraits.is_supported():
			await RenderingServer.frame_post_draw
			if job != _generation:
				return null
	var image: Image = capture_image()
	cancel()
	return image


func capture_image() -> Image:
	# The headless renderer has no pixels. Report failure instead of saving an empty postcard.
	if not Portraits.is_supported() or viewport == null:
		return null
	return viewport.get_texture().get_image()


func cancel() -> void:
	_generation += 1
	if is_instance_valid(viewport):
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		viewport.queue_free()
	viewport = null
