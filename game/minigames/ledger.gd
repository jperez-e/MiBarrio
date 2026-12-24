extends Minigame
## Cuadre: encuentra el renglón que no cuadra y corrige su valor.

var rounds := 4
var cur := 0
var points := 0.0
var lines: Array = []
var bad := 0
var phase := "find"
var miss := 0
var _box: VBoxContainer

func background() -> Color: return Color("24504a")
func help() -> String: return "Una de las líneas de la factura está mal calculada (cantidad × precio). Encuéntrala y elige el monto correcto antes de que se acabe el tiempo."

func begin() -> void:
	set_time(115.0 - level * 10.0 + Sim.vitals.skill("contabilidad") * 0.4)
	_box = UiKit.vbox([], 10)
	_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	area.add_child(UiKit.card(_box, UiKit.CREAM, 18))
	area.get_child(0).set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_next()

func _next() -> void:
	if cur >= rounds:
		finish(points / rounds)
		return
	cur += 1
	set_info("Factura %d/%d" % [cur, rounds])
	phase = "find"
	miss = 0
	lines = []
	var ids: Array = Content.items.keys()
	ids.shuffle()
	var n := 4 + mini(2, level)
	bad = randi() % n
	for i in n:
		var c := randi_range(2, 6 + level * 3)
		var p: int = [10, 15, 20, 25, 35, 45, 50, 60, 75, 120][randi() % (6 + mini(4, level * 2))] + (randi() % 5 if level >= 2 else 0)
		var t := c * p
		var shown := t
		if i == bad: shown = t + [p, -p, 10, -10, 100].pick_random()
		lines.append({"n": Content.items[ids[i]].name, "c": c, "p": p, "t": t, "s": shown})
	_show()

func _show(note := "") -> void:
	UiKit.clear(_box)
	_box.add_child(UiKit.label(note if note else ("Toca el renglón que no cuadra" if phase == "find" else "¿Cuál es el monto correcto?"), 23, UiKit.BAD if note else UiKit.TEAL))
	if phase == "find":
		for i in lines.size():
			var l: Dictionary = lines[i]
			var b := UiKit.button("%s:   %d × %s   =   %s" % [l.n, l.c, Sim.economy.fmt(l.p), Sim.economy.fmt(l.s)], _pick.bind(i), "ghost")
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_box.add_child(b)
	else:
		var l: Dictionary = lines[bad]
		_box.add_child(UiKit.label("%s:  %d × %s" % [l.n, l.c, Sim.economy.fmt(l.p)], 30))
		var o: Array = [l.t]
		while o.size() < 4:
			var v: int = l.t + [l.p, -l.p, 10, -10, 5, 20, -20, 100].pick_random()
			if v > 0 and not v in o: o.append(v)
		o.shuffle()
		for v: int in o: _box.add_child(UiKit.button(Sim.economy.fmt(v), _fix.bind(v)))

func _pick(i: int) -> void:
	if i == bad:
		good()
		phase = "fix"
		_show()
	else:
		wrong()
		miss += 1
		_show("Ese renglón está correcto. Revisa otro.")

func _fix(v: int) -> void:
	if v == lines[bad].t:
		good()
		points += maxf(0.2, 1.0 - miss * 0.3)
	else:
		wrong()
		points += 0.2
	score = points / rounds
	_next()
