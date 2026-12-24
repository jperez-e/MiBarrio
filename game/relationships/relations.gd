class_name RelationSystem
extends SimModule
## Vínculos con cada personaje, mensajes del teléfono, pareja y citas pendientes.

var values := {}
var met := {}
var talked_today := {}
var gifted_today := {}
var log := {}
var messages: Array = []
var unread := 0
var partner := ""

func fields() -> Array[String]:
	return ["values", "met", "talked_today", "gifted_today", "log", "messages", "unread", "partner"]

func level(n: String) -> int:
	return int(values.get(n, Content.npcs.get(n, {}).get("start", 0)))

func tier(n: String) -> String:
	if n == partner: return "Pareja"
	var v := level(n)
	if Content.npcs[n].get("family", false): return "Familia muy unida" if v >= 75 else "Familia"
	if v < 0: return "Tensión"
	if v < 10: return "Conocido"
	if v < 30: return "Vecino de confianza"
	if v < 60: return "Amistad"
	return "Amistad fuerte"

func change(n: String, d: int, why := "") -> void:
	if d == 0:
		return
	if d > 0:
		d = ceili(d * (1.0 + Sim.vitals.get_stat("social") / 200.0))
	values[n] = clampi(level(n) + d, -30, 100)
	if why:
		note(n, why)
	if level(n) >= 60 and not Content.npcs.get(n, {}).get("family", false):
		Sim.count_unique("amistad60", n)
	Bus.relation_changed.emit(n, d)
	Sim.quests.refresh()

func note(n: String, text: String) -> void:
	var l: Array = log.get(n, [])
	l.push_front({"d": Sim.clock.day, "t": text})
	log[n] = l.slice(0, 6)

func meet(n: String) -> void:
	if not met.has(n):
		met[n] = Sim.clock.day
		note(n, "Se conocieron")
		Sim.count("vecinos")

func chat(n: String) -> void:
	meet(n)
	if not talked_today.has(n):
		talked_today[n] = true
		change(n, 2)
		Sim.vitals.add_stat("social", 0.5)
		Sim.vitals.add_stat("bienestar", 1)
		Sim.count("charlas")

func gift(n: String, item: String) -> String:
	if gifted_today.has(n):
		return "Ya le diste un detalle hoy."
	if not Sim.inventory.remove(item):
		return ""
	gifted_today[n] = true
	var npc: Dictionary = Content.npcs[n]
	Sim.count("regalos")
	if item in npc.get("likes", []):
		change(n, 9, "Le regalaste %s y le encantó" % Content.item_name(item))
		return npc.get("gift_love", "¡Diache, me encanta! ¿Cómo supiste?")
	if item in npc.get("dislikes", []):
		change(n, -2, "No le gustó %s" % Content.item_name(item))
		return npc.get("gift_bad", "Ah... gracias, supongo.")
	change(n, 4, "Le regalaste %s" % Content.item_name(item))
	return npc.get("gift_ok", "¡Gracias! No tenías que molestarte.")

func set_partner(n: String) -> void:
	if partner and n != partner:
		note(partner, "Terminaron la relación")
		values[partner] = maxi(0, level(partner) - 35)
	partner = n
	if n:
		note(n, "Empezaron una relación")
		Sim.count("pareja")

func message(from: String, text: String) -> void:
	messages.push_front({"d": Sim.clock.day, "m": int(Sim.clock.minute), "f": from, "t": text})
	if messages.size() > 40:
		messages.resize(40)
	unread += 1
	Bus.message_received.emit()

func on_day() -> void:
	talked_today.clear()
	gifted_today.clear()
	if partner and Sim.clock.day % 3 == 0:
		values[partner] = maxi(0, level(partner) - 1) # hay que dedicar tiempo a la pareja
