extends Node
## Preferencias del dispositivo (no pertenecen a una partida).

const PATH := "user://settings.cfg"
var values := {
	"vol_master": 0.8, "vol_music": 0.6, "vol_sfx": 0.8, "vol_ambient": 0.6, "mute": false,
	"fps": 60, "quality": 2, "time_scale": 1.0,
	"touch_scale": 1.0, "touch_swap": false, "touch_margin": 0.0, "touch_opacity": 0.75,
	"show_fps": false, "text_scale": 1.0, "vibrate": true, "guide": true,
}

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for k in values:
			var v: Variant = cfg.get_value("s", k, values[k])
			if typeof(v) == typeof(values[k]) or (v is float and values[k] is int) or (v is int and values[k] is float):
				values[k] = v
	apply.call_deferred()

func get_v(k: String) -> Variant:
	return values[k]

func set_v(k: String, v: Variant) -> void:
	values[k] = v
	apply()
	var cfg := ConfigFile.new()
	for key in values:
		cfg.set_value("s", key, values[key])
	cfg.save(PATH)

func apply() -> void:
	Engine.max_fps = int(values.fps)
	Bus.settings_changed.emit()

func buzz(ms := 25) -> void:
	if values.vibrate and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
