extends Node
## Partida jugada con eventos de entrada reales (toques, arrastres y teclas), sin llamar a la lógica.
## Uso: godot --headless --path game res://tests/e2e.tscn

var fails := 0
var oks := 0
var g: Game

func ok(c: bool, t: String) -> void:
	if c: oks += 1
	else: fails += 1
	print("  %s  %s" % ["bien " if c else "FALLO", t])

## Espera el tiempo pedido y además cuadros suficientes, para que un equipo saturado no falsee la prueba.
func wait(t := 0.3) -> void:
	await get_tree().create_timer(t).timeout
	for i in ceili(t * 20): await get_tree().process_frame

func until(c: Callable, secs := 25.0) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000)
	while not c.call():
		if Time.get_ticks_msec() > end: return false
		await get_tree().process_frame
	await wait(0.35)
	return true

func scene(n: String) -> bool:
	return await until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == n)

func touch(p: Vector2, on: bool, i := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.position = _win(p)
	e.pressed = on
	e.index = i
	Input.parse_input_event(e)

func drag(p: Vector2, i := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.position = _win(p)
	e.index = i
	Input.parse_input_event(e)

func _win(p: Vector2) -> Vector2: return get_viewport().get_screen_transform() * p

func tap(p: Vector2) -> void:
	touch(p, true)
	await wait(0.06)
	touch(p, false)
	await wait(0.25)

func find(text: String, n: Node = null) -> Button:
	if n == null: n = get_tree().root
	for i in range(n.get_child_count(true) - 1, -1, -1):
		var c := n.get_child(i, true)
		if c is Control and not c.visible or c is CanvasLayer and not c.visible: continue
		if c is Button and not c.disabled and c.text.begins_with(text): return c
		var r := find(text, c)
		if r: return r
	return null

func press(text: String) -> bool:
	await until(func() -> bool: return find(text) != null, 1.5)
	var b := find(text)
	if b == null:
		print("     (no se encontró el botón «%s»)" % text)
		return false
	var p := b.get_parent()
	while p:
		if p is ScrollContainer: p.ensure_control_visible(b)
		p = p.get_parent()
	await wait(0.1)
	await tap(b.get_global_rect().get_center())
	return true

func key(k: Key) -> void:
	for on in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = on
		Input.parse_input_event(e)
		await wait(0.08)

## Camina tocando el suelo hasta quedar cerca de la casilla.
func walk(c: Vector2) -> bool:
	for tries in 40:
		if g.player.cell.distance_to(c) < 0.75: return true
		var way := g.map.path(g.player.cell, c)
		if way.is_empty(): return false
		var aim := way[mini(5, way.size() - 1)]
		await tap(get_viewport().get_canvas_transform() * Iso.to_px(aim))
		if not g.stack.is_empty(): return false
		for i in 40:
			await wait(0.05)
			if g.player.route.is_empty(): break
	return g.player.cell.distance_to(c) < 1.2

func _ready() -> void:
	Save.dir = "user://pruebas"
	DirAccess.make_dir_recursive_absolute(Save.dir)
	for s in range(1, 4): Save.erase(s)
	Diag.previous_crash = false
	seed(7)
	await get_tree().process_frame
	get_tree().current_scene = null
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://ui/main_menu.tscn")
	await wait(0.8)
	print("Menú y creación")
	ok(await press("Nueva partida"), "abre nueva partida")
	ok(await press("Usar"), "elige espacio")
	ok(await scene("Creator"), "llega al creador")
	ok(await press("Siguiente"), "sin nombre")
	ok(get_tree().current_scene.page == 0, "exige nombre")
	get_tree().current_scene.cfg.name = "Toque"
	await press("Siguiente")
	await press("Siguiente")
	await press("Empezar mi historia")
	await scene("Game")
	g = get_tree().current_scene as Game
	ok(g != null and Sim.vitals.name == "Toque", "empieza la historia")
	await press("Entendido")
	ok(g.stack.is_empty(), "cierra la introducción")
	print("Controles")
	var a := g.player.cell
	touch(Vector2(200, 520), true)
	await wait(0.05)
	for i in 8:
		drag(Vector2(200 + i * 14, 520 + i * 7))
		await wait(0.06)
	await wait(0.5)
	ok(g.player.cell.distance_to(a) > 0.4, "el joystick táctil mueve al personaje")
	var phone: Vector2 = g.hud._buttons[0].get_global_rect().get_center()
	touch(phone, true, 1) # segundo dedo sin soltar el joystick
	await wait(0.06)
	touch(phone, false, 1)
	await wait(0.2)
	ok(g.stack.size() == 1 and g.stack[0] is Phone, "botones con el segundo dedo mientras camina")
	while not g.stack.is_empty():
		g.go_back()
		await wait(0.2)
	touch(Vector2(312, 576), false)
	await wait(0.2)
	a = g.player.cell
	await wait(0.3)
	ok(g.player.cell.distance_to(a) < 0.01, "al soltar se detiene")
	print("Guía de misiones")
	ok(g.guide.get("npc", "") != "" and g.trail.points.size() > 1, "marca a quién buscar y dibuja el camino")
	ok(await press("Llévame"), "pulsa «Llévame»")
	ok(await until(func() -> bool: return not g.guided and g.target.get("type", "") == "npc", 30.0), "camina solo hasta la persona")
	await press("Hablar")
	await press("Conversar")
	await wait(1.5)
	ok(Sim.counter("vecinos") == 1, "el objetivo avanza al conversar")
	while not g.stack.is_empty():
		g.go_back()
		await wait(0.2)
	print("Casa -> calle -> colmado")
	await walk(Vector2(float(g.map.def.exit) + 0.5, g.map.h - 0.5))
	await tap(get_viewport().get_canvas_transform() * Iso.to_px(Vector2(g.map.def.exit + 0.5, g.map.h + 0.6)))
	ok(await until(func() -> bool: return g.map.id == "barrio" and not g.busy), "sale a la calle")
	var door: Dictionary = g.map.doors.filter(func(d: Dictionary) -> bool: return d.to == "colmado")[0]
	await walk(Vector2(door.door[0] + 0.5, door.door[1] + 0.6))
	await press("Entrar")
	ok(await until(func() -> bool: return g.map.id == "colmado" and not g.busy), "entra al colmado")
	var spot: Dictionary = g.map.spots.filter(func(s: Dictionary) -> bool: return s.act.type == "shop")[0]
	await walk(spot.rect.get_center() + Vector2(0, spot.rect.size.y / 2.0 + 0.6))
	await key(KEY_E)
	await wait(0.4)
	var top: Control = g.stack.back() if not g.stack.is_empty() else null
	if top is Conversation:
		ok(await press("Conversar"), "conversa con Fello")
		await wait(2.0)
		ok(Sim.relations.met.has("fello"), "queda como conocido")
		(g.stack.back() as Control).back()
		await wait(0.3)
	if g.stack.is_empty(): g.actions.run(spot.act, spot)
	await wait(0.4)
	var cash: int = Sim.economy.cash
	ok(await press("RD$25"), "compra")
	ok(Sim.economy.cash < cash, "el dinero baja al comprar")
	await press("Cerrar")
	print("Trabajo")
	g.actions.run({"type": "work", "jobs": ["colmado", "repartidor"]}, {})
	await wait(0.3)
	await press("Ver vacantes")
	await press("Solicitar")
	ok(Sim.jobs.current == "colmado", "consigue empleo")
	while not g.stack.is_empty():
		g.go_back()
		await wait(0.3)
	Sim.clock.minute = 480
	g.actions.run({"type": "work", "jobs": ["colmado"]}, {})
	await wait(0.3)
	ok(await press("Empezar turno"), "empieza el turno")
	await wait(0.4)
	ok(await press("¡Vamos!"), "cierra el tutorial")
	await wait(0.3)
	var m: Control = g.stack.back()
	for round in 12:
		if m.client > m.clients or not is_instance_valid(m) or not m.running: break
		for id: String in m.order:
			for i in int(m.order[id]):
				var want: String = Content.item_name(id).get_slice(" ", 0)
				await press(want)
		await press("Entregar pedido")
		await press(Sim.economy.fmt(m.change))
		await wait(1.3)
	ok(m.score > 0.7, "despacha pedidos correctamente (%d%%)" % int(m.score * 100))
	await press("Continuar")
	await wait(0.6)
	ok(Sim.counter("turnos") == 1 and Sim.jobs.accrued > 0, "el turno paga")
	while not g.stack.is_empty():
		g.go_back()
		await wait(0.3)
		if not g.stack.is_empty() and g.stack.back() is EventPanel: g.stack.back().queue_free()
		await wait(0.1)
	print("Teléfono, pausa y botón Atrás")
	await key(KEY_T)
	ok(not g.stack.is_empty() and g.stack.back() is Phone, "abre el teléfono")
	await press("Mapa")
	ok(g.stack.back() is MapPanel, "abre el mapa")
	g.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.3)
	ok(g.stack.size() == 1, "Atrás cierra solo la ventana superior")
	g.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.3)
	var t: float = Sim.clock.minute
	g.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(1.5)
	ok(not g.stack.is_empty() and Sim.clock.minute == t, "Atrás abre pausa y el tiempo se detiene")
	await press("Guardar y salir")
	ok(await scene("MainMenu"), "vuelve al menú")
	ok(await press("Continuar"), "ofrece continuar")
	await scene("Game")
	g = get_tree().current_scene as Game
	ok(g != null and Sim.jobs.current == "colmado" and Sim.vitals.name == "Toque", "continúa la partida guardada")
	print("Dormir y baloncesto")
	g.load_map("casa_familia")
	Sim.events.queue.clear()
	await wait(0.3)
	var day: int = Sim.clock.day
	g.actions.run({"type": "sleep"}, {})
	await wait(0.3)
	await press("Dormir")
	await wait(2.2)
	ok(Sim.clock.day > day or Sim.clock.minute != t, "dormir avanza el tiempo")
	Sim.events.queue.clear()
	while not g.stack.is_empty():
		g.stack.back().queue_free()
		await wait(0.2)
	Sim.vitals.set_stat("energia", 90)
	g.actions.run({"type": "basket"}, {})
	await wait(0.4)
	await press("¡Vamos!")
	m = g.stack.back()
	for s in 8:
		if not m.running: break
		var target: float = m.ideal()
		var c: Vector2 = m.view.get_global_rect().get_center()
		touch(c, true)
		for i in 400:
			await get_tree().process_frame
			if m.charging and m.power >= target - 0.008: break
		touch(c, false)
		for i in 400:
			await get_tree().process_frame
			if not m.running or (not m.flying and not m.charging): break
	ok(Sim.counter("canastas") >= 3, "encesta soltando en la zona verde (%d de 8)" % Sim.counter("canastas"))
	await press("Continuar")
	print("«Llévame» entre mapas")
	while not g.stack.is_empty():
		g.stack.back().queue_free()
		await wait(0.2)
	Sim.events.queue.clear()
	Sim.quests.start("q_comida")
	Sim.counters["compra_comida"] = 0
	Sim.quests.news = {"done": [], "fresh": []}
	Sim.quests.tracked = "q_comida"
	Sim.clock.minute = 600
	Sim.vitals.set_stat("energia", 90)
	g.load_map("casa_familia")
	await wait(0.8)
	ok(await press("Llévame"), "pulsa «Llévame» en casa")
	ok(await until(func() -> bool:
		Sim.events.queue.clear()
		return g.map.id == "colmado" and not g.guided and not g.busy, 60.0), "sale, cruza la calle y entra al colmado")
	ok(g.target.get("type", "") in ["spot", "npc"], "queda frente al mostrador")
	print("RESULTADO E2E: %d correctas, %d fallos" % [oks, fails])
	for s in range(1, 4): Save.erase(s)
	get_tree().quit(1 if fails else 0)
