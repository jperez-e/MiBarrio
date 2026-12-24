class_name LookEditor
extends HBoxContainer
## Editor visual compartido por la creación de personaje, el ropero y la barbería.

var look := {}
var parts: Array = []
var _face: TextureRect
var _body: TextureRect
var _rows: VBoxContainer

func _init(l: Dictionary, which: Array) -> void:
	look = l
	parts = which

func _ready() -> void:
	add_theme_constant_override("separation", 24)
	_face = UiKit.tex(null, 200)
	_body = UiKit.tex(null, 190)
	add_child(UiKit.card(UiKit.vbox([_face, _body], 4), Color("f7c873"), 12))
	get_child(0).size_flags_horizontal = SIZE_SHRINK_BEGIN
	_rows = UiKit.vbox([], 12)
	add_child(_rows)
	_build()
	_update()

func _build() -> void:
	UiKit.clear(_rows)
	for p: String in parts:
		match p:
			"skin": _swatches("Tono de piel", "skin", CharPainter.SKINS)
			"hair_color": _swatches("Color de cabello", "hair_color", CharPainter.HAIRS)
			"shirt": _swatches("Ropa", "shirt", CharPainter.SHIRTS)
			"pants": _swatches("Pantalón", "pants", CharPainter.PANTS)
			"hair":
				var g := UiKit.grid(5, 8)
				for s: String in CharPainter.STYLES:
					var b := UiKit.small(UiKit.button(CharPainter.STYLE_NAMES[s], func() -> void: _pick("hair", s), "primary" if look.get("hair") == s else "ghost"), 104)
					b.add_theme_font_size_override("font_size", UiKit.fs(17))
					g.add_child(b)
				_rows.add_child(UiKit.vbox([UiKit.label("Peinado", 19), g], 4))
			"extras":
				var h := UiKit.hbox([], 8)
				for e: Array in [["glasses", "Lentes"], ["beard", "Barba"], ["dress", "Vestido"]]:
					h.add_child(UiKit.small(UiKit.button(e[1], func() -> void: _pick(e[0], not look.get(e[0], false)), "primary" if look.get(e[0], false) else "ghost"), 120))
				_rows.add_child(UiKit.vbox([UiKit.label("Detalles", 19), h], 4))

func _swatches(n: String, key: String, cols: Array) -> void:
	var h := UiKit.hbox([], 8)
	for i in cols.size():
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(50, 46)
		var on: bool = int(look.get(key, 0)) == i
		for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, UiKit.box(cols[i], 12, 5 if on else 2, UiKit.CORAL if on else Color(0, 0, 0, 0.3), 4))
		b.pressed.connect(func() -> void: _pick(key, i))
		h.add_child(b)
	_rows.add_child(UiKit.vbox([UiKit.label(n, 19), h], 4))

func _pick(k: String, v: Variant) -> void:
	look[k] = v
	Audio.play("clic", -8.0)
	_build()
	_update()

func _update() -> void:
	_face.texture = PortraitPainter.texture(look, "feliz")
	var t := AtlasTexture.new()
	t.atlas = CharPainter.sheet(look)
	t.region = Rect2(0, 0, CharPainter.W * CharPainter.S, CharPainter.H * CharPainter.S)
	_body.texture = t
