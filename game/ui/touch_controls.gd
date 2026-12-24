class_name TouchControls
extends Control
## Joystick flotante y toque para caminar. Funciona a la vez con teclado.

signal tapped(screen_pos: Vector2)
var dir := Vector2.ZERO
var enabled := true
var blockers: Array[Control] = [] ## botones: el toque no debe pasar también al suelo
var _finger := -1
var _origin := Vector2.ZERO
var _pos := Vector2.ZERO
var _start_ms := 0
var _moved := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func radius() -> float: return 92.0 * float(Settings.get_v("touch_scale"))

func reset() -> void:
	_finger = -1
	dir = Vector2.ZERO
	queue_redraw()

func _in_zone(p: Vector2) -> bool:
	var half := size.x * 0.45
	return p.x > size.x - half if Settings.get_v("touch_swap") else p.x < half

func _blocked(p: Vector2) -> bool:
	return blockers.any(func(c: Control) -> bool: return c.is_visible_in_tree() and c.get_global_rect().has_point(p))

func _unhandled_input(e: InputEvent) -> void:
	if not enabled: return
	if e is InputEventScreenTouch:
		if e.pressed and _finger < 0 and not _blocked(e.position):
			_finger = e.index
			_origin = e.position
			_pos = e.position
			_start_ms = Time.get_ticks_msec()
			_moved = false
			queue_redraw()
		elif not e.pressed and e.index == _finger:
			if not _moved and Time.get_ticks_msec() - _start_ms < 350: tapped.emit(e.position)
			reset()
	elif e is InputEventScreenDrag and e.index == _finger:
		_pos = e.position
		if _pos.distance_to(_origin) > 14: _moved = true
		if _in_zone(_origin):
			var v := (_pos - _origin) / radius()
			if v.length() > 1.0: _origin = _pos - v.normalized() * radius() # el centro sigue al dedo
			dir = v.limit_length(1.0) if _moved else Vector2.ZERO
		queue_redraw()
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_index == MOUSE_BUTTON_LEFT and e.pressed and not _blocked(e.position):
		tapped.emit(e.position)

func keyboard() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
	return v.normalized()

func vector() -> Vector2:
	if not enabled: return Vector2.ZERO
	var k := keyboard()
	return k if k != Vector2.ZERO else dir

func _draw() -> void:
	var a := float(Settings.get_v("touch_opacity"))
	var r := radius()
	if _finger >= 0 and _in_zone(_origin):
		draw_circle(_origin, r, Color(0.09, 0.28, 0.31, 0.35 * a))
		draw_arc(_origin, r, 0, TAU, 48, Color(1, 0.96, 0.89, 0.6 * a), 4.0, true)
		draw_circle(_origin + (_pos - _origin).limit_length(r), r * 0.42, Color(1, 0.96, 0.89, 0.85 * a))
	elif DisplayServer.is_touchscreen_available():
		var c := Vector2(150 + r * 0.3, size.y - 150)
		if Settings.get_v("touch_swap"): c.x = size.x - c.x
		draw_circle(c, r, Color(0.09, 0.28, 0.31, 0.2 * a))
		draw_arc(c, r, 0, TAU, 48, Color(1, 0.96, 0.89, 0.35 * a), 3.0, true)
		draw_circle(c, r * 0.4, Color(1, 0.96, 0.89, 0.4 * a))
