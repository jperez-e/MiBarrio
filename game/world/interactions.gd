class_name Interactions
extends Node
## Traduce la acción de cada punto interactivo del mapa a sistemas y ventanas.

var game: Game

func info(t: String, m: String, o: Array = [], ic := "") -> void: game.info(t, m, o, ic)

func enter(b: Dictionary) -> void:
	var h := Sim.clock.hour()
	if b.has("home") and Sim.housing.current != b.home:
		var d: Dictionary = Content.homes[b.home]
		info(b.label, "%s\n\nPuedes alquilar o comprar desde aquí." % d.text, [{"t": "Ver opciones de vivienda", "kind": "primary", "cb": func() -> void: game.open(HousingPanel.new())}, {"t": "Ahora no", "kind": "ghost"}], "ui_casa")
		return
	if b.has("open") and (h < b.open[0] or h >= b.open[1]):
		info(b.label, "Está cerrado. Abre de %s a %s." % [Sim.clock.time_text(b.open[0] * 60), Sim.clock.time_text(b.open[1] * 60)])
		return
	game.go(b.to)

func talk(n: NpcActor) -> void:
	n.talk(true, game.player.cell)
	game.player.look_at_cell(n.cell)
	var c := Conversation.new(n.npc_id)
	c.wants.connect(func(w: String) -> void:
		if w == "gift":
			var g := GiftPanel.new()
			g.chosen.connect(func(i: String) -> void:
				var r: String = Sim.relations.gift(n.npc_id, i)
				if r: c.react(r))
			game.open(g)
		else: _hang(n.npc_id, c))
	c.tree_exited.connect(func() -> void: if is_instance_valid(n): n.talk(false))
	game.open(c)

const HANG := {"wilkin": "Tiraron al aro hasta que se cansaron los brazos.", "chelo": "Te contó del ciclón del 79 y te enseñó una jugada de dominó.", "milagros": "Doblaron ropa, vieron la novela y se rieron de todo el mundo.",
	"kiara": "Compartieron audífonos y discutieron si el algoritmo tenía razón.", "luisan": "Caminaron buscando paredes con potencial.", "mercedes": "Escuchaste el noticiero completo del barrio, edición extendida.",
	"fello": "Te enseñó a leer la libreta como quien lee un mapa.", "yulissa": "Desarmaron un radio viejo solo por curiosidad.", "ines": "Leyeron en silencio. Un silencio bueno.", "nolasco": "Hablaron poco. Aprendiste bastante.",
	"bencosme": "Café, cuentas y una anécdota que no le cuenta a nadie.", "rosanna": "Planificaron metas en una servilleta."}

func _hang(id: String, c: Conversation) -> void:
	var f := "rato_" + id
	if int(Sim.flags.get(f, 0)) == Sim.clock.day:
		c.react("Hoy ya compartimos bastante. ¡Déjame extrañarte!", "")
		return
	if Sim.vitals.get_stat("energia") < 15:
		c.react("Se te nota el cansancio. Ve a dormir y lo dejamos para otro día.", "")
		return
	Sim.flags[f] = Sim.clock.day
	Sim.advance(90, "fun")
	Sim.relations.change(id, 7 if Sim.relations.partner == id else 5, "Pasaron un rato juntos")
	Sim.vitals.add_stat("social", 2)
	Sim.count("ratos")
	c.react(HANG.get(id, "Pasaron un buen rato."))

func run(a: Dictionary, spot: Dictionary) -> void:
	match a.type:
		"shop": _shop(a.shop)
		"sleep": _sleep()
		"rest": _timed("Descansar", "Una hora de descanso baja el estrés y recupera algo de energía.", 60, "rest")
		"rest_bench":
			Sim.advance(30, "rest")
			game.hud.toast(["Pasó media hora. La brisa hizo lo suyo.", "Miraste a la gente pasar. Bajó el estrés.", "Un perro del barrio te acompañó un rato."].pick_random())
		"tv":
			if not Sim.clock.power_on(): info("Televisor", "Sin luz no hay pelota ni novela.")
			else: _timed("Ver televisión", "Una hora de pelota, novela o noticias.", 60, "fun")
		"read":
			_timed("Leer", "Una hora de lectura sube tu conocimiento y te relaja.", 60, "rest", func() -> void: Rules.apply({"stat": {"conocimiento": 2, "estres": -3}, "counter": {"lecturas": 1}}))
		"cook": game.open(CookPanel.new(a.get("free", false)))
		"study", "pc": _study(a)
		"school":
			var s := SchoolPanel.new(a.place)
			s.play.connect(func(k: String, lv: int, t: String, cb: Callable, o: Dictionary) -> void: game.play(k, lv, t, cb, o))
			game.open(s)
		"work": _work(a)
		"bank": game.open(BankPanel.new())
		"travel": _travel()
		"basket": _basket()
		"domino": _domino()
		"board": game.open(BoardPanel.new(self))
		"barber": _look("Barbería de Luisán", ["hair", "hair_color", "extras"], 250)
		"wardrobe": _wardrobe()
		"garage": _garage()
		"gym": _gym()
		"business": open_business(a.local)

func _timed(t: String, msg: String, minutes: int, mode: String, after := Callable()) -> void:
	info(t, msg, [{"t": "Hacerlo (%d min)" % minutes, "kind": "primary", "cb": func() -> void:
		Sim.advance(minutes, mode)
		if after.is_valid(): after.call()
		game.hud.toast("Pasaron %d minutos." % minutes)}, {"t": "Mejor no", "kind": "ghost"}])

func _shop(id: String) -> void:
	var s: Dictionary = Content.shops[id]
	var h := Sim.clock.hour()
	if h < s.open[0] or h >= s.open[1]: info(s.name, "Atienden de %s a %s." % [Sim.clock.time_text(s.open[0] * 60), Sim.clock.time_text(s.open[1] * 60)])
	else: game.open(ShopPanel.new(id))

func _sleep() -> void:
	var def: Dictionary = game.map.def
	if not def.has("home") or def.home != Sim.housing.current: return
	var to6 := Sim.clock.minutes_until(6)
	var opts: Array = [{"t": "Dormir hasta las 6:00 a. m. (%d h)" % roundi(to6 / 60.0), "kind": "primary", "cb": func() -> void: game.sleep_until(to6)}]
	if to6 > 720: opts[0] = {"t": "Dormir 8 horas", "kind": "primary", "cb": func() -> void: game.sleep_until(480)}
	opts.append({"t": "Siesta de 2 horas", "cb": func() -> void: game.sleep_until(120)})
	opts.append({"t": "Decorar esta vivienda", "kind": "gold", "cb": game.start_decorating})
	opts.append({"t": "Todavía no", "kind": "ghost"})
	info("Tu cama", "Dormir recupera energía y salud. La partida se guarda sola.", opts, "ui_energia")

func _study(a: Dictionary) -> void:
	if a.type == "pc" and not Sim.clock.power_on():
		info("Sin electricidad", "La computadora tendrá que esperar a que llegue la luz.")
		return
	if Sim.vitals.get_stat("energia") < 10:
		info("Cansancio", "Las letras se mueven solas. Necesitas descansar primero.")
		return
	var opts: Array = []
	for id: String in Sim.education.enrolled:
		var s := id
		opts.append({"t": "Estudiar %s (1 h) — %d%%" % [Content.subjects[s].name, int(Sim.education.enrolled[s].study * 100)], "kind": "primary", "cb": func() -> void:
			Sim.education.study(s, a.bonus)
			game.hud.toast("Estudio de %s: %d%%" % [Content.subjects[s].name, int(Sim.education.enrolled[s].study * 100)], "good")
			run.call_deferred(a, {})})
	if a.type == "pc":
		opts.append({"t": "Practicar programación (1 h)", "cb": func() -> void:
			game.play("codigo", mini(3, int(Sim.vitals.skill("programacion") / 25.0)), "Práctica de programación", func(sc: float) -> void:
				Sim.advance(60, "study")
				Rules.apply({"skill": {"programacion": 0.6 + sc * 1.6, "tecnologia": 0.4}, "stat": {"conocimiento": 1}}))})
		opts.append({"t": "Practicar diseño (1 h)", "cb": func() -> void:
			game.play("color", mini(3, int(Sim.vitals.skill("diseno") / 25.0)), "Práctica de diseño", func(sc: float) -> void:
				Sim.advance(60, "study")
				Rules.apply({"skill": {"diseno": 0.6 + sc * 1.6}}))})
		opts.append({"t": "Buscar trabajitos por internet", "cb": freelance})
	else:
		opts.append({"t": "Estudio libre (1 h)", "cb": func() -> void:
			Sim.education.study("", a.bonus)
			game.hud.toast("Aprendiste algo nuevo.", "good")})
	opts.append({"t": "Salir", "kind": "ghost"})
	info("Espacio de estudio", "¿A qué le dedicas la próxima hora?", opts, "ui_estudio")

const GIGS := [["despacho", "comercio", "Ayudar en un puesto del mercado", 0, 260], ["balance", "contabilidad", "Cuadrar las cuentas de un vecino", 5, 380], ["celular", "tecnologia", "Reparar un celular a domicilio", 8, 420], ["color", "diseno", "Diseñar un volante", 10, 520], ["codigo", "programacion", "Corregir una página web", 20, 850], ["circuito", "electricidad", "Arreglar una instalación", 15, 700]]

## Trabajos sueltos: vía de recuperación siempre disponible, una vez al día.
func freelance() -> void:
	if int(Sim.flags.get("gig_dia", 0)) == Sim.clock.day:
		info("Trabajitos", "Ya hiciste un encargo hoy. Mañana habrá más.")
		return
	if Sim.vitals.get_stat("energia") < 12:
		info("Trabajitos", "Necesitas algo de energía para aceptar un encargo.")
		return
	var opts: Array = []
	for g: Array in GIGS:
		var ok: bool = Sim.vitals.skill(g[1]) >= g[3]
		opts.append({"t": "%s — hasta %s%s" % [g[2], Sim.economy.fmt(g[4]), "" if ok else "  (pide %s %d)" % [Sim.vitals.skill_label(g[1]), g[3]]], "disabled": not ok, "cb": func() -> void:
			game.play(g[0], mini(2, int(Sim.vitals.skill(g[1]) / 30.0)), g[2], func(sc: float) -> void:
				Sim.flags["gig_dia"] = Sim.clock.day
				Sim.advance(120, "work")
				Sim.economy.earn(int(g[4] * (0.35 + 0.65 * sc)), "Trabajito: " + g[2])
				Rules.apply({"skill": {g[1]: 1.0 + sc}, "stat": {"experiencia": 1}})
				Sim.count("trabajitos"))})
	opts.append({"t": "Ninguno por ahora", "kind": "ghost"})
	info("Trabajitos de hoy", "Encargos sueltos de unas 2 horas. Uno por día.", opts, "ui_moneda")

const PRACTICE := {"pc": ["tecnologia", "Práctica de reparación"], "motor": ["mecanica", "Práctica de mecánica"], "codigo": ["programacion", "Práctica de código"]}

func _school_pc(sc: float) -> void:
	Sim.advance(60, "work")
	if sc >= 0.45:
		Sim.set_flag("yuli_pc")
		info("¡Encendió!", "Yulissa sonríe: «Mañana cuarenta muchachos te van a dar las gracias sin saber tu nombre».")
	else: info("Casi", "Yulissa: «Respira. Descarta primero las piezas sanas y vuelve a intentarlo».")

func _work(a: Dictionary) -> void:
	var opts: Array = []
	var msg := ""
	if a.get("practice", "") == "pc" and Sim.has_flag("yuli_reto") and not Sim.has_flag("yuli_pc"):
		opts.append({"t": "Reparar la computadora de la escuela", "kind": "gold", "cb": func() -> void: game.play("pc", 0, "La computadora de la escuela", _school_pc, {"rounds": 2})})
	if Sim.jobs.current in a.jobs:
		var st: String = Sim.jobs.shift_status()
		msg = "%s · %s por turno" % [Sim.jobs.title(), Sim.economy.fmt(Sim.jobs.pay_rate())]
		if st: msg += "\n" + st
		opts.append({"t": "Empezar turno (%d h)" % int(Sim.jobs.def().hours), "kind": "primary", "disabled": st != "", "cb": shift})
	else:
		opts.append({"t": "Ver vacantes de este lugar", "kind": "primary", "cb": func() -> void: game.open(JobsPanel.new(a.jobs))})
	if a.has("practice"):
		var p: Array = PRACTICE[a.practice]
		opts.append({"t": p[1] + " (1 h)", "disabled": Sim.vitals.get_stat("energia") < 12, "cb": func() -> void:
			game.play(a.practice, mini(3, int(Sim.vitals.skill(p[0]) / 25.0)), p[1], func(sc: float) -> void:
				Sim.advance(60, "work")
				Rules.apply({"skill": {p[0]: 0.7 + sc * 1.8}}))})
	opts.append({"t": "Salir", "kind": "ghost"})
	info(game.map.def.name, msg, opts, "ui_empleo")

func shift() -> void:
	var d: Dictionary = Sim.jobs.def()
	var done := func(sc: float) -> void:
		var job: String = Sim.jobs.current
		var r: Dictionary = Sim.jobs.finish_shift(sc)
		var m := "Rendimiento: %d%%\nGanaste %s (se deposita el viernes)." % [int(r.quality * 100), Sim.economy.fmt(r.wage)]
		if r.tip > 0: m += "\nPropinas y comisiones: %s en mano." % Sim.economy.fmt(r.tip)
		if r.late: m += "\nLlegaste tarde: te amonestaron."
		if r.promoted: m += "\n\n¡Te ascendieron! Ahora eres %s." % Sim.jobs.title()
		info("Fin del turno", m, [], "ui_empleo")
		var e: String = Sim.events.work_event(job)
		if e: Sim.events.queue.append(e)
	if d.mini == "entregas":
		var go := func() -> void:
			await game.go("barrio", Vector2(17.5, 8.5))
			game.start_delivery(done)
		info("Reparto", "Lleva cada pedido a la casa marcada antes de que se acabe el tiempo. La flecha dorada te guía. En vehículo vas más rápido.", [{"t": "¡A la calle!", "kind": "primary", "cb": go}])
	else:
		var main_skill: String = d.trains.keys()[0]
		game.play(d.mini, mini(3, int(Sim.vitals.skill(main_skill) / 28.0)), "%s — %s" % [Sim.jobs.title(), d.place], done, {"job": Sim.jobs.current, "subject": ""})

func _travel() -> void:
	var here := game.map.id
	var dest := "centro" if here == "barrio" else "barrio"
	var t := TravelPanel.new(Content.maps[dest].name)
	var follow: bool = game.guide.has("at") and game.hop.get("kind", "") == "travel"
	t.go.connect(func(o: Dictionary) -> void:
		if not Sim.transport.travel(o): return
		game.guided = follow
		var at := {"centro": Vector2(18.5, 15.5), "barrio": Vector2(28.5, 26.5)}
		if o.id == "metro" and dest == "centro": at.centro = Vector2(29.5, 16.6)
		await game.go(dest, at[dest])
		game.hud.toast(["El chofer puso una bachata y todo el mundo cantó.", "Llegaste con dos conversaciones nuevas en la cabeza.", "Hoy el tráfico estuvo decente. Milagro."].pick_random() if not o.own and o.id != "pie" else "Llegaste a %s." % Content.maps[dest].name))
	game.open(t)

func _basket() -> void:
	if Sim.vitals.get_stat("energia") < 12:
		info("Cancha", "Las piernas no te dan. Descansa primero.")
		return
	game.play("basket", mini(3, int(Sim.vitals.skill("deporte") / 22.0)), "Tiros en la cancha", func(sc: float) -> void:
		Sim.advance(45, "fun")
		Rules.apply({"skill": {"deporte": 1.0 + sc * 2.0}, "stat": {"salud": 2, "energia": -5}})
		for id in ["wilkin", "yulissa"]:
			if game.crowd.npcs.has(id) and is_instance_valid(game.crowd.npcs[id]) and game.crowd.npcs[id].cell.distance_to(game.player.cell) < 10: Sim.relations.change(id, 2))

func _domino() -> void:
	info("Mesa de dominó", "Una mano dura cerca de una hora. ¿Te sientas?", [{"t": "Jugar una mano (1 h)", "kind": "primary", "cb": func() -> void:
		Sim.advance(60, "fun")
		Sim.count("domino")
		var win := randf() < 0.4 + minf(0.35, Sim.vitals.get_stat("conocimiento") / 300.0)
		for id: String in ["chelo", "nolasco"]:
			if game.crowd.npcs.has(id): Sim.relations.change(id, 2)
		Rules.apply({"stat": {"social": 1, "bienestar": 4 if win else 2}})
		info("¡Capicúa!" if win else "Te trancaron el juego", "Ganaste la mano y te aplaudieron hasta los que pasaban." if win else "Te quedaste con el doble seis en la mano. Se van a reír hasta el domingo.")}, {"t": "Luego", "kind": "ghost"}])

func _look(t: String, parts: Array, price: int) -> void:
	var l := LookPanel.new(t, parts, price)
	l.done.connect(func() -> void:
		game.player.look = Sim.vitals.look
		game.player.refresh_look())
	game.open(l)

func _wardrobe() -> void:
	info("Ropero", "", [{"t": "Cambiarme de ropa", "kind": "primary", "cb": func() -> void: _look("Tu ropa", ["shirt", "pants", "extras"], 0)}, {"t": "Decorar esta vivienda", "kind": "gold", "cb": game.start_decorating, "disabled": game.map.def.get("home", "") != Sim.housing.current}, {"t": "Cerrar", "kind": "ghost"}], "ui_casa")

func _garage() -> void:
	var opts: Array = []
	for id: String in Sim.transport.owned:
		var c: int = Sim.transport.repair_cost(id)
		opts.append({"t": "%s: %d%% — %s" % [Content.vehicles[id].name, int(Sim.transport.owned[id]), "en buen estado" if c < 10 else "reparar por " + Sim.economy.fmt(c)], "disabled": c < 10 or not Sim.economy.can_pay(c), "cb": func() -> void:
			Sim.transport.repair(id)
			game.hud.toast("Quedó como nuevo.", "good")})
	opts.append({"t": "Salir", "kind": "ghost"})
	info("Taller Nolasco", "Mantén tus vehículos en buen estado." if opts.size() > 1 else "Todavía no tienes vehículo. En PlazaTec Hogar, en el Centro, venden bicicletas y motores.", opts, "ui_bici")

func _gym() -> void:
	info("Gimnasio Caoba", "Entrenar una hora cuesta RD$80. Mejora salud y deporte.", [{"t": "Entrenar", "kind": "primary", "disabled": Sim.economy.cash < 80 or Sim.vitals.get_stat("energia") < 20, "cb": func() -> void:
		Sim.economy.spend(80, "Gimnasio")
		Sim.advance(60, "fun")
		Rules.apply({"stat": {"salud": 6, "energia": -10}, "skill": {"deporte": 1.5}, "counter": {"gimnasio": 1}})
		game.hud.toast("Buen entrenamiento.", "good")}, {"t": "Hoy no", "kind": "ghost"}])

func open_business(local: String) -> void:
	var p := BusinessPanel.new(local)
	p.work.connect(func(b: Dictionary) -> void:
		var d: Dictionary = Sim.business.def(b)
		var s: String = d.get("trains", {"comercio": 1}).keys()[0]
		game.play(d.mini, mini(3, int(Sim.vitals.skill(s) / 28.0)), b.name, func(sc: float) -> void:
			Sim.business.work(b, sc)
			game.hud.toast("Atendiste %s. Hoy habrá más ventas." % b.name, "good")))
	game.open(p)

func show_event(id: String) -> void:
	if id: game.open(EventPanel.new(id))
