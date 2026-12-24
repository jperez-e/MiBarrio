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
	sh.modulate = Color(0.05, 0.05, 0.12, 0.75)
	sh.scale = Vector2(0.3, 0.14)
	sh.position = Vector2(2, 0)
	add_child(sh)
	sprite = Sprite2D.new()
	sprite.hframes = CharPainter.COLS
	sprite.scale = Vector2.ONE / CharPainter.S
	sprite.vframes = 2
	sprite.offset = Vector2(0, -16 * CharPainter.S)
	sprite.self_modulate = Color(1.2, 1.17, 1.12) # luz de relleno: el rostro se lee también a contraluz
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
		_t += delta * speed * 3.1 # la zancada sigue a la velocidad: los pies no patinan
		sprite.frame = (CharPainter.COLS if back else 0) + 1 + int(_t) % 8
	else:
		_t = 0.0
		sprite.frame = CharPainter.COLS if back else 0
