class_name BusinessPanel
extends Modal
## Apertura y administración de negocios.

var focus := ""
var _msg := ""
var _hire := false
signal work(b: Dictionary)

func _init(local := "") -> void:
	focus = local
	super("Mis negocios", "ui_negocio", 1080)

func fill() -> void:
	if _msg: text(_msg, 21, UiKit.CORAL)
	var B: BusinessSystem = Sim.business
	for b: Dictionary in B.owned:
		if focus == "" or b.local == focus: _manage(b)
	var free: Array = ["casa", "local_1", "local_2"].filter(func(l: String) -> bool: return B.at(l).is_empty() and (focus == "" or focus == l))
	var names := {"casa": "Desde tu casa", "local_1": "Local en Los Framboyanes", "local_2": "Local de la Avenida (El Centro)"}
	for l: String in free:
		add(UiKit.section("Abrir negocio: " + names[l]))
		var any := false
		for t: String in Content.businesses:
			if t.begins_with("_"): continue
			var d: Dictionary = Content.businesses[t]
			if d.get("home", false) != (l == "casa"): continue
			if B.owned.any(func(x: Dictionary) -> bool: return x.type == t): continue
			any = true
			var r := B.can_open(t, l)
			var margin := int(d.unit_price - d.unit_cost)
			var v := UiKit.vbox([UiKit.label(d.name, 22), UiKit.label(d.text, 17, UiKit.MUTED),
				UiKit.label("Ganancia por venta %s · demanda base %d/día · gastos fijos %s/día" % [Sim.economy.fmt(margin), int(d.demand), Sim.economy.fmt(int(d.get("rent", 0) + d.get("fixed", 0)))], 17)], 2)
			if r: v.add_child(UiKit.label(r, 17, UiKit.BAD))
			var o := UiKit.small(UiKit.button("Abrir\n" + Sim.economy.fmt(int(d.capital)), func() -> void:
				var res := B.open(t, l)
				_msg = res if res else "¡%s abre sus puertas! Las ventas se cierran cada día a las 8 p. m." % d.name
				refresh(), "primary"), 150)
			o.disabled = r != ""
			add(UiKit.card(UiKit.hbox([v, o]), UiKit.SAND, 12))
		if not any: text("No quedan opciones para este espacio.", 18, UiKit.MUTED)

func _stat(n: String, v: float) -> Control:
	var l := UiKit.label(n, 18, UiKit.INK, false)
	l.custom_minimum_size.x = 120
	return UiKit.wide(UiKit.hbox([l, UiKit.bar(v, 100, UiKit.stat_color("", v))], 8))

func _manage(b: Dictionary) -> void:
	var B: BusinessSystem = Sim.business
	var E: EconomySystem = Sim.economy
	var d := B.def(b)
	var v := UiKit.vbox([], 10)
	v.add_child(UiKit.label("%s  ·  abierto desde el día %d" % [b.name, b.since], 25, UiKit.TEAL))
	var g := UiKit.grid(2, 14)
	g.add_child(_stat("Reputación", b.rep))
	g.add_child(_stat("Satisfacción", b.sat))
	g.add_child(_stat("Inventario", 100.0 * b.stock / B.max_stock(b)))
	g.add_child(_stat("Atención", B.capacity(b) * 100.0))
	v.add_child(g)
	if not b.last.is_empty():
		v.add_child(UiKit.label("Último cierre: %d ventas · ingresos %s · mercancía y gastos %s · ganancia %s%s" % [b.last.sold, E.fmt(int(b.last.income)), E.fmt(int(b.last.cost + b.last.get("goods", 0))), E.fmt(int(b.last.net)), "  ·  %d clientes sin atender" % b.last.lost if b.last.lost > 1 else ""], 18))
		var hist := HistoryBars.new()
		hist.data = b.hist
		v.add_child(hist)
	v.add_child(UiKit.label("Mercancía: %d de %d · calidad %s" % [b.stock, B.max_stock(b), "alta" if b.quality > 1.15 else ("normal" if b.quality > 0.98 else "económica")], 19))
	var r1 := UiKit.hbox([], 8)
	var q := mini(10 if B.max_stock(b) <= 30 else 30, B.max_stock(b) - int(b.stock))
	for prem: bool in [false, true]:
		var cost := int(q * d.unit_cost * (1.35 if prem else 1.0))
		var x := UiKit.small(UiKit.button("+%d %s (%s)" % [q, "premium" if prem else "económico", E.fmt(cost)], func() -> void: _do(B.restock(b, q, prem)), "good" if prem else ""))
		x.disabled = q <= 0 or E.cash < cost
		x.size_flags_horizontal = SIZE_EXPAND_FILL
		r1.add_child(x)
	v.add_child(r1)
	var r2 := UiKit.hbox([UiKit.label("Precios", 19)], 8)
	for p: Array in [[0.85, "Bajos"], [1.0, "Normales"], [1.2, "Altos"]]:
		r2.add_child(UiKit.small(UiKit.button(p[1], func() -> void:
			b.price = p[0]
			refresh(), "gold" if absf(b.price - p[0]) < 0.01 else "ghost"), 130))
	v.add_child(r2)
	var atender := UiKit.small(UiKit.button("Atender personalmente (3 h)", func() -> void:
		work.emit(b)
		close(), "primary"))
	atender.disabled = int(b.worked) == Sim.clock.day or Sim.clock.hour() >= 18 or Sim.clock.hour() < 7 or Sim.vitals.get_stat("energia") < 15
	v.add_child(atender)
	v.add_child(UiKit.label("Personal (%s/día por persona, máximo %d)" % [E.fmt(B.wage(b)), int(d.get("max_staff", 2))], 19))
	var r3 := UiKit.hbox([], 8)
	for s: String in b.staff: r3.add_child(UiKit.small(UiKit.button(s + "  ✕", func() -> void:
		B.fire(b, s)
		refresh(), "ghost")))
	if b.staff.size() < int(d.get("max_staff", 2)):
		var used: Array = []
		for o: Dictionary in B.owned: used.append_array(o.staff)
		for c: String in Content.businesses["_candidates"].filter(func(c: String) -> bool: return not c in used).slice(0, 3):
			r3.add_child(UiKit.small(UiKit.button("Contratar a " + c, func() -> void: _do(B.hire(b, c)))))
	v.add_child(r3)
	v.add_child(UiKit.label("Mejoras", 19))
	var g2 := UiKit.grid(3, 8)
	for u: String in Content.businesses["_upgrades"]:
		var ud: Dictionary = Content.businesses["_upgrades"][u]
		var has: bool = u in b.upgrades
		var x := UiKit.small(UiKit.button("%s\n%s" % [ud.name, "✔ Instalada" if has else ud.text + " · " + E.fmt(B.upgrade_cost(b, u))], func() -> void: _do(B.buy_upgrade(b, u))))
		x.add_theme_font_size_override("font_size", 16)
		x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		x.custom_minimum_size = Vector2(200, 82)
		x.size_flags_horizontal = SIZE_EXPAND_FILL
		x.disabled = has or E.cash < B.upgrade_cost(b, u)
		g2.add_child(x)
	v.add_child(g2)
	var r4 := UiKit.hbox([], 8)
	if not b.owned_local:
		var x := UiKit.small(UiKit.button("Comprar el local (%s)" % E.fmt(B.local_price(b)), func() -> void: _do(B.buy_local(b)), "gold"))
		x.disabled = E.cash < B.local_price(b)
		r4.add_child(x)
	r4.add_child(UiKit.small(UiKit.button("Traspasar (%s)" % E.fmt(B.sale_value(b)), func() -> void:
		var m: int = B.close_business(b)
		_msg = "Traspasaste el negocio por " + E.fmt(m)
		refresh(), "ghost")))
	v.add_child(r4)
	add(UiKit.card(v))

func _do(r: String) -> void:
	_msg = r if r else "Hecho."
	refresh()

class HistoryBars extends Control:
	var data: Array = []
	func _init() -> void:
		custom_minimum_size = Vector2(0, 86)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var m := 1.0
		for r: Dictionary in data: m = maxf(m, absf(r.net))
		var w := size.x / 14.0
		draw_line(Vector2(0, 50), Vector2(size.x, 50), Color(0, 0, 0, 0.25), 2)
		for i in data.size():
			var r: Dictionary = data[data.size() - 1 - i]
			var hh: float = r.net / m * 42.0
			draw_rect(Rect2(i * w + 6, 50 - maxf(hh, 0), w - 12, maxf(2, absf(hh))) if hh >= 0 else Rect2(i * w + 6, 50, w - 12, minf(34, -hh)), UiKit.GOOD if hh >= 0 else UiKit.BAD)
