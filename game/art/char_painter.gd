class_name CharPainter
extends RefCounted
## Dibuja la hoja de animación de un personaje a partir de su apariencia. Resultado en caché.
## Hoja: 4 columnas (reposo, paso A, reposo, paso B) x 2 filas (de frente, de espaldas).

const W := 24
const H := 36
const SKINS := [Color("f3cfa8"), Color("e3b083"), Color("cf9563"), Color("b57a4a"), Color("8f5a36"), Color("6b3f26")]
const HAIRS := [Color("2a1c1f"), Color("4a2c20"), Color("7a4524"), Color("b5813c"), Color("a9a3a0"), Color("8c3b5c"), Color("2f5f8a")]
const SHIRTS := [Color("2f9e8f"), Color("e4572e"), Color("f2efe6"), Color("f2a33a"), Color("3f6fb5"), Color("d9568a"), Color("7a5cc0"), Color("6f9a45"), Color("33363f"), Color("c8443f")]
const PANTS := [Color("37527f"), Color("4a4a55"), Color("8a6a45"), Color("6b5a3a"), Color("2c2d3a"), Color("a04f3c")]
const STYLES := ["corto", "degradado", "afro", "rizos", "trenzas", "largo", "mono", "corto_l", "calvo", "gorra"]
const STYLE_NAMES := {"corto": "Corto", "degradado": "Degradado", "afro": "Afro", "rizos": "Rizos", "trenzas": "Trenzas", "largo": "Largo", "mono": "Moño", "corto_l": "Melena", "calvo": "Rapado", "gorra": "Gorra"}
static var _cache := {}

static func sheet(look: Dictionary) -> Texture2D:
	var key := str(look)
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(paint(look))
	return _cache[key]

static func pick(list: Array, i: Variant) -> Color:
	return list[posmod(int(i), list.size())]

static func paint(look: Dictionary) -> Image:
	var out := Image.create_empty(W * 4, H * 2, false, Image.FORMAT_RGBA8)
	for row in 2:
		for f in 4:
			var p := Painter.new(W, H)
			_figure(p, look, f, row == 1)
			p.outline()
			out.blit_rect(p.img, Rect2i(0, 0, W, H), Vector2i(f * W, row * H))
	return out

static func _figure(p: Painter, look: Dictionary, f: int, back: bool) -> void:
	var skin := pick(SKINS, look.get("skin", 2))
	var hair := pick(HAIRS, look.get("hair_color", 0))
	var shirt := pick(SHIRTS, look.get("shirt", 0))
	var pants := pick(PANTS, look.get("pants", 0))
	var shoe := Color("ece6da") if int(look.get("pants", 0)) != 4 else Color("5a3a2c")
	var sk2 := Painter.shade(skin, 0.8)
	var sh2 := Painter.shade(shirt, 0.76)
	var bob := -1 if f % 2 == 1 else 0
	var a := 0 if f % 2 == 0 else (1 if f == 1 else -1)
	var y := 2 + bob
	# piernas
	var dress: bool = look.get("dress", false)
	var leg := skin if dress else pants
	for side in 2:
		var s := 1 if side == 0 else -1
		var lx := 9 if side == 0 else 13
		var lift := 1 if a * s > 0 else 0
		var fw := a * s
		p.rect(lx, 25 + y - 2, 3, 8 - lift - bob, leg if side == 0 else Painter.shade(leg, 0.8))
		p.rect(lx + clampi(fw, 0, 1) - (1 if back and fw > 0 else 0), 32 - lift, 4 if not back else 3, 2, shoe if side == 0 else Painter.shade(shoe, 0.8))
	# torso
	p.rect(8, 16 + y - 1, 9, 10, shirt)
	p.rect(15, 16 + y - 1, 2, 10, sh2)
	p.rect(9, 24 + y - 1, 7, 1, sh2)
	if dress:
		p.rect(8, 23 + y, 9, 2, shirt)
		p.rect(7, 25 + y, 11, 3, shirt)
		p.rect(15, 23 + y, 3, 5, sh2)
		p.rect(8, 22 + y, 9, 1, Painter.shade(shirt, 1.25))
	elif not back:
		p.px(12, 16 + y - 1, sk2)
		p.px(13, 16 + y - 1, sk2)
		p.rect(10, 19 + y, 3, 1, Painter.shade(shirt, 1.25))
	# brazos
	p.rect(6, 17 + y - 1 + maxi(0, a), 2, 5, shirt)
	p.rect(6, 22 + y - 1 + maxi(0, a), 2, 3, skin)
	p.rect(17, 17 + y - 1 + maxi(0, -a), 2, 5, sh2)
	p.rect(17, 22 + y - 1 + maxi(0, -a), 2, 3, sk2)
	# cabeza
	p.rect(11, 14 + y, 4, 2, sk2)
	p.rect(8, 6 + y, 9, 9, skin)
	p.rect(7, 7 + y, 11, 6, skin)
	p.rect(16, 7 + y, 2, 6, sk2)
	p.rect(9, 14 + y, 8, 1, sk2)
	if not back:
		p.rect(11, 9 + y, 1, 2, Color("2a1a20"))
		p.rect(15, 9 + y, 1, 2, Color("2a1a20"))
		p.px(10, 9 + y, Color(1, 1, 1, 0.75))
		p.px(14, 9 + y, Color(1, 1, 1, 0.75))
		p.px(9, 11 + y, Color(0.9, 0.35, 0.3, 0.35))
		p.px(16, 11 + y, Color(0.9, 0.35, 0.3, 0.35))
		p.rect(12, 12 + y, 2, 1, Color("7a3530"))
		if look.get("beard", false):
			p.rect(9, 12 + y, 8, 3, hair)
			p.rect(12, 12 + y, 2, 1, Color("7a3530"))
		if look.get("glasses", false):
			for gx in [10, 14]:
				p.rect(gx, 8 + y, 3, 1, Color("23212e"))
				p.rect(gx, 11 + y, 3, 1, Color("23212e"))
			p.px(13, 9 + y, Color("23212e"))
	_hair(p, str(look.get("hair", "corto")), hair, y, back, shirt)

static func _hair(p: Painter, style: String, c: Color, y: int, back: bool, shirt: Color) -> void:
	var d := Painter.shade(c, 0.7)
	var l := Painter.shade(c, 1.45)
	match style:
		"calvo":
			p.rect(9, 5 + y, 6, 1, Painter.shade(c, 1.0) if false else Color(c, 0.35))
			if back: p.rect(8, 9 + y, 9, 3, Color(c, 0.55))
		"corto", "degradado":
			p.rect(8, 4 + y, 9, 3, c)
			p.rect(7, 5 + y, 11, 2 if style == "corto" else 1, c)
			p.rect(9, 4 + y, 4, 1, l)
			p.rect(7, 7 + y, 1, 2, c if style == "corto" else Color(c, 0.5))
			p.rect(17, 7 + y, 1, 2, d if style == "corto" else Color(c, 0.5))
			if back:
				p.rect(7, 6 + y, 11, 4, c)
				p.rect(8, 10 + y, 9, 2, d if style == "corto" else Color(c, 0.55))
		"afro":
			p.blob(12.5, 6.5 + y, 8.5, 7.0, c, 0.5)
			if not back:
				p.rect(9, 7 + y, 8, 1, d)
				_face_patch(p, y)
			else: p.blob(12.5, 9 + y, 8.0, 6.0, c, 0.5)
		"rizos":
			for q in [[8, 6], [11, 4], [14, 4], [17, 6], [7, 9], [18, 9]]:
				p.blob(q[0], q[1] + y, 3, 3, c, 0.3)
			if back:
				for q in [[9, 9], [13, 9], [16, 10], [11, 12]]: p.blob(q[0], q[1] + y, 3.4, 3.2, c, 0.3)
		"trenzas":
			p.rect(8, 4 + y, 9, 3, c)
			p.rect(7, 5 + y, 11, 2, c)
			for i in [9, 12, 15]: p.rect(i, 4 + y, 1, 3, l)
			for i in ([6, 18] if not back else [6, 9, 12, 15, 18]):
				for k in 10:
					p.rect(i, 7 + k + y, 1, 1, c if k % 2 == 0 else l)
			if back: p.rect(7, 6 + y, 11, 6, c)
		"largo", "corto_l":
			var n := 13 if style == "largo" else 8
			p.rect(8, 4 + y, 9, 3, c)
			p.rect(6, 6 + y, 2, n, c)
			p.rect(17, 6 + y, 2, n, d)
			p.rect(7, 5 + y, 11, 2, c)
			p.rect(9, 4 + y, 5, 1, l)
			if back:
				p.rect(7, 6 + y, 11, n, c)
				p.rect(14, 7 + y, 3, n - 2, d)
			else: p.rect(8, 7 + y, 3, 1, c)
		"mono":
			p.blob(12.5, 3 + y, 3.4, 3.0, c, 0.1)
			p.rect(8, 5 + y, 9, 2, c)
			p.rect(7, 6 + y, 1, 4, c)
			p.rect(17, 6 + y, 1, 4, d)
			if back: p.rect(7, 6 + y, 11, 6, c)
		"gorra":
			var g := Painter.shade(shirt, 0.85) if shirt.get_luminance() < 0.85 else Color("c8443f")
			if back:
				p.rect(8, 9 + y, 9, 3, c)
			p.rect(8, 3 + y, 9, 4, g)
			p.rect(7, 5 + y, 11, 2, g)
			p.rect(9, 3 + y, 4, 1, Painter.shade(g, 1.35))
			if not back: p.rect(10, 7 + y, 10, 1, Painter.shade(g, 0.65))

static func _face_patch(_p: Painter, _y: int) -> void:
	pass
