extends Node
## Mini lenguaje declarativo de condiciones y efectos usado por diálogos, eventos, misiones y trasfondos.

func check(c: Dictionary) -> bool:
	for k: String in c:
		if not _one(k, c[k]):
			return false
	return true

func _one(k: String, v: Variant) -> bool:
	match k:
		"day_min": return Sim.clock.day >= int(v)
		"weekday": return float(Sim.clock.weekday()) in (v as Array).map(func(x: Variant) -> float: return float(x))
		"hour":
			var h: float = Sim.clock.minute / 60.0
			return h >= v[0] and h < v[1]
		"weather": return Sim.clock.weather == v
		"power": return Sim.clock.power_on() == v
		"money_min": return Sim.economy.cash >= int(v)
		"funds_min": return Sim.economy.cash + Sim.economy.savings >= int(v)
		"money_max": return Sim.economy.cash <= int(v)
		"debt_min": return Sim.economy.debt >= int(v)
		"debt_zero": return (Sim.economy.debt + Sim.economy.loan == 0) == v
		"stat_min":
			for s in v:
				if Sim.vitals.get_stat(s) < float(v[s]): return false
			return true
		"stat_max":
			for s in v:
				if Sim.vitals.get_stat(s) > float(v[s]): return false
			return true
		"skill_min":
			for s in v:
				if Sim.vitals.skill(s) < float(v[s]): return false
			return true
		"rel_min":
			for n in v:
				if Sim.relations.level(n) < int(v[n]): return false
			return true
		"rel_max":
			for n in v:
				if Sim.relations.level(n) > int(v[n]): return false
			return true
		"flag": return Sim.has_flag(v)
		"flags": return (v as Array).all(func(f: Variant) -> bool: return Sim.has_flag(f))
		"not_flag": return not Sim.has_flag(v)
		"not_flags": return not (v as Array).any(func(f: Variant) -> bool: return Sim.has_flag(f))
		"item":
			for i in v:
				if Sim.inventory.count(i) < int(v[i]): return false
			return true
		"job":
			if v == "any": return Sim.jobs.current != ""
			if v == "none": return Sim.jobs.current == ""
			return Sim.jobs.current == v
		"job_in": return Sim.jobs.current in v
		"title": return v in Sim.education.titles
		"title_any": return (v as Array).any(func(t: Variant) -> bool: return t in Sim.education.titles)
		"passed": return v in Sim.education.passed
		"studying": return (not Sim.education.enrolled.is_empty()) == v
		"business": return (not Sim.business.owned.is_empty()) == v
		"home": return Sim.housing.current == v
		"not_home": return Sim.housing.current != v
		"vehicle": return v in Sim.transport.owned
		"any_vehicle": return (not Sim.transport.owned.is_empty()) == v
		"partner": return (Sim.relations.partner != "") == v
		"partner_is": return Sim.relations.partner == v
		"quest_done": return Sim.quests.is_done(v)
		"quest_active": return Sim.quests.is_active(v)
		"aspiration": return Sim.vitals.aspiration == v
		"background": return Sim.vitals.background == v
		"counter_min":
			for n in v:
				if Sim.counter(n) < int(v[n]): return false
			return true
	push_error("Condición desconocida: " + k)
	return false

func apply(e: Dictionary, source := "") -> void:
	for k: String in e:
		_do(k, e[k], source)

func _do(k: String, v: Variant, source: String) -> void:
	match k:
		"money":
			if v >= 0: Sim.economy.earn(int(v), source if source else "Ingreso")
			else: Sim.economy.charge(-int(v), source if source else "Gasto")
		"debt": Sim.economy.change_debt(int(v))
		"stat":
			for s in v: Sim.vitals.add_stat(s, float(v[s]))
		"skill":
			for s in v: Sim.vitals.add_skill(s, float(v[s]))
		"rel":
			for n in v: Sim.relations.change(n, int(v[n]))
		"flag": Sim.set_flag(v)
		"flags":
			for f in v: Sim.set_flag(f)
		"unflag": Sim.flags.erase(v)
		"item":
			for i in v:
				if v[i] > 0: Sim.inventory.add(i, int(v[i]))
				else: Sim.inventory.remove(i, -int(v[i]))
		"counter":
			for n in v: Sim.count(n, int(v[n]))
		"minutes": Sim.advance(int(v), "idle")
		"fun": Sim.advance(int(v), "fun")
		"schedule":
			Sim.events.schedule(v.event, int(v.days))
		"msg": Sim.relations.message(v.from, v.text)
		"quest": Sim.quests.start(v)
		"toast": Bus.say(v)
		"blackout": Sim.clock.start_blackout(int(v))
		"scholarship": Sim.education.scholarship = maxi(Sim.education.scholarship, int(v))
		"partner": Sim.relations.set_partner(v)
		"business_rep": Sim.business.shift_reputation(float(v))
		"business_boost": Sim.business.boost_days = maxi(Sim.business.boost_days, int(v))
		"rent_change": Sim.housing.rent_extra += int(v)
		"vehicle_break": Sim.transport.wear(float(v))
		"hire": Sim.jobs.hire(v)
		"raise": Sim.jobs.bonus_pay += int(v)
		"warning": Sim.jobs.add_warning(source)
		"home_break": Sim.set_flag("averia_equipo")
		_: push_error("Efecto desconocido: " + k)

## Resumen legible de un efecto para mostrar consecuencias inmediatas.
func describe(e: Dictionary) -> String:
	var parts := PackedStringArray()
	if e.has("money"):
		parts.append(("+" if e.money > 0 else "-") + Sim.economy.fmt(absi(int(e.money))))
	for s in e.get("stat", {}):
		parts.append("%s %+d" % [Sim.vitals.stat_label(s), int(e.stat[s])])
	for s in e.get("skill", {}):
		parts.append("%s %+d" % [Sim.vitals.skill_label(s), int(e.skill[s])])
	for n in e.get("rel", {}):
		parts.append("%s %+d" % [Content.npc_name(n), int(e.rel[n])])
	return "  ·  ".join(parts)
