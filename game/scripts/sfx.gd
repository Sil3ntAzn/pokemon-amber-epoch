extends Node
## Autoload "Sfx": plays the synthesized WAVs in res://audio (made by tools/make-sounds.py).

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _last := {}
var _music: AudioStreamPlayer
var _music_name := ""
var _jingle_seq := 0
var muted := false
var music_vol := 1.0   # Options sliders (0..1), kept in user://settings.cfg for every save
var sfx_vol := 1.0
const MUSIC_DB := -7.5
const POOL := 14
const MIN_GAP := 0.045


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	var cf := ConfigFile.new()
	if cf.load("user://settings.cfg") == OK:
		music_vol = float(cf.get_value("audio", "music", 1.0))
		sfx_vol = float(cf.get_value("audio", "sfx", 1.0))
	_music.volume_db = _music_db()
	_music.finished.connect(_on_music_done)


func _stream(sname: String) -> AudioStream:
	if not _streams.has(sname):
		var ogg := "res://audio/%s.ogg" % sname
		var wav := "res://audio/%s.wav" % sname
		if ResourceLoader.exists(ogg):
			_streams[sname] = load(ogg)
		elif ResourceLoader.exists(wav):
			_streams[sname] = load(wav)
		else:
			_streams[sname] = null
	return _streams[sname]


func play(sname: String, vol_db := 0.0, pitch_var := 0.06) -> void:
	if muted:
		return
	var s := _stream(sname)
	if s == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(sname, -1.0)) < MIN_GAP:
		return
	_last[sname] = now
	for p in _pool:
		if not p.playing:
			p.stream = s
			p.volume_db = vol_db - 4.0 + linear_to_db(maxf(0.001, sfx_vol))
			p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
			p.play()
			return


func music(mname: String) -> void:
	if mname == _music_name and _music.playing and not _music.stream_paused:
		return
	_jingle_seq += 1
	_music_name = mname
	_music.stop()
	_music.stream_paused = false
	_music.pitch_scale = 1.0   # a new theme always starts at normal speed (music_rush resets)
	_music.volume_db = _music_db()
	if mname == "":
		return
	var s := _stream(mname)
	if s and not muted:
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		_music.stream = s
		_music.play()


## A short fanfare (catch, level-up...): the music pauses, the jingle plays, then the music carries on.
func jingle(jname: String, vol_db := 0.0) -> void:
	if muted:
		return
	var s := _stream(jname)
	if s == null:
		return
	_jingle_seq += 1
	var tok := _jingle_seq
	_music.stream_paused = true
	play(jname, vol_db, 0.0)
	await get_tree().create_timer(s.get_length() + 0.25).timeout
	if tok == _jingle_seq:
		_music.stream_paused = false


## Battle Tower Sudden Death: the music speeds up and climbs in pitch together (0 = normal, 1 = the last second).
func music_rush(progress: float) -> void:
	_music.pitch_scale = lerpf(1.0, 1.16, clampf(progress, 0.0, 1.0))   # ~2.5 semitones and ~16% faster at the end


## Dip the music for a moment (a legend ascending), then bring it back.
func duck(db := -12.0, hold := 1.6) -> void:
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", _music_db() + db, 0.2)
	tw.tween_interval(hold)
	tw.tween_property(_music, "volume_db", _music_db(), 0.4)


func _music_db() -> float:
	return MUSIC_DB + linear_to_db(maxf(0.001, music_vol))


## Options sliders: 0..1 each, saved at once.
func set_volumes(music_v: float, sfx_v: float) -> void:
	music_vol = clampf(music_v, 0.0, 1.0)
	sfx_vol = clampf(sfx_v, 0.0, 1.0)
	_music.volume_db = _music_db()
	var cf := ConfigFile.new()
	cf.load("user://settings.cfg")
	cf.set_value("audio", "music", music_vol)
	cf.set_value("audio", "sfx", sfx_vol)
	cf.save("user://settings.cfg")


func set_muted(m: bool) -> void:
	muted = m
	if m:
		_music.stop()
	else:
		var n := _music_name
		_music_name = ""
		music(n)


## Play at a fixed pitch (a fainting critter's cry is played low and slow).
func play_pitched(sname: String, pitch: float, vol_db := 0.0) -> void:
	if muted:
		return
	var s := _stream(sname)
	if s == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = s
			p.pitch_scale = pitch
			p.volume_db = vol_db + linear_to_db(maxf(0.001, sfx_vol))
			p.play()
			return


## A theme with an intro (music_x.wav) carries on with its loop part (music_x_loop.wav) if there is one.
## OGG tracks from the overhauled soundtrack loop seamlessly without falling back to legacy WAV loops.
func _on_music_done() -> void:
	var lp_ogg := "res://audio/%s_loop.ogg" % _music_name
	var self_ogg := "res://audio/%s.ogg" % _music_name
	if ResourceLoader.exists(lp_ogg):
		_music.stream = _stream(_music_name + "_loop")
	elif not ResourceLoader.exists(self_ogg):
		var lp := _stream(_music_name + "_loop")
		if lp:
			_music.stream = lp
	_music.play()
