class_name Painter
extends RefCounted
## Lienzo de pixel art con proyección isométrica 2:1 (casilla de 32x16 px).
## Todas las caras se resuelven por píxel con la proyección inversa: no quedan costuras.

const OUT := Color(0.16, 0.11, 0.17)
var img: Image
var ox := 0
var oy := 0
var rng := RandomNumberGenerator.new()

func _init(w: int, h: int, origin_x := 0, origin_y := 0) -> void:
	img = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	ox = origin_x
	oy = origin_y
	rng.seed = 7

static func shade(c: Color, k: float) -> Color:
	# las sombras viran a violeta y las luces a amarillo para una paleta cálida
	if k < 1.0:
		return Color(c.r * k, c.g * k, c.b * lerpf(k, 1.0, 0.22), c.a)
	return Color(minf(1, c.r * k + 0.02), minf(1, c.g * k + 0.01), minf(1, c.b * (k - 0.06)), c.a)

static func hash2(x: int, y: int) -> float:
	var n := (x * 374761393 + y * 668265263) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0

func px(x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height() or c.a <= 0.0:
		return
	img.set_pixel(x, y, c if c.a >= 1.0 else img.get_pixel(x, y).blend(c))

func rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in h:
		for i in w:
			px(x + i, y + j, c)

func line(x0: int, y0: int, x1: int, y1: int, c: Color, t := 1) -> void:
	var n := maxi(absi(x1 - x0), absi(y1 - y0))
	for i in n + 1:
		var f := float(i) / maxi(1, n)
		rect(roundi(lerpf(x0, x1, f)), roundi(lerpf(y0, y1, f)), t, t, c)

func ellipse(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(floori(cy - ry), ceili(cy + ry) + 1):
		for x in range(floori(cx - rx), ceili(cx + rx) + 1):
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				px(x, y, c)

## Volumen redondeado con tres tonos y borde texturado: copas de árbol, cabello, frutas.
func blob(cx: float, cy: float, rx: float, ry: float, c: Color, grain := 0.0) -> void:
	for y in range(floori(cy - ry), ceili(cy + ry) + 1):
		for x in range(floori(cx - rx), ceili(cx + rx) + 1):
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			var n := hash2(x, y)
			if dx * dx + dy * dy <= 1.0 - n * grain * 0.35:
				var l := -dx * 0.5 - dy * 0.8 + (n - 0.5) * grain
				px(x, y, shade(c, 1.22) if l > 0.42 else (c if l > -0.2 else shade(c, 0.74)))

func outline(c := OUT) -> void:
	var src := img.duplicate() as Image
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.5:
				continue
			if (x > 0 and src.get_pixel(x - 1, y).a > 0.5) or (x < w - 1 and src.get_pixel(x + 1, y).a > 0.5) \
				or (y > 0 and src.get_pixel(x, y - 1).a > 0.5) or (y < h - 1 and src.get_pixel(x, y + 1).a > 0.5):
				img.set_pixel(x, y, c)

# --- proyección isométrica -------------------------------------------------

func sx(x: float, y: float) -> float: return ox + (x - y) * 16.0
func sy(x: float, y: float, z := 0.0) -> float: return oy + (x + y) * 8.0 - z

func _paint(x0: int, x1: int, y0: int, y1: int, f: Callable) -> void:
	for j in range(maxi(0, y0), mini(img.get_height(), y1 + 1)):
		for i in range(maxi(0, x0), mini(img.get_width(), x1 + 1)):
			f.call(i, j)

## Cara horizontal. fill: Color o Callable(u_px, v_px) -> Color
func top(x0: float, x1: float, y0: float, y1: float, z: float, fill: Variant) -> void:
	_paint(floori(sx(x0, y1)), ceili(sx(x1, y0)), floori(sy(x0, y0, z)), ceili(sy(x1, y1, z)), func(i: int, j: int) -> void:
		var a := (i + 0.5 - ox) / 16.0
		var b := (j + 0.5 - oy + z) / 8.0
		var x := (a + b) / 2.0
		var y := (b - a) / 2.0
		if x >= x0 and x < x1 and y >= y0 and y < y1:
			px(i, j, fill if fill is Color else fill.call((x - x0) * 16.0, (y - y0) * 16.0)))

## Cara que mira abajo-izquierda (plano y = y1). u avanza con x; v sube desde z0.
func left(x0: float, x1: float, y1: float, z0: float, z1: float, fill: Variant) -> void:
	_paint(floori(sx(x0, y1)), ceili(sx(x1, y1)), floori(sy(x0, y1, z1)), ceili(sy(x1, y1, z0)), func(i: int, j: int) -> void:
		var x := (i + 0.5 - ox) / 16.0 + y1
		var z := (x + y1) * 8.0 - (j + 0.5 - oy)
		if x >= x0 and x < x1 and z >= z0 and z < z1:
			px(i, j, fill if fill is Color else fill.call((x - x0) * 16.0, z - z0)))

## Cara que mira abajo-derecha (plano x = x1). u avanza de y1 hacia y0 (izquierda a derecha en pantalla).
func right(y0: float, y1: float, x1: float, z0: float, z1: float, fill: Variant) -> void:
	_paint(floori(sx(x1, y1)), ceili(sx(x1, y0)), floori(sy(x1, y0, z1)), ceili(sy(x1, y1, z0)), func(i: int, j: int) -> void:
		var y := x1 - (i + 0.5 - ox) / 16.0
		var z := (x1 + y) * 8.0 - (j + 0.5 - oy)
		if y >= y0 and y < y1 and z >= z0 and z < z1:
			px(i, j, fill if fill is Color else fill.call((y1 - y) * 16.0, z - z0)))

## Plano inclinado entre (ya, za) y (yb, zb), extendido en x.
func slope(x0: float, x1: float, ya: float, za: float, yb: float, zb: float, fill: Variant) -> void:
	var m := (zb - za) / (yb - ya)
	var lo := minf(ya, yb)
	var hi := maxf(ya, yb)
	_paint(floori(sx(x0, hi)), ceili(sx(x1, lo)), floori(sy(x0, lo, maxf(za, zb))) - 1, ceili(sy(x1, hi, minf(za, zb))) + 1, func(i: int, j: int) -> void:
		var a := (i + 0.5 - ox)
		var y := ((j + 0.5 - oy) - a / 2.0 + za - m * ya) / (16.0 - m)
		var x := a / 16.0 + y
		if x >= x0 and x < x1 and y >= lo and y < hi:
			px(i, j, fill if fill is Color else fill.call((x - x0) * 16.0, (y - lo) * 16.0)))

func box(x: float, y: float, z: float, w: float, d: float, h: float, c: Color, topc := Color(0, 0, 0, 0)) -> void:
	left(x, x + w, y + d, z, z + h, c)
	right(y, y + d, x + w, z, z + h, shade(c, 0.76))
	top(x, x + w, y, y + d, z + h, topc if topc.a > 0 else shade(c, 1.18))

func cyl(cx: float, cy: float, z: float, r: float, h: float, c: Color, topc := Color(0, 0, 0, 0)) -> void:
	var rx := r * 16.0
	var ry := r * 8.0
	var x := sx(cx, cy)
	var y := sy(cx, cy, z)
	for i in range(floori(x - rx), ceili(x + rx)):
		var f := (i + 0.5 - x) / rx
		if absf(f) > 1.0: continue
		var e := sqrt(1.0 - f * f) * ry
		var k := 1.12 if f < -0.4 else (1.0 if f < 0.35 else 0.74)
		for j in range(roundi(y - h), roundi(y + e)):
			px(i, j, shade(c, k))
	ellipse(x, y - h, rx, ry, topc if topc.a > 0 else shade(c, 1.2))

func shadow(cx: float, cy: float, r: float) -> void:
	ellipse(sx(cx, cy), sy(cx, cy), r * 16.0, r * 8.0, Color(0.1, 0.08, 0.2, 0.28))

# --- tipografía de 5 px para letreros ---------------------------------------

const FONT := {
	"A": ["010", "101", "111", "101", "101"], "B": ["110", "101", "110", "101", "110"], "C": ["011", "100", "100", "100", "011"],
	"D": ["110", "101", "101", "101", "110"], "E": ["111", "100", "110", "100", "111"], "F": ["111", "100", "110", "100", "100"],
	"G": ["0111", "1000", "1011", "1001", "0111"], "H": ["101", "101", "111", "101", "101"], "I": ["1", "1", "1", "1", "1"],
	"J": ["001", "001", "001", "101", "010"], "K": ["101", "101", "110", "101", "101"], "L": ["100", "100", "100", "100", "111"],
	"M": ["10001", "11011", "10101", "10001", "10001"], "N": ["1001", "1101", "1011", "1001", "1001"], "O": ["0110", "1001", "1001", "1001", "0110"],
	"P": ["110", "101", "110", "100", "100"], "Q": ["0110", "1001", "1001", "1010", "0101"], "R": ["110", "101", "110", "101", "101"],
	"S": ["011", "100", "010", "001", "110"], "T": ["111", "010", "010", "010", "010"], "U": ["101", "101", "101", "101", "111"],
	"V": ["101", "101", "101", "101", "010"], "W": ["10001", "10001", "10101", "11011", "10001"], "X": ["101", "101", "010", "101", "101"],
	"Y": ["101", "101", "010", "010", "010"], "Z": ["111", "001", "010", "100", "111"], " ": ["00", "00", "00", "00", "00"],
	"$": ["011", "110", "010", "011", "110"], "-": ["00", "00", "11", "00", "00"], "+": ["000", "010", "111", "010", "000"]}

static func text_width(t: String) -> int:
	var w := 0
	for ch in t: w += (FONT.get(ch, FONT[" "])[0] as String).length() + 1
	return w - 1

static func text_bit(t: String, u: int, v: int) -> bool:
	if v < 0 or v > 4 or u < 0: return false
	for ch in t:
		var g: Array = FONT.get(ch, FONT[" "])
		var w: int = g[0].length()
		if u < w: return g[4 - v][u] == "1"
		u -= w + 1
		if u < 0: return false
	return false

func text(t: String, x: int, y: int, c: Color) -> void:
	for v in 5:
		for u in text_width(t):
			if text_bit(t, u, v): px(x + u, y + 4 - v, c)
