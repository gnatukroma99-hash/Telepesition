extends "res://tests/test_case.gd"

const HOME: PackedScene = preload("res://screens/home.tscn")


func test_placement_and_capacity() -> void:
	var home: ScreenBase = HOME.instantiate() as ScreenBase
	var yard: YardCard = home.get_node("Content/YardCard") as YardCard
	var team: Node = home.get_node("Content/TeamCard")
	var roster: Node = home.get_node("Content/RosterSection")
	eq(yard.get_index(), team.get_index() + 1, "yard immediately after team")
	eq(yard.get_index() + 1, roster.get_index(), "yard immediately before collection")
	eq(YardCard.actor_limit(850, false), 3, "narrow")
	eq(YardCard.actor_limit(1000, false), 5, "wide")
	eq(YardCard.actor_limit(1200, true), 3, "compact")
	home.free()


func test_life_cycle_and_sleep_weights() -> void:
	var actor := YardActor.new(17)
	var rng: RandomNumberGenerator = make_rng(123)
	actor.set_lane(0.1, 0.4)
	actor.x = 0.2
	actor.enter(YardActor.State.IDLE, 0.01)
	actor.advance(0.02, 1.0, "day", rng)
	eq(actor.state, YardActor.State.WALK, "idle starts a walk")
	actor.advance(2.0, 1.0, "day", rng)
	eq(actor.state, YardActor.State.SIT, "arriving starts sitting")
	ok(actor.x >= actor.left and actor.x <= actor.right, "walk stays in lane")
	var totals: Array[int] = []
	for phase in HomeLife.PHASES:
		rng.seed = 123
		var slept: int = 0
		for _i in 500:
			actor.enter(YardActor.State.SIT, 0.0)
			actor.advance(0.1, 1.0, phase, rng)
			if actor.state == YardActor.State.SLEEP:
				slept += 1
		totals.append(slept)
	ok(totals[0] < totals[1] and totals[1] < totals[2], "sleep increases by phase")
	actor.enter(YardActor.State.SLEEP, 0.01)
	actor.advance(0.02, 1.0, "night", rng)
	eq(actor.state, YardActor.State.IDLE, "sleep ends by waking")


func test_pointer_tracks_motion_and_cancel() -> void:
	var gesture := YardGesture.new()
	ok(gesture.begin(3, Vector2.ZERO), "first finger begins gesture")
	ok(not gesture.begin(7, Vector2.ZERO), "second finger cannot steal capture")
	gesture.track(3, Vector2(0, 45))
	ok(not gesture.end(3, Vector2.ZERO), "returning to start after drag isn't a tap")
	gesture.begin(3, Vector2.ZERO)
	ok(not gesture.end(3, Vector2.ONE, true), "canceled touch cannot pet")
	gesture.begin(YardGesture.MOUSE, Vector2.ZERO)
	ok(gesture.end(YardGesture.MOUSE, Vector2.ONE), "small movement is a click")


func test_meet_pet_and_pause() -> void:
	var was_3d: bool = Settings.graphics_3d
	Settings.set_graphics_3d(false)
	var rng: RandomNumberGenerator = make_rng(77)
	while GameData.roster.size() < 5:
		GameData.roster.append(GameData.make_summoned(2, rng))
	var yard: YardCard = load("res://ui/home/yard_card.tscn").instantiate() as YardCard
	add_child(yard)
	yard.size.x = 1120.0
	yard.set_home_active(true)
	await get_tree().process_frame
	var actors: Array[YardActor] = yard.get("_actors")
	eq(actors.size(), 5, "wide yard fills five slots")
	var first: YardActor = actors[0]
	var second: YardActor = actors[1]
	first.enter(YardActor.State.IDLE, 10.0)
	second.enter(YardActor.State.IDLE, 10.0)
	ok(yard._begin_meeting(first, second), "awake neighbors begin meeting")
	yard.step_life(4.0)
	eq(first.state, YardActor.State.WAVE, "first actor waves")
	eq(second.state, YardActor.State.WAVE, "second actor waves")
	eq(first.facing, 1.0, "first faces right")
	eq(second.facing, -1.0, "second faces left")
	ok(first.x < second.x, "meeting leaves a gap")
	var before_exp: int = GameData.currency("exp")
	first.enter(YardActor.State.SLEEP, 10.0)
	yard._apply_actor_state(first)
	yard.pet_actor(first.uid)
	eq(first.state, YardActor.State.PET, "petting wakes a sleeper")
	var gained: int = GameData.currency("exp") - before_exp
	ok(gained > 0, "first petting adds exp to wallet")
	eq(first.feedback.get("_message"), "+%d опыта" % gained, "exp caption")
	var exp_after: int = GameData.currency("exp")
	yard.pet_actor(first.uid)
	eq(GameData.currency("exp"), exp_after, "second tap doesn't give exp")
	eq(first.feedback.get("_message"), "", "hearts only after first tap")
	yard.set_home_active(false)
	var timer: float = first.remaining
	await get_tree().process_frame
	ok(not yard.is_processing() and not first.model.can_process(), "hidden yard doesn't process")
	eq(first.remaining, timer, "hidden state doesn't advance")
	yard.free()
	Settings.set_graphics_3d(was_3d)
