extends Minigame
## Diagnóstico por eliminación: cada prueba revisa un grupo de piezas. Deduce la dañada y reemplázala.

const SKINS := {
	"pc": {"n": "computadora", "parts": ["Fuente", "Memoria RAM", "Disco", "Tarjeta madre", "Procesador", "Pantalla", "Ventilador", "Teclado"],
		"tests": ["Medir voltaje", "Prueba de arranque", "Leer sector", "Prueba de estrés", "Prueba visual", "Escuchar ruidos"], "bg": "2b3f63"},
	"celular": {"n": "celular", "parts": ["Batería", "Pantalla", "Puerto de carga", "Bocina", "Micrófono", "Cámara", "Antena", "Botones"],
		"tests": ["Medir carga", "Llamada de prueba", "Prueba táctil", "Escanear señal", "Prueba de fotos", "Revisar humedad"], "bg": "3d3463"},
	"motor": {"n": "vehículo", "parts": ["Bujías", "Batería", "Correa", "Filtro de aire", "Frenos", "Radiador", "Bomba de gasolina", "Alternador"],
		"tests": ["Encender el motor", "Medir corriente", "Escuchar en marcha", "Prueba de ruta", "Revisar temperatura", "Oler y mirar"], "bg": "4a4038"}}
const SYMPTOMS := ["«Se apagó de momento.»", "«Hace un ruidito raro.»", "«Ayer estaba bien, lo juro.»", "«Mi primo lo intentó arreglar.»", "«A veces sirve, a veces no.»", "«Lo necesito para hoy.»"]
var skin := {}
var parts: Array = []
var tests: Array = [] ## {name, set, used, bad}
var faulty := 0
var cleared := {}
var suspects := {}
var rounds := 3
var cur := 0
var points := 0.0
var used := 0
var fails := 0
var _box: HBoxContainer
var _note := ""

func background() -> Color: return Color(SKINS[kind].bg)

func help() -> String:
	return "Cada prueba revisa varias piezas a la vez. Si sale NORMAL, esas piezas están sanas. Si sale FALLA, la pieza dañada está en ese grupo. Con menos pruebas y sin reemplazos equivocados ganas más."

func begin() -> void:
	skin = SKINS[kind]
	rounds = int(opts.get("rounds", 3))
	_box = UiKit.hbox([], 18)
	_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	area.add_child(_box)
	_next()

func _next() -> void:
	cur += 1
	if cur > rounds:
		finish(points / rounds)
		return
	set_info("Equipo %d/%d" % [cur, rounds])
	var n := 5 + level
	parts = skin.parts.slice(0, n)
	faulty = randi() % n
	cleared = {}
	suspects = {}
	used = 0
	fails = 0
	_note = SYMPTOMS.pick_random()
	tests = _make_tests(n)
	_draw_ui()

## Las pruebas siempre permiten aislar cualquier pieza.
func _make_tests(n: int) -> Array:
	var count := mini(6, 4 + level / 2)
	for attempt in 300:
		var sets: Array = []
		for t in count:
			var s: Array = range(n)
			s.shuffle()
			sets.append(s.slice(0, clampi(2 + randi() % 2 + int(n > 6), 2, n - 2)))
		var sig := {}
		for p in n:
			var k := ""
			for s: Array in sets: k += "1" if p in s else "0"
			sig[k] = true
		if sig.size() == n:
			var names: Array = skin.tests.duplicate()
			names.shuffle()
			var out: Array = []
			for i in count: out.append({"name": names[i], "set": sets[i], "used": false, "bad": false})
			return out
	var out: Array = []
	for i in mini(count, n): out.append({"name": skin.tests[i], "set": [i], "used": false, "bad": false})
	return out

func _draw_ui() -> void:
	UiKit.clear(_box)
	var lv := UiKit.vbox([UiKit.label("Cliente: " + _note, 20), UiKit.label("Pruebas disponibles", 19, UiKit.CORAL)], 8)
	for t: Dictionary in tests:
		var names := PackedStringArray()
		for p: int in t.set: names.append(parts[p])
		var txt: String = t.name + ": " + ", ".join(names)
		if t.used: txt += "  →  " + ("FALLA" if t.bad else "NORMAL")
		var b := UiKit.small(UiKit.button(txt, func() -> void: _test(t), ("bad" if t.bad else "good") if t.used else ""))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		lv.add_child(b)
	var rv := UiKit.vbox([UiKit.label("Piezas: toca para reemplazar", 19, UiKit.CORAL)], 8)
	var g := UiKit.grid(2, 10)
	for i in parts.size():
		var st := ""
		var k := ""
		if cleared.has(i):
			st = "\nsana"
			k = "ghost"
		elif suspects.has(i) and level < 3:
			st = "\nsospechosa"
			k = "gold"
		var b := UiKit.button(parts[i] + st, _replace.bind(i), k)
		b.custom_minimum_size = Vector2(150, 84)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		g.add_child(b)
	rv.add_child(g)
	for v: Control in [lv, rv]:
		var c := UiKit.card(v, UiKit.CREAM, 16)
		c.size_flags_vertical = SIZE_EXPAND_FILL
		_box.add_child(c)

func _test(t: Dictionary) -> void:
	if t.used or not running: return
	t.used = true
	used += 1
	t.bad = faulty in t.set
	Audio.play("teclado", -6.0)
	for i in parts.size():
		if t.bad and not i in t.set: cleared[i] = true
		if not t.bad and i in t.set: cleared[i] = true
	suspects = {}
	for i in parts.size():
		if not cleared.has(i): suspects[i] = true
	_draw_ui()

func _replace(i: int) -> void:
	if not running: return
	if i == faulty:
		good()
		points += clampf(1.0 - 0.09 * maxi(0, used - 2) - 0.34 * fails - (0.35 if used == 0 else 0.0), 0.15, 1.0)
		score = points / rounds
		running = false
		UiKit.clear(_box)
		var l := UiKit.label("¡Era %s! El equipo funciona de nuevo." % str(parts[i]).to_lower(), 30, UiKit.GOOD)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_box.add_child(UiKit.card(l, UiKit.CREAM, 40))
		await get_tree().create_timer(1.2).timeout
		running = true
		_next()
	else:
		wrong()
		fails += 1
		cleared[i] = true
		suspects.erase(i)
		_note = "«Cambiaste %s y sigue igual...»" % str(parts[i]).to_lower()
		_draw_ui()
