class_name Phone
extends Modal
## Teléfono del personaje.

signal open_app(app: String)
var app := ""

func _init() -> void:
	super("Teléfono", "ui_telefono", 720)

func fill() -> void:
	match app:
		"mensajes": _messages()
		"contactos": _contacts()
		"calendario": _calendar()
		"directorio": _directory()
		_:
			set_title("%s · %s" % [Sim.clock.time_text(), Sim.clock.date_text()])
			var g := UiKit.grid(4, 16)
			for a: Array in [["mensajes", "Mensajes", "ui_mensaje"], ["contactos", "Contactos", "ui_contactos"], ["calendario", "Calendario", "ui_calendario"], ["mapa", "Mapa", "ui_mapa"],
				["empleos", "Empleos", "ui_empleo"], ["banco", "Banco", "ui_banco"], ["objetivos", "Objetivos", "ui_mision"], ["negocios", "Negocios", "ui_negocio"],
				["vivienda", "Vivienda", "ui_casa"], ["directorio", "Directorio", "ui_transporte"], ["freelance", "Trabajitos", "ui_moneda"], ["guardar", "Guardar", "ui_guardar"]]:
				var n: String = a[1]
				if a[0] == "mensajes" and Sim.relations.unread > 0: n += " (%d)" % Sim.relations.unread
				var b := UiKit.button(n, func() -> void:
					if a[0] in ["mensajes", "contactos", "calendario", "directorio"]:
						app = a[0]
						refresh()
					else: open_app.emit(a[0]), "", a[2])
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
				b.add_theme_constant_override("icon_max_width", 62)
				b.add_theme_font_size_override("font_size", UiKit.fs(17))
				b.custom_minimum_size = Vector2(150, 128)
				b.size_flags_horizontal = SIZE_EXPAND_FILL
				g.add_child(b)
			add(g)
	if app: footer.add_child(UiKit.button("Volver al inicio", func() -> void:
		app = ""
		refresh(), "ghost"))

func back() -> void:
	if app:
		app = ""
		refresh()
	else: close()

func _messages() -> void:
	set_title("Mensajes")
	Sim.relations.unread = 0
	Bus.stats_changed.emit()
	if Sim.relations.messages.is_empty(): text("Sin mensajes.")
	for m: Dictionary in Sim.relations.messages:
		var from: String = m.f
		var v := UiKit.vbox([UiKit.label("%s · día %d, %s" % [Content.npc_name(from), m.d, Sim.clock.time_text(m.m)], 17, UiKit.CORAL), UiKit.label(Conversation.expand(m.t), 20)], 2)
		var row := UiKit.hbox([v])
		if Content.npcs.has(from):
			row.add_child(UiKit.tex(PortraitPainter.texture(Content.npcs[from].look), 72))
			row.move_child(row.get_child(1), 0)
		add(UiKit.card(row))

func _contacts() -> void:
	set_title("Contactos")
	for id: String in Content.npcs:
		if not Sim.relations.met.has(id) and not Content.npcs[id].get("family", false): continue
		var s := NpcActor.slot(id, Sim.clock.hour(), Sim.clock.weekday())
		var where := "Ahora: %s, %s" % [s[4], Content.maps[s[1]].name] if s[1] else "Ahora no está disponible"
		add(CharacterPanel.npc_card(id))
		text(where, 17, UiKit.TEAL)

func _calendar() -> void:
	set_title("Calendario")
	text(Sim.clock.date_text() + " · día %d de tu historia" % Sim.clock.day, 23, UiKit.TEAL)
	for i in 8:
		var d: int = Sim.clock.day + i
		var l := PackedStringArray()
		if Sim.jobs.works_on(d): l.append("Turno: %s, %s" % [Sim.jobs.def().place, Sim.clock.time_text(Sim.jobs.def().start * 60)])
		if Sim.clock.weekday(d) == 4 and Sim.jobs.current: l.append("Pago de nómina")
		if Sim.clock.weekday(d) == 0 and i > 0:
			l.append("Vence vivienda: " + Sim.economy.fmt(Sim.housing.rent()))
			if Sim.economy.loan > 0: l.append("Cuota de préstamo: " + Sim.economy.fmt(mini(Sim.economy.loan, Sim.economy.loan_weekly)))
		if d == 15: l.append("Cumpleaños de Milagros")
		if Sim.clock.weekday(d) == 6: l.append("Día familiar y de parque")
		add(UiKit.card(UiKit.vbox([UiKit.label("Hoy" if i == 0 else Sim.clock.date_text(d), 20), UiKit.label("\n".join(l) if not l.is_empty() else "Sin compromisos", 18, UiKit.MUTED)], 0), UiKit.SAND, 10))

func _directory() -> void:
	set_title("Directorio")
	for s in ["barrio", "centro"]:
		add(UiKit.section(Content.maps[s].name))
		for b: Dictionary in Content.maps[s].buildings:
			var t: String = b.label
			if b.has("open"):
				var h: int = Sim.clock.hour()
				t += " · %s a %s · %s" % [Sim.clock.time_text(b.open[0] * 60), Sim.clock.time_text(b.open[1] * 60), "abierto" if h >= b.open[0] and h < b.open[1] else "cerrado"]
			text(t, 19)
