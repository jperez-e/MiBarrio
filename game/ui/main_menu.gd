extends Control
## Menú principal con el barrio de fondo.

var _bg: Node2D
var _map: MapView
var _t := 0.0
var _walkers: Array[Actor] = []

func _ready() -> void:
	theme = UiKit.theme()
	Sim.active = false
	Sim.running = false
	Diag.set_scene("menu")
	Audio.ambience("calle")
	Audio.music(true)
	_bg = Node2D.new()
	var back := CanvasLayer.new() # capa propia: los cables usan índices z altos
	back.layer = -1
	add_child(back)
	back.add_child(_bg)
	_map = MapView.new()
	_bg.add_child(_map)
	_map.build("barrio")
	_map.set_night(0.75)
	_map.modulate = Color("ffc89a")
	for i in 6:
		var a := Actor.new()
		a.setup(_map, Vector2(10.5 + i * 3.7, 12.5 if i % 2 else 8.5), Content.npcs.values()[i + 2].look)
		a.speed = 1.6
		_map.entities.add_child(a)
		_walkers.append(a)
	var shade := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(0.05, 0.14, 0.18, 0.92))
	g.gradient.set_color(1, Color(0.05, 0.14, 0.18, 0.0))
	g.fill_to = Vector2(0.75, 0)
	shade.texture = g
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	var s := UiKit.safe(self)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	m.add_theme_constant_override("margin_left", int(70 + s.x))
	m.add_theme_constant_override("margin_top", 40)
	m.add_theme_constant_override("margin_bottom", 26)
	add_child(m)
	var v := UiKit.vbox([], 12)
	v.custom_minimum_size.x = 440
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	m.add_child(v)
	var t := UiKit.label("Mi Barrio", 88, UiKit.CREAM, false)
	t.add_theme_color_override("font_shadow_color", UiKit.CORAL)
	t.add_theme_constant_override("shadow_offset_x", 4)
	t.add_theme_constant_override("shadow_offset_y", 5)
	v.add_child(t)
	v.add_child(UiKit.label("Tu historia comienza aquí", 27, UiKit.GOLD, false))
	var last := Save.latest()
	if last > 0:
		var i: Dictionary = Save.info(last)
		v.add_child(UiKit.button("Continuar: %s, día %d" % [i.name, int(i.day)], _load.bind(last), "primary"))
	v.add_child(UiKit.button("Nueva partida", _new, "primary" if last < 0 else ""))
	if last > 0:
		v.add_child(UiKit.button("Cargar partida", func() -> void:
			var p := SavesPanel.new("load")
			p.picked.connect(_load)
			add_child(p)))
	v.add_child(UiKit.button("Configuración", func() -> void:
		var p := SettingsPanel.new()
		p.diag.connect(func() -> void: add_child(DiagPanel.new()))
		add_child(p)))
	v.add_child(UiKit.button("Créditos", func() -> void: add_child(InfoPanel.new("Créditos", "MI BARRIO\nDiseño, código, arte y sonido originales de este proyecto.\n\nLa ciudad, los personajes, las instituciones y las marcas son ficticios. La economía del juego no es asesoría financiera.\n\nHecho con Godot Engine (licencia MIT), © Juan Linietsky, Ariel Manzur y colaboradores.", [{"t": "Ver licencia de Godot", "cb": func() -> void: add_child(InfoPanel.new("Licencia de Godot", Engine.get_license_text(), [], "", 1000))}, {"t": "Cerrar", "kind": "primary"}], "ui_estrella"))))
	v.add_child(UiKit.button("Salir", Flow.quit, "ghost"))
	v.add_child(UiKit.label("v%s · funciona sin internet" % Diag.version(), 16, Color("a9c8c0"), false))
	if Diag.previous_crash and not Sim.has_meta("crash_notice"):
		Sim.set_meta("crash_notice", true)
		add_child(InfoPanel.new("Cierre inesperado", "La sesión anterior no se cerró con normalidad. Tus partidas usan guardado seguro con respaldo.\n\n¿Quieres ver el informe de diagnóstico?", [{"t": "Ver diagnóstico", "kind": "primary", "cb": func() -> void: add_child(DiagPanel.new())}, {"t": "Seguir jugando", "kind": "ghost"}]))

func _process(d: float) -> void:
	_t += d
	var s := get_viewport_rect().size
	var c := Vector2(20 + sin(_t * 0.05) * 9, 14 + cos(_t * 0.04) * 5)
	_bg.scale = Vector2(3, 3)
	_bg.position = s * Vector2(0.68, 0.5) - Iso.to_px(c) * 3.0
	for a in _walkers:
		if a.route.is_empty(): a.go_to(Vector2(randi_range(2, 39) + 0.5, [8.5, 12.5, 20.5].pick_random()))
		a.moving = a.follow_route(minf(d, 0.05))
		a.animate(d)

func _new() -> void:
	var p := SavesPanel.new("new")
	p.picked.connect(func(n: int) -> void:
		Save.slot = n
		Flow.goto("res://ui/creator.tscn"))
	add_child(p)

func _load(n: int) -> void:
	var r := Save.load_game(n)
	if r == "error": add_child(InfoPanel.new("No se pudo cargar", Save.last_error))
	else:
		if r == "recovered": Bus.say.call_deferred("La partida estaba dañada y se recuperó del respaldo.")
		Flow.start_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		for i in range(get_child_count() - 1, -1, -1):
			if get_child(i) is Modal:
				(get_child(i) as Modal).back()
				return
		Flow.quit()
