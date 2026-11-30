class_name Legend3D
extends Tubby3D
## Premium Supreme Legend: a bespoke skinned model with animation clips
## (assets/models/legends/<slug>.glb) on top of the Tubby3D API, so the stage, CreatureView and the
## arena treat legends and ordinary creatures alike. Ordinary creatures stay Tubby3D.

const MODEL_DIR: String = "res://assets/models/legends/"
const BASE_MODEL: String = "res://assets/models/legends/legend_base.glb"
const SLUGS: Dictionary = {
	"8_9_4": "astral_winky",
	"0_8_4": "inferno_po",
	"0_3_4": "solar_po",
	"2_6_4": "cave_dipsy",
	"4_7_4": "cryo_walten",
}
const CLIPS: Array[String] = [
	"idle", "intro", "attack", "cast", "hit", "ko", "victory", "ult_charge", "ult_release", "dash",
]
const CLIP_LENGTHS: Dictionary = {
	"idle": 2.4, "intro": 1.2, "attack": 0.9, "cast": 1.0, "hit": 0.45, "ko": 0.9,
	"victory": 1.6, "ult_charge": 1.6, "ult_release": 1.2, "dash": 0.3,
}
const TUBBY_SCENE: PackedScene = preload("res://scenes/tubby_3d.tscn")

var _eye_glow: float = 0.0
var _wind: Vector3 = Vector3.ZERO


## Model of a Supreme Legend: its own glb, or the shared base body until the bespoke one exists.
static func model_path(p: Dictionary) -> String:
	var slug: String = str(SLUGS.get(GameData.supreme_key(p), ""))
	if slug == "":
		return ""
	var own: String = MODEL_DIR + slug + ".glb"
	if ResourceLoader.exists(own):
		return own
	return BASE_MODEL if ResourceLoader.exists(BASE_MODEL) else ""


## Creates the right 3D creature for p (not yet in the tree, setup() not called).
static func spawn(_p: Dictionary) -> Tubby3D:
	return TUBBY_SCENE.instantiate() as Tubby3D


func is_premium() -> bool:
	return false


func clip_length(clip: String) -> float:
	return float(CLIP_LENGTHS.get(clip, 0.0))


func play_clip(clip: String, _blend: float = 0.12, clip_speed: float = 1.0) -> float:
	match clip:
		"attack", "dash":
			play_attack()
		"cast", "ult_charge", "ult_release":
			play_cast(0.3)
		"hit":
			play_hit()
		"ko":
			play_ko()
		"victory", "intro":
			play_happy()
	return clip_length(clip) / maxf(0.05, clip_speed)


func set_wind(strength: float, dir: Vector3 = Vector3.BACK) -> void:
	_wind = dir.normalized() * maxf(0.0, strength)


func set_eye_glow(amount: float) -> void:
	_eye_glow = clampf(amount, 0.0, 1.0)


func bone_position(bone: String) -> Vector3:
	if bone.begins_with("hand") or bone.begins_with("fx_hand") or bone == "screen":
		return anchor_position("body")
	if bone == "root" or bone.begins_with("foot"):
		return anchor_position("feet")
	return anchor_position("head")
