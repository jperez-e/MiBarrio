class_name ArtDB
extends RefCounted
## Acceso a atlas, edificios e iconos.

static var _props := {}
static var _buildings := {}
static var _interiors := {}
static var _icons := {}
static var _icon_tex := {}
const PROP_TEX := "res://assets/props/objetos.png"

static func _json(p: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(p))

static func prop(id: String) -> Dictionary:
	if _props.is_empty(): _props = _json("res://assets/props/meta.json")
	return _props.get(id, {})

static func building(id: String) -> Dictionary:
	if _buildings.is_empty(): _buildings = _json("res://assets/buildings/meta.json")
	return _buildings[id]

static func interior(id: String) -> Dictionary:
	if _interiors.is_empty(): _interiors = _json("res://assets/interiors/meta.json")
	return _interiors[id]

static func region(id: String) -> Rect2:
	var r: Array = prop(id).r
	return Rect2(r[0], r[1], r[2], r[3])

static func icon(id: String) -> Texture2D:
	if _icons.is_empty(): _icons = _json("res://assets/ui/iconos.json")
	if not _icon_tex.has(id):
		var t := AtlasTexture.new()
		if _icons.has(id):
			t.atlas = load("res://assets/ui/iconos.png")
			t.region = Rect2(_icons[id][0], _icons[id][1], 26, 26)
		elif not prop(id).is_empty():
			t.atlas = load(PROP_TEX)
			t.region = region(id)
		else:
			return null
		_icon_tex[id] = t
	return _icon_tex[id]

static var _big := {}

## Versión ampliada ×2 sin suavizado para botones (Button no amplía iconos por encima de su tamaño).
static func icon_big(id: String) -> Texture2D:
	if not _big.has(id):
		var t := icon(id)
		if t == null: return null
		var im := t.get_image()
		im.resize(im.get_width() * 2, im.get_height() * 2, Image.INTERPOLATE_NEAREST)
		_big[id] = ImageTexture.create_from_image(im)
	return _big[id]

static func item_icon(id: String) -> Texture2D:
	return icon(id)
