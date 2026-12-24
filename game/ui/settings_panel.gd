class_name SettingsPanel
extends Modal

signal diag

func _init() -> void:
	super("Configuración", "ui_ajustes")

func fill() -> void:
	add(UiKit.section("Sonido"))
	for s: Array in [["vol_master", "General"], ["vol_sfx", "Efectos"], ["vol_ambient", "Ambiente"], ["vol_music", "Música"]]: _slider(s[1], s[0], 0, 1, 0.05)
	_toggle("Silencio total", "mute")
	text("El juego no incluye música todavía: el canal está listo para pistas con licencia.", 16, UiKit.MUTED)
	add(UiKit.section("Pantalla y rendimiento"))
	_choice("Límite de cuadros", "fps", [[30, "30 (ahorro)"], [60, "60"], [120, "120"]])
	_choice("Detalle", "quality", [[0, "Bajo"], [1, "Medio"], [2, "Alto"]])
	_choice("Tamaño de texto", "text_scale", [[1.0, "Normal"], [1.12, "Grande"], [1.25, "Muy grande"]])
	_toggle("Mostrar FPS", "show_fps")
	add(UiKit.section("Controles táctiles"))
	_slider("Tamaño", "touch_scale", 0.7, 1.5, 0.05)
	_slider("Opacidad", "touch_opacity", 0.1, 1.0, 0.05)
	_slider("Separación del borde", "touch_margin", 0, 120, 5)
	_toggle("Joystick a la derecha", "touch_swap")
	_toggle("Vibración", "vibrate")
	add(UiKit.section("Juego"))
	_toggle("Camino guía en el suelo", "guide")
	_choice("Velocidad del tiempo", "time_scale", [[0.5, "Tranquila"], [1.0, "Normal"], [2.0, "Rápida"]])
	add(UiKit.button("Diagnóstico y rendimiento", func() -> void: diag.emit(), "gold"))

func _row(n: String, c: Control) -> void:
	var l := UiKit.label(n, 21, UiKit.INK, false)
	l.custom_minimum_size.x = 280
	add(UiKit.hbox([l, c], 16))

func _slider(n: String, k: String, a: float, b: float, st: float) -> void:
	var s := HSlider.new()
	s.min_value = a
	s.max_value = b
	s.step = st
	s.value = Settings.get_v(k)
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.custom_minimum_size.y = 46
	s.value_changed.connect(func(v: float) -> void: Settings.set_v(k, v))
	_row(n, s)

func _toggle(n: String, k: String) -> void:
	var on: bool = Settings.get_v(k)
	_row(n, UiKit.small(UiKit.button("Sí" if on else "No", func() -> void:
		Settings.set_v(k, not on)
		refresh(), "good" if on else "ghost"), 110))

func _choice(n: String, k: String, opts: Array) -> void:
	var h := UiKit.hbox([], 8)
	for o: Array in opts:
		h.add_child(UiKit.small(UiKit.button(o[1], func() -> void:
			Settings.set_v(k, o[0])
			refresh(), "primary" if is_equal_approx(float(Settings.get_v(k)), float(o[0])) else "ghost"), 130))
	_row(n, h)
