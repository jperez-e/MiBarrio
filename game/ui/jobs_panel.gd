class_name JobsPanel
extends Modal

var only: Array = []
var _msg := ""

func _init(filter: Array = []) -> void:
	only = filter
	super("Ofertas de empleo", "ui_empleo")

static func days_text(d: Dictionary) -> String:
	var p := PackedStringArray()
	for x: float in d.days: p.append(ClockSystem.WEEKDAYS[int(x)].left(3))
	return ", ".join(p)

func fill() -> void:
	if _msg: text(_msg, 22, UiKit.CORAL)
	for id: String in (only if not only.is_empty() else Content.jobs.keys()):
		var d: Dictionary = Content.jobs[id]
		var m: PackedStringArray = Sim.jobs.missing(id)
		var v := UiKit.vbox([UiKit.label("%s — %s" % [d.name, d.place], 23), UiKit.label(d.duties, 18, UiKit.MUTED),
			UiKit.label("%s por turno · %s · desde las %s (%d h)" % [Sim.economy.fmt(int(d.levels[0].pay)), days_text(d), Sim.clock.time_text(d.start * 60), int(d.hours)], 18)], 2)
		if not m.is_empty(): v.add_child(UiKit.label("Te falta: " + ", ".join(m), 17, UiKit.BAD))
		var b := UiKit.small(UiKit.button("Actual" if Sim.jobs.current == id else "Solicitar", func() -> void:
			var r: String = Sim.jobs.apply_for(id)
			_msg = r if r else "¡Contratado! Preséntate en %s el próximo turno." % d.place
			refresh(), "primary"), 130)
		b.disabled = not m.is_empty() or Sim.jobs.current == id
		add(UiKit.card(UiKit.hbox([v, b])))
	text("Aceptar un empleo nuevo reemplaza al actual. La nómina se paga los viernes a las 6 p. m.", 17, UiKit.MUTED)
