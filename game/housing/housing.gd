class_name HousingSystem
extends SimModule
## Vivienda actual, alquiler o compra, y muebles colocados en cada hogar.

var current := "familia"
var owned: Array = []
var furniture := {} ## vivienda -> [{id,x,y,flip}]
var rent_extra := 0

func fields() -> Array[String]:
	return ["current", "owned", "furniture", "rent_extra"]

func def(id := "") -> Dictionary:
	return Content.homes[id if id else current]

func setup() -> void:
	for h: String in Content.homes:
		if not furniture.has(h):
			furniture[h] = Content.homes[h].get("furniture", []).duplicate(true)
	refresh_bonus()

func placed(h := "") -> Array:
	return furniture.get(h if h else current, [])

func bonus(kind: String) -> float:
	var v := 0.0
	for f in placed():
		v += float(Content.items.get(f.id, {}).get("furn", {}).get(kind, 0.0))
	return v

func comfort() -> float:
	return minf(60.0, float(def().get("comfort", 0)) + bonus("comfort"))

func refresh_bonus() -> void:
	Sim.vitals.sleep_bonus = 1.0 + minf(0.5, bonus("sleep"))

func rent(id := "") -> int:
	var h := id if id else current
	if h in owned: return int(def(h).get("upkeep", 200))
	return int(def(h).get("rent", 0)) + (rent_extra if h == current else 0)

func move_to(id: String) -> String:
	if id == current: return "Ya vives aquí"
	var d := def(id)
	if not id in owned and int(d.get("deposit", 0)) > 0:
		if not Sim.economy.spend(int(d.deposit), "Depósito: " + d.name): return "Necesitas %s de depósito" % Sim.economy.fmt(int(d.deposit))
	current = id
	rent_extra = 0
	Sim.count("mudanzas")
	refresh_bonus()
	Bus.home_changed.emit()
	return ""

func buy(id: String) -> String:
	var d := def(id)
	if id in owned: return "Ya es tuya"
	if not d.has("price"): return "No está en venta"
	if not Sim.economy.spend(int(d.price), "Compra: " + d.name): return "Necesitas " + Sim.economy.fmt(int(d.price))
	owned.append(id)
	Sim.count("propiedades")
	return ""

func place(item: String, x: int, y: int) -> bool:
	if not Sim.inventory.remove(item): return false
	placed().append({"id": item, "x": x, "y": y})
	refresh_bonus()
	Sim.count("muebles")
	Bus.home_changed.emit()
	return true

func pick_up(index: int) -> bool:
	var f: Dictionary = placed()[index]
	if Sim.inventory.add(f.id) == 0: return false
	placed().remove_at(index)
	refresh_bonus()
	Bus.home_changed.emit()
	return true

func assets() -> int:
	var v := 0
	for h in owned: v += int(def(h).price * 0.9)
	return v

func on_day() -> void:
	if Sim.clock.weekday() == 0:
		var r := rent()
		if r > 0:
			Sim.economy.charge(r, "Aporte a la casa" if current == "familia" else ("Mantenimiento" if current in owned else "Alquiler semanal"))
		if Sim.economy.debt > 6000 and current != "familia" and not current in owned:
			current = "familia" # siempre existe un lugar al que volver
			Sim.relations.message("milagros", "Mi amor, supe lo de la renta. Tu cuarto sigue aquí. Vuelve y empezamos de nuevo.")
			refresh_bonus()
			Bus.home_changed.emit()
