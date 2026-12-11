extends Node
## Autoload "Audio": plays short sound effects from res://audio/<name>.wav

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _cache := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(sfx: String, gain_db: float = 0.0) -> void:
	var path := "res://audio/%s.wav" % sfx
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	var stream: AudioStream = _cache[path]
	if stream == null:
		return
	var vol: float = Game.settings.get("sfx", 0.9)
	if vol <= 0.001:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.volume_db = gain_db + linear_to_db(vol)
	p.play()
