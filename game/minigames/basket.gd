extends Minigame
## Baloncesto: mantén para cargar, suelta para lanzar. La parábola es física real; el aro se aleja y se mueve.

const G := 900.0
var shots := 8
var shot := 0
var made := 0
var streak := 0
var charging := false
var power := 0.0
var _dir := 1.0
var ball := Vector2.ZERO
var vel := Vector2.ZERO
var flying := false
var scored := false
var hoop := Vector2.ZERO
var home := Vector2.ZERO
var _t := 0.0
var _msg := ""
var _msg_t := 0.0
var view: Control
var player_tex: Texture2D
var ball_tex: Texture2D
var _wait := 0.0

func background() -> Color: return Color("8a4423")

func help() -> String: return "Mantén pulsada la pantalla para cargar la fuerza y suelta para lanzar. La zona verde de la barra te orienta. Las canastas seguidas valen más. Tienes 8 tiros."

func begin() -> void:
	player_tex = CharPainter.sheet(Sim.vitals.look)
	ball_tex = ArtDB.icon("ui_pelota")
	view = Control.new()
	view.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	view.mouse_filter = MOUSE_FILTER_STOP
	view.draw.connect(_paint)
	view.gui_input.connect(_input_view)
	area.add_child(view)
	await get_tree().process_frame
	_setup()

func _setup() -> void:
	shot += 1
	if shot > shots:
		finish(clampf(score, 0, 1))
		return
	set_info("Tiro %d/%d · Canastas %d" % [shot, shots, made])
	var s := view.size
	home = Vector2(s.x * 0.16, s.y * 0.62)
	var far := 0.5 + 0.32 * (shot - 1) / float(shots) + randf_range(-0.05, 0.05)
	hoop = Vector2(s.x * (0.16 + far), s.y * randf_range(0.34, 0.46))
	ball = home
	flying = false
	scored = false
	power = 0.0
	charging = false

func angle() -> float: return deg_to_rad(58.0)

## Potencia (0..1) necesaria para pasar por el aro desde la posición actual.
func ideal() -> float:
	var d := hoop - home
	var a := angle()
	var v2 := G * d.x * d.x / (2.0 * cos(a) * cos(a) * (d.x * tan(a) + d.y))
	return (sqrt(maxf(1.0, v2)) - 400.0) / 900.0

func tolerance() -> float: return 0.035 - level * 0.005 + Sim.vitals.skill("deporte") * 0.0002

func _input_view(e: InputEvent) -> void:
	if not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT: return
	press(e.pressed)

func press(on: bool) -> void:
	if not running or flying: return
	if on:
		charging = true
		power = 0.0
		_dir = 1.0
	elif charging:
		charging = false
		flying = true
		_wait = 0.0
		var v := 400.0 + 900.0 * power
		vel = Vector2(cos(angle()), -sin(angle())) * v
		Audio.play("paso", -4.0)

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action("ui_accept") and not e.is_echo(): press(e.is_pressed())

func step(d: float) -> void:
	_t += d
	_msg_t -= d
	if view == null: return
	if level >= 1 and not flying and not charging: hoop.y += sin(_t * 1.5) * d * 22.0 * level
	if charging:
		power += _dir * d * (0.75 + level * 0.12)
		if power >= 1.0: _dir = -1.0
		if power <= 0.0: _dir = 1.0
		power = clampf(power, 0, 1)
	if flying:
		var prev := ball
		vel.y += G * d
		ball += vel * d
		var tol := 30.0 - level * 3.0 + Sim.vitals.skill("deporte") * 0.12
		if vel.y > 0 and prev.y <= hoop.y and ball.y >= hoop.y and not scored:
			var x := lerpf(prev.x, ball.x, (hoop.y - prev.y) / maxf(0.01, ball.y - prev.y))
			var off := absf(x - hoop.x)
			if off < tol:
				scored = true
				made += 1
				streak += 1
				score += (0.105 if off > tol * 0.45 else 0.125) + minf(0.03, streak * 0.008)
				_say("¡LIMPIA!" if off < tol * 0.45 else "¡ADENTRO!")
				Sim.count("canastas")
				Audio.play("canasta")
				vel = Vector2(0, 160)
				ball.x = hoop.x
			elif off < tol + 22:
				vel = Vector2(signf(x - hoop.x) * 170, -260)
				ball.y = hoop.y - 6
				Audio.play("aro", -4.0)
				_say("¡Al aro!")
		var back := hoop.x + 40
		if prev.x < back and ball.x >= back and ball.y < hoop.y + 10 and ball.y > hoop.y - 110: # tablero
			vel.x = -absf(vel.x) * 0.45
			ball.x = back - 1
			Audio.play("aro", -8.0)
		if ball.y > view.size.y * 0.86 and vel.y > 0:
			vel.y *= -0.5
			vel.x *= 0.7
			ball.y = view.size.y * 0.86
			_wait += 0.5
		if ball.x > view.size.x + 60 or ball.x < -60 or _wait >= 1.0:
			if not scored: streak = 0
			_setup()
	view.queue_redraw()

func _say(t: String) -> void:
	_msg = t
	_msg_t = 1.0

func _paint() -> void:
	var s := view.size
	view.draw_rect(Rect2(0, 0, s.x, s.y * 0.6), Color("ffc27a"))
	view.draw_circle(Vector2(s.x * 0.72, s.y * 0.26), 70, Color("ffe6a8"))
	for i in 9: # silueta del barrio
		var h := 60.0 + Painter.hash2(i, 5) * 90.0
		view.draw_rect(Rect2(i * s.x / 9.0, s.y * 0.6 - h, s.x / 9.0 + 1, h), Color("d9774a") if i % 2 else Color("c9683f"))
	view.draw_rect(Rect2(0, s.y * 0.6, s.x, s.y * 0.4), Color("3f8f86"))
	view.draw_rect(Rect2(0, s.y * 0.6, s.x, 6), UiKit.CREAM)
	view.draw_arc(Vector2(hoop.x, s.y * 0.95), s.x * 0.3, PI, TAU, 40, Color(1, 0.96, 0.89, 0.5), 5)
	# aro
	var floor_y := s.y * 0.86
	view.draw_rect(Rect2(hoop.x + 62, hoop.y - 60, 12, floor_y - hoop.y + 60), Color("6b7680"))
	view.draw_rect(Rect2(hoop.x + 42, hoop.y - 104, 14, 116), UiKit.CREAM)
	view.draw_rect(Rect2(hoop.x + 42, hoop.y - 104, 14, 116), UiKit.INK, false, 3)
	for i in 6: view.draw_line(Vector2(hoop.x - 34 + i * 13, hoop.y), Vector2(hoop.x - 22 + i * 9, hoop.y + 48), Color(1, 1, 1, 0.8), 2)
	view.draw_line(Vector2(hoop.x - 38, hoop.y), Vector2(hoop.x + 42, hoop.y), UiKit.CORAL, 8)
	# jugador
	var f := 1 if flying and _wait < 0.4 else 0
	view.draw_texture_rect_region(player_tex, Rect2(home.x - 90, floor_y - 190, 134, 201), Rect2(f * 96, 0, 96, 144))
	view.draw_texture_rect(ball_tex, Rect2(ball - Vector2(24, 24), Vector2(48, 48)), false)
	# barra de fuerza
	var bx := 30.0
	var bh := s.y * 0.7
	var by := s.y * 0.12
	view.draw_rect(Rect2(bx, by, 34, bh), Color(0.1, 0.18, 0.22, 0.7))
	var tol := tolerance()
	if level < 3: view.draw_rect(Rect2(bx, by + bh * (1.0 - ideal() - tol), 34, bh * tol * 2.0), Color("6fd070"))
	view.draw_rect(Rect2(bx + 6, by + bh * (1.0 - power), 22, bh * power), UiKit.GOLD)
	view.draw_rect(Rect2(bx, by, 34, bh), UiKit.CREAM, false, 4)
	if _msg_t > 0:
		var ft := ThemeDB.fallback_font
		view.draw_string_outline(ft, Vector2(0, s.y * 0.2), _msg + ("  x%d" % streak if streak > 1 else ""), HORIZONTAL_ALIGNMENT_CENTER, s.x, 60, 14, UiKit.INK)
		view.draw_string(ft, Vector2(0, s.y * 0.2), _msg + ("  x%d" % streak if streak > 1 else ""), HORIZONTAL_ALIGNMENT_CENTER, s.x, 60, UiKit.GOLD)
