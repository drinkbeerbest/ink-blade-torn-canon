extends Node
## 音频：WAV 音效池 + 双轨音乐交叉淡化

var _players: Array[AudioStreamPlayer] = []
var _sfx: Dictionary = {}
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_cur := ""
var _use_a := true
var music_vol := 0.55
var sfx_vol := 0.8

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	add_child(_music_a)
	add_child(_music_b)
	_music_a.volume_db = linear_to_db(music_vol)
	_music_b.volume_db = linear_to_db(music_vol)

func _load_sfx(n: String) -> AudioStream:
	if _sfx.has(n):
		return _sfx[n]
	var path := "res://assets/audio/" + n + ".wav"
	if ResourceLoader.exists(path):
		_sfx[n] = load(path)
	else:
		_sfx[n] = null
	return _sfx[n]

func play(n: String, pitch_var := 0.06, vol := 1.0) -> void:
	var s := _load_sfx(n)
	if s == null:
		return
	for p in _players:
		if not p.playing:
			p.stream = s
			p.pitch_scale = randf_range(1.0 - pitch_var, 1.0 + pitch_var)
			p.volume_db = linear_to_db(sfx_vol * vol)
			p.play()
			return

func play_music(n: String) -> void:
	if n == _music_cur:
		return
	_music_cur = n
	var path := "res://assets/audio/music_" + n + ".wav"
	if not ResourceLoader.exists(path):
		return
	var s: AudioStream = load(path)
	var from := _music_a if _use_a else _music_b
	var to := _music_b if _use_a else _music_a
	_use_a = not _use_a
	to.stream = s
	to.volume_db = linear_to_db(0.001)
	to.play()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(to, "volume_db", linear_to_db(music_vol), 1.2)
	tw.tween_property(from, "volume_db", linear_to_db(0.001), 1.2)
	tw.chain().tween_callback(from.stop)

func stop_music() -> void:
	_music_cur = ""
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_music_a, "volume_db", linear_to_db(0.001), 0.8)
	tw.tween_property(_music_b, "volume_db", linear_to_db(0.001), 0.8)