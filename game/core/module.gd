class_name SimModule
extends RefCounted
## Base de los módulos de simulación: serializa las variables listadas en fields().

func fields() -> Array[String]:
	return []

func to_dict() -> Dictionary:
	var d := {}
	for f in fields():
		var v: Variant = get(f)
		d[f] = v.duplicate(true) if v is Dictionary or v is Array else v
	return d

func from_dict(d: Dictionary) -> void:
	for f in fields():
		if not d.has(f):
			continue
		var cur: Variant = get(f)
		var v: Variant = d[f]
		if cur is int:
			if v is float or v is int: set(f, int(v))
		elif cur is float:
			if v is float or v is int: set(f, float(v))
		elif cur is Array:
			if v is Array: (cur as Array).assign(v)
		elif typeof(cur) == typeof(v):
			set(f, v)
