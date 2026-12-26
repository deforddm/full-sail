extends Node
# Keeps the game up to date. At start it asks the game's home on the internet which version
# is newest. If that is newer than the one running, it downloads the small update pack,
# checks it arrived whole, and restarts the game into it (or says it will start next time).
# It also sends bug reports online when that is switched on.

const HOME = "https://raw.githubusercontent.com/deforddm/full-sail/main/update/"

# Where bug reports are posted. Empty means reports stay on this PC only.
const REPORT_URL = "https://ntfy.sh/fullsail-bugs-3e436bb7b373b0a95572"
# Reports are locked with this public key before they leave the PC, so only the
# game's maker (who holds the matching private key) can read them.
const REPORT_KEY = "-----BEGIN PUBLIC KEY-----\n" \
	+ "MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAwfqxC1OYbcdfX3udnqDV\n" \
	+ "8c1yyCoafwRZoTRVPulk3giogOfsqTb4inliDQVNRxo1hJL3vHxQ1nYonY5MA7rB\n" \
	+ "eyTifsVjz6NBMmzMTKXBVsA5BlylkeX9DDPRnjymkUTsA6Ux34fzEHFTOhzBPvlb\n" \
	+ "RO7tEOrcfaH5cZW2I2HhSmqTjGaxYqTZiTM2n5Z28RVDGbHYmCwfNvEwEYtM4xWm\n" \
	+ "xE2b7Emh+soC0h5hZ8XxgnPlbQVd/UOFV/Xe37Ca9VySuK+xXR5Hrooe1GhNyvoR\n" \
	+ "TCc7T/rmkysTfFUx3TYR9oeQLFgnbZnR/aazwDAtLuNpq2E22o+RKLPYxkyY/geX\n" \
	+ "gwIDAQAB\n" \
	+ "-----END PUBLIC KEY-----\n"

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
	if args.has("--sendtest"):
		# test hook: send one test report, print the result, quit
		var sent: bool = send_report("TEST REPORT from Full Sail " + running + " at " + Time.get_datetime_string_from_system() + "\nThis line checks that reports arrive.\n")
		print("REPORT test queued ", sent)
		if not sent:
			get_tree().quit()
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
			if OS.get_cmdline_user_args().has("--updatequit"):
				get_tree().quit()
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
	var locked: String = lock_report(text)
	if locked == "":
		print("REPORT could not be locked, not sent")
		return false
	report_queue.append({"text": text, "locked": locked})
	_send_next_report()
	return true


# Locks a report: a fresh random AES key scrambles the text, and the AES key itself is
# locked with the public key. Result: "FS2:<key>:<iv>:<text>", each part base64.
func lock_report(text: String) -> String:
	# squeezed first so long reports fit in one message; "FS2" marks squeezed text
	var tag: String = "FS2:"
	var data: PackedByteArray = text.left(9000).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
	if data.size() == 0 or data.size() > 2500:
		tag = "FS1:"
		data = text.to_utf8_buffer()
		if data.size() > 2500:
			data = data.slice(0, 2500)
	var pad: int = 16 - (data.size() % 16)
	for i in range(pad):
		data.append(pad)
	var crypto: Crypto = Crypto.new()
	var key: CryptoKey = CryptoKey.new()
	if key.load_from_string(REPORT_KEY, true) != OK:
		return ""
	var aes_key: PackedByteArray = crypto.generate_random_bytes(32)
	var iv: PackedByteArray = crypto.generate_random_bytes(16)
	if aes_key.size() != 32 or iv.size() != 16:
		return ""
	var locked_key: PackedByteArray = crypto.encrypt(key, aes_key)
	if locked_key.size() == 0:
		return ""
	var aes: AESContext = AESContext.new()
	if aes.start(AESContext.MODE_CBC_ENCRYPT, aes_key, iv) != OK:
		return ""
	var out: PackedByteArray = aes.update(data)
	aes.finish()
	if out.size() != data.size():
		return ""
	return tag + Marshalls.raw_to_base64(locked_key) + ":" + Marshalls.raw_to_base64(iv) + ":" + Marshalls.raw_to_base64(out)


func _send_next_report() -> void:
	if report_busy or report_queue.size() == 0:
		return
	if report_http == null:
		report_http = HTTPRequest.new()
		report_http.timeout = 30.0
		add_child(report_http)
		report_http.request_completed.connect(_report_done)
	report_busy = true
	var body: String = report_queue[0]["locked"]
	var err: int = report_http.request(REPORT_URL, PackedStringArray(["Content-Type: text/plain; charset=utf-8", "Title: Full Sail report " + running]), HTTPClient.METHOD_POST, body)
	if err != OK:
		report_busy = false
		report_queue.pop_front()
		print("REPORT could not start, error ", err)


func _report_done(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	report_busy = false
	var ok: bool = result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300
	print("REPORT sent ", ok, " result ", result, " code ", code)
	if OS.get_cmdline_user_args().has("--sendtest"):
		get_tree().quit()
		return
	if ok:
		report_queue.pop_front()
		_send_next_report()
		if game != null and is_instance_valid(game) and game.get("hud") != null:
			game.hud.message("Bug report sent. Thank you!", 3.0)
	else:
		# keep it for the next start: unsent reports are saved beside the update
		var f: FileAccess = FileAccess.open("user://update/unsent-" + str(int(Time.get_unix_time_from_system())) + ".txt", FileAccess.WRITE)
		if f != null:
			f.store_string(report_queue[0]["text"])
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
