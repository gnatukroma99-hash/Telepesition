class_name ColorMix
extends RefCounted
## Perceptual colour helpers in OKLab (stage 5). Hybrid palettes and tints never mix raw RGB,
## so red + green turn a warm yellow instead of brown.


## sRGB colour -> OKLab (x = L lightness 0..1, y = a green-red, z = b blue-yellow).
static func to_oklab(c: Color) -> Vector3:
	var lin: Color = c.srgb_to_linear()
	var l: float = 0.4122214708 * lin.r + 0.5363325363 * lin.g + 0.0514459929 * lin.b
	var m: float = 0.2119034982 * lin.r + 0.6806995451 * lin.g + 0.1073969566 * lin.b
	var s: float = 0.0883024619 * lin.r + 0.2817188376 * lin.g + 0.6299787005 * lin.b
	var lr: float = _cbrt(l)
	var mr: float = _cbrt(m)
	var sr: float = _cbrt(s)
	return Vector3(
		0.2104542553 * lr + 0.7936177850 * mr - 0.0040720468 * sr,
		1.9779984951 * lr - 2.4285922050 * mr + 0.4505937099 * sr,
		0.0259040371 * lr + 0.7827717662 * mr - 0.8086757660 * sr
	)


## OKLab -> sRGB colour, clamped to the displayable range.
static func from_oklab(lab: Vector3, alpha: float = 1.0) -> Color:
	var lr: float = lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z
	var mr: float = lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z
	var sr: float = lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z
	var l: float = lr * lr * lr
	var m: float = mr * mr * mr
	var s: float = sr * sr * sr
	var lin := Color(
		clampf(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, 0.0, 1.0),
		clampf(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s, 0.0, 1.0),
		clampf(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s, 0.0, 1.0),
		clampf(alpha, 0.0, 1.0)
	)
	return lin.linear_to_srgb()


## Perceptual blend of two colours (t = 0 -> a, t = 1 -> b); alpha blends linearly.
static func mix(a: Color, b: Color, t: float) -> Color:
	var lab: Vector3 = to_oklab(a).lerp(to_oklab(b), t)
	return from_oklab(lab, lerpf(a.a, b.a, t))


## Moves the lightness toward white by `amount` (0..1) and softens the chroma a little (pastel).
static func lighten(c: Color, amount: float) -> Color:
	var lab: Vector3 = to_oklab(c)
	var k: float = clampf(amount, 0.0, 1.0)
	lab.x = lerpf(lab.x, 1.0, k)
	lab.y *= 1.0 - 0.5 * k
	lab.z *= 1.0 - 0.5 * k
	return from_oklab(lab, c.a)


## Lowers the lightness by `amount` (0..1) and keeps the hue and most of the chroma.
static func darken(c: Color, amount: float) -> Color:
	var lab: Vector3 = to_oklab(c)
	var k: float = clampf(amount, 0.0, 1.0)
	lab.x *= 1.0 - k
	lab.y *= 1.0 - 0.25 * k
	lab.z *= 1.0 - 0.25 * k
	return from_oklab(lab, c.a)


## Chroma (colourfulness) of a colour in OKLab.
static func chroma(c: Color) -> float:
	var lab: Vector3 = to_oklab(c)
	return Vector2(lab.y, lab.z).length()


static func _cbrt(x: float) -> float:
	return signf(x) * pow(absf(x), 1.0 / 3.0)
