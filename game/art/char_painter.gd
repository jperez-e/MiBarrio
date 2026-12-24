class_name CharPainter
extends RefCounted
## Combina las capas prediseñadas (piel, ropa, pelo) de un personaje en su hoja de animación.
## Hoja: 10 columnas (quieto, 8 pasos, montado) x 2 filas (de frente, de espaldas), a S píxeles por unidad.

const W := 24
const H := 36
const S := 4
const COLS := 10
const RIDE := 9
const SKINS := [Color("f0c8a2"), Color("dca67c"), Color("c48a5a"), Color("a56c42"), Color("7d4c30"), Color("57341f")]
const HAIRS := [Color("1c1514"), Color("3d2519"), Color("6a3e22"), Color("a67a3c"), Color("9c9895"), Color("7c3450"), Color("2c5478")]
const SHIRTS := [Color("2f8c80"), Color("cf4c2a"), Color("e6e2d8"), Color("d98f34"), Color("3c64a0"), Color("c24c78"), Color("6a52ac"), Color("65883f"), Color("303238"), Color("b23c38")]
const PANTS := [Color("33496f"), Color("45454d"), Color("80633f"), Color("625236"), Color("292a34"), Color("8f4736")]
const STYLES := ["corto", "degradado", "afro", "rizos", "trenzas", "largo", "mono", "corto_l", "calvo", "gorra"]
const STYLE_NAMES := {"corto": "Corto", "degradado": "Degradado", "afro": "Afro", "rizos": "Rizos", "trenzas": "Trenzas", "largo": "Largo", "mono": "Moño", "corto_l": "Melena", "calvo": "Rapado", "gorra": "Gorra"}
static var _cache := {}
static var _layers := {}

static func sheet(look: Dictionary) -> Texture2D:
	var key := str(look)
	if not _cache.has(key):
		if _cache.size() > 90: _cache.clear() # los transeúntes al azar no se acumulan sin límite
		_cache[key] = ImageTexture.create_from_image(paint(look))
	return _cache[key]

static func idx(look: Dictionary, key: String, n: int, def := 0) -> int: return posmod(int(look.get(key, def)), n)

static func layer(name: String) -> Image:
	if not _layers.has(name): _layers[name] = load("res://assets/personas/%s.png" % name)
	return _layers[name]

static func stack(names: Array) -> Image:
	var out := layer(names[0]).duplicate() as Image
	var r := Rect2i(Vector2i.ZERO, out.get_size())
	for i in range(1, names.size()): out.blend_rect(layer(names[i]), r, Vector2i.ZERO)
	return out

static func paint(look: Dictionary) -> Image:
	var d := "v" if look.get("dress", false) else "n"
	return stack(["piel_%s%d" % [d, idx(look, "skin", 6, 2)], "pantalon_%s%d" % [d, 0 if d == "v" else idx(look, "pants", 6)], "camisa_%s%d" % [d, idx(look, "shirt", 10)]] + head_layers(look))

static func head_layers(look: Dictionary) -> Array:
	var h := idx(look, "hair_color", 7)
	var st := str(look.get("hair", "corto"))
	var out := []
	if look.get("beard", false): out.append("barba_%d" % h)
	if st != "calvo": out.append("pelo_%s_%d" % [st, h])
	if look.get("glasses", false): out.append("lentes_0")
	if st == "gorra": out.append("gorra_%d" % idx(look, "shirt", 10))
	return out
