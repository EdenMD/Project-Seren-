extends Node
## Autoload "Game": settings, saved progress, currencies.

const CH = preload("res://scripts/chapters_data.gd")
const VERSION := "0.0.27"
const SAVE_PATH := "user://save.json"
const SETTINGS_PATH := "user://settings.cfg"

var settings: Dictionary = {
	"music": 0.7, "sfx": 0.9, "voice": 1.0, "look": 1.0,
	"subtitles": true, "quality": 1, "language": "en",
	"invert_y": false, "vibration": true, "fps_counter": true, "fps_cap": 60,
	"card_size": 1.0,                       # event card size factor (Settings > Interface)
	"hud_color": "4fd8ff",                  # accent colour of the HUD controls (hex, no #)
	"hud_layout": {},                       # per-control HUD position + size chosen by the player (HUD editor)
}
var credits := 250
var shards := 10
var completed: Dictionary = {}          # event id -> true
var selected_chapter := "ch1"
var selected_event := ""
var dev_level := ""                     # set by Settings -> Data level test; main.gd plays this kit level
var event_best: Dictionary = {}         # event id -> best score on this device


func _ready() -> void:
	load_settings()
	load_game()
	apply_settings()


## Combat stats of the player. Fixed for now. LATER: derive them from the player's RANK and owned ASSETS
## (armor plates, implants, outfits ...). The HUD only reads this function (GameHUD.apply_stats), so this is the
## one place to change - nothing else in the game hard-codes 100 HP / 100 armor.
func player_stats() -> Dictionary:
	return {"hp_max": 100.0, "armor_max": 100.0}


func apply_settings() -> void:
	Engine.max_fps = int(settings.get("fps_cap", 60))


# ---- progress ------------------------------------------------------------
func chapter_progress(chapter_id: String) -> float:
	return CH.progress(CH.get_chapter(chapter_id), completed)


func has_progress() -> bool:
	return not completed.is_empty()


func next_event(chapter_id: String) -> Dictionary:
	for e in CH.get_chapter(chapter_id).get("events", []):
		if not completed.has(e["id"]):
			return e
	return {}


func complete_event(event_id: String) -> void:
	completed[event_id] = true
	save_game()
	print("SEREN: event %s complete progress=%d" % [event_id, int(round(chapter_progress(selected_chapter) * 100.0))])


func reset_progress() -> void:
	completed.clear()
	save_game()


# ---- saving --------------------------------------------------------------
func save_game() -> void:
	var data := {"completed": completed.keys(), "credits": credits, "shards": shards, "chapter": selected_chapter, "event_best": event_best}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()
		print("SEREN: saved")


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	completed.clear()
	for id in d.get("completed", []):
		completed[str(id)] = true
	credits = int(d.get("credits", credits))
	shards = int(d.get("shards", shards))
	selected_chapter = str(d.get("chapter", selected_chapter))
	var eb: Variant = d.get("event_best", {})
	event_best = eb if typeof(eb) == TYPE_DICTIONARY else {}


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for k in settings:
		cfg.set_value("settings", k, settings[k])
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for k in settings.keys():
		settings[k] = cfg.get_value("settings", k, settings[k])


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	save_settings()
	apply_settings()
	print("SEREN: setting %s %s" % [key, str(value)])
