class_name PortraitPainter
extends RefCounted
## Retrato de 56x56 para diálogos y fichas, coherente con la figura pequeña.

const S := 56
static var _cache := {}

static func texture(look: Dictionary, mood := "") -> Texture2D:
	var key := str(look) + mood
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(paint(look, mood))
	return _cache[key]

static func paint(look: Dictionary, mood := "") -> Image:
	var p := Painter.new(S, S)
	var skin: Color = CharPainter.pick(CharPainter.SKINS, look.get("skin", 2))
	var hair: Color = CharPainter.pick(CharPainter.HAIRS, look.get("hair_color", 0))
	var shirt: Color = CharPainter.pick(CharPainter.SHIRTS, look.get("shirt", 0))
	var sk2 := Painter.shade(skin, 0.8)
	var hd := Painter.shade(hair, 0.7)
	var hl := Painter.shade(hair, 1.5)
	var style := str(look.get("hair", "corto"))
	# cabello por detrás
	match style:
		"largo": p.rect(11, 18, 34, 34, hair); p.rect(39, 20, 6, 32, hd)
		"corto_l": p.rect(11, 18, 34, 20, hair); p.rect(39, 20, 6, 18, hd)
		"afro": p.blob(28, 21, 24, 20, hair, 0.35)
		"rizos":
			for q in [[13, 20], [43, 20], [12, 28], [44, 28], [17, 12], [39, 12], [28, 9]]: p.blob(q[0], q[1], 7.5, 7.5, hair, 0.25)
		"trenzas":
			for x in [10, 14, 40, 44]:
				for k in 32: p.rect(x, 18 + k, 3, 1, hair if (k / 2) % 2 == 0 else hl)
		"mono": p.blob(28, 7, 8, 7, hair, 0.15)
	# hombros y cuello
	p.ellipse(28, 60, 22, 17, shirt)
	p.rect(36, 49, 8, 9, Color(Painter.shade(shirt, 0.6), 0.4))
	p.rect(23, 38, 10, 10, sk2)
	p.ellipse(28, 47, 7, 3.4, skin)
	if look.get("dress", false):
		p.ellipse(28, 47, 9, 4.5, skin)
	else:
		p.rect(20, 46, 3, 3, Painter.shade(shirt, 1.25))
		p.rect(33, 46, 3, 3, Painter.shade(shirt, 1.1))
	# cabeza
	p.ellipse(13, 28, 3.2, 4.2, skin)
	p.ellipse(43, 28, 3.2, 4.2, sk2)
	p.ellipse(28, 26, 15, 16.5, skin)
	for y in range(12, 43):
		for x in range(36, 44):
			var dx := (x + 0.5 - 28) / 15.0
			var dy := (y + 0.5 - 26) / 16.5
			if dx * dx + dy * dy <= 1.0: p.px(x, y, sk2)
	# rostro
	var dark := Color("2a1a20")
	for ex in [20, 32]:
		p.rect(ex, 25, 5, 4, Color("fffaf0"))
		p.rect(ex + 2, 25, 3, 4, dark)
		p.px(ex + 3, 26, Color.WHITE)
		p.rect(ex - 1, 24, 7, 1, dark)
		var by := 21 if mood != "triste" else 20
		p.rect(ex - 1, by, 7, 1 if look.get("dress", false) else 2, hd if hair.get_luminance() < 0.6 else Painter.shade(hair, 0.8))
	p.rect(28, 28, 2, 4, sk2)
	p.rect(26, 32, 5, 1, Painter.shade(skin, 0.68))
	p.ellipse(19, 33, 3, 2, Color(0.93, 0.35, 0.3, 0.22))
	p.ellipse(37, 33, 3, 2, Color(0.93, 0.35, 0.3, 0.22))
	if look.get("beard", false):
		for y in range(33, 43):
			for x in range(13, 44):
				var dx := (x + 0.5 - 28) / 15.0
				var dy := (y + 0.5 - 26) / 16.5
				if dx * dx + dy * dy <= 1.0 and not (x > 22 and x < 34 and y < 38 and y > 34): p.px(x, y, hair if x < 36 else hd)
	var lip := Color("8c3a36")
	match mood:
		"feliz":
			p.rect(23, 35, 11, 1, lip); p.rect(24, 36, 9, 2, Color("fff6ee")); p.rect(25, 38, 7, 1, lip)
		"triste":
			p.rect(25, 36, 7, 1, lip); p.px(24, 37, lip); p.px(32, 37, lip)
		_:
			p.rect(24, 36, 8, 1, lip); p.px(23, 35, lip); p.px(32, 35, lip); p.rect(26, 37, 4, 1, Painter.shade(skin, 0.7))
	if look.get("glasses", false):
		for gx in [17, 30]:
			p.rect(gx, 22, 10, 1, dark); p.rect(gx, 31, 10, 1, dark); p.rect(gx, 22, 1, 10, dark); p.rect(gx + 9, 22, 1, 10, dark)
			p.rect(gx + 1, 23, 8, 8, Color(0.75, 0.92, 1, 0.16))
		p.rect(27, 25, 3, 1, dark)
	# cabello por delante
	match style:
		"calvo":
			p.ellipse(24, 14, 6, 2.5, Color(1, 1, 1, 0.18))
			p.rect(13, 21, 2, 6, Color(hair, 0.6)); p.rect(41, 21, 2, 6, Color(hair, 0.6))
		"gorra":
			var g := Painter.shade(shirt, 0.85) if shirt.get_luminance() < 0.85 else Color("c8443f")
			p.ellipse(28, 14, 16, 9, g)
			p.rect(12, 14, 32, 4, g)
			p.rect(18, 17, 30, 3, Painter.shade(g, 0.65))
			p.ellipse(22, 9, 5, 2, Painter.shade(g, 1.3))
			p.rect(13, 20, 2, 6, hair); p.rect(41, 20, 2, 6, hd)
		_:
			var low := 17 if style != "degradado" else 15
			for y in range(6, low + 4):
				for x in range(11, 46):
					var dx := (x + 0.5 - 28) / 16.5
					var dy := (y + 0.5 - 25) / 17.5
					var edge := low + (2 if absi(x - 28) > 11 else 0) + int(sin(x * 0.9) * (1.2 if style in ["rizos", "afro"] else 0.4))
					if dx * dx + dy * dy <= 1.0 and y < edge: p.px(x, y, hair if x < 37 else hd)
			if style in ["corto", "largo", "corto_l", "mono"]:
				p.rect(20, 11, 9, 1, hl); p.rect(18, 13, 5, 1, hl)
			if style == "trenzas":
				for x in [18, 23, 28, 33, 38]: p.line(x, 9, x - (28 - x) / 5, 16, hl)
			if style == "degradado":
				p.rect(12, 18, 3, 7, Color(hair, 0.45)); p.rect(41, 18, 3, 7, Color(hair, 0.45))
			elif style in ["corto", "mono", "corto_l", "largo"]:
				p.rect(12, 17, 3, 8, hair); p.rect(41, 17, 3, 8, hd)
	p.outline()
	return p.img
