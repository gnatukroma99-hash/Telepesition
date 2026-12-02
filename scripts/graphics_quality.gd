class_name GraphicsQuality
extends RefCounted
## Presets of the 3D graphics modes (Settings.quality). The single source of truth: every 3D
## viewport, environment, light and effect reads its numbers here and follows
## Settings.changed("quality") live.
## Phones default to "medium", computers to "high"; "ultra" is for strong PCs.

const NAMES: Dictionary = {
	"low": "Низкая",
	"medium": "Средняя",
	"high": "Высокая",
	"ultra": "Ультра",
}
const RANK: Dictionary = {"low": 0, "medium": 1, "high": 2, "ultra": 3}


static func level() -> String:
	return Settings.quality


## 0 = low, 1 = medium, 2 = high, 3 = ultra.
static func rank() -> int:
	return int(RANK.get(Settings.quality, 2))


static func display_name(q: String = "") -> String:
	return str(NAMES.get(q if q != "" else Settings.quality, NAMES["high"]))


static func msaa() -> Viewport.MSAA:
	match rank():
		0:
			return Viewport.MSAA_DISABLED
		1:
			return Viewport.MSAA_2X
	return Viewport.MSAA_4X


## 3D render scale of a SubViewport (> 1 = supersampling on "ultra").
static func scale_3d() -> float:
	match rank():
		0:
			return 0.75
		3:
			return 1.5
	return 1.0


static func glow() -> bool:
	return rank() >= 2


## Glow strength multiplier: 0 (off), 1 (soft, "high"), 1.4 (rich, "ultra").
static func glow_strength() -> float:
	match rank():
		2:
			return 1.0
		3:
			return 1.4
	return 0.0


static func shadows() -> bool:
	return rank() >= 2


static func shadow_size() -> int:
	return 4096 if rank() >= 3 else 2048


## Multiplier for particle counts / effect layers.
static func vfx_density() -> float:
	match rank():
		0:
			return 0.5
		1:
			return 0.8
		3:
			return 1.35
	return 1.0


## Particle count multiplier: vfx_density(), halved on phones (spec: phones get half the
## particles of a computer at the same graphics mode).
static func particle_scale() -> float:
	return vfx_density() * (0.5 if Platform.is_phone() else 1.0)


## A particle count for this device and graphics mode, never below 1.
static func particle_count(base: int) -> int:
	return maxi(1, roundi(float(base) * particle_scale()))


## Cutscene post effects (radial blur, chromatic split, flashes): 0 off, 1 light, 2 full.
static func post_level() -> int:
	match rank():
		0:
			return 0
		1:
			return 1
	return 2


## Spring chains on legends: 0 = main chains at 30 Hz, 1 = all chains, 2 = all + extra detail.
static func spring_level() -> int:
	match rank():
		0:
			return 0
		3:
			return 2
	return 1


## Extra world detail (grass tufts, more flowers): 0 none, 1 grass, 2 dense grass + flowers.
static func world_detail() -> int:
	return maxi(0, rank() - 1)


## Applies MSAA and 3D scaling to a SubViewport that renders 3D.
static func apply_to_viewport(vp: SubViewport) -> void:
	if vp == null:
		return
	vp.msaa_3d = msaa()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = scale_3d()
