class_name JobSystem
extends SimModule
## Solicitudes, turnos, desempeño, ascensos y nómina semanal (se paga el viernes a las 6 p. m.).

var current := ""
var level := 0
var shifts := 0
var perf := 0.6
var warnings := 0
var accrued := 0
var bonus_pay := 0
var worked_day := -1
var hired_day := 0
var history := {} ## empleo -> turnos totales
var banned := {} ## empleo -> día en que puedes volver a solicitar
var _worked_yesterday_check := true

func fields() -> Array[String]:
	return ["current", "level", "shifts", "perf", "warnings", "accrued", "bonus_pay", "worked_day", "hired_day", "history", "banned"]

func def(id := "") -> Dictionary:
	return Content.jobs.get(id if id else current, {})

func missing(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var req: Dictionary = def(id).get("req", {})
	for s in req.get("skill", {}):
		if Sim.vitals.skill(s) < req.skill[s]:
			out.append("%s %d (tienes %d)" % [Sim.vitals.skill_label(s), req.skill[s], int(Sim.vitals.skill(s))])
	for s in req.get("stat", {}):
		if Sim.vitals.get_stat(s) < req.stat[s]:
			out.append("%s %d (tienes %d)" % [Sim.vitals.stat_label(s), req.stat[s], int(Sim.vitals.get_stat(s))])
	if req.has("any_of"):
		var ok := false
		var names := PackedStringArray()
		for t in req.any_of:
			ok = ok or t in Sim.education.titles or t in Sim.education.passed
			names.append(Content.careers[t].title if Content.careers.has(t) else Content.subjects[t].name)
		if not ok:
			out.append("Formación: " + " o ".join(names))
	if req.has("vehicle") and Sim.transport.owned.is_empty():
		out.append("Bicicleta o vehículo propio")
	if int(banned.get(id, 0)) > Sim.clock.day:
		out.append("Podrás volver a solicitar el %s" % Sim.clock.date_text(int(banned[id])))
	return out

func apply_for(id: String) -> String:
	if id == current:
		return "Ya trabajas aquí"
	var m := missing(id)
	if not m.is_empty():
		return "Te falta: " + ", ".join(m)
	hire(id)
	return ""

func hire(id: String) -> void:
	if current:
		quit_job(false)
	current = id
	level = 0
	shifts = 0
	perf = 0.6
	warnings = 0
	bonus_pay = 0
	hired_day = Sim.clock.day
	worked_day = -1
	Sim.count("empleos")
	Sim.count("empleo_" + id)
	Bus.say("¡Conseguiste trabajo: %s!" % def().name, "good")

func quit_job(polite := true) -> void:
	if accrued > 0:
		pay()
	if polite and def().get("boss", ""):
		Sim.relations.note(def().boss, "Renunciaste a %s" % def().name)
	current = ""
	warnings = 0
	bonus_pay = 0

func title(id := "", lv := -1) -> String:
	var d := def(id)
	return d.levels[level if lv < 0 else lv].title

func pay_rate() -> int:
	if current == "":
		return 0
	return int(def().levels[level].pay) + bonus_pay

func weekly_estimate() -> int:
	return pay_rate() * def().days.size() if current else 0

func works_on(d: int) -> bool:
	return current != "" and def().days.has(float(Sim.clock.weekday(d)))

func shift_status() -> String:
	if current == "":
		return "No tienes empleo"
	if worked_day == Sim.clock.day:
		return "Ya cumpliste tu turno de hoy"
	if not works_on(Sim.clock.day):
		return "Hoy es tu día libre"
	var start := int(def().start)
	var m: float = Sim.clock.minute
	if m < start * 60 - 60:
		return "Tu turno empieza a las %s" % Sim.clock.time_text(start * 60)
	if m > start * 60 + 180:
		return "Llegaste demasiado tarde al turno de hoy"
	if Sim.vitals.get_stat("energia") < 15:
		return "Estás sin energías para trabajar"
	return ""

## score: resultado 0..1 de la actividad interactiva del turno.
func finish_shift(score: float) -> Dictionary:
	var d := def()
	var late: bool = Sim.clock.minute > d.start * 60 + 30
	var quality := clampf(score * Sim.vitals.performance() - (0.1 if late else 0.0), 0.0, 1.0)
	perf = lerpf(perf, quality, 0.3)
	var wage := pay_rate()
	var tip := int(float(d.get("tip", 0)) * quality * (1.0 + Sim.vitals.get_stat("social") / 150.0))
	accrued += wage
	worked_day = Sim.clock.day
	shifts += 1
	history[current] = int(history.get(current, 0)) + 1
	Sim.advance(int(d.hours) * 60, "work")
	if tip > 0:
		Sim.economy.earn(tip, "Propinas y comisiones")
	for s in d.get("trains", {}):
		Sim.vitals.add_skill(s, d.trains[s] * (0.5 + quality))
	Sim.vitals.add_stat("experiencia", 2.0 + quality * 2.0)
	Sim.vitals.add_stat("reputacion", 0.8 if quality > 0.5 else -0.4)
	if d.get("boss", ""):
		Sim.relations.change(d.boss, 1 if quality >= 0.45 else -1)
	Sim.count("turnos")
	Sim.count("turnos_" + current)
	if late:
		add_warning("tardanza")
	var promoted := try_promote()
	return {"wage": wage, "tip": tip, "quality": quality, "late": late, "promoted": promoted}

func next_level_req() -> Dictionary:
	if current == "": return {} # pudo perder el empleo durante el turno
	var lv: Array = def().levels
	return lv[level + 1] if level + 1 < lv.size() else {}

func try_promote() -> bool:
	var n := next_level_req()
	if n.is_empty() or shifts < int(n.shifts) or perf < 0.55:
		return false
	for s in n.get("skill", {}):
		if Sim.vitals.skill(s) < n.skill[s]:
			return false
	level += 1
	Sim.count("ascensos")
	Bus.say("¡Ascenso! Ahora eres %s" % title(), "good")
	return true

func add_warning(why: String) -> void:
	if current == "":
		return
	warnings += 1
	if warnings >= 4:
		var id := current
		quit_job(false)
		banned[id] = Sim.clock.day + 7
		Sim.vitals.add_stat("reputacion", -4)
		Sim.vitals.add_stat("estres", 10)
		Sim.relations.message(def(id).get("boss", ""), "Lo siento, pero no puedo contar contigo así. Dejemos el trabajo aquí. Si cambias, hablamos en unos días.")
	else:
		Bus.say("Amonestación en el trabajo (%s): %d de 4" % [why, warnings], "bad")

func pay() -> void:
	Sim.economy.earn(accrued, "Nómina: %s" % def().name)
	accrued = 0
	Sim.count("cobros")

func on_hour(h: int) -> void:
	if h == 18 and Sim.clock.weekday() == 4 and accrued > 0:
		Bus.say("Te depositaron la semana: %s" % Sim.economy.fmt(accrued), "good")
		pay()

func on_day() -> void:
	var y := Sim.clock.day - 1
	if works_on(y) and worked_day != y and y > hired_day:
		add_warning("ausencia")
	elif Sim.clock.weekday() == 0 and warnings > 0:
		warnings -= 1
