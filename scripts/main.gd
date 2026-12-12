extends Node3D
# Full Sail prototype: the tutorial island.
# Builds the whole world from simple shapes, runs the day and night cycle,
# and keeps score.

const U = preload("res://scripts/util.gd")
const PlayerScript = preload("res://scripts/player.gd")
const DogScript = preload("res://scripts/dog.gd")
const TreasureScript = preload("res://scripts/treasure.gd")
const CreatureScript = preload("res://scripts/creature.gd")
const HudScript = preload("res://scripts/hud.gd")

const ISLAND_RADIUS = 57.0
const CYCLE_SECONDS = 420.0  # one full day and night, in seconds
const NIGHT_START = 0.65  # the part of the cycle where night begins
const TOTAL_TREASURES = 10
const MAX_SNACKS = 5
const VERSION = "0.2"

var player
var dog
var hud
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var marker: MeshInstance3D
var decoy: Node3D

var cargo_pos: Vector3 = Vector3(0, 0, 52)
var spawn_pos: Vector3 = Vector3(0, 0.3, 41)

var time_of_day: float = 0.06
var day_number: int = 1
var daylight: float = 1.0
var is_night: bool = false

var shells: int = 0
var snacks: int = MAX_SNACKS
var delivered: int = 0
var uncovered: int = 0
var defeated: int = 0
var support_used: bool = false
var tutorial_step: int = 0
var decoy_timer: float = 0.0
var decoy_cooldown: float = 0.0
var decoy_pos: Vector3 = Vector3.ZERO
var current_target = null
var shell_nodes: Array = []
var treasures: Array = []
var reserved: Array = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 2026
	_build_sky()
	_build_island()
	_build_ship()
	_spawn_treasures()
	_spawn_creatures()
	_build_signs()
	_scatter_scenery()
	_scatter_shells()

	hud = HudScript.new()
	add_child(hud)

	player = PlayerScript.new()
	player.main = self
	add_child(player)
	player.global_position = spawn_pos
	player.yaw = 0.0

	dog = DogScript.new()
	dog.main = self
	add_child(dog)
	dog.global_position = spawn_pos + Vector3(2.0, 0.0, 1.0)

	marker = U.mesh(self, U.cyl(0.35, 0.0, 0.6), Color(1.0, 0.9, 0.2), Vector3.ZERO, Vector3.ZERO, 2.0)
	marker.visible = false

	decoy = Node3D.new()
	add_child(decoy)
	U.mesh(decoy, U.sphere(0.3), Color(0.45, 0.3, 0.15), Vector3(0, 0.3, 0))
	U.label3d(decoy, "CLACK! CLACK!", Vector3(0, 1.4, 0), 72, Color(1.0, 0.6, 0.2))
	decoy.visible = false

	_update_log()
	hud.message("Welcome to Pup's Cove, Captain Max!", 5.0)


# ---------------------------------------------------------------- world

func _build_sky() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	_update_sky()


func _build_island() -> void:
	# Sand base. Its top surface is at height zero.
	U.mesh(self, U.cyl(60.0, 64.0, 4.0), Color(0.93, 0.85, 0.6), Vector3(0, -2.0, 0))
	var ground: CylinderShape3D = CylinderShape3D.new()
	ground.radius = 60.0
	ground.height = 4.0
	U.solid(self, ground, Vector3(0, -2.0, 0))
	# Grass in the middle (looks only)
	U.mesh(self, U.cyl(43.0, 44.0, 0.1), Color(0.35, 0.7, 0.3), Vector3(0, 0.0, -4.0))
	# Sea
	var sea_mesh: PlaneMesh = PlaneMesh.new()
	sea_mesh.size = Vector2(900.0, 900.0)
	var sea: MeshInstance3D = U.mesh(self, sea_mesh, Color(0.1, 0.45, 0.75, 0.85), Vector3(0, -0.6, 0))
	var sea_mat: StandardMaterial3D = U.mat(Color(0.1, 0.45, 0.75, 0.85))
	sea_mat.roughness = 0.15
	sea_mat.metallic = 0.2
	sea.material_override = sea_mat


func _build_ship() -> void:
	var wood: Color = Color(0.5, 0.32, 0.16)
	var dark_wood: Color = Color(0.35, 0.2, 0.1)
	# Dock
	U.mesh(self, U.box(Vector3(3.0, 0.25, 12.0)), wood, Vector3(0, 0.1, 60.0))
	for z in [55.0, 60.0, 65.0]:
		U.mesh(self, U.cyl(0.2, 0.2, 2.0), dark_wood, Vector3(-1.4, -0.3, z))
		U.mesh(self, U.cyl(0.2, 0.2, 2.0), dark_wood, Vector3(1.4, -0.3, z))
	# The Marlin
	var ship: Node3D = Node3D.new()
	ship.position = Vector3(0, 0, 73.0)
	add_child(ship)
	U.mesh(ship, U.box(Vector3(14.0, 2.4, 5.0)), wood, Vector3(0, 0.4, 0))
	U.mesh(ship, U.box(Vector3(3.0, 2.0, 4.0)), wood, Vector3(-8.0, 0.9, 0), Vector3(0, 0, -25))
	U.mesh(ship, U.box(Vector3(3.5, 3.2, 5.0)), dark_wood, Vector3(6.0, 1.6, 0))
	U.mesh(ship, U.box(Vector3(14.2, 0.3, 5.2)), dark_wood, Vector3(0, 1.7, 0))
	U.mesh(ship, U.cyl(0.25, 0.3, 12.0), dark_wood, Vector3(0, 7.5, 0))
	U.mesh(ship, U.box(Vector3(7.0, 5.5, 0.15)), Color(0.97, 0.95, 0.88), Vector3(0, 8.5, -0.4), Vector3(0, 90, 0))
	U.mesh(ship, U.box(Vector3(1.6, 1.0, 0.08)), Color(0.85, 0.1, 0.1), Vector3(0.8, 14.0, 0))
	var name_label: Label3D = U.label3d(ship, "THE MARLIN", Vector3(0, 4.2, -2.8), 160, Color(1.0, 0.9, 0.5), false)
	name_label.rotation_degrees = Vector3(0, 180, 0)
	# Cargo spot on the beach where Biscuit drops treasure
	U.mesh(self, U.cyl(2.2, 2.2, 0.06), Color(0.95, 0.8, 0.2), Vector3(cargo_pos.x, 0.03, cargo_pos.z))
	U.mesh(self, U.box(Vector3(1.0, 1.0, 1.0)), wood, cargo_pos + Vector3(-2.8, 0.5, 0.5))
	U.mesh(self, U.box(Vector3(0.8, 0.8, 0.8)), dark_wood, cargo_pos + Vector3(-2.6, 1.4, 0.4), Vector3(0, 30, 0))
	U.mesh(self, U.cyl(0.07, 0.07, 3.5), dark_wood, cargo_pos + Vector3(2.8, 1.75, 0))
	U.mesh(self, U.box(Vector3(1.2, 0.7, 0.05)), Color(0.2, 0.4, 0.9), cargo_pos + Vector3(3.4, 3.1, 0))
	var cargo_label: Label3D = U.label3d(self, "SHIP CARGO", cargo_pos + Vector3(0, 3.4, 2.5), 64, Color(1.0, 0.9, 0.5), false)
	cargo_label.rotation_degrees = Vector3(0, 180, 0)
	cargo_label.visibility_range_end = 40.0
	reserved.append([cargo_pos, 9.0])
	reserved.append([spawn_pos, 7.0])


func _spawn_treasures() -> void:
	# name, position, cover, night only, colour
	var defs: Array = [
		["Brass Ship Bell", Vector3(7, 0, 36), "none", false, Color(0.95, 0.75, 0.2)],
		["Old Sea Chart", Vector3(-11, 0, 27), "mound", false, Color(0.9, 0.85, 0.6)],
		["Jeweled Goblet", Vector3(15, 0, 15), "none", false, Color(0.9, 0.2, 0.7)],
		["Captain's Spyglass", Vector3(-25, 0, 9), "boulder", false, Color(0.3, 0.8, 1.0)],
		["Ruby Anchor Charm", Vector3(27, 0, -6), "mound", false, Color(1.0, 0.15, 0.2)],
		["Emerald Parrot Statue", Vector3(-8, 0, -13), "none", false, Color(0.1, 0.9, 0.35)],
		["Singing Conch", Vector3(-36, 0, -21), "mound", false, Color(1.0, 0.6, 0.75)],
		["Moon Pearl", Vector3(2, 0, -31), "none", true, Color(0.8, 0.9, 1.0)],
		["Golden Compass", Vector3(31, 0, -31), "none", false, Color(1.0, 0.85, 0.1)],
		["Crown of the Cove", Vector3(-6, 0, -48), "mound", false, Color(1.0, 0.7, 0.0)],
	]
	for def in defs:
		var t = TreasureScript.new()
		t.main = self
		t.tname = def[0]
		t.cover = def[2]
		t.night_only = def[3]
		t.color = def[4]
		t.position = def[1]
		add_child(t)
		treasures.append(t)
		reserved.append([def[1], 4.5])
	# Stone ring around the Moon Pearl so the spot is easy to find by day
	for i in range(8):
		var a: float = TAU * float(i) / 8.0
		var p: Vector3 = Vector3(2, 0, -31) + Vector3(cos(a), 0, sin(a)) * 3.2
		U.mesh(self, U.box(Vector3(0.5, 1.4, 0.5)), Color(0.6, 0.62, 0.7), p + Vector3(0, 0.7, 0))


func _spawn_creatures() -> void:
	var defs: Array = [
		["crab", Vector3(17, 0, 13)],
		["crab", Vector3(-10, 0, -15)],
		["crab", Vector3(-5, 0, -11)],
		["gloom", Vector3(33, 0, -29)],
		["crab", Vector3(-9, 0, -46)],
		["gloom", Vector3(-2, 0, -50)],
	]
	for def in defs:
		var c = CreatureScript.new()
		c.main = self
		c.kind = def[0]
		c.home = def[1]
		c.position = def[1] + Vector3(0, 0.2, 0)
		add_child(c)


func _build_signs() -> void:
	_sign(Vector3(-5, 0, 36), "Walk over shells\nto collect them")
	_sign(Vector3(4, 0, 33), "Aim at treasure.\nLeft-click sends\nBiscuit to fetch it.")
	_sign(Vector3(-6, 0, 31), "Biscuit barks ! when\nhe smells buried loot")
	_sign(Vector3(10, 0, 21), "Snapper Crabs!\nSend Biscuit.\nThey sleep at night.")
	_sign(Vector3(-20, 0, 12), "Cracked boulders\ncan be smashed")
	_sign(Vector3(6, 0, -26), "Something here only\nglows at night")
	_sign(Vector3(25, 0, -24), "Gloomspikes hunt\nat night.\nCome by day.")


func _sign(pos: Vector3, text: String) -> void:
	var wood: Color = Color(0.5, 0.32, 0.16)
	U.mesh(self, U.cyl(0.08, 0.08, 1.6), wood, pos + Vector3(0, 0.8, 0))
	U.mesh(self, U.box(Vector3(2.6, 1.3, 0.1)), wood, pos + Vector3(0, 1.9, 0))
	var sign_label: Label3D = U.label3d(self, text, pos + Vector3(0, 1.9, 0.08), 40, Color.WHITE, false)
	sign_label.visibility_range_end = 22.0
	reserved.append([pos, 2.5])


func _is_free(pos: Vector3, pad: float) -> bool:
	for r in reserved:
		var rp: Vector3 = r[0]
		var rr: float = r[1]
		if Vector2(pos.x - rp.x, pos.z - rp.z).length() < rr + pad:
			return false
	return true


func _random_spot(max_radius: float) -> Vector3:
	var angle: float = rng.randf_range(0.0, TAU)
	var dist: float = sqrt(rng.randf()) * max_radius
	return Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)


func _scatter_scenery() -> void:
	var placed: int = 0
	var tries: int = 0
	while placed < 34 and tries < 600:
		tries += 1
		var pos: Vector3 = _random_spot(54.0)
		if not _is_free(pos, 1.5):
			continue
		_palm(pos)
		reserved.append([pos, 2.0])
		placed += 1
	placed = 0
	tries = 0
	while placed < 22 and tries < 600:
		tries += 1
		var pos2: Vector3 = _random_spot(52.0)
		if not _is_free(pos2, 2.2):
			continue
		_rock(pos2, rng.randf_range(0.7, 1.6))
		reserved.append([pos2, 2.5])
		placed += 1
	# Bushes are just for looks
	for i in range(40):
		var pos3: Vector3 = _random_spot(42.0) + Vector3(0, 0, -4.0)
		if _is_free(pos3, 0.5):
			var bush: MeshInstance3D = U.mesh(self, U.sphere(0.6), Color(0.2, 0.55, 0.2), pos3 + Vector3(0, 0.2, 0))
			bush.scale = Vector3(1.0, 0.6, 1.0)


func _palm(pos: Vector3) -> void:
	var trunk_h: float = rng.randf_range(4.0, 6.5)
	U.mesh(self, U.cyl(0.22, 0.32, trunk_h), Color(0.55, 0.4, 0.22), pos + Vector3(0, trunk_h * 0.5, 0))
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = 0.4
	shape.height = trunk_h
	U.solid(self, shape, pos + Vector3(0, trunk_h * 0.5, 0))
	for i in range(6):
		var holder: Node3D = Node3D.new()
		holder.position = pos + Vector3(0, trunk_h, 0)
		holder.rotation_degrees = Vector3(0, 60.0 * float(i), 0)
		add_child(holder)
		U.mesh(holder, U.box(Vector3(0.7, 0.08, 2.6)), Color(0.15, 0.6, 0.2), Vector3(0, -0.3, 1.2), Vector3(22, 0, 0))
	U.mesh(self, U.sphere(0.22), Color(0.4, 0.26, 0.12), pos + Vector3(0.25, trunk_h - 0.3, 0.1))


func _rock(pos: Vector3, size: float) -> void:
	var rock: MeshInstance3D = U.mesh(self, U.sphere(size), Color(0.55, 0.55, 0.58), pos + Vector3(0, size * 0.35, 0))
	rock.scale = Vector3(1.0, 0.75, 1.0)
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = size
	U.solid(self, shape, pos + Vector3(0, size * 0.3, 0))


func _scatter_shells() -> void:
	var spots: Array = [
		Vector3(-3, 0, 43), Vector3(3, 0, 42), Vector3(-6, 0, 40), Vector3(6, 0, 40),
		Vector3(0, 0, 39), Vector3(-2, 0, 37), Vector3(9, 0, 43), Vector3(-9, 0, 44),
	]
	var tries: int = 0
	while spots.size() < 40 and tries < 500:
		tries += 1
		var pos: Vector3 = _random_spot(55.0)
		if _is_free(pos, 0.3):
			spots.append(pos)
	for pos in spots:
		var shell: Node3D = Node3D.new()
		shell.position = pos + Vector3(0, 0.35, 0)
		add_child(shell)
		var m: MeshInstance3D = U.mesh(shell, U.sphere(0.25), Color(1.0, 0.75, 0.85), Vector3.ZERO, Vector3.ZERO, 0.8)
		m.scale = Vector3(1.0, 0.6, 0.8)
		shell_nodes.append(shell)


# ---------------------------------------------------------------- game loop

func _process(delta: float) -> void:
	_update_time(delta)
	_update_shells(delta)
	_update_target()
	_update_decoy(delta)
	_update_restock()
	_update_tutorial()
	_update_hud()


func _update_time(delta: float) -> void:
	time_of_day += delta / CYCLE_SECONDS
	if time_of_day >= 1.0:
		time_of_day -= 1.0
		day_number += 1
	_update_sky()
	var was_night: bool = is_night
	is_night = daylight < 0.35
	if hud != null and was_night != is_night:
		if is_night:
			hud.message("Night falls. Crabs doze off and Gloomspikes wake up.", 5.0)
		else:
			hud.message("Morning! The crabs are awake again.", 5.0)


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
	sun.light_energy = lerpf(0.25, 1.3, daylight)
	sun.light_color = Color(0.6, 0.7, 1.0).lerp(Color(1.0, 0.96, 0.88), daylight)
	env.ambient_light_color = Color(0.3, 0.36, 0.62).lerp(Color(0.8, 0.84, 0.92), daylight)
	env.ambient_light_energy = lerpf(0.6, 0.9, daylight)
	var dusk: float = 1.0 - absf(daylight - 0.5) * 2.0
	var top: Color = Color(0.02, 0.03, 0.1).lerp(Color(0.25, 0.55, 0.95), daylight)
	var horizon: Color = Color(0.08, 0.1, 0.22).lerp(Color(0.7, 0.85, 1.0), daylight)
	horizon = horizon.lerp(Color(1.0, 0.55, 0.25), dusk * 0.6)
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_horizon_color = horizon
	sky_mat.ground_bottom_color = top.darkened(0.5)


func _update_shells(delta: float) -> void:
	var ppos: Vector3 = player.global_position
	for i in range(shell_nodes.size() - 1, -1, -1):
		var shell: Node3D = shell_nodes[i]
		shell.rotation.y += delta * 2.0
		var flat: Vector2 = Vector2(shell.position.x - ppos.x, shell.position.z - ppos.z)
		if flat.length() < 1.3 and ppos.y < 1.5:
			shell_nodes.remove_at(i)
			shell.queue_free()
			shells += 1


func _update_target() -> void:
	var cam: Camera3D = player.camera
	var center: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var best = null
	var best_d: float = 170.0
	var nodes: Array = get_tree().get_nodes_in_group("targetable")
	for n in nodes:
		if not n.is_targetable():
			continue
		var p: Vector3 = n.global_position + Vector3(0, 0.7, 0)
		if p.distance_to(player.global_position) > 32.0:
			continue
		if cam.is_position_behind(p):
			continue
		var d: float = cam.unproject_position(p).distance_to(center)
		if d < best_d:
			best_d = d
			best = n
	current_target = best
	if best != null:
		marker.visible = true
		marker.global_position = best.global_position + Vector3(0, 2.6 + sin(time_of_day * 4000.0) * 0.15, 0)
		hud.set_target(best.target_label())
	else:
		marker.visible = false
		hud.set_target("")


func _update_decoy(delta: float) -> void:
	if decoy_cooldown > 0.0:
		decoy_cooldown -= delta
	if decoy_timer > 0.0:
		decoy_timer -= delta
		if decoy_timer <= 0.0:
			decoy.visible = false


func _update_restock() -> void:
	if player.global_position.distance_to(cargo_pos) < 5.0:
		if snacks < MAX_SNACKS or player.hearts < player.MAX_HEARTS:
			snacks = MAX_SNACKS
			player.hearts = player.MAX_HEARTS
			hud.message("Restocked snacks and hearts at the ship.", 3.0)


func _tutorial_text() -> String:
	if tutorial_step == 0:
		return "Move with W A S D and look around with the mouse. Space jumps and Shift sprints."
	if tutorial_step == 1:
		return "Walk over the pink shells to collect them. Grab 5.  (" + str(shells) + "/5)"
	if tutorial_step == 2:
		return "Biscuit carries the big treasure. Aim at the Brass Ship Bell up ahead and left-click."
	if tutorial_step == 3:
		return "Biscuit barks ! and points when he smells buried treasure. Follow his nose, aim at the red X, and left-click to dig."
	if tutorial_step == 4:
		return "Now aim at the dug-up treasure and left-click so Biscuit hauls it to the ship."
	if tutorial_step == 5:
		return "Snapper Crabs guard the next treasure, and Max has no weapon. Aim at a crab and left-click to send Biscuit. If he gets worn out, press F to toss a snack."
	if tutorial_step == 6:
		return "Try your captain's tricks: right-click throws a clacker that distracts creatures, and Q whistles Biscuit back."
	if tutorial_step == 7:
		return "Explore! Night changes the island. Find all 10 treasures. Press Tab for the treasure log.  (" + str(delivered) + "/10)"
	return "You found every treasure on Pup's Cove! Captain Max is ready to set sail."


func _update_tutorial() -> void:
	var done: bool = false
	if tutorial_step == 0:
		done = player.walked > 10.0
	elif tutorial_step == 1:
		done = shells >= 5
	elif tutorial_step == 2:
		done = delivered >= 1
	elif tutorial_step == 3:
		done = uncovered >= 1
	elif tutorial_step == 4:
		done = delivered >= 2
	elif tutorial_step == 5:
		done = defeated >= 1
	elif tutorial_step == 6:
		done = support_used
	elif tutorial_step == 7:
		done = delivered >= TOTAL_TREASURES
	if done:
		tutorial_step += 1
		support_used = false
	hud.set_hint(_tutorial_text())


func _update_hud() -> void:
	var hearts_text: String = ""
	for i in range(player.MAX_HEARTS):
		if i < player.hearts:
			hearts_text += "<3 "
		else:
			hearts_text += "--  "
	var text: String = "Treasure: " + str(delivered) + " / " + str(TOTAL_TREASURES)
	text += "\nShells: " + str(shells)
	text += "\nHearts: " + hearts_text
	text += "\nSnacks: " + str(snacks)
	text += "\nBiscuit: " + dog.status_text() + "  (energy " + str(dog.hp) + "/" + str(dog.MAX_HP) + ")"
	hud.set_stats(text)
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


func _update_log() -> void:
	var text: String = "TREASURE LOG\n"
	for t in treasures:
		if t.state == "delivered":
			text += "\n[X]  " + t.tname
		else:
			text += "\n[  ]  ? ? ?"
	text += "\n\nTab closes the log"
	hud.set_log(text)


# ---------------------------------------------------------------- actions

func command_dog() -> void:
	if current_target == null:
		hud.message("Aim the + at treasure, a dig spot, or a creature first.", 2.5)
		return
	dog.command(current_target)


func whistle() -> void:
	dog.recall()
	support_used = true
	hud.message("Fweeet! Biscuit, come!", 1.5)


func toss_snack() -> void:
	if snacks <= 0:
		hud.message("Out of snacks! Restock at the ship.", 3.0)
		return
	if dog.global_position.distance_to(player.global_position) > 16.0:
		hud.message("Biscuit is too far away. Whistle with Q first.", 3.0)
		return
	if dog.hp >= dog.MAX_HP:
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


func player_knocked_out() -> void:
	player.respawn()
	hud.message("Max got knocked out and woke up back at the ship.", 4.0)


func clamp_to_island(body: Node3D) -> void:
	var p: Vector3 = body.global_position
	var flat: Vector2 = Vector2(p.x, p.z)
	if flat.length() > ISLAND_RADIUS:
		flat = flat.normalized() * ISLAND_RADIUS
		body.global_position = Vector3(flat.x, p.y, flat.y)


func nearest_buried(from_pos: Vector3, max_dist: float):
	var best = null
	var best_d: float = max_dist
	for t in treasures:
		if t.is_buried():
			var d: float = from_pos.distance_to(t.global_position)
			if d < best_d:
				best_d = d
				best = t
	return best


# ---------------------------------------------------------------- events

func on_uncovered(_treasure) -> void:
	uncovered += 1
	hud.message("Biscuit uncovered treasure!", 3.0)


func on_delivered(treasure) -> void:
	delivered += 1
	_update_log()
	if delivered >= TOTAL_TREASURES:
		hud.message("ALL TREASURE FOUND! Three cheers for Captain Max and Biscuit!", 12.0)
	else:
		hud.message("Treasure aboard: " + treasure.tname + "!", 4.0)


func on_creature_defeated(creature) -> void:
	defeated += 1
	hud.message("Biscuit chased off the " + creature.display_name() + "!", 3.0)
