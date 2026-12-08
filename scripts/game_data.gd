# gdlint: disable=max-public-methods,max-file-lines
extends Node

signal creature_leveled_up(uid: int, new_lvl: int)
signal custard_changed(value: int)
signal roster_changed
signal team_changed
signal lab_pair_changed
signal night_mode_changed(is_night: bool)
signal progress_reset
signal day_phase_changed(phase: String)
signal goals_changed
signal achievement_unlocked(id: String)
signal tutorial_changed
## AFK: any currency changed (custard too, after custard_changed).
signal currency_changed(id: String, value: int)
## AFK: a Поход stage was cleared (or the progress was reset/loaded).
signal campaign_changed
## AFK: the chest was claimed or a fast loot was used.
signal chest_changed

const SAVE_PATH := "user://afk_save.json"
const SAVE_VERSION: int = 3
## Version of the AFK save layout ("afk_version"; the save without it is not an AFK save).
const AFK_VERSION: int = 1
const MAX_LVL: int = 200
const TEAM_SIZE: int = 3
const PITY_EVERY: int = 30
const BREED_COST := 10
const MUTAGEN_COST := 15
## «Мутировать» costs crystals in the AFK version (custard pays for levels).
const MUTATE_COST := 30
const MUTATE_CURRENCY: String = "crystal"
const NICK_MAX: int = 16
const SORT_KEYS: Array = ["rarity", "level", "new"]
## AFK new game team: founders of these elements (Тинки-Винки, По, Дипси).
const START_FOUNDERS: Array[int] = [9, 0, 2]

const WILD_ELEMENT_CHANCE: float = 0.07
const WILD_ELEMENT_CHANCE_MUTAGEN: float = 0.16
const TIER_BUMP_CHANCE: float = 0.12
const TIER_BUMP_CHANCE_MUTAGEN: float = 0.22
const RELEASE_REFUNDS: Dictionary = {1: 4, 2: 8, 3: 15, 4: 35, 5: 60}

const WILD_ENEMY_COUNT: int = 3
const WILD_LVL_SPREAD: int = 2
const WILD_LVL_OFFSET: int = 0
const WILD_TIER_LVL_OFFSET: Array = [-1, -1, -1, -1, -1]
const WILD_ENEMY_TIER_DOWN_CH: float = 0.40
const WILD_ENEMY_TIER_UP_CH: float = 0.03
const WILD_TIER_THRESHOLDS: Array = [14, 17, 20, 34]
const WILD_RARITY_WEIGHTS: Dictionary = {
	0: [88, 12, 0, 0],
	1: [35, 45, 20, 0],
	2: [10, 35, 42, 13],
	3: [0, 10, 46, 44],
	4: [0, 0, 28, 72],
}
const WILD_GENE_RANGES: Dictionary = {
	0: [5, 13],
	1: [12, 22],
	2: [16, 26],
	3: [21, 30],
	4: [24, 31],
}
const WILD_MUT_CHANCE: Array = [0.0, 0.15, 0.35, 0.62, 0.85]
const WILD_VARIANT_CAP: Array = [0, 3, 4, 5, 6]

const TRIALS: Array = [
	{"key": "2_6_4", "lvl": 20, "reward": 400},
	{"key": "0_3_4", "lvl": 28, "reward": 700},
	{"key": "4_7_4", "lvl": 35, "reward": 1100},
	{"key": "0_8_4", "lvl": 42, "reward": 1600},
	{"key": "8_9_4", "lvl": 50, "reward": 2400},
]
const TRIAL_ESCORT_COUNTS: Array = [0, 1, 2, 0, 1]
const TRIAL_ESCORT_TIERS: Array = [0, 3, 3, 1, 3]
const TRIAL_ESCORT_LVL_DROP: int = 4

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

## Ultimates of the Supreme Legends (stage 3D-3), keyed like SUPREME_LEGENDS.
## els: the legend's two elements (the more effective one vs the target is used), pw: power per hit.
const ULTS: Dictionary = {
	"8_9_4": {
		"id": "u_eclipse", "n": "Галактическое Затмение", "els": [8, 9], "k": "m", "pw": 160, "hits": 1,
		"st": "curse", "col": "#7c5cff",
		"d": "Галактический экран открывает затмение: мощный удар Тенью или Космосом и проклятие.",
	},
	"0_8_4": {
		"id": "u_carnival", "n": "Кошмарный Карнавал", "els": [0, 8], "k": "p", "pw": 50, "hits": 3,
		"st": "burn", "col": "#ff3b1f",
		"d": "Тыквенные духи взрываются трижды: три удара Пламенем или Тенью и ожог.",
	},
	"0_3_4": {
		"id": "u_supernova", "n": "Сердце Сверхновой", "els": [0, 3], "k": "m", "pw": 155, "hits": 1,
		"heal": 0.20, "col": "#ffb700",
		"d": "Сердце-экран зажигает маленькое солнце: огромный удар и лечение.",
	},
	"2_6_4": {
		"id": "u_army", "n": "Армия Ну-Ну", "els": [2, 6], "k": "p", "pw": 38, "hits": 4,
		"brk": true, "col": "#3dc94b",
		"d": "Приспешники Ну-Ну вырываются из-под земли: четыре удара и пробитая защита.",
	},
	"4_7_4": {
		"id": "u_chrono", "n": "Хроно-Аврора", "els": [4, 7], "k": "m", "pw": 140, "hits": 1,
		"st": "freeze", "heal": 0.12, "col": "#4ce8ff",
		"d": "Время замирает в сиянии: удар Льдом или Светом, заморозка и лечение.",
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

var save_path: String = SAVE_PATH
var custard: int = 600:
	set(value):
		if custard == value:
			return
		custard = value
		if not _suppress_signals:
			custard_changed.emit(custard)
			currency_changed.emit("custard", custard)
			if goals_state != null:
				goals_state.currency_changed(self)
var roster: Array = []
var team: Array = []
var lab_pair: Array = [0, 0]
var trials_done: Array = []
var pity_count: int = 0
var next_uid: int = 1
var wins: int = 0
var bred: int = 0
var day_phase: String = "night":
	set(value):
		if day_phase == value or not value in HomeLife.PHASES:
			return
		var was_night: bool = HomeLife.is_dark(day_phase)
		day_phase = value
		if not _suppress_signals:
			if was_night != night_mode:
				night_mode_changed.emit(night_mode)
			day_phase_changed.emit(day_phase)
var night_mode: bool:
	get:
		return HomeLife.is_dark(day_phase)
	set(value):
		day_phase = "night" if value else "day"
var life_state: HomeLifeState = HomeLifeState.new()
var goals_state: GoalsState = GoalsState.new()
## AFK: wallet (all currencies but custard), Поход progress, chest, fast loot, summon pity.
var afk: AfkState = AfkState.new()
var mutagen_doses: int:
	get:
		return goals_state.mutagen_doses
## First-launch tutorial progress (TutorialSteps.DONE = finished or skipped; old saves = DONE).
var tutorial_step: int = TutorialSteps.DONE
var _suppress_signals: bool = false
var _wild_uid_seq: int = -1000
var _re_nick_bad: RegEx = null
var _re_nick_ws: RegEx = null

func _ready() -> void:
	randomize()
	load_game()

func breed_cost(mutagen: bool) -> int:
	return goals_state.breed_cost(mutagen)

func refresh_day() -> bool:
	return goals_state.refresh_day(self)

## Today's quests: {"kind", "el", "goal", "progress", "claimed", "text", "done", "reward"}; "reward"
## is resolved at the current rates (custard/exp/scroll/star_scroll/crystal, only > 0).
func daily_quests() -> Array[Dictionary]:
	var out: Array[Dictionary] = goals_state.daily.views()
	for view in out:
		view["reward"] = resolve_reward(view["reward"])
	return out

func claim_quest(i: int) -> Dictionary:
	return goals_state.claim(self, "quest", i)

func login_streak() -> int:
	return goals_state.daily.streak

func daily_gift_ready() -> bool:
	return goals_state.daily.gift_ready()

## Today's login gift resolved at the current rates, plus "day" (1..7 of the streak week).
func daily_gift() -> Dictionary:
	var raw: Dictionary = goals_state.daily.gift()
	var out: Dictionary = resolve_reward(raw)
	out["day"] = int(raw.get("day", 1))
	return out

func claim_daily_gift() -> Dictionary:
	return goals_state.claim(self, "gift")

func collection_count() -> int:
	return goals_state.book.seen.size()

func collection_has(entry: String) -> bool:
	return goals_state.book.seen.has(entry)

func combo_tier(key: String) -> int:
	return int(goals_state.book.tiers.get(key, -1))

func combo_supreme(key: String) -> bool:
	return goals_state.book.supremes.has(key)

func milestones_ready() -> int:
	return goals_state.book.ready()

func milestones_claimed() -> int:
	return goals_state.book.claimed

func claim_milestone() -> Dictionary:
	return goals_state.claim(self, "milestone")

func discovery_of(uid: int) -> Dictionary:
	return goals_state.book.discovery_of(uid)

func unlocked_achievements() -> Array[String]:
	return goals_state.unlocked.duplicate()

func achievement_stats() -> Dictionary:
	return goals_state.achievement_stats(self)

func trial_stars(index: int) -> int:
	return goals_state.trial_stars(index)

func claimable_count() -> int:
	return goals_state.daily.claimable_count() + goals_state.book.ready()

# --- AFK: wallet (AfkRules.CURRENCIES; custard lives here, the rest in afk.wallet) ---

func currency(id: String) -> int:
	return custard if id == "custard" else afk.currency(id)

func can_afford(cost: Dictionary) -> bool:
	for id in cost:
		if int(cost[id]) > 0 and currency(str(id)) < int(cost[id]):
			return false
	return true

## Takes the whole cost or nothing (no save: the calling transaction saves).
func spend(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for id in cost:
		_add_currency(str(id), -int(cost[id]))
	return true

## Adds a raw reward ("loot_min" resolves at the current rates); returns what was added.
func grant(raw: Dictionary) -> Dictionary:
	var got: Dictionary = resolve_reward(raw)
	for id in got:
		_add_currency(str(id), int(got[id]))
	return got

## A raw reward as whole currencies at the current Поход progress (what grant() would add).
func resolve_reward(raw: Dictionary) -> Dictionary:
	return AfkRules.resolve(raw, afk.cleared)

## 300 crystals -> 1 summon scroll each; false when the crystals are short.
func buy_scrolls(count: int) -> bool:
	if count <= 0 or not spend({"crystal": count * AfkRules.CRYSTALS_PER_SCROLL}):
		return false
	_add_currency("scroll", count)
	save_game()
	return true

func _add_currency(id: String, amount: int) -> void:
	if amount == 0 or not AfkRules.is_currency(id):
		return
	if id == "custard":
		custard = maxi(0, custard + amount)
		return
	afk.add(id, amount)
	if not _suppress_signals:
		currency_changed.emit(id, afk.currency(id))

# --- AFK: levels for resources (caps by stars) and power ---

func level_cap(p: Dictionary) -> int:
	return AfkRules.level_cap(p)

func power(p: Dictionary) -> int:
	return 0 if p.is_empty() else AfkRules.power_of_stats(calc_stats(p))

func team_power() -> int:
	var total: int = 0
	for p: Dictionary in team_units():
		total += power(p)
	return total

## Cost of up to `times` levels from the pet's level, stopping at its cap:
## {"exp", "custard", "levels"} ("levels" 0 = already at the cap).
func level_up_cost(p: Dictionary, times: int = 1) -> Dictionary:
	var lvl: int = clampi(int(p.get("lvl", 1)), 1, MAX_LVL)
	var to_lvl: int = mini(level_cap(p), lvl + maxi(0, times))
	var out: Dictionary = AfkRules.cost_range(lvl, to_lvl)
	out["levels"] = maxi(0, to_lvl - lvl)
	return out

## How many of up to `times` levels the wallet pays for right now (stops at the cap).
func affordable_levels(p: Dictionary, times: int) -> int:
	var lvl: int = clampi(int(p.get("lvl", 1)), 1, MAX_LVL)
	var cap: int = level_cap(p)
	var exp_left: int = currency("exp")
	var custard_left: int = custard
	var n: int = 0
	while n < times and lvl + n < cap:
		var step: Dictionary = AfkRules.level_cost(lvl + n)
		if exp_left < int(step["exp"]) or custard_left < int(step["custard"]):
			break
		exp_left -= int(step["exp"])
		custard_left -= int(step["custard"])
		n += 1
	return n

## Raises a pet by up to `times` levels it can afford (exp + custard); returns the levels gained
## (0 = at the cap or not enough). Emits creature_leveled_up (not roster_changed) and saves.
func level_up(uid: int, times: int = 1) -> int:
	var p: Dictionary = get_by_uid(uid)
	if p.is_empty():
		return 0
	var n: int = affordable_levels(p, times)
	if n <= 0:
		return 0
	var lvl: int = int(p["lvl"])
	spend(AfkRules.cost_range(lvl, lvl + n))
	p["lvl"] = lvl + n
	p["xp"] = 0
	creature_leveled_up.emit(uid, lvl + n)
	goals_state.record(self, "level_up", {"levels": n})
	return n

# --- AFK: summon (SummonRules) ---

func summon_cost(kind: String, count: int) -> Dictionary:
	return SummonRules.cost(kind, count)

func can_summon(kind: String, count: int) -> bool:
	var cost: Dictionary = summon_cost(kind, count)
	return not cost.is_empty() and can_afford(cost)

## Summons left until the guarantee (Legendary for "normal", Supreme for "star").
func pity_left(kind: String) -> int:
	return SummonRules.pity_left(kind, int(afk.pity.get(kind, 0)))

## Spends the scrolls and adds `count` new level-1 pets to the roster (returned in order);
## [] when the kind/count is wrong or the scrolls are short.
func summon(kind: String, count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not can_summon(kind, count):
		return out
	spend(summon_cost(kind, count))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var res: Dictionary = SummonRules.roll(kind, count, int(afk.pity.get(kind, 0)), rng)
	afk.pity[kind] = int(res["pity"])
	afk.summons += count
	for r in res["rars"]:
		var p: Dictionary = make_summoned(int(r), rng)
		roster.append(p)
		out.append(p)
	goals_state.summoned(self, out)
	roster_changed.emit()
	return out

## A new level-1 pet of rarity 1..5 (not added to the roster).
func make_summoned(rar: int, rng: RandomNumberGenerator) -> Dictionary:
	var r: int = clampi(rar, 1, 5)
	var uid: int = next_uid
	next_uid += 1
	var genes: Array[int] = SummonRules.genes(r, rng)
	var p: Dictionary
	if r >= 5:
		p = _build_supreme(uid, SummonRules.pick_supreme(rng), genes, [])
	else:
		var pair: Array[int] = SummonRules.pick_pair(r, rng)
		var muts: Array = []
		if rng.randf() < SummonRules.mutation_chance(r):
			muts.append(_pick_mut_id(_all_mut_ids()))
		var cfg: Dictionary = {
			"tier": r, "v": _pick_variant(false), "rar": r, "lvl": 1, "genes": genes, "muts": muts,
		}
		p = _build_hybrid(uid, pair[0], pair[1], cfg)
	p["stars"] = AfkRules.start_stars(r)
	p["pet_day"] = ""
	return p

# --- AFK: Поход (CampaignRules) ---

func campaign_cleared() -> int:
	return afk.cleared

## The next stage to fight (the last one once everything is cleared).
func campaign_next() -> int:
	return mini(afk.cleared, CampaignRules.TOTAL - 1)

func campaign_done() -> bool:
	return afk.cleared >= CampaignRules.TOTAL

## The stage's enemy team, boss last (default: the next stage). Same stage = same team.
func campaign_enemies(stage: int = -1) -> Array:
	var s: int = campaign_next() if stage < 0 else CampaignRules.clamp_stage(stage)
	var out: Array = []
	for spec: Dictionary in CampaignRules.enemy_specs(s):
		out.append(build_enemy(spec))
	return out

## An enemy from CampaignRules.enemy_specs (its looks are seeded: the same spec, the same pet).
func build_enemy(spec: Dictionary) -> Dictionary:
	seed(int(spec.get("seed", 0)))
	_wild_uid_seq -= 1
	var p: Dictionary
	var sup: String = str(spec.get("sup", ""))
	if sup != "" and SUPREME_LEGENDS.has(sup):
		p = _build_supreme(_wild_uid_seq, sup, spec["genes"], spec["muts"])
	else:
		var cfg: Dictionary = {
			"tier": spec["tier"], "v": spec["v"], "rar": spec["rar"], "lvl": spec["lvl"],
			"genes": spec["genes"], "muts": spec["muts"],
		}
		p = _build_hybrid(_wild_uid_seq, int(spec["e1"]), int(spec["e2"]), cfg)
	randomize()
	p["lvl"] = clampi(int(spec["lvl"]), 1, MAX_LVL)
	p["boss"] = bool(spec.get("boss", false))
	p["stars"] = AfkRules.start_stars(AfkRules.rarity_of(p))
	return p

## A finished Поход battle on the next stage. A win clears it: first-clear reward (resolved at the
## new rates), the chest banks at the old rate. A loss changes nothing but the goals counters.
## {"won", "stage", "label", "first_clear", "reward", "chapter_done", "next_label"} + goals data.
func apply_stage_result(won: bool, summary: Dictionary = {}) -> Dictionary:
	var stage: int = campaign_next()
	var result: Dictionary = {
		"won": won, "stage": stage, "label": CampaignRules.label(stage), "first_clear": false,
		"reward": {}, "chapter_done": false,
	}
	if won and not campaign_done():
		afk.clear_stage()
		wins += 1
		result["first_clear"] = true
		result["reward"] = grant(CampaignRules.first_clear_reward(stage))
		result["chapter_done"] = CampaignRules.index_in_chapter(stage) == CampaignRules.FINAL_INDEX
	result["next_label"] = "" if campaign_done() else CampaignRules.label(campaign_next())
	result.merge(goals_state.battle(self, won, summary, CampaignRules.ENEMY_COUNT, -1))
	campaign_changed.emit()
	return result

# --- AFK: idle chest and fast loot ---

## {"custard", "exp", "scroll", "crystal": whole amounts waiting, "minutes", "full"}.
func chest_pending() -> Dictionary:
	return afk.chest_pending()

## Per hour: {"custard", "exp", "crystal", "scroll_minutes"}.
func chest_rates() -> Dictionary:
	return AfkRules.rates_per_hour(afk.cleared)

## Empties the chest into the wallet; returns what was added ({} = nothing yet).
func claim_chest() -> Dictionary:
	var got: Dictionary = afk.claim_chest()
	for id in got:
		_add_currency(str(id), int(got[id]))
	if not got.is_empty():
		goals_state.record(self, "chest")
	else:
		save_game()
	chest_changed.emit()
	return got

## {"free_left", "paid_left", "cost" (crystals; 0 free, -1 none left), "loot"}.
func fast_loot_info() -> Dictionary:
	return afk.fast_info()

## Two hours of loot at once (free once a day, then crystals); {} when not possible.
func fast_loot() -> Dictionary:
	var crystals: int = afk.currency("crystal")
	var loot: Dictionary = afk.use_fast()
	if loot.is_empty():
		return {}
	if afk.currency("crystal") != crystals and not _suppress_signals:
		currency_changed.emit("crystal", afk.currency("crystal"))
	for id in loot:
		_add_currency(str(id), int(loot[id]))
	goals_state.record(self, "fast")
	chest_changed.emit()
	return loot

## AFK start: three founders at level 1 in the team (Тинки-Винки, По, Дипси), the starting wallet,
## an hour of loot in the chest and the tutorial from its first step.
func new_game() -> void:
	_suppress_signals = true
	afk.start_new()
	custard = int(AfkRules.START_WALLET["custard"])
	roster.clear()
	team.clear()
	trials_done.clear()
	pity_count = 0
	next_uid = 1
	wins = 0
	bred = 0
	life_state.pending_custard = 0
	for e in START_FOUNDERS:
		var f: Dictionary = make_founder_instance(FOUNDERS[e])
		f["lvl"] = 1
		f["stars"] = AfkRules.start_stars(int(f["rar"]))
		roster.append(f)
	for p: Dictionary in roster:
		team.append(int(p["uid"]))
	lab_pair = [roster[0]["uid"], roster[1]["uid"]]
	goals_state = GoalsState.new()
	goals_state.restore({}, roster)
	tutorial_step = 0
	save_game()
	# Direct new_game/reset calls are first launches for the shell's return dialogs too.
	life_state.last_seen = 0
	_suppress_signals = false
	_emit_all_currencies()
	roster_changed.emit()
	team_changed.emit()
	lab_pair_changed.emit()
	night_mode_changed.emit(night_mode)
	goals_changed.emit()
	tutorial_changed.emit()
	campaign_changed.emit()
	chest_changed.emit()

func _emit_all_currencies() -> void:
	custard_changed.emit(custard)
	for id in AfkRules.CURRENCIES:
		currency_changed.emit(id, currency(id))

func reset_progress() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	new_game()
	progress_reset.emit()

func make_founder_instance(f: Dictionary) -> Dictionary:
	var uid := next_uid
	next_uid += 1
	return {
		"uid": uid, "name": f["name"], "e1": f["e"], "e2": f["e"], "tier": 0, "v": 0,
		"rar": 2, "lvl": 12, "xp": 0, "pet_day": "", "genes": [18, 18, 18, 18, 18],
		"fur": f["fur"], "fur2": f["fur2"], "hair": f["hair"], "eye": f["eye"], "skin": f["skin"],
		"ant": f["ant"], "hat": f["hat"], "spooky": f["e"] == 8, "tv": "classic", "wings": "none",
		"ear_type": 0, "pat": 0, "art": "", "supreme": false, "muts": [],
		"pass": roll_passives(2, ""), "bio": f["bio"], "show_art": false
	}

## SUPREME_LEGENDS / ULTS key of a Supreme Legend ("lo_hi_4"), "" for everyone else.
func supreme_key(p: Dictionary) -> String:
	if not bool(p.get("supreme", false)):
		return ""
	var a: int = int(p.get("e1", 0))
	var b: int = int(p.get("e2", 0))
	var key: String = "%d_%d_4" % [mini(a, b), maxi(a, b)]
	return key if SUPREME_LEGENDS.has(key) else ""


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

## Name shown in the UI: the player's nickname if set, otherwise the creature's own name.
func display_name(p: Dictionary) -> String:
	var nick: String = str(p.get("nick", "")).strip_edges()
	return nick if nick != "" else str(p.get("name", ""))


func _sanitize_nick(raw: String) -> String:
	if _re_nick_bad == null:
		_re_nick_bad = RegEx.new()
		_re_nick_bad.compile("[^\\p{L}\\p{Nd}\\s\\-'.,]+")
	if _re_nick_ws == null:
		_re_nick_ws = RegEx.new()
		_re_nick_ws.compile("\\s+")
	var s: String = _re_nick_bad.sub(raw, "", true)
	s = _re_nick_ws.sub(s, " ", true).strip_edges()
	if s.length() > NICK_MAX:
		s = s.substr(0, NICK_MAX).strip_edges()
	return s


func rename(uid: int, nick: String) -> bool:
	var p: Dictionary = get_by_uid(uid)
	if p.is_empty():
		return false
	var cleaned: String = _sanitize_nick(nick)
	if cleaned == str(p.get("name", "")):
		cleaned = ""
	p["nick"] = cleaned
	save_game()
	roster_changed.emit()
	return true


func is_favorite(uid: int) -> bool:
	return bool(get_by_uid(uid).get("fav", false))


## The heart on a pet card: favourites cannot be released and come first in the lists.
func set_favorite(uid: int, on: bool) -> bool:
	var p: Dictionary = get_by_uid(uid)
	if p.is_empty() or bool(p.get("fav", false)) == on:
		return false
	p["fav"] = on
	save_game()
	roster_changed.emit()
	return true


func tutorial_active() -> bool:
	return tutorial_step < TutorialSteps.DONE


func set_tutorial_step(step: int) -> void:
	var s: int = clampi(step, 0, TutorialSteps.DONE)
	if s == tutorial_step:
		return
	tutorial_step = s
	save_game()
	tutorial_changed.emit()


func skip_tutorial() -> void:
	set_tutorial_step(TutorialSteps.DONE)


## Settings «Пройти обучение снова»: back to the first step (always emits).
func restart_tutorial() -> void:
	tutorial_step = 0
	save_game()
	tutorial_changed.emit()


func sorted_roster(sort_key: String, el_filter: int = -1) -> Array:
	var out: Array = []
	for p_v in roster:
		var p: Dictionary = p_v
		if el_filter < 0 or int(p["e1"]) == el_filter or int(p["e2"]) == el_filter:
			out.append(p)
	match sort_key:
		"rarity":
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				if int(a["rar"]) != int(b["rar"]):
					return int(a["rar"]) > int(b["rar"])
				if int(a["tier"]) != int(b["tier"]):
					return int(a["tier"]) > int(b["tier"])
				if int(a["lvl"]) != int(b["lvl"]):
					return int(a["lvl"]) > int(b["lvl"])
				return int(a["uid"]) < int(b["uid"])
			)
		"level":
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				if int(a["lvl"]) != int(b["lvl"]):
					return int(a["lvl"]) > int(b["lvl"])
				if int(a["rar"]) != int(b["rar"]):
					return int(a["rar"]) > int(b["rar"])
				return int(a["uid"]) < int(b["uid"])
			)
		_:
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return int(a["uid"]) > int(b["uid"])
			)
	# Favourites first; both groups keep the chosen order.
	var favs: Array = []
	var rest: Array = []
	for p_s in out:
		if bool(p_s.get("fav", false)):
			favs.append(p_s)
		else:
			rest.append(p_s)
	favs.append_array(rest)
	return favs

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
	var star_m: float = AfkRules.star_mult(p)
	for k in range(5):
		var b := (float(f1["base"][k]) + float(f2["base"][k])) * 0.5 * tier_m * vm
		var base_v := int(floor((2.0 * b + float(genes[k])) * float(lvl) / 100.0))
		var v := base_v + (lvl + 12 if k == 0 else 6)
		out.append(int(round(v * mult[k] * star_m)))
	return out

func xp_to_next(lvl: int) -> int:
	if lvl >= MAX_LVL:
		return 0
	return 20 + lvl * lvl * 2

## Petting: the first time a day per pet gives exp to the wallet (HomeLife.pet_xp of the pet's next
## level exp cost); returns the exp given (0 = already petted today).
func pet(uid: int) -> int:
	var p: Dictionary = get_by_uid(uid)
	var lvl_cost: int = AfkRules.exp_cost(int(p.get("lvl", 1)))
	var got: int = life_state.pet(p, lvl_cost, _grant_pet_exp, save_game)
	if not p.is_empty():
		goals_state.record(self, "pet")
	return got

func _grant_pet_exp(_p: Dictionary, amount: int) -> void:
	_add_currency("exp", amount)

func add_xp(p: Dictionary, amount: int) -> int:
	if p.is_empty():
		return 0
	var lvl: int = int(p.get("lvl", 1))
	if lvl >= MAX_LVL:
		p["lvl"] = MAX_LVL
		p["xp"] = 0
		return 0
	if amount <= 0:
		return 0
	var xp: int = maxi(0, int(p.get("xp", 0))) + amount
	var gained: int = 0
	var uid: int = int(p.get("uid", 0))
	while lvl < MAX_LVL:
		var need: int = xp_to_next(lvl)
		if need <= 0 or xp < need:
			break
		xp -= need
		lvl += 1
		gained += 1
		p["lvl"] = lvl
		p["xp"] = 0 if lvl >= MAX_LVL else xp
		creature_leveled_up.emit(uid, lvl)
	if lvl >= MAX_LVL:
		lvl = MAX_LVL
		xp = 0
	p["lvl"] = lvl
	p["xp"] = xp
	if gained > 0:
		goals_state.record(self, "level_up", {"levels": gained})
	return gained

func battle_rewards(won: bool, enemy_levels: Array) -> Dictionary:
	var avg_lvl: float = 1.0
	if not enemy_levels.is_empty():
		var total: float = 0.0
		for lv in enemy_levels:
			total += float(lv)
		avg_lvl = maxf(1.0, total / float(enemy_levels.size()))
	var win_custard: int = int(round(35.0 + 5.0 * avg_lvl))
	var win_xp: int = int(round(20.0 + 16.0 * avg_lvl + 0.08 * avg_lvl * avg_lvl))
	if won:
		return {"custard": win_custard, "xp": win_xp}
	return {
		"custard": int(round(float(win_custard) * 0.2)),
		"xp": int(round(float(win_xp) * 0.3)),
	}

func apply_battle_result(
	won: bool, player_uids: Array, enemy_levels: Array, trial_index: int = -1,
	summary: Dictionary = {}
) -> Dictionary:
	var base: Dictionary = battle_rewards(won, enemy_levels)
	var total_custard: int = int(base["custard"])
	var xp_gain: int = int(base["xp"])
	var valid_trial: bool = trial_index >= 0 and trial_index < TRIALS.size()
	var trial_passed: bool = won and valid_trial
	var first_clear: bool = false
	if trial_passed and not (trial_index in trials_done):
		first_clear = true
		trials_done.append(trial_index)
		trials_done.sort()
		total_custard += int(TRIALS[trial_index]["reward"])
	custard += total_custard
	if won:
		wins += 1
	var level_ups: Array = []
	var fighters: Array = []
	var seen: Dictionary = {}
	for raw_uid in player_uids:
		var uid: int = int(raw_uid)
		if seen.has(uid):
			continue
		seen[uid] = true
		var p: Dictionary = get_by_uid(uid)
		if p.is_empty():
			continue
		var lvl_from: int = int(p["lvl"])
		var xp_from: int = 0 if lvl_from >= MAX_LVL else maxi(0, int(p.get("xp", 0)))
		var gained: int = add_xp(p, xp_gain)
		var lvl_to: int = int(p["lvl"])
		var xp_to: int = int(p.get("xp", 0))
		if gained > 0:
			level_ups.append({"uid": uid, "from": lvl_from, "to": lvl_to})
		fighters.append({
			"uid": uid,
			"name": display_name(p),
			"xp_gain": xp_gain,
			"lvl_from": lvl_from,
			"xp_from": xp_from,
			"lvl_to": lvl_to,
			"xp_to": xp_to,
		})
	save_game()
	roster_changed.emit()
	var result: Dictionary = {
		"won": won,
		"custard": total_custard,
		"xp": xp_gain,
		"level_ups": level_ups,
		"fighters": fighters,
		"trial_index": trial_index,
		"trial_passed": trial_passed,
		"first_clear": first_clear,
	}
	result.merge(goals_state.battle(self, won, summary, enemy_levels.size(), trial_index))
	return result

func team_units() -> Array:
	var out: Array = []
	for uid_v in team:
		var p: Dictionary = get_by_uid(int(uid_v))
		if not p.is_empty():
			out.append(p)
	return out

func is_in_team(uid: int) -> bool:
	for uid_v in team:
		if int(uid_v) == uid:
			return true
	return false

func team_add(uid: int) -> bool:
	if get_by_uid(uid).is_empty() or is_in_team(uid) or team.size() >= TEAM_SIZE:
		return false
	team.append(uid)
	save_game()
	team_changed.emit()
	return true

func team_remove(uid: int) -> bool:
	for i in range(team.size()):
		if int(team[i]) == uid:
			team.remove_at(i)
			save_game()
			team_changed.emit()
			return true
	return false

func team_move(uid: int, delta: int) -> bool:
	if delta == 0:
		return false
	var idx: int = -1
	for i in range(team.size()):
		if int(team[i]) == uid:
			idx = i
			break
	var target: int = idx + delta
	if idx == -1 or target < 0 or target >= team.size():
		return false
	team.remove_at(idx)
	team.insert(target, uid)
	save_game()
	team_changed.emit()
	return true

func can_release(uid: int) -> bool:
	if roster.size() <= 1 or is_in_team(uid) or is_favorite(uid):
		return false
	return not get_by_uid(uid).is_empty()

## What releasing gives back: every exp and custard spent on its levels + crystals by rarity.
func release_refund(p: Dictionary) -> Dictionary:
	return AfkRules.release_refund(p)

## Releases a pet (not in the team, not a favourite, not the last one); returns the refund that was
## added to the wallet, {} when refused.
func release(uid: int) -> Dictionary:
	if not can_release(uid):
		return {}
	for i in range(roster.size()):
		if int(roster[i]["uid"]) == uid:
			var refund: Dictionary = release_refund(roster[i])
			roster.remove_at(i)
			var old_lab: Array = lab_pair.duplicate()
			lab_pair = _normalize_lab_pair(lab_pair, roster)
			var got: Dictionary = grant(refund)
			save_game()
			roster_changed.emit()
			if lab_pair != old_lab:
				lab_pair_changed.emit()
			return got
	return {}

func set_lab_slot(slot: int, uid: int) -> bool:
	if (slot != 0 and slot != 1) or get_by_uid(uid).is_empty():
		return false
	if lab_pair.size() < 2:
		lab_pair = _normalize_lab_pair(lab_pair, roster)
	if int(lab_pair[1 - slot]) == uid:
		return false
	lab_pair[slot] = uid
	save_game()
	lab_pair_changed.emit()
	return true


func _pair_dist(a: Dictionary, b: Dictionary, mutagen: bool) -> Dictionary:
	var ae1: int = int(a["e1"])
	var ae2: int = int(a["e2"])
	var be1: int = int(b["e1"])
	var be2: int = int(b["e2"])
	var wild_ch: float = WILD_ELEMENT_CHANCE_MUTAGEN if mutagen else WILD_ELEMENT_CHANCE
	var e1_dist: Dictionary = {}
	e1_dist[ae1] = float(e1_dist.get(ae1, 0.0)) + 0.5
	e1_dist[ae2] = float(e1_dist.get(ae2, 0.0)) + 0.5
	var e2_dist: Dictionary = {}
	e2_dist[be1] = float(e2_dist.get(be1, 0.0)) + (1.0 - wild_ch) * 0.5
	e2_dist[be2] = float(e2_dist.get(be2, 0.0)) + (1.0 - wild_ch) * 0.5
	var n_el: int = ELEMENTS.size()
	for k in range(n_el):
		e2_dist[k] = float(e2_dist.get(k, 0.0)) + wild_ch / float(n_el)
	var pair_dist: Dictionary = {}
	for e1_k in e1_dist:
		var p1: float = float(e1_dist[e1_k])
		for e2_k in e2_dist:
			var pk: String = "%d_%d" % [mini(int(e1_k), int(e2_k)), maxi(int(e1_k), int(e2_k))]
			pair_dist[pk] = float(pair_dist.get(pk, 0.0)) + p1 * float(e2_dist[e2_k])
	return pair_dist


func _tier_dist(a: Dictionary, b: Dictionary, mutagen: bool) -> Dictionary:
	var base_t: int = clampi(
		int(floor((float(int(a["tier"])) + float(int(b["tier"]))) * 0.5)) + 1, 1, 4
	)
	var bump_ch: float = TIER_BUMP_CHANCE_MUTAGEN if mutagen else TIER_BUMP_CHANCE
	var tiers: Dictionary = {}
	if base_t < 4:
		tiers[base_t] = 1.0 - bump_ch
		tiers[base_t + 1] = bump_ch
	else:
		tiers[4] = 1.0
	return tiers


func breed_preview(a: Dictionary, b: Dictionary, mutagen: bool) -> Dictionary:
	var ae1: int = int(a["e1"])
	var ae2: int = int(a["e2"])
	var be1: int = int(b["e1"])
	var be2: int = int(b["e2"])
	var wild_ch: float = WILD_ELEMENT_CHANCE_MUTAGEN if mutagen else WILD_ELEMENT_CHANCE
	var pair_dist: Dictionary = _pair_dist(a, b, mutagen)
	var pairs: Array = []
	var seen_p: Dictionary = {}
	for e1_v in [ae1, ae2]:
		for e2_v in [be1, be2]:
			var lo: int = mini(int(e1_v), int(e2_v))
			var hi: int = maxi(int(e1_v), int(e2_v))
			var pk: String = "%d_%d" % [lo, hi]
			if not seen_p.has(pk):
				seen_p[pk] = true
				pairs.append([lo, hi])
	pairs.sort_custom(func(x: Array, y: Array) -> bool:
		return x[0] < y[0] if x[0] != y[0] else x[1] < y[1]
	)
	var tiers: Dictionary = _tier_dist(a, b, mutagen)
	var rarity: Dictionary = {1: 0.0, 2: 0.0, 3: 0.0, 4: 0.0, 5: 0.0}
	var vw: Array = _variant_weights(mutagen)
	var v_tot: float = 0.0
	for w_v in vw:
		v_tot += float(w_v)
	var pity_on: bool = pity_count >= PITY_EVERY - 1
	for t_k in tiers:
		var t_i: int = int(t_k)
		var p_t: float = float(tiers[t_k])
		var p_sup: float = 0.0
		for pk in pair_dist:
			if SUPREME_LEGENDS.has("%s_%d" % [pk, t_i]):
				p_sup += float(pair_dist[pk])
		rarity[5] = float(rarity[5]) + p_t * p_sup
		var p_non: float = p_t * (1.0 - p_sup)
		if pity_on:
			rarity[4] = float(rarity[4]) + p_non
		else:
			for v_i in range(vw.size()):
				var p_v: float = float(vw[v_i]) / v_tot
				var rw: Array = _rarity_weights(t_i, v_i, mutagen)
				var r_tot: float = float(int(rw[0]) + int(rw[1]) + int(rw[2]) + int(rw[3]))
				for r_i in range(4):
					rarity[r_i + 1] = float(rarity[r_i + 1]) + p_non * p_v * (float(rw[r_i]) / r_tot)
	var sup_key: String = ""
	var sup_req_tier: int = 0
	var best_score: float = -1.0
	for pair in pairs:
		var prefix: String = "%d_%d_" % [int(pair[0]), int(pair[1])]
		for sk_k in SUPREME_LEGENDS:
			if str(sk_k).begins_with(prefix):
				var req_t: int = int(str(sk_k).split("_")[2])
				var score: float = float(tiers.get(req_t, 0.0)) * 10.0 + float(
					pair_dist.get("%d_%d" % [int(pair[0]), int(pair[1])], 0.0)
				)
				if score > best_score:
					best_score = score
					sup_key = str(sk_k)
					sup_req_tier = req_t
	var hint: String = ""
	if sup_key != "":
		var sd: Dictionary = SUPREME_LEGENDS[sup_key]
		if float(tiers.get(sup_req_tier, 0.0)) > 0.0:
			hint = "Рецепт %s совпал!" % str(sd["name"])
		else:
			var roman: String = ["0", "I", "II", "III", "IV"][clampi(sup_req_tier, 0, 4)]
			hint = "До %s нужна %s ступень" % [str(sd["name"]), roman]
	return {
		"pairs": pairs,
		"pair_chances": pair_dist,
		"wild_chance": wild_ch,
		"tiers": tiers,
		"rarity": rarity,
		"supreme_key": sup_key,
		"supreme_chance": float(rarity[5]),
		"recipe_hint": hint,
		"pity_left": maxi(1, PITY_EVERY - pity_count),
	}


func legend_progress(key: String) -> Dictionary:
	if not SUPREME_LEGENDS.has(key):
		return {
			"key": key, "e_lo": -1, "e_hi": -1, "need_tier": 0,
			"owned": false, "best_tier": -1, "best_uid": -1,
			"has_lo": false, "has_hi": false,
		}
	var parts: PackedStringArray = key.split("_")
	var e_lo: int = mini(int(parts[0]), int(parts[1]))
	var e_hi: int = maxi(int(parts[0]), int(parts[1]))
	var need_tier: int = int(parts[2])
	var owned: bool = false
	var best_tier: int = -1
	var best_uid: int = -1
	var best_lvl: int = -1
	var has_lo: bool = false
	var has_hi: bool = false
	for p_v in roster:
		var p: Dictionary = p_v
		var pe1: int = int(p["e1"])
		var pe2: int = int(p["e2"])
		if pe1 == e_lo or pe2 == e_lo:
			has_lo = true
		if pe1 == e_hi or pe2 == e_hi:
			has_hi = true
		if supreme_key(p) == key:
			owned = true
		if mini(pe1, pe2) == e_lo and maxi(pe1, pe2) == e_hi:
			var t: int = int(p["tier"])
			var lvl: int = int(p["lvl"])
			var uid: int = int(p["uid"])
			var better: bool = (
				t > best_tier
				or (t == best_tier and (lvl > best_lvl or (lvl == best_lvl and uid < best_uid)))
			)
			if better:
				best_tier = t
				best_lvl = lvl
				best_uid = uid
	return {
		"key": key, "e_lo": e_lo, "e_hi": e_hi, "need_tier": need_tier,
		"owned": owned, "best_tier": best_tier, "best_uid": best_uid,
		"has_lo": has_lo, "has_hi": has_hi,
	}


func _bucket_better(a: Dictionary, b: Dictionary) -> bool:
	var la: int = int(a["lvl"])
	var lb: int = int(b["lvl"])
	if la != lb:
		return la > lb
	return int(a["uid"]) < int(b["uid"])


func _is_better_recipe_candidate(cand: Array, best: Array) -> bool:
	if best.is_empty():
		return true
	var eps: float = 0.000000001
	for i in range(2):
		var diff: float = float(cand[i]) - float(best[i])
		if absf(diff) > eps:
			return diff > 0.0
	var signs: Array = [1, 1, -1, -1]
	for i in range(4):
		var a_v: int = int(cand[i + 2])
		var b_v: int = int(best[i + 2])
		if a_v != b_v:
			return (a_v - b_v) * int(signs[i]) > 0
	return false


func recipe_parents(key: String, mutagen: bool = true) -> Array:
	var prog: Dictionary = legend_progress(key)
	if int(prog["e_lo"]) < 0 or roster.size() < 2:
		return []
	if not bool(prog["has_lo"]) or not bool(prog["has_hi"]):
		return []
	var e_lo: int = int(prog["e_lo"])
	var e_hi: int = int(prog["e_hi"])
	var need_tier: int = int(prog["need_tier"])
	var pair_key: String = "%d_%d" % [e_lo, e_hi]
	# Group creatures by (count(e_lo), count(e_hi), tier); at most 30 equivalence classes.
	# Within each class every creature gives identical _pair_dist and _tier_dist, so only
	# the top 2 (by level desc, uid asc) can ever be part of the optimal distinct pair.
	var buckets: Dictionary = {}
	for p_v in roster:
		var p: Dictionary = p_v
		var pe1: int = int(p["e1"])
		var pe2: int = int(p["e2"])
		var c_lo: int = (1 if pe1 == e_lo else 0) + (1 if pe2 == e_lo else 0)
		var c_hi: int = (1 if pe1 == e_hi else 0) + (1 if pe2 == e_hi else 0)
		var bk: int = (c_lo * 3 + c_hi) * 5 + int(p["tier"])
		if not buckets.has(bk):
			buckets[bk] = [p]
		else:
			var arr: Array = buckets[bk]
			if arr.size() == 1:
				if _bucket_better(p, arr[0]):
					arr.insert(0, p)
				else:
					arr.append(p)
			elif _bucket_better(p, arr[0]):
				arr[1] = arr[0]
				arr[0] = p
			elif _bucket_better(p, arr[1]):
				arr[1] = p
	var bkeys: Array = buckets.keys()
	var pair_cache: Dictionary = {}
	var tier_cache: Dictionary = {}
	var best: Array = []
	for ka_v in bkeys:
		var ka: int = int(ka_v)
		var a_esig: int = int(ka / 5)
		if a_esig == 0:
			continue
		var a_tier: int = ka % 5
		var ba: Array = buckets[ka]
		var rep_a: Dictionary = ba[0]
		for kb_v in bkeys:
			var kb: int = int(kb_v)
			var bb: Array = buckets[kb]
			if ka == kb and bb.size() < 2:
				continue
			var b_esig: int = int(kb / 5)
			var b_tier: int = kb % 5
			var rep_b: Dictionary = bb[1] if ka == kb else bb[0]
			var pk_c: int = a_esig * 9 + b_esig
			var p_pair: float
			if pair_cache.has(pk_c):
				p_pair = float(pair_cache[pk_c])
			else:
				p_pair = float(_pair_dist(rep_a, rep_b, mutagen).get(pair_key, 0.0))
				pair_cache[pk_c] = p_pair
			var tk_c: int = a_tier * 5 + b_tier
			var p_tier: float
			if tier_cache.has(tk_c):
				p_tier = float(tier_cache[tk_c])
			else:
				p_tier = float(_tier_dist(rep_a, rep_b, mutagen).get(need_tier, 0.0))
				tier_cache[tk_c] = p_tier
			var ua: int = int(rep_a["uid"])
			var ub: int = int(rep_b["uid"])
			if ka == kb and ub < ua:
				var tmp: int = ua
				ua = ub
				ub = tmp
			var cand: Array = [
				p_pair * p_tier, p_pair, a_tier + b_tier,
				int(rep_a["lvl"]) + int(rep_b["lvl"]), ua, ub,
			]
			if _is_better_recipe_candidate(cand, best):
				best = cand
	if best.is_empty():
		return []
	return [int(best[4]), int(best[5])]


func apply_recipe_to_lab(key: String) -> bool:
	var pair: Array = recipe_parents(key)
	if pair.size() < 2:
		return false
	lab_pair = [int(pair[0]), int(pair[1])]
	save_game()
	lab_pair_changed.emit()
	return true

func breed(a: Dictionary, b: Dictionary, mutagen: bool) -> Dictionary:
	var cost: int = breed_cost(mutagen)
	if custard < cost:
		return {}
	goals_state.use_dose(mutagen)
	custard -= cost
	var e1: int = int(a["e1"]) if randf() < 0.5 else int(a["e2"])
	var e2: int = int(b["e1"]) if randf() < 0.5 else int(b["e2"])
	var wild_ch: float = WILD_ELEMENT_CHANCE_MUTAGEN if mutagen else WILD_ELEMENT_CHANCE
	if randf() < wild_ch:
		e2 = randi() % ELEMENTS.size()
	var lo: int = mini(e1, e2)
	var hi: int = maxi(e1, e2)
	var tier: int = clampi(
		int(floor((float(int(a["tier"])) + float(int(b["tier"]))) * 0.5)) + 1, 1, 4
	)
	var bump_ch: float = TIER_BUMP_CHANCE_MUTAGEN if mutagen else TIER_BUMP_CHANCE
	if tier < 4 and randf() < bump_ch:
		tier += 1
	var sup_key: String = "%d_%d_%d" % [lo, hi, tier]
	var is_sup: bool = SUPREME_LEGENDS.has(sup_key)
	var v: int = _pick_variant(mutagen)
	var rar: int = 5 if is_sup else _pick_rarity(tier, v, mutagen)
	if not is_sup and pity_count >= PITY_EVERY - 1:
		rar = maxi(rar, 4)
	pity_count = 0 if rar >= 4 else pity_count + 1
	var genes: Array = []
	for k in range(5):
		var g_base: int = (
			int(a["genes"][k]) if randf() < 0.45
			else (int(b["genes"][k]) if randf() < 0.9 else randi_range(6, 31))
		)
		genes.append(clampi(g_base + randi_range(-2, 3), 0, 31))
	var muts: Array = _roll_muts(a, b, mutagen)
	var avg_lvl: int = int(floor((float(int(a["lvl"])) + float(int(b["lvl"]))) * 0.5))
	var child: Dictionary
	if is_sup:
		var sd: Dictionary = SUPREME_LEGENDS[sup_key]
		for dm in sd["default_muts"]:
			if not (dm in muts) and muts.size() < 2:
				muts.append(dm)
		child = {
			"uid": next_uid, "name": sd["name"], "e1": lo, "e2": hi, "tier": 4, "v": v,
			"rar": 5, "lvl": clampi(maxi(10, avg_lvl), 1, MAX_LVL), "xp": 0, "genes": genes,
			"fur": sd["fur"], "fur2": sd["fur2"], "hair": sd["hair"], "eye": sd["eye"],
			"skin": sd["skin"], "ant": sd["ant"], "hat": sd["hat"], "spooky": sd["spooky"],
			"tv": sd["tv"], "wings": sd["wings"], "ear_type": 2, "pat": 4, "art": sd["art"],
			"supreme": true, "muts": muts, "pass": roll_passives(5, sd["mega"]),
			"bio": sd["bio"], "show_art": false
		}
	else:
		var cfg: Dictionary = {
			"tier": tier, "v": v, "rar": rar,
			"lvl": clampi(maxi(6, avg_lvl - 1), 1, MAX_LVL), "genes": genes, "muts": muts,
		}
		child = _build_hybrid(next_uid, lo, hi, cfg)
	next_uid += 1
	bred += 1
	child["pet_day"] = ""
	roster.append(child)
	goals_state.record(self, "breed", {"mutagen": mutagen}, child)
	roster_changed.emit()
	return child

func make_wild(lvl: int, tier: int) -> Dictionary:
	var c_lvl: int = clampi(lvl, 1, MAX_LVL)
	var c_tier: int = clampi(tier, 0, 4)
	_wild_uid_seq -= 1
	var e1: int = randi() % ELEMENTS.size()
	var e2: int = randi() % ELEMENTS.size()
	var lo: int = mini(e1, e2)
	var hi: int = maxi(e1, e2)
	var v_cap: int = int(WILD_VARIANT_CAP[c_tier])
	var vw: Array = _variant_weights(false, false).slice(0, v_cap + 1)
	var v: int = _weighted_pick(vw)
	var rar: int = _weighted_pick(WILD_RARITY_WEIGHTS[c_tier]) + 1
	var g_rng: Array = WILD_GENE_RANGES[c_tier]
	var genes: Array = []
	for _k in range(5):
		genes.append(randi_range(int(g_rng[0]), int(g_rng[1])))
	var muts: Array = []
	var m_ch: float = float(WILD_MUT_CHANCE[c_tier])
	if randf() < m_ch:
		muts.append(str(MUTATIONS[randi() % MUTATIONS.size()]["id"]))
		if c_tier >= 3 and randf() < m_ch * 0.3:
			var pool: Array = []
			for m in MUTATIONS:
				if not (m["id"] in muts):
					pool.append(str(m["id"]))
			if not pool.is_empty():
				muts.append(pool[randi() % pool.size()])
	var cfg: Dictionary = {
		"tier": c_tier, "v": v, "rar": rar, "lvl": c_lvl, "genes": genes, "muts": muts,
	}
	return _build_hybrid(_wild_uid_seq, lo, hi, cfg)

func expected_tier(lvl: int) -> int:
	var tier: int = 0
	for th in WILD_TIER_THRESHOLDS:
		if lvl >= int(th):
			tier += 1
	return clampi(tier, 0, 4)

func generate_enemies(units: Array) -> Array:
	var avg_lvl: int = 12
	var team_tier: int = 0
	if not units.is_empty():
		var lvl_sum: float = 0.0
		var tier_sum: float = 0.0
		for u in units:
			lvl_sum += float(int(u.get("lvl", 12)))
			var ut: int = (
				4 if bool(u.get("supreme", false)) else clampi(int(u.get("tier", 0)), 0, 4)
			)
			tier_sum += float(ut)
		avg_lvl = clampi(int(round(lvl_sum / float(units.size()))), 1, MAX_LVL)
		team_tier = clampi(int(round(tier_sum / float(units.size()))), 0, 4)
	var curve_tier: int = expected_tier(avg_lvl)
	var base_tier: int = mini(team_tier, curve_tier)
	var out: Array = []
	var t_off: int = int(WILD_TIER_LVL_OFFSET[base_tier]) + WILD_LVL_OFFSET
	var d_min: int = maxi(-WILD_LVL_SPREAD, -WILD_LVL_SPREAD + t_off)
	var d_max: int = mini(WILD_LVL_SPREAD, WILD_LVL_SPREAD + t_off)
	for _i in range(WILD_ENEMY_COUNT):
		var delta: int = randi_range(d_min, d_max)
		var lv: int = clampi(avg_lvl + delta, 1, MAX_LVL)
		var en_tier: int = base_tier
		var roll: float = randf()
		if roll < WILD_ENEMY_TIER_DOWN_CH:
			if base_tier > 0:
				en_tier = base_tier - 1
		elif roll < WILD_ENEMY_TIER_DOWN_CH + WILD_ENEMY_TIER_UP_CH:
			if base_tier < curve_tier:
				en_tier = base_tier + 1
		out.append(make_wild(lv, en_tier))
	return out

func trial_unlocked(index: int) -> bool:
	if index < 0 or index >= TRIALS.size():
		return false
	if index == 0:
		return true
	return (index - 1) in trials_done

func trial_enemies(index: int) -> Array:
	if index < 0 or index >= TRIALS.size():
		return []
	var tr: Dictionary = TRIALS[index]
	var boss_lvl: int = int(tr["lvl"])
	var out: Array = []
	var esc_n: int = int(TRIAL_ESCORT_COUNTS[index])
	var esc_lvl: int = maxi(1, boss_lvl - TRIAL_ESCORT_LVL_DROP)
	var esc_tier: int = clampi(int(TRIAL_ESCORT_TIERS[index]), 0, 4)
	for _i in range(esc_n):
		out.append(make_wild(esc_lvl, esc_tier))
	var boss: Dictionary = make_supreme_demo(str(tr["key"]))
	boss["lvl"] = boss_lvl
	boss["boss"] = true
	out.append(boss)
	return out

func mutate_preview(p: Dictionary, lock_idx: int = -1) -> Dictionary:
	var muts: Array = p.get("muts", [])
	var can_afford: bool = currency(MUTATE_CURRENCY) >= MUTATE_COST
	if muts.size() < 2:
		return {
			"cost": MUTATE_COST, "currency": MUTATE_CURRENCY, "can_afford": can_afford,
			"mode": "add", "keep": "", "replace": [],
		}
	if lock_idx == 0 or lock_idx == 1:
		return {
			"cost": MUTATE_COST, "currency": MUTATE_CURRENCY, "can_afford": can_afford,
			"mode": "reroll_one", "keep": str(muts[lock_idx]),
			"replace": [str(muts[1 - lock_idx])],
		}
	var repl: Array = []
	for m_v in muts:
		repl.append(str(m_v))
	return {
		"cost": MUTATE_COST, "currency": MUTATE_CURRENCY, "can_afford": can_afford,
		"mode": "reroll_both", "keep": "", "replace": repl,
	}


func mutate_existing(p: Dictionary, lock_idx: int = -1) -> String:
	if p.is_empty() or currency(MUTATE_CURRENCY) < MUTATE_COST:
		return ""
	var cur: Array = p.get("muts", [])
	var pool: Array = []
	for m in MUTATIONS:
		var mid: String = str(m["id"])
		if not (mid in cur):
			pool.append(mid)
	if cur.size() < 2:
		if pool.is_empty():
			return ""
		_add_currency(MUTATE_CURRENCY, -MUTATE_COST)
		var picked: String = _pick_mut_id(pool)
		cur.append(picked)
		p["muts"] = cur
		goals_state.record(self, "mutate", {}, p)
		roster_changed.emit()
		return str(get_mut(picked).get("n", ""))
	if lock_idx == 0 or lock_idx == 1:
		if pool.is_empty():
			return ""
		_add_currency(MUTATE_CURRENCY, -MUTATE_COST)
		var kept: String = str(cur[lock_idx])
		var picked: String = _pick_mut_id(pool)
		p["muts"] = [kept, picked] if lock_idx == 0 else [picked, kept]
		goals_state.record(self, "mutate", {}, p)
		roster_changed.emit()
		return str(get_mut(picked).get("n", ""))
	var src: Array = pool.duplicate()
	if src.size() < 2:
		src.clear()
		for m in MUTATIONS:
			src.append(str(m["id"]))
	_add_currency(MUTATE_CURRENCY, -MUTATE_COST)
	var m1: String
	var m2: String
	if Season.featured_mutation(Season.current()) == "":
		src.shuffle()
		m1 = str(src[0])
		m2 = str(src[1])
	else:
		m1 = _pick_mut_id(src)
		src.erase(m1)
		m2 = _pick_mut_id(src)
	p["muts"] = [m1, m2]
	goals_state.record(self, "mutate", {}, p)
	roster_changed.emit()
	return str(get_mut(m1).get("n", ""))

## A Supreme Legend pet of `key` at level 1 (its default mutations fill up to two).
func _build_supreme(uid: int, key: String, genes: Array, muts: Array) -> Dictionary:
	var sd: Dictionary = SUPREME_LEGENDS[key]
	var parts: PackedStringArray = key.split("_")
	var all_muts: Array = muts.duplicate()
	for dm in sd["default_muts"]:
		if not (dm in all_muts) and all_muts.size() < 2:
			all_muts.append(dm)
	return {
		"uid": uid, "name": sd["name"], "e1": int(parts[0]), "e2": int(parts[1]), "tier": 4,
		"v": _pick_variant(false), "rar": 5, "lvl": 1, "xp": 0, "genes": genes.duplicate(),
		"fur": sd["fur"], "fur2": sd["fur2"], "hair": sd["hair"], "eye": sd["eye"],
		"skin": sd["skin"], "ant": sd["ant"], "hat": sd["hat"], "spooky": sd["spooky"],
		"tv": sd["tv"], "wings": sd["wings"], "ear_type": 2, "pat": 4, "art": sd["art"],
		"supreme": true, "muts": all_muts, "pass": roll_passives(5, sd["mega"]),
		"bio": sd["bio"], "show_art": false,
	}

func _all_mut_ids() -> Array:
	return MUTATIONS.map(func(m: Dictionary) -> String: return str(m["id"]))

func _build_hybrid(uid: int, lo: int, hi: int, cfg: Dictionary) -> Dictionary:
	var tier: int = clampi(int(cfg["tier"]), 0, 4)
	var v: int = clampi(int(cfg["v"]), 0, VARIANTS.size() - 1)
	var rar: int = clampi(int(cfg["rar"]), 1, 4)
	var lvl: int = clampi(int(cfg["lvl"]), 1, MAX_LVL)
	var ants := [
		"triangle", "dipstick", "curly", "circle", "loop", "arrow",
		"cross", "double", "star", "heart", "bolt", "moon", "crown", "twin"
	]
	var tvs := ["classic", "heart", "wave", "cracked_fire", "aurora"]
	var suffix: String = ["", "пуз", "пузик", "тубби", "прайм"][tier]
	var stem: String = ELEMENTS[lo]["head"] + "-" + ELEMENTS[hi]["mid"] + suffix
	var adj: String = VARIANTS[v]["adj"]
	var nm: String = (adj + stem if adj.ends_with("-") else adj + " " + stem) if adj != "" else stem
	var child: Dictionary = {
		"uid": uid, "name": nm, "e1": lo, "e2": hi, "tier": tier, "v": v,
		"rar": rar, "lvl": lvl, "xp": 0, "genes": cfg["genes"],
		"ant": ants[randi() % ants.size()], "hat": randf() < 0.18, "spooky": v in [3, 5],
		"tv": "cracked_red" if v == 5 else ("aurora" if v == 6 else tvs[randi() % tvs.size()]),
		"wings": "cosmic" if tier >= 3 else "none",
		"ear_type": randi() % 4, "pat": 1 + (randi() % 4), "art": "", "supreme": false,
		"muts": cfg["muts"], "pass": roll_passives(rar),
		"bio": "Гибрид ступени %d (%s + %s)." % [tier, ELEMENTS[lo]["n"], ELEMENTS[hi]["n"]],
		"show_art": false
	}
	child.merge(HybridPalette.palette(lo, hi, v))
	return child

func _variant_weights(mutagen: bool, seasonal: bool = true) -> Array:
	var w: Array = [42, 20, 14, 10, 5, 5, 4]
	if mutagen:
		w[3] += 8
		w[5] += 12
		w[6] += 12
	return Season.variant_weights(w, Season.current()) if seasonal else w

func _rarity_weights(tier: int, v: int, mutagen: bool) -> Array:
	var w: Array = [55, 33, 10, 2]
	if tier == 2:
		w = [24, 42, 26, 8]
	elif tier == 3:
		w = [6, 20, 48, 26]
	elif tier >= 4:
		w = [0, 8, 32, 60]
	if v >= 3:
		w[2] += 10
		w[3] += 12
	if mutagen:
		w[2] += 12
		w[3] += 18
	return w

func _weighted_pick(weights: Array) -> int:
	var tot: int = 0
	for w in weights:
		tot += int(w)
	if tot <= 0:
		return 0
	var r: int = randi() % tot
	for i in range(weights.size()):
		r -= int(weights[i])
		if r < 0:
			return i
	return weights.size() - 1

func _pick_variant(mutagen: bool) -> int:
	return _weighted_pick(_variant_weights(mutagen))

func _pick_rarity(tier: int, v: int, mutagen: bool) -> int:
	return _weighted_pick(_rarity_weights(tier, v, mutagen)) + 1

func _roll_muts(a: Dictionary, b: Dictionary, mutagen: bool) -> Array:
	var out := []
	var pm := []
	pm.append_array(a.get("muts", []))
	pm.append_array(b.get("muts", []))
	for m in pm:
		if not (m in out) and out.size() < 2 and randf() < (0.45 if mutagen else 0.25):
			out.append(m)
	if out.is_empty() and randf() < (0.78 if mutagen else 0.28):
		var all_ids: Array = []
		for m in MUTATIONS:
			all_ids.append(str(m["id"]))
		out.append(_pick_mut_id(all_ids))
	if out.size() == 1 and randf() < (0.35 if mutagen else 0.08):
		var pool := []
		for m in MUTATIONS:
			if not (m["id"] in out):
				pool.append(m["id"])
		if not pool.is_empty():
			out.append(_pick_mut_id(pool))
	return out


## One random mutation id: uniform outside the seasons (the same single randi() as before),
## the season's mutation weighs Season.MUTATION_WEIGHT during an event.
func _pick_mut_id(pool: Array) -> String:
	var season: String = Season.current()
	if Season.featured_mutation(season) == "":
		return str(pool[randi() % pool.size()])
	return str(pool[_weighted_pick(Season.mutation_weights(pool, season))])

func _normalize_lab_pair(raw_pair: Variant, roster_list: Array) -> Array:
	var uids: Array = []
	for p in roster_list:
		uids.append(int(p["uid"]))
	if uids.is_empty():
		return [0, 0]
	if uids.size() == 1:
		return [uids[0], 0]
	var s0: int = 0
	var s1: int = 0
	if raw_pair is Array and raw_pair.size() >= 2:
		s0 = int(raw_pair[0])
		s1 = int(raw_pair[1])
	if not (s0 in uids):
		s0 = uids[0]
		if s0 == s1:
			s0 = uids[1]
	if not (s1 in uids) or s1 == s0:
		for u in uids:
			if int(u) != s0:
				s1 = int(u)
				break
	return [s0, s1]

func _normalize_creature(p: Dictionary) -> Dictionary:
	var out: Dictionary = p.duplicate(true)
	var e1: int = clampi(int(out.get("e1", 0)), 0, ELEMENTS.size() - 1)
	var e2: int = clampi(int(out.get("e2", e1)), 0, ELEMENTS.size() - 1)
	var f_def: Dictionary = FOUNDERS[e1]

	out["uid"] = int(out.get("uid", 0))
	out["name"] = str(out.get("name", f_def["name"]))
	var norm_nick: String = _sanitize_nick(str(out.get("nick", "")))
	if norm_nick == str(out["name"]):
		norm_nick = ""
	out["nick"] = norm_nick
	out["e1"] = e1
	out["e2"] = e2
	out["tier"] = clampi(int(out.get("tier", 0)), 0, 4)
	out["v"] = clampi(int(out.get("v", 0)), 0, VARIANTS.size() - 1)
	out["rar"] = clampi(int(out.get("rar", 1)), 1, 5)
	out["lvl"] = clampi(int(out.get("lvl", 12)), 1, MAX_LVL)
	out["xp"] = 0 if out["lvl"] >= MAX_LVL else maxi(0, int(out.get("xp", 0)))
	out["pet_day"] = str(out.get("pet_day", ""))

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
	out["stars"] = AfkRules.stars_of(out)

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
	var raw_fav: Variant = out.get("fav", false)
	out["fav"] = raw_fav is bool and raw_fav
	return out

func _migrate_save(d: Dictionary) -> Dictionary:
	var out: Dictionary = d.duplicate(true)
	var ver: int = int(out.get("version", 0))

	var raw_roster = out.get("roster", [])
	var norm_roster: Array = []
	var valid_uids: Dictionary = {}
	var max_uid: int = 0
	if raw_roster is Array:
		for item in raw_roster:
			if item is Dictionary:
				var c: Dictionary = _normalize_creature(item)
				var e1: int = c["e1"]
				var e2: int = c["e2"]
				# Same-element offspring have tiers too; only tier 0 pure founders are exempt.
				if ver < 3 and not bool(c["supreme"]) and (int(c["tier"]) > 0 or e1 != e2):
					c.merge(HybridPalette.palette(mini(e1, e2), maxi(e1, e2), int(c["v"])), true)
				norm_roster.append(c)
				valid_uids[int(c["uid"])] = true
				if c["uid"] > max_uid:
					max_uid = c["uid"]
	out["roster"] = norm_roster

	var raw_team = out.get("team", [])
	var norm_team: Array = []
	if raw_team is Array:
		for uid_v in raw_team:
			var uid_i: int = int(uid_v)
			if valid_uids.has(uid_i) and not (uid_i in norm_team) and norm_team.size() < TEAM_SIZE:
				norm_team.append(uid_i)
	out["team"] = norm_team

	out["lab_pair"] = _normalize_lab_pair(out.get("lab_pair", []), norm_roster)

	var raw_trials = out.get("trials_done", [])
	var norm_trials: Array = []
	if raw_trials is Array:
		for ti_v in raw_trials:
			var ti: int = int(ti_v)
			if ti >= 0 and ti < TRIALS.size() and not (ti in norm_trials):
				norm_trials.append(ti)
	norm_trials.sort()
	out["trials_done"] = norm_trials

	out["pity_count"] = maxi(0, int(out.get("pity_count", 0)))
	out["custard"] = int(out.get("custard", 600))
	out["next_uid"] = maxi(max_uid + 1, int(out.get("next_uid", norm_roster.size() + 1)))
	out["wins"] = int(out.get("wins", 0))
	out["bred"] = int(out.get("bred", 0))
	out["night_mode"] = bool(out.get("night_mode", true))
	out["last_seen"] = maxi(0, int(out.get("last_seen", 0)))
	out["pending_custard"] = maxi(0, int(out.get("pending_custard", 0)))
	out["version"] = SAVE_VERSION
	return out

func save_game() -> void:
	var data := {
		"version": SAVE_VERSION, "afk_version": AFK_VERSION, "afk": afk.to_dict(),
		"custard": custard, "roster": roster, "team": team, "lab_pair": lab_pair,
		"trials_done": trials_done, "pity_count": pity_count,
		"next_uid": next_uid, "wins": wins, "bred": bred, "night_mode": night_mode,
		"last_seen": life_state.mark_seen(), "pending_custard": life_state.pending_custard,
		"goals": goals_state.to_dict(),
		"tutorial": {"step": tutorial_step},
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		new_game()
		# The first boot has no previous session, even if startup is interrupted.
		life_state.last_seen = 0
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	if not f:
		new_game()
		return
	var parsed = JSON.parse_string(f.get_as_text())
	# A save without "afk_version" is not an AFK save (the AFK version starts fresh).
	var bad_save: bool = (
		typeof(parsed) != TYPE_DICTIONARY
		or not parsed.has("afk_version")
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
	_suppress_signals = true
	custard = int(data["custard"])
	roster = data["roster"]
	team = data["team"]
	lab_pair = data["lab_pair"]
	trials_done = data["trials_done"]
	pity_count = int(data["pity_count"])
	next_uid = int(data["next_uid"])
	wins = int(data["wins"])
	bred = int(data["bred"])
	night_mode = bool(data["night_mode"])
	life_state.last_seen = int(data["last_seen"])
	life_state.pending_custard = int(data["pending_custard"])
	afk = AfkState.new()
	afk.from_dict(GoalsCodec.object(data.get("afk")))
	goals_state = GoalsState.new()
	goals_state.restore(data.get("goals", {}), roster)
	# A save without the key is an old player's save: no tutorial for them.
	var raw_tut: Variant = data.get("tutorial", {})
	var tut_step: int = TutorialSteps.DONE
	if raw_tut is Dictionary:
		var raw_step: Variant = (raw_tut as Dictionary).get("step", TutorialSteps.DONE)
		if raw_step is int or raw_step is float:
			tut_step = int(raw_step)
	tutorial_step = clampi(tut_step, 0, TutorialSteps.DONE)
	_suppress_signals = false
	_emit_all_currencies()
	roster_changed.emit()
	team_changed.emit()
	lab_pair_changed.emit()
	night_mode_changed.emit(night_mode)
	day_phase_changed.emit(day_phase)
	goals_changed.emit()
	tutorial_changed.emit()
	campaign_changed.emit()
	chest_changed.emit()
