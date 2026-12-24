extends Control
## Creación del personaje en tres pasos. La apariencia nunca afecta capacidades.

var page := 0
var cfg := {"name": "", "look": {"skin": randi() % 6, "hair": "corto", "hair_color": 0, "shirt": randi() % 6, "pants": 0, "gender": ""}, "background": "familia", "aspiration": "negocio", "interests": [], "skills": {}}
var _body: VBoxContainer
var _title: Label
var _next: Button
var _note: Label
const DREAMS := {"negocio": ["Tener mi propio negocio", "Que tu nombre esté en el letrero."], "profesion": ["Dominar una profesión", "Estudiar, especializarte y ascender."], "comunidad": ["Levantar el barrio", "Que todos estén mejor."], "tranquilo": ["Vivir en paz", "Sin deudas, con buena gente cerca."], "arte": ["Dejar huella", "Crear algo que te sobreviva."]}

func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Diag.set_scene("creador")
	var bg := ColorRect.new()
	bg.color = UiKit.DEEP
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var s := UiKit.safe(self)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", int(40 + s.x))
	m.add_theme_constant_override("margin_right", int(40 + s.z))
	m.add_theme_constant_override("margin_top", int(18 + s.y))
	m.add_theme_constant_override("margin_bottom", int(18 + s.w))
	add_child(m)
	_title = UiKit.label("", 32, UiKit.CREAM)
	_body = UiKit.vbox([], 12)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.add_child(_body)
	var c := UiKit.card(sc, UiKit.CREAM, 20)
	c.size_flags_vertical = SIZE_EXPAND_FILL
	_note = UiKit.label("", 20, UiKit.GOLD)
	_next = UiKit.button("Siguiente", _go, "primary")
	_next.custom_minimum_size.x = 260
	m.add_child(UiKit.vbox([_title, c, UiKit.hbox([UiKit.button("Atrás", _prev, "ghost"), _note, _next])], 12))
	_draw_page()

func _draw_page() -> void:
	UiKit.clear(_body)
	_note.text = ""
	_title.text = ["1 de 3 · ¿Quién eres?", "2 de 3 · ¿De dónde vienes?", "3 de 3 · ¿Qué te mueve?"][page]
	_next.text = "Empezar mi historia" if page == 2 else "Siguiente"
	match page:
		0:
			var e := LineEdit.new()
			e.placeholder_text = "Escribe tu nombre"
			e.max_length = 16
			e.text = cfg.name
			e.add_theme_font_size_override("font_size", 26)
			e.size_flags_horizontal = SIZE_EXPAND_FILL
			e.text_changed.connect(func(t: String) -> void: cfg.name = t)
			var g := UiKit.hbox([], 8)
			for o: Array in [["", "Sin indicar"], ["ella", "Ella"], ["el", "Él"], ["elle", "Elle"]]:
				g.add_child(UiKit.small(UiKit.button(o[1], func() -> void:
					cfg.look.gender = o[0]
					_draw_page(), "primary" if cfg.look.gender == o[0] else "ghost")))
			_body.add_child(UiKit.hbox([e, g], 16))
			_body.add_child(LookEditor.new(cfg.look, ["skin", "hair", "hair_color", "shirt", "pants", "extras"]))
		1:
			for b: String in Content.backgrounds:
				var d: Dictionary = Content.backgrounds[b]
				var x := UiKit.small(UiKit.button("Elegida" if cfg.background == b else "Elegir", func() -> void:
					cfg.background = b
					_draw_page(), "primary" if cfg.background == b else "ghost"), 130)
				_body.add_child(UiKit.card(UiKit.hbox([UiKit.vbox([UiKit.label(d.name, 24), UiKit.label(d.text, 19, UiKit.MUTED), UiKit.label(Rules.describe(d.effects), 17, UiKit.TEAL)], 2), x]), Color("f7dba0") if cfg.background == b else UiKit.SAND))
		2:
			_body.add_child(UiKit.section("Tu sueño (define una misión personal)"))
			var g := UiKit.grid(3, 10)
			for a: String in DREAMS:
				var b := UiKit.button("%s\n%s" % DREAMS[a], func() -> void:
					cfg.aspiration = a
					_draw_page(), "primary" if cfg.aspiration == a else "ghost")
				b.add_theme_font_size_override("font_size", UiKit.fs(18))
				b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				b.custom_minimum_size = Vector2(240, 92)
				b.size_flags_horizontal = SIZE_EXPAND_FILL
				g.add_child(b)
			_body.add_child(g)
			_body.add_child(UiKit.section("Intereses: elige 2 (aprendes 25% más rápido)"))
			_body.add_child(_skills(cfg.interests, 2, func(s: String) -> void:
				if s in cfg.interests: cfg.interests.erase(s)
				else: cfg.interests.append(s)))
			_body.add_child(UiKit.section("Habilidad inicial: elige 2 (+8)"))
			_body.add_child(_skills(cfg.skills.keys(), 2, func(s: String) -> void:
				if cfg.skills.has(s): cfg.skills.erase(s)
				else: cfg.skills[s] = 8))

func _skills(sel: Array, maxn: int, cb: Callable) -> Control:
	var g := UiKit.grid(5, 8)
	for s: String in Vitals.SKILLS:
		var b := UiKit.small(UiKit.button(Vitals.SKILLS[s], func() -> void:
			cb.call(s)
			_draw_page(), "primary" if s in sel else "ghost"))
		b.disabled = sel.size() >= maxn and not s in sel
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		g.add_child(b)
	return g

func _go() -> void:
	if page == 0 and cfg.name.strip_edges().is_empty():
		_note.text = "Escribe un nombre para continuar."
		return
	if page < 2:
		page += 1
		_draw_page()
		return
	Sim.new_game(cfg)
	Save.save_game()
	Flow.start_game()

func _prev() -> void:
	if page > 0:
		page -= 1
		_draw_page()
	else: Flow.to_menu()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: _prev()
