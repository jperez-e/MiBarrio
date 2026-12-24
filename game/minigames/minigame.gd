class_name Minigame
extends Control
## Base común: tutorial, encabezado, tiempo, puntuación 0..1 y cierre.

signal finished(score: float)
const REG := {
	"despacho": "res://minigames/dispatch.gd", "caja": "res://minigames/dispatch.gd", "pc": "res://minigames/diagnose.gd", "motor": "res://minigames/diagnose.gd",
	"celular": "res://minigames/diagnose.gd", "basket": "res://minigames/basket.gd", "codigo": "res://minigames/bug_hunt.gd", "circuito": "res://minigames/circuit.gd",
	"balance": "res://minigames/ledger.gd", "color": "res://minigames/color_match.gd", "quiz": "res://minigames/quiz.gd"}
var kind := ""
var level := 0 ## 0..3
var title := ""
var opts := {}
var area: Control
var score := 0.0
var time_left := 0.0
var time_max := 0.0
var running := false
var _head: Label
var _bar: ProgressBar
var _info: Label
var _over := false

static func create(k: String, lv: int, t: String, o := {}) -> Minigame:
	var m: Minigame = (load(REG[k]) as GDScript).new()
	m.kind = k
	m.level = clampi(lv, 0, 3)
	m.title = t
	m.opts = o
	return m

func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = background()
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)
	var s := UiKit.safe(self)
	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_theme_constant_override("margin_left", int(24 + s.x))
	root.add_theme_constant_override("margin_right", int(24 + s.z))
	root.add_theme_constant_override("margin_top", int(14 + s.y))
	root.add_theme_constant_override("margin_bottom", int(18 + s.w))
	root.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(root)
	_head = UiKit.label(title, 27, UiKit.CREAM)
	_info = UiKit.label("", 22, UiKit.GOLD, false)
	_bar = UiKit.bar(1, 1, UiKit.GOLD, 18)
	_bar.custom_minimum_size.x = 240
	var quit := UiKit.small(UiKit.button("Rendirse", func() -> void: finish(score), "ghost"), 110)
	area = Control.new()
	area.size_flags_vertical = SIZE_EXPAND_FILL
	area.mouse_filter = MOUSE_FILTER_IGNORE
	root.add_child(UiKit.vbox([UiKit.hbox([_head, _info, _bar, quit], 16), area], 12))
	await get_tree().process_frame
	_tutorial()

func background() -> Color: return UiKit.DEEP
func help() -> String: return ""
func begin() -> void: pass

func _tutorial() -> void:
	var p := InfoPanel.new(title, help() + "\n\nDificultad: %s" % ["inicial", "intermedia", "avanzada", "experta"][level], [{"t": "¡Vamos!", "kind": "primary", "cb": func() -> void:
		running = true
		begin()}], "ui_estrella", 820)
	add_child(p)

func set_info(t: String) -> void: _info.text = t

func set_time(t: float) -> void:
	time_max = t
	time_left = t

func _process(d: float) -> void:
	if not running or _over: return
	_bar.visible = time_max > 0
	if time_max > 0:
		time_left -= d
		_bar.value = time_left / time_max
		if time_left <= 0:
			time_up()
			return
	step(d)

func step(_d: float) -> void: pass
func time_up() -> void: finish(score)

func good() -> void:
	Audio.play("acierto", -4.0)

func wrong() -> void:
	Audio.play("error", -4.0)
	Settings.buzz(40)

func finish(sc: float) -> void:
	if _over: return
	_over = true
	running = false
	score = clampf(sc, 0, 1)
	Audio.play("logro" if score >= 0.6 else "error")
	Sim.count("mini_" + kind)
	if score >= 0.85: Sim.count("mini_excelente")
	var stars := 3 if score >= 0.85 else (2 if score >= 0.6 else (1 if score >= 0.35 else 0))
	var p := InfoPanel.new(["Hoy no salió", "Vas mejorando", "¡Buen trabajo!", "¡Excelente!"][stars], "Resultado: %d%%   %s%s" % [int(score * 100), "★".repeat(stars), "☆".repeat(3 - stars)], [{"t": "Continuar", "kind": "primary", "cb": func() -> void:
		finished.emit(score)
		queue_free()}], "ui_estrella", 620)
	add_child(p)

func back() -> void: pass
