extends Node
## Lightweight mobile SFX — synthesized one-shots (no external audio assets required).

var gun_player: AudioStreamPlayer3D
var hit_player: AudioStreamPlayer3D
var ambient_player: AudioStreamPlayer
var foot_player: AudioStreamPlayer

func _ready() -> void:
	gun_player = AudioStreamPlayer3D.new()
	gun_player.max_distance = 80.0
	gun_player.unit_size = 2.0
	add_child(gun_player)
	hit_player = AudioStreamPlayer3D.new()
	hit_player.max_distance = 40.0
	add_child(hit_player)
	ambient_player = AudioStreamPlayer.new()
	ambient_player.volume_db = -18.0
	add_child(ambient_player)
	foot_player = AudioStreamPlayer.new()
	foot_player.volume_db = -12.0
	add_child(foot_player)
	ambient_player.stream = _make_noise(2.0, 0.08, 400.0)
	ambient_player.play()

func play_gunshot(at: Vector3) -> void:
	gun_player.global_position = at
	gun_player.stream = _make_noise(0.08, 0.55, 2200.0)
	gun_player.play()

func play_hit(at: Vector3) -> void:
	hit_player.global_position = at
	hit_player.stream = _make_noise(0.05, 0.35, 900.0)
	hit_player.play()

func play_footstep() -> void:
	if foot_player.playing:
		return
	foot_player.stream = _make_noise(0.04, 0.2, 180.0)
	foot_player.play()

func _make_noise(duration: float, amplitude: float, pitch_hz: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var n := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var step := TAU * pitch_hz / sample_rate
	for i in n:
		var t := float(i) / float(n)
		var env := exp(-t * 8.0) * amplitude
		var sample := sin(phase) * env + (randf() * 2.0 - 1.0) * env * 0.35
		phase += step
		var s := int(clamp(sample, -1.0, 1.0) * 32767.0)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream
