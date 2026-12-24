class_name Conversation
extends Control
## Caja de diálogo con retrato. Lee data/dialogues.json y aplica condiciones y consecuencias con Rules.

signal closed
signal wants(what: String) ## "gift", "hang"
var npc := ""
var _name: Label
var _role: Label
var _text: Label
var _face: TextureRect
var _opts: VBoxContainer
var _tw: Tween
var _queue: Array = []
var _after := Callable()
var _next: Button

func _init(id := "") -> void:
	npc = id

func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(UiKit.CREAM, 20, 4, UiKit.DEEP, 16))
	var s := UiKit.safe(self)
	p.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	p.offset_left = 30 + s.x
	p.offset_right = -30 - s.z
	p.offset_top = -330
	p.offset_bottom = -18 - s.w
	add_child(p)
	_face = UiKit.tex(null, 170)
	_name = UiKit.label("", 26, UiKit.CORAL)
	_role = UiKit.label("", 17, UiKit.MUTED)
	_text = UiKit.label("", 25)
	_text.size_flags_vertical = SIZE_EXPAND_FILL
	var mid := UiKit.vbox([_name, _role, _text], 4)
	mid.size_flags_stretch_ratio = 1.25
	_opts = UiKit.vbox([], 8)
	_opts.alignment = BoxContainer.ALIGNMENT_CENTER
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = SIZE_EXPAND_FILL
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	_opts.size_flags_vertical = SIZE_EXPAND_FILL
	sc.add_child(_opts)
	p.add_child(UiKit.hbox([_face, mid, sc], 18))
	if npc: _open()

func _open() -> void:
	var d: Dictionary = Content.npcs[npc]
	_name.text = d.name
	Sim.relations.chat(npc)
	_header()
	var greet := "..."
	for g: Dictionary in Content.dialogues[npc].greet:
		if Rules.check(g.get("if", {})):
			greet = g.t
			break
	say(greet)
	menu()

func _header() -> void:
	_role.text = "%s  ·  %s (%d)" % [Content.npcs[npc].role, Sim.relations.tier(npc), Sim.relations.level(npc)]

static func expand(t: String) -> String:
	var job := "eso" if Sim.jobs.current == "" else str(Sim.jobs.def().place)
	return t.replace("{n}", Sim.vitals.name).replace("{deuda}", Sim.economy.fmt(Sim.economy.debt)).replace("{empleo}", job)

func say(t: String, mood := "") -> void:
	_face.texture = PortraitPainter.texture(Content.npcs[npc].look, mood)
	_text.text = expand(t)
	_text.visible_ratio = 0.0
	if _tw: _tw.kill()
	_tw = create_tween()
	_tw.tween_property(_text, "visible_ratio", 1.0, minf(1.6, _text.text.length() * 0.016))

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if _tw: _tw.kill()
		_text.visible_ratio = 1.0

func options(list: Array) -> void:
	UiKit.clear(_opts)
	for o: Dictionary in list:
		var b := UiKit.button(o.t, o.cb, o.get("kind", ""), o.get("icon", ""))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		_opts.add_child(b)

func menu() -> void:
	_header()
	var list: Array = []
	for t: Dictionary in Content.dialogues[npc].get("topics", []):
		if not Sim.has_flag("t_" + t.id) and Rules.check(t.get("if", {})):
			list.append({"t": t.label, "cb": topic.bind(t), "kind": "gold"})
	if npc == "mercedes" and Sim.quests.is_active("s_flores") and Rules.check({"item": {"arroz": 3, "habichuelas": 2}}):
		list.append({"t": "Aquí están los ingredientes", "kind": "gold", "cb": func() -> void:
			Rules.apply({"item": {"arroz": -3, "habichuelas": -2}, "flag": "entrega_mercedes"})
			say("¡Eso es! Con esto come medio barrio. Toma, llévate un sancocho del bueno.", "feliz")
			menu()})
	list.append({"t": "Conversar", "cb": chat})
	list.append({"t": "Dar un regalo", "cb": func() -> void: wants.emit("gift"), "kind": "ghost"})
	if Sim.relations.level(npc) >= 20: list.append({"t": "Pasar un rato (90 min)", "cb": func() -> void: wants.emit("hang"), "kind": "ghost"})
	if Sim.relations.partner == npc: list.append({"t": "Tenemos que hablar...", "cb": breakup, "kind": "ghost"})
	list.append({"t": "Hasta luego", "cb": close, "kind": "primary"})
	options(list)

func chat() -> void:
	var pool: Array = Content.dialogues[npc].chat.filter(func(c: Dictionary) -> bool: return Rules.check(c.get("if", {})))
	var fresh := pool.filter(func(c: Dictionary) -> bool: return not _seen.has(c.t))
	if fresh.is_empty():
		_seen.clear()
		fresh = pool
	var c: Dictionary = fresh.pick_random()
	_seen[c.t] = true
	Sim.advance(10, "idle")
	say(c.t)
	if c.has("r"):
		options(c.r.map(func(r: Dictionary) -> Dictionary: return {"t": r.t, "cb": func() -> void:
			Rules.apply(r.get("do", {}))
			say(r.a, "feliz" if r.get("do", {}).get("rel", {}).get(npc, 0) > 0 else "")
			menu()}))
	else: menu()

static var _seen := {}

func topic(t: Dictionary) -> void:
	_queue = t.say.duplicate()
	_after = func() -> void:
		options(t.choices.map(func(c: Dictionary) -> Dictionary:
			if not Rules.check(c.get("if", {})):
				return {"t": c.t + "  (no cumples el requisito)", "cb": func() -> void: pass, "kind": "ghost"}
			return {"t": c.t, "cb": func() -> void:
				if not c.get("repeat", false):
					Sim.set_flag("t_" + t.id)
					Sim.relations.note(npc, c.t)
					Sim.count("decisiones")
				Rules.apply(c.get("do", {}), t.label)
				say(c.a, "triste" if c.get("do", {}).get("rel", {}).get(npc, 0) < 0 else "feliz")
				menu()}))
	_advance()

func _advance() -> void:
	say(_queue.pop_front())
	if _queue.is_empty(): _after.call()
	else: options([{"t": "Continuar", "cb": _advance}])

func breakup() -> void:
	say("¿Pasó algo? Dime la verdad.", "triste")
	options([{"t": "Creo que es mejor terminar", "cb": func() -> void:
		Sim.relations.set_partner("")
		Sim.vitals.add_stat("bienestar", -12)
		say("...Entiendo. Gracias por decírmelo de frente.", "triste")
		menu()}, {"t": "Nada. Solo quería verte", "cb": func() -> void:
		Sim.relations.change(npc, 1)
		say("Me asustaste. Ven acá.", "feliz")
		menu()}])

func react(t: String, mood := "feliz") -> void:
	say(t, mood)
	menu()

func close() -> void:
	closed.emit()
	queue_free()

func back() -> void:
	close()
