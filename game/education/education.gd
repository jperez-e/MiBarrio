class_name EducationSystem
extends SimModule
## Carreras, asignaturas con prerrequisitos, clases, estudio, proyectos, exámenes y títulos.

const MAX_ACTIVE := 2
const PASS := 0.6
var career := ""
var enrolled := {} ## asignatura -> {classes, study, project}
var passed: Array = []
var titles: Array = []
var grades := {}
var scholarship := 0 ## porcentaje
var class_day := {} ## asignatura -> último día de clase
var retry_day := {}

func fields() -> Array[String]:
	return ["career", "enrolled", "passed", "titles", "grades", "scholarship", "class_day", "retry_day"]

func sub(id: String) -> Dictionary:
	return Content.subjects[id]

func price(id: String) -> int:
	return int(sub(id).price * (100 - scholarship) / 100.0)

func choose_career(id: String) -> void:
	if career != id:
		if career:
			Sim.count("cambios_carrera")
			for s in enrolled.keys():
				if s in Content.careers[career].subjects:
					enrolled.erase(s)
		career = id
		Sim.count("carrera")

func block_reason(id: String) -> String:
	if id in passed: return "Aprobada"
	if enrolled.has(id): return "En curso"
	for p in sub(id).get("req", []):
		if not p in passed: return "Requiere: " + sub(p).name
	if enrolled.size() >= MAX_ACTIVE: return "Máximo %d asignaturas a la vez" % MAX_ACTIVE
	if not Sim.economy.can_pay(price(id)): return "Cuesta " + Sim.economy.fmt(price(id))
	return ""

func enroll(id: String) -> String:
	var r := block_reason(id)
	if r: return r
	Sim.economy.spend(price(id), "Inscripción: " + sub(id).name)
	enrolled[id] = {"classes": 0, "study": 0.0, "project": false}
	Sim.count("inscripciones")
	return ""

func drop(id: String) -> void:
	enrolled.erase(id)

func class_block(id: String) -> String:
	if int(class_day.get(id, -1)) == Sim.clock.day: return "Ya tomaste esta clase hoy"
	if enrolled[id].classes >= int(sub(id).classes): return "Completaste las clases"
	if Sim.clock.weekday() == 6: return "Los domingos no hay clases"
	var h := Sim.clock.hour()
	if h < 8 or h >= 20: return "Las clases son de 8 a. m. a 8 p. m."
	if Sim.vitals.get_stat("energia") < 12: return "Estás sin energías para estudiar"
	return ""

func attend(id: String) -> void:
	enrolled[id].classes += 1
	class_day[id] = Sim.clock.day
	Sim.advance(120, "study")
	Sim.vitals.add_stat("conocimiento", 3)
	Sim.vitals.add_skill(sub(id).skill, float(sub(id).get("gain", 2.0)))
	Sim.count("clases")

## Una hora de estudio; el resultado depende del lugar y de tu estado.
func study(id: String, place_bonus := 1.0) -> float:
	var gain := 0.2 * place_bonus * Sim.vitals.performance()
	Sim.advance(60, "study")
	Sim.vitals.add_stat("conocimiento", 1.5)
	Sim.count("estudio")
	if enrolled.has(id):
		enrolled[id].study = minf(1.0, enrolled[id].study + gain)
	return gain

func project_ready(id: String) -> bool:
	return sub(id).get("project", false) and not enrolled[id].project and enrolled[id].classes >= ceili(sub(id).classes / 2.0)

func finish_project(id: String, score: float) -> bool:
	Sim.advance(120, "study")
	if score >= 0.5:
		enrolled[id].project = true
		Sim.vitals.add_skill(sub(id).skill, 2.0)
		Sim.count("proyectos")
		return true
	return false

func exam_block(id: String) -> String:
	var e: Dictionary = enrolled[id]
	if e.classes < int(sub(id).classes): return "Te faltan %d clases" % (int(sub(id).classes) - int(e.classes))
	if sub(id).get("project", false) and not e.project: return "Te falta entregar el proyecto"
	if int(retry_day.get(id, 0)) > Sim.clock.day: return "Puedes reintentar el %s" % Sim.clock.date_text(int(retry_day[id]))
	return ""

func finish_exam(id: String, score: float) -> Dictionary:
	var final := clampf(score * 0.8 + float(enrolled[id].study) * 0.25, 0.0, 1.0)
	Sim.advance(90, "study")
	var r := {"grade": int(final * 100), "ok": final >= PASS, "title": ""}
	if not r.ok:
		retry_day[id] = Sim.clock.day + 1
		Sim.vitals.add_stat("estres", 8)
		return r
	enrolled.erase(id)
	passed.append(id)
	grades[id] = r.grade
	Sim.vitals.add_skill(sub(id).skill, float(sub(id).get("reward", 6)))
	Sim.vitals.add_stat("conocimiento", 8)
	Sim.vitals.add_stat("bienestar", 6)
	Sim.count("aprobadas")
	for c in Content.careers:
		if not c in titles and Content.careers[c].subjects.all(func(s: Variant) -> bool: return s in passed):
			titles.append(c)
			r.title = Content.careers[c].title
			Sim.vitals.add_stat("reputacion", 12)
			Sim.vitals.add_stat("bienestar", 15)
			Sim.count("titulos")
	return r

func on_day() -> void:
	pass
