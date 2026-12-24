class_name HousingPanel
extends Modal

var _msg := ""

func _init() -> void:
	super("Vivienda", "ui_casa")

func fill() -> void:
	var H: HousingSystem = Sim.housing
	if _msg: text(_msg, 21, UiKit.CORAL)
	for id: String in Content.homes:
		var d: Dictionary = Content.homes[id]
		var l := "%s\nConfort base: %d" % [d.text, int(d.comfort)]
		if d.get("rent", 0) > 0 and not id in H.owned: l += "  ·  %s por semana" % Sim.economy.fmt(H.rent(id))
		if d.get("deposit", 0) > 0 and not id in H.owned: l += "  ·  depósito " + Sim.economy.fmt(int(d.deposit))
		if id in H.owned: l += "  ·  Propiedad tuya, mantenimiento " + Sim.economy.fmt(H.rent(id))
		var btns := UiKit.vbox([], 6)
		btns.size_flags_horizontal = SIZE_SHRINK_END
		var here := H.current == id
		var m := UiKit.small(UiKit.button("Tu hogar" if here else "Mudarme", func() -> void:
			var r := H.move_to(id)
			_msg = r if r else "¡Nueva vida en %s!" % d.name
			refresh(), "primary"), 170)
		m.disabled = here or (d.get("rent", 0) == 0 and not id in H.owned) or (not id in H.owned and Sim.economy.cash < int(d.get("deposit", 0)))
		btns.add_child(m)
		if d.has("price") and not id in H.owned:
			var b := UiKit.small(UiKit.button("Comprar\n" + Sim.economy.fmt(int(d.price)), func() -> void:
				var r := H.buy(id)
				_msg = r if r else "¡Es tuya! Ya puedes mudarte."
				refresh(), "gold"), 170)
			b.disabled = Sim.economy.cash < int(d.price)
			btns.add_child(b)
		add(UiKit.card(UiKit.hbox([UiKit.vbox([UiKit.label(d.name, 23), UiKit.label(l, 18, UiKit.MUTED)], 2), btns])))
	text("El alquiler o aporte se cobra cada lunes. Si no puedes pagarlo, pasa a deuda; siempre podrás volver a casa de mami.", 17, UiKit.MUTED)
