class_name Painter
extends RefCounted
## Lienzo con proyección isométrica 2:1 (casilla de 32x16 unidades) y resolución S veces mayor.
## Todas las caras se resuelven por píxel con la proyección inversa: no quedan costuras.
## Con gb activo guarda además la posición 3D de cada píxel para calcular después luz, sombras y oclusión.

const OUT := Color(0.16, 0.11, 0.17)
static var S := 1 ## píxeles reales por unidad
static var gb := false
static var _nz: FastNoiseLite
var img: Image
var buf := PackedFloat32Array() ## x, y, z, orientación (0 izq., 1 der., 2 arriba, 3 curva)
var iw := 0
var ih := 0
var ox := 0
var oy := 0
var dep := 1.0 ## x+y del plano donde caen los trazos 2D
var rng := RandomNumberGenerator.new()

func _init(w: int, h: int, origin_x := 0, origin_y := 0) -> void:
	iw = w * S
	ih = h * S
	img = Image.create_empty(iw, ih, false, Image.FORMAT_RGBA8)
	ox = origin_x
	oy = origin_y
	rng.seed = 7
	if gb:
		buf.resize(iw * ih * 4)
		buf.fill(-1000.0)

static func shade(c: Color, k: float) -> Color:
	# las sombras viran a azul y las luces a amarillo, como bajo el sol
	if k < 1.0:
		return Color(c.r * k, c.g * k, c.b * lerpf(k, 1.0, 0.16), c.a)
	return Color(minf(1, c.r * k + 0.01), minf(1, c.g * k + 0.005), minf(1, c.b * (k - 0.03)), c.a)

static func hash2(x: int, y: int) -> float:
	var n := (x * 374761393 + y * 668265263) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0

## Ruido suave entre -1 y 1.
static func nz(x: float, y: float) -> float:
	if _nz == null:
		_nz = FastNoiseLite.new()
		_nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_nz.frequency = 1.0
		_nz.fractal_octaves = 3
	return _nz.get_noise_2d(x, y)

func _dot(i: int, j: int, c: Color, x: float, y: float, z: float, n: float) -> void:
	if i < 0 or j < 0 or i >= iw or j >= ih or c.a <= 0.0: return
	img.set_pixel(i, j, c if c.a >= 1.0 else img.get_pixel(i, j).blend(c))
	if gb and c.a > 0.6:
		var k := (j * iw + i) * 4
		buf[k] = x
		buf[k + 1] = y
		buf[k + 2] = z
		buf[k + 3] = n

## Trazo plano: se pega a la superficie que ya hay debajo o al plano de profundidad dep.
func _flat(i: int, j: int, c: Color, bulge := 0.0) -> void:
	if i < 0 or j < 0 or i >= iw or j >= ih or c.a <= 0.0: return
	if gb and c.a > 0.6 and (bulge > 0.0 or buf[(j * iw + i) * 4] < -900.0):
		var a := ((i + 0.5) / S - ox) / 16.0
		var b := dep + bulge
		_dot(i, j, c, (a + b) / 2.0, (b - a) / 2.0, oy + b * 8.0 - (j + 0.5) / S, 3.0)
	else: img.set_pixel(i, j, c if c.a >= 1.0 else img.get_pixel(i, j).blend(c))

func px(x: float, y: float, c: Color) -> void: rect(x, y, 1, 1, c)

func rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	for j in range(roundi(y * S), roundi((y + h) * S)):
		for i in range(roundi(x * S), roundi((x + w) * S)): _flat(i, j, c)

## Borra un disco (radios de bicicleta, engranajes).
func hole(cx: float, cy: float, rx: float, ry: float) -> void:
	for j in range(floori((cy - ry) * S), ceili((cy + ry) * S)):
		for i in range(floori((cx - rx) * S), ceili((cx + rx) * S)):
			if pow(((i + 0.5) / S - cx) / rx, 2) + pow(((j + 0.5) / S - cy) / ry, 2) <= 1.0 and i >= 0 and j >= 0 and i < iw and j < ih:
				img.set_pixel(i, j, Color(0, 0, 0, 0))
				if gb: buf[(j * iw + i) * 4] = -1000.0

func line(x0: float, y0: float, x1: float, y1: float, c: Color, t := 1.0) -> void:
	var n := int(maxf(absf(x1 - x0), absf(y1 - y0)) * S * (1.0 if t <= 2 else 0.5))
	var r := maxf(0.25, t / 2.0)
	for i in n + 1:
		var f := float(i) / maxi(1, n)
		ellipse(lerpf(x0, x1, f) + 0.5, lerpf(y0, y1, f) + 0.5, r, r, c)

func ellipse(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for j in range(floori((cy - ry) * S), ceili((cy + ry) * S) + 1):
		for i in range(floori((cx - rx) * S), ceili((cx + rx) * S) + 1):
			var dx := ((i + 0.5) / S - cx) / rx
			var dy := ((j + 0.5) / S - cy) / ry
			if dx * dx + dy * dy <= 1.0: _flat(i, j, c)

## Volumen redondeado con sombreado continuo y borde irregular: follaje, frutas, sacos.
func blob(cx: float, cy: float, rx: float, ry: float, c: Color, grain := 0.0) -> void:
	for j in range(floori((cy - ry) * S), ceili((cy + ry) * S) + 1):
		for i in range(floori((cx - rx) * S), ceili((cx + rx) * S) + 1):
			var x := (i + 0.5) / S
			var y := (j + 0.5) / S
			var dx := (x - cx) / rx
			var dy := (y - cy) / ry
			var d := dx * dx + dy * dy
			var n := nz(x * 0.45, y * 0.45)
			if d > 1.0 + n * grain * 0.7: continue
			var h := sqrt(maxf(0.0, 1.0 - d))
			var l := -dx * 0.42 - dy * 0.55 + h * 0.45
			var k := 0.78 + l * 0.45 + n * grain * 0.35 + (hash2(i, j) - 0.5) * grain * 0.22
			_flat(i, j, shade(c, clampf(k, 0.4, 1.35)), h * rx / 16.0)

func outline(_c := OUT) -> void: pass # el volumen lo da la luz, no un contorno

# --- proyección isométrica -------------------------------------------------

func sx(x: float, y: float) -> float: return ox + (x - y) * 16.0
func sy(x: float, y: float, z := 0.0) -> float: return oy + (x + y) * 8.0 - z

func _span(x0: float, x1: float, y0: float, y1: float) -> Array[int]:
	return [maxi(0, floori(x0 * S)), mini(iw, ceili(x1 * S) + 1), maxi(0, floori(y0 * S)), mini(ih, ceili(y1 * S) + 1)]

## Material de un color liso: veta en maderas, cepillado en metal y grano leve en lo demás.
static func material(c: Color, k := 1.0) -> Callable:
	var wood := c.h > 0.03 and c.h < 0.1 and c.s > 0.4 and c.v < 0.75
	var metal := c.s < 0.14 and c.v > 0.4 and c.v < 0.8
	return func(u: float, v: float) -> Color:
		var m := k
		if wood: m *= 1.0 + nz(u * 0.05 + 3.0, v * 0.9) * 0.16 + nz(u * 0.02, v * 0.25) * 0.1
		elif metal: m *= 1.0 + nz(u * 0.6, v * 0.04) * 0.1
		else: m *= 1.0 + nz(u * 0.12, v * 0.12) * 0.05 + (hash2(int(u * 4), int(v * 4)) - 0.5) * 0.025
		return shade(c, m)

static func _fill(f: Variant) -> Callable:
	return f if f is Callable else material(f)

## Cara horizontal. fill: Color o Callable(u, v) -> Color, con u y v en unidades con decimales
func top(x0: float, x1: float, y0: float, y1: float, z: float, fill: Variant) -> void:
	var f := _fill(fill)
	var r := _span(sx(x0, y1), sx(x1, y0), sy(x0, y0, z), sy(x1, y1, z))
	for j in range(r[2], r[3]):
		var b := ((j + 0.5) / S - oy + z) / 8.0
		for i in range(r[0], r[1]):
			var a := ((i + 0.5) / S - ox) / 16.0
			var x := (a + b) / 2.0
			var y := (b - a) / 2.0
			if x >= x0 and x < x1 and y >= y0 and y < y1: _dot(i, j, f.call((x - x0) * 16.0, (y - y0) * 16.0), x, y, z, 2.0)

## Cara que mira abajo-izquierda (plano y = y1). u avanza con x; v sube desde z0.
func left(x0: float, x1: float, y1: float, z0: float, z1: float, fill: Variant) -> void:
	var f := _fill(fill)
	var r := _span(sx(x0, y1), sx(x1, y1), sy(x0, y1, z1), sy(x1, y1, z0))
	for i in range(r[0], r[1]):
		var x := ((i + 0.5) / S - ox) / 16.0 + y1
		if x < x0 or x >= x1: continue
		for j in range(r[2], r[3]):
			var z := (x + y1) * 8.0 - ((j + 0.5) / S - oy)
			if z >= z0 and z < z1: _dot(i, j, f.call((x - x0) * 16.0, z - z0), x, y1, z, 0.0)

## Cara que mira abajo-derecha (plano x = x1). u avanza de y1 hacia y0 (izquierda a derecha en pantalla).
func right(y0: float, y1: float, x1: float, z0: float, z1: float, fill: Variant) -> void:
	var f := _fill(fill)
	var r := _span(sx(x1, y1), sx(x1, y0), sy(x1, y0, z1), sy(x1, y1, z0))
	for i in range(r[0], r[1]):
		var y := x1 - ((i + 0.5) / S - ox) / 16.0
		if y < y0 or y >= y1: continue
		for j in range(r[2], r[3]):
			var z := (x1 + y) * 8.0 - ((j + 0.5) / S - oy)
			if z >= z0 and z < z1: _dot(i, j, f.call((y1 - y) * 16.0, z - z0), x1, y, z, 1.0)

## Plano inclinado entre (ya, za) y (yb, zb), extendido en x.
func slope(x0: float, x1: float, ya: float, za: float, yb: float, zb: float, fill: Variant) -> void:
	var f := _fill(fill)
	var m := (zb - za) / (yb - ya)
	var lo := minf(ya, yb)
	var hi := maxf(ya, yb)
	var r := _span(sx(x0, hi), sx(x1, lo), sy(x0, lo, maxf(za, zb)) - 1, sy(x1, hi, minf(za, zb)) + 1)
	for j in range(r[2], r[3]):
		for i in range(r[0], r[1]):
			var a := (i + 0.5) / S - ox
			var y := ((j + 0.5) / S - oy - a / 2.0 + za - m * ya) / (16.0 - m)
			var x := a / 16.0 + y
			if x >= x0 and x < x1 and y >= lo and y < hi: _dot(i, j, f.call((x - x0) * 16.0, (y - lo) * 16.0), x, y, za + m * (y - ya), 2.0)

## Caja con aristas matadas: un filo de luz separa las caras.
func box(x: float, y: float, z: float, w: float, d: float, h: float, c: Color, topc := Color(0, 0, 0, 0)) -> void:
	var a := material(c)
	var b := material(c, 0.74)
	var t := material(topc if topc.a > 0 else shade(c, 1.12))
	var U := w * 16.0
	var V := d * 16.0
	if c.a < 1.0:
		left(x, x + w, y + d, z, z + h, func(u: float, v: float) -> Color: return _glass(c, u, v, h, 1.0))
		right(y, y + d, x + w, z, z + h, func(u: float, v: float) -> Color: return _glass(c, u, v, h, 0.8))
		top(x, x + w, y, y + d, z + h, Color(c, c.a * 0.7))
		return
	left(x, x + w, y + d, z, z + h, func(u: float, v: float) -> Color:
		var q: Color = a.call(u, v)
		return shade(q, 1.22) if h - v < 0.5 else shade(q, 0.93 + 0.09 * v / h))
	right(y, y + d, x + w, z, z + h, func(u: float, v: float) -> Color:
		var q: Color = b.call(u, v)
		return shade(q, 1.3) if u < 0.5 or h - v < 0.5 else shade(q, 0.92 + 0.1 * v / h))
	top(x, x + w, y, y + d, z + h, func(u: float, v: float) -> Color:
		var q: Color = t.call(u, v)
		return shade(q, 1.12) if U - u < 0.6 or V - v < 0.6 else q)

static func _glass(c: Color, u: float, v: float, h: float, k: float) -> Color:
	var g := smoothstep(0.0, 1.0, absf(fposmod(u * 0.6 + v, 26.0) - 13.0) / 4.0)
	return Color(shade(c, k * (0.85 + 0.25 * v / h)).lerp(Color(1, 1, 1), 0.35 * (1.0 - g)), c.a)

func cyl(cx: float, cy: float, z: float, r: float, h: float, c: Color, topc := Color(0, 0, 0, 0)) -> void:
	var rx := r * 16.0
	var ry := r * 8.0
	var x := sx(cx, cy)
	var y := sy(cx, cy, z)
	var m := material(c)
	for i in range(floori((x - rx) * S), ceili((x + rx) * S)):
		var f := ((i + 0.5) / S - x) / rx
		if absf(f) > 1.0: continue
		var e := sqrt(1.0 - f * f)
		var k := 0.62 + 0.55 * maxf(0.0, -f * 0.55 + e * 0.8) + (0.08 if f > 0.85 else 0.0)
		for j in range(roundi((y - h) * S), roundi((y + e * ry) * S)):
			var a := cx - cy + f * r
			var b := cx + cy + e * r
			_dot(i, j, shade(m.call(f * rx, (j + 0.5) / S - y), k), (a + b) / 2.0, (b - a) / 2.0, oy + b * 8.0 - (j + 0.5) / S, 3.0)
	var tc := material(topc if topc.a > 0 else shade(c, 1.12))
	for j in range(floori((y - h - ry) * S), ceili((y - h + ry) * S) + 1):
		for i in range(floori((x - rx) * S), ceili((x + rx) * S) + 1):
			var dx := ((i + 0.5) / S - x) / rx
			var dy := ((j + 0.5) / S - y + h) / ry
			var q := dx * dx + dy * dy
			if q <= 1.0:
				var a := cx - cy + dx * r
				var b := cx + cy + dy * r
				var col: Color = tc.call(dx * rx, dy * rx)
				_dot(i, j, shade(col, 1.15) if q > 0.86 and dy > 0 else col, (a + b) / 2.0, (b - a) / 2.0, z + h, 2.0)

func shadow(_cx: float, _cy: float, _r: float) -> void: pass # la sombra se proyecta desde la geometría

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

static var _texts := {}

## Rótulo con tipografía real: cobertura (0 a 1) en la posición (u, v) de una caja de w x h unidades.
static func glyphs(t: String, u: float, v: float, w: float, h: float) -> float:
	if not _texts.has(t): _texts[t] = _raster(t)
	var im: Image = _texts[t]
	var x := int(u / w * im.get_width())
	var y := int((1.0 - v / h) * im.get_height())
	return im.get_pixel(x, y).a if x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height() else 0.0

static func _raster(t: String) -> Image:
	var fv := FontVariation.new()
	fv.base_font = ThemeDB.fallback_font
	fv.variation_embolden = 0.9
	var ln := TextLine.new()
	ln.add_string(t, fv, 72)
	var ts := TextServerManager.get_primary_interface()
	var out := Image.create_empty(ceili(ln.get_size().x) + 8, 120, false, Image.FORMAT_RGBA8)
	var pen := Vector2(4, 84)
	for g: Dictionary in ts.shaped_text_get_glyphs(ln.get_rid()):
		var sz := Vector2i(g.font_size, 0)
		ts.font_render_glyph(g.font_rid, sz, g.index)
		var uv := ts.font_get_glyph_uv_rect(g.font_rid, sz, g.index)
		var ti := ts.font_get_glyph_texture_idx(g.font_rid, sz, g.index)
		if ti >= 0 and uv.size.x > 0:
			var im := ts.font_get_texture_image(g.font_rid, sz, ti)
			im.convert(Image.FORMAT_RGBA8)
			out.blend_rect(im, Rect2i(uv), Vector2i(pen + g.offset + ts.font_get_glyph_offset(g.font_rid, sz, g.index)))
		pen.x += g.advance
	return out.get_region(out.get_used_rect())
