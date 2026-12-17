extends Node
# Keeps the game up to date. At start it asks the game's home on the internet which version
# is newest. If that is newer than the one running, it downloads the small update pack,
# checks it arrived whole, and restarts the game into it (or says it will start next time).
# It also sends bug reports online when that is switched on.

const HOME = "https://raw.githubusercontent.com/deforddm/full-sail/main/update/"

# Where bug reports are posted. Empty means reports stay on this PC only.
const REPORT_URL = ""

var home: String = HOME
var report_http: HTTPRequest
var report_queue: Array = []
var report_busy: bool = false
var running: String = ""
var game = null
var http: HTTPRequest
var stage: String = ""
var want_version: String = ""
var want_size: int = 0
var want_sha: String = ""
var state: String = "idle"  # idle, checking, downloading, ready, current, failed, off


static func newer(a: String, b: String) -> bool:
	var pa: PackedStringArray = a.strip_edges().split(".")
	var pb: PackedStringArray = b.strip_edges().split(".")
	for i in range(maxi(pa.size(), pb.size())):
		var x: int = int(pa[i]) if i < pa.size() else 0
		var y: int = int(pb[i]) if i < pb.size() else 0
		if x != y:
			return x > y
	return false


func _ready() -> void:
	game = get_parent().get("game")
	var consts: Dictionary = load("res://scripts/main.gd").get_script_constant_map()
	running = str(consts.get("VERSION", "0"))
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var testing: bool = false
	var forced: bool = false
	for a in args:
		if a == "--selftest" or a == "--autoplay" or a == "--zoo" or a.begins_with("--start="):
			testing = true
		if a.begins_with("--updateurl="):
			home = a.substr(12)
			forced = true
		if a.begins_with("--fakeversion="):
			running = a.substr(14)
			forced = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://update"))
	if args.has("--noupdate") or (testing and not forced):
		state = "off"
		return
	resend_saved_reports()
	http = HTTPRequest.new()
	http.timeout = 30.0
	add_child(http)
	http.request_completed.connect(_done)
	stage = "version"
	state = "checking"
	var err: int = http.request(home + "version.txt?t=" + str(int(Time.get_unix_time_from_system())))
	if err != OK:
		state = "failed"
		print("UPDATE check could not start, error ", err)


func _done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		state = "failed"
		print("UPDATE ", stage, " failed, result ", result, " code ", code)
		return
	if stage == "version":
		var lines: PackedStringArray = body.get_string_from_utf8().split("\n")
		if lines.size() < 3:
			state = "failed"
			print("UPDATE version note not understood")
			return
		want_version = lines[0].strip_edges()
		want_size = int(lines[1])
		want_sha = lines[2].strip_edges()
		var failed_before: String = ""
		if FileAccess.file_exists("user://update/failed.txt"):
			failed_before = FileAccess.get_file_as_string("user://update/failed.txt").strip_edges()
		if not newer(want_version, running) or want_version == failed_before:
			state = "current"
			print("UPDATE none needed, running ", running, " newest ", want_version)
			return
		stage = "pack"
		state = "downloading"
		http.download_file = "user://update/patch.new"
		var err: int = http.request(home + "patch.pck?v=" + want_version)
		if err != OK:
			state = "failed"
			print("UPDATE download could not start, error ", err)
		return
	if stage == "pack":
		var got: String = "user://update/patch.new"
		var size: int = 0
		var f: FileAccess = FileAccess.open(got, FileAccess.READ)
		if f != null:
			size = f.get_length()
			f.close()
		var sha: String = FileAccess.get_sha256(got)
		if size != want_size or sha != want_sha:
			state = "failed"
			print("UPDATE download damaged: size ", size, " of ", want_size)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(got))
			return
		var dir: DirAccess = DirAccess.open("user://update")
		if dir == null:
			state = "failed"
			return
		if dir.file_exists("patch.pck"):
			dir.remove("patch.pck")
		dir.rename("patch.new", "patch.pck")
		var note: FileAccess = FileAccess.open("user://update/version.txt", FileAccess.WRITE)
		if note == null:
			state = "failed"
			return
		note.store_string(want_version + "\n")
		note.close()
		state = "ready"
		print("UPDATE downloaded ", want_version, " size ", size, " ok")
		_tell_game()


# The update is on disk. On the title screen the game restarts into it straight away;
# in the middle of play it only says so, and the update starts next time.
func _tell_game() -> void:
	if game == null or not is_instance_valid(game):
		return
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var plain_start: bool = true
	for a in args:
		if a.begins_with("--"):
			plain_start = false
	if plain_start and game.get("title_open") == true and DisplayServer.get_name() != "headless":
		OS.set_restart_on_exit(true, OS.get_cmdline_args())
		get_tree().quit()
		return
	var hud = game.get("hud")
	if hud != null:
		hud.message("Full Sail " + want_version + " is ready! It starts the next time you open the game.", 7.0)
	if args.has("--updatequit"):
		get_tree().quit()


# ---------------------------------------------------------------- bug reports online

# Posts a bug report (plain text) to the report address. Returns false when reports are
# switched off. Reports wait in a line, so two in a row both get through.
func send_report(text: String) -> bool:
	if REPORT_URL == "":
		return false
	report_queue.append(text.left(3800))
	_send_next_report()
	return true


func _send_next_report() -> void:
	if report_busy or report_queue.size() == 0:
		return
	if report_http == null:
		report_http = HTTPRequest.new()
		report_http.timeout = 30.0
		add_child(report_http)
		report_http.request_completed.connect(_report_done)
	report_busy = true
	var body: String = report_queue[0]
	var err: int = report_http.request(REPORT_URL, PackedStringArray(["Content-Type: text/plain; charset=utf-8", "Title: Full Sail bug report " + running]), HTTPClient.METHOD_POST, body)
	if err != OK:
		report_busy = false
		print("REPORT could not start, error ", err)


func _report_done(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	report_busy = false
	var ok: bool = result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300
	print("REPORT sent ", ok, " result ", result, " code ", code)
	if ok:
		report_queue.pop_front()
		_send_next_report()
		if game != null and is_instance_valid(game) and game.get("hud") != null:
			game.hud.message("Bug report sent. Thank you!", 3.0)
	else:
		# keep it for the next start: unsent reports are saved beside the update
		var f: FileAccess = FileAccess.open("user://update/unsent-" + str(int(Time.get_unix_time_from_system())) + ".txt", FileAccess.WRITE)
		if f != null:
			f.store_string(report_queue[0])
			f.close()
		report_queue.pop_front()
		_send_next_report()


# Reports that could not be sent last time (no internet) go out at the next start.
func resend_saved_reports() -> void:
	if REPORT_URL == "":
		return
	var dir: DirAccess = DirAccess.open("user://update")
	if dir == null:
		return
	for name_ in dir.get_files():
		if name_.begins_with("unsent-") and name_.ends_with(".txt"):
			var text: String = FileAccess.get_file_as_string("user://update/" + name_)
			dir.remove(name_)
			if text != "":
				send_report(text)
