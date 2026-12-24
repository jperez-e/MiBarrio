class_name Actor
extends Node2D
## Figura animada que se mueve por casillas. Base del jugador, personajes y transeúntes.

var map: MapView
var cell := Vector2.ZERO
var look := {}
var facing := Vector2(1, 1) ## dirección en pantalla
var speed := 2.6
var route := PackedVector2Array()
var sprite: Sprite2D
var _t := 0.0
var moving := false

func setup(m: MapView, at: Vector2, l: Dictionary) -> void:
	map = m
	cell = at
	look = l
	var sh := Sprite2D.new()
	sh.texture = load("res://assets/ui/brillo.png")
	sh.modulate = Color(0.08, 0.05, 0.15, 0.55)
	sh.scale = Vector2(0.32, 0.16)
	add_child(sh)
	sprite = Sprite2D.new()
	sprite.hframes = 4
	sprite.vframes = 2
	sprite.offset = Vector2(0, -16)
	add_child(sprite)
	refresh_look()
	position = Iso.to_px(cell)

func refresh_look() -> void:
	sprite.texture = CharPainter.sheet(look)

func go_to(target: Vector2) -> bool:
	route = map.path(cell, target)
	if route.size() > 1: route.remove_at(0)
	return not route.is_empty()

func follow_route(delta: float) -> bool:
	if route.is_empty(): return false
	var to := route[0] - cell
	var step := speed * delta
	if to.length() <= step:
		cell = route[0]
		route.remove_at(0)
	else: cell += to.normalized() * step
	face(Iso.to_px(to))
	return true

func face(screen_dir: Vector2) -> void:
	if screen_dir.length_squared() < 0.0001: return
	facing = screen_dir.normalized()

func look_at_cell(c: Vector2) -> void:
	face(Iso.to_px(c - cell))

func animate(delta: float) -> void:
	position = Iso.to_px(cell)
	var back := facing.y < -0.12
	sprite.flip_h = facing.x < 0
	if moving:
		_t += delta * (3.2 + speed * 1.3)
		sprite.frame = (4 if back else 0) + int(_t) % 4
	else:
		_t = 0.0
		sprite.frame = 4 if back else 0
