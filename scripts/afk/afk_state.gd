class_name AfkState
extends RefCounted
## The AFK version's save block (GameData key "afk"): the wallet (every currency but custard, which
## GameData keeps), the Поход progress (cleared stages), the idle chest, fast loot, summon pity and
## the auto-battle toggle. The chest fills by the device clock up to AfkRules.CHEST_CAP_MIN minutes;
## a clock moved back loses nothing and restarts the current segment, a jump forward hits the cap.

var read_unix: Callable = AfkState.device_unix
var read_day: Callable = HomeLife.today_key
var wallet: Dictionary = {}
var cleared: int = 0
## Unix seconds the current chest segment started (0 = not started yet).
var chest_since: int = 0
## Minutes and loot banked from earlier segments (the rate changes when a stage is cleared).
var chest_min: float = 0.0
var chest_bank: Dictionary = {}
var fast_day: String = ""
var fast_used: int = 0
var pity: Dictionary = {"normal": 0, "star": 0}
var summons: int = 0
var auto_battle: bool = true


func _init() -> void:
	reset_wallet({})
	_clear_bank()


static func device_unix() -> int:
	return int(Time.get_unix_time_from_system())


func reset_wallet(values: Dictionary) -> void:
	wallet.clear()
	for id in AfkRules.CURRENCIES:
		if id != "custard":
			wallet[id] = maxi(0, int(values.get(id, 0)))


## A new game: starting wallet (without custard), nothing cleared, START_CHEST_MIN in the chest.
func start_new() -> void:
	reset_wallet(AfkRules.START_WALLET)
	cleared = 0
	pity = {"normal": 0, "star": 0}
	summons = 0
	fast_day = ""
	fast_used = 0
	auto_battle = true
	_clear_bank()
	chest_since = _now()
	chest_min = float(AfkRules.START_CHEST_MIN)
	_add_to_bank(AfkRules.START_CHEST_MIN)


func currency(id: String) -> int:
	return int(wallet.get(id, 0))


func add(id: String, amount: int) -> void:
	if wallet.has(id):
		wallet[id] = maxi(0, int(wallet[id]) + amount)


## Minutes in the chest now (banked + the running segment, capped).
func chest_minutes() -> float:
	return minf(float(AfkRules.CHEST_CAP_MIN), chest_min + _segment_min())


## Whole loot waiting in the chest plus "minutes" and "full".
func chest_pending() -> Dictionary:
	var seg: float = _segment_take()
	var per_min: Dictionary = AfkRules.loot_per_min(cleared)
	var out: Dictionary = {}
	for id in chest_bank:
		out[id] = _whole(float(chest_bank[id]) + float(per_min[id]) * seg)
	out["minutes"] = chest_minutes()
	out["full"] = chest_minutes() >= float(AfkRules.CHEST_CAP_MIN)
	return out


## Moves the running segment into the bank at the current rates (call before `cleared` changes).
func bank_chest() -> void:
	var seg: float = _segment_take()
	_add_to_bank(seg)
	chest_min += seg
	chest_since = _now()


## Empties the chest: {"custard", "exp", "scroll", "crystal"} with the whole amounts (only > 0).
## Fractions stay in the bank for next time.
func claim_chest() -> Dictionary:
	bank_chest()
	var out: Dictionary = {}
	for id in chest_bank:
		var whole: int = _whole(float(chest_bank[id]))
		chest_bank[id] = maxf(0.0, float(chest_bank[id]) - float(whole))
		if whole > 0:
			out[id] = whole
	chest_min = 0.0
	chest_since = _now()
	return out


## {"free_left", "paid_left", "cost" (0 free, -1 none left), "loot": custard and exp it gives}.
func fast_info() -> Dictionary:
	var used: int = _fast_used_today()
	var free_left: int = maxi(0, AfkRules.FAST_FREE_PER_DAY - used)
	return {
		"free_left": free_left,
		"paid_left": maxi(0, AfkRules.fast_per_day() - used - free_left),
		"cost": AfkRules.fast_cost(used),
		"loot": AfkRules.loot(cleared, float(AfkRules.FAST_LOOT_MIN)),
	}


## Uses one fast loot (pays crystals when it is not free); returns the loot or {} if not possible.
func use_fast() -> Dictionary:
	var info: Dictionary = fast_info()
	var price: int = int(info["cost"])
	if price < 0 or currency("crystal") < price:
		return {}
	add("crystal", -price)
	fast_day = str(read_day.call())
	fast_used = _fast_used_today() + 1
	return info["loot"]


## A stage was cleared for the first time: bank the chest at the old rate, then advance.
func clear_stage() -> void:
	bank_chest()
	cleared = mini(CampaignRules.TOTAL, cleared + 1)


func to_dict() -> Dictionary:
	return {
		"wallet": wallet.duplicate(), "cleared": cleared, "chest_since": chest_since,
		"chest_min": chest_min, "chest_bank": chest_bank.duplicate(), "fast_day": fast_day,
		"fast_used": fast_used, "pity": pity.duplicate(), "summons": summons,
		"auto_battle": auto_battle,
	}


func from_dict(raw: Dictionary) -> void:
	reset_wallet(GoalsCodec.object(raw.get("wallet")))
	cleared = clampi(GoalsCodec.number(raw.get("cleared")), 0, CampaignRules.TOTAL)
	var now: int = _now()
	chest_since = GoalsCodec.number(raw.get("chest_since"))
	if chest_since <= 0 or chest_since > now:
		chest_since = now
	_clear_bank()
	chest_min = clampf(_float(raw.get("chest_min")), 0.0, float(AfkRules.CHEST_CAP_MIN))
	var bank: Dictionary = GoalsCodec.object(raw.get("chest_bank"))
	for id in chest_bank:
		chest_bank[id] = maxf(0.0, _float(bank.get(id)))
	fast_day = GoalsCodec.day(raw.get("fast_day"))
	fast_used = clampi(GoalsCodec.number(raw.get("fast_used")), 0, AfkRules.fast_per_day())
	var raw_pity: Dictionary = GoalsCodec.object(raw.get("pity"))
	for kind in SummonRules.KINDS:
		pity[kind] = mini(
			int(SummonRules.PITY[kind]) - 1, GoalsCodec.number(raw_pity.get(kind))
		)
	summons = GoalsCodec.number(raw.get("summons"))
	var raw_auto: Variant = raw.get("auto_battle", true)
	auto_battle = raw_auto if raw_auto is bool else true


func _now() -> int:
	return int(read_unix.call())


## Minutes of the running segment that still fit under the cap (a clock moved back counts 0).
func _segment_min() -> float:
	var sec: int = _now() - chest_since
	if sec <= 0:
		return 0.0
	return minf(float(sec) / 60.0, maxf(0.0, float(AfkRules.CHEST_CAP_MIN) - chest_min))


func _segment_take() -> float:
	if _now() < chest_since:
		chest_since = _now()
	return _segment_min()


func _add_to_bank(minutes: float) -> void:
	if minutes <= 0.0:
		return
	var per_min: Dictionary = AfkRules.loot_per_min(cleared)
	for id in chest_bank:
		chest_bank[id] = float(chest_bank[id]) + float(per_min[id]) * minutes


func _clear_bank() -> void:
	chest_bank = {"custard": 0.0, "exp": 0.0, "scroll": 0.0, "crystal": 0.0}
	chest_min = 0.0


func _fast_used_today() -> int:
	return fast_used if fast_day == str(read_day.call()) else 0


static func _float(v: Variant) -> float:
	if (v is float and is_finite(v)) or v is int:
		return float(v)
	return 0.0


## Whole units of a float amount (a hair of rounding error never loses a scroll).
static func _whole(v: float) -> int:
	return floori(v + 0.000001)
