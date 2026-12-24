class_name EventSystem
extends SimModule
## Acontecimientos diarios con condiciones, enfriamiento, decisiones y secuelas programadas.

var last := {} ## id -> día
var planned: Array = []
var queue: Array = []

func fields() -> Array[String]:
	return ["last", "planned", "queue"]

func schedule(id: String, days: int) -> void:
	planned.append({"id": id, "day": Sim.clock.day + days})

func eligible(id: String) -> bool:
	var e: Dictionary = Content.events[id]
	if e.get("follow", false) or e.get("work", false): return false
	if last.has(id) and (e.get("once", false) or Sim.clock.day - int(last[id]) < int(e.get("cooldown", 14))): return false
	return Rules.check(e.get("when", {}))

func morning() -> void:
	for p in planned.duplicate():
		if int(p.day) <= Sim.clock.day:
			planned.erase(p)
			push(p.id)
	if not queue.is_empty(): return
	var fixed: Array = []
	var pool: Array = []
	var total := 0.0
	for id: String in Content.events:
		if eligible(id):
			var e: Dictionary = Content.events[id]
			if e.get("always", false): fixed.append(id)
			else:
				pool.append(id)
				total += float(e.get("weight", 1.0))
	if not fixed.is_empty():
		push(fixed[0])
		return
	if Sim.clock.day < 3 or randf() > 0.55 or pool.is_empty(): return
	var r := randf() * total
	for id: String in pool:
		r -= float(Content.events[id].get("weight", 1.0))
		if r <= 0:
			push(id)
			return

func push(id: String) -> void:
	last[id] = Sim.clock.day
	queue.append(id)
	Bus.event_queued.emit()

func pop() -> String:
	return queue.pop_front() if not queue.is_empty() else ""

func work_event(job: String) -> String:
	var pool: Array = []
	for id: String in Content.events:
		var e: Dictionary = Content.events[id]
		if e.get("work", false) and (not e.has("jobs") or job in e.jobs) and Sim.clock.day - int(last.get(id, -99)) > 6 and Rules.check(e.get("when", {})):
			pool.append(id)
	if pool.is_empty() or randf() > 0.4: return ""
	var pick: String = pool.pick_random()
	last[pick] = Sim.clock.day
	return pick

func choices(id: String) -> Array:
	return Content.events[id].choices.filter(func(c: Dictionary) -> bool: return Rules.check(c.get("if", {})))

## Aplica la opción y devuelve el texto de desenlace.
func choose(id: String, c: Dictionary) -> String:
	var branch := c
	if c.has("chance"):
		var p: float = c.chance
		for s in c.get("chance_skill", {}): p += Sim.vitals.skill(s) * float(c.chance_skill[s])
		branch = c.win if randf() < p else c.lose
	Rules.apply(branch.get("do", {}), Content.events[id].title)
	Sim.count("decisiones")
	return branch.get("result", "")
