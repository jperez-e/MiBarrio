extends CanvasLayer
## Transiciones entre pantallas y ciclo de vida de la aplicación.

var _rect: ColorRect
var busy := false

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color(0.07, 0.13, 0.17, 0)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)

func fade(to: float, t := 0.22) -> void:
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP if to > 0 else Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(_rect, "color:a", to, t)
	await tw.finished

func goto(scene: String) -> void:
	if busy:
		return
	busy = true
	await fade(1.0)
	get_tree().change_scene_to_file(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	busy = false
	await fade(0.0)

func start_game() -> void:
	goto("res://world/game.tscn")

func to_menu() -> void:
	Sim.active = false
	Sim.running = false
	goto("res://ui/main_menu.tscn")

func quit() -> void:
	if Sim.active:
		Save.save_game()
	Diag.clean_exit()
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED and Sim.active:
		Save.save_game()
