class_name Iso
extends RefCounted
## Conversión entre casillas del mapa y píxeles.

static func to_px(c: Vector2) -> Vector2:
	return Vector2((c.x - c.y) * 16.0, (c.x + c.y) * 8.0)

static func to_cell(p: Vector2) -> Vector2:
	return Vector2((p.x / 16.0 + p.y / 8.0) / 2.0, (p.y / 8.0 - p.x / 16.0) / 2.0)
