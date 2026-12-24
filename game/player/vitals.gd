class_name Vitals
extends SimModule
## Identidad del protagonista, atributos y habilidades.

const STATS := {
	"energia": "Energía", "comida": "Alimentación", "bienestar": "Bienestar", "salud": "Salud", "estres": "Estrés",
	"conocimiento": "Conocimiento", "reputacion": "Reputación", "social": "Trato social", "experiencia": "Experiencia"}
const SKILLS := {
	"tecnologia": "Tecnología", "programacion": "Programación", "comercio": "Comercio", "mecanica": "Mecánica",
	"electricidad": "Electricidad", "diseno": "Diseño", "contabilidad": "Contabilidad", "ensenanza": "Enseñanza",
	"cocina": "Cocina", "deporte": "Deporte"}
const UNCAPPED := ["conocimiento", "experiencia"]
## Cambio por hora según la actividad.
const RATES := {
	"idle": {"energia": -3.6, "comida": -4.2, "estres": -1.5},
	"sleep": {"energia": 13.0, "comida": -1.6, "estres": -5.0, "salud": 0.8},
	"work": {"energia": -6.0, "comida": -5.0, "estres": 3.2, "bienestar": -0.8},
	"study": {"energia": -4.6, "comida": -4.6, "estres": 2.4},
	"fun": {"energia": -4.0, "comida": -4.6, "estres": -9.0, "bienestar": 5.0},
	"rest": {"energia": 5.0, "comida": -3.0, "estres": -7.0, "bienestar": 1.5}}

var name := "Alex"
var look := {"skin": 2, "hair": "corto", "hair_color": 0, "shirt": 0, "pants": 0, "gender": "", "build": 0}
var background := "familia"
var aspiration := "negocio"
var interests: Array = []
var stats := {"energia": 85.0, "comida": 70.0, "bienestar": 60.0, "salud": 85.0, "estres": 15.0,
	"conocimiento": 0.0, "reputacion": 10.0, "social": 10.0, "experiencia": 0.0}
var skills := {}
var sleep_bonus := 1.0

func fields() -> Array[String]:
	return ["name", "look", "background", "aspiration", "interests", "stats", "skills"]

func setup(cfg: Dictionary) -> void:
	name = str(cfg.get("name", name)).strip_edges().left(16)
	if name.is_empty():
		name = "Alex"
	look = cfg.get("look", look)
	background = cfg.get("background", background)
	aspiration = cfg.get("aspiration", aspiration)
	interests = cfg.get("interests", [])
	for s in cfg.get("skills", {}):
		add_skill(s, cfg.skills[s])

func get_stat(s: String) -> float:
	return float(stats.get(s, 0.0))

func set_stat(s: String, v: float) -> void:
	stats[s] = maxf(0.0, v) if s in UNCAPPED else clampf(v, 0.0, 100.0)

func add_stat(s: String, v: float) -> void:
	set_stat(s, get_stat(s) + v)
	Bus.stats_changed.emit()

func skill(s: String) -> float:
	return float(skills.get(s, 0.0))

func add_skill(s: String, v: float) -> void:
	if v > 0 and s in interests:
		v *= 1.25
	var before := int(skill(s))
	skills[s] = clampf(skill(s) + v, 0.0, 100.0)
	if int(skills[s]) / 10 > before / 10:
		Bus.say("Tu habilidad de %s subió a %d" % [skill_label(s), int(skills[s])], "good")
	Bus.stats_changed.emit()

func stat_label(s: String) -> String:
	return STATS.get(s, s)

func skill_label(s: String) -> String:
	return SKILLS.get(s, s)

func tick(mode: String) -> void:
	var r: Dictionary = RATES[mode]
	for s in r:
		var v: float = r[s] / 60.0
		if mode == "sleep" and s == "energia":
			v *= sleep_bonus
		set_stat(s, get_stat(s) + v)
	# el bienestar tiende lentamente a un punto que depende de cómo vives
	var target := 50.0 + Sim.housing.comfort() * 0.6 - maxf(0, get_stat("estres") - 40.0) * 0.6
	if get_stat("comida") < 20: target -= 20.0
	if get_stat("salud") < 40: target -= 15.0
	if get_stat("salud") < 15: target -= 25.0
	if Sim.relations.partner != "": target += 6.0
	set_stat("bienestar", move_toward(get_stat("bienestar"), clampf(target, 5, 95), 0.6 / 60.0))
	if get_stat("comida") <= 5: set_stat("salud", get_stat("salud") - 1.0 / 60.0)
	elif get_stat("estres") > 88: set_stat("salud", get_stat("salud") - 1.0 / 60.0)
	elif get_stat("comida") > 40: set_stat("salud", get_stat("salud") + 0.15 / 60.0)

## 0.6 a 1.15: cómo rindes hoy según tu estado.
func performance() -> float:
	var p := 1.0
	if get_stat("energia") < 25: p -= 0.15
	if get_stat("comida") < 20: p -= 0.1
	if get_stat("estres") > 75: p -= 0.1
	if get_stat("bienestar") > 65: p += 0.08
	if get_stat("salud") < 35: p -= 0.1
	return clampf(p, 0.6, 1.15)
