class_name SavesPanel
extends Modal

signal picked(slot: int)
var mode := "load" ## load, new, save

func _init(m: String) -> void:
	mode = m
	super({"load": "Cargar partida", "new": "Elige un espacio", "save": "Guardar partida"}[m], "ui_guardar", 900)

func fill() -> void:
	for s in range(1, Save.SLOTS + 1):
		var i: Dictionary = Save.info(s)
		var broken: bool = i.is_empty() and Save.exists(s)
		var v := UiKit.vbox([], 2)
		var row := UiKit.hbox([v], 14)
		if i.is_empty(): v.add_child(UiKit.label("Espacio %d — %s" % [s, "datos dañados" if broken else "vacío"], 23, UiKit.BAD if broken else UiKit.INK))
		else:
			v.add_child(UiKit.label("%s · día %d" % [i.name, int(i.day)], 25))
			v.add_child(UiKit.label("%s · %s%s" % [i.date, Sim.economy.fmt(int(i.cash)), " · se usará el respaldo" if i.get("recovered") else ""], 18, UiKit.MUTED))
			v.add_child(UiKit.label("Guardada: " + i.saved_at, 16, UiKit.MUTED))
			row.add_child(UiKit.tex(PortraitPainter.texture(i.look), 96))
			row.move_child(row.get_child(1), 0)
		var use := UiKit.small(UiKit.button({"load": "Cargar", "new": "Usar", "save": "Guardar"}[mode], func() -> void: _pick(s, not i.is_empty() or broken), "primary"), 120)
		use.disabled = mode == "load" and i.is_empty()
		row.add_child(use)
		if Save.exists(s) and mode != "save": row.add_child(UiKit.small(UiKit.button("Borrar", func() -> void:
			_confirm("¿Borrar la partida del espacio %d? No se puede deshacer." % s, "Borrar para siempre", func() -> void:
				Save.erase(s)
				refresh()), "ghost"), 110))
		add(UiKit.card(row))

func _pick(s: int, used: bool) -> void:
	if used and mode != "load" and not (mode == "save" and s == Save.slot):
		_confirm("El espacio %d ya tiene una partida. ¿Reemplazarla?" % s, "Reemplazar", func() -> void: _emit(s))
	else: _emit(s)

func _emit(s: int) -> void:
	picked.emit(s)
	close()

func _confirm(msg: String, ok: String, cb: Callable) -> void:
	get_parent().add_child(InfoPanel.new("Confirmar", msg, [{"t": ok, "cb": cb, "kind": "bad"}, {"t": "Cancelar", "kind": "ghost"}]))
