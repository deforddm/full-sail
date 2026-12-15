extends Node3D
# One island, built from a definition in data.gd. Freed when Max sets sail.

const U = preload("res://scripts/util.gd")
const TreasureScript = preload("res://scripts/treasure.gd")
const CreatureScript = preload("res://scripts/creature.gd")
const CrewScript = preload("res://scripts/crew.gd")
const Data = preload("res://scripts/data.gd")

var main
var def: Dictionary = {}
var radius: float = 57.0
var cargo_pos: Vector3 = Vector3.ZERO
var spawn_pos: Vector3 = Vector3.ZERO
var treasures: Array = []
var shell_nodes: Array = []
var recruits: Array = []
var lava: Array = []
var reserved: Array = []
var sign_labels: Array = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	radius = def["radius"]
	rng.seed = def["seed"]
	cargo_pos = Vector3(0, 0, radius - 5.0)
	spawn_pos = Vector3(0, 0.3, radius - 16.0)
	_build_ground()
	_build_hazards()
	_build_ship()
	_spawn_treasures()
	_spawn_creatures()
	_spawn_crew()
	for s in def["signs"]:
		_sign(s[0], s[1])
	_scatter_scenery()
	_scatter_shells()


func _build_ground() -> void:
	U.mesh(self, U.cyl(radius + 3.0, radius + 7.0, 4.0), def["sand"], Vector3(0, -2.0, 0))
	var ground: CylinderShape3D = CylinderShape3D.new()
	ground.radius = radius + 3.0
	ground.height = 4.0
	var ground_body: StaticBody3D = U.solid(self, ground, Vector3(0, -2.0, 0))
	ground_body.collision_layer = 1 | 64  # 64: the only thing the camera arm bumps into
	U.mesh(self, U.cyl(radius * 0.75, radius * 0.77, 0.1), def["grass"], Vector3(0, 0.0, -4.0))


func _build_hazards() -> void:
	if def.has("volcano"):
		var center: Vector3 = def["volcano"][0]
		var vr: float = def["volcano"][1]
		U.mesh(self, U.cyl(4.0, vr, 20.0), Color(0.2, 0.17, 0.17), center + Vector3(0, 10.0, 0))
		U.mesh(self, U.cyl(3.8, 3.8, 0.6), Color(1.0, 0.25, 0.0), center + Vector3(0, 20.0, 0), Vector3.ZERO, 1.5)
		var shape: CylinderShape3D = CylinderShape3D.new()
		shape.radius = vr * 0.9
		shape.height = 12.0
		U.solid(self, shape, center + Vector3(0, 6.0, 0))
		reserved.append([center, vr + 3.0])
	if def.has("lava"):
		for pool in def["lava"]:
			var pos: Vector3 = pool[0]
			var pr: float = pool[1]
			U.mesh(self, U.cyl(pr, pr, 0.12), Color(0.95, 0.16, 0.0), pos + Vector3(0, 0.02, 0), Vector3.ZERO, 0.9)
			U.mesh(self, U.cyl(pr + 0.5, pr + 0.5, 0.08), Color(0.12, 0.1, 0.1), pos + Vector3(0, 0.0, 0))
			# A rim of black rocks, so the edge shows even with the camera low behind Max
			var stones: int = int(pr * 5.0) + 6
			for si in range(stones):
				var sa: float = TAU * float(si) / float(stones)
				var sh: float = 0.35 + 0.25 * absf(sin(float(si) * 2.3))
				U.mesh(self, U.box(Vector3(0.55, sh, 0.45)), Color(0.1, 0.08, 0.08), pos + Vector3(cos(sa) * (pr + 0.35), sh * 0.5, sin(sa) * (pr + 0.35)), Vector3(0, -rad_to_deg(sa), 0))
			var glow: OmniLight3D = OmniLight3D.new()
			glow.light_color = Color(1.0, 0.25, 0.05)
			glow.light_energy = 1.5
			glow.omni_range = pr * 3.0
			glow.position = pos + Vector3(0, 1.0, 0)
			add_child(glow)
			lava.append([pos, pr])
			reserved.append([pos, pr + 1.5])


# True when a position is standing in lava.
func in_lava(pos: Vector3, margin: float = 0.0):
	for pool in lava:
		var center: Vector3 = pool[0]
		if Vector2(pos.x - center.x, pos.z - center.z).length() < float(pool[1]) + margin and pos.y < 0.6:
			return center
	return null


func _build_ship() -> void:
	var wood: Color = Color(0.5, 0.32, 0.16)
	var dark_wood: Color = Color(0.35, 0.2, 0.1)
	U.mesh(self, U.box(Vector3(3.0, 0.25, 12.0)), wood, Vector3(0, 0.1, radius + 3.0))
	for dz in [-2.0, 3.0, 8.0]:
		U.mesh(self, U.cyl(0.2, 0.2, 2.0), dark_wood, Vector3(-1.4, -0.3, radius + dz))
		U.mesh(self, U.cyl(0.2, 0.2, 2.0), dark_wood, Vector3(1.4, -0.3, radius + dz))
	var ship: Node3D = U.ship(self)
	ship.position = Vector3(0, 0, radius + 16.0)
	if main.upgrades.has("brigantine"):
		ship.scale = Vector3(1.35, 1.35, 1.35)
		ship.position = Vector3(0, 0, radius + 18.0)
	if main.upgrades.has("galleon"):
		ship.scale = Vector3(1.75, 1.75, 1.75)
		ship.position = Vector3(0, 0, radius + 20.0)
	# Cargo spot on the beach where Biscuit drops treasure
	U.mesh(self, U.cyl(2.2, 2.2, 0.06), Color(0.95, 0.8, 0.2), Vector3(cargo_pos.x, 0.03, cargo_pos.z))
	U.mesh(self, U.box(Vector3(1.0, 1.0, 1.0)), wood, cargo_pos + Vector3(-2.8, 0.5, 0.5))
	U.mesh(self, U.box(Vector3(0.8, 0.8, 0.8)), dark_wood, cargo_pos + Vector3(-2.6, 1.4, 0.4), Vector3(0, 30, 0))
	U.mesh(self, U.cyl(0.07, 0.07, 3.5), dark_wood, cargo_pos + Vector3(2.8, 1.75, 0))
	U.mesh(self, U.box(Vector3(1.2, 0.7, 0.05)), Color(0.2, 0.4, 0.9), cargo_pos + Vector3(3.4, 3.1, 0))
	var cargo_label: Label3D = U.label3d(self, "SHIP CARGO\nPress E here for the ship", cargo_pos + Vector3(0, 3.6, 2.5), 56, Color(1.0, 0.9, 0.5), false)
	cargo_label.rotation_degrees = Vector3(0, 180, 0)
	cargo_label.visibility_range_end = 40.0
	reserved.append([cargo_pos, 9.0])
	reserved.append([spawn_pos, 7.0])


func _spawn_treasures() -> void:
	var already: Array = main.found.get(def["id"], [])
	for row in def["treasures"]:
		reserved.append([row[1], 4.5])
		if already.has(row[0]):
			continue
		if row.size() > 6 and not main.bottles.has(def["id"]):
			continue  # a secret: Max has to find its bottle at sea first
		var t = TreasureScript.new()
		t.main = main
		t.tname = row[0]
		t.cover = row[2]
		t.night_only = row[3]
		t.color = row[4]
		if row.size() > 5:
			t.weight = int(row[5])
		t.position = row[1]
		add_child(t)
		treasures.append(t)
	for center in def["stone_rings"]:
		for i in range(8):
			var a: float = TAU * float(i) / 8.0
			var p: Vector3 = center + Vector3(cos(a), 0, sin(a)) * 3.2
			U.mesh(self, U.box(Vector3(0.5, 1.4, 0.5)), Color(0.6, 0.62, 0.7), p + Vector3(0, 0.7, 0))


func _spawn_creatures() -> void:
	for row in def["creatures"]:
		var c = CreatureScript.new()
		c.main = main
		c.kind = row[0]
		c.home = row[1]
		c.position = row[1] + Vector3(0, 0.2, 0)
		add_child(c)
	# One shy Gold Beetle scurries about each island after the tutorial
	if main.tutorial_step >= 9:
		var spot: Vector3 = Vector3.ZERO
		for attempt in range(40):
			var ga: float = randf_range(0.0, TAU)
			var gd: float = randf_range(0.15, 0.6) * radius
			spot = Vector3(cos(ga) * gd, 0, sin(ga) * gd - 4.0)
			var clear: bool = true
			for row in def["creatures"]:
				if spot.distance_to(row[1]) < 14.0:
					clear = false
			if clear:
				break
		var bug = CreatureScript.new()
		bug.main = main
		bug.kind = "goldbug"
		bug.home = spot
		bug.position = bug.home + Vector3(0, 0.2, 0)
		add_child(bug)


func _spawn_crew() -> void:
	for row in Data.crew():
		var spot = null
		for r in def["recruits"]:
			if r[0] == row[0]:
				spot = r[1]
		var is_hired: bool = main.crew.has(row[0])
		if is_hired and row[0] != "otto":
			continue
		if not is_hired and spot == null:
			continue
		var c = CrewScript.new()
		c.main = main
		c.crew_id = row[0]
		c.crew_name = row[1]
		c.cost = row[3]
		c.coat = row[4]
		c.pitch_line = row[5]
		c.hired = is_hired
		if is_hired:
			c.position = spawn_pos + Vector3(-3.0, 0.0, 1.0)
		else:
			c.position = spot + Vector3(0, 0.2, 0)
			reserved.append([spot, 3.0])
			recruits.append(c)
		add_child(c)


func spawn_hired_otto(pos: Vector3) -> void:
	for row in Data.crew():
		if row[0] == "otto":
			var c = CrewScript.new()
			c.main = main
			c.crew_id = row[0]
			c.crew_name = row[1]
			c.coat = row[4]
			c.hired = true
			c.position = pos
			add_child(c)


# The recruit close enough to talk to, or null.
func recruit_near(pos: Vector3):
	for c in recruits:
		if is_instance_valid(c) and c.global_position.distance_to(pos) < 7.0:
			return c
	return null


func _sign(pos: Vector3, text: String) -> void:
	var wood: Color = Color(0.5, 0.32, 0.16)
	U.mesh(self, U.cyl(0.08, 0.08, 1.6), wood, pos + Vector3(0, 0.8, 0))
	U.mesh(self, U.box(Vector3(3.7, 1.5, 0.1)), wood, pos + Vector3(0, 1.9, 0))
	var longest: int = 1
	for line in text.split("\n"):
		longest = maxi(longest, line.length())
	var sign_font: int = 34
	if longest > 23:
		sign_font = int(34.0 * 23.0 / float(longest))  # long lines shrink to stay on the board
	if text.split("\n").size() > 4:
		sign_font = mini(sign_font, 29)
	var sign_label: Label3D = U.label3d(self, text, pos + Vector3(0, 1.9, 0.08), sign_font, Color.WHITE, false)
	sign_label.visibility_range_end = 20.0
	sign_labels.append(sign_label)
	reserved.append([pos, 2.5])


# Signs hide when they are right at the camera or would cover the control list.
func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var size: Vector2 = get_viewport().get_visible_rect().size
	for l in sign_labels:
		var shown: bool = cam.global_position.distance_to(l.global_position) > 6.0
		if shown and main.hud.help_shown and not cam.is_position_behind(l.global_position):
			var at: Vector2 = cam.unproject_position(l.global_position)
			if at.x > size.x * 0.66 and at.y < size.y * 0.5:
				shown = false
		l.visible = shown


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


# A clear strip running inland from the landing, so walking straight ahead never hits a rock.
func _in_landing_lane(pos: Vector3) -> bool:
	return absf(pos.x) < 3.5 and pos.z > radius - 32.0


func _scatter_scenery() -> void:
	var placed: int = 0
	var tries: int = 0
	while placed < int(def["trees"]) and tries < 2000:
		tries += 1
		var pos: Vector3 = _random_spot(radius - 3.0)
		if not _is_free(pos, 1.5) or _in_landing_lane(pos):
			continue
		_palm(pos)
		reserved.append([pos, 2.0])
		placed += 1
	placed = 0
	tries = 0
	while placed < int(def["rocks"]) and tries < 2000:
		tries += 1
		var pos2: Vector3 = _random_spot(radius - 5.0)
		if not _is_free(pos2, 2.2) or _in_landing_lane(pos2):
			continue
		_rock(pos2, rng.randf_range(0.7, 1.6))
		reserved.append([pos2, 2.5])
		placed += 1
	for i in range(int(def["bushes"])):
		var pos3: Vector3 = _random_spot(radius * 0.74) + Vector3(0, 0, -4.0)
		if _is_free(pos3, 0.5):
			var bush: MeshInstance3D = U.mesh(self, U.sphere(0.6), def["leaf"].lightened(0.1), pos3 + Vector3(0, 0.2, 0))
			bush.scale = Vector3(1.0, 0.6, 1.0)
	_scatter_decor()


# Small things that give each island its own look. Nothing here blocks walking.
func _scatter_decor() -> void:
	var drng: RandomNumberGenerator = RandomNumberGenerator.new()
	drng.seed = int(def["seed"]) + 500
	var id: String = def["id"]
	for i in range(70):
		var angle: float = drng.randf_range(0.0, TAU)
		var dist: float = sqrt(drng.randf()) * radius * 0.72
		var pos: Vector3 = Vector3(cos(angle) * dist, 0.0, sin(angle) * dist - 4.0)
		var size: float = drng.randf_range(0.7, 1.3)
		var pick: float = drng.randf()
		if not _is_free(pos, 0.6):
			continue
		if id == "shoals":
			_coral(pos, size, pick)
		elif id == "ember" or id == "thunder":
			_crystal(pos, size, Color(0.85, 0.12, 0.05) if id == "ember" else Color(0.75, 0.6, 1.0), 0.7)
		elif id == "marsh":
			_mushroom(pos, size, Color(0.4, 1.0, 0.9) if pick < 0.5 else Color(0.8, 0.5, 1.0), 1.4)
		elif id == "frost":
			_crystal(pos, size * 1.3, Color(0.6, 0.9, 1.0), 0.6)
		elif id == "starfall":
			_crystal(pos, size, Color(1.0, 0.9, 0.4), 1.2)
		elif id == "kraken":
			_crystal(pos, size, Color(0.6, 0.4, 0.9), 0.8)
		elif id == "jungle" and pick < 0.3:
			_mushroom(pos, size, Color(0.9, 0.25, 0.2), 0.0)
		else:
			# Orange through blue only: pink is kept for the shells
			_flower(pos, size, Color.from_hsv(0.07 + pick * 0.58, 0.75, 1.0))


func _flower(pos: Vector3, size: float, petal: Color) -> void:
	U.mesh(self, U.cyl(0.03, 0.03, 0.5 * size), Color(0.2, 0.6, 0.2), pos + Vector3(0, 0.25 * size, 0))
	U.mesh(self, U.sphere(0.16 * size), petal, pos + Vector3(0, 0.55 * size, 0))
	U.mesh(self, U.sphere(0.08 * size), Color(1.0, 0.9, 0.3), pos + Vector3(0, 0.66 * size, 0))


func _mushroom(pos: Vector3, size: float, cap: Color, glow: float) -> void:
	U.mesh(self, U.cyl(0.08 * size, 0.11 * size, 0.5 * size), Color(0.92, 0.9, 0.8), pos + Vector3(0, 0.25 * size, 0))
	var top: MeshInstance3D = U.mesh(self, U.sphere(0.34 * size), cap, pos + Vector3(0, 0.52 * size, 0), Vector3.ZERO, glow)
	top.scale = Vector3(1.0, 0.55, 1.0)


func _crystal(pos: Vector3, size: float, color: Color, glow: float) -> void:
	U.mesh(self, U.cyl(0.0, 0.2 * size, 1.1 * size), color, pos + Vector3(0, 0.5 * size, 0), Vector3(8, 0, -6), glow)
	U.mesh(self, U.cyl(0.0, 0.13 * size, 0.6 * size), color, pos + Vector3(0.22 * size, 0.28 * size, 0.05), Vector3(0, 0, -24), glow)
	U.mesh(self, U.cyl(0.0, 0.11 * size, 0.5 * size), color, pos + Vector3(-0.18 * size, 0.22 * size, 0.1), Vector3(10, 0, 26), glow)


func _coral(pos: Vector3, size: float, pick: float) -> void:
	var color: Color = Color(1.0, 0.45, 0.55)
	if pick < 0.33:
		color = Color(1.0, 0.65, 0.2)
	elif pick < 0.66:
		color = Color(0.5, 0.85, 0.9)
	U.mesh(self, U.cyl(0.07 * size, 0.1 * size, 0.7 * size), color, pos + Vector3(0, 0.35 * size, 0))
	U.mesh(self, U.cyl(0.05 * size, 0.07 * size, 0.5 * size), color, pos + Vector3(0.2 * size, 0.6 * size, 0), Vector3(0, 0, -40))
	U.mesh(self, U.cyl(0.05 * size, 0.07 * size, 0.45 * size), color, pos + Vector3(-0.18 * size, 0.55 * size, 0.05), Vector3(0, 0, 40))
	U.mesh(self, U.sphere(0.09 * size), color.lightened(0.3), pos + Vector3(0, 0.75 * size, 0))


func _palm(pos: Vector3) -> void:
	var trunk_h: float = rng.randf_range(4.0, 6.5)
	if def["id"] == "frost":
		_pine(pos, trunk_h)
		return
	var trunk: MeshInstance3D = U.mesh(self, U.cyl(0.22, 0.32, trunk_h), Color(0.55, 0.4, 0.22), pos + Vector3(0, trunk_h * 0.5, 0))
	trunk.visibility_range_begin = 3.2  # hides when the camera is right against it
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = 0.3
	shape.height = trunk_h
	U.solid(self, shape, pos + Vector3(0, trunk_h * 0.5, 0))
	for i in range(6):
		var holder: Node3D = Node3D.new()
		holder.position = pos + Vector3(0, trunk_h, 0)
		holder.rotation_degrees = Vector3(0, 60.0 * float(i), 0)
		add_child(holder)
		var frond: MeshInstance3D = U.mesh(holder, U.box(Vector3(0.7, 0.08, 2.6)), def["leaf"], Vector3(0, -0.3, 1.2), Vector3(22, 0, 0))
		frond.visibility_range_begin = 3.0
	U.mesh(self, U.sphere(0.22), Color(0.4, 0.26, 0.12), pos + Vector3(0.25, trunk_h - 0.3, 0.1))


func _pine(pos: Vector3, h: float) -> void:
	U.mesh(self, U.cyl(0.25, 0.3, 1.4), Color(0.4, 0.27, 0.15), pos + Vector3(0, 0.7, 0))
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = 0.5
	shape.height = h
	U.solid(self, shape, pos + Vector3(0, h * 0.5, 0))
	for i in range(3):
		var f: float = float(i)
		U.mesh(self, U.cyl(0.0, 2.0 - f * 0.5, h * 0.42), Color(0.12, 0.4, 0.3), pos + Vector3(0, 1.2 + h * 0.2 + f * h * 0.24, 0))
		U.mesh(self, U.cyl(0.0, 1.1 - f * 0.3, h * 0.16), Color(0.97, 0.98, 1.0), pos + Vector3(0, 1.2 + h * 0.34 + f * h * 0.24, 0))


func _rock(pos: Vector3, size: float) -> void:
	var rock: MeshInstance3D = U.mesh(self, U.sphere(size), Color(0.55, 0.55, 0.58), pos + Vector3(0, size * 0.35, 0))
	rock.scale = Vector3(1.0, 0.75, 1.0)
	# A straight-sided shape, so Max slides around rocks instead of getting perched on top
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = size * 0.9
	shape.height = 3.0
	U.solid(self, shape, pos + Vector3(0, 1.5, 0))


func _scatter_shells() -> void:
	var spots: Array = []
	var z0: float = radius - 16.0
	for off in [Vector3(-3, 0, -3), Vector3(3, 0, -4), Vector3(-6, 0, -6), Vector3(6, 0, -6),
			Vector3(0, 0, -7), Vector3(-2, 0, -9), Vector3(9, 0, -3), Vector3(-9, 0, -2)]:
		spots.append(Vector3(off.x, 0, z0 + off.z))
	var tries: int = 0
	while spots.size() < int(def["shells"]) and tries < 1000:
		tries += 1
		var pos: Vector3 = _random_spot(radius - 2.0)
		if _is_free(pos, 0.3):
			spots.append(pos)
	var taken: Array = main.shells_taken.get(def["id"], [])
	var shell_color: Color = Color(1.0, 0.35, 0.65)
	if def["grass"].get_luminance() > 0.8:
		shell_color = Color(0.95, 0.3, 0.55)  # shows up on snow
	for i in range(spots.size()):
		if taken.has(i):
			continue
		var shell: Node3D = Node3D.new()
		shell.position = spots[i] + Vector3(0, 0.35, 0)
		shell.set_meta("index", i)
		add_child(shell)
		var m: MeshInstance3D
		if i % 11 == 10:
			# A rare golden shell, worth ten
			m = U.mesh(shell, U.sphere(0.4), Color(1.0, 0.82, 0.15), Vector3(0, 0.15, 0), Vector3.ZERO, 1.6)
		else:
			m = U.mesh(shell, U.sphere(0.25), shell_color, Vector3.ZERO)
			m.material_override = U.mat(shell_color, 0.0, true)  # unshaded, so the pink never washes out to white
		m.scale = Vector3(1.0, 0.6, 0.8)
		shell_nodes.append(shell)


# Spins the shells and returns the indexes of any the player just walked over.
func collect_shells(delta: float, ppos: Vector3, reach: float = 1.3) -> Array:
	var got: Array = []
	for i in range(shell_nodes.size() - 1, -1, -1):
		var shell: Node3D = shell_nodes[i]
		shell.rotation.y += delta * 2.0
		var flat: Vector2 = Vector2(shell.position.x - ppos.x, shell.position.z - ppos.z)
		if flat.length() < reach and ppos.y < 1.5:
			got.append(int(shell.get_meta("index")))
			shell_nodes.remove_at(i)
			shell.queue_free()
	return got
