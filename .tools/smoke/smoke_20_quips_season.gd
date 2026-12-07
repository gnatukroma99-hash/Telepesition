extends "res://__smoke/smoke_base.gd"
## Integration checks also drive real 2D / 3D autoplay battles and the seasonal Main shell.


func _ready() -> void:
	await frames(1)
	var suite: Node = load("res://tests/test_stage6g_battle_season.gd").new()
	add_child(suite)
	for method: Dictionary in suite.get_method_list():
		var id: String = str(method["name"])
		if not id.begins_with("test_"):
			continue
		Season.month_override = Season.NEUTRAL_MONTH
		GameData.new_game()
		suite.fails.clear()
		await suite.call(id)
		check(suite.fails.is_empty(), id + ": " + "; ".join(suite.fails))
	suite.queue_free()
	await frames(3)
	Season.month_override = Season.NEUTRAL_MONTH
	finish()
