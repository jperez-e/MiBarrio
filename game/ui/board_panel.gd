class_name BoardPanel
extends Modal
## Tablón comunitario: encargos del día y noticias del barrio.

var acts: Interactions

func _init(a: Interactions) -> void:
	acts = a
	super("Tablón comunitario", "ui_mision", 820)

func fill() -> void:
	add(UiKit.section("Se busca ayuda"))
	add(UiKit.button("Trabajitos de hoy", func() -> void:
		close()
		acts.freelance(), "primary", "ui_moneda"))
	add(UiKit.button("Ofertas de empleo", func() -> void: acts.game.open(JobsPanel.new()), "", "ui_empleo"))
	add(UiKit.section("Noticias"))
	var n: Array = ["Domingos de parque: trae tu silla y tu mejor cuento."]
	if Sim.has_flag("huerto"): n.append("El huerto necesita quien riegue los jueves. Pregunte por Papá Chelo.")
	if Sim.has_flag("mural_hecho"): n.append("El mural de la cancha ya tiene más fotos que el alcalde.")
	if Sim.has_flag("inversor"): n.append("El inversor comunitario funciona. No conectar planchas, por favor.")
	if Sim.has_flag("app"): n.append("Descarga Barrio Activo, hecha por Kiara, la de la casa amarilla.")
	if Sim.clock.weather == "lluvia": n.append("Hoy hay aviso de lluvia entre las %s y las %s." % [Sim.clock.time_text(Sim.clock.rain_from * 60), Sim.clock.time_text(Sim.clock.rain_to * 60)])
	for b: Dictionary in Sim.business.owned: n.append("Visite %s. ¡Negocio de aquí!" % b.name)
	for t: String in n: add(UiKit.card(UiKit.label(t, 21), Color("fff0b8")))
