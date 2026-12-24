class_name Decorator
extends Node
## Modo decoración: coloca, mueve y guarda muebles sobre la rejilla de la vivienda.

var game: Game
var holding := ""
var cell := Vector2i(-1, -1)
var ghost: Sprite2D
var tile: Polygon2D
var panel: PanelContainer
var list: HBoxContainer
var note: Label

func _ready() -> void:
	tile = Polygon2D.new()
	tile.z_index = 1
	game.map.floor_layer.add_child(tile)
	ghost = Sprite2D.new()
	ghost.texture = load(ArtDB.PROP_TEX)
	ghost.scale = Vector2.ONE / ArtDB.S
	ghost.region_enabled = true
	ghost.centered = false
	ghost.modulate.a = 0.75
	ghost.z_index = 10
	game.map.add_child(ghost)
	panel = PanelContainer.new()
	panel.theme = UiKit.theme()
	panel.add_theme_stylebox_override("panel", UiKit.box(UiKit.CREAM, 18, 4, UiKit.DEEP, 14))
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	var s := UiKit.safe(panel) if panel.is_inside_tree() else Vector4.ZERO
	panel.offset_left = 24 + s.x
	panel.offset_right = -24 - s.z
	panel.offset_top = -170
	panel.offset_bottom = -16
	note = UiKit.label("", 20, UiKit.TEAL)
	list = UiKit.hbox([], 10)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	panel.add_child(UiKit.vbox([UiKit.hbox([note, UiKit.small(UiKit.button("Terminar", queue_free, "primary"), 130)]), sc], 8))
	game.ui.add_child(panel)
	_refresh("Elige un mueble y toca dónde ponerlo. Toca uno colocado para recogerlo.")

func _exit_tree() -> void:
	for n: Node in [tile, ghost, panel]: if is_instance_valid(n): n.queue_free()
	Save.save_game()

func _refresh(t: String) -> void:
	note.text = t
	UiKit.clear(list)
	var any := false
	for id: String in Sim.inventory.items:
		if Content.items[id].cat != "mueble": continue
		any = true
		list.add_child(UiKit.small(UiKit.button("%s ×%d" % [Content.item_name(id), Sim.inventory.count(id)], func() -> void:
			holding = id
			_refresh("Toca una casilla libre para colocar: " + Content.item_name(id)), "gold" if holding == id else "", id)))
	if not any: list.add_child(UiKit.label("No tienes muebles en la mochila. PlazaTec Hogar los vende en el Centro.", 19, UiKit.MUTED, false))
	ghost.visible = holding != ""
	if holding: ghost.region_rect = ArtDB.region(holding)

func _unhandled_input(e: InputEvent) -> void:
	var tap: bool = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT
	if not (tap or e is InputEventMouseMotion): return
	var c := Vector2i(Iso.to_cell(game.get_viewport().get_canvas_transform().affine_inverse() * e.position).floor())
	_hover(c)
	if tap: _tap(c)

func _size(id: String) -> Vector2i:
	var f: Dictionary = Content.items[id].furn
	return Vector2i(int(f.w), int(f.d))

func can_place(id: String, c: Vector2i) -> bool:
	var a: Array = Content.homes[game.map.def.home].area
	var sz := _size(id)
	if c.x < a[0] or c.y < a[1] or c.x + sz.x > a[0] + a[2] or c.y + sz.y > a[1] + a[3]: return false
	if Content.items[id].furn.get("flat", false): return true
	for y in sz.y:
		for x in sz.x:
			var p := c + Vector2i(x, y)
			if game.map.solid(p.x, p.y): return false
			if p.x == int(game.map.def.exit) and p.y >= game.map.h - 2: return false # la salida queda libre
			if p == Vector2i(game.player.cell.floor()): return false
	# comprobar que no se encierra la salida
	game.map.block(c.x, c.y, sz.x, sz.y)
	game.map.update_astar()
	var ok := not game.map.path(game.player.cell, game.map.spawn_point()).is_empty() and game.map.astar.get_id_path(Vector2i(game.player.cell.floor()), Vector2i(game.map.spawn_point().floor())).size() > 0
	game.map.block(c.x, c.y, sz.x, sz.y, 0)
	game.map.update_astar()
	return ok

func _hover(c: Vector2i) -> void:
	cell = c
	tile.visible = holding != ""
	if holding == "": return
	var sz := _size(holding)
	var v := Vector2(c)
	tile.polygon = PackedVector2Array([Iso.to_px(v), Iso.to_px(v + Vector2(sz.x, 0)), Iso.to_px(v + Vector2(sz)), Iso.to_px(v + Vector2(0, sz.y))])
	tile.color = Color(0.3, 0.8, 0.4, 0.55) if can_place(holding, c) else Color(0.9, 0.3, 0.25, 0.55)
	var m := ArtDB.prop(holding)
	ghost.position = Iso.to_px(v) - Vector2(m.ox, m.oy)

func _tap(c: Vector2i) -> void:
	if holding:
		if not can_place(holding, c):
			Audio.play("error", -8.0)
			note.text = "Ahí no cabe o bloquea la salida."
			return
		Sim.housing.place(holding, c.x, c.y)
		Audio.play("puerta", -6.0)
		if Sim.inventory.count(holding) == 0: holding = ""
		tile.visible = false
		_refresh("¡Quedó bien! Confort actual: %d" % int(Sim.housing.comfort()))
		return
	var p: Array = Sim.housing.placed(game.map.def.home)
	for i in range(p.size() - 1, -1, -1):
		var sz := _size(p[i].id)
		if Rect2i(Vector2i(int(p[i].x), int(p[i].y)), sz).has_point(c):
			var id: String = p[i].id
			if Content.items[id].get("act", {}).get("type", "") == "sleep" and p.filter(func(f: Dictionary) -> bool: return Content.items[f.id].get("act", {}).get("type", "") == "sleep").size() < 2:
				note.text = "Coloca otra cama antes de recoger esta: necesitas dónde dormir."
				return
			if Sim.housing.pick_up(i): _refresh("Recogiste: " + Content.item_name(id))
			else: note.text = "No te cabe en la mochila."
			return
