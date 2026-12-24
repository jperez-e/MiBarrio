extends Minigame
## Despacho: arma el pedido y da la devuelta. En modo caja, la devuelta se compone con billetes y monedas.

const POOLS := {
	"despacho": ["agua", "cafe", "pan_agua", "mango", "refresco", "jugo", "empanada", "platano", "salami", "arroz", "habichuelas", "pollo"],
	"caja": ["agua", "pan_agua", "mango", "platano", "salami", "arroz", "habichuelas", "vitaminas", "flores"],
	"vendedor": ["audifonos", "abanico", "lampara", "radio", "planta", "tv", "computadora", "libro", "estante"]}
const CASH := [500, 200, 100, 50, 25, 10, 5, 1]
var pool: Array = []
var order := {}
var bag := {}
var paid := 0
var total := 0
var change := 0
var given := 0
var client := 0
var clients := 4
var points := 0.0
var patience := 1.0
var phase := "order"
var _left: VBoxContainer
var _right: VBoxContainer
var _face: Dictionary
var _pb: ProgressBar

func background() -> Color: return Color("7a4a2c")

func help() -> String:
	if kind == "caja": return "Escanea los artículos del cliente tocándolos en el estante y luego arma la devuelta exacta con billetes y monedas."
	return "Mira lo que pide cada cliente y toca los productos para llenar la funda. Luego elige la devuelta correcta. Si tardas mucho o te equivocas, pierdes puntos."

func begin() -> void:
	clients = 3 + level
	pool = POOLS["vendedor" if opts.get("job") == "vendedor" else kind].duplicate()
	var row := UiKit.hbox([], 18)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	area.add_child(row)
	_left = UiKit.vbox([], 10)
	_right = UiKit.vbox([], 10)
	_right.size_flags_stretch_ratio = 1.4
	for c: Control in [_left, _right]:
		var k := UiKit.card(c, UiKit.CREAM, 16)
		k.size_flags_vertical = SIZE_EXPAND_FILL
		k.size_flags_stretch_ratio = c.size_flags_stretch_ratio
		row.add_child(k)
	_next()

func price(id: String) -> int: return int(Content.items[id].price)

func _next() -> void:
	client += 1
	if client > clients:
		finish(points / clients)
		return
	set_info("Cliente %d/%d" % [client, clients])
	phase = "order"
	patience = 1.0
	order = {}
	bag = {}
	given = 0
	var kinds := mini(2 + level / 2 + randi() % 2, 4)
	var p := pool.duplicate()
	p.shuffle()
	for i in kinds: order[p[i]] = 1 + randi() % (2 + level / 2)
	total = 0
	for id: String in order: total += price(id) * int(order[id])
	var unit := 50 if total < 400 else (100 if total < 1500 else 1000)
	paid = (total / unit + 1) * unit
	if level >= 2 and total < 900: paid = 1000
	change = paid - total
	_face = {"skin": randi() % 6, "hair": CharPainter.STYLES.pick_random(), "hair_color": randi() % 5, "shirt": randi() % 10, "glasses": randf() < 0.3, "beard": randf() < 0.2}
	_draw_all()

func step(d: float) -> void:
	if phase == "wait": return
	patience = maxf(0.0, patience - d / (34.0 - level * 4.0))
	if is_instance_valid(_pb):
		_pb.value = patience
		(_pb.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = UiKit.stat_color("", patience * 100)

func _draw_all() -> void:
	UiKit.clear(_left)
	UiKit.clear(_right)
	_pb = UiKit.bar(patience, 1.0, UiKit.GOOD, 16)
	_left.add_child(UiKit.hbox([UiKit.tex(PortraitPainter.texture(_face, "" if patience > 0.4 else "triste"), 118), UiKit.vbox([UiKit.label("«%s»" % ["Dame ahí, por favor:", "Ponme esto:", "Rapidito, que voy tarde:", "Buenas, necesito:"][client % 4], 20), _pb], 6)]))
	for id: String in order:
		var n := int(bag.get(id, 0))
		var ok := n == int(order[id])
		_left.add_child(UiKit.hbox([UiKit.tex(ArtDB.item_icon(id), 44), UiKit.label("%s ×%d" % [Content.item_name(id), order[id]], 21, UiKit.GOOD if ok else UiKit.INK), UiKit.label("%s c/u" % Sim.economy.fmt(price(id)), 17, UiKit.MUTED, false)], 8))
	if phase == "order":
		var g := UiKit.grid(4, 8)
		for id: String in pool:
			var b := UiKit.button(Content.item_name(id).get_slice(" ", 0) + (" ×%d" % bag[id] if bag.has(id) else ""), _add.bind(id), "gold" if bag.has(id) else "ghost", id)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.add_theme_constant_override("icon_max_width", 54)
			b.add_theme_font_size_override("font_size", UiKit.fs(17))
			b.clip_text = true
			b.custom_minimum_size = Vector2(110, 112)
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			g.add_child(b)
		_right.add_child(g)
		_right.add_child(UiKit.hbox([UiKit.button("Vaciar funda", func() -> void:
			bag = {}
			_draw_all(), "ghost"), UiKit.button("Entregar pedido", _deliver, "primary")]))
	else:
		_right.add_child(UiKit.label("Total: %s     Paga con: %s" % [Sim.economy.fmt(total), Sim.economy.fmt(paid)], 27, UiKit.TEAL))
		if kind == "caja":
			_right.add_child(UiKit.label("Devuelta armada: %s" % Sim.economy.fmt(given), 26, UiKit.CORAL))
			var g := UiKit.grid(4, 8)
			for c: int in CASH:
				var b := UiKit.button(str(c), func() -> void:
					given += c
					Audio.play("moneda", -10.0)
					_draw_all(), "good" if c >= 50 else "gold")
				b.custom_minimum_size = Vector2(110, 84)
				b.size_flags_horizontal = SIZE_EXPAND_FILL
				g.add_child(b)
			_right.add_child(g)
			_right.add_child(UiKit.hbox([UiKit.button("Empezar de cero", func() -> void:
				given = 0
				_draw_all(), "ghost"), UiKit.button("Dar devuelta", func() -> void: _change(given), "primary")]))
		else:
			_right.add_child(UiKit.label("¿Cuánto le devuelves?", 23))
			for v: int in _choices: _right.add_child(UiKit.button(Sim.economy.fmt(v), _change.bind(v)))

var _choices: Array = []

func _add(id: String) -> void:
	bag[id] = int(bag.get(id, 0)) + 1
	Audio.play("clic", -6.0)
	_draw_all()

func _deliver() -> void:
	if bag.hash() != order.hash() and not _same():
		wrong()
		patience = maxf(0.0, patience - 0.25)
		bag = {}
		_draw_all()
		_left.add_child(UiKit.label("«Eso no fue lo que pedí.»", 20, UiKit.BAD))
		return
	good()
	phase = "pay"
	_choices = [change]
	while _choices.size() < 3 + int(level > 1):
		var v: int = change + [-100, -50, -10, 10, 25, 50, 100, -25, 5, -5].pick_random()
		if v > 0 and not v in _choices: _choices.append(v)
	_choices.shuffle()
	_draw_all()

func _same() -> bool:
	if bag.size() != order.size(): return false
	for id: String in order:
		if int(bag.get(id, 0)) != int(order[id]): return false
	return true

func _change(v: int) -> void:
	if phase == "wait": return
	phase = "wait"
	if v == change:
		good()
		points += 0.55 + 0.45 * minf(1.0, patience * 1.6)
	else:
		wrong()
		points += 0.25
	score = points / clients
	UiKit.clear(_right)
	_right.add_child(UiKit.label("«¡Cabal! Gracias.»" if v == change else "«Revisa eso... eran %s.»" % Sim.economy.fmt(change), 28, UiKit.GOOD if v == change else UiKit.BAD))
	await get_tree().create_timer(1.1).timeout
	if running: _next()
