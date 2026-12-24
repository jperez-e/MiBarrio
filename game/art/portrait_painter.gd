class_name PortraitPainter
extends RefCounted
## Retrato para diálogos y fichas: la misma cabeza de la figura, de cerca, con tres estados de ánimo.

const S := 224
static var _cache := {}

static func texture(look: Dictionary, mood := "") -> Texture2D:
	var key := str(look) + mood
	if not _cache.has(key):
		if _cache.size() > 60: _cache.clear()
		_cache[key] = ImageTexture.create_from_image(paint(look, mood))
	return _cache[key]

static func paint(look: Dictionary, mood := "") -> Image:
	var d := "v" if look.get("dress", false) else "n"
	return CharPainter.stack(["r_piel_%s%d" % [mood, CharPainter.idx(look, "skin", 6, 2)], "r_camisa_%s%d" % [d, CharPainter.idx(look, "shirt", 10)]] + CharPainter.head_layers(look).map(func(n: String) -> String: return "r_" + n))
