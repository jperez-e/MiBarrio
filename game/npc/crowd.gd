class_name Crowd
extends Node
## Vida ambiental: personajes con rutina, transeúntes y tráfico. Solo procesa el mapa visible.

const CARS := ["carro_rojo", "carro_azul", "carro_blanco", "guagua", "motor", "motor", "carro_azul"]
const WALKER_LINES := ["¡Saludo!", "¡Qué calor, mi madre!", "Voy tarde, voy tarde...", "¿Tú sabes si llegó la luz?", "Dios te cuide.", "¡Dime a ver!", "Hoy sí que hay tráfico.", "Ese colmado siempre está lleno.", "Mañana sí que empiezo la dieta."]
var map: MapView
var npcs := {}
var walkers: Array[Actor] = []
var cars: Array = []
var _car_t := 0.0
var rng := RandomNumberGenerator.new()

func setup(m: MapView) -> void:
	map = m
	place_npcs(true)
	if map.exterior: _spawn_walkers()

func _target(s: Array) -> Vector2:
	return Vector2(float(s[2]) + 0.5, float(s[3]) + 0.5)

## instant: coloca directamente; si no, los personajes entran y salen caminando.
func place_npcs(instant: bool) -> void:
	for id: String in Content.npcs:
		var s := NpcActor.slot(id, Sim.clock.hour(), Sim.clock.weekday())
		if s[1] == "barrio" and Sim.clock.is_raining(): s = ["", "", 0, 0, ""] # nadie se queda bajo el aguacero
		var here: bool = s[1] == map.id
		var a: NpcActor = npcs.get(id)
		if a and not is_instance_valid(a): a = null
		if here:
			if a == null:
				a = NpcActor.new()
				a.start(id, map, _target(s) if instant else _entry(id))
				map.entities.add_child(a)
				npcs[id] = a
				if not instant: a.walk_to(_target(s))
			elif instant:
				a.cell = _target(s)
				a.route.clear()
				a.state = NpcActor.State.IDLE
			else: a.walk_to(_target(s))
			a.activity = s[4]
		elif a:
			npcs.erase(id)
			if instant: a.queue_free()
			else:
				map.set_meta("leaving", true)
				_leavers.append(a)
				a.walk_to(_entry_for(s[1]), true)

var _leavers: Array[NpcActor] = []

func _entry(id: String) -> Vector2:
	if not map.exterior: return map.spawn_point()
	var prev := NpcActor.slot(id, maxi(0, Sim.clock.hour() - 1), Sim.clock.weekday())
	return _entry_for(prev[1])

func _entry_for(other: String) -> Vector2:
	if not map.exterior: return map.spawn_point()
	for d: Dictionary in map.doors:
		if d.to == other: return Vector2(d.door[0] + 0.5, d.door[1] + 0.5)
	return Vector2(27.5, 24.5) if map.id == "barrio" else Vector2(18.5, 13.5)

func _spawn_walkers() -> void:
	var n := int(map.def.get("walkers", 0))
	if int(Settings.get_v("quality")) == 0: n = 2
	if Sim.clock.hour() >= 22 or Sim.clock.hour() < 6: n = 1
	if Sim.clock.is_raining(): n = 1
	for i in n:
		var a := Actor.new()
		var look := {"skin": randi() % 6, "hair": CharPainter.STYLES.pick_random(), "hair_color": randi() % 5, "shirt": randi() % 10, "pants": randi() % 6}
		if randf() < 0.3: look["dress"] = true
		if randf() < 0.2: look["glasses"] = true
		a.setup(map, _walk_point(), look)
		a.speed = randf_range(1.5, 2.2)
		map.entities.add_child(a)
		walkers.append(a)

func _walk_point() -> Vector2:
	for i in 40:
		var x := randi() % map.w
		var y := randi() % map.h
		if not map.solid(x, y) and map.kind(x, y) in ["acera", "adoquin"]: return Vector2(x + 0.5, y + 0.5)
	return Vector2(10.5, 12.5)

func tick(delta: float, player: Vector2) -> void:
	for id: String in npcs.keys():
		var a: NpcActor = npcs[id]
		if is_instance_valid(a): a.tick(delta, player)
	for i in range(_leavers.size() - 1, -1, -1):
		var gone: bool = not is_instance_valid(_leavers[i]) or _leavers[i].is_queued_for_deletion()
		if gone: _leavers.remove_at(i)
		else: _leavers[i].tick(delta, player)
	for a in walkers:
		if a.cell.distance_to(player) > 22: continue
		if a.route.is_empty():
			a.moving = false
			if rng.randf() < delta * 0.5: a.go_to(_walk_point())
		else: a.moving = a.cell.distance_to(player) > 0.7 and a.follow_route(delta)
		a.animate(delta)
	_traffic(delta, player)

func _traffic(delta: float, player: Vector2) -> void:
	var lanes: Array = map.def.get("traffic", [])
	if lanes.is_empty(): return
	_car_t -= delta
	var cap := 4 if int(Settings.get_v("quality")) > 0 else 2
	if _car_t <= 0 and cars.size() < cap:
		_car_t = randf_range(2.5, 7.0) * (3.0 if Sim.clock.is_night() else 1.0)
		var ln: Dictionary = lanes.pick_random()
		if not cars.any(func(c: Dictionary) -> bool: return c.lane == ln.lane): _spawn_car(ln)
	for c: Dictionary in cars.duplicate():
		var s: Sprite2D = c.node
		var span: float = c.len
		var nose: float = c.x + (span if c.dir > 0 else 0.0)
		var gap: float = (player.x - nose) * c.dir
		var stop := false
		if player.y > c.lane - 0.5 and player.y < c.lane + 1.9 and gap > -span and gap < 2.6: stop = true
		c.v = move_toward(c.v, 0.0 if stop else c.max, delta * (14.0 if stop else 5.0))
		if stop and not c.honk and c.v < 1.0:
			c.honk = true
			Audio.play("bocina", -8.0)
		c.x += c.v * c.dir * delta
		_place_car(c)
		if c.x < -16 or c.x > map.w + 14:
			s.queue_free()
			cars.erase(c)

func _spawn_car(ln: Dictionary) -> void:
	var kind_: String = CARS.pick_random()
	var d := 1 if ln.dir == "x+" else -1
	var pid := "v_%s_%s" % [kind_, "a" if d > 0 else "b"]
	var s := Sprite2D.new()
	s.texture = load(ArtDB.PROP_TEX)
	s.region_enabled = true
	s.region_rect = ArtDB.region(pid)
	s.centered = false
	s.scale = Vector2.ONE / ArtDB.S
	map.entities.add_child(s)
	var m := ArtDB.prop(pid)
	var c := {"node": s, "x": -14.0 if d > 0 else map.w + 12.0, "dir": d, "lane": ln.lane, "v": 4.0, "max": randf_range(4.5, 6.5), "len": m.w, "m": m, "honk": false}
	if kind_ == "motor":
		var a := Sprite2D.new() # conductor con casco
		a.texture = CharPainter.sheet({"skin": randi() % 6, "hair": "gorra", "shirt": randi() % 10, "pants": randi() % 6, "hair_color": 0})
		a.hframes = CharPainter.COLS
		a.vframes = 2
		a.frame = CharPainter.RIDE + (0 if d > 0 else CharPainter.COLS)
		a.flip_h = d < 0
		a.offset = Vector2(0, -16 * CharPainter.S)
		s.add_child(a)
		c["rider"] = a
	cars.append(c)
	_place_car(c)

func _place_car(c: Dictionary) -> void:
	var at := Iso.to_px(Vector2(c.x, c.lane))
	var key := Iso.to_px(Vector2(c.x + c.len / 2.0, c.lane + c.m.d / 2.0))
	c.node.position = key
	c.node.offset = (at - Vector2(c.m.ox, c.m.oy) - key) * ArtDB.S
	if c.has("rider"): c.rider.position = Vector2(0, -4) * ArtDB.S

func nearest(player: Vector2, r := 1.7) -> NpcActor:
	var best: NpcActor = null
	for id: String in npcs:
		var a: NpcActor = npcs[id]
		if is_instance_valid(a) and a.cell.distance_to(player) < r:
			r = a.cell.distance_to(player)
			best = a
	return best

func nearest_walker(player: Vector2) -> Actor:
	for a in walkers:
		if a.cell.distance_to(player) < 1.1: return a
	return null
