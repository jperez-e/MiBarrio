class_name PlayerActor
extends Actor
## Jugador: joystick, teclado, toque para caminar y vehículos.

signal arrived
const WALK := 2.9
var input_dir := Vector2.ZERO
var mount: Sprite2D
var steps := 0.0

func _ready() -> void:
	mount = Sprite2D.new()
	mount.texture = load(ArtDB.PROP_TEX)
	mount.region_enabled = true
	mount.centered = false
	mount.visible = false
	add_child(mount)
	move_child(mount, 1)
	Bus.vehicle_changed.connect(update_mount)

func update_mount() -> void:
	var r := Sim.transport.riding if map.exterior else ""
	mount.visible = r != ""
	sprite.visible = r != "carro"
	sprite.position.y = -4.0 if r in ["bicicleta", "motor"] else 0.0

func tick(delta: float, dir: Vector2) -> void:
	speed = WALK * (Sim.transport.speed() if map.exterior else 1.0)
	if Sim.vitals.get_stat("energia") < 15: speed *= 0.75
	var before := cell
	if dir.length() > 0.12:
		route.clear()
		var d := dir.limit_length(1.0)
		# velocidad uniforme en pantalla, con la vertical algo más corta por la perspectiva
		var px := Vector2(d.x, d.y * 0.72) * speed * 25.0 * delta
		cell = map.slide(cell, Iso.to_cell(px))
		face(d)
		moving = cell.distance_squared_to(before) > 0.000001
	else:
		moving = follow_route(delta)
		if moving and route.is_empty(): arrived.emit()
	if moving:
		steps += cell.distance_to(before)
		if steps > 0.75:
			steps = 0.0
			if not mount.visible: Audio.play("paso", -12.0)
	var walking := moving
	if mount.visible:
		moving = false
		_draw_mount()
	animate(delta)
	if mount.visible: sprite.frame += CharPainter.RIDE
	moving = walking

func _draw_mount() -> void:
	var toward := facing.y >= -0.12
	var pid := "v_%s_%s" % [Sim.transport.riding, "a" if toward else "b"]
	var m := ArtDB.prop(pid)
	mount.region_rect = ArtDB.region(pid)
	# el arte mira a la derecha-abajo (a) o izquierda-arriba (b); el resto se obtiene por espejo
	var flip := facing.x < 0 if toward else facing.x > 0
	mount.flip_h = flip
	var center := Iso.to_px(Vector2(m.w / 2.0, m.d / 2.0))
	var off := Vector2(m.ox, m.oy) + center
	if flip: off.x = m.r[2] / ArtDB.S - off.x
	mount.scale = Vector2.ONE / ArtDB.S
	mount.position = -off
