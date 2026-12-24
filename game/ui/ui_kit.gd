class_name UiKit
extends RefCounted
## Estilo visual común de la interfaz.

const INK := Color("24323c")
const CREAM := Color("fff6e3")
const SAND := Color("f3e3c3")
const TEAL := Color("1f7a75")
const DEEP := Color("17474f")
const CORAL := Color("e4572e")
const GOLD := Color("f2b33d")
const GOOD := Color("3f8f4a")
const BAD := Color("c23b32")
const MUTED := Color("7c6f5c")
static var _theme: Theme

static func fs(n: int) -> int:
	return int(n * float(Settings.get_v("text_scale")))

static func box(bg: Color, radius := 14, border := 0, bc := INK, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = bc
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s

static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font_size = 22
	for st: Array in [["normal", TEAL], ["hover", TEAL.lightened(0.08)], ["pressed", DEEP], ["focus", Color.TRANSPARENT], ["disabled", Color("b9ae98")]]:
		var b := box(st[1], 12, 0, INK, 10)
		b.content_margin_left = 18
		b.content_margin_right = 18
		if st[0] in ["normal", "hover"]:
			b.border_width_bottom = 4
			b.border_color = Color(st[1]).darkened(0.3)
		if st[0] == "disabled": b.border_width_bottom = 0
		t.set_stylebox(st[0], "Button", b)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: t.set_color(c, "Button", CREAM)
	t.set_color("font_disabled_color", "Button", Color("f6efdf"))
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", box(CREAM, 18, 4, DEEP, 0))
	t.set_stylebox("background", "ProgressBar", box(Color(0.14, 0.2, 0.24, 0.22), 6, 0, INK, 0))
	t.set_stylebox("fill", "ProgressBar", box(TEAL, 6, 0, INK, 0))
	t.set_stylebox("normal", "LineEdit", box(Color.WHITE, 10, 2, TEAL, 10))
	t.set_stylebox("focus", "LineEdit", box(Color.WHITE, 10, 3, CORAL, 10))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", MUTED)
	var sb := box(Color(0, 0, 0, 0.08), 5, 0, INK, 0)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	t.set_stylebox("scroll", "VScrollBar", sb)
	for g in ["grabber", "grabber_highlight", "grabber_pressed"]: t.set_stylebox(g, "VScrollBar", box(Color(0.12, 0.48, 0.46, 0.5), 5, 0, INK, 0))
	t.set_stylebox("slider", "HSlider", box(Color(0.14, 0.2, 0.24, 0.25), 6, 0, INK, 5))
	t.set_stylebox("grabber_area", "HSlider", box(TEAL, 6, 0, INK, 5))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(TEAL, 6, 0, INK, 5))
	var knob := Image.create_empty(36, 36, false, Image.FORMAT_RGBA8)
	for y in 36:
		for x in 36:
			var r := Vector2(x - 17.5, y - 17.5).length()
			if r < 17: knob.set_pixel(x, y, CORAL if r < 13 else CREAM)
	var kt := ImageTexture.create_from_image(knob)
	for g in ["grabber", "grabber_highlight"]: t.set_icon(g, "HSlider", kt)
	_theme = t
	return t

static func label(text: String, size := 22, color := INK, wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs(size))
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func button(text: String, cb: Callable, kind := "", icon_id := "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = Vector2(0, 54)
	b.add_theme_font_size_override("font_size", fs(22))
	if icon_id:
		b.icon = ArtDB.icon_big(icon_id)
		b.add_theme_constant_override("icon_max_width", 40)
	var c: Color = {"primary": CORAL, "gold": Color("c98a1c"), "ghost": Color("8a7f6b"), "good": GOOD, "bad": BAD}.get(kind, TEAL)
	if c != TEAL:
		for st in ["normal", "hover", "pressed"]:
			var s := box(c if st != "pressed" else c.darkened(0.25), 12, 0, INK, 10)
			s.content_margin_left = 18
			s.content_margin_right = 18
			if st != "pressed":
				s.border_width_bottom = 4
				s.border_color = c.darkened(0.3)
			b.add_theme_stylebox_override(st, s)
	b.pressed.connect(func() -> void:
		Audio.play("clic", -6.0)
		cb.call())
	return b

static func small(b: Button, w := 0) -> Button:
	b.custom_minimum_size = Vector2(w, 46)
	b.add_theme_font_size_override("font_size", fs(19))
	return b

static func icon(id: String, size := 44) -> TextureRect:
	return tex(ArtDB.icon(id), size)

static func tex(t: Texture2D, size := 44) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = Vector2(size, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func wide(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func hbox(kids: Array = [], sep := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	for k: Node in kids: h.add_child(k)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h

static func vbox(kids: Array = [], sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k: Node in kids: v.add_child(k)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

static func grid(cols: int, sep := 12) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", sep)
	g.add_theme_constant_override("v_separation", sep)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g

static func card(child: Control, bg := SAND, pad := 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, 14, 0, INK, pad))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(child)
	return p

static func bar(value: float, maxv := 100.0, color := TEAL, height := 16) -> ProgressBar:
	var p := ProgressBar.new()
	p.max_value = maxv
	p.value = value
	p.show_percentage = false
	p.custom_minimum_size = Vector2(80, height)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("fill", box(color, 6, 0, INK, 0))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func section(text: String) -> Label:
	return label(text.to_upper(), 18, CORAL)

static func stat_color(s: String, v: float) -> Color:
	if s == "estres": return GOOD if v < 40 else (GOLD if v < 70 else BAD)
	return GOOD if v > 50 else (GOLD if v > 22 else BAD)

static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

## Margen seguro (cámara perforada, bordes curvos) en unidades de interfaz.
static func safe(node: Control) -> Vector4:
	if not OS.has_feature("mobile"): return Vector4.ZERO
	var win := Vector2(DisplayServer.window_get_size())
	var a := DisplayServer.get_display_safe_area()
	var k := node.get_viewport_rect().size.x / maxf(1, win.x)
	return Vector4(maxf(0, a.position.x), maxf(0, a.position.y), maxf(0, win.x - a.end.x), maxf(0, win.y - a.end.y)) * k
