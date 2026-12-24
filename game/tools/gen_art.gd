extends SceneTree
## Primera etapa del arte original: geometría y materiales a 4x, con la posición 3D de cada píxel.
## Deja archivos intermedios en arte_tmp/ que game/tools/arte/*.js iluminan y empaquetan. Uso: ./generar_arte.sh

const RES := 4
const TMP := "res://../arte_tmp/"
var P: Painter
var lit: Array = [] ## regiones que brillan de noche: [tipo, a0, a1, plano, z0, z1, color]
const WOOD := Color("9a6239")
const DARKWOOD := Color("5e3a26")
const METAL := Color("8f979c")
const WHITE := Color("f1ebdf")
const GLASS := Color("7fc4d4")
const LEAF := Color("4b7f3a")
const GLOW := Color("ffd08a")

func _init() -> void:
	for d in ["tiles", "buildings", "props", "interiors", "ui"]:
		DirAccess.make_dir_recursive_absolute("res://assets/" + d)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP))
	Painter.S = RES
	var want := OS.get_cmdline_user_args()
	for f in ["buildings", "props", "interiors", "icons", "app_icon"]:
		if want.is_empty() or f in want: call(f)
	print("ARTE OK")
	quit()

func save(img: Image, path: String) -> void:
	img.save_png("res://assets/" + path)

## Guarda color y posición recortados al contenido.
func dump(id: String, q: Painter, extra := {}) -> void:
	var r := q.img.get_used_rect()
	var b := PackedByteArray()
	for y in range(r.position.y, r.end.y):
		var k := (y * q.iw + r.position.x) * 4
		b.append_array(q.buf.slice(k, k + r.size.x * 4).to_byte_array())
	var f := FileAccess.open(ProjectSettings.globalize_path(TMP) + id + ".raw", FileAccess.WRITE)
	var h := {"id": id, "iw": r.size.x, "ih": r.size.y, "ox": q.ox - r.position.x / float(RES), "oy": q.oy - r.position.y / float(RES)}
	h.merge(extra)
	var j := JSON.stringify(h).to_utf8_buffer()
	f.store_32(j.size())
	f.store_buffer(j)
	f.store_buffer(q.img.get_region(r).get_data())
	f.store_buffer(b)

static func n2(x: float, y: float, s := 0) -> float: return Painter.hash2(int(x) + s * 131, int(y) + s * 57)

# --- componentes arquitectónicos ---------------------------------------------

func wall_fn(style: String, c: Color, h: float, dark: float) -> Callable:
	return func(u: float, z: float) -> Color:
		var k := dark
		var q := c
		var face := 40.0 if dark < 0.9 else 0.0
		# estuco: manchas amplias, grano fino, humedad en la base y chorreras bajo el techo
		var broad := Painter.nz(u * 0.05 + face, z * 0.05)
		k *= 1.0 + broad * 0.09 + Painter.nz(u * 0.9, z * 0.9 + face) * 0.05
		match style:
			"tabla":
				var v := fposmod(z, 4.0) / 4.0
				k *= 0.62 if v < 0.1 else (1.08 if v > 0.88 else 0.95 + v * 0.08)
				k *= 1.0 + Painter.nz(u * 0.06, floorf(z / 4.0) * 7.0 + z * 0.5) * 0.09
				if fposmod(u + floorf(z / 4.0) * 23.0, 47.0) < 0.35: k *= 0.7
			"block", "ladrillo":
				var bh := 6.0 if style == "block" else 3.0
				var bw := 12.0 if style == "block" else 8.0
				var row := floorf(z / bh)
				var bu := fposmod(u + row * bw / 2.0, bw)
				var bz := fposmod(z, bh)
				k *= 0.95 + 0.1 * Painter.hash2(int((u + row * bw / 2.0) / bw), int(row) + int(face))
				if bu < 0.4 or bz < 0.4: k *= 0.8
				elif bz > bh - 0.4: k *= 1.07
			"vidrio":
				if z > 5:
					var m := fposmod(z, 14.0)
					var n := fposmod(u, 8.0)
					if m < 1.4 or n < 0.7: return Painter.shade(c, k * (1.25 if m > 1.0 or n > 0.5 else 0.9))
					var pane := Painter.hash2(int(u / 8.0), int(z / 14.0) + int(face))
					var sky := Color("35566e").lerp(Color("a8cfe0"), clampf(z / 170.0 + Painter.nz(u * 0.03 + pane, z * 0.02) * 0.5 + pane * 0.15, 0, 1))
					return Painter.shade(sky, dark * (1.0 + 0.12 * m / 14.0))
		var damp := smoothstep(11.0, 0.0, z + Painter.nz(u * 0.12, 5.0 + face) * 7.0)
		q = q.lerp(Color("5b5140"), damp * 0.38)
		var streak := maxf(0.0, Painter.nz(u * 0.35 + face, z * 0.015)) * smoothstep(h * 0.35, h, z)
		q = q.lerp(Color("4c463d"), streak * 0.42)
		if z < 3.0: k *= 0.82 # zócalo
		return Painter.shade(q, k)

func walls(x: float, y: float, w: float, d: float, z: float, h: float, c: Color, style := "liso") -> void:
	P.left(x, x + w, y + d, z, z + h, wall_fn(style, c, h, 1.0))
	P.right(y, y + d, x + w, z, z + h, wall_fn(style, c, h, 0.78))

func facade(face: String, a0: float, a1: float, plane: float, z0: float, z1: float, fill: Variant) -> void:
	if face == "L": P.left(a0, a1, plane, z0, z1, fill)
	else: P.right(a0, a1, plane, z0, z1, fill)

## Vidrio con interior en penumbra, cielo reflejado y sombra del marco hundido.
func glass_px(u: float, v: float, w: float, h: float, k: float, seed_: float) -> Color:
	var q := Color("20323c").lerp(Color("5f8798"), clampf(v / h * 0.75 + Painter.nz(u * 0.08 + seed_, v * 0.08) * 0.4, 0, 1))
	var band := fposmod(u * 0.8 + v * 1.1 + seed_ * 9.0, 30.0)
	if band < 5.0: q = q.lerp(Color("cfe6ee"), 0.42)
	elif band < 7.0 and band > 6.0: q = q.lerp(Color("cfe6ee"), 0.3)
	if h - v < 2.0: q = q.darkened(0.5 * (1.0 - (h - v) / 2.0))
	if u < 1.2: q = q.darkened(0.35)
	return Painter.shade(q, k)

func win(face: String, a: float, plane: float, z: float, w := 12, h := 13, frame := WHITE, bars := false, curtain := Color(0, 0, 0, 0)) -> void:
	var k := 1.0 if face == "L" else 0.76
	var seed_ := a * 3.7 + z * 0.3
	facade(face, a - 0.5 / 16.0, a + (w + 0.5) / 16.0, plane, z - 0.5, z + h + 0.8, func(u: float, v: float) -> Color:
		return Painter.shade(frame, k * (0.88 if v > h else 1.0)))
	facade(face, a, a + w / 16.0, plane, z, z + h, func(u: float, v: float) -> Color:
		var e := minf(minf(u, w - u), minf(v, h - v))
		if e < 0.9: return Painter.shade(frame, k * (0.8 if e > 0.65 else (1.04 if v < 1.0 or w - u < 1.0 else 0.94)))
		if bars and (fposmod(u, 2.0) < 0.45 or absf(v - h * 0.5) < 0.3): return Painter.shade(Color("e4e2da"), k * (1.0 if fposmod(u, 2.0) < 0.25 else 0.8))
		var mid := absf(u - w / 2.0) if w < 26 else absf(fposmod(u, 11.0) - 0.4)
		if mid < 0.45 and not bars: return Painter.shade(frame, k * (0.95 if mid < 0.3 else 0.72))
		var q := glass_px(u - 0.9, v - 0.9, w - 1.8, h - 1.8, k, seed_)
		if curtain.a > 0 and (u < w * 0.27 or u > w * 0.73 or v > h - 3.5):
			var fold := 0.85 + 0.2 * sin(u * 3.2)
			q = q.lerp(Painter.shade(curtain, k * fold), 0.72)
		return q)
	# alféizar con su sombra
	facade(face, a - 1 / 16.0, a + (w + 1) / 16.0, plane, z - 2, z, func(u: float, v: float) -> Color: return Painter.shade(frame, k * (0.98 if v > 0.9 else 0.72)))
	facade(face, a - 0.5 / 16.0, a + (w + 0.5) / 16.0, plane, z - 4, z - 2, func(_u: float, v: float) -> Color: return Color(0.08, 0.07, 0.1, 0.26 * v / 2.0))
	lit.append([face, a + 1 / 16.0, a + (w - 1) / 16.0, plane, z + 1, z + h - 1, GLOW])

func shutter_win(face: String, a: float, plane: float, z: float, c: Color) -> void:
	win(face, a, plane, z, 12, 13)
	var k := 1.0 if face == "L" else 0.76
	for off in [-4.5, 12.5]:
		facade(face, a + off / 16.0, a + (off + 4) / 16.0, plane, z, z + 13, func(u: float, v: float) -> Color:
			if u < 0.5 or u > 3.5 or v < 0.6 or v > 12.4: return Painter.shade(c, k * 0.95)
			var s := fposmod(v, 1.1) / 1.1
			return Painter.shade(c, k * (0.55 if s < 0.25 else 0.82 + 0.3 * s)))

func door(face: String, a: float, plane: float, c: Color, w := 14, h := 27, glass := false) -> void:
	var k := 1.0 if face == "L" else 0.76
	var fr := WHITE if c.v < 0.75 or c.s > 0.3 else Color("7d6a58")
	facade(face, a - 1 / 16.0, a + (w + 1) / 16.0, plane, 0, h + 1, func(u: float, v: float) -> Color:
		return Painter.shade(fr if not glass else c, k * (0.9 + 0.06 * sin(v * 0.7)) * (0.8 if u > 0.6 and u < w + 1.4 and v < h + 0.4 else 1.0)))
	var grain := Painter.material(c)
	facade(face, a, a + w / 16.0, plane, 0, h, func(u: float, v: float) -> Color:
		var top_sh := 0.6 + 0.4 * clampf((h - v) / 2.5, 0, 1)
		if glass:
			var hw := fposmod(u, w / 2.0)
			if hw < 0.9 or hw > w / 2.0 - 0.9 or v < 2.2 or v > h - 1.2: return Painter.shade(c, k * (1.05 if hw < 0.4 else 0.9))
			if absf(u - w / 2.0) < 2.2 and absf(u - w / 2.0) > 1.6 and v > 9 and v < 17: return Painter.shade(Color("d8dde0"), k)
			return glass_px(u, v, w, h, k * 1.12, a)
		var pw := (w - 2.0) / 2.0
		var pu := fposmod(u - 1.0, pw)
		var row := 0 if v < 12 else 1
		var pv := v - 2.0 if row == 0 else v - 13.5
		var ph := 9.5 if row == 0 else h - 15.5
		var q := k * top_sh
		if u > 1.0 and u < w - 1.0 and pu > 0.9 and pu < pw - 0.9 and pv > 0 and pv < ph:
			var e := minf(minf(pu - 0.9, pw - 0.9 - pu), minf(pv, ph - pv))
			if e < 0.7: q *= 0.7 if (ph - pv < 0.8 or pu - 0.9 < 0.8) else 1.18
			else: q *= 1.03
		var d := Vector2(u - (w - 2.2), v - 12.4).length()
		if d < 0.85: return Painter.shade(Color("e3bd62"), k * (1.25 - d * 0.6))
		return Painter.shade(grain.call(v, u), q))
	if glass: lit.append([face, a + 1 / 16.0, a + (w - 1) / 16.0, plane, 1, h - 1, GLOW])
	else: lit.append([face, a + 2 / 16.0, a + (w - 2) / 16.0, plane, h, h + 2, GLOW])

func sign_board(face: String, a: float, plane: float, z: float, t: String, bg: Color, fg: Color, pad := 3) -> void:
	t = {"BARBERIA Y SALON": "BARBERÍA Y SALÓN", "CAFETERIA": "CAFETERÍA"}.get(t, t)
	var w := Painter.text_width(t.replace("Í", "I").replace("Ó", "O")) + pad * 2.0
	var k := 1.0 if face == "L" else 0.8
	facade(face, a, a + w / 16.0, plane, z - 1.2, z, Color(0.05, 0.04, 0.08, 0.3))
	facade(face, a, a + w / 16.0, plane, z, z + 11, func(u: float, v: float) -> Color:
		var e := minf(minf(u, w - u), minf(v, 11 - v))
		if e < 0.55: return Painter.shade(bg.lerp(fg, 0.25), k * (1.12 if v > 10 or u < 1 else 0.72))
		var q := Painter.shade(bg, k * (0.94 + 0.012 * v + Painter.nz(u * 0.1, v * 0.1) * 0.05))
		var m := pad * 0.8
		var sh := Painter.glyphs(t, u - m - 0.35, v - 2.5 + 0.35, w - m * 2, 6.2)
		q = q.lerp(Painter.shade(bg, 0.45), sh * 0.55)
		return q.lerp(Painter.shade(fg, k), Painter.glyphs(t, u - m, v - 2.5, w - m * 2, 6.2)))
	lit.append([face, a, a + w / 16.0, plane, z, z + 11, Color(1, 0.95, 0.8, 0.4)])

func label(t: String, w: float, h: float, fg: Color, bg: Color) -> Callable:
	return func(u: float, v: float) -> Color: return bg.lerp(fg, Painter.glyphs(t, u - w * 0.1, v - h * 0.18, w * 0.8, h * 0.64))

func zinc(c: Color) -> Callable:
	return func(u: float, w: float) -> Color:
		var k := 1.0 + 0.2 * sin(u * PI / 1.25) + Painter.nz(u * 0.05, w * 0.05) * 0.1
		var sheet := Painter.hash2(int(u / 15.0), int(w / 22.0))
		k *= 0.94 + sheet * 0.1
		var seam := fposmod(w, 22.0)
		if seam < 0.6: k *= 0.6
		if fposmod(u, 15.0) < 0.4: k *= 0.75
		var r := smoothstep(0.12, 0.5, Painter.nz(u * 0.045 + 9.0, w * 0.03 + c.r * 9.0) + 0.25 * Painter.nz(u * 0.5, w * 0.12) + (0.14 if seam < 5.0 else 0.0))
		return Painter.shade(c.lerp(Color("8a4f2c"), r * 0.8), k)

func teja(c: Color) -> Callable:
	return func(u: float, w: float) -> Color:
		var row := floorf(w / 4.0)
		var v := fposmod(w, 4.0) / 4.0
		var a := fposmod(u + row * 1.5, 3.0) / 3.0
		var k := 0.68 + 0.5 * sin(a * PI) - (0.0 if v < 0.82 else 0.22) + (0.1 if v > 0.62 and v < 0.82 else 0.0)
		k *= 0.9 + 0.2 * Painter.hash2(int((u + row * 1.5) / 3.0), int(row))
		var moss := smoothstep(0.25, 0.6, Painter.nz(u * 0.05, w * 0.05 + 4.0))
		return Painter.shade(c.lerp(Color("5d5a3c"), moss * 0.45), k)

func gable(x: float, y: float, w: float, d: float, h: float, rise: float, c: Color, wall: Color, kind := "zinc", o := 0.35) -> void:
	var ym := y + d / 2.0
	var f := zinc(c) if kind == "zinc" else teja(c)
	var drop := rise * o / (d / 2.0)
	var back := func(u: float, v: float) -> Color: return Painter.shade(f.call(u, 200.0 - v), 0.8)
	P.slope(x - o * 0.5, x + w + o * 0.5, y - o, h - drop, ym, h + rise, back)
	# hastial derecho y borde del techo, recortados por su altura
	var gw := wall_fn("tabla", wall, 200.0, 0.72)
	P.right(y, y + d, x + w, h, h + rise, func(u: float, z: float) -> Color:
		return gw.call(u, z + 40.0) if z < rise * (1.0 - absf(u / 16.0 - d / 2.0) / (d / 2.0)) else Color(0, 0, 0, 0))
	P.slope(x - o * 0.5, x + w + o * 0.5, ym, h + rise, y + d + o, h - drop, f)
	P.left(x - o * 0.5, x + w + o * 0.5, y + d + o, h - drop - 2, h - drop, func(u: float, v: float) -> Color:
		return Painter.shade(c, 0.5 + 0.12 * v + (0.1 * sin(u * PI / 1.25) if kind == "zinc" else 0.0)))
	P.right(y - o, y + d + o, x + w + o * 0.5, h - drop - 2, h + rise, func(u: float, v: float) -> Color:
		var z := v + h - drop - 2
		var tz := h + rise * (1.0 - absf(u / 16.0 - o - d / 2.0) / (d / 2.0))
		return Painter.shade(c, 0.58 if tz - z > 0.6 else 0.95) if z <= tz and z > tz - 2.0 else Color(0, 0, 0, 0))
	P.slope(x - o * 0.5, x + w + o * 0.5, ym - 0.08, h + rise + 1, ym + 0.08, h + rise + 1, Painter.shade(c, 1.15))

func flat_roof(x: float, y: float, w: float, d: float, h: float, c: Color, rebars := false) -> void:
	var t := 0.2
	P.top(x, x + w, y, y + d, h, func(u: float, v: float) -> Color:
		var stain := smoothstep(0.05, 0.55, Painter.nz(u * 0.03 + x, v * 0.03 + h))
		var k := 1.0 + Painter.nz(u * 0.4, v * 0.4) * 0.07 + (Painter.hash2(int(u * 4), int(v * 4)) - 0.5) * 0.06
		var q := Color("a8a094").lerp(Color("6f695f"), stain * 0.6)
		if absf(Painter.nz(u * 0.022 + 7.0, v * 0.022)) < 0.006: k *= 0.68 # grietas
		return Painter.shade(q, k))
	P.box(x, y, h, w, t, 5, c)
	P.box(x, y, h, t, d, 5, c)
	P.box(x + w - t, y, h, t, d, 5, c)
	P.box(x, y + d - t, h, w, t, 5, c)
	if rebars: # varillas: la casa siempre espera otro piso
		for q in [[x + 0.15, y + 0.15], [x + w - 0.15, y + 0.15], [x + w - 0.15, y + d - 0.15], [x + 0.15, y + d - 0.15]]:
			P.box(q[0] - 0.14, q[1] - 0.14, h + 5, 0.28, 0.28, 5, Color("a59b8c"))
			for r in 4: P.box(q[0] - 0.08 + 0.12 * (r % 2), q[1] - 0.08 + 0.12 * (r / 2), h + 10, 0.03, 0.03, 8 + r % 3, Color("7a4030"))

func tank(x: float, y: float, z: float, c := Color("33373f")) -> void:
	P.cyl(x, y, z, 0.42, 13, c)
	for q in [3.0, 6.5, 10.0]: P.cyl(x, y, z + q, 0.435, 0.7, Painter.shade(c, 1.25))
	P.cyl(x, y, z + 13, 0.2, 2.4, Painter.shade(c, 0.9))

func ac(face: String, a: float, plane: float, z: float) -> void:
	var grid := func(u: float, v: float) -> Color:
		var r := Vector2(u - 5.0, v - 3.5).length()
		return Color("6b6f72") if r < 2.7 and fposmod(r, 0.8) < 0.45 else Color("d2d0c8")
	if face == "R":
		P.box(plane, a, z, 0.3, 0.7, 7, Color("d2d0c8")); P.right(a, a + 0.7, plane + 0.3, z + 0.3, z + 6.7, func(u: float, v: float) -> Color: return Painter.shade(grid.call(u, v), 0.76))
	else:
		P.box(a, plane, z, 0.7, 0.3, 7, Color("d2d0c8")); P.left(a, a + 0.7, plane + 0.3, z + 0.3, z + 6.7, grid)

func awning(x0: float, x1: float, y: float, z: float, a: Color, b: Color, dp := 0.75) -> void:
	P.left(x0, x1, y, z - 11, z - 2, func(_u: float, v: float) -> Color: return Color(0.06, 0.05, 0.1, 0.34 * v / 9.0))
	P.slope(x0, x1, y, z, y + dp, z - 3, func(u: float, v: float) -> Color:
		return Painter.shade(a if int(u / 6.0) % 2 == 0 else b, 1.05 - 0.16 * v / (dp * 16.0) + 0.05 * sin(u * 1.05)))
	P.left(x0, x1, y + dp, z - 6, z - 3, func(u: float, v: float) -> Color:
		var e := absf(fposmod(u, 6.0) - 3.0) / 3.0
		if v < e * e * 1.6: return Color(0, 0, 0, 0)
		return Painter.shade(a if int(u / 6.0) % 2 == 0 else b, 0.84))

func step(x: float, y: float, w := 1.1) -> void:
	P.box(x - 0.05, y, 0, w, 0.3, 2, Color("cfc4b2"))

# --- edificios ----------------------------------------------------------------

func building(id: String, w: int, d: int, h: int, draw: Callable) -> void:
	var m := 24
	Painter.gb = true
	P = Painter.new((w + d) * 16 + m * 2, (w + d) * 8 + h + m * 2, d * 16 + m, h + m)
	P.dep = w + d
	lit = []
	draw.call(float(w), float(d))
	dump("b_" + id, P, {"w": w, "d": d})
	var base := P
	Painter.gb = false
	Painter.S = 2
	P = Painter.new(base.iw / RES, base.ih / RES, base.ox, base.oy)
	for l in lit: facade(l[0], l[1], l[2], l[3], l[4], l[5], func(_u: float, _v: float) -> Color: return l[6])
	Painter.S = RES
	save(P.img, "buildings/%s_luz.png" % id)
	meta[id] = {"lx": base.ox, "ly": base.oy}

var meta := {}

func buildings() -> void:
	building("casa_familia", 6, 5, 62, func(w: float, d: float) -> void:
		var c := Color("3fa7a0")
		walls(0, 0, w, d, 0, 36, c, "tabla")
		door("L", 2.05, d, Color("e8743b"))
		step(2, d)
		shutter_win("L", 0.65, d, 12, Color("f2c14e"))
		shutter_win("L", 4.4, d, 12, Color("f2c14e"))
		shutter_win("R", 1.0, w, 12, Color("f2c14e"))
		shutter_win("R", 3.2, w, 12, Color("f2c14e"))
		gable(0, 0, w, d, 36, 22, Color("c9584a"), c))
	building("casa_mercedes", 4, 4, 60, func(w: float, d: float) -> void:
		var c := Color("f0a3a8")
		walls(0, 0, w, d, 0, 35, c, "tabla")
		door("L", 1.05, d, Color("5f8f4e"))
		step(1, d)
		win("L", 2.6, d, 12, 13, 13, WHITE, false, Color("f7e08a"))
		win("R", 0.8, w, 12, 12, 13, WHITE, false, Color("f7e08a"))
		win("R", 2.4, w, 12, 12, 13, WHITE, false, Color("f7e08a"))
		gable(0, 0, w, d, 35, 20, Color("8f9aa3"), c))
	building("casa_kiara", 5, 4, 72, func(w: float, d: float) -> void:
		var c := Color("f2c869")
		walls(0, 0, w, d, 0, 38, c, "block")
		door("L", 2.05, d, Color("3f6fb5"))
		step(2, d)
		win("L", 0.6, d, 12, 14, 13, WHITE, true)
		win("L", 3.6, d, 12, 14, 13, WHITE, true)
		win("R", 0.8, w, 12, 13, 13, WHITE, true)
		win("R", 2.4, w, 12, 13, 13, WHITE, true)
		flat_roof(0, 0, w, d, 38, Color("e0a94a"), true)
		tank(1.3, 1.4, 38)
		ac("R", 1.8, w, 24))
	building("colmado", 6, 5, 66, func(w: float, d: float) -> void:
		var c := Color("f0b13c")
		walls(0, 0, w, d, 0, 42, c, "liso")
		P.left(0, w, d, 5, 14, Color("d8452f"))
		door("L", 2.05, d, Color("2f7f78"), 15, 27, true)
		win("L", 0.35, d, 9, 22, 18, WHITE, false, Color("e8743b"))
		win("L", 3.5, d, 9, 34, 18, WHITE, false, Color("4f9a45"))
		awning(0.1, w - 0.1, d, 33, Color("d8452f"), WHITE, 0.5)
		sign_board("L", 1.0, d, 32, "COLMADO FELLO", Color("fff4d6"), Color("c8362a"))
		P.right(0, d, w, 5, 14, Color("a83a2c"))
		sign_board("R", 1.2, w, 20, "HAY HIELO", Color("bfe8f0"), Color("23558a"))
		flat_roof(0, 0, w, d, 42, Color("d8972c"))
		tank(4.6, 1.4, 42, Color("3f6fb5"))
		P.box(0.8, 1.0, 42, 1.0, 0.7, 6, METAL))
	building("taller_tec", 5, 5, 66, func(w: float, d: float) -> void:
		var c := Color("4c6fa8")
		walls(0, 0, w, d, 0, 42, c, "liso")
		door("L", 2.05, d, Color("26324f"), 15, 27, true)
		win("L", 0.4, d, 8, 22, 18, Color("26324f"))
		win("L", 3.3, d, 8, 24, 18, Color("26324f"))
		P.left(0, w, d, 30, 32, Color("5fe0d0"))
		sign_board("L", 1.1, d, 32, "TECNOYULI", Color("1d2742"), Color("6ff0de"))
		win("R", 0.8, w, 12, 14, 14, Color("26324f"))
		win("R", 2.8, w, 12, 14, 14, Color("26324f"))
		ac("R", 2.0, w, 26)
		flat_roof(0, 0, w, d, 42, Color("3d5a8c"))
		P.box(3.2, 1.0, 42, 0.12, 0.12, 20, METAL)
		P.ellipse(P.sx(3.2, 1.0), P.sy(3.2, 1.0, 62), 6, 5, Color("dfe4e4"))
		P.ellipse(P.sx(3.2, 1.0) + 1, P.sy(3.2, 1.0, 62), 3, 3, Color("a9b4b8")))
	building("biblioteca", 7, 6, 84, func(w: float, d: float) -> void:
		var c := Color("efe3c8")
		walls(0, 0, w, d, 0, 46, c, "liso")
		for x in [0.2, 1.6, 5.0, 6.5]: P.box(x, d - 0.02, 0, 0.32, 0.28, 44, WHITE)
		door("L", 2.75, d, Color("7a3f35"), 22, 30, true)
		P.box(2.4, d, 0, 2.2, 0.5, 3, Color("cbbfa8"))
		win("L", 0.65, d, 13, 13, 20, Color("7a3f35"))
		win("L", 5.45, d, 13, 13, 20, Color("7a3f35"))
		for y in [0.6, 2.4, 4.2]: win("R", y, w, 13, 14, 20, Color("7a3f35"))
		gable(0, 0, w, d, 46, 26, Color("b8573f"), c, "teja")
		sign_board("L", 2.05, d + 0.42, 37, "BIBLIOTECA", Color("7a3f35"), Color("fbeccb"), 5))
	building("barberia", 5, 4, 60, func(w: float, d: float) -> void:
		var c := Color("7b5bb5")
		walls(0, 0, w, d, 0, 38, c, "liso")
		door("L", 2.05, d, Color("f4ecdc"), 15, 27, true)
		win("L", 0.35, d, 9, 23, 17)
		win("L", 3.4, d, 9, 22, 17)
		sign_board("L", 0.35, d, 29, "BARBERIA Y SALON", Color("f7d154"), Color("5a2f86"), 4)
		for z in 14: P.left(3.18, 3.34, d + 0.05, 9 + z, 10 + z, [Color("d8452f"), WHITE, Color("3f6fb5")][z / 2 % 3])
		win("R", 0.7, w, 12)
		win("R", 2.4, w, 12)
		P.right(0.3, 3.7, w, 28, 33, func(u: float, v: float) -> Color: return [Color("f7d154"), Color("e4572e"), Color("3fa7a0")][int(u + v) / 6 % 3])
		flat_roof(0, 0, w, d, 38, Color("6a4aa3"))
		tank(4.0, 1.2, 38))
	for v in 2:
		building(["local", "local2"][v], 6, 5, 64, func(w: float, d: float) -> void:
			var c: Color = [Color("e9dcc3"), Color("d98f6b")][v]
			walls(0, 0, w, d, 0, 41, c, "liso")
			P.left(0, w, d, 5, 9, Painter.shade(c, 0.7))
			door("L", 2.05, d, Color("4d5a66"), 15, 27, true)
			win("L", 0.35, d, 9, 23, 18, Color("4d5a66"))
			win("L", 3.5, d, 9, 35, 18, Color("4d5a66"))
			P.left(0.3, w - 0.3, d + 0.02, 30, 41, Color("f7f0dd"))
			win("R", 1.0, w, 12, 14)
			win("R", 3.0, w, 12, 14)
			flat_roof(0, 0, w, d, 41, Painter.shade(c, 0.88), v == 0)
			tank(1.2, 1.2, 41))
	building("taller_mec", 7, 5, 64, func(w: float, d: float) -> void:
		var c := Color("9aa7a0")
		walls(0, 0, w, d, 0, 42, c, "block")
		P.left(0.4, 2.7, d, 0, 30, func(u: float, z: float) -> Color: return Color("3a3540") if z < 21 else Painter.shade(Color("c9a03c"), 0.85 if int(z) % 3 == 0 else 1.0))
		P.left(0.5, 2.6, d, 0, 3, Color("6b6570"))
		lit.append(["L", 0.5, 2.6, d, 2, 21, Color(1, 0.85, 0.5, 0.6)])
		door("L", 3.05, d, Color("c9562f"))
		win("L", 4.5, d, 12, 28, 14, Color("c9a03c"))
		win("R", 0.8, w, 14, 14, 12, WHITE, true)
		win("R", 3.0, w, 14, 14, 12, WHITE, true)
		gable(0, 0, w, d, 42, 14, Color("8f9aa3"), c)
		sign_board("L", 2.6, d + 0.42, 35, "TALLER NOLASCO", Color("2f3440"), Color("ffd24a"), 5))
	building("edificio", 5, 5, 150, func(w: float, d: float) -> void:
		var c := Color("e58a5c")
		for f in 3:
			var z := f * 38.0
			walls(0, 0, w, d, z, 38, c if f % 2 == 0 else Color("f1a877"), "liso")
			P.left(0, w, d, z + 36, z + 38, WHITE)
			P.right(0, d, w, z + 36, z + 38, Painter.shade(WHITE, 0.8))
			if f == 0:
				door("L", 2.05, d, Color("3f5f58"), 15, 27, true)
				win("L", 0.5, d, 12, 14, 13, WHITE, true)
				win("L", 3.7, d, 12, 14, 13, WHITE, true)
			else:
				win("L", 1.9, d, z + 6, 18, 22, WHITE, false, Color("8ecbd0"))
				win("L", 0.35, d, z + 13, 13, 13, WHITE)
				win("L", 3.8, d, z + 13, 13, 13, WHITE)
				P.box(1.5, d, z, 2.0, 0.55, 3, WHITE)
				P.left(1.5, 3.5, d + 0.55, z + 3, z + 12, func(u: float, v: float) -> Color: return Color("3a4a52") if int(u) % 3 == 0 or int(v) >= 8 else Color(0, 0, 0, 0))
			win("R", 0.8, w, z + 13, 13, 13, WHITE)
			win("R", 3.0, w, z + 13, 13, 13, WHITE)
			ac("R", 2.1, w, z + 14)
		flat_roof(0, 0, w, d, 114, Color("cf7547"), true)
		tank(1.3, 1.3, 114)
		tank(2.5, 1.3, 114, Color("3f6fb5")))
	building("cafeteria", 5, 4, 60, func(w: float, d: float) -> void:
		var c := Color("d9583c")
		walls(0, 0, w, d, 0, 36, c, "tabla")
		door("L", 2.05, d, Color("f4ecdc"), 15, 27, true)
		win("L", 0.35, d, 10, 22, 15, WHITE, false, Color("f7e08a"))
		win("L", 3.4, d, 10, 22, 15, WHITE, false, Color("f7e08a"))
		awning(0.1, w - 0.1, d, 31, Color("4f9a45"), Color("fbeccb"), 0.5)
		win("R", 0.7, w, 11)
		win("R", 2.3, w, 11)
		gable(0, 0, w, d, 36, 18, Color("6f9a8a"), c)
		sign_board("L", 1.4, d + 0.42, 34, "CAFETERIA", Color("fbeccb"), Color("7a3a24"), 4))
	building("universidad", 12, 6, 118, func(w: float, d: float) -> void:
		var c := Color("f3e7cf")
		for f in 2:
			var z := f * 36.0
			walls(0, 0, w, d, z, 36, c, "liso")
			P.left(0, w, d, z + 33, z + 36, Color("b8573f"))
			P.right(0, d, w, z + 33, z + 36, Painter.shade(Color("b8573f"), 0.8))
			for x in [0.6, 2.0, 3.4, 7.7, 9.1, 10.5]: win("L", x, d, z + 11, 14, 18, Color("3f5f58"))
			for y in [0.7, 2.4, 4.2]: win("R", y, w, z + 11, 14, 18, Color("3f5f58"))
		P.box(4.7, d, 0, 2.7, 0.7, 3, Color("cbbfa8"))
		door("L", 5.2, d, Color("3f5f58"), 26, 31, true)
		for x in [4.75, 7.05]: P.box(x, d + 0.3, 3, 0.3, 0.3, 40, WHITE)
		P.box(4.6, d - 0.1, 43, 2.9, 0.85, 6, Color("b8573f"))
		sign_board("L", 3.75, d, 50, "UNIVERSIDAD CAOBA", Color("3f5f58"), Color("fbeccb"), 4)
		flat_roof(0, 0, w, d, 72, Color("b8573f"))
		walls(4.8, 2.0, 2.4, 2.4, 72, 20, c, "liso")
		P.ellipse(P.sx(6.0, 4.4), P.sy(6.0, 4.4, 83), 6, 6, WHITE)
		P.line(int(P.sx(6.0, 4.4)), int(P.sy(6.0, 4.4, 83)), int(P.sx(6.0, 4.4)), int(P.sy(6.0, 4.4, 87)), Painter.OUT)
		P.line(int(P.sx(6.0, 4.4)), int(P.sy(6.0, 4.4, 83)), int(P.sx(6.0, 4.4)) + 3, int(P.sy(6.0, 4.4, 83)), Painter.OUT)
		gable(4.8, 2.0, 2.4, 2.4, 92, 14, Color("b8573f"), c, "teja", 0.25))
	building("banco", 5, 5, 76, func(w: float, d: float) -> void:
		var c := Color("e6e1d6")
		walls(0, 0, w, d, 0, 52, c, "block")
		door("L", 2.0, d, Color("2d5a4a"), 17, 30, true)
		win("L", 0.5, d, 10, 14, 26, Color("2d5a4a"))
		win("L", 3.6, d, 10, 14, 26, Color("2d5a4a"))
		for x in [0.05, 1.55, 3.2, 4.65]: P.box(x, d, 0, 0.3, 0.3, 40, WHITE)
		P.box(-0.05, d, 40, w + 0.1, 0.4, 12, Color("2d5a4a"))
		sign_board("L", 0.85, d + 0.4, 40, "BANCO CARIBE", Color("2d5a4a"), Color("f4d98a"), 4)
		for y in [0.7, 2.9]: win("R", y, w, 12, 15, 24, Color("2d5a4a"))
		flat_roof(0, 0, w, d, 52, Color("cfc8ba")))
	building("oficina", 5, 5, 196, func(w: float, d: float) -> void:
		walls(0, 0, w, d, 0, 160, Color("44576b"), "vidrio")
		P.left(0, w, d, 0, 34, Color("35475a"))
		door("L", 2.0, d, Color("d8dee0"), 17, 29, true)
		win("L", 0.4, d, 8, 20, 20, Color("d8dee0"))
		win("L", 3.4, d, 8, 20, 20, Color("d8dee0"))
		sign_board("L", 0.7, d, 34, "TORRE BENCOSME", Color("f4ecdc"), Color("2b3a4a"))
		for f in 7:
			for i in 5:
				if n2(f, i, 3) > 0.4: lit.append(["L", i + 0.06, i + 0.94, d, 50 + f * 14, 60 + f * 14, Color("ffe2a0")])
				if n2(f, i, 8) > 0.5: lit.append(["R", i + 0.06, i + 0.94, w, 50 + f * 14, 60 + f * 14, Color("ffd98a")])
		flat_roof(0, 0, w, d, 160, Color("5b6f82"))
		P.box(1.2, 1.2, 160, 2.2, 1.6, 12, Color("7d8f9c"))
		P.box(2.2, 2.0, 172, 0.1, 0.1, 20, Color("d8452f")))
	building("super", 7, 5, 72, func(w: float, d: float) -> void:
		var c := Color("f7f1e3")
		walls(0, 0, w, d, 0, 48, c, "liso")
		door("L", 3.0, d, Color("c8362a"), 20, 28, true)
		win("L", 0.4, d, 6, 38, 21, Color("c8362a"))
		win("L", 4.5, d, 6, 36, 21, Color("c8362a"))
		P.left(0, w, d, 31, 48, Color("d8452f"))
		P.right(0, d, w, 31, 48, Painter.shade(Color("d8452f"), 0.76))
		sign_board("L", 1.15, d, 34, "SUPERMERCADO LA CEIBA", Color("fff4d6"), Color("c8362a"))
		win("R", 1.0, w, 12, 14)
		win("R", 3.0, w, 12, 14)
		flat_roof(0, 0, w, d, 48, Color("d8d0bd"))
		P.box(1, 1, 48, 1.4, 1, 8, METAL)
		P.box(3.6, 1, 48, 1.4, 1, 8, METAL))
	building("tienda", 7, 5, 72, func(w: float, d: float) -> void:
		var c := Color("35b0a7")
		walls(0, 0, w, d, 0, 46, c, "liso")
		door("L", 3.0, d, WHITE, 18, 28, true)
		win("L", 0.4, d, 6, 38, 22)
		win("L", 4.4, d, 6, 36, 22)
		sign_board("L", 1.9, d, 33, "PLAZATEC HOGAR", Color("f7d154"), Color("17504c"))
		win("R", 1.0, w, 12, 18, 16)
		win("R", 2.9, w, 12, 18, 16)
		flat_roof(0, 0, w, d, 46, Color("278f88"))
		P.box(4.5, 1, 46, 1.4, 1.2, 9, METAL))
	building("condo", 5, 5, 216, func(w: float, d: float) -> void:
		for f in 5:
			var z := f * 36.0
			walls(0, 0, w, d, z, 36, Color("f6eee0") if f % 2 == 0 else Color("e9dcc8"), "liso")
			if f == 0:
				P.left(0, w, d, 0, 36, Color("6b4a3a"))
				door("L", 2.0, d, Color("d8b56a"), 17, 29, true)
				sign_board("L", 0.95, d, 33 - 8 + 5, "TORRE CAOBA", Color("4a2f26"), Color("f4d98a"))
			else:
				win("L", 1.6, d, z + 5, 28, 23, Color("6b4a3a"))
				win("L", 0.3, d, z + 11, 14, 15, Color("6b4a3a"))
				win("L", 3.8, d, z + 11, 14, 15, Color("6b4a3a"))
				P.box(1.2, d, z, 2.6, 0.6, 3, Color("6b4a3a"))
				P.left(1.2, 3.8, d + 0.6, z + 3, z + 12, Color(0.65, 0.88, 0.9, 0.55))
			win("R", 0.7, w, z + 11, 16, 15, Color("6b4a3a"))
			win("R", 2.9, w, z + 11, 16, 15, Color("6b4a3a"))
		flat_roof(0, 0, w, d, 180, Color("6b4a3a"))
		P.blob(P.sx(1.4, 1.4), P.sy(1.4, 1.4, 190), 9, 7, LEAF, 0.5)
		P.blob(P.sx(3.0, 1.2), P.sy(3.0, 1.2, 190), 8, 6, LEAF, 0.5))
	building("gimnasio", 6, 5, 68, func(w: float, d: float) -> void:
		var c := Color("3a3f55")
		walls(0, 0, w, d, 0, 44, c, "liso")
		P.left(0, w, d, 27, 30, Color("ff8a3c"))
		door("L", 2.0, d, Color("ff8a3c"), 17, 27, true)
		win("L", 0.4, d, 8, 22, 17, Color("ff8a3c"))
		win("L", 3.5, d, 8, 34, 17, Color("ff8a3c"))
		sign_board("L", 1.2, d, 32, "GIMNASIO CAOBA", Color("22263a"), Color("ffb066"))
		win("R", 1.0, w, 12, 14)
		win("R", 3.0, w, 12, 14)
		flat_roof(0, 0, w, d, 44, Color("2d3145"))
		P.box(1, 1, 44, 1.4, 1, 8, METAL))
	building("almendros", 7, 5, 76, func(w: float, d: float) -> void:
		var c := Color("fbf3e2")
		walls(0, 0, w, d, 0, 40, c, "liso")
		door("L", 2.05, d, Color("8a4a2f"))
		win("L", 0.5, d, 11, 16, 16, Color("8a4a2f"))
		win("L", 4.0, d, 11, 16, 16, Color("8a4a2f"))
		win("L", 5.5, d, 11, 16, 16, Color("8a4a2f"))
		win("R", 0.8, w, 11, 16, 16, Color("8a4a2f"))
		win("R", 3.0, w, 11, 16, 16, Color("8a4a2f"))
		for x in [0.05, 1.7, 3.3, 5.1, 6.7]: P.box(x, d + 0.55, 0, 0.22, 0.22, 32, WHITE)
		gable(0, 0, w, d + 0.55, 38, 24, Color("c4603f"), c, "teja", 0.3))
	var f := FileAccess.open(ProjectSettings.globalize_path(TMP) + "luces.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(meta))
	print("edificios")

# --- interiores ----------------------------------------------------------------

func interiors() -> void:
	var maps: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps.json"))
	var looks := {
		"casa_familia": ["8fc9b8", "f0e2c4", ["win", "cruz", "foto"]], "casa_mercedes": ["f3b7a6", "f7e6cf", ["win", "foto", "foto"]],
		"casa_kiara": ["b9a5dc", "efe6f5", ["win", "poster", "poster"]], "colmado": ["f2c869", "d8452f", ["cartel", "cartel"]],
		"taller_tec": ["5f86c2", "26324f", ["poster", "win"]], "biblioteca": ["efe0be", "8a5a3a", ["win", "win", "reloj"]],
		"barberia": ["a88bd6", "f7d154", ["poster", "win"]], "taller_mec": ["a7b0a6", "c9a03c", ["cartel", "win"]],
		"cafeteria": ["f4d9a0", "d9583c", ["menu", "win"]], "local": ["efe6d6", "cdbfa6", ["win"]], "local2": ["f0c9ad", "c97f5c", ["win"]],
		"apto": ["f3d3bd", "e58a5c", ["win", "win"]], "condo": ["ece4d6", "6b4a3a", ["ventanal", "cuadro"]], "almendros": ["f7ecd2", "c4603f", ["win", "ventanal", "cuadro"]],
		"universidad": ["f3e7cf", "3f5f58", ["win", "win", "reloj", "win"]], "banco": ["e6e1d6", "2d5a4a", ["cuadro", "reloj"]],
		"oficina": ["dfe5e8", "44576b", ["ventanal", "ventanal"]], "super": ["fbf6ea", "d8452f", ["cartel", "cartel", "cartel"]],
		"tienda": ["d5efea", "278f88", ["poster", "cartel", "poster"]], "gimnasio": ["5b617d", "ff8a3c", ["poster", "win"]]}
	for id: String in maps:
		var m: Dictionary = maps[id]
		if m.type != "interior": continue
		var L: Array = looks[m.shell]
		var w: float = m.w
		var h: float = m.h
		var H := 46
		Painter.gb = true
		P = Painter.new(int((w + h) * 16) + 16, int((w + h) * 8) + H + 20, int(h * 16) + 8, H + 8)
		var c := Color(L[0])
		var t := Color(L[1])
		var f := func(k: float) -> Callable:
			return func(u: float, z: float) -> Color:
				var n := 1.0 + Painter.nz(u * 0.05 + k * 9.0, z * 0.05) * 0.07 + Painter.nz(u * 0.8, z * 0.8) * 0.035
				var lt := 0.82 + 0.2 * smoothstep(0.0, H, z)
				if z < 3: return Painter.shade(t, k * (0.66 if z < 2.5 else 0.95) * n)
				if z < 14:
					var g := fposmod(u, 8.0)
					return Painter.shade(t, k * lt * n * (0.66 if g < 0.35 else (1.1 if g < 0.8 else 1.0)))
				if z < 15.2: return Painter.shade(t, k * (1.18 if z > 14.6 else 0.9))
				if z > H - 2.5: return Painter.shade(WHITE, k * (0.95 if z > H - 2.1 else 0.7))
				return Painter.shade(c, k * lt * n)
		P.right(0, h, 0, 0, H, f.call(0.86))
		P.left(0, w, 0, 0, H, f.call(1.0))
		P.top(-0.25, 0, -0.25, h, H, Painter.shade(c, 0.6))
		P.top(0, w, -0.25, 0, H, Painter.shade(c, 0.6))
		var deco: Array = L[2]
		for i in deco.size():
			var on_left := i % 2 == 1
			var span := h if on_left else w
			var per_side := (deco.size() + (0 if on_left else 1)) / 2
			var wide: float = {"cartel": 1.6, "menu": 1.8, "cuadro": 1.4, "poster": 0.9, "ventanal": 2.6}.get(deco[i], 0.8)
			var a := (span / (per_side + 1.0)) * (i / 2 + 1) - (0.5 if deco[i] == "ventanal" else wide / 2.0)
			decor("R" if on_left else "L", deco[i], a)
		dump("i_" + id, P)
	Painter.gb = false
	print("interiores")

func decor(face: String, kind: String, a: float) -> void:
	var k := 1.0 if face == "L" else 0.86
	match kind:
		"win": win(face, a, 0, 22, 14, 16, WHITE)
		"ventanal":
			for i in 3: win(face, a + (i - 1) * 0.95, 0, 17, 15, 24, Color("5b6670"))
		"foto":
			facade(face, a, a + 0.6, 0, 26, 35, DARKWOOD)
			facade(face, a + 0.1, a + 0.5, 0, 28, 33, Color("d9b98a"))
			facade(face, a + 0.22, a + 0.38, 0, 28, 32, Color("7a4a35"))
		"cruz":
			facade(face, a + 0.3, a + 0.42, 0, 24, 36, DARKWOOD)
			facade(face, a + 0.12, a + 0.6, 0, 31, 33, DARKWOOD)
		"cuadro":
			facade(face, a, a + 1.4, 0, 22, 38, DARKWOOD)
			facade(face, a + 0.1, a + 1.3, 0, 24, 36, func(u: float, z: float) -> Color:
				return Color("f2a33a") if z > 7 and absf(u - 10) < 3 else (Color("e4785a") if z > 5 else (Color("3f8f86") if int(u + z) % 4 else Color("5fb0a5"))))
		"poster":
			facade(face, a, a + 0.9, 0, 21, 38, Painter.shade(Color("f7f0dd"), k))
			facade(face, a + 0.1, a + 0.8, 0, 26, 36, func(u: float, z: float) -> Color: return [Color("e4572e"), Color("3fa7a0"), Color("f2c14e")][int(u / 4 + z / 4) % 3])
			facade(face, a + 0.15, a + 0.75, 0, 23, 24, Color("33363f"))
		"cartel":
			var cols := [Color("d8452f"), Color("3f6fb5"), Color("4f9a45")]
			facade(face, a, a + 1.6, 0, 26, 38, cols[int(a * 7) % 3])
			facade(face, a + 0.1, a + 1.5, 0, 27, 37, Painter.shade(cols[int(a * 7) % 3], 1.25))
			var t: String = ["OFERTA", "FRIO", "RICO"][int(a * 5) % 3]
			facade(face, a + 0.2, a + 1.45, 0, 30, 35, label(t, 20, 5, WHITE, Color(1, 1, 1, 0)))
		"menu":
			facade(face, a - 0.5, a + 1.3, 0, 21, 39, DARKWOOD)
			facade(face, a - 0.4, a + 1.2, 0, 23, 37, func(u: float, z: float) -> Color: return WHITE if int(z) % 3 == 1 and int(u) % 23 > 2 and n2(u, z / 3) > 0.25 else Color("2f4a40"))
		"reloj":
			var x := P.sx(a + 0.4, 0) if face == "L" else P.sx(0, a + 0.4)
			var y := P.sy(a + 0.4, 0, 33) if face == "L" else P.sy(0, a + 0.4, 33)
			P.ellipse(x, y, 5, 6, DARKWOOD)
			P.ellipse(x, y, 4, 5, WHITE)
			P.line(int(x), int(y), int(x), int(y) - 3, Painter.OUT)
			P.line(int(x), int(y), int(x) + 2, int(y), Painter.OUT)

# --- objetos --------------------------------------------------------------------

var plist := {} ## id -> [w, d, solid, flat, callable]

func prop(id: String, w: float, d: float, solid: bool, draw: Callable, flat := false, h := 0) -> void:
	plist[id] = [w, d, solid, flat, draw, h]

func props() -> void:
	_props_street()
	_props_home()
	_props_work()
	_vehicles()
	Painter.gb = true
	for id: String in plist:
		var q: Array = plist[id]
		P = Painter.new(400, 340, 200, 160)
		P.dep = maxf(1.0, (q[0] + q[1]) / 2.0)
		P.rng.seed = hash(id)
		(q[4] as Callable).call()
		dump("p_" + id, P, {"w": q[0], "d": q[1], "solid": q[2], "flat": q[3]})
	Painter.gb = false
	print("objetos ", plist.size())

func tree(cx: float, cy: float, trunk: int, blobs: Array, c: Color, tc := DARKWOOD) -> void:
	P.shadow(cx, cy, 0.9)
	var x := P.sx(cx, cy)
	var y := P.sy(cx, cy)
	for j in trunk:
		var w := 5 if j < 4 else 3
		P.rect(int(x) - w / 2, int(y) - j, w, 1, tc if j % 5 else Painter.shade(tc, 0.8))
		P.px(int(x) - w / 2, int(y) - j, Painter.shade(tc, 1.3))
	for b in blobs: P.blob(x + b[0], y - trunk + b[1], b[2], b[3], b[4] if b.size() > 4 else c, 0.55)

func _props_street() -> void:
	prop("palma", 1, 1, true, func() -> void:
		P.shadow(0.5, 0.5, 0.7)
		var x := P.sx(0.5, 0.5)
		var y := P.sy(0.5, 0.5)
		var tx := x
		for j in 58:
			tx = x + sin(j / 58.0 * 1.4) * 7.0
			P.rect(int(tx) - 2, int(y) - j, 4 if j < 10 else 3, 1, Color("a9835a") if j % 4 else Color("7d5c3f"))
		var ty := y - 58
		for a in 9:
			var ang := -0.35 + a * (PI + 0.7) / 8.0
			var dx := cos(ang)
			var len := 25.0 + (a % 3) * 2
			for t in int(len):
				var f := t / len
				var px_ := tx - dx * t
				var py := ty - sin(ang) * t * 0.62 + f * f * 17.0
				var c := Color("57a84a") if a % 2 == 0 else Color("3f8a45")
				var wd := int(6.0 * (1.0 - absf(f - 0.45) * 1.5)) + 1
				for q in wd: P.px(int(px_), int(py) + q, Painter.shade(c, 1.2) if q == 0 else (c if (t + q) % 3 else Painter.shade(c, 0.75)))
		for q in [[-3, 1], [2, 2], [0, 4]]: P.ellipse(tx + q[0], ty + q[1], 2.4, 2.4, Color("8a5a35")))
	prop("framboyan", 1, 1, true, func() -> void:
		tree(0.5, 0.5, 30, [[-13, 2, 14, 9], [13, 2, 14, 9], [0, -5, 20, 11], [-6, -10, 12, 7], [8, -9, 12, 7]], Color("e0482f"), Color("8a6a50"))
		var x := int(P.sx(0.5, 0.5))
		var y := int(P.sy(0.5, 0.5)) - 32
		for i in 60:
			var a := P.rng.randf() * TAU
			var r := sqrt(P.rng.randf())
			P.rect(x + int(cos(a) * r * 24), y + int(sin(a) * r * 11), 2, 1, [Color("5a9a45"), Color("ff8a4a"), Color("ffb35a")][i % 3]))
	prop("mango", 1, 1, true, func() -> void:
		tree(0.5, 0.5, 26, [[-10, 3, 13, 10], [10, 3, 13, 10], [0, -6, 17, 13]], Color("3f8a45"))
		for q in [[-9, -20], [6, -24], [12, -18], [-2, -16], [-14, -26]]: P.ellipse(P.sx(0.5, 0.5) + q[0], P.sy(0.5, 0.5) + q[1], 2, 2.6, Color("f2a33a")))
	prop("arbusto", 1, 1, true, func() -> void:
		P.shadow(0.5, 0.5, 0.6)
		P.blob(195, 163, 7, 6, LEAF, 0.6); P.blob(206, 164, 7, 6, Color("5aa84e"), 0.6); P.blob(200, 159, 8, 7, LEAF, 0.6)
		for q in [[196, 158], [204, 156], [207, 163], [193, 164]]: P.rect(q[0], q[1], 2, 2, Color("f277a0")))
	prop("flores", 1, 1, false, func() -> void:
		for i in 16:
			var x := 190 + P.rng.randi() % 21
			var y := 163 + P.rng.randi() % 9
			P.rect(x, y, 1, 4, LEAF)
			P.rect(x - 1, y - 1, 3, 2, [Color("ffd24a"), Color("f277a0"), Color("fff4d6"), Color("e4572e")][i % 4]))
	prop("jardinera", 3, 1, true, func() -> void:
		P.box(0, 0.15, 0, 3, 0.7, 7, Color("cfc4b2"))
		for i in 7: P.blob(P.sx(0.3 + i * 0.4, 0.5), P.sy(0.3 + i * 0.4, 0.5, 9), 5, 4.5, LEAF if i % 2 else Color("7ab84f"), 0.6))
	prop("poste", 1, 1, true, func() -> void:
		P.shadow(0.5, 0.5, 0.35)
		P.cyl(0.5, 0.5, 0, 0.13, 84, Color("a08a72"))
		P.box(0.45, -0.4, 74, 0.1, 1.8, 3, DARKWOOD)
		P.cyl(0.72, 0.42, 58, 0.2, 12, Color("8d979c"))
		P.rect(197, 124, 7, 5, Color("e8dcc0")))
	prop("farol", 1, 1, true, func() -> void:
		P.shadow(0.5, 0.5, 0.3)
		P.cyl(0.5, 0.5, 0, 0.18, 4, Color("3a4a52"))
		P.cyl(0.5, 0.5, 3, 0.07, 40, Color("3a4a52"))
		P.box(0.32, 0.32, 43, 0.36, 0.36, 8, Color("ffe9a8"))
		P.box(0.26, 0.26, 51, 0.48, 0.48, 2, Color("3a4a52")))
	prop("banco", 2, 1, true, func() -> void:
		P.box(0.15, 0.3, 0, 0.12, 0.5, 6, METAL); P.box(1.7, 0.3, 0, 0.12, 0.5, 6, METAL)
		P.box(0.05, 0.22, 8, 1.9, 0.1, 9, WOOD)
		P.box(0.05, 0.3, 6, 1.9, 0.5, 2, WOOD))
	prop("basurero", 1, 1, true, func() -> void:
		P.cyl(0.5, 0.5, 0, 0.28, 13, Color("3f8a5a")); P.ellipse(200, 156, 3.4, 1.7, Color("24382e")))
	prop("tablero", 1, 1, true, func() -> void:
		P.box(0.1, 0.5, 0, 0.1, 0.1, 30, DARKWOOD); P.box(0.85, 0.5, 0, 0.1, 0.1, 30, DARKWOOD)
		P.box(0, 0.5, 13, 1.05, 0.12, 16, WOOD)
		for q in [[0.1, 16, "fff4d6"], [0.45, 18, "f7a8b8"], [0.72, 15, "bfe8f0"], [0.3, 22, "f7d154"]]: P.left(q[0], q[0] + 0.24, 0.63, q[1], q[1] + 5, Color(q[2]))
		P.box(-0.1, 0.42, 29, 1.25, 0.3, 3, Color("c9584a")))
	prop("mesa_domino", 2, 2, true, func() -> void:
		P.shadow(1, 1, 0.9)
		for q in [[0.35, 0.95], [1.6, 0.95], [0.95, 0.3], [0.95, 1.6]]: P.cyl(q[0], q[1], 0, 0.2, 7, Color("e8743b"))
		P.box(0.9, 0.9, 0, 0.2, 0.2, 10, METAL)
		P.box(0.5, 0.5, 10, 1.0, 1.0, 2, Color("3f8a5a"))
		for q in [[0.7, 0.8], [0.95, 0.9], [1.1, 0.7], [0.8, 1.1], [1.15, 1.1]]: P.box(q[0], q[1], 12, 0.18, 0.1, 1, WHITE))
	prop("columpio", 3, 1, true, func() -> void:
		for x in [0.1, 2.8]:
			P.box(x, 0.1, 0, 0.1, 0.1, 30, Color("e4572e")); P.box(x, 0.8, 0, 0.1, 0.1, 30, Color("e4572e"))
		P.box(0.1, 0.45, 30, 2.8, 0.1, 2, Color("e4572e"))
		for x in [0.8, 1.9]:
			P.box(x, 0.47, 8, 0.04, 0.04, 22, METAL); P.box(x + 0.35, 0.47, 8, 0.04, 0.04, 22, METAL)
			P.box(x - 0.02, 0.35, 7, 0.45, 0.25, 2, Color("3f6fb5")))
	for side in 2:
		prop(["aro", "aro_o"][side], 1, 1, true, func() -> void:
			P.shadow(0.5, 0.5, 0.4)
			P.cyl(0.5, 0.5, 0, 0.12, 50, METAL)
			if side == 0:
				P.box(0.2, -0.1, 40, 0.1, 1.2, 18, WHITE)
				P.right(0.3, 0.7, 0.31, 43, 50, Color("e4572e"))
				var x := P.sx(-0.15, 0.5)
				var y := P.sy(-0.15, 0.5, 43)
				P.ellipse(x, y, 6, 3, Color("e4572e")); P.ellipse(x, y, 4, 2, Color("5a3a3a"))
				for i in 5: P.rect(int(x) - 5 + i * 2, int(y) + 2, 1, 6, Color(1, 1, 1, 0.8))
			else:
				P.box(0.7, -0.1, 40, 0.1, 1.2, 18, WHITE)
				P.right(0.3, 0.7, 0.81, 43, 50, Color("e4572e"))
				var x := P.sx(1.15, 0.5)
				var y := P.sy(1.15, 0.5, 43)
				P.ellipse(x, y, 6, 3, Color("e4572e")); P.ellipse(x, y, 4, 2, Color("5a3a3a"))
				for i in 5: P.rect(int(x) - 5 + i * 2, int(y) + 2, 1, 6, Color(1, 1, 1, 0.8)))
	prop("grada", 3, 1, true, func() -> void:
		P.box(0, 0.5, 0, 3, 0.5, 7, Color("c9b99c")); P.box(0, 0, 0, 3, 0.5, 14, Color("d9caae")))
	prop("parada", 3, 1, true, func() -> void:
		for x in [0.1, 2.8]: P.box(x, 0.1, 0, 0.12, 0.12, 34, Color("3f6fb5"))
		P.box(0.1, 0.1, 6, 2.8, 0.06, 20, Color(0.7, 0.9, 0.95, 0.5))
		P.box(0.4, 0.35, 0, 2.0, 0.4, 7, WOOD)
		P.box(-0.1, -0.1, 34, 3.2, 1.1, 3, Color("3f6fb5"))
		P.left(0.8, 2.3, 1.0, 34, 41, Color("f7d154"))
		P.left(0.85, 2.25, 1.0, 35, 40, label("PARADA", 22.4, 5, Color("2b3a4a"), Color("f7d154"))))
	prop("metro", 3, 2, true, func() -> void:
		P.box(0, 0, 0, 3, 2, 3, Color("cfc4b2"))
		P.box(0, 0, 3, 0.2, 2, 24, Color("dfe5e8")); P.box(0, 0, 3, 3, 0.2, 24, Color("dfe5e8"))
		P.top(0.3, 2.8, 0.3, 1.8, 3, func(u: float, _v: float) -> Color: return Painter.shade(Color("4a4a58"), 1.0 - u / 70.0) if int(u) % 5 else Color("8a8a98"))
		P.box(-0.1, -0.1, 27, 3.2, 1.3, 4, Color("2f8f6f"))
		P.box(2.7, 1.7, 0, 0.12, 0.12, 40, METAL)
		P.box(2.45, 1.7, 34, 0.7, 0.12, 12, Color("2f8f6f"))
		P.left(2.6, 3.0, 1.83, 37, 42, label("M", 6.4, 5, WHITE, Color("2f8f6f"))))
	prop("fuente", 3, 3, true, func() -> void:
		P.cyl(1.5, 1.5, 0, 1.45, 7, Color("d9cdb8"), Color("e8dfcc"))
		P.ellipse(P.sx(1.5, 1.5), P.sy(1.5, 1.5, 7), 20, 10, Color("5fb8cc"))
		P.ellipse(P.sx(1.5, 1.5) - 4, P.sy(1.5, 1.5, 8), 10, 4, Color("8fd6e0"))
		P.cyl(1.5, 1.5, 6, 0.3, 14, Color("d9cdb8"))
		P.cyl(1.5, 1.5, 20, 0.7, 3, Color("d9cdb8"), Color("8fd6e0"))
		for i in 12:
			var a := i * TAU / 12
			P.line(200 + int(cos(a) * 3), 156, 200 + int(cos(a) * 15), 172 + int(sin(a) * 7), Color(0.85, 0.97, 1, 0.75)))
	prop("tendedero", 3, 1, true, func() -> void:
		P.box(0.05, 0.45, 0, 0.1, 0.1, 26, DARKWOOD); P.box(2.85, 0.45, 0, 0.1, 0.1, 26, DARKWOOD)
		P.box(0.1, 0.48, 25, 2.8, 0.03, 1, WHITE)
		for q in [[0.3, 0.4, 11, "e4572e"], [0.8, 0.5, 13, "f4ecdc"], [1.4, 0.35, 9, "3f6fb5"], [1.85, 0.5, 12, "f2c14e"], [2.45, 0.3, 8, "d9568a"]]: P.left(q[0], q[0] + q[1], 0.52, 25 - q[2], 25, Color(q[3])))
	prop("tinaco", 1, 1, true, func() -> void: tank(0.5, 0.5, 0, Color("3f6fb5")))
	prop("cajas", 1, 1, true, func() -> void:
		P.box(0.05, 0.1, 0, 0.6, 0.6, 9, Color("d8452f")); P.box(0.1, 0.15, 9, 0.55, 0.55, 8, Color("f2c14e")); P.box(0.55, 0.5, 0, 0.42, 0.42, 8, Color("3f6fb5"))
		for i in 3: P.ellipse(196 + i * 4, 153 - (i % 2), 2, 2, Color("7ab84f")))
	prop("llantas", 1, 1, true, func() -> void:
		for i in 4:
			P.cyl(0.5, 0.5, i * 5, 0.4, 5, Color("37343f"), Color("4d4a57"))
		P.ellipse(200, 148, 3, 1.5, Color("1d1b22")))
	prop("carrito", 2, 1, true, func() -> void:
		for x in [0.35, 1.5]: P.ellipse(P.sx(x, 0.95), P.sy(x, 0.95, 4), 3.5, 4.5, Color("37343f")); P.ellipse(P.sx(x, 0.95), P.sy(x, 0.95, 4), 1.5, 2, METAL)
		P.box(0.1, 0.1, 6, 1.8, 0.8, 13, Color("f2c14e"))
		P.left(0.1, 1.9, 0.9, 10, 13, Color("d8452f"))
		P.box(0.2, 0.2, 19, 1.3, 0.6, 8, Color(0.8, 0.95, 1, 0.55))
		for i in 4: P.ellipse(196 + i * 4, 148 + i * 2, 3, 1.8, Color("d98f3f"))
		P.box(0.15, 0.15, 27, 0.08, 0.08, 14, WOOD); P.box(1.8, 0.15, 27, 0.08, 0.08, 14, WOOD)
		P.slope(-0.1, 2.1, -0.1, 44, 1.2, 36, func(u: float, _v: float) -> Color: return Color("d8452f") if int(u) / 6 % 2 == 0 else WHITE))
	prop("cancha", 11, 8, false, func() -> void:
		var L := Color("f4ecdc")
		var line := func(u: float, v: float) -> Color:
			var x := u / 16.0
			var y := v / 16.0
			var on := absf(x - 0.3) < 0.05 or absf(x - 10.7) < 0.05 or absf(y - 0.3) < 0.05 or absf(y - 7.7) < 0.05 or absf(x - 5.5) < 0.05
			if absf(Vector2(x - 5.5, y - 4.0).length() - 1.1) < 0.06: on = true
			for s in 2:
				var ax := 0.3 if s == 0 else 10.7
				var dx := absf(x - ax)
				if (dx < 2.6 and (absf(y - 2.9) < 0.05 or absf(y - 5.1) < 0.05)) or (absf(dx - 2.6) < 0.05 and absf(y - 4) < 1.1): on = true
				if dx > 0.2 and absf(Vector2(x - ax, y - 4).length() - 3.4) < 0.06: on = true
				if dx < 2.6 and absf(y - 4) < 1.1 and not on: return Color("d9774a")
			if x < 0.3 or x > 10.7 or y < 0.3 or y > 7.7: return Color(0, 0, 0, 0)
			return L if on else Color(0, 0, 0, 0)
		P.top(0, 11, 0, 8, 0, line), true)

func _props_home() -> void:
	prop("cama_sencilla", 1, 2, true, func() -> void:
		P.box(0.05, 0, 0, 0.9, 0.12, 15, DARKWOOD); P.box(0.05, 0.1, 0, 0.9, 1.85, 5, WOOD); P.box(0.08, 0.12, 5, 0.84, 1.8, 4, WHITE)
		P.box(0.08, 0.7, 5, 0.86, 1.24, 5, Color("e4785a")); P.box(0.15, 0.15, 9, 0.65, 0.4, 3, Color("fbf6ea")))
	prop("cama_doble", 2, 2, true, func() -> void:
		P.box(0, 0, 0, 2, 0.12, 20, DARKWOOD); P.box(0.05, 0.1, 0, 1.9, 1.85, 5, WOOD); P.box(0.08, 0.12, 5, 1.84, 1.8, 5, WHITE)
		P.box(0.06, 0.75, 5, 1.9, 1.2, 6, Color("3f8f86")); P.box(0.06, 1.35, 11, 1.9, 0.25, 1, Color("f2c14e"))
		P.box(0.2, 0.15, 10, 0.7, 0.42, 3, Color("fbf6ea")); P.box(1.1, 0.15, 10, 0.7, 0.42, 3, Color("fbf6ea")))
	prop("escritorio", 2, 1, true, func() -> void:
		P.box(0.05, 0.1, 0, 0.1, 0.8, 13, DARKWOOD); P.box(1.4, 0.1, 0, 0.5, 0.8, 13, WOOD); P.box(0, 0.05, 13, 2, 0.9, 2, WOOD)
		P.box(0.4, 0.3, 15, 0.5, 0.35, 2, Color("e4572e")); P.box(0.45, 0.32, 17, 0.45, 0.33, 2, Color("3f6fb5")); P.box(1.5, 0.2, 15, 0.1, 0.1, 9, METAL); P.box(1.3, 0.2, 23, 0.4, 0.25, 3, Color("f2c14e")))
	prop("computadora", 2, 1, true, func() -> void:
		P.box(0.05, 0.1, 0, 0.1, 0.8, 13, METAL); P.box(1.85, 0.1, 0, 0.1, 0.8, 13, METAL); P.box(0, 0.05, 13, 2, 0.9, 2, WOOD)
		P.box(0.45, 0.2, 15, 0.9, 0.1, 2, Color("2b2f3a")); P.box(0.4, 0.18, 17, 1.0, 0.1, 13, Color("2b2f3a")); P.left(0.46, 1.34, 0.29, 19, 28, Color("7fe0d8"))
		P.left(0.55, 1.0, 0.3, 25, 26, WHITE); P.left(0.55, 1.2, 0.3, 22, 23, WHITE)
		P.box(0.5, 0.55, 15, 0.8, 0.25, 1, Color("dfe4e4")); P.box(1.5, 0.15, 0, 0.35, 0.6, 12, Color("33363f")))
	prop("abanico", 1, 1, true, func() -> void:
		P.cyl(0.5, 0.5, 0, 0.26, 2, METAL); P.cyl(0.5, 0.5, 2, 0.05, 20, METAL)
		P.ellipse(200, 141, 8, 9, Color("dfe4e4")); P.ellipse(200, 141, 7, 8, Color("5fa8b8"))
		for a in 4: P.line(200, 141, 200 + int(cos(a * PI / 2 + 0.5) * 6), 141 + int(sin(a * PI / 2 + 0.5) * 7), WHITE, 2))
	for v in 2:
		prop(["sofa", "sofa_f"][v], 2, 1, true, func() -> void:
			var c: Color = [Color("3f8f86"), Color("c97f5c")][v]
			P.box(0, 0.05, 0, 2, 0.25, 18, c); P.box(0, 0.05, 0, 0.25, 0.9, 12, c); P.box(0.25, 0.3, 0, 1.5, 0.6, 7, Painter.shade(c, 1.08)); P.box(1.75, 0.05, 0, 0.25, 0.9, 12, c)
			P.box(0.3, 0.32, 7, 0.45, 0.2, 7, Color("f2c14e")); P.left(0.98, 1.02, 0.9, 0, 7, Painter.shade(c, 0.7)))
	prop("tv", 2, 1, true, func() -> void:
		P.box(0, 0.1, 0, 2, 0.7, 9, DARKWOOD); P.left(0.95, 1.0, 0.8, 1, 8, Painter.shade(DARKWOOD, 0.7)); P.box(0.8, 0.35, 9, 0.4, 0.2, 2, Color("22242e")); P.box(0.2, 0.35, 11, 1.6, 0.12, 18, Color("22242e"))
		P.left(0.27, 1.73, 0.48, 13, 27, func(u: float, z: float) -> Color: return Color("6bab4c") if z < 6 else (Color("8fd0e8") if int(u + z) % 13 > 1 else WHITE)))
	prop("planta", 1, 1, true, func() -> void:
		P.cyl(0.5, 0.5, 0, 0.24, 8, Color("c97f5c"))
		for a in 9:
			var an := -PI * a / 8.0
			P.line(200, 158, 200 + int(cos(an) * 9), 154 + int(sin(an) * 14), LEAF if a % 2 else Color("7ab84f"), 2))
	prop("alfombra", 2, 2, false, func() -> void:
		P.top(0, 2, 0, 2, 0, func(u: float, v: float) -> Color:
			var m := int(minf(minf(u, 31 - u), minf(v, 31 - v)))
			if m < 2: return Color("f4ecdc") if int(u + v) % 2 else Color("c8443f")
			if m < 5: return Color("3f8f86")
			if m < 7: return Color("f2c14e")
			return Color("c8443f") if (absi(int(u) - 16) + absi(int(v) - 16)) % 8 < 4 else Color("e4785a")), true)
	prop("lampara", 1, 1, true, func() -> void:
		P.cyl(0.5, 0.5, 0, 0.2, 2, DARKWOOD); P.cyl(0.5, 0.5, 2, 0.05, 24, DARKWOOD); P.cyl(0.5, 0.5, 25, 0.32, 10, Color("ffe2a0")))
	prop("estante", 2, 1, true, func() -> void:
		P.box(0, 0.1, 0, 2, 0.55, 36, DARKWOOD)
		for s in 3:
			P.left(0.08, 1.92, 0.65, 2 + s * 11, 11 + s * 11, func(u: float, z: float) -> Color:
				var b := int(u) / 3
				var hh := 6 + int(n2(b, s, 4) * 3)
				if z > hh or int(u) % 3 == 2: return Color("3f271d")
				return [Color("e4572e"), Color("3f6fb5"), Color("f2c14e"), Color("4f9a45"), Color("d9568a"), WHITE][int(n2(b, s, 1) * 6) % 6]))
	prop("radio", 1, 1, true, func() -> void:
		P.box(0.1, 0.2, 0, 0.8, 0.6, 22, Color("2b2f3a"))
		for z in [6, 16]: P.ellipse(P.sx(0.5, 0.8), P.sy(0.5, 0.8, z), 4, 4.5, Color("5b6070")); P.ellipse(P.sx(0.5, 0.8), P.sy(0.5, 0.8, z), 2, 2, Color("e4572e")))
	prop("mesa", 2, 1, true, func() -> void:
		for q in [[0.1, 0.1], [1.8, 0.1], [0.1, 0.8], [1.8, 0.8]]: P.box(q[0], q[1], 0, 0.1, 0.1, 12, DARKWOOD)
		P.box(0, 0, 12, 2, 1, 2, WOOD); P.box(0.4, 0.3, 14, 1.2, 0.4, 0.6, WHITE); P.cyl(1.0, 0.5, 14, 0.14, 6, Color("5fa8b8")); P.blob(P.sx(1, 0.5), P.sy(1, 0.5, 23), 4, 4, Color("f277a0"), 0.6))
	prop("nevera", 1, 1, true, func() -> void:
		P.box(0.08, 0.1, 0, 0.84, 0.75, 34, Color("e8ece6")); P.left(0.08, 0.92, 0.85, 22, 23, Color("a9b4b8")); P.left(0.16, 0.22, 0.86, 25, 31, METAL); P.left(0.16, 0.22, 0.86, 13, 20, METAL); P.left(0.5, 0.7, 0.86, 26, 29, Color("e4572e")))
	prop("estufa", 1, 1, true, func() -> void:
		P.box(0.02, 0.05, 0, 0.96, 0.85, 15, WHITE); P.left(0.15, 0.85, 0.9, 3, 10, Color("37343f")); P.left(0.1, 0.9, 0.9, 12, 13, Color("c8443f"))
		P.cyl(0.32, 0.4, 15, 0.2, 6, METAL); P.cyl(0.72, 0.6, 15, 0.17, 3, Color("37343f")))
	prop("meseta", 2, 1, true, func() -> void:
		P.box(0, 0.05, 0, 2, 0.85, 14, Color("e0a94a")); P.left(0.98, 1.02, 0.9, 1, 13, Color("a8693c")); P.box(0, 0, 14, 2, 0.95, 2, Color("e8ece6")); P.top(0.4, 1.0, 0.25, 0.7, 16, METAL); P.box(1.4, 0.3, 16, 0.4, 0.3, 4, Color("f2a33a")))
	prop("ropero", 1, 1, true, func() -> void:
		P.box(0.02, 0.05, 0, 0.96, 0.7, 36, WOOD); P.left(0.49, 0.52, 0.75, 2, 34, DARKWOOD); P.left(0.4, 0.45, 0.76, 16, 20, Color("f4c95a")); P.left(0.56, 0.61, 0.76, 16, 20, Color("f4c95a")))

func _props_work() -> void:
	prop("mostrador", 2, 1, true, func() -> void:
		P.box(0, 0.1, 0, 2, 0.7, 15, Color("c97f4a")); P.left(0, 2, 0.8, 4, 11, func(u: float, _z: float) -> Color: return Color("e8b06a") if int(u) % 8 else Color("a8693c")); P.box(0, 0.05, 15, 2, 0.8, 2, Color("f0dcb8")))
	prop("caja_reg", 1, 1, true, func() -> void:
		P.box(0, 0.1, 0, 1, 0.7, 15, Color("c97f4a")); P.box(0, 0.05, 15, 1, 0.8, 2, Color("f0dcb8")); P.box(0.25, 0.25, 17, 0.5, 0.45, 5, Color("4a5060")); P.box(0.3, 0.25, 22, 0.4, 0.1, 6, Color("4a5060")); P.left(0.34, 0.66, 0.36, 23, 27, Color("8ff0a8")))
	for v in 2:
		prop(["estanteria", "gondola"][v], [2, 3][v], 1, true, func() -> void:
			var w: float = [2, 3][v]
			var h: int = [38, 24][v]
			P.box(0, 0.05, 0, w, 0.6, h, Color("b98a5a") if v == 0 else Color("dfe4e4"))
			for s in h / 12:
				P.left(0.05, w - 0.05, 0.65, 2 + s * 12, 13 + s * 12, func(u: float, z: float) -> Color:
					var b := int(u) / 5
					if int(u) % 5 == 4 or z > 5 + int(n2(b, s, 2) * 4): return Color("5a3f30") if v == 0 else Color("a9b4b8")
					var c: Color = [Color("e4572e"), Color("f2c14e"), Color("4f9a45"), Color("3f6fb5"), WHITE, Color("d9568a")][int(n2(b, s, 7) * 6) % 6]
					return Painter.shade(c, 1.2) if int(z) in [2, 3] else c))
	prop("refrigerador", 1, 1, true, func() -> void:
		P.box(0.02, 0.05, 0, 0.96, 0.75, 38, Color("d8452f")); P.left(0.1, 0.9, 0.8, 4, 31, func(u: float, z: float) -> Color:
			if int(z) % 7 == 0: return METAL
			return [Color("7a3a24"), Color("4f9a45"), Color("f2a33a"), Color("5fb8cc")][int(z) / 7 % 4] if int(u) % 3 != 2 and int(z) % 7 < 5 else Color("bfe8f0"))
		P.left(0.1, 0.9, 0.8, 32, 37, WHITE))
	prop("sacos", 1, 1, true, func() -> void:
		P.blob(194, 164, 8, 8, Color("e0cfa8"), 0.15); P.blob(206, 165, 8, 8, Color("d3bf93"), 0.15); P.blob(200, 154, 8, 7, Color("e8dab8"), 0.15); P.rect(197, 153, 6, 2, Color("c8443f")))
	prop("platanos", 1, 1, true, func() -> void:
		P.box(0.05, 0.1, 0, 0.9, 0.8, 9, WOOD)
		for i in 9: P.ellipse(190 + (i * 7) % 20, 155 + (i % 3) * 3, 4, 1.8, Color("7ab84f") if i % 3 else Color("f2d14e")))
	prop("exhibidor", 2, 1, true, func() -> void:
		P.box(0, 0.05, 0, 2, 0.7, 10, Color("33415f")); P.box(0, 0.05, 10, 2, 0.7, 18, Color(0.75, 0.93, 0.97, 0.45))
		for i in 4: P.left(0.15 + i * 0.45, 0.4 + i * 0.45, 0.76, 13, 21, [Color("2b2f3a"), Color("e4572e"), Color("dfe4e4"), Color("7fe0d8")][i])
		P.box(0, 0.05, 28, 2, 0.7, 2, Color("5fe0d0")))
	prop("archivo", 1, 1, true, func() -> void:
		P.box(0.1, 0.1, 0, 0.8, 0.7, 28, METAL)
		for s in 3: P.left(0.15, 0.85, 0.8, 2 + s * 9, 9 + s * 9, Color("b4bfc6")); P.left(0.42, 0.58, 0.81, 6 + s * 9, 7 + s * 9, Color("37343f")))
	prop("banco_trabajo", 3, 1, true, func() -> void:
		P.box(0.05, 0.1, 0, 0.15, 0.7, 13, METAL); P.box(2.8, 0.1, 0, 0.15, 0.7, 13, METAL); P.box(0, 0.05, 13, 3, 0.85, 2, WOOD)
		P.box(0.3, 0.25, 15, 0.7, 0.5, 6, Color("4a5060")); P.top(0.4, 0.9, 0.32, 0.68, 21, Color("3f8a5a")); P.box(1.4, 0.3, 15, 0.6, 0.1, 10, Color("22242e")); P.left(1.45, 1.95, 0.41, 17, 24, Color("5f86c2"))
		P.box(2.3, 0.3, 15, 0.4, 0.3, 4, Color("e4572e")); P.box(0.1, 0.05, 15, 2.8, 0.06, 14, Color("5a6b8a"))
		for i in 6: P.left(0.3 + i * 0.4, 0.38 + i * 0.4, 0.12, 27, 28, Color("f2c14e")))
	prop("pcs", 2, 1, true, func() -> void:
		P.box(0.05, 0.2, 0, 0.45, 0.65, 17, Color("dcd6c4")); P.box(0.6, 0.2, 0, 0.45, 0.65, 15, Color("4a4f5c")); P.box(1.2, 0.2, 0, 0.7, 0.55, 12, Color("dcd6c4")); P.left(1.28, 1.82, 0.75, 3, 10, Color("4d6a60")); P.box(0.1, 0.25, 17, 0.4, 0.5, 5, METAL))
	prop("silla_barbero", 1, 1, true, func() -> void:
		P.cyl(0.5, 0.5, 0, 0.32, 3, METAL); P.cyl(0.5, 0.5, 3, 0.1, 6, METAL); P.box(0.2, 0.2, 9, 0.6, 0.6, 4, Color("c8443f")); P.box(0.2, 0.15, 13, 0.6, 0.15, 15, Color("c8443f")); P.box(0.12, 0.25, 13, 0.1, 0.5, 5, METAL); P.box(0.78, 0.25, 13, 0.1, 0.5, 5, METAL))
	prop("espejo", 2, 1, true, func() -> void:
		P.box(0, 0.02, 0, 2, 0.4, 14, Color("f4ecdc")); P.box(0.15, 0.02, 14, 1.7, 0.08, 24, Color("f4c95a")); P.left(0.24, 1.76, 0.11, 16, 36, func(u: float, z: float) -> Color: return Color("d8f2f4") if int(u + z) % 18 < 5 else Color("9fd4dc"))
		for i in 4: P.box(0.3 + i * 0.35, 0.18, 14, 0.12, 0.12, 5, [Color("e4572e"), Color("3f6fb5"), Color("4f9a45"), WHITE][i]))
	prop("herramientas", 2, 1, true, func() -> void:
		P.box(0, 0.05, 0, 2, 0.6, 18, Color("c8443f"))
		for s in 3: P.left(0.1, 1.9, 0.65, 2 + s * 5, 6 + s * 5, Color("e0705a")); P.left(0.8, 1.2, 0.66, 4 + s * 5, 5 + s * 5, METAL)
		P.box(0.05, 0.03, 18, 1.9, 0.05, 18, Color("5b617d"))
		for i in 6: P.left(0.2 + i * 0.3, 0.28 + i * 0.3, 0.1, 21, 26 + (i % 3) * 3, Color("d8dee0")))
	prop("elevador", 4, 2, true, func() -> void:
		P.box(0.2, 0, 0, 0.25, 0.25, 40, Color("f2c14e")); P.box(3.5, 0, 0, 0.25, 0.25, 40, Color("f2c14e"))
		P.box(0.3, 0.4, 12, 3.3, 0.2, 2, METAL); P.box(0.3, 1.4, 12, 3.3, 0.2, 2, METAL)
		_car(0.35, 0.3, 14, Color("5f86c2"), true))
	prop("mesa_lectura", 2, 1, true, func() -> void:
		P.box(0.1, 0.1, 0, 0.12, 0.8, 12, DARKWOOD); P.box(1.78, 0.1, 0, 0.12, 0.8, 12, DARKWOOD); P.box(0, 0, 12, 2, 1, 2, Color("b8794a"))
		P.box(0.3, 0.35, 14, 0.5, 0.4, 1, WHITE); P.box(1.2, 0.2, 14, 0.4, 0.4, 4, Color("3f6fb5")); P.box(0.95, 0.4, 14, 0.08, 0.08, 9, METAL); P.box(0.8, 0.32, 22, 0.36, 0.25, 4, Color("4f9a45")))
	prop("cafetera", 2, 1, true, func() -> void:
		P.box(0, 0.05, 0, 2, 0.8, 15, Color("7a4a35")); P.box(0, 0.02, 15, 2, 0.88, 2, Color("e8ece6")); P.box(0.25, 0.2, 17, 0.8, 0.5, 11, METAL); P.left(0.35, 0.95, 0.7, 19, 23, Color("37343f")); P.box(1.3, 0.3, 17, 0.5, 0.35, 5, Color("f2c14e"))
		for i in 3: P.cyl(1.35 + i * 0.18, 0.7, 17, 0.08, 3, WHITE))
	prop("mesa_redonda", 1, 1, true, func() -> void:
		P.shadow(0.5, 0.5, 0.6); P.cyl(0.5, 0.5, 0, 0.08, 11, DARKWOOD); P.cyl(0.5, 0.5, 11, 0.46, 2, Color("d98f5a")); P.cyl(0.4, 0.45, 13, 0.1, 4, WHITE); P.cyl(0.62, 0.6, 13, 0.08, 6, Color("f2a33a")))
	prop("pupitre", 1, 1, true, func() -> void:
		P.box(0.15, 0.55, 0, 0.7, 0.1, 5, METAL); P.box(0.15, 0.5, 5, 0.7, 0.4, 2, Color("3f6fb5")); P.box(0.15, 0.85, 7, 0.7, 0.08, 9, Color("3f6fb5")); P.box(0.1, 0.05, 11, 0.8, 0.45, 2, WOOD); P.box(0.12, 0.1, 0, 0.08, 0.08, 11, METAL); P.box(0.8, 0.1, 0, 0.08, 0.08, 11, METAL))
	prop("pizarra", 2, 1, true, func() -> void:
		P.box(0.1, 0.2, 0, 0.1, 0.1, 34, DARKWOOD); P.box(1.8, 0.2, 0, 0.1, 0.1, 34, DARKWOOD); P.box(0, 0.18, 12, 2, 0.1, 22, DARKWOOD)
		P.left(0.08, 1.92, 0.29, 14, 32, func(u: float, z: float) -> Color:
			if (int(z) in [4, 9, 14]) and int(u) > 3 and int(u) < 24 and n2(u, z) > 0.3: return Color("e8f0e0")
			return Color("2f6a55")))
	prop("ventanilla", 2, 1, true, func() -> void:
		P.box(0, 0.1, 0, 2, 0.7, 16, Color("2d5a4a")); P.box(0, 0.05, 16, 2, 0.8, 2, Color("f0ece4")); P.box(0.05, 0.4, 18, 1.9, 0.05, 18, Color(0.75, 0.93, 0.95, 0.45)); P.box(0, 0.38, 36, 2, 0.1, 2, Color("f4d98a")))
	prop("cubiculo", 2, 1, true, func() -> void:
		P.box(0, 0, 0, 2, 0.08, 26, Color("7f98ab")); P.box(0, 0.1, 13, 2, 0.8, 2, Color("e8e2d4")); P.box(0.05, 0.1, 0, 0.1, 0.75, 13, METAL); P.box(1.85, 0.1, 0, 0.1, 0.75, 13, METAL)
		P.box(0.5, 0.2, 15, 0.9, 0.08, 13, Color("22242e")); P.left(0.56, 1.34, 0.29, 17, 26, Color("2b3550"))
		for i in 4: P.left(0.62, 0.8 + n2(i, 2) * 0.45, 0.3, 18 + i * 2, 19 + i * 2, [Color("8ff0a8"), Color("ffd24a"), Color("7fe0d8"), Color("f277a0")][i])
		P.box(0.55, 0.55, 15, 0.7, 0.22, 1, WHITE))
	prop("pesas", 2, 1, true, func() -> void:
		P.box(0.3, 0.3, 0, 1.4, 0.4, 8, Color("2b2f3a")); P.box(0.3, 0.3, 8, 1.4, 0.4, 2, Color("ff8a3c")); P.box(0.4, 0.1, 0, 0.1, 0.1, 22, METAL); P.box(0.4, 0.85, 0, 0.1, 0.1, 22, METAL)
		P.box(0.42, -0.2, 21, 0.08, 1.4, 2, METAL); P.cyl(0.46, -0.1, 16, 0.12, 11, Color("37343f")); P.cyl(0.46, 1.1, 16, 0.12, 11, Color("37343f")))
	prop("caminadora", 2, 1, true, func() -> void:
		P.box(0, 0.15, 0, 1.8, 0.7, 5, Color("2b2f3a")); P.top(0.15, 1.6, 0.25, 0.75, 5, Color("4a5060")); P.box(0.05, 0.15, 5, 0.08, 0.08, 22, METAL); P.box(0.05, 0.75, 5, 0.08, 0.08, 22, METAL); P.box(0, 0.15, 26, 0.2, 0.7, 7, Color("ff8a3c")); P.right(0.3, 0.7, 0.21, 28, 32, Color("7fe0d8")))
	prop("bici_exp", 2, 1, true, func() -> void: _bike(0.1, 0.5, true))

# --- vehículos ---------------------------------------------------------------

func wheel(x: float, y: float, z: float, r: float) -> void:
	P.dep = x + y
	P.ellipse(P.sx(x, y), P.sy(x, y, z), r, r * 1.15, Color("2b2830"))
	P.ellipse(P.sx(x, y), P.sy(x, y, z), r * 0.45, r * 0.5, Color("c4c8cc"))

## Vehículo a lo largo del eje x. front: el frente mira hacia +x (cara derecha visible).
func _car(x: float, y: float, z: float, c: Color, front: bool) -> void:
	P.box(x, y, z + 4, 2.7, 1.2, 9, c)
	var cx := x + (0.55 if front else 0.75)
	P.box(cx, y + 0.1, z + 13, 1.4, 1.0, 9, Color("6fb0c0"), c)
	P.left(cx + 0.66, cx + 0.74, y + 1.1, z + 13, z + 22, c)
	P.left(x + 0.1, x + 2.6, y + 1.2, z + 8, z + 9, Painter.shade(c, 0.78))
	for q in [0.15, 0.85]: P.right(y + q, y + q + 0.22, x + 2.7, z + 8, z + 11, Color("fff2b8") if front else Color("ff5a4a"))
	P.right(y + 0.42, y + 0.8, x + 2.7, z + 5, z + 8, WHITE)
	P.right(y, y + 1.2, x + 2.7, z + 4, z + 5, METAL)
	wheel(x + 0.55, y + 1.2, z + 4, 4.5)
	wheel(x + 2.15, y + 1.2, z + 4, 4.5)

func _bike(x: float, y: float, _front: bool) -> void:
	for q in [0.3, 1.4]:
		var cx := P.sx(x + q, y)
		var cy := P.sy(x + q, y, 6)
		P.dep = x + q + y
		P.ellipse(cx, cy, 5.5, 6.5, Color("2b2830"))
		P.hole(cx, cy, 4.4, 5.4)
		for a in 8: P.line(cx, cy, cx + cos(a * PI / 4) * 4.6, cy + sin(a * PI / 4) * 5.6, Color("a9b0b4"), 0.5)
		P.px(int(cx), int(cy), METAL)
	var a := Vector2(P.sx(x + 0.3, y), P.sy(x + 0.3, y, 6))
	var b := Vector2(P.sx(x + 1.4, y), P.sy(x + 1.4, y, 6))
	var s := Vector2(P.sx(x + 0.55, y), P.sy(x + 0.55, y, 15))
	var h := Vector2(P.sx(x + 1.2, y), P.sy(x + 1.2, y, 16))
	var m := Vector2(P.sx(x + 0.8, y), P.sy(x + 0.8, y, 6))
	var c := Color("e4572e")
	for l in [[a, m], [m, h], [s, h], [s, m], [a, s], [b, h]]: P.line(int(l[0].x), int(l[0].y), int(l[1].x), int(l[1].y), c, 2)
	P.rect(int(s.x) - 3, int(s.y) - 3, 6, 2, Color("2b2830"))
	P.line(int(h.x), int(h.y), int(h.x), int(h.y) - 5, METAL, 2)
	P.rect(int(h.x) - 4, int(h.y) - 6, 7, 2, Color("2b2830"))

func _moto(x: float, y: float, c: Color, front: bool) -> void:
	wheel(x + 0.25, y + 0.1, 5, 5)
	wheel(x + 1.45, y + 0.1, 5, 5)
	P.box(x + 0.35, y - 0.08, 5, 0.9, 0.2, 6, Color("5b6070"))
	var tank_x := x + (0.8 if front else 0.45)
	P.box(tank_x, y - 0.12, 11, 0.5, 0.28, 5, c)
	P.box(x + (0.15 if front else 0.8), y - 0.12, 11, 0.7, 0.28, 3, Color("2b2830"))
	var hx := x + (1.25 if front else 0.4)
	P.box(hx, y - 0.05, 8, 0.1, 0.1, 13, METAL)
	P.box(hx, y - 0.3, 20, 0.1, 0.65, 2, Color("2b2830"))
	if front: P.box(hx + 0.1, y - 0.12, 15, 0.12, 0.25, 5, Color("fff2b8"))
	else: P.right(y - 0.1, y + 0.12, x + 1.52, 9, 12, Color("ff5a4a"))

func _vehicles() -> void:
	prop("carro_est", 3, 2, true, func() -> void:
		P.ellipse(P.sx(1.5, 0.9), P.sy(1.5, 0.9), 34, 13, Color(0.1, 0.08, 0.2, 0.25)); _car(0.1, 0.3, 0, Color("c8443f"), true))
	prop("motor_est", 2, 1, true, func() -> void: _moto(0.1, 0.5, Color("3f6fb5"), true))
	for f in 2:
		var fr := f == 0
		var s: String = ["_a", "_b"][f]
		var cols := {"carro_rojo": "d8452f", "carro_azul": "3f7fc0", "carro_blanco": "eee6d6", "carro": "35b0a7"}
		for id: String in cols:
			prop("v_" + id + s, 2.7, 1.2, true, func() -> void:
				P.ellipse(P.sx(1.35, 0.6), P.sy(1.35, 0.6), 32, 12, Color(0.1, 0.08, 0.2, 0.25)); _car(0, 0, 0, Color(cols[id]), fr))
		prop("v_guagua" + s, 4.2, 1.5, true, func() -> void:
			P.ellipse(P.sx(2.1, 0.75), P.sy(2.1, 0.75), 48, 18, Color(0.1, 0.08, 0.2, 0.25))
			P.box(0, 0, 4, 4.2, 1.5, 26, Color("f2c14e"), Color("fbf3e2"))
			P.left(0, 4.2, 1.5, 4, 11, Color("3f8f86")); P.right(0, 1.5, 4.2, 4, 11, Painter.shade(Color("3f8f86"), 0.76))
			for i in 5: P.left(0.2 + i * 0.8, 0.82 + i * 0.8, 1.5, 16, 26, Color("6fb0c0")); P.left(0.25 + i * 0.8, 0.45 + i * 0.8, 1.51, 17, 25, Color("a9dbe0"))
			P.right(0.12, 1.38, 4.2, 15, 27, Color("6fb0c0") if fr else Color("5a8f9c"))
			for q in [0.1, 1.15]: P.right(q, q + 0.25, 4.21, 8, 11, Color("fff2b8") if fr else Color("ff5a4a"))
			P.box(0.5, 0.3, 30, 1.4, 0.9, 4, WOOD); P.box(2.4, 0.4, 30, 0.8, 0.6, 5, Color("4f9a45"))
			wheel(0.8, 1.5, 4, 5); wheel(3.3, 1.5, 4, 5))
		prop("v_motor" + s, 1.8, 0.4, true, func() -> void:
			P.ellipse(P.sx(0.85, 0.2), P.sy(0.85, 0.2), 17, 6, Color(0.1, 0.08, 0.2, 0.25)); _moto(0, 0.2, Color("d8452f"), fr))
		prop("v_bicicleta" + s, 1.8, 0.4, true, func() -> void: _bike(0, 0.2, fr))

# --- iconos ------------------------------------------------------------------

func icons() -> void:
	var list := {}
	var i := func(id: String, f: Callable) -> void: list[id] = f
	var bottle := func(c: Color, cap: Color) -> void:
		P.rect(10, 5, 4, 4, c); P.rect(8, 9, 8, 13, c); P.rect(9, 10, 2, 10, Painter.shade(c, 1.4)); P.rect(10, 3, 4, 2, cap); P.rect(8, 13, 8, 4, WHITE)
	i.call("agua", func() -> void: bottle.call(Color("8fd6e8"), Color("3f6fb5")))
	i.call("refresco", func() -> void: bottle.call(Color("7a3a24"), Color("e4572e")))
	i.call("botella", func() -> void: bottle.call(Color("5fa86a"), Color("c9a03c")); P.rect(16, 14, 5, 8, Color("bfe0c4")))
	i.call("cafe", func() -> void: P.rect(5, 11, 12, 9, WHITE); P.rect(17, 13, 3, 4, WHITE); P.ellipse(11, 11, 6, 2, Color("5a3423")); P.rect(4, 20, 14, 2, Color("dcd2bd")); P.rect(9, 4, 1, 4, Color(1, 1, 1, 0.7)); P.rect(13, 5, 1, 3, Color(1, 1, 1, 0.7)))
	i.call("jugo", func() -> void: P.rect(7, 7, 10, 15, Color("ffc23c")); P.rect(7, 7, 10, 3, Color("fff2c8")); P.rect(8, 10, 2, 11, Color("ffe08a")); P.line(14, 8, 18, 2, Color("e4572e"), 2))
	i.call("pan_agua", func() -> void: P.blob(12, 14, 10, 6, Color("d9984f"), 0.1); P.line(6, 13, 9, 11, Color("f7dba0"), 2); P.line(11, 13, 14, 10, Color("f7dba0"), 2); P.line(16, 13, 18, 11, Color("f7dba0"), 2))
	i.call("mango", func() -> void: P.blob(12, 13, 7, 9, Color("f2a33a"), 0.15); P.ellipse(15, 15, 3, 5, Color(0.9, 0.35, 0.25, 0.5)); P.line(12, 5, 14, 2, DARKWOOD, 2); P.ellipse(17, 4, 4, 2, LEAF))
	i.call("platano", func() -> void:
		for k in 3: P.line(5 + k * 3, 5 + k, 9 + k * 4, 19, Color("7ab84f"), 4); P.line(5 + k * 3, 5 + k, 8 + k * 4, 18, Color("a6d86a"), 1))
	i.call("salami", func() -> void: P.line(5, 17, 17, 7, Color("b8433a"), 6); P.ellipse(19, 9, 4, 5, Color("e07a68")); P.rect(18, 7, 1, 1, WHITE); P.rect(20, 10, 1, 1, WHITE))
	i.call("arroz", func() -> void: P.rect(6, 5, 12, 17, Color("f4ecdc")); P.rect(6, 5, 12, 3, Color("c8443f")); P.rect(8, 11, 8, 6, Color("4f9a45")); P.rect(10, 13, 4, 2, WHITE))
	i.call("habichuelas", func() -> void: P.rect(6, 5, 12, 17, Color("d8b98a")); P.rect(6, 5, 12, 3, Color("8a5a35")); P.ellipse(10, 13, 2.5, 1.8, Color("9c2f2f")); P.ellipse(14, 16, 2.5, 1.8, Color("9c2f2f")); P.ellipse(13, 11, 2, 1.5, Color("b8433a")))
	i.call("pollo", func() -> void: P.blob(10, 13, 8, 7, Color("f0c89a"), 0.1); P.line(16, 8, 20, 4, WHITE, 3); P.ellipse(21, 4, 2, 2, WHITE))
	i.call("empanada", func() -> void:
		P.blob(12, 15, 10, 8, Color("e0a04a"), 0.1)
		P.img.fill_rect(Rect2i(0, 16 * RES, 24 * RES, 8 * RES), Color(0, 0, 0, 0))
		for x in range(2, 22, 3): P.rect(x, 15, 2, 2, Color("b87432")))
	i.call("yaniqueque", func() -> void: P.blob(12, 13, 10, 8, Color("eebf6a"), 0.5); P.ellipse(9, 11, 2, 1.5, Color("c98a3a")); P.ellipse(15, 14, 2.4, 1.6, Color("c98a3a")))
	i.call("helado", func() -> void: P.blob(12, 9, 6, 6, Color("fff6ea"), 0.1); P.ellipse(9, 7, 1.5, 1.5, Color("f7a8b8")); P.line(7, 13, 12, 22, Color("d9984f"), 2); P.line(17, 13, 12, 22, Color("d9984f"), 2); P.rect(9, 14, 7, 4, Color("d9984f")); P.rect(11, 18, 3, 3, Color("d9984f")))
	var plate := func(a: Color, b: Color, c: Color) -> void:
		P.ellipse(12, 15, 11, 6, WHITE); P.ellipse(12, 14, 9, 4.5, Color("e2dac8")); P.blob(8, 12, 4.5, 3.6, a, 0.3); P.blob(15, 13, 4.5, 3, b, 0.2); P.ellipse(13, 10, 3, 2, c)
	i.call("mangu", func() -> void: plate.call(Color("e8c86a"), Color("c8503f"), Color("d9568a")))
	i.call("bandera", func() -> void: plate.call(Color("fff6ea"), Color("8c2f2f"), Color("c98a4a")))
	i.call("sancocho", func() -> void: P.ellipse(12, 11, 10, 4, Color("d9984f")); P.rect(2, 11, 20, 5, Color("c8443f")); P.ellipse(12, 16, 10, 5, Color("c8443f")); P.ellipse(12, 11, 9, 3, Color("e0a04a")); P.ellipse(9, 11, 2, 1, Color("7ab84f")); P.ellipse(15, 11, 2.4, 1.2, Color("f2d14e")))
	i.call("calmante", func() -> void: P.rect(5, 7, 14, 14, WHITE); P.rect(10, 9, 4, 10, Color("d8452f")); P.rect(7, 12, 10, 4, Color("d8452f")))
	i.call("vitaminas", func() -> void: P.rect(7, 8, 10, 14, Color("f2a33a")); P.rect(6, 4, 12, 4, WHITE); P.rect(7, 12, 10, 5, WHITE); P.rect(11, 13, 2, 3, Color("4f9a45")))
	i.call("flores", func() -> void:
		P.line(12, 22, 8, 10, LEAF, 2); P.line(12, 22, 12, 8, LEAF, 2); P.line(12, 22, 17, 10, LEAF, 2)
		P.blob(7, 9, 4, 4, Color("d9568a"), 0.1); P.blob(17, 9, 4, 4, Color("7a5cc0"), 0.1); P.blob(12, 6, 4.5, 4.5, Color("ffd24a"), 0.1); P.rect(11, 5, 2, 2, Color("8a5a35")); P.rect(9, 17, 7, 3, Color("e4572e")))
	i.call("libro", func() -> void: P.rect(5, 4, 14, 17, Color("3f6fb5")); P.rect(7, 4, 2, 17, Color("2f4f85")); P.rect(11, 8, 6, 2, Color("f4d98a")); P.rect(6, 20, 13, 2, WHITE))
	i.call("domino", func() -> void: P.rect(4, 7, 8, 14, WHITE); P.rect(4, 13, 8, 1, METAL); P.rect(7, 9, 2, 2, Painter.OUT); P.rect(5, 16, 2, 2, Painter.OUT); P.rect(9, 18, 2, 2, Painter.OUT); P.rect(13, 4, 8, 14, Color("fbf6ea")); P.rect(13, 10, 8, 1, METAL); P.rect(14, 5, 2, 2, Painter.OUT); P.rect(18, 8, 2, 2, Painter.OUT); P.rect(16, 13, 2, 2, Painter.OUT))
	i.call("gorra", func() -> void: P.ellipse(11, 12, 8, 7, Color("d8452f")); P.rect(3, 12, 20, 3, Color("a83a2c")); P.rect(3, 15, 21, 6, Color(0, 0, 0, 0)); P.ellipse(8, 8, 2.5, 1.5, Color("f08a6a")); P.rect(10, 9, 4, 3, WHITE))
	i.call("audifonos", func() -> void:
		for a in 24: P.rect(12 + int(cos(-a * PI / 23) * 8) - 1, 12 + int(sin(-a * PI / 23) * 8), 3, 3, Color("33363f"))
		P.rect(2, 12, 5, 8, Color("35b0a7")); P.rect(18, 12, 5, 8, Color("35b0a7")))
	i.call("pulsera", func() -> void:
		for a in 20: P.ellipse(12 + cos(a * TAU / 20) * 8, 13 + sin(a * TAU / 20) * 6, 1.6, 1.6, Color("d9984f") if a % 2 else Color("f2c14e"))
		P.ellipse(12, 19, 3, 2.6, Color("4fc4dc")); P.rect(11, 18, 1, 1, WHITE))
	# interfaz
	i.call("ui_moneda", func() -> void: P.ellipse(12, 12, 9, 9, Color("d99a2a")); P.ellipse(12, 12, 7.5, 7.5, Color("ffd24a")); P.text("$", 11, 10, Color("9a6414")); P.rect(7, 7, 2, 3, Color("fff2b8")))
	i.call("ui_energia", func() -> void: P.line(14, 2, 7, 12, Color("ffd24a"), 4); P.rect(7, 11, 10, 3, Color("ffd24a")); P.line(15, 12, 9, 21, Color("ffd24a"), 3))
	i.call("ui_comida", func() -> void: P.rect(6, 3, 1, 6, WHITE); P.rect(8, 3, 1, 6, WHITE); P.rect(10, 3, 1, 6, WHITE); P.rect(6, 9, 5, 2, WHITE); P.rect(8, 11, 2, 10, WHITE); P.rect(15, 3, 3, 10, WHITE); P.rect(16, 13, 2, 8, WHITE))
	i.call("ui_bienestar", func() -> void: P.ellipse(8, 9, 5, 5, Color("e8506a")); P.ellipse(16, 9, 5, 5, Color("e8506a")); P.line(4, 12, 12, 20, Color("e8506a"), 3); P.line(18, 12, 12, 19, Color("e8506a"), 3); P.rect(7, 10, 11, 6, Color("e8506a")); P.ellipse(7, 7, 2, 2, Color("ffb0b8")))
	i.call("ui_telefono", func() -> void: P.rect(6, 1, 12, 22, Color("2b2f3a")); P.rect(7, 4, 10, 15, Color("7fe0d8")); P.rect(8, 6, 4, 4, Color("e4572e")); P.rect(13, 6, 3, 4, Color("f2c14e")); P.rect(8, 12, 8, 2, WHITE); P.rect(11, 20, 2, 2, METAL))
	i.call("ui_mochila", func() -> void: P.rect(8, 2, 8, 4, Color("8a4a2f")); P.rect(4, 6, 16, 16, Color("e4785a")); P.rect(4, 6, 16, 3, Color("f29a78")); P.rect(7, 13, 10, 7, Color("c9584a")); P.rect(11, 14, 2, 3, Color("f4c95a")))
	i.call("ui_mano", func() -> void: P.rect(9, 3, 3, 11, WHITE); P.rect(12, 8, 3, 6, WHITE); P.rect(15, 9, 3, 6, WHITE); P.rect(6, 12, 12, 8, WHITE); P.rect(4, 10, 3, 6, WHITE))
	i.call("ui_mapa", func() -> void: P.rect(2, 5, 7, 15, Color("9fd08a")); P.rect(9, 4, 6, 15, Color("f0e2c4")); P.rect(15, 5, 7, 15, Color("8fd0e8")); P.ellipse(13, 9, 3, 3, Color("d8452f")); P.rect(12, 11, 2, 5, Color("d8452f")))
	i.call("ui_mensaje", func() -> void: P.rect(2, 4, 20, 13, WHITE); P.rect(5, 17, 4, 4, WHITE); P.rect(5, 8, 14, 2, Color("3f8f86")); P.rect(5, 12, 9, 2, Color("3f8f86")))
	i.call("ui_contactos", func() -> void: P.ellipse(12, 8, 5, 5, Color("f0c89a")); P.ellipse(12, 21, 9, 7, Color("7a5cc0")))
	i.call("ui_calendario", func() -> void:
		P.rect(3, 4, 18, 17, WHITE); P.rect(3, 4, 18, 5, Color("d8452f"))
		for a in 9: P.rect(6 + (a % 3) * 5, 11 + (a / 3) * 3, 2, 2, Color("37343f")))
	i.call("ui_empleo", func() -> void: P.rect(8, 4, 8, 3, DARKWOOD); P.rect(3, 7, 18, 13, WOOD); P.rect(3, 12, 18, 1, DARKWOOD); P.rect(10, 11, 4, 4, Color("f4c95a")))
	i.call("ui_banco", func() -> void: P.line(3, 9, 12, 3, WHITE, 2); P.line(12, 3, 21, 9, WHITE, 2); P.rect(3, 9, 19, 2, WHITE); P.rect(5, 11, 3, 8, WHITE); P.rect(11, 11, 3, 8, WHITE); P.rect(17, 11, 3, 8, WHITE); P.rect(3, 19, 19, 3, WHITE))
	i.call("ui_mision", func() -> void: P.rect(5, 2, 14, 20, Color("fff4d6")); P.rect(7, 6, 10, 1, WOOD); P.rect(7, 9, 10, 1, WOOD); P.line(8, 15, 11, 18, Color("4f9a45"), 2); P.line(11, 18, 17, 12, Color("4f9a45"), 2))
	i.call("ui_negocio", func() -> void:
		P.rect(4, 11, 16, 11, WHITE); P.rect(10, 14, 5, 8, Color("8a4a2f")); P.rect(3, 4, 18, 7, WHITE)
		for a in 5: P.rect(3 + a * 4, 4, 2, 7, Color("d8452f")))
	i.call("ui_estudio", func() -> void: P.line(2, 9, 12, 4, Color("2b2f3a"), 2); P.line(12, 4, 21, 9, Color("2b2f3a"), 2); P.line(2, 9, 12, 14, Color("2b2f3a"), 2); P.line(12, 14, 21, 9, Color("2b2f3a"), 2); P.ellipse(12, 9, 7, 3.6, Color("2b2f3a")); P.rect(7, 13, 11, 5, Color("4a5060")); P.rect(20, 9, 1, 8, Color("f4c95a")))
	i.call("ui_casa", func() -> void: P.line(2, 12, 12, 3, Color("c9584a"), 3); P.line(12, 3, 20, 12, Color("c9584a"), 3); P.rect(5, 11, 14, 11, Color("8fc9b8")); P.rect(10, 15, 4, 7, Color("e8743b")); P.rect(8, 8, 8, 4, Color("8fc9b8")))
	i.call("ui_ajustes", func() -> void:
		for a in 8: P.ellipse(12 + cos(a * TAU / 8) * 8, 12 + sin(a * TAU / 8) * 8, 2.4, 2.4, METAL)
		P.ellipse(12, 12, 7.5, 7.5, METAL)
		P.hole(12, 12, 3, 3))
	i.call("ui_transporte", func() -> void: P.rect(2, 6, 20, 12, Color("f2c14e")); P.rect(4, 8, 4, 4, Color("6fb0c0")); P.rect(10, 8, 4, 4, Color("6fb0c0")); P.rect(16, 8, 4, 4, Color("6fb0c0")); P.rect(2, 14, 20, 2, Color("3f8f86")); P.ellipse(7, 19, 2.5, 2.5, Color("2b2830")); P.ellipse(17, 19, 2.5, 2.5, Color("2b2830")))
	i.call("ui_estrella", func() -> void: P.line(12, 2, 12, 20, Color("ffd24a"), 2); P.line(3, 9, 21, 9, Color("ffd24a"), 2); P.ellipse(12, 11, 6, 6, Color("ffd24a")); P.line(6, 20, 10, 14, Color("ffd24a"), 2); P.line(18, 20, 14, 14, Color("ffd24a"), 2))
	i.call("ui_bici", func() -> void: P.ellipse(6, 16, 4, 4, Color("e8ece6")); P.ellipse(18, 16, 4, 4, Color("e8ece6")); P.line(6, 16, 10, 9, Color("e4572e"), 2); P.line(10, 9, 16, 9, Color("e4572e"), 2); P.line(16, 6, 18, 16, Color("e4572e"), 2); P.line(10, 9, 12, 16, Color("e4572e"), 2))
	i.call("ui_pelota", func() -> void: P.blob(12, 12, 10, 10, Color("e8803a"), 0.05); P.rect(12, 2, 1, 20, Painter.OUT); P.rect(2, 12, 20, 1, Painter.OUT); P.line(5, 5, 8, 12, Painter.OUT); P.line(8, 12, 5, 19, Painter.OUT); P.line(19, 5, 16, 12, Painter.OUT); P.line(16, 12, 19, 19, Painter.OUT))
	i.call("ui_guardar", func() -> void: P.rect(3, 3, 18, 18, Color("3f6fb5")); P.rect(7, 3, 10, 7, WHITE); P.rect(13, 4, 2, 5, Color("3f6fb5")); P.rect(6, 13, 12, 8, WHITE); P.rect(8, 15, 8, 1, METAL); P.rect(8, 18, 8, 1, METAL))
	var n := list.size()
	var cols := 16
	var cell := 26 * RES
	var atlas := Image.create_empty(cols * cell, ceili(n / float(cols)) * cell, false, Image.FORMAT_RGBA8)
	var out := {}
	var k := 0
	for id: String in list:
		P = Painter.new(26, 26)
		var inner := Painter.new(24, 24)
		P = inner
		(list[id] as Callable).call()
		var at := Vector2i(k % cols * cell, k / cols * cell)
		atlas.blit_rect(inner.img, Rect2i(0, 0, 24 * RES, 24 * RES), at + Vector2i(RES, RES))
		out[id] = [at.x, at.y, cell]
		k += 1
	save(atlas, "ui/iconos.png")
	var f := FileAccess.open("res://assets/ui/iconos.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	# resplandor para luces nocturnas
	var g := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 32.0
			g.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - r, 0, 1), 2.0)))
	save(g, "ui/brillo.png")
	print("iconos ", n)

func app_icon() -> void:
	P = Painter.new(108, 108, 54, 40)
	lit = []
	var bg := func(p: Painter) -> void:
		for y in 108:
			var t := y / 108.0
			var c := Color("ffb35a").lerp(Color("e4572e"), clampf(t * 1.4, 0, 1)) if t < 0.62 else Color("3f8f86")
			p.rect(0, y, 108, 1, c)
		p.ellipse(54, 46, 24, 24, Color("ffe08a"))
		p.rect(0, 67, 108, 41, Color("3f8f86"))
		p.rect(0, 67, 108, 2, Color("5fb0a5"))
	var fg := func() -> void:
		var c := Color("3fa7a0")
		P.ox = 54; P.oy = 48
		walls(0, 0, 2.2, 2.0, 0, 24, c, "tabla")
		door("L", 0.75, 2.0, Color("e8743b"), 11, 17)
		win("R", 0.55, 2.2, 8, 11, 10)
		gable(0, 0, 2.2, 2.0, 24, 13, Color("c9584a"), c, "zinc", 0.25)
	bg.call(P)
	var back := P.img.duplicate() as Image
	P = Painter.new(108, 108, 54, 48)
	fg.call()
	P.outline()
	var front := P.img.duplicate() as Image
	var full := back.duplicate() as Image
	full.blend_rect(front, Rect2i(0, 0, 108 * RES, 108 * RES), Vector2i.ZERO)
	var icon := full.get_region(Rect2i(18 * RES, 18 * RES, 72 * RES, 72 * RES))
	var a := icon.duplicate() as Image
	a.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	save(a, "ui/icon.png")
	for q in [[back, "icon_fondo"], [front, "icon_frente"]]:
		q[0].resize(432, 432, Image.INTERPOLATE_LANCZOS)
		save(q[0], "ui/%s.png" % q[1])
	var mono := front.duplicate() as Image
	for y in 432:
		for x in 432:
			mono.set_pixel(x, y, Color(1, 1, 1, mono.get_pixel(x, y).a))
	save(mono, "ui/icon_mono.png")
