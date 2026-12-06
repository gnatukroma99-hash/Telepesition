class_name GoalsCodec
extends RefCounted
## Defensive readers for the optional goals save block.


static func number(value: Variant, fallback: int = 0) -> int:
	if value is int:
		return maxi(0, value)
	if value is float and is_finite(value):
		return maxi(0, int(value))
	if value is String and value.is_valid_int():
		return maxi(0, int(value))
	return fallback


static func object(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


static func array(value: Variant) -> Array:
	return value if value is Array else []


static func flag(value: Variant) -> bool:
	return value == true if value is bool else false


static func day(value: Variant) -> String:
	if not value is String or value.length() != 10:
		return ""
	var parts: PackedStringArray = value.split("-")
	if parts.size() != 3 or parts[0].length() != 4 or parts[1].length() != 2 or parts[2].length() != 2:
		return ""
	for part in parts:
		if not part.is_valid_int():
			return ""
	var year: int = int(parts[0])
	var month: int = int(parts[1])
	var date: int = int(parts[2])
	if year < 1 or month < 1 or month > 12:
		return ""
	var leap: bool = year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
	var days: Array[int] = [31, 29 if leap else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	return value if date >= 1 and date <= days[month - 1] else ""
