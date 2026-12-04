class_name YardRig2D
extends TubbyRig
## The small rigs redraw at 30 Hz, staggered across frames. Yard motion and input stay full rate.

const POSE_STEP: float = 1.0 / 30.0

var _phase: float = 0.0
var _elapsed: float = 0.0


func stagger(slot: int) -> void:
	_phase = float(slot % 2) * POSE_STEP * 0.5


func _process(delta: float) -> void:
	_phase += delta
	_elapsed += delta
	if _phase >= POSE_STEP:
		super._process(_elapsed)
		_phase = fmod(_phase, POSE_STEP)
		_elapsed = 0.0
