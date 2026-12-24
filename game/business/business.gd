class_name BusinessSystem
extends SimModule
## Negocios propios: capital, inventario, precios, personal, mejoras, reputación y cierre diario a las 8 p. m.

var owned: Array = []
var boost_days := 0

func fields() -> Array[String]:
	return ["owned", "boost_days"]

func def(b: Dictionary) -> Dictionary:
	return Content.businesses[b.type]

func can_open(type: String, local: String) -> String:
	var d: Dictionary = Content.businesses[type]
	if d.get("home", false) != (local == "casa"):
		return "Este negocio necesita otro tipo de espacio"
	for b in owned:
		if b.local == local: return "Ese espacio ya está ocupado por " + b.name
		if b.type == type: return "Ya tienes un negocio de este tipo"
	for s in d.get("req", {}):
		if Sim.vitals.skill(s) < d.req[s]:
			return "Necesitas %s %d (tienes %d)" % [Sim.vitals.skill_label(s), d.req[s], int(Sim.vitals.skill(s))]
	if not Sim.economy.can_pay(int(d.capital)):
		return "Necesitas %s de capital" % Sim.economy.fmt(int(d.capital))
	return ""

func open(type: String, local: String, title := "") -> String:
	var r := can_open(type, local)
	if r: return r
	var d: Dictionary = Content.businesses[type]
	Sim.economy.spend(int(d.capital), "Capital: " + d.name)
	owned.append({"type": type, "local": local, "name": title if title else d.name, "stock": int(d.start_stock), "quality": 1.0,
		"price": 1.0, "rep": 25.0, "sat": 60.0, "staff": [], "upgrades": [], "open": true, "worked": -1, "work_bonus": 0.0,
		"owned_local": local == "casa", "last": {}, "hist": [], "since": Sim.clock.day})
	Sim.vitals.add_stat("reputacion", 3)
	Sim.count("negocios")
	Bus.business_changed.emit()
	return ""

func at(local: String) -> Dictionary:
	for b in owned:
		if b.local == local: return b
	return {}

func max_stock(b: Dictionary) -> int:
	return int(def(b).max_stock) + (30 if "almacen" in b.upgrades else 0)

func restock(b: Dictionary, units: int, premium: bool) -> String:
	units = mini(units, max_stock(b) - int(b.stock))
	if units <= 0: return "El almacén está lleno"
	var cost := int(units * def(b).unit_cost * (1.35 if premium else 1.0))
	if not Sim.economy.spend(cost, "Suplidor: " + b.name): return "Necesitas " + Sim.economy.fmt(cost)
	var q := 1.3 if premium else 0.95
	b.quality = (b.quality * b.stock + q * units) / maxf(1, b.stock + units)
	b.stock += units
	Sim.count("reabastecer")
	Bus.business_changed.emit()
	return ""

func wage(b: Dictionary) -> int:
	return int(def(b).get("wage", 450))

func hire(b: Dictionary, person: String) -> String:
	if b.staff.size() >= int(def(b).get("max_staff", 2)): return "No necesitas más personal"
	b.staff.append(person)
	Sim.count("contrataciones")
	Bus.business_changed.emit()
	return ""

func fire(b: Dictionary, person: String) -> void:
	b.staff.erase(person)
	Bus.business_changed.emit()

func buy_upgrade(b: Dictionary, id: String) -> String:
	var u: Dictionary = Content.businesses["_upgrades"][id]
	if id in b.upgrades: return "Ya la tienes"
	var cost := upgrade_cost(b, id)
	if not Sim.economy.spend(cost, "Mejora: " + u.name): return "Necesitas " + Sim.economy.fmt(cost)
	b.upgrades.append(id)
	Sim.count("mejoras_negocio")
	Bus.business_changed.emit()
	return ""

func upgrade_cost(b: Dictionary, id: String) -> int:
	return int(Content.businesses["_upgrades"][id].factor * def(b).capital)

func local_price(b: Dictionary) -> int:
	return int(def(b).get("rent", 0)) * 26

func buy_local(b: Dictionary) -> String:
	if b.owned_local: return "El local ya es tuyo"
	if not Sim.economy.spend(local_price(b), "Compra del local"): return "Necesitas " + Sim.economy.fmt(local_price(b))
	b.owned_local = true
	Sim.count("locales")
	return ""

## Atender personalmente: el minijuego define cuánto mejora el día.
func work(b: Dictionary, score: float) -> void:
	b.worked = Sim.clock.day
	b.work_bonus = 0.25 + score * 0.75
	b.sat = clampf(b.sat + (score - 0.4) * 10.0, 0, 100)
	Sim.advance(180, "work")
	for s in def(b).get("trains", {}):
		Sim.vitals.add_skill(s, def(b).trains[s] * (0.5 + score))
	Sim.vitals.add_stat("experiencia", 2)
	Sim.count("atender_negocio")

func capacity(b: Dictionary) -> float:
	var c: float = 0.25 + b.staff.size() * 0.55 # la familia echa una mano aunque no estés
	if int(b.worked) == Sim.clock.day: c += float(b.work_bonus)
	return minf(1.0 + 0.25 * int("equipo" in b.upgrades), c * (1.25 if "equipo" in b.upgrades else 1.0))

func demand(b: Dictionary) -> float:
	var d := def(b)
	var v: float = d.demand * (0.5 + b.rep / 70.0) * clampf(2.1 - 1.1 * b.price, 0.3, 1.5)
	if "letrero" in b.upgrades: v *= 1.2
	if "delivery" in b.upgrades: v *= 1.2
	if Sim.clock.weekday() in d.get("busy", []).map(func(x: Variant) -> int: return int(x)): v *= 1.3
	if Sim.clock.weather == "lluvia": v *= 1.1 if "delivery" in b.upgrades else 0.8
	if not Sim.clock.power_on() and not "inversor" in b.upgrades: v *= 0.6
	if boost_days > 0: v *= 1.3
	return v

func close_day(b: Dictionary) -> Dictionary:
	var d := def(b)
	var r := {"d": Sim.clock.day, "sold": 0, "income": 0, "cost": 0, "net": 0, "lost": 0}
	if not b.open:
		b.last = r
		return r
	var want := demand(b) * randf_range(0.85, 1.15)
	var can := want * minf(1.0, capacity(b))
	var sold := mini(int(round(can)), int(b.stock))
	r.sold = sold
	r.lost = maxi(0, int(round(want)) - sold)
	r.income = int(sold * d.unit_price * b.price)
	b.stock -= sold
	r.cost = b.staff.size() * wage(b) + int(d.get("fixed", 0)) + (0 if b.owned_local else int(d.get("rent", 0)))
	r.goods = int(sold * d.unit_cost * clampf(b.quality, 1.0, 1.35)) # ya se pagó al reponer; aquí solo se descuenta del resultado
	r.net = r.income - r.cost - r.goods
	var target: float = 45.0 + (b.quality - 1.0) * 60.0 - (b.price - 1.0) * 60.0 + 15.0 * minf(1.0, capacity(b))
	if int(b.stock) == 0: target -= 25.0
	if "ambiente" in b.upgrades: target += 12.0
	b.sat = lerpf(b.sat, clampf(target, 0, 100), 0.2)
	b.rep = clampf(b.rep + (b.sat - 50.0) * 0.05, 0, 100)
	b.last = r
	b.hist.push_front(r)
	if b.hist.size() > 14: b.hist.resize(14)
	if r.income > 0: Sim.economy.earn(r.income, "Ventas: " + b.name)
	if r.cost > 0: Sim.economy.charge(r.cost, "Gastos: " + b.name)
	Sim.count("ventas_negocio", sold)
	if int(b.stock) == 0: Bus.say("%s se quedó sin mercancía" % b.name, "bad")
	return r

func on_hour(h: int) -> void:
	if h != 20 or owned.is_empty(): return
	var net := 0
	for b in owned:
		net += close_day(b).net
	boost_days = maxi(0, boost_days - 1)
	Bus.say("Cierre de tus negocios: %s%s" % ["+" if net >= 0 else "", Sim.economy.fmt(net)], "good" if net >= 0 else "bad")
	Bus.business_changed.emit()

func close_business(b: Dictionary) -> int:
	var back := sale_value(b)
	owned.erase(b)
	Sim.economy.earn(back, "Traspaso: " + b.name)
	Bus.business_changed.emit()
	return back

func sale_value(b: Dictionary) -> int:
	var v := int(def(b).capital * (0.35 + b.rep / 200.0) + b.stock * def(b).unit_cost * 0.6)
	if b.owned_local and b.local != "casa": v += int(local_price(b) * 0.85)
	return v

func assets() -> int:
	var v := 0
	for b in owned: v += sale_value(b)
	return v

func shift_reputation(v: float) -> void:
	for b in owned: b.rep = clampf(b.rep + v, 0, 100)
