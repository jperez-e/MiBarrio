class_name Hud
extends Control
## Información esencial durante la exploración: hora, dinero, energía, objetivo y acción contextual.

signal action_pressed
signal phone_pressed
signal character_pressed
signal pause_pressed
signal vehicle_pressed
signal guide_pressed

var controls: TouchControls
var _time: Label
var _date: Label
var _money: Label
var _bars := {}
var _goal: PanelContainer
var _goal_text: Label
var _goal_name: Label
var _goal_how: Label
var _goal_where: Label
var _guide_btn: Button
var _action: Button
var _vehicle: Button
var _toasts: VBoxContainer
var _badge: Label
var _fps: Label
var _root: MarginContainer
var _weather: Label
var _right: VBoxContainer
var _shown_money := 0
var _buttons: Array[Button] = []

func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	controls = TouchControls.new()
	add_child(controls)
	_root = MarginContainer.new()
	_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_root.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_root)
	var holder := Control.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	_root.add_child(holder)
	# superior izquierda: hora y necesidades
	var clock := UiKit.vbox([], 0)
	_time = UiKit.label("", 30, UiKit.CREAM, false)
	_date = UiKit.label("", 17, Color("cfe6dc"), false)
	clock.add_child(_time)
	clock.add_child(_date)
	var needs := UiKit.vbox([], 5)
	for s: Array in [["energia", "ui_energia"], ["comida", "ui_comida"], ["bienestar", "ui_bienestar"]]:
		var b := UiKit.bar(50, 100, UiKit.GOOD, 14)
		b.custom_minimum_size.x = 120
		_bars[s[0]] = b
		needs.add_child(UiKit.hbox([UiKit.icon(s[1], 24), b], 6))
	var tl := PanelContainer.new()
	tl.add_theme_stylebox_override("panel", UiKit.box(Color(0.07, 0.22, 0.26, 0.86), 16, 0, UiKit.INK, 12))
	tl.add_child(UiKit.hbox([clock, needs], 18))
	tl.mouse_filter = MOUSE_FILTER_IGNORE
	holder.add_child(tl)
	# superior centro: dinero
	var mp := PanelContainer.new()
	mp.add_theme_stylebox_override("panel", UiKit.box(Color(0.07, 0.22, 0.26, 0.86), 16, 0, UiKit.INK, 8))
	_money = UiKit.label("", 26, UiKit.GOLD, false)
	mp.add_child(UiKit.hbox([UiKit.icon("ui_moneda", 34), _money], 8))
	mp.mouse_filter = MOUSE_FILTER_IGNORE
	mp.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	mp.grow_horizontal = GROW_DIRECTION_BOTH
	holder.add_child(mp)
	# superior derecha: botones y objetivo
	var tr := UiKit.vbox([], 8)
	tr.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	tr.grow_horizontal = GROW_DIRECTION_BEGIN
	var row := UiKit.hbox([], 10)
	row.alignment = BoxContainer.ALIGNMENT_END
	for d: Array in [["ui_telefono", phone_pressed], ["ui_mochila", character_pressed], ["ui_ajustes", pause_pressed]]:
		var sig: Signal = d[1]
		var b := UiKit.button("", func() -> void: sig.emit(), "", d[0])
		b.custom_minimum_size = Vector2(76, 66)
		b.add_theme_constant_override("icon_max_width", 52)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(b)
		_buttons.append(b)
		if d[0] == "ui_telefono":
			_badge = UiKit.label("", 18, UiKit.CREAM, false)
			_badge.add_theme_stylebox_override("normal", UiKit.box(UiKit.CORAL, 12, 0, UiKit.INK, 4))
			_badge.position = Vector2(-8, -8)
			b.add_child(_badge)
	tr.add_child(row)
	_goal = PanelContainer.new()
	_goal.add_theme_stylebox_override("panel", UiKit.box(Color(1, 0.965, 0.89, 0.92), 12, 0, UiKit.INK, 10))
	_goal.mouse_filter = MOUSE_FILTER_IGNORE
	_goal_name = UiKit.label("", 16, UiKit.CORAL, false)
	_goal_text = UiKit.label("", 19)
	_goal_text.custom_minimum_size.x = 300
	_goal_name.clip_text = true
	_goal_how = UiKit.label("", 16, UiKit.MUTED)
	_goal_where = UiKit.label("", 16, UiKit.TEAL)
	_guide_btn = UiKit.small(UiKit.button("", func() -> void: guide_pressed.emit(), "gold"))
	_guide_btn.size_flags_horizontal = SIZE_EXPAND_FILL
	_goal.add_child(UiKit.vbox([_goal_name, _goal_text, _goal_how, _goal_where, _guide_btn], 3))
	tr.add_child(_goal)
	holder.add_child(tr)
	# inferior derecha: acción
	_right = UiKit.vbox([], 12)
	_right.alignment = BoxContainer.ALIGNMENT_END
	holder.add_child(_right)
	_vehicle = UiKit.button("", func() -> void: vehicle_pressed.emit(), "gold", "ui_bici")
	_vehicle.custom_minimum_size = Vector2(76, 68)
	_vehicle.add_theme_constant_override("icon_max_width", 52)
	_vehicle.size_flags_horizontal = SIZE_SHRINK_END
	_right.add_child(_vehicle)
	_action = UiKit.button("", func() -> void: action_pressed.emit(), "primary", "ui_mano")
	_action.add_theme_constant_override("icon_max_width", 40)
	_action.size_flags_horizontal = SIZE_SHRINK_END
	_action.visible = false
	_right.add_child(_action)
	controls.blockers.assign(_buttons)
	controls.blockers.append_array([_goal, _vehicle, _action])
	_toasts = UiKit.vbox([], 6)
	_toasts.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_toasts.grow_horizontal = GROW_DIRECTION_BOTH
	_toasts.grow_vertical = GROW_DIRECTION_BEGIN
	_toasts.alignment = BoxContainer.ALIGNMENT_END
	holder.add_child(_toasts)
	_fps = UiKit.label("", 16, UiKit.CREAM, false)
	_fps.position = Vector2(4, 112)
	holder.add_child(_fps)
	Bus.toast.connect(toast)
	Bus.minute_passed.connect(_minute)
	Bus.stats_changed.connect(update_all)
	Bus.time_jumped.connect(update_all)
	Bus.money_changed.connect(func(d: int, _r: String) -> void:
		update_all()
		if d != 0: _pop_money(d))
	Bus.quests_changed.connect(update_goal)
	Bus.message_received.connect(func() -> void:
		Audio.play("mensaje", -6.0)
		update_all())
	Bus.vehicle_changed.connect(update_all)
	Bus.settings_changed.connect(layout)
	Bus.quest_completed.connect(func(_id: String) -> void:
		Audio.play("logro")) # la tarjeta QuestCard cuenta el resto
	resized.connect(layout)
	layout()
	_shown_money = Sim.economy.cash
	update_all()

func layout() -> void:
	var s := UiKit.safe(self)
	var m := float(Settings.get_v("touch_margin"))
	_root.add_theme_constant_override("margin_left", int(16 + maxf(s.x, m)))
	_root.add_theme_constant_override("margin_right", int(16 + maxf(s.z, m)))
	_root.add_theme_constant_override("margin_top", int(12 + s.y))
	_root.add_theme_constant_override("margin_bottom", int(20 + s.w))
	var k := float(Settings.get_v("touch_scale"))
	_action.custom_minimum_size = Vector2(150, 84) * k
	_action.add_theme_font_size_override("font_size", int(24 * k))
	var swap: bool = Settings.get_v("touch_swap")
	_right.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT if swap else PRESET_BOTTOM_RIGHT)
	_right.grow_horizontal = GROW_DIRECTION_END if swap else GROW_DIRECTION_BEGIN
	_right.grow_vertical = GROW_DIRECTION_BEGIN
	for b: Button in [_vehicle, _action]: b.size_flags_horizontal = SIZE_SHRINK_BEGIN if swap else SIZE_SHRINK_END

func _minute() -> void:
	if visible and Sim.running: update_all()

func update_all() -> void:
	if not Sim.active: return
	_time.text = Sim.clock.time_text()
	var w := "Lluvia" if Sim.clock.is_raining() else ("Nublado" if Sim.clock.weather == "nublado" else ("Noche" if Sim.clock.is_night() else "Soleado"))
	if not Sim.clock.power_on(): w = "Apagón"
	_date.text = "%s · %s" % [Sim.clock.short_date(), w]
	_money.text = Sim.economy.fmt(Sim.economy.cash)
	for s: String in _bars:
		var v: float = Sim.vitals.get_stat(s)
		_bars[s].value = v
		(_bars[s].get_theme_stylebox("fill") as StyleBoxFlat).bg_color = UiKit.stat_color(s, v)
	_badge.visible = Sim.relations.unread > 0
	_badge.text = " %d " % Sim.relations.unread
	_vehicle.visible = not Sim.transport.owned.is_empty() and Content.maps[Sim.location.map].type == "exterior"
	update_goal()

func update_goal() -> void:
	if not Sim.active: return
	var q: String = Sim.quests.tracked
	_goal.visible = q != "" and Sim.quests.is_active(q)

## Instrucciones, lugar, distancia y botón de ayuda del paso actual.
func set_guide(s: Dictionary, steps: int, walking: bool, kind: String) -> void:
	if s.is_empty(): return
	_goal_name.text = ("Paso %d/%d · " % [s.n, s.of] if s.of > 1 else "") + Content.quests[s.quest].name
	_goal_text.text = s.text + ("  (%d/%d)" % [s.have, s.need] if s.need > 1 else "")
	_goal_how.text = s.how
	var w: String = s.get("place", "")
	if steps > 1: w += ("  ·  %d m" % (steps * 2)) if kind == "final" else ("  ·  %s a %d m" % [{"door": "puerta", "exit": "salida", "travel": "parada"}.get(kind, ""), steps * 2])
	if s.has("closed"): w += "\n" + s.closed
	_goal_where.text = w
	_goal_where.visible = w != ""
	_guide_btn.text = "Detenerme" if walking else (Guide.APPS[s.ui] if s.has("ui") else "Llévame")
	_guide_btn.visible = walking or s.has("ui") or steps > 2 or not kind in ["", "final"]

func set_action(text: String) -> void:
	_action.visible = text != ""
	_action.text = text

func _pop_money(d: int) -> void:
	var l := UiKit.label(("+" if d > 0 else "") + Sim.economy.fmt(d), 26, Color("8ff0a8") if d > 0 else Color("ffb0a0"), false)
	l.add_theme_color_override("font_outline_color", UiKit.INK)
	l.add_theme_constant_override("outline_size", 8)
	add_child(l)
	l.position = Vector2(size.x / 2 - 40, 78)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", 120.0, 1.3)
	tw.tween_property(l, "modulate:a", 0.0, 1.3).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)
	Audio.play("moneda" if d > 0 else "gasto", -8.0)

func toast(t: String, kind := "info") -> void:
	var c: Color = {"good": UiKit.GOOD, "bad": UiKit.BAD, "quest": Color("a86a10")}.get(kind, UiKit.DEEP)
	var l := UiKit.label(t, 21, UiKit.CREAM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = minf(560, size.x * 0.42)
	var p := UiKit.card(l, Color(c, 0.94), 10)
	p.mouse_filter = MOUSE_FILTER_IGNORE
	_toasts.add_child(p)
	if _toasts.get_child_count() > 3: _toasts.get_child(0).queue_free()
	var tw := p.create_tween()
	tw.tween_interval(3.0 + t.length() * 0.025)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)

func _process(_d: float) -> void:
	_fps.visible = Settings.get_v("show_fps")
	if _fps.visible: _fps.text = "%d FPS" % Engine.get_frames_per_second()
