class_name IntroFlow
extends Node
## Observes existing game events without changing screens or battle rules.

var _shell: Control
var _splash_layer: CanvasLayer
var _coach_layer: CanvasLayer
var _enabled: bool = false
var _bred: int = 0
var _team: Array = []
var _clock: float = 0.0


func attach(shell: Control) -> void:
	_shell = shell
	GameData.tutorial_changed.connect(_tutorial_changed)
	GameData.team_changed.connect(_team_changed, CONNECT_DEFERRED)
	GameData.roster_changed.connect(_roster_changed, CONNECT_DEFERRED)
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
	if GameData.team_changed.is_connected(_team_changed):
		GameData.team_changed.disconnect(_team_changed)
	if GameData.roster_changed.is_connected(_roster_changed):
		GameData.roster_changed.disconnect(_roster_changed)


func _tutorial_changed() -> void:
	_bred = GameData.bred
	_team = GameData.team.duplicate()
	if is_instance_valid(_shell.coach):
		_shell.coach.set_step(GameData.tutorial_step)
	set_process(_enabled and GameData.tutorial_active())


func _team_changed() -> void:
	if _enabled and GameData.tutorial_step == 0 and GameData.life_state.last_seen > 0 \
		and GameData.team != _team and is_instance_valid(_shell.coach):
		GameData.set_tutorial_step(1)
	_team = GameData.team.duplicate()


func _roster_changed() -> void:
	if _enabled and GameData.tutorial_step == 2 and GameData.bred > _bred:
		GameData.set_tutorial_step(3)
	_bred = GameData.bred


func _process(delta: float) -> void:
	_clock += delta
	if _clock < 0.15 or _shell._app_paused:
		return
	_clock = 0.0
	if GameData.tutorial_step == 1:
		var battle: BattleArena = _shell.arena
		if is_instance_valid(battle) and battle.is_active() and not battle.is_practice:
			GameData.set_tutorial_step(2)
	elif GameData.tutorial_step == 3:
		var legends: ScreenBase = _shell.get_screen("supremes")
		if legends.is_detail_open():
			GameData.set_tutorial_step(TutorialSteps.DONE)
