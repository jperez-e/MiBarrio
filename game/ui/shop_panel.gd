class_name ShopPanel
extends Modal

var shop := ""
var _msg := ""

func _init(id: String) -> void:
	shop = id
	super(Content.shops[id].name, "ui_negocio")

func price(id: String) -> int:
	return maxi(1, int(Content.items[id].price * float(Content.shops[shop].factor)))

func fill() -> void:
	var d: Dictionary = Content.shops[shop]
	var top := "Tienes %s" % Sim.economy.fmt(Sim.economy.cash)
	if d.get("fiado", false) and Sim.economy.debt > 0: top += "  ·  Debes %s" % Sim.economy.fmt(Sim.economy.debt)
	text(top, 24, UiKit.TEAL)
	if _msg: text(_msg, 21, UiKit.CORAL)
	for id: String in d.get("buys", []):
		var n: int = Sim.inventory.count(id)
		if n > 0:
			var total := int(Content.items[id].price) * n
			add(UiKit.button("Entregar %d %s por %s" % [n, Content.item_name(id).to_lower(), Sim.economy.fmt(total)], func() -> void:
				Sim.inventory.remove(id, n)
				Sim.economy.earn(total, "Reciclaje")
				Sim.count("reciclaje", n)
				_msg = "«Eso ayuda a todo el mundo»."
				refresh(), "good", id))
	if d.has("vehicles"):
		add(UiKit.section("Vehículos"))
		for v: String in d.vehicles:
			var q: Dictionary = Content.vehicles[v]
			_row(ArtDB.icon("v_%s_a" % v), q.name, q.text, Sim.economy.fmt(int(q.price)), Sim.transport.owned.has(v), func() -> void:
				var r: String = Sim.transport.buy(v)
				_msg = r if r else "¡Es tuyo! Úsalo con el botón de vehículo en la calle."
				refresh())
		add(UiKit.section("Hogar y tecnología"))
	var g := UiKit.grid(2)
	add(g)
	for id: String in d["items"]:
		var it: Dictionary = Content.items[id]
		var have: int = Sim.inventory.count(id)
		var info := UiKit.vbox([UiKit.label(it.name + ("  ×%d" % have if have else ""), 21), UiKit.label(effect_text(it) if effect_text(it) else it.desc, 16, UiKit.MUTED)], 0)
		var buy := UiKit.small(UiKit.button(Sim.economy.fmt(price(id)), _buy.bind(id, false), "primary"), 108)
		buy.disabled = not Sim.economy.can_pay(price(id))
		var btns := UiKit.vbox([buy], 4)
		btns.size_flags_horizontal = SIZE_SHRINK_END
		if d.get("fiado", false) and buy.disabled and it.cat == "comida":
			btns.add_child(UiKit.small(UiKit.button("Fiao", _buy.bind(id, true), "gold"), 108))
		g.add_child(UiKit.card(UiKit.hbox([UiKit.tex(ArtDB.item_icon(id), 52), info, btns], 10), UiKit.SAND, 10))

func _row(ic: Texture2D, n: String, sub: String, pr: String, owned: bool, cb: Callable) -> void:
	var b := UiKit.small(UiKit.button("Tuyo" if owned else pr, cb, "primary"), 140)
	b.disabled = owned
	add(UiKit.card(UiKit.hbox([UiKit.tex(ic, 80), UiKit.vbox([UiKit.label(n, 22), UiKit.label(sub, 17, UiKit.MUTED)], 0), b]), UiKit.SAND, 10))

static func effect_text(it: Dictionary) -> String:
	if it.has("use"): return Rules.describe(it.use)
	if it.has("furn"):
		var p := PackedStringArray()
		if it.furn.get("comfort", 0) > 0: p.append("Confort +%d" % int(it.furn.comfort))
		if it.furn.get("sleep", 0) > 0: p.append("Descanso +%d%%" % int(it.furn.sleep * 100))
		return "  ·  ".join(p)
	return ""

func _buy(id: String, credit: bool) -> void:
	var r: String = Sim.inventory.buy(id, price(id), credit)
	_msg = r if r else ("Anotado en la libreta: %s" if credit else "Compraste %s") % Content.item_name(id)
	if r == "" and Content.shops[shop].has("keeper"): Sim.relations.meet(Content.shops[shop].keeper)
	refresh()
