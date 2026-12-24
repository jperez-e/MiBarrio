class_name Modal
extends Control
## Ventana base. Las derivadas implementan fill() y pueden llamarla otra vez para refrescar.

signal closed
var title := ""
var icon_id := ""
var width := 1000.0
var closable := true
var body: VBoxContainer
var scroll: ScrollContainer
var panel: PanelContainer
var _title: Label
var footer: HBoxContainer

func _init(t := "", ic := "", w := 1000.0) -> void:
	title = t
	icon_id = ic
	width = w

func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.1, 0.14, 0.6)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dim)
	panel = PanelContainer.new()
	add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	panel.add_child(root)
	var head := PanelContainer.new()
	var hs := UiKit.box(UiKit.DEEP, 13, 0, UiKit.INK, 10)
	hs.corner_radius_bottom_left = 0
	hs.corner_radius_bottom_right = 0
	head.add_theme_stylebox_override("panel", hs)
	var hb := UiKit.hbox()
	if icon_id: hb.add_child(UiKit.icon(icon_id, 44))
	_title = UiKit.label(title, 28, UiKit.CREAM)
	_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hb.add_child(_title)
	if closable: hb.add_child(UiKit.small(UiKit.button("Cerrar", close, "primary"), 110))
	else: hb.custom_minimum_size.y = 46
	head.add_child(hb)
	root.add_child(head)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + s, 20)
	m.size_flags_horizontal = SIZE_EXPAND_FILL
	m.size_flags_vertical = SIZE_EXPAND_FILL
	m.mouse_filter = MOUSE_FILTER_PASS
	scroll.add_child(m)
	body = UiKit.vbox([], 12)
	m.add_child(body)
	footer = UiKit.hbox()
	var fm := MarginContainer.new()
	for s in ["left", "right", "bottom"]: fm.add_theme_constant_override("margin_" + s, 16)
	fm.add_child(footer)
	root.add_child(fm)
	resized.connect(_place)
	_place()
	fill()
	panel.pivot_offset = panel.size / 2
	panel.scale = Vector2(0.96, 0.96)
	panel.modulate.a = 0.0
	var tw := create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.18)
	tw.tween_property(panel, "modulate:a", 1.0, 0.1)

func _place() -> void:
	var s := UiKit.safe(self)
	var full := get_viewport_rect().size
	var w := minf(width, full.x - s.x - s.z - 40)
	panel.position = Vector2((full.x - w) / 2.0, 20 + s.y)
	panel.size = Vector2(w, full.y - 40 - s.y - s.w)

func fill() -> void:
	pass

func refresh() -> void:
	var keep := scroll.scroll_vertical
	UiKit.clear(body)
	UiKit.clear(footer)
	fill()
	await get_tree().process_frame
	if is_instance_valid(scroll): scroll.scroll_vertical = keep

func set_title(t: String) -> void:
	_title.text = t

func close() -> void:
	closed.emit()
	queue_free()

func add(c: Control) -> Control:
	body.add_child(c)
	return c

func text(t: String, size := 22, color := UiKit.INK) -> Label:
	return add(UiKit.label(t, size, color)) as Label

func back() -> void: # botón atrás de Android o Escape
	if closable: close()
