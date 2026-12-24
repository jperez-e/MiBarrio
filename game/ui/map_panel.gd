class_name MapPanel
extends Modal
## Plano de los sectores con edificios, tu posición y el objetivo activo.

var sector := "barrio"

func _init() -> void:
	super("Mapa de la ciudad", "ui_mapa", 1160)
	var m: String = Sim.location.map
	sector = m if Content.maps[m].type == "exterior" else Content.maps[m].out[0]

func fill() -> void:
	var row := UiKit.hbox([], 8)
	for s in ["barrio", "centro"]:
		row.add_child(UiKit.small(UiKit.button(Content.maps[s].name, func() -> void:
			sector = s
			refresh(), "primary" if s == sector else "ghost"), 200))
	add(row)
	var st := Guide.step(Sim.quests.tracked)
	if st: text("Objetivo: %s%s" % [st.text, "  —  " + st.place if st.get("place", "") else ""], 20, UiKit.CORAL)
	var v := Plan.new()
	v.sector = sector
	add(v)

class Plan extends Control:
	var sector := ""
	const COL := {"hierba": "7fb45c", "acera": "dccfae", "asfalto": "6b6878", "raya_x": "6b6878", "raya_y": "6b6878", "cebra_x": "cfc9bc", "tierra": "bf9263", "adoquin": "cc805e", "cancha": "3f8f86"}
	func _init() -> void:
		custom_minimum_size = Vector2(0, 440)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _pt(x: float, y: float) -> Vector2:
		var m: Dictionary = Content.maps[sector]
		var k := minf(size.x / (m.w + m.h), 440.0 / ((m.w + m.h) * 0.5))
		var ox: float = size.x / 2.0 - (m.w - m.h) * 0.5 * k
		return Vector2(ox + (x - y) * k, (x + y) * k * 0.5)
	func _quad(x: float, y: float, w: float, h: float, c: Color) -> void:
		draw_colored_polygon(PackedVector2Array([_pt(x, y), _pt(x + w, y), _pt(x + w, y + h), _pt(x, y + h)]), c)
	func _draw() -> void:
		var m: Dictionary = Content.maps[sector]
		for g: Array in m.ground:
			if COL.has(g[0]): _quad(g[1], g[2], minf(g[3], m.w - g[1]), minf(g[4], m.h - g[2]), Color(COL[g[0]]))
		var f := ThemeDB.fallback_font
		for b: Dictionary in m.buildings: _quad(b.x, b.y, b.w, b.d, Color("8a4a2f"))
		for b: Dictionary in m.buildings:
			var c := _pt(b.x + b.w / 2.0, b.y + b.d / 2.0)
			var t: String = b.label
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_rect(Rect2(c.x - w / 2 - 5, c.y - 11, w + 10, 21), Color(1, 0.96, 0.89, 0.92))
			draw_string(f, Vector2(c.x - w / 2, c.y + 5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.INK)
		var at := Vector2(Sim.location.x, Sim.location.y)
		var mm: String = Sim.location.map
		if Content.maps[mm].type == "interior":
			at = Vector2(Content.maps[mm].out[1] + 0.5, Content.maps[mm].out[2] + 0.5)
			mm = Content.maps[mm].out[0]
		var q: String = Sim.quests.tracked
		if q and Sim.quests.is_active(q):
			var g := Guide.step(q)
			if g.has("at"):
				var gm: String = g.at[0]
				var gp := Vector2(g.at[1], g.at[2])
				if Content.maps[gm].type == "interior":
					gp = Vector2(Content.maps[gm].out[1], Content.maps[gm].out[2])
					gm = Content.maps[gm].out[0]
				if gm == sector:
					draw_circle(_pt(gp.x, gp.y), 13, Color("ffd24a"))
					draw_circle(_pt(gp.x, gp.y), 7, UiKit.CORAL)
		if mm == sector:
			draw_circle(_pt(at.x, at.y), 12, Color.WHITE)
			draw_circle(_pt(at.x, at.y), 8, Color("2f6fe0"))
