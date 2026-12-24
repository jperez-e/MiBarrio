class_name CharacterPanel
extends Modal

var tab := "Estado"
var _msg := ""
var _quit := false
const TABS := ["Estado", "Mochila", "Habilidades", "Estudios", "Empleo", "Vínculos"]

func _init(t := "Estado") -> void:
	tab = t
	super("Mi vida", "ui_contactos", 1080)

func fill() -> void:
	var tabs := UiKit.hbox([], 8)
	for t: String in TABS:
		var b := UiKit.small(UiKit.button(t, func() -> void:
			tab = t
			_msg = ""
			refresh(), "primary" if t == tab else "ghost"))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(b)
	add(tabs)
	if _msg: text(_msg, 20, UiKit.CORAL)
	match tab:
		"Estado": _status()
		"Mochila": _bag()
		"Habilidades": _skills()
		"Estudios": _studies()
		"Empleo": _job()
		"Vínculos": _bonds()

func _status() -> void:
	var v: Vitals = Sim.vitals
	var asp: Dictionary = {"negocio": "Tener mi negocio", "profesion": "Dominar una profesión", "comunidad": "Levantar el barrio", "tranquilo": "Vivir en paz", "arte": "Dejar huella"}
	var info := UiKit.vbox([UiKit.label(v.name, 30, UiKit.CORAL), UiKit.label("18 años · %s" % Content.backgrounds[v.background].name, 19, UiKit.MUTED),
		UiKit.label("Sueño: " + asp.get(v.aspiration, ""), 21), UiKit.label("Vives en: " + Sim.housing.def().name, 21),
		UiKit.label("Patrimonio: " + Sim.economy.fmt(Sim.economy.net_worth()), 21)], 2)
	add(UiKit.card(UiKit.hbox([UiKit.tex(PortraitPainter.texture(v.look, "feliz" if v.get_stat("bienestar") > 60 else ("triste" if v.get_stat("bienestar") < 30 else "")), 168), info], 20)))
	var g := UiKit.grid(2, 16)
	for s: String in Vitals.STATS:
		if s in Vitals.UNCAPPED: continue
		var x := v.get_stat(s)
		g.add_child(UiKit.wide(UiKit.hbox([_fixed(v.stat_label(s), 150), UiKit.bar(x, 100, UiKit.stat_color(s, x)), _fixed(str(int(x)), 44)])))
	add(g)
	text("Conocimiento: %d   ·   Experiencia profesional: %d" % [v.get_stat("conocimiento"), v.get_stat("experiencia")], 21)
	var p := v.performance()
	text("Rendimiento de hoy: %d%%. %s" % [int(p * 100), "Estás en tu mejor momento." if p > 1 else ("Vas bien." if p > 0.94 else "Come, descansa o baja el estrés para rendir más.")], 19, UiKit.MUTED)

func _fixed(t: String, w: int) -> Label:
	var l := UiKit.label(t, 20, UiKit.INK, false)
	l.custom_minimum_size.x = w
	return l

func _bag() -> void:
	if Sim.inventory.items.is_empty():
		text("Tu mochila está vacía. El colmado queda cerca.")
		return
	var g := UiKit.grid(2)
	add(g)
	for id: String in Sim.inventory.items:
		var it: Dictionary = Content.items[id]
		var fx := ShopPanel.effect_text(it)
		var row := UiKit.hbox([UiKit.tex(ArtDB.item_icon(id), 56), UiKit.vbox([UiKit.label("%s ×%d" % [it.name, Sim.inventory.count(id)], 21), UiKit.label(fx if fx else it.desc, 16, UiKit.MUTED)], 0)], 10)
		if Sim.inventory.can_use(id):
			row.add_child(UiKit.small(UiKit.button("Leer" if id == "libro" else ("Tomar" if id in ["agua", "cafe", "jugo", "refresco", "calmante", "vitaminas"] else "Comer"), func() -> void:
				Sim.inventory.use(id)
				Audio.play("comer", -4.0)
				_msg = "%s: %s" % [it.name, fx]
				refresh(), "good"), 96))
		elif it.cat in ["regalo", "mueble"]:
			row.add_child(UiKit.small(UiKit.button("Vender " + Sim.economy.fmt(Sim.inventory.sell_price(id)), func() -> void:
				Sim.inventory.sell(id)
				refresh(), "ghost"), 150))
		g.add_child(UiKit.card(row, UiKit.SAND, 10))
	text("Los muebles se colocan desde el botón «Decorar» dentro de tu vivienda.", 17, UiKit.MUTED)

func _skills() -> void:
	var g := UiKit.grid(2, 18)
	for s: String in Vitals.SKILLS:
		var x: float = Sim.vitals.skill(s)
		g.add_child(UiKit.card(UiKit.hbox([_fixed(Sim.vitals.skill_label(s) + (" ★" if s in Sim.vitals.interests else ""), 170), UiKit.bar(x, 100, UiKit.TEAL), _fixed(str(int(x)), 40)]), UiKit.SAND, 10))
	add(g)
	text("★ Interés personal: aprendes un 25% más rápido.", 18, UiKit.MUTED)

func _studies() -> void:
	var e: EducationSystem = Sim.education
	if e.career: text("Carrera: " + Content.careers[e.career].name, 24, UiKit.TEAL)
	else: text("Aún no eliges una carrera. Pregunta en el registro de la Universidad Caoba (El Centro) o toma cursos en la biblioteca.")
	if e.scholarship: text("Beca activa: %d%%" % e.scholarship, 21, UiKit.GOOD)
	for id: String in e.enrolled:
		var s: Dictionary = Content.subjects[id]
		var q: Dictionary = e.enrolled[id]
		var l := "Clases %d/%d  ·  Estudio %d%%" % [q.classes, s.classes, int(q.study * 100)]
		if s.get("project", false): l += "  ·  Proyecto " + ("entregado" if q.project else "pendiente")
		add(UiKit.card(UiKit.vbox([UiKit.label(s.name, 22), UiKit.label(l, 18, UiKit.MUTED)], 2)))
	if not e.titles.is_empty():
		add(UiKit.section("Títulos"))
		for t: String in e.titles: add(UiKit.hbox([UiKit.icon("ui_estudio", 40), UiKit.label(Content.careers[t].title, 23)]))
	if not e.passed.is_empty():
		add(UiKit.section("Aprobadas"))
		for p: String in e.passed: text("%s — %d" % [Content.subjects[p].name, int(e.grades.get(p, 0))], 19)

func _job() -> void:
	var j: JobSystem = Sim.jobs
	if j.current == "":
		text("No tienes empleo. Revisa las ofertas en el teléfono o habla con los dueños de negocios.")
	else:
		var d := j.def()
		text(j.title() + " — " + d.place, 26, UiKit.TEAL)
		text("%s\nHorario: %s, desde las %s (%d horas)\nPago por turno: %s  ·  Acumulado para el viernes: %s" % [d.duties, JobsPanel.days_text(d), Sim.clock.time_text(d.start * 60), int(d.hours), Sim.economy.fmt(j.pay_rate()), Sim.economy.fmt(j.accrued)], 20)
		add(UiKit.hbox([_fixed("Desempeño", 150), UiKit.bar(j.perf * 100, 100, UiKit.stat_color("", j.perf * 100))]))
		text("Turnos: %d  ·  Amonestaciones: %d de 4" % [j.shifts, j.warnings], 20)
		var n := j.next_level_req()
		if not n.is_empty():
			var r := "%d turnos" % int(n.shifts)
			for s: String in n.get("skill", {}): r += ", %s %d" % [Sim.vitals.skill_label(s), int(n.skill[s])]
			text("Próximo ascenso: %s. Requiere %s y buen desempeño." % [n.title, r], 19, UiKit.MUTED)
		add(UiKit.button("¿Seguro? Toca otra vez para renunciar" if _quit else "Renunciar", func() -> void:
			_quit = not _quit
			if _quit:
				refresh()
				return
			j.quit_job()
			_msg = "Dejaste el empleo. Se te pagó lo acumulado."
			refresh(), "ghost"))

func _bonds() -> void:
	var g := UiKit.grid(2)
	add(g)
	for id: String in Content.npcs:
		if not Sim.relations.met.has(id) and not Content.npcs[id].get("family", false): continue
		g.add_child(npc_card(id))

static func npc_card(id: String) -> Control:
	var lv: int = Sim.relations.level(id)
	var v := UiKit.vbox([UiKit.label(Content.npcs[id].name, 21), UiKit.label(Sim.relations.tier(id), 16, UiKit.MUTED), UiKit.bar(maxi(0, lv), 100, UiKit.CORAL, 12)], 2)
	var hist: Array = Sim.relations.log.get(id, [])
	if not hist.is_empty(): v.add_child(UiKit.label("Día %d: %s" % [hist[0].d, hist[0].t], 15, UiKit.MUTED))
	return UiKit.card(UiKit.hbox([UiKit.tex(PortraitPainter.texture(Content.npcs[id].look), 92), v], 12), UiKit.SAND, 10)
