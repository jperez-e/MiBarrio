extends Minigame
## Evaluación por preguntas de la asignatura. El conocimiento acumulado otorga pistas.

var bank: Array = []
var cur := 0
var right := 0
var hints := 0
var _box: VBoxContainer
var _shown: Array = []

func background() -> Color: return Color("4a3a2c")
func help() -> String: return "Responde con calma. Tu conocimiento te da pistas que eliminan dos opciones incorrectas."

func begin() -> void:
	var s: String = opts.get("subject", "")
	bank = Content.questions.get(s, []).duplicate()
	if bank.size() < 5:
		var g: Array = Content.questions.general.duplicate()
		g.shuffle()
		bank.append_array(g.slice(0, 5 - bank.size()))
	bank.shuffle()
	bank = bank.slice(0, 5)
	hints = clampi(int(Sim.vitals.get_stat("conocimiento") / 40.0), 0, 3)
	set_time(120.0)
	_box = UiKit.vbox([], 12)
	var c := UiKit.card(_box, UiKit.CREAM, 22)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	area.add_child(c)
	_next()

func _next() -> void:
	if cur >= bank.size():
		finish(right / float(bank.size()))
		return
	_shown = bank[cur][1].duplicate()
	_shown.shuffle()
	cur += 1
	set_info("Pregunta %d/%d" % [cur, bank.size()])
	_show()

func _show() -> void:
	UiKit.clear(_box)
	var q: Array = bank[cur - 1]
	_box.add_child(UiKit.label(q[0], 27, UiKit.TEAL))
	for o: String in _shown:
		var b := UiKit.button(o, _answer.bind(o))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_box.add_child(b)
	if hints > 0 and _shown.size() > 2: _box.add_child(UiKit.button("Usar pista (%d)" % hints, func() -> void:
		hints -= 1
		var bad := _shown.filter(func(o: String) -> bool: return o != q[1][0])
		bad.shuffle()
		for i in 2: _shown.erase(bad[i])
		_show(), "gold"))

func _answer(o: String) -> void:
	if not running: return
	running = false
	var ok: String = bank[cur - 1][1][0]
	if o == ok:
		right += 1
		good()
	else:
		wrong()
		_box.add_child(UiKit.label("La respuesta era: " + ok, 22, UiKit.BAD))
	score = right / float(bank.size())
	await get_tree().create_timer(0.5 if o == ok else 1.8).timeout
	running = true
	_next()
