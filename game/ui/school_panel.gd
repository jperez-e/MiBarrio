class_name SchoolPanel
extends Modal
## Inscripción, clases, proyectos y exámenes.

signal play(kind: String, level: int, title: String, cb: Callable, opts: Dictionary)
signal activity(what: String)
var place := ""
var _msg := ""

func _init(p: String) -> void:
	place = p
	super("Universidad Caoba" if p == "universidad" else "Cursos de la biblioteca", "ui_estudio", 1060)

func fill() -> void:
	var E: EducationSystem = Sim.education
	if _msg: text(_msg, 21, UiKit.CORAL)
	var mine: Array = E.enrolled.keys().filter(func(s: String) -> bool: return Content.subjects[s].place == place)
	if not mine.is_empty(): add(UiKit.section("En curso"))
	for id: String in mine: _course(id)
	if place == "universidad":
		if E.career == "":
			add(UiKit.section("Elige tu carrera"))
			for c: String in Content.careers:
				var d: Dictionary = Content.careers[c]
				add(UiKit.card(UiKit.hbox([UiKit.vbox([UiKit.label(d.name, 23), UiKit.label("%s  %d asignaturas. Título: %s." % [d.text, d.subjects.size(), d.title], 18, UiKit.MUTED)], 2), UiKit.small(UiKit.button("Elegir", func() -> void:
					E.choose_career(c)
					_msg = "¡Bienvenida la nueva etapa! Ahora inscribe tu primera asignatura."
					refresh(), "primary"), 120)])))
			return
		add(UiKit.section("Pénsum: %s%s" % [Content.careers[E.career].name, "  ·  beca %d%%" % E.scholarship if E.scholarship else ""]))
		for id: String in Content.careers[E.career].subjects: _offer(id)
		add(UiKit.small(UiKit.button("Cambiar de carrera", func() -> void:
			E.career = ""
			for s: String in mine: E.drop(s)
			_msg = "Lo aprobado se conserva; las asignaturas en curso se pierden."
			refresh(), "ghost")))
	else:
		add(UiKit.section("Cursos cortos"))
		for id: String in Content.subjects:
			if Content.subjects[id].place == place: _offer(id)

func _offer(id: String) -> void:
	var E: EducationSystem = Sim.education
	if E.enrolled.has(id): return
	var s: Dictionary = Content.subjects[id]
	var r := E.block_reason(id)
	var b := UiKit.small(UiKit.button("Aprobada ✔" if id in E.passed else "Inscribir\n" + Sim.economy.fmt(E.price(id)), func() -> void:
		var q := E.enroll(id)
		_msg = q if q else "Te inscribiste en %s." % s.name
		refresh(), "primary"), 150)
	b.disabled = r != ""
	var v := UiKit.vbox([UiKit.label(s.name, 22), UiKit.label("%s  %d clases%s. Mejora %s." % [s.text, int(s.classes), " y proyecto" if s.get("project", false) else "", Sim.vitals.skill_label(s.skill)], 17, UiKit.MUTED)], 2)
	if r and not id in E.passed: v.add_child(UiKit.label(r, 17, UiKit.BAD))
	add(UiKit.card(UiKit.hbox([v, b]), UiKit.SAND, 12))

func _course(id: String) -> void:
	var E: EducationSystem = Sim.education
	var s: Dictionary = Content.subjects[id]
	var q: Dictionary = E.enrolled[id]
	var v := UiKit.vbox([UiKit.label(s.name, 24, UiKit.TEAL)], 6)
	v.add_child(UiKit.hbox([UiKit.label("Clases %d/%d" % [q.classes, s.classes], 18, UiKit.INK, false), UiKit.bar(q.classes, s.classes), UiKit.label("Estudio %d%%" % int(q.study * 100), 18, UiKit.INK, false), UiKit.bar(q.study, 1.0, UiKit.GOLD)], 10))
	var row := UiKit.hbox([], 8)
	var cr := E.class_block(id)
	var a := UiKit.small(UiKit.button("Tomar clase (2 h)", func() -> void:
		E.attend(id)
		_msg = "Buena clase. Conocimiento +3 y %s en alza." % Sim.vitals.skill_label(s.skill)
		activity.emit("clase")
		refresh(), "primary"))
	a.disabled = cr != ""
	row.add_child(a)
	if s.get("project", false):
		var p := UiKit.small(UiKit.button("Proyecto entregado ✔" if q.project else "Hacer proyecto (2 h)", func() -> void:
			play.emit(s.exam, int(s.level), "Proyecto: " + s.name, func(sc: float) -> void:
				_msg = "¡Proyecto entregado!" if E.finish_project(id, sc) else "Al proyecto le falta trabajo. Inténtalo de nuevo."
				refresh(), {"subject": id}), "gold"))
		p.disabled = not E.project_ready(id)
		row.add_child(p)
	var ex := E.exam_block(id)
	var x := UiKit.small(UiKit.button("Presentar examen", func() -> void:
		play.emit(s.exam, int(s.level), "Examen: " + s.name, func(sc: float) -> void:
			var r := E.finish_exam(id, sc)
			_msg = ("¡Aprobaste con %d!" if r.ok else "Obtuviste %d. Necesitas 60. Estudia y vuelve mañana.") % r.grade
			if r.title: _msg += " ¡Título obtenido: %s!" % r.title
			refresh(), {"subject": id}), "good"))
	x.disabled = ex != ""
	row.add_child(x)
	v.add_child(row)
	var why := cr if cr else ex
	if why: v.add_child(UiKit.label(why, 17, UiKit.MUTED))
	v.add_child(UiKit.label("Estudiar en mesas, laboratorio o en casa suma hasta 25 puntos al examen.", 16, UiKit.MUTED))
	add(UiKit.card(v))
