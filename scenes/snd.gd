extends Node
# 音の係（自動で読みこまれる「Snd」）。どの画面からでも Snd.sfx("click") / Snd.bgm("day") で鳴らせる。
# 音は tools/make_sounds.py で作ったもの（sfx/・bgm/）。

const SFX_VOL := {"tap": -10.0, "sizzle": -6.0, "paper": -3.0, "suzu": -4.0}
var on := true
var players: Array = []
var next := 0
var cache := {}
var music: AudioStreamPlayer
var music_name := ""


func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	music = AudioStreamPlayer.new()
	music.volume_db = -9.0
	add_child(music)


func _load(path: String) -> AudioStream:
	if not cache.has(path):
		cache[path] = load(path) if ResourceLoader.exists(path) else null
	return cache[path]


func sfx(name: String, pitch := 1.0) -> void:
	if not on:
		return
	var st := _load("res://sfx/%s.wav" % name)
	if st == null:
		return
	var p: AudioStreamPlayer = players[next]
	next = (next + 1) % players.size()
	p.stream = st
	p.pitch_scale = pitch
	p.volume_db = SFX_VOL.get(name, 0.0)
	p.play()


# できばえの点（0〜3）に合わせた音
func grade(pts: int) -> void:
	sfx(["miss", "miss", "ok", "good"][clampi(pts, 0, 3)])


func bgm(name: String) -> void:
	if name == music_name:
		return
	music_name = name
	if name == "":
		music.stop()
		return
	music.stream = _load("res://bgm/%s.wav" % name)
	# BGM はくり返す（wav の最初から最後まで）
	var w := music.stream as AudioStreamWAV
	if w and w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	if on and music.stream:
		music.play()


func toggle() -> void:
	on = not on
	if on:
		if music_name != "" and music.stream:
			music.play()
		sfx("click")
	else:
		music.stop()
		for p in players:
			p.stop()
