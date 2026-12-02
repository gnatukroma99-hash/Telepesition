class_name Platform
extends RefCounted
## Phone or computer. Phones are detected by the "mobile" feature (Android, iOS / Xogot).
## "--phone" in the user args (after "--") simulates a phone on a computer for checks and
## layout previews. Device APIs (vibration, window mode, the system safe area) still check
## OS.has_feature("mobile") directly: a simulated phone has no such hardware.

static var _forced: int = -1


static func is_phone() -> bool:
	if _forced >= 0:
		return _forced == 1
	return OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--phone")


## Tests only: pretend to be a phone (true) or a computer (false).
static func force_phone(on: bool) -> void:
	_forced = 1 if on else 0


## Tests only: back to the real detection.
static func clear_force() -> void:
	_forced = -1
