extends Node
# The first thing that runs. It looks for a downloaded update (a small pack of newer game
# files in user://update), loads it over the files built into the exe, and then starts the
# game. Keep this file small and unchanging: it cannot be replaced by an update.

const BASE_VERSION = "11.0"  # version of the files built into this exe; tools/build.sh keeps it in step

var game: Node = null
var patched: String = ""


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
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var base: String = BASE_VERSION
	if args.has("--patchtest"):
		base = "0.1"  # test hook: pretend the exe is old, so any downloaded update loads
	var pack: String = "user://update/patch.pck"
	var note: String = "user://update/version.txt"
	if not args.has("--nopatch") and FileAccess.file_exists(pack) and FileAccess.file_exists(note):
		var want: String = FileAccess.get_file_as_string(note).get_slice("\n", 0).strip_edges()
		if newer(want, base):
			if ProjectSettings.load_resource_pack(pack, true):
				patched = want
				print("BOOT update loaded ", want)
			else:
				print("BOOT update failed to load ", want)
				var bad: FileAccess = FileAccess.open("user://update/failed.txt", FileAccess.WRITE)
				if bad != null:
					bad.store_string(want)
					bad.close()
				DirAccess.remove_absolute(ProjectSettings.globalize_path(pack))
		elif not args.has("--patchtest"):
			# The exe is already as new as the update: the update is no longer needed
			DirAccess.remove_absolute(ProjectSettings.globalize_path(pack))
			DirAccess.remove_absolute(ProjectSettings.globalize_path(note))
	var scene: PackedScene = load("res://main.tscn")
	game = scene.instantiate()
	add_child(game)
	var updater_script = load("res://scripts/updater.gd")
	if updater_script != null:
		var updater: Node = updater_script.new()
		updater.name = "Updater"
		add_child(updater)
