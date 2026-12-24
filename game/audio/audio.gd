extends Node
## Audio modular: buses Música, Efectos y Ambiente. Los sonidos los sintetiza tools/gen_audio.gd (originales del proyecto).

const BUSES := {"Musica": "vol_music", "Efectos": "vol_sfx", "Ambiente": "vol_ambient"}
var _sfx: Array[AudioStreamPlayer] = []
var _amb: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _music: AudioStreamPlayer
var _cache := {}
var _i := 0
var _amb_id := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b: String in BUSES:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	for i in 8: _sfx.append(_player("Efectos"))
	_amb = _player("Ambiente")
	_rain = _player("Ambiente")
	_music = _player("Musica")
	for loop: AudioStreamPlayer in [_amb, _rain, _music]: loop.finished.connect(loop.play)
	Bus.settings_changed.connect(apply)
	apply()

func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(float(Settings.get_v("vol_master"))))
	AudioServer.set_bus_mute(0, Settings.get_v("mute"))
	for b: String in BUSES:
		var i := AudioServer.get_bus_index(b)
		var v := float(Settings.get_v(BUSES[b]))
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, v)))
		AudioServer.set_bus_mute(i, v <= 0.001)

func _stream(id: String) -> AudioStream:
	if not _cache.has(id):
		var p := "res://assets/audio/%s.wav" % id
		_cache[id] = load(p) if ResourceLoader.exists(p) else null
	return _cache[id]

func play(id: String, db := 0.0) -> void:
	var s := _stream(id)
	if s == null: return
	_i = (_i + 1) % _sfx.size()
	_sfx[_i].stream = s
	_sfx[_i].volume_db = db
	_sfx[_i].pitch_scale = randf_range(0.94, 1.06) if id == "paso" else 1.0
	_sfx[_i].play()

## place: "calle", "interior" o "" (silencio)
func ambience(place: String, night := false, rain := false) -> void:
	var id := "" if place == "" else ("amb_interior" if place == "interior" else ("amb_noche" if night else "amb_dia"))
	if id != _amb_id:
		_amb_id = id
		_amb.stop()
		if id and _stream(id):
			_amb.stream = _stream(id)
			_amb.play()
	if rain and not _rain.playing and _stream("lluvia"):
		_rain.stream = _stream("lluvia")
		_rain.play()
	elif not rain: _rain.stop()
	_rain.volume_db = -14.0 if place == "interior" else -4.0

## Canal de música preparado: suena si el propietario añade una pista autorizada en assets/audio/musica.ogg
func music(on: bool) -> void:
	var p := "res://assets/audio/musica.ogg"
	if on and ResourceLoader.exists(p):
		_music.stream = load(p)
		_music.play()
	else: _music.stop()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED: AudioServer.set_bus_mute(0, true)
	elif what == NOTIFICATION_APPLICATION_RESUMED: apply()
