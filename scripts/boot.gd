extends Node
# The first thing that runs. It looks for a downloaded update (a small pack of newer game
# files in user://update), loads it over the files built into the exe, and then starts the
# game. Keep this file small and unchanging: it cannot be replaced by an update.

const BASE_VERSION = "15.4"  # version of the files built into this exe; tools/build.sh keeps it in step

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
		if newer(want, base) and FileAccess.file_exists(TRYING) and FileAccess.get_file_as_string(TRYING).strip_edges() == want:
			# Last time this update was loaded the game never got going: go back to the built-in game
			print("BOOT update rolled back ", want)
			_give_up(want, pack)
		elif newer(want, base):
			if ProjectSettings.load_resource_pack(pack, true):
				patched = want
				print("BOOT update loaded ", want)
				var mark: FileAccess = FileAccess.open(TRYING, FileAccess.WRITE)
				if mark != null:
					mark.store_string(want)
					mark.close()
			else:
				print("BOOT update failed to load ", want)
				var bad: FileAccess = FileAccess.open("user://update/failed.txt", FileAccess.WRITE)
				if bad != null:
					bad.store_string(want)
					bad.close()
				DirAccess.remove_absolute(ProjectSettings.globalize_path(pack))
		elif args.size() == 0:
			# The exe is already as new as the update: the update is no longer needed.
			# (Test runs, which always carry arguments, leave the installed game's update alone.)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(pack))
			DirAccess.remove_absolute(ProjectSettings.globalize_path(note))
	var scene: PackedScene = load("res://main.tscn")
	if scene != null:
		game = scene.instantiate()
	if patched != "" and (game == null or game.get_script() == null):
		# The update is broken (its scripts did not load): drop it and start again without it
		print("BOOT update broken, rolled back ", patched)
		_give_up(patched, pack)
		OS.set_restart_on_exit(true, OS.get_cmdline_args())
		get_tree().quit()
		return
	add_child(game)
	if patched != "":
		# The game is up and running: the update is good
		get_tree().create_timer(4.0).timeout.connect(_update_is_good)
	var updater_script = load("res://scripts/updater.gd")
	if updater_script != null:
		var updater: Node = updater_script.new()
		updater.name = "Updater"
		add_child(updater)


const TRYING = "user://update/trying.txt"


# Marks an update as bad so it is never fetched or loaded again, and removes it.
func _give_up(version: String, pack: String) -> void:
	var bad: FileAccess = FileAccess.open("user://update/failed.txt", FileAccess.WRITE)
	if bad != null:
		bad.store_string(version)
		bad.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pack))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TRYING))


func _update_is_good() -> void:
	if FileAccess.file_exists(TRYING):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TRYING))


# A normal quit also counts as the update having worked; only a crash leaves the mark behind.
func _exit_tree() -> void:
	_update_is_good()
