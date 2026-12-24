extends SceneTree
## Sintetiza los efectos de sonido originales. Uso: godot --headless --path game -s res://tools/gen_audio.gd

const R := 22050
var rng := RandomNumberGenerator.new()

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/audio")
	rng.seed = 11
	tone("clic", 0.05, func(t: float) -> float: return sin(TAU * 900 * t) * exp(-t * 90) * 0.5)
	tone("moneda", 0.35, func(t: float) -> float: return (sin(TAU * (988 if t < 0.07 else 1319) * t) * 0.35 + sin(TAU * (988 if t < 0.07 else 1319) * 2 * t) * 0.1) * exp(-t * 9))
	tone("gasto", 0.2, func(t: float) -> float: return sin(TAU * (440 - t * 700) * t) * exp(-t * 16) * 0.4)
	tone("mensaje", 0.4, func(t: float) -> float: return sin(TAU * (784 if t < 0.12 else 1047) * t) * exp(-fmod(t, 0.12 if t < 0.12 else 1.0) * 8) * 0.35)
	tone("acierto", 0.35, func(t: float) -> float: return _notes(t, [523, 659, 784], 0.08) * 0.35)
	tone("error", 0.3, func(t: float) -> float: return signf(sin(TAU * (196 - t * 120) * t)) * exp(-t * 9) * 0.16)
	tone("logro", 0.9, func(t: float) -> float: return _notes(t, [523, 659, 784, 1047, 1319], 0.1) * 0.35)
	tone("puerta", 0.25, func(t: float) -> float: return (rng.randf() - 0.5) * exp(-t * 28) * 0.7 + sin(TAU * 110 * t) * exp(-t * 18) * 0.5)
	tone("paso", 0.07, func(t: float) -> float: return (rng.randf() - 0.5) * exp(-t * 70) * 0.5 + sin(TAU * 95 * t) * exp(-t * 55) * 0.3)
	tone("comer", 0.35, func(t: float) -> float: return (rng.randf() - 0.5) * exp(-fmod(t, 0.12) * 45) * 0.5)
	tone("teclado", 0.25, func(t: float) -> float: return (rng.randf() - 0.5) * exp(-fmod(t, 0.06) * 90) * 0.45)
	tone("canasta", 0.5, func(t: float) -> float: return (rng.randf() - 0.5) * sin(minf(1, t * 8) * PI / 2) * exp(-t * 9) * 0.5 + _notes(t, [784, 1047], 0.09) * 0.25)
	tone("aro", 0.3, func(t: float) -> float: return (sin(TAU * 410 * t) + sin(TAU * 673 * t) * 0.6) * exp(-t * 14) * 0.35)
	tone("bocina", 0.35, func(t: float) -> float: return (sin(TAU * 392 * t) + sin(TAU * 494 * t)) * 0.2 * minf(1, t * 40) * minf(1, (0.35 - t) * 20))
	tone("motor", 0.5, func(t: float) -> float: return signf(sin(TAU * (60 + t * 90) * t)) * 0.16 * minf(1, (0.5 - t) * 6))
	loop("amb_dia", 8.0, _day)
	loop("amb_noche", 6.0, _night)
	loop("amb_interior", 5.0, _inside)
	loop("lluvia", 4.0, _rain)
	print("AUDIO OK")
	quit()

func _notes(t: float, n: Array, st: float) -> float:
	var i := mini(int(t / st), n.size() - 1)
	return (sin(TAU * n[i] * t) + sin(TAU * n[i] * 2 * t) * 0.25) * exp(-(t - i * st) * 7)

var _lp := 0.0
var _lp2 := 0.0
func _hum(k: float) -> float:
	_lp += ((rng.randf() - 0.5) - _lp) * k
	_lp2 += (_lp - _lp2) * k
	return _lp2

func _chirp(t: float, at: float, f: float, n: int) -> float:
	var v := 0.0
	for i in n:
		var u := t - at - i * 0.13
		if u > 0 and u < 0.09: v += sin(TAU * (f + sin(u * 90) * 260) * u) * sin(u / 0.09 * PI)
	return v

func _day(t: float) -> float:
	return _hum(0.05) * 1.1 + _chirp(t, 0.8, 3100, 3) * 0.06 + _chirp(t, 3.4, 2600, 2) * 0.05 + _chirp(t, 5.9, 3400, 4) * 0.05

func _night(t: float) -> float:
	var c := sin(TAU * 4100 * t) * maxf(0, sin(TAU * 14 * t)) * (1.0 if fmod(t, 1.5) < 0.8 else 0.0) * 0.03
	var coqui := 0.0
	for at in [0.6, 2.6, 4.5]:
		var u: float = t - at
		if u > 0 and u < 0.1: coqui += sin(TAU * 1500 * u) * sin(u / 0.1 * PI)
		elif u > 0.16 and u < 0.36: coqui += sin(TAU * 2500 * u) * sin((u - 0.16) / 0.2 * PI)
	return _hum(0.03) * 0.8 + c + coqui * 0.045

func _inside(t: float) -> float:
	return _hum(0.02) * 0.9 + sin(TAU * 60 * t) * 0.008

func _rain(_t: float) -> float:
	return _hum(0.5) * 0.6 + (rng.randf() - 0.5) * 0.07

func tone(id: String, dur: float, f: Callable) -> void:
	_write(id, dur, f, false)

func loop(id: String, dur: float, f: Callable) -> void:
	_write(id, dur, f, true)

func _write(id: String, dur: float, f: Callable, looped: bool) -> void:
	var n := int(dur * R)
	var fade := R / 4 if looped else 0
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	_lp = 0.0
	_lp2 = 0.0
	for i in n + fade: raw[i] = f.call(i / float(R))
	for i in fade: # empalme sin salto
		var k := i / float(fade)
		raw[i] = raw[i] * k + raw[n + i] * (1.0 - k)
	var b := PackedByteArray()
	b.resize(n * 2)
	for i in n: b.encode_s16(i * 2, int(clampf(raw[i] * minf(1.0, (n - i) / 60.0 if not looped else 1.0), -1, 1) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = R
	w.data = b
	w.save_to_wav("res://assets/audio/%s.wav" % id)
