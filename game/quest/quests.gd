class_name QuestSystem
extends SimModule
## Misiones dirigidas por datos: se activan por condiciones y avanzan por contadores o banderas.

var active := {} ## id -> contadores base
var done := {}
var tracked := ""
var _busy := false
var news := {"done": [], "fresh": []} ## avisos pendientes de mostrar; no se guardan

func fields() -> Array[String]:
	return ["active", "done", "tracked"]

func is_active(id: String) -> bool: return active.has(id)
func is_done(id: String) -> bool: return done.has(id)

func start(id: String) -> void:
	if active.has(id) or done.has(id): return
	var base := {}
	var q: Dictionary = Content.quests[id]
	for g in q.goals:
		if g.has("counter") and g.get("fresh", false):
			base[g.counter] = Sim.counter(g.counter)
	active[id] = base
	if tracked == "" or (q.type == "principal" and Content.quests.get(tracked, {}).get("type") != "principal"):
		tracked = id
	if q.type != "secundaria": news.fresh.append(id)
	elif Sim.active: Bus.say("Nuevo encargo: %s. Míralo en Objetivos." % q.name, "quest")
	Bus.quests_changed.emit()

func progress(id: String, g: Dictionary) -> Array:
	var need := int(g.get("n", 1))
	var have := 0
	if g.has("counter"): have = Sim.counter(g.counter) - int(active.get(id, {}).get(g.counter, 0))
	elif g.has("flag"): have = 1 if Sim.has_flag(g.flag) else 0
	elif g.has("savings"):
		need = int(g.savings)
		have = Sim.economy.savings
	elif g.has("cond"): have = 1 if Rules.check(g.cond) else 0
	return [clampi(have, 0, need), need]

func refresh() -> void:
	if _busy or not Sim.active: return
	_busy = true
	var again := true
	while again:
		again = false
		for id: String in Content.quests:
			if not active.has(id) and not done.has(id) and Content.quests[id].has("when") and Rules.check(Content.quests[id].when):
				start(id)
		for id: String in active.keys():
			var ok := true
			for g in Content.quests[id].goals:
				var p := progress(id, g)
				if p[0] < p[1]: ok = false
			if ok:
				_complete(id)
				again = true
	_busy = false
	Bus.quests_changed.emit()

func _complete(id: String) -> void:
	active.erase(id)
	done[id] = Sim.clock.day
	news.done.append(id)
	news.fresh.erase(id)
	var q: Dictionary = Content.quests[id]
	Rules.apply(q.get("reward", {}), "Misión: " + q.name)
	Sim.counters["misiones"] = Sim.counter("misiones") + 1
	if tracked == id:
		tracked = ""
		for t in ["principal", "personal", "secundaria"]:
			for a: String in active:
				if tracked == "" and Content.quests[a].type == t: tracked = a
	Bus.quest_completed.emit(id)

func current_goal(id: String) -> Dictionary:
	for g in Content.quests[id].goals:
		var p := progress(id, g)
		if p[0] < p[1]: return g
	return {}
