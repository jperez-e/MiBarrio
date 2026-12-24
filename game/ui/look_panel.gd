class_name LookPanel
extends Modal

signal done
var parts: Array
var price := 0
var draft := {}

func _init(t: String, which: Array, cost: int) -> void:
	parts = which
	price = cost
	draft = Sim.vitals.look.duplicate(true)
	super(t, "ui_contactos", 960)

func fill() -> void:
	add(LookEditor.new(draft, parts))
	var b := UiKit.button("Listo" + (" (%s)" % Sim.economy.fmt(price) if price else ""), func() -> void:
		if price and not Sim.economy.spend(price, title): return
		Sim.vitals.look = draft
		if price:
			Sim.vitals.add_stat("bienestar", 6)
			Sim.advance(40, "rest")
		done.emit()
		close(), "primary")
	b.disabled = price > Sim.economy.cash
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(b)
