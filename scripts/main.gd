extends Node3D
# Full Sail. Runs the whole game: the current island or the open sea,
# the day and night cycle, gold, upgrades, the ship menu, and saving.

const U = preload("res://scripts/util.gd")
const Look = preload("res://scripts/look.gd")
const Data = preload("res://scripts/data.gd")
const PlayerScript = preload("res://scripts/player.gd")
const DogScript = preload("res://scripts/dog.gd")
const HudScript = preload("res://scripts/hud.gd")
const IslandScript = preload("res://scripts/island.gd")
const SeaScript = preload("res://scripts/sea.gd")
const SfxScript = preload("res://scripts/sfx.gd")

const VERSION = "52.2"
const CYCLE_SECONDS = 540.0  # one full day and night, in seconds
const NIGHT_START = 0.65  # the part of the cycle where night begins
const TREASURE_GOLD = 30
const DECKHAND_COST = 50

var player
var dog
var hud
var sfx
var island = null
var sea = null
var mode: String = "island"  # "island" or "sea"
var menu_open: bool = false
var title_open: bool = false
var menu_items: Array = []
var menu_cursor: int = 0
var help_time: float = 0.0  # the key list folds away by itself after a while, once per run
var help_folded: bool = false
var lava_warned: float = 0.0  # seconds until the next lava warning may show
var menu_sold: Dictionary = {}  # upgrades bought since the ship menu was opened
var pad_used: bool = false  # the menu shows a cursor once a gamepad is used
var erase_armed: bool = false
var paused: bool = false
var bug_image: Image = null
var bug_was_paused: bool = false
var naming: String = ""  # "dog" or "ship" while Max types a name
var save_path: String = "user://save.json"

var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var cloud_root: Node3D
var cloud_mat: StandardMaterial3D
var star_root: Node3D
var star_mat: StandardMaterial3D
var fireflies: CPUParticles3D
var butterflies: CPUParticles3D
var flutter_shot: bool = false
var drifts: Dictionary = {}  # "snow", "embers", "leaves" -> particles in the air around Max
var title_yaw: float = 0.0
var gulls: Array = []
var gull_time: float = 0.0
var marker: MeshInstance3D
var decoy: Node3D

# Set from the current island
var island_id: String = "cove"
var island_radius: float = 57.0
var cargo_pos: Vector3 = Vector3(0, 0, 52)
var spawn_pos: Vector3 = Vector3(0, 0.3, 41)
var treasures: Array = []

var time_of_day: float = 0.06
var day_number: int = 1
var daylight: float = 1.0
var rain: CPUParticles3D
var rain_timer: float = 150.0  # seconds until the weather changes
var rain_amount: float = 0.0  # 0 clear, 1 full rain; fades in and out
var photo_busy: bool = false
var test_off: PackedStringArray = PackedStringArray()
var rainbow: Node3D = null
var rainbow_mats: Array = []
var rainbow_time: float = 0.0  # seconds the rainbow still has to shine
var rainbow_amount: float = 0.0
var flash: float = 0.0  # lightning brightness on Thunder Reef
var flash_wait: float = 6.0
var pearl_timer: float = 8.0
var is_night: bool = false
var vignette: ColorRect = null
var boss_near: float = 0.0  # seconds left of boss music

# Saved progress
var gold: int = 0
var beat_row: int = 0
var beat_at: float = -99.0
var upgrades: Dictionary = {}  # upgrade id -> true
var crew: Dictionary = {}  # crew id -> true
var regen_timer: float = 0.0
var heart_timer: float = 0.0
var fish_timer: float = 0.0
# The lighthouse keeper's wish: one small sea errand a day, for a reward
var deeds: Dictionary = {}  # how often Max has done each sea deed, for the log
var wish: Dictionary = {"day": 0, "kind": "", "need": 0, "done": 0, "paid": false}
var bark_cooldown: float = 0.0
var deckhands: int = 0
var fireworks_left: float = 0.0
var fireworks_tick: float = 0.0
var sail_color: int = 0
var sail_emblem: int = 0
var hat_style: int = 0
var build_fly: Node3D = null  # the toy rocket, which can lift off
var fly_time: float = -1.0
var fly_rest: float = 0.0
var fly_test: float = 0.0
var build_scope: Node3D = null  # the telescope, which finds shooting stars at night
var scope_told: bool = false
var build_dragon: Node3D = null  # the dragon statue, which puffs sparks
var dragon_told: bool = false
var dragon_test: float = 0.0
var dragon_puff: float = -1.0
var build_arch: Node3D = null  # the seashell arch, lucky once a day
var gift_twinkle: float = 3.0
var gift_twinkled: bool = false
var build_fire: Node3D = null  # the campfire, which mends hearts
var fire_rest: float = 0.0
var build_spin: Node3D = null  # the windmill sails
var snow_balls: Array = []
var snow_got: int = 0
var snow_hint: bool = false
var snow_home: Vector3 = Vector3.ZERO
var shooting_star: Node3D = null
var star_dir: Vector3 = Vector3.ZERO
var star_life: float = 0.0
var star_wait: float = 6.0
var stars_seen: int = 0
var lucky_coins: int = 0
var critter_test: int = -1
var critter_still: float = 0.0  # how long Max has stood still, for shy animals
const HATS: Array = ["captain's hat", "red bandana", "golden crown", "explorer's hat", "wizard's hat", "horned helmet", "Tin Titan's helmet", "Gummy King's ears", "Bumble Queen's antennae", "Lava Drake's horns", "bunny ears", "builder's hard hat", "Thunderjaw's dino hood", "eggshell cap", "star catcher's headband", "Pumpkin King's lantern hat"]
const FRIENDS_FOR_HAT: int = 10
# Prize hats are won by beating a boss: hat number -> the boss kind
# One thing to build per island: [what, the piece Max collects three of]
# what each built thing gives once a day: [is it a snack, words]
const BUILD_GIFTS: Dictionary = {"gingerbread house": [true, "a warm gingerbread cookie"], "windmill": [true, "a fresh bun from the mill"], "snowman": [true, "a spare carrot"], "scarecrow": [true, "an ear of sweet corn"], "sandcastle": [false, "a shiny shell in the moat"], "anchor monument": [false, "an old coin under the anchor"], "totem pole": [false, "a lucky charm"], "lantern tree": [false, "a coin tucked in a lantern"], "lightning rod": [false, "a spark-polished coin"], "pumpkin tower": [true, "a sticky toffee apple"]}
const BUILDS: Dictionary = {"cove": ["sandcastle", "bucket of sand"], "frost": ["snowman", "big snowball"], "garden": ["scarecrow", "bundle of straw"], "candy": ["gingerbread house", "slab of gingerbread"], "toy": ["toy rocket", "big toy block"], "jungle": ["totem pole", "carved log"], "ember": ["campfire", "bundle of firewood"], "sky": ["windmill", "windmill sail"], "shoals": ["seashell arch", "giant seashell"], "marsh": ["lantern tree", "paper lantern"], "thunder": ["lightning rod", "copper ring"], "kraken": ["anchor monument", "piece of the old anchor"], "starfall": ["telescope", "telescope lens"], "dragon": ["dragon statue", "carved dragon stone"], "dino": ["dinosaur skeleton", "giant fossil bone"], "spooky": ["pumpkin tower", "carved pumpkin"]}
const PRIZE_HATS: Dictionary = {6: "tinbot", 7: "gummy", 8: "queen", 9: "drake", 10: "friends", 11: "builder", 12: "rex", 13: "eggs", 14: "stars", 15: "pumpking"}
# A boss beaten before prize hats existed still counts once its treasure is aboard: boss kind -> [island, treasure]
const PRIZE_PROOF: Dictionary = {
	"tinbot": ["toy", "The Toymaker's Master Key"], "gummy": ["candy", "The Golden Gobstopper"],
	"queen": ["garden", "The Giant's Wedding Ring"], "drake": ["dragon", "The Dragon's Hoard Chest"],
	"rex": ["dino", "The Great Thunder Lizard Skull"], "pumpking": ["spooky", "The Great Pumpkin Crown"],
}
var ship_beam = null  # marks the ship when the tutorial says to go there
var guide_beam = null  # tutorial marker over the Brass Ship Bell
var gentle: bool = false  # easier: long safe time after Max is hit
var beetles: int = 0  # Gold Beetles caught
var race_best: float = 0.0  # best sea race time in seconds, 0 = never finished
var star_shards: Array = []
var bone: Node3D = null  # the golden bone buried on this island, if Biscuit has not dug it up yet
var bone_hint: bool = false
var jellies: Array = []  # glowing jellyfish that drift in the shallows at night
var jelly_met: bool = false
var minnows: Array = []  # schools of little fish in the shallows
var minnow_darts: int = 0
var pearl: MeshInstance3D = null  # today's pearl clam out in the shallows
var pearl_twinkle: float = 0.0
var sunken: MeshInstance3D = null  # this island's sunken chest, until Max finds it
var sunken_twinkle: float = 0.0
var babies: Array = []  # today's baby turtles on this beach
var babies_home: int = 0
var babies_nest: MeshInstance3D = null
var eggs: Array = []  # dinosaur eggs lying about Fossil Dunes today
var eggs_got: int = 0
var star_chime: float = 0.0
var star_chimes: int = 0
var day_found0: int = -1  # treasure, creatures and friends counted when the day began, for the report at nightfall
var day_defeated0: int = 0
var day_friends0: int = 0
var slow_until: int = 0  # clock time in ms when the slow motion after a boss win ends
var dash_flag: Node3D = null  # Coin Dash: touch the blue flag, then grab as many coins as you can in a minute
var dash_coins: Array = []
var dash_time: float = 0.0
var dash_got: int = 0
var dash_wait: float = 0.0
const DASH_COINS: int = 20
const DASH_SECS: float = 60.0
var critter_walk: float = 0.0  # how far the little animals have walked, for the test log
var critter_runs: int = 0
var critters: Array = []  # harmless little animals: [node, home, target, wait, phase, kind]
const ANIMAL_KINDS: Array = ["bunny", "penguin", "frog", "lizard", "mouse", "crab", "hatchling", "cat"]
const CRITTER_ISLANDS: Dictionary = {"marsh": ["frog", 6], "dragon": ["lizard", 5], "ember": ["lizard", 5], "toy": ["mouse", 6], "dino": ["hatchling", 6], "spooky": ["cat", 5], "candy": ["bunny", 5], "frost": ["penguin", 7], "garden": ["bunny", 6], "jungle": ["bunny", 4], "sky": ["bunny", 4], "shoals": ["crab", 6], "kraken": ["crab", 5], "starfall": ["crab", 5], "cove": ["crab", 4], "thunder": ["crab", 4]}
var aurora: Node3D = null  # northern lights over the cold islands at night
var bouncers: Array = []  # bouncy mushrooms: [node, cap, squash, [coins]]
const SKY_MOODS: Dictionary = {
	"spooky": [Color(0.3, 0.2, 0.46), Color(0.98, 0.56, 0.26), 0.7, Color(1.0, 0.72, 0.45), Color(0.62, 0.5, 0.66), 0.0],  # a hazy autumn evening
	"starfall": [Color(0.07, 0.06, 0.26), Color(0.42, 0.3, 0.72), 0.8, Color(0.82, 0.8, 1.0), Color(0.5, 0.5, 0.85), 0.75],  # twilight, with the stars out all day
	"ember": [Color(0.3, 0.15, 0.13), Color(1.0, 0.5, 0.2), 0.82, Color(1.0, 0.78, 0.55), Color(0.66, 0.5, 0.48), 0.0],  # smoke and firelight
	"dragon": [Color(0.26, 0.13, 0.16), Color(0.95, 0.42, 0.2), 0.82, Color(1.0, 0.74, 0.52), Color(0.62, 0.48, 0.5), 0.0]}
const SEA_MOODS: Dictionary = {  # [deep water, shallows]
	"ember": [Color(0.24, 0.09, 0.12), Color(0.9, 0.47, 0.3)],
	"dragon": [Color(0.22, 0.08, 0.14), Color(0.86, 0.42, 0.32)],
	"spooky": [Color(0.17, 0.1, 0.32), Color(0.78, 0.5, 0.58)],
	"starfall": [Color(0.05, 0.04, 0.3), Color(0.42, 0.46, 0.98)]}
const BOUNCE_ISLANDS: Dictionary = {"toy": 4, "candy": 4, "garden": 4, "jungle": 2, "marsh": 3, "sky": 3, "dino": 3, "spooky": 3}
const BONE_TOTAL: int = 16
var star_timer: float = 12.0
var tips: Dictionary = {}  # one-time hints already shown
var autosave_timer: float = 0.0
var pet_cooldown: float = 0.0
var pets: int = 0
var gfx: int = -1  # graphics: -1 not chosen yet (measured in the first seconds), 1 best looking, 0 fast
var gfx_time: float = 0.0
var gfx_frames: int = 0
var mouse_speed: int = 5  # 1 slow .. 9 fast, set on the pause screen
var dog_xp: int = 0  # Biscuit earns this by digging, hauling and fighting
var badges: Dictionary = {}  # badge name -> true
var badge_queue: Array = []
var defeated_total: int = 0
var bottles: Dictionary = {}  # island id -> true once its message bottle is found
var helpers: Array = []
var sea_mat: ShaderMaterial
var water_time: float = 0.0
var found: Dictionary = {}  # island id -> names of treasure brought aboard
var shells_taken: Dictionary = {}  # island id -> indexes of collected shells
var tutorial_step: int = 0

var shells: int = 0
var snacks: int = 5
var max_snacks: int = 5
var uncovered: int = 0
var defeated: int = 0
var support_used: bool = false
var star_told: bool = false
var tricks_tried: Dictionary = {}
var decoy_timer: float = 0.0
var decoy_cooldown: float = 0.0
var decoy_pos: Vector3 = Vector3.ZERO
var current_target = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


# The window and taskbar icon: a little ship drawn in code (there are no art files).
func _make_icon() -> Image:
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.25, 0.6, 0.95))
	for y in range(64):
		for x in range(64):
			var c = null
			if y >= 50:
				c = Color(0.1, 0.35, 0.75)  # sea
			if y >= 40 and y < 52 and x >= 10 + (y - 40) and x <= 54 - (y - 40):
				c = Color(0.5, 0.3, 0.15)  # hull
			if x >= 30 and x <= 32 and y >= 8 and y < 40:
				c = Color(0.3, 0.2, 0.1)  # mast
			if y >= 10 and y < 37 and x > 33 and x <= 33 + (y - 10) * 0.7:
				c = Color(1.0, 1.0, 0.95)  # main sail
			if y >= 16 and y < 37 and x < 29 and x >= 29 - (y - 16) * 0.6:
				c = Color(0.95, 0.85, 0.3)  # small golden sail
			if c != null:
				img.set_pixel(x, y, c)
	return img


func _ready() -> void:
	rng.seed = 2026
	if DisplayServer.get_name() != "headless":
		DisplayServer.set_icon(_make_icon())
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var selftest: bool = args.has("--selftest")
	var start_at: String = ""
	for a in args:
		if a.begins_with("--start="):
			start_at = a.substr(8)
	# A copy unpacked in a test folder (...\\test-45.6\\FullSail\\) or run with FULLSAIL_TEST set never touches the real save,
	# even when it is started without any test switch.
	var in_test_folder: bool = false
	for part in OS.get_executable_path().replace("\\", "/").split("/"):
		if part.begins_with("test-") and part.length() > 5 and part.substr(5, 1).is_valid_int():
			in_test_folder = true
	if OS.get_environment("FULLSAIL_TEST") != "":
		in_test_folder = true
	if in_test_folder:
		save_path = "user://test_save.json"
		print("SAVE test copy: using the test save")
	if selftest or start_at != "":
		save_path = "user://test_save.json"
		for old in [save_path, save_path + ".bak", save_path + ".new"]:
			if FileAccess.file_exists(old):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(old))

	_build_sky()
	# The sea is always there
	var sea_mesh: PlaneMesh = PlaneMesh.new()
	sea_mesh.size = Vector2(3000.0, 3000.0)
	var water: MeshInstance3D = MeshInstance3D.new()
	water.mesh = sea_mesh
	water.position = Vector3(0, -0.15, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	sea_mat = Look.water_material()
	# tell the water where every island lies, so its shallows can fade softly to deep sea from the ship too
	var isle_spots: PackedVector3Array = PackedVector3Array()
	for isle in Data.islands() + [Data.secret_island(), Data.final_island()]:
		if isle.has("sea_pos") and isle_spots.size() < 24:
			isle_spots.append(Vector3(isle["sea_pos"].x, isle["sea_pos"].y, float(isle["radius"])))
	sea_mat.set_shader_parameter("isles", isle_spots)
	sea_mat.set_shader_parameter("isle_count", isle_spots.size())
	print("SEA soft shallows round ", isle_spots.size(), " islands")
	water.material_override = sea_mat
	# A dark sea floor far below, so deep water has something to fade into
	var floor_mesh: PlaneMesh = PlaneMesh.new()
	floor_mesh.size = Vector2(3000.0, 3000.0)
	var sea_floor: MeshInstance3D = U.mesh(self, floor_mesh, Color(0.03, 0.12, 0.3), Vector3(0, -14.0, 0))
	sea_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cloud_parts: Array = Look.clouds(self)
	cloud_root = cloud_parts[0]
	cloud_mat = cloud_parts[1]
	var star_parts: Array = Look.stars(self)
	star_root = star_parts[0]
	star_mat = star_parts[1]
	fireflies = Look.fireflies(self)
	butterflies = Look.butterflies(self)
	for drift_kind in ["snow", "embers", "leaves", "sprinkles"]:
		drifts[drift_kind] = Look.drift(self, drift_kind)
	for g in range(5):
		gulls.append(Look.gull(self))

	hud = HudScript.new()
	add_child(hud)
	hud.name_edit.text_submitted.connect(_on_name_entered)
	hud.menu_key.connect(_on_menu_key)
	hud.radar.main = self
	sfx = SfxScript.new()
	add_child(sfx)
	sfx.start_music()

	player = PlayerScript.new()
	player.main = self
	add_child(player)

	dog = DogScript.new()
	dog.main = self
	add_child(dog)

	marker = U.mesh(self, U.cyl(0.35, 0.0, 0.6), Color(1.0, 0.9, 0.2), Vector3.ZERO, Vector3.ZERO, 2.0)
	marker.visible = false

	decoy = Node3D.new()
	add_child(decoy)
	U.mesh(decoy, U.sphere(0.3), Color(0.45, 0.3, 0.15), Vector3(0, 0.3, 0))
	U.label3d(decoy, "CLACK! CLACK!", Vector3(0, 1.4, 0), 72, Color(1.0, 0.6, 0.2))
	decoy.visible = false

	load_game()
	for ga in args:
		if ga.begins_with("--emblem="):
			sail_emblem = clampi(int(ga.substr(9)), 0, EMBLEMS.size() - 1)  # test hook
			sail_color = 1
		if ga.begins_with("--gfx="):
			gfx = clampi(int(ga.substr(6)), 0, 1)
			_apply_gfx()
	_apply_upgrades()
	_enter_island(island_id)
	if tutorial_step >= 8:
		hud.set_help(false)
	if tutorial_step == 0 and island_id == "cove":
		hud.message("Welcome to Pup's Cove, Captain Max!", 5.0)
	else:
		hud.message("Welcome back, Captain Max!", 4.0)

	if not selftest and (start_at == "" or start_at == "new"):
		# "--start=new" is a brand new game on the test save, exactly as a first-time player sees it
		_show_title()
	if selftest:
		print("SELFTEST music ", sfx.music != null, " toggle ", sfx.toggle_music(), " ", sfx.toggle_music())
		print("SELFTEST audio ", sfx.report())
		_selftest()
	elif start_at == "sea":
		for a in args:
			if a.begins_with("--own="):
				upgrades[a.substr(6)] = true
			if a.begins_with("--crew="):
				crew[a.substr(7)] = true
		set_sail()
		if args.has("--night"):
			time_of_day = NIGHT_START + 0.06
		if args.has("--dawn"):
			time_of_day = 0.985  # test hook: the last of the night, so morning comes within half a minute
		if args.has("--dusk"):
			time_of_day = NIGHT_START - 0.06  # test hook: late afternoon, so night falls after about half a minute of play
		if args.has("--autoplay"):
			_autoplay()
	elif start_at == "new":
		pass
	elif start_at != "":
		tutorial_step = 9
		gold = 500
		for a in args:
			if a.begins_with("--doglevel="):
				dog_xp = DOG_LEVELS[clampi(int(a.substr(11)) - 1, 0, 5)]
				_apply_upgrades()
			if a.begins_with("--crew="):
				crew[a.substr(7)] = true
			if a.begins_with("--own="):
				upgrades[a.substr(6)] = true
				_apply_upgrades()
		_enter_island(start_at)
		if args.has("--night"):
			time_of_day = NIGHT_START + 0.06
		if args.has("--dawn"):
			time_of_day = 0.985  # test hook: the last of the night, so morning comes within half a minute
		if args.has("--dusk"):
			time_of_day = NIGHT_START - 0.06  # test hook: late afternoon, so night falls after about half a minute of play
		if args.has("--rainbow"):
			_start_rainbow()
		if args.has("--zoo"):
			_zoo()
		elif args.has("--autoplay"):
			_autoplay()


# ---------------------------------------------------------------- sky

func _build_sky() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Soft bloom on glowing things, gentle shading in corners, haze toward the horizon
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 3.2
	env.ssao_power = 1.8
	env.fog_enabled = true
	env.fog_density = 0.0011
	env.fog_aerial_perspective = 0.75
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.15
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.05
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 1.6
	sun.light_angular_distance = 0.6  # 1.2 gave grainy speckled penumbras; 0.5 measured half the grain at the same speed
	add_child(sun)
	vignette = Look.vignette(self)
	_apply_gfx()
	_update_sky()


# Graphics quality. "Fast" drops the costly extras so the game runs well on a weaker PC.
func _apply_gfx() -> void:
	var best: bool = gfx != 0
	env.ssao_enabled = best
	env.glow_enabled = best
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if best else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 85.0 if best else 60.0
	sun.directional_shadow_blend_splits = best
	sun.shadow_blur = 1.6 if best else 1.0
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if best else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)  # HIGH cost 18% of the frame rate for a little less grain
	for shadow_arg in OS.get_cmdline_user_args():
		# test hooks for tuning the sun's shadows: --sunangle=0.4 --shadowq=2 --sunblur=2.0
		if shadow_arg.begins_with("--sunangle="):
			sun.light_angular_distance = float(shadow_arg.substr(11))
		if shadow_arg.begins_with("--shadowq="):
			RenderingServer.directional_soft_shadow_filter_set_quality(clampi(int(shadow_arg.substr(10)), 0, 5))
		if shadow_arg.begins_with("--sunblur="):
			sun.shadow_blur = float(shadow_arg.substr(10))
	if best:
		print("GFX sun angle ", sun.light_angular_distance, " blur ", sun.shadow_blur)
	get_viewport().scaling_3d_scale = 1.0 if best else 0.72
	# Smooth edges: without this every outline, shadow edge and thin line was stair-stepped
	var smooth: int = 2 if best else 0
	for aa_arg in OS.get_cmdline_user_args():
		if aa_arg.begins_with("--msaa="):  # test hook: 0, 2, 4 or 8
			smooth = int(aa_arg.substr(7))
	get_viewport().msaa_3d = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X, 8: Viewport.MSAA_8X}.get(smooth, Viewport.MSAA_2X)
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if _arg("--nofxaa") else Viewport.SCREEN_SPACE_AA_FXAA
	print("GFX smooth edges msaa ", smooth, " fxaa ", not _arg("--nofxaa"))
	if vignette != null:
		vignette.visible = best
	# Test hook --off=ssao,glow,shadows,soft,splits,fog,dof,grass: switch single effects off to measure their cost
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--off="):
			test_off = a.substr(6).split(",")
	if test_off.has("ssao"):
		env.ssao_enabled = false
	if test_off.has("glow"):
		env.glow_enabled = false
	if test_off.has("fog"):
		env.fog_enabled = false
	if test_off.has("shadows"):
		sun.shadow_enabled = false
	if test_off.has("soft"):
		sun.shadow_blur = 1.0
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	if test_off.has("splits"):
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_blend_splits = false


# Test hook --esctest: Esc opens the main menu, 0 arms the new game, then Esc backs out
# (with --escerase a second 0 really starts over; test saves only).
var esc_stage: int = 0
func _esc_test() -> void:
	var t: int = Time.get_ticks_msec() - int(hitch_clock * 0.0)
	if esc_stage == 0 and hitch_clock > 6.0:
		esc_stage = 1
		esc_at = Time.get_ticks_msec()
		_on_menu_key(KEY_ESCAPE)
		print("ESCTEST esc pressed, paused ", paused, " menu ", menu_open)
	elif esc_stage == 1 and t - esc_at > 1500:
		esc_stage = 2
		if DisplayServer.get_name() != "headless":
			get_viewport().get_texture().get_image().save_png("user://shots/esc_menu.png")
		_on_menu_key(KEY_0)
		print("ESCTEST 0 pressed, armed ", erase_armed, " paused ", paused, " rows ", hud.menu_box.get_child_count(), " panel ", hud.log_panel.size)
	elif esc_stage == 2 and t - esc_at > 3000:
		esc_stage = 4
		if DisplayServer.get_name() != "headless":
			get_viewport().get_texture().get_image().save_png("user://shots/esc_armed.png")
		_on_menu_key(KEY_G)
		print("ESCTEST G pressed, gentle ", gentle, " panel ", hud.log_panel.size)
	elif esc_stage == 4 and t - esc_at > 4500:
		esc_stage = 3
		if DisplayServer.get_name() != "headless":
			get_viewport().get_texture().get_image().save_png("user://shots/esc_gentle.png")
		_on_menu_key(KEY_G)
		if _arg("--escerase"):
			_on_menu_key(KEY_0)
			print("ESCTEST erased, gold ", gold, " treasures ", total_found(), " paused ", paused, " island ", island_id)
		else:
			_on_menu_key(KEY_ESCAPE)
			print("ESCTEST esc again, paused ", paused, " gold ", gold, " treasures ", total_found())
var esc_at: int = 0


# On a PC that has never chosen, watch the speed for a few seconds of play and switch to
# fast graphics by itself when the game runs slowly.
func _measure_gfx(delta: float) -> void:
	if title_open or menu_open or DisplayServer.get_name() == "headless":
		return
	if gfx == 1 and not tips.has("gfx_recheck") and mode == "island" and (not _arg("--autoplay") or _arg("--gfxcheck")):
		# A PC that chose the best looks long ago gets one more check: a bug report showed a laptop
		# running at 36 to 43 frames a second. Under 46 it switches to fast, once; V switches back.
		gfx_time += delta
		if gfx_time >= 4.0:
			gfx_frames += 1
		if gfx_time >= 16.0:
			var again: float = float(gfx_frames) / (gfx_time - 4.0)
			tips["gfx_recheck"] = true
			print("GFX recheck fps=", int(again))
			if again < 46.0 or _arg("--gfxslow"):
				gfx = 0
				_apply_gfx()
				hud.message_hold("The game was running slowly, so graphics are now set to FAST. To change it back press Esc, then V.", 8.0, 5.0)
			save_game()
		return
	if gfx != -1:
		return
	gfx_time += delta
	if gfx_time < 3.0:
		return
	gfx_frames += 1
	if gfx_time >= 9.0:
		var rate: float = float(gfx_frames) / (gfx_time - 3.0)
		gfx = 1 if rate >= 46.0 else 0
		print("GFX measured fps=", int(rate), " chosen=", gfx)
		if gfx == 0:
			_apply_gfx()
			hud.message("Graphics set to FAST so the game runs smoothly on this PC. Press Esc, then V to change it.", 7.0)
		save_game()


func _daylight_at(t: float) -> float:
	var w: float = 0.04
	if t < w:
		return 0.5 + 0.5 * t / w
	if t < NIGHT_START - w:
		return 1.0
	if t < NIGHT_START + w:
		return 1.0 - (t - (NIGHT_START - w)) / (2.0 * w)
	if t < 1.0 - w:
		return 0.0
	return 0.5 * (t - (1.0 - w)) / w


func _update_sky() -> void:
	daylight = _daylight_at(time_of_day)
	var arc: float
	if time_of_day < NIGHT_START:
		arc = lerpf(0.25, PI - 0.25, time_of_day / NIGHT_START)
	else:
		arc = lerpf(0.25, PI - 0.25, (time_of_day - NIGHT_START) / (1.0 - NIGHT_START))
	sun.rotation = Vector3(-arc, 0.6, 0.0)
	sun.light_energy = lerpf(0.4, 1.35, daylight) + flash * 2.0
	var dusk: float = 1.0 - absf(daylight - 0.5) * 2.0
	# Golden light at sunrise and sunset
	sun.light_color = Color(0.6, 0.7, 1.0).lerp(Color(1.0, 0.93, 0.8), daylight).lerp(Color(1.0, 0.62, 0.34), dusk * 0.75)
	# Cool sky light in the shade and warm sunlight give the day its depth
	env.ambient_light_color = Color(0.36, 0.42, 0.68).lerp(Color(0.62, 0.74, 0.96), daylight)
	env.ambient_light_energy = lerpf(0.78, 0.62, daylight) + flash * 2.5
	if sea_mat != null:
		sea_mat.set_shader_parameter("night", 1.0 - daylight)
		sea_mat.set_shader_parameter("rain", rain_amount)
	var top: Color = Color(0.02, 0.03, 0.1).lerp(Color(0.25, 0.55, 0.95), daylight)
	var horizon: Color = Color(0.08, 0.1, 0.22).lerp(Color(0.7, 0.85, 1.0), daylight)
	horizon = horizon.lerp(Color(1.0, 0.55, 0.25), dusk * 0.7)
	top = top.lerp(Color(0.5, 0.3, 0.55), dusk * 0.35)
	if rain_amount > 0.0:
		top = top.lerp(Color(0.3, 0.33, 0.38) * lerpf(0.25, 1.0, daylight), rain_amount * 0.8)
		horizon = horizon.lerp(Color(0.5, 0.53, 0.58) * lerpf(0.25, 1.0, daylight), rain_amount * 0.8)
	# Some islands live under a sky of their own, even at noon: [top, horizon, how much, sunlight tint, shade tint, stars by day]
	var star_floor: float = 0.0
	if mode == "island" and SKY_MOODS.has(island_id):
		var mood: Array = SKY_MOODS[island_id]
		var dim: float = lerpf(0.3, 1.0, daylight)
		top = top.lerp(mood[0] * dim, mood[2])
		horizon = horizon.lerp(mood[1] * dim, mood[2])
		sun.light_color = sun.light_color.lerp(mood[3], 0.55)
		env.ambient_light_color = env.ambient_light_color.lerp(mood[4], 0.5)
		star_floor = mood[5]
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_horizon_color = horizon
	sky_mat.ground_bottom_color = top.darkened(0.5)
	env.fog_light_color = horizon
	if cloud_mat != null:
		cloud_mat.albedo_color = Color(0.32, 0.36, 0.5).lerp(Color(1.0, 1.0, 1.0), daylight).lerp(Color(1.0, 0.72, 0.55), dusk * 0.5)
		cloud_mat.emission_energy_multiplier = lerpf(0.02, 0.32, daylight)
		if mode == "island" and SKY_MOODS.has(island_id):
			# clouds take on the island's sky colour instead of staying daytime white
			var cloud_tint: Color = SKY_MOODS[island_id][1]
			cloud_mat.albedo_color = cloud_mat.albedo_color.lerp(cloud_tint.lightened(0.25) * lerpf(0.3, 1.0, daylight), 0.6)
			cloud_mat.emission_energy_multiplier *= 0.5
		star_mat.albedo_color = Color(1.0, 1.0, 1.0, maxf(star_floor, clampf(1.0 - daylight * 2.2, 0.0, 1.0)) * (1.0 - rain_amount * 0.8))


# Clouds drift, stars and fireflies stay around the camera.
func _update_look(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cloud_root == null:
		return
	var at: Vector3 = cam.global_position
	Look.drift_clouds(cloud_root, delta, at)
	star_root.position = at
	var night_out: bool = mode == "island" and daylight < 0.3 and rain_amount < 0.3
	if mode == "island" and player != null and dog != null:
		var feet: PackedVector3Array = PackedVector3Array([player.global_position, dog.global_position])
		for hand in helpers:
			if is_instance_valid(hand):
				feet.append(hand.global_position)
		Look.grass_walkers(feet)
	if fireflies.emitting != night_out:
		fireflies.emitting = night_out
	if night_out and player != null:
		fireflies.global_position = player.global_position + Vector3(0, 1.6, 0)
	# Butterflies by day (not on the frozen or stormy islands), and the title view slowly turns
	if butterflies != null:
		var sunny: bool = mode == "island" and daylight > 0.7 and rain_amount < 0.2 and island_id != "frost" and island_id != "thunder" and island_id != "ember" and island_id != "kraken" and island_id != "dragon"
		if butterflies.emitting != sunny:
			butterflies.emitting = sunny
		if sunny and player != null:
			butterflies.global_position = player.global_position + Vector3(0, 1.2, 0)
			if _arg("--flutter") and not flutter_shot:
				flutter_shot = true
				butterflies.emission_box_extents = Vector3(2.2, 0.5, 2.2)
				butterflies.initial_velocity_max = 0.5
				test_view("flutter", player.global_position + Vector3(3.2, 2.0, 3.2), player.global_position + Vector3(0, 1.2, 0), 7.0)
	# Snow on the frozen island, glowing embers on the fire islands, falling leaves in the jungle and garden
	var air: String = ""
	if mode == "island" and player != null:
		if island_id == "frost":
			air = "snow"
		elif island_id == "ember" or island_id == "dragon":
			air = "embers"
		elif (island_id == "jungle" or island_id == "garden" or island_id == "marsh") and rain_amount < 0.2:
			air = "leaves"
		elif island_id == "candy" and rain_amount < 0.2:
			air = "sprinkles"
	for drift_kind in drifts.keys():
		var dp: CPUParticles3D = drifts[drift_kind]
		if dp.emitting != (drift_kind == air):
			dp.emitting = drift_kind == air
		if drift_kind == air:
			# The bits start ahead of a walking Max, so he walks into them and not away from them
			var lead: Vector3 = Vector3(player.velocity.x, 0, player.velocity.z) * 2.2
			var drop: float = 0.3 if air == "embers" else (9.0 if air == "snow" else 6.0)
			dp.global_position = player.global_position + Vector3(0, drop, 0) + lead
	if title_open and mode == "island" and player != null:
		player.yaw += delta * 0.1
	# Far-away things go softly out of focus on the best graphics setting, like a tiny model world
	if player != null and player.camera != null:
		if gfx != 0 and player.camera.attributes == null and not test_off.has("dof"):
			var lens: CameraAttributesPractical = CameraAttributesPractical.new()
			lens.dof_blur_far_enabled = true
			lens.dof_blur_far_distance = 42.0
			lens.dof_blur_far_transition = 50.0
			lens.dof_blur_amount = 0.055
			player.camera.attributes = lens
		elif gfx == 0 and player.camera.attributes != null:
			player.camera.attributes = null
	# Seagulls wheel overhead by day
	gull_time += delta
	for i in range(gulls.size()):
		var bird: Node3D = gulls[i]
		bird.visible = daylight > 0.35 and rain_amount < 0.5 and not (mode == "island" and island_id in ["dino", "spooky"])
		if not bird.visible:
			continue
		var f: float = float(i)
		var a: float = gull_time * (0.22 + f * 0.03) + f * 1.9
		var wide: float = 22.0 + f * 9.0
		bird.position = Vector3(at.x + cos(a) * wide, 17.0 + f * 3.0 + sin(gull_time * 0.5 + f) * 2.0, at.z + sin(a) * wide * 0.8 - 14.0)
		bird.rotation.y = -a + PI
		bird.rotation.z = 0.25
		var flap: float = sin(gull_time * (5.0 + f * 0.6) + f) * 0.55
		var wings: Array = bird.get_meta("wings")
		wings[0].rotation.z = -flap
		wings[1].rotation.z = flap


# ---------------------------------------------------------------- islands and sea

# The Far Sea has its own colours: deep violet water with bright teal shallows.
func set_far_look(amount: float) -> void:
	if sea_mat == null:
		return
	sea_mat.set_shader_parameter("deep", Color(0.03, 0.25, 0.52).lerp(Color(0.2, 0.03, 0.42), amount))
	sea_mat.set_shader_parameter("shallow", Color(0.2, 0.8, 0.78).lerp(Color(0.62, 0.4, 0.95), amount))
	sea_mat.set_shader_parameter("shore_r", 0.0)


func _enter_island(new_id: String) -> void:
	_day_marks()
	_close_menu()
	set_far_look(1.0 if Data.island(new_id).has("far") else 0.0)
	if sea_mat != null:
		sea_mat.set_shader_parameter("shore_r", float(Data.island(new_id)["radius"]))
	if SEA_MOODS.has(new_id) and sea_mat != null:
		# the sea round an island with a sky of its own takes that sky's colours
		sea_mat.set_shader_parameter("deep", SEA_MOODS[new_id][0])
		sea_mat.set_shader_parameter("shallow", SEA_MOODS[new_id][1])
		print("SEA mood round ", new_id)
	if sea != null:
		sea.queue_free()
		sea = null
	if island != null:
		island.queue_free()
		island = null
	var def: Dictionary = Data.island(new_id)
	island_id = def["id"]
	island = IslandScript.new()
	island.main = self
	island.def = def
	add_child(island)
	island_radius = island.radius
	cargo_pos = island.cargo_pos
	spawn_pos = island.spawn_pos
	treasures = island.treasures
	current_target = null
	uncovered = 0
	defeated = 0
	mode = "island"
	player.set_active(true)
	player.global_position = spawn_pos
	player.yaw = 0.0
	player.hearts = player.MAX_HEARTS
	dog.set_active(true)
	dog.global_position = spawn_pos + Vector3(2.0, 0.0, 1.0)
	_place_bone()
	_place_eggs()
	_place_hatchlings()
	_place_pearl()
	_place_sunken()
	_place_minnows()
	_place_seabed()
	_place_jellies()
	_place_bouncers()
	_place_critters()
	_place_dash()
	_place_snowman()
	_place_hazard()
	if island_id == "cove" and _arg("--fame"):
		test_view("fame", island.fame_at + Vector3(0, 2.6, 8.0), island.fame_at + Vector3(0, 1.7, 0), 6.5)  # test hook: a look at the fame board
	_show_news()
	aurora = null
	if island_id in ["frost", "sky"]:
		aurora = Look.aurora(island)
	helpers = []
	for i in range(mini(deckhands, crew_slots())):
		_spawn_helper(i)
	snacks = max_snacks
	if tutorial_step < 8:
		# A short list while Max is learning; the full one is behind H after the tutorial
		hud.set_keys("W A S D  move\nMouse  look\nSpace  jump\nShift  sprint\nLeft-click  send Biscuit\nRight-click  throw clacker\nQ  whistle Biscuit back\nF  toss a snack\nC  Biscuit's big bark\nP  pause")
	else:
		hud.set_keys("W A S D  move\nMouse  look\nSpace  jump\nShift  sprint\nLeft-click  send Biscuit\nRight-click  throw clacker\nQ  whistle Biscuit back\nF  toss a snack\nC  Biscuit's big bark (dizzies creatures)\nT  pet Biscuit\nR  ride Biscuit (needs saddle)\nG  send the deckhands\nE  use the ship, hire crew\nM  music on or off\nEsc  main menu, new game\nP  pause, name your dog and ship\nTab  treasure log\n\nFull Sail " + VERSION)
	_update_log()
	_apply_names(self)
	_apply_sail()
	tip("map", "the round map in the corner shows treasure as gold dots, dig spots as red crosses, awake creatures as red dots, and a boss as a big red dot with a gold ring.")
	if tutorial_step >= 9:
		hud.message("Landed on " + str(def["name"]) + "!", 4.0)


func set_sail() -> void:
	_close_menu()
	if tutorial_step == 8:
		tutorial_step = 9
	save_game()
	if island != null:
		island.queue_free()
		island = null
	treasures = []
	helpers = []
	current_target = null
	marker.visible = false
	decoy.visible = false
	decoy_timer = 0.0
	player.set_active(false)
	dog.set_active(false)
	mode = "sea"
	sea = SeaScript.new()
	sea.main = self
	sea.start_id = island_id
	add_child(sea)
	hud.set_keys("W  sail forward\nS  slow down\nA D  steer\nE  land on an island\n" + ("Space  ring the ship's bell\n" if upgrades.has("shipbell") else "") + "P  pause, name your dog and ship\nTab  treasure log\n\nFull Sail " + VERSION)
	hud.set_hint("A and D steer the Marlin, W speeds up, S slows down. Sail to an island and press E to land. Crates hold gold, glowing bottles hold secrets. Keep clear of sea serpents!")
	_sea_hint()
	_update_log()
	_apply_names(self)
	_apply_sail()
	hud.message("Anchors aweigh!", 3.0)
	tip("pause", "press P to pause. There you can name your dog and ship and see your badges.")
	tip("bottle", "glowing green bottles float near every island. Each one tells of a secret treasure.")
	sfx.play("sail")
	sfx.play("splash")


func crew_slots() -> int:
	if upgrades.has("galleon"):
		return 6
	if upgrades.has("brigantine"):
		return 4
	return 2


func _spawn_helper(index: int) -> void:
	var h = DogScript.new()
	h.main = self
	h.is_helper = true
	h.helper_index = index
	h.position = spawn_pos + Vector3(-2.0 - float(index), 0.0, 2.5)
	island.add_child(h)
	helpers.append(h)


func command_crew() -> void:
	if helpers.size() == 0:
		hud.message("No deckhands yet. Hire some at the ship.", 2.5)
		return
	var goal = current_target
	if goal == null:
		goal = nearest_job()
	if goal == null:
		hud.message("Nothing close by for the deckhands. Walk nearer to a treasure or a creature, then press G.", 3.5)
		return
	if guardian_of(goal) != null:
		hud.message("The boss guards that treasure! Beat the boss first.", 3.5)
		return
	if goal.has_method("target_kind") and goal.target_kind() == "carry" and goal.weight > 0:
		hud.message("Too heavy for deckhands alone. Keep them close and left-click to send Biscuit.", 4.0)
		return
	var sent: int = 0
	for h in helpers:
		if is_instance_valid(h) and h.state == "follow":
			h.command(goal)
			sent += 1
	if sent > 0:
		sfx.play("whistle")
		hud.message("Go, crew!", 1.5)
	else:
		hud.message("The deckhands are all busy or resting.", 2.0)


# With nothing under the +, G sends the deckhands to the closest thing they can work on.
func nearest_job(allow_heavy: bool = false):
	var best = null
	var best_d: float = 16.0
	for n in get_tree().get_nodes_in_group("targetable"):
		if n.is_queued_for_deletion() or not n.is_targetable():
			continue
		if n.has_method("stun"):
			if not n.is_awake() or n.kind == "goldbug":
				continue
		elif n.target_kind() == "carry" and n.weight > 0 and not allow_heavy:
			continue
		var d: float = n.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func island_total() -> int:
	return Data.island(island_id)["treasures"].size()


func island_found() -> int:
	return found.get(island_id, []).size()


# Builds the rainbow (once) and stands it far off, on the side of the sky away from the sun.
func _start_rainbow() -> void:
	if player == null:
		return
	if rainbow == null:
		rainbow = Node3D.new()
		add_child(rainbow)
		var bands: Array = [Color(1.0, 0.2, 0.2), Color(1.0, 0.6, 0.15), Color(1.0, 0.95, 0.25), Color(0.3, 0.9, 0.35), Color(0.25, 0.55, 1.0), Color(0.6, 0.35, 0.95)]
		for i in range(bands.size()):
			var ring: TorusMesh = TorusMesh.new()
			ring.outer_radius = 150.0 - float(i) * 4.0
			ring.inner_radius = ring.outer_radius - 4.0
			ring.rings = 72
			ring.ring_segments = 6
			var m: StandardMaterial3D = StandardMaterial3D.new()
			m.albedo_color = Color(bands[i].r, bands[i].g, bands[i].b, 0.0)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.disable_fog = true
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = ring
			mi.material_override = m
			mi.rotation_degrees = Vector3(90, 0, 0)
			mi.scale = Vector3(1.0, 0.15, 1.0)  # a flat ribbon, not a fat tube
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rainbow.add_child(mi)
			rainbow_mats.append(m)
	var away: Vector3 = -sun.global_transform.basis.z
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3(0, 0, -1)
	away = away.normalized()
	rainbow.global_position = Vector3(player.global_position.x, -12.0, player.global_position.z) + away * 330.0
	rainbow.look_at(Vector3(player.global_position.x, -12.0, player.global_position.z), Vector3.UP)
	rainbow_time = 80.0
	hud.message("The shower has passed. Look, a rainbow!", 5.0)
	sfx.play("sparkle")


# The tune and the background sounds follow what is going on: sea, island day, night, boss fight.
func _update_sound(delta: float) -> void:
	boss_near = maxf(0.0, boss_near - delta)
	var want: String = "island"
	var background: String = "waves"
	if mode == "sea":
		want = "sea"
		background = "sea"
		# Beyond the Storm Wall the music turns strange and grand
		if sea != null and sea.boat != null and Vector2(sea.boat.position.x, sea.boat.position.z).length() > sea.WALL:
			want = "far"
	elif boss_near > 0.0 and not title_open:
		want = "boss"
	elif is_night:
		want = "night"
		background = "night"
	elif island != null and str(island.def["id"]) in ["toy", "candy"] and sfx.tunes.has("toy"):
		want = "toy"  # a music box waltz for the two playful islands
	elif island != null and str(island.def["id"]) == "dino" and sfx.tunes.has("dino"):
		want = "dino"  # stomping drums for the Fossil Dunes
	elif island != null and str(island.def["id"]) == "spooky" and sfx.tunes.has("spooky"):
		want = "spooky"  # a tiptoe waltz for Pumpkin Hollow
	elif island != null and bool(island.def.get("far", false)):
		want = "far"
	# By day, leafy islands are full of birdsong and the cold or stormy ones have a high wind
	if mode == "island" and not is_night and island != null:
		var here: String = str(island.def["id"])
		if here in ["jungle", "garden", "marsh"]:
			background = "birds"
		elif here in ["frost", "sky", "thunder"]:
			background = "wind"
	# The lava islands rumble and bubble day and night
	if mode == "island" and island != null and str(island.def["id"]) in ["ember", "dragon"]:
		background = "lava"
	if not sfx.amb.has(background):
		background = "waves"
	if want == "far" and not sfx.tunes.has("far"):
		want = "sea" if mode == "sea" else "island"
	sfx.set_mood(want, background)
	sfx.update_mix(delta)


# ---------------------------------------------------------------- game loop

var hitch_count: int = 0
var hitch_clock: float = 0.0
var last_save_at: float = -99.0
var last_save_ms: int = 0


var trick_test: float = 6.0


func _process(delta: float) -> void:
	if slow_until > 0 and Time.get_ticks_msec() >= slow_until:
		slow_until = 0
		if not paused:
			Engine.time_scale = 1.0
		print("VICTORY slow motion over, scale ", Engine.time_scale)
	water_time += delta
	if mode == "island" and _arg("--tricks"):
		# test hook: Max pets Biscuit every three seconds
		trick_test -= delta
		if trick_test <= 0.0:
			trick_test = 3.0
			pet_dog()
	# test log: a frame that took far too long, and what the banner said at the time
	hitch_clock += delta
	if delta > 0.09 and hitch_clock > 3.0 and hitch_count < 30:
		hitch_count += 1
		print("HITCH ", int(delta * 1000.0), " ms at ", snappedf(hitch_clock, 0.1), " s, save ", snappedf(hitch_clock - last_save_at, 0.1), " s ago took ", last_save_ms, " ms, banner: ", hud.message_label.text.left(40))
	_update_shooting_star(delta)
	_update_sound(delta)
	_measure_gfx(delta)
	if _arg("--esctest"):
		_esc_test()
	bark_cooldown = maxf(0.0, bark_cooldown - delta)
	pet_cooldown = maxf(0.0, pet_cooldown - delta)
	autosave_timer += delta
	if autosave_timer >= 60.0 and not title_open:
		autosave_timer = 0.0
		save_game()
	if mode == "island" and tutorial_step >= 9 and not help_folded and not menu_open:
		help_time += delta
		if help_time > 75.0:
			help_folded = true
			if hud.help_shown:
				hud.set_help(false)
	_show_badges(delta)
	_fireworks(delta)
	_update_rain(delta)
	_update_look(delta)
	_update_time(delta)
	if mode == "island" and island != null:
		_update_shells(delta)
		_update_target()
		_update_decoy(delta)
		_update_restock()
		_update_crew(delta)
		_update_stars(delta)
		_update_bone()
		_update_eggs()
		_update_hatchlings()
		_update_pearl()
		_update_sunken()
		_update_minnows()
		_update_jellies()
		_update_snowman()
		_update_hazard()
		_update_fame(delta)
		_update_bouncers(delta)
		_update_critters(delta)
		_update_dash(delta)
		if aurora != null and is_instance_valid(aurora):
			Look.set_aurora(aurora, clampf((0.45 - daylight) * 3.0, 0.0, 1.0))
		var burn = island.in_lava(player.global_position, -0.3)
		if burn != null:
			player.take_hit(1, burn, "lava")
		elif lava_warned <= 0.0 and island.in_lava(player.global_position, 2.2) != null:
			lava_warned = 8.0
			hud.message("Hot! Lava right there. Do not step past the black rocks!", 2.5)
		lava_warned = maxf(0.0, lava_warned - delta)
		_update_tutorial()
	elif mode == "sea" and sea != null:
		hud.set_target(sea.prompt())
	hud.set_target_low(mode == "sea")
	_update_hud()


# Rain showers drift over the islands now and then. Thunder Reef is always stormy.
func _update_rain(delta: float) -> void:
	if rain == null:
		rain = CPUParticles3D.new()
		var drop: BoxMesh = BoxMesh.new()
		drop.size = Vector3(0.025, 0.6, 0.025)
		rain.mesh = drop
		rain.material_override = U.mat(Color(0.75, 0.85, 1.0), 0.0, true)
		rain.amount = 500
		rain.lifetime = 0.9
		rain.local_coords = false
		rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		rain.emission_box_extents = Vector3(26, 1, 26)
		rain.direction = Vector3(0.15, -1, 0)
		rain.spread = 2.0
		rain.gravity = Vector3(0, -20, 0)
		rain.initial_velocity_min = 22.0
		rain.initial_velocity_max = 28.0
		rain.emitting = false
		rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rain)
	var on_island: bool = mode == "island" and island != null and player != null and not title_open
	var want: bool = false
	if on_island:
		if island_id == "thunder":
			want = true
		elif tutorial_step >= 9 and island_id != "frost" and island_id != "ember":
			rain_timer -= delta
			if rain_timer <= 0.0:
				if rain.emitting:
					rain_timer = randf_range(170.0, 320.0)
					rain.emitting = false
					if daylight > 0.6:
						_start_rainbow()
				else:
					rain_timer = randf_range(40.0, 70.0)
					rain.emitting = true
					hud.message("A rain shower rolls in over the island.", 3.0)
			want = rain.emitting
	if on_island and _arg("--rain"):
		want = true  # test hook
	if rain.emitting != want:
		rain.emitting = want
	rain_amount = move_toward(rain_amount, 1.0 if want else 0.0, delta * 0.4)
	if on_island:
		rain.global_position = player.global_position + Vector3(0, 16, 0)
	# After a daytime shower a rainbow stands over the sea for a while
	rainbow_time = maxf(0.0, rainbow_time - delta)
	if rainbow != null:
		rainbow_amount = move_toward(rainbow_amount, 1.0 if rainbow_time > 0.0 and on_island and daylight > 0.4 else 0.0, delta * 0.25)
		rainbow.visible = rainbow_amount > 0.01
		for m in rainbow_mats:
			m.albedo_color.a = rainbow_amount * 0.5
	# Lightning flickers over Thunder Reef
	flash = move_toward(flash, 0.0, delta * 2.2)
	if on_island and island_id == "thunder":
		flash_wait -= delta
		if flash_wait <= 0.0:
			flash_wait = randf_range(7.0, 18.0)
			lightning()


func lightning() -> void:
	flash = 1.0
	sfx.play("thunder")
	player.jolt(0.15)


# Save when the window is closed, so shells and gold are never lost.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and hud != null and player != null and not title_open:
		save_game()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		# Gamepad basics: Start pauses, D-pad right is the E key, Back opens the log
		if naming != "":
			return
		if event.button_index == JOY_BUTTON_START:
			if not title_open and (paused or not menu_open):
				_set_paused(not paused)
			elif title_open:
				_use()
		elif paused:
			return
		elif menu_open and not title_open:
			pad_used = true
			get_viewport().set_input_as_handled()
			if event.button_index == JOY_BUTTON_DPAD_UP:
				menu_cursor = maxi(0, menu_cursor - 1)
				_refresh_menu()
			elif event.button_index == JOY_BUTTON_DPAD_DOWN:
				menu_cursor = mini(menu_cursor + 1, menu_items.size() - 1)
				_refresh_menu()
			elif event.button_index == JOY_BUTTON_A:
				_menu_choice(menu_cursor)
				if menu_open:
					_refresh_menu()
			elif event.button_index == JOY_BUTTON_B or event.button_index == JOY_BUTTON_DPAD_RIGHT:
				_close_menu()
		elif event.button_index == JOY_BUTTON_DPAD_RIGHT or (title_open and event.button_index == JOY_BUTTON_A):
			_use()
		elif event.button_index == JOY_BUTTON_BACK and not menu_open:
			_update_log()
			hud.toggle_log()
		return
	if not (event is InputEventKey):
		return
	if not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	if key == KEY_F11:
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if naming != "":
		if key == KEY_ESCAPE:
			var was_bug: bool = naming == "bug"
			naming = ""
			hud.stop_asking()
			if was_bug and not bug_was_paused:
				_set_paused(false)
			else:
				_show_pause()
		return
	if key == KEY_F2 and not title_open:
		_start_bug_report()
		return
	if key == KEY_F3 and not title_open and not menu_open:
		_take_photo()
		return
	if key == KEY_P and not title_open and (paused or not menu_open):
		_set_paused(not paused)
		return
	if paused:
		if key != KEY_0 and erase_armed:
			erase_armed = false  # any other key calls the new game off
			if key != KEY_E and key != KEY_ESCAPE:
				_show_pause()
		if key == KEY_E or key == KEY_ESCAPE:
			_set_paused(false)
		elif key == KEY_0:
			if erase_armed:
				_set_paused(false)
				_erase_game()
				print("MENU new game started from the main menu")
			else:
				erase_armed = true
				_show_pause()
		elif key == KEY_N:
			_start_naming("dog")
		elif key == KEY_G:
			gentle = not gentle
			save_game()
			_show_pause()
		elif key == KEY_B:
			_start_naming("ship")
		elif key == KEY_M:
			sfx.toggle_music()
		elif key == KEY_V:
			gfx = 0 if gfx != 0 else 1
			_apply_gfx()
			save_game()
			_show_pause()
		elif key == KEY_EQUAL or key == KEY_KP_ADD:
			mouse_speed = mini(9, mouse_speed + 1)
			save_game()
			_show_pause()
		elif key == KEY_MINUS or key == KEY_KP_SUBTRACT:
			mouse_speed = maxi(1, mouse_speed - 1)
			save_game()
			_show_pause()
		return
	if key == KEY_ESCAPE and not title_open:
		# Esc opens the main menu (asked for in a bug report); in the ship menu it just closes it
		if menu_open:
			_close_menu()
		else:
			_set_paused(true)
			print("MENU main menu opened with Esc")
		return
	if key == KEY_TAB or key == KEY_L:
		if not menu_open:
			_update_log()
			hud.toggle_log()
	elif key == KEY_E or (title_open and (key == KEY_ENTER or key == KEY_SPACE)):
		_use()
	elif menu_open and not title_open and key == KEY_R:
		_rest()
	elif menu_open and not title_open and not paused and key == KEY_J:
		hat_style = (hat_style + 1) % HATS.size()
		while not hat_owned(hat_style):
			hat_style = (hat_style + 1) % HATS.size()
		player.set_hat(hat_style)
		sfx.play("click")
		save_game()
		_refresh_menu()
	elif menu_open and not title_open and not paused and key == KEY_Z:
		sail_emblem = (sail_emblem + 1) % EMBLEMS.size()
		_apply_sail()
		save_game()
		_refresh_menu()
	elif menu_open and not title_open and not paused and key == KEY_C:
		sail_color = (sail_color + 1) % SAILS.size()
		_apply_sail()
		save_game()
		_refresh_menu()
	elif key == KEY_H:
		hud.set_help(not hud.help_shown)
	elif menu_open and not title_open and key == KEY_0:
		if erase_armed:
			_erase_game()
		else:
			erase_armed = true
			_refresh_menu()
	elif key == KEY_M:
		if sfx.toggle_music():
			hud.message("Music on", 1.5)
		else:
			hud.message("Music off", 1.5)
	elif menu_open and key >= KEY_1 and key <= KEY_9:
		_menu_choice(key - KEY_1)


func _use() -> void:
	if mode == "sea":
		if sea == null or sea.near == null:
			hud.message("Sail closer to an island first.", 2.0)
		elif not can_land(sea.near):
			hud.message("The sea around " + str(sea.near["name"]) + " is too rough for this ship.", 3.5)
		else:
			_enter_island(sea.near["id"])
			save_game()
		return
	if menu_open:
		_close_menu()
		return
	var recruit = island.recruit_near(player.global_position)
	if recruit != null:
		_hire(recruit)
	elif player.global_position.distance_to(cargo_pos) < 9.5:
		_open_menu()
	else:
		hud.message("Go to the SHIP CARGO spot to use the ship.", 2.5)


func _hire(recruit) -> void:
	if gold < recruit.cost:
		hud.message(recruit.crew_name + " wants " + str(recruit.cost) + " gold. You have " + str(gold) + ".", 3.5)
		return
	gold -= recruit.cost
	sfx.play("coin")
	crew[recruit.crew_id] = true
	island.recruits.erase(recruit)
	var pos: Vector3 = recruit.global_position
	var hired_name: String = recruit.crew_name
	var hired_id: String = recruit.crew_id
	recruit.queue_free()
	if hired_id == "otto":
		island.spawn_hired_otto(pos)
	save_game()
	if hired_id == "navigator":
		hud.message(hired_name + " joined the crew! A new island is on the chart: Coral Shoals.", 6.0)
	else:
		hud.message(hired_name + " joined the crew!", 5.0)


# Treasure compass: where the nearest treasure still on this island is.
func compass_text() -> String:
	var best = null
	var best_d: float = 9999.0
	for t in treasures:
		if not is_instance_valid(t) or t.state == "delivered" or t.state == "carried":
			continue
		var d: float = t.global_position.distance_to(player.global_position)
		# By day, treasure that can be found now comes first
		if t.night_only and not is_night:
			d += 5000.0
		if d < best_d:
			best_d = d
			best = t
	if best == null:
		return "no treasure left here"
	if best_d >= 5000.0:
		return "the rest only shows at night. Rest aboard the ship to wait."
	var to: Vector3 = best.global_position - player.global_position
	var fwd: Vector3 = Vector3(0, 0, -1).rotated(Vector3.UP, player.yaw)
	var right: Vector3 = Vector3(1, 0, 0).rotated(Vector3.UP, player.yaw)
	var f: float = to.dot(fwd)
	var r: float = to.dot(right)
	var where: String = "ahead"
	if absf(r) > absf(f):
		where = "to the right" if r > 0.0 else "to the left"
	elif f < 0.0:
		where = "behind you"
	var note: String = ""
	if best.night_only and not is_night:
		note = "  (it only shows at night)"
	return str(int(best_d)) + " m " + where + note


const BADGES = [
	["First Find", "bring a treasure aboard"],
	["Night Owl", "bring home a treasure that only glows at night"],
	["Heavy Lifter", "bring home a heavy treasure"],
	["Shell Collector", "pick up 100 shells"],
	["Golden Touch", "find 10 golden shells"],
	["Pearl Diver", "find 10 pearls in the shallows"],
	["Chest Diver", "find 5 sunken chests"],
	["Turtle Friend", "see 5 nests of baby turtles safely to the sea"],
	["Monster Tamer", "chase off 25 creatures"],
	["Full Crew", "hire all six crew"],
	["Deck Boss", "have six deckhands"],
	["Bottle Hunter", "find all eight bottles at sea"],
	["Island Master", "find every treasure on one island"],
	["Snapjaw's Bane", "chase off Old Snapjaw"],
	["Legend of the Sea", "find every treasure there is"],
	["Race Winner", "finish the gate race at sea"],
	["Beetle Catcher", "catch 5 Gold Beetles"],
	["Star Seeker", "find every treasure on the secret island"],
]


# Coin Dash: a blue flag near the landing starts a one-minute race to grab coins all over the island.
func _place_dash() -> void:
	dash_flag = null
	dash_coins = []
	dash_time = 0.0
	dash_wait = 3.0
	if island == null:
		return
	var inland: Vector3 = -Vector3(spawn_pos.x, 0, spawn_pos.z).normalized()
	var side: Vector3 = Vector3(-inland.z, 0, inland.x)
	var spot: Vector3 = spawn_pos + inland * 4.0 + side * 8.0
	for i in range(8):
		if island._plain_ground(spot) and island._is_free(spot, 1.5):
			break
		spot = spawn_pos + inland * (4.0 + float(i)) - side * (8.0 if i % 2 == 0 else -9.5)
	spot.y = 0.0
	dash_flag = Node3D.new()
	dash_flag.position = spot
	island.add_child(dash_flag)
	var blue: Color = Color(0.2, 0.55, 1.0)
	U.baked(dash_flag, U.merge([
		[U.cyl_low(0.07, 0.09, 3.4, 8), Color(0.9, 0.9, 0.92), U.xf(Vector3(0, 1.7, 0))],
		[U.ball(0.14, 8), Color(1.0, 0.82, 0.2), U.xf(Vector3(0, 3.45, 0))],
		[U.box(Vector3(1.3, 0.8, 0.05)), blue, U.xf(Vector3(0.7, 2.9, 0))],
		[U.cyl_low(0.26, 0.26, 0.04, 12), Color(1.0, 0.82, 0.2), U.xf(Vector3(0.7, 2.9, 0.04), Vector3(90, 0, 0))],
		[U.cyl_low(0.26, 0.26, 0.04, 12), Color(1.0, 0.82, 0.2), U.xf(Vector3(0.7, 2.9, -0.04), Vector3(90, 0, 0))]]))
	var ring: TorusMesh = TorusMesh.new()
	ring.outer_radius = 1.6
	ring.inner_radius = 1.35
	ring.rings = 28
	ring.ring_segments = 6
	U.mesh(dash_flag, ring, blue, Vector3(0, 0.06, 0), Vector3.ZERO, 1.2).scale = Vector3(1, 0.3, 1)
	island.reserved.append([spot, 2.0])


func _dash_best() -> int:
	return int(deeds.get("dash_" + island_id, 0))


func _start_dash() -> void:
	dash_time = DASH_SECS
	dash_got = 0
	for i in range(400):
		if dash_coins.size() >= DASH_COINS:
			break
		var angle: float = rng.randf_range(0.0, TAU)
		var dist: float = sqrt(rng.randf_range(0.03, 1.0)) * island_radius * 0.72
		var spot: Vector3 = Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		if not island._is_free(spot, 0.9) or not island._plain_ground(spot):
			continue
		var coin: Node3D = Node3D.new()
		coin.position = spot + Vector3(0, 1.0, 0)
		coin.add_to_group("shard")
		coin.set_meta("dash", true)
		island.add_child(coin)
		U.baked(coin, _coin_mesh(0.42))
		U.mesh(coin, U.cyl(0.04, 0.04, 9.0), Color(1.0, 0.9, 0.4, 0.3), Vector3(0, 4.5, 0), Vector3.ZERO, 1.2)
		dash_coins.append(coin)
	sfx.play("bell")
	hud.message_now("COIN DASH! Grab the " + str(dash_coins.size()) + " coins before the minute runs out. GO!", 4.0)
	print("DASH start coins ", dash_coins.size(), " best ", _dash_best())


func _end_dash() -> void:
	for coin in dash_coins:
		if is_instance_valid(coin):
			coin.queue_free()
	dash_coins = []
	dash_time = 0.0
	dash_wait = 6.0
	var best: int = _dash_best()
	var pay: int = dash_got * 2
	var medal: String = "GOLD MEDAL! " if dash_got >= DASH_COINS else ("Silver medal! " if dash_got >= 15 else ("Bronze medal! " if dash_got >= 10 else ""))
	if dash_got >= DASH_COINS and best < DASH_COINS:
		pay += 50
	gold += pay
	var line: String = "Coin Dash over: " + medal + str(dash_got) + " of " + str(DASH_COINS) + " coins.  +" + str(pay) + " gold."
	if dash_got > best:
		deeds["dash_" + island_id] = dash_got
		line += "  A new best for this island!"
	else:
		line += "  Best here: " + str(best) + "."
	if dash_got >= 10:
		sfx.play("fanfare")
	hud.message_now(line, 8.0)
	print("DASH end got ", dash_got, " pay ", pay, " best ", _dash_best())
	if dash_got > 0:
		wish_event("dashrun")
	save_game()


func _update_dash(delta: float) -> void:
	if dash_flag == null or not is_instance_valid(dash_flag):
		return
	dash_flag.visible = tutorial_step >= 8
	if tutorial_step < 8:
		return
	var pp: Vector3 = player.global_position
	if dash_time <= 0.0:
		dash_wait = maxf(0.0, dash_wait - delta)
		var gap: float = Vector2(pp.x - dash_flag.global_position.x, pp.z - dash_flag.global_position.z).length()
		if gap < 1.7 and dash_wait <= 0.0 and not menu_open:
			_start_dash()
		elif gap < 6.0 and not tips.has("dash"):
			tips["dash"] = true
			hud.message("A Coin Dash flag! Step into the blue ring to start a one-minute coin race.", 6.0)
		return
	if dash_time < 5.5 and int(ceil(dash_time)) != int(ceil(dash_time - delta)):
		sfx.play("tick")  # the last five seconds tick down
	dash_time -= delta
	for i in range(dash_coins.size() - 1, -1, -1):
		var coin = dash_coins[i]
		if not is_instance_valid(coin):
			dash_coins.remove_at(i)
			continue
		coin.rotation.y += delta * 4.0
		var cp: Vector3 = coin.global_position
		if Vector2(pp.x - cp.x, pp.z - cp.z).length() < 1.6:
			dash_coins.remove_at(i)
			U.sparkle(self, cp, Color(1.0, 0.9, 0.4))
			coin.queue_free()
			dash_got += 1
			sfx.play("coin")
	if dash_time <= 0.0 or dash_coins.is_empty():
		_end_dash()


# Harmless little animals that wander about and scurry off when Max comes close.
func _place_critters() -> void:
	critters = []
	if island == null or not CRITTER_ISLANDS.has(island_id):
		return
	var kind: String = str(CRITTER_ISLANDS[island_id][0])
	var want: int = int(CRITTER_ISLANDS[island_id][1])
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = hash("critters " + island_id)
	var centre: Vector3 = Vector3.ZERO
	for i in range(80):
		var ca: float = pick.randf_range(0.0, TAU)
		centre = Vector3(cos(ca), 0, sin(ca)) * pick.randf_range(0.3, 0.6) * island_radius
		if island._plain_ground(centre) and centre.distance_to(spawn_pos) > 14.0:
			break
	if _arg("--critters"):
		centre = spawn_pos - Vector3(spawn_pos.x, 0, spawn_pos.z).normalized() * 9.0  # test hook: near the landing
		centre.y = 0.0
	for i in range(want):
		var node: Node3D = Node3D.new()
		var off: Vector3 = Vector3(pick.randf_range(-4.0, 4.0), 0, pick.randf_range(-4.0, 4.0))
		if kind == "bunny" and i >= want / 2:
			off += Vector3(9.0, 0, -6.0)
		node.position = centre + off
		node.rotation.y = pick.randf_range(0.0, TAU)
		island.add_child(node)
		var parts: Array = []
		if kind == "penguin":
			var black: Color = Color(0.12, 0.13, 0.18)
			var orange: Color = Color(1.0, 0.6, 0.1)
			parts.append([U.ball(1.0, 10), black, U.xf(Vector3(0, 0.42, 0), Vector3.ZERO, Vector3(0.3, 0.42, 0.28))])
			parts.append([U.ball(1.0, 10), Color(0.97, 0.97, 0.95), U.xf(Vector3(0, 0.38, -0.08), Vector3.ZERO, Vector3(0.23, 0.33, 0.22))])
			parts.append([U.ball(1.0, 10), black, U.xf(Vector3(0, 0.86, 0), Vector3.ZERO, Vector3(0.2, 0.19, 0.2))])
			parts.append([U.cyl_low(0.0, 0.06, 0.16, 6), orange, U.xf(Vector3(0, 0.84, -0.24), Vector3(-90, 0, 0))])
			for side in [-1.0, 1.0]:
				parts.append([U.ball(0.035, 6), Color(1, 1, 1), U.xf(Vector3(0.08 * side, 0.9, -0.16))])
				parts.append([U.ball(1.0, 6), black, U.xf(Vector3(0.3 * side, 0.45, 0), Vector3(0, 0, 18.0 * side), Vector3(0.06, 0.26, 0.14))])
				parts.append([U.ball(1.0, 6), orange, U.xf(Vector3(0.12 * side, 0.03, -0.08), Vector3.ZERO, Vector3(0.1, 0.04, 0.16))])
		elif kind == "frog":
			# plump marsh frogs with big eyes
			var skin: Color = [Color(0.35, 0.75, 0.3), Color(0.5, 0.8, 0.25), Color(0.25, 0.6, 0.45)][i % 3]
			parts.append([U.ball(1.0, 10), skin, U.xf(Vector3(0, 0.17, 0.02), Vector3(12, 0, 0), Vector3(0.22, 0.16, 0.26))])
			parts.append([U.ball(1.0, 8), Color(0.9, 0.95, 0.7), U.xf(Vector3(0, 0.11, -0.08), Vector3.ZERO, Vector3(0.17, 0.09, 0.16))])
			for side in [-1.0, 1.0]:
				parts.append([U.ball(0.075, 8), skin, U.xf(Vector3(0.1 * side, 0.32, -0.14))])
				parts.append([U.ball(0.04, 6), Color(0.05, 0.05, 0.08), U.xf(Vector3(0.11 * side, 0.34, -0.19))])
				parts.append([U.ball(1.0, 8), skin.darkened(0.15), U.xf(Vector3(0.2 * side, 0.09, 0.14), Vector3(0, 25.0 * side, 0), Vector3(0.09, 0.08, 0.17))])
				parts.append([U.ball(1.0, 6), skin.darkened(0.15), U.xf(Vector3(0.15 * side, 0.04, -0.18), Vector3.ZERO, Vector3(0.05, 0.04, 0.08))])
		elif kind == "lizard":
			# fire lizards: long, low and glowing, at home on hot rock
			var hot: Color = [Color(1.0, 0.45, 0.1), Color(0.95, 0.25, 0.1), Color(1.0, 0.7, 0.15)][i % 3]
			parts.append([U.ball(1.0, 10), hot, U.xf(Vector3(0, 0.12, 0.0), Vector3.ZERO, Vector3(0.13, 0.1, 0.34)), 0.5])
			parts.append([U.ball(1.0, 8), hot, U.xf(Vector3(0, 0.15, -0.36), Vector3.ZERO, Vector3(0.11, 0.09, 0.15)), 0.5])
			parts.append([U.cyl_low(0.0, 0.07, 0.5, 6), hot.darkened(0.2), U.xf(Vector3(0, 0.1, 0.52), Vector3(90, 0, 0))])
			for k in range(4):
				parts.append([U.cyl_low(0.0, 0.035, 0.09, 4), Color(1.0, 0.85, 0.3), U.xf(Vector3(0, 0.23, -0.2 + float(k) * 0.14)), 1.2])
			for side in [-1.0, 1.0]:
				parts.append([U.ball(0.03, 6), Color(0.05, 0.05, 0.08), U.xf(Vector3(0.07 * side, 0.19, -0.42))])
				for leg in [-0.18, 0.2]:
					parts.append([U.ball(1.0, 6), hot.darkened(0.2), U.xf(Vector3(0.15 * side, 0.05, float(leg)), Vector3(0, 30.0 * side, 0), Vector3(0.09, 0.04, 0.05))])
		elif kind == "hatchling":
			# baby dinosaurs of the Fossil Dunes: big head, big eyes, a stubby tail and a bit of eggshell for a hat
			var hide: Color = [Color(0.45, 0.75, 0.3), Color(0.3, 0.7, 0.65), Color(0.95, 0.6, 0.25)][i % 3]
			var pale: Color = Color(1.0, 0.95, 0.75)
			parts.append([U.ball(1.0, 10), hide, U.xf(Vector3(0, 0.24, 0.03), Vector3.ZERO, Vector3(0.16, 0.2, 0.2))])
			parts.append([U.ball(1.0, 8), pale, U.xf(Vector3(0, 0.22, -0.05), Vector3.ZERO, Vector3(0.12, 0.16, 0.14))])
			parts.append([U.ball(1.0, 10), hide, U.xf(Vector3(0, 0.5, -0.1), Vector3.ZERO, Vector3(0.17, 0.15, 0.2))])
			parts.append([U.ball(1.0, 8), hide, U.xf(Vector3(0, 0.46, -0.27), Vector3.ZERO, Vector3(0.11, 0.08, 0.1))])
			parts.append([U.cyl_low(0.0, 0.08, 0.34, 6), hide, U.xf(Vector3(0, 0.19, 0.33), Vector3(90, 0, 0))])
			for k in range(3):
				parts.append([U.cyl_low(0.0, 0.04, 0.09, 4), hide.darkened(0.3), U.xf(Vector3(0, 0.44 - float(k) * 0.07, 0.1 + float(k) * 0.08), Vector3(35, 0, 0))])
			if i % 2 == 0:
				parts.append([U.ball(1.0, 8), Color(1.0, 0.98, 0.92), U.xf(Vector3(0, 0.63, -0.08), Vector3.ZERO, Vector3(0.13, 0.07, 0.14))])
			for side in [-1.0, 1.0]:
				parts.append([U.ball(0.05, 8), Color(1, 1, 1), U.xf(Vector3(0.1 * side, 0.55, -0.23))])
				parts.append([U.ball(0.028, 6), Color(0.05, 0.05, 0.08), U.xf(Vector3(0.105 * side, 0.555, -0.27))])
				parts.append([U.ball(0.015, 5), hide.darkened(0.4), U.xf(Vector3(0.04 * side, 0.49, -0.365))])
				parts.append([U.ball(1.0, 6), hide.darkened(0.15), U.xf(Vector3(0.1 * side, 0.05, -0.02), Vector3.ZERO, Vector3(0.07, 0.05, 0.12))])
				parts.append([U.cyl_low(0.02, 0.025, 0.1, 5), hide, U.xf(Vector3(0.13 * side, 0.3, -0.14), Vector3(60, 0, 0))])
		elif kind == "cat":
			# the black cats of Pumpkin Hollow: sitting up, pointed ears, bright yellow eyes, tail curled up behind
			var coat: Color = [Color(0.13, 0.12, 0.16), Color(0.2, 0.19, 0.24), Color(0.13, 0.12, 0.16)][i % 3]
			var socks: Color = Color(0.95, 0.95, 0.95) if i % 3 == 2 else coat
			parts.append([U.ball(1.0, 10), coat, U.xf(Vector3(0, 0.2, 0.05), Vector3.ZERO, Vector3(0.15, 0.2, 0.19))])
			parts.append([U.ball(1.0, 10), coat, U.xf(Vector3(0, 0.47, -0.08), Vector3.ZERO, Vector3(0.15, 0.13, 0.14))])
			parts.append([U.ball(0.018, 5), Color(1.0, 0.6, 0.7), U.xf(Vector3(0, 0.45, -0.22))])
			parts.append([U.cyl_low(0.022, 0.04, 0.42, 5), coat, U.xf(Vector3(0.04, 0.33, 0.2), Vector3(12, 0, 0))])
			parts.append([U.ball(0.035, 6), socks, U.xf(Vector3(0.04, 0.545, 0.245))])
			for side in [-1.0, 1.0]:
				parts.append([U.cyl_low(0.0, 0.055, 0.12, 4), coat, U.xf(Vector3(0.09 * side, 0.61, -0.07))])
				parts.append([U.ball(0.042, 8), Color(1.0, 0.88, 0.25), U.xf(Vector3(0.06 * side, 0.49, -0.195)), 0.7])
				parts.append([U.ball(1.0, 6), Color(0.05, 0.05, 0.08), U.xf(Vector3(0.06 * side, 0.49, -0.232), Vector3.ZERO, Vector3(0.01, 0.03, 0.01))])
				parts.append([U.ball(1.0, 6), socks, U.xf(Vector3(0.07 * side, 0.05, -0.1), Vector3.ZERO, Vector3(0.05, 0.05, 0.08))])
				parts.append([U.cyl_low(0.004, 0.004, 0.16, 3), Color(0.9, 0.9, 0.9), U.xf(Vector3(0.12 * side, 0.44, -0.2), Vector3(0, 0, 80.0 * side))])
		elif kind == "crab":
			# little beach crabs with eyes on stalks and two raised claws
			var shell: Color = [Color(0.95, 0.4, 0.25), Color(1.0, 0.6, 0.2), Color(0.35, 0.6, 0.9)][i % 3]
			parts.append([U.ball(1.0, 10), shell, U.xf(Vector3(0, 0.16, 0), Vector3.ZERO, Vector3(0.26, 0.12, 0.19))])
			parts.append([U.ball(1.0, 8), shell.lightened(0.35), U.xf(Vector3(0, 0.11, 0), Vector3.ZERO, Vector3(0.22, 0.07, 0.16))])
			for side in [-1.0, 1.0]:
				parts.append([U.cyl_low(0.015, 0.015, 0.12, 5), shell, U.xf(Vector3(0.08 * side, 0.3, -0.12))])
				parts.append([U.ball(0.04, 6), Color(1, 1, 1), U.xf(Vector3(0.08 * side, 0.37, -0.12))])
				parts.append([U.ball(0.022, 6), Color(0.05, 0.05, 0.08), U.xf(Vector3(0.08 * side, 0.375, -0.15))])
				parts.append([U.cyl_low(0.025, 0.03, 0.2, 5), shell, U.xf(Vector3(0.3 * side, 0.22, -0.1), Vector3(0, 0, -50.0 * side))])
				parts.append([U.ball(1.0, 8), shell, U.xf(Vector3(0.4 * side, 0.32, -0.12), Vector3.ZERO, Vector3(0.09, 0.07, 0.06))])
				parts.append([U.ball(1.0, 6), shell.lightened(0.2), U.xf(Vector3(0.43 * side, 0.4, -0.12), Vector3(0, 0, 25.0 * side), Vector3(0.03, 0.07, 0.04))])
				for leg in range(3):
					parts.append([U.cyl_low(0.012, 0.02, 0.17, 4), shell.darkened(0.2), U.xf(Vector3(0.26 * side, 0.09, -0.02 + float(leg) * 0.08), Vector3(0, 0, 55.0 * side))])
		elif kind == "mouse":
			# wind-up tin mice with a turning key on the back
			var tin: Color = [Color(0.7, 0.74, 0.8), Color(0.95, 0.55, 0.2), Color(0.35, 0.6, 0.95)][i % 3]
			var gold: Color = Color(1.0, 0.82, 0.25)
			parts.append([U.ball(1.0, 10), tin, U.xf(Vector3(0, 0.17, 0.02), Vector3.ZERO, Vector3(0.17, 0.16, 0.28))])
			parts.append([U.cyl_low(0.0, 0.1, 0.2, 8), tin, U.xf(Vector3(0, 0.15, -0.34), Vector3(-90, 0, 0))])
			parts.append([U.ball(0.035, 6), Color(1.0, 0.5, 0.6), U.xf(Vector3(0, 0.15, -0.45))])
			parts.append([U.cyl_low(0.012, 0.02, 0.3, 5), Color(1.0, 0.6, 0.7), U.xf(Vector3(0, 0.1, 0.42), Vector3(70, 0, 0))])
			parts.append([U.cyl_low(0.02, 0.02, 0.16, 5), gold, U.xf(Vector3(0, 0.38, 0.08))])
			parts.append([U.ball(1.0, 8), gold, U.xf(Vector3(0, 0.5, 0.08), Vector3.ZERO, Vector3(0.13, 0.08, 0.025))])
			for side in [-1.0, 1.0]:
				parts.append([U.ball(1.0, 8), Color(1.0, 0.7, 0.78), U.xf(Vector3(0.1 * side, 0.33, -0.16), Vector3.ZERO, Vector3(0.08, 0.08, 0.025))])
				parts.append([U.ball(0.028, 6), Color(0.05, 0.05, 0.08), U.xf(Vector3(0.06 * side, 0.22, -0.3))])
				parts.append([U.cyl_low(0.06, 0.06, 0.04, 8), Color(0.2, 0.2, 0.25), U.xf(Vector3(0.15 * side, 0.06, 0.08), Vector3(0, 0, 90))])
		else:
			var fur: Color = [Color(0.95, 0.93, 0.9), Color(0.75, 0.6, 0.45), Color(0.6, 0.6, 0.65)][i % 3]
			parts.append([U.ball(1.0, 10), fur, U.xf(Vector3(0, 0.26, 0.04), Vector3.ZERO, Vector3(0.22, 0.22, 0.3))])
			parts.append([U.ball(1.0, 10), fur, U.xf(Vector3(0, 0.47, -0.2), Vector3.ZERO, Vector3(0.17, 0.16, 0.18))])
			parts.append([U.ball(0.09, 6), Color(1, 1, 1), U.xf(Vector3(0, 0.3, 0.33))])
			parts.append([U.ball(0.035, 6), Color(1.0, 0.6, 0.65), U.xf(Vector3(0, 0.46, -0.38))])
			for side in [-1.0, 1.0]:
				parts.append([U.ball(1.0, 6), fur, U.xf(Vector3(0.07 * side, 0.72, -0.16), Vector3(-12, 0, 8.0 * side), Vector3(0.05, 0.2, 0.07))])
				parts.append([U.ball(1.0, 6), Color(1.0, 0.7, 0.75), U.xf(Vector3(0.07 * side, 0.72, -0.19), Vector3(-12, 0, 8.0 * side), Vector3(0.025, 0.15, 0.04))])
				parts.append([U.ball(0.03, 6), Color(0.05, 0.05, 0.08), U.xf(Vector3(0.1 * side, 0.5, -0.33))])
		var is_golden: bool = critters.is_empty() and int(deeds.get("golden_day", 0)) != day_number
		var eyes: Array = []
		if is_golden:
			# the golden animal keeps its dark eyes: they are drawn apart from the gold wash
			var rest: Array = []
			for part in parts:
				var tint: Color = part[1]
				if tint.r < 0.08 and tint.g < 0.08 and tint.b < 0.1:
					eyes.append(part)
				else:
					rest.append(part)
			parts = rest
		var body: MeshInstance3D = U.baked(node, U.merge(parts))
		if not eyes.is_empty():
			U.baked(node, U.merge(eyes))
			print("CRITTER golden eyes ", eyes.size())
		if is_golden:
			# one animal a day wears a golden star: a lucky friend
			var star: Node3D = Node3D.new()
			star.name = "golden"
			star.position = Vector3(0, body.mesh.get_aabb().end.y + 0.32, 0)  # just above this kind of animal
			star.scale = Vector3.ONE * 0.7
			node.add_child(star)
			U.baked(star, U.merge([
				[U.ball(0.1, 8), Color(1.0, 0.85, 0.2), U.xf(Vector3.ZERO), 0.55],
				[U.cyl_low(0.0, 0.09, 0.3, 4), Color(1.0, 0.9, 0.35), U.xf(Vector3(0, 0.2, 0)), 0.55],
				[U.cyl_low(0.09, 0.0, 0.3, 4), Color(1.0, 0.9, 0.35), U.xf(Vector3(0, -0.2, 0)), 0.55],
				[U.cyl_low(0.0, 0.09, 0.3, 4), Color(1.0, 0.9, 0.35), U.xf(Vector3(0.2, 0, 0), Vector3(0, 0, -90)), 0.55],
				[U.cyl_low(0.0, 0.09, 0.3, 4), Color(1.0, 0.9, 0.35), U.xf(Vector3(-0.2, 0, 0), Vector3(0, 0, 90)), 0.55],
				[U.cyl_low(0.0, 0.09, 0.3, 4), Color(1.0, 0.9, 0.35), U.xf(Vector3(0, 0, 0.2), Vector3(90, 0, 0)), 0.55],
				[U.cyl_low(0.0, 0.09, 0.3, 4), Color(1.0, 0.9, 0.35), U.xf(Vector3(0, 0, -0.2), Vector3(-90, 0, 0)), 0.55]]))
			# a warm glow, so the animal itself looks golden
			var shine: OmniLight3D = OmniLight3D.new()
			shine.light_color = Color(1.0, 0.8, 0.25)
			shine.omni_range = 2.2
			shine.light_energy = 0.5
			shine.position = Vector3(0, body.mesh.get_aabb().end.y * 0.6, 0)
			node.add_child(shine)
			var gilt: StandardMaterial3D = StandardMaterial3D.new()
			gilt.albedo_color = Color(0.92, 0.62, 0.04, 0.93)
			gilt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gilt.metallic = 0.0
			gilt.roughness = 0.6
			body.material_overlay = gilt  # a wash of gold over the animal's own colours
			node.set_meta("golden", true)
			print("CRITTER golden ", kind)
		critters.append([node, node.position, node.position, pick.randf_range(0.5, 4.0), pick.randf_range(0.0, 6.0), kind])
	print("CRITTERS ", critters.size(), " ", kind, " near ", centre.snapped(Vector3(0.1, 0.1, 0.1)))


func _update_critters(delta: float) -> void:
	# shy animals come closer when Max stands still for a while
	if Vector2(player.velocity.x, player.velocity.z).length() < 0.4 and not menu_open:
		critter_still += delta
	else:
		critter_still = 0.0
	if critter_test < 0:
		critter_test = 1 if _arg("--befriend") else 0
		if _arg("--stand"):
			critter_test = 2
	if critter_test == 2:
		player.auto_to = null  # test hook: Max stays where he landed, so the real standing-still rule is tested
	if critter_test == 1:
		critter_still = 5.0  # test hook: the animals come over even while Max walks
	var critter_slot: int = -1
	for c in critters:
		critter_slot += 1
		var node: Node3D = c[0]
		if not is_instance_valid(node):
			continue
		var pos: Vector3 = node.position
		var away: Vector3 = pos - island.to_local(player.global_position)
		away.y = 0.0
		var pace: float = 1.1
		var friend: bool = node.has_meta("friend")
		var scared: bool = away.length() < 4.5 and not friend and critter_still < 1.0
		if friend:
			# a friend trots after Max wherever he goes on the island
			# each friend keeps its own place in a ring round him, so they never stand inside each other
			var ring_a: float = float(critter_slot) * TAU / float(maxi(critters.size(), 1)) + 0.6
			var place: Vector3 = pos - away + Vector3(cos(ring_a), 0, sin(ring_a)) * 2.6
			if away.length() > 3.4 or (place - pos).length() > 1.6:
				c[2] = place
				c[3] = 1.0
				pace = 5.0 if away.length() < 7.0 else 9.0  # hurry to catch up when Max runs ahead
		elif critter_still > 2.5 and away.length() < 12.0:
			# Max is standing quietly: the animal creeps closer for a look, and then makes friends
			c[2] = pos - away.normalized() * maxf(0.0, away.length() - 1.3)
			c[3] = 1.0
			pace = 1.7
			if away.length() < 2.0:
				node.set_meta("friend", true)
				deeds["friends"] = int(deeds.get("friends", 0)) + 1
				gold += 5
				U.sparkle(self, node.global_position + Vector3(0, 0.6, 0), Color(1.0, 0.5, 0.7))
				float_text(node.global_position + Vector3(0, 0.9, 0), "+5")
				sfx.play("chime")
				if str(c[5]) == "cat":
					sfx.play("purr")
					print("CRITTER cat purrs")
				hud.message("A " + _animal_name(str(c[5])) + " made friends with Max!  +5 gold", 4.0)  # no running total: queued messages showed it out of order
				print("CRITTER friend ", c[5], " total ", deeds["friends"])
				wish_event("pal")
				# every animal on the island befriended in one visit: the whole gang parades after Max (a present once a day)
				var pals: int = 0
				for other in critters:
					if other[0] != null and is_instance_valid(other[0]) and other[0].has_meta("friend"):
						pals += 1
				if pals == critters.size() and critters.size() >= 3 and int(deeds.get("gang_day", 0)) != day_number:
					deeds["gang_day"] = day_number
					deeds["gangs"] = int(deeds.get("gangs", 0)) + 1
					gold += 20
					fireworks_left = maxf(fireworks_left, 3.0)
					sfx.play("cheer")
					hud.message_hold("The WHOLE GANG!  All " + str(pals) + " animals here are Max's friends.  +20 gold", 6.0, 4.0)
					hud.forget(["made friends with Max"])  # the single-friend banners still waiting would only come after the big one
					print("CRITTER whole gang ", pals, " ", c[5], " gold ", gold)
					wish_event("gang")
				if node.has_meta("golden"):
					node.remove_meta("golden")
					deeds["golden_day"] = day_number
					deeds["golden"] = int(deeds.get("golden", 0)) + 1
					gold += 30
					sfx.play("sparkle")
					U.sparkle(self, node.global_position + Vector3(0, 1.2, 0), Color(1.0, 0.85, 0.2))
					hud.message_hold("The GOLDEN STAR " + _animal_name(str(c[5])) + " is Max's friend!  Lucky: +30 gold", 6.0, 4.0)
					print("CRITTER golden friend ", c[5], " gold ", gold)
					float_text(node.global_position + Vector3(0, 1.2, 0), "+30")
					wish_event("goldstar")
				# a first friend of each kind of animal counts toward the animal album
				if not deeds.has("friend_" + str(c[5])):
					deeds["friend_" + str(c[5])] = 1
					print("CRITTER kinds ", animal_kinds(), " of ", ANIMAL_KINDS.size())
					if animal_kinds() >= ANIMAL_KINDS.size():
						gold += 120
						fireworks_left = maxf(fireworks_left, 6.0)
						sfx.play("fanfare")
						hud.message_hold("A FRIEND OF EVERY KIND OF ANIMAL!  +120 gold", 8.0, 6.0)
					else:
						hud.message("First " + _animal_name(str(c[5])) + " friend!  " + str(animal_kinds()) + " of " + str(ANIMAL_KINDS.size()) + " kinds of animal befriended.", 5.0)
				if int(deeds["friends"]) == FRIENDS_FOR_HAT:
					fireworks_left = maxf(fireworks_left, 6.0)
					sfx.play("fanfare")
					hud.message_hold("TEN ANIMAL FRIENDS!  PRIZE HAT: the bunny ears! Wear them from the ship menu.", 8.0, 6.0)
					print("PRIZE hat won bunny ears")
		if scared:
			# scurry straight away from Max, but never off the island
			c[2] = pos + away.normalized() * 6.0
			if Vector2(c[2].x, c[2].z).length() > island_radius * 0.8:
				c[2] = Vector3(-pos.z, 0, pos.x).normalized() * 5.0 + pos * 0.8
			c[3] = 0.0
			pace = 5.5
		var to: Vector3 = c[2] - pos
		to.y = 0.0
		c[4] = float(c[4]) + delta * (14.0 if scared else 7.0)
		if node.has_node("golden"):
			node.get_node("golden").rotate_y(delta * 2.5)  # the star turns slowly
		if to.length() < 0.3:
			c[3] = float(c[3]) - delta
			node.position.y = 0.0
			node.rotation.z = 0.0
			node.rotation.x = 0.0
			if float(c[3]) <= 0.0:
				var roam: Vector3 = c[1] + Vector3(randf_range(-5.0, 5.0), 0, randf_range(-5.0, 5.0))
				if island._plain_ground(roam) and Vector2(roam.x, roam.z).length() < island_radius * 0.8:
					c[2] = roam
				c[3] = randf_range(1.0, 5.0)
			continue
		var step: Vector3 = to.normalized() * minf(pace * delta, to.length())
		node.position.x += step.x
		node.position.z += step.z
		critter_walk += step.length()
		if scared:
			critter_runs += 1
			if not c[0].has_meta("squeaked"):
				c[0].set_meta("squeaked", true)
				sfx.play("croak" if str(c[5]) == "frog" else ("meow" if str(c[5]) == "cat" else "squeak"))
				tip("shy", "shy animals run from Max. Stand still near one for a moment and it may come over to make friends.")
		elif c[0].has_meta("squeaked") and away.length() > 9.0:
			c[0].remove_meta("squeaked")
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-to.x, -to.z) + (PI * 0.5 if str(c[5]) == "crab" else 0.0), minf(1.0, 10.0 * delta))
		if str(c[5]) == "penguin":
			# waddle from side to side; slide on the belly when in a hurry
			node.rotation.z = sin(float(c[4])) * 0.16 * (0.0 if scared else 1.0)
			node.rotation.x = lerp_angle(node.rotation.x, -1.25 if scared else 0.0, minf(1.0, 8.0 * delta))
			node.position.y = 0.12 if scared else 0.0
		elif str(c[5]) == "lizard":
			# lizards wriggle from side to side as they scuttle
			node.rotation.y += sin(float(c[4]) * 2.2) * 0.25
		elif str(c[5]) == "crab":
			# crabs scuttle sideways, rocking and bobbing
			node.rotation.z = sin(float(c[4]) * 2.6) * 0.12
			node.position.y = absf(sin(float(c[4]) * 1.3)) * 0.04
		elif str(c[5]) == "mouse":
			# wind-up mice roll along with a little rattle from side to side
			node.rotation.z = sin(float(c[4]) * 2.0) * 0.07
		else:
			node.position.y = absf(sin(float(c[4]) * 0.8)) * (0.45 if scared else 0.22)


func _animal_name(kind: String) -> String:
	return "baby dinosaur" if kind == "hatchling" else ("black cat" if kind == "cat" else kind)


# Bouncy mushrooms: step on the cap and Max is thrown high into the air, where a few coins float.
func _place_bouncers() -> void:
	bouncers = []
	if island == null or not BOUNCE_ISLANDS.has(island_id):
		return
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = hash("bounce " + island_id)
	var want: int = int(BOUNCE_ISLANDS[island_id])
	var test_spot: bool = _arg("--bounce")
	for i in range(200):
		if bouncers.size() >= want:
			break
		var angle: float = pick.randf_range(0.0, TAU)
		var dist: float = pick.randf_range(0.25, 0.7) * island_radius
		var spot: Vector3 = Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		if test_spot and bouncers.is_empty():
			# test hook: the first one stands a few steps inland of the landing
			spot = spawn_pos - Vector3(spawn_pos.x, 0, spawn_pos.z).normalized() * 6.0
			spot.y = 0.0
		elif not island._is_free(spot, 2.2) or not island._plain_ground(spot) or spot.distance_to(spawn_pos) < 10.0:
			continue
		var crowded: bool = false
		for other in bouncers:
			if other[0].position.distance_to(spot) < 9.0:
				crowded = true
		if crowded or (bone != null and bone.position.distance_to(spot) < 3.0):
			continue
		var node: Node3D = Node3D.new()
		node.position = spot
		island.add_child(node)
		var gourd: bool = island_id == "spooky"  # on Pumpkin Hollow it is a fat springy pumpkin
		var geyser: bool = island_id == "dino"  # on the Fossil Dunes it is a puffing steam vent in a ring of rock
		if geyser:
			var vent: Array = [[U.cyl_low(0.5, 0.75, 0.45, 9), Color(0.5, 0.42, 0.34), U.xf(Vector3(0, 0.22, 0))]]
			for k in range(7):
				var va: float = TAU * float(k) / 7.0
				vent.append([U.ball(0.24, 6), Color(0.58, 0.5, 0.42), U.xf(Vector3(cos(va) * 0.85, 0.12, sin(va) * 0.85), Vector3.ZERO, Vector3(1.0, 0.7, 1.0))])
			U.baked(node, U.merge(vent))
		elif gourd:
			var patch: Array = [[U.cyl_low(0.55, 0.7, 0.16, 9), Color(0.2, 0.36, 0.18), U.xf(Vector3(0, 0.08, 0))]]
			for k in range(5):
				var la: float = TAU * float(k) / 5.0 + 0.3
				patch.append([U.ball(1.0, 6), Color(0.26, 0.46, 0.2), U.xf(Vector3(cos(la) * 0.95, 0.07, sin(la) * 0.95), Vector3.ZERO, Vector3(0.36, 0.05, 0.26))])
			U.baked(node, U.merge(patch))
		else:
			U.baked(node, U.merge([[U.cyl_low(0.34, 0.46, 0.5, 10), Color(0.95, 0.92, 0.84), U.xf(Vector3(0, 0.25, 0))]]))
		var cap: Node3D = Node3D.new()
		cap.position = Vector3(0, 0.5, 0)
		node.add_child(cap)
		var tone: Color = [Color(0.95, 0.3, 0.55), Color(0.3, 0.7, 0.95), Color(0.98, 0.65, 0.2), Color(0.6, 0.4, 0.95)][bouncers.size() % 4]
		if geyser:
			tone = Color(0.97, 0.98, 1.0)
		var cap_parts: Array = [[U.ball(1.0, 14), tone, U.xf(Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1.25, 0.5, 1.25))]]
		if geyser:
			# a puffy cloud of steam, not a spotted cap
			cap_parts = [[U.ball(1.0, 12), tone, U.xf(Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(0.62, 0.3, 0.62))]]
		if gourd:
			# a squashy ribbed pumpkin with a curly green stalk
			cap_parts = [[U.ball(1.0, 14), Color(0.98, 0.55, 0.1), U.xf(Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(0.86, 0.6, 0.86))]]  # well inside the ribs: where the two surfaces nearly met they came out speckled brown
			for k in range(8):
				var ra: float = TAU * float(k) / 8.0
				cap_parts.append([U.ball(1.0, 10), Color(1.0, 0.62, 0.16), U.xf(Vector3(cos(ra) * 0.72, 0.1, sin(ra) * 0.72), Vector3.ZERO, Vector3(0.36, 0.62, 0.36))])
			cap_parts.append([U.cyl_low(0.09, 0.15, 0.42, 6), Color(0.3, 0.5, 0.2), U.xf(Vector3(0, 0.86, 0), Vector3(0, 0, 14))])
		for k in range(0 if geyser or gourd else 6):
			var sa: float = TAU * float(k) / 6.0
			cap_parts.append([U.ball(1.0, 6), Color(1.0, 1.0, 0.95), U.xf(Vector3(cos(sa) * 0.75, 0.33, sin(sa) * 0.75), Vector3.ZERO, Vector3(0.2, 0.08, 0.2))])
		if not geyser and not gourd:
			cap_parts.append([U.ball(1.0, 6), Color(1.0, 1.0, 0.95), U.xf(Vector3(0, 0.48, 0), Vector3.ZERO, Vector3(0.26, 0.08, 0.26))])
		U.baked(cap, U.merge(cap_parts))
		if gourd:
			# the ribs overlap, and their shadows on each other came out as brown blotches
			for part in cap.get_children():
				if part is GeometryInstance3D:
					part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if geyser:
			# the low puff is see-through, and wisps of steam drift up out of it
			for part in cap.get_children():
				if part is GeometryInstance3D:
					part.transparency = 0.68
					part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var steam: CPUParticles3D = CPUParticles3D.new()
			var wisp: SphereMesh = SphereMesh.new()
			wisp.radius = 0.22
			wisp.height = 0.44
			wisp.radial_segments = 8
			wisp.rings = 4
			steam.mesh = wisp
			var steam_mat: StandardMaterial3D = StandardMaterial3D.new()
			steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			steam_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.3)
			steam.material_override = steam_mat
			steam.amount = 14
			steam.lifetime = 1.8
			steam.direction = Vector3(0, 1, 0)
			steam.spread = 12.0
			steam.gravity = Vector3(0, 0.6, 0)
			steam.initial_velocity_min = 1.2
			steam.initial_velocity_max = 2.0
			steam.scale_amount_min = 0.5
			steam.scale_amount_max = 1.3
			steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			steam.emission_sphere_radius = 0.3
			steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			steam.position = Vector3(0, 0.6, 0)
			node.add_child(steam)
		var coins: Array = []
		for h in [3.0, 4.5, 6.0]:
			var coin: Node3D = Node3D.new()
			coin.position = Vector3(0, h, 0)
			node.add_child(coin)
			U.baked(coin, _coin_mesh(0.32))
			coins.append(coin)
		bouncers.append([node, cap, 0.0, coins])
	if test_spot and not bouncers.is_empty():
		print("BOUNCE test mushroom at ", bouncers[0][0].position, " of ", bouncers.size())


func _update_bouncers(delta: float) -> void:
	for b in bouncers:
		var node: Node3D = b[0]
		if not is_instance_valid(node):
			continue
		var at: Vector3 = node.global_position
		var pp: Vector3 = player.global_position
		var flat: float = Vector2(pp.x - at.x, pp.z - at.z).length()
		b[2] = maxf(0.0, float(b[2]) - delta * 2.5)
		var squash: float = sin(float(b[2]) * PI) * 0.45
		b[1].scale = Vector3(1.0 + squash * 0.4, 1.0 - squash, 1.0 + squash * 0.4)
		if flat < 1.15 and player.is_on_floor() and float(b[2]) < 0.6 and not menu_open:
			player.velocity.y = 17.0
			b[2] = 1.0
			sfx.play("boing")
			if not tips.has("bounce"):
				tips["bounce"] = true
				hud.message(("WHOOSH! A steam vent!" if island_id == "dino" else ("BOING! A bouncy pumpkin!" if island_id == "spooky" else "BOING! A bouncy mushroom!")) + " Grab the coins floating up there.", 5.0)
			print("BOUNCE launched at ", at)
		for coin in b[3]:
			if not is_instance_valid(coin) or not coin.visible:
				continue
			coin.rotation.y += delta * 3.0
			var cp: Vector3 = coin.global_position
			if flat < 1.5 and absf(pp.y + 0.9 - cp.y) < 1.3:
				coin.visible = false
				gold += 3
				float_text(cp + Vector3(0, 0.5, 0), "+3")
				sfx.play("coin")
				U.sparkle(self, cp, Color(1.0, 0.9, 0.4))
				print("BOUNCE coin gold ", gold)


# Every island hides one golden bone under a little mound. Biscuit smells it when Max walks near.
# Test help: a windowed autoplay run saves a named picture of a moment that the timed pictures can miss.
func test_shot(shot_name: String, wait: float = 0.5) -> void:
	if DisplayServer.get_name() == "headless" or not _arg("--autoplay") or _arg("--noshots"):
		return
	await get_tree().create_timer(wait).timeout
	get_viewport().get_texture().get_image().save_png("user://shots/" + shot_name + ".png")


# Test help: after a test picture from a camera of its own, the view goes back to the ship's camera at sea
# and to Max's on an island (handing it to Max while at sea left the sea view stuck in test runs).
func _view_back() -> void:
	if mode == "sea" and sea != null and sea.camera != null:
		sea.camera.current = true
	else:
		player.camera.current = true


# Test help: a picture from a camera of its own, for things the autoplay camera does not happen to face.
func test_view(shot_name: String, eye: Vector3, target: Vector3, wait: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless" or not _arg("--autoplay") or _arg("--noshots"):
		return
	await get_tree().create_timer(wait).timeout
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	cam.current = true
	await get_tree().create_timer(0.4).timeout
	get_viewport().get_texture().get_image().save_png("user://shots/" + shot_name + ".png")
	cam.queue_free()
	# hand the view back to whichever camera had it (at sea that is the ship's, not Max's)
	_view_back()


func hat_owned(which: int) -> bool:
	if not PRIZE_HATS.has(which):
		return true
	var boss: String = str(PRIZE_HATS[which])
	if boss == "friends":
		return int(deeds.get("friends", 0)) >= FRIENDS_FOR_HAT
	if boss == "eggs":
		return int(deeds.get("clutch", 0)) >= CLUTCHES_FOR_HAT
	if boss == "stars":
		return int(deeds.get("star_days", 0)) >= CLUTCHES_FOR_HAT
	if boss == "builder":
		return things_built() >= 14  # the hat was promised for 14 things, before Fossil Dunes came
	if deeds.has("hat_" + boss):
		return true
	var proof: Array = PRIZE_PROOF[boss]
	return found.has(proof[0]) and found[proof[0]].has(proof[1])


func prize_hats_won() -> int:
	var n: int = 0
	for k in PRIZE_HATS:
		if hat_owned(int(k)):
			n += 1
	return n


# Shooting stars streak across the night sky now and then. Seeing one is worth a lucky coin.
func _update_shooting_star(delta: float) -> void:
	if shooting_star != null:
		star_life += delta
		shooting_star.position += star_dir * 115.0 * delta
		shooting_star.scale = Vector3.ONE * maxf(0.05, 1.0 - star_life / 1.4)
		if star_life > 1.4:
			shooting_star.queue_free()
			shooting_star = null
		return
	if not is_night or title_open or daylight > 0.3:
		star_wait = minf(star_wait, 6.0)
		return
	star_wait -= delta
	if star_wait > 0.0:
		return
	star_wait = rng.randf_range(14.0, 30.0)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	# Ahead of the camera and high up, flying sideways and a little downwards
	var ahead: Vector3 = -cam.global_transform.basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var side: Vector3 = Vector3(-ahead.z, 0, ahead.x) * (1.0 if rng.randf() < 0.5 else -1.0)
	star_dir = (side - Vector3(0, 0.35, 0)).normalized()
	shooting_star = Node3D.new()
	add_child(shooting_star)
	# Low enough to be in view even when the camera looks down at Max, and near enough not to be lost in the haze
	shooting_star.global_position = cam.global_position + ahead * 170.0 + Vector3(0, (rng.randf_range(34.0, 58.0) if mode == "sea" else rng.randf_range(20.0, 32.0)), 0) - side * (20.0 if mode == "sea" else 75.0)
	shooting_star.look_at(shooting_star.global_position + star_dir, Vector3.UP)
	var white: StandardMaterial3D = StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(1.0, 0.97, 0.8)
	white.disable_fog = true
	var head: MeshInstance3D = MeshInstance3D.new()
	head.mesh = U.ball(1.7, 8)
	head.material_override = white
	shooting_star.add_child(head)
	var tail: MeshInstance3D = MeshInstance3D.new()
	tail.mesh = U.cyl_low(1.3, 0.05, 36.0, 6)
	tail.material_override = white
	tail.rotation_degrees = Vector3(-90, 0, 0)
	tail.position = Vector3(0, 0, 18.0)
	shooting_star.add_child(tail)
	star_life = 0.0
	stars_seen += 1
	gold += 1
	sfx.play("chime")
	tip("shootingstar", "a shooting star! Each one you are out at night for brings a lucky coin.")
	print("SHOOTING star ", stars_seen)
	test_shot("shooting_star_%d" % stars_seen, 0.45)


func bones_found() -> int:
	var n: int = 0
	for k in deeds:
		if str(k).begins_with("bone_"):
			n += 1
	return n


func _place_bone() -> void:
	bone = null
	bone_hint = false
	if island == null or deeds.has("bone_" + island_id):
		return
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = hash("bone " + island_id)
	var spot: Vector3 = Vector3.ZERO
	var good: bool = false
	for i in range(80):
		var angle: float = pick.randf_range(0.0, TAU)
		var dist: float = pick.randf_range(0.3, 0.72) * island_radius
		spot = Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		if island._is_free(spot, 1.6) and island._plain_ground(spot) and spot.distance_to(spawn_pos) > 12.0:
			good = true
			break
	if not good:
		return
	bone = Node3D.new()
	bone.position = spot
	island.add_child(bone)
	var dirt: Color = Color(0.45, 0.33, 0.2)
	var gold_c: Color = Color(1.0, 0.82, 0.25)
	U.baked(bone, U.merge([
		[U.ball(1.0, 10), dirt, U.xf(Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(0.75, 0.28, 0.75))],
		[U.ball(1.0, 8), dirt.darkened(0.2), U.xf(Vector3(0.5, 0.0, 0.3), Vector3.ZERO, Vector3(0.3, 0.14, 0.3))],
		[U.ball(1.0, 8), dirt.darkened(0.2), U.xf(Vector3(-0.45, 0.0, -0.35), Vector3.ZERO, Vector3(0.26, 0.12, 0.26))]]))
	if _arg("--bone"):
		# test hook: the mound sits a few steps inland from the landing
		bone.position = spawn_pos - Vector3(spawn_pos.x, 0, spawn_pos.z).normalized() * 5.0
		bone.position.y = 0.0
		print("BONE test mound at ", bone.position)
	var tip: Node3D = Node3D.new()
	tip.name = "tip"
	tip.position = Vector3(0, 0.28, 0)
	tip.rotation_degrees = Vector3(0, 0, 24)
	bone.add_child(tip)
	U.baked(tip, U.merge([
		[U.cyl_low(0.06, 0.06, 0.34, 6), gold_c, U.xf(Vector3(0, 0.05, 0))],
		[U.ball(0.1, 8), gold_c, U.xf(Vector3(-0.07, 0.24, 0))],
		[U.ball(0.1, 8), gold_c, U.xf(Vector3(0.07, 0.24, 0))]]))


func _update_bone() -> void:
	if bone == null or not is_instance_valid(bone) or tutorial_step < 8:
		return
	var here: Vector3 = bone.global_position
	var gap: float = minf(here.distance_to(player.global_position), here.distance_to(dog.global_position))
	if gap < 13.0 and not bone_hint:
		bone_hint = true
		hud.message(hud.dog_name + "'s nose is twitching! Something is buried close by. Look for a little mound of earth.", 6.0)
		sfx.play("bark")
	if gap < 2.0:
		deeds["bone_" + island_id] = 1
		var n: int = bones_found()
		gold += 30
		float_text(here + Vector3(0, 1.4, 0), "+30")
		U.sparkle(self, here + Vector3(0, 0.8, 0), Color(1.0, 0.9, 0.4))
		sfx.play("sparkle")
		sfx.play("coin")
		bone.queue_free()
		bone = null
		if n >= BONE_TOTAL:
			gold += 300
			hud.message(hud.dog_name + " dug up the LAST GOLDEN BONE! All " + str(BONE_TOTAL) + " found.  +330 gold. What a nose!", 9.0)
			sfx.play("fanfare")
		else:
			hud.message(hud.dog_name + " dug up a GOLDEN BONE!  +30 gold.  " + str(n) + " of " + str(BONE_TOTAL) + " found, one hides on every island.", 7.0)
		print("BONE found ", island_id, " total ", n, " gold ", gold)
		save_game()


# Fossil Dunes: five speckled dinosaur eggs lie about the island each day, in new places every day.
# Each one is worth a little; the whole clutch in one visit is worth a lot more.
# Daily hunts: five things lie in new places every game day on these islands.
const HUNTS = {
	"dino": {"day": "eggs_day", "count": "clutch", "thing": "dinosaur egg", "things": "dinosaur eggs", "place": "Fossil Dunes",
		"look": "Look for the little nest.", "done": "Max tucks them back in their nests, safe and sound."},
	"starfall": {"day": "stars_day", "count": "star_days", "thing": "fallen star", "things": "fallen stars", "place": "Starfall Atoll",
		"look": "Look for the golden glow.", "done": "Max tosses them back up into the sky. Make a wish!"},
	"spooky": {"day": "sweets_day", "count": "sweet_days", "thing": "lost sweet", "things": "lost sweets", "place": "Pumpkin Hollow",
		"look": "Look for the shiny wrapper.", "done": "Max shares them out with the crew. Trick or treat!"}}
const EGG_TOTAL: int = 5
const CLUTCHES_FOR_HAT: int = 3
# Little fish swim in schools in the shallows round every island, and dart away when Max wades near.
func _place_minnows() -> void:
	minnows = []
	if island == null:
		return
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = hash("minnows " + island_id)
	var tints: Array = [Color(1.0, 0.28, 0.0), Color(1.0, 0.6, 0.0), Color(0.95, 0.08, 0.1), Color(0.75, 0.1, 0.6)]  # strong colours: the water over them washes pale ones out
	for school in range(5):
		var around: float = PI * 0.5 + 0.5 + (TAU - 1.0) * (float(school) + pick.randf_range(0.2, 0.8)) / 5.0
		if school == 0:
			around = PI * 0.5 - 0.22  # one school right by the landing, so Max meets them early
		var tint: Color = tints[pick.randi_range(0, 3)]
		var fish_mesh: Mesh = U.merge([
			[U.ball(1.0, 8), tint, U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(0.065, 0.09, 0.21)), 1.1],
			[U.cyl_low(0.085, 0.0, 0.13, 4), tint.darkened(0.1), U.xf(Vector3(0, 0, 0.25), Vector3(90, 0, 0), Vector3(0.3, 1.0, 1.25)), 1.1]])
		var fish: Array = []
		for k in range(6):
			var one: MeshInstance3D = U.baked(island, fish_mesh)
			one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fish.append(one)
		# [fish, angle round the island, how far out, swim direction, dash time left, phase]
		minnows.append([fish, around, island_radius + pick.randf_range(6.0, 9.5), 1.0 if school % 2 == 0 else -1.0, 0.0, pick.randf_range(0.0, 6.0)])
	print("MINNOWS schools ", minnows.size(), " round ", island_id)
	if _arg("--wade"):
		var first_at: Vector3 = Vector3(cos(float(minnows[0][1])), 0.0, sin(float(minnows[0][1]))) * float(minnows[0][2])
		test_view("minnows", first_at + Vector3(0.5, 2.2, -3.0), first_at + Vector3(0, -0.3, 0), 3.0)


func _update_minnows() -> void:
	if minnows.is_empty() or island == null:
		return
	var step: float = get_process_delta_time()
	var beat: float = float(Time.get_ticks_msec()) / 1000.0
	for school in minnows:
		var out: float = float(school[2])
		var mid: Vector3 = Vector3(cos(float(school[1])), 0.0, sin(float(school[1]))) * out
		var gap: float = Vector2(mid.x - player.global_position.x, mid.z - player.global_position.z).length()
		if gap < 3.2 and float(school[4]) <= 0.0:
			# startled: the school darts off along the shore, away from Max
			school[4] = 1.6
			var to_max: float = angle_difference(float(school[1]), atan2(player.global_position.z, player.global_position.x))
			school[3] = -1.0 if to_max > 0.0 else 1.0
			minnow_darts += 1
			if minnow_darts <= 3:
				print("MINNOWS dart away, ", minnow_darts)
		school[4] = maxf(0.0, float(school[4]) - step)
		var pace: float = 5.5 if float(school[4]) > 0.0 else 0.7
		school[1] = float(school[1]) + float(school[3]) * pace * step / out
		# keep clear of the dock and the ship: turn back before the landing
		if absf(angle_difference(float(school[1]), PI * 0.5)) < 0.16 and float(school[4]) <= 0.0:
			school[3] = -float(school[3])
			school[1] = float(school[1]) + float(school[3]) * 0.02
		var heading: float = float(school[1]) + PI * 0.5 * float(school[3])
		var fish: Array = school[0]
		for k in range(fish.size()):
			var f: float = float(k)
			var sway: float = beat * 1.3 + f * 1.7 + float(school[5])
			var spot: Vector3 = mid + Vector3(cos(sway) * (0.35 + 0.12 * f), 0.0, sin(sway * 0.8 + f) * (0.3 + 0.1 * f))
			var here_out: float = Vector2(spot.x, spot.z).length()
			spot.y = minf(-0.24, -(here_out - island_radius - 2.6) * 0.0825 + 0.1)
			fish[k].position = spot
			fish[k].rotation.y = -heading - PI * 0.5 + sin(beat * 6.0 + f) * 0.25


# Glowing jellyfish drift in the shallows after dark. They are harmless: a touch makes them twinkle and bob away.
func _place_jellies() -> void:
	jellies = []
	if island == null or island_id == "frost":
		return
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = hash("jellies " + island_id)
	var tints: Array = [Color(1.0, 0.25, 0.75), Color(0.2, 0.95, 1.0), Color(0.7, 0.4, 1.0)]
	for i in range(7):
		var tint: Color = tints[i % 3]
		# one tall bell in a single colour with a small pale cap, and eight thin arms that spread out past the bell and curve down, so they show from above
		var parts: Array = [
			[U.ball(1.0, 12), tint, U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(0.26, 0.25, 0.26)), 1.7],
			[U.ball(1.0, 10), tint.lightened(0.3), U.xf(Vector3(0, 0.13, 0), Vector3.ZERO, Vector3(0.15, 0.13, 0.15)), 1.7]]
		for arm in range(8):
			var turn: float = 360.0 * float(arm) / 8.0
			var spin: Transform3D = U.xf(Vector3.ZERO, Vector3(0, turn, 0))
			parts.append([U.cyl_low(0.034, 0.024, 0.45, 4), tint.lightened(0.15), spin * U.xf(Vector3(0.384, -0.209, 0), Vector3(0, 0, 55)), 1.9])
			parts.append([U.cyl_low(0.024, 0.008, 0.3, 4), tint.lightened(0.3), spin * U.xf(Vector3(0.643, -0.468, 0), Vector3(0, 0, 30)), 1.9])
		var body: MeshInstance3D = U.baked(island, U.merge(parts))
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.visible = false
		var around: float = PI * 0.5 + 0.45 + (TAU - 0.9) * (float(i) + pick.randf_range(0.15, 0.85)) / 7.0
		var out: float = island_radius + pick.randf_range(7.0, 10.5)
		if _arg("--wade") and i == 0:
			around = atan2(island_radius + 6.5, 5.0)
			out = Vector2(5.0, island_radius + 6.5).length()
		# [node, angle round the island, how far out, drift direction, phase, shown 0..1, flee time left]
		jellies.append([body, around, out, 1.0 if i % 2 == 0 else -1.0, pick.randf_range(0.0, 6.0), 0.0, 0.0])
	print("JELLIES ", jellies.size(), " round ", island_id)
	if _arg("--wade"):
		test_view("jelly", Vector3(3.2, 2.0, island_radius + 3.4), Vector3(5.0, -0.2, island_radius + 6.5), 7.0)


func _update_jellies() -> void:
	if jellies.is_empty() or island == null:
		return
	var step: float = get_process_delta_time()
	var beat: float = float(Time.get_ticks_msec()) / 1000.0
	var want: float = 1.0 if daylight < 0.45 else 0.0
	for jelly in jellies:
		var body: MeshInstance3D = jelly[0]
		jelly[5] = move_toward(float(jelly[5]), want, step * 0.5)
		body.visible = float(jelly[5]) > 0.01
		if not body.visible:
			continue
		jelly[6] = maxf(0.0, float(jelly[6]) - step)
		var pace: float = 2.6 if float(jelly[6]) > 0.0 else 0.22
		jelly[1] = float(jelly[1]) + float(jelly[3]) * pace * step / float(jelly[2])
		if absf(angle_difference(float(jelly[1]), PI * 0.5)) < 0.3 and float(jelly[6]) <= 0.0:
			jelly[3] = -float(jelly[3])  # keep clear of the dock and the ship
			jelly[1] = float(jelly[1]) + float(jelly[3]) * 0.02
		var pulse: float = sin(beat * 2.2 + float(jelly[4]))
		var grow: float = float(jelly[5])
		body.position = Vector3(cos(float(jelly[1])) * float(jelly[2]), -0.2 + pulse * 0.05, sin(float(jelly[1])) * float(jelly[2]))
		body.scale = Vector3(1.0 + pulse * 0.1, 1.0 - pulse * 0.14, 1.0 + pulse * 0.1) * grow
		body.rotation.y = beat * 0.3 + float(jelly[4])
		var gap: float = Vector2(body.position.x - player.global_position.x, body.position.z - player.global_position.z).length()
		if gap < 1.3 and float(jelly[6]) <= 0.0 and grow > 0.9:
			jelly[6] = 1.5
			var to_max: float = angle_difference(float(jelly[1]), atan2(player.global_position.z, player.global_position.x))
			jelly[3] = -1.0 if to_max > 0.0 else 1.0
			U.sparkle(self, body.global_position + Vector3(0, 0.3, 0), Color(0.6, 1.0, 1.0))
			sfx.play("chime", 0.12, 4.0)
			if not jelly_met:
				jelly_met = true
				hud.message("A glowing jellyfish! They are friendly, and they only come out at night.", 4.5)
				print("JELLIES one touched, Max ", snappedf(gap, 0.1), " m away")


# Seaweed, pebbles and starfish on the sandy bottom of the shallows, to find while wading.
func _place_seabed() -> void:
	if island == null:
		return
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = hash("seabed " + island_id)
	var parts: Array = []
	var weeds: int = 0
	var stars: int = 0
	var cold: bool = island_id == "frost"
	for i in range(int(island_radius * 1.3)):
		var around: float = pick.randf_range(0.0, TAU)
		var out: float = pick.randf_range(6.0, 11.5)
		var kind: float = pick.randf()
		var size: float = pick.randf_range(0.8, 1.4)
		var turn: float = pick.randf_range(0.0, 360.0)
		if absf(angle_difference(around, PI * 0.5)) < 0.3:
			continue  # the ship and the dock
		var at: Vector3 = Vector3(cos(around) * (island_radius + out), 0.0, sin(around) * (island_radius + out))
		if _arg("--wade") and i < 3:
			# test hook: one of each right where the test Max paddles
			at = Vector3(7.0 + 2.5 * float(i), 0.0, island_radius + 6.6 + 0.5 * float(i))
			out = at.length() - island_radius
			kind = [0.1, 0.5, 0.9][i]
		var floor_y: float = -(out - 2.6) * 0.0825
		at.y = floor_y
		var water: float = maxf(0.0, -floor_y - 0.2)  # how much water stands over this spot
		if kind < 0.45 and not cold:
			# a clump of seaweed: five broad blades fanning out wide (the water bleaches colours, so they glow green)
			if water < 0.18:
				continue
			var green: Color = Color(0.0, 0.85, 0.1) if i % 3 > 0 else Color(0.45, 0.85, 0.0)
			for blade in range(5):
				var tall: float = minf(water * 2.2, 0.75) * (1.0 - 0.12 * float(blade % 3))
				var lean: float = 90.0 - rad_to_deg(asin(clampf(water * 0.8 / tall, 0.0, 1.0)))  # leaning over so the tip stays under water
				parts.append([U.cyl_low(0.03, 0.1, tall, 5), green, U.xf(at, Vector3(0, turn + 72.0 * float(blade), 0)) * U.xf(Vector3(0.06 + sin(deg_to_rad(lean)) * tall * 0.5, cos(deg_to_rad(lean)) * tall * 0.5 + 0.02, 0), Vector3(0, 0, -lean)) * U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 0.45)), 1.5])
			weeds += 1
		elif kind < 0.7:
			var star_col: Color = [Color(1.0, 0.15, 0.0), Color(0.9, 0.0, 0.2), Color(1.0, 0.45, 0.0)][i % 3]
			size *= 2.0
			parts.append([U.ball(1.0, 8), star_col, U.xf(at + Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(0.1 * size, 0.04 * size, 0.1 * size)), 1.5])
			for k in range(5):
				parts.append([U.ball(1.0, 8), star_col, U.xf(at + Vector3(0, 0.045, 0), Vector3(0, turn + 72.0 * float(k), 0)) * U.xf(Vector3(0, 0, 0.13 * size), Vector3.ZERO, Vector3(0.05 * size, 0.03 * size, 0.13 * size)), 1.5])
			stars += 1
		else:
			var grey: Color = Color(0.16, 0.18, 0.22).lerp(Color(0.26, 0.2, 0.15), pick.randf())
			parts.append([U.ball(1.0, 8), grey, U.xf(at, Vector3(0, turn, 0), Vector3(0.34 * size, 0.14 * size, 0.26 * size))])
	if parts.is_empty():
		return
	var bed: MeshInstance3D = U.baked(island, U.merge(parts))
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print("SEABED seaweed ", weeds, " starfish ", stars, " round ", island_id)
	if _arg("--wade"):
		test_view("seabed", Vector3(7.0, 2.2, island_radius + 4.0), Vector3(7.0, -0.4, island_radius + 6.6), 17.0)


# A pearl clam sits on a rock out in the shallows of every island, a new place each day.
# Max has to wade out to it.
func _place_pearl() -> void:
	pearl = null
	if island == null or tutorial_step < 8 or int(deeds.get("pearl_" + island_id, -1)) == day_number:
		return
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = hash("pearl " + str(day_number) + island_id)
	# anywhere round the shore except near the dock and the ship
	var around: float = PI * 0.5 + pick.randf_range(0.7, TAU - 0.7)
	if _arg("--wade"):
		around = PI * 0.5 - 0.3  # test hook: just along from the landing, where the test Max paddles
	var spot: Vector3 = Vector3(cos(around), 0.0, sin(around)) * (island_radius + 7.5)
	if _arg("--wade"):
		spot = Vector3(10.0, 0.0, island_radius + 7.5)
	var parts: Array = []
	var stone: Color = Color(0.45, 0.45, 0.5)
	parts.append([U.rock_mesh(2.0, 0.25), stone, U.xf(Vector3(0, -0.5, 0), Vector3.ZERO, Vector3(0.75, 0.42, 0.75))])
	var shell: Color = Color(0.98, 0.8, 0.86)
	parts.append([U.ball(1.0, 12), shell, U.xf(Vector3(0, -0.08, 0), Vector3.ZERO, Vector3(0.34, 0.09, 0.3))])
	parts.append([U.ball(1.0, 12), shell.darkened(0.08), U.xf(Vector3(0, 0.1, -0.2), Vector3(-58, 0, 0), Vector3(0.34, 0.07, 0.3))])
	# the pale inside of both halves, so it reads as an open shell from the front
	parts.append([U.ball(1.0, 12), Color(0.93, 0.62, 0.74), U.xf(Vector3(0, -0.05, 0.02), Vector3.ZERO, Vector3(0.29, 0.06, 0.25))])
	parts.append([U.ball(1.0, 12), Color(0.93, 0.62, 0.74), U.xf(Vector3(0, 0.11, -0.17), Vector3(-58, 0, 0), Vector3(0.29, 0.04, 0.25))])
	parts.append([U.ball(0.13, 12), Color(1.0, 0.97, 0.92), U.xf(Vector3(0, 0.1, 0.03)), 0.22])
	pearl = U.baked(island, U.merge(parts), spot)
	pearl.rotation.y = atan2(-spot.x, -spot.z)  # the open side faces the beach, where Max comes from
	pearl.set_meta("born", Time.get_ticks_msec())
	pearl.add_to_group("shard")  # shows on the round map
	var gleam: OmniLight3D = OmniLight3D.new()
	gleam.light_color = Color(1.0, 0.9, 0.95)
	gleam.light_energy = 0.35
	gleam.omni_range = 3.0
	gleam.position = Vector3(0, 0.5, 0)
	pearl.add_child(gleam)
	pearl_twinkle = 0.0
	print("PEARL clam at ", snappedf(rad_to_deg(around), 1.0), " degrees, ", island_id)
	if _arg("--wade"):
		test_view("pearl", spot + Vector3(-1.2, 1.1, -2.4), spot + Vector3(0, -0.05, 0), 6.5)


func _update_pearl() -> void:
	if pearl == null or not is_instance_valid(pearl):
		return
	pearl_twinkle -= get_process_delta_time()
	if pearl_twinkle <= 0.0:
		pearl_twinkle = 1.6
		U.sparkle(self, pearl.global_position + Vector3(0, 0.3, 0), Color(1.0, 0.95, 1.0))
	var here: Vector3 = pearl.global_position
	var gap: float = Vector2(here.x - player.global_position.x, here.z - player.global_position.z).length()
	if gap < 14.0 and gap > 3.0 and not pearl.has_meta("seen") and boss_near <= 0.0:
		pearl.set_meta("seen", true)
		hud.message("Something gleams out in the shallows. Wade out and see!", 4.0)
	if gap > 1.5 or (_arg("--wade") and Time.get_ticks_msec() - int(pearl.get_meta("born")) < 9000):
		return  # (the test waits, so its picture shows the clam)
	pearl.remove_from_group("shard")
	pearl.queue_free()
	pearl = null
	deeds["pearl_" + island_id] = day_number
	deeds["pearls"] = int(deeds.get("pearls", 0)) + 1
	wish_event("pearl")
	gold += 20
	float_text(here + Vector3(0, 1.2, 0), "+20")
	U.sparkle(self, here + Vector3(0, 0.5, 0), Color(1.0, 0.95, 0.9))
	sfx.play("chime", 0.05)
	hud.message_hold("A pearl! +20 gold. The clams grow a new one somewhere else every day.", 4.5, 3.0)
	print("PEARL found on ", island_id, ", pearls ", deeds["pearls"], " gold ", gold)


# Every island hides one sunken treasure chest out in its deepest shallows, to find once.
func _place_sunken() -> void:
	sunken = null
	if island == null or tutorial_step < 8 or deeds.has("sunk_" + island_id):
		return
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = hash("sunken " + island_id)
	var around: float = PI * 0.5 + pick.randf_range(0.9, TAU - 0.9)
	var spot: Vector3 = Vector3(cos(around), 0.0, sin(around)) * (island_radius + 10.4)
	if _arg("--wade"):
		spot = Vector3(13.0, 0.0, island_radius + 10.2)  # test hook: near where the test Max paddles
	spot.y = -0.66
	# the water bleaches colours, so the chest glows a little in its own colours
	var wood: Color = Color(1.0, 0.3, 0.0)
	var gold_c: Color = Color(1.0, 0.75, 0.0)
	sunken = U.baked(island, U.merge([
		[U.cyl_low(0.62, 0.62, 0.5, 4), wood, U.xf(Vector3(0, 0.25, 0), Vector3(0, 45, 0), Vector3(1.0, 1.0, 0.7)), 1.5],
		[U.cyl_low(0.45, 0.45, 0.9, 10), wood, U.xf(Vector3(0, 0.5, 0), Vector3(0, 0, 90), Vector3(0.62, 0.95, 0.68)), 1.5],
		[U.cyl_low(0.47, 0.47, 0.12, 10), gold_c, U.xf(Vector3(0, 0.5, 0), Vector3(0, 0, 90), Vector3(0.62, 0.95, 0.68)), 1.6],
		[U.cyl_low(0.47, 0.47, 0.08, 10), gold_c, U.xf(Vector3(0.33, 0.5, 0), Vector3(0, 0, 90), Vector3(0.62, 0.95, 0.68)), 1.6],
		[U.cyl_low(0.47, 0.47, 0.08, 10), gold_c, U.xf(Vector3(-0.33, 0.5, 0), Vector3(0, 0, 90), Vector3(0.62, 0.95, 0.68)), 1.6],
		[U.ball(0.09, 8), gold_c, U.xf(Vector3(0, 0.45, -0.32)), 1.6]]), spot)
	sunken.scale = Vector3.ONE * 0.62
	sunken.rotation = Vector3(0.22, atan2(-spot.x, -spot.z) + 0.5, -0.16)  # settled crooked into the sand
	sunken.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sunken.set_meta("born", Time.get_ticks_msec())
	sunken.add_to_group("shard")  # shows on the round map
	sunken_twinkle = 0.0
	print("SUNKEN chest at ", snappedf(rad_to_deg(around), 1.0), " degrees, ", island_id)
	if _arg("--wade"):
		test_view("sunken", Vector3(spot.x - 1.0, 1.9, spot.z - 3.2), Vector3(spot.x, -0.4, spot.z), 20.0)


func sunken_found() -> int:
	var n: int = 0
	for key in deeds:
		if str(key).begins_with("sunk_"):
			n += 1
	return n


func _update_sunken() -> void:
	if sunken == null or not is_instance_valid(sunken):
		return
	sunken_twinkle -= get_process_delta_time()
	var here: Vector3 = sunken.global_position
	if sunken_twinkle <= 0.0:
		sunken_twinkle = 2.3
		U.sparkle(self, Vector3(here.x, 0.15, here.z), Color(1.0, 0.9, 0.5))
	var gap: float = Vector2(here.x - player.global_position.x, here.z - player.global_position.z).length()
	var testing: bool = _arg("--wade")
	if gap > (4.5 if testing else 1.7) or (testing and Time.get_ticks_msec() - int(sunken.get_meta("born")) < 27000):
		return  # (the test waits, so its picture shows the chest)
	sunken.remove_from_group("shard")
	sunken.queue_free()
	sunken = null
	deeds["sunk_" + island_id] = 1
	gold += 75
	float_text(Vector3(here.x, 1.3, here.z), "+75")
	U.sparkle(self, Vector3(here.x, 0.5, here.z), Color(1.0, 0.9, 0.5))
	sfx.play("fanfare")
	player.jolt(0.2)
	hud.message_hold("A SUNKEN CHEST!  +75 gold. " + "Every island hides one out in its deepest shallows.", 5.0, 3.5)
	print("SUNKEN chest found on ", island_id, ", total ", sunken_found(), " gold ", gold)
	save_game()


# Baby sea turtles hatch on warm beaches once a day. They only dare to crawl to the sea while Max walks with them.
const TURTLE_BEACHES = ["cove", "shoals", "jungle", "garden", "kraken"]


func _place_hatchlings() -> void:
	babies = []
	babies_home = 0
	if island == null or tutorial_step < 9 or not TURTLE_BEACHES.has(island_id) or int(deeds.get("turtles_" + island_id, -1)) == day_number:
		return
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = hash("hatchlings " + str(day_number) + island_id)
	var around: float = PI * 0.5 + pick.randf_range(0.7, TAU - 0.7)
	for attempt in range(30):
		var try_at: Vector3 = Vector3(cos(around), 0.0, sin(around)) * (island_radius * 0.9)
		if island._is_free(try_at, 1.6):
			break
		around = PI * 0.5 + pick.randf_range(0.7, TAU - 0.7)
	if _arg("--hatch"):
		around = PI * 0.5 - 0.3  # test hook: just along the beach from the landing
	var nest: Vector3 = Vector3(cos(around), 0.0, sin(around)) * (island_radius * 0.9)
	island.reserved.append([nest, 1.8])
	# the nest: a ring of sand with broken eggshells
	var sand: Color = Color(0.86, 0.76, 0.52)
	var parts: Array = [[_ring(0.5, 0.75), sand, U.xf(Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(1.0, 0.5, 1.0))]]
	for k in range(5):
		parts.append([U.ball(0.09, 8), Color(0.97, 0.95, 0.88), U.xf(Vector3(cos(float(k) * 1.26 + 0.6) * 0.72, 0.1, sin(float(k) * 1.26 + 0.6) * 0.72), Vector3(40.0 * float(k), 0, 25.0), Vector3(1.3, 0.7, 1.3))])
	var nest_node: MeshInstance3D = U.baked(island, U.merge(parts), nest)
	nest_node.add_to_group("shard")  # shows on the round map
	babies_nest = nest_node
	var shell: Color = Color(0.2, 0.55, 0.3)
	var skin: Color = Color(0.45, 0.72, 0.4)
	var baby_mesh: Mesh = U.merge([
		[U.ball(1.0, 10), shell, U.xf(Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(0.15, 0.08, 0.18))],
		[U.ball(0.06, 8), skin, U.xf(Vector3(0, 0.07, -0.2))],
		[U.ball(0.016, 6), Color(0.05, 0.05, 0.06), U.xf(Vector3(0.035, 0.1, -0.24))],
		[U.ball(0.016, 6), Color(0.05, 0.05, 0.06), U.xf(Vector3(-0.035, 0.1, -0.24))],
		[U.ball(1.0, 8), skin, U.xf(Vector3(0.17, 0.03, -0.08), Vector3(0, -35, 0), Vector3(0.1, 0.02, 0.05))],
		[U.ball(1.0, 8), skin, U.xf(Vector3(-0.17, 0.03, -0.08), Vector3(0, 35, 0), Vector3(0.1, 0.02, 0.05))],
		[U.ball(1.0, 8), skin, U.xf(Vector3(0.13, 0.03, 0.13), Vector3(0, 30, 0), Vector3(0.07, 0.02, 0.04))],
		[U.ball(1.0, 8), skin, U.xf(Vector3(-0.13, 0.03, 0.13), Vector3(0, -30, 0), Vector3(0.07, 0.02, 0.04))]])
	for k in range(5):
		var baby: MeshInstance3D = U.baked(island, baby_mesh, nest + Vector3(cos(float(k) * 1.26), 0.0, sin(float(k) * 1.26)) * 0.42)
		baby.scale = Vector3.ONE * 1.25
		baby.rotation.y = atan2(-nest.x, -nest.z)  # nose to the sea
		baby.set_meta("pace", 1.0 + 0.12 * float(k))
		babies.append(baby)
	print("HATCHLINGS nest at ", snappedf(rad_to_deg(around), 1.0), " degrees, ", island_id)
	if _arg("--hatch"):
		test_view("hatch", nest * 0.86 + Vector3(0, 1.5, 0), nest * 1.06 + Vector3(0, 0.1, 0), 6.0)
		test_view("hatch_2", nest * 0.9 + Vector3(0, 2.6, 0), nest * 1.12 + Vector3(0, 0.0, 0), 9.0)


func _update_hatchlings() -> void:
	if babies.is_empty() or island == null:
		return
	var step: float = get_process_delta_time()
	var beat: float = float(Time.get_ticks_msec()) / 1000.0
	var nest: Vector3 = babies_nest.position
	var near: float = Vector2(player.global_position.x - nest.x, player.global_position.z - nest.z).length()
	if near < (80.0 if _arg("--hatch") else 12.0) and not babies_nest.has_meta("seen") and boss_near <= 0.0:
		# (no waiting for a quiet moment: a busy banner must not keep the turtles in their nest)
		babies_nest.set_meta("seen", true)
		hud.message("Baby turtles are hatching! Walk beside them so they dare to crawl to the sea.", 5.0)
		print("HATCHLINGS seen, Max ", snappedf(near, 0.1), " m away")
	for baby in babies:
		if not is_instance_valid(baby) or baby.has_meta("home"):
			continue
		var gap: float = Vector2(player.global_position.x - baby.position.x, player.global_position.z - baby.position.z).length()
		var brave: bool = gap < (500.0 if _arg("--hatch") else 6.0) and babies_nest.has_meta("seen")
		var out: Vector3 = Vector3(baby.position.x, 0.0, baby.position.z)
		var far: float = out.length()
		if brave:
			var wiggle: float = sin(beat * 7.0 + float(baby.get_meta("pace")) * 20.0)
			out = out.normalized() * (far + float(baby.get_meta("pace")) * step)
			baby.position = Vector3(out.x, minf(0.0, -(out.length() - island_radius - 2.6) * 0.0825 + 0.05), out.z)
			baby.rotation.y = atan2(-out.x, -out.z) + wiggle * 0.3
			baby.rotation.z = wiggle * 0.12
		if far > island_radius + 6.0:
			# into the sea and away
			baby.set_meta("home", true)
			babies_home += 1
			gold += 5
			float_text(Vector3(baby.position.x, 0.6, baby.position.z), "+5")
			player._ripple(Vector3(baby.position.x, 0.0, baby.position.z))
			sfx.play("splash", 0.1, 8.0)
			baby.queue_free()
			print("HATCHLINGS one reached the sea, ", babies_home, " of ", babies.size())
			if babies_home >= babies.size():
				deeds["turtles_" + island_id] = day_number
				deeds["turtles"] = int(deeds.get("turtles", 0)) + 1
				gold += 30
				sfx.play("fanfare")
				hud.message_hold("All five baby turtles made it to the sea!  +30 gold. Thank you, Captain!", 5.0, 3.5)
				print("HATCHLINGS all home, gold ", gold, " days ", deeds["turtles"])
				wish_event("hatch")
				save_game()
				babies_nest.remove_from_group("shard")
				babies = []
				return


func _place_eggs() -> void:
	eggs = []
	eggs_got = 0
	if island == null or not HUNTS.has(island_id) or int(deeds.get(str(HUNTS[island_id]["day"]), -1)) == day_number:
		return
	var starry: bool = island_id == "starfall"
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = hash("eggs " + str(day_number) + ("" if island_id == "dino" else island_id))
	var inland: Vector3 = -Vector3(spawn_pos.x, 0, spawn_pos.z).normalized()
	var side: Vector3 = Vector3(-inland.z, 0, inland.x)
	var spots: Array = []
	for i in range(400):
		if spots.size() >= EGG_TOTAL:
			break
		var angle: float = pick.randf_range(0.0, TAU)
		var dist: float = pick.randf_range(0.2, 0.74) * island_radius
		var spot: Vector3 = Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		if not island._is_free(spot, 1.4) or not island._plain_ground(spot) or spot.distance_to(spawn_pos) < 11.0:
			continue
		var clear: bool = true
		for other in spots:
			if spot.distance_to(other) < 10.0:
				clear = false
		if bone != null and is_instance_valid(bone) and spot.distance_to(bone.position) < 4.0:
			clear = false
		if clear:
			spots.append(spot)
			island.reserved.append([spot, 1.6])  # so build pieces, steam vents and the like keep clear of the egg
	if _arg("--eggs"):
		# test hook: the eggs lie at Max's feet, and this clutch is the one that wins the hat
		deeds[str(HUNTS[island_id]["count"])] = CLUTCHES_FOR_HAT - 1
		spots = []
		for i in range(EGG_TOTAL):
			spots.append(spawn_pos + Vector3(cos(float(i) * 1.26), 0, sin(float(i) * 1.26)) * 1.2)
	elif _arg("--eggrow"):
		# test hook: the eggs lie in a row a few steps inland, for a picture
		spots = []
		for i in range(EGG_TOTAL):
			spots.append(spawn_pos + inland * 6.0 + side * (float(i) - 2.0) * 1.3)
		test_view("eggs", spawn_pos + inland * 1.5 + Vector3(0, 1.6, 0), spawn_pos + inland * 6.0 + Vector3(0, 0.3, 0), 7.0)
	var shell: Color = Color(0.96, 0.93, 0.82)
	var speck: Array = [Color(0.45, 0.7, 0.4), Color(0.85, 0.5, 0.3), Color(0.5, 0.6, 0.85), Color(0.8, 0.45, 0.7), Color(0.9, 0.75, 0.3)]
	var straw: Color = Color(0.72, 0.58, 0.3)
	for i in range(spots.size()):
		var egg: Node3D = Node3D.new()
		egg.position = Vector3(spots[i].x, 0.0, spots[i].z)
		island.add_child(egg)
		if starry:
			# a fallen star: it glows in a little scorched hollow, standing on two points
			var gold_star: Color = Color(1.0, 0.86, 0.3)
			var star_parts: Array = [[U.cyl_low(0.56, 0.62, 0.03, 12), Color(0.16, 0.14, 0.2), U.xf(Vector3(0, 0.02, 0))],
				[U.ball(0.16, 8), gold_star, U.xf(Vector3(0, 0.5, 0)), 1.0]]
			for point in range(5):
				var lean: float = float(point) * 72.0
				var out: Vector3 = Vector3(-sin(deg_to_rad(lean)), cos(deg_to_rad(lean)), 0.0)
				star_parts.append([U.cyl_low(0.0, 0.13, 0.36, 4), gold_star, U.xf(Vector3(0, 0.5, 0) + out * 0.28, Vector3(0, 0, lean)), 1.0])
			var star_mesh: MeshInstance3D = U.baked(egg, U.merge(star_parts))
			star_mesh.rotation_degrees = Vector3(0, float(i) * 47.0, 0)
			U.twinkle(egg, Vector3(0, 0.7, 0), Color(1.0, 0.95, 0.6))
			egg.add_to_group("shard")
			eggs.append(egg)
			continue
		if island_id == "spooky":
			# a lost sweet in a shiny twisted wrapper, tipped up on the grass
			var wrap: Color = [Color(0.95, 0.3, 0.3), Color(0.55, 0.3, 0.85), Color(0.3, 0.75, 0.4), Color(1.0, 0.55, 0.15), Color(0.3, 0.6, 0.95)][i % 5]
			var sweet: MeshInstance3D = U.baked(egg, U.merge([
				[U.ball(1.0, 10), wrap, U.xf(Vector3(0, 0.4, 0), Vector3.ZERO, Vector3(0.3, 0.24, 0.24)), 0.25],
				[U.ball(1.0, 10), Color(1, 1, 1), U.xf(Vector3(0, 0.4, 0), Vector3.ZERO, Vector3(0.07, 0.25, 0.25)), 0.25],
				[U.cyl_low(0.2, 0.03, 0.26, 8), wrap.lightened(0.35), U.xf(Vector3(0.38, 0.4, 0), Vector3(0, 0, -90)), 0.25],
				[U.cyl_low(0.2, 0.03, 0.26, 8), wrap.lightened(0.35), U.xf(Vector3(-0.38, 0.4, 0), Vector3(0, 0, 90)), 0.25]]))
			sweet.rotation_degrees = Vector3(0, float(i) * 47.0, 22.0)
			U.twinkle(egg, Vector3(0, 0.75, 0), Color(1.0, 0.9, 0.7))
			egg.add_to_group("shard")
			eggs.append(egg)
			continue
		var parts: Array = [
			[_ring(0.3, 0.52), straw, U.xf(Vector3(0, 0.07, 0))],
			[U.ball(1.0, 12), shell, U.xf(Vector3(0, 0.42, 0), Vector3(0, 0, 10), Vector3(0.3, 0.42, 0.3))]]
		for d in range(7):
			var a: float = float(d) * 0.9 + float(i)
			var up: float = 0.14 + 0.6 * fmod(float(d) * 0.37, 1.0)
			var wide: float = 0.3 * sqrt(maxf(0.05, 1.0 - pow((up - 0.42) / 0.42, 2.0)))
			parts.append([U.ball(0.06, 6), speck[i % speck.size()], U.xf(Vector3(cos(a) * wide, up, sin(a) * wide))])
		U.baked(egg, U.merge(parts))
		egg.add_to_group("shard")
		eggs.append(egg)
	print("EGGS placed ", eggs.size(), " ", HUNTS[island_id]["things"], " day ", day_number, " first at ", eggs[0].position if eggs.size() > 0 else Vector3.ZERO)


func _update_eggs() -> void:
	if eggs.is_empty() or tutorial_step < 8:
		return
	var hunt: Dictionary = HUNTS.get(island_id, HUNTS["dino"])
	var thing: String = str(hunt["thing"])
	var a_thing: String = "A " + thing
	if island_id == "starfall":
		# a fallen star chimes: faster and louder the nearer Max comes, so he can hunt by ear
		var nearest: float = 999.0
		for star in eggs:
			if star != null and is_instance_valid(star):
				nearest = minf(nearest, star.global_position.distance_to(player.global_position))
		star_chime -= get_process_delta_time()
		if nearest < 11.0 and star_chime <= 0.0 and boss_near <= 0.0:
			star_chime = 0.45 + nearest * 0.22
			sfx.play("sparkle", 0.04, 4.0 + nearest * 1.3)
			star_chimes += 1
			if star_chimes <= 4:
				print("STAR chime ", star_chimes, " at ", snappedf(nearest, 0.1), " m, next in ", snappedf(star_chime, 0.01), " s")
	for egg in eggs:
		if egg == null or not is_instance_valid(egg):
			continue
		var here: Vector3 = egg.global_position
		var sniff: float = minf(here.distance_to(player.global_position), here.distance_to(dog.global_position))
		if sniff < 12.0 and sniff > 3.0 and not egg.has_meta("sniffed") and hud.message_timer <= 0.0 and boss_near <= 0.0:
			# Biscuit smells each egg once, when Max first comes near it
			egg.set_meta("sniffed", true)
			hud.message(hud.dog_name + "'s tail is wagging! " + a_thing + " is close by. " + str(hunt["look"]), 4.0)
			sfx.play("bark")
			print("EGGS sniffed one at ", snappedf(sniff, 0.1), " m")
		if here.distance_to(player.global_position) > 1.7:
			continue
		eggs.erase(egg)
		egg.remove_from_group("shard")
		egg.queue_free()
		eggs_got += 1
		var worth: int = 10 if island_id == "spooky" and is_night else 5  # trick or treat: sweets found after dark count double
		gold += worth
		float_text(here + Vector3(0, 1.3, 0), "+" + str(worth))
		U.sparkle(self, here + Vector3(0, 0.6, 0), Color(1.0, 0.95, 0.7))
		sfx.play("chime", 0.05)
		if eggs.is_empty():
			gold += 40
			deeds[str(hunt["day"])] = day_number
			deeds[str(hunt["count"])] = int(deeds.get(str(hunt["count"]), 0)) + 1
			sfx.play("fanfare")
			var won: int = int(deeds[str(hunt["count"])])
			var more: String = str(hunt["done"])
			if island_id == "spooky":
				# sweets for everyone: the snack bag is filled right up
				fireworks_left = maxf(fireworks_left, 5.0)
				if won == CLUTCHES_FOR_HAT and not deeds.has("sweet_bag"):
					# three days of sweets: the snack bag grows by one for good
					deeds["sweet_bag"] = 1
					max_snacks += 1
					more = "That is " + str(won) + " days of sweets: Max's SNACK BAG GROWS! It now holds " + str(max_snacks) + " snacks."
					print("SWEETS bag grows, holds ", max_snacks)
				elif won < CLUTCHES_FOR_HAT:
					more = "Find them all on " + str(CLUTCHES_FOR_HAT) + " days and Max's snack bag grows (" + str(won) + " so far)."
				snacks = max_snacks
				wish_event("sweethunt")
			elif island_id != "dino":
				fireworks_left = maxf(fireworks_left, 5.0)
				wish_event("starhunt")
				if won == CLUTCHES_FOR_HAT:
					more = "That is " + str(won) + " days of stars: Max wins the STAR CATCHER'S HEADBAND!  ([J] in the ship menu)"
					print("PRIZE hat won star catcher's headband, owned ", hat_owned(14))
				elif won < CLUTCHES_FOR_HAT:
					more = "Find them all on " + str(CLUTCHES_FOR_HAT) + " days to win the star catcher's headband (" + str(won) + " so far)."
			elif won == CLUTCHES_FOR_HAT:
				more = "That is " + str(won) + " days of eggs: Max wins the EGGSHELL CAP!  ([J] in the ship menu)"
				print("PRIZE hat won eggshell cap, owned ", hat_owned(13))
			elif won < CLUTCHES_FOR_HAT:
				more = "Find them all on " + str(CLUTCHES_FOR_HAT) + " days to win the eggshell cap (" + str(won) + " so far)."
			hud.forget(["Find them all!", " of " + str(EGG_TOTAL) + "!  +", "tail is wagging"])  # older hunt banners must not follow the last one
			hud.message_hold("All " + str(EGG_TOTAL) + " " + str(hunt["things"]) + " found!  +40 gold  " + more, 8.0, 5.0)
			hud.forget(["Find them all!"])  # the banner it interrupted went back into the queue
			save_game()
		elif eggs_got == 1:
			hud.message_hold(a_thing + "!  +" + str(worth) + " gold  " + ("(double after dark!)  " if worth > 5 else "") + str(EGG_TOTAL) + " lie about " + str(hunt["place"]) + " today. Find them all!", 5.0, 3.0)
		else:
			hud.message(thing.left(1).to_upper() + thing.substr(1) + " " + str(eggs_got) + " of " + str(EGG_TOTAL) + "!  +" + str(worth) + " gold", 3.0)
		print("EGGS found ", eggs_got, " of ", EGG_TOTAL, " gold ", gold, " ", thing, " days ", int(deeds.get(str(hunt["count"]), 0)))
		return


# Frostfang Isle: three big snowballs lie about. Roll all three together and a snowman stands by the landing for good.
func _place_snowman() -> void:
	snow_balls = []
	snow_got = 0
	snow_hint = false
	build_spin = null
	build_fly = null
	build_fire = null
	build_scope = null
	build_arch = null
	scope_told = false
	build_dragon = null
	dragon_told = false
	dragon_puff = -1.0
	if island == null or not BUILDS.has(island_id):
		return
	var sand: bool = island_id == "cove"
	var what: String = str(BUILDS[island_id][0])
	var inland: Vector3 = -Vector3(spawn_pos.x, 0, spawn_pos.z).normalized()
	var side: Vector3 = Vector3(-inland.z, 0, inland.x)
	snow_home = spawn_pos + inland * 4.0 - side * 6.5
	if sand:
		snow_home = spawn_pos + inland * 1.5 - side * 7.5
	else:
		# the first clear spot near the landing: not in a sign, a rock, a tree or the Coin Dash flag
		var found_spot: bool = false
		for back in [4.0, 7.0, 10.0, 13.0]:
			for across in [-6.5, 6.5, -10.0, 10.0, -14.0, 14.0]:
				var cand: Vector3 = spawn_pos + inland * back + side * across
				if island._is_free(cand, 3.0) and (dash_flag == null or Vector2(cand.x - dash_flag.position.x, cand.z - dash_flag.position.z).length() > 5.0):
					snow_home = cand
					found_spot = true
					break
			if found_spot:
				break
	snow_home.y = 0.0
	island.reserved.append([snow_home, 2.5])
	if deeds.has(what):
		_build_thing(what)
		return
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = hash("build " + island_id)
	var taken: Array = []
	var test: bool = _arg("--snowman")
	if _arg("--master") and _arg("--start=" + island_id):
		# test hook: every other thing is already built, so this one is the last
		for other in BUILDS.keys():
			if other != island_id:
				deeds[BUILDS[other][0]] = 1
	var show: bool = _arg("--snowballs")
	for k in range(3):
		var spot: Vector3 = spawn_pos + inland * (0.8 + float(k) * 0.4)
		if show:
			spot = spawn_pos + side * (9.0 + float(k) * 2.2) + inland * 3.0
		if not test and not show:
			for i in range(120):
				# anywhere on the island, well away from the landing and from each other, so finding all three is a little hunt
				var ang: float = pick.randf_range(0.0, TAU)
				var far: float = pick.randf_range(0.2, 0.7) * island_radius
				spot = Vector3(cos(ang) * far, 0.0, sin(ang) * far)
				var apart: bool = spot.distance_to(spawn_pos) > 13.0
				for other in taken:
					if spot.distance_to(other) < 12.0:
						apart = false
				if apart and island._is_free(spot, 1.6) and (sand or island._plain_ground(spot)):
					island.reserved.append([spot, 1.5])
					break
				spot = spawn_pos + inland * (10.0 + float(k) * 4.0)  # if nowhere is free, a plain spot straight inland
		spot.y = 0.0
		taken.append(spot)
		var size: float = [0.75, 0.58, 0.42][k]
		var ball: Node3D = Node3D.new()
		ball.position = spot
		island.add_child(ball)
		if sand:
			# a red bucket heaped with sand, and a little spade stuck in beside it
			var pail: Color = [Color(0.9, 0.2, 0.2), Color(0.2, 0.5, 0.95), Color(1.0, 0.8, 0.15)][k]
			U.baked(ball, U.merge([
				[U.cyl_low(0.42, 0.3, 0.6, 12), pail, U.xf(Vector3(0, 0.3, 0))],
				[U.ball(0.4, 10), Color(0.93, 0.82, 0.55), U.xf(Vector3(0, 0.6, 0), Vector3.ZERO, Vector3(1.0, 0.55, 1.0))],
				[U.cyl_low(0.03, 0.03, 0.7, 6), Color(0.45, 0.3, 0.15), U.xf(Vector3(0.6, 0.35, 0.1), Vector3(0, 0, -14))],
				[U.ball(0.12, 6), pail, U.xf(Vector3(0.53, 0.06, 0.1), Vector3.ZERO, Vector3(1.0, 0.5, 0.4))]]))
		elif what == "scarecrow":
			# a bundle of straw tied with a red band
			var straw: Color = Color(0.93, 0.78, 0.3)
			U.baked(ball, U.merge([
				[U.cyl_low(0.34, 0.34, 1.2, 10), straw, U.xf(Vector3(0, 0.36, 0), Vector3(0, 0, 90))],
				[U.cyl_low(0.36, 0.36, 0.14, 10), Color(0.85, 0.2, 0.15), U.xf(Vector3(0, 0.36, 0), Vector3(0, 0, 90))],
				[U.cyl_low(0.3, 0.3, 1.0, 10), straw.darkened(0.1), U.xf(Vector3(0.1, 0.9, 0.05), Vector3(0, 30, 90))]]))
		elif what == "gingerbread house":
			# a slab of gingerbread with icing dots, propped up on its edge
			var cake: Color = Color(0.62, 0.36, 0.16)
			U.baked(ball, U.merge([
				[U.cyl_low(0.75, 0.75, 0.16, 4), cake, U.xf(Vector3(0, 0.6, 0), Vector3(78, 0, 45))],
				[U.ball(0.1, 6), Color(1, 1, 1), U.xf(Vector3(-0.25, 0.75, 0.14))],
				[U.ball(0.1, 6), Color(1.0, 0.4, 0.6), U.xf(Vector3(0.25, 0.75, 0.14))],
				[U.ball(0.1, 6), Color(1, 1, 1), U.xf(Vector3(0, 0.4, 0.2))]]))
		elif what == "totem pole":
			# a carved log lying on its side, with a painted band
			var bark: Color = Color(0.5, 0.32, 0.16)
			var paint: Color = [Color(0.9, 0.25, 0.2), Color(0.2, 0.7, 0.65), Color(1.0, 0.8, 0.2)][k]
			U.baked(ball, U.merge([
				[U.cyl_low(0.42, 0.42, 1.2, 10), bark, U.xf(Vector3(0, 0.42, 0), Vector3(0, 0, 90))],
				[U.cyl_low(0.44, 0.44, 0.3, 10), paint, U.xf(Vector3(0, 0.42, 0), Vector3(0, 0, 90))],
				[U.cyl_low(0.3, 0.3, 0.04, 10), Color(0.85, 0.7, 0.45), U.xf(Vector3(0.61, 0.42, 0), Vector3(0, 0, 90))]]))
		elif what == "campfire":
			# three short logs tied in a bundle
			var log_c: Color = Color(0.45, 0.28, 0.14)
			U.baked(ball, U.merge([
				[U.cyl_low(0.17, 0.17, 1.0, 8), log_c, U.xf(Vector3(0, 0.17, -0.18), Vector3(0, 0, 90))],
				[U.cyl_low(0.17, 0.17, 1.0, 8), log_c.lightened(0.1), U.xf(Vector3(0, 0.17, 0.18), Vector3(0, 0, 90))],
				[U.cyl_low(0.17, 0.17, 1.0, 8), log_c.darkened(0.1), U.xf(Vector3(0, 0.47, 0), Vector3(0, 0, 90))],
				[U.cyl_low(0.4, 0.4, 0.08, 8), Color(0.9, 0.8, 0.5), U.xf(Vector3(0, 0.3, 0), Vector3(0, 0, 90))]]))
		elif what == "windmill":
			# a white cloth sail on a wooden spar, stuck in the ground
			U.baked(ball, U.merge([
				[U.cyl_low(0.05, 0.05, 1.9, 6), Color(0.45, 0.3, 0.15), U.xf(Vector3(0, 0.95, 0), Vector3(0, 0, 8))],
				[U.cyl_low(0.5, 0.5, 0.04, 4), Color(0.98, 0.96, 0.9), U.xf(Vector3(0.3, 1.15, 0), Vector3(90, 0, 8), Vector3(0.75, 1.0, 1.7))]]))
		elif what == "seashell arch":
			var shell: Color = [Color(1.0, 0.42, 0.58), Color(1.0, 0.42, 0.04), Color(0.6, 0.48, 1.0)][k]
			# a big ridged scallop shell, like the little ones on the beach
			var big_shell: MeshInstance3D = U.baked(ball, island._scallop(shell, 0.04, 0.2), Vector3(0, 0.06, 0), Vector3(-24, 0, 0))
			big_shell.scale = Vector3(3.6, 3.6, 3.6)
		elif what == "lantern tree":
			var paper: Color = [Color(1.0, 0.75, 0.3), Color(0.5, 1.0, 0.6), Color(1.0, 0.5, 0.6)][k]
			U.baked(ball, U.merge([
				[U.ball(0.42, 10), paper, _xs(Vector3(0, 0.5, 0), Vector3(1.0, 1.15, 1.0)), 1.4],
				[U.cyl_low(0.2, 0.2, 0.1, 8), Color(0.25, 0.18, 0.12), U.xf(Vector3(0, 0.98, 0))],
				[U.cyl_low(0.2, 0.2, 0.1, 8), Color(0.25, 0.18, 0.12), U.xf(Vector3(0, 0.05, 0))]]))
		elif what == "lightning rod":
			var copper: Color = Color(0.85, 0.5, 0.25)
			U.baked(ball, U.merge([
				[_ring(0.3, 0.52), copper, U.xf(Vector3(0, 0.55, 0), Vector3(70, 0, 0))],
				[U.ball(0.1, 6), Color(1.0, 1.0, 0.6), U.xf(Vector3(0, 1.15, 0)), 2.0]]))
		elif what == "anchor monument":
			var iron: Color = Color(0.42, 0.36, 0.33)
			U.baked(ball, U.merge([
				[U.cyl_low(0.16, 0.16, 1.1, 8), iron, U.xf(Vector3(0, 0.3, 0), Vector3(0, 0, 70))],
				[U.ball(0.3, 8), iron.darkened(0.15), U.xf(Vector3(0.5, 0.45, 0))],
				[U.cyl_low(0.0, 0.25, 0.5, 6), iron, U.xf(Vector3(-0.55, 0.3, 0), Vector3(0, 0, 100))],
				[U.ball(0.1, 6), Color(0.3, 0.75, 0.6), U.xf(Vector3(0.1, 0.5, 0.15))]]))
		elif what == "telescope":
			U.baked(ball, U.merge([
				[U.cyl_low(0.5, 0.5, 0.12, 14), Color(0.9, 0.75, 0.3), U.xf(Vector3(0, 0.6, 0), Vector3(75, 0, 0))],
				[U.cyl_low(0.42, 0.42, 0.14, 14), Color(0.5, 0.8, 1.0), U.xf(Vector3(0, 0.6, 0), Vector3(75, 0, 0)), 1.2]]))
		elif what == "dragon statue":
			var rock: Color = Color(0.45, 0.43, 0.46)
			U.baked(ball, U.merge([
				[U.cyl_low(0.6, 0.6, 0.8, 4), rock, U.xf(Vector3(0, 0.4, 0), Vector3(0, 45 + 15 * k, 0))],
				[U.ball(0.16, 8), Color(1.0, 0.25, 0.15), U.xf(Vector3(0, 0.82, 0)), 1.5],
				[U.cyl_low(0.0, 0.12, 0.3, 6), rock.darkened(0.2), U.xf(Vector3(0.25, 0.95, 0.1))]]))
		elif what == "pumpkin tower":
			var squash: Color = Color(0.95, 0.5, 0.1)
			U.baked(ball, U.merge([
				[U.ball(0.55, 10), squash, _xs(Vector3(0, 0.42, 0), Vector3(1.0, 0.78, 0.62))],
				[U.ball(0.55, 10), squash.darkened(0.1), _xs(Vector3(0, 0.42, 0), Vector3(0.62, 0.78, 1.0))],
				[U.ball(0.5, 10), squash, _xs(Vector3(0, 0.42, 0), Vector3(0.9, 0.8, 0.9))],
				[U.cyl_low(0.05, 0.08, 0.22, 6), Color(0.3, 0.45, 0.2), U.xf(Vector3(0, 0.9, 0), Vector3(0, 0, 10))]]))
		elif what == "dinosaur skeleton":
			var old: Color = Color(0.95, 0.92, 0.82)
			U.baked(ball, U.merge([
				[U.cyl_low(0.14, 0.14, 1.3, 8), old, U.xf(Vector3(0, 0.3, 0), Vector3(0, 0, 90))],
				[U.ball(0.22, 8), old, U.xf(Vector3(0.66, 0.3, 0.13))],
				[U.ball(0.22, 8), old, U.xf(Vector3(0.66, 0.3, -0.13))],
				[U.ball(0.22, 8), old, U.xf(Vector3(-0.66, 0.3, 0.13))],
				[U.ball(0.22, 8), old, U.xf(Vector3(-0.66, 0.3, -0.13))]]))
		elif what == "toy rocket":
			# a big coloured toy block
			var block: Color = [Color(0.9, 0.2, 0.2), Color(0.2, 0.5, 0.95), Color(1.0, 0.8, 0.15)][k]
			U.baked(ball, U.merge([
				[U.cyl_low(0.62, 0.62, 0.88, 4), block, U.xf(Vector3(0, 0.44, 0), Vector3(0, 45 + 12 * k, 0))],
				[U.ball(0.2, 8), Color(1, 1, 1), U.xf(Vector3(0, 0.9, 0), Vector3.ZERO, Vector3(1, 0.3, 1))]]))
		else:
			U.baked(ball, U.merge([
				[U.ball(size, 12), Color(0.86, 0.93, 1.0), U.xf(Vector3(0, size * 0.85, 0))],
				[U.ball(size * 0.4, 8), Color(0.74, 0.84, 0.97), U.xf(Vector3(size * 0.9, size * 0.3, 0.2))]]))
		# a faint pillar of light, so a piece can be spotted over grass and rocks
		var beam: MeshInstance3D = MeshInstance3D.new()
		beam.mesh = U.cyl_low(0.1, 0.22, 7.0, 8)
		var beam_mat: StandardMaterial3D = StandardMaterial3D.new()
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.albedo_color = Color(1.0, 0.95, 0.6, 0.12)
		beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		beam.material_override = beam_mat
		beam.position = Vector3(0, 4.3, 0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ball.add_child(beam)
		ball.add_to_group("shard")  # shows on the round map
		ball.set_meta("size", size)
		snow_balls.append(ball)
	if test:
		print("SNOWMAN test balls ", snow_balls.size())
	if not test and not show:
		var where: String = ""
		for b in snow_balls:
			where += " (" + str(int(b.position.x)) + "," + str(int(b.position.z)) + ")"
		print("BUILD ", what, " pieces at", where, " home (", int(snow_home.x), ",", int(snow_home.z), ") landing (", int(spawn_pos.x), ",", int(spawn_pos.z), ") radius ", int(island_radius))
	if show:
		var mid: Vector3 = spawn_pos + side * 11.2 + inland * 3.0
		test_view("snowballs", mid - inland * 7.0 + Vector3(0, 2.4, 0), mid + Vector3(0, 0.5, 0), 7.0)


func _build_snowman() -> void:
	var man: Node3D = Node3D.new()
	man.position = snow_home
	island.add_child(man)
	man.look_at(Vector3(spawn_pos.x, 0, spawn_pos.z), Vector3.UP)
	var snow: Color = Color(0.95, 0.97, 1.0)
	var coal: Color = Color(0.08, 0.08, 0.1)
	var wood: Color = Color(0.4, 0.26, 0.14)
	var red: Color = Color(0.85, 0.15, 0.15)
	# faces -z after look_at
	U.baked(man, U.merge([
		[U.ball(0.8, 14), snow, U.xf(Vector3(0, 0.7, 0))],
		[U.ball(0.6, 14), snow, U.xf(Vector3(0, 1.7, 0))],
		[U.ball(0.43, 14), snow, U.xf(Vector3(0, 2.5, 0))],
		[U.ball(0.06, 6), coal, U.xf(Vector3(-0.15, 2.6, -0.39))],
		[U.ball(0.06, 6), coal, U.xf(Vector3(0.15, 2.6, -0.39))],
		[U.cyl_low(0.0, 0.07, 0.4, 8), Color(1.0, 0.5, 0.1), U.xf(Vector3(0, 2.5, -0.6), Vector3(-90, 0, 0))],
		[U.ball(0.07, 6), coal, U.xf(Vector3(0, 1.95, -0.56))],
		[U.ball(0.07, 6), coal, U.xf(Vector3(0, 1.65, -0.6))],
		[U.ball(0.07, 6), coal, U.xf(Vector3(0, 1.35, -0.55))],
		[U.cyl_low(0.035, 0.035, 1.0, 6), wood, U.xf(Vector3(-0.95, 1.95, 0), Vector3(0, 0, 60))],
		[U.cyl_low(0.035, 0.035, 1.0, 6), wood, U.xf(Vector3(0.95, 1.95, 0), Vector3(0, 0, -60))],
		[U.cyl_low(0.47, 0.47, 0.16, 12), red, U.xf(Vector3(0, 2.16, 0))],
		[U.cyl_low(0.1, 0.12, 0.6, 6), red, U.xf(Vector3(0.3, 1.85, -0.42), Vector3(8, 0, 6))],
		[U.cyl_low(0.5, 0.5, 0.05, 14), coal, U.xf(Vector3(0, 2.86, 0))],
		[U.cyl_low(0.3, 0.32, 0.45, 14), coal, U.xf(Vector3(0, 3.1, 0))],
		[U.cyl_low(0.325, 0.325, 0.09, 14), red, U.xf(Vector3(0, 2.94, 0))]]))


# Pup's Cove: three buckets of sand make a sandcastle by the landing.
func _build_sandcastle() -> void:
	var castle: Node3D = Node3D.new()
	castle.position = snow_home
	island.add_child(castle)
	castle.look_at(Vector3(spawn_pos.x, 0, spawn_pos.z), Vector3.UP)
	var sand: Color = Color(0.93, 0.82, 0.55)
	var dark: Color = sand.darkened(0.25)
	var parts: Array = [
		[U.ball(1.0, 12), sand.darkened(0.06), U.xf(Vector3(0, 0, 0), Vector3.ZERO, Vector3(2.3, 0.3, 2.3))],
		[U.cyl_low(1.56, 1.56, 1.0, 4), sand, U.xf(Vector3(0, 0.5, 0), Vector3(0, 45, 0))],
		[U.cyl_low(0.45, 0.5, 1.5, 12), sand, U.xf(Vector3(0, 1.6, 0))],
		[U.cyl_low(0.0, 0.55, 0.6, 12), Color(0.9, 0.25, 0.2), U.xf(Vector3(0, 2.65, 0))],
		[U.box(Vector3(0.45, 0.6, 0.08)), dark, U.xf(Vector3(0, 0.5, -1.1))],
		[U.cyl_low(0.02, 0.02, 0.7, 6), Color(0.4, 0.26, 0.14), U.xf(Vector3(0, 3.2, 0))],
		[U.box(Vector3(0.4, 0.24, 0.03)), Color(0.2, 0.5, 0.95), U.xf(Vector3(0.21, 3.4, 0))]]
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			parts.append([U.cyl_low(0.33, 0.38, 1.3, 10), sand, U.xf(Vector3(cx * 1.1, 0.85, cz * 1.1))])
			parts.append([U.cyl_low(0.0, 0.4, 0.45, 10), Color(0.9, 0.25, 0.2), U.xf(Vector3(cx * 1.1, 1.72, cz * 1.1))])
	for i in range(4):
		# little square teeth along the front and back walls
		parts.append([U.box(Vector3(0.22, 0.2, 0.22)), sand, U.xf(Vector3(-0.54 + float(i) * 0.36, 1.1, -1.0))])
		parts.append([U.box(Vector3(0.22, 0.2, 0.22)), sand, U.xf(Vector3(-0.54 + float(i) * 0.36, 1.1, 1.0))])
	U.baked(castle, U.merge(parts))


# A piece moved, then stretched, then turned: stretching after turning keeps it from skewing.
func _xs(pos: Vector3, stretch: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return U.xf(pos) * U.xf(Vector3.ZERO, Vector3.ZERO, stretch) * U.xf(Vector3.ZERO, rot_deg)


func _build_thing(what: String) -> void:
	if what == "sandcastle":
		_build_sandcastle()
	elif what == "snowman":
		_build_snowman()
	else:
		var thing: Node3D = Node3D.new()
		thing.position = snow_home
		island.add_child(thing)
		thing.look_at(Vector3(spawn_pos.x, 0, spawn_pos.z), Vector3.UP)
		var parts: Array = []
		if what == "scarecrow":
			var straw: Color = Color(0.93, 0.78, 0.3)
			var wood: Color = Color(0.4, 0.26, 0.14)
			parts = [
				[U.cyl_low(0.07, 0.07, 2.6, 6), wood, U.xf(Vector3(0, 1.3, 0))],
				[U.cyl_low(0.06, 0.06, 2.4, 6), wood, U.xf(Vector3(0, 1.95, 0), Vector3(0, 0, 90))],
				[U.cyl_low(0.34, 0.45, 1.1, 10), Color(0.25, 0.45, 0.8), U.xf(Vector3(0, 1.6, 0))],
				[U.cyl_low(0.16, 0.2, 0.9, 8), Color(0.25, 0.45, 0.8), U.xf(Vector3(-0.7, 1.95, 0), Vector3(0, 0, 90))],
				[U.cyl_low(0.2, 0.16, 0.9, 8), Color(0.25, 0.45, 0.8), U.xf(Vector3(0.7, 1.95, 0), Vector3(0, 0, 90))],
				[U.ball(0.2, 8), straw, U.xf(Vector3(-1.2, 1.95, 0))],
				[U.ball(0.2, 8), straw, U.xf(Vector3(1.2, 1.95, 0))],
				[U.cyl_low(0.4, 0.5, 0.3, 10), straw, U.xf(Vector3(0, 0.95, 0))],
				[U.ball(0.42, 12), Color(0.9, 0.8, 0.6), U.xf(Vector3(0, 2.55, 0))],
				[U.ball(0.06, 6), Color(0.1, 0.1, 0.1), U.xf(Vector3(-0.15, 2.62, -0.38))],
				[U.ball(0.06, 6), Color(0.1, 0.1, 0.1), U.xf(Vector3(0.15, 2.62, -0.38))],
				[U.cyl_low(0.0, 0.06, 0.3, 6), Color(1.0, 0.5, 0.1), U.xf(Vector3(0, 2.52, -0.5), Vector3(-90, 0, 0))],
				[U.cyl_low(0.75, 0.75, 0.05, 12), straw.darkened(0.1), U.xf(Vector3(0, 2.86, 0))],
				[U.cyl_low(0.1, 0.4, 0.5, 10), straw.darkened(0.1), U.xf(Vector3(0, 3.1, 0))],
				[U.cyl_low(0.41, 0.41, 0.1, 10), Color(0.85, 0.2, 0.15), U.xf(Vector3(0, 2.94, 0))]]
		elif what == "gingerbread house":
			var cake: Color = Color(0.62, 0.36, 0.16)
			var icing: Color = Color(1.0, 0.98, 0.95)
			parts = [
				[U.cyl_low(1.7, 1.7, 1.7, 4), cake, U.xf(Vector3(0, 0.85, 0), Vector3(0, 45, 0))],
				[U.cyl_low(0.0, 2.1, 1.5, 4), icing, U.xf(Vector3(0, 2.45, 0), Vector3(0, 45, 0))],
				[U.cyl_low(1.76, 1.76, 0.12, 4), icing, U.xf(Vector3(0, 1.7, 0), Vector3(0, 45, 0))],
				[U.cyl_low(0.33, 0.33, 0.06, 10), Color(0.85, 0.2, 0.3), U.xf(Vector3(0, 0.5, -1.22), Vector3(90, 0, 0), Vector3(1.0, 1.0, 2.0))],
				[U.ball(0.07, 6), Color(1.0, 0.85, 0.2), U.xf(Vector3(0.2, 0.5, -1.28))],
				[U.cyl_low(0.26, 0.26, 0.06, 10), Color(0.6, 0.85, 1.0), U.xf(Vector3(-0.75, 1.05, -1.22), Vector3(90, 0, 0))],
				[U.cyl_low(0.26, 0.26, 0.06, 10), Color(0.6, 0.85, 1.0), U.xf(Vector3(0.75, 1.05, -1.22), Vector3(90, 0, 0))],
				[U.cyl_low(0.2, 0.2, 0.9, 8), cake.darkened(0.15), U.xf(Vector3(0.7, 2.7, 0.3))],
				[U.ball(0.26, 8), icing, U.xf(Vector3(0.7, 3.2, 0.3))]]
			var sweets: Array = [Color(0.95, 0.25, 0.3), Color(0.3, 0.8, 0.4), Color(1.0, 0.8, 0.2), Color(0.5, 0.4, 0.95)]
			for i in range(8):
				var ang: float = float(i) * TAU / 8.0
				parts.append([U.ball(0.17, 8), sweets[i % 4], U.xf(Vector3(cos(ang) * 1.25, 1.82, sin(ang) * 1.25))])
			for i in range(4):
				parts.append([U.ball(0.16, 8), sweets[(i + 1) % 4], U.xf(Vector3(-0.9 + float(i) * 0.6, 0.16, -1.3))])
		elif what == "totem pole":
			var bark: Color = Color(0.5, 0.32, 0.16)
			var paints: Array = [Color(0.9, 0.25, 0.2), Color(0.2, 0.7, 0.65), Color(1.0, 0.8, 0.2)]
			for i in range(3):
				var y: float = 0.6 + float(i) * 1.2
				var face: Color = paints[i]
				parts.append([U.cyl_low(0.55, 0.55, 1.2, 12), bark, U.xf(Vector3(0, y, 0))])
				parts.append([U.cyl_low(0.57, 0.57, 0.16, 12), face, U.xf(Vector3(0, y + 0.5, 0))])
				parts.append([U.ball(0.16, 8), Color(1, 1, 1), U.xf(Vector3(-0.22, y + 0.15, -0.5))])
				parts.append([U.ball(0.16, 8), Color(1, 1, 1), U.xf(Vector3(0.22, y + 0.15, -0.5))])
				parts.append([U.ball(0.08, 6), Color(0.08, 0.08, 0.1), U.xf(Vector3(-0.22, y + 0.15, -0.63))])
				parts.append([U.ball(0.08, 6), Color(0.08, 0.08, 0.1), U.xf(Vector3(0.22, y + 0.15, -0.63))])
				parts.append([U.cyl_low(0.0, 0.14, 0.4, 6), face, U.xf(Vector3(0, y - 0.05, -0.68), Vector3(-90, 0, 0))])
				parts.append([U.cyl_low(0.2, 0.2, 0.06, 8), face.darkened(0.3), U.xf(Vector3(0, y - 0.32, -0.55), Vector3(90, 0, 0), Vector3(1.4, 1.0, 0.5))])
			# wings on the top face
			parts.append([U.cyl_low(0.5, 0.5, 0.08, 4), paints[0], U.xf(Vector3(-0.95, 3.1, 0), Vector3(90, 0, 0), Vector3(1.3, 1.0, 0.6))])
			parts.append([U.cyl_low(0.5, 0.5, 0.08, 4), paints[0], U.xf(Vector3(0.95, 3.1, 0), Vector3(90, 0, 0), Vector3(1.3, 1.0, 0.6))])
		elif what == "campfire":
			var stone: Color = Color(0.5, 0.5, 0.53)
			var log_c: Color = Color(0.4, 0.25, 0.12)
			for i in range(8):
				var ang: float = float(i) * TAU / 8.0
				parts.append([U.ball(0.32, 8), stone.darkened(0.1 * float(i % 3)), U.xf(Vector3(cos(ang) * 1.1, 0.12, sin(ang) * 1.1), Vector3.ZERO, Vector3(1.0, 0.7, 1.0))])
			for i in range(4):
				parts.append([U.cyl_low(0.13, 0.13, 1.5, 8), log_c, U.xf(Vector3(0, 0.55, 0), Vector3(55, float(i) * 90.0 + 20.0, 0))])
			parts.append([U.cyl_low(0.0, 0.5, 1.4, 8), Color(1.0, 0.45, 0.1), U.xf(Vector3(0, 0.9, 0)), 1.6])
			parts.append([U.cyl_low(0.0, 0.3, 1.0, 8), Color(1.0, 0.85, 0.3), U.xf(Vector3(0, 0.75, 0)), 2.2])
			# a log to sit on
			parts.append([U.cyl_low(0.3, 0.3, 1.8, 10), log_c.lightened(0.1), U.xf(Vector3(0, 0.3, -2.1), Vector3(0, 0, 90))])
			var glow: OmniLight3D = OmniLight3D.new()
			glow.light_color = Color(1.0, 0.6, 0.25)
			glow.light_energy = 1.6
			glow.omni_range = 9.0
			glow.position = Vector3(0, 1.2, 0)
			thing.add_child(glow)
		elif what == "windmill":
			var wall: Color = Color(0.96, 0.94, 0.88)
			parts = [
				[U.cyl_low(0.8, 1.3, 3.6, 12), wall, U.xf(Vector3(0, 1.8, 0))],
				[U.cyl_low(0.0, 0.95, 1.1, 12), Color(0.8, 0.25, 0.2), U.xf(Vector3(0, 4.15, 0))],
				[U.cyl_low(0.3, 0.3, 0.3, 10), Color(0.45, 0.3, 0.15), U.xf(Vector3(0, 0.55, -1.2)) * U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.9, 1.0)) * U.xf(Vector3.ZERO, Vector3(90, 0, 0))],
				[U.cyl_low(0.22, 0.22, 0.06, 10), Color(0.5, 0.75, 0.95), U.xf(Vector3(0, 2.2, -1.0), Vector3(90, 0, 0))],
				[U.cyl_low(0.09, 0.09, 0.7, 8), Color(0.4, 0.26, 0.14), U.xf(Vector3(0, 3.3, -1.0), Vector3(90, 0, 0))]]
			# the sails turn: they are a piece of their own
			var spin: Node3D = Node3D.new()
			spin.position = Vector3(0, 3.3, -1.35)
			thing.add_child(spin)
			var sails: Array = []
			for i in range(4):
				var turn: float = float(i) * 90.0
				sails.append([U.cyl_low(0.04, 0.04, 2.6, 6), Color(0.4, 0.26, 0.14), U.xf(Vector3.ZERO, Vector3(0, 0, turn)) * U.xf(Vector3(0, 1.3, 0))])
				# a flat board beside the arm: square it up first, then flatten it
				sails.append([U.cyl_low(0.5, 0.5, 1.8, 4), Color(0.98, 0.96, 0.9), U.xf(Vector3.ZERO, Vector3(0, 0, turn)) * U.xf(Vector3(0.4, 1.6, 0)) * U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 0.08)) * U.xf(Vector3.ZERO, Vector3(0, 45, 0))])
			sails.append([U.ball(0.16, 8), Color(0.8, 0.25, 0.2), U.xf(Vector3.ZERO)])
			U.baked(spin, U.merge(sails))
			build_spin = spin
		elif what == "seashell arch":
			var stone: Color = Color(0.9, 0.86, 0.78)
			var pinks: Array = [Color(1.0, 0.7, 0.75), Color(1.0, 0.85, 0.6), Color(0.8, 0.75, 1.0)]
			parts = [
				[U.cyl_low(0.4, 0.5, 2.6, 10), stone, U.xf(Vector3(-1.6, 1.3, 0))],
				[U.cyl_low(0.4, 0.5, 2.6, 10), stone, U.xf(Vector3(1.6, 1.3, 0))],
				[U.ball(0.55, 10), pinks[0], _xs(Vector3(-1.6, 0.3, -0.45), Vector3(1.0, 0.6, 0.6))],
				[U.ball(0.55, 10), pinks[2], _xs(Vector3(1.6, 0.3, -0.45), Vector3(1.0, 0.6, 0.6))]]
			for i in range(9):
				var a: float = PI * float(i) / 8.0
				parts.append([U.ball(0.5, 10), pinks[i % 3], _xs(Vector3(cos(a) * 1.6, 2.6 + sin(a) * 1.3, 0), Vector3(1.0, 1.0, 0.7))])
			parts.append([U.ball(0.3, 10), Color(1, 1, 1), U.xf(Vector3(0, 4.45, 0)), 0.6])
		elif what == "lantern tree":
			var wood: Color = Color(0.35, 0.24, 0.14)
			var papers: Array = [Color(1.0, 0.75, 0.3), Color(0.5, 1.0, 0.6), Color(1.0, 0.5, 0.6)]
			parts = [
				[U.cyl_low(0.14, 0.2, 4.2, 8), wood, U.xf(Vector3(0, 2.1, 0))],
				[U.ball(0.3, 8), wood.lightened(0.1), _xs(Vector3(0, 0.1, 0), Vector3(1.6, 0.5, 1.6))]]
			for i in range(3):
				var a: float = float(i) * TAU / 3.0 + 0.6
				var h: float = 3.9 - float(i) * 0.75
				var out: Vector3 = Vector3(cos(a), 0, sin(a))
				parts.append([U.cyl_low(0.05, 0.05, 1.2, 6), wood, U.xf(Vector3(0, h, 0), Vector3(0, -rad_to_deg(a), 0)) * U.xf(Vector3(0.6, 0, 0), Vector3(0, 0, 90))])
				parts.append([U.cyl_low(0.015, 0.015, 0.35, 4), wood, U.xf(out * 1.15 + Vector3(0, h - 0.18, 0))])
				parts.append([U.ball(0.32, 10), papers[i], _xs(out * 1.15 + Vector3(0, h - 0.68, 0), Vector3(1.0, 1.15, 1.0)), 1.6])
				parts.append([U.cyl_low(0.15, 0.15, 0.08, 8), wood, U.xf(out * 1.15 + Vector3(0, h - 0.32, 0))])
			var lamp: OmniLight3D = OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.8, 0.5)
			lamp.light_energy = 1.4
			lamp.omni_range = 9.0
			lamp.position = Vector3(0, 3.0, 0)
			thing.add_child(lamp)
		elif what == "lightning rod":
			var copper: Color = Color(0.85, 0.5, 0.25)
			var rock2: Color = Color(0.4, 0.4, 0.45)
			parts = [
				[U.cyl_low(0.9, 1.1, 0.6, 8), rock2, U.xf(Vector3(0, 0.3, 0))],
				[U.cyl_low(0.07, 0.12, 5.0, 8), copper, U.xf(Vector3(0, 3.1, 0))],
				[U.ball(0.28, 10), Color(1.0, 0.9, 0.4), U.xf(Vector3(0, 5.7, 0)), 1.2]]
			for i in range(3):
				parts.append([_ring(0.4 - float(i) * 0.08, 0.58 - float(i) * 0.08), copper.lightened(0.1), U.xf(Vector3(0, 1.6 + float(i) * 1.2, 0))])
				parts.append([U.cyl_low(0.03, 0.03, 1.0 - float(i) * 0.16, 5), copper.darkened(0.3), U.xf(Vector3(0, 1.6 + float(i) * 1.2, 0), Vector3(0, 0, 90))])
			for i in range(4):
				var a: float = float(i) * TAU / 4.0
				parts.append([U.cyl_low(0.0, 0.05, 0.6, 5), Color(1.0, 1.0, 0.7), U.xf(Vector3(cos(a) * 0.4, 5.9, sin(a) * 0.4), Vector3(sin(a) * 50.0, 0, -cos(a) * 50.0)), 2.0])
		elif what == "anchor monument":
			var iron: Color = Color(0.42, 0.36, 0.33)
			var base: Color = Color(0.5, 0.5, 0.54)
			parts = [
				[U.cyl_low(1.3, 1.5, 0.5, 8), base, U.xf(Vector3(0, 0.25, 0))],
				[U.cyl_low(0.16, 0.2, 3.4, 8), iron, U.xf(Vector3(0, 2.3, 0))],
				[U.cyl_low(0.1, 0.1, 1.6, 8), iron, U.xf(Vector3(0, 3.5, 0), Vector3(0, 0, 90))],
				[U.ball(0.14, 6), iron, U.xf(Vector3(-0.8, 3.5, 0))],
				[U.ball(0.14, 6), iron, U.xf(Vector3(0.8, 3.5, 0))],
				[_ring(0.2, 0.36), iron, U.xf(Vector3(0, 4.25, 0), Vector3(90, 0, 0))],
				[U.cyl_low(0.15, 0.15, 1.3, 8), iron, U.xf(Vector3(-0.55, 0.95, 0), Vector3(0, 0, 55))],
				[U.cyl_low(0.15, 0.15, 1.3, 8), iron, U.xf(Vector3(0.55, 0.95, 0), Vector3(0, 0, -55))],
				[U.cyl_low(0.0, 0.3, 0.6, 6), iron, U.xf(Vector3(-1.15, 1.55, 0), Vector3(0, 0, 20))],
				[U.cyl_low(0.0, 0.3, 0.6, 6), iron, U.xf(Vector3(1.15, 1.55, 0), Vector3(0, 0, -20))],
				[U.ball(0.14, 6), Color(0.3, 0.75, 0.6), U.xf(Vector3(0.1, 1.9, -0.18))],
				[U.ball(0.1, 6), Color(0.3, 0.75, 0.6), U.xf(Vector3(-0.08, 2.9, -0.16))]]
		elif what == "telescope":
			var brass: Color = Color(0.9, 0.75, 0.3)
			var dark2: Color = Color(0.2, 0.22, 0.35)
			parts = [
				[U.cyl_low(0.3, 0.3, 0.3, 10), brass, U.xf(Vector3(0, 1.9, 0))],
				[U.cyl_low(0.36, 0.44, 3.0, 12), dark2, U.xf(Vector3(0, 2.6, -0.5), Vector3(-50, 0, 0))],
				[U.cyl_low(0.47, 0.47, 0.25, 12), brass, U.xf(Vector3(0, 3.5, -1.57), Vector3(-50, 0, 0))],
				[U.cyl_low(0.38, 0.38, 0.25, 12), brass, U.xf(Vector3(0, 1.75, 0.5), Vector3(-50, 0, 0))],
				[U.cyl_low(0.4, 0.4, 0.06, 12), Color(0.5, 0.8, 1.0), U.xf(Vector3(0, 3.6, -1.69), Vector3(-50, 0, 0)), 1.0],
				[U.ball(0.12, 6), Color(1.0, 1.0, 0.7), U.xf(Vector3(0.5, 4.6, -2.3)), 2.0]]
			for i in range(3):
				var a: float = float(i) * TAU / 3.0 + 0.5
				parts.append([U.cyl_low(0.06, 0.06, 2.2, 6), Color(0.4, 0.26, 0.14), U.xf(Vector3(cos(a) * 0.55, 0.95, sin(a) * 0.55), Vector3(sin(a) * -30.0, 0, cos(a) * 30.0))])
		elif what == "dragon statue":
			var rock: Color = Color(0.45, 0.43, 0.46)
			var eye: Color = Color(1.0, 0.25, 0.15)
			parts = [
				[U.cyl_low(1.4, 1.6, 0.7, 8), rock.darkened(0.15), U.xf(Vector3(0, 0.35, 0))],
				[U.ball(0.95, 12), rock, _xs(Vector3(0, 1.5, 0.2), Vector3(1.0, 1.0, 1.25))],
				[U.cyl_low(0.38, 0.55, 1.7, 10), rock, U.xf(Vector3(0, 2.6, -0.5), Vector3(-25, 0, 0))],
				[U.ball(0.5, 10), rock, _xs(Vector3(0, 3.5, -1.0), Vector3(0.9, 0.8, 1.4))],
				[U.cyl_low(0.2, 0.3, 0.6, 8), rock, U.xf(Vector3(0, 3.4, -1.7), Vector3(-90, 0, 0))],
				[U.ball(0.1, 6), eye, U.xf(Vector3(-0.3, 3.65, -1.3)), 2.0],
				[U.ball(0.1, 6), eye, U.xf(Vector3(0.3, 3.65, -1.3)), 2.0],
				[U.cyl_low(0.0, 0.12, 0.7, 6), rock.lightened(0.2), U.xf(Vector3(-0.25, 4.1, -0.7), Vector3(35, 0, 12))],
				[U.cyl_low(0.0, 0.12, 0.7, 6), rock.lightened(0.2), U.xf(Vector3(0.25, 4.1, -0.7), Vector3(35, 0, -12))],
				[U.cyl_low(0.1, 0.4, 2.2, 8), rock, U.xf(Vector3(0, 1.1, 1.7), Vector3(65, 0, 0))],
				[U.cyl_low(0.0, 0.25, 0.5, 4), rock.lightened(0.2), U.xf(Vector3(0, 1.75, 2.75), Vector3(65, 0, 0))],
				[U.cyl_low(0.2, 0.26, 0.9, 8), rock, U.xf(Vector3(-0.6, 0.95, -0.4))],
				[U.cyl_low(0.2, 0.26, 0.9, 8), rock, U.xf(Vector3(0.6, 0.95, -0.4))]]
			for side_x in [-1.0, 1.0]:
				# a wing: a flat kite shape standing up from each shoulder
				parts.append([U.cyl_low(1.0, 1.0, 0.1, 4), rock.lightened(0.1), U.xf(Vector3(side_x * 1.35, 2.7, 0.4), Vector3(0, 0, side_x * -35.0)) * U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(0.75, 1.3, 1.0)) * U.xf(Vector3.ZERO, Vector3(90, 0, 0))])
			for i in range(4):
				parts.append([U.cyl_low(0.0, 0.14, 0.35, 4), rock.lightened(0.2), U.xf(Vector3(0, 2.45 - float(i) * 0.1, 0.1 + float(i) * 0.38))])
		elif what == "pumpkin tower":
			# three grinning pumpkins stacked up on a hay bale, the top one in a witch's hat; faces to the front (-z)
			var squash: Color = Color(0.95, 0.5, 0.1)
			var shine: Color = Color(1.0, 0.85, 0.3)
			var hat: Color = Color(0.25, 0.18, 0.35)
			parts = [[U.cyl_low(1.25, 1.3, 0.5, 12), Color(0.85, 0.7, 0.3), U.xf(Vector3(0, 0.25, 0))],
				[U.cyl_low(1.31, 1.33, 0.07, 12), Color(0.55, 0.38, 0.2), U.xf(Vector3(0, 0.14, 0))],
				[U.cyl_low(1.29, 1.31, 0.07, 12), Color(0.55, 0.38, 0.2), U.xf(Vector3(0, 0.36, 0))]]
			var floor_y: float = 0.5
			for level in range(3):
				var r: float = [1.0, 0.75, 0.55][level]
				var mid: Vector3 = Vector3(0, floor_y + r * 0.74, 0)
				for slice in range(4):
					parts.append([U.ball(r, 10), squash if slice % 2 == 0 else squash.darkened(0.1), U.xf(mid, Vector3(0, float(slice) * 45.0, 0), Vector3(1.0, 0.8, 0.66))])
				for side_x in [-1.0, 1.0]:
					parts.append([U.cyl_low(0.0, r * 0.2, r * 0.27, 3), shine, U.xf(mid + Vector3(side_x * r * 0.34, r * 0.25, -r * 0.88), Vector3(0, 0, -15.0 * side_x)), 1.3])
				for tooth in range(7):
					var along: float = (float(tooth) - 3.0) * 0.11 * r
					parts.append([U.ball(r * 0.085, 6), shine, U.xf(mid + Vector3(along, -r * 0.3 + absf(along) * 0.35, -r * 0.93 + absf(along) * 0.12)), 1.3])
				floor_y += r * 1.36
			parts.append([U.cyl_low(0.8, 0.8, 0.06, 14), hat, U.xf(Vector3(0.1, floor_y - 0.02, 0), Vector3(0, 0, 6))])
			parts.append([U.cyl_low(0.0, 0.42, 1.0, 10), hat, U.xf(Vector3(0.05, floor_y + 0.5, 0), Vector3(0, 0, 6))])
			parts.append([U.cyl_low(0.44, 0.44, 0.12, 10), Color(0.95, 0.5, 0.1), U.xf(Vector3(0.095, floor_y + 0.08, 0), Vector3(0, 0, 6))])
		elif what == "dinosaur skeleton":
			# a museum skeleton on a stone slab: skull to the front (-z), tail behind
			var old: Color = Color(0.95, 0.92, 0.82)
			var slab: Color = Color(0.5, 0.45, 0.4)
			parts = [
				[U.cyl_low(1.9, 2.1, 0.4, 10), slab, _xs(Vector3(0, 0.2, 0.3), Vector3(0.8, 1.0, 1.5))],
				[U.cyl_low(0.12, 0.16, 3.4, 8), old, U.xf(Vector3(0, 2.75, 0.3), Vector3(-78, 0, 0))],
				[U.cyl_low(0.1, 0.13, 1.3, 8), old, U.xf(Vector3(0, 3.55, -1.65), Vector3(-40, 0, 0))],
				[U.ball(0.5, 10), old, _xs(Vector3(0, 4.15, -2.35), Vector3(0.8, 0.75, 1.25))],
				[U.ball(0.36, 8), old, _xs(Vector3(0, 4.05, -2.95), Vector3(0.75, 0.6, 1.1))],
				[U.ball(0.3, 8), old, _xs(Vector3(0, 3.7, -2.6), Vector3(0.7, 0.45, 1.5))],
				[U.ball(0.1, 6), Color(0.15, 0.13, 0.12), U.xf(Vector3(-0.33, 4.2, -2.55))],
				[U.ball(0.1, 6), Color(0.15, 0.13, 0.12), U.xf(Vector3(0.33, 4.2, -2.55))],
				[U.cyl_low(0.03, 0.1, 2.3, 8), old, U.xf(Vector3(0, 2.0, 2.9), Vector3(118, 0, 0))]]
			for side_x in [-1.0, 1.0]:
				parts.append([U.cyl_low(0.11, 0.14, 1.3, 8), old, U.xf(Vector3(side_x * 0.55, 2.0, 0.725), Vector3(26.6, 0, 0))])
				parts.append([U.cyl_low(0.11, 0.09, 1.1, 8), old, U.xf(Vector3(side_x * 0.55, 0.975, 0.675), Vector3(-25.3, 0, 0))])
				parts.append([U.ball(0.2, 8), old, _xs(Vector3(side_x * 0.55, 0.48, 0.58), Vector3(1.0, 0.5, 1.8))])
				parts.append([U.ball(0.17, 8), old, U.xf(Vector3(side_x * 0.55, 1.45, 0.45))])
				parts.append([U.cyl_low(0.04, 0.06, 0.6, 6), old, U.xf(Vector3(side_x * 0.4, 2.75, -1.05), Vector3(40, 0, 0))])
				for i in range(4):
					# ribs: two pieces each, out and then down and in
					var rz: float = -0.6 + float(i) * 0.42
					var ry: float = 2.92 - float(i) * 0.09
					parts.append([U.cyl_low(0.045, 0.055, 0.6, 6), old, U.xf(Vector3(side_x * 0.27, ry - 0.1, rz), Vector3(0, 0, side_x * 62.0))])
					parts.append([U.cyl_low(0.04, 0.045, 0.7, 6), old, U.xf(Vector3(side_x * 0.5, ry - 0.56, rz), Vector3(0, 0, side_x * -10.0))])
					parts.append([U.cyl_low(0.02, 0.04, 0.5, 6), old, U.xf(Vector3(side_x * 0.3, ry - 1.05, rz), Vector3(0, 0, side_x * -48.0))])
				for i in range(4):
					# teeth hang from the upper jaw, along both sides of the snout
					parts.append([U.cyl_low(0.0, 0.07, 0.22, 5), old, U.xf(Vector3(side_x * 0.2, 3.8, -2.72 - float(i) * 0.15), Vector3(180, 0, 0))])
			# turned side-on, so the long shape shows from the landing
			for row in parts:
				row[2] = U.xf(Vector3.ZERO, Vector3(0, 90, 0)) * row[2]
		else:
			# the toy rocket, standing on its three blocks
			var red: Color = Color(0.9, 0.2, 0.2)
			var white: Color = Color(0.97, 0.97, 1.0)
			parts = [
				[U.cyl_low(0.62, 0.62, 0.88, 4), red, U.xf(Vector3(-0.75, 0.44, 0.4), Vector3(0, 45, 0))],
				[U.cyl_low(0.62, 0.62, 0.88, 4), Color(0.2, 0.5, 0.95), U.xf(Vector3(0.75, 0.44, 0.4), Vector3(0, 45, 0))],
				[U.cyl_low(0.62, 0.62, 0.88, 4), Color(1.0, 0.8, 0.15), U.xf(Vector3(0, 0.44, -0.6), Vector3(0, 45, 0))],
				[U.cyl_low(0.6, 0.7, 2.4, 14), white, U.xf(Vector3(0, 2.3, 0))],
				[U.cyl_low(0.61, 0.63, 0.35, 14), red, U.xf(Vector3(0, 2.9, 0))],
				[U.cyl_low(0.0, 0.6, 1.1, 14), red, U.xf(Vector3(0, 4.05, 0))],
				[U.ball(0.3, 10), Color(0.3, 0.7, 1.0), U.xf(Vector3(0, 2.3, -0.56), Vector3.ZERO, Vector3(1.0, 1.0, 0.4))],
				[U.cyl_low(0.35, 0.35, 0.06, 12), Color(1.0, 0.8, 0.15), U.xf(Vector3(0, 2.3, -0.6), Vector3(90, 0, 0))],
				[U.cyl_low(0.3, 0.5, 0.3, 12), Color(0.3, 0.3, 0.35), U.xf(Vector3(0, 1.0, 0))]]
			for i in range(3):
				var fa: float = float(i) * TAU / 3.0 + 0.5
				parts.append([U.cyl_low(0.1, 0.5, 1.1, 4), red, U.xf(Vector3(cos(fa) * 0.85, 1.5, sin(fa) * 0.85), Vector3(0, -rad_to_deg(fa) + 45.0, 0), Vector3(1.0, 1.0, 0.25))])
		if what == "toy rocket":
			# the rocket itself is a piece of its own, so it can lift off from its blocks
			var fly: Node3D = Node3D.new()
			thing.add_child(fly)
			U.baked(fly, U.merge(parts.slice(3)))
			parts = parts.slice(0, 3)
			build_fly = fly
			fly_time = -1.0
		if what == "campfire":
			build_fire = thing
		if what == "telescope":
			build_scope = thing
		if what == "seashell arch":
			build_arch = thing
		if what == "dragon statue":
			build_dragon = thing
		U.baked(thing, U.merge(parts))


# A proper gold coin: a disc with a raised rim and a star stamped on both faces.
var _coin_meshes: Dictionary = {}
func _coin_mesh(r: float) -> ArrayMesh:
	if _coin_meshes.has(r):
		return _coin_meshes[r]
	var gold_face: Color = Color(1.0, 0.8, 0.18)
	var rim: Color = Color(1.0, 0.9, 0.45)
	var stamp: Color = Color(0.9, 0.48, 0.05)
	var parts: Array = [
		[U.cyl_low(r * 0.94, r * 0.94, r * 0.16, 20), gold_face, U.xf(Vector3.ZERO, Vector3(90, 0, 0)), 0.7],
		[_ring(r * 0.8, r * 1.02), rim, U.xf(Vector3.ZERO, Vector3(90, 0, 0)) * U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.25, 1.0)), 0.8],
		[U.ball(1.0, 8), stamp, U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(r * 0.32, r * 0.32, r * 0.15)), 0.15]]
	for point in range(5):
		var lean: float = float(point) * 72.0
		var out: Vector3 = Vector3(-sin(deg_to_rad(lean)), cos(deg_to_rad(lean)), 0.0)
		parts.append([U.cyl_low(0.0, r * 0.2, r * 0.5, 4), stamp, U.xf(out * r * 0.46) * U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 0.75)) * U.xf(Vector3.ZERO, Vector3(0, 0, lean)), 0.15])
	var m: ArrayMesh = U.merge(parts)
	_coin_meshes[r] = m
	return m


func _ring(inner: float, outer: float) -> TorusMesh:
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	ring.rings = 16
	ring.ring_segments = 8
	return ring


func _a(word: String) -> String:
	return ("an " if word.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + word


# A captain who has played before hears once about what is new since last time.
const NEWS_ID: int = 518
const NEWS: Array = [
	"NEW: every island has something to BUILD. Look for three pieces under pillars of light.",
	"NEW: built things do things. Try the toy rocket, the campfire and the telescope at night!",
	"NEW: stand still near crabs and other animals to make friends. Befriend every kind!",
	"NEW: HAZARD CHESTS hide behind thorns, rocks, fire, water, sparks, mud and bones. Each needs the right deckhand!",
	"NEW: one animal a day wears a GOLDEN STAR. And the fame board on Pup's Cove counts Max's fame stars!",
	"NEW ISLAND: FOSSIL DUNES has appeared on the chart of the Far Sea. Giant bones, and Old Thunderjaw guards the great skull!",
	"NEW near Fossil Dunes: LONGNECK the sea dinosaur brings a pearl a day to a ship that sails beside him. And baby dinosaurs want to be friends!",
	"NEW on Fossil Dunes: PTEROSAURS drop Max a shiny stone once a day, and five DINOSAUR EGGS hide in new places every day!",
	"NEW on Starfall Atoll: five FALLEN STARS land in new places every day. Biscuit can sniff them out. Find all five for fireworks!",
	"NEW ISLAND: PUMPKIN HOLLOW has appeared at the south edge of the Far Sea. The PUMPKIN KING guards a crown there, and bats flit over grinning lanterns!",
	"NEW on Pumpkin Hollow: BLACK CATS want to be friends, five LOST SWEETS hide in new places every day, and the fat pumpkins are BOUNCY!",
	"NEW: Max can WADE out into the shallows! Every island hides a PEARL CLAM in the water, in a new place each day.",
	"NEW: every island hides one SUNKEN CHEST far out in its shallows. And at night the sea glows where you wade!",
	"NEW: BABY SEA TURTLES hatch on warm beaches once a day. Walk beside them so they dare to crawl to the sea!"]


func _show_news() -> void:
	if int(deeds.get("news", 0)) >= NEWS_ID:
		return
	var seen: int = int(deeds.get("news", 0))
	var first: int = NEWS.size() - 1 if seen >= 402 else (NEWS.size() - 2 if seen >= 390 else (NEWS.size() - 3 if seen >= 384 else (NEWS.size() - 4 if seen >= 357 else (NEWS.size() - 5 if seen >= 343 else (NEWS.size() - 6 if seen >= 325 else (NEWS.size() - 7 if seen >= 267 else (NEWS.size() - 8 if seen >= 248 else (NEWS.size() - 9 if seen >= 244 else 0))))))))  # seen the older lines already
	first = NEWS.size() - 1 if seen >= 487 else maxi(0, first - 1)  # one line was added after 487
	first = NEWS.size() - 1 if seen >= 510 else maxi(0, first - 1)  # and one more after 510
	deeds["news"] = NEWS_ID
	if total_found() < 3 and not _arg("--news"):
		return  # a brand new captain is still learning the ropes
	print("NEWS shown ", NEWS.size())
	for i in range(first, NEWS.size()):
		await get_tree().create_timer(3.0 if i == first else 7.5).timeout
		# wait for a quiet moment, so no other message pushes the news away unread
		var waited: float = 0.0
		while waited < 40.0 and (hud.message_timer > 0.0 or boss_near > 0.0):
			await get_tree().create_timer(0.5).timeout
			waited += 0.5
		if mode != "island":
			return
		hud.message_hold(str(NEWS[i]), 7.5, 6.5)
		print("NEWS line ", i + 1)


# The day's tally, shown as night falls: what Max has done since morning.
func _day_marks() -> void:
	if day_found0 < 0:
		day_found0 = total_found()
		day_defeated0 = defeated_total
		day_friends0 = int(deeds.get("friends", 0))


func _day_report() -> String:
	_day_marks()
	var bits: PackedStringArray = PackedStringArray()
	var got: int = total_found() - day_found0
	var beat: int = defeated_total - day_defeated0
	var pals: int = int(deeds.get("friends", 0)) - day_friends0
	if got > 0:
		bits.append(str(got) + (" treasure" if got == 1 else " treasures") + " aboard")
	if beat > 0:
		bits.append(str(beat) + (" creature" if beat == 1 else " creatures") + " beaten")
	if pals > 0:
		bits.append(str(pals) + (" animal friend" if pals == 1 else " animal friends") + " made")
	if bits.size() == 0:
		return ""
	return "Day " + str(day_number) + " so far:  " + ",  ".join(bits) + ".  Well done, Captain!"


# What to say when night falls or morning comes: it names the creatures of this island that
# sleep by night or by day, so Fossil Dunes does not talk about crabs it does not have.
func _daybreak_text() -> String:
	var day_kinds: PackedStringArray = PackedStringArray()
	var night_kinds: PackedStringArray = PackedStringArray()
	var now_night: bool = is_night
	for node in get_tree().get_nodes_in_group("targetable"):
		if not is_instance_valid(node) or not node.has_method("is_awake") or not node.has_method("display_name") or not node.alive:
			continue
		is_night = false
		var by_day: bool = node.is_awake()
		is_night = true
		var by_night: bool = node.is_awake()
		var plural: String = str(node.display_name()) + "s"
		if plural == "Marsh Wisps" and island_id != "marsh":
			plural = "Wisps"
		if by_day and not by_night and not day_kinds.has(plural):
			day_kinds.append(plural)
		if by_night and not by_day and not night_kinds.has(plural):
			night_kinds.append(plural)
	is_night = now_night
	var sleepy: String = " and ".join(day_kinds)
	var nightly: String = " and ".join(night_kinds)
	if is_night:
		if sleepy != "" and nightly != "":
			return "Night falls. " + sleepy + " doze off and " + nightly + " wake up."
		if nightly != "":
			return "Night falls. " + nightly + " wake up!"
		if sleepy != "":
			return "Night falls. " + sleepy + " doze off."
		return "Night falls. The stars come out."
	# a seasoned captain is reminded of what is fresh every morning
	var fresh: String = ""
	if total_found() >= 10:
		fresh = "  New today: a golden star animal" + (", fallen stars on Starfall Atoll" if found.has("starfall") or island_id == "starfall" else "") + (", dinosaur eggs on Fossil Dunes" if far_ready() else "") + " and a keeper's wish."
	if sleepy != "" and nightly != "":
		return "Morning! " + nightly + " go to sleep and " + sleepy + " are awake again." + fresh
	if nightly != "":
		return "Morning! " + nightly + " go to sleep." + fresh
	if sleepy != "":
		return "Morning! " + sleepy + " are awake again." + fresh
	return "Morning! A new day begins." + fresh


# ---------------------------------------------------------------- hazard chests
# A bonus chest behind something only one kind of deckhand can deal with:
# island: [what blocks it, which deckhand (place in the crew, from 0), who that is, what they do]
const HAZARDS: Dictionary = {
	"jungle": ["thorn hedge", 1, "TOUGH deckhand (purple coat)", "pushes straight through the thorns"],
	"frost": ["rock pile", 2, "STRONG deckhand (green coat)", "heaves the rocks aside"],
	"ember": ["ring of fire", 4, "BRAVE deckhand (red coat)", "stamps the flames out"],
	"shoals": ["deep rock pool", 5, "SWIMMER (blue coat)", "dives in and hauls the chest up"],
	"thunder": ["crackling spark fence", 0, "SWIFT deckhand (teal coat)", "darts between the sparks"],
	"marsh": ["sticky mud bog", 3, "LUCKY deckhand (yellow coat)", "finds the one dry path across the mud"],
	"dino": ["cage of giant ribs", 2, "STRONG deckhand (green coat)", "bends the giant ribs apart"],
	"spooky": ["giant spider web", 0, "SWIFT deckhand (teal coat)", "slips through the sticky web"]}
var hazard: Node3D = null
var hazard_hint: float = 0.0
var hazard_hero = null
var hazard_run: float = 0.0
var hazard_there: float = 0.0
var hazard_age: float = 0.0
var floats_shown: int = 0
var arg_list: PackedStringArray = PackedStringArray()
var arg_read: bool = false


# Is this test switch on the command line? Read once: some of these checks run every frame.
func _arg(flag: String) -> bool:
	if not arg_read:
		arg_read = true
		arg_list = OS.get_cmdline_user_args()
	return arg_list.has(flag)


func hazards_done() -> int:
	var n: int = 0
	for k in HAZARDS:
		if deeds.has("hazard_" + str(k)):
			n += 1
	return n


func _place_hazard() -> void:
	hazard = null
	hazard_hint = 0.0
	hazard_age = 0.0
	if hazard_hero != null and is_instance_valid(hazard_hero):
		hazard_hero.hero_dest = Vector3.INF
	hazard_hero = null
	if island == null or not HAZARDS.has(island_id) or deeds.has("hazard_" + island_id):
		return
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = hash("hazard " + island_id)
	var spot: Vector3 = Vector3.ZERO
	var good: bool = false
	for i in range(120):
		var angle: float = pick.randf_range(0.0, TAU)
		var dist: float = pick.randf_range(0.3, 0.7) * island_radius
		spot = Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		if island._is_free(spot, 3.2) and island._plain_ground(spot) and spot.distance_to(spawn_pos) > 16.0:
			good = true
			break
	if _arg("--hazard"):
		# test hook: the chest sits a few steps inland from the landing
		spot = spawn_pos - Vector3(spawn_pos.x, 0, spawn_pos.z).normalized() * 8.0
		spot.y = 0.0
		good = true
	if not good:
		return
	island.reserved.append([spot, 3.0])
	hazard = Node3D.new()
	hazard.position = spot
	island.add_child(hazard)
	hazard.add_to_group("shard")  # shows on the round map
	var wood: Color = Color(0.5, 0.32, 0.16)
	var gold_c: Color = Color(1.0, 0.82, 0.25)
	var what: String = str(HAZARDS[island_id][0])
	var parts: Array = [
		[U.cyl_low(0.62, 0.62, 0.5, 4), wood, U.xf(Vector3(0, 0.25, 0), Vector3(0, 45, 0), Vector3(1.0, 1.0, 0.7))],
		[U.cyl_low(0.45, 0.45, 0.9, 10), wood.lightened(0.1), U.xf(Vector3(0, 0.5, 0), Vector3(0, 0, 90), Vector3(0.62, 0.95, 0.68))],
		[U.cyl_low(0.47, 0.47, 0.12, 10), gold_c, U.xf(Vector3(0, 0.5, 0), Vector3(0, 0, 90), Vector3(0.62, 0.95, 0.68))],
		[U.ball(0.09, 8), gold_c, U.xf(Vector3(0, 0.45, -0.32))]]
	if what == "thorn hedge":
		for k in range(12):
			var ta: float = float(k) * TAU / 12.0
			var at: Vector3 = Vector3(cos(ta), 0, sin(ta)) * 1.9
			parts.append([U.ball(1.0, 8), Color(0.16, 0.42, 0.18), U.xf(at + Vector3(0, 0.55, 0), Vector3.ZERO, Vector3(0.6, 0.6, 0.6))])
			for t in range(3):
				var sa: float = ta + float(t) * 2.1
				parts.append([U.cyl_low(0.0, 0.1, 0.75, 5), Color(0.62, 0.5, 0.3), U.xf(at + Vector3(cos(sa) * 0.45, 0.75 + float(t) * 0.12, sin(sa) * 0.45), Vector3(60.0 * cos(sa), 0, -60.0 * sin(sa)))])
	elif what == "rock pile":
		for k in range(9):
			var ra: float = float(k) * TAU / 9.0
			var grey: Color = Color(0.55, 0.57, 0.62).darkened(0.12 * float(k % 3))
			parts.append([U.ball(1.0, 7), grey, U.xf(Vector3(cos(ra), 0, sin(ra)) * 1.7 + Vector3(0, 0.45, 0), Vector3(0, float(k) * 40.0, 0), Vector3(0.75, 0.6 + 0.12 * float(k % 2), 0.7))])
		for k in range(4):
			var rb: float = float(k) * TAU / 4.0 + 0.5
			parts.append([U.ball(1.0, 7), Color(0.6, 0.62, 0.66), U.xf(Vector3(cos(rb), 0, sin(rb)) * 1.3 + Vector3(0, 1.15, 0), Vector3.ZERO, Vector3(0.55, 0.45, 0.55))])
	elif what == "ring of fire":
		for k in range(12):
			var fa: float = float(k) * TAU / 12.0
			var fat: Vector3 = Vector3(cos(fa), 0, sin(fa)) * 1.9
			parts.append([U.cyl_low(0.0, 0.34, 1.2 + 0.25 * float(k % 2), 6), Color(1.0, 0.45, 0.1), U.xf(fat + Vector3(0, 0.6, 0)), 1.6])
			parts.append([U.cyl_low(0.0, 0.18, 0.7, 6), Color(1.0, 0.85, 0.3), U.xf(fat + Vector3(0, 0.38, 0)), 2.0])
		var glow: OmniLight3D = OmniLight3D.new()
		glow.light_color = Color(1.0, 0.55, 0.2)
		glow.omni_range = 9.0
		glow.light_energy = 2.0
		glow.position = Vector3(0, 1.4, 0)
		hazard.add_child(glow)
	elif what == "crackling spark fence":
		for k in range(8):
			var za: float = float(k) * TAU / 8.0
			var zat: Vector3 = Vector3(cos(za), 0, sin(za)) * 1.9
			parts.append([U.cyl_low(0.09, 0.13, 1.7, 6), Color(0.45, 0.47, 0.52), U.xf(zat + Vector3(0, 0.85, 0))])
			parts.append([U.ball(0.2, 8), Color(1.0, 0.95, 0.4), U.xf(zat + Vector3(0, 1.8, 0)), 2.5])
			# a zigzag of sparks to the next post
			for z in range(1, 16):
				var zt: float = float(z) / 16.0
				var mid: Vector3 = Vector3(cos(za + TAU / 8.0 * zt), 0, sin(za + TAU / 8.0 * zt)) * 1.9
				var wave: float = absf(fmod(zt * 4.0, 2.0) - 1.0) * 0.7 - 0.35  # sharp zigzag
				parts.append([U.ball(0.075, 5), Color(0.7, 0.9, 1.0), U.xf(mid + Vector3(0, 1.4 + wave, 0)), 3.0])
		var zap: OmniLight3D = OmniLight3D.new()
		zap.light_color = Color(0.75, 0.9, 1.0)
		zap.omni_range = 8.0
		zap.light_energy = 1.6
		zap.position = Vector3(0, 1.6, 0)
		hazard.add_child(zap)
	elif what == "cage of giant ribs":
		# ten old ribs stand round the chest and lean in over it
		var rib: Color = Color(0.95, 0.92, 0.82)
		for k in range(10):
			var ga: float = float(k) * TAU / 10.0
			var out: Vector3 = Vector3(cos(ga), 0, sin(ga))
			parts.append([U.cyl_low(0.1, 0.14, 1.3, 6), rib, U.xf(out * 1.9 + Vector3(0, 0.6, 0))])
			parts.append([U.ball(0.13, 6), rib, U.xf(out * 1.9 + Vector3(0, 1.25, 0))])
			parts.append([U.cyl_low(0.03, 0.1, 1.3, 6), rib, U.xf(out * 1.44 + Vector3(0, 1.7, 0), Vector3(0, -rad_to_deg(ga), 0)) * U.xf(Vector3.ZERO, Vector3(0, 0, 45))])
			parts.append([U.ball(0.2, 6), rib.darkened(0.12), U.xf(out * 1.9 + Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(1.0, 0.5, 1.0))])
	elif what == "giant spider web":
		# a tent of web over the chest: eight strands up to a point, two rings round them, and a friendly spider on top
		var silk: Color = Color(0.93, 0.93, 0.97)
		for k in range(8):
			var wa: float = float(k) * TAU / 8.0
			var w_out: Vector3 = Vector3(cos(wa), 0, sin(wa))
			parts.append([U.cyl_low(0.035, 0.035, 3.1, 5), silk, U.xf(w_out * 1.1 + Vector3(0, 1.1, 0), Vector3(0, -rad_to_deg(wa), 0)) * U.xf(Vector3.ZERO, Vector3(0, 0, 45))])
			parts.append([U.ball(0.09, 6), silk, U.xf(w_out * 2.2 + Vector3(0, 0.04, 0))])
		parts.append([_ring(1.47, 1.54), silk, U.xf(Vector3(0, 0.7, 0))])
		parts.append([_ring(0.77, 0.84), silk, U.xf(Vector3(0, 1.4, 0))])
		var spider: Color = Color(0.16, 0.13, 0.2)
		parts.append([U.ball(0.36, 10), spider, U.xf(Vector3(0, 2.45, 0))])
		# big friendly eyes all the way round, so the spider looks at Max from any side
		for look in range(4):
			var la: float = float(look) * TAU / 4.0
			var l_out: Vector3 = Vector3(cos(la), 0, sin(la))
			var l_side: Vector3 = Vector3(-l_out.z, 0, l_out.x)
			for eye_side in [-1.0, 1.0]:
				parts.append([U.ball(0.1, 8), Color(1.0, 1.0, 0.96), U.xf(Vector3(0, 2.55, 0) + l_out * 0.3 + l_side * 0.12 * eye_side)])
				parts.append([U.ball(0.05, 6), Color(0.05, 0.05, 0.08), U.xf(Vector3(0, 2.55, 0) + l_out * 0.38 + l_side * 0.12 * eye_side)])
		for leg in range(8):
			var leg_a: float = float(leg) * TAU / 8.0 + 0.39
			var leg_out: Vector3 = Vector3(cos(leg_a), 0, sin(leg_a))
			parts.append([U.cyl_low(0.03, 0.035, 0.6, 4), spider, U.xf(leg_out * 0.5 + Vector3(0, 2.3, 0), Vector3(0, -rad_to_deg(leg_a), 0)) * U.xf(Vector3.ZERO, Vector3(0, 0, -60))])
	elif what == "sticky mud bog":
		parts.append([U.cyl_low(2.5, 3.6, 1.0, 20), Color(0.33, 0.22, 0.12), U.xf(Vector3(0, 0.0, 0))])
		parts.append([U.cyl_low(2.2, 2.2, 0.05, 18), Color(0.24, 0.15, 0.08), U.xf(Vector3(0, 0.5, 0))])
		for k in range(9):
			var ma: float = float(k) * 2.4
			var md: float = 0.9 + 0.45 * float(k % 3)
			parts.append([U.ball(1.0, 8), Color(0.4, 0.27, 0.15), U.xf(Vector3(cos(ma) * md, 0.5, sin(ma) * md), Vector3.ZERO, Vector3(0.22, 0.14, 0.22) * (1.0 + 0.3 * float(k % 2)))])
		for row in range(4):
			var stuck: Transform3D = parts[row][2]
			stuck.origin.y += 0.3
			parts[row][2] = stuck
	else:
		parts.append([U.cyl_low(2.3, 2.5, 1.3, 20), Color(0.15, 0.45, 0.75), U.xf(Vector3(0, 0.0, 0))])  # tall enough to cover the grass
		parts.append([U.cyl_low(1.5, 1.5, 0.07, 16), Color(0.08, 0.25, 0.5), U.xf(Vector3(0, 0.63, 0))])
		# a sloping bank of rock hides the side of the water
		parts.append([U.cyl_low(2.6, 3.6, 1.24, 20), Color(0.4, 0.38, 0.4), U.xf(Vector3(0, 0.0, 0))])
		for k in range(11):
			var ba: float = float(k) * TAU / 11.0 + 0.3
			parts.append([U.ball(1.0, 6), Color(0.46, 0.44, 0.47).darkened(0.12 * float(k % 2)), U.xf(Vector3(cos(ba), 0, sin(ba)) * 3.25 + Vector3(0, 0.12, 0), Vector3(0, float(k) * 70.0, 0), Vector3(0.6, 0.34, 0.5))])
		for k in range(13):
			var pa: float = float(k) * TAU / 13.0
			parts.append([U.ball(1.0, 7), Color(0.5, 0.48, 0.5).darkened(0.1 * float(k % 3)), U.xf(Vector3(cos(pa), 0, sin(pa)) * 2.65 + Vector3(0, 0.58, 0), Vector3(0, float(k) * 50.0, 0), Vector3(0.62, 0.4, 0.55))])
		# the chest lies sunk in the pool
		for row in range(4):
			var sunk: Transform3D = parts[row][2]
			sunk.origin.y += 0.12
			parts[row][2] = sunk
	U.baked(hazard, U.merge(parts))
	print("HAZARD ", what, " at ", Vector2(snappedf(spot.x, 0.1), snappedf(spot.z, 0.1)), " needs deckhand ", int(HAZARDS[island_id][1]) + 1)
	if _arg("--hazard"):
		test_view("hazard", hazard.global_position + (spawn_pos - spot).normalized() * 7.5 + Vector3(0, 3.2, 0), hazard.global_position + Vector3(0, 0.8, 0), 6.5)


func _update_hazard() -> void:
	if hazard == null or not is_instance_valid(hazard):
		return
	hazard_hint = maxf(0.0, hazard_hint - get_process_delta_time())
	hazard_age += get_process_delta_time()
	if hazard_hero != null:
		# the right deckhand is running in; the chest opens when they get there
		hazard_run += get_process_delta_time()
		if is_instance_valid(hazard_hero) and hazard_there <= 0.0 and hazard_run <= 5.0 and hazard_hero.global_position.distance_to(hazard.global_position) < 1.1:
			# there: a moment at the chest, so Max sees who did it
			hazard_there = 0.001
			U.sparkle(self, hazard.global_position + Vector3(0, 1.2, 0), Color(1.0, 1.0, 0.8))
			if _arg("--hazard"):
				test_view("hazard_run", hazard.global_position + (spawn_pos - hazard.global_position).normalized() * 7.5 + Vector3(0, 3.2, 0), hazard.global_position + Vector3(0, 0.8, 0), 0.1)
		if hazard_there > 0.0:
			hazard_there += get_process_delta_time()
		if not is_instance_valid(hazard_hero) or hazard_run > 5.0 or hazard_there > 0.8:
			if is_instance_valid(hazard_hero):
				hazard_hero.hero_dest = Vector3.INF
			hazard_hero = null
			_open_hazard()
		return
	if hazard.global_position.distance_to(player.global_position) > (60.0 if _arg("--hazard") else 4.2):
		return
	var row: Array = HAZARDS[island_id]
	var open_wait: bool = _arg("--hazard") and hazard_age < 9.0
	if helpers.size() > int(row[1]) and not open_wait:
		hazard_hero = helpers[int(row[1])]
		hazard_run = 0.0
		hazard_there = 0.0
		hazard_hero.hero_dest = hazard.global_position
		sfx.play("whistle")
		hud.message_hold("Go, " + str(row[2]) + "!", 2.5, 2.0)
		print("HAZARD hero runs, deckhand ", int(row[1]) + 1)
	elif hazard_hint <= 0.0 and helpers.size() <= int(row[1]):
		hazard_hint = 25.0
		hud.message("A chest behind a " + str(row[0]) + "!  Only a " + str(row[2]) + " can get it. Max needs " + str(int(row[1]) + 1) + (" deckhand" if int(row[1]) == 0 else " deckhands") + " in the crew.", 7.0)
		print("HAZARD blocked ", row[0], " helpers ", helpers.size())


func _open_hazard() -> void:
	var row: Array = HAZARDS[island_id]
	deeds["hazard_" + island_id] = 1
	gold += 80
	sfx.play("fanfare")
	U.sparkle(self, hazard.global_position + Vector3(0, 1.0, 0), Color(1.0, 0.9, 0.5))
	float_text(hazard.global_position + Vector3(0, 1.6, 0), "+80")
	hud.message_hold("The " + str(row[2]) + " " + str(row[3]) + "!  HAZARD CHEST: +80 gold  (" + str(hazards_done()) + " of " + str(HAZARDS.size()) + ")", 8.0, 5.0)
	# a "needs the right deckhand" hint is stale now, also the one this banner just pushed back into the queue
	var fresh_rows: Array = []
	for queued in hud.message_queue:
		if not str(queued[0]).begins_with("A chest behind") and not str(queued[0]).begins_with("Go, " + str(row[2])):
			fresh_rows.append(queued)
	hud.message_queue = fresh_rows
	print("HAZARD opened ", row[0], " gold ", gold, " after ", snappedf(hazard_run, 0.1), " s")
	for h in helpers:
		if is_instance_valid(h):
			h.velocity.y = 6.5  # the whole crew jumps for joy
	sfx.play("cheer")
	print("HAZARD crew cheers ", helpers.size())
	hazard.queue_free()
	hazard = null
	save_game()


func animal_kinds() -> int:
	var n: int = 0
	for k in ANIMAL_KINDS:
		if deeds.has("friend_" + str(k)):
			n += 1
	return n


const FAME_TIERS: Array = [100, 250, 500, 1000, 1500, 2000]
var fame_check: float = 3.0


# Crossing a fame mark is a little party: fireworks and a purse of gold.
func _update_fame(delta: float) -> void:
	fame_check -= delta
	if fame_check > 0.0:
		return
	fame_check = 2.0
	if island != null and island_id == "cove":
		for board in island.fame_labels:
			if is_instance_valid(board) and board.text != island.fame_text():
				board.text = island.fame_text()  # the board keeps up while Max is on the island
				print("FAME board now ", fame())
	if hud.message_timer <= 0.0 and boss_near <= 0.0 and mode == "island" and total_found() >= 1 and _welcome_back():
		return
	var tier: int = int(deeds.get("fame_tier", 0))
	if tier >= FAME_TIERS.size() or fame() < int(FAME_TIERS[tier]) or hud.message_timer > 0.0 or boss_near > 0.0:
		return
	# an old, well-travelled save may be past several marks at once: one party pays for them all
	var top: int = tier
	while top + 1 < FAME_TIERS.size() and fame() >= int(FAME_TIERS[top + 1]):
		top += 1
	var marks: int = top - tier + 1
	deeds["fame_tier"] = top + 1
	gold += 50 * marks
	fireworks_left = maxf(fireworks_left, 5.0 + 2.0 * float(marks - 1))
	sfx.play("fanfare")
	sfx.play("cheer")
	hud.message_hold("FAMOUS!  Max has passed " + str(FAME_TIERS[top]) + " fame stars. The islands cheer:  +" + str(50 * marks) + " gold", 7.0, 5.0)
	print("FAME tier ", top + 1, " at ", fame(), " stars, marks ", marks, ", gold ", gold)
	save_game()


# A small present on the first visit of each real day, a bigger one for days in a row.
# Returns true when a present was given just now.
func _welcome_back() -> bool:
	var today: int = int(Time.get_unix_time_from_datetime_dict(Time.get_date_dict_from_system()) / 86400)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not has_meta("welcome_hook"):
		set_meta("welcome_hook", true)
		if args.has("--yesterday"):
			deeds["play_day"] = today - 1  # test hook: Max last played yesterday, two days in a row so far
			deeds["play_streak"] = 2
		elif args.has("--lastweek"):
			deeds["play_day"] = today - 7  # test hook: a week away breaks the run
			deeds["play_streak"] = 4
	var last: int = int(deeds.get("play_day", 0))
	if last == today:
		return false
	var streak: int = 1
	if last == today - 1:
		streak = int(deeds.get("play_streak", 1)) + 1
	deeds["play_day"] = today
	deeds["play_streak"] = streak
	if last == 0:
		print("WELCOME first day noted")
		save_game()
		return false  # the very first day is only written down
	var gift: int = 20 * mini(streak, 5)
	gold += gift
	sfx.play("chime")
	if streak > 1:
		hud.message_hold("Welcome back, Captain!  " + str(streak) + " days in a row:  +" + str(gift) + " gold from the crew", 6.0, 4.0)
	else:
		hud.message_hold("Welcome back, Captain!  The crew saved Max a present:  +" + str(gift) + " gold", 6.0, 4.0)
	print("WELCOME back streak ", streak, " gift ", gift, " gold ", gold)
	save_game()
	return true


# How famous the captain is: every kind of deed adds stars. Shown on the fame board on Pup's Cove.
func fame() -> int:
	return int(deeds.get("turtles", 0)) * 5 + sunken_found() * 15 + total_found() * 10 + prize_hats_won() * 40 + hazards_done() * 20 + things_built() * 15 + bones_found() * 10 + animal_kinds() * 10 + int(deeds.get("friends", 0)) * 2 + int(deeds.get("golden", 0)) * 5 + int(deeds.get("wish", 0)) * 5 + int(deeds.get("pearls", 0)) * 3


func things_built() -> int:
	var n: int = 0
	for k in BUILDS:
		if deeds.has(str(BUILDS[k][0])):
			n += 1
	return n


func _update_snowman() -> void:
	var step: float = get_process_delta_time()
	if build_spin != null and is_instance_valid(build_spin):
		build_spin.rotation.z += step * 0.9
	if build_fly != null and is_instance_valid(build_fly):
		# the toy rocket lifts off when Max walks up to it, and comes back down a little later
		if fly_time < 0.0:
			var forced: bool = false
			if _arg("--rocket"):
				fly_test += step
				forced = fly_test > 3.0 and fly_test < 3.5
			if (build_fly.global_position.distance_to(player.global_position) < 2.6 or forced) and fly_rest <= 0.0:
				fly_time = 0.0
				sfx.play("whoosh")
				hud.message("3... 2... 1...  LIFT OFF!", 3.0)
				print("ROCKET lift off")
				test_view("rocket_fly", snow_home + (spawn_pos - snow_home).normalized() * 13.0 + Vector3(0, 3.0, 0), snow_home + Vector3(0, 8.0, 0), 1.2)
			fly_rest = maxf(0.0, fly_rest - step)
		else:
			fly_time += step
			if fly_time < 4.0:
				build_fly.position.y = 4.0 * fly_time * fly_time
				build_fly.rotation.y += step * 3.0
				if int(fly_time * 7.0) != int((fly_time - step) * 7.0):
					U.sparkle(self, build_fly.global_position + Vector3(0, 0.6, 0), Color(1.0, 0.7, 0.2))
			elif fly_time < 7.0:
				build_fly.position.y = 64.0 * (7.0 - fly_time) / 3.0
				build_fly.rotation.y += step * 1.0
			else:
				build_fly.position.y = 0.0
				build_fly.rotation.y = 0.0
				fly_time = -1.0
				fly_rest = 4.0
				sfx.play("thump")
				print("ROCKET landed")
				test_view("rocket_back", snow_home + (spawn_pos - snow_home).normalized() * 8.0 + Vector3(0, 3.0, 0), snow_home + Vector3(0, 1.5, 0), 0.5)
	if build_scope != null and is_instance_valid(build_scope) and is_night:
		# at night the telescope finds shooting stars much faster
		if build_scope.global_position.distance_to(player.global_position) < (40.0 if _arg("--snowman") else 4.0):
			star_wait = minf(star_wait, 2.5)
			if not scope_told:
				scope_told = true
				hud.message("Max peeks through the telescope.  Shooting stars everywhere!", 4.0)
				print("TELESCOPE stars")
	if build_dragon != null and is_instance_valid(build_dragon):
		# the dragon statue rumbles and puffs sparks when Max comes close, once per visit
		var near_statue: bool = build_dragon.global_position.distance_to(player.global_position) < (40.0 if _arg("--snowman") else 3.5)
		if _arg("--snowman"):
			# in the test the puff waits, so its picture does not clash with the earlier ones
			dragon_test += step
			near_statue = dragon_test > 10.0
		if near_statue and dragon_puff < 0.0 and not dragon_told:
			dragon_told = true
			dragon_puff = 0.0
			# a narrow jet of small glowing sparks from the statue's mouth
			var way: Vector3 = (spawn_pos - snow_home).normalized()
			var jet: CPUParticles3D = CPUParticles3D.new()
			var bit: SphereMesh = SphereMesh.new()
			bit.radius = 0.07
			bit.height = 0.14
			bit.radial_segments = 6
			bit.rings = 3
			jet.mesh = bit
			var jet_mat: StandardMaterial3D = StandardMaterial3D.new()
			jet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			jet_mat.albedo_color = Color(1.0, 0.55, 0.15)
			jet.material_override = jet_mat
			jet.amount = 40
			jet.lifetime = 0.7
			jet.one_shot = true
			jet.explosiveness = 0.0
			jet.direction = way + Vector3(0, 0.25, 0)
			jet.spread = 14.0
			jet.initial_velocity_min = 2.5
			jet.initial_velocity_max = 4.5
			jet.gravity = Vector3(0, 1.5, 0)
			jet.scale_amount_min = 0.6
			jet.scale_amount_max = 1.4
			add_child(jet)
			jet.global_position = build_dragon.global_position + Vector3(0, 2.6, 0) + way * 0.7
			jet.emitting = true
			get_tree().create_timer(3.0).timeout.connect(jet.queue_free)
			sfx.play("roar")
			hud.message("The dragon statue rumbles hello!", 3.5)
			print("STATUE puff")
			test_view("statue_puff", snow_home + (spawn_pos - snow_home).normalized() * 8.0 + Vector3(0, 2.5, 0), snow_home + Vector3(0, 2.0, 0), 0.3)
		if dragon_puff >= 0.0:
			dragon_puff += step
			if dragon_puff > 2.2:
				dragon_puff = -1.0
	if BUILDS.has(island_id) and BUILD_GIFTS.has(str(BUILDS[island_id][0])) and deeds.has(str(BUILDS[island_id][0])):
		# most built things hold a small present for Max once a day
		var made: String = str(BUILDS[island_id][0])
		if int(deeds.get("gift_" + made, 0)) != day_number:
			# a twinkle over the built thing shows that today's present is still waiting
			gift_twinkle -= step
			if gift_twinkle <= 0.0 and snow_home.distance_to(player.global_position) < 35.0:
				gift_twinkle = 2.2
				U.sparkle(self, snow_home + Vector3(0, 3.0, 0), Color(1.0, 0.95, 0.6))
				if not gift_twinkled:
					gift_twinkled = true
					print("GIFT twinkle ", made)
		if int(deeds.get("gift_" + made, 0)) != day_number and snow_home.distance_to(player.global_position) < (40.0 if _arg("--gift") else 2.6):
			deeds["gift_" + made] = day_number
			var gift: Array = BUILD_GIFTS[made]
			if bool(gift[0]) and snacks < max_snacks:
				snacks += 1
				hud.message("By the " + made + " Max finds " + str(gift[1]) + ".  +1 snack", 4.0)
			else:
				gold += 10
				hud.message("By the " + made + " Max finds " + (str(gift[1]) if not bool(gift[0]) else "a shiny coin") + ".  +10 gold", 4.0)
			sfx.play("chime")
			U.sparkle(self, snow_home + Vector3(0, 1.6, 0), Color(1.0, 0.95, 0.6))
			print("GIFT ", made, " snacks ", snacks, " gold ", gold)
	if build_arch != null and is_instance_valid(build_arch) and int(deeds.get("arch_day", 0)) != day_number:
		# walking under the seashell arch brings a little luck, once a day
		if build_arch.global_position.distance_to(player.global_position) < (40.0 if _arg("--snowman") else 1.6):
			deeds["arch_day"] = day_number
			gold += 15
			sfx.play("chime")
			U.sparkle(self, build_arch.global_position + Vector3(0, 2.2, 0), Color(0.7, 0.95, 1.0))
			hud.message("Max walks under the seashell arch.  Lucky!  +15 gold", 4.0)
			print("ARCH luck gold ", gold)
	if build_fire != null and is_instance_valid(build_fire) and not has_meta("hurt_done") and _arg("--hurt"):
		set_meta("hurt_done", true)
		player.hearts = 1  # test hook: Max arrives at the campfire hurt
		print("HURT hearts 1")
	if build_fire != null and is_instance_valid(build_fire) and player.hearts < player.MAX_HEARTS and player.hearts > 0:
		# sitting by the campfire mends a heart every few seconds
		if build_fire.global_position.distance_to(player.global_position) < (40.0 if _arg("--snowman") else 4.5):
			fire_rest += step
			if fire_rest > 4.0:
				fire_rest = 0.0
				player.hearts += 1
				sfx.play("chime")
				hud.message("The campfire warms Max up.  +1 heart", 3.0)
				float_text(player.global_position + Vector3(0, 2.1, 0), "+1 heart", Color(1.0, 0.5, 0.6))
				print("CAMPFIRE heart ", player.hearts)
		else:
			fire_rest = 0.0
	if snow_balls.is_empty() or (island_id == "cove" and tutorial_step < 8 and not _arg("--snowman")):
		return
	var what: String = str(BUILDS[island_id][0])
	var piece: String = str(BUILDS[island_id][1])
	for i in range(snow_balls.size() - 1, -1, -1):
		var ball = snow_balls[i]
		var gap: float = ball.global_position.distance_to(player.global_position)
		if gap < 15.0 and not snow_hint:
			snow_hint = true
			hud.message(_a(piece).capitalize().left(2).strip_edges() + _a(piece).substr(_a(piece).find(" ")) + "! Walk up to it to take it along. Three of them make " + _a(what) + ".", 6.0)
		if gap < 1.9:
			snow_got += 1
			U.sparkle(self, ball.global_position + Vector3(0, 0.8, 0), Color(0.9, 0.95, 1.0))
			sfx.play("thump")
			ball.queue_free()
			snow_balls.remove_at(i)
			print("SNOWMAN ball ", snow_got)
			if snow_balls.is_empty():
				deeds[what] = 1
				gold += 40
				float_text(snow_home + Vector3(0, 3.2, 0), "+190" if things_built() >= BUILDS.size() else "+40")
				_build_thing(what)
				U.sparkle(self, snow_home + Vector3(0, 2.0, 0), Color(1.0, 0.95, 0.7))
				sfx.play("fanfare")
				# snowball banners still waiting in line are out of date now
				var fresh: Array = []
				for row in hud.message_queue:
					if not str(row[0]).contains(" of 3 for the ") and not str(row[0]).contains("Three of them make"):
						fresh.append(row)
				hud.message_queue = fresh
				if things_built() >= BUILDS.size():
					gold += 150
					fireworks_left = maxf(fireworks_left, 12.0)
					sfx.play("cheer")
					if _arg("--master"):
						test_shot("master", 2.5)
					print("MASTER builder, gold ", gold, " hard hat owned ", hat_owned(11))
					hud.message_swap("Max built " + _a(what.to_upper()) + ", the last thing to build!  MASTER BUILDER: +190 gold and the builder's hard hat!  ([J] in the ship menu)", 10.0, 6.0)
				else:
					hud.message_swap("Max built " + _a(what.to_upper()) + "!  +40 gold. It will stand by the landing from now on.  (" + str(things_built()) + " of " + str(BUILDS.size()) + " things built)", 8.0, 4.0)
				print("SNOWMAN built ", what, " gold ", gold)
				test_view("snowman", snow_home + (spawn_pos - snow_home).normalized() * 7.0 + Vector3(0, 2.6, 0), snow_home + Vector3(0, 1.6, 0), 7.0)
				save_game()
			else:
				hud.message("Max picked up " + _a(piece) + "!  " + str(snow_got) + " of 3 for the " + what + ". The others show on the round map.", 6.0)


# At night, shooting stars land on the island as star shards worth gold.
func _update_stars(delta: float) -> void:
	for i in range(star_shards.size() - 1, -1, -1):
		var shard = star_shards[i]
		if not is_instance_valid(shard):
			star_shards.remove_at(i)
			continue
		shard.rotation.y += delta * 2.5
		if shard.global_position.distance_to(player.global_position) < 1.8:
			star_shards.remove_at(i)
			var pearl: bool = shard.has_meta("pearl")
			U.sparkle(self, shard.global_position + Vector3(0, 0.6, 0), Color(0.5, 0.8, 1.0) if pearl else Color(1.0, 0.95, 0.4))
			shard.queue_free()
			sfx.play("coin")
			if pearl:
				gold += 10
				hud.message("A rain pearl!  +10 gold", 2.5)
			else:
				gold += 15
				hud.message("A star shard!  +15 gold", 2.5)
	# Rain pearls plop down while it rains
	if rain != null and rain.emitting:
		pearl_timer -= delta
		if pearl_timer <= 0.0 and star_shards.size() < 4:
			pearl_timer = 22.0
			spawn_pearl()
	# On Starfall Atoll the stars fall day and night, and faster
	var starry: bool = island_id == "starfall"
	if not is_night and not starry:
		star_timer = 12.0
		return
	star_timer -= delta
	if star_timer <= 0.0 and star_shards.size() < (5 if starry else 3):
		star_timer = 16.0 if starry else 35.0
		spawn_star()


func spawn_pearl() -> void:
	if island == null:
		return
	var angle: float = rng.randf_range(0.0, TAU)
	var dist: float = sqrt(rng.randf()) * island_radius * 0.68
	var pearl: Node3D = Node3D.new()
	pearl.position = Vector3(cos(angle) * dist, 0.5, sin(angle) * dist - 4.0)
	pearl.add_to_group("shard")
	pearl.set_meta("pearl", true)
	island.add_child(pearl)
	var glow: Color = Color(0.55, 0.85, 1.0)
	U.mesh(pearl, U.sphere(0.45), glow, Vector3.ZERO, Vector3.ZERO, 2.0)
	U.mesh(pearl, U.box(Vector3(1.1, 0.08, 0.08)), Color(1, 1, 1), Vector3.ZERO, Vector3.ZERO, 2.0)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = glow
	light.light_energy = 2.0
	light.omni_range = 7.0
	pearl.add_child(light)
	U.mesh(pearl, U.cyl(0.05, 0.05, 14.0), Color(0.6, 0.9, 1.0, 0.35), Vector3(0, 7.0, 0), Vector3.ZERO, 1.5)
	star_shards.append(pearl)
	tip("pearl", "Rain pearls land while it rains. Look for a pale blue glow and walk over it.")


func spawn_star() -> void:
	if island == null:
		return
	var angle: float = rng.randf_range(0.0, TAU)
	var dist: float = sqrt(rng.randf()) * island_radius * 0.68
	var shard: Node3D = Node3D.new()
	shard.position = Vector3(cos(angle) * dist, 0.5, sin(angle) * dist - 4.0)
	shard.add_to_group("shard")
	island.add_child(shard)
	var glow: Color = Color(1.0, 0.95, 0.45)
	U.mesh(shard, U.box(Vector3(0.9, 0.16, 0.16)), glow, Vector3.ZERO, Vector3(0, 0, 0), 2.0)
	U.mesh(shard, U.box(Vector3(0.16, 0.9, 0.16)), glow, Vector3.ZERO, Vector3(0, 0, 0), 2.0)
	U.mesh(shard, U.box(Vector3(0.6, 0.14, 0.14)), glow, Vector3.ZERO, Vector3(0, 0, 45), 2.0)
	U.mesh(shard, U.box(Vector3(0.6, 0.14, 0.14)), glow, Vector3.ZERO, Vector3(0, 0, -45), 2.0)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = glow
	light.light_energy = 2.0
	light.omni_range = 7.0
	shard.add_child(light)
	# A tall beam so Max can spot it from far away
	U.mesh(shard, U.cyl(0.05, 0.05, 14.0), Color(1.0, 0.95, 0.5, 0.35), Vector3(0, 7.0, 0), Vector3.ZERO, 1.5)
	star_shards.append(shard)
	if not star_told:
		star_told = true
		hud.message("A shooting star landed on the island! Look for its glow.", 7.0)
	elif star_shards.size() == 1:
		hud.message("Another shooting star landed!", 2.5)


# A hint that shows only once, the first time it matters.
func tip(id: String, text: String) -> void:
	if tips.has(id) or tutorial_step < 9:
		return
	tips[id] = true
	badge_queue.append("TIP:Tip: " + text)


func _badge(badge_name: String) -> void:
	if badges.has(badge_name):
		return
	badges[badge_name] = true
	gold += 25
	badge_queue.append(badge_name)


func _check_badges() -> void:
	if total_found() >= 1:
		_badge("First Find")
	var shell_count: int = 0
	var golden: int = 0
	for key in shells_taken:
		for index in shells_taken[key]:
			shell_count += 1
			if int(index) % 11 == 10:
				golden += 1
	if shell_count >= 100:
		_badge("Shell Collector")
	if golden >= 10:
		_badge("Golden Touch")
	if int(deeds.get("pearls", 0)) >= 10:
		_badge("Pearl Diver")
	if sunken_found() >= 5:
		_badge("Chest Diver")
	if int(deeds.get("turtles", 0)) >= 5:
		_badge("Turtle Friend")
	if defeated_total >= 25:
		_badge("Monster Tamer")
	if crew.size() >= 6:
		_badge("Full Crew")
	if deckhands >= 6:
		_badge("Deck Boss")
	if bottles.size() >= 8:
		_badge("Bottle Hunter")
	if race_best > 0.0:
		_badge("Race Winner")
	if beetles >= 5:
		_badge("Beetle Catcher")
	if found.get("starfall", []).size() >= 7:
		_badge("Star Seeker")
	var all_count: int = 0
	for def in Data.islands():
		if not def.has("secret") and not def.has("far"):
			all_count += def["treasures"].size()
		if found.get(def["id"], []).size() >= def["treasures"].size():
			_badge("Island Master")
	if total_found() >= all_count:
		_badge("Legend of the Sea")


func _show_badges(delta: float) -> void:
	if badge_queue.size() == 0 or hud.message_timer > 0.6 or menu_open:
		return
	var badge_name: String = badge_queue.pop_front()
	if badge_name.begins_with("TIP:"):
		hud.message(badge_name.substr(4), 8.0)
		return
	if badge_name == "":
		sfx.play("levelup")
		var gear: Array = ["", "", "a gold tag", "a studded collar", "a blue cape", "a captain's hat", "golden paws"]
		hud.message("Biscuit grew stronger!  Level " + str(dog_level()) + ": energy " + str(dog.max_hp) + ", and he earned " + str(gear[clampi(dog_level(), 2, 6)]) + "!", 7.0)
		return
	sfx.play("fanfare")
	# badges still waiting for their own banner are not counted yet, so the tally goes up one at a time
	var waiting: int = 0
	for q in badge_queue:
		if str(q) != "" and not str(q).begins_with("TIP:"):
			waiting += 1
	hud.message("BADGE EARNED:  " + badge_name + "!  +25 gold\n(" + str(badges.size() - waiting) + " of " + str(BADGES.size()) + ", see them with P)", 6.0, true)


const SAILS = [
	["white", Color(0.97, 0.95, 0.88)], ["red", Color(0.85, 0.15, 0.15)], ["blue", Color(0.2, 0.4, 0.9)],
	["green", Color(0.2, 0.7, 0.3)], ["purple", Color(0.55, 0.3, 0.8)], ["gold", Color(1.0, 0.8, 0.2)],
	["pink", Color(1.0, 0.55, 0.75)], ["black", Color(0.12, 0.12, 0.14)],
]


const EMBLEMS = ["none", "paw", "star", "heart", "bone"]


# Paint every sail in the scene the colour Max picked, and put his emblem on the big ones.
func _apply_sail() -> void:
	var tint: Color = SAILS[sail_color][1]
	var ink: Color = Color(0.12, 0.16, 0.3) if tint.get_luminance() > 0.45 else Color(0.97, 0.95, 0.88)
	for node in get_tree().get_nodes_in_group("sail"):
		node.material_override = U.mat(tint)
		for old in node.get_children():
			old.queue_free()
		var kind: String = EMBLEMS[sail_emblem]
		if kind == "none" or node.mesh.get_aabb().size.x < 6.0:
			continue
		# The sail is a thin board; flat shapes poke through it so the emblem shows on both sides
		var parts: Array = []
		if kind == "paw":
			parts.append([U.ball(1.0, 12), ink, U.xf(Vector3(0, -0.45, 0), Vector3.ZERO, Vector3(0.85, 0.7, 0.14))])
			for toe in [Vector2(-0.95, 0.35), Vector2(-0.33, 0.85), Vector2(0.33, 0.85), Vector2(0.95, 0.35)]:
				parts.append([U.ball(1.0, 10), ink, U.xf(Vector3(toe.x, toe.y, 0), Vector3.ZERO, Vector3(0.3, 0.37, 0.14))])
		elif kind == "star":
			parts.append([U.ball(1.0, 12), ink, U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(0.62, 0.62, 0.14))])
			for k in range(5):
				var ray_a: float = deg_to_rad(90.0 + 72.0 * float(k))
				parts.append([U.ball(1.0, 10), ink, U.xf(Vector3(cos(ray_a), sin(ray_a), 0) * 0.78, Vector3(0, 0, 72.0 * float(k)), Vector3(0.3, 0.72, 0.14))])
		elif kind == "heart":
			parts.append([U.ball(1.0, 12), ink, U.xf(Vector3(-0.5, 0.4, 0), Vector3.ZERO, Vector3(0.62, 0.62, 0.14))])
			parts.append([U.ball(1.0, 12), ink, U.xf(Vector3(0.5, 0.4, 0), Vector3.ZERO, Vector3(0.62, 0.62, 0.14))])
			parts.append([U.ball(1.0, 12), ink, U.xf(Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(0.5, 0.5, 0.14))])
			parts.append([U.ball(1.0, 12), ink, U.xf(Vector3(-0.36, -0.2, 0), Vector3(0, 0, 38), Vector3(0.46, 1.0, 0.14))])
			parts.append([U.ball(1.0, 12), ink, U.xf(Vector3(0.36, -0.2, 0), Vector3(0, 0, -38), Vector3(0.46, 1.0, 0.14))])
		elif kind == "bone":
			parts.append([U.ball(1.0, 12), ink, U.xf(Vector3.ZERO, Vector3(0, 0, 25), Vector3(1.25, 0.26, 0.14))])
			for end in [-1.0, 1.0]:
				for side in [-1.0, 1.0]:
					var at: Vector2 = Vector2(1.1 * end, 0).rotated(deg_to_rad(25.0)) + Vector2(0, 0.26 * side).rotated(deg_to_rad(25.0))
					parts.append([U.ball(1.0, 10), ink, U.xf(Vector3(at.x, at.y, 0), Vector3.ZERO, Vector3(0.36, 0.36, 0.14))])
		# One emblem on each half of the sail, clear of the mast
		var emblem_mesh: ArrayMesh = U.merge(parts)
		for half in [-1.0, 1.0]:
			var mark: MeshInstance3D = U.baked(node, emblem_mesh, Vector3(1.95 * half, 0.1, U.sail_belly(7.0, 5.8, 0.8, 1.95 * half, 0.1)))
			mark.scale = Vector3(0.74, 0.74, 0.8)
			mark.rotation.y = -atan(0.8 * PI / 7.0 * sin(1.95 / 7.0 * PI)) * half  # lie along the curve of the cloth
			mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


const DOG_LEVELS = [0, 6, 15, 28, 45, 70]


func dog_level() -> int:
	var level: int = 1
	for i in range(DOG_LEVELS.size()):
		if dog_xp >= DOG_LEVELS[i]:
			level = i + 1
	return level


func add_dog_xp(amount: int) -> void:
	var before: int = dog_level()
	dog_xp += amount
	if dog_level() > before:
		dog.max_hp += dog_level() - before
		dog.hp = dog.max_hp
		dog.dress(dog_level())
		badge_queue.append("")  # shown by _show_badges as a level-up
		sfx.play("bark")


# A sky full of sparkles for the big moments.
func _fireworks(delta: float) -> void:
	if fireworks_left <= 0.0 or mode != "island":
		return
	fireworks_left -= delta
	fireworks_tick -= delta
	if fireworks_tick > 0.0:
		return
	fireworks_tick = 0.35
	var at: Vector3 = player.global_position + Vector3(rng.randf_range(-14.0, 14.0), rng.randf_range(5.0, 11.0), rng.randf_range(-14.0, 14.0))
	var color: Color = Color.from_hsv(rng.randf(), 0.8, 1.0)
	U.sparkle(self, at, color)
	U.sparkle(self, at + Vector3(0.6, 0.4, 0.3), color.lightened(0.4))
	if rng.randf() < 0.3:
		sfx.play("coin")


func total_found() -> int:
	var count: int = 0
	for key in found:
		count += found[key].size()
	return count


func rank_name(count: int) -> String:
	if count >= 69:
		return "Legend of the Sea"
	if count >= 58:
		return "Commodore"
	if count >= 44:
		return "Captain"
	if count >= 30:
		return "First Mate"
	if count >= 16:
		return "Bosun"
	if count >= 5:
		return "Sailor"
	return "Cabin Kid"


func treasure_gold() -> int:
	if crew.has("lookout"):
		return TREASURE_GOLD + 15
	return TREASURE_GOLD


func _update_crew(delta: float) -> void:
	if crew.has("medic") and player.hearts < player.MAX_HEARTS and player.hearts > 0:
		heart_timer += delta
		if heart_timer >= 12.0:
			heart_timer = 0.0
			player.hearts += 1
			hud.message("Doc Juniper patched Max up. One heart back!", 2.5)
			float_text(player.global_position + Vector3(0, 2.1, 0), "+1 heart", Color(1.0, 0.5, 0.6))
	# Wren the Fisher keeps the snack pouch topped up
	if crew.has("fisher") and snacks < max_snacks:
		fish_timer += delta
		if fish_timer >= 40.0:
			fish_timer = 0.0
			snacks += 1
			hud.message("Wren caught a fish. One more snack for Biscuit!", 2.5)
	if not crew.has("cook"):
		return
	regen_timer += delta
	if regen_timer >= 5.0:
		regen_timer = 0.0
		if dog.hp < dog.max_hp:
			dog.hp += 1
			if dog.state == "tired" and dog.hp >= 3:
				dog.state = "follow"
				hud.message("Pepper's stew has Biscuit back on his paws!", 3.0)


# The Far Sea lies beyond the Storm Wall: only the Galleon with both storm upgrades gets through.
func far_ready() -> bool:
	return upgrades.has("galleon") and upgrades.has("keel") and upgrades.has("stormsails")


func can_land(def: Dictionary) -> bool:
	if def["locked"]:
		return false
	if def.has("far") and not far_ready():
		return false
	var need: int = int(def.get("ship", 1))
	if need >= 3 and not upgrades.has("galleon"):
		return false
	if need >= 2 and not upgrades.has("brigantine") and not upgrades.has("galleon"):
		return false
	return true


func open_islands() -> Array:
	var result: Array = []
	for def in Data.islands():
		if def.has("needs") and not crew.has(def["needs"]):
			continue
		if def.has("secret") and not has_crown():
			continue
		if def.has("far") and not upgrades.has("galleon"):
			continue  # the Far Sea stays a mystery until Max owns the Galleon
		result.append(def)
	return result


func has_crown() -> bool:
	return found.get("kraken", []).has("The First Captain's Crown")


func creature_near(pos: Vector3, max_dist: float) -> bool:
	var nodes: Array = get_tree().get_nodes_in_group("targetable")
	for n in nodes:
		if n.has_method("is_awake") and n.alive and n.is_awake() and n.kind != "goldbug":
			if n.global_position.distance_to(pos) < max_dist:
				return true
	return false


func _update_time(delta: float) -> void:
	# Night runs at half pace, so there is time to hunt for night treasure
	time_of_day += delta / CYCLE_SECONDS * (0.5 if is_night else 1.0)
	if time_of_day >= 1.0:
		time_of_day -= 1.0
		day_number += 1
		day_found0 = -1  # the day report starts afresh
		_sea_hint()
	_update_sky()
	var was_night: bool = is_night
	is_night = daylight < 0.35
	if was_night != is_night and mode == "island":
		sfx.play("night")
		if is_night or total_found() < 10:
			hud.message(_daybreak_text(), 5.0)
		else:
			hud.message_hold(_daybreak_text(), 8.0, 4.5)  # the morning news is long: give it time to be read
		if is_night and _day_report() != "":
			hud.message(_day_report(), 6.0)
			print("DAYREPORT ", _day_report())
		# an older night or morning banner still waiting its turn is out of date now
		var fresh_text: String = hud.n(_daybreak_text())
		for old in hud.message_queue.duplicate():
			if (str(old[0]).begins_with("Night falls") or str(old[0]).begins_with("Morning!")) and str(old[0]) != fresh_text:
				hud.message_queue.erase(old)
		print("DAYBREAK day ", day_number, ": ", _daybreak_text())


func _update_shells(delta: float) -> void:
	var got: Array = island.collect_shells(delta, player.global_position, 5.5 if upgrades.has("parrot") else 2.4)
	if got.size() > 0:
		if not shells_taken.has(island_id):
			shells_taken[island_id] = []
		for index in got:
			shells_taken[island_id].append(index)
			if int(index) % 11 == 10:
				gold += 9
				hud.message("A golden shell!  +10 gold", 2.5)
				U.sparkle(self, player.global_position + Vector3(0, 1.0, 0), Color(1.0, 0.85, 0.2))
		shells += got.size()
		gold += got.size() * (2 if upgrades.has("lucky") else 1)
		sfx.play("shell")


func _update_target() -> void:
	var cam: Camera3D = player.camera
	var center: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var best = null
	var best_d: float = 110.0
	var nodes: Array = get_tree().get_nodes_in_group("targetable")
	for n in nodes:
		if n.is_queued_for_deletion() or not n.is_targetable():
			continue
		var p: Vector3 = n.global_position + Vector3(0, 0.7, 0)
		if p.distance_to(player.global_position) > 32.0:
			continue
		if cam.is_position_behind(p):
			continue
		var d: float = cam.unproject_position(p).distance_to(center)
		var shown_d: float = d
		# An awake creature wins over the treasure it guards, so a click near both sends Biscuit to fight
		if d < 110.0 and n.has_method("stun") and n.is_awake() and n.kind != "goldbug":
			d *= 0.4
		if d < best_d and shown_d < 110.0:
			best_d = d
			best = n
	if best == null:
		# Nothing under the +: standing right next to something is enough to pick it
		var near_d: float = 5.5
		for n in nodes:
			if n.is_queued_for_deletion() or not n.is_targetable():
				continue
			if n.has_method("stun") and (not n.is_awake() or n.kind == "goldbug"):
				continue
			if cam.is_position_behind(n.global_position + Vector3(0, 0.7, 0)):
				continue
			var nd: float = n.global_position.distance_to(player.global_position)
			if n.has_method("stun"):
				nd *= 0.5  # a creature this close is what Max means, out to 11 m
			if nd < near_d:
				near_d = nd
				best = n
	current_target = best
	if best != null:
		marker.visible = true
		marker.global_position = best.global_position + Vector3(0, 2.6 + sin(time_of_day * 4000.0) * 0.15, 0)
		hud.set_target(best.target_label())
	else:
		marker.visible = false
		var near_recruit = island.recruit_near(player.global_position)
		if near_recruit != null and not menu_open:
			hud.set_target("Press E to hire " + str(near_recruit.crew_name) + " for " + str(near_recruit.cost) + " gold")
		elif player.global_position.distance_to(cargo_pos) < 9.5 and not menu_open:
			hud.set_target("Press E to use the ship")
		else:
			hud.set_target("")


func _update_decoy(delta: float) -> void:
	if decoy_cooldown > 0.0:
		decoy_cooldown -= delta
	if decoy_timer > 0.0:
		decoy_timer -= delta
		if decoy_timer <= 0.0:
			decoy.visible = false


func _update_restock() -> void:
	if player.global_position.distance_to(cargo_pos) < 9.5:
		if snacks < max_snacks or player.hearts < player.MAX_HEARTS:
			snacks = max_snacks
			player.hearts = player.MAX_HEARTS
			hud.message("Restocked snacks and hearts at the ship.", 3.0)


func _tutorial_text() -> String:
	if dash_time > 0.0:
		return "COIN DASH!  " + str(dash_got) + " of " + str(DASH_COINS) + " coins.  " + str(int(ceil(dash_time))) + " seconds left. The coins show on the round map."
	if tutorial_step == 0:
		return "Move with W A S D and look around with the mouse. Space jumps and Shift sprints."
	if tutorial_step == 1:
		return "Walk over the pink shells to collect them. Each one is worth 1 gold. Grab 5.  (" + str(shells) + "/5)"
	if tutorial_step == 2:
		return "Biscuit carries the big treasure. Find the Brass Ship Bell under the tall yellow beam, aim the + at it, and left-click."
	if tutorial_step == 3:
		return "Biscuit barks ! and points when he smells buried treasure. Follow his nose, aim at the red X, and left-click to dig."
	if tutorial_step == 4:
		return "Now aim at the dug-up treasure and left-click so Biscuit hauls it to the ship."
	if tutorial_step == 5:
		return "Snapper Crabs guard the next treasure, and Max has no weapon. Aim at a crab and left-click to send Biscuit. If he gets worn out, press F to toss a snack."
	if tutorial_step == 6:
		var left: Array = []
		if not tricks_tried.has("clacker"):
			left.append("right-click throws a clacker that distracts creatures")
		if not tricks_tried.has("bark"):
			left.append("C makes Biscuit bark so creatures near him go dizzy")
		if not tricks_tried.has("whistle"):
			left.append("Q whistles Biscuit back")
		if tricks_tried.size() == 1:
			return "Nice trick! Now try one more: " + " or ".join(PackedStringArray(left)) + "."
		return "Try two of your captain's tricks: " + ", ".join(PackedStringArray(left)) + "."
	if tutorial_step == 7:
		return "Explore! Night changes the island. Find 5 treasures to earn your sailing papers, or all " + str(island_total()) + " to clear the cove.  (" + str(island_found()) + "/" + str(island_total()) + ")"
	if tutorial_step == 8:
		return "You're ready to sail, Captain! Follow the tall blue beam to SHIP CARGO and press E to buy upgrades or set sail for a new island."
	var left: int = island_total() - island_found()
	if left <= 0:
		return "Every treasure on this island is aboard! Press E at SHIP CARGO to set sail."
	return str(left) + (" treasure left on " if left == 1 else " treasures left on ") + str(Data.island(island_id)["name"]) + "."


func _update_tutorial() -> void:
	var done: bool = false
	if tutorial_step == 0:
		done = player.walked > 10.0
	elif tutorial_step == 1:
		done = shells >= 5
	elif tutorial_step == 2:
		done = island_found() >= 1
	elif tutorial_step == 3:
		done = uncovered >= 1 or island_found() >= 3
	elif tutorial_step == 4:
		done = island_found() >= 2
	elif tutorial_step == 5:
		done = defeated >= 1 or island_found() >= 5
	elif tutorial_step == 6:
		done = tricks_tried.size() >= 2
	elif tutorial_step == 7:
		done = island_found() >= 5
	if done:
		tutorial_step += 1
		support_used = false
		tricks_tried = {}
		if tutorial_step == 8:
			hud.set_help(false)
			hud.set_keys("W A S D  move\nMouse  look\nSpace  jump\nShift  sprint\nLeft-click  send Biscuit\nRight-click  throw clacker\nQ  whistle Biscuit back\nF  toss a snack\nC  Biscuit's big bark (dizzies creatures)\nT  pet Biscuit\nR  ride Biscuit (needs saddle)\nG  send the deckhands\nE  use the ship, hire crew\nM  music on or off\nEsc  main menu, new game\nP  pause, name your dog and ship\nTab  treasure log\n\nFull Sail " + VERSION)
			hud.message("SAILING PAPERS EARNED! Captain Max can sail to new islands now. (H shows the controls again.)", 7.0)
	hud.set_hint(_tutorial_text())
	# A tall yellow beam marks the Brass Ship Bell while the tutorial asks for it
	if tutorial_step == 2 and (guide_beam == null or not is_instance_valid(guide_beam)):
		for t in treasures:
			if is_instance_valid(t) and t.tname == "Brass Ship Bell":
				guide_beam = U.mesh(island, U.cyl(0.4, 0.4, 22.0), Color(1.0, 0.9, 0.2), t.global_position + Vector3(0, 11.5, 0), Vector3.ZERO, 2.5)
	elif tutorial_step != 2 and guide_beam != null:
		if is_instance_valid(guide_beam):
			guide_beam.queue_free()
		guide_beam = null
	# A tall blue beam over SHIP CARGO once Max has his sailing papers, so the ship is easy to find, even at night
	if tutorial_step == 8 and (ship_beam == null or not is_instance_valid(ship_beam)) and island != null:
		ship_beam = U.mesh(island, U.cyl(0.5, 0.5, 26.0), Color(0.1, 0.35, 1.0), cargo_pos + Vector3(0, 13.5, 0), Vector3.ZERO, 2.5)
	elif tutorial_step != 8 and ship_beam != null:
		if is_instance_valid(ship_beam):
			ship_beam.queue_free()
		ship_beam = null


func _update_hud() -> void:
	var d: Dictionary = {"mode": mode, "gold": gold}
	var lines: Array = []
	if mode == "island":
		d["title"] = str(Data.island(island_id)["name"])
		d["hearts"] = player.hearts
		d["max_hearts"] = player.MAX_HEARTS
		d["found"] = island_found()
		d["total"] = island_total()
		d["snacks"] = snacks
		d["max_snacks"] = max_snacks
		d["dog"] = "Biscuit  Lv " + str(dog_level())
		d["dog_hp"] = dog.hp
		d["dog_max"] = dog.max_hp
		d["dog_status"] = dog.status_text().capitalize().left(1) + dog.status_text().substr(1)
		lines.append("Rank: " + rank_name(total_found()))
		if upgrades.has("compass"):
			lines.append("Compass: " + compass_text())
		var crew_text: String = _crew_line().strip_edges()
		if crew_text != "":
			lines.append(crew_text)
		if deckhands > 0:
			lines.append("Deckhands: " + str(helpers.size()) + "  (G sends them)")
	else:
		d["title"] = "The open sea"
		if sea != null:
			for row in sea.chart_text().split("\n"):
				if row.strip_edges() != "":
					lines.append(row)
	d["lines"] = lines
	hud.set_status(d)
	var part: String = "Night"
	if time_of_day < 0.2:
		part = "Morning"
	elif time_of_day < 0.45:
		part = "Midday"
	elif time_of_day < NIGHT_START - 0.04:
		part = "Afternoon"
	elif time_of_day < NIGHT_START + 0.04:
		part = "Sunset"
	elif time_of_day > 0.96:
		part = "Sunrise"
	hud.set_time("Day " + str(day_number) + "  -  " + part)


func _crew_line() -> String:
	var names: String = ""
	for row in Data.crew():
		if crew.has(row[0]):
			if names != "":
				names += ", "
			names += str(row[1])
	if names == "":
		return ""
	return "\nCrew: " + names


func _update_log() -> void:
	if menu_open:
		return
	var text: String = "TREASURE LOG\n"
	var others: String = ""
	for def in open_islands():
		if def["locked"]:
			continue
		var got: Array = found.get(def["id"], [])
		var head: String = str(def["name"]) + "  (" + str(got.size()) + "/" + str(def["treasures"].size()) + ")"
		if def["id"] != island_id:
			others += "\n" + head
			continue
		# Only the island Max is on (or last visited) is listed in full, so the log always fits
		text += "\n" + head
		for row in def["treasures"]:
			if got.has(row[0]):
				text += "\n[X]  " + str(row[0]) + ".  " + Data.lore(row[0])
			elif row.size() > 6 and not bottles.has(def["id"]):
				text += "\n[  ]  A secret! Find this island's bottle at sea."
			else:
				text += "\n[  ]  ? ? ?"
		text += "\n"
	text += others + "\n"
	var deed_text: String = ""
	for row in [["wish", "keeper's wishes granted"], ["ghost", "Ghost Ships caught"], ["school", "fish schools netted"], ["whale", "visits to Old Blue"], ["crates", "crates fished up"]]:
		if int(deeds.get(row[0], 0)) > 0:
			deed_text += ("" if deed_text == "" else ",  ") + str(int(deeds[row[0]])) + " " + str(row[1])
	if deed_text != "":
		text += "\nSea deeds:  " + deed_text + "\n"
	var dash_medals: int = 0
	var dash_tried: bool = false
	for dk in deeds:
		if str(dk).begins_with("dash_"):
			dash_tried = true
			if int(deeds[dk]) >= DASH_COINS:
				dash_medals += 1
	if dash_tried:
		text += "\nCoin Dash gold medals:  " + str(dash_medals) + " of 16" + ("    best on this island: " + str(_dash_best()) + " of " + str(DASH_COINS) if mode == "island" else "") + "\n"
	if deckhands > 0:
		var gifts: Array = ["teal Swift", "purple Tough", "green Strong", "yellow Lucky", "red Brave", "blue Swift"]
		text += "\nDeckhand talents:  " + ", ".join(PackedStringArray(gifts.slice(0, mini(deckhands, 6)))) + "\n"
	if int(deeds.get("friends", 0)) > 0:
		text += "\nAnimal friends made:  " + str(int(deeds["friends"])) + ("   (" + str(FRIENDS_FOR_HAT) + " wins the bunny ears)" if int(deeds["friends"]) < FRIENDS_FOR_HAT else "") + "     Kinds of animal:  " + str(animal_kinds()) + " of " + str(ANIMAL_KINDS.size()) + "\n"
	# these share one block of three lines, so the log stays short; each part shows once it has something to say
	var tally: String = ""
	var pair: PackedStringArray = PackedStringArray()
	if prize_hats_won() > 0:
		pair.append("Prize hats won:  " + str(prize_hats_won()) + " of " + str(PRIZE_HATS.size()))
	if bones_found() > 0:
		pair.append("Golden bones dug up:  " + str(bones_found()) + " of " + str(BONE_TOTAL))
	if int(deeds.get("pearls", 0)) > 0:
		pair.append("Pearls:  " + str(int(deeds["pearls"])))
	if sunken_found() > 0:
		pair.append("Sunken chests:  " + str(sunken_found()))
	if int(deeds.get("turtles", 0)) > 0:
		pair.append("Turtle nests:  " + str(int(deeds["turtles"])))
	if pair.size() > 0:
		tally += "     ".join(pair) + "\n"
	pair = PackedStringArray()
	if hazards_done() > 0 or int(deeds.get("golden", 0)) > 0:
		pair.append("Hazard chests opened:  " + str(hazards_done()) + " of " + str(HAZARDS.size()))
		pair.append("Golden star friends:  " + str(int(deeds.get("golden", 0))))
	if int(deeds.get("sweet_days", 0)) > 0:
		pair.append("Lost sweet days:  " + str(int(deeds["sweet_days"])))
	if int(deeds.get("clutch", 0)) > 0:
		pair.append("Dinosaur egg days:  " + str(int(deeds["clutch"])) + (" (" + str(CLUTCHES_FOR_HAT) + " win the eggshell cap)" if int(deeds["clutch"]) < CLUTCHES_FOR_HAT and int(deeds.get("sweet_days", 0)) == 0 else ""))  # the hint gives way to the sweets count: the line is full
	if pair.size() > 0:
		tally += "     ".join(pair) + "\n"
	if things_built() > 0:
		tally += "Things built by the landing:  " + str(things_built()) + " of " + str(BUILDS.size()) + ("   (14 win the builder's hard hat)" if things_built() < 14 else "") + ("     Fallen star days:  " + str(int(deeds["star_days"])) if int(deeds.get("star_days", 0)) > 0 else "") + "\n"
	elif int(deeds.get("star_days", 0)) > 0:
		tally += "Fallen star days:  " + str(int(deeds["star_days"])) + "\n"
	if tally != "":
		text += "\n" + tally
	text += "\nFame:  " + str(fame()) + " stars   (see the fame board on Pup's Cove)\n"
	text += "\nTab closes the log"
	hud.set_log(text)


# ---------------------------------------------------------------- ship menu

func _set_paused(on: bool) -> void:
	paused = on
	if on:
		Engine.time_scale = 0.0
		menu_open = true
		erase_armed = false
		_show_pause()
	else:
		Engine.time_scale = 1.0
		menu_open = false
		hud.hide_menu()


func _show_pause() -> void:
	var text: String = "M A I N   M E N U     (Esc, P or E goes back to the game.  It saves by itself.  Alt+F4 quits.)\n"
	text += "[N]  Name your dog  -  now: " + hud.dog_name + "\n"
	text += "[B]  Name your ship  -  now: the " + hud.ship_name + "\n"
	text += "[G]  Gentle mode  -  " + ("ON. Creatures leave Max alone much longer after a bump" if gentle else "off. Turn it on if the creatures feel too rough") + "\n"
	text += "[M]  Music  -  on or off\n"
	text += "[+]  Mouse speed up  -  now " + str(mouse_speed) + " of 9\n"
	text += "[-]  Mouse speed down\n"
	text += "[F11]  Full screen  -  on or off\n"
	text += "[V]  Graphics  -  " + ("FAST. Runs smoother on a slower PC" if gfx == 0 else "best looking. Switch to fast if the game feels slow") + "\n"
	text += "[F2]  Report a bug  -  type what went wrong. A picture of the screen is saved too\n"
	if erase_armed:
		text += "[0]  PRESS 0 AGAIN to erase everything  -  Esc keeps your game\n"
	else:
		text += "[0]  Start a brand new game  -  erases this adventure and starts over on Pup's Cove\n"

	text += "Gamepad: sticks, A jump, X dog, Y crew, B clacker, LB whistle, RB bark, Start pause, D-pad up snack, down pet, left ride, right ship (in its menu: D-pad, A, B).\n"
	text += "BADGES  " + str(badges.size()) + " of " + str(BADGES.size())
	for row in BADGES:
		if badges.has(row[0]):
			text += "\n[X]  " + str(row[0])
		else:
			text += "\n[  ]  " + str(row[0]) + ": " + str(row[1])
	hud.show_menu(text)


func _start_naming(what: String) -> void:
	naming = what
	var text: String = "What is your dog called?"
	var current: String = hud.dog_name
	if what == "ship":
		text = "What is your ship called?"
		current = hud.ship_name
	hud.ask_text(text + "\n\nType a name and press Enter.\nEsc goes back.", current, 14)


# A menu row was clicked: do what its key would do.
func _on_menu_key(code: int) -> void:
	sfx.play("click")
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = code as Key
	ev.keycode = code as Key
	ev.pressed = true
	_unhandled_input(ev)


# F2: Max or a grown-up types what went wrong. The game saves the note, a picture of
# the screen and what was going on, in a bug-reports folder next to the game.
func _start_bug_report() -> void:
	bug_image = null
	if DisplayServer.get_name() != "headless":
		bug_image = get_viewport().get_texture().get_image()
	bug_was_paused = paused
	if not paused:
		_set_paused(true)
	naming = "bug"
	hud.ask_text("REPORT A BUG\n\nWhat went wrong? Type it here and press Enter.\nA picture of the screen is saved with your note.\nEsc goes back without saving.", "", 240)


# F3: a photo of the world with nothing written over it, saved in the Pictures folder.
func _take_photo() -> void:
	if photo_busy or DisplayServer.get_name() == "headless":
		return
	photo_busy = true
	hud.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var picture: Image = get_viewport().get_texture().get_image()
	hud.visible = true
	photo_busy = false
	var folder: String = "user://photos-test"
	var where: String = "the test photos folder"
	if save_path == "user://save.json":
		folder = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Full Sail")
		where = "your Pictures folder, in \"Full Sail\""
		if folder == "Full Sail" or DirAccess.make_dir_recursive_absolute(folder) != OK:
			folder = OS.get_executable_path().get_base_dir().path_join("photos")
			where = "the photos folder next to the game"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder) if folder.begins_with("user://") else folder)
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path: String = folder.path_join("full-sail-" + stamp + ".png")
	if picture != null and picture.save_png(path) == OK:
		sfx.play("click")
		hud.message("Snap! Photo saved in " + where + ".", 5.0)
		print("PHOTO saved ", path)
	else:
		hud.message("The photo could not be saved.", 4.0)
		print("PHOTO failed ", path)


func bug_folder() -> String:
	if save_path != "user://save.json":
		return "user://bug-reports-test"
	var beside: String = OS.get_executable_path().get_base_dir().path_join("bug-reports")
	if DirAccess.make_dir_recursive_absolute(beside) == OK:
		return beside
	return "user://bug-reports"


func file_bug(note: String) -> String:
	var folder: String = bug_folder()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder) if folder.begins_with("user://") else folder)
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var base: String = folder.path_join("bug-" + stamp)
	var text: String = "FULL SAIL BUG REPORT\n"
	text += "Note: " + (note.strip_edges() if note.strip_edges() != "" else "(no note typed)") + "\n"
	text += "When: " + Time.get_datetime_string_from_system() + "\n"
	text += "Version: " + VERSION + "\n"
	text += "Mode: " + mode + "   Island: " + island_id + "   Day " + str(day_number) + "  time " + str(snappedf(time_of_day, 0.01)) + "\n"
	text += "Tutorial step: " + str(tutorial_step) + "   Gentle: " + str(gentle) + "   Gamepad used: " + str(pad_used) + "\n"
	text += "Gold: " + str(gold) + "   Snacks: " + str(snacks) + "/" + str(max_snacks) + "   Deckhands: " + str(deckhands) + "\n"
	if player != null and is_instance_valid(player):
		text += "Max: hearts " + str(player.hearts) + "  at " + str(player.global_position.snapped(Vector3(0.1, 0.1, 0.1))) + "  riding " + str(player.riding) + "\n"
	if dog != null and is_instance_valid(dog):
		text += "Biscuit: level " + str(dog_level()) + "  energy " + str(dog.hp) + "/" + str(dog.max_hp) + "  doing: " + str(dog.state) + "  at " + str(dog.global_position.snapped(Vector3(0.1, 0.1, 0.1))) + "\n"
	text += "Upgrades: " + str(upgrades.keys()) + "\n"
	text += "Crew: " + str(crew.keys()) + "\n"
	var counts: String = ""
	for key in found.keys():
		counts += str(key) + " " + str(found[key].size()) + ", "
	text += "Treasure found: " + counts + "\n"
	text += "Goal text: " + hud.hint_label.text + "\n"
	text += "Aim text: " + hud.target_label.text + "\n"
	text += "Status: " + hud.stats_label.text.replace("\n", " | ") + "\n"
	text += "Window: " + str(DisplayServer.window_get_size()) + "  mode " + str(DisplayServer.window_get_mode()) + "  frames per second " + str(Engine.get_frames_per_second()) + "\n"
	text += "Graphics: " + RenderingServer.get_video_adapter_name() + "\n"
	text += "Last messages, oldest first:\n"
	for line in hud.history:
		text += "  " + str(line) + "\n"
	var f: FileAccess = FileAccess.open(base + ".txt", FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(text)
	f.close()
	if bug_image != null:
		bug_image.save_png(base + ".png")
		bug_image = null
	# Real games also send the report online, so it arrives whichever PC it was written on.
	# Tests never send (they use a test save), except with the test hook --sendreport.
	if save_path == "user://save.json" or _arg("--sendreport"):
		var updater = get_parent().get_node_or_null("Updater") if get_parent() != null else null
		if updater != null:
			updater.send_report(text)
	return base + ".txt"


func _on_name_entered(text: String) -> void:
	if naming == "":
		return
	if naming == "bug":
		var saved: String = file_bug(text)
		naming = ""
		hud.stop_asking()
		if bug_was_paused:
			_show_pause()
		else:
			_set_paused(false)
		if saved != "":
			hud.message_now("Thank you! Your bug report was saved.", 4.0)
		else:
			hud.message_now("Sorry, the bug report could not be saved.", 4.0)
		return
	set_pet_name(naming, text)
	naming = ""
	hud.stop_asking()
	save_game()
	_show_pause()


func set_pet_name(what: String, text: String) -> void:
	var clean: String = text.strip_edges().replace("\n", " ").left(14)
	if clean == "":
		return
	if what == "dog":
		hud.dog_name = clean
	else:
		if clean.to_lower().begins_with("the "):
			clean = clean.substr(4).strip_edges()
		if clean == "":
			return
		hud.ship_name = clean
	hud._refresh_keys()
	_apply_names(self)


# Signs and the ship's nameplate are 3D text: keep them in step with the names.
func _apply_names(node: Node) -> void:
	if node is Label3D:
		if not node.has_meta("raw"):
			if node.text.contains("Biscuit") or node.text.contains("MARLIN") or node.text.contains("Marlin"):
				node.set_meta("raw", node.text)
		if node.has_meta("raw"):
			node.text = hud.n(str(node.get_meta("raw")))
	for child in node.get_children():
		_apply_names(child)


func _show_title() -> void:
	menu_open = true
	title_open = true
	if player != null:
		title_yaw = player.yaw
	menu_items = []
	var text: String = "F U L L   S A I L\n\nCaptain Max and Biscuit's Treasure Voyage\n\n\n"
	if tutorial_step > 0:
		var have: int = 0
		var all_count: int = 0
		for def in Data.islands():
			if def.has("secret") and not has_crown():
				continue
			if def.has("far") and not upgrades.has("galleon"):
				continue
			all_count += def["treasures"].size()
			have += found.get(def["id"], []).size()
		text += "Welcome back! Rank: " + rank_name(have) + ".  Treasure found: " + str(have) + " of " + str(all_count) + "\n\n"
	text += "Press E to play\n\n\n"
	text += "Explore islands, send Biscuit after treasure,\nhire a crew, and sail to new lands.\n\n"
	text += "P pauses. Max can name his dog and ship there.\nM turns the music on and off.   Alt+F4 quits.\n\nVersion " + VERSION
	hud.show_menu(text)


# The ending gets its own screen and waits for E, so there is time to read it.
func _show_ending() -> void:
	menu_open = true
	title_open = true
	menu_items = []
	var text: String = "THE FIRST CAPTAIN'S CROWN IS YOURS!\n\n\n"
	text += "Captain Max and Biscuit are the greatest\ntreasure hunters on the sea!\n\n"
	text += "Treasure found: " + str(total_found()) + "     Gold: " + str(gold) + "     Day " + str(day_number) + "\n\n\n"
	text += "This game was made for Max, with love.\n\n\n"
	text += "The voyage is not over. Look at your chart:\na secret island, Starfall Atoll, has appeared!\n\n\n"
	text += "Press E to keep exploring"
	hud.show_menu(text)
	hud.message_hold("THE FIRST CAPTAIN'S CROWN IS YOURS! A secret island, Starfall Atoll, has appeared on the chart!", 12.0, 8.0)


func _more_ship_note() -> String:
	if crew_slots() >= 6:
		return ""
	return " (a bigger ship carries more)"


func _open_menu() -> void:
	menu_open = true
	menu_sold = {}
	erase_armed = false
	_refresh_menu()


func _close_menu() -> void:
	if title_open and player != null and mode == "island":
		player.yaw = title_yaw  # the title view turned slowly; face the way Max was facing
	title_open = false
	if menu_open:
		menu_open = false
		hud.hide_menu()


func _refresh_menu() -> void:
	menu_items = []
	var text: String = "THE MARLIN\nGold: " + str(gold) + "\n"
	if tutorial_step >= 8:
		menu_items.append("sail")
		text += "\n[1]  Set sail"
	else:
		menu_items.append("locked")
		text += "\n[1]  Set sail  (bring 5 treasures aboard first)"
	if deckhands < crew_slots():
		menu_items.append("deckhand")
		text += "\n[" + str(menu_items.size()) + "]  Hire a deckhand  -  " + str(DECKHAND_COST) + " gold.  Press G to send them. Have " + str(deckhands) + " of " + str(crew_slots()) + ("   HIRED!" if menu_sold.has("deckhand") else "")
	elif menu_sold.has("deckhand"):
		menu_items.append("sold")
		text += "\n[" + str(menu_items.size()) + "]  Deckhands: " + str(deckhands) + " of " + str(crew_slots()) + "  -  HIRED! The ship is full" + _more_ship_note()
	else:
		# Always takes number 2, so the numbers below never move
		menu_items.append("sold")
		text += "\n[" + str(menu_items.size()) + "]  Deckhands: " + str(deckhands) + " of " + str(crew_slots()) + "  -  the ship is full" + _more_ship_note()
	var more_later: int = 0
	# Ships come first so Max can always see how to get a bigger one
	var shop: Array = []
	for up in Data.upgrades():
		if up[0] == "brigantine" or up[0] == "galleon":
			shop.append(up)
	for up in Data.upgrades():
		if up[0] != "brigantine" and up[0] != "galleon":
			shop.append(up)
	for up in shop:
		if upgrades.has(up[0]):
			if menu_sold.has(up[0]) and menu_items.size() < 9:
				# Keeps its number until the menu closes, so the list never shuffles under Max's fingers
				menu_items.append("sold")
				text += "\n[" + str(menu_items.size()) + "]  " + str(up[1]) + "  -  BOUGHT!"
			continue
		if up[0] == "galleon" and (not upgrades.has("brigantine") or menu_sold.has("brigantine")):
			continue
		if (up[0] == "keel" or up[0] == "stormsails") and (not upgrades.has("galleon") or menu_sold.has("galleon")):
			continue  # Galleon parts only show once Max sails the Galleon
		if menu_items.size() >= 9:
			more_later += 1
			continue
		menu_items.append(up[0])
		text += "\n[" + str(menu_items.size()) + "]  " + str(up[1]) + "  -  " + str(up[2]) + " gold.  " + str(up[3])
	if more_later > 0:
		text += "\n       (" + str(more_later) + " more for sale once you buy some of these)"
	var owned: String = ""
	for up in Data.upgrades():
		if upgrades.has(up[0]):
			if owned != "":
				owned += ",  "
			owned += str(up[1])
	for row in Data.crew():
		if crew.has(row[0]):
			if owned != "":
				owned += ",  "
			owned += str(row[1])
	if owned != "":
		text += "\n\nAlready aboard:  " + owned
	if tutorial_step >= 9:
		text += "\n" + wish_text()
	if is_night:
		text += "\n\n[R]  Rest aboard until morning"
	else:
		text += "\n\n[R]  Rest aboard until nightfall  (some things only happen at night)"
	text += "\n[C]  Change the sail colour  (now: " + str(SAILS[sail_color][0]) + ")"
	text += "\n[Z]  Change the sail emblem  (now: " + str(EMBLEMS[sail_emblem]) + ")"
	text += "\n[J]  Change Max's hat  (now: " + str(HATS[hat_style]) + ";  prize hats " + str(prize_hats_won()) + " of " + str(PRIZE_HATS.size()) + ")"
	text += "\n[0]  Start a brand new game"
	if erase_armed:
		text += "  (press 0 again to erase everything!)"
	text += "\n\nPress a number to choose. E closes this menu."
	if pad_used and menu_items.size() > 0:
		menu_cursor = clampi(menu_cursor, 0, menu_items.size() - 1)
		text = text.replace("\n[" + str(menu_cursor + 1) + "]", "\n>> [" + str(menu_cursor + 1) + "]")
		text += "\nGamepad: D-pad up and down to pick, A to choose, B to close."
	hud.show_menu(text)


func _menu_choice(index: int) -> void:
	if index < 0 or index >= menu_items.size():
		return
	var item: String = menu_items[index]
	if item == "sail":
		set_sail()
		return
	if item == "locked":
		hud.message("Bring 5 treasures aboard first.", 2.5)
		return
	if item == "deckhand":
		if gold < DECKHAND_COST:
			hud.message("Not enough gold for that yet.", 2.5)
			return
		gold -= DECKHAND_COST
		deckhands += 1
		menu_sold["deckhand"] = true
		_spawn_helper(deckhands - 1)
		sfx.play("coin")
		save_game()
		hud.message("A deckhand joins!  " + str(DogScript.TALENTS[(deckhands - 1) % 6]) + ".  Press G to send the deckhands.", 6.0)
		print("DECKHAND talent ", DogScript.TALENTS[(deckhands - 1) % 6])
		tip("heavy", "some treasure is HEAVY. Biscuit can only lift it while deckhands stand close to Max.")
		_refresh_menu()
		return
	erase_armed = false
	_buy(item)
	_refresh_menu()


func _rest() -> void:
	if is_night:
		time_of_day = 0.03
		day_number += 1
		day_found0 = -1  # the day report starts afresh
		hud.message("Max and Biscuit sleep until morning.", 4.0)
	else:
		time_of_day = NIGHT_START + 0.05
		hud.message("Max and Biscuit nap until nightfall.", 4.0)
	_update_sky()
	is_night = daylight < 0.35
	sfx.play("night")
	_close_menu()


func _buy(upgrade_id: String) -> void:
	for up in Data.upgrades():
		if up[0] == upgrade_id:
			if gold < int(up[2]):
				hud.message("Not enough gold for that yet.", 2.5)
				return
			gold -= int(up[2])
			upgrades[upgrade_id] = true
			menu_sold[upgrade_id] = true
			_apply_upgrades()
			save_game()
			hud.message("Bought: " + str(up[1]) + "!", 3.0)
			sfx.play("coin")
			return


func _apply_upgrades() -> void:
	max_snacks = 5
	if upgrades.has("pouch"):
		max_snacks = 8
	if deeds.has("sweet_bag"):
		max_snacks += 1  # the prize for three days of lost sweets on Pumpkin Hollow
	dog.max_hp = dog.BASE_HP
	if upgrades.has("train1"):
		dog.max_hp = 8
	dog.carry_speed = 5.5
	if upgrades.has("train2"):
		dog.carry_speed = 8.5
	dog.max_hp += dog_level() - 1
	dog.hp = dog.max_hp
	dog.dress(dog_level())
	snacks = max_snacks
	player.MAX_HEARTS = 3
	if upgrades.has("coat"):
		player.MAX_HEARTS = 5
	player.hearts = player.MAX_HEARTS
	player.set_feather(upgrades.has("feather"))
	player.set_parrot(upgrades.has("parrot"))


func _erase_game() -> void:
	gold = 0
	shells = 0
	upgrades = {}
	crew = {}
	deckhands = 0
	badges = {}
	badge_queue = []
	defeated_total = 0
	beetles = 0
	race_best = 0.0
	tips = {}
	dog_xp = 0
	bottles = {}
	hud.dog_name = "Biscuit"
	hud.ship_name = "Marlin"
	deeds = {}
	wish = {"day": 0, "kind": "", "need": 0, "done": 0, "paid": false}
	sail_emblem = 0
	hat_style = 0
	player.set_hat(0)
	found = {}
	shells_taken = {}
	tutorial_step = 0
	hud.set_help(true)
	day_number = 1
	time_of_day = 0.06
	player.walked = 0.0
	_apply_upgrades()
	_enter_island("cove")
	save_game()
	hud.message("A brand new adventure begins!", 4.0)


# ---------------------------------------------------------------- saving

func save_game() -> void:
	var save_began: int = Time.get_ticks_msec()
	_save_game_now()
	last_save_ms = Time.get_ticks_msec() - save_began
	last_save_at = hitch_clock
	if last_save_ms > 30:
		print("SAVE slow ", last_save_ms, " ms")


func _save_game_now() -> void:
	_check_badges()
	var data: Dictionary = {
		"version": 1,
		"badges": badges.keys(),
		"dog_xp": dog_xp,
		"mouse_speed": mouse_speed,
		"gfx": gfx,
		"gentle": gentle,
		"sail_color": sail_color,
		"sail_emblem": sail_emblem,
		"hat": hat_style,
		"race_best": race_best,
		"beetles": beetles,
		"tips": tips.keys(),
		"whale_day": int(tips.get("whale_day", 0)),
		"ghost_day": int(tips.get("ghost_day", 0)),
		"turtle_day": int(tips.get("turtle_day", 0)),
		"wish": wish,
		"deeds": deeds,
		"defeated_total": defeated_total,
		"gold": gold,
		"upgrades": upgrades.keys(),
		"crew": crew.keys(),
		"deckhands": deckhands,
		"bottles": bottles.keys(),
		"dog_name": hud.dog_name,
		"ship_name": hud.ship_name,
		"found": found,
		"shells_taken": shells_taken,
		"island": island_id,
		"tutorial_step": tutorial_step,
		"day": day_number,
		"time": time_of_day,
	}
	# Write to a spare file first, then swap it in, keeping the last good save as a backup.
	# If the power goes out mid-save, Max's adventure is not lost.
	var text: String = JSON.stringify(data)
	var f: FileAccess = FileAccess.open(save_path + ".new", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(text)
	f.close()
	var dir: DirAccess = DirAccess.open("user://")
	if dir == null:
		return
	var save_name: String = save_path.get_file()
	if dir.file_exists(save_name):
		# Only a good save becomes the backup; a broken one is thrown away
		if typeof(_read_save(save_path)) == TYPE_DICTIONARY:
			if dir.file_exists(save_name + ".bak"):
				dir.remove(save_name + ".bak")
			dir.rename(save_name, save_name + ".bak")
		else:
			dir.remove(save_name)
	if dir.rename(save_name + ".new", save_name) != OK:
		# Could not swap: write the save directly, as before
		var direct: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
		if direct != null:
			direct.store_string(text)
			direct.close()


func _read_save(path: String):
	if not FileAccess.file_exists(path):
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var reader: JSON = JSON.new()
	var ok: bool = reader.parse(f.get_as_text()) == OK
	f.close()
	if not ok:
		return null
	return reader.data


func load_game() -> void:
	var parsed = _read_save(save_path)
	if typeof(parsed) != TYPE_DICTIONARY:
		# The main save is missing or broken: fall back to the backup
		parsed = _read_save(save_path + ".bak")
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	gold = int(parsed.get("gold", 0))
	tutorial_step = int(parsed.get("tutorial_step", 0))
	day_number = int(parsed.get("day", 1))
	time_of_day = float(parsed.get("time", 0.06))
	island_id = str(parsed.get("island", "cove"))
	upgrades = {}
	for up in parsed.get("upgrades", []):
		upgrades[str(up)] = true
	deckhands = int(parsed.get("deckhands", 0))
	badges = {}
	for b in parsed.get("badges", []):
		badges[str(b)] = true
	defeated_total = int(parsed.get("defeated_total", 0))
	dog_xp = int(parsed.get("dog_xp", 0))
	mouse_speed = clampi(int(parsed.get("mouse_speed", 5)), 1, 9)
	gfx = clampi(int(parsed.get("gfx", -1)), -1, 1)
	if env != null and sun != null:
		_apply_gfx()
	gentle = bool(parsed.get("gentle", false))
	sail_color = clampi(int(parsed.get("sail_color", 0)), 0, SAILS.size() - 1)
	sail_emblem = clampi(int(parsed.get("sail_emblem", 0)), 0, EMBLEMS.size() - 1)
	hat_style = clampi(int(parsed.get("hat", 0)), 0, HATS.size() - 1)
	player.set_hat(hat_style)
	race_best = float(parsed.get("race_best", 0.0))
	deeds = {}
	var saved_deeds = parsed.get("deeds", null)
	if saved_deeds is Dictionary:
		for dk in saved_deeds:
			deeds[str(dk)] = int(saved_deeds[dk])
	if not hat_owned(hat_style):
		hat_style = 0
		player.set_hat(0)
	var saved_wish = parsed.get("wish", null)
	if saved_wish is Dictionary and saved_wish.has("kind"):
		wish = {"day": int(saved_wish.get("day", 0)), "kind": str(saved_wish.get("kind", "")), "need": int(saved_wish.get("need", 0)), "done": int(saved_wish.get("done", 0)), "paid": bool(saved_wish.get("paid", false))}
	beetles = int(parsed.get("beetles", 0))
	tips = {}
	for t in parsed.get("tips", []):
		if str(t) == "whale_day" or str(t) == "ghost_day" or str(t) == "turtle_day":
			continue
		tips[str(t)] = true
	if int(parsed.get("ghost_day", 0)) > 0:
		tips["ghost_day"] = int(parsed.get("ghost_day", 0))
	if int(parsed.get("turtle_day", 0)) > 0:
		tips["turtle_day"] = int(parsed.get("turtle_day", 0))
	if int(parsed.get("whale_day", 0)) > 0:
		tips["whale_day"] = int(parsed.get("whale_day", 0))
	bottles = {}
	for b in parsed.get("bottles", []):
		bottles[str(b)] = true
	hud.dog_name = str(parsed.get("dog_name", "Biscuit")).left(14)
	hud.ship_name = str(parsed.get("ship_name", "Marlin")).left(14)
	if hud.dog_name == "":
		hud.dog_name = "Biscuit"
	if hud.ship_name == "":
		hud.ship_name = "Marlin"
	crew = {}
	for member in parsed.get("crew", []):
		crew[str(member)] = true
	found = {}
	var saved_found = parsed.get("found", {})
	if typeof(saved_found) == TYPE_DICTIONARY:
		for key in saved_found:
			var names: Array = []
			for n in saved_found[key]:
				names.append(str(n))
			found[str(key)] = names
	shells_taken = {}
	var saved_shells = parsed.get("shells_taken", {})
	if typeof(saved_shells) == TYPE_DICTIONARY:
		for key in saved_shells:
			var indexes: Array = []
			for n in saved_shells[key]:
				indexes.append(int(n))
			shells_taken[str(key)] = indexes
	if tutorial_step >= 1:
		shells = 5


# ---------------------------------------------------------------- actions

# Picks today's wish the first time it is asked for each day, and words it for the sea chart.
func wish_text() -> String:
	if int(wish["day"]) != day_number:
		var kinds: Array = [["crates", 3], ["whale", 1], ["creature", 4], ["ghost", 1], ["crates", 4], ["creature", 6], ["turtle", 1]]
		var treasure_left: int = 0
		for idef in open_islands():
			if can_land(idef):
				treasure_left += idef["treasures"].size() - found.get(idef["id"], []).size()
		if treasure_left >= 2:
			kinds.append(["treasure", 2])
			kinds.append(["treasure", 1])
		if total_found() >= 10:
			# seasoned captains also get wishes about the islands' animals and Coin Dash flags
			kinds.append(["pal", 2])
			kinds.append(["dashrun", 1])
			kinds.append(["trick", 3])
			kinds.append(["row", 1])
			kinds.append(["pearl", 2])
			if int(deeds.get("turtles_cove", 0)) != day_number:
				kinds.append(["hatch", 1])
			if int(deeds.get("golden_day", 0)) != day_number:
				kinds.append(["goldstar", 1])
		if far_ready() and int(deeds.get("longneck_day", 0)) != day_number:
			kinds.append(["longneck", 1])
		if far_ready() and int(deeds.get("ptero_day", 0)) != day_number:
			kinds.append(["ptero", 1])
		if found.has("starfall") and int(deeds.get("stars_day", 0)) != day_number:
			kinds.append(["starhunt", 1])
		if int(deeds.get("friends", 0)) >= 3 and int(deeds.get("gang_day", 0)) != day_number:
			kinds.append(["gang", 1])
		if found.has("spooky") and int(deeds.get("sweets_day", 0)) != day_number:
			kinds.append(["sweethunt", 1])
		if crew.has("fisher"):
			kinds.append(["school", 2])
			kinds.append(["school", 3])
		var pick: Array = kinds[(day_number * 7 + 3) % kinds.size()]
		if int(tips.get(str(pick[0]) + "_day", 0)) == day_number:
			pick = ["crates", 3]  # that visit already happened today
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--wish="):
				pick = [a.substr(7), 1]  # test hook
		wish = {"day": day_number, "kind": pick[0], "need": pick[1], "done": 0, "paid": false}
	if bool(wish["paid"]):
		return "Keeper's wish: done for today!"
	var what: String = ""
	match str(wish["kind"]):
		"crates":
			what = "fish " + str(wish["need"]) + (" crate" if int(wish["need"]) == 1 else " crates") + " out of the sea"
		"whale":
			what = "say hello to Old Blue the whale"
		"ghost":
			what = "catch the Ghost Ship tonight"
		"turtle":
			what = "keep Mossback the giant turtle company"
		"longneck":
			what = "visit Longneck the sea dinosaur in the Far Sea"
		"ptero":
			what = "catch a pterosaur's present on Fossil Dunes"
		"starhunt":
			what = "find all five fallen stars on Starfall Atoll"
		"gang":
			what = "make friends with every animal on one island in a single visit"
		"sweethunt":
			what = "find all five lost sweets on Pumpkin Hollow"
		"creature":
			what = "help Biscuit beat " + str(wish["need"]) + " creatures"
		"treasure":
			what = "bring " + str(wish["need"]) + (" treasure" if int(wish["need"]) == 1 else " treasures") + " to the ship"
		"pal":
			what = "make friends with " + str(wish["need"]) + (" shy animal" if int(wish["need"]) == 1 else " shy animals")
		"dashrun":
			what = "run a Coin Dash on any island"
		"trick":
			what = "pet Biscuit [T] for " + str(wish["need"]) + " tricks"
		"goldstar":
			what = "make friends with today's golden star animal"
		"row":
			what = "help Biscuit beat 3 creatures in a row"
		"hatch":
			what = "see a nest of baby turtles safely to the sea (Pup's Cove has one)"
		"pearl":
			what = "wade out for " + str(wish["need"]) + (" pearl" if int(wish["need"]) == 1 else " pearls") + " in the shallows"
		"school":
			what = "net " + str(wish["need"]) + (" school" if int(wish["need"]) == 1 else " schools") + " of fish"
	var count: String = ""
	if int(wish["need"]) > 1:
		count = "  (" + str(wish["done"]) + " of " + str(wish["need"]) + ")"
	var next_pay: int = 60
	if int(deeds.get("streak_day", 0)) == day_number - 1:
		next_pay = mini(60 + 10 * int(deeds.get("streak", 0)), 100)
	return "Keeper's wish: " + what + count + ", for " + str(next_pay) + " gold"


# Seasoned captains see the keeper's wish as their goal at sea in place of the sailing lesson.
func _sea_hint() -> void:
	if mode == "sea" and total_found() >= 10:
		hud.set_hint(wish_text())


func wish_event(kind: String) -> void:
	deeds[kind] = int(deeds.get(kind, 0)) + 1
	wish_text()
	if bool(wish["paid"]) or str(wish["kind"]) != kind:
		return
	wish["done"] = int(wish["done"]) + 1
	if int(wish["done"]) < int(wish["need"]):
		_sea_hint()
		if mode == "island":
			hud.message("Keeper's wish: " + str(wish["done"]) + " of " + str(wish["need"]) + " done.", 3.0)
		return
	wish["paid"] = true
	deeds["wish"] = int(deeds.get("wish", 0)) + 1
	_sea_hint()
	# Wishes granted on days in a row pay a little more each day
	var streak: int = 1
	if int(deeds.get("streak_day", 0)) == day_number - 1:
		streak = int(deeds.get("streak", 0)) + 1
	deeds["streak"] = streak
	deeds["streak_day"] = day_number
	var pay: int = mini(60 + 10 * (streak - 1), 100)
	gold += pay
	sfx.play("fanfare")
	var row_text: String = ""
	if streak > 1:
		row_text = " That is " + str(streak) + " days in a row!"
	hud.message("The lighthouse keeper's wish came true!  +" + str(pay) + " gold." + row_text + " A new wish comes tomorrow.", 8.0, true)
	print("WISH done ", kind, " gold ", gold, " pay ", pay, " deeds ", deeds)


func add_gold(amount: int, text: String) -> void:
	gold += amount
	sfx.play("coin")
	hud.message(text, 3.0)


# The two great prizes cannot be taken while their guardian still stands.
func guardian_of(target):
	if target == null or not target.has_method("target_kind") or target.target_kind() == "fight":
		return null
	var want: String = ""
	if target.tname == "The First Captain's Crown":
		want = "boss"
	elif target.tname == "The Tempest Trident":
		want = "stormking"
	elif target.tname == "The Sleeping Sun":
		want = "starboss"
	elif target.tname == "The Giant's Wedding Ring":
		want = "queen"
	elif target.tname == "The Dragon's Hoard Chest":
		want = "drake"
	elif target.tname == "The Golden Gobstopper":
		want = "gummy"
	elif target.tname == "The Toymaker's Master Key":
		want = "tinbot"
	elif target.tname == "The Great Thunder Lizard Skull":
		want = "rex"
	elif target.tname == "The Great Pumpkin Crown":
		want = "pumpking"
	if want == "":
		return null
	for n in get_tree().get_nodes_in_group("targetable"):
		if n.has_method("stun") and n.alive and n.kind == want:
			return n
	return null


func command_dog() -> void:
	if current_target == null:
		# A click with nothing under the + still sends Biscuit to the closest job
		current_target = nearest_job(true)
	if current_target == null:
		hud.message("Aim the + at treasure, a dig spot, or a creature first.", 2.5)
		return
	var guard = guardian_of(current_target)
	if guard != null:
		var gname: String = guard.display_name()
		hud.message(gname.left(1).to_upper() + gname.substr(1) + " guards " + current_target.tname + "! Beat the boss first. Look for the big red dot on the round map.", 4.5)
		return
	if not _can_lift(current_target):
		return
	player.riding = false
	sfx.play("bark")
	dog.command(current_target)
	if current_target.has_method("target_kind") and current_target.target_kind() == "carry" and current_target.weight > 0:
		hud.message("Heave ho! The deckhands lift it onto Biscuit's back!", 3.0)


# Heavy treasure needs deckhands standing by to help Biscuit lift it.
func hands_ready() -> int:
	var count: int = 0
	for h in helpers:
		if is_instance_valid(h) and h.state == "follow":
			if h.global_position.distance_to(player.global_position) < 16.0:
				count += 1
	return count


func _can_lift(target) -> bool:
	if not target.has_method("target_kind") or target.target_kind() != "carry":
		return true
	if target.weight <= 0:
		return true
	# Deckhands still busy with an old job drop it and come to help with the lift
	var resting: int = 0
	for h in helpers:
		if not is_instance_valid(h):
			continue
		if h.state == "tired":
			resting += 1
		elif h.state != "follow" and h.carrying == null:
			h.recall()
	if hands_ready() >= target.weight:
		return true
	var text: String = "Too heavy! Biscuit needs " + str(target.weight) + " deckhands close by to lift it. You have " + str(hands_ready()) + " ready."
	if crew_slots() < target.weight:
		text += " A bigger ship carries more deckhands."
	elif resting > 0:
		text = "Too heavy just now! " + str(resting) + (" deckhand is" if resting == 1 else " deckhands are") + " worn out and resting. Wait a few seconds and click again. (It needs " + str(target.weight) + ", you have " + str(hands_ready()) + " ready.)"
	hud.message(text, 5.0)
	return false


func toggle_ride() -> void:
	if mode != "island" or menu_open:
		return
	if player.riding:
		player.riding = false
		hud.message("Max hops off.", 1.5)
		return
	if not upgrades.has("saddle"):
		hud.message("Biscuit needs a riding saddle first. The ship sells one.", 3.0)
		return
	if not dog.can_carry_rider():
		hud.message("Biscuit is busy right now.", 2.0)
		return
	if dog.global_position.distance_to(player.global_position) > 6.0:
		hud.message("Get closer to Biscuit, or whistle with Q.", 2.5)
		return
	player.riding = true
	sfx.play("bark")
	hud.message("Giddy up, Biscuit!", 2.0)


# Biscuit's big bark: creatures close to him spin dizzy for a few seconds.
func big_bark() -> int:
	if mode != "island" or menu_open:
		return 0
	if bark_cooldown > 0.0:
		hud.message("Biscuit is catching his breath. " + str(int(ceil(bark_cooldown))) + " seconds.", 1.5)
		return 0
	bark_cooldown = 12.0
	support_used = true
	tricks_tried["bark"] = true
	var bark_reach: float = 13.0
	var bark_time: float = 4.0
	if upgrades.has("bark2"):
		bark_reach = 18.0
		bark_time = 6.5
	sfx.play("bark")
	U.sparkle(self, dog.global_position + Vector3(0, 1.0, 0), Color(1.0, 1.0, 0.6))
	var count: int = 0
	for node in get_tree().get_nodes_in_group("targetable"):
		if node.has_method("stun") and node.is_awake():
			# Counts from Biscuit or from Max, whoever is closer, so a bark always helps the one in trouble
			var bark_d: float = minf(node.global_position.distance_to(dog.global_position), node.global_position.distance_to(player.global_position))
			if bark_d < bark_reach:
				node.stun(bark_time)
				count += 1
	if count > 0:
		hud.message("WOOF! " + str(count) + " dizzy! Send the crew in!", 2.5)
		player.jolt(0.2)
	else:
		hud.message("WOOF! Nothing close enough to scare.", 2.0)
	return count


# A good dog deserves a pat. It perks him up a little, too.
func pet_dog() -> bool:
	if mode != "island" or menu_open:
		return false
	if dog.global_position.distance_to(player.global_position) > 4.0:
		hud.message("Biscuit is too far away to pet. Whistle with Q.", 2.0)
		return false
	pets += 1
	U.sparkle(self, dog.global_position + Vector3(0, 1.2, 0), Color(1.0, 0.5, 0.7))
	sfx.play("yip")
	var lines: Array = ["Biscuit jumps for joy!", "Biscuit spins round and round!", "Biscuit rolls over for a belly rub!", "Biscuit does a happy flip!"]
	var text: String = lines[pets % lines.size()]
	var show: String = ["jump", "spin", "roll", "jump"][pets % 4]
	dog.do_trick(show)  # he really does it now
	print("TRICK ", show, " pets ", pets)
	wish_event("trick")
	if _arg("--tricks"):
		test_shot("trick_" + show, 0.45)
	if pet_cooldown <= 0.0 and dog.hp < dog.max_hp:
		pet_cooldown = 20.0
		dog.hp += 1
		if dog.state == "tired" and dog.hp >= 2:
			dog.state = "follow"
		text += "  +1 energy"
	# five tricks in a day and Biscuit is so happy he digs up a present, once a day
	if int(deeds.get("show_day", 0)) != day_number:
		if int(deeds.get("show_count_day", 0)) != day_number:
			deeds["show_count_day"] = day_number
			deeds["show_count"] = 0
		deeds["show_count"] = int(deeds["show_count"]) + 1
		if int(deeds["show_count"]) >= 5:
			deeds["show_day"] = day_number
			gold += 25
			float_text(dog.global_position + Vector3(0, 1.8, 0), "+25")
			sfx.play("dig")
			sfx.play("coin")
			text = "What a show!  Biscuit is so happy he digs up a present:  +25 gold"
			print("TRICK show present, gold ", gold)
			hud.message(text, 5.0)
			save_game()
			return true
	hud.message(text, 2.5)
	return true


func whistle() -> void:
	dog.recall()
	for h in helpers:
		if is_instance_valid(h):
			h.recall()
	support_used = true
	tricks_tried["whistle"] = true
	sfx.play("whistle")
	hud.message("Fweeet! Biscuit, come!", 1.5)


func toss_snack() -> void:
	if snacks <= 0:
		hud.message("Out of snacks! Restock at the ship.", 3.0)
		return
	if dog.global_position.distance_to(player.global_position) > 16.0:
		hud.message("Biscuit is too far away. Whistle with Q first.", 3.0)
		return
	if dog.hp >= dog.max_hp:
		hud.message("Biscuit is already full of energy.", 2.0)
		return
	snacks -= 1
	dog.heal()
	hud.message("Biscuit gobbles the snack and is ready to go!", 2.5)


func throw_decoy() -> void:
	if decoy_cooldown > 0.0:
		hud.message("The clacker isn't ready yet.", 1.5)
		return
	var cam: Camera3D = player.camera
	var origin: Vector3 = cam.global_position
	var dir: Vector3 = -cam.global_transform.basis.z
	var spot: Vector3 = player.global_position + Vector3(dir.x, 0, dir.z).normalized() * 14.0
	if dir.y < -0.05:
		var hit: Vector3 = origin + dir * (-origin.y / dir.y)
		var offset: Vector3 = hit - player.global_position
		offset.y = 0.0
		if offset.length() > 22.0:
			offset = offset.normalized() * 22.0
		spot = player.global_position + offset
	spot.y = 0.0
	decoy_pos = spot
	decoy.global_position = spot
	decoy.visible = true
	decoy_timer = 6.0
	decoy_cooldown = 9.0
	support_used = true
	tricks_tried["clacker"] = true


func player_knocked_out() -> void:
	player.respawn()
	var by: String = ""
	if player.last_cause == "lava":
		by = " by the lava"
	elif player.last_cause != "":
		by = " by the " + player.last_cause.trim_prefix("the ")
	hud.message_now("Max got knocked out" + by + " and woke up back at the ship. Hearts are full again.", 5.0)
	# The whole crew comes back with him, rested
	var spot: int = 0
	for mate in [dog] + helpers:
		if mate == null or not is_instance_valid(mate):
			continue
		mate.recall()
		mate.hp = mate.max_hp
		if mate.state == "tired":
			mate.state = "follow"
		mate.global_position = player.global_position + Vector3(-2.0 + 1.2 * float(spot), 0.5, 2.5)
		spot += 1


func clamp_to_island(body: Node3D, wade: float = 0.0) -> void:
	var p: Vector3 = body.global_position
	var flat: Vector2 = Vector2(p.x, p.z)
	if flat.length() > island_radius + wade:
		flat = flat.normalized() * (island_radius + wade)
		body.global_position = Vector3(flat.x, p.y, flat.y)


func nearest_buried(from_pos: Vector3, max_dist: float):
	var best = null
	var best_d: float = max_dist
	for t in treasures:
		if is_instance_valid(t) and t.is_buried():
			var d: float = from_pos.distance_to(t.global_position)
			if d < best_d:
				best_d = d
				best = t
	return best


# ---------------------------------------------------------------- events

func on_uncovered(_treasure) -> void:
	uncovered += 1
	add_dog_xp(1)
	sfx.play("thump" if _treasure.cover == "boulder" else "dig")
	sfx.play("sparkle")
	U.sparkle(self, _treasure.global_position + Vector3(0, 0.8, 0), Color(1.0, 0.9, 0.4))
	hud.message("Biscuit uncovered treasure!", 3.0)


func on_delivered(treasure) -> void:
	if not found.has(island_id):
		found[island_id] = []
	found[island_id].append(treasure.tname)
	wish_event("treasure")
	add_dog_xp(2)
	if treasure.night_only:
		_badge("Night Owl")
	if treasure.weight > 0:
		_badge("Heavy Lifter")
	var worth: int = treasure_gold()
	if treasure.weight > 0:
		worth *= 2
	gold += worth
	sfx.play("fanfare")
	float_text(cargo_pos + Vector3(0, 2.2, 0), "+" + str(worth))
	U.sparkle(self, cargo_pos + Vector3(0, 1.0, 0), Color(1.0, 0.85, 0.2))
	U.sparkle(self, cargo_pos + Vector3(0, 1.6, 0), treasure.color)
	_update_log()
	save_game()
	var new_rank: String = rank_name(total_found())
	if new_rank != rank_name(total_found() - 1) and treasure.tname != "The First Captain's Crown":
		hud.message("Treasure aboard: " + treasure.tname + "!  NEW RANK: " + new_rank.to_upper() + "!", 8.0, true)
		return
	if treasure.tname == "The First Captain's Crown":
		fireworks_left = 25.0
		_show_ending()
	elif island_id == "starfall" and island_found() >= island_total():
		fireworks_left = 25.0
		gold += 200
		save_game()
		hud.message("EVERY TREASURE ON STARFALL ATOLL! Captain Max has found the secret of the stars. There is no greater treasure hunter anywhere!  +200 gold", 20.0)
	elif island_found() >= island_total():
		fireworks_left = 8.0
		gold += 50
		save_game()
		hud.message("ALL TREASURE FOUND on this island! Three cheers for Captain Max and Biscuit!  +50 gold bonus", 10.0)
	else:
		hud.message("Treasure aboard: " + treasure.tname + "!  +" + str(worth) + " gold\n" + Data.lore(treasure.tname), 6.0, true)


# A gold number that floats up from where the gold was won and fades away.
func float_text(at: Vector3, text: String, color: Color = Color(1.0, 0.85, 0.25)) -> void:
	if mode != "island" or island == null:
		return
	var tag: Label3D = U.label3d(island, text, at, 72, color)
	tag.no_depth_test = true
	tag.outline_modulate = Color(0.25, 0.14, 0.02)
	# The words keep one size on screen however near or far they pop up (close ones used to fill the screen)
	tag.fixed_size = true
	tag.pixel_size = 0.0012
	var rise: Tween = tag.create_tween()
	rise.set_parallel(true)
	rise.tween_property(tag, "position:y", at.y + 1.9, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rise.tween_property(tag, "modulate:a", 0.0, 0.5).set_delay(0.8)
	rise.tween_property(tag, "outline_modulate:a", 0.0, 0.5).set_delay(0.8)
	rise.chain().tween_callback(tag.queue_free)
	floats_shown += 1
	if floats_shown == 1 and _arg("--floatshot"):
		test_view("float", at + Vector3(0.0, 1.0, 5.5), at + Vector3(0.0, 0.8, 0.0), 0.05)
	if floats_shown <= 8:
		print("FLOAT ", text, " at ", at.snapped(Vector3(0.1, 0.1, 0.1)))


# A beaten boss sets the whole crew jumping for joy, and Biscuit spins on the spot.
func _victory_party() -> void:
	sfx.play("cheer")
	player.jolt(0.5)
	if not paused:
		# the winning blow lands in slow motion for a moment
		Engine.time_scale = 0.4
		slow_until = Time.get_ticks_msec() + 700
		print("VICTORY slow motion")
	if dog != null and is_instance_valid(dog):
		dog.do_trick("spin")
	for ch in helpers:
		if is_instance_valid(ch):
			ch.cheer_time = 3.0
	print("VICTORY party, crew ", helpers.size())
	test_shot("victory_party", 0.3)
	test_shot("victory_party_2", 1.1)
	for hop in range(3):
		for h in helpers:
			if is_instance_valid(h) and h.is_on_floor():
				h.velocity.y = 7.5
		await get_tree().create_timer(0.75).timeout
		if mode != "island":
			return


func on_creature_defeated(creature) -> void:
	_day_marks()
	dog.hit_recent = 0.0
	var won_at: Vector3 = creature.global_position + Vector3(0, 1.4 * maxf(1.0, creature.big * 0.7), 0)
	float_text(won_at, "+30" if creature.kind == "goldbug" else ("+100" if creature.big > 1.6 else "+3"))
	defeated += 1
	gold += 3
	defeated_total += 1
	# Creatures beaten in quick succession make a streak, and each one in the streak pays a little more.
	var now_s: float = Time.get_ticks_msec() * 0.001
	if now_s - beat_at < 8.0:
		beat_row += 1
		var bonus: int = mini(beat_row, 5)
		gold += bonus
		float_text(won_at + Vector3(0, 0.7, 0), str(beat_row + 1) + " in a row!  +" + str(bonus), Color(1.0, 0.6, 0.25))
		sfx.play("chime")
		print("STREAK ", beat_row + 1, " in a row, bonus ", bonus, " gold ", gold)
		if beat_row == 2:
			wish_event("row")
	else:
		beat_row = 0
	beat_at = now_s
	wish_event("creature")
	add_dog_xp(1)
	if creature.kind == "boss":
		_badge("Snapjaw's Bane")
	_check_badges()
	U.sparkle(self, creature.global_position + Vector3(0, 0.8, 0), Color(1.0, 1.0, 1.0))
	sfx.play("defeat")
	var extra: String = ""
	if snacks < max_snacks and rng.randf() < 0.35:
		snacks += 1
		extra = "  It dropped a snack!"
	# A hurt captain sometimes finds a heart where a creature fell (always on his last heart)
	if player.hearts > 0 and player.hearts < player.MAX_HEARTS and (player.hearts == 1 or rng.randf() < 0.3):
		player.hearts += 1
		extra += "  Max found a heart!"
		float_text(player.global_position + Vector3(0, 2.1, 0), "+1 heart", Color(1.0, 0.5, 0.6))
		print("HEART found after a win, hearts ", player.hearts)
	if creature.kind == "goldbug":
		gold += 27
		beetles += 1
		_check_badges()
		U.sparkle(self, creature.global_position + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.2))
		hud.message("Biscuit caught the Gold Beetle!  +30 gold" + extra, 5.0)
	elif creature.big > 1.6:
		gold += 97
		fireworks_left = maxf(fireworks_left, 10.0)
		sfx.play("fanfare")
		_victory_party()
		# fight banners still waiting in line are out of date once the boss is beaten
		var still_good: Array = []
		for row in hud.message_queue:
			var words: String = str(row[0])
			if not words.contains("Send everyone in") and not words.contains("Half way there") and not words.contains("out of reach") and not words.contains("deep breath") and not words.begins_with("Ouch!"):
				still_good.append(row)
		hud.message_queue = still_good
		for k in PRIZE_HATS:
			if str(PRIZE_HATS[k]) == creature.kind and not hat_owned(int(k)):
				deeds["hat_" + creature.kind] = 1
				extra += "  PRIZE HAT: the " + str(HATS[int(k)]) + "! Wear it from the ship menu."
				print("PRIZE hat won ", HATS[int(k)])
		hud.message_hold("VICTORY! Max, Biscuit and the crew beat " + (creature.display_name() if creature.display_name().begins_with("Old ") else creature.display_name().trim_prefix("the ").insert(0, "the ")) + "!  +100 gold" + extra, 9.0, 7.5)
		# the fight banner this one just pushed back into the line is out of date too
		hud.forget(["Send everyone in", "Half way there", "out of reach", "deep breath", "giant foot", "off balance"])
	else:
		hud.message("Biscuit chased off the " + creature.display_name() + "!  +3 gold" + extra, 3.0)


# ---------------------------------------------------------------- autoplay test

# Test hook --zoo (with --start=<island>, windowed): lines every creature up in the air in front of
# a camera, saves zoo_1.png to zoo_4.png to user://shots, and quits.
func _zoo() -> void:
	await get_tree().create_timer(1.0).timeout
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	var script = load("res://scripts/creature.gd")
	hud.visible = false
	var cam: Camera3D = Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	var rows: Array = [["crab", "gloom", "thorn", "ember", "frost", "wisp", "goldbug", "storm"], ["boss", "alpha", "stormking", "starboss"], ["queen", "drake", "gummy", "tinbot"], ["rex", "pumpking"]]
	for r in range(rows.size()):
		var made: Array = []
		var gap: float = 2.7 if r == 0 else 7.5
		var kinds: Array = rows[r]
		for i in range(kinds.size()):
			var c = script.new()
			c.main = self
			c.kind = kinds[i]
			c.position = Vector3((float(i) - float(kinds.size() - 1) * 0.5) * gap, 40.0, 0.0)
			c.rotation_degrees.y = 25.0
			add_child(c)
			c.set_physics_process(false)
			made.append(c)
		var back: float = 16.0 if r == 0 else 24.0
		cam.global_position = Vector3(0, 41.2 + float(mini(r, 2)) * 2.0, -back if r < 3 else -11.0)
		cam.look_at(Vector3(0, 40.8 + float(mini(r, 2)) * 1.5, 0))
		cam.current = true
		await get_tree().create_timer(0.8).timeout
		get_viewport().get_texture().get_image().save_png("user://shots/zoo_" + str(r + 1) + ".png")
		for c in made:
			c.queue_free()
	print("ZOO END")
	get_tree().quit()


# Test help: how far hired Big Otto is from Max ("none" when he is not ashore).
func otto_gap() -> String:
	if island == null:
		return "none"
	for node in island.get_children():
		if node.get("crew_id") == "otto" and node.get("hired") == true:
			return str(int(node.global_position.distance_to(player.global_position))) + "m state=" + str(node.state) + " tries=" + str(node.go_tries)
	return "none"


# Test hook --uishots: saves a picture of every menu to user://shots (ui_*.png).
func _ui_shots() -> void:
	var names: Array = ["title", "ship", "pause", "log", "bug", "sea"]
	for which in names:
		if which == "title":
			_show_title()
		elif which == "ship":
			_open_menu()
		elif which == "pause":
			_set_paused(true)
		elif which == "log":
			_update_log()
			hud.toggle_log()
		elif which == "bug":
			_start_bug_report()
		await get_tree().create_timer(0.6, true, false, true).timeout
		get_viewport().get_texture().get_image().save_png("user://shots/ui_" + str(which) + ".png")
		if which == "title" or which == "ship":
			_close_menu()
		elif which == "pause":
			_set_paused(false)
		elif which == "log":
			hud.toggle_log()
		elif which == "bug":
			naming = ""
			hud.stop_asking()
			_set_paused(false)
		await get_tree().create_timer(0.2, true, false, true).timeout
	print("AUTOPLAY ui shots saved")


# Run with:  FullSail.exe -- --start=<island> --autoplay
# The game plays itself the way a child would (walk to the boss or the nearest treasure, bark,
# click, send the crew, toss snacks), prints a line a second, and saves a picture every few
# seconds to user://shots. It needs no keyboard, mouse or window focus.
func _autoplay() -> void:
	await get_tree().create_timer(1.0).timeout
	var shots: bool = (DisplayServer.get_name() != "headless") and not _arg("--noshots")
	if shots:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	print("AUTOPLAY start mode=", mode, " shots=", shots)
	if island != null:
		for r in island.recruits:
			print("AUTOPLAY recruit here: ", r.crew_name, " at ", r.global_position, " cost ", r.cost)
			if shots:
				# A close-up of each crew member waiting to be hired, so a new one can be checked by eye
				var peek: Camera3D = Camera3D.new()
				add_child(peek)
				peek.fov = 40.0
				var front: Vector3 = -r.global_transform.basis.z
				peek.global_position = r.global_position + front * 4.2 + Vector3(1.2, 1.9, 0)
				peek.look_at(r.global_position + Vector3(0, 1.2, 0))
				for _f in range(45):
					peek.current = true
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png("user://shots/recruit_" + str(r.crew_id) + ".png")
				_view_back()
				peek.queue_free()
	for ha in OS.get_cmdline_user_args():
		if ha.begins_with("--gold="):
			gold = int(ha.substr(7))  # test hook: how the gold counter copes with long numbers
			print("AUTOPLAY gold set to ", gold)
		if ha.begins_with("--hat="):
			hat_style = clampi(int(ha.substr(6)), 0, HATS.size() - 1)  # test hook
			player.set_hat(hat_style)
			print("AUTOPLAY hat ", HATS[hat_style])
			if shots and island != null:
				# a close look at Max from the front
				var mpeek: Camera3D = Camera3D.new()
				add_child(mpeek)
				mpeek.fov = 40.0
				mpeek.global_position = player.global_position - player.model.global_transform.basis.z * 3.6 + Vector3(0.9, 2.0, 0)
				mpeek.look_at(player.global_position + Vector3(0, 1.45, 0))
				for _f in range(45):
					mpeek.current = true
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png("user://shots/hat_%d.png" % hat_style)
				_view_back()
				mpeek.queue_free()
	if _arg("--bounce") and not bouncers.is_empty():
		# test hook: stand Max on the first bouncy mushroom and take pictures of the flight
		var bat: Vector3 = bouncers[0][0].global_position
		if shots:
			get_viewport().get_texture().get_image().save_png("user://shots/bounce_0.png")
		player.global_position = Vector3(bat.x, player.global_position.y, bat.z)
		for bi in range(3):
			await get_tree().create_timer(0.45).timeout
			print("AUTOPLAY bounce height ", snappedf(player.global_position.y, 0.1), " gold ", gold)
			if shots:
				get_viewport().get_texture().get_image().save_png("user://shots/bounce_%d.png" % (bi + 1))
		await get_tree().create_timer(1.5).timeout
	if _arg("--dash") and dash_flag != null:
		# test hook: a picture of the flag, then start a dash
		if shots:
			var dpeek: Camera3D = Camera3D.new()
			add_child(dpeek)
			dpeek.fov = 50.0
			dpeek.global_position = dash_flag.global_position + Vector3(3.0, 2.2, 6.0)
			dpeek.look_at(dash_flag.global_position + Vector3(0, 1.6, 0))
			for _f in range(45):
				dpeek.current = true
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("user://shots/dash_flag.png")
			_view_back()
			dpeek.queue_free()
		dash_wait = 0.0
		player.global_position = Vector3(dash_flag.global_position.x, player.global_position.y, dash_flag.global_position.z)
		await get_tree().create_timer(1.5).timeout
		if shots:
			get_viewport().get_texture().get_image().save_png("user://shots/dash_go.png")
	if shots and not critters.is_empty():
		# a close look at the little animals
		var cpeek: Camera3D = Camera3D.new()
		add_child(cpeek)
		cpeek.fov = 45.0
		var cat: Vector3 = critters[0][0].global_position
		cpeek.global_position = cat + Vector3(2.5, 1.6, 4.5)
		cpeek.look_at(cat + Vector3(0, 0.4, 0))
		for _f in range(60):
			cpeek.current = true
			# keep the first animal in view while it walks
			cat = critters[0][0].global_position
			cpeek.global_position = cat + Vector3(2.5, 1.6, 4.5)
			cpeek.look_at(cat + Vector3(0, 0.4, 0))
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("user://shots/critters.png")
		_view_back()
		cpeek.queue_free()
	if aurora != null:
		print("AUTOPLAY aurora here, daylight ", snappedf(daylight, 0.01), " showing ", aurora.visible)
		if shots:
			# look up at the northern lights
			var apeek: Camera3D = Camera3D.new()
			add_child(apeek)
			apeek.fov = 75.0
			apeek.far = 3000.0
			apeek.global_position = player.global_position + Vector3(0, 3.0, 6.0)
			apeek.look_at(island.global_position + Vector3(0, 110, -300))
			for _f in range(60):
				apeek.current = true
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("user://shots/aurora.png")
			_view_back()
			apeek.queue_free()
	if shots and island != null and bone != null:
		# a close look at the golden bone's mound
		var bpeek: Camera3D = Camera3D.new()
		add_child(bpeek)
		bpeek.fov = 40.0
		bpeek.global_position = bone.global_position + Vector3(2.2, 1.6, 2.6)
		bpeek.look_at(bone.global_position + Vector3(0, 0.2, 0))
		for _f in range(45):
			bpeek.current = true
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("user://shots/bone_mound.png")
		_view_back()
		bpeek.queue_free()
	if _arg("--photo"):
		get_tree().create_timer(6.0).timeout.connect(_take_photo)  # test hook for the F3 photo
	if mode == "sea":
		# At sea: just sail ahead for a little while, taking pictures, then stop
		if shots and _arg("--uishots"):
			await _ui_shots()
		for step in range(18 if (_arg("--turtle") or _arg("--longneck")) else 8):
			var w: InputEventKey = InputEventKey.new()
			w.physical_keycode = KEY_W
			w.keycode = KEY_W
			w.pressed = true
			Input.parse_input_event(w)
			if step == 2 or step == 3:
				# ring the ship's bell (it only rings when the bell is owned)
				var sp: InputEventKey = InputEventKey.new()
				sp.physical_keycode = KEY_SPACE
				sp.keycode = KEY_SPACE
				sp.pressed = step == 2
				Input.parse_input_event(sp)
			# The last three pictures look at the ship from the side, to show the bow spray and wake
			if step == 5 and sea != null and sea.camera != null:
				sea.camera.position = Vector3(17, 5, -5)
				sea.camera.rotation_degrees = Vector3(-8, 78, 0)
			await get_tree().create_timer(2.0).timeout
			if shots:
				get_viewport().get_texture().get_image().save_png("user://shots/sea_%03d.png" % step)
			print("AUTOPLAY sea t=", (step + 1) * 2, " fps=", int(Engine.get_frames_per_second()), " msg=", hud.message_label.text.left(60))
		print("AUTOPLAY END sea mood=", sfx.mood)
		get_tree().quit()
		return
	deckhands = crew_slots()
	for i in range(helpers.size(), deckhands):
		_spawn_helper(i)
	if _arg("--fulllog"):
		# test hook: a well-travelled captain, so every line of the treasure log shows
		for key in ["hazard_jungle", "hazard_frost", "friend_bunny", "friend_crab", "sandcastle", "snowman", "hat_tinbot"]:
			deeds[key] = 1
		deeds["golden"] = 2
		deeds["pearls"] = 12
		deeds["turtles"] = 4
		deeds["sunk_jungle"] = 1
		deeds["sunk_frost"] = 1
		deeds["sunk_cove"] = 1
		deeds["sunk_shoals"] = 1
		deeds["sunk_marsh"] = 1
		deeds["friends"] = 4
		deeds["dash_cove"] = 12
		deeds["clutch"] = 2
		deeds["star_days"] = 2
		deeds["sweet_days"] = 2
		deeds["bone_cove"] = 1
		deeds["wish"] = 3
		print("FULLLOG hazards ", hazards_done(), " built ", things_built(), " golden ", deeds["golden"])
	if _arg("--rich"):
		# test hook: a save like a real, long-played one (most treasure of the first islands found)
		for d in Data.islands().slice(0, 7):
			var names: Array = []
			for row in d["treasures"]:
				names.append(row[0])
			found[d["id"]] = names.slice(0, maxi(1, names.size() - 2))
		print("RICH found ", total_found(), " fame ", fame(), " rank ", rank_name(total_found()))
	if shots and _arg("--uishots"):
		await _ui_shots()
	var t: float = 0.0
	var shot: int = 0
	var start_found: int = total_found()
	var knocked: int = 0
	var last_hearts: int = player.hearts
	var ending_seen: bool = false
	var last_pos: Vector3 = player.global_position
	var stuck_time: float = 0.0
	var dodge_left: float = 0.0
	var dodge_side: float = 1.0
	var play_secs: float = 170.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			play_secs = float(a.substr(7))
	if test_off.has("grass") and island != null:
		for c in island.get_children():
			if c is MultiMeshInstance3D:
				c.visible = false
	while t < play_secs:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
		if mode != "island":
			break
		if title_open:
			if not ending_seen:
				ending_seen = true
				print("AUTOPLAY ending screen shown at ", t)
				if shots:
					await get_tree().create_timer(1.0).timeout
					get_viewport().get_texture().get_image().save_png("user://shots/auto_ending.png")
			_close_menu()
			continue
		if player.hearts > last_hearts + 1:
			knocked += 1
		last_hearts = player.hearts
		var boss = null
		var danger = null
		var danger_d: float = 9.0
		for n in get_tree().get_nodes_in_group("targetable"):
			if not n.has_method("stun") or not n.alive or n.kind == "goldbug":
				continue
			if n.big > 1.6:
				boss = n
			var nd: float = n.global_position.distance_to(player.global_position)
			if n.is_awake() and nd < danger_d:
				danger_d = nd
				danger = n
		var goal = boss
		if goal == null:
			var best_d: float = 9999.0
			for tr in treasures:
				if not is_instance_valid(tr) or tr.state == "delivered" or tr.state == "carried":
					continue
				if tr.night_only and not is_night:
					continue
				var td: float = tr.global_position.distance_to(player.global_position)
				if td < best_d:
					best_d = td
					goal = tr
		# Walk round whatever is in the way: when Max stops making progress, step sideways for a bit
		if dodge_left > 0.0:
			dodge_left -= 0.5
		elif goal != null and goal.global_position.distance_to(player.global_position) > 5.0:
			if player.global_position.distance_to(last_pos) < 0.6:
				stuck_time += 0.5
			else:
				stuck_time = 0.0
			if stuck_time >= 1.5:
				stuck_time = 0.0
				dodge_left = 2.5
				dodge_side = -dodge_side
				var ahead: Vector3 = goal.global_position - player.global_position
				ahead.y = 0.0
				ahead = ahead.normalized()
				player.auto_to = player.global_position + Vector3(-ahead.z, 0, ahead.x) * 12.0 * dodge_side - ahead * 3.0
			else:
				player.auto_to = goal.global_position
		else:
			player.auto_to = null
		last_pos = player.global_position
		if danger != null and bark_cooldown <= 0.0:
			big_bark()
		if dog.state == "tired" and snacks > 0:
			toss_snack()
		if int(t * 2.0) % 4 == 0:
			var pick = danger
			if boss != null and boss.global_position.distance_to(player.global_position) < 14.0:
				pick = boss
			if pick == null and goal != null and goal.global_position.distance_to(player.global_position) < 12.0:
				pick = goal
			if pick != null and (dog.state == "follow" or dog.target != pick):
				current_target = pick
				if dog.state == "follow":
					command_dog()
				if pick.has_method("stun"):
					command_crew()
		if int(t * 2.0) % 2 == 0:
			var boss_text: String = "none"
			if boss != null:
				boss_text = str(boss.hp) + "/" + str(boss.full_hp) + " at " + str(int(boss.global_position.distance_to(player.global_position))) + "m"
			print("AUTOPLAY t=", t, " hearts=", player.hearts, " biscuit=", dog.hp, "/", dog.max_hp, " ", dog.state, " snacks=", snacks, " gold=", gold, " found=", total_found() - start_found, " boss=", boss_text, " fps=", int(Engine.get_frames_per_second()), " mood=", sfx.mood, " queue=", hud.message_queue.size(), " msg=", hud.message_label.text.replace("\n", " ").left(120))
		if shots and int(t * 2.0) % 8 == 0:
			get_viewport().get_texture().get_image().save_png("user://shots/auto_%03d.png" % shot)
			shot += 1
	print("AUTOPLAY otto gap=", otto_gap())
	print("AUTOPLAY END t=", t, " hearts=", player.hearts, " knocked out=", knocked, " found=", total_found() - start_found, " gold=", gold, " ending=", ending_seen, " lucky=", lucky_coins, " mood=", sfx.mood, " amb=", sfx.amb_now, " critters=", critters.size(), " walked=", int(critter_walk), " ran=", critter_runs)
	get_tree().quit()


# ---------------------------------------------------------------- self test

# Run with:  FullSail.exe -- --selftest
# Walks through every mode and prints markers to the log, then quits.
func _selftest() -> void:
	print("SELFTEST start version ", VERSION)
	hud.message("one", 3.0)
	hud.message("two", 3.0)
	hud.message("two", 3.0)
	hud.message("three", 3.0)
	print("SELFTEST message queue shows ", hud.message_label.text, " waiting ", hud.message_queue.size())
	hud.message_queue.clear()
	# a big banner cut short by "Ouch" comes back with the rest of its hold; one that had its time does not
	hud.message_hold("big", 6.0, 5.0)
	hud.message_age = 1.0
	hud.message_now("ouch", 2.0)
	var back: Array = hud.message_queue[0] if hud.message_queue.size() > 0 else ["", 0.0, 0.0]
	hud.message_queue.clear()
	hud.message_swap("done", 6.0, 5.0)
	hud.message_age = 5.5
	hud.message_now("ouch again", 2.0)
	print("SELFTEST banner cut short returns ", back[0] == "big", " hold left ", back[2], " finished one stays away ", hud.message_queue.size() == 0)
	hud.message_queue.clear()
	hud.message_timer = 0.0
	hud.message("Treasure aboard test", 5.0, true)
	hud.message_age = 2.0
	hud.message("WOOF test", 3.0)
	var kept_up: bool = hud.message_label.text == hud.n("Treasure aboard test")
	for filler in 4:
		hud.message("filler " + str(filler), 3.0)
	hud.message_age = 1.0
	hud.message_now("ouch test", 2.0)
	var first_back: String = str(hud.message_queue[0][0]) if hud.message_queue.size() > 0 else ""
	print("SELFTEST important banner stays ", kept_up, " comes back first ", first_back == hud.n("Treasure aboard test"), " waiting ", hud.message_queue.size())
	hud.keep.erase(hud.n("Treasure aboard test"))
	hud.message_queue.clear()
	hud.message_timer = 0.0
	hud.message_queue.clear()
	hud.queue_messages = false
	await get_tree().create_timer(1.0).timeout
	print("SELFTEST island ", island_id, " treasures ", treasures.size(), " shells ", island.shell_nodes.size())
	gold = 1999
	tutorial_step = 8
	_open_menu()
	print("SELFTEST menu items ", menu_items)
	for up in Data.upgrades():
		_buy(up[0])
	_refresh_menu()
	print("SELFTEST upgrades ", upgrades.keys(), " gold ", gold, " snacks ", max_snacks, " dog hp ", dog.max_hp)
	await get_tree().create_timer(0.5).timeout
	# Deliver one treasure directly
	if treasures.size() > 0:
		treasures[0].deliver()
	on_uncovered(treasures[1])
	print("SELFTEST found ", found, " water ", sea_mat != null)
	_rest()
	print("SELFTEST rested, night ", is_night, " time ", time_of_day)
	_rest()
	print("SELFTEST rested again, night ", is_night, " day ", day_number)
	gold += 400
	_open_menu()
	print("SELFTEST menu now ", menu_items)
	_menu_choice(1)
	_menu_choice(1)
	_menu_choice(1)
	print("SELFTEST deckhands ", deckhands, " slots ", crew_slots(), " helpers ", helpers.size())
	hud.set_help(false)
	hud.set_help(true)
	_open_menu()
	_menu_choice(0)
	await get_tree().create_timer(1.5).timeout
	if sea != null:
		print("SELFTEST bottles afloat ", sea.bottle_nodes.size())
		while sea.bottle_nodes.size() > 0:
			sea.take_bottle(0)
		print("SELFTEST bottles found ", bottles.size(), " afloat ", sea.bottle_nodes.size())
		gold = 50
		sea.boat.position = sea.serpents[0][0].position
		await get_tree().create_timer(0.4).timeout
		print("SELFTEST serpent bite gold ", gold, " cooldown ", sea.bite_cooldown > 0.0, " msg ", hud.message_label.text.left(34), " moved ", int(sea.boat.position.distance_to(sea.serpents[0][0].position)))
	if sea != null:
		gold = 0
		print("SELFTEST race gates ", sea.gates.size(), " idle ", sea.race_next < 0)
		sea.boat.position = sea.gates[0].position
		await get_tree().create_timer(0.2).timeout
		var started: bool = sea.race_next == 1
		for gi in range(1, sea.gates.size()):
			sea.boat.position = sea.gates[gi].position
			await get_tree().create_timer(0.15).timeout
		print("SELFTEST race started ", started, " finished ", sea.race_next < 0, " best>0 ", race_best > 0.0, " gold ", gold, " chart ", sea.chart_text().contains("Race"))
		gold = 0
		print("SELFTEST chart has bubbles ", sea.chart_text().contains("Golden bubbles"))
		var was: Vector3 = sea.sunk.position
		sea.boat.position = sea.sunk.position + Vector3(4, 0, 0)
		await get_tree().create_timer(0.3).timeout
		print("SELFTEST sunken chest gold ", gold, " hidden ", not sea.sunk.visible)
		sea.sunk_wait = 0.1
		await get_tree().create_timer(0.4).timeout
		print("SELFTEST sunken chest back ", sea.sunk.visible, " moved ", int(was.distance_to(sea.sunk.position)) > 0, " crates ", sea.crates.size())
	if sea != null:
		print("SELFTEST sea life dolphins ", sea.dolphins.size(), " serpents ", sea.serpents.size())
	print("SELFTEST mode ", mode, " sea ok ", sea != null, " prompt '", sea.prompt(), "'")
	for row in Data.crew():
		crew[row[0]] = true
	print("SELFTEST crew ", crew.keys(), " open islands ", open_islands().size(), " recruits here ", island.recruits.size())
	print("SELFTEST crew count ", crew.size(), " treasure gold ", treasure_gold())
	player.hearts = 1
	_update_crew(13.0)
	print("SELFTEST medic hearts ", player.hearts)
	var fish_before: int = snacks
	snacks = 0
	crew["fisher"] = true
	_update_crew(41.0)
	print("SELFTEST fisher snacks ", snacks, " (from 0)")
	print("SELFTEST crew list ", Data.crew().size(), " fiddler aboard ", crew.has("fiddler"))
	snacks = fish_before
	var day_keep: int = day_number
	wish = {"day": day_number, "kind": "crates", "need": 1, "done": 0, "paid": false}
	wish_event("crates")
	day_number += 1
	wish = {"day": day_number, "kind": "crates", "need": 1, "done": 0, "paid": false}
	wish_event("crates")
	print("SELFTEST wish streak ", deeds.get("streak", 0), " next ", wish_text())
	day_number = day_keep
	print("SELFTEST hearts max ", player.MAX_HEARTS, " menu items ", menu_items.size())
	print("SELFTEST can land ember ", can_land(Data.island("ember")), " lava test ", island != null)
	for def in open_islands():
		if not can_land(def):
			continue
		_enter_island(def["id"])
		await get_tree().create_timer(1.5).timeout
		var live: int = get_tree().get_nodes_in_group("targetable").size()
		print("SELFTEST landed ", island_id, " treasures ", treasures.size(), " targetable ", live, " player ", player.global_position, " creature near ", creature_near(player.global_position, 60.0))
		_update_crew(6.0)
		print("SELFTEST lava pools ", island.lava.size(), " in lava ", island.in_lava(Vector3(-14, 0, 22)))
		for t in treasures:
			if t.weight > 0:
				var was: String = t.state
				t.state = "ready"
				var lone: Array = helpers
				helpers = []
				var no_help: bool = _can_lift(t)
				helpers = lone
				print("SELFTEST heavy ", t.tname, " weight ", t.weight, " alone ", no_help, " with ", hands_ready(), " hands ", _can_lift(t))
				t.state = was
		print("SELFTEST compass ", compass_text())
		var kinds: Dictionary = {}
		for node in get_tree().get_nodes_in_group("targetable"):
			if node.has_method("stun"):
				kinds[node.display_name()] = int(kinds.get(node.display_name(), 0)) + 1
		print("SELFTEST creatures ", kinds)
		bark_cooldown = 0.0
		dog.global_position = island.def["creatures"][0][1] + Vector3(2, 0.3, 0)
		print("SELFTEST bark dizzied ", big_bark(), " cooldown ", bark_cooldown)
		dog.global_position = player.global_position + Vector3(2, 0, 1)
		command_dog()
		current_target = get_tree().get_nodes_in_group("targetable")[0]
		command_crew()
		print("SELFTEST helpers ", helpers.size(), " first state ", helpers[0].state)
		toggle_ride()
		print("SELFTEST riding ", player.riding)
		whistle()
		throw_decoy()
		toss_snack()
		hud.toggle_log()
		await get_tree().create_timer(1.0).timeout
		hud.toggle_log()
		set_sail()
		await get_tree().create_timer(1.0).timeout
	set_pet_name("dog", "  Rocket  ")
	set_pet_name("ship", "The Sea Otter")
	_set_paused(true)
	print("SELFTEST paused ", paused, " scale ", Engine.time_scale, " names ", hud.n("Biscuit sails THE MARLIN, the Marlin"))
	_start_naming("dog")
	_on_name_entered("Pickle")
	_set_paused(false)
	print("SELFTEST unpaused scale ", Engine.time_scale, " dog ", hud.dog_name, " keys has name ", hud.keys_label.text.contains("Pickle") or not hud.help_shown)
	save_game()
	gold = 0
	hud.dog_name = "Biscuit"
	load_game()
	print("SELFTEST reload names ", hud.dog_name, " / ", hud.ship_name)
	print("SELFTEST reload gold ", gold, " upgrades ", upgrades.keys(), " found ", found)
	print("SELFTEST dog level ", dog_level(), " xp ", dog_xp, " max energy ", dog.max_hp)
	add_dog_xp(40)
	print("SELFTEST dog level ", dog_level(), " xp ", dog_xp, " max energy ", dog.max_hp)
	defeated_total = 30
	_check_badges()
	print("SELFTEST badges ", badges.keys(), " queued ", badge_queue.size())
	fireworks_left = 2.0
	if mode != "island":
		_enter_island("cove")
	await get_tree().create_timer(1.0).timeout
	print("SELFTEST fireworks left ", snappedf(fireworks_left, 0.1), " mode ", mode)
	sail_color = 2
	sail_emblem = 1
	_apply_sail()
	var marks: int = 0
	for sail_node in get_tree().get_nodes_in_group("sail"):
		marks += sail_node.get_child_count()
	print("SELFTEST sail emblem ", EMBLEMS[sail_emblem], " marks ", marks)
	player.set_hat(2)
	var hats_on: int = 0
	for hat_node in player.hats:
		if hat_node.visible:
			hats_on += 1
	print("SELFTEST prize hats ", prize_hats_won(), " of ", PRIZE_HATS.size(), " locked ", not hat_owned(6), " plain ", hat_owned(5))
	print("SELFTEST hats ", player.hats.size(), " of ", HATS.size(), " showing ", hats_on, " crown ", player.hats[2].visible)
	player.set_hat(hat_style)
	print("SELFTEST sails ", get_tree().get_nodes_in_group("sail").size(), " colour ", SAILS[sail_color][0])
	dog.global_position = player.global_position + Vector3(1.5, 0, 0)
	dog.hp = 1
	print("SELFTEST pet ", pet_dog(), " energy ", dog.hp, " msg ", hud.message_label.text)
	hud.radar.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	print("SELFTEST radar size ", hud.radar.size, " visible ", hud.radar.visible, " mode ", mode)
	dog_xp = 70
	_apply_upgrades()
	print("SELFTEST dog gear level ", dog_level(), " extras ", dog.extras.get_child_count(), " scale ", snappedf(dog.model.scale.x, 0.01))
	print("SELFTEST tips seen ", tips.keys())
	var dash_gold: int = gold
	var dash_step: int = tutorial_step
	tutorial_step = 8
	_place_dash()
	dash_wait = 0.0
	var dash_from: Vector3 = player.global_position
	player.global_position = dash_flag.global_position
	_update_dash(0.1)
	var dash_made: int = dash_coins.size()
	if dash_made > 0:
		dash_coins[0].global_position = player.global_position
	_update_dash(0.1)
	var dash_hint: String = _tutorial_text().left(22)
	dash_time = 0.05
	_update_dash(0.1)
	print("SELFTEST coin dash coins ", dash_made, " got ", dash_got, " gold +", gold - dash_gold, " best ", _dash_best(), " left ", dash_coins.size(), " hint ", dash_hint)
	deeds.erase("dash_" + island_id)
	player.global_position = dash_from
	dash_wait = 600.0
	tutorial_step = dash_step
	var bone_gold: int = gold
	var bone_step: int = tutorial_step
	tutorial_step = 8
	deeds.erase("bone_" + island_id)
	_place_bone()
	var bone_made: bool = bone != null
	if bone != null:
		bone.global_position = player.global_position
		_update_bone()
	print("SELFTEST golden bone made ", bone_made, " found ", bones_found(), " gold +", gold - bone_gold, " left ", bone != null)
	tutorial_step = bone_step
	spawn_star()
	print("SELFTEST star shards ", star_shards.size(), " in group ", get_tree().get_nodes_in_group("shard").size())
	for b in [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_BACK, JOY_BUTTON_BACK, JOY_BUTTON_START, JOY_BUTTON_START]:
		var ev: InputEventJoypadButton = InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = true
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame
	print("SELFTEST gamepad buttons handled, paused ", paused, " riding ", player.riding, " scale ", Engine.time_scale)
	if mode == "island":
		tutorial_step = 9
		rain_timer = 0.0
		await get_tree().create_timer(0.3).timeout
		var before: int = star_shards.size()
		var gold0: int = gold
		spawn_pearl()
		star_shards[star_shards.size() - 1].global_position = player.global_position
		await get_tree().create_timer(0.2).timeout
		print("SELFTEST rain pearl gold +", gold - gold0, " left ", star_shards.size() - before)
		print("SELFTEST rain started ", rain != null and rain.emitting, " on ", island_id, " amount>0 ", rain_amount > 0.0)
		rain_timer = 0.0
		await get_tree().create_timer(0.2).timeout
		print("SELFTEST rain stopped ", not rain.emitting, " shadows off ", rain.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	if mode == "island":
		_open_menu()
		for b in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
			var ev2: InputEventJoypadButton = InputEventJoypadButton.new()
			ev2.button_index = b
			ev2.pressed = true
			Input.parse_input_event(ev2)
			await get_tree().process_frame
			await get_tree().process_frame
		print("SELFTEST gamepad menu cursor ", menu_cursor, " marked ", hud.log_label.text.contains(">> [2]"), " items ", menu_items.size())
		var ev3: InputEventJoypadButton = InputEventJoypadButton.new()
		ev3.button_index = JOY_BUTTON_B
		ev3.pressed = true
		Input.parse_input_event(ev3)
		await get_tree().process_frame
		await get_tree().process_frame
		print("SELFTEST gamepad menu closed ", not menu_open)
	else:
		print("SELFTEST gamepad menu skipped, mode ", mode)
	var open_before: int = open_islands().size()
	if not found.has("kraken"):
		found["kraken"] = []
	found["kraken"].append("The First Captain's Crown")
	print("SELFTEST secret island hidden then shown ", open_before, " -> ", open_islands().size(), " crown ", has_crown())
	_enter_island("starfall")
	await get_tree().create_timer(1.0).timeout
	star_timer = 0.0
	var stars0: int = star_shards.size()
	await get_tree().create_timer(0.3).timeout
	print("SELFTEST starfall daytime star ", star_shards.size() - stars0, " night ", is_night)
	lightning()
	await get_tree().process_frame
	print("SELFTEST lightning flash ", flash > 0.5, " ambient ", snappedf(env.ambient_light_energy, 0.1))
	upgrades["feather"] = true
	player.set_feather(upgrades.has("feather"))
	upgrades["parrot"] = true
	player.set_parrot(true)
	var shells0: int = shells
	await get_tree().create_timer(0.3).timeout
	print("SELFTEST parrot shown ", player.parrot.visible, " shells fetched nearby ", shells - shells0)
	var bug = null
	for node in get_tree().get_nodes_in_group("targetable"):
		if node.has_method("is_awake") and node.kind == "goldbug":
			bug = node
	if bug != null:
		var bug_at: Vector3 = bug.global_position
		player.global_position = bug_at + Vector3(3, 0.5, 0)
		await get_tree().create_timer(1.2).timeout
		var fled: float = bug.global_position.distance_to(bug_at)
		var gold1: int = gold
		bug.take_hit(1, null)
		await get_tree().process_frame
		print("SELFTEST gold beetle fled ", fled > 0.5, " caught gold +", gold - gold1)
	else:
		print("SELFTEST gold beetle missing")
	print("SELFTEST feather shown ", player.feather != null and player.feather.visible, " upgrades for sale ", Data.upgrades().size())
	var guardian: String = ""
	for node in get_tree().get_nodes_in_group("targetable"):
		if node.has_method("is_awake") and node.kind == "starboss":
			guardian = node.display_name() + " hp " + str(node.hp) + " awake " + str(node.is_awake())
	print("SELFTEST star guardian: ", guardian)
	print("SELFTEST starfall island ", island_id, " targetable ", get_tree().get_nodes_in_group("targetable").size(), " total ", island_total())
	var with_lore: int = 0
	var lore_wanted: int = 0
	for def in Data.islands():
		for row in def["treasures"]:
			lore_wanted += 1
			if Data.lore(row[0]) != "":
				with_lore += 1
	print("SELFTEST treasure lore lines ", with_lore, " of ", lore_wanted)
	gentle = true
	player.invuln = 0.0
	player.take_hit(0, player.global_position + Vector3(1, 0, 0))
	print("SELFTEST gentle safe time ", snappedf(player.invuln, 0.1))
	gentle = false
	gold = 4321
	save_game()
	save_game()
	var broken: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	broken.store_string("{ this is not a save")
	broken.close()
	gold = 0
	load_game()
	print("SELFTEST save backup exists ", FileAccess.file_exists(save_path + ".bak"), " recovered gold ", gold)
	_enter_island("cove")
	await get_tree().create_timer(0.5).timeout
	save_game()
	print("SELFTEST after recovery main ok ", typeof(_read_save(save_path)) == TYPE_DICTIONARY, " backup ok ", typeof(_read_save(save_path + ".bak")) == TYPE_DICTIONARY)
	var icon: Image = _make_icon()
	print("SELFTEST icon ", icon.get_width(), "x", icon.get_height(), " sail pixel white ", icon.get_pixel(40, 30).r > 0.9)
	print("SELFTEST rank ", rank_name(0), " / ", rank_name(30), " / ", rank_name(69), " now ", rank_name(total_found()))
	# 8.2: G with nothing aimed finds the nearest job; hire reach; Biscuit's attack label
	current_target = null
	var job = nearest_job()
	print("SELFTEST nearest job ", job != null, " hire reach ", island.recruit_near(Vector3(9999, 0, 9999)) == null)
	dog.hit_recent = 2.5
	dog.state = "follow"
	print("SELFTEST dog label ", dog.status_text().begins_with("under attack"))
	dog.hit_recent = 0.0
	dog.no_defend = 0.0
	dog.hp = dog.max_hp
	dog.state = "follow"
	dog.target = null
	var foe = null
	for n in get_tree().get_nodes_in_group("targetable"):
		if n.has_method("stun") and n.alive and n.kind != "goldbug":
			foe = n
			break
	if foe != null:
		dog.fight_back(foe)
		print("SELFTEST fights back ", dog.target == foe, " state ", dog.state)
		dog.recall()
		dog.fight_back(foe)
		print("SELFTEST whistle wins ", dog.target == null, " state ", dog.state)
		foe.last_attacker = null
		foe.global_position = dog.global_position + Vector3(2, 0, 0)
		foe.home = foe.global_position
		print("SELFTEST whistle escape ", foe._pick_victim() != dog)
	else:
		print("SELFTEST fights back skipped: no creature")
	# 8.10: the bark counts from Max when Biscuit is far away, and a pack bites Biscuit once at a time
	if foe != null and is_instance_valid(foe):
		foe.kind = "frost"
		foe.stun_timer = 0.0
		foe.global_position = player.global_position + Vector3(8, 0, 0)
		dog.global_position = player.global_position + Vector3(-40, 0, 0)
		dog.state = "follow"
		bark_cooldown = 0.0
		print("SELFTEST bark from Max dizzied ", big_bark(), " stun ", foe.stun_timer > 0.0)
		dog.hp = dog.max_hp
		dog.hit_recent = 0.0
		dog.take_hit(1, Vector3.ZERO)
		dog.take_hit(1, Vector3.ZERO)
		dog.take_hit(1, Vector3.ZERO)
		print("SELFTEST pack bites ", dog.max_hp - dog.hp)
		dog.hp = dog.max_hp
	var bug_path: String = file_bug("selftest report")
	print("SELFTEST bug report saved ", bug_path != "" and FileAccess.file_exists(bug_path), " in ", bug_folder())
	_set_paused(true)
	print("SELFTEST hud pause rows ", hud.menu_box.get_child_count(), " keys ", hud.keys_grid.get_child_count(), " card ", hud.card_title.text != "")
	_start_bug_report()
	_on_name_entered("typed from the self-test")
	print("SELFTEST bug typed, paused ", paused, " naming ", naming == "")
	_set_paused(false)
	print("SELFTEST OK")
	get_tree().quit()
