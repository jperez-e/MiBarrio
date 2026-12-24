extends Node
func _ready() -> void:
	var bad := 0
	var n := 0
	var st := ["res://"]
	while not st.is_empty():
		var d: String = st.pop_back()
		for s in DirAccess.get_directories_at(d):
			if not s.begins_with("."): st.append(d.path_join(s))
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				n += 1
				var g := load(d.path_join(f)) as GDScript
				if g == null or not (g.can_instantiate() or g.is_abstract()):
					bad += 1
					print("NO COMPILA: ", d.path_join(f))
	print("scripts=%d malos=%d" % [n, bad])
	get_tree().quit(bad)
