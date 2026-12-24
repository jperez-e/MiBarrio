class_name DeliveryRun
extends RefCounted
## Entregas por el barrio: minijuego dentro del mundo, contra el reloj y con rutas reales.

var game: Game
var stops: Array = []
var i := 0
var time := 0.0
var limit := 0.0
var done := 0
var cb: Callable
var label: Label

func start(g: Game, on_end: Callable) -> void:
	game = g
	cb = on_end
	var doors: Array = g.map.doors.filter(func(d: Dictionary) -> bool: return d.art in g.map.def.deliveries)
	doors.shuffle()
	stops = doors.slice(0, 3 + mini(2, Sim.jobs.level))
	var dist := 0.0
	var at := g.player.cell
	for d: Dictionary in stops:
		var c := Vector2(d.door[0] + 0.5, d.door[1] + 0.5)
		dist += maxf(4.0, g.map.path(at, c).size())
		at = c
	limit = dist / (PlayerActor.WALK * maxf(1.0, Sim.transport.speed())) * 1.9 + 14.0
	time = limit
	label = UiKit.label("", 26, UiKit.CREAM, false)
	label.add_theme_stylebox_override("normal", UiKit.box(UiKit.CORAL, 12, 0, UiKit.INK, 10))
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.offset_top = 86
	g.hud.add_child(label)

func target_cell() -> Variant:
	if i >= stops.size(): return null
	return Vector2(stops[i].door[0] + 0.5, stops[i].door[1] + 0.5)

func check(c: Vector2) -> bool:
	var t: Variant = target_cell()
	return t != null and c.distance_to(t) < 1.3

func tick(d: float) -> void:
	time -= d
	label.text = "Entrega %d/%d: %s   ·   %d s" % [mini(i + 1, stops.size()), stops.size(), stops[mini(i, stops.size() - 1)].label, ceili(maxf(0, time))]
	if time <= 0: _end()

func deliver() -> void:
	done += 1
	i += 1
	Sim.count("entregas")
	Audio.play("acierto")
	game.hud.toast(["«¡Llegó caliente!»", "«Gracias, mi amor. Quédate con el cambio.»", "«¡Qué rapidez!»", "«Dile a Fello que le debo una.»"].pick_random(), "good")
	if i >= stops.size(): _end()

func _end() -> void:
	label.queue_free()
	var sc := done / float(stops.size()) * 0.75 + (0.25 * clampf(time / limit * 2.2, 0, 1) if done == stops.size() else 0.0)
	cb.call(sc)
