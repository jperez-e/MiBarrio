class_name Guide
extends RefCounted
## Convierte el objetivo activo en instrucciones concretas: qué hacer, dónde y con qué botón.
## Un paso es {text, how, n, of, have, need, at:[mapa,x,y], npc, ui, place}. "at" o "ui" pueden faltar.

const APPS := {"banco": "Abrir banco", "negocios": "Abrir negocios", "vivienda": "Ver viviendas", "empleos": "Ver empleos", "mochila": "Abrir mochila"}
static var game: Game

static func step(q: String) -> Dictionary:
	if q == "" or not Sim.quests.is_active(q): return {}
	var g: Dictionary = Sim.quests.current_goal(q)
	if g.is_empty(): return {}
	var p: Array = Sim.quests.progress(q, g)
	var goals: Array = Content.quests[q].goals
	var s := {"quest": q, "text": g.text, "how": g.how, "n": goals.find(g) + 1, "of": goals.size(), "have": p[0], "need": p[1]}
	var loc: PackedStringArray = String(g.get("loc", "at")).split(":")
	match loc[0]:
		"at": s.at = g.at
		"ui": s.ui = loc[1]
		"npc": _npc(s, loc[1])
		"tema": _topic(s, loc[1], int(loc[2]), int(loc[3]))
		"puesto": _spot(s, loc[1], "work")
		"escuela": _spot(s, "biblioteca", "school")
		"viaje": s.at = _travel_stop()
		"vecino": _person(s, func(id: String) -> bool: return not Sim.relations.met.has(id))
		"charla": _person(s, func(id: String) -> bool: return not Sim.relations.talked_today.has(id))
		"tienda_comida": _food(s)
		"comer": _eat(s)
		"empleo": _spot(s, "colmado", "work")
		"turno": _shift(s)
		"cobro": _payday(s)
		"ascenso": _promotion(s)
		"estudio": _study(s)
		"negocio": s.ui = "negocios"
		"ventas": _sales(s)
		"muebles": _furniture(s)
		"mercedes": _mercedes(s)
		"botella": _bottle(s)
		"cocina": _cook(s)
		"regalo": _gift(s)
		"reputacion": _shift(s) if Sim.jobs.current else _set_ui(s, "empleos")
		"dias": _days(s)
		"bienestar": _person(s, func(id: String) -> bool: return not Sim.relations.talked_today.has(id))
		"amistad": _friend(s)
		"mural": _mural(s)
		"diseno": _spot(s, "biblioteca", "pc")
		_: push_error("Localizador desconocido: " + loc[0])
	_describe(s)
	return s

static func _set_ui(s: Dictionary, a: String) -> void: s.ui = a

## Nombre del lugar y aviso si ahora está cerrado.
static func _describe(s: Dictionary) -> void:
	if not s.has("at"):
		s.place = "Desde tu teléfono" if s.has("ui") and s.ui != "mochila" else ""
		return
	var m: Dictionary = Content.maps[s.at[0]]
	s.place = m.name
	if s.has("npc"): s.place = "%s · %s" % [Content.npcs[s.npc].name, m.name]
	var b := building(s.at[0])
	if b.is_empty(): # el destino puede ser la puerta misma
		for d: Dictionary in m.get("buildings", []):
			if d.door[0] == s.at[1] and d.door[1] == s.at[2]: b = d
		if not b.is_empty() and not s.has("npc"): s.place = b.label
	if b.has("open") and (Sim.clock.hour() < b.open[0] or Sim.clock.hour() >= b.open[1]):
		s.closed = "Cerrado: abre a las " + Sim.clock.time_text(b.open[0] * 60)

static func building(to: String) -> Dictionary:
	for m: String in Content.maps:
		for b: Dictionary in Content.maps[m].get("buildings", []):
			if b.to == to: return b
	return {}

## Casilla libre delante del primer punto interactivo que cumpla la condición.
static func find_spot(map: String, type: String, ok := Callable()) -> Array:
	for p: Array in Content.maps[map].get("props", []):
		if p.size() < 4 or not p[3].has("act") or p[3].act.type != type: continue
		if ok.is_valid() and not ok.call(p[3].act): continue
		var a := ArtDB.prop(p[0])
		return [map, p[1] + floorf((a.w - 1) / 2.0), p[2] + a.d]
	return []

static func _spot(s: Dictionary, map: String, type: String, ok := Callable()) -> void:
	var at := find_spot(map, type, ok)
	if not at.is_empty(): s.at = at

static func _home(type: String) -> Array:
	var h: String = Sim.housing.def().map
	var at := find_spot(h, type)
	if at.is_empty():
		for f: Dictionary in Sim.housing.placed():
			var it: Dictionary = Content.items[f.id]
			if it.has("act") and it.act.type == type: return [h, f.x, f.y + it.furn.d]
	return at if not at.is_empty() else [h, Content.maps[h].exit, Content.maps[h].h - 2]

static func _travel_stop() -> Array:
	var here: String = Sim.location.map
	if Content.maps[here].type == "interior": here = Content.maps[here].out[0]
	return find_spot(here, "travel")

## Dónde está ahora un personaje; vacío si duerme o se resguarda de la lluvia.
static func npc_at(id: String) -> Array:
	var s := NpcActor.slot(id, Sim.clock.hour(), Sim.clock.weekday())
	if s[1] == "" or (s[1] == "barrio" and Sim.clock.is_raining()): return []
	if game and is_instance_valid(game) and game.map and game.map.id == s[1] and game.crowd:
		var a: Variant = game.crowd.npcs.get(id)
		if a != null and is_instance_valid(a): return [s[1], floorf(a.cell.x), floorf(a.cell.y)]
	return [s[1], s[2], s[3]]

static func _npc(s: Dictionary, id: String) -> bool:
	var at := npc_at(id)
	if at.is_empty():
		s.how = "%s no está disponible ahora. Vuelve a intentarlo más tarde o mañana." % Content.npcs[id].name
		return false
	s.npc = id
	s.at = at
	return true

## Persona más cercana que cumpla la condición: primero en este mapa, después en su sector.
static func _person(s: Dictionary, ok: Callable) -> void:
	var here: String = Sim.location.map
	var sector: String = here if Content.maps[here].type == "exterior" else Content.maps[here].out[0]
	var me := Vector2(Sim.location.x, Sim.location.y)
	var out: Vector2 = me if here == sector else Vector2(Content.maps[here].out[1], Content.maps[here].out[2])
	var best := INF
	for id: String in Content.npcs:
		if not ok.call(id): continue
		var at := npc_at(id)
		if at.is_empty(): continue
		var m: Dictionary = Content.maps[at[0]]
		var c := 0.0
		if at[0] == here: c = me.distance_to(Vector2(at[1], at[2]))
		elif at[0] == sector: c = 30.0 + out.distance_to(Vector2(at[1], at[2]))
		elif m.type == "interior" and m.out[0] == sector:
			c = 36.0 + out.distance_to(Vector2(m.out[1], m.out[2]))
			var b := building(at[0])
			if b.has("open") and (Sim.clock.hour() < b.open[0] or Sim.clock.hour() >= b.open[1]): continue
		else: c = 500.0
		if c < best:
			best = c
			s.npc = id
			s.at = at
	if best == INF: s.how = "Ahora no hay nadie nuevo cerca. Espera a que amanezca o vuelve más tarde."

static func _food(s: Dictionary) -> void:
	_spot(s, "colmado", "shop")

static func _eat(s: Dictionary) -> void:
	for i: String in Sim.inventory.items:
		if Content.items[i].get("cat") == "comida":
			s.ui = "mochila"
			return
	if Sim.housing.current == "familia" and Sim.flags.get("comida_mami", 0) != Sim.clock.day:
		s.how = "En la estufa de tu casa hay comida gratis una vez al día."
		s.at = _home("cook")
	else:
		s.how = "No llevas comida. Compra algo en el mostrador del colmado."
		_food(s)

static func _shift(s: Dictionary) -> void:
	var J: JobSystem = Sim.jobs
	if J.current == "":
		s.how = "Ahora no tienes empleo. Revisa las ofertas y solicita uno."
		s.ui = "empleos"
		return
	var d := J.def()
	var st := J.shift_status()
	if J.worked_day == Sim.clock.day or not J.works_on(Sim.clock.day) or st.begins_with("Llegaste"):
		var n: int = Sim.clock.day + 1
		while not J.works_on(n): n += 1
		s.how = "%s. Próximo turno: %s a las %s." % [st, Sim.clock.weekday_name(n).to_lower(), Sim.clock.time_text(d.start * 60)]
		s.at = _home("sleep")
		return
	if st: s.how = "%s. Puedes entrar desde una hora antes." % st if st.begins_with("Tu turno") else st + ". Come algo o duerme."
	_spot(s, d.map, "work", func(a: Dictionary) -> bool: return J.current in a.jobs)

static func _payday(s: Dictionary) -> void:
	if Sim.jobs.accrued <= 0:
		_shift(s)
		return
	s.how = "Tienes %s por cobrar. Se deposita sola el viernes a las 6 p. m.; sigue trabajando o duerme." % Sim.economy.fmt(Sim.jobs.accrued)
	s.at = _home("sleep")

static func _promotion(s: Dictionary) -> void:
	_shift(s)
	var n: Dictionary = Sim.jobs.next_level_req()
	if n.is_empty(): return
	var need := PackedStringArray()
	if Sim.jobs.shifts < int(n.shifts): need.append("%d turnos más" % (int(n.shifts) - Sim.jobs.shifts))
	for k: String in n.get("skill", {}):
		if Sim.vitals.skill(k) < n.skill[k]: need.append("%s %d (tienes %d)" % [Sim.vitals.skill_label(k), n.skill[k], int(Sim.vitals.skill(k))])
	if Sim.jobs.perf < 0.55: need.append("mejor rendimiento")
	s.how = ("Te falta: %s." % ", ".join(need)) if not need.is_empty() else "Ya cumples todo: completa un turno más."

static func _study(s: Dictionary) -> void:
	var E: EducationSystem = Sim.education
	if E.enrolled.is_empty():
		var uni: bool = E.career != "" or s.quest in ["q_titulo", "p_profesion"]
		s.how = ("En la universidad, inscribe una asignatura de tu carrera." if E.career else "En la universidad, elige una carrera e inscribe una asignatura.") if uni else "En la recepción de la biblioteca, inscribe un curso corto."
		_spot(s, "universidad" if uni else "biblioteca", "school")
		return
	var id: String = E.enrolled.keys()[0]
	for x: String in E.enrolled:
		if E.class_block(x) == "" or E.exam_block(x) == "": id = x
	var e: Dictionary = E.enrolled[id]
	var d := E.sub(id)
	var place: String = d.place
	if e.classes >= int(d.classes) and E.exam_block(id) == "":
		if e.study < 0.5:
			s.how = "%s: ya puedes examinarte. Antes, estudia en una mesa: llevas %d%%." % [d.name, int(e.study * 100)]
			_spot(s, place, "study")
		else:
			s.how = "%s: pulsa «Presentar examen»." % d.name
			_spot(s, place, "school")
		return
	if E.project_ready(id): s.how = "%s: pulsa «Hacer proyecto»." % d.name
	elif E.class_block(id) == "": s.how = "%s: pulsa «Tomar clase» (%d de %d)." % [d.name, e.classes, int(d.classes)]
	else:
		var why: String = E.class_block(id) if e.classes < int(d.classes) else E.exam_block(id)
		s.how = "%s: %s. Mientras tanto, estudia en una mesa (%d%%)." % [d.name, why.to_lower(), int(e.study * 100)]
		_spot(s, place, "study")
		return
	_spot(s, place, "school")

static func _sales(s: Dictionary) -> void:
	s.ui = "negocios"
	if Sim.business.owned.is_empty(): s.how = "Primero abre un negocio desde el teléfono."
	elif Sim.business.owned.all(func(b: Dictionary) -> bool: return int(b.stock) <= 0): s.how = "Te quedaste sin mercancía. Cómprala en Negocios para seguir vendiendo."

static func _furniture(s: Dictionary) -> void:
	for i: String in Sim.inventory.items:
		if Content.items[i].has("furn"):
			s.how = "Ya tienes: %s. En tu cama, elige «Decorar esta vivienda» y colócalo." % Content.item_name(i)
			s.at = _home("sleep")
			return
	s.how = "Compra un mueble en el mostrador de PlazaTec. Los más baratos también cuentan."
	_spot(s, "tienda", "shop")

static func _mercedes(s: Dictionary) -> void:
	var a := maxi(0, 3 - Sim.inventory.count("arroz"))
	var h := maxi(0, 2 - Sim.inventory.count("habichuelas"))
	if a + h > 0:
		s.how = "Compra en el colmado: %s." % " y ".join(PackedStringArray((["%d de arroz" % a] if a else []) + (["%d de habichuelas" % h] if h else [])))
		_food(s)
	else:
		s.how = "Ya tienes todo. Habla con Mercedes para entregárselo."
		_npc(s, "mercedes")

static func _bottle(s: Dictionary) -> void:
	var here: String = Sim.location.map
	var left := Game.bottles_left(here)
	if left.is_empty():
		for m: String in ["barrio", "centro"]:
			if left.is_empty() and m != here:
				left = Game.bottles_left(m)
				here = m
	if left.is_empty():
		s.how = "Ya recogiste todas las de hoy. Mañana aparecerán más."
		s.at = _home("sleep")
		return
	var me := Vector2(Sim.location.x, Sim.location.y)
	left.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(me) < b.distance_squared_to(me))
	s.at = [here, left[0].x, left[0].y]

static func _cook(s: Dictionary) -> void:
	for id: String in CookPanel.RECIPES:
		var r: Dictionary = CookPanel.RECIPES[id]
		if Rules.check({"item": r.need}) and Sim.vitals.skill("cocina") >= r.skill:
			s.how = "Tienes lo necesario para: %s. Cocínalo en tu estufa." % Content.item_name(id)
			s.at = _home("cook")
			return
	s.how = "Compra 2 plátanos y 1 salami en el colmado para hacer mangú. Luego, a la estufa de tu casa."
	_food(s)

static func _gift(s: Dictionary) -> void:
	for id: String in Content.npcs:
		if Sim.relations.gifted_today.has(id): continue
		for i: String in Content.npcs[id].likes:
			if Sim.inventory.count(i) > 0 and not npc_at(id).is_empty():
				s.how = "A %s le gusta: %s. Habla y elige «Dar un regalo»." % [Content.npcs[id].name, Content.item_name(i)]
				_npc(s, id)
				return
	s.how = "Compra un detalle. En el colmado, un cafecito, un mango o el dominó quedan bien."
	_food(s)

static func _topic(s: Dictionary, id: String, rel: int, day: int) -> void:
	if Sim.relations.level(id) < rel:
		s.how = "Primero gánate su confianza: conversa y haz regalos (%d de %d)." % [Sim.relations.level(id), rel]
	elif Sim.clock.day < day: s.how = "Este tema aparece desde el día %d. Sigue con tu vida mientras tanto." % day
	_npc(s, id)

static func _mural(s: Dictionary) -> void:
	if Sim.has_flag("mural"):
		s.how = "Luisán ya está pintando. En unos días te avisará cuando esté listo."
		s.at = _home("sleep")
	else: _topic(s, "luisan", 10, 1)

static func _days(s: Dictionary) -> void:
	var d: int = Sim.economy.debt + Sim.economy.loan
	if d > 0:
		s.how = "Debes %s. Págalo desde el banco del teléfono." % Sim.economy.fmt(d)
		s.ui = "banco"
	else:
		s.how = "Vas por el día %d y no debes nada. Duerme en tu cama para avanzar." % Sim.clock.day
		s.at = _home("sleep")

static func _friend(s: Dictionary) -> void:
	var best := ""
	for id: String in Content.npcs:
		if Content.npcs[id].get("family", false): continue
		if best == "" or Sim.relations.level(id) > Sim.relations.level(best): best = id
	s.how = "Tu vínculo más fuerte es %s (%d de 60). Conversa, compartan y haz regalos." % [Content.npcs[best].name, Sim.relations.level(best)]
	_npc(s, best)

## Siguiente tramo dentro del mapa actual: destino final, puerta, parada o salida.
static func hop(at: Array, map: MapView) -> Dictionary:
	var m: String = at[0]
	if m == map.id: return {"kind": "final", "cell": Vector2(at[1] + 0.5, at[2] + 0.5)}
	if not map.exterior: return {"kind": "exit", "cell": Vector2(map.def.exit + 0.5, map.h + 0.5)}
	for d: Dictionary in map.doors:
		if d.to == m: return {"kind": "door", "cell": Vector2(d.door[0] + 0.5, d.door[1] + 0.5), "ref": d}
	for s: Dictionary in map.spots:
		if s.act.type == "travel": return {"kind": "travel", "cell": s.rect.get_center() + Vector2(0, 0.8), "ref": s}
	return {}
