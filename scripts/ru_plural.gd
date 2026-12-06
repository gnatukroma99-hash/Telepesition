class_name RuPlural
extends RefCounted
## Russian plural forms for numbers in UI texts: pick(1, "ход", "хода", "ходов") -> "ход",
## pick(3, ...) -> "хода", pick(11, ...) -> "ходов", pick(21, ...) -> "ход".


static func pick(n: int, one: String, few: String, many: String) -> String:
	var a: int = absi(n) % 100
	if a >= 11 and a <= 14:
		return many
	var b: int = a % 10
	if b == 1:
		return one
	if b >= 2 and b <= 4:
		return few
	return many


## "3 дня", "1 день", "5 дней".
static func count(n: int, one: String, few: String, many: String) -> String:
	return "%d %s" % [n, pick(n, one, few, many)]
