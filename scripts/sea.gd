extends Node3D
# The open sea. Max steers the Marlin between islands.

const U = preload("res://scripts/util.gd")
const Look = preload("res://scripts/look.gd")
const Data = preload("res://scripts/data.gd")

var main
var start_id: String = "cove"
var boat: Node3D
var boat_model: Node3D
var wake: CPUParticles3D
var spray: CPUParticles3D
var camera: Camera3D
var heading: float = PI
var speed_now: float = 0.0
var max_speed: float = 20.0
var near = null  # the island definition the ship is next to, or null
var crates: Array = []
var schools: Array = []  # schools of jumping silver fish; Wren the Fisher can net them
var school_wait: float = 20.0
var school_test: bool = false
var dolphins: Array = []
var whale: Node3D = null  # a friendly whale; sailing close once a day earns a gift
var whale_centre: Vector3 = Vector3.ZERO
var whale_dive: float = 0.0
var whale_spout: CPUParticles3D = null
var ghost: Node3D = null  # a glowing ghost ship that only sails at night; catch it for a gift
var ghost_centre: Vector3 = Vector3.ZERO
var ghost_mat: StandardMaterial3D = null
var ghost_show: float = 0.0
var ghost_chase: bool = false
var ghost_heard: bool = false
var whale_chase: bool = false
var turtle: Node3D = null  # Mossback the giant turtle; sail beside him a while for a gift
var turtle_centre: Vector3 = Vector3.ZERO
var turtle_time: float = 0.0
var turtle_dive: float = 0.0
var turtle_chase: bool = false
var longneck: Node3D = null  # Longneck, a gentle sea dinosaur of the Far Sea near the Fossil Dunes
var longneck_centre: Vector3 = Vector3(507, 0, 441)
var longneck_time: float = 0.0
var longneck_dive: float = 0.0
var longneck_chase: bool = false
var lighthouse_beam: Node3D = null
var sea_bow: StandardMaterial3D = null
var isle_shots: bool = false
var island_labels: Array = []
var bottle_nodes: Array = []  # each: [node, island def]
var serpents: Array = []  # each: [node, centre, circle radius, phase]
var bite_cooldown: float = 0.0
var bell_wait: float = 0.0  # seconds until the ship's bell can ring again
var serpents_hide: float = 0.0  # seconds the serpents stay under after the bell
var bob: float = 0.0
var sunk: Node3D  # a glittering spot where a sunken chest can be hauled up
var sunk_wait: float = 0.0
var crate_wait: float = 0.0
var gates: Array = []  # race gates, in order; gate 0 is the start
var race_next: int = -1  # next gate to sail through, or -1 when no race is on
var race_time: float = 0.0
var ship_shot: int = 0
var ship_shot_time: float = 0.0
const RACE_LIMIT = 100.0
const WALL = 560.0  # how far the home sea reaches; the Storm Wall stands just outside
const FAR_EDGE = 1000.0  # the outer edge of the Far Sea
var wall_bolts: Array = []
var wall_told: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 99
	if main.upgrades.has("sails"):
		max_speed = 30.0
	if main.upgrades.has("brigantine"):
		max_speed *= 1.25
	if main.upgrades.has("galleon"):
		max_speed *= 1.2
	for def in main.open_islands():
		_build_island_model(def)
	boat = Node3D.new()
	add_child(boat)
	boat_model = U.ship(boat, 3 if main.upgrades.has("galleon") else (2 if main.upgrades.has("brigantine") else 1))
	print("SEA ship masts ", 3 if main.upgrades.has("galleon") else (2 if main.upgrades.has("brigantine") else 1), " sails ", get_tree().get_nodes_in_group("sail").size() if is_inside_tree() else -1)
	wake = Look.wake(boat, Vector3(0, -0.05, 3.2))
	spray = Look.spray(boat, Vector3(0, 0.1, -3.4))
	boat_model.rotation.y = -PI / 2.0
	if main.upgrades.has("brigantine"):
		boat_model.scale = Vector3(1.35, 1.35, 1.35)
	if main.upgrades.has("galleon"):
		boat_model.scale = Vector3(1.75, 1.75, 1.75)
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.far = 2000.0
	camera.position = Vector3(0, 17, 30)
	camera.rotation_degrees = Vector3(-24, 0, 0)
	boat.add_child(camera)
	camera.current = true
	var start: Dictionary = Data.island(start_id)
	var sp: Vector2 = start["sea_pos"]
	var r: float = start["radius"]
	boat.position = Vector3(sp.x - 30.0, 0, sp.y + r + 30.0)
	heading = -PI / 2.0
	boat.rotation.y = heading
	for i in range(14):
		var a: float = rng.randf_range(0.0, TAU)
		var d: float = rng.randf_range(90.0, 420.0)
		var pos: Vector3 = Vector3(cos(a) * d, 0, sin(a) * d)
		if _clear_of_islands(pos, 25.0):
			var crate: MeshInstance3D = U.mesh(self, U.box(Vector3(2.2, 2.2, 2.2)), Color(0.6, 0.4, 0.2), pos, Vector3(10, 30, 8))
			crates.append(crate)
	# Crates drift in the Far Sea too
	for i in range(8):
		var fa: float = rng.randf_range(0.0, TAU)
		var fd: float = rng.randf_range(640.0, 940.0)
		var fpos: Vector3 = Vector3(cos(fa) * fd, 0, sin(fa) * fd)
		if _clear_of_islands(fpos, 25.0):
			crates.append(U.mesh(self, U.box(Vector3(2.2, 2.2, 2.2)), Color(0.6, 0.4, 0.2), fpos, Vector3(10, 30, 8)))
	_add_storm_wall()
	if OS.get_cmdline_user_args().has("--far"):
		# test hook: start just inside the Storm Wall, pointing out to the Far Sea
		boat.position = Vector3(0, 0, 500)
		heading = PI
		boat.rotation.y = heading
	_add_sea_life()
	if OS.get_cmdline_user_args().has("--school"):
		school_test = true
		school_wait = 21.0
	if OS.get_cmdline_user_args().has("--lighthouse") and lighthouse_beam != null:
		# test hook: start a little way off the lighthouse, sailing past it
		var lh: Vector3 = lighthouse_beam.get_parent().position
		boat.position = lh + Vector3(-34, 0, 60)
		heading = 0.0
		boat.rotation.y = heading
	if OS.get_cmdline_user_args().has("--ghost") and ghost != null:
		# test hook: start right beside the ghost ship's circle
		ghost_chase = true
		boat.position = ghost_centre + Vector3(-10, 0, 75)
		heading = 0.0
		boat.rotation.y = heading
	if OS.get_cmdline_user_args().has("--longneck") and longneck != null:
		# test hook: start close to Longneck and sail along with him
		longneck_chase = true
		boat.position = longneck_centre + Vector3(-10, 0, 80)
		print("LONGNECK test start at ", boat.position)
	if OS.get_cmdline_user_args().has("--turtle") and turtle != null:
		# test hook: start close to the turtle and sail along with him
		turtle_chase = true
		boat.position = turtle_centre + Vector3(-10, 0, 85)
	if OS.get_cmdline_user_args().has("--whale") and whale != null:
		# test hook: start right beside the whale
		whale_chase = true
		boat.position = whale_centre + Vector3(-10, 0, 75)
		heading = 0.0
		boat.rotation.y = heading
	_add_bottles()
	_add_sunk()
	_add_race()


# The Storm Wall: a ring of dark thunderclouds around the home sea. Beyond it lies the Far Sea.
func _add_storm_wall() -> void:
	var wrng: RandomNumberGenerator = RandomNumberGenerator.new()
	wrng.seed = 2468
	var parts: Array = []
	var lump: SphereMesh = U.ball(1.0, 18)
	for i in range(44):
		var a: float = TAU * float(i) / 44.0
		var c: Vector3 = Vector3(cos(a), 0, sin(a)) * (WALL + 45.0 + wrng.randf_range(-12.0, 12.0))
		for k in range(6):
			# Big lumps low down, smaller puffs piled on top, so the wall billows like real storm cloud
			var size: float = wrng.randf_range(26.0, 40.0) * (1.0 if k < 3 else 0.6)
			var at: Vector3 = c + Vector3(wrng.randf_range(-20.0, 20.0), 20.0 + float(k % 3) * 20.0 + (14.0 if k >= 3 else 0.0) + wrng.randf_range(-6.0, 6.0), wrng.randf_range(-20.0, 20.0))
			var tone: float = wrng.randf_range(0.2, 0.32)
			parts.append([lump, Color(tone, tone + 0.02, tone + 0.07), U.xf(at, Vector3(0, wrng.randf_range(0.0, TAU), 0), Vector3(size * wrng.randf_range(0.9, 1.25), size * wrng.randf_range(0.55, 0.75), size))])
	var wall: MeshInstance3D = U.baked(self, U.merge(parts))
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Lightning flickers inside the clouds
	for i in range(6):
		var a2: float = TAU * float(i) / 6.0 + 0.3
		var bolt: OmniLight3D = OmniLight3D.new()
		bolt.light_color = Color(0.75, 0.85, 1.0)
		bolt.omni_range = 120.0
		bolt.light_energy = 0.0
		bolt.position = Vector3(cos(a2), 0, sin(a2)) * (WALL + 45.0) + Vector3(0, 30, 0)
		add_child(bolt)
		wall_bolts.append(bolt)


# Flickers the Storm Wall's lightning, turns back ships that are not strong enough, and
# cheers the first time the Galleon breaks through.
func _update_storm_wall(delta: float, pos: Vector3) -> Vector3:
	for i in range(wall_bolts.size()):
		var flicker: float = sin(bob * (5.0 + float(i)) + float(i) * 2.0) * sin(bob * 0.7 + float(i) * 1.3)
		wall_bolts[i].light_energy = 14.0 if flicker > 0.93 else 0.0
	wall_told = maxf(0.0, wall_told - delta)
	var flat: Vector2 = Vector2(pos.x, pos.z)
	main.set_far_look(smoothstep(WALL - 20.0, WALL + 90.0, flat.length()))
	var reach: float = FAR_EDGE if main.far_ready() else WALL
	if flat.length() > reach:
		flat = flat.normalized() * reach
		pos.x = flat.x
		pos.z = flat.y
	if not main.far_ready():
		if flat.length() > WALL - 25.0 and wall_told <= 0.0:
			wall_told = 12.0
			if main.upgrades.has("galleon"):
				main.hud.message("The Storm Wall! Giant waves turn the ship back. The Galleon needs an ironwood keel and storm sails to cross. Both are in the ship menu.", 9.0)
			else:
				main.hud.message("The Storm Wall! Giant waves turn the ship back. Only the mightiest ship could ever cross it.", 7.0)
	elif flat.length() > WALL + 10.0 and not main.tips.has("far_seen"):
		main.tips["far_seen"] = true
		main.hud.message("THE GALLEON BREAKS THROUGH THE STORM WALL! Welcome to the Far Sea, Captain Max. New islands are out here!", 10.0)
		main.sfx.play("fanfare")
		main.save_game()
	return pos


# A race course of orange gates. Sail through the start gate to begin.
func _add_race() -> void:
	var grng: RandomNumberGenerator = RandomNumberGenerator.new()
	grng.seed = 4321
	var at: Vector3 = Vector3(95, 0, 95)
	var angle: float = 0.6
	for i in range(6):
		if i > 0:
			for attempt in range(60):
				var a: float = angle + grng.randf_range(-0.9, 0.9)
				var next: Vector3 = at + Vector3(cos(a), 0, sin(a)) * grng.randf_range(95.0, 130.0)
				if _clear_of_islands(next, 40.0) and Vector2(next.x, next.z).length() < 500.0:
					at = next
					angle = a
					break
				angle += 0.5
		var gate: Node3D = Node3D.new()
		gate.position = at
		add_child(gate)
		var col: Color = Color(1.0, 0.45, 0.05)
		U.mesh(gate, U.cyl(0.6, 0.6, 27.0), col, Vector3(-16, 12.5, 0), Vector3.ZERO, 0.8)
		U.mesh(gate, U.cyl(0.6, 0.6, 27.0), col, Vector3(16, 12.5, 0), Vector3.ZERO, 0.8)
		U.mesh(gate, U.box(Vector3(32.0, 1.2, 0.5)), col, Vector3(0, 26, 0), Vector3.ZERO, 0.8)
		var tag: String = "RACE START" if i == 0 else str(i)
		var sign_label: Label3D = U.label3d(gate, tag, Vector3(0, 31, 0), 160, Color(1.0, 0.8, 0.3))
		sign_label.pixel_size = 0.04
		gates.append(gate)
	_show_gates()


func _show_gates() -> void:
	for i in range(gates.size()):
		gates[i].visible = i == 0 if race_next < 0 else i >= race_next
		var big: float = 1.25 if i == race_next else 1.0
		gates[i].scale = Vector3(big, big, big)


func _update_race(delta: float, pos: Vector3) -> void:
	if race_next >= 0:
		race_time += delta
		if race_time > RACE_LIMIT:
			race_next = -1
			_show_gates()
			main.hud.message("Out of time! Sail through the RACE START gate to try again.", 5.0)
			return
	var target: int = maxi(race_next, 0)
	var gate: Node3D = gates[target]
	gate.rotation.y = camera.global_rotation.y
	if Vector2(gate.position.x - pos.x, gate.position.z - pos.z).length() > 20.0:
		return
	if race_next < 0:
		race_next = 1
		race_time = 0.0
		main.sfx.play("whistle")
		main.hud.message("The race is on! Sail through gates 1 to 5 before the time runs out.", 5.0)
	elif race_next >= gates.size() - 1:
		race_next = -1
		var first: bool = main.race_best <= 0.0
		var record: bool = first or race_time < main.race_best
		if record:
			main.race_best = race_time
		var prize: int = 60 if first else (40 if record else 20)
		main.sfx.play("fanfare")
		main.add_gold(prize, "Race finished in " + str(snappedf(race_time, 0.1)) + " seconds!" + ("  NEW BEST TIME!" if record else "") + "  +" + str(prize) + " gold")
		main.save_game()
	else:
		race_next += 1
		main.sfx.play("coin")
	_show_gates()


# A ring of golden bubbles marks a sunken chest. It moves somewhere new after each haul.
func _add_sunk() -> void:
	sunk = Node3D.new()
	add_child(sunk)
	for i in range(8):
		var a: float = TAU * float(i) / 8.0
		var bubble: MeshInstance3D = U.mesh(sunk, U.sphere(1.3), Color(1.0, 0.8, 0.1), Vector3(cos(a) * 6.0, 0, sin(a) * 6.0), Vector3.ZERO, 2.5)
		bubble.set_meta("a", a)
	U.mesh(sunk, U.cyl(0.45, 0.45, 16.0), Color(1.0, 0.8, 0.1), Vector3(0, 8.0, 0), Vector3.ZERO, 2.5)
	_move_sunk()


func _move_sunk() -> void:
	for tries in range(60):
		var a: float = randf_range(0.0, TAU)
		var d: float = randf_range(120.0, 460.0)
		var pos: Vector3 = Vector3(cos(a) * d, 0, sin(a) * d)
		var free: bool = _clear_of_islands(pos, 45.0) and (boat == null or pos.distance_to(boat.position) > 110.0)
		for row in bottle_nodes:
			if row[0].position.distance_to(pos) < 60.0:
				free = false
		if free:
			sunk.position = pos
			break
	sunk.visible = true


func haul_sunk() -> void:
	sunk.visible = false
	sunk_wait = 45.0
	main.add_gold(30, "Hauled up a sunken chest: +30 gold! Watch for more golden bubbles.")


# One message in a bottle per island. Each tells Max where a secret treasure is buried.
func _add_bottles() -> void:
	var brng: RandomNumberGenerator = RandomNumberGenerator.new()
	for def in Data.islands():
		if main.bottles.has(def["id"]) or def.has("secret"):
			continue
		brng.seed = int(def["seed"]) + 900
		var sp: Vector2 = def["sea_pos"]
		var pos: Vector3 = Vector3.ZERO
		for attempt in range(40):
			var a: float = brng.randf_range(0.0, TAU)
			var dist: float = float(def["radius"]) + brng.randf_range(60.0, 110.0)
			pos = Vector3(sp.x + cos(a) * dist, 0, sp.y + sin(a) * dist)
			if _clear_of_islands(pos, 40.0) and Vector2(pos.x, pos.z).length() < 540.0:
				break
		var node: Node3D = Node3D.new()
		node.position = pos
		add_child(node)
		U.mesh(node, U.cyl(0.9, 1.6, 4.6), Color(0.05, 0.6, 0.15), Vector3(0, 1.2, 0), Vector3(25, 0, 15), 0.6)
		U.mesh(node, U.cyl(0.6, 0.6, 0.9), Color(0.6, 0.4, 0.2), Vector3(0.6, 3.6, -1.0), Vector3(25, 0, 15))
		U.mesh(node, U.sphere(1.0), Color(1.0, 1.0, 0.6), Vector3(0, 8.0, 0), Vector3.ZERO, 3.0)
		bottle_nodes.append([node, def])


func take_bottle(index: int) -> void:
	var row: Array = bottle_nodes[index]
	var def: Dictionary = row[1]
	bottle_nodes.remove_at(index)
	row[0].queue_free()
	main.bottles[def["id"]] = true
	main.save_game()
	var secret: String = "a treasure"
	for t in def["treasures"]:
		if t.size() > 6:
			secret = "the " + str(t[0])
	main.sfx.play("fanfare")
	main.hud.message("A message in a bottle!  \"I buried " + secret + " on " + str(def["name"]) + ". Biscuit's nose will find it.\"", 9.0)


func _add_sea_life() -> void:
	# Friendly dolphins that leap alongside the ship
	for i in range(3):
		var d: Node3D = Node3D.new()
		add_child(d)
		var body: MeshInstance3D = U.mesh(d, U.sphere(0.9), Color(0.2, 0.35, 0.6), Vector3.ZERO)
		body.scale = Vector3(0.55, 0.6, 1.8)
		U.mesh(d, U.cyl(0.0, 0.35, 0.8), Color(0.18, 0.3, 0.55), Vector3(0, 0.65, 0.1), Vector3(-25, 0, 0))
		U.mesh(d, U.box(Vector3(1.3, 0.08, 0.5)), Color(0.18, 0.3, 0.55), Vector3(0, 0, 1.6))
		dolphins.append(d)
	# Old Blue, a gentle whale who swims a slow circle and spouts. Visit her for a gift.
	var wtries: int = 0
	while whale == null and wtries < 200:
		wtries += 1
		var wa: float = rng.randf_range(0.0, TAU)
		var wd: float = rng.randf_range(150.0, 330.0)
		var wc: Vector3 = Vector3(cos(wa) * wd, 0, sin(wa) * wd)
		if not _clear_of_islands(wc, 90.0):
			continue
		whale_centre = wc
		whale = Node3D.new()
		add_child(whale)
		var blue: Color = Color(0.16, 0.3, 0.5)
		var wparts: Array = []
		wparts.append([U.ball(1.0, 16), blue, U.xf(Vector3(0, 0, 0), Vector3.ZERO, Vector3(3.6, 2.8, 8.5))])
		wparts.append([U.ball(1.0, 14), Color(0.8, 0.86, 0.9), U.xf(Vector3(0, -0.7, -0.6), Vector3.ZERO, Vector3(3.1, 2.3, 7.4))])
		wparts.append([U.ball(1.0, 12), blue, U.xf(Vector3(0, 0.2, 8.4), Vector3.ZERO, Vector3(1.5, 1.2, 3.4))])
		wparts.append([U.box(Vector3(6.0, 0.35, 2.0)), blue.darkened(0.15), U.xf(Vector3(0, 0.5, 11.6), Vector3(12, 0, 0))])
		wparts.append([U.box(Vector3(2.6, 0.3, 1.4)), blue.darkened(0.15), U.xf(Vector3(3.6, -0.9, -2.0), Vector3(0, -25, -20))])
		wparts.append([U.box(Vector3(2.6, 0.3, 1.4)), blue.darkened(0.15), U.xf(Vector3(-3.6, -0.9, -2.0), Vector3(0, 25, 20))])
		wparts.append([U.ball(0.3, 8), Color(0.05, 0.05, 0.08), U.xf(Vector3(2.6, 0.6, -5.2))])
		wparts.append([U.ball(0.3, 8), Color(0.05, 0.05, 0.08), U.xf(Vector3(-2.6, 0.6, -5.2))])
		U.baked(whale, U.merge(wparts))
	# Mossback, a giant old turtle with a little garden on his shell. He likes company.
	var ttries: int = 0
	while turtle == null and ttries < 200:
		ttries += 1
		var ta: float = rng.randf_range(0.0, TAU)
		var td: float = rng.randf_range(170.0, 420.0)
		var tc: Vector3 = Vector3(cos(ta) * td, 0, sin(ta) * td)
		if not _clear_of_islands(tc, 110.0):
			continue
		if whale != null and tc.distance_to(whale_centre) < 140.0:
			continue
		turtle_centre = tc
		turtle = Node3D.new()
		add_child(turtle)
		var shell: Color = Color(0.3, 0.42, 0.2)
		var skin: Color = Color(0.45, 0.6, 0.3)
		var tparts: Array = []
		tparts.append([U.ball(1.0, 16), shell, U.xf(Vector3(0, 0, 0), Vector3.ZERO, Vector3(4.4, 2.2, 5.4))])
		tparts.append([U.ball(1.0, 12), shell.darkened(0.25), U.xf(Vector3(0, -0.5, 0), Vector3.ZERO, Vector3(4.9, 1.2, 5.9))])
		for spot in [Vector3(0, 1.75, 0), Vector3(2.0, 1.25, 1.6), Vector3(-2.0, 1.25, 1.6), Vector3(2.0, 1.25, -1.8), Vector3(-2.0, 1.25, -1.8), Vector3(0, 1.4, 3.2), Vector3(0, 1.4, -3.3)]:
			tparts.append([U.ball(1.0, 8), shell.lightened(0.18), U.xf(spot, Vector3.ZERO, Vector3(1.1, 0.5, 1.1))])
		tparts.append([U.ball(1.0, 12), skin, U.xf(Vector3(0, 0.5, -6.6), Vector3.ZERO, Vector3(1.3, 1.1, 1.9))])
		tparts.append([U.ball(0.22, 8), Color(0.05, 0.05, 0.08), U.xf(Vector3(0.95, 0.9, -7.2))])
		tparts.append([U.ball(0.22, 8), Color(0.05, 0.05, 0.08), U.xf(Vector3(-0.95, 0.9, -7.2))])
		for side in [-1.0, 1.0]:
			tparts.append([U.ball(1.0, 10), skin, U.xf(Vector3(4.6 * side, -0.4, -3.0), Vector3(0, 30.0 * side, 0), Vector3(2.4, 0.35, 1.1))])
			tparts.append([U.ball(1.0, 10), skin, U.xf(Vector3(4.2 * side, -0.4, 3.6), Vector3(0, -35.0 * side, 0), Vector3(1.7, 0.3, 0.9))])
		tparts.append([U.ball(1.0, 8), skin, U.xf(Vector3(0, -0.2, 5.9), Vector3.ZERO, Vector3(0.5, 0.3, 1.0))])
		# the garden on his back: a small palm and two flowers
		tparts.append([U.cyl_low(0.14, 0.2, 2.6, 6), Color(0.5, 0.36, 0.2), U.xf(Vector3(0.3, 3.1, 0.6), Vector3(0, 0, -8))])
		for k in range(5):
			tparts.append([U.ball(1.0, 8), Color(0.25, 0.62, 0.22), U.xf(Vector3(0.5, 4.4, 0.6), Vector3(0, 72.0 * float(k), 28), Vector3(1.5, 0.12, 0.42)) * U.xf(Vector3(0.75, 0, 0))])
		tparts.append([U.ball(0.3, 8), Color(1.0, 0.45, 0.6), U.xf(Vector3(-1.5, 2.0, -0.6))])
		tparts.append([U.ball(0.3, 8), Color(1.0, 0.85, 0.3), U.xf(Vector3(1.4, 1.9, -1.6))])
		U.baked(turtle, U.merge(tparts))
	# Longneck: a gentle long-necked sea dinosaur who swims near the Fossil Dunes, out in the Far Sea
	longneck = Node3D.new()
	add_child(longneck)
	var lhide: Color = Color(0.25, 0.62, 0.6)
	var lbelly: Color = Color(0.85, 0.92, 0.75)
	var lparts: Array = []
	lparts.append([U.ball(1.0, 16), lhide, U.xf(Vector3(0, 0, 0), Vector3.ZERO, Vector3(3.2, 2.0, 5.2))])
	lparts.append([U.ball(1.0, 12), lbelly, U.xf(Vector3(0, -0.6, -0.4), Vector3.ZERO, Vector3(2.7, 1.6, 4.4))])
	for k in range(8):
		# the neck rises in a curve out of the water, leaning forward
		var nt: float = float(k) / 7.0
		lparts.append([U.ball(1.0, 10), lhide, U.xf(Vector3(0, 1.0 + nt * 6.4, -4.2 - sin(nt * PI * 0.5) * 3.2), Vector3.ZERO, Vector3.ONE * (1.15 - nt * 0.5))])
	lparts.append([U.ball(1.0, 12), lhide, U.xf(Vector3(0, 7.7, -8.3), Vector3.ZERO, Vector3(0.95, 0.75, 1.5))])
	lparts.append([U.ball(1.0, 8), lbelly, U.xf(Vector3(0, 7.45, -8.6), Vector3.ZERO, Vector3(0.75, 0.45, 1.2))])
	for side in [-1.0, 1.0]:
		lparts.append([U.ball(0.24, 8), Color(1, 1, 1), U.xf(Vector3(0.7 * side, 8.0, -8.5))])
		lparts.append([U.ball(0.13, 6), Color(0.05, 0.05, 0.08), U.xf(Vector3(0.84 * side, 8.02, -8.62))])
		lparts.append([U.ball(0.07, 5), Color(0.1, 0.3, 0.3), U.xf(Vector3(0.25 * side, 7.85, -9.7))])
		lparts.append([U.ball(1.0, 10), lhide.darkened(0.15), U.xf(Vector3(3.4 * side, -0.5, -2.6), Vector3(0, 30.0 * side, 0), Vector3(2.2, 0.3, 1.0))])
		lparts.append([U.ball(1.0, 10), lhide.darkened(0.15), U.xf(Vector3(3.1 * side, -0.5, 2.8), Vector3(0, -35.0 * side, 0), Vector3(1.7, 0.28, 0.85))])
	lparts.append([U.cyl_low(0.0, 1.3, 5.0, 8), lhide, U.xf(Vector3(0, 0.1, 6.6), Vector3(90, 0, 0))])
	for spot in [Vector3(0.8, 1.8, -1.2), Vector3(-0.9, 1.75, 0.4), Vector3(0.5, 1.8, 1.8), Vector3(-0.3, 1.9, -2.6)]:
		lparts.append([U.ball(1.0, 8), lhide.lightened(0.3), U.xf(spot, Vector3.ZERO, Vector3(0.6, 0.25, 0.6))])
	U.baked(longneck, U.merge(lparts))
	longneck.scale = Vector3.ONE * 1.4
	# The Ghost Ship: see-through and glowing, it sails a slow circle only at night
	var gtries: int = 0
	while ghost == null and gtries < 200:
		gtries += 1
		var ga: float = rng.randf_range(0.0, TAU)
		var gd: float = rng.randf_range(170.0, 380.0)
		var gc: Vector3 = Vector3(cos(ga) * gd, 0, sin(ga) * gd)
		if not _clear_of_islands(gc, 95.0):
			continue
		if whale != null and gc.distance_to(whale_centre) < 150.0:
			continue
		ghost_centre = gc
		ghost = U.ship(self, 2)
		ghost.scale = Vector3(1.25, 1.25, 1.25)
		ghost_mat = StandardMaterial3D.new()
		ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ghost_mat.albedo_color = Color(0.55, 1.0, 0.9, 0.0)
		ghost_mat.emission_enabled = true
		ghost_mat.emission = Color(0.3, 1.0, 0.85)
		ghost_mat.emission_energy_multiplier = 0.5
		ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		for part in ghost.find_children("*", "MeshInstance3D", true, false):
			part.material_override = ghost_mat
			part.remove_from_group("sail")  # or Max's sail paint would cover the ghost's sails
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for part in ghost.find_children("*", "Label3D", true, false):
			part.visible = false
		var glow: OmniLight3D = OmniLight3D.new()
		glow.light_color = Color(0.4, 1.0, 0.85)
		glow.light_energy = 2.0
		glow.omni_range = 26.0
		glow.position = Vector3(0, 4.0, 0)
		ghost.add_child(glow)
		ghost.visible = false
		whale_spout = Look.spray(whale, Vector3(0, 2.6, -3.0))
		whale_spout.amount = 70
		whale_spout.lifetime = 1.6
		whale_spout.direction = Vector3(0, 1, 0)
		whale_spout.spread = 12.0
		whale_spout.initial_velocity_min = 9.0
		whale_spout.initial_velocity_max = 13.0
		whale_spout.gravity = Vector3(0, -11.0, 0)
		whale_spout.scale_amount_min = 1.2
		whale_spout.scale_amount_max = 2.6
	# Grumpy sea serpents circling the open water. Steer around them!
	var tries: int = 0
	while serpents.size() < 3 and tries < 200:
		tries += 1
		var a: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(140.0, 400.0)
		var centre: Vector3 = Vector3(cos(a) * dist, 0, sin(a) * dist)
		if not _clear_of_islands(centre, 75.0):
			continue
		if whale != null and centre.distance_to(whale_centre) < 130.0:
			continue  # serpents keep well away from the whale
		var node: Node3D = Node3D.new()
		add_child(node)
		for j in range(6):
			var seg: MeshInstance3D = U.mesh(node, U.sphere(2.2 - float(j) * 0.25), Color(0.15, 0.55, 0.35), Vector3(0, 0, float(j) * 3.2))
			seg.set_meta("j", j)
		U.mesh(node, U.sphere(0.45), Color(1.0, 0.9, 0.2), Vector3(-0.9, 1.3, -1.5), Vector3.ZERO, 2.0)
		U.mesh(node, U.sphere(0.45), Color(1.0, 0.9, 0.2), Vector3(0.9, 1.3, -1.5), Vector3.ZERO, 2.0)
		U.mesh(node, U.cyl(0.0, 0.5, 1.6), Color(0.9, 0.3, 0.2), Vector3(0, 2.6, 0))
		serpents.append([node, centre, rng.randf_range(22.0, 34.0), rng.randf_range(0.0, TAU)])


func _update_sea_life(delta: float, ship_pos: Vector3, fwd: Vector3) -> void:
	var side: Vector3 = fwd.cross(Vector3.UP)
	for i in range(dolphins.size()):
		var d: Node3D = dolphins[i]
		var t: float = bob * 1.3 + float(i) * 2.1
		var lane: float = -16.0 if i == 1 else 15.0 + float(i) * 3.0
		var ahead: float = 6.0 + sin(t * 0.3) * 8.0 - float(i) * 5.0
		var was_under: bool = d.position.y < 0.0
		d.position = ship_pos + side * lane + fwd * ahead
		d.position.y = sin(t) * 2.4 - 1.0
		if was_under != (d.position.y < 0.0) and absf(speed_now) > 1.0:
			Look.puff(self, Vector3(d.position.x, 0.2, d.position.z), Color(1.0, 1.0, 1.0), 6)
		d.rotation.y = heading
		d.rotation.x = cos(t) * 0.7
	# The Ghost Ship fades in at night, sails its circle, and leaves a gift for a ship brave enough to come close
	if ghost != null:
		var caught: bool = int(main.tips.get("ghost_day", 0)) == main.day_number
		ghost_show = move_toward(ghost_show, 1.0 if (main.is_night and not caught) else 0.0, delta * 0.5)
		ghost.visible = ghost_show > 0.01
		if ghost.visible:
			var gang: float = bob * 0.1
			ghost.position = ghost_centre + Vector3(cos(gang), 0, sin(gang)) * 30.0
			ghost.position.y = 0.5 + sin(bob * 0.8) * 0.35
			ghost.rotation.y = -gang + PI
			ghost.rotation.z = sin(bob * 0.6) * 0.06
			ghost_mat.albedo_color.a = ghost_show * (0.3 + sin(bob * 1.7) * 0.07)
			var ggap: float = Vector2(ghost.position.x - ship_pos.x, ghost.position.z - ship_pos.z).length()
			# Its eerie tune drifts over the water when the ship first comes near
			if ggap < 110.0 and not ghost_heard and not caught:
				ghost_heard = true
				main.sfx.play("ghost")
			elif ggap > 180.0:
				ghost_heard = false
			if ggap < 24.0 and not caught and ghost_show > 0.6:
				main.tips["ghost_day"] = main.day_number
				main.gold += 40
				main.sfx.play("ghost")
				main.sfx.play("coin")
				U.sparkle(self, ghost.position + Vector3(0, 5.0, 0), Color(0.5, 1.0, 0.9))
				main.hud.message("You caught the Ghost Ship! Its glowing crew waves and tosses over a chest.  +40 gold. It sails again tomorrow night.", 8.0)
				print("GHOST caught gold ", main.gold)
				main.wish_event("ghost")
	# Mossback paddles a wide slow circle; keep him company for a while and he shares a find
	if turtle != null:
		var tang: float = bob * 0.045
		turtle.position = turtle_centre + Vector3(cos(tang), 0, sin(tang)) * 45.0
		turtle.position.y = -0.75 + sin(bob * 0.8) * 0.12
		turtle.rotation.y = -tang + PI
		turtle.rotation.z = sin(bob * 0.6) * 0.04
		var tgap: float = Vector2(turtle.position.x - ship_pos.x, turtle.position.z - ship_pos.z).length()
		# he ducks under a ship that comes too close, so nobody sails through him
		turtle_dive = move_toward(turtle_dive, 1.0 if tgap < 12.0 else 0.0, delta * 1.6)
		turtle.position.y -= turtle_dive * 7.0
		if int(main.tips.get("turtle_day", 0)) != main.day_number:
			if tgap < 28.0 and turtle_dive < 0.3:
				if turtle_time == 0.0:
					main.hud.message("Mossback the turtle blinks at you. Sail beside him for a little while!", 5.0)
				turtle_time += delta
				if turtle_time >= 8.0:
					turtle_time = 0.0
					main.tips["turtle_day"] = main.day_number
					main.gold += 35
					main.snacks = mini(main.snacks + 1, main.max_snacks)
					main.sfx.play("sparkle")
					main.sfx.play("coin")
					U.sparkle(self, turtle.position + Vector3(0, 5.0, 0), Color(0.6, 1.0, 0.6))
					main.hud.message("Mossback liked the company! He nudges over a mossy old chest.  +35 gold and a snack. He will want company again tomorrow.", 8.0)
					print("TURTLE escorted gold ", main.gold)
					main.wish_event("turtle")
			else:
				turtle_time = maxf(0.0, turtle_time - delta * 0.5)
	# Longneck swims a slow circle near the Fossil Dunes; sail beside him and he fetches something from the deep
	if longneck != null:
		var lang: float = bob * 0.05
		longneck.position = longneck_centre + Vector3(cos(lang), 0, sin(lang)) * 40.0
		longneck.position.y = -1.0 + sin(bob * 0.7) * 0.15
		longneck.rotation.y = -lang + PI
		longneck.rotation.x = sin(bob * 0.5) * 0.03
		var lgap: float = Vector2(longneck.position.x - ship_pos.x, longneck.position.z - ship_pos.z).length()
		longneck_dive = move_toward(longneck_dive, 1.0 if lgap < 14.0 else 0.0, delta * 1.6)
		longneck.position.y -= longneck_dive * 15.0
		if int(main.deeds.get("longneck_day", 0)) != main.day_number:
			if lgap < 30.0 and longneck_dive < 0.3:
				if longneck_time == 0.0:
					main.hud.message("A long neck rises from the waves! It is Longneck, a gentle sea dinosaur. Sail beside him for a little while!", 6.0)
					print("LONGNECK noticed the ship, gap ", snappedf(lgap, 0.1))
				longneck_time += delta
				if longneck_time >= 8.0:
					longneck_time = 0.0
					main.deeds["longneck_day"] = main.day_number
					main.gold += 60
					main.sfx.play("whale")
					main.sfx.play("coin")
					U.sparkle(self, longneck.position + Vector3(0, 9.0, 0), Color(0.5, 1.0, 0.9))
					main.hud.message("Longneck dips his head and comes up with a pearl from the deep!  +60 gold. He will bring another tomorrow.", 8.0)
					main.wish_event("longneck")
					main.test_view("longneck_gift", longneck.position + Vector3(0, 8, 0) + (longneck.position - ship_pos).normalized().rotated(Vector3.UP, 1.2) * 22.0, longneck.position + Vector3(0, 6, 0), 0.3)
					print("LONGNECK gift gold ", main.gold, " visits ", main.deeds["longneck"])
			else:
				longneck_time = maxf(0.0, longneck_time - delta * 0.5)
	# The whale swims her circle, rises to breathe and spout, and thanks a visiting ship with a gift
	if whale != null:
		var wang: float = bob * 0.12
		whale.position = whale_centre + Vector3(cos(wang), 0, sin(wang)) * 30.0
		var breath: float = sin(bob * 0.45)
		whale.position.y = -2.3 + maxf(0.0, breath) * 1.9
		whale.rotation.y = -wang + PI
		whale.rotation.x = cos(bob * 0.45) * 0.08
		whale_spout.emitting = breath > 0.75
		var wgap: float = Vector2(whale.position.x - ship_pos.x, whale.position.z - ship_pos.z).length()
		# She slips under the hull when the ship comes right over her
		whale_dive = move_toward(whale_dive, 1.0 if wgap < 17.0 else 0.0, delta * 1.5)
		whale.position.y -= whale_dive * 4.5
		if whale_dive > 0.3:
			whale_spout.emitting = false
		if wgap < 26.0 and int(main.tips.get("whale_day", 0)) != main.day_number:
			main.tips["whale_day"] = main.day_number
			main.wish_event("whale")
			main.gold += 25
			main.sfx.play("whale")
			main.sfx.play("coin")
			U.sparkle(self, whale.position + Vector3(0, 5.0, 0), Color(0.6, 0.9, 1.0))
			main.hud.message("Old Blue the whale sings hello and flips up a gift from the deep!  +25 gold. Visit her again tomorrow.", 8.0)
	bite_cooldown = maxf(0.0, bite_cooldown - delta)
	# The ship's bell: Space (or X on a gamepad) rings it, and every serpent dives out of the way
	bell_wait = maxf(0.0, bell_wait - delta)
	serpents_hide = maxf(0.0, serpents_hide - delta)
	if bell_wait <= 0.0 and main.upgrades.has("shipbell") and not main.menu_open and (Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_X)):
		bell_wait = 6.0
		serpents_hide = 25.0
		main.sfx.play("bell")
		main.sfx.play("sparkle")
		U.sparkle(self, ship_pos + Vector3(0, 6.0, 0), Color(1.0, 0.85, 0.3))
		main.hud.message("DING DING! The ship's bell rings out, and the sea serpents dive away.", 5.0)
	for row in serpents:
		var node: Node3D = row[0]
		var centre: Vector3 = row[1]
		var ang: float = bob * 0.35 + float(row[3])
		node.position = centre + Vector3(cos(ang), 0, sin(ang)) * float(row[2])
		row.resize(5)
		row[4] = move_toward(float(row[4]) if row[4] != null else 0.0, 1.0 if serpents_hide > 0.0 else 0.0, delta * 0.8)
		node.position.y = -0.3 - float(row[4]) * 7.0
		node.rotation.y = -ang + PI
		for seg in node.get_children():
			if seg.has_meta("j"):
				seg.position.y = sin(bob * 3.0 + float(seg.get_meta("j")) * 0.9) * 0.8
		if bite_cooldown <= 0.0 and float(row[4]) < 0.2 and Vector2(node.position.x - ship_pos.x, node.position.z - ship_pos.z).length() < 15.0:
			bite_cooldown = 5.0
			speed_now = -max_speed * 0.8
			var away: Vector3 = ship_pos - node.position
			away.y = 0.0
			if away.length() < 0.5:
				away = -fwd
			boat.position += away.normalized() * 14.0
			U.sparkle(self, ship_pos + Vector3(0, 3.0, 0), Color(1.0, 0.4, 0.3))
			var lost: int = mini(10, main.gold)
			main.gold -= lost
			main.sfx.play("hit")
			main.hud.message("A sea serpent snapped at the hull!  -" + str(lost) + " gold. Steer around it!", 7.0)


func _clear_of_islands(pos: Vector3, pad: float) -> bool:
	for def in Data.islands():
		var sp: Vector2 = def["sea_pos"]
		var r: float = def["radius"]
		if Vector2(pos.x - sp.x, pos.z - sp.y).length() < r + pad:
			return false
	return true


func _build_island_model(def: Dictionary) -> void:
	var sp: Vector2 = def["sea_pos"]
	var r: float = def["radius"]
	var center: Vector3 = Vector3(sp.x, 0, sp.y)
	# The same ground and sloping beach as when Max is ashore
	var land: CylinderMesh = U.cyl(r + 3.0, r + 7.0, 4.0)
	land.radial_segments = 96
	var land_mesh: MeshInstance3D = MeshInstance3D.new()
	land_mesh.mesh = land
	land_mesh.position = center + Vector3(0, -2.0, 0)
	land_mesh.material_override = Look.ground_material(def["sand"], def["grass"], r * 0.75, r)
	if ["ember", "dragon"].has(str(def["id"])):
		land_mesh.material_override.set_shader_parameter("ember", 1.0)
	if def["id"] == "frost":
		land_mesh.material_override.set_shader_parameter("glint", Color(0.8, 0.92, 1.0, 1.6))
	if def["id"] == "starfall":
		land_mesh.material_override.set_shader_parameter("glint", Color(0.85, 0.75, 1.0, 2.2))
	add_child(land_mesh)
	var beach: CylinderMesh = U.cyl(r + 2.6, r + 22.0, 1.6)
	beach.radial_segments = 96
	beach.cap_top = false
	beach.cap_bottom = false
	var beach_mesh: MeshInstance3D = MeshInstance3D.new()
	beach_mesh.mesh = beach
	beach_mesh.position = center + Vector3(0, -0.81, 0)
	beach_mesh.material_override = land_mesh.material_override
	add_child(beach_mesh)
	if str(def["id"]) == "cove":
		# Home's lighthouse: its beam sweeps the sea at night so Max can always find Pup's Cove
		var house: Node3D = Look.lighthouse(self, center + Vector3(-0.6, 0, -0.8) * (r + 6.0))
		lighthouse_beam = house.get_node("beam")
	if str(def["id"]) == "kraken":
		# the kraken's arms show from far off
		for k in range(7):
			var around: float = TAU * float(k) / 7.0 + 0.25
			if absf(angle_difference(around, PI * 0.5)) < 0.75:
				continue  # none on the landing side, as ashore
			var arm_tall: float = 1.4 + 0.6 * absf(sin(float(k) * 2.3))
			U.baked(self, Look.tentacle(arm_tall), center + Vector3(cos(around), 0.0, sin(around)) * (r + 11.5 + 3.0 * float(k % 2)), Vector3(0, -rad_to_deg(around) + 180.0 + 35.0 * sin(float(k) * 1.7), 0))
	if str(def["id"]) == "sky":
		# Skyreach floats on its cloud bank under its rainbow, from the sea too
		var bank: MeshInstance3D = U.baked(self, Look.cloud_bank(r), center)
		bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bow: MeshInstance3D = Look.rainbow(r)
		bow.position += center
		sea_bow = bow.material_override
		add_child(bow)
	print("SEA island ", def["id"], " trees ", str(def.get("trees", 0)))
	var title: String = def["name"]
	if def.has("volcano"):
		U.mesh(self, U.cyl(4.0, 13.0, 30.0), Color(0.2, 0.17, 0.17), center + Vector3(0, 15.0, -12.0))
		U.mesh(self, U.cyl(3.8, 3.8, 0.6), Color(1.0, 0.4, 0.1), center + Vector3(0, 30.0, -12.0), Vector3.ZERO, 3.0)
	if not main.can_land(def):
		title += "\n(needs a bigger ship)"
	if true:
		# Trees and rocks like the ones ashore, baked into one mesh for the whole island
		var trng: RandomNumberGenerator = RandomNumberGenerator.new()
		trng.seed = int(def["seed"]) + 1
		var parts: Array = []
		var leaf: Color = def["leaf"]
		var leaf2: Color = leaf.lightened(0.14)
		var bark: Color = Color(0.53, 0.38, 0.21)
		var snowy: bool = def["id"] == "frost"
		var shape: String = "palm"
		if ["garden", "sky", "candy"].has(str(def["id"])):
			shape = "round"
		elif def["id"] == "toy":
			shape = "cone"
		elif ["spooky", "thunder", "ember", "dragon"].has(str(def["id"])):
			shape = "bare"
		for i in range(int(def.get("trees", 0))):
			var a: float = trng.randf_range(0.0, TAU)
			var d: float = sqrt(trng.randf()) * r * 0.8
			var p: Vector3 = center + Vector3(cos(a) * d, 0, sin(a) * d - 4.0)
			var turn: float = trng.randf_range(0.0, 360.0)
			var tall: float = trng.randf_range(4.2, 6.4)
			if snowy:
				parts.append([U.cyl_low(0.22, 0.3, 1.4, 6), bark, U.xf(p + Vector3(0, 0.7, 0))])
				for layer in range(3):
					var f: float = float(layer)
					parts.append([U.cyl_low(0.0, 2.0 - f * 0.5, tall * 0.42, 7), Color(0.1, 0.38, 0.3), U.xf(p + Vector3(0, 1.4 + tall * 0.2 + f * tall * 0.22, 0))])
					parts.append([U.cyl_low(0.0, 1.1 - f * 0.28, tall * 0.2, 7), Color(0.97, 0.98, 1.0), U.xf(p + Vector3(0, 1.5 + tall * 0.31 + f * tall * 0.22, 0))])
				continue
			# each island's own kind of tree, as ashore, so islands can be told apart from the ship
			if shape == "round":
				parts.append([U.cyl_low(0.26, 0.36, tall * 0.6, 6), bark, U.xf(p + Vector3(0, tall * 0.3, 0))])
				var crown: Color = leaf if def["id"] == "candy" else Color(0.28, 0.6, 0.24)
				parts.append([U.ball(1.0, 8), crown, U.xf(p + Vector3(0, tall * 0.78, 0), Vector3(0, turn, 0), Vector3(2.3, 1.9, 2.3))])
				parts.append([U.ball(1.0, 6), leaf.lightened(0.1), U.xf(p + Vector3(1.1, tall * 0.95, 0.6), Vector3.ZERO, Vector3(1.2, 1.0, 1.2))])
				parts.append([U.ball(1.0, 6), leaf.lightened(0.1), U.xf(p + Vector3(-1.0, tall * 0.7, -0.9), Vector3.ZERO, Vector3(1.1, 0.9, 1.1))])
				continue
			if shape == "cone":
				parts.append([U.cyl_low(0.24, 0.3, 1.2, 6), bark, U.xf(p + Vector3(0, 0.6, 0))])
				for layer in range(3):
					var lf: float = float(layer)
					parts.append([U.cyl_low(0.0, 2.1 - lf * 0.55, tall * 0.42, 8), Color(0.13, 0.55, 0.3), U.xf(p + Vector3(0, 1.2 + tall * 0.2 + lf * tall * 0.22, 0))])
				parts.append([U.ball(0.3, 6), Color(1.0, 0.8, 0.15), U.xf(p + Vector3(0, 1.45 + tall * 0.86, 0))])
				continue
			if shape == "bare":
				var dark: Color = Color(0.2, 0.16, 0.15)
				var stem: Transform3D = U.xf(p, Vector3(0, turn, 0))
				parts.append([U.cyl_low(0.14, 0.34, tall, 6), dark, stem * U.xf(Vector3(0, tall * 0.5, 0))])
				for bk in range(4):
					var limb: Transform3D = stem * U.xf(Vector3(0, tall * (0.55 + 0.11 * float(bk)), 0), Vector3(0, 95.0 * float(bk), 0)) * U.xf(Vector3.ZERO, Vector3(0, 0, -52.0))
					parts.append([U.cyl_low(0.05, 0.12, tall * 0.42, 5), dark, limb * U.xf(Vector3(0, tall * 0.21, 0))])
					if def["id"] == "spooky":
						parts.append([U.ball(1.0, 6), Color(0.9, 0.45, 0.08), limb * U.xf(Vector3(0, tall * 0.42, 0), Vector3.ZERO, Vector3(0.8, 0.3, 0.8))])
				continue
			var base: Transform3D = U.xf(p, Vector3(0, turn, 0)) * U.xf(Vector3.ZERO, Vector3(0, 0, -9.0))
			parts.append([U.cyl_low(0.2, 0.32, tall, 6), bark, base * U.xf(Vector3(0, tall * 0.5, 0))])
			var top: Transform3D = base * U.xf(Vector3(0, tall, 0))
			for k in range(9):
				var frond: Transform3D = top * U.xf(Vector3.ZERO, Vector3(0, 51.4 * float(k), 0)) * U.xf(Vector3.ZERO, Vector3(-18, 0, 0))
				parts.append([U.box(Vector3(0.6, 0.06, 1.3)), leaf if k % 2 == 0 else leaf2, frond * U.xf(Vector3(0, 0, 0.65))])
				frond = frond * U.xf(Vector3(0, 0, 1.3)) * U.xf(Vector3.ZERO, Vector3(34, 0, 0))
				parts.append([U.box(Vector3(0.42, 0.06, 1.1)), leaf if k % 2 == 0 else leaf2, frond * U.xf(Vector3(0, 0, 0.55))])
		var stone: Color = Color(0.5, 0.5, 0.53)
		if def.has("volcano"):
			stone = Color(0.22, 0.2, 0.2)
		elif snowy:
			stone = Color(0.62, 0.68, 0.78)
		var rock: Mesh = U.rock_mesh(float(int(def["seed"]) % 7), 0.3)
		for i in range(int(def.get("rocks", 0)) / 2):
			var ra: float = trng.randf_range(0.0, TAU)
			var rd: float = sqrt(trng.randf()) * r * 0.92
			var size: float = trng.randf_range(1.2, 3.2)
			parts.append([rock, stone, U.xf(center + Vector3(cos(ra) * rd, size * 0.25, sin(ra) * rd), Vector3(0, trng.randf_range(0.0, 360.0), 0), Vector3(size, size * 0.8, size))])
		for i in range(int(def.get("bushes", 0)) / 2):
			var ba: float = trng.randf_range(0.0, TAU)
			var bd: float = sqrt(trng.randf()) * r * 0.7
			var bs: float = trng.randf_range(0.7, 1.3)
			parts.append([U.ball(1.0, 8), leaf.darkened(0.12), U.xf(center + Vector3(cos(ba) * bd, bs * 0.4, sin(ba) * bd), Vector3.ZERO, Vector3(bs * 1.3, bs * 0.8, bs * 1.2))])
		if parts.size() > 0:
			U.baked(self, U.merge(parts), Vector3.ZERO)
		var total: int = def["treasures"].size()
		var got: int = main.found.get(def["id"], []).size()
		if main.upgrades.has("spyglass"):
			title += "\n" + str(total - got) + (" treasure left" if total - got == 1 else " treasures left")
		elif got >= total:
			title += "\n(all treasure found)"
	var title_label: Label3D = U.label3d(self, title, center + Vector3(0, 52.0, 0), 128, Color(1.0, 0.95, 0.7))
	title_label.pixel_size = 0.06
	title_label.visibility_range_begin = 130.0
	island_labels.append(title_label)


func _physics_process(delta: float) -> void:
	if not isle_shots and main._arg("--isles") and visible and main.mode == "sea":
		# test hook: a picture of each island with its own look, as seen from a ship lying off it
		isle_shots = true
		var turn_no: int = 0
		for def in main.open_islands():
			if ["garden", "sky", "candy", "toy", "spooky", "ember", "kraken", "thunder"].has(str(def["id"])):
				var c: Vector3 = Vector3(def["sea_pos"].x, 0, def["sea_pos"].y)
				main.test_view("isle_" + str(def["id"]), c + Vector3(30.0, 20.0, float(def["radius"]) + 80.0), c + Vector3(0, 8.0, 0), 3.0 + 1.3 * float(turn_no))
				turn_no += 1
		print("SEA isle pictures ", turn_no)
	if main._arg("--shipshot") and visible and main.mode == "sea":
		# test hook: pictures of the ship from the front quarter and from behind, from further out
		ship_shot_time += delta
		var ship_far: float = boat_model.scale.x * 1.25
		if ship_shot == 0 and ship_shot_time > 4.0:
			ship_shot = 1
			main.test_view("ship_front", boat.global_position + boat.global_basis * Vector3(15, 9, -24) * ship_far, boat.global_position + Vector3(0, 8, 0), 0.0)
		elif ship_shot == 1 and ship_shot_time > 7.0:
			ship_shot = 2
			main.test_view("ship_back", boat.global_position + boat.global_basis * Vector3(-12, 10, 24) * ship_far, boat.global_position + Vector3(0, 8, 0), 0.0)
		elif ship_shot == 2 and ship_shot_time > 10.0:
			ship_shot = 3
			main.test_view("ship_side", boat.global_position + boat.global_basis * Vector3(26, 7, -3) * ship_far, boat.global_position + Vector3(0, 8, 0), 0.0)
	bob += delta
	if sea_bow != null:
		var bow_lit: float = lerpf(0.22, 1.0, main.daylight)
		sea_bow.albedo_color = Color(bow_lit, bow_lit, bow_lit, lerpf(0.28, 0.72, main.daylight))
	if lighthouse_beam != null:
		lighthouse_beam.visible = main.daylight < 0.5
		lighthouse_beam.rotation.y = bob * 0.7
	var turn: float = 0.0
	var thrust: float = 0.0
	if not main.menu_open:
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			turn += 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			turn -= 1.0
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			thrust = 1.0
		elif Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			thrust = -0.35
	if not main.menu_open:
		var stick: Vector2 = Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
		if absf(stick.x) > 0.25:
			turn -= stick.x
		if stick.y < -0.25 or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.3:
			thrust = 1.0
		elif stick.y > 0.5:
			thrust = -0.35
	speed_now = move_toward(speed_now, thrust * max_speed, 14.0 * delta)
	heading += turn * 0.7 * delta
	if longneck_chase and longneck != null:
		var lout: Vector3 = longneck.position - longneck_centre
		lout.y = 0.0
		var ldiff: Vector3 = longneck_centre + lout.normalized() * 58.0 - boat.position
		heading = atan2(-ldiff.x, -ldiff.z)
		if ldiff.length() < 8.0:
			speed_now = minf(speed_now, 2.5)
	if turtle_chase and turtle != null:
		# aim for a spot beside him, on the outside of his circle
		var tout: Vector3 = turtle.position - turtle_centre
		tout.y = 0.0
		var tdiff: Vector3 = turtle_centre + tout.normalized() * 63.0 - boat.position
		heading = atan2(-tdiff.x, -tdiff.z)
		if tdiff.length() < 8.0:
			speed_now = minf(speed_now, 2.5)
	if whale_chase and whale != null:
		heading = atan2(-(whale.position.x - boat.position.x), -(whale.position.z - boat.position.z))
	if ghost_chase and ghost != null and ghost.visible:
		# test hook: steer straight at the Ghost Ship
		heading = atan2(-(ghost.position.x - boat.position.x), -(ghost.position.z - boat.position.z))
	boat.rotation.y = heading
	var fwd: Vector3 = Vector3(0, 0, -1).rotated(Vector3.UP, heading)
	var pos: Vector3 = boat.position + fwd * speed_now * delta
	pos.y = 0.0

	# Keep out of islands and inside the charted sea
	near = null
	for def in main.open_islands():
		var sp: Vector2 = def["sea_pos"]
		var r: float = def["radius"]
		var flat: Vector2 = Vector2(pos.x - sp.x, pos.z - sp.y)
		var d: float = flat.length()
		if d < r + 12.0 and d > 0.01:
			flat = flat / d * (r + 12.0)
			pos.x = sp.x + flat.x
			pos.z = sp.y + flat.y
			# The bow swings to run along the shore, so the ship glides past instead of grinding
			var tangent: Vector2 = Vector2(-flat.y, flat.x).normalized()
			if tangent.dot(Vector2(fwd.x, fwd.z)) < 0.0:
				tangent = -tangent
			if speed_now > 1.0:
				heading = lerp_angle(heading, atan2(-tangent.x, -tangent.y), minf(1.0, 2.5 * delta))
		if d < r + 30.0:
			near = def
	pos = _update_storm_wall(delta, pos)
	boat.position = pos
	boat_model.position.y = sin(bob * 1.4) * 0.25
	if wake != null:
		wake.emitting = absf(speed_now) > 2.0
		# Foam takes on the light of the hour: bright by day, dim blue at night
		var foam_tint: Color = Color(0.3, 0.38, 0.55).lerp(Color(1.0, 1.0, 1.0), main.daylight)
		wake.material_override.albedo_color = Color(foam_tint.r, foam_tint.g, foam_tint.b, 0.6)
		if spray != null:
			spray.material_override.albedo_color = Color(foam_tint.r, foam_tint.g, foam_tint.b, 0.7)
	if spray != null:
		spray.emitting = speed_now > 5.0
	boat_model.rotation.x = sin(bob * 1.1) * 0.04 - turn * 0.06 * absf(speed_now) / max_speed

	_update_sea_life(delta, pos, fwd)
	# Island names stay out of the HUD text in the top corners
	var view: Vector2 = get_viewport().get_visible_rect().size
	for l in island_labels:
		var shown: bool = not camera.is_position_behind(l.global_position)
		if shown:
			var at: Vector2 = camera.unproject_position(l.global_position)
			if (at.y < view.y * 0.45 and at.x < view.x * 0.36) or (at.y < view.y * 0.3 and at.x > view.x * 0.7):
				shown = false
			# ...and out from behind the message box at the top
			if main.hud.toast.visible and at.y < view.y * 0.22 and at.x > view.x * 0.3 and at.x < view.x * 0.7:
				shown = false
		l.visible = shown and not main.photo_busy
	for i in range(bottle_nodes.size() - 1, -1, -1):
		var b: Node3D = bottle_nodes[i][0]
		b.position.y = sin(bob * 1.5 + float(i)) * 0.4
		b.rotation.y = bob * 0.8
		if Vector2(b.position.x - pos.x, b.position.z - pos.z).length() < 17.0:
			take_bottle(i)
	for i in range(crates.size() - 1, -1, -1):
		var crate: MeshInstance3D = crates[i]
		crate.position.y = sin(bob * 1.7 + float(i)) * 0.3 - 0.4
		if crate.position.distance_to(pos) < 9.0:
			crates.remove_at(i)
			crate.queue_free()
			main.add_gold(8, "Fished a floating crate out of the sea: +8 gold!")
			main.wish_event("crates")
	# New crates drift in, so the sea never runs dry
	if crates.size() < 10:
		crate_wait += delta
		if crate_wait > 25.0:
			crate_wait = 0.0
			var ca: float = randf_range(0.0, TAU)
			var cpos: Vector3 = pos + Vector3(cos(ca), 0, sin(ca)) * randf_range(130.0, 220.0)
			if _clear_of_islands(cpos, 25.0) and Vector2(cpos.x, cpos.z).length() < 540.0:
				crates.append(U.mesh(self, U.box(Vector3(2.2, 2.2, 2.2)), Color(0.6, 0.4, 0.2), cpos, Vector3(10, 30, 8)))
	# Schools of silver fish leap in a ring. With Wren the Fisher aboard, sailing through nets a catch.
	for i in range(schools.size() - 1, -1, -1):
		var school: Node3D = schools[i]
		var n: int = 0
		for fish in school.get_children():
			if fish.has_meta("wings"):
				# Gulls wheel over the school, so it can be spotted from far off
				var ga2: float = bob * 0.9 + float(n) * 2.1
				fish.position = Vector3(cos(ga2) * 8.0, 15.0 + sin(bob + float(n)) * 1.5, sin(ga2) * 8.0)
				fish.rotation.y = -ga2
				var flap: float = sin(bob * 6.0 + float(n)) * 0.55
				var wings: Array = fish.get_meta("wings")
				wings[0].rotation.z = flap
				wings[1].rotation.z = -flap
				n += 1
				continue
			if not (fish is MeshInstance3D):
				continue
			var ph: float = bob * 2.4 + float(n) * 0.9
			var fa: float = float(n) * 0.9 + bob * 0.35
			fish.position = Vector3(cos(fa) * 6.0, sin(ph) * 3.0 - 1.2, sin(fa) * 6.0)
			fish.rotation = Vector3(-cos(ph) * 0.9, -fa, 0)
			n += 1
		if not school.has_meta("heard") and school.position.distance_to(pos) < 70.0:
			school.set_meta("heard", true)
			main.sfx.play("gull", 0.08)
		if school.position.distance_to(pos) < 12.0:
			schools.remove_at(i)
			Look.puff(self, school.position + Vector3(0, 0.3, 0), Color(1.0, 1.0, 1.0), 10)
			school.queue_free()
			main.sfx.play("splash")
			if main.crew.has("fisher"):
				if main.snacks < main.max_snacks:
					main.snacks += 1
					main.add_gold(10, "Wren nets a school of silver fish: +10 gold and a snack for Biscuit!")
				else:
					main.add_gold(10, "Wren nets a school of silver fish: +10 gold!")
				print("SCHOOL netted gold ", main.gold)
				main.wish_event("school")
			else:
				main.hud.message("A school of silver fish darts away. A fisher on the crew could net them!", 5.0)
				print("SCHOOL scattered")
	if schools.size() < 4:
		school_wait += delta
		if school_wait > 22.0:
			school_wait = 0.0
			var sa: float = randf_range(0.0, TAU)
			var spos: Vector3 = pos + Vector3(cos(sa), 0, sin(sa)) * randf_range(90.0, 190.0)
			if school_test:
				spos = pos + fwd * 120.0 + Vector3(fwd.z, 0, -fwd.x) * 3.0
			if _clear_of_islands(spos, 25.0) and Vector2(spos.x, spos.z).length() < 540.0:
				var school: Node3D = Node3D.new()
				school.position = spos
				add_child(school)
				for k in range(7):
					U.baked(school, U.merge([
						[U.ball(1.0, 8), Color(0.8, 0.86, 0.92), U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(0.6, 0.95, 2.0))],
						[U.box(Vector3(0.14, 1.4, 0.9)), Color(0.55, 0.65, 0.8), U.xf(Vector3(0, 0, 2.2))]]))
				var fizz: CPUParticles3D = Look.spray(school, Vector3.ZERO)
				fizz.amount = 70
				fizz.emission_box_extents = Vector3(6.5, 0.1, 6.5)
				fizz.scale_amount_min = 1.5
				fizz.scale_amount_max = 3.0
				for g in range(3):
					var bird: Node3D = Look.gull(school)
					bird.scale = Vector3(1.6, 1.6, 1.6)
				schools.append(school)
	_update_race(delta, pos)
	if sunk.visible:
		for bubble in sunk.get_children():
			if bubble.has_meta("a"):
				bubble.position.y = sin(bob * 2.0 + float(bubble.get_meta("a")) * 2.0) * 0.5
		sunk.rotation.y = bob * 0.5
		if Vector2(sunk.position.x - pos.x, sunk.position.z - pos.z).length() < 13.0:
			haul_sunk()
	else:
		sunk_wait -= delta
		if sunk_wait <= 0.0:
			_move_sunk()


# A simple spoken chart: where each island is from the ship.
func chart_text() -> String:
	var needs_ship: bool = false
	var text: String = ""
	var fwd: Vector3 = Vector3(0, 0, -1).rotated(Vector3.UP, heading)
	var suggested: bool = false
	var locked: Array = []
	var out_far: bool = Vector2(boat.position.x, boat.position.z).length() > WALL
	for def in main.open_islands():
		if def.has("far") != out_far:
			continue  # the chart shows the islands on this side of the Storm Wall
		var sp: Vector2 = def["sea_pos"]
		var to: Vector2 = Vector2(sp.x - boat.position.x, sp.y - boat.position.z)
		var dist: float = maxf(0.0, to.length() - float(def["radius"]))
		var cross: float = fwd.x * to.y - fwd.z * to.x
		var dot: float = fwd.x * to.x + fwd.z * to.y
		var angle: float = rad_to_deg(atan2(cross, dot))
		var where: String = "behind you"
		if absf(angle) < 25.0:
			where = "straight ahead"
		elif absf(angle) < 150.0:
			if angle > 0.0:
				where = "to the right"
			else:
				where = "to the left"
		if not main.can_land(def):
			# islands the ship cannot reach yet share one short line, so the chart stays easy to read
			locked.append(str(def["name"]))
			needs_ship = true
			continue
		text += "\n" + str(def["name"]) + ": " + str(int(dist)) + " m " + where
		if main.found.get(def["id"], []).size() >= def["treasures"].size():
			text += "  (all found)"
		if not suggested and str(def["id"]) != "cove" and main.found.get(def["id"], []).size() < def["treasures"].size():
			# Points a new captain at the first island that still has treasure
			suggested = true
			text += "  <- a good next stop"
	var wall_dist: int = int(absf(WALL - Vector2(boat.position.x, boat.position.z).length()))
	if out_far:
		text += "\nThe Storm Wall, " + str(wall_dist) + " m away. Home: " + _where(Vector2(-boat.position.x, -boat.position.z), fwd)
	elif main.far_ready():
		text += "\nThe Far Sea lies through the Storm Wall, " + str(wall_dist) + " m away"
	elif main.upgrades.has("galleon"):
		text += "\nThe Storm Wall: the Galleon needs an ironwood keel and storm sails"
	if gates.size() > 0 and not out_far:
		if race_next >= 0:
			text += "\nRace gate " + str(race_next) + "/" + str(gates.size() - 1) + ": " + str(int(RACE_LIMIT - race_time)) + " s, " + _where(Vector2(gates[race_next].position.x - boat.position.x, gates[race_next].position.z - boat.position.z), fwd)
		else:
			text += "\nRace start: " + _where(Vector2(gates[0].position.x - boat.position.x, gates[0].position.z - boat.position.z), fwd)
			if main.race_best > 0.0:
				text += "  (best " + str(snappedf(main.race_best, 0.1)) + " s)"
	if whale != null and Vector2(boat.position.x, boat.position.z).length() < WALL:
		text += "\nOld Blue the whale: " + _where(Vector2(whale.position.x - boat.position.x, whale.position.z - boat.position.z), fwd) + ("" if int(main.tips.get("whale_day", 0)) != main.day_number else "  (visited today)")
	if turtle != null and Vector2(boat.position.x, boat.position.z).length() < WALL:
		text += "\nMossback the turtle: " + _where(Vector2(turtle.position.x - boat.position.x, turtle.position.z - boat.position.z), fwd) + ("" if int(main.tips.get("turtle_day", 0)) != main.day_number else "  (visited today)")
	if longneck != null and Vector2(boat.position.x, boat.position.z).length() >= WALL:
		text += "\nLongneck the sea dinosaur: " + _where(Vector2(longneck.position.x - boat.position.x, longneck.position.z - boat.position.z), fwd) + ("" if int(main.deeds.get("longneck_day", 0)) != main.day_number else "  (visited today)")
	if ghost != null and ghost.visible and Vector2(boat.position.x, boat.position.z).length() < WALL:
		text += "\nA ghostly glow: " + _where(Vector2(ghost.position.x - boat.position.x, ghost.position.z - boat.position.z), fwd)
	var wish_line: String = main.wish_text()  # asked first: the day's wish is only chosen when someone asks for it
	if Vector2(boat.position.x, boat.position.z).length() < WALL or str(main.wish.get("kind", "")) in ["longneck", "ptero"]:
		text += "\n" + wish_line
	var near_school: Node3D = null
	for s in schools:
		if near_school == null or s.position.distance_to(boat.position) < near_school.position.distance_to(boat.position):
			near_school = s
	if near_school != null:
		text += "\nLeaping fish: " + _where(Vector2(near_school.position.x - boat.position.x, near_school.position.z - boat.position.z), fwd)
	if sunk != null and sunk.visible:
		text += "\nGolden bubbles: " + _where(Vector2(sunk.position.x - boat.position.x, sunk.position.z - boat.position.z), fwd)
	if needs_ship:
		text += "\n" + str(locked.size()) + (" island needs" if locked.size() == 1 else " islands need") + " a bigger ship, for sale in the ship menu" + ((": " + ", ".join(locked)) if locked.size() <= 3 else "")
	return text


func _where(to: Vector2, fwd: Vector3) -> String:
	var angle: float = rad_to_deg(atan2(fwd.x * to.y - fwd.z * to.x, fwd.x * to.x + fwd.z * to.y))
	var where: String = "behind you"
	if absf(angle) < 25.0:
		where = "straight ahead"
	elif absf(angle) < 150.0:
		where = "to the right" if angle > 0.0 else "to the left"
	return str(int(to.length())) + " m " + where


func prompt() -> String:
	if near == null:
		return ""
	if not main.can_land(near):
		return near["name"] + "  -  the sea is too rough here for this ship. Buy the Brigantine!"
	return "Press E to land on " + near["name"]
