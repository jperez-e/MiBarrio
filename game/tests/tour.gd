extends Node
## Recorrido con capturas en ventana real. Uso: godot --path game res://tests/tour.tscn -- <escena> [...]
## Guarda en shots/. Prueba apertura de todas las pantallas.

var g: Game
var want: PackedStringArray

func _ready() -> void:
	Save.dir = "user://pruebas"
	DirAccess.make_dir_recursive_absolute(Save.dir)
	process_mode = Node.PROCESS_MODE_ALWAYS
	want = OS.get_cmdline_user_args()
	await get_tree().process_frame
	get_tree().current_scene = null # sobrevive a los cambios de escena
	seed(4)
	for m: Dictionary in get_method_list():
		var n: String = m.name
		if n.begins_with("s_") and (want.is_empty() or n.substr(2) in want):
			print("-- ", n)
			await call(n)
	print("RECORRIDO LISTO")
	get_tree().quit()

func wait(t := 0.4) -> void: await get_tree().create_timer(t).timeout

func shot(n: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/%s.png" % n)

func start(map := "barrio", at := Vector2(-1, -1), hour := 10, cfg := {}) -> void:
	Sim.new_game(cfg if cfg else {"name": "Ambar", "look": {"skin": 3, "hair": "rizos", "hair_color": 1, "shirt": 4, "pants": 1}})
	Sim.count("intro")
	Sim.quests.news = {"done": [], "fresh": []}
	Sim.clock.minute = hour * 60.0
	Sim.clock.weather = "sol"
	Sim.location = {"map": map, "x": at.x, "y": at.y}
	Sim.economy.cash = 60000
	get_tree().change_scene_to_file("res://world/game.tscn")
	await wait(0.7)
	g = get_tree().current_scene
	if at.x < 0: g.load_map(map)
	Sim.events.queue.clear()
	await wait(0.6)

func close_all() -> void:
	for c: Control in g.stack.duplicate(): c.queue_free()
	await wait(0.15)

func s_menu() -> void:
	get_tree().change_scene_to_file("res://ui/main_menu.tscn")
	await wait(1.0)
	await shot("menu")

func s_creador() -> void:
	get_tree().change_scene_to_file("res://ui/creator.tscn")
	await wait(0.6)
	var c: Control = get_tree().current_scene
	c.cfg.name = "Ambar"
	for i in 3:
		c.page = i
		c._draw_page()
		await wait(0.3)
		await shot("creador%d" % i)

func s_barrio() -> void:
	var i := 0
	for p: Array in [[17.5, 8.5, 10], [31.5, 21.5, 16], [35.5, 29.5, 18], [9.5, 20.5, 21], [27.5, 26.5, 12]]:
		await start("barrio", Vector2(p[0], p[1]), p[2])
		await shot("barrio%d" % i)
		i += 1

func s_centro() -> void:
	var i := 0
	for p: Array in [[18.5, 15.5, 10], [8.5, 10.5, 13], [32.5, 16.6, 20], [22.5, 27.5, 15]]:
		await start("centro", Vector2(p[0], p[1]), p[2])
		await shot("centro%d" % i)
		i += 1

func s_oculto() -> void:
	await start("centro", Vector2(32.5, 16.6), 12)
	for i in 1: await wait(0.8)
	await shot("x_oculto")

func s_interiores() -> void:
	for id: String in Content.maps:
		if Content.maps[id].type != "interior": continue
		await start(id)
		await shot("int_" + id)

func s_paneles() -> void:
	await start("barrio", Vector2(17.5, 8.5))
	Sim.advance(3000)
	for x in ["empanada", "agua", "flores", "sofa", "platano", "salami", "botella"]: Sim.inventory.add(x, 3)
	Sim.jobs.hire("colmado")
	Sim.economy.cash = 90000
	for s: String in Vitals.SKILLS: Sim.vitals.skills[s] = 30.0
	Sim.business.open("cafeteria", "local_1")
	for i in 6: Sim.business.close_day(Sim.business.owned[0])
	Sim.education.choose_career("software")
	for s: String in Content.careers.values()[0].subjects.slice(0, 1): Sim.education.enroll(s)
	Sim.events.queue.clear()
	Sim.transport.buy("bicicleta")
	var list := {"tienda": ShopPanel.new("colmado"), "tienda2": ShopPanel.new("tienda") if Content.shops.has("tienda") else null, "empleos": JobsPanel.new(), "banco": BankPanel.new(), "misiones": QuestPanel.new(), "negocio": BusinessPanel.new(), "escuela": SchoolPanel.new("universidad"),
		"mapa": MapPanel.new(), "telefono": Phone.new(), "vivienda": HousingPanel.new(), "cocina": CookPanel.new(true), "ajustes": SettingsPanel.new(), "diag": DiagPanel.new(), "guardar": SavesPanel.new("save"), "viaje": TravelPanel.new("El Centro"),
		"evento": EventPanel.new("apagon" if Content.events.has("apagon") else Content.events.keys()[0]), "dialogo": Conversation.new("fello"), "regalo": GiftPanel.new(), "barberia": LookPanel.new("Barbería", ["hair", "hair_color", "extras"], 250), "tablon": BoardPanel.new(g.actions)}
	for t in CharacterPanel.TABS: list["vida_" + t.to_lower().left(5)] = CharacterPanel.new(t)
	for a in ["mensajes", "contactos", "calendario", "directorio"]:
		var p := Phone.new()
		p.app = a
		list["tel_" + a] = p
	for n: String in list:
		if list[n] == null: continue
		g.open(list[n])
		await wait(0.35)
		await shot("p_" + n)
		await close_all()

func s_minijuegos() -> void:
	await start("barrio", Vector2(17.5, 8.5))
	for k: String in Minigame.REG:
		var m := Minigame.create(k, 1, "Prueba de " + k, {"subject": "logica"})
		g.open(m)
		await wait(0.3)
		if k == "pc": await shot("m_tutorial")
		for c in m.get_children(): if c is Modal: c.queue_free()
		m.running = true
		m.begin()
		await wait(0.5)
		await shot("m_" + k)
		await close_all()

func s_especial() -> void:
	await start("barrio", Vector2(17.5, 8.5), 14)
	Sim.transport.buy("motor")
	Sim.transport.toggle("motor")
	Sim.clock.weather = "lluvia"
	Sim.clock.rain_from = 13
	Sim.clock.rain_to = 18
	Sim.clock._raining = true
	g._weather()
	g.start_delivery(func(_s: float) -> void: pass)
	await wait(1.0)
	await shot("x_entrega_lluvia")
	await start("casa_familia")
	Sim.inventory.add("sofa", 1)
	Sim.inventory.add("lampara", 2)
	g.start_decorating()
	await wait(0.3)
	g._decor.holding = "lampara"
	g._decor._refresh("Prueba")
	g._decor._hover(Vector2i(2, 5))
	await wait(0.2)
	await shot("x_decorar")

func s_pantallas() -> void: ## proporciones: 20:9 (POCO X7 Pro), 4:3, 21:9 y texto muy grande
	for r: Vector2i in [Vector2i(1808, 813), Vector2i(1024, 768), Vector2i(1680, 720)]:
		get_window().size = r
		await start("barrio", Vector2(35.5, 29.5), 16)
		await shot("r_%d" % r.x)
		Settings.values.text_scale = 1.25
		for n: String in ["mochila", "escuela", "dialogo", "creador"]:
			if n == "creador": break
			g.open({"mochila": CharacterPanel.new("Estado"), "escuela": SchoolPanel.new("biblioteca"), "dialogo": Conversation.new("ines")}[n])
			await wait(0.6)
			await shot("r_%d_%s" % [r.x, n])
			await close_all()
		Settings.values.text_scale = 1.0

func s_rendimiento() -> void: ## medición real en esta máquina, sin límite de cuadros
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for c: Array in [["barrio", 12], ["barrio", 21], ["centro", 12], ["centro", 21], ["casa_familia", 10]]:
		await start(c[0], Vector2(17.5, 12.5) if c[0] != "casa_familia" else Vector2(-1, -1), c[1])
		Engine.max_fps = 0
		await wait(0.5)
		var t := PackedFloat32Array()
		var dir := Vector2.RIGHT
		var end := Time.get_ticks_msec() + 6000
		var last := Time.get_ticks_usec()
		while Time.get_ticks_msec() < end:
			g.hud.controls.dir = dir.rotated(Time.get_ticks_msec() / 900.0)
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			t.append((now - last) / 1000.0)
			last = now
		t.sort()
		var sum := 0.0
		for x in t: sum += x
		print("%-14s %02d h  %6.1f FPS  mediana %.1f ms  p99 %.1f ms  nodos %d  dibujos %d  mem %.0f MB  tex %.0f MB" % [c[0], c[1], 1000.0 * t.size() / sum, t[t.size() / 2], t[int(t.size() * 0.99)], Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6])

func s_guia() -> void: ## guía de misiones: rastro, tarjeta, objetivos y mapa
	await start("casa_familia", Vector2(-1, -1), 8)
	await shot("g_casa")
	await start("barrio", Vector2(9.5, 12.5), 10)
	Sim.count("vecinos", 4)
	await wait(1.2)
	await shot("g_tarjeta")
	await close_all()
	await wait(1.0)
	await shot("g_calle")
	g.guide_me()
	await wait(1.5)
	await shot("g_camina")
	g._stop_guide()
	for q: String in ["q_empleo", "q_pc", "s_flores", "q_ahorro"]: Sim.quests.start(q)
	Sim.quests.news = {"done": [], "fresh": []}
	g.open(QuestPanel.new())
	await wait(0.4)
	await shot("g_objetivos")
	await close_all()
	g.open(MapPanel.new())
	await wait(0.4)
	await shot("g_mapa")
	await close_all()
	Sim.quests.tracked = "q_ahorro"
	Bus.quests_changed.emit()
	await wait(0.8)
	await shot("g_app")
