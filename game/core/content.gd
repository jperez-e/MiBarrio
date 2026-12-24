extends Node
## Carga las definiciones de contenido (data/*.json). Añadir contenido no exige tocar los sistemas.

var items: Dictionary
var npcs: Dictionary
var jobs: Dictionary
var careers: Dictionary
var subjects: Dictionary
var businesses: Dictionary
var quests: Dictionary
var events: Dictionary
var maps: Dictionary
var homes: Dictionary
var vehicles: Dictionary
var backgrounds: Dictionary
var dialogues: Dictionary
var shops: Dictionary
var questions: Dictionary

const FILES := ["items", "npcs", "jobs", "careers", "subjects", "businesses", "quests", "events",
	"maps", "homes", "vehicles", "backgrounds", "dialogues", "shops", "questions"]

func _init() -> void:
	for f in FILES:
		set(f, load_json("res://data/%s.json" % f))

func load_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if text.is_empty() or json.parse(text) != OK:
		push_error("JSON inválido %s: línea %d %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	return json.data

func item_name(id: String) -> String:
	return items.get(id, {}).get("name", id)

func npc_name(id: String) -> String:
	return npcs.get(id, {}).get("name", id)
