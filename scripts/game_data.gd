# gdlint: disable=max-public-methods,max-file-lines
extends Node

signal creature_leveled_up(uid: int, new_lvl: int)
signal creature_ascended(uid: int, stars: int)
signal custard_changed(value: int)
signal roster_changed
signal team_changed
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
## «Мутировать» costs crystals in the AFK version (custard pays for levels).
const MUTATE_COST := 30
const MUTATE_CURRENCY: String = "crystal"
const NICK_MAX: int = 16
const SORT_KEYS: Array = ["rarity", "level", "new"]
## AFK new game team: founders of these elements (Тинки-Винки, По, Дипси).
const START_FOUNDERS: Array[int] = [9, 0, 2]

## Wild pets (make_wild: shots, previews and tests): rarity, genes, mutations, colours by tier.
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
## The Valley chest's red dot: this many minutes of loot (or a full chest).
const VALLEY_CHEST_DOT_MIN: float = 60.0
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
var next_uid: int = 1
var wins: int = 0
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
## First-launch tutorial progress (TutorialSteps.DONE = finished or skipped; old saves = DONE).
var tutorial_step: int = TutorialSteps.DONE
var _suppress_signals: bool = false
var _wild_uid_seq: int = -1000
## (stage, power) of the last campaign_enemy_power() build.
var _enemy_power_cache: Vector2i = Vector2i(-1, 0)
var _re_nick_bad: RegEx = null
var _re_nick_ws: RegEx = null

func _ready() -> void:
	randomize()
	load_game()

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

# --- AFK-2: stars by ascension (AscendRules) ---

## Pets that ascension never uses: the team and the favourites (uids).
func ascend_blocked() -> Array:
	var out: Array = team.duplicate()
	for p: Dictionary in roster:
		if bool(p.get("fav", false)) and not int(p["uid"]) in out:
			out.append(int(p["uid"]))
	return out

## {"material": m, "fodder": f} for the pet's next star; {} at its highest star or unknown uid.
func ascend_cost(uid: int) -> Dictionary:
	var p: Dictionary = get_by_uid(uid)
	return {} if p.is_empty() else AscendRules.next_cost(p)

## Pets that may feed the next star, cheapest first (never the team or favourites):
## {"material": Array[Dictionary], "fodder": Array[Dictionary]}; a pet may be in both lists.
func ascend_candidates(uid: int) -> Dictionary:
	var p: Dictionary = get_by_uid(uid)
	if p.is_empty():
		return {"material": [], "fodder": []}
	return AscendRules.candidates(p, roster, ascend_blocked())

## «Вознести лучшего»: the cheapest full pick {"material": uids, "fodder": uids}; {} = not enough.
func ascend_auto_pick(uid: int) -> Dictionary:
	var p: Dictionary = get_by_uid(uid)
	return {} if p.is_empty() else AscendRules.auto_pick(p, roster, ascend_blocked())

func can_ascend(uid: int, material: Array, fodder: Array) -> bool:
	var p: Dictionary = get_by_uid(uid)
	if p.is_empty():
		return false
	return AscendRules.is_valid_pick(p, material, fodder, roster, ascend_blocked())

## Gives the pet its next star, using up the material and fodder pets (uids); their levels come
## back to the wallet. Returns {"stars", "cap", "cap_before", "refund" (added), "used" (the pets
## that are gone)}; {} when the pick is not valid. Emits creature_ascended and roster_changed.
func ascend(uid: int, material: Array, fodder: Array) -> Dictionary:
	if not can_ascend(uid, material, fodder):
		return {}
	var p: Dictionary = get_by_uid(uid)
	var used_uids: Array = material + fodder
	var used: Array[Dictionary] = []
	for q: Dictionary in roster:
		if int(q["uid"]) in used_uids:
			used.append(q)
	roster = roster.filter(func(q: Dictionary) -> bool: return not int(q["uid"]) in used_uids)
	var cap_before: int = level_cap(p)
	p["stars"] = AfkRules.stars_of(p) + 1
	var got: Dictionary = grant(AscendRules.refund_of(used))
	goals_state.record(self, "ascend", {"stars": int(p["stars"])}, p)
	save_game()
	creature_ascended.emit(uid, int(p["stars"]))
	roster_changed.emit()
	return {
		"stars": int(p["stars"]), "cap": level_cap(p), "cap_before": cap_before, "refund": got,
		"used": used,
	}

## «Вознести лучшего»: one star with the cheapest pick (ascend_auto_pick); {} = not enough pets.
func ascend_best(uid: int) -> Dictionary:
	var pick: Dictionary = ascend_auto_pick(uid)
	if pick.is_empty():
		return {}
	return ascend(uid, pick["material"], pick["fodder"])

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
			"tier": r, "v": _pick_variant(), "rar": r, "lvl": 1, "genes": genes, "muts": muts,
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
## The global RNG is seeded for the build and then continues from a value drawn before it, so the
## rest of the game stays as random (and tests as reproducible) as without this call.
func build_enemy(spec: Dictionary) -> Dictionary:
	var resume: int = randi()
	seed(int(spec.get("seed", 0)))
	_wild_uid_seq -= 1
	var p: Dictionary
	var sup: String = str(spec.get("sup", ""))
	if sup != "" and SUPREME_LEGENDS.has(sup):
		p = _build_supreme(_wild_uid_seq, sup, spec["genes"], spec["muts"], int(spec["v"]))
	else:
		var cfg: Dictionary = {
			"tier": spec["tier"], "v": spec["v"], "rar": spec["rar"], "lvl": spec["lvl"],
			"genes": spec["genes"], "muts": spec["muts"],
		}
		p = _build_hybrid(_wild_uid_seq, int(spec["e1"]), int(spec["e2"]), cfg)
	seed(resume)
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
	result.merge(goals_state.battle(self, won, summary, CampaignRules.ENEMY_COUNT))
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

# --- AFK-3: red dots of the Valley buildings and the nav buttons ---

## The next Поход stage's enemy power (built once per stage: building enemies is not free).
func campaign_enemy_power() -> int:
	var s: int = campaign_next()
	if _enemy_power_cache.x != s:
		var total: int = 0
		for e: Dictionary in campaign_enemies(s):
			total += power(e)
		_enemy_power_cache = Vector2i(s, total)
	return _enemy_power_cache.y

## {"home": a team pet can take a level or a star now, "summon": scrolls for a summon, "campaign":
## the team is at least as strong as the next stage, "chest": an hour of loot or more waits,
## "goals": a reward to claim} -> bool. The nav's «Поход» lights for "campaign" or "chest".
func valley_badges() -> Dictionary:
	var home: bool = false
	for p: Dictionary in team_units():
		if affordable_levels(p, 1) > 0 or not ascend_auto_pick(int(p["uid"])).is_empty():
			home = true
			break
	var chest: Dictionary = chest_pending()
	var chest_min: float = float(chest.get("minutes", 0.0))
	return {
		"home": home,
		"summon": can_summon("normal", 1) or can_summon("star", 1),
		"campaign": not campaign_done() and team_power() >= campaign_enemy_power(),
		"chest": bool(chest.get("full", false)) or chest_min >= VALLEY_CHEST_DOT_MIN,
		"goals": claimable_count() > 0,
	}

## AFK start: three founders at level 1 in the team (Тинки-Винки, По, Дипси), the starting wallet,
## an hour of loot in the chest and the tutorial from its first step.
func new_game() -> void:
	_suppress_signals = true
	afk.start_new()
	custard = int(AfkRules.START_WALLET["custard"])
	roster.clear()
	team.clear()
	next_uid = 1
	wins = 0
	for e in START_FOUNDERS:
		var f: Dictionary = make_founder_instance(FOUNDERS[e])
		f["lvl"] = 1
		f["stars"] = AfkRules.start_stars(int(f["rar"]))
		roster.append(f)
	for p: Dictionary in roster:
		team.append(int(p["uid"]))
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

func pet(uid: int) -> int:
	var p: Dictionary = get_by_uid(uid)
	var lvl_cost: int = AfkRules.exp_cost(int(p.get("lvl", 1)))
	var got: int = life_state.pet(p, lvl_cost, _grant_pet_exp, save_game)
	if not p.is_empty():
		goals_state.record(self, "pet")
	return got

func _grant_pet_exp(_p: Dictionary, amount: int) -> void:
	_add_currency("exp", amount)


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
			var got: Dictionary = grant(refund)
			save_game()
			roster_changed.emit()
			return got
	return {}

func make_wild(lvl: int, tier: int) -> Dictionary:
	var c_lvl: int = clampi(lvl, 1, MAX_LVL)
	var c_tier: int = clampi(tier, 0, 4)
	_wild_uid_seq -= 1
	var e1: int = randi() % ELEMENTS.size()
	var e2: int = randi() % ELEMENTS.size()
	var lo: int = mini(e1, e2)
	var hi: int = maxi(e1, e2)
	var v_cap: int = int(WILD_VARIANT_CAP[c_tier])
	var vw: Array = _variant_weights(false).slice(0, v_cap + 1)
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

## A Supreme Legend pet of `key` at level 1 (its default mutations fill up to two); colour `v`
## (-1 = a seasonal random colour, as for a summon).
func _build_supreme(uid: int, key: String, genes: Array, muts: Array, v: int = -1) -> Dictionary:
	var sd: Dictionary = SUPREME_LEGENDS[key]
	var parts: PackedStringArray = key.split("_")
	var all_muts: Array = muts.duplicate()
	for dm in sd["default_muts"]:
		if not (dm in all_muts) and all_muts.size() < 2:
			all_muts.append(dm)
	return {
		"uid": uid, "name": sd["name"], "e1": int(parts[0]), "e2": int(parts[1]), "tier": 4,
		"v": _pick_variant() if v < 0 else v, "rar": 5, "lvl": 1, "xp": 0, "genes": genes.duplicate(),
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

## Colour weights of a new pet (the season raises its colour); wild pets use them unseasoned.
func _variant_weights(seasonal: bool = true) -> Array:
	var w: Array = [42, 20, 14, 10, 5, 5, 4]
	return Season.variant_weights(w, Season.current()) if seasonal else w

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

func _pick_variant() -> int:
	return _weighted_pick(_variant_weights())

func _pick_mut_id(pool: Array) -> String:
	var season: String = Season.current()
	if Season.featured_mutation(season) == "":
		return str(pool[randi() % pool.size()])
	return str(pool[_weighted_pick(Season.mutation_weights(pool, season))])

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
	# Keys of the main game's breeding and trials are not part of the AFK save.
	for gone in ["lab_pair", "trials_done", "pity_count", "bred", "pending_custard"]:
		out.erase(gone)

	out["custard"] = int(out.get("custard", 600))
	out["next_uid"] = maxi(max_uid + 1, int(out.get("next_uid", norm_roster.size() + 1)))
	out["wins"] = int(out.get("wins", 0))
	out["night_mode"] = bool(out.get("night_mode", true))
	out["last_seen"] = maxi(0, int(out.get("last_seen", 0)))
	out["version"] = SAVE_VERSION
	return out

func save_game() -> void:
	var data := {
		"version": SAVE_VERSION, "afk_version": AFK_VERSION, "afk": afk.to_dict(),
		"custard": custard, "roster": roster, "team": team,
		"next_uid": next_uid, "wins": wins, "night_mode": night_mode,
		"last_seen": life_state.mark_seen(),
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
	next_uid = int(data["next_uid"])
	wins = int(data["wins"])
	night_mode = bool(data["night_mode"])
	life_state.last_seen = int(data["last_seen"])
	# A fresh block keeps the clocks (tests and smokes replace them).
	var clock: Callable = afk.read_unix
	var day: Callable = afk.read_day
	afk = AfkState.new()
	afk.read_unix = clock
	afk.read_day = day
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
	night_mode_changed.emit(night_mode)
	day_phase_changed.emit(day_phase)
	goals_changed.emit()
	tutorial_changed.emit()
	campaign_changed.emit()
	chest_changed.emit()
