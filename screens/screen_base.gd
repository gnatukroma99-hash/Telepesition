class_name ScreenBase
extends Control
## Base class for persistent tab screens hosted by the Main shell.

signal navigate_requested(tab: String)

var screen_id: String = ""
var fx: FXManager
var holo_mat: ShaderMaterial

var _dirty: bool = true
var _refresh_queued: bool = false
var _is_shown: bool = false
var _compact: bool = false


func setup_shell(fx_mgr: FXManager, holo: ShaderMaterial) -> void:
	fx = fx_mgr
	holo_mat = holo


func on_show() -> void:
	_is_shown = true
	if _dirty:
		_dirty = false
		_refresh_queued = false
		refresh()


func on_hide() -> void:
	_is_shown = false


func refresh() -> void:
	pass


func handle_back() -> bool:
	return false


func can_leave(_next_tab: String) -> bool:
	return true


## The app went to the background (phone): freeze running animations and battles.
## The shell has already saved the game.
func on_app_paused() -> void:
	pass


## The app is back in front: continue what on_app_paused froze.
func on_app_resumed() -> void:
	pass


func uses_viewport_height() -> bool:
	return false


## A painted full-window picture for this screen (AFK-3): the shell puts it under the bars and the
## content once, at start (mouse ignored), and shows it while this screen is open. null = the sky.
func get_backdrop() -> Control:
	return null


func handle_browse(_dir: int) -> bool:
	return false


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	request_refresh()


func mark_dirty() -> void:
	_dirty = true


func request_refresh() -> void:
	_dirty = true
	if not _is_shown or not is_visible_in_tree():
		return
	if _refresh_queued:
		return
	_refresh_queued = true
	call_deferred("_flush_refresh")


func _flush_refresh() -> void:
	if not _refresh_queued:
		return
	_refresh_queued = false
	if not is_inside_tree():
		return
	if not _is_shown or not is_visible_in_tree():
		_dirty = true
		return
	_dirty = false
	refresh()
