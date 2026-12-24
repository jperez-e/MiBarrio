class_name EventPanel
extends Modal
## Acontecimiento narrativo con decisiones.

const ART := {
	"apagon": ["farol", "poste", "abanico"], "internet": ["computadora", "poste", "pcs"], "familia": ["sofa_f", "mesa", "estufa"], "estudio": ["estante", "pizarra", "pupitre"],
	"trabajo": ["mostrador", "caja_reg", "cajas"], "fiesta": ["radio", "carrito", "mesa_domino"], "deporte": ["aro_o", "grada", "aro"], "casa": ["tinaco", "tendedero", "sofa"],
	"decision": ["banco", "farol", "framboyan"], "negocio": ["estanteria", "mostrador", "refrigerador"], "amistad": ["motor_est", "banco", "palma"], "tecno": ["computadora", "banco_trabajo", "pcs"], "arte": ["framboyan", "aro", "flores"]}
var id := ""
var stage := 0
var result := ""

func _init(e: String) -> void:
	id = e
	super(Content.events[e].title, "ui_estrella", 860)
	closable = false

func fill() -> void:
	var d: Dictionary = Content.events[id]
	add(_banner(ART.get(d.get("art", "decision"), ART.decision)))
	if stage == 0:
		text(Conversation.expand(d.text).replace("{resumen}", summary()), 24)
		for c: Dictionary in Sim.events.choices(id):
			var b := UiKit.button(c.t, func() -> void:
				result = Conversation.expand(Sim.events.choose(id, c))
				stage = 1
				refresh())
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			add(b)
	else:
		text(result, 24)
		add(UiKit.button("Seguir con mi vida", close, "primary"))

func back() -> void:
	if stage == 1: close()

func _banner(props: Array) -> Control:
	var row := UiKit.hbox([], 40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for p: String in props: row.add_child(UiKit.tex(ArtDB.icon(p), 120))
	var night: bool = Content.events[id].get("art") == "apagon"
	return UiKit.card(row, Color("2f3a66") if night else Color("f7c873"), 10)

static func summary() -> String:
	var p := PackedStringArray()
	var E: EducationSystem = Sim.education
	if not Sim.business.owned.is_empty(): p.append("Levantaste %s con tus manos." % Sim.business.owned[0].name)
	if not E.titles.is_empty(): p.append("Te graduaste: %s." % Content.careers[E.titles[0]].title)
	elif not E.passed.is_empty(): p.append("Aprobaste %d asignaturas y no piensas parar." % E.passed.size())
	if Sim.jobs.current: p.append("Trabajas como %s." % Sim.jobs.title().to_lower())
	if Sim.relations.partner: p.append("%s te aprieta la mano por debajo de la mesa." % Content.npc_name(Sim.relations.partner))
	if Sim.has_flag("huerto"): p.append("El huerto del parque ya dio su primera cosecha.")
	if Sim.has_flag("mural_hecho"): p.append("En el mural de la cancha hay alguien que se parece a ti.")
	if Sim.has_flag("inversor"): p.append("Y cuando se va la luz, el parque sigue encendido.")
	if p.is_empty(): p.append("Todavía estás buscando tu lugar, y eso también es una historia.")
	p.append("Tu nombre tiene peso aquí." if Sim.vitals.get_stat("reputacion") > 50 else "El barrio te va conociendo poco a poco.")
	return " ".join(p)
