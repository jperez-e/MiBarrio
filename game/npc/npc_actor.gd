class_name NpcActor
extends Actor
## Personaje con rutina. Máquina de estados: QUIETO, CAMINANDO, CONVERSANDO, SALIENDO.

enum State { IDLE, WALK, TALK, LEAVE }
var npc_id := ""
var state := State.IDLE
var activity := ""
var label: Label
var _idle_t := 0.0
var leaving := false

func start(id: String, m: MapView, at: Vector2) -> void:
	npc_id = id
	setup(m, at, Content.npcs[id].look)
	label = Label.new()
	label.text = Content.npcs[id].name
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.15))
	label.add_theme_constant_override("outline_size", 9)
	label.scale = Vector2(0.27, 0.27)
	label.position = Vector2(-60 * 0.27 * 2, -46)
	label.size = Vector2(120 * 0.27 * 2 / 0.27, 30)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	label.z_index = 6
	label.visible = false
	add_child(label)
	_idle_t = randf_range(2, 6)

## Entrada de rutina vigente: [hora, mapa, x, y, actividad]
static func slot(id: String, hour: int, weekday: int) -> Array:
	var d: Dictionary = Content.npcs[id]
	var list: Array = d.sun if weekday == 6 and d.has("sun") else d.sched
	var cur: Array = list[list.size() - 1]
	for s: Array in list:
		if hour >= int(s[0]): cur = s
	if hour < int(list[0][0]): cur = list[list.size() - 1]
	return cur

func walk_to(c: Vector2, leave := false) -> void:
	leaving = leave
	if cell.distance_to(c) < 0.6 or not go_to(c):
		if leave: queue_free()
		return
	state = State.LEAVE if leave else State.WALK

func talk(on: bool, to := Vector2.ZERO) -> void:
	if on:
		state = State.TALK
		look_at_cell(to)
		moving = false
		animate(0)
	else: state = State.IDLE if route.is_empty() else (State.LEAVE if leaving else State.WALK)

func tick(delta: float, player: Vector2) -> void:
	match state:
		State.WALK, State.LEAVE:
			if cell.distance_to(player) < 0.7: moving = false # cede el paso
			else: moving = follow_route(delta)
			if route.is_empty():
				moving = false
				if state == State.LEAVE:
					queue_free()
					return
				state = State.IDLE
		State.IDLE:
			moving = false
			_idle_t -= delta
			if _idle_t <= 0:
				_idle_t = randf_range(3, 8)
				if cell.distance_to(player) < 3.0: look_at_cell(player)
				else: face(Vector2([-1, 1].pick_random(), [1, 1, -1].pick_random()))
	label.visible = cell.distance_to(player) < 3.2
	animate(delta)
