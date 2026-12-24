class_name MapView
extends Node2D
## Construye y mantiene un mapa: suelo, edificios, objetos, colisión por casillas, rutas y luces.

const TILES := ["hierba", "acera", "asfalto", "raya_x", "raya_y", "cebra_x", "tierra", "adoquin", "cancha", "mosaico", "mosaico2", "madera", "ceramica", "ajedrez", "cemento", "marmol", "alfombra_of"]
const BORDER := 14
static var _layers: Texture2DArray
static var _wind: ShaderMaterial
const K := 1.0 / ArtDB.S ## el arte está a S píxeles por unidad

var id := ""
var def := {}
var w := 0
var h := 0
var blocked := PackedByteArray()
var kinds := PackedStringArray()
var astar := AStarGrid2D.new()
var spots: Array = [] ## {rect, label, act}
var doors: Array = []
var covers: Array = []
var entities: Node2D
var floor_layer: Node2D
var lights: Array[CanvasItem] = []
var flicker: Array[Sprite2D] = []
var home_nodes: Array[Node] = []
var exterior := true
var _add_mat: CanvasItemMaterial
var _lit_mat: CanvasItemMaterial
var ground: Polygon2D
var shadows: Node2D

func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_lit_mat = CanvasItemMaterial.new()
	_lit_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

## Pila de texturas de suelo compartida por todos los mapas.
static func ground_layers() -> Texture2DArray:
	if _layers == null:
		var ims: Array[Image] = []
		for t: String in TILES:
			var im := (load("res://assets/tiles/%s.png" % t) as Texture2D).get_image()
			if im.is_compressed(): im.decompress()
			im.convert(Image.FORMAT_RGBA8)
			im.generate_mipmaps()
			ims.append(im)
		_layers = Texture2DArray.new()
		_layers.create_from_images(ims)
	return _layers

func build(map_id: String) -> void:
	id = map_id
	def = Content.maps[id]
	w = int(def.w)
	h = int(def.h)
	exterior = def.type == "exterior"
	blocked.resize(w * h)
	blocked.fill(0)
	kinds.resize(w * h)
	kinds.fill("")
	for g: Array in def.ground:
		for y in range(maxi(0, int(g[2])), mini(h, int(g[2] + g[4]))):
			for x in range(maxi(0, int(g[1])), mini(w, int(g[1] + g[3]))): kinds[y * w + x] = g[0]
	_ground()
	floor_layer = Node2D.new()
	add_child(floor_layer)
	shadows = Node2D.new()
	add_child(shadows)
	if not exterior: _shell()
	entities = Node2D.new()
	entities.y_sort_enabled = true
	add_child(entities)
	for d: Array in def.get("decals", []): _flat(d[0], d[1], d[2])
	for b: Dictionary in def.get("buildings", []): _building(b)
	for p: Array in def.get("props", []):
		add_prop(p[0], p[1], p[2], p[3] if p.size() > 3 else {})
	if def.get("wires", []).size() > 1: _wires()
	if exterior: _border()
	astar.region = Rect2i(0, 0, w, h + 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	refresh_dynamic()

func _ground() -> void:
	var b := BORDER if exterior else 0
	var W := w + b * 2
	var H := h + b * 2
	var im := Image.create_empty(W, H, false, Image.FORMAT_R8)
	for y in H:
		for x in W:
			var k := kind(clampi(x - b, 0, w - 1), clampi(y - b, 0, h - 1))
			im.set_pixel(x, y, Color8(maxi(0, TILES.find(k)), 0, 0))
	ground = Polygon2D.new()
	ground.polygon = PackedVector2Array([Iso.to_px(Vector2(-b, -b)), Iso.to_px(Vector2(w + b, -b)), Iso.to_px(Vector2(w + b, h + b)), Iso.to_px(Vector2(-b, h + b))])
	ground.uv = PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)])
	var px := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	px.fill(Color.WHITE)
	ground.texture = ImageTexture.create_from_image(px) # tamaño 1: las UV quedan normalizadas
	var m := ShaderMaterial.new()
	m.shader = load("res://world/suelo.gdshader")
	m.set_shader_parameter("capas", ground_layers())
	m.set_shader_parameter("tipos", ImageTexture.create_from_image(im))
	m.set_shader_parameter("ruido", load("res://assets/tiles/ruido.png"))
	m.set_shader_parameter("tam", Vector2(W, H))
	m.set_shader_parameter("borde", float(b))
	m.set_shader_parameter("exterior", 1.0 if exterior else 0.0)
	ground.material = m
	add_child(ground)

## Sol, nubes y agua en el suelo según la hora y el clima.
func set_weather(sun: float, cloudy: float, wet: float) -> void:
	shadows.modulate.a = lerpf(0.3, 1.0, sun) if exterior else 0.75
	(ground.material as ShaderMaterial).set_shader_parameter("nubes", cloudy)
	(ground.material as ShaderMaterial).set_shader_parameter("mojado", wet)

func _shadow(m: Dictionary, x: float, y: float) -> Sprite2D:
	if not m.has("s"): return null
	var s := Sprite2D.new()
	s.texture = load("res://assets/props/sombras.png")
	s.region_enabled = true
	s.region_rect = Rect2(m.s[0], m.s[1], m.s[2], m.s[3])
	s.centered = false
	s.position = Iso.to_px(Vector2(x, y)) - Vector2(m.s[4], m.s[5])
	s.self_modulate.a = 0.5
	shadows.add_child(s)
	return s

func kind(x: int, y: int) -> String:
	return kinds[y * w + x]

func _shell() -> void:
	var m := ArtDB.interior(id)
	var s := Sprite2D.new()
	s.texture = load("res://assets/interiors/%s.png" % id)
	s.centered = false
	s.position = Vector2(-m.ox, -m.oy)
	s.scale = Vector2(K, K)
	floor_layer.add_child(s)
	# felpudo de salida
	var mat := Polygon2D.new()
	var e := float(def.exit)
	mat.polygon = PackedVector2Array([Iso.to_px(Vector2(e, h)), Iso.to_px(Vector2(e + 1, h)), Iso.to_px(Vector2(e + 1, h + 0.8)), Iso.to_px(Vector2(e, h + 0.8))])
	mat.color = Color("c9584a")
	floor_layer.add_child(mat)
	var arrow := Polygon2D.new()
	arrow.polygon = PackedVector2Array([Iso.to_px(Vector2(e + 0.25, h + 0.25)), Iso.to_px(Vector2(e + 0.75, h + 0.25)), Iso.to_px(Vector2(e + 0.5, h + 0.65))])
	arrow.color = Color("fff4d6")
	floor_layer.add_child(arrow)

## Corta el arte en columnas de 16 px; cada una se ordena por su borde frontal y el orden de profundidad siempre es correcto.
func _strips(tex: Texture2D, src: Rect2, origin: Vector2, x: float, y: float, bw: float, bd: float, parent: Node, mat: Material = null, bias := 0.0, res := ArtDB.S) -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	var base := Iso.to_px(Vector2(x, y))
	var lft := Iso.to_px(Vector2(x, y + bd))
	var bot := Iso.to_px(Vector2(x + bw, y + bd))
	var rgt := Iso.to_px(Vector2(x + bw, y))
	var x0 := base.x - origin.x
	var top_y := base.y - origin.y
	var step := 16.0
	var first := fposmod(lft.x - x0, step)
	var cuts: Array[float] = [0.0]
	var c := first if first > 0 else step
	var wide := src.size.x / res
	while c < wide:
		cuts.append(c)
		c += step
	cuts.append(wide)
	for i in cuts.size() - 1:
		var a := cuts[i]
		var wd := cuts[i + 1] - a
		if wd <= 0: continue
		var mid := clampf(x0 + a + wd / 2.0, lft.x, rgt.x)
		var ky := lft.y + (mid - lft.x) / 2.0 if mid <= bot.x else bot.y - (mid - bot.x) / 2.0
		var s := Sprite2D.new()
		s.texture = tex
		s.region_enabled = true
		s.region_rect = Rect2(src.position + Vector2(a * res, 0), Vector2(wd * res, src.size.y))
		s.centered = false
		s.position = Vector2(x0 + a, ky + bias)
		s.scale = Vector2.ONE / res
		s.offset = Vector2(0, (top_y - ky - bias) * res)
		s.material = mat
		parent.add_child(s)
		out.append(s)
	return out

func _building(b: Dictionary) -> void:
	var m := ArtDB.building(b.art)
	var tex: Texture2D = load("res://assets/buildings/%s.png" % b.art)
	var origin := Vector2(m.ox, m.oy)
	var nodes := _strips(tex, Rect2(Vector2.ZERO, tex.get_size()), origin, b.x, b.y, b.w, b.d, entities)
	var lt: Texture2D = load("res://assets/buildings/%s_luz.png" % b.art)
	for s in _strips(lt, Rect2(Vector2.ZERO, lt.get_size()), Vector2(m.lx, m.ly), b.x, b.y, b.w, b.d, entities, _lit_mat, 0.02, 2.0):
		lights.append(s)
		nodes.append(s)
	covers.append({"nodes": nodes, "rect": Rect2(Iso.to_px(Vector2(b.x, b.y)) - origin, tex.get_size() * K).grow(-14), "x1": b.x + b.w, "y1": b.y + b.d, "a": 1.0})
	_shadow(m, b.x, b.y)
	block(b.x, b.y, b.w, b.d)
	doors.append(b)

## Atenúa el edificio que quede delante del jugador para no perderlo de vista.
func reveal(cell: Vector2, delta: float) -> void:
	var p := Iso.to_px(cell) - Vector2(0, 16)
	for c: Dictionary in covers:
		var hidden: bool = c.rect.has_point(p) and cell.x < c.x1 and cell.y < c.y1
		var a := move_toward(c.a, 0.35 if hidden else 1.0, delta * 3.5)
		if a == c.a: continue
		c.a = a
		for s: Sprite2D in c.nodes: s.self_modulate.a = a

func block(x: float, y: float, bw: float, bd: float, v := 1) -> void:
	for j in range(maxi(0, int(y)), mini(h, ceili(y + bd))):
		for i in range(maxi(0, int(x)), mini(w, ceili(x + bw))): blocked[j * w + i] = v

func _flat(pid: String, x: float, y: float) -> Sprite2D:
	var m := ArtDB.prop(pid)
	var s := Sprite2D.new()
	s.texture = load(ArtDB.PROP_TEX)
	s.region_enabled = true
	s.region_rect = ArtDB.region(pid)
	s.centered = false
	s.position = Iso.to_px(Vector2(x, y)) - Vector2(m.ox, m.oy)
	s.scale = Vector2(K, K)
	floor_layer.add_child(s)
	return s

func add_prop(pid: String, x: float, y: float, extra := {}) -> Array[Node]:
	var m := ArtDB.prop(pid)
	var nodes: Array[Node] = []
	if m.is_empty():
		push_error("Objeto sin arte: " + pid)
		return nodes
	if m.flat:
		nodes.append(_flat(pid, x, y))
	elif m.solid and m.w + m.d > 2:
		nodes.assign(_strips(load(ArtDB.PROP_TEX), ArtDB.region(pid), Vector2(m.ox, m.oy), x, y, m.w, m.d, entities))
	else:
		var s := Sprite2D.new()
		s.texture = load(ArtDB.PROP_TEX)
		s.region_enabled = true
		s.region_rect = ArtDB.region(pid)
		s.centered = false
		var at := Iso.to_px(Vector2(x + 0.5, y + 0.5))
		s.position = at
		s.scale = Vector2(K, K)
		s.offset = (Iso.to_px(Vector2(x, y)) - Vector2(m.ox, m.oy) - at) * ArtDB.S
		if pid in WINDY: s.material = wind()
		entities.add_child(s)
		nodes.append(s)
	var sh := _shadow(m, x, y)
	if sh: nodes.append(sh)
	if m.solid: block(x, y, m.w, m.d)
	if extra.has("act"): spots.append({"rect": Rect2(x, y, m.w, m.d), "label": extra.label, "act": extra.act})
	match pid:
		"farol": nodes.append(glow(Iso.to_px(Vector2(x + 0.5, y + 0.5)) - Vector2(0, 44), 1.5, Color("ffce7a")))
		"lampara": nodes.append(glow(Iso.to_px(Vector2(x + 0.5, y + 0.5)) - Vector2(0, 30), 1.2, Color("ffce7a")))
		"poste": nodes.append(glow(Iso.to_px(Vector2(x + 0.5, y + 0.5)) - Vector2(0, 64), 1.7, Color("ffd9a0")))
	return nodes

const WINDY := ["palma", "framboyan", "mango"]
static func wind() -> ShaderMaterial:
	if _wind == null:
		_wind = ShaderMaterial.new()
		_wind.shader = load("res://world/viento.gdshader")
	return _wind

func glow(at: Vector2, size: float, c: Color) -> Sprite2D:
	var g := Sprite2D.new()
	g.texture = load("res://assets/ui/brillo.png")
	g.position = at
	g.scale = Vector2(size, size)
	g.modulate = Color(c, 0.5)
	g.material = _add_mat
	g.z_index = 5
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(g)
	lights.append(g)
	return g

func _wires() -> void:
	var groups: Array = []
	var cur: Array = []
	for p: Array in def.wires:
		if p[0] < 0:
			groups.append(cur)
			cur = []
		else: cur.append(p)
	groups.append(cur)
	for g: Array in groups:
		for i in g.size() - 1:
			for k in 3:
				var off := Vector2((k - 1) * 5.0, (k - 1) * -2.5 - 76.0 + (8 if k == 1 else 0))
				var a := Iso.to_px(Vector2(g[i][0] + 0.5, g[i][1] + 0.5)) + off
				var b := Iso.to_px(Vector2(g[i + 1][0] + 0.5, g[i + 1][1] + 0.5)) + off
				var l := Line2D.new()
				l.width = 0.55
				l.antialiased = true
				l.default_color = Color(0.09, 0.09, 0.11, 0.8)
				l.z_index = 3
				for t in 13:
					var f := t / 12.0
					l.add_point(a.lerp(b, f) + Vector2(0, sin(f * PI) * (9.0 + k * 3.0)))
				add_child(l)

func _border() -> void:
	# vegetación fuera del área transitable para que el mundo no termine en un corte
	for i in 90:
		var a := Painter.hash2(i, 11)
		var b := Painter.hash2(i, 23)
		var x := a * (w + 20) - 10
		var y := b * (h + 20) - 10
		if x > -1.5 and x < w + 0.5 and y > -1.5 and y < h + 0.5: continue
		if kind(clampi(int(x), 0, w - 1), clampi(int(y), 0, h - 1)) != "hierba": continue
		add_prop(["palma", "mango", "framboyan", "arbusto"][i % 4], floorf(x), floorf(y))

func solid(x: int, y: int) -> bool:
	if not exterior and y == h and x == int(def.exit): return false
	return x < 0 or y < 0 or x >= w or y >= h or blocked[y * w + x] != 0

func free_at(c: Vector2, r := 0.24) -> bool:
	return not (solid(floori(c.x - r), floori(c.y - r)) or solid(floori(c.x + r), floori(c.y - r)) \
		or solid(floori(c.x - r), floori(c.y + r)) or solid(floori(c.x + r), floori(c.y + r)))

## Mueve con deslizamiento por ejes; nunca atraviesa casillas sólidas.
func slide(from: Vector2, delta: Vector2) -> Vector2:
	var p := from
	var steps := maxi(1, ceili(delta.length() / 0.2))
	var d := delta / steps
	for i in steps:
		if free_at(p + Vector2(d.x, 0)): p.x += d.x
		if free_at(p + Vector2(0, d.y)): p.y += d.y
	return p

func update_astar() -> void:
	astar.update()
	for y in h + 1:
		for x in w: astar.set_point_solid(Vector2i(x, y), solid(x, y))

func nearest_free(c: Vector2i) -> Vector2i:
	if not solid(c.x, c.y): return c
	for r in range(1, 8):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and not solid(c.x + dx, c.y + dy): return c + Vector2i(dx, dy)
	return Vector2i(-1, -1)

func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var s := nearest_free(Vector2i(a.floor()))
	var e := nearest_free(Vector2i(b.floor()))
	var out := PackedVector2Array()
	if s.x < 0 or e.x < 0 or not astar.is_in_boundsv(s) or not astar.is_in_boundsv(e): return out
	for p in astar.get_id_path(s, e, true): out.append(Vector2(p) + Vector2(0.5, 0.5))
	return out

func spawn_point() -> Vector2:
	return Vector2(float(def.get("exit", 5)) + 0.5, h - 0.6)

## Muebles de la vivienda y equipamiento de negocios: se reconstruyen al cambiar.
func refresh_dynamic() -> void:
	for n in home_nodes:
		lights.erase(n)
		n.queue_free()
	home_nodes.clear()
	spots = spots.filter(func(s: Dictionary) -> bool: return not s.has("dynamic"))
	blocked.fill(0)
	for b: Dictionary in def.get("buildings", []): block(b.x, b.y, b.w, b.d)
	for p: Array in def.get("props", []):
		var m := ArtDB.prop(p[0])
		if m.solid: block(p[1], p[2], m.w, m.d)
	if def.has("home"):
		var list: Array = Sim.housing.placed(def.home)
		for i in list.size():
			var f: Dictionary = list[i]
			var it: Dictionary = Content.items[f.id]
			home_nodes.append_array(add_prop(f.id, f.x, f.y))
			if it.has("act"):
				spots.append({"rect": Rect2(f.x, f.y, it.furn.w, it.furn.d), "label": it.label, "act": it.act, "dynamic": true})
	if def.has("local"): _furnish_local(def.local)
	update_astar()

const LOCAL_LAYOUT := {
	"colmado": [["estanteria", 0, 0], ["estanteria", 2, 0], ["refrigerador", 7, 0], ["sacos", 7, 3]],
	"cafeteria": [["cafetera", 0, 0], ["refrigerador", 7, 0], ["mesa_redonda", 6, 3], ["mesa_redonda", 1, 5]],
	"barberia": [["espejo", 0, 0], ["silla_barbero", 5, 1], ["espejo", 5, 0], ["sofa", 0, 5]],
	"computadoras": [["exhibidor", 0, 0], ["exhibidor", 2, 0], ["pcs", 6, 3], ["computadora", 5, 0]],
	"restaurante": [["estufa", 7, 0], ["nevera", 6, 0], ["mesa_redonda", 6, 3], ["mesa_redonda", 1, 5], ["mesa_redonda", 6, 5]],
	"transporte": [["herramientas", 0, 0], ["llantas", 3, 0], ["motor_est", 5, 3], ["archivo", 7, 0]],
	"diseno": [["cubiculo", 0, 0], ["computadora", 5, 0], ["mesa_redonda", 6, 3], ["planta", 7, 0]],
	"software": [["cubiculo", 0, 0], ["cubiculo", 5, 0], ["cubiculo", 5, 3], ["planta", 7, 5]]}

func _furnish_local(local: String) -> void:
	var b: Dictionary = Sim.business.at(local)
	var list: Array = [["mostrador", 2, 2]]
	if not b.is_empty():
		list.append_array(LOCAL_LAYOUT.get(b.type, []))
		if "ambiente" in b.upgrades: list.append_array([["planta", 4, 0], ["radio", 7, 6]])
		if "equipo" in b.upgrades: list.append(["archivo", 0, 3])
		if "almacen" in b.upgrades: list.append(["cajas", 0, 4])
	for p: Array in list:
		home_nodes.append_array(add_prop(p[0], p[1], p[2]))
	spots.append({"rect": Rect2(2, 2, 2, 1), "label": "Administrar" if b else "Ver local", "act": {"type": "business", "local": local}, "dynamic": true})

func set_night(k: float) -> void:
	for l in lights:
		l.visible = k > 0.02
		l.self_modulate.a = k
