extends Node
## Autoload "Orchestrator": runs an event as a chain of segments (story stills, playable levels).
## Chapter data lists each event's "segments":  {"kind":"still","story":key} | {"kind":"play","level":name}

const STORY_SCENE := "res://scenes/story.tscn"
const PLAY_SCENE := "res://main.tscn"
const LOADING_SCENE := "res://scenes/loading.tscn"
const DONE_SCENE := "res://scenes/event_complete.tscn"

var chapter_id := "ch1"
var event_id := ""
var seg_index := 0
var story_key := ""
var level := ""
var next_scene := PLAY_SCENE
var last_before := 0.0
var last_after := 0.0
var last_event_name := ""


func active() -> bool:
	return event_id != ""


## Finds the chapter's next unfinished event. Returns false if it has no playable segments yet.
func begin(ch_id: String) -> bool:
	chapter_id = ch_id
	var ev := Game.next_event(ch_id)
	if ev.is_empty() or ev.get("segments", []).is_empty():
		event_id = ""
		return false
	event_id = str(ev["id"])
	last_event_name = str(ev["name"])
	seg_index = 0
	_prepare()
	print("SEREN: orchestrator begin %s" % event_id)
	return true


func _segments() -> Array:
	for e in Game.CH.get_chapter(chapter_id).get("events", []):
		if str(e["id"]) == event_id:
			return e.get("segments", [])
	return []


func _prepare() -> void:
	var seg: Dictionary = _segments()[seg_index]
	if str(seg["kind"]) == "still":
		story_key = str(seg["story"])
		next_scene = STORY_SCENE
	else:
		level = str(seg.get("level", ""))
		next_scene = PLAY_SCENE


func advance() -> void:
	if not active():
		return
	seg_index += 1
	if seg_index >= _segments().size():
		_finish()
		return
	_prepare()
	print("SEREN: orchestrator segment %d (%s)" % [seg_index, next_scene])
	if next_scene == STORY_SCENE:
		Nav.replace(STORY_SCENE)
	else:
		Nav.replace(LOADING_SCENE)


func _finish() -> void:
	last_before = Game.chapter_progress(chapter_id)
	Game.complete_event(event_id)
	last_after = Game.chapter_progress(chapter_id)
	print("SEREN: orchestrator finished %s" % event_id)
	event_id = ""
	Nav.go_root(DONE_SCENE)
