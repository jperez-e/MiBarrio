class_name GoalMarker
extends Node2D
## Señala el tramo actual del objetivo: flecha sobre el destino o brújula junto al jugador.

var game: Game
var _t := 0.0

func goal() -> Variant:
	if game.delivery: return game.delivery.target_cell()
	return game.hop.get("cell") if not game.hop.is_empty() else null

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
		var pts := PackedVector2Array([Vector2(p.x - 6, y - 7), Vector2(p.x + 6, y - 7), Vector2(p.x, y + 2)])
		draw_colored_polygon(PackedVector2Array([pts[0] + Vector2(-1.6, -1.2), pts[1] + Vector2(1.6, -1.2), pts[2] + Vector2(0, 2.4)]), Color(0.1, 0.08, 0.12, 0.85))
		draw_colored_polygon(pts, Color("ffd24a"))
	elif game.trail.points.is_empty():
		var dir := (p - me).normalized()
		var c := me + Vector2(0, -12) + dir * 34
		var n := dir.orthogonal()
		draw_colored_polygon(PackedVector2Array([c + dir * 9, c + n * 7 - dir * 4, c - n * 7 - dir * 4]), Color(0.1, 0.08, 0.12, 0.85))
		draw_colored_polygon(PackedVector2Array([c + dir * 6, c + n * 4.5 - dir * 2.5, c - n * 4.5 - dir * 2.5]), Color("ffd24a"))
