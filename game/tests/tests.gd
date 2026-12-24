extends Node
## Suite automatizada. Uso: godot --headless --path game res://tests/tests.tscn
## Usa una carpeta de guardado propia y nunca toca las partidas reales.

var oks := 0
var fails: Array[String] = []
var _group := ""

func ok(c: bool, what: String) -> void:
	if c: oks += 1
	else:
		fails.append(_group + ": " + what)
		print("  FALLO  ", _group, ": ", what)

func eq(a: Variant, b: Variant, what: String) -> void: ok(a == b, "%s (obtenido %s, esperado %s)" % [what, a, b])

func _ready() -> void:
	Save.dir = "user://pruebas"
	DirAccess.make_dir_recursive_absolute(Save.dir)
	seed(12345)
	var only := OS.get_cmdline_user_args()
	for m: Dictionary in get_method_list():
		var n: String = m.name
		if not n.begins_with("t_") or (not only.is_empty() and not n in only): continue
		_group = n.substr(2)
		var t := Time.get_ticks_msec()
		var before := fails.size()
		Sim.new_game({"name": "Prueba"})
		await call(n)
		print("%s %-22s %d ms" % ["OK   " if fails.size() == before else "MAL  ", _group, Time.get_ticks_msec() - t])
	for s in range(1, 4): Save.erase(s)
	print("RESULTADO: %d comprobaciones correctas, %d fallos" % [oks, fails.size()])
	get_tree().quit(1 if fails.size() else 0)

# --- contenido ----------------------------------------------------------------------

func t_contenido() -> void:
	for f: String in Content.FILES: ok(not (Content.get(f) as Dictionary).is_empty(), "archivo %s cargado" % f)
	for s: String in Content.shops:
		for i: String in Content.shops[s]["items"]: ok(Content.items.has(i), "tienda %s vende %s" % [s, i])
	for c: String in Content.careers:
		for s: String in Content.careers[c].subjects: ok(Content.subjects.has(s), "carrera %s usa %s" % [c, s])
	for s: String in Content.subjects:
		ok(Minigame.REG.has(Content.subjects[s].exam), "examen de %s" % s)
		for r: String in Content.subjects[s].get("req", []): ok(Content.subjects.has(r), "prerrequisito %s" % r)
	for j: String in Content.jobs: ok(Content.jobs[j].mini == "entregas" or Minigame.REG.has(Content.jobs[j].mini), "minijuego del empleo %s" % j)
	for b: String in Content.businesses:
		if not b.begins_with("_"): ok(Minigame.REG.has(Content.businesses[b].mini), "minijuego del negocio %s" % b)
	for i: String in Content.items:
		ok(ArtDB.item_icon(i) != null, "icono de %s" % i)
		if Content.items[i].has("furn"): ok(not ArtDB.prop(i).is_empty(), "arte de mueble %s" % i)
	for n: String in Content.npcs: ok(Content.dialogues.has(n), "diálogos de %s" % n)
	for e: String in Content.events:
		ok(not Content.events[e].choices.is_empty(), "opciones del evento %s" % e)
		ok(EventPanel.ART.has(Content.events[e].get("art", "decision")), "ilustración %s" % Content.events[e].get("art", ""))
	for q: String in Content.questions:
		for x: Array in Content.questions[q]: ok(x[1].size() >= 3, "pregunta con 3 opciones: %s" % x[0])

func t_efectos() -> void: ## todo efecto declarado en datos debe poder ejecutarse sin error
	for e: String in Content.events:
		for c: Dictionary in Content.events[e].choices:
			Sim.new_game({})
			ok(Rules.describe(c.get("effects", c.get("fx", {}))) is String, e)
			Sim.events.choose(e, c)
			ok(Sim.economy.cash >= 0, "efectivo no negativo tras %s" % e)

# --- mapas --------------------------------------------------------------------------

func t_mapas() -> void:
	for id: String in Content.maps:
		var m := MapView.new()
		add_child(m)
		m.build(id)
		var at := m.spawn_point()
		ok(m.free_at(at), "%s: punto de aparición libre" % id)
		var a := Vector2i(at.floor())
		var reach := func(x: int, y: int) -> bool:
			if m.solid(x, y): return false
			return a == Vector2i(x, y) or not m.astar.get_id_path(a, Vector2i(x, y)).is_empty()
		for d: Dictionary in m.doors:
			ok(Content.maps.has(d.to), "%s: puerta a %s" % [id, d.to])
			ok(reach.call(int(d.door[0]), int(d.door[1])), "%s: puerta %s accesible" % [id, d.label])
		for s: Dictionary in m.spots:
			var r: Rect2 = s.rect
			var got := false
			for y in range(int(r.position.y) - 2, int(r.end.y) + 2):
				for x in range(int(r.position.x) - 2, int(r.end.x) + 2):
					if not got and Vector2(x + 0.5, y + 0.5).distance_to(Vector2(x + 0.5, y + 0.5).clamp(r.position, r.end)) < 0.85: got = reach.call(x, y)
			ok(got, "%s: punto «%s» accesible" % [id, s.label])
		if not m.exterior:
			ok(reach.call(int(m.def.exit), m.h - 1), "%s: salida accesible" % id)
			var o: Array = m.def.out
			ok(Content.maps.has(o[0]), "%s: destino de salida" % id)
		m.free()
	# salidas de interiores caen en suelo libre
	for id: String in Content.maps:
		if Content.maps[id].type != "interior": continue
		var o: Array = Content.maps[id].out
		var e := MapView.new()
		add_child(e)
		e.build(o[0])
		ok(e.free_at(Vector2(o[1] + 0.5, o[2] + 0.5)), "%s: sale a suelo libre" % id)
		e.free()

func t_rutinas() -> void:
	var cache := {}
	for n: String in Content.npcs:
		for wd in 7:
			for h in 24:
				var s := NpcActor.slot(n, h, wd)
				if not s[1]: continue
				var k := "%s|%s|%s|%s" % [n, s[1], s[2], s[3]]
				if cache.has(k): continue
				cache[k] = true
				ok(Content.maps.has(s[1]), "%s está en un mapa válido (%s)" % [n, s[1]])
				var d: Dictionary = Content.maps[s[1]]
				ok(s[2] >= 0 and s[3] >= 0 and s[2] < d.w and s[3] < d.h, "%s dentro de %s" % [n, s[1]])

func t_movimiento() -> void:
	var m := MapView.new()
	add_child(m)
	m.build("barrio")
	var p := PlayerActor.new()
	p.setup(m, Vector2(17.5, 8.5), Sim.vitals.look)
	m.entities.add_child(p)
	var from := p.cell
	var far := 0.0
	for k in 8:
		p.cell = from
		for i in 30: p.tick(1 / 30.0, Vector2.from_angle(k * PI / 4))
		far = maxf(far, p.cell.distance_to(from))
	ok(far > 1.5, "el joystick mueve al personaje (%.1f)" % far)
	var inside := 0
	for t in 2500: # caminata aleatoria: jamás dentro de un sólido
		p.tick(1 / 30.0, Vector2.from_angle(randi_range(0, 7) * PI / 4 if t % 20 == 0 else p.get_meta("a", 0.0)))
		if t % 20 == 0: p.set_meta("a", randf() * TAU)
		if not m.free_at(p.cell, 0.1): inside += 1
	eq(inside, 0, "nunca atraviesa paredes")
	p.cell = Vector2(17.5, 8.5)
	p.go_to(Vector2(30.5, 20.5))
	for i in 1500:
		p.tick(1 / 30.0, Vector2.ZERO)
		if p.route.is_empty(): break
	ok(p.cell.distance_to(Vector2(30.5, 20.5)) < 1.2, "tocar para caminar llega al destino (%s)" % p.cell)
	m.free()

# --- sistemas -----------------------------------------------------------------------

func t_tiempo() -> void:
	eq(Sim.clock.weekday_name(), "Lunes", "empieza lunes")
	Sim.advance(60)
	eq(Sim.clock.hour(), 8, "avanza una hora")
	Sim.advance(1440)
	eq(Sim.clock.day, 2, "avanza un día")
	eq(Sim.clock.weekday(), 1, "martes")
	Sim.running = true
	var m: float = Sim.clock.minute
	Sim._process(3.0)
	ok(Sim.clock.minute > m, "corre en tiempo real")
	Sim.running = false
	m = Sim.clock.minute
	Sim._process(3.0)
	eq(Sim.clock.minute, m, "se detiene en pausa")

func t_inventario() -> void:
	Sim.economy.cash = 500
	var before: int = Sim.economy.cash
	eq(Sim.inventory.buy("agua", 25), "", "compra")
	eq(Sim.economy.cash, before - 25, "descuenta el pago")
	ok(Sim.inventory.buy("tv", 999999) != "", "no compra sin dinero")
	eq(Sim.inventory.count("tv"), 0, "sin dinero no entrega")
	Sim.vitals.set_stat("comida", 20)
	Sim.inventory.add("bandera", 1)
	ok(Sim.inventory.use("bandera"), "come")
	ok(Sim.vitals.get_stat("comida") > 20, "la comida alimenta")
	ok(not Sim.inventory.use("bandera"), "no usa lo que no tiene")
	Sim.inventory.add("lampara", 1)
	before = Sim.economy.cash
	ok(Sim.inventory.sell("lampara") and Sim.economy.cash > before, "vende")
	ok(Sim.inventory.sell_price("lampara") < int(Content.items.lampara.price), "no hay ganancia infinita comprando y vendiendo")
	Sim.inventory.add("agua", 500)
	eq(Sim.inventory.count("agua"), InventorySystem.MAX_STACK, "límite de pila")

func t_economia() -> void:
	var e: EconomySystem = Sim.economy
	e.cash = 1000
	ok(e.deposit(400) and e.cash == 600 and e.savings == 400, "depósito")
	ok(not e.deposit(99999) and not e.deposit(-5), "depósito inválido rechazado")
	ok(e.withdraw(100) and e.savings == 300, "retiro")
	e.charge(5000, "x")
	ok(e.cash >= 0 and e.debt > 0, "lo impagable pasa a deuda")
	e.cash = 50000
	ok(e.pay_debt(e.debt) and e.debt == 0, "saldar deuda")
	var l := e.loan_limit()
	ok(e.take_loan(l) and e.loan > l, "préstamo con cargo")
	ok(not e.take_loan(100), "un préstamo a la vez")
	ok(e.fmt(1234567).contains("1,234,567"), "formato %s" % e.fmt(1234567))

func t_empleo() -> void:
	eq(Sim.jobs.apply_for("colmado"), "", "contratación")
	ok(Sim.jobs.apply_for("programador") != "", "exige requisitos")
	while Sim.jobs.shift_status() != "" and Sim.clock.day < 9: Sim.advance(30)
	eq(Sim.jobs.shift_status(), "", "hay turno disponible")
	var r: Dictionary = Sim.jobs.finish_shift(0.9)
	ok(r.wage > 0 and Sim.jobs.accrued == r.wage, "salario acumulado")
	ok(Sim.jobs.shift_status() != "", "no se repite el turno el mismo día")
	var c: int = Sim.economy.cash
	while Sim.jobs.accrued > 0 and Sim.clock.day < 14: Sim.advance(60)
	ok(Sim.economy.cash > c - 1500 and Sim.counter("cobros") >= 1, "se cobra el viernes")
	Sim.jobs.quit_job()
	eq(Sim.jobs.current, "", "renuncia")

func t_ascenso() -> void:
	Sim.jobs.hire("colmado")
	for s: String in Vitals.SKILLS: Sim.vitals.skills[s] = 90.0
	for i in 40:
		Sim.jobs.worked_day = -1
		Sim.clock.minute = 480.0
		Sim.vitals.set_stat("energia", 90)
		Sim.jobs.finish_shift(1.0)
	ok(Sim.jobs.level >= 1, "asciende con buen desempeño (nivel %d)" % Sim.jobs.level)

func t_educacion() -> void:
	Sim.economy.cash = 500000
	for career: String in Content.careers:
		Sim.education = EducationSystem.new()
		Sim.education.choose_career(career)
		var guard := 0
		while Sim.education.titles.is_empty() and guard < 200:
			guard += 1
			for s: String in Content.careers[career].subjects:
				if Sim.education.block_reason(s) == "": Sim.education.enroll(s)
			Sim.vitals.set_stat("energia", 100)
			for s: String in Sim.education.enrolled.keys():
				Sim.education.study(s)
				while Sim.clock.hour() < 8 or Sim.clock.hour() > 15: Sim.advance(60, "sleep")
				if Sim.education.class_block(s) == "": Sim.education.attend(s)
				if Sim.education.project_ready(s): Sim.education.finish_project(s, 0.9)
				if Sim.education.exam_block(s) == "": Sim.education.finish_exam(s, 0.9)
			Sim.advance(720, "sleep")
		ok(career in Sim.education.titles, "la carrera %s se puede completar (%d días)" % [career, guard])

func t_negocio() -> void:
	Sim.economy.cash = 900000
	Sim.vitals.set_stat("reputacion", 60)
	for s: String in Vitals.SKILLS: Sim.vitals.skills[s] = 60.0
	for t: String in Content.businesses:
		if t.begins_with("_"): continue
		Sim.business = BusinessSystem.new()
		Sim.economy.cash = 900000
		var l := "casa" if Content.businesses[t].get("home", false) else "local_1"
		var r: String = Sim.business.open(t, l)
		if r == "" or Content.businesses[t].has("req") == false: eq(r, "", "abre %s" % t)
		if r: continue
		var b: Dictionary = Sim.business.owned[0]
		var net := 0
		for d in 14:
			if b.stock < Sim.business.max_stock(b) / 2: Sim.business.restock(b, Sim.business.max_stock(b) - b.stock, false)
			if d % 2 == 0: Sim.business.work(b, 0.8)
			Sim.business.close_day(b)
			net += int(b.last.net)
		ok(b.last.has("sold"), "%s cierra el día" % t)
		ok(net > -4000, "%s no es una trampa (neto 14 días %d)" % [t, net])
		print("       %-14s capital %6d  neto/día %5d" % [t, int(Content.businesses[t].capital), net / 14])
		ok(Sim.business.close_business(b) >= 0, "%s se puede traspasar" % t)

func t_relaciones() -> void:
	var a: int = Sim.relations.level("kiara")
	Sim.relations.chat("kiara")
	ok(Sim.relations.level("kiara") > a, "conversar acerca")
	var b: int = Sim.relations.level("kiara")
	Sim.relations.chat("kiara")
	eq(Sim.relations.level("kiara"), b, "conversar repetido el mismo día no infla")
	Sim.inventory.add("flores", 2)
	ok(Sim.relations.gift("mercedes", "flores") != "", "regalar responde")
	eq(Sim.inventory.count("flores"), 1, "consume el regalo")
	Sim.relations.change("wilkin", 999)
	ok(Sim.relations.level("wilkin") <= 100, "tope de relación")

func t_misiones() -> void:
	ok(Sim.quests.is_active("q_vecinos"), "misión inicial")
	Sim.count("vecinos", 4)
	ok(Sim.quests.is_done("q_vecinos") and Sim.quests.is_active("q_comida"), "se encadena")
	Sim.count("compra_comida")
	Sim.count("comidas")
	ok(Sim.quests.is_done("q_comida"), "objetivos por contador")
	for q: String in Content.quests: # cada misión puede completarse
		Sim.new_game({})
		Sim.quests.start(q)
		if not Sim.quests.is_active(q) and not Sim.quests.is_done(q): ok(false, "inicia %s" % q)
		for g: Dictionary in Content.quests[q].goals:
			if g.has("counter"): Sim.count(g.counter, int(g.n))
			if g.has("flag"): Sim.set_flag(g.flag)
			if g.has("savings"): Sim.economy.savings = 999999
			if g.has("cond"):
				Sim.clock.day = 60
				Sim.economy.debt = 0
				for s: String in Vitals.STATS: Sim.vitals.set_stat(s, 95)
				for s: String in Vitals.SKILLS: Sim.vitals.skills[s] = 95.0
		Sim.quests.refresh()
		ok(Sim.quests.is_done(q), "%s se puede completar" % q)

func t_guia() -> void: ## cada objetivo explica qué hacer y lleva a un sitio alcanzable
	var maps := {}
	for m: String in Content.maps:
		maps[m] = MapView.new()
		add_child(maps[m])
		maps[m].build(m)
	for q: String in Content.quests:
		for hour: int in [8, 13, 17]:
			Sim.new_game({})
			Sim.clock.day = 9
			Sim.clock.minute = hour * 60.0
			Sim.clock.weather = "sol"
			Sim.quests.active.clear()
			Sim.quests.start(q)
			var goals: Array = Content.quests[q].goals
			for i in goals.size():
				var g: Dictionary = goals[i]
				ok(String(g.get("how", "")).length() > 20, "%s %d explica cómo" % [q, i])
				Sim.quests.active[q] = {}
				for k in goals.size(): # deja pendiente solo este objetivo
					var o: Dictionary = goals[k]
					if o.has("counter"): Sim.counters[o.counter] = int(o.n) if k < i else 0
					if o.has("flag"): Sim.flags[o.flag] = k < i
				var s := Guide.step(q)
				if s.is_empty() or s.n != i + 1: continue
				ok(s.has("at") or s.has("ui") or s.how != g.how, "%s %d (%d h) indica dónde" % [q, i, hour])
				if s.has("ui"): ok(Guide.APPS.has(s.ui), "%s %d botón" % [q, i])
				if s.has("at"):
					var v: MapView = maps[s.at[0]]
					var from := v.spawn_point() if not v.exterior else Vector2(17.5, 12.5)
					var c := Vector2(s.at[1] + 0.5, s.at[2] + 0.5)
					var way := v.path(from, c)
					ok(not way.is_empty() and way[way.size() - 1].distance_to(c) < 1.8, "%s %d llega a %s" % [q, i, s.at])
	for a: String in maps: # desde cualquier mapa hay un siguiente tramo hacia cualquier otro
		for b: String in maps: ok(not Guide.hop([b, 2, 2], maps[a]).is_empty(), "tramo %s -> %s" % [a, b])
	for m: String in maps: maps[m].free()

func t_vivienda() -> void:
	Sim.economy.cash = 9000000
	for h: String in Content.homes:
		if h in [Sim.housing.current, "almendros"]: continue
		var d: Dictionary = Content.homes[h]
		if d.has("price"): eq(Sim.housing.buy(h), "", "compra %s" % h)
		eq(Sim.housing.move_to(h), "", "mudanza a %s" % h)
		ok(Content.maps.has(d.map), "mapa de %s" % h)
	Sim.inventory.add("sofa", 1)
	var c: float = Sim.housing.comfort()
	ok(Sim.housing.place("sofa", 3, 3), "coloca mueble")
	ok(Sim.housing.comfort() > c, "el mueble mejora el confort")
	ok(Sim.housing.pick_up(Sim.housing.placed().size() - 1) and Sim.inventory.count("sofa") == 1, "recoge mueble")

func t_transporte() -> void:
	Sim.economy.cash = 900000
	for v: String in Content.vehicles: eq(Sim.transport.buy(v), "", "compra %s" % v)
	ok(Sim.transport.toggle("bicicleta") == "" and Sim.transport.speed() > 1.0, "la bicicleta es más rápida")
	for o: Dictionary in Sim.transport.options():
		Sim.vitals.set_stat("energia", 100)
		var d: float = Sim.clock.absolute()
		ok(Sim.transport.travel(o), "viaja en %s" % o.id)
		ok(Sim.clock.absolute() > d, "%s consume tiempo" % o.id)
	Sim.transport.owned.bicicleta = 40.0
	Sim.transport.repair("bicicleta")
	eq(int(Sim.transport.owned.bicicleta), 100, "reparación")

# --- guardado -----------------------------------------------------------------------

func t_guardado() -> void:
	Sim.economy.cash = 777
	Sim.jobs.hire("colmado")
	Sim.set_flag("mi_bandera")
	Sim.location = {"map": "colmado", "x": 3.2, "y": 4.1}
	Sim.advance(3000)
	Sim.economy.cash = 777
	# JSON guarda todo número como decimal: se comparan ambos estados tras la misma normalización
	var norm := func() -> String: return JSON.stringify(JSON.parse_string(JSON.stringify(Sim.to_dict())), "", true)
	var before: String = norm.call()
	ok(Save.save_game(2), "guarda: " + Save.last_error)
	Sim.new_game({})
	eq(Save.load_game(2), "ok", "carga")
	eq(Sim.economy.cash, 777, "conserva dinero")
	eq(norm.call(), before, "estado idéntico tras cargar")
	eq(Sim.location.map, "colmado", "conserva ubicación")
	ok(Save.info(2).day == Sim.clock.day, "resumen del espacio")
	# corrupción del archivo principal: usa el respaldo
	ok(Save.save_game(2), "segundo guardado crea respaldo")
	var f := FileAccess.open(Save.path(2), FileAccess.WRITE)
	f.store_string("{basura")
	f.close()
	eq(Save.load_game(2), "recovered", "recupera del respaldo")
	eq(Sim.economy.cash, 777, "respaldo íntegro")
	# alteración silenciosa detectada por la suma de comprobación
	Save.save_game(2)
	Save.save_game(2)
	var t := FileAccess.get_file_as_string(Save.path(2)).replace("777", "778")
	f = FileAccess.open(Save.path(2), FileAccess.WRITE)
	f.store_string(t)
	f.close()
	eq(Save.load_game(2), "recovered", "detecta contenido alterado")
	Save.erase(2)
	ok(not Save.exists(2), "borra")
	eq(Save.load_game(2), "error", "un espacio vacío da error controlado")

func t_migracion() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(Sim.to_dict()))
	d.version = 1
	d.erase("transport")
	var m := Save.migrate(d)
	Sim.from_dict(m)
	eq(int(m.version), Sim.SAVE_VERSION, "migra a la versión actual")
	ok(Sim.transport != null and Sim.economy.cash >= 0, "tolera secciones ausentes")

func t_colapso() -> void:
	Sim.running = true
	Sim.vitals.set_stat("energia", 0.01)
	for i in 60: Sim._process(1.0)
	ok(Sim.collapsed, "sin energía el personaje se desmaya")
	Sim.recover_from_collapse()
	ok(Sim.vitals.get_stat("energia") >= 50 and not Sim.collapsed, "se recupera")

# --- vidas simuladas ----------------------------------------------------------------

func _bot(cfg: Dictionary, days: int, style: String) -> Dictionary:
	Sim.new_game(cfg)
	var low := 999999
	var job := {"trabajo": "colmado", "estudio": "colmado", "desastre": "", "negocio": "colmado"}[style] as String
	while Sim.clock.day <= days:
		var h: int = Sim.clock.hour()
		Sim.events.queue = Sim.events.queue.filter(func(e: String) -> bool:
			var ch: Array = Sim.events.choices(e)
			Sim.events.choose(e, ch.pick_random())
			return false)
		if style != "desastre" and Sim.vitals.get_stat("comida") < 45:
			if Sim.flags.get("comida_mami", 0) != Sim.clock.day and Sim.housing.current == "familia":
				Sim.flags["comida_mami"] = Sim.clock.day
				Rules.apply({"stat": {"comida": 48}})
			elif Sim.inventory.count("empanada") == 0: Sim.inventory.buy("empanada", 45)
			Sim.inventory.use("empanada")
		if job and Sim.jobs.current == "": Sim.jobs.apply_for(job)
		if Sim.jobs.current and Sim.jobs.shift_status() == "": Sim.jobs.finish_shift(randf_range(0.45, 0.95))
		elif style == "estudio" and h >= 8 and h < 20:
			for s: String in Content.subjects:
				if Content.subjects[s].place == "biblioteca" and Sim.education.block_reason(s) == "" and Sim.economy.cash > Sim.education.price(s) + 600: Sim.education.enroll(s)
			for s: String in Sim.education.enrolled.keys():
				if Sim.education.exam_block(s) == "": Sim.education.finish_exam(s, 0.75)
				elif Sim.education.class_block(s) == "": Sim.education.attend(s)
				else: Sim.education.study(s)
			Sim.advance(30)
		elif style == "negocio" and h < 20 and Sim.business.owned.is_empty() and Sim.economy.cash > 9000:
			for t: String in Content.businesses:
				if not t.begins_with("_") and Content.businesses[t].get("home", false) and Sim.business.owned.is_empty(): Sim.business.open(t, "casa")
			Sim.advance(30)
		elif h >= 22 or h < 6 and style != "desastre": Sim.advance(Sim.clock.minutes_until(6), "sleep")
		else: Sim.advance(30, "idle" if randf() < 0.7 else "fun")
		for b: Dictionary in Sim.business.owned:
			if b.stock < 6: Sim.business.restock(b, mini(10, Sim.business.max_stock(b) - b.stock), false)
		if style == "desastre":
			Sim.economy.cash = 0 if randf() < 0.05 else Sim.economy.cash
			Sim.running = true
			if Sim.vitals.get_stat("energia") <= 0: Sim.recover_from_collapse()
			Sim.running = false
		low = mini(low, Sim.economy.cash)
	return {"cash": Sim.economy.cash, "net": Sim.economy.net_worth(), "debt": Sim.economy.debt, "low": low, "bien": int(Sim.vitals.get_stat("bienestar")), "energia": int(Sim.vitals.get_stat("energia")), "salud": int(Sim.vitals.get_stat("salud")), "turnos": Sim.counter("turnos"), "aprobadas": Sim.counter("aprobadas"), "misiones": Sim.quests.done.size()}

func t_vidas() -> void:
	for st in ["trabajo", "estudio", "negocio", "desastre"]:
		for bg: String in (Content.backgrounds.keys() if st == "trabajo" else ["familia"]):
			var r := _bot({"background": bg}, 42, st)
			print("       %-9s %-10s %s" % [st, bg, r])
			ok(r.cash >= 0, "%s nunca queda en negativo" % st)
			if st != "desastre":
				ok(r.net > 0, "%s: patrimonio positivo tras 42 días" % st)
				ok(r.salud > 20, "%s: salud sostenible" % st)

func t_sin_bloqueo_economico() -> void:
	# Peor caso: sin dinero, endeudado, sin empleo, sin energía, en día cualquiera.
	Sim.economy.cash = 0
	Sim.economy.savings = 0
	Sim.economy.debt = 20000
	Sim.inventory.items.clear()
	Sim.vitals.set_stat("energia", 0)
	Sim.recover_from_collapse()
	ok(Sim.vitals.get_stat("energia") >= 50, "recupera energía sin dinero")
	ok(Sim.jobs.missing("colmado").is_empty() or Sim.jobs.missing("repartidor").is_empty(), "siempre hay un empleo sin requisitos inalcanzables")
	ok(Sim.housing.move_to("familia") == "" or Sim.housing.current == "familia", "siempre puede volver a la casa familiar")
	var gig_ok := Interactions.GIGS.any(func(g: Array) -> bool: return g[3] == 0)
	ok(gig_ok, "hay trabajitos sin requisito")
	Sim.economy.earn(260, "Trabajito")
	ok(Sim.economy.cash > 0, "los ingresos llegan aunque haya deuda")
	Sim.advance(1440 * 30)
	ok(Sim.economy.cash >= 0, "30 días sin hacer nada no rompen la economía")
