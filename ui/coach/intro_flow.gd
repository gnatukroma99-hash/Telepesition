class_name IntroFlow
extends Node
## Observes existing game events without changing screens or battle rules.

var _shell: Control
var _splash_layer: CanvasLayer
var _coach_layer: CanvasLayer
var _enabled: bool = false
var _summons: int = 0
var _clock: float = 0.0


func attach(shell: Control) -> void:
	_shell = shell
	GameData.tutorial_changed.connect(_tutorial_changed)
	GameData.chest_changed.connect(_chest_changed, CONNECT_DEFERRED)
	GameData.roster_changed.connect(_roster_changed, CONNECT_DEFERRED)
	GameData.creature_leveled_up.connect(_leveled_up, CONNECT_DEFERRED)
	var auto: bool = shell.intro_autostart == 1 or (shell.intro_autostart == -1 \
		and get_tree().current_scene == shell)
	if auto:
		show_splash()
	set_process(false)


func show_splash() -> void:
	if is_instance_valid(_shell.splash):
		return
	_enabled = true
	_splash_layer = CanvasLayer.new()
	_splash_layer.name = "SplashLayer"
	_splash_layer.layer = 50
	_shell.add_child(_splash_layer)
	_shell.splash = SplashScreen.new()
	_splash_layer.add_child(_shell.splash)
	_shell.splash.dismissed.connect(_splash_done)
	_shell.achievement_toast.set_paused(true)
	if is_instance_valid(_shell.coach):
		_shell.coach.refresh()


func start_coach() -> void:
	_enabled = true
	if not is_instance_valid(_shell.coach):
		_coach_layer = CanvasLayer.new()
		_coach_layer.name = "CoachLayer"
		_coach_layer.layer = 25
		_shell.add_child(_coach_layer)
		_shell.coach = CoachOverlay.new()
		_coach_layer.add_child(_shell.coach)
		_shell.coach.attach(_shell)
	_tutorial_changed()


func on_progress_reset() -> void:
	if _enabled:
		start_coach()


func _splash_done() -> void:
	_shell.splash = null
	if is_instance_valid(_splash_layer):
		_splash_layer.queue_free()
	_splash_layer = null
	_shell.achievement_toast.set_paused(_shell._app_paused)
	_shell._show_offline_reward()
	if _enabled and GameData.tutorial_active():
		start_coach()


func _exit_tree() -> void:
	if GameData.tutorial_changed.is_connected(_tutorial_changed):
		GameData.tutorial_changed.disconnect(_tutorial_changed)
	if GameData.chest_changed.is_connected(_chest_changed):
		GameData.chest_changed.disconnect(_chest_changed)
	if GameData.roster_changed.is_connected(_roster_changed):
		GameData.roster_changed.disconnect(_roster_changed)
	if GameData.creature_leveled_up.is_connected(_leveled_up):
		GameData.creature_leveled_up.disconnect(_leveled_up)


func _tutorial_changed() -> void:
	_summons = GameData.afk.summons
	if is_instance_valid(_shell.coach):
		_shell.coach.set_step(GameData.tutorial_step)
	set_process(_enabled and GameData.tutorial_active())


## Step ids by index (TutorialSteps.STEPS): battle, chest, summon, level, goal.
func _at(step_id: String) -> bool:
	return _enabled and str(TutorialSteps.step(GameData.tutorial_step).get("id", "")) == step_id


func _advance() -> void:
	GameData.set_tutorial_step(GameData.tutorial_step + 1)


func _chest_changed() -> void:
	if _at("chest"):
		_advance()


func _roster_changed() -> void:
	if _at("summon") and GameData.afk.summons > _summons:
		_advance()
	_summons = GameData.afk.summons


func _leveled_up(_uid: int, _lvl: int) -> void:
	if _at("level"):
		_advance()


func _process(delta: float) -> void:
	_clock += delta
	if _clock < 0.15 or _shell._app_paused:
		return
	_clock = 0.0
	if _at("battle"):
		var battle: BattleArena = _shell.arena
		if is_instance_valid(battle) and battle.is_active() and not battle.is_practice:
			_advance()
	elif _at("goal"):
		var legends: ScreenBase = _shell.get_screen("supremes")
		if legends.is_detail_open():
			GameData.set_tutorial_step(TutorialSteps.DONE)
