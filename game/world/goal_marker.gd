class_name GoalMarker
extends Node2D
## Señala el objetivo activo: flecha saltarina en su sitio o brújula junto al jugador.

var game: Game
var _t := 0.0

func goal() -> Variant:
	if game.delivery: return game.delivery.target_cell()
	var q: String = Sim.quests.tracked
	if q == "" or not Sim.quests.is_active(q): return null
	var g: Dictionary = Sim.quests.current_goal(q)
	if not g.has("at"): return null
	return resolve(g.at, game.map)

## Traduce un destino de otro mapa a la puerta, salida o parada que lleva hacia él.
static func resolve(at: Array, map: MapView) -> Variant:
	var m: String = at[0]
	if m == map.id: return Vector2(at[1] + 0.5, at[2] + 0.5)
	if not map.exterior: return Vector2(map.def.exit + 0.5, map.h + 0.3)
	for d: Dictionary in map.doors:
		if d.to == m: return Vector2(d.door[0] + 0.5, d.door[1] + 0.5)
	for s: Dictionary in map.spots:
		if s.act.type == "travel": return s.rect.get_center() + Vector2(0, 0.8)
	return null

func _process(d: float) -> void:
	_t += d
	queue_redraw()

func _draw() -> void:
	if game.map == null or not game.free_to_play(): return
	var g: Variant = goal()
	if g == null: return
	var p := Iso.to_px(g)
	var me := game.player.position
	if p.distance_to(me) < 150:
		var y := p.y - 44 + sin(_t * 5) * 3
		var pts := PackedVector2Array([Vector2(p.x - 7, y - 8), Vector2(p.x + 7, y - 8), Vector2(p.x, y + 2)])
		draw_colored_polygon(PackedVector2Array([pts[0] + Vector2(-2, -2), pts[1] + Vector2(2, -2), pts[2] + Vector2(0, 3)]), Painter.OUT)
		draw_colored_polygon(pts, Color("ffd24a"))
	else:
		var dir := (p - me).normalized()
		var c := me + Vector2(0, -12) + dir * 34
		var n := dir.orthogonal()
		draw_colored_polygon(PackedVector2Array([c + dir * 9, c + n * 7 - dir * 4, c - n * 7 - dir * 4]), Painter.OUT)
		draw_colored_polygon(PackedVector2Array([c + dir * 6, c + n * 4.5 - dir * 2.5, c - n * 4.5 - dir * 2.5]), Color("ffd24a"))
