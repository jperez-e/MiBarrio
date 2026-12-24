extends Minigame
## Circuitos: gira los cables para llevar corriente de la fuente a todos los bombillos.

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
var cols := 5
var rows := 4
var cells: Array = [] ## máscara de conexiones (bits N,E,S,O)
var bulbs: Array = []
var source := Vector2i.ZERO
var live := {}
var view: Control
var rounds := 2
var cur := 0
var moves := 0

func background() -> Color: return Color("22343a")

func help() -> String: return "Toca cada tramo de cable para girarlo. La corriente sale del enchufe y debe llegar a todos los bombillos. Los tramos con corriente brillan."

func begin() -> void:
	cols = 5 + mini(2, level)
	rows = 4 + int(level >= 2)
	set_time(150.0 + level * 20.0)
	view = Control.new()
	view.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	view.draw.connect(_paint)
	view.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: tap(e.position))
	area.add_child(view)
	_next()

func _next() -> void:
	cur += 1
	if cur > rounds:
		finish(score)
		return
	set_info("Tablero %d/%d" % [cur, rounds])
	cells.resize(cols * rows)
	cells.fill(0)
	source = Vector2i(0, randi() % rows)
	# árbol aleatorio que recorre todo el tablero: garantiza solución
	var seen := {source: true}
	var stack: Array[Vector2i] = [source]
	while not stack.is_empty():
		var c: Vector2i = stack[stack.size() - 1] if randf() < 0.7 else stack.pick_random()
		var opts_: Array = []
		for d in 4:
			var n: Vector2i = c + DIRS[d]
			if n.x >= 0 and n.y >= 0 and n.x < cols and n.y < rows and not seen.has(n): opts_.append(d)
		if opts_.is_empty():
			stack.erase(c)
			continue
		var d: int = opts_.pick_random()
		var n: Vector2i = c + DIRS[d]
		_or(c, 1 << d)
		_or(n, 1 << ((d + 2) % 4))
		seen[n] = true
		stack.append(n)
	bulbs = []
	for y in rows:
		for x in cols:
			var c := Vector2i(x, y)
			if c != source and _count(_at(c)) == 1: bulbs.append(c)
	bulbs.shuffle()
	bulbs = bulbs.slice(0, 3 + level)
	for i in cells.size():
		for k in randi() % 4: cells[i] = _rot(cells[i])
	_flow()

func _at(c: Vector2i) -> int: return cells[c.y * cols + c.x]
func _or(c: Vector2i, m: int) -> void: cells[c.y * cols + c.x] = _at(c) | m
func _count(m: int) -> int: return (m & 1) + (m >> 1 & 1) + (m >> 2 & 1) + (m >> 3 & 1)
func _rot(m: int) -> int: return ((m << 1) | (m >> 3)) & 15

func _flow() -> void:
	live = {source: true}
	var q: Array[Vector2i] = [source]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in 4:
			if not _at(c) & (1 << d): continue
			var n: Vector2i = c + DIRS[d]
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows or live.has(n): continue
			if _at(n) & (1 << ((d + 2) % 4)):
				live[n] = true
				q.append(n)
	view.queue_redraw()

func _geo() -> Array:
	var s := minf(view.size.x / cols, view.size.y / rows)
	return [s, Vector2((view.size.x - s * cols) / 2.0, (view.size.y - s * rows) / 2.0)]

func tap(p: Vector2) -> void:
	if not running: return
	var g := _geo()
	var c := Vector2i(((p - g[1]) / g[0]).floor())
	if c.x < 0 or c.y < 0 or c.x >= cols or c.y >= rows: return
	cells[c.y * cols + c.x] = _rot(_at(c))
	moves += 1
	Audio.play("clic", -6.0)
	_flow()
	if bulbs.all(func(b: Vector2i) -> bool: return live.has(b)):
		good()
		score += (0.7 + 0.3 * clampf(time_left / time_max * 1.4, 0, 1)) / rounds
		running = false
		await get_tree().create_timer(0.9).timeout
		running = true
		_next()

func time_up() -> void:
	var on := 0
	for b: Vector2i in bulbs: on += int(live.has(b))
	finish(score + 0.4 * on / maxf(1, bulbs.size()) / rounds)

func _paint() -> void:
	var g := _geo()
	var s: float = g[0]
	for y in rows:
		for x in cols:
			var c := Vector2i(x, y)
			var r := Rect2(g[1] + Vector2(x, y) * s + Vector2(3, 3), Vector2(s - 6, s - 6))
			view.draw_rect(r, Color("2f474f"))
			var mid := r.get_center()
			var on := live.has(c)
			var col := Color("ffd24a") if on else Color("7d9298")
			for d in 4:
				if _at(c) & (1 << d): view.draw_line(mid, mid + Vector2(DIRS[d]) * s * 0.48, col, s * 0.12)
			view.draw_circle(mid, s * 0.09, col)
			if c == source:
				view.draw_rect(Rect2(mid - Vector2(s, s) * 0.2, Vector2(s, s) * 0.4), UiKit.CORAL)
				view.draw_line(mid + Vector2(-s * 0.06, -s * 0.08), mid + Vector2(-s * 0.06, s * 0.08), UiKit.CREAM, 5)
				view.draw_line(mid + Vector2(s * 0.06, -s * 0.08), mid + Vector2(s * 0.06, s * 0.08), UiKit.CREAM, 5)
			elif c in bulbs:
				if on: view.draw_circle(mid, s * 0.34, Color(1, 0.85, 0.4, 0.3))
				view.draw_circle(mid, s * 0.2, Color("fff2b8") if on else Color("55686e"))
				view.draw_arc(mid, s * 0.2, 0, TAU, 28, UiKit.CREAM, 4)
				view.draw_rect(Rect2(mid + Vector2(-s * 0.08, s * 0.18), Vector2(s * 0.16, s * 0.1)), Color("a9b4b8"))
