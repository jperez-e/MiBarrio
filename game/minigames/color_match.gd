extends Minigame
## Mezcla de color: iguala el tono que pide el cliente ajustando tres controles.

const BRIEFS := ["Un letrero cálido para la cafetería", "El azul exacto de la bandera del equipo", "Una pared alegre para la escuela", "Una tarjeta elegante para un banco", "Un afiche para la feria del parque", "Un tinte para una clienta exigente", "Una etiqueta de jugo de chinola"]
var rounds := 3
var cur := 0
var points := 0.0
var target := Color.WHITE
var mine := Vector3(0.5, 0.5, 0.5)
var _a: ColorRect
var _b: ColorRect
var _hide: Label
var _timer := 0.0
var _box: VBoxContainer

func background() -> Color: return Color("54397a")

func help() -> String: return "Ajusta tono, intensidad y brillo hasta igualar la muestra del cliente. En niveles altos la muestra se oculta a los pocos segundos: memorízala."

func begin() -> void:
	set_time(75.0 + level * 5.0)
	_box = UiKit.vbox([], 12)
	var c := UiKit.card(_box, UiKit.CREAM, 20)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	area.add_child(c)
	_next()

func _next() -> void:
	cur += 1
	if cur > rounds:
		finish(points / rounds)
		return
	set_info("Encargo %d/%d" % [cur, rounds])
	target = Color.from_hsv(randf(), randf_range(0.35, 0.95), randf_range(0.45, 0.98))
	mine = Vector3(randf(), 0.5, 0.6)
	_timer = 7.0 - level if level >= 1 else 999.0
	UiKit.clear(_box)
	_box.add_child(UiKit.label("«%s»" % BRIEFS.pick_random(), 24, UiKit.TEAL))
	_a = ColorRect.new()
	_b = ColorRect.new()
	_hide = UiKit.label("Memoria...", 26, UiKit.CREAM, false)
	_hide.position = Vector2(20, 60)
	_hide.visible = false
	_a.add_child(_hide)
	for r: ColorRect in [_a, _b]:
		r.custom_minimum_size = Vector2(0, 150)
		r.size_flags_horizontal = SIZE_EXPAND_FILL
	_a.color = target
	_box.add_child(UiKit.hbox([UiKit.vbox([UiKit.label("Muestra", 19), _a], 4), UiKit.vbox([UiKit.label("Tu mezcla", 19), _b], 4)], 0))
	for k in 3:
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = 1
		s.step = 0.005
		s.value = mine[k]
		s.size_flags_horizontal = SIZE_EXPAND_FILL
		s.custom_minimum_size.y = 48
		s.value_changed.connect(func(v: float) -> void:
			mine[k] = v
			_paint())
		var l := UiKit.label(["Tono", "Intensidad", "Brillo"][k], 21, UiKit.INK, false)
		l.custom_minimum_size.x = 130
		_box.add_child(UiKit.hbox([l, s]))
	_box.add_child(UiKit.button("Entregar", _submit, "primary"))
	_paint()

func _paint() -> void: _b.color = Color.from_hsv(minf(mine.x, 0.999), mine.y, mine.z)

func step(d: float) -> void:
	_timer -= d
	if _timer <= 0 and is_instance_valid(_a) and not _hide.visible:
		_hide.visible = true
		_a.color = Color("6b6478")

static func similarity(a: Color, b: Color) -> float:
	var d := Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
	return clampf(1.08 - d * 2.0, 0.0, 1.0)

func _submit() -> void:
	if not running: return
	running = false
	var s := similarity(target, _b.color)
	points += s
	score = points / rounds
	_hide.visible = false
	_a.color = target
	if s > 0.6: good()
	else: wrong()
	_box.add_child(UiKit.label("Coincidencia: %d%%" % int(s * 100), 24, UiKit.GOOD if s > 0.6 else UiKit.BAD))
	await get_tree().create_timer(1.3).timeout
	running = true
	_next()
