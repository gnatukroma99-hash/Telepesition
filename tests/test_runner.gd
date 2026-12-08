extends Node
## Headless test runner. From the project folder:
##   Godot_v4.3-stable_win64_console.exe --headless --path . res://tests/test_runner.tscn
## Runs every func test_*() of every tests/test_*.gd (they extend tests/test_case.gd).
## Before each test: a fixed RNG seed, a month without a seasonal event and GameData.new_game()
## on a separate save file, so the player's save is never touched.
## Only some files: add `-- --only=test_afk,test_save` (file names containing any of the parts).

const TEST_SAVE: String = "user://tests_tmp_save.json"
const SKIP: Array[String] = ["test_case.gd", "test_runner.gd"]


func _ready() -> void:
	await get_tree().process_frame
	GameData.save_path = TEST_SAVE
	var total: int = 0
	var failed: int = 0
	var only: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",", false)
	var files: PackedStringArray = DirAccess.get_files_at("res://tests")
	files.sort()
	for file in files:
		if not file.begins_with("test_") or not file.ends_with(".gd") or file in SKIP:
			continue
		if not _wanted(file, only):
			continue
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			total += 1
			failed += 1
			print("TEST FAIL: %s does not compile" % file)
			continue
		var case = script.new()
		add_child(case)
		for m in case.get_method_list():
			var test_name: String = m["name"]
			if not test_name.begins_with("test_"):
				continue
			total += 1
			seed(hash(file + test_name))
			Season.month_override = Season.NEUTRAL_MONTH
			GameData.new_game()
			case.fails.clear()
			await case.call(test_name)
			if case.fails.is_empty():
				print("TEST pass: %s :: %s" % [file, test_name])
			else:
				failed += 1
				for msg in case.fails:
					print("TEST FAIL: %s :: %s :: %s" % [file, test_name, msg])
		case.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	var verdict: String = "OK" if failed == 0 else "FAILED"
	print("TESTS %s: %d passed, %d failed" % [verdict, total - failed, failed])
	get_tree().quit(0 if failed == 0 else 1)


static func _wanted(file: String, only: PackedStringArray) -> bool:
	if only.is_empty():
		return true
	for part in only:
		if part in file:
			return true
	return false
