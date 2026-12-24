class_name Game
extends Node2D
## Orquesta la partida: mapa activo, cámara, interfaz, transiciones y ventanas.

const ZOOM_OUT := 3.0
const ZOOM_IN := 3.4
var map: MapView
var crowd: Crowd
var player: PlayerActor
var sky: DaySky
var cam: Camera2D
var hud: Hud
var ui: CanvasLayer
var fx: CanvasLayer
var rain: CPUParticles2D
var marker: Node2D
var actions: Interactions
var delivery: DeliveryRun
var stack: Array[Control] = []
var target := {} ## lo que se puede accionar ahora
var busy := false
var _pending := {} ## acción al llegar caminando
var _autosave := 0.0
var _bottles: Array = []
var _sky_t := 0.0
var _hint: Label
var _decor: Node
var trail: Trail
var guide := {} ## paso actual del objetivo (ver Guide)
var hop := {} ## tramo dentro de este mapa
var guided := false ## el personaje camina solo hacia el objetivo
var _guide_t := 0.0

func _ready() -> void:
	Guide.game = self
	if not Sim.active: # permite ejecutar la escena directamente durante el desarrollo
		Sim.new_game({})
	sky = DaySky.new()
	add_child(sky)
	cam = Camera2D.new()
	cam.zoom = Vector2(ZOOM_OUT, ZOOM_OUT)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 7.0
	add_child(cam)
	fx = CanvasLayer.new()
	fx.layer = 5
	add_child(fx)
	rain = CPUParticles2D.new()
	rain.emitting = false
	rain.lifetime = 0.8
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.direction = Vector2(-0.18, 1)
	rain.spread = 2
	rain.gravity = Vector2.ZERO
	rain.initial_velocity_min = 1000
	rain.initial_velocity_max = 1200
	rain.color = Color(0.75, 0.86, 1, 0.5)
	rain.angle_min = 10
	rain.angle_max = 10
	var drop := Image.create_empty(2, 22, false, Image.FORMAT_RGBA8)
	drop.fill(Color.WHITE)
	rain.texture = ImageTexture.create_from_image(drop)
	fx.add_child(rain)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	hud = Hud.new()
	ui.add_child(hud)
	hud.controls.tapped.connect(_tap)
	hud.action_pressed.connect(act)
	hud.phone_pressed.connect(open_phone)
	hud.character_pressed.connect(func() -> void: open(CharacterPanel.new()))
	hud.pause_pressed.connect(open_pause)
	hud.vehicle_pressed.connect(open_vehicles)
	hud.guide_pressed.connect(guide_me)
	Bus.quests_changed.connect(func() -> void: _guide_t = 0.0)
	actions = Interactions.new()
	actions.game = self
	add_child(actions)
	marker = GoalMarker.new()
	marker.game = self
	var over := CanvasLayer.new() # fuera del tinte nocturno
	over.layer = 1
	over.follow_viewport_enabled = true
	add_child(over)
	over.add_child(marker)
	Bus.hour_passed.connect(_hour)
	Bus.time_jumped.connect(_time_jump)
	Bus.weather_changed.connect(_weather)
	Bus.power_changed.connect(func(on: bool) -> void:
		hud.toast("¡Llegó la luz!" if on else "Se fue la luz", "good" if on else "bad")
		_weather())
	Bus.home_changed.connect(func() -> void: if map and map.def.has("home"): map.refresh_dynamic())
	Bus.business_changed.connect(func() -> void: if map and map.def.has("local"): map.refresh_dynamic())
	Settings.apply()
	load_map(Sim.location.map, Vector2(Sim.location.x, Sim.location.y))
	if Sim.counter("intro") == 0: _intro()

func _intro() -> void:
	Sim.count("intro")
	Sim.quests.news = {"done": [], "fresh": []}
	var how := "Desliza el pulgar en la mitad izquierda para caminar, o toca un lugar para ir hasta él. El botón rojo aparece cuando hay algo que hacer." if DisplayServer.is_touchscreen_available() else "Camina con WASD o las flechas, o haz clic en un lugar. Pulsa E para interactuar, T para el teléfono, I para tu mochila y Escape para pausar."
	open(InfoPanel.new("Lunes, 7:30 de la mañana", "Tienes 18 años, %s en el bolsillo y toda una vida por delante. Mami ya está en la cocina y el barrio se está despertando.\n\nNo hay una forma correcta de vivirla: puedes trabajar, estudiar, emprender, cuidar a tu gente... o todo a la vez.\n\n%s\n\nArriba a la derecha verás tu misión, cómo cumplirla y un botón para que te lleve. El camino dorado marca la ruta." % [Sim.economy.fmt(Sim.economy.cash), how], [], "ui_casa", 860))

# --- mapas ---------------------------------------------------------------------

func load_map(id: String, at := Vector2(-1, -1)) -> void:
	if map:
		map.queue_free()
		crowd.queue_free()
	_bottles.clear()
	target = {}
	_pending = {}
	map = MapView.new()
	add_child(map)
	move_child(map, 0)
	map.build(id)
	trail = Trail.new()
	map.add_child(trail)
	map.move_child(trail, map.entities.get_index())
	hop = {}
	_guide_t = 0.0
	if at.x < 0: at = map.spawn_point()
	if not map.free_at(at):
		var f := map.nearest_free(Vector2i(at.floor()))
		at = Vector2(f) + Vector2(0.5, 0.5)
	player = PlayerActor.new()
	player.setup(map, at, Sim.vitals.look)
	map.entities.add_child(player)
	player.update_mount()
	player.arrived.connect(_arrived)
	Sim.location = {"map": id, "x": at.x, "y": at.y}
	crowd = Crowd.new()
	add_child(crowd)
	crowd.setup(map)
	cam.zoom = Vector2.ONE * (ZOOM_OUT if map.exterior or map.w + map.h > 18 else ZOOM_IN)
	cam.position = _cam_target()
	cam.reset_smoothing()
	_spawn_bottles()
	_label_locals()
	Sim.count_unique("lugares", id)
	Sim.quests.refresh()
	hud.update_all()
	Diag.set_scene("mapa:" + id)
	_weather()

func go(id: String, at := Vector2(-1, -1)) -> void:
	if busy: return
	busy = true
	Audio.play("puerta", -6.0)
	await Flow.fade(1.0, 0.16)
	load_map(id, at)
	Save.save_game()
	await Flow.fade(0.0, 0.2)
	busy = false

func leave_interior() -> void:
	var o: Array = map.def.out
	go(o[0], Vector2(o[1] + 0.5, o[2] + 0.5))

func _cam_target() -> Vector2:
	if map.exterior: return Iso.to_px(player.cell) - Vector2(0, 14)
	var c := Iso.to_px(Vector2(map.w, map.h) / 2.0) - Vector2(0, 26)
	return c.lerp(Iso.to_px(player.cell), 0.45 if map.w + map.h > 18 else 0.2)

func _label_locals() -> void:
	for b: Dictionary in map.doors:
		if not b.has("local"): continue
		var biz: Dictionary = Sim.business.at(b.local)
		var l := Label.new()
		l.text = (biz.name if biz else "SE ALQUILA").to_upper()
		l.add_theme_font_size_override("font_size", 28)
		l.add_theme_color_override("font_color", Color("7a3a24") if biz else Color("c23b32"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(400, 40)
		l.scale = Vector2(0.2, 0.2)
		l.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		l.z_index = 2
		# inclinación de la fachada: sigue la pendiente isométrica 2:1
		var at := Iso.to_px(Vector2(b.x + b.w / 2.0, b.y + b.d)) + Vector2(0, -36)
		var t := Transform2D(Vector2(0.2, 0.1), Vector2(0, 0.2), at - Vector2(40, 20) - Vector2(0, 4))
		var holder := Node2D.new()
		holder.transform = t
		holder.z_index = 2
		l.scale = Vector2.ONE
		holder.add_child(l)
		map.add_child(holder)

func _spawn_bottles() -> void:
	var day := int(Sim.flags.get("botellas_dia", 0))
	if day != Sim.clock.day:
		Sim.flags["botellas_dia"] = Sim.clock.day
		Sim.flags["botellas_hoy"] = []
	for i in map.def.get("bottles", []).size():
		if not bottle_there(map.id, i): continue
		var key := "%s%d" % [map.id, i]
		var p: Array = map.def.bottles[i]
		var at := Vector2(p[0] + 0.5, p[1] + 0.5)
		if not map.free_at(at): continue
		var s := Sprite2D.new()
		s.texture = ArtDB.icon("botella")
		s.scale = Vector2(0.1, 0.1)
		s.position = Iso.to_px(at)
		s.offset = Vector2(0, -36)
		map.entities.add_child(s)
		_bottles.append({"node": s, "cell": at, "key": key})

static func bottle_there(m: String, i: int) -> bool:
	var taken: Array = Sim.flags.get("botellas_hoy", []) if int(Sim.flags.get("botellas_dia", 0)) == Sim.clock.day else []
	return not "%s%d" % [m, i] in taken and Painter.hash2(i + 7, Sim.clock.day) >= 0.35

static func bottles_left(m: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var l: Array = Content.maps[m].get("bottles", [])
	for i in l.size():
		if bottle_there(m, i): out.append(Vector2(l[i][0], l[i][1]))
	return out

# --- guía ------------------------------------------------------------------------

func _update_guide() -> void:
	guide = Guide.step(Sim.quests.tracked)
	hop = Guide.hop(guide.at, map) if guide.has("at") else {}
	if delivery:
		var t: Variant = delivery.target_cell()
		hop = {"kind": "final", "cell": t} if t != null else {}
	var way := map.path(player.cell, hop.cell) if not hop.is_empty() else PackedVector2Array()
	if way.size() > 1: way[0] = player.cell
	trail.set_route(way if Settings.get_v("guide") else PackedVector2Array())
	hud.set_guide(guide, way.size(), guided, hop.get("kind", ""))

## Botón del panel de misión: camina solo, o abre la aplicación que hace falta.
func guide_me() -> void:
	if not free_to_play() or delivery: return
	if guided:
		_stop_guide()
		return
	if guide.has("ui"):
		if guide.ui == "mochila": open(CharacterPanel.new("Mochila"))
		else: _phone_app(guide.ui)
		return
	if not hop.is_empty():
		guided = true
		player.route.clear()
		_guide_t = 0.0

func _stop_guide() -> void:
	guided = false
	player.route.clear()
	_guide_t = 0.0

func _walk_guided() -> void:
	if not guided or hop.is_empty(): return
	if hop.kind == "final" and (guide.has("npc") and target.get("type", "") == "npc" and target.ref.npc_id == guide.npc):
		_arrive()
		return
	if not player.route.is_empty(): return
	var c: Vector2 = hop.cell
	var near := Vector2(map.nearest_free(Vector2i(c.floor()))) + Vector2(0.5, 0.5)
	if player.cell.distance_to(near) > 0.3 and player.go_to(c) and player.route[player.route.size() - 1].distance_to(player.cell) > 0.3: return
	match hop.kind:
		"door":
			actions.enter(hop.ref)
			if not busy: guided = false # cerrado: la ventana explica el horario
		"travel":
			guided = false
			actions.run(hop.ref.act, hop.ref)
		"final": _arrive()

func _arrive() -> void:
	_stop_guide()
	hud.toast("Llegaste. Pulsa «%s»." % target.label if target.has("label") else "Llegaste.", "good")

func _show_news() -> void:
	var n: Dictionary = Sim.quests.news
	Sim.quests.news = {"done": [], "fresh": []}
	var c := QuestCard.new(n.done, n.fresh.filter(func(i: String) -> bool: return Sim.quests.is_active(i)))
	c.chosen.connect(func(id: String) -> void:
		Sim.quests.tracked = id
		Bus.quests_changed.emit())
	guided = false
	open(c)

# --- bucle -----------------------------------------------------------------------

func free_to_play() -> bool:
	return stack.is_empty() and not busy and _decor == null

func _process(delta: float) -> void:
	if map == null: return
	delta = minf(delta, 0.05)
	var free := free_to_play()
	Sim.running = free and delivery == null
	hud.controls.enabled = free
	hud.visible = stack.is_empty() and _decor == null
	if free:
		var dir: Vector2 = hud.controls.vector()
		if guided and dir.length() > 0.12: _stop_guide()
		player.tick(delta, dir)
		if player.moving: Sim.location = {"map": map.id, "x": player.cell.x, "y": player.cell.y}
		if not map.exterior and player.cell.y > map.h + 0.1:
			leave_interior()
			return
		_find_target()
		_guide_t -= delta
		if _guide_t <= 0.0:
			_guide_t = 0.4
			_update_guide()
		_walk_guided()
		if not free_to_play(): return
		if delivery: delivery.tick(delta)
		if Sim.collapsed: _collapse()
		elif delivery == null and not player.moving and not (Sim.quests.news.done.is_empty() and Sim.quests.news.fresh.is_empty()): _show_news()
		elif delivery == null and not Sim.events.queue.is_empty() and not player.moving: actions.show_event(Sim.events.pop())
		_autosave += delta
		if _autosave > 90.0:
			_autosave = 0.0
			Save.save_game()
	else:
		player.moving = false
		player.animate(delta)
	crowd.tick(delta if free else 0.0, player.cell)
	map.reveal(player.cell, delta)
	cam.position = _cam_target()
	_sky_t -= delta
	if _sky_t <= 0:
		_sky_t = 0.5
		sky.refresh(map)

func _find_target() -> void:
	var best := {}
	var d := 99.0
	for b: Dictionary in _bottles:
		var x: float = b.cell.distance_to(player.cell)
		if x < 0.9 and x < d:
			d = x
			best = {"type": "bottle", "ref": b, "label": "Recoger"}
	if delivery:
		var t := delivery.check(player.cell)
		if t:
			_set_target({"type": "deliver", "label": "Entregar"})
			return
	for b: Dictionary in map.doors:
		var x := Vector2(b.door[0] + 0.5, b.door[1] + 0.3).distance_to(player.cell)
		if x < 1.0 and x - 0.2 < d:
			d = x - 0.2
			best = {"type": "door", "ref": b, "label": "Entrar"}
	for s: Dictionary in map.spots:
		var r: Rect2 = s.rect
		var c := player.cell.clamp(r.position, r.end)
		var x := c.distance_to(player.cell)
		if x < 0.85 and x + 0.15 < d:
			d = x + 0.15
			best = {"type": "spot", "ref": s, "label": s.label}
	var n := crowd.nearest(player.cell)
	if n and n.cell.distance_to(player.cell) - 0.75 < d:
		d = n.cell.distance_to(player.cell) - 0.75
		best = {"type": "npc", "ref": n, "label": "Hablar"}
	if best.is_empty():
		var w := crowd.nearest_walker(player.cell)
		if w: best = {"type": "walker", "ref": w, "label": "Saludar"}
	_set_target(best)

func _set_target(t: Dictionary) -> void:
	target = t
	hud.set_action(t.get("label", ""))

func act() -> void:
	if not free_to_play() or target.is_empty(): return
	player.route.clear()
	var t := target
	match t.type:
		"bottle":
			_bottles.erase(t.ref)
			t.ref.node.queue_free()
			Sim.flags.botellas_hoy.append(t.ref.key)
			Sim.inventory.add("botella")
			Sim.count("botellas")
			Audio.play("moneda", -10.0)
			hud.toast("Botella recogida. El colmado te la compra.")
		"door": actions.enter(t.ref)
		"spot": actions.run(t.ref.act, t.ref)
		"npc": actions.talk(t.ref)
		"walker":
			t.ref.look_at_cell(player.cell)
			hud.toast("— " + Crowd.WALKER_LINES.pick_random())
			Sim.vitals.add_stat("social", 0.1)
			t.ref.go_to(crowd._walk_point())
		"deliver": delivery.deliver()

func _tap(screen: Vector2) -> void:
	if not free_to_play(): return
	var world := get_viewport().get_canvas_transform().affine_inverse() * screen
	# el viewport de la interfaz y el del mundo comparten el mismo estiramiento
	var c := Iso.to_cell(world)
	_pending = {}
	for id: String in crowd.npcs:
		var a: NpcActor = crowd.npcs[id]
		if is_instance_valid(a) and Rect2(a.position - Vector2(12, 36), Vector2(24, 40)).has_point(world):
			_pending = {"type": "npc", "cell": a.cell}
	if _pending.is_empty():
		for b: Dictionary in map.doors:
			var dp := Iso.to_px(Vector2(b.door[0] + 0.5, b.door[1]))
			if Rect2(dp - Vector2(14, 34), Vector2(28, 42)).has_point(world): _pending = {"type": "door", "cell": Vector2(b.door[0] + 0.5, b.door[1] + 0.4)}
	if _pending.is_empty():
		for s: Dictionary in map.spots:
			var r: Rect2 = s.rect
			if r.grow(0.1).has_point(c) or Rect2(Iso.to_px(r.get_center()) - Vector2(16, 26), Vector2(32, 34)).has_point(world): _pending = {"type": "spot", "cell": r.get_center()}
	guided = false
	var goal: Vector2 = _pending.get("cell", c)
	if not _pending.is_empty() and target.get("type", "") == _pending.type and goal.distance_to(player.cell) < 1.8:
		act()
		return
	if c.x < -1 or c.y < -1 or c.x > map.w + 1 or c.y > map.h + 1.5: return
	player.go_to(goal.clamp(Vector2.ZERO, Vector2(map.w - 0.01, map.h + 0.99)))

func _arrived() -> void:
	if _pending.is_empty(): return
	var want: String = _pending.type
	_pending = {}
	_find_target()
	if target.get("type", "") == want: act()

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo(): return
	var k: int = (e as InputEventKey).keycode
	if k == KEY_ESCAPE:
		go_back()
		return
	if not free_to_play(): return
	match k:
		KEY_E, KEY_SPACE, KEY_ENTER: act()
		KEY_T: open_phone()
		KEY_I: open(CharacterPanel.new("Mochila"))
		KEY_M: open(MapPanel.new())
		KEY_V: open_vehicles()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: go_back()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and hud: hud.controls.reset()

func go_back() -> void:
	if busy: return
	if not stack.is_empty():
		var top: Control = stack[stack.size() - 1]
		if top.has_method("back"): top.back()
	elif _decor == null: open_pause()

# --- ventanas ----------------------------------------------------------------------

func open(c: Control) -> Control:
	hud.controls.reset()
	stack.append(c)
	c.tree_exited.connect(func() -> void:
		stack.erase(c)
		if is_inside_tree() and hud: hud.update_all())
	ui.add_child(c)
	return c

func info(t: String, msg: String, opts: Array = [], ic := "") -> void:
	open(InfoPanel.new(t, msg, opts, ic))

func open_phone() -> void:
	if not free_to_play(): return
	var p := Phone.new()
	p.open_app.connect(_phone_app)
	open(p)

func _phone_app(a: String) -> void:
	match a:
		"mapa": open(MapPanel.new())
		"empleos": open(JobsPanel.new())
		"banco": open(BankPanel.new())
		"objetivos":
			var q := QuestPanel.new()
			q.guide.connect(func(id: String) -> void:
				Sim.quests.tracked = id
				Bus.quests_changed.emit()
				for w: Control in stack.duplicate(): w.queue_free()
				await get_tree().process_frame
				await get_tree().process_frame
				_update_guide()
				guide_me())
			open(q)
		"negocios": actions.open_business("")
		"vivienda": open(HousingPanel.new())
		"freelance": actions.freelance()
		"guardar": open_save()

func open_save() -> void:
	var s := SavesPanel.new("save")
	s.picked.connect(func(n: int) -> void:
		Save.slot = n
		hud.toast("Partida guardada" if Save.save_game(n) else "No se pudo guardar: " + Save.last_error, "good"))
	open(s)

func open_pause() -> void:
	if not free_to_play(): return
	open(InfoPanel.new("Pausa", "", [{"t": "Continuar", "kind": "primary"}, {"t": "Guardar partida", "cb": open_save}, {"t": "Configuración", "cb": open_settings},
		{"t": "Guardar y salir al menú", "kind": "ghost", "cb": func() -> void:
			Save.save_game()
			Flow.to_menu()}], "ui_ajustes", 560))

func open_settings() -> void:
	var s := SettingsPanel.new()
	s.diag.connect(func() -> void: open(DiagPanel.new()))
	open(s)

func open_vehicles() -> void:
	if not free_to_play() or not map.exterior: return
	var ids: Array = Sim.transport.owned.keys()
	if ids.size() == 1: _ride(ids[0])
	elif ids.size() > 1:
		var opts: Array = []
		for id: String in ids: opts.append({"t": "%s (%d%%)%s" % [Content.vehicles[id].name, int(Sim.transport.owned[id]), " — bajarse" if Sim.transport.riding == id else ""], "cb": _ride.bind(id)})
		opts.append({"t": "Cancelar", "kind": "ghost"})
		info("Tus vehículos", "", opts, "ui_bici")

func _ride(id: String) -> void:
	var r: String = Sim.transport.toggle(id)
	if r: hud.toast(r, "bad")
	else: Audio.play("motor" if id != "bicicleta" else "clic", -6.0)

func start_decorating() -> void:
	_decor = Decorator.new()
	_decor.game = self
	add_child(_decor)
	_decor.tree_exited.connect(func() -> void: _decor = null)

# --- tiempo -----------------------------------------------------------------------

func _hour(_h: int) -> void:
	if crowd and stack.is_empty() and not busy: crowd.place_npcs(false)
	if Sim.clock.hour() in [6, 19]: _weather()

func _time_jump() -> void:
	if crowd and not busy: crowd.place_npcs(true)
	if map: _weather()

func _weather() -> void:
	if map == null: return
	var r := Sim.clock.is_raining()
	Audio.ambience("calle" if map.exterior else "interior", Sim.clock.is_night(), r)
	var s := get_viewport_rect().size
	rain.position = Vector2(s.x / 2 + 80, -30)
	rain.emission_rect_extents = Vector2(s.x / 2 + 160, 10)
	rain.amount = [40, 90, 150][int(Settings.get_v("quality"))]
	rain.emitting = r and map.exterior
	rain.visible = rain.emitting
	sky.refresh(map)

func _collapse() -> void:
	busy = true
	await Flow.fade(1.0, 0.6)
	Sim.recover_from_collapse()
	load_map(Sim.housing.def().map)
	await Flow.fade(0.0, 0.6)
	busy = false
	info("Te venció el cansancio", "Los vecinos te llevaron a casa. Perdiste algunas horas y un dinerito en la clínica, pero estás bien.\n\nConsejo: come al menos dos veces al día y duerme antes de quedarte sin energía.", [], "ui_energia")

func sleep_until(minutes: int, mode := "sleep") -> void:
	busy = true
	await Flow.fade(1.0, 0.4)
	Sim.advance(minutes, mode)
	if Sim.collapsed: Sim.collapsed = false
	load_map(map.id, player.cell)
	Save.save_game()
	await Flow.fade(0.0, 0.5)
	busy = false
	hud.toast("%s. %s" % [Sim.clock.date_text(), Sim.clock.time_text()])

func play(kind: String, lv: int, title: String, cb: Callable, o := {}) -> void:
	var m := Minigame.create(kind, lv, title, o)
	m.finished.connect(cb)
	open(m)

func start_delivery(cb: Callable) -> void:
	delivery = DeliveryRun.new()
	delivery.start(self, func(sc: float) -> void:
		delivery = null
		cb.call(sc))
