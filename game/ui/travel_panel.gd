class_name TravelPanel
extends Modal

signal go(option: Dictionary)

func _init(dest: String) -> void:
	super("Viajar a " + dest, "ui_transporte", 860)

func fill() -> void:
	text("Tienes %s. ¿Cómo quieres ir?" % Sim.economy.fmt(Sim.economy.cash), 22)
	for o: Dictionary in Sim.transport.options():
		var b := UiKit.small(UiKit.button("Gratis" if o.price == 0 else Sim.economy.fmt(int(o.price)), func() -> void:
			go.emit(o)
			close(), "primary"), 130)
		b.disabled = not Sim.economy.can_pay(int(o.price)) or (o.id == "pie" and Sim.vitals.get_stat("energia") < 20)
		add(UiKit.card(UiKit.hbox([UiKit.vbox([UiKit.label(o.name, 24), UiKit.label("%d minutos · %s" % [o.minutes, o.text], 18, UiKit.MUTED)], 0), b])))
