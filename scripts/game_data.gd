extends Node

const SAVE_PATH := "user://tubbytopia_save.json"
const SAVE_VERSION: int = 1
const BREED_COST := 10
const MUTAGEN_COST := 15
const MUTATE_COST := 30

const STATUS_NAMES: Dictionary = {
	"burn": "Ожог",
	"stun": "Оглушение",
	"freeze": "Заморозка",
	"curse": "Проклятие",
}

const ELEMENTS := [
	{"id": "fire", "n": "Пламя", "c": "#ff5a3c", "head": "По", "mid": "по", "ant": "circle"},
	{"id": "water", "n": "Вода", "c": "#2f8fff", "head": "Мими", "mid": "ми", "ant": "loop"},
	{"id": "leaf", "n": "Флора", "c": "#2fb35a", "head": "Дипси", "mid": "дип", "ant": "dipstick"},
	{"id": "bolt", "n": "Молния", "c": "#ffc400", "head": "Ляля", "mid": "ля", "ant": "curly"},
	{"id": "ice", "n": "Лёд", "c": "#3cc8e8", "head": "Йети", "mid": "йет", "ant": "none"},
	{"id": "wind", "n": "Ветер", "c": "#22c3a6", "head": "Стрело", "mid": "арро", "ant": "arrow"},
	{"id": "earth", "n": "Земля", "c": "#b5793a", "head": "Кейв", "mid": "кейв", "ant": "cross"},
	{"id": "light", "n": "Свет", "c": "#ffe28a", "head": "Уолтен", "mid": "страж", "ant": "double"},
	{"id": "shadow", "n": "Тень", "c": "#7b4fc9", "head": "Тене", "mid": "шед", "ant": "none"},
	{"id": "star", "n": "Космос", "c": "#ff5fc8", "head": "Тинки", "mid": "винк", "ant": "triangle"},
]

const STRONG := {
	"fire": ["leaf", "ice"], "water": ["fire", "earth"], "leaf": ["water", "earth"],
	"bolt": ["water", "wind"], "ice": ["leaf", "wind"], "wind": ["leaf", "star"],
	"earth": ["fire", "bolt"], "light": ["shadow", "wind"], "shadow": ["light", "star"],
	"star": ["light", "earth"],
}

const WEAK := {
	"fire": ["water", "earth"], "water": ["leaf", "bolt"], "leaf": ["fire", "ice", "wind"],
	"bolt": ["earth", "leaf"], "ice": ["fire", "earth"], "wind": ["bolt", "ice"],
	"earth": ["leaf", "water"], "light": ["star", "earth"], "shadow": ["fire"],
	"star": ["shadow", "wind"],
}

const VARIANTS := [
	{"n": "Классика", "adj": "", "w": 42, "m": 1.0},
	{"n": "Пастель", "adj": "Пастельный", "w": 20, "m": 1.03},
	{"n": "Неон", "adj": "Неоновый", "w": 14, "m": 1.06},
	{"n": "Хэллоуин", "adj": "Хэллоуинский", "w": 10, "m": 1.09},
	{"n": "Сияние", "adj": "Сияющий", "w": 5, "m": 1.12},
	{"n": "Заражённый", "adj": "Заражённый", "w": 5, "m": 1.14},
	{"n": "Глитч", "adj": "Глитч-", "w": 4, "m": 1.16},
]

const RARITIES := {
	1: {"n": "Обычная", "c": "#64748b", "st": 0, "u": 0, "m": 0},
	2: {"n": "Редкая", "c": "#3b82f6", "st": 1, "u": 0, "m": 0},
	3: {"n": "Эпическая", "c": "#a855f7", "st": 2, "u": 1, "m": 0},
	4: {"n": "Легендарная", "c": "#f59e0b", "st": 4, "u": 3, "m": 1},
	5: {"n": "Высш. лега", "c": "#ec4899", "st": 4, "u": 3, "m": 1},
}

const FOUNDERS := [
	{
		"id": 1, "name": "По", "e": 0, "fur": "#e5253c", "fur2": "#6ec6ff",
		"hair": "#e5253c", "eye": "#a61c2e", "skin": "#ffe8dc", "ant": "circle",
		"hat": false, "base": [76, 96, 66, 86, 96],
		"bio": (
			"Самая младшая и бойкая из четвёрки Телепузиков. "
			+ "Круглая антенна и розово-голубой самокат."
		),
	},
	{
		"id": 2, "name": "Ми-Ми", "e": 1, "fur": "#5bc0ff", "fur2": "#ffffff",
		"hair": "#5bc0ff", "eye": "#2680e6", "skin": "#fff0e6", "ant": "loop",
		"hat": false, "base": [90, 72, 86, 88, 74],
		"bio": "Небесно-голубая Тиддлипузик из Супердома. Обожает плескаться и петь.",
	},
	{
		"id": 3, "name": "Дипси", "e": 2, "fur": "#49c932", "fur2": "#2b1631",
		"hair": "#49c932", "eye": "#7c3aed", "skin": "#9e6b4f", "ant": "dipstick",
		"hat": true, "base": [88, 84, 84, 78, 76],
		"bio": (
			"Лаймово-зелёный и стильный телепузик с прямой антенной "
			+ "и шляпой в коровий принт."
		),
	},
	{
		"id": 4, "name": "Ляля", "e": 3, "fur": "#ffd53d", "fur2": "#ff8a2a",
		"hair": "#ffd53d", "eye": "#22a854", "skin": "#ffe5d4", "ant": "curly",
		"hat": false, "base": [68, 84, 64, 96, 108],
		"bio": "Жёлтая певица с завитой антенной и огромным оранжевым мячом.",
	},
	{
		"id": 5, "name": "Йети-пузик", "e": 4, "fur": "#5ad8f0", "fur2": "#d9fbff",
		"hair": "#5ad8f0", "eye": "#1c7ed6", "skin": "#f0f7ff", "ant": "none",
		"hat": false, "base": [80, 76, 94, 92, 70],
		"bio": "Бирюзовый горный телепузик со снежных вершин с густой шевелюрой.",
	},
	{
		"id": 6, "name": "Стрелопузик", "e": 5, "fur": "#ff8528", "fur2": "#ff4238",
		"hair": "#ff8528", "eye": "#ff5500", "skin": "#ffe2cc", "ant": "arrow",
		"hat": false, "base": [72, 80, 66, 82, 114],
		"bio": (
			"Оранжевый спринтер с антенной-стрелой — "
			+ "самый быстрый из Трио Лучших Друзей."
		),
	},
	{
		"id": 7, "name": "Пещерный пузик", "e": 6, "fur": "#8b5a34", "fur2": "#5c3a21",
		"hair": "#8b5a34", "eye": "#f5b041", "skin": "#d9b396", "ant": "cross",
		"hat": false, "base": [104, 98, 100, 54, 56],
		"bio": "Коричневый силач с крестообразной антенной из глубины пещер.",
	},
	{
		"id": 8, "name": "Страж Уолтен", "e": 7, "fur": "#f4f1fa", "fur2": "#64748b",
		"hair": "#f4f1fa", "eye": "#3b82f6", "skin": "#fff2ea", "ant": "double",
		"hat": true, "base": [86, 70, 84, 104, 78],
		"bio": "Белый телепузик-хранитель Телепузландии с фонариком и шляпой.",
	},
	{
		"id": 9, "name": "Тенепузик", "e": 8, "fur": "#2b1e40", "fur2": "#a855f7",
		"hair": "#2b1e40", "eye": "#e879f9", "skin": "#ece6f5", "ant": "none",
		"hat": false, "base": [74, 92, 72, 100, 88],
		"bio": "Загадочный теневой телепузик из снов со светящимися глазами.",
	},
	{
		"id": 10, "name": "Тинки-Винки", "e": 9, "fur": "#6a32e8", "fur2": "#e5253c",
		"hair": "#6a32e8", "eye": "#3b82f6", "skin": "#ffe8dc", "ant": "triangle",
		"hat": false, "base": [84, 86, 76, 102, 84],
		"bio": (
			"Старший лидер четвёрки Телепузиков "
			+ "с треугольной антенной и красной сумочкой."
		),
	},
]

# 5 Signature Supreme Legends ("Высш. леги") — each has BOTH a bespoke animated rig AND anime art!
const SUPREME_LEGENDS := {
	"8_9_4": {
		"name": "Астрал-Винки Затмение", "art": "res://assets/art/astral_winky.jpg",
		"fur": "#4b239e", "fur2": "#00e5ff", "hair": "#7c5cff", "eye": "#00f0ff", "skin": "#ede7ff",
		"ant": "triangle", "tv": "galaxy", "wings": "cosmic", "hat": false, "spooky": true,
		"default_muts": ["tentacles", "halo_glitch"], "mega": "m_eclipse",
		"recipe": "Тинки-Винки × Тенепузик до IV ступени",
		"bio": (
			"Высшая легенда космической тьмы: повелевает затмениями, "
			+ "теневыми щупальцами и галактическим телеэкраном."
		)
	},
	"0_8_4": {
		"name": "Инферно-По Кошмар", "art": "res://assets/art/inferno_po.jpg",
		"fur": "#b8142c", "fur2": "#1c1018", "hair": "#ff3b1f", "eye": "#ff2a4b", "skin": "#f2e8f0",
		"ant": "circle", "tv": "cracked_fire", "wings": "bat_flame", "hat": false, "spooky": true,
		"default_muts": ["horns", "pumpkin"], "mega": "m_immortal",
		"recipe": "По × Тенепузик до IV ступени",
		"bio": "Высшая хэллоуинская легенда ночного пламени с крыльями демона, бинтами и тыквенным духом."
	},
	"0_3_4": {
		"name": "Солар-По Сверхновая", "art": "res://assets/art/solar_po.jpg",
		"fur": "#ffd24a", "fur2": "#ff4f8b", "hair": "#ff9e5e", "eye": "#ffb700", "skin": "#fff0e6",
		"ant": "star", "tv": "heart", "wings": "radiant", "hat": false, "spooky": false,
		"default_muts": ["custard_aura"], "mega": "m_oath",
		"recipe": "По × Ляля до IV ступени",
		"bio": "Высшая солнечная легенда с сияющим сердце-экраном, золотой короной и Клятвенной Печатью."
	},
	"2_6_4": {
		"name": "Кейв-Дипси Титан", "art": "res://assets/art/cave_dipsy.jpg",
		"fur": "#359e3e", "fur2": "#5c361e", "hair": "#3dc94b", "eye": "#e83e8c", "skin": "#b59684",
		"ant": "cross", "tv": "cracked_red", "wings": "emerald", "hat": true, "spooky": true,
		"default_muts": ["claws", "horns"], "mega": "m_summon",
		"recipe": "Дипси × Пещерный пузик до IV ступени",
		"bio": (
			"Высшая заражённая легенда пещер: королевская шляпа с рогами, "
			+ "алые когти и армия приспешников."
		)
	},
	"4_7_4": {
		"name": "Крио-Уолтен Аврора", "art": "res://assets/art/cryo_walten.jpg",
		"fur": "#f4f8ff", "fur2": "#4ce8ff", "hair": "#b8f3ff", "eye": "#00d9ff", "skin": "#fff2ee",
		"ant": "twin", "tv": "aurora", "wings": "aurora", "hat": false, "spooky": false,
		"default_muts": ["crystal_spikes", "eyes3"], "mega": "m_time",
		"recipe": "Йети-пузик × Страж Уолтен до IV ступени",
		"bio": "Высшая легенда северного сияния с третьим глазом, ледяной короной и Хроно-Петлёй."
	},
}

const MUTATIONS := [
	{"id": "horns", "n": "Рога демона", "d": "+12% Сила", "st": [1.0, 1.12, 1.0, 1.0, 1.0]},
	{"id": "halo_glitch", "n": "Глитч-нимб", "d": "+12% Магия", "st": [1.0, 1.0, 1.0, 1.12, 1.0]},
	{"id": "eyes3", "n": "Третий глаз", "d": "+10% Маг, +8% Скор", "st": [1.0, 1.0, 1.0, 1.10, 1.08]},
	{"id": "claws", "n": "Когти Кейва", "d": "+15% Сила", "st": [1.0, 1.15, 1.0, 1.0, 1.0]},
	{"id": "wings_bat", "n": "Крылья ночи", "d": "+14% Скорость", "st": [1.0, 1.0, 1.0, 1.0, 1.14]},
	{
		"id": "tentacles", "n": "Теневые щупальца",
		"d": "+12% HP, +8% Маг", "st": [1.12, 1.0, 1.0, 1.08, 1.0],
	},
	{
		"id": "crystal_spikes", "n": "Ледяные шипы",
		"d": "+15% Защита", "st": [1.0, 1.0, 1.15, 1.0, 1.0],
	},
	{
		"id": "twin_tail", "n": "Двойной хвост",
		"d": "+10% HP, +10% Скор", "st": [1.10, 1.0, 1.0, 1.0, 1.10],
	},
	{
		"id": "pumpkin", "n": "Тыквенный дух",
		"d": "+8% ко всем статам", "st": [1.08, 1.08, 1.08, 1.08, 1.08],
	},
	{
		"id": "custard_aura", "n": "Аура Пузи-крема",
		"d": "+14% HP, +10% Маг", "st": [1.14, 1.0, 1.0, 1.10, 1.0],
	},
]

const PASS_STAT := [
	{"id": "s_hp", "n": "Плюшевый щит", "d": "+15% макс. HP", "st": [1.15, 1.0, 1.0, 1.0, 1.0]},
	{"id": "s_atk", "n": "Тяжёлое копыто", "d": "+15% Сила", "st": [1.0, 1.15, 1.0, 1.0, 1.0]},
	{"id": "s_def", "n": "Броня Супердома", "d": "+15% Защита", "st": [1.0, 1.0, 1.15, 1.0, 1.0]},
	{"id": "s_mag", "n": "Сигнал антенны", "d": "+15% Магия", "st": [1.0, 1.0, 1.0, 1.15, 1.0]},
	{"id": "s_spd", "n": "Турбо-самокат", "d": "+15% Скорость", "st": [1.0, 1.0, 1.0, 1.0, 1.15]},
	{"id": "s_crit", "n": "Зоркий экран", "d": "+14% шанс крита"},
	{"id": "s_vs_fire", "n": "Огнеборец", "d": "+25% урона по Пламени", "vs": 0},
	{"id": "s_vs_water", "n": "Осушитель", "d": "+25% урона по Воде", "vs": 1},
	{"id": "s_vs_leaf", "n": "Косилка", "d": "+25% урона по Флоре", "vs": 2},
	{"id": "s_vs_bolt", "n": "Заземление", "d": "+25% урона по Молнии", "vs": 3},
	{"id": "s_vs_ice", "n": "Ледокол", "d": "+25% урона по Льду", "vs": 4},
	{"id": "s_vs_shadow", "n": "Фонарик Стража", "d": "+25% урона по Тени", "vs": 8},
	{"id": "s_vs_star", "n": "Гаситель звёзд", "d": "+25% урона по Космосу", "vs": 9},
	{"id": "s_acc", "n": "Чёткая настройка", "d": "+12% точности навыков"},
	{"id": "s_res", "n": "Толстый мех", "d": "−12% входящего урона"},
	{"id": "s_stab", "n": "Резонанс стихии", "d": "+18% урона родных стихий"},
]

const PASS_UNIQ := [
	{"id": "u_burn", "n": "Искры пузи-тоста", "d": "30% шанс поджечь врага при атаке (ДОТ)."},
	{"id": "u_stun", "n": "Статический разряд", "d": "25% шанс оглушить врага при атаке."},
	{"id": "u_freeze", "n": "Ледяное дыхание", "d": "22% шанс заморозить врага при атаке."},
	{"id": "u_curse", "n": "Шёпот экрана", "d": "30% шанс наложить Проклятие (ДОТ)."},
	{"id": "u_vamp", "n": "Сладкий пузи-крем", "d": "Лечит 18% HP от нанесённого урона."},
	{"id": "u_thorns", "n": "Шипы Кейва", "d": "Возвращает 18% физ. урона врагу."},
	{"id": "u_regen", "n": "Регенерация плюша", "d": "Лечит 8% макс. HP в конце хода."},
	{"id": "u_barrier", "n": "Энергощит", "d": "Первый удар в бою слабее на 50%."},
	{"id": "u_exec", "n": "Добивание", "d": "+35% урона по врагам ниже 35% HP."},
	{"id": "u_berserk", "n": "Ярость телеэкрана", "d": "До +40% урона при низком HP."},
	{"id": "u_cleanse", "n": "Чистый сигнал", "d": "45% шанс снять недуг в конце хода."},
	{"id": "u_dodge", "n": "Мерцание помех", "d": "16% шанс уклониться от удара."},
	{"id": "u_break", "n": "Пролом защиты", "d": "30% шанс снизить Защиту врага."},
	{"id": "u_first", "n": "Внезапный старт", "d": "Первая атака в бою бьёт первой (+20% урона)."},
]

const PASS_MEGA := [
	{
		"id": "m_immortal",
		"n": "Бессмертный Кошмар",
		"d": "Режет 60% прямого урона и 1 раз выживает с 1 HP.",
		"wk": "Уязвимость: ×2.5 урона от ДОТ (Ожог, Проклятие).",
	},
	{
		"id": "m_summon",
		"n": "Призыв Приспешников Ну-Ну",
		"d": "Дроиды-миньоны бьют врага на 12% HP каждый ход.",
		"wk": (
			"Уязвимость: под контролем (Стан/Сон/Лёд) отключаются, "
			+ "а носитель получает +30% урона."
		),
	},
	{
		"id": "m_oath",
		"n": "Клятвенная Печать Тишины",
		"d": "Блокирует сильнейший навык врага и бьёт на 10% HP за хил/бафы.",
		"wk": "Уязвимость: слабые быстрые удары (сила ≤ 55) бьют ×1.7!",
	},
	{
		"id": "m_eclipse",
		"n": "Затмение Экрана",
		"d": "Слабые стихийные удары лечат носителя, а его атаки бьют минимум ×1.5.",
		"wk": "Уязвимость: обычные (бесстихийные) навыки бьют ×2.0!",
	},
	{
		"id": "m_mirror",
		"n": "Зеркальный Глитч",
		"d": "40% шанс отразить 50% урона обратно во врага с глитч-вспышкой.",
		"wk": "Уязвимость: отражение тратит 8% своего HP, ДОТ не отражается.",
	},
	{
		"id": "m_time",
		"n": "Хроно-Петля Супердома",
		"d": "При HP < 25% раз за бой перематывает время: +55% HP и снятие недугов.",
		"wk": "Уязвимость: после перемотки Защита и Магия −2 ступени.",
	},
]

const SKILLS := [
	{"id": "hoof", "n": "Удар копытцем", "e": -1, "k": "p", "pw": 45, "acc": 100},
	{"id": "dash", "n": "Быстрый старт", "e": -1, "k": "p", "pw": 50, "acc": 100, "pri": 1},
	{"id": "snack", "n": "Пузи-крем", "e": -1, "k": "s", "pw": 0, "acc": 100, "heal": 0.4},
	{
		"id": "fire_hit", "n": "Огненный самокат", "e": 0, "k": "p",
		"pw": 85, "acc": 95, "st": "burn", "ch": 0.25,
	},
	{"id": "water_hit", "n": "Волна Супердома", "e": 1, "k": "m", "pw": 82, "acc": 100},
	{"id": "leaf_hit", "n": "Вихрь клевера", "e": 2, "k": "m", "pw": 80, "acc": 100, "drain": 0.35},
	{
		"id": "bolt_hit", "n": "Разряд антенны", "e": 3, "k": "m",
		"pw": 85, "acc": 95, "st": "stun", "ch": 0.25,
	},
	{
		"id": "ice_hit", "n": "Буран Йети", "e": 4, "k": "m",
		"pw": 85, "acc": 95, "st": "freeze", "ch": 0.2,
	},
	{"id": "wind_hit", "n": "Стрела ветра", "e": 5, "k": "p", "pw": 75, "acc": 100, "pri": 1},
	{"id": "earth_hit", "n": "Обвал Кейва", "e": 6, "k": "p", "pw": 95, "acc": 90},
	{"id": "light_hit", "n": "Луч фонарика", "e": 7, "k": "m", "pw": 88, "acc": 100},
	{
		"id": "shadow_hit", "n": "Шёпот Тени", "e": 8, "k": "m",
		"pw": 86, "acc": 100, "st": "curse", "ch": 0.25,
	},
	{"id": "star_hit", "n": "Сверхновая", "e": 9, "k": "m", "pw": 105, "acc": 88},
]

var custard: int = 600
var roster: Array = []
var team: Array = []
var lab_pair: Array = [0, 0]
var next_uid: int = 1
var wins: int = 0
var bred: int = 0
var night_mode: bool = true

func _ready() -> void:
	randomize()
	load_game()

func new_game() -> void:
	custard = 600
	roster.clear()
	team.clear()
	next_uid = 1
	wins = 0
	bred = 0
	for f in FOUNDERS:
		roster.append(make_founder_instance(f))
	team = [roster[9]["uid"], roster[0]["uid"], roster[2]["uid"]]
	lab_pair = [roster[9]["uid"], roster[8]["uid"]]
	save_game()

func make_founder_instance(f: Dictionary) -> Dictionary:
	var uid := next_uid
	next_uid += 1
	return {
		"uid": uid, "name": f["name"], "e1": f["e"], "e2": f["e"], "tier": 0, "v": 0,
		"rar": 2, "lvl": 12, "xp": 0, "genes": [18, 18, 18, 18, 18],
		"fur": f["fur"], "fur2": f["fur2"], "hair": f["hair"], "eye": f["eye"], "skin": f["skin"],
		"ant": f["ant"], "hat": f["hat"], "spooky": f["e"] == 8, "tv": "classic", "wings": "none",
		"ear_type": 0, "pat": 0, "art": "", "supreme": false, "muts": [],
		"pass": roll_passives(2, ""), "bio": f["bio"], "show_art": false
	}

func make_supreme_demo(key: String) -> Dictionary:
	var parts := key.split("_")
	var e1 := int(parts[0])
	var e2 := int(parts[1])
	var s: Dictionary = SUPREME_LEGENDS[key]
	return {
		"uid": -100 - e1 * 10 - e2, "name": s["name"], "e1": e1, "e2": e2, "tier": 4, "v": 6,
		"rar": 5, "lvl": 45, "xp": 0, "genes": [29, 29, 28, 30, 29],
		"fur": s["fur"], "fur2": s["fur2"], "hair": s["hair"], "eye": s["eye"], "skin": s["skin"],
		"ant": s["ant"], "hat": s["hat"], "spooky": s["spooky"], "tv": s["tv"], "wings": s["wings"],
		"ear_type": 2, "pat": 4, "art": s["art"], "supreme": true, "muts": s["default_muts"].duplicate(),
		"pass": roll_passives(5, s["mega"]), "bio": s["bio"], "recipe": s["recipe"], "show_art": false
	}

func roll_passives(rar: int, forced_mega: String = "") -> Dictionary:
	var cfg: Dictionary = RARITIES[clampi(rar, 1, 5)]
	var st_pool := PASS_STAT.duplicate()
	st_pool.shuffle()
	var st := []
	for i in range(cfg["st"]):
		st.append(st_pool[i]["id"])
	var u_pool := PASS_UNIQ.duplicate()
	u_pool.shuffle()
	var u := []
	for i in range(cfg["u"]):
		u.append(u_pool[i]["id"])
	var m := ""
	if cfg["m"] > 0:
		m = forced_mega if forced_mega != "" else PASS_MEGA[randi() % PASS_MEGA.size()]["id"]
	return {"st": st, "u": u, "m": m}

func get_by_uid(uid: int) -> Dictionary:
	for p in roster:
		if int(p["uid"]) == uid:
			return p
	return {}

func get_mut(id: String) -> Dictionary:
	for m in MUTATIONS:
		if m["id"] == id:
			return m
	return {}

func get_pass_stat(id: String) -> Dictionary:
	for x in PASS_STAT:
		if x["id"] == id:
			return x
	return {}

func get_pass_uniq(id: String) -> Dictionary:
	for x in PASS_UNIQ:
		if x["id"] == id:
			return x
	return {}

func get_pass_mega(id: String) -> Dictionary:
	for x in PASS_MEGA:
		if x["id"] == id:
			return x
	return {}

func get_skills_for(p: Dictionary) -> Array:
	var out := []
	var e1: int = int(p["e1"])
	var e2: int = int(p["e2"])
	var e_ids := [e1]
	if e2 != e1:
		e_ids.append(e2)
	for sk in SKILLS:
		if sk["e"] in e_ids:
			out.append(sk)
	for sk in SKILLS:
		if sk["e"] == -1 and out.size() < 4:
			out.append(sk)
	return out.slice(0, 4)

func eff_of(ae: int, dels: Array) -> float:
	if ae < 0:
		return 1.0
	var a_id: String = ELEMENTS[ae]["id"]
	var mult := 1.0
	for d in dels:
		var d_id: String = ELEMENTS[int(d)]["id"]
		if d_id in STRONG[a_id]:
			mult *= 2.0
		elif d_id in WEAK[a_id]:
			mult *= 0.5
	return mult

func calc_stats(p: Dictionary) -> Array:
	var f1: Dictionary = FOUNDERS[int(p["e1"])]
	var f2: Dictionary = FOUNDERS[int(p["e2"])]
	var tier_m: float = [1.0, 1.04, 1.14, 1.26, 1.42][clampi(int(p["tier"]), 0, 4)]
	if p.get("supreme", false):
		tier_m = 1.55
	var vm: float = VARIANTS[clampi(int(p["v"]), 0, VARIANTS.size() - 1)]["m"]
	var mult := [1.0, 1.0, 1.0, 1.0, 1.0]
	for mid in p.get("muts", []):
		var m := get_mut(mid)
		if not m.is_empty():
			for k in range(5):
				mult[k] *= m["st"][k]
	var ps: Dictionary = p.get("pass", {})
	for sid in ps.get("st", []):
		var sp := get_pass_stat(sid)
		if sp.has("st"):
			for k in range(5):
				mult[k] *= sp["st"][k]
	var out := []
	var lvl: int = int(p["lvl"])
	var genes: Array = p["genes"]
	for k in range(5):
		var b := (float(f1["base"][k]) + float(f2["base"][k])) * 0.5 * tier_m * vm
		var base_v := int(floor((2.0 * b + float(genes[k])) * float(lvl) / 100.0))
		var v := base_v + (lvl + 12 if k == 0 else 6)
		out.append(int(round(v * mult[k])))
	return out

func breed(a: Dictionary, b: Dictionary, mutagen: bool) -> Dictionary:
	var cost := BREED_COST + (MUTAGEN_COST if mutagen else 0)
	if custard < cost:
		return {}
	custard -= cost
	var e1: int = a["e1"] if randf() < 0.5 else a["e2"]
	var e2: int = b["e1"] if randf() < 0.5 else b["e2"]
	if randf() < (0.16 if mutagen else 0.07):
		e2 = randi() % 10
	var lo := mini(e1, e2)
	var hi := maxi(e1, e2)
	var tier := clampi(int((a["tier"] + b["tier"]) / 2) + 1, 1, 4)
	if tier < 4 and randf() < (0.22 if mutagen else 0.12):
		tier += 1
	var sup_key := "%d_%d_%d" % [lo, hi, tier]
	var is_sup := SUPREME_LEGENDS.has(sup_key)
	var v := _pick_variant(mutagen)
	var rar := 5 if is_sup else _pick_rarity(tier, v, mutagen)
	var genes := []
	for k in range(5):
		var g_base: int = (
			a["genes"][k] if randf() < 0.45
			else (b["genes"][k] if randf() < 0.9 else randi_range(6, 31))
		)
		genes.append(clampi(g_base + randi_range(-2, 3), 0, 31))
	var muts := _roll_muts(a, b, mutagen)
	var child: Dictionary
	if is_sup:
		var sd: Dictionary = SUPREME_LEGENDS[sup_key]
		for dm in sd["default_muts"]:
			if not (dm in muts) and muts.size() < 2:
				muts.append(dm)
		child = {
			"uid": next_uid, "name": sd["name"], "e1": lo, "e2": hi, "tier": 4, "v": v,
			"rar": 5, "lvl": maxi(10, int((a["lvl"] + b["lvl"]) / 2)), "xp": 0, "genes": genes,
			"fur": sd["fur"], "fur2": sd["fur2"], "hair": sd["hair"], "eye": sd["eye"], "skin": sd["skin"],
			"ant": sd["ant"], "hat": sd["hat"], "spooky": sd["spooky"], "tv": sd["tv"], "wings": sd["wings"],
			"ear_type": 2, "pat": 4, "art": sd["art"], "supreme": true, "muts": muts,
			"pass": roll_passives(5, sd["mega"]), "bio": sd["bio"], "show_art": false
		}
	else:
		var f1: Dictionary = FOUNDERS[lo]
		var f2: Dictionary = FOUNDERS[hi]
		var ants := [
			"triangle", "dipstick", "curly", "circle", "loop", "arrow",
			"cross", "double", "star", "heart", "bolt", "moon", "crown", "twin"
		]
		var tvs := ["classic", "heart", "wave", "cracked_fire", "aurora"]
		var suffix: String = ["", "пуз", "пузик", "тубби", "прайм"][tier]
		var stem: String = ELEMENTS[lo]["head"] + "-" + ELEMENTS[hi]["mid"] + suffix
		var adj: String = VARIANTS[v]["adj"]
		var nm := (adj + stem if adj.ends_with("-") else adj + " " + stem) if adj != "" else stem
		var c1 := Color(f1["fur"]).lerp(Color(f2["fur"]), 0.35)
		if v == 1:
			c1 = c1.lerp(Color.WHITE, 0.42)
		elif v == 5:
			c1 = c1.darkened(0.35)
		elif v == 6:
			c1 = Color("#1e1538")
		child = {
			"uid": next_uid, "name": nm, "e1": lo, "e2": hi, "tier": tier, "v": v,
			"rar": rar, "lvl": maxi(6, int((a["lvl"] + b["lvl"]) / 2) - 1), "xp": 0, "genes": genes,
			"fur": "#" + c1.to_html(false), "fur2": "#00f0ff" if v == 6 else f2["fur"],
			"hair": "#00f0ff" if v == 6 else f1["hair"], "eye": "#ff2a5f" if v == 5 else f2["eye"],
			"skin": "#e8e0f0" if v in [3, 5] else f1["skin"],
			"ant": ants[randi() % ants.size()], "hat": randf() < 0.18, "spooky": v in [3, 5],
			"tv": "cracked_red" if v == 5 else ("aurora" if v == 6 else tvs[randi() % tvs.size()]),
			"wings": "cosmic" if tier >= 3 else "none",
			"ear_type": randi() % 4, "pat": 1 + (randi() % 4), "art": "", "supreme": false, "muts": muts,
			"pass": roll_passives(rar),
			"bio": "Гибрид ступени %d (%s + %s)." % [tier, ELEMENTS[lo]["n"], ELEMENTS[hi]["n"]],
			"show_art": false
		}
	next_uid += 1
	bred += 1
	roster.append(child)
	save_game()
	return child

func mutate_existing(p: Dictionary) -> String:
	if custard < MUTATE_COST:
		return ""
	custard -= MUTATE_COST
	var pool := []
	for m in MUTATIONS:
		if not (m["id"] in p["muts"]):
			pool.append(m["id"])
	if p["muts"].size() < 2 and not pool.is_empty():
		var picked: String = pool[randi() % pool.size()]
		p["muts"].append(picked)
		save_game()
		return get_mut(picked)["n"]
	var m1: String = MUTATIONS[randi() % MUTATIONS.size()]["id"]
	var m2: String = MUTATIONS[randi() % MUTATIONS.size()]["id"]
	p["muts"] = [m1] if m1 == m2 else [m1, m2]
	save_game()
	return get_mut(m1)["n"]

func _pick_variant(mutagen: bool) -> int:
	var w := [42, 20, 14, 10, 5, 5, 4]
	if mutagen:
		w[3] += 8; w[5] += 12; w[6] += 12
	var tot := 0
	for x in w:
		tot += x
	var r := randi() % tot
	for i in range(w.size()):
		r -= w[i]
		if r < 0:
			return i
	return 0

func _pick_rarity(tier: int, v: int, mutagen: bool) -> int:
	var w := [55, 33, 10, 2]
	if tier == 2:
		w = [24, 42, 26, 8]
	elif tier == 3:
		w = [6, 20, 48, 26]
	elif tier >= 4:
		w = [0, 8, 32, 60]
	if v >= 3:
		w[2] += 10; w[3] += 12
	if mutagen:
		w[2] += 12; w[3] += 18
	var tot := 0
	for x in w:
		tot += x
	var r := randi() % tot
	for i in range(4):
		r -= w[i]
		if r < 0:
			return i + 1
	return 2

func _roll_muts(a: Dictionary, b: Dictionary, mutagen: bool) -> Array:
	var out := []
	var pm := []
	pm.append_array(a.get("muts", []))
	pm.append_array(b.get("muts", []))
	for m in pm:
		if not (m in out) and out.size() < 2 and randf() < (0.45 if mutagen else 0.25):
			out.append(m)
	if out.is_empty() and randf() < (0.78 if mutagen else 0.28):
		out.append(MUTATIONS[randi() % MUTATIONS.size()]["id"])
	if out.size() == 1 and randf() < (0.35 if mutagen else 0.08):
		var pool := []
		for m in MUTATIONS:
			if not (m["id"] in out):
				pool.append(m["id"])
		if not pool.is_empty():
			out.append(pool[randi() % pool.size()])
	return out

func _normalize_creature(p: Dictionary) -> Dictionary:
	var out: Dictionary = p.duplicate(true)
	var e1: int = clampi(int(out.get("e1", 0)), 0, ELEMENTS.size() - 1)
	var e2: int = clampi(int(out.get("e2", e1)), 0, ELEMENTS.size() - 1)
	var f_def: Dictionary = FOUNDERS[e1]

	out["uid"] = int(out.get("uid", 0))
	out["name"] = str(out.get("name", f_def["name"]))
	out["e1"] = e1
	out["e2"] = e2
	out["tier"] = clampi(int(out.get("tier", 0)), 0, 4)
	out["v"] = clampi(int(out.get("v", 0)), 0, VARIANTS.size() - 1)
	out["rar"] = clampi(int(out.get("rar", 1)), 1, 5)
	out["lvl"] = maxi(1, int(out.get("lvl", 12)))
	out["xp"] = maxi(0, int(out.get("xp", 0)))

	var raw_genes = out.get("genes", [])
	var genes: Array = []
	for k in range(5):
		if raw_genes is Array and k < raw_genes.size():
			genes.append(int(raw_genes[k]))
		else:
			genes.append(18)
	out["genes"] = genes

	out["fur"] = str(out.get("fur", f_def["fur"]))
	out["fur2"] = str(out.get("fur2", f_def["fur2"]))
	out["hair"] = str(out.get("hair", f_def["hair"]))
	out["eye"] = str(out.get("eye", f_def["eye"]))
	out["skin"] = str(out.get("skin", f_def["skin"]))
	out["ant"] = str(out.get("ant", f_def["ant"]))
	out["hat"] = bool(out.get("hat", false))
	out["spooky"] = bool(out.get("spooky", e1 == 8))
	out["tv"] = str(out.get("tv", "classic"))
	out["wings"] = str(out.get("wings", "none"))
	out["ear_type"] = int(out.get("ear_type", 0))
	out["pat"] = int(out.get("pat", 0))
	out["art"] = str(out.get("art", ""))
	out["supreme"] = bool(out.get("supreme", false))

	var raw_muts = out.get("muts", [])
	var muts: Array = []
	if raw_muts is Array:
		for mid in raw_muts:
			muts.append(str(mid))
	out["muts"] = muts

	var raw_pass = out.get("pass", {})
	var norm_pass: Dictionary = {"st": [], "u": [], "m": ""}
	if raw_pass is Dictionary:
		var raw_st = raw_pass.get("st", [])
		if raw_st is Array:
			for sid in raw_st:
				norm_pass["st"].append(str(sid))
		var raw_u = raw_pass.get("u", [])
		if raw_u is Array:
			for uid_s in raw_u:
				norm_pass["u"].append(str(uid_s))
		norm_pass["m"] = str(raw_pass.get("m", ""))
	out["pass"] = norm_pass

	out["bio"] = str(out.get("bio", ""))
	out["show_art"] = bool(out.get("show_art", false))
	return out

func _migrate_save(d: Dictionary) -> Dictionary:
	var out: Dictionary = d.duplicate(true)
	var ver: int = int(out.get("version", 0))
	if ver < 1:
		ver = 1

	var raw_roster = out.get("roster", [])
	var norm_roster: Array = []
	var max_uid: int = 0
	if raw_roster is Array:
		for item in raw_roster:
			if item is Dictionary:
				var c: Dictionary = _normalize_creature(item)
				norm_roster.append(c)
				if c["uid"] > max_uid:
					max_uid = c["uid"]
	out["roster"] = norm_roster

	var raw_team = out.get("team", [])
	var norm_team: Array = []
	if raw_team is Array:
		for uid_v in raw_team:
			norm_team.append(int(uid_v))
	out["team"] = norm_team

	var default_pair: Array = []
	if norm_roster.size() >= 2:
		default_pair = [norm_roster[0]["uid"], norm_roster[1]["uid"]]
	elif norm_roster.size() == 1:
		default_pair = [norm_roster[0]["uid"], norm_roster[0]["uid"]]
	else:
		default_pair = [0, 0]
	var raw_pair = out.get("lab_pair", default_pair)
	var norm_pair: Array = []
	if raw_pair is Array and raw_pair.size() >= 2:
		norm_pair = [int(raw_pair[0]), int(raw_pair[1])]
	else:
		norm_pair = default_pair
	out["lab_pair"] = norm_pair

	out["custard"] = int(out.get("custard", 600))
	out["next_uid"] = maxi(max_uid + 1, int(out.get("next_uid", norm_roster.size() + 1)))
	out["wins"] = int(out.get("wins", 0))
	out["bred"] = int(out.get("bred", 0))
	out["night_mode"] = bool(out.get("night_mode", true))
	out["version"] = SAVE_VERSION
	return out

func save_game() -> void:
	var data := {
		"version": SAVE_VERSION,
		"custard": custard, "roster": roster, "team": team, "lab_pair": lab_pair,
		"next_uid": next_uid, "wins": wins, "bred": bred, "night_mode": night_mode
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		new_game()
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		new_game()
		return
	var parsed = JSON.parse_string(f.get_as_text())
	var bad_save: bool = (
		typeof(parsed) != TYPE_DICTIONARY
		or not parsed.has("roster")
		or not (parsed["roster"] is Array)
		or parsed["roster"].is_empty()
	)
	if bad_save:
		new_game()
		return
	var data: Dictionary = _migrate_save(parsed)
	if data["roster"].is_empty():
		new_game()
		return
	custard = data["custard"]
	roster = data["roster"]
	team = data["team"]
	lab_pair = data["lab_pair"]
	next_uid = data["next_uid"]
	wins = data["wins"]
	bred = data["bred"]
	night_mode = data["night_mode"]
