extends Node
## Autoload "Content": online content manifest (live events + downloadable chapters),
## image cache, chapter downloads, leaderboards.   See docs/CONTENT_HOSTING.md

signal manifest_changed
signal download_progress(chapter_id: String, fraction: float)
signal download_finished(chapter_id: String, ok: bool)

# Put the address of your hosted content.json here (see docs/CONTENT_HOSTING.md).
# While it is empty the game uses the bundled sample (data/content_sample.gd).
const MANIFEST_URL := ""
const SAMPLE_PATH := "res://data/content_sample.gd"
const CACHE_PATH := "user://content_cache.json"
const PACK_DIR := "user://packs"
const IMG_DIR := "user://imgcache"

var manifest: Dictionary = {}
var is_sample := true
var _http: HTTPRequest
var _dl: HTTPRequest
var _dl_id := ""
var _dl_sha := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(PACK_DIR)
	DirAccess.make_dir_recursive_absolute(IMG_DIR)
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	_dl = HTTPRequest.new()
	add_child(_dl)
	_dl.request_completed.connect(_on_dl_done)
	set_process(false)
	_load_installed_packs()
	_load_local_manifest()
	refresh()


# ------------------------------------------------------------------ manifest
func _load_installed_packs() -> void:
	for f in DirAccess.get_files_at(PACK_DIR):
		if f.ends_with(".pck"):
			var ok := ProjectSettings.load_resource_pack(PACK_DIR + "/" + f)
			print("SEREN: pack %s %s" % [f, "loaded" if ok else "FAILED"])


func _load_local_manifest() -> void:
	is_sample = true
	if MANIFEST_URL != "" and FileAccess.file_exists(CACHE_PATH):
		var f := FileAccess.open(CACHE_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				manifest = parsed
				is_sample = false
				return
	var scr := load(SAMPLE_PATH) as Script
	if scr != null:
		manifest = scr.get_script_constant_map().get("DATA", {})


func refresh() -> void:
	if MANIFEST_URL == "":
		print("SEREN: content sample events=%d" % manifest.get("events", []).size())
		manifest_changed.emit()
		return
	_http.request_completed.connect(_on_manifest, CONNECT_ONE_SHOT)
	var err := _http.request(MANIFEST_URL + "?t=" + str(int(Time.get_unix_time_from_system())))
	if err != OK:
		print("SEREN: content request failed (%d)" % err)


func _on_manifest(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		print("SEREN: content offline (result %d, http %d)" % [result, code])
		return
	var text := body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		print("SEREN: content manifest is not valid JSON")
		return
	manifest = parsed
	is_sample = false
	var f := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()
	print("SEREN: content loaded events=%d chapters=%d" % [manifest.get("events", []).size(), manifest.get("chapters", []).size()])
	manifest_changed.emit()


# -------------------------------------------------------------------- events
func _ts(iso: String, fallback: float) -> float:
	if iso == "":
		return fallback
	return float(Time.get_unix_time_from_datetime_string(iso))


func active_events() -> Array:
	var now := Time.get_unix_time_from_system()
	var out: Array = []
	for e in manifest.get("events", []):
		if now >= _ts(str(e.get("start", "")), 0.0) and now < _ts(str(e.get("end", "")), 4102444800.0):
			out.append(e)
	return out


func get_event(id: String) -> Dictionary:
	for e in manifest.get("events", []):
		if str(e["id"]) == id:
			return e
	return {}


func remaining_text(ev: Dictionary) -> String:
	var end := _ts(str(ev.get("end", "")), 4102444800.0)
	var left := int(end - Time.get_unix_time_from_system())
	if left > 86400 * 365:
		return "LIVE NOW"
	if left <= 0:
		return "ENDED"
	var d := left / 86400
	var h := (left % 86400) / 3600
	var m := (left % 3600) / 60
	if d > 0:
		return "ENDS IN %dd %02dh" % [d, h]
	return "ENDS IN %02dh %02dm" % [h, m]


## "03d : 14h : 22m" style countdown for the event cards. Open-ended events (no real end date) say "LIVE NOW".
func remaining_hms(ev: Dictionary) -> String:
	var end := _ts(str(ev.get("end", "")), 4102444800.0)
	var left := int(end - Time.get_unix_time_from_system())
	if left > 86400 * 365:
		return "LIVE NOW"
	if left <= 0:
		return "ENDED"
	var d := left / 86400
	var h := (left % 86400) / 3600
	var m := (left % 3600) / 60
	if d > 0:
		return "%02dd : %02dh : %02dm" % [d, h, m]
	return "%02dh : %02dm : %02ds" % [h, m, left % 60]


func fetch_leaderboard(ev: Dictionary) -> Array:
	var url := str(ev.get("leaderboard_url", ""))
	if url != "":
		var req := HTTPRequest.new()
		req.timeout = 8.0
		add_child(req)
		if req.request(url) == OK:
			var r: Array = await req.request_completed
			req.queue_free()
			if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200:
				var parsed: Variant = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
				if typeof(parsed) == TYPE_ARRAY:
					return parsed
		else:
			req.queue_free()
	return ev.get("sample_scores", [])


# ------------------------------------------------------------------- images
func load_image(src: String) -> Texture2D:
	if src.begins_with("res://"):
		if ResourceLoader.exists(src):
			return load(src) as Texture2D
		return null
	if not src.begins_with("http"):
		return null
	var ext := src.get_extension().get_slice("?", 0)
	var cache := "%s/%s.%s" % [IMG_DIR, src.sha1_text(), ext]
	if not FileAccess.file_exists(cache):
		var req := HTTPRequest.new()
		req.timeout = 10.0
		req.download_file = cache
		add_child(req)
		if req.request(src) != OK:
			req.queue_free()
			return null
		var r: Array = await req.request_completed
		req.queue_free()
		if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
			DirAccess.remove_absolute(cache)
			return null
	var img := Image.load_from_file(cache)
	if img == null:
		return null
	return ImageTexture.create_from_image(img)


# ----------------------------------------------------------------- chapters
func chapter_entry(id: String) -> Dictionary:
	for c in manifest.get("chapters", []):
		if str(c["id"]) == id:
			return c
	return {}


func pack_path(id: String) -> String:
	return "%s/%s.pck" % [PACK_DIR, id]


func chapter_status(id: String) -> String:
	if FileAccess.file_exists(pack_path(id)):
		return "ready"
	if _dl_id == id:
		return "downloading"
	var e := chapter_entry(id)
	if not e.is_empty() and str(e.get("url", "")) != "":
		return "download"
	return "soon"


func download_chapter(id: String) -> void:
	if _dl_id != "":
		return
	var e := chapter_entry(id)
	var url := str(e.get("url", ""))
	if url == "":
		download_finished.emit(id, false)
		return
	_dl_id = id
	_dl_sha = str(e.get("sha256", "")).to_lower()
	_dl.download_file = pack_path(id) + ".part"
	if _dl.request(url) != OK:
		_dl_id = ""
		download_finished.emit(id, false)
		return
	set_process(true)
	print("SEREN: download start %s" % id)


func _process(_delta: float) -> void:
	if _dl_id == "":
		set_process(false)
		return
	var total := _dl.get_body_size()
	if total > 0:
		download_progress.emit(_dl_id, float(_dl.get_downloaded_bytes()) / float(total))


func _on_dl_done(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var id := _dl_id
	var part := pack_path(id) + ".part"
	var ok := result == HTTPRequest.RESULT_SUCCESS and code == 200
	if ok and _dl_sha != "":
		ok = FileAccess.get_sha256(part).to_lower() == _dl_sha
	if ok:
		DirAccess.rename_absolute(part, pack_path(id))
		ok = ProjectSettings.load_resource_pack(pack_path(id))
	else:
		DirAccess.remove_absolute(part)
	_dl_id = ""
	print("SEREN: download %s %s" % [id, "ok" if ok else "FAILED"])
	download_finished.emit(id, ok)


func storage_bytes() -> int:
	var total := 0
	for f in DirAccess.get_files_at(PACK_DIR):
		var fa := FileAccess.open(PACK_DIR + "/" + f, FileAccess.READ)
		if fa != null:
			total += fa.get_length()
			fa.close()
	return total


func delete_downloads() -> void:
	for f in DirAccess.get_files_at(PACK_DIR):
		DirAccess.remove_absolute(PACK_DIR + "/" + f)
