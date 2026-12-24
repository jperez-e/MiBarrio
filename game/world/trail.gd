class_name Trail
extends Node2D
## Camino dorado sobre el suelo hasta el siguiente punto del objetivo.

const AHEAD := 16.0 ## casillas visibles por delante
var points := PackedVector2Array() ## casillas de la ruta
var length := 0.0
var _t := 0.0

func set_route(p: PackedVector2Array) -> void:
	points = p
	length = 0.0
	for i in range(1, p.size()): length += p[i].distance_to(p[i - 1])
	queue_redraw()

func _process(d: float) -> void:
	_t += d
	if not points.is_empty(): queue_redraw()

func _draw() -> void:
	if points.size() < 2: return
	var next := fmod(_t * 0.9, 0.8) + 0.5
	var run := 0.0
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var l := a.distance_to(b)
		while next <= run + l and next < AHEAD:
			_chevron(a.lerp(b, (next - run) / maxf(l, 0.001)), (b - a) / maxf(l, 0.001), 1.0 - next / AHEAD)
			next += 0.8
		run += l
		if run > AHEAD: break
	var e := Iso.to_px(points[points.size() - 1])
	var k := 0.8 + 0.2 * sin(_t * 4)
	draw_set_transform(e, 0, Vector2(1, 0.5))
	draw_arc(Vector2.ZERO, 13 * k, 0, TAU, 32, Color(1, 0.82, 0.3, 0.9), 2.4, true)
	draw_circle(Vector2.ZERO, 12 * k, Color(1, 0.82, 0.3, 0.22))
	draw_set_transform(Vector2.ZERO)

func _chevron(c: Vector2, d: Vector2, a: float) -> void:
	var n := d.orthogonal() * 0.2
	var q := PackedVector2Array()
	for v: Vector2 in [c + d * 0.2, c + n - d * 0.06, c + n - d * 0.22, c + d * 0.03, c - n - d * 0.22, c - n - d * 0.06]: q.append(Iso.to_px(v))
	draw_colored_polygon(q, Color(1, 0.84, 0.32, minf(0.95, a * 1.3)))
