class_name TransportSystem
extends SimModule
## Vehículos propios, desgaste y transporte público.

const PUBLIC := {
	"guagua": {"name": "Guagua", "price": 35, "minutes": 35, "text": "Barata y conversadora"},
	"motoconcho": {"name": "Motoconcho", "price": 100, "minutes": 14, "text": "Rápido, con casco"},
	"metro": {"name": "Metro", "price": 60, "minutes": 18, "text": "Puntual y con aire"},
	"pie": {"name": "A pie", "price": 0, "minutes": 75, "text": "Gratis, pero cansa"}}
var owned := {} ## id -> condición 0..100
var riding := ""

func fields() -> Array[String]:
	return ["owned", "riding"]

func speed() -> float:
	return float(Content.vehicles[riding].speed) if riding else 1.0

func buy(id: String) -> String:
	if owned.has(id): return "Ya tienes uno"
	var v: Dictionary = Content.vehicles[id]
	if not Sim.economy.spend(int(v.price), "Compra: " + v.name): return "Necesitas " + Sim.economy.fmt(int(v.price))
	owned[id] = 100.0
	Sim.count("vehiculos")
	Bus.vehicle_changed.emit()
	return ""

func toggle(id: String) -> String:
	if riding == id:
		riding = ""
	elif float(owned.get(id, 0)) <= 5.0:
		return "Está averiado: llévalo al taller de Nolasco"
	else:
		riding = id
	Bus.vehicle_changed.emit()
	return ""

func repair_cost(id: String) -> int:
	return int((100.0 - owned[id]) * float(Content.vehicles[id].repair))

func repair(id: String) -> String:
	if not Sim.economy.spend(repair_cost(id), "Reparación: " + Content.vehicles[id].name): return "Necesitas " + Sim.economy.fmt(repair_cost(id))
	owned[id] = 100.0
	return ""

func wear(v: float) -> void:
	for id in owned: owned[id] = maxf(0.0, owned[id] - v)
	if riding and owned[riding] <= 5.0:
		riding = ""
		Bus.say("Tu vehículo se averió. Toca visitar el taller.", "bad")
		Bus.vehicle_changed.emit()

func options() -> Array:
	var out: Array = []
	for id: String in owned:
		var v: Dictionary = Content.vehicles[id]
		if owned[id] > 5.0 and v.get("travel", 0) > 0:
			out.append({"id": id, "own": true, "name": v.name, "price": int(v.get("fuel", 0)), "minutes": int(v.travel), "text": "Tuyo, condición %d%%" % int(owned[id])})
	for id: String in PUBLIC:
		out.append(PUBLIC[id].merged({"id": id, "own": false}))
	return out

func travel(o: Dictionary) -> bool:
	if not Sim.economy.spend(int(o.price), "Transporte: " + o.name): return false
	if o.own:
		wear(2.0)
	else:
		riding = ""
	Sim.advance(int(o.minutes), "idle")
	if o.id == "pie": Sim.vitals.add_stat("energia", -8)
	Sim.count("viajes")
	return true

func assets() -> int:
	var v := 0
	for id in owned: v += int(Content.vehicles[id].price * 0.5 * owned[id] / 100.0)
	return v

func on_day() -> void:
	if riding: wear(1.5)
	if Sim.clock.weekday() == 0:
		for id: String in owned:
			var c := int(Content.vehicles[id].get("weekly", 0))
			if c > 0: Sim.economy.charge(c, "Seguro y mantenimiento: " + Content.vehicles[id].name)
