extends Node3D
# One island, built from a definition in data.gd. Freed when Max sets sail.

const U = preload("res://scripts/util.gd")
const Look = preload("res://scripts/look.gd")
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
var decor: Array = []  # small scenery pieces, baked into one mesh at the end
var palm_trunks: Array = []
var palm_crowns: Array = []
var palm_tops: Array = []
var pine_meshes: Array = []
var rock_meshes: Array = []
var pebble_mesh: Mesh


var veiled: int = 0
var sky_birds: Array = []
var sky_birds_made: bool = false
var fossils: Array = []  # bone decor, kept apart from the rest so it can glow at night
var fossil_node: MeshInstance3D = null
var fossil_glow: StandardMaterial3D = null
var fossil_told: bool = false
var weeds: Array = []  # tumbleweeds rolling over Fossil Dunes: [node, speed, hop phase, kick left, paid]
var weeds_made: bool = false
var weed_kicks: int = 0
var ptero_wait: float = 0.0  # seconds on the island before a pterosaur may drop its present
var gull_cry: float = 6.0
var owl_hoot: float = 6.0
var owl_hoots: int = 0
var gull_cries: int = 0
var sky_birds_told: bool = false
var veils: Array = []  # [trunk, crown or null, middle of the tree on the ground plan] so trees between the camera and Max can fade
var crowns: Array = []  # [crown node, yaw, phase] of every palm, for the wind

var lighthouse_beam: Node3D = null
var kraken_arms: Array = []  # [arm, phase, yaw]
var sky_bow: StandardMaterial3D = null

func _ready() -> void:
	radius = def["radius"]
	rng.seed = def["seed"]
	cargo_pos = Vector3(0, 0, radius - 5.0)
	spawn_pos = Vector3(0, 0.3, radius - 16.0)
	_build_ground()
	_build_hazards()
	if def["id"] == "kraken":
		_kraken_arms()
	if def["id"] == "sky":
		_sky_dress()
	_build_ship()
	_spawn_treasures()
	_spawn_creatures()
	_spawn_crew()
	for s in def["signs"]:
		_sign(s[0], s[1])
	_scatter_scenery()
	_scatter_shells()


func _build_ground() -> void:
	var land: CylinderMesh = U.cyl(radius + 3.0, radius + 7.0, 4.0)
	land.radial_segments = 128
	var ground_mesh: MeshInstance3D = MeshInstance3D.new()
	ground_mesh.mesh = land
	ground_mesh.position = Vector3(0, -2.0, 0)
	ground_mesh.material_override = Look.ground_material(def["sand"], def["grass"], radius * 0.75, radius)
	add_child(ground_mesh)
	# The beach slopes gently into the sea, so waves and foam have somewhere to roll
	var beach: CylinderMesh = U.cyl(radius + 2.6, radius + 22.0, 1.6)
	beach.radial_segments = 128
	beach.cap_top = false
	beach.cap_bottom = false
	var beach_mesh: MeshInstance3D = MeshInstance3D.new()
	beach_mesh.mesh = beach
	beach_mesh.position = Vector3(0, -0.81, 0)
	beach_mesh.material_override = ground_mesh.material_override
	beach_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beach_mesh)
	# A shallow sandy shelf under the water all round, so the sea turns turquoise near the beach
	var shelf: CylinderMesh = U.cyl(radius + 25.0, radius + 31.0, 1.2)
	shelf.radial_segments = 96
	var shelf_color: Color = def["sand"]
	U.mesh(self, shelf, shelf_color.darkened(0.12), Vector3(0, -2.3, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ground: CylinderShape3D = CylinderShape3D.new()
	ground.radius = radius + 3.0
	ground.height = 4.0
	var ground_body: StaticBody3D = U.solid(self, ground, Vector3(0, -2.0, 0))
	ground_body.collision_layer = 1 | 64  # 64: the only thing the camera arm bumps into


# Skyreach Isle: a bank of clouds all round the shore, so the island seems to float, and a rainbow over it.
func _sky_dress() -> void:
	var puffs: Array = []
	for k in range(46):
		var around: float = TAU * float(k) / 46.0
		if absf(angle_difference(around, PI * 0.5)) < 0.3:
			continue  # a gap where the ship lies
		var out: float = radius + 9.0 + 7.0 * absf(sin(float(k) * 1.9))
		var mid: Vector3 = Vector3(cos(around) * out, 0.2, sin(around) * out)
		for j in range(4):
			var r: float = 2.4 + 1.5 * absf(sin(float(k * 3 + j) * 1.3))
			var off: Vector3 = Vector3(sin(float(k + j) * 2.1) * 3.2, 0.5 * float(j % 2), cos(float(k * 2 + j) * 1.7) * 3.2)
			puffs.append([U.ball(1.0, 10), Color(1.0, 1.0, 1.0) if j % 2 == 0 else Color(0.9, 0.94, 1.0), U.xf(mid + off, Vector3.ZERO, Vector3(r, r * 0.62, r)), 0.25])
			# smaller billows on top, so it reads as cloud and not as a snowdrift
			for b in range(2):
				var br: float = r * (0.5 - 0.12 * float(b))
				puffs.append([U.ball(1.0, 8), Color(1.0, 1.0, 1.0), U.xf(mid + off + Vector3(sin(float(j + b) * 2.6) * r * 0.5, r * 0.5 + br * 0.3, cos(float(k + b) * 1.9) * r * 0.5), Vector3.ZERO, Vector3(br, br * 0.8, br)), 0.25])
	var bank: MeshInstance3D = U.baked(self, U.merge(puffs))
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the rainbow: seven ribbons in a half circle, standing across the island behind the meadow
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bands: Array = [Color(0.95, 0.2, 0.2), Color(1.0, 0.55, 0.1), Color(1.0, 0.9, 0.2), Color(0.25, 0.8, 0.3), Color(0.2, 0.6, 1.0), Color(0.3, 0.3, 0.85), Color(0.6, 0.3, 0.85)]
	var arc_r: float = radius * 0.72
	for b in range(7):
		var r1: float = arc_r - 1.1 * float(b)
		var r0: float = r1 - 1.1
		for i in range(48):
			var a0: float = PI * float(i) / 48.0
			var a1: float = PI * float(i + 1) / 48.0
			var q: Array = [Vector3(cos(a0) * r0, sin(a0) * r0, 0), Vector3(cos(a0) * r1, sin(a0) * r1, 0), Vector3(cos(a1) * r1, sin(a1) * r1, 0), Vector3(cos(a1) * r0, sin(a1) * r0, 0)]
			for v in [q[0], q[1], q[2], q[0], q[2], q[3]]:
				st.set_color(bands[b])
				st.add_vertex(v)
	var bow: MeshInstance3D = MeshInstance3D.new()
	bow.mesh = st.commit()
	var bm: StandardMaterial3D = StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1, 1, 1, 0.7)
	bm.disable_fog = true  # the haze washed the colours out to cream
	bm.render_priority = 2  # after the sea, which otherwise painted over it at the horizon
	sky_bow = bm
	bow.material_override = bm
	bow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bow.position = Vector3(0, -1.5, -radius * 0.35)
	add_child(bow)
	print("ISLAND sky clouds ", puffs.size(), " and a rainbow")


# Kraken's Rest: the sleeping kraken's arms rise out of the shallows all round the island and sway.
func _kraken_arms() -> void:
	var skin: Color = Color(0.42, 0.1, 0.22)
	var count: int = 0
	for k in range(7):
		var around: float = TAU * float(k) / 7.0 + 0.25
		if absf(angle_difference(around, PI * 0.5)) < 0.75:
			continue  # none in front of the landing
		var tall: float = 1.4 + 0.6 * absf(sin(float(k) * 2.3))
		var parts: Array = []
		var at: Vector3 = Vector3(0, -1.6, 0)
		var lean: float = 0.0
		for j in range(17):
			var t: float = float(j) / 16.0
			var thick: float = lerpf(1.0, 0.16, pow(t, 0.8)) * tall
			var tone: Color = skin.darkened(0.12 * float(j % 2))
			parts.append([U.ball(1.0, 10), tone, U.xf(at, Vector3(0, 0, -rad_to_deg(lean)), Vector3(thick, thick * 1.25, thick))])
			if j > 2:
				# pale suckers down the inside of the curl
				var inward: Vector3 = Vector3(cos(lean), -sin(lean), 0.0)
				for side in [-1.0, 1.0]:
					parts.append([U.ball(thick * 0.3, 6), Color(0.95, 0.72, 0.78), U.xf(at + inward * thick * 0.88 + Vector3(0, 0, side * thick * 0.33), Vector3.ZERO, Vector3(1.0, 1.0, 1.0))])
			lean += 0.02 + 0.3 * t * t * 1.9
			at += Vector3(sin(lean), cos(lean), 0.0) * thick * 0.95
		var arm: MeshInstance3D = U.baked(self, U.merge(parts), Vector3(cos(around), 0.0, sin(around)) * (radius + 11.5 + 3.0 * float(k % 2)), Vector3(0, -rad_to_deg(around) + 180.0 + 35.0 * sin(float(k) * 1.7), 0))
		kraken_arms.append([arm, float(k) * 1.9, arm.rotation.y])
		count += 1
	print("ISLAND kraken arms ", count)
	if main != null and main._arg("--arms") and not kraken_arms.is_empty():
		var first: Vector3 = kraken_arms[0][0].position
		main.test_view("kraken_arms", first * 0.55 + Vector3(0, 5.0, 0), first + Vector3(0, 3.0, 0), 6.0)
		main.test_view("kraken_far", Vector3(0, 14.0, radius * 0.2), kraken_arms[kraken_arms.size() / 2][0].position + Vector3(0, 2.0, 0), 9.0)


func _build_hazards() -> void:
	if def.has("volcano"):
		var center: Vector3 = def["volcano"][0]
		var vr: float = def["volcano"][1]
		U.mesh(self, U.cyl(4.0, vr, 20.0), Color(0.2, 0.17, 0.17), center + Vector3(0, 10.0, 0))
		U.mesh(self, U.cyl(3.8, 3.8, 0.6), Color(1.0, 0.25, 0.0), center + Vector3(0, 20.0, 0), Vector3.ZERO, 1.5)
		# Glowing lava runs down the cone, dark crags stick out of it, and smoke drifts from the top
		var cone: Array = []
		for k in range(7):
			var a: float = TAU * float(k) / 7.0 + 0.4
			var reach: float = 10.0 + 7.0 * absf(sin(float(k) * 2.7))
			for j in range(30):
				var y: float = 20.0 - reach * float(j) / 29.0
				var r: float = vr + (4.0 - vr) * y / 20.0 - 0.15
				var a2: float = a + sin(float(j) * 0.35 + float(k)) * 0.07
				var fat: float = 0.8 - 0.014 * float(j)
				cone.append([U.ball(1.0, 6), Color(1.0, 0.42 - 0.008 * float(j), 0.02), U.xf(Vector3(cos(a2) * r, y, sin(a2) * r)) * U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(fat, 0.7, fat)), 1.3])
		for k in range(16):
			var a: float = TAU * float(k) / 16.0 + 0.1 + 0.2 * sin(float(k) * 1.9)
			var y: float = 1.5 + 14.0 * fmod(float(k) * 0.618, 1.0)
			var r: float = vr + (4.0 - vr) * y / 20.0 - 0.3
			var big: float = 1.0 + 0.9 * absf(cos(float(k) * 2.1))
			cone.append([U.rock_mesh(float(k) * 1.7, 0.35), Color(0.13, 0.11, 0.12).lightened(0.05 * float(k % 3)), U.xf(Vector3(cos(a) * r, y, sin(a) * r), Vector3(0, float(k) * 50.0, 0), Vector3(big, big * 1.3, big))])
		U.baked(self, U.merge(cone), center).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var smoke: CPUParticles3D = CPUParticles3D.new()
		var puff_quad: QuadMesh = QuadMesh.new()
		puff_quad.size = Vector2(4.0, 4.0)
		smoke.mesh = puff_quad
		var smoke_mat: StandardMaterial3D = StandardMaterial3D.new()
		smoke_mat.albedo_texture = Look.soft_dot()
		smoke_mat.albedo_color = Color(0.2, 0.17, 0.17, 0.8)
		smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		smoke_mat.billboard_keep_scale = true
		smoke_mat.disable_fog = true
		smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smoke_mat.vertex_color_use_as_albedo = true
		smoke.material_override = smoke_mat
		smoke.amount = 34
		smoke.lifetime = 9.0
		smoke.preprocess = 9.0
		smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		smoke.emission_sphere_radius = 1.8
		smoke.direction = Vector3(0.25, 1, 0.1)
		smoke.spread = 12.0
		smoke.initial_velocity_min = 1.6
		smoke.initial_velocity_max = 2.4
		smoke.gravity = Vector3.ZERO
		smoke.scale_amount_min = 1.2
		smoke.scale_amount_max = 2.0
		var grow: Curve = Curve.new()
		grow.add_point(Vector2(0.0, 0.5))
		grow.add_point(Vector2(1.0, 2.6))
		smoke.scale_amount_curve = grow
		var fade: Gradient = Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0.0))
		fade.add_point(0.12, Color(1, 1, 1, 1.0))
		fade.set_color(2, Color(1, 1, 1, 0.0))
		smoke.color_ramp = fade
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.position = center + Vector3(0, 21.5, 0)
		add_child(smoke)
		print("ISLAND volcano: lava runs 7, crags 16, smoke")
		if main._arg("--volcano"):
			main.test_view("volcano", center + Vector3(26, 13, 40), center + Vector3(0, 19, 0), 7.0)
		var shape: CylinderShape3D = CylinderShape3D.new()
		shape.radius = vr * 0.9
		shape.height = 12.0
		U.solid(self, shape, center + Vector3(0, 6.0, 0))
		reserved.append([center, vr + 3.0])
	if def.has("lava"):
		for pool in def["lava"]:
			var pos: Vector3 = pool[0]
			var pr: float = pool[1]
			var pool_mesh: MeshInstance3D = U.mesh(self, U.cyl(pr, pr, 0.12), Color(0.95, 0.16, 0.0), pos + Vector3(0, 0.02, 0), Vector3.ZERO, 0.9)
			pool_mesh.material_override = Look.lava_material()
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
	var ship: Node3D = U.ship(self, 3 if main.upgrades.has("galleon") else (2 if main.upgrades.has("brigantine") else 1))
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
	if def["id"] == "cove":
		lighthouse_beam = Look.lighthouse(self, Vector3(-0.6, 0, -0.8) * (float(def["radius"]) + 6.0)).get_node("beam")
	if def["id"] == "cove":
		_build_trophy_row()
		# the fame board: how well known the captain is, new each visit
		var fame_a: float = atan2(cargo_pos.x, cargo_pos.z) - 0.11
		fame_at = Vector3(sin(fame_a), 0, cos(fame_a)) * (radius - 15.0)
		_sign(fame_at, fame_text())
		fame_labels = sign_labels.slice(sign_labels.size() - 2)
		print("FAME board ", main.fame(), " at ", Vector2(snappedf(fame_at.x, 0.1), snappedf(fame_at.z, 0.1)))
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


var fame_labels: Array = []  # the two faces of the fame board, rewritten when the fame changes


func fame_text() -> String:
	return "Captain of the " + str(main.hud.ship_name) + "\n" + main.rank_name(main.total_found()) + "\nFame: " + str(main.fame()) + " stars"


var fame_at: Vector3 = Vector3.ZERO  # where the fame board stands (Pup's Cove only)


func _sign(pos: Vector3, text: String) -> void:
	var wood: Color = Color(0.56, 0.36, 0.18)
	var dark_wood: Color = Color(0.36, 0.2, 0.1)
	# The whole sign is one piece that melts away when the camera is right up against it
	var board: Node3D = Node3D.new()
	board.position = pos + Vector3(0, 1.9, 0)
	add_child(board)
	for part in [
			U.mesh(board, U.cyl_low(0.09, 0.1, 1.2, 8), dark_wood, Vector3(-1.2, -1.3, 0)),
			U.mesh(board, U.cyl_low(0.09, 0.1, 1.2, 8), dark_wood, Vector3(1.2, -1.3, 0)),
			U.mesh(board, U.box(Vector3(3.7, 1.5, 0.1)), wood, Vector3.ZERO),
			U.mesh(board, U.box(Vector3(3.9, 0.14, 0.16)), dark_wood, Vector3(0, 0.78, 0)),
			U.mesh(board, U.box(Vector3(3.9, 0.14, 0.16)), dark_wood, Vector3(0, -0.78, 0))]:
		part.visibility_range_begin = 5.5
	var longest: int = 1
	for line in text.split("\n"):
		longest = maxi(longest, line.length())
	var sign_font: int = 34
	if longest > 20:
		sign_font = int(34.0 * 20.0 / float(longest))  # long lines shrink to stay on the board
	var rows: int = text.split("\n").size()
	if rows > 3:
		sign_font = mini(sign_font, int(104.0 / float(rows)))  # tall texts shrink to stay between the rails
	# The words are painted on both sides, so a sign is never a blank board
	for facing in [1.0, -1.0]:
		var sign_label: Label3D = U.label3d(self, text, pos + Vector3(0, 1.9, 0.08 * facing), sign_font, Color(1.0, 0.97, 0.88), false)
		if facing < 0.0:
			sign_label.rotation_degrees = Vector3(0, 180, 0)
		sign_label.visibility_range_end = 48.0
		sign_labels.append(sign_label)
	reserved.append([pos, 2.5])


# Signs hide when they are right at the camera or would cover the control list.
func _process(_delta: float) -> void:
	# Palm crowns nod in the wind
	var now: float = float(Time.get_ticks_msec()) * 0.001
	if sky_bow != null:
		# bright by day, a faint moonbow at night
		var lit: float = lerpf(0.22, 1.0, main.daylight)
		sky_bow.albedo_color = Color(lit, lit, lit, lerpf(0.28, 0.72, main.daylight))
	for arm in kraken_arms:
		arm[0].rotation = Vector3(sin(now * 0.5 + arm[1]) * 0.1, arm[2], cos(now * 0.37 + arm[1]) * 0.13)
	if lighthouse_beam != null:
		lighthouse_beam.visible = main.daylight < 0.5
		lighthouse_beam.rotation.y = now * 0.7
	# On Fossil Dunes the old bones glow a ghostly green once night falls, pulsing slowly
	if fossil_node != null:
		var dark: float = clampf((0.45 - main.daylight) / 0.3, 0.0, 1.0)
		if dark > 0.0:
			fossil_glow.albedo_color.a = dark * (0.33 + 0.09 * sin(now * 1.3))
			fossil_node.material_overlay = fossil_glow
			if not fossil_told and dark >= 1.0:
				fossil_told = true
				print("ISLAND fossils glowing, daylight ", snappedf(main.daylight, 0.01))
				var mid: Vector3 = main.player.global_position
				main.test_view("fossil_glow", mid + Vector3(6, 5, 9), mid + Vector3(-4, 0, -8), 6.0)
		else:
			fossil_node.material_overlay = null
	# Tumbleweeds roll and hop across Fossil Dunes on the wind. Max can kick them along.
	if main.island_id == "dino" and not weeds_made:
		weeds_made = true
		var twig: Color = Color(0.62, 0.48, 0.28)
		for w in range(5):
			var weed: Node3D = Node3D.new()
			add_child(weed)
			var hoops: Array = []
			for h in range(4):
				var hoop: TorusMesh = TorusMesh.new()
				hoop.inner_radius = 0.36
				hoop.outer_radius = 0.42
				hoop.rings = 14
				hoop.ring_segments = 5
				hoops.append([hoop, twig.darkened(0.08 * float(h % 2)), U.xf(Vector3.ZERO, Vector3(45.0 * float(h), 60.0 * float(h), 0))])
			for h in range(5):
				hoops.append([U.cyl_low(0.02, 0.02, 0.8, 4), twig.darkened(0.2), U.xf(Vector3.ZERO, Vector3(37.0 * float(h), 0, 71.0 * float(h)))])
			U.baked(weed, U.merge(hoops))
			var start: float = float(w) * 1.26 + 0.5
			weed.position = Vector3(cos(start), 0, sin(start)) * radius * (0.3 + 0.12 * float(w))
			weeds.append([weed, 2.2 + 0.5 * float(w), float(w) * 1.7, 0.0, false])
		print("ISLAND tumbleweeds ", weeds.size())
		# test picture: where the first tumbleweed will be in five seconds
		var seen_at: Vector3 = weeds[0][0].position + Vector3(0.94, 0, 0.34) * 2.2 * 5.0
		main.test_view("weeds", seen_at + Vector3(-2.0, 1.6, 4.5), seen_at + Vector3(0, 0.4, 0), 5.0)
	for row in weeds:
		var weed: Node3D = row[0]
		var wind: Vector3 = Vector3(0.94, 0, 0.34)
		var pace: float = float(row[1]) + float(row[3]) * 6.0
		row[3] = maxf(0.0, float(row[3]) - _delta * 0.8)
		weed.position += wind * pace * _delta
		weed.position.y = 0.42 + absf(sin(now * 2.6 + float(row[2]))) * (0.3 + float(row[3]) * 1.6)
		weed.rotate(Vector3(0.34, 0, -0.94), -pace * _delta / 0.42)
		var flat: Vector2 = Vector2(weed.position.x, weed.position.z)
		if flat.length() > radius * 0.97:
			# blown off the far shore: it comes back in on the windward side
			flat = -flat.normalized() * radius * 0.9
			weed.position.x = flat.x
			weed.position.z = flat.y
		if main.mode == "island" and float(row[3]) <= 0.0:
			var to_max: Vector3 = main.player.global_position - weed.global_position
			if Vector2(to_max.x, to_max.z).length() < 1.3 and absf(to_max.y) < 2.0:
				row[3] = 1.0
				weed_kicks += 1
				main.sfx.play("whoosh", 0.1)
				if not bool(row[4]):
					row[4] = true
					main.gold += 1
					main.float_text(weed.global_position + Vector3(0, 1.0, 0), "+1")
				if weed_kicks <= 3:
					print("TUMBLEWEED kicked ", weed_kicks, " gold ", main.gold)
				if weed_kicks == 1:
					main.hud.message("Max kicked a tumbleweed! Off it bounces on the wind.", 3.0)
	# A few gulls wheel high over the island by day
	if not sky_birds_made:
		sky_birds_made = true
		var batty: bool = main.island_id == "spooky"
		for g in range(6 if batty else 4):
			var bird: Node3D = Look.bat(self) if batty else (Look.ptero(self) if main.island_id == "dino" else Look.gull(self))
			bird.scale = Vector3(4.4, 4.4, 4.4) if main.island_id == "dino" else (Vector3(1.9, 1.9, 1.9) if batty else Vector3(2.4, 2.4, 2.4))
			sky_birds.append(bird)
		print("ISLAND gulls ", sky_birds.size(), " pterosaurs ", main.island_id == "dino", " bats ", batty)
	# now and then one of them calls
	if (main.daylight > 0.5 or main.island_id == "spooky") and main.mode == "island":
		gull_cry -= _delta
		if gull_cry <= 0.0:
			gull_cry = randf_range(18.0, 40.0)
			main.sfx.play("screech" if main.island_id == "dino" else ("squeak" if main.island_id == "spooky" else "gull"), 0.05)
			if main.island_id == "spooky" and gull_cries == 0:
				print("ISLAND bat squeak")
			if main.island_id == "dino" and gull_cries == 0:
				print("ISLAND pterosaur screech")
			gull_cries += 1
			if gull_cries == 1:
				print("ISLAND gull cry")
	# and at night an owl hoots somewhere among the trees
	if main.daylight < 0.3 and main.mode == "island" and ["cove", "jungle", "garden", "marsh", "frost", "spooky"].has(main.island_id):
		owl_hoot -= _delta
		if owl_hoot <= 0.0:
			owl_hoot = randf_range(22.0, 45.0)
			main.sfx.play("hoot", 0.04)
			owl_hoots += 1
			if owl_hoots == 1:
				print("ISLAND owl hoot")
	if main.mode == "island":
		ptero_wait += _delta
	for g in range(sky_birds.size()):
		var gull: Node3D = sky_birds[g]
		var batty: bool = main.island_id == "spooky"
		gull.visible = main.daylight > 0.5 or batty  # bats fly by day and by night
		if not gull.visible:
			continue
		var turn: float = now * (0.22 + float(g) * 0.03) + float(g) * 1.7
		var wide: float = radius * (0.95 + float(g) * 0.14)
		if batty:
			# bats flit low over the pumpkins in wobbly loops
			turn = now * (0.5 + float(g) * 0.07) * (1.0 if g % 2 == 0 else -1.0) + float(g) * 1.1
			wide = radius * (0.25 + float(g) * 0.1) + sin(now * 1.7 + float(g) * 2.0) * 3.0
		if main.island_id == "dino":
			# the pterosaurs wheel lower and right over the island, and once a day one drops Max a present
			wide = radius * (0.4 + float(g) * 0.15)
			var over: Vector3 = gull.global_position - main.player.global_position
			if main.mode == "island" and ptero_wait > 20.0 and main.hud.message_timer <= 0.0 and main.deeds.get("ptero_day", -1) != main.day_number and Vector2(over.x, over.z).length() < 8.0:
				main.deeds["ptero_day"] = main.day_number
				main.sfx.play("sparkle", 0.05)
				main.gold += 15
				main.sfx.play("coin")
				main.hud.message_hold("A pterosaur dropped a shiny stone for Max!  +15 gold", 4.0, 3.0)
				main.float_text(main.player.global_position + Vector3(0, 2.2, 0), "+15")
				main.wish_event("ptero")
				print("PTERO gift gold ", main.gold, " from flier ", g)
		gull.position = Vector3(cos(turn) * wide, 8.5 + float(g) * 1.8 + sin(now * 0.6 + float(g)) * 1.0, sin(turn) * wide)
		gull.rotation.y = PI - turn  # beak first (a bug report: "bird is flying backwards")
		if batty:
			gull.position.y = 5.0 + float(g) * 0.9 + sin(now * 2.3 + float(g) * 1.9) * 1.2
			if g % 2 == 1:
				gull.rotation.y = -turn  # the ones circling the other way face the other way
		var flap: float = sin(now * (11.0 if batty else (2.6 if main.island_id == "dino" else 5.0)) + float(g) * 1.3) * (0.7 if batty else 0.5)
		var wings: Array = gull.get_meta("wings")
		wings[0].rotation.z = flap
		wings[1].rotation.z = -flap
		if g == 3 and not sky_birds_told:
			sky_birds_told = true
			print("ISLAND gulls flying at ", snappedf(gull.position.y, 0.1))
			# test picture: look from the landing at where the first gull will be in 8.4 seconds
			var later: float = (now + 8.4) * 0.22
			var there: Vector3 = Vector3(cos(later) * radius * 0.95, 8.5, sin(later) * radius * 0.95)
			main.test_view("gulls", main.spawn_pos + (there - main.spawn_pos).normalized() * -6.0 + Vector3(0, 3.0, 0), there, 8.0)
	for c in crowns:
		var ph: float = c[2]
		c[0].rotation = Vector3(sin(now * 1.1 + ph) * 0.045, c[1], sin(now * 0.8 + ph * 1.7) * 0.04)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	# A tree standing between the camera and Max turns see-through, so it never hides a fight
	if main.player != null and is_instance_valid(main.player):
		var a: Vector2 = Vector2(cam.global_position.x, cam.global_position.z)
		var b: Vector2 = Vector2(main.player.global_position.x, main.player.global_position.z)
		var ab: Vector2 = b - a
		var len2: float = maxf(0.01, ab.length_squared())
		for v in veils:
			var at: Vector2 = Vector2(v[2].x, v[2].z)
			var want: float = 0.0
			if absf(at.x - a.x) < 12.0 and absf(at.y - a.y) < 12.0:
				var t: float = (at - a).dot(ab) / len2
				if t > 0.02 and t < 0.93 and at.distance_to(a + ab * t) < 1.5:
					want = 0.8
			var now_t: float = v[0].transparency
			if absf(now_t - want) > 0.01:
				if now_t == 0.0 and want > 0.0:
					veiled += 1
					if veiled <= 3:
						print("VEIL tree fades ", veiled)
						main.test_shot("veil_%d" % veiled, 0.6)
				now_t = move_toward(now_t, want, _delta * 3.0)
				v[0].transparency = now_t
				if v[1] != null:
					v[1].transparency = now_t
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


# Trophy Row on Pup's Cove: one stand for every island Max can see on his chart. When he has found
# every treasure of an island, its finest treasure appears on the stand, turning slowly.
func _build_trophy_row() -> void:
	var stone: Color = Color(0.62, 0.62, 0.68)
	var show_all: bool = OS.get_cmdline_user_args().has("--trophies")
	var isles: Array = []
	for d in Data.islands():
		if d.has("secret") and not main.found.has(d["id"]) and not show_all:
			continue
		if d.has("far") and not main.upgrades.has("galleon") and not show_all:
			continue
		isles.append(d)
	var ring: float = radius - 9.5
	var base: float = atan2(cargo_pos.x, cargo_pos.z)
	for i in range(isles.size()):
		var d: Dictionary = isles[i]
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var a: float = base + side * (0.2 + 0.085 * float(i / 2))
		var at: Vector3 = Vector3(sin(a) * ring, 0, cos(a) * ring)
		reserved.append([at, 2.2])
		var stand: Node3D = Node3D.new()
		stand.position = at
		add_child(stand)
		stand.rotation.y = a  # faces the middle of the island
		U.mesh(stand, U.cyl_low(0.75, 0.9, 0.3, 12), stone.darkened(0.15), Vector3(0, 0.15, 0))
		U.mesh(stand, U.cyl_low(0.5, 0.6, 1.0, 12), stone, Vector3(0, 0.8, 0))
		U.mesh(stand, U.cyl_low(0.7, 0.55, 0.16, 12), stone.lightened(0.1), Vector3(0, 1.38, 0))
		var rows: Array = d["treasures"]
		var got: int = main.found.get(d["id"], []).size()
		var done: bool = show_all or got >= rows.size()
		var tag: Label3D = U.label3d(stand, str(d["name"]) + ("" if done else "\n" + str(got) + " of " + str(rows.size())), Vector3(0, 0.75, -0.62), 22, Color(1.0, 0.9, 0.5) if done else Color(0.85, 0.85, 0.9), false)
		tag.visibility_range_end = 16.0
		if done:
			var best: Array = rows[rows.size() - 1]
			for row in rows:
				if row.size() > 5 and int(row[5]) > 0:
					best = row
			var t = TreasureScript.new()
			t.main = main
			t.tname = best[0]
			t.color = best[4]
			t.display = true
			t.position = Vector3(0, 1.45, 0)
			stand.add_child(t)
		else:
			U.label3d(stand, "?", Vector3(0, 2.0, 0), 90, Color(1.0, 1.0, 1.0, 0.55), true).visibility_range_end = 30.0


# A clear strip running inland from the landing, so walking straight ahead never hits a rock.
func _in_landing_lane(pos: Vector3) -> bool:
	return absf(pos.x) < 3.5 and pos.z > radius - 32.0


func _scatter_scenery() -> void:
	_make_tree_meshes()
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
	var leaf: Color = def["leaf"]
	# its own dice, so the new trimmings do not move anything that is placed after the bushes
	var xrng: RandomNumberGenerator = RandomNumberGenerator.new()
	xrng.seed = int(def["seed"]) + 900
	var berry: Color = Color(0.9, 0.15, 0.2)
	if def["id"] == "frost" or def["id"] == "sky":
		berry = Color(0.3, 0.5, 1.0)
	elif def["id"] == "spooky" or def["id"] == "ember" or def["id"] == "dragon":
		berry = Color(1.0, 0.6, 0.1)
	elif def["id"] == "candy" or def["id"] == "toy":
		berry = Color(1.0, 0.95, 0.4)
	for i in range(int(def["bushes"])):
		var pos3: Vector3 = _random_spot(radius * 0.74) + Vector3(0, 0, -4.0)
		if _is_free(pos3, 0.5):
			# A bush is a little heap of leafy balls in two greens
			var lumps: int = rng.randi_range(3, 5)
			for b in range(lumps):
				var br: float = rng.randf_range(0.32, 0.6)
				var off: Vector3 = Vector3(rng.randf_range(-0.45, 0.45), br * 0.55, rng.randf_range(-0.45, 0.45))
				var tone: Color = leaf.lightened(0.16) if b % 2 == 0 else leaf.darkened(0.06)
				decor.append([U.ball(br, 8), tone, U.xf(pos3 + off, Vector3.ZERO, Vector3(1.0, 0.78, 1.0))])
				# a few leaf tips and berries break up the smooth lumps
				for t in range(16):
					var ta: float = xrng.randf_range(0.0, TAU)
					var up: float = xrng.randf_range(-0.05, 0.95)
					var out: Vector3 = Vector3(cos(ta) * sqrt(1.0 - up * up), up * 0.78, sin(ta) * sqrt(1.0 - up * up))
					if t == 0 and b < 3:
						decor.append([U.ball(0.075, 5), berry, U.xf(pos3 + off + out * br * 1.02)])
					else:
						# a leaf that points out of the lump, so the outline is ragged
						var lean: Vector3 = (out + Vector3(xrng.randf_range(-0.45, 0.45), xrng.randf_range(-0.2, 0.5), xrng.randf_range(-0.45, 0.45))).normalized()
						decor.append([U.ball(1.0, 5), tone.lightened(0.05 + 0.04 * float(t % 3)) if t % 2 == 0 else tone.darkened(0.04 + 0.04 * float(t % 3)), Transform3D(Basis.looking_at(lean, Vector3.UP) * Basis.from_scale(Vector3(0.3 * br, 0.46 * br, 0.09 * br)), pos3 + off + out * br * 0.96)])
	_scatter_decor()
	if def["id"] == "jungle":
		var more: int = 0
		for i in range(140):
			var ba: float = xrng.randf_range(0.0, TAU)
			var bd: float = sqrt(xrng.randf()) * radius * 0.74
			var bp: Vector3 = Vector3(cos(ba) * bd, 0.0, sin(ba) * bd - 4.0)
			if _is_free(bp, 0.9):
				_broadleaf(bp, xrng.randf_range(1.2, 2.3), xrng.randf())
				more += 1
		print("ISLAND jungle broad-leaf plants ", more)
	if def["id"] == "marsh":
		# pools of still water with lily pads, and clumps of cattail reeds, so the marsh reads as a marsh
		var pools: int = 0
		for i in range(40):
			var pa: float = xrng.randf_range(0.0, TAU)
			var pd: float = sqrt(xrng.randf()) * radius * 0.7
			var pp: Vector3 = Vector3(cos(pa) * pd, 0.0, sin(pa) * pd - 4.0)
			var pr: float = xrng.randf_range(1.3, 2.8)
			var lilies: int = xrng.randi_range(1, 3)
			var turn: float = xrng.randf_range(0.0, 360.0)
			if pools >= 16 or not _is_free(pp, pr + 0.6) or _in_landing_lane(pp):
				continue
			pools += 1
			var lie: Transform3D = U.xf(pp, Vector3(0, turn, 0), Vector3(1.0, 1.0, 0.72))
			decor.append([U.cyl_low(pr + 0.25, pr + 0.25, 0.02, 18), Color(0.2, 0.17, 0.12), lie * U.xf(Vector3(0, 0.012, 0))])
			decor.append([U.cyl_low(pr, pr, 0.02, 18), Color(0.06, 0.2, 0.25), lie * U.xf(Vector3(0, 0.024, 0)), 0.1])
			decor.append([U.cyl_low(pr * 0.6, pr * 0.6, 0.02, 14), Color(0.09, 0.27, 0.32), lie * U.xf(Vector3(pr * 0.12, 0.034, -pr * 0.1)), 0.12])
			for l in range(lilies):
				var la: float = TAU * float(l) / float(lilies) + turn
				var lp: Vector3 = Vector3(cos(la) * pr * 0.45, 0.05, sin(la) * pr * 0.45)
				decor.append([U.cyl_low(0.3, 0.3, 0.02, 9), Color(0.22, 0.6, 0.25), lie * U.xf(lp)])
				if l == 0:
					decor.append([U.ball(0.11, 6), Color(1.0, 0.75, 0.9), lie * U.xf(lp + Vector3(0, 0.08, 0)), 0.3])
			for c in range(2):
				_reeds(pp + Vector3(cos(turn + float(c) * 2.4), 0, sin(turn + float(c) * 2.4) * 0.72) * (pr + 0.35), xrng)
		for i in range(26):
			var ra: float = xrng.randf_range(0.0, TAU)
			var rd: float = sqrt(xrng.randf()) * radius * 0.72
			var rp: Vector3 = Vector3(cos(ra) * rd, 0.0, sin(ra) * rd - 4.0)
			if _is_free(rp, 0.6) and not _in_landing_lane(rp):
				_reeds(rp, xrng)
		print("ISLAND marsh pools ", pools)
	_scatter_ferns()
	_scatter_grass()
	_build_far()
	if decor.size() > 0:
		U.baked(self, U.merge(decor))
	if fossils.size() > 0:
		# the old bones are a mesh of their own, so they can glow at night
		fossil_node = U.baked(self, U.merge(fossils))
		fossil_glow = StandardMaterial3D.new()
		fossil_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fossil_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fossil_glow.albedo_color = Color(0.35, 1.0, 0.5, 0.0)
		print("ISLAND fossils that glow at night, parts ", fossils.size())


# The trodden path that winds from the landing to the middle of the island (drawn by the ground shader;
# the same wiggle is written there, so keep the two in step).
func on_path(pos: Vector3, pad: float) -> bool:
	if pos.z < -7.0 or pos.z > radius:
		return false
	var taper: float = 1.0 - smoothstep(radius - 22.0, radius - 6.0, pos.z)
	var cx: float = (sin(pos.z * 0.11) * 4.5 + sin(pos.z * 0.045 + 1.3) * 3.0) * taper
	return absf(pos.x - cx) < pad


# Pebbles on the beach and grass tufts on the green, for a lived-in island.
func _scatter_grass() -> void:
	var grng: RandomNumberGenerator = RandomNumberGenerator.new()
	grng.seed = int(def["seed"]) + 900
	var grass_col: Color = def["grass"]
	var snowy: bool = grass_col.get_luminance() > 0.8
	var spots: Array = []
	var clumps: int = int(radius * radius * 0.8)
	for i in range(clumps):
		var angle: float = grng.randf_range(0.0, TAU)
		var dist: float = sqrt(grng.randf()) * radius * 0.7
		var c: Vector3 = Vector3(cos(angle) * dist, 0.0, sin(angle) * dist - 4.0)
		if not _plain_ground(c):
			continue
		var trodden: bool = on_path(c, 1.5)
		for b in range(grng.randi_range(2, 5)):
			var tuft_at: Vector3 = c + Vector3(grng.randf_range(-0.5, 0.5), 0.0, grng.randf_range(-0.5, 0.5))
			if not trodden:
				spots.append(tuft_at)
	var tuft_col: Color = Color(grass_col.r * 0.8, grass_col.g * 0.8, grass_col.b * 0.8).lerp(def["leaf"], 0.2)
	if snowy:
		tuft_col = Color(0.55, 0.68, 0.6)
	if def["id"] == "candy":
		tuft_col = Color(0.25, 0.72, 0.45)  # fresh mint green; the pink leaves would turn it grey
	Look.tufts(self, spots, tuft_col, grng)
	# Pebbles and bits of driftwood on the sand ring
	var sand_col: Color = def["sand"]
	for i in range(int(radius * 2.2)):
		var angle2: float = grng.randf_range(0.0, TAU)
		var dist2: float = radius * grng.randf_range(0.8, 1.02)
		var c2: Vector3 = Vector3(cos(angle2) * dist2, 0.0, sin(angle2) * dist2)
		if not _plain_ground(c2) or _in_landing_lane(c2):
			continue
		var pr: float = grng.randf_range(0.08, 0.22)
		if grng.randf() < 0.82:
			decor.append([pebble_mesh, sand_col.darkened(0.25 + 0.12 * float(grng.randi_range(0, 2))), U.xf(c2 + Vector3(0, pr * 0.3, 0), Vector3(0, grng.randf_range(0, 360), 0), Vector3(pr, pr * 0.6, pr * 1.3))])
		else:
			decor.append([U.cyl_low(0.06, 0.08, grng.randf_range(0.8, 1.6), 6), Color(0.62, 0.52, 0.4), U.xf(c2 + Vector3(0, 0.07, 0), Vector3(90, grng.randf_range(0, 360), 0))])
	# Starfish, seashells and washed-up logs on warm beaches (their own dice, so nothing else moves)
	if ["cove", "shoals", "jungle", "garden", "kraken", "starfall"].has(str(def["id"])):
		var brng: RandomNumberGenerator = RandomNumberGenerator.new()
		brng.seed = int(def["seed"]) + 1700
		var stars: int = 0
		var star_spots: Array = []
		var logs: int = 0
		for i in range(int(radius * 1.6)):
			var ba: float = brng.randf_range(0.0, TAU)
			var bd: float = radius * brng.randf_range(0.84, 1.0)
			var bc: Vector3 = Vector3(cos(ba) * bd, 0.0, sin(ba) * bd)
			var kind: float = brng.randf()
			var turn: float = brng.randf_range(0.0, 360.0)
			var bs: float = brng.randf_range(1.0, 1.6)
			if not _plain_ground(bc) or _in_landing_lane(bc) or not _is_free(bc, 0.6):
				continue
			var crowded: bool = false
			for other in star_spots:
				if bc.distance_to(other) < 1.2:
					crowded = true
			if kind < 0.72 and crowded:
				continue
			if kind < 0.72:
				star_spots.append(bc)
				var star_col: Color = [Color(1.0, 0.45, 0.25), Color(0.95, 0.3, 0.45), Color(1.0, 0.72, 0.2)][i % 3]
				decor.append([U.ball(1.0, 8), star_col, U.xf(bc + Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(0.1 * bs, 0.05 * bs, 0.1 * bs))])
				for k in range(5):
					decor.append([U.ball(1.0, 8), star_col.lightened(0.12 * float(k % 2)), U.xf(bc + Vector3(0, 0.04, 0), Vector3(0, turn + 72.0 * float(k), 0)) * U.xf(Vector3(0, 0, 0.17 * bs), Vector3.ZERO, Vector3(0.062 * bs, 0.036 * bs, 0.19 * bs))])
				stars += 1
			elif logs < 5:
				var long: float = 2.0 * bs
				var wood: Color = Color(0.66, 0.58, 0.48)
				var lay: Transform3D = U.xf(bc + Vector3(0, 0.15, 0), Vector3(0, turn, 0))
				decor.append([U.cyl_low(0.13, 0.17, long, 8), wood, lay * U.xf(Vector3.ZERO, Vector3(90, 0, 0))])
				decor.append([U.cyl_low(0.05, 0.08, 0.7, 6), wood.darkened(0.08), lay * U.xf(Vector3(0.22, 0.16, long * 0.18), Vector3(0, 0, -52))])
				decor.append([U.cyl_low(0.04, 0.06, 0.5, 6), wood.darkened(0.08), lay * U.xf(Vector3(-0.17, 0.12, -long * 0.22), Vector3(0, 0, 55))])
				decor.append([U.cyl_low(0.1, 0.1, 0.02, 8), wood.lightened(0.18), lay * U.xf(Vector3(0, 0, -long * 0.5 - 0.005), Vector3(90, 0, 0))])
				logs += 1
		print("ISLAND beach starfish ", stars, " logs ", logs)


# Leafy ferns under the trees.
func _scatter_ferns() -> void:
	var id: String = def["id"]
	if id == "frost" or id == "ember" or id == "thunder" or id == "dragon":
		return
	var frng: RandomNumberGenerator = RandomNumberGenerator.new()
	frng.seed = int(def["seed"]) + 1300
	var leaf: Color = def["leaf"]
	var tones: Array = [leaf.darkened(0.12), leaf.lightened(0.08)]
	for i in range(int(radius * 1.1)):
		var angle: float = frng.randf_range(0.0, TAU)
		var dist: float = sqrt(frng.randf()) * radius * 0.7
		var pos: Vector3 = Vector3(cos(angle) * dist, 0.0, sin(angle) * dist - 4.0)
		if not _is_free(pos, 0.8) or not _plain_ground(pos) or _in_landing_lane(pos):
			continue
		var size: float = frng.randf_range(0.7, 1.25)
		var tone: Color = tones[i % 2]
		for k in range(6):
			var cur: Transform3D = U.xf(pos, Vector3(0, 60.0 * float(k) + float(i) * 17.0, 0))
			for j in range(3):
				cur = cur * U.xf(Vector3.ZERO, Vector3(-48.0 + 38.0 * float(j), 0, 0))
				var piece: float = 0.36 * size
				decor.append([U.box(Vector3((0.26 - 0.07 * float(j)) * size, 0.04, piece + 0.04)), tone, cur * U.xf(Vector3(0, 0, piece * 0.5))])
				cur = cur * U.xf(Vector3(0, 0, piece))


# Rocky islets out in the water, so the horizon is never empty.
func _build_far() -> void:
	var frng: RandomNumberGenerator = RandomNumberGenerator.new()
	frng.seed = int(def["seed"]) + 2100
	var stone: Color = Color(0.45, 0.44, 0.48)
	if def["id"] == "ember" or def["id"] == "thunder" or def["id"] == "dragon":
		stone = Color(0.2, 0.18, 0.2)
	elif def["id"] == "sky":
		stone = Color(0.92, 0.94, 1.0)
	elif def["id"] == "frost":
		stone = Color(0.78, 0.86, 0.95)
	var parts: Array = []
	var count: int = 9
	for i in range(count):
		var angle: float = TAU * (float(i) + frng.randf_range(-0.3, 0.3)) / float(count)
		# Keep the water in front of the ship clear
		if absf(angle_difference(angle, PI * 0.5)) < 0.75:
			continue
		var dist: float = radius + frng.randf_range(42.0, 95.0)
		var c: Vector3 = Vector3(cos(angle) * dist, -0.15, sin(angle) * dist)
		var lumps: int = frng.randi_range(2, 4)
		for k in range(lumps):
			var w: float = frng.randf_range(3.0, 8.5)
			var tall: float = w * frng.randf_range(0.9, 2.3)
			var off: Vector3 = Vector3(frng.randf_range(-6.0, 6.0), tall * 0.25, frng.randf_range(-6.0, 6.0))
			parts.append([rock_meshes[k % 4], stone.darkened(0.08 * float(k % 3)), U.xf(c + off, Vector3(0, frng.randf_range(0.0, 360.0), 0), Vector3(w, tall, w))])
			# A cap of green (or snow) on the taller ones
			if tall > 7.0 and def["id"] != "ember" and def["id"] != "thunder":
				var cap: Color = def["grass"]
				parts.append([U.ball(1.0, 8), cap.darkened(0.25), U.xf(c + off + Vector3(0, tall * 0.78, 0), Vector3.ZERO, Vector3(w * 0.62, tall * 0.2, w * 0.62))])
	if parts.size() > 0:
		var far: MeshInstance3D = U.baked(self, U.merge(parts))
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Barrels and a lantern by the landing
	var barrel: Color = Color(0.5, 0.3, 0.14)
	for spot in [Vector3(4.6, 0.55, 2.6), Vector3(5.6, 0.55, 1.6), Vector3(-4.4, 0.55, 2.4)]:
		U.mesh(self, U.cyl_low(0.42, 0.42, 1.1, 12), barrel, cargo_pos + spot)
		U.mesh(self, U.cyl_low(0.45, 0.45, 0.1, 12), Color(0.25, 0.25, 0.28), cargo_pos + spot + Vector3(0, 0.3, 0))
		U.mesh(self, U.cyl_low(0.45, 0.45, 0.1, 12), Color(0.25, 0.25, 0.28), cargo_pos + spot + Vector3(0, -0.3, 0))
	U.mesh(self, U.cyl_low(0.07, 0.09, 3.0, 8), Color(0.36, 0.2, 0.1), cargo_pos + Vector3(-3.6, 1.5, -1.6))
	U.mesh(self, U.box(Vector3(0.7, 0.08, 0.08)), Color(0.36, 0.2, 0.1), cargo_pos + Vector3(-3.3, 2.9, -1.6))
	U.mesh(self, U.sphere(0.24), Color(1.0, 0.85, 0.4), cargo_pos + Vector3(-3.0, 2.6, -1.6), Vector3.ZERO, 2.4)
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.8, 0.45)
	lamp.light_energy = 1.4
	lamp.omni_range = 9.0
	lamp.position = cargo_pos + Vector3(-3.0, 2.6, -1.6)
	add_child(lamp)


# Ground with nothing special on it: no lava, no volcano.
func _plain_ground(pos: Vector3) -> bool:
	for pool in lava:
		var center: Vector3 = pool[0]
		if Vector2(pos.x - center.x, pos.z - center.z).length() < float(pool[1]) + 1.0:
			return false
	if def.has("volcano"):
		var vc: Vector3 = def["volcano"][0]
		if Vector2(pos.x - vc.x, pos.z - vc.z).length() < float(def["volcano"][1]) + 0.5:
			return false
	return Vector2(pos.x - cargo_pos.x, pos.z - cargo_pos.z).length() > 3.0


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
		elif id == "dragon":
			_crystal(pos, size * 1.4, Color(1.0, 0.35, 0.05), 1.0)
		elif id == "sky":
			if pick < 0.5:
				_crystal(pos, size * 1.2, Color(0.8, 0.95, 1.0), 1.0)
			else:
				_mushroom(pos, size * 1.6, Color(1.0, 0.9, 0.5), 1.2)
		elif id == "garden":
			# Everything grows big in the giant's garden
			if pick < 0.3:
				_mushroom(pos, size * 4.0, Color(0.9, 0.25, 0.2) if pick < 0.15 else Color(0.95, 0.6, 0.15), 0.0)
			else:
				_flower(pos, size * 4.5, Color.from_hsv(0.07 + floorf(pick * 6.0) / 6.0 * 0.58, 0.75, 1.0))
		elif id == "spooky":
			if pick < 0.5:
				_pumpkin(pos, size * (1.0 + pick * 2.0), false)
			elif pick < 0.8:
				_pumpkin(pos, size * 1.6, true)
			else:
				_candle(pos, size * 1.3)
		elif id == "dino":
			if pick < 0.35:
				_rib_cage(pos, size * 1.5, pick)
			elif pick < 0.7:
				_big_bone(pos, size * 1.3, pick)
			else:
				_cactus(pos, size * 1.4)
		elif id == "toy":
			if pick < 0.5:
				_toy_blocks(pos, size, pick)
			elif pick < 0.8:
				_toy_ball(pos, size, Color.from_hsv(floorf(pick * 20.0) / 6.0, 0.75, 1.0))
			else:
				_toy_top(pos, size, Color.from_hsv(floorf(pick * 30.0) / 7.0, 0.7, 1.0))
		elif id == "candy":
			if pick < 0.6:
				_lollipop(pos, size * 1.5, Color.from_hsv(floorf(pick * 10.0) / 6.0, 0.7, 1.0))
			else:
				_candy_cane(pos, size * 1.6)
		elif id == "jungle" and pick < 0.2:
			_mushroom(pos, size, Color(0.9, 0.25, 0.2), 0.0)
		elif id == "jungle" and pick < 0.78:
			_broadleaf(pos, size * 1.5, pick)
		else:
			# Orange through blue only: pink is kept for the shells
			_flower(pos, size, Color.from_hsv(0.07 + floorf(pick * 6.0) / 6.0 * 0.58, 0.75, 1.0))


# Toybox Island: stacks of building blocks, striped balls and spinning tops.
# Fossil Dunes: the ribs of some giant beast stand out of the sand.
func _rib_cage(pos: Vector3, size: float, pick: float) -> void:
	var bone: Color = Color(0.96, 0.93, 0.82)
	var turn: float = pick * 500.0
	var along: Vector3 = Vector3(sin(deg_to_rad(turn)), 0, cos(deg_to_rad(turn)))
	var across: Vector3 = Vector3(along.z, 0, -along.x)
	for k in range(4):
		var tall: float = size * (1.5 - 0.22 * absf(float(k) - 1.5))
		var mid: Vector3 = pos + along * (float(k) - 1.5) * 0.55 * size
		for side in [-1.0, 1.0]:
			# each rib bows out from the sand and curls in over the middle: four short pieces make the curve
			var at: Vector3 = mid + across * side * 0.52 * size - Vector3(0, 0.05 * size, 0)
			var leans: Array = [-14.0, 8.0, 34.0, 62.0]
			for seg in range(4):
				var lean: float = deg_to_rad(float(leans[seg]))
				var piece: float = tall * 0.3
				var next: Vector3 = at + Vector3(0, cos(lean) * piece, 0) - across * side * sin(lean) * piece
				var thick: float = (0.085 - 0.014 * float(seg)) * size
				fossils.append([U.cyl_low(thick - 0.014 * size, thick, piece * 1.06, 6), bone, U.xf((at + next) * 0.5, Vector3(0, turn, 0)) * U.xf(Vector3.ZERO, Vector3(0, 0, side * float(leans[seg])))])
				at = next
	# the backbone lies half buried along the middle
	for k in range(5):
		fossils.append([U.ball(0.13 * size, 7), bone.darkened(0.06), U.xf(pos + along * (float(k) - 2.0) * 0.48 * size + Vector3(0, 0.05 * size, 0))])


func _big_bone(pos: Vector3, size: float, pick: float) -> void:
	var bone: Color = Color(0.97, 0.94, 0.84)
	var turn: float = pick * 700.0
	var along: Vector3 = Vector3(sin(deg_to_rad(turn)), 0, cos(deg_to_rad(turn)))
	var across: Vector3 = Vector3(along.z, 0, -along.x)
	var half: float = 0.6 * size
	fossils.append([U.cyl_low(0.09 * size, 0.09 * size, half * 2.0, 8), bone, U.xf(pos + Vector3(0, 0.12 * size, 0), Vector3(0, turn, 0)) * U.xf(Vector3.ZERO, Vector3(90, 0, 0))])
	for end in [-1.0, 1.0]:
		for side in [-1.0, 1.0]:
			fossils.append([U.ball(0.14 * size, 8), bone, U.xf(pos + along * end * half + across * side * 0.1 * size + Vector3(0, 0.13 * size, 0))])


# Pumpkin Hollow: a ribbed pumpkin with a stalk; a lantern one has a glowing grin that faces the landing side
func _pumpkin(pos: Vector3, size: float, lantern: bool) -> void:
	var orange: Color = Color(0.95, 0.5, 0.1)
	var r: float = 0.42 * size
	var mid: Vector3 = pos + Vector3(0, r * 0.72, 0)
	for k in range(5):
		var turn: float = float(k) * 36.0
		decor.append([U.ball(r, 10), orange if k % 2 == 0 else orange.darkened(0.1), U.xf(mid, Vector3(0, turn, 0), Vector3(1.0, 0.8, 0.62))])
	decor.append([U.cyl_low(0.05 * size, 0.08 * size, 0.2 * size, 6), Color(0.3, 0.45, 0.2), U.xf(mid + Vector3(0, r * 0.85, 0), Vector3(0, 0, 12))])
	if not lantern:
		return
	# the face looks toward whoever comes up from the beach: outward from the island's middle
	var face: Vector3 = Vector3(pos.x, 0, pos.z).normalized()
	if face.length() < 0.5:
		face = Vector3(0, 0, 1)
	var side: Vector3 = Vector3(-face.z, 0, face.x)
	var glow: Color = Color(1.0, 0.85, 0.3)
	var front: Vector3 = mid + face * r * 0.82
	for eye in [-1.0, 1.0]:
		decor.append([U.cyl_low(0.0, 0.085 * size, 0.11 * size, 3), glow, U.xf(front + side * eye * r * 0.36 + Vector3(0, r * 0.36, 0) - face * r * 0.12), 1.2])
	# the grin sits well below the eyes and curls up at its ends
	for tooth in range(5):
		var along: float = (float(tooth) - 2.0) * 0.19
		decor.append([U.ball(0.05 * size, 6), glow, U.xf(front + side * along * r + Vector3(0, -r * 0.3 + absf(along) * r * 0.35, 0) + face * r * (0.06 - absf(along) * 0.3)), 1.2])


# A fat candle with a glowing flame, standing in a puddle of wax
func _candle(pos: Vector3, size: float) -> void:
	var wax: Color = Color(0.95, 0.92, 0.82)
	decor.append([U.cyl_low(0.2 * size, 0.24 * size, 0.06 * size, 8), wax, U.xf(pos + Vector3(0, 0.03 * size, 0))])
	decor.append([U.cyl_low(0.1 * size, 0.12 * size, 0.7 * size, 8), wax, U.xf(pos + Vector3(0, 0.35 * size, 0))])
	decor.append([U.ball(0.09 * size, 6), Color(1.0, 0.75, 0.25), U.xf(pos + Vector3(0, 0.82 * size, 0), Vector3.ZERO, Vector3(0.8, 1.5, 0.8)), 1.5])


func _cactus(pos: Vector3, size: float) -> void:
	var green: Color = Color(0.3, 0.58, 0.3)
	decor.append([U.cyl_low(0.14 * size, 0.16 * size, 1.1 * size, 8), green, U.xf(pos + Vector3(0, 0.55 * size, 0))])
	decor.append([U.ball(0.14 * size, 8), green, U.xf(pos + Vector3(0, 1.1 * size, 0))])
	for side in [-1.0, 1.0]:
		var reach: float = 0.34 * size
		var up: float = (0.5 if side < 0.0 else 0.68) * size
		decor.append([U.cyl_low(0.08 * size, 0.08 * size, reach, 6), green, U.xf(pos + Vector3(side * reach * 0.5, up, 0), Vector3(0, 0, 90))])
		decor.append([U.cyl_low(0.075 * size, 0.08 * size, 0.36 * size, 6), green, U.xf(pos + Vector3(side * reach, up + 0.16 * size, 0))])
		decor.append([U.ball(0.075 * size, 6), green, U.xf(pos + Vector3(side * reach, up + 0.34 * size, 0))])
	decor.append([U.ball(0.07 * size, 6), Color(1.0, 0.45, 0.6), U.xf(pos + Vector3(0, 1.24 * size, 0))])


func _toy_blocks(pos: Vector3, size: float, pick: float) -> void:
	var tones: Array = [Color(0.95, 0.25, 0.2), Color(0.2, 0.5, 0.95), Color(1.0, 0.8, 0.15), Color(0.25, 0.75, 0.35)]
	var edge: float = 0.5 * size
	var n: int = 1 + int(pick * 6.0) % 3
	for k in range(n):
		var tone: Color = tones[(k + int(pick * 40.0)) % 4]
		var at: Vector3 = pos + Vector3(0.06 * float(k % 2), edge * (0.5 + float(k)), 0.05 * float(k))
		decor.append([U.box(Vector3(edge, edge, edge)), tone, U.xf(at, Vector3(0, 17.0 * float(k) + pick * 90.0, 0))])
		decor.append([U.box(Vector3(edge * 0.5, edge * 0.5, edge * 1.03)), tone.lightened(0.45), U.xf(at, Vector3(0, 17.0 * float(k) + pick * 90.0, 0))])


func _toy_ball(pos: Vector3, size: float, tone: Color) -> void:
	var r: float = 0.38 * size
	decor.append([U.ball(r, 12), tone, U.xf(pos + Vector3(0, r, 0))])
	# a white band round the middle: two short cones that hug the ball just above its surface
	var half: float = r * 0.3
	var edge: float = r * 1.03 * sqrt(1.0 - 0.09)
	decor.append([U.cyl_low(edge, r * 1.03, half, 14), Color(1.0, 1.0, 1.0), U.xf(pos + Vector3(0, r + half * 0.5, 0))])
	decor.append([U.cyl_low(r * 1.03, edge, half, 14), Color(1.0, 1.0, 1.0), U.xf(pos + Vector3(0, r - half * 0.5, 0))])
	decor.append([U.ball(r * 0.35, 8), Color(1.0, 0.85, 0.2), U.xf(pos + Vector3(0, r * 1.75, 0), Vector3.ZERO, Vector3(1.0, 0.5, 1.0))])


func _toy_top(pos: Vector3, size: float, tone: Color) -> void:
	var lean: Vector3 = Vector3(14, size * 200.0, 0)
	decor.append([U.cyl_low(0.42 * size, 0.0, 0.5 * size, 12), tone, U.xf(pos + Vector3(0, 0.25 * size, 0), lean)])
	decor.append([U.cyl_low(0.3 * size, 0.42 * size, 0.14 * size, 12), Color(1.0, 0.85, 0.2), U.xf(pos + Vector3(0, 0.57 * size, 0.07 * size), lean)])
	decor.append([U.cyl_low(0.04 * size, 0.04 * size, 0.34 * size, 6), Color(0.9, 0.9, 0.92), U.xf(pos + Vector3(0, 0.8 * size, 0.13 * size), lean)])


func _lollipop(pos: Vector3, size: float, sweet: Color) -> void:
	decor.append([U.cyl_low(0.04 * size, 0.04 * size, 1.0 * size, 6), Color(0.97, 0.97, 0.95), U.xf(pos + Vector3(0, 0.5 * size, 0))])
	var turn: float = size * 137.0
	var at: Vector3 = pos + Vector3(0, 1.2 * size, 0)
	# a flat sweet with rings of colour and white showing on both faces
	decor.append([U.ball(0.36 * size, 12), sweet, U.xf(at, Vector3(0, turn, 0), Vector3(1.0, 1.0, 0.28))])
	decor.append([U.ball(0.27 * size, 14), Color(1.0, 1.0, 1.0), U.xf(at, Vector3(0, turn, 0), Vector3(1.0, 1.0, 0.5))])
	decor.append([U.ball(0.18 * size, 14), sweet, U.xf(at, Vector3(0, turn, 0), Vector3(1.0, 1.0, 0.85))])
	decor.append([U.ball(0.09 * size, 8), Color(1.0, 1.0, 1.0), U.xf(at, Vector3(0, turn, 0), Vector3(1.0, 1.0, 1.85))])


func _candy_cane(pos: Vector3, size: float) -> void:
	var red: Color = Color(0.95, 0.15, 0.2)
	var white: Color = Color(1.0, 1.0, 1.0)
	for k in range(5):
		decor.append([U.cyl_low(0.08 * size, 0.08 * size, 0.2 * size, 8), red if k % 2 == 0 else white, U.xf(pos + Vector3(0, (0.1 + 0.2 * float(k)) * size, 0))])
	# the hook at the top: a smooth arc of little stripy beads
	for k in range(9):
		var t: float = PI * float(k) / 8.0
		var bead: Vector3 = pos + Vector3((0.2 - 0.2 * cos(t)) * size, (1.0 + 0.2 * sin(t)) * size, 0)
		decor.append([U.ball(0.088 * size, 8), white if (k / 2) % 2 == 0 else red, U.xf(bead)])


# Moonlit Marsh: a clump of cattail reeds.
func _reeds(pos: Vector3, dice: RandomNumberGenerator) -> void:
	for k in range(dice.randi_range(4, 7)):
		var tall: float = dice.randf_range(1.0, 1.9)
		var at: Vector3 = pos + Vector3(dice.randf_range(-0.3, 0.3), 0, dice.randf_range(-0.3, 0.3))
		var lean: Transform3D = U.xf(at, Vector3(dice.randf_range(-9.0, 9.0), 0, dice.randf_range(-9.0, 9.0)))
		decor.append([U.cyl_low(0.018, 0.03, tall, 4), Color(0.35, 0.5, 0.22), lean * U.xf(Vector3(0, tall * 0.5, 0))])
		if k % 3 != 2:
			decor.append([U.cyl_low(0.06, 0.06, 0.3, 6), Color(0.36, 0.2, 0.1), lean * U.xf(Vector3(0, tall * 0.86, 0))])
		else:
			decor.append([U.ball(1.0, 5), Color(0.3, 0.55, 0.25), lean * U.xf(Vector3(0.12, tall * 0.5, 0), Vector3(0, 0, -14), Vector3(0.05, tall * 0.4, 0.02))])


# Tangle Jungle: a big plant of broad arching leaves, some with a red flower spike in the middle.
func _broadleaf(pos: Vector3, size: float, pick: float) -> void:
	var green: Color = Color(0.1, 0.5, 0.2).lerp(Color(0.25, 0.68, 0.22), fmod(pick * 7.0, 1.0))
	var leaves: int = 6 + int(pick * 40.0) % 3
	for k in range(leaves):
		var yaw: float = 360.0 * float(k) / float(leaves) + pick * 300.0
		var inner: bool = k % 2 == 0
		var long: float = (1.25 if inner else 0.95) * size
		var lift: float = -62.0 if inner else -30.0
		var base: Transform3D = U.xf(pos + Vector3(0, 0.06, 0), Vector3(0, yaw, 0)) * U.xf(Vector3.ZERO, Vector3(lift, 0, 0)) * U.xf(Vector3(0, 0, long * 0.5))
		decor.append([U.ball(1.0, 8), green if inner else green.darkened(0.14), base * U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(0.3 * size, 0.035 * size, long * 0.5))])
		decor.append([U.ball(1.0, 5), green.lightened(0.3), base * U.xf(Vector3(0, 0.02 * size, 0), Vector3.ZERO, Vector3(0.035 * size, 0.035 * size, long * 0.47))])
		# the tip droops
		decor.append([U.ball(1.0, 7), green if inner else green.darkened(0.14), base * U.xf(Vector3(0, 0, long * 0.2), Vector3(17, 0, 0)) * U.xf(Vector3(0, 0, long * 0.27), Vector3.ZERO, Vector3(0.24 * size, 0.034 * size, long * 0.34))])
	if pick > 0.55:
		decor.append([U.cyl_low(0.03 * size, 0.04 * size, 1.0 * size, 5), green.darkened(0.2), U.xf(pos + Vector3(0, 0.5 * size, 0))])
		for k in range(4):
			var side: float = 1.0 if k % 2 == 0 else -1.0
			decor.append([U.cyl_low(0.0, 0.09 * size, 0.3 * size, 4), Color(0.95, 0.2, 0.12) if k < 2 else Color(1.0, 0.6, 0.1), U.xf(pos + Vector3(0, (0.55 + 0.13 * float(k)) * size, 0), Vector3(0, pick * 200.0, 0)) * U.xf(Vector3(0.12 * size * side, 0.07 * size, 0), Vector3(0, 0, -60.0 * side)), 0.25])


func _flower(pos: Vector3, size: float, petal: Color) -> void:
	decor.append([U.cyl_low(0.025, 0.035, 0.5 * size, 5), Color(0.2, 0.6, 0.2), U.xf(pos + Vector3(0, 0.25 * size, 0))])
	var head: Vector3 = pos + Vector3(0, 0.54 * size, 0)
	for k in range(5):
		var a: float = TAU * float(k) / 5.0
		decor.append([U.ball(0.1 * size, 6), petal, U.xf(head + Vector3(cos(a), 0.0, sin(a)) * 0.12 * size, Vector3.ZERO, Vector3(1.0, 0.45, 1.0))])
	decor.append([U.ball(0.075 * size, 6), Color(1.0, 0.88, 0.25), U.xf(head + Vector3(0, 0.03 * size, 0))])
	decor.append([U.ball(0.1 * size, 6), Color(0.25, 0.65, 0.22), U.xf(pos + Vector3(0.1 * size, 0.12 * size, 0), Vector3(0, 0, 30), Vector3(1.4, 0.3, 0.7))])


func _mushroom(pos: Vector3, size: float, cap: Color, glow: float) -> void:
	decor.append([U.cyl_low(0.08 * size, 0.12 * size, 0.5 * size, 7), Color(0.94, 0.91, 0.82), U.xf(pos + Vector3(0, 0.25 * size, 0))])
	decor.append([U.ball(0.36 * size, 10), cap, U.xf(pos + Vector3(0, 0.5 * size, 0), Vector3.ZERO, Vector3(1.0, 0.55, 1.0)), glow])
	if glow <= 0.0:
		# White spots on the plain red ones
		for k in range(4):
			var a: float = TAU * float(k) / 4.0 + size
			decor.append([U.ball(0.06 * size, 5), Color(1.0, 1.0, 0.95), U.xf(pos + Vector3(cos(a) * 0.2 * size, 0.63 * size, sin(a) * 0.2 * size), Vector3.ZERO, Vector3(1.0, 0.5, 1.0))])


func _crystal(pos: Vector3, size: float, color: Color, glow: float) -> void:
	decor.append([U.cyl_low(0.0, 0.2 * size, 1.1 * size, 5), color, U.xf(pos + Vector3(0, 0.5 * size, 0), Vector3(8, 0, -6)), glow])
	decor.append([U.cyl_low(0.0, 0.13 * size, 0.6 * size, 5), color.lightened(0.15), U.xf(pos + Vector3(0.22 * size, 0.28 * size, 0.05), Vector3(0, 0, -24)), glow])
	decor.append([U.cyl_low(0.0, 0.11 * size, 0.5 * size, 5), color.darkened(0.1), U.xf(pos + Vector3(-0.18 * size, 0.22 * size, 0.1), Vector3(10, 0, 26)), glow])


func _coral(pos: Vector3, size: float, pick: float) -> void:
	var color: Color = Color(1.0, 0.45, 0.55)
	if pick < 0.33:
		color = Color(1.0, 0.65, 0.2)
	elif pick < 0.66:
		color = Color(0.5, 0.85, 0.9)
	# three shapes, chosen by where it stands: a branching fork, a round brain coral, a clump of tubes
	var shape: int = int(absf(pos.x * 3.1 + pos.z * 1.7)) % 3
	if shape == 1:
		decor.append([U.ball(0.42 * size, 9), color, U.xf(pos + Vector3(0, 0.2 * size, 0)) * U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.75, 1.0))])
		for k in range(5):
			var a: float = TAU * float(k) / 5.0 + pos.x
			decor.append([U.ball(0.17 * size, 6), color.lightened(0.25), U.xf(pos + Vector3(cos(a) * 0.26 * size, 0.4 * size, sin(a) * 0.26 * size))])
		decor.append([U.ball(0.17 * size, 6), color.lightened(0.25), U.xf(pos + Vector3(0, 0.5 * size, 0))])
		return
	if shape == 2:
		for k in range(5):
			var a: float = TAU * float(k) / 5.0 + pos.z
			var out: float = 0.0 if k == 0 else 0.2 * size
			var tall: float = (0.85 if k == 0 else 0.45 + 0.1 * float(k)) * size
			var at: Vector3 = pos + Vector3(cos(a) * out, 0, sin(a) * out)
			decor.append([U.cyl_low(0.1 * size, 0.08 * size, tall, 7), color, U.xf(at + Vector3(0, tall * 0.5, 0))])
			decor.append([U.cyl_low(0.07 * size, 0.07 * size, 0.03 * size, 7), color.darkened(0.45), U.xf(at + Vector3(0, tall + 0.005, 0))])
			decor.append([_ring_mesh(0.07 * size, 0.115 * size), color.lightened(0.3), U.xf(at + Vector3(0, tall, 0))])
		return
	decor.append([U.cyl_low(0.07 * size, 0.1 * size, 0.7 * size, 6), color, U.xf(pos + Vector3(0, 0.35 * size, 0))])
	decor.append([U.cyl_low(0.05 * size, 0.07 * size, 0.5 * size, 6), color, U.xf(pos + Vector3(0.2 * size, 0.6 * size, 0), Vector3(0, 0, -40))])
	decor.append([U.cyl_low(0.05 * size, 0.07 * size, 0.45 * size, 6), color, U.xf(pos + Vector3(-0.18 * size, 0.55 * size, 0.05), Vector3(0, 0, 40))])
	for tip in [Vector3(0, 0.75, 0), Vector3(0.37, 0.8, 0), Vector3(-0.33, 0.73, 0.05)]:
		decor.append([U.ball(0.09 * size, 6), color.lightened(0.3), U.xf(pos + tip * size)])


func _ring_mesh(inner: float, outer: float) -> TorusMesh:
	var t: TorusMesh = TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 10
	t.ring_segments = 5
	return t


# Tree shapes are baked once per island and reused, so a whole forest is cheap to draw.
func _make_tree_meshes() -> void:
	pebble_mesh = U.rock_mesh(3.0, 0.2)
	for k in range(4):
		rock_meshes.append(U.rock_mesh(float(k) * 2.9 + float(int(def["seed"]) % 7), 0.3))
	var leaf: Color = def["leaf"]
	if def["id"] == "frost":
		for k in range(3):
			var h: float = 4.2 + float(k) * 1.1
			var parts: Array = [[U.cyl_low(0.22, 0.32, 1.5, 8), Color(0.42, 0.28, 0.16), U.xf(Vector3(0, 0.75, 0))]]
			for layer in range(4):
				var f: float = float(layer)
				var wide: float = 2.1 - f * 0.45
				var y: float = 1.1 + h * 0.16 + f * h * 0.2
				parts.append([U.cyl_low(0.0, wide, h * 0.4, 9), Color(0.1, 0.38, 0.3).lightened(f * 0.04), U.xf(Vector3(0, y, 0), Vector3(0, f * 23.0, 0))])
				parts.append([U.cyl_low(0.0, wide * 0.55, h * 0.2, 9), Color(0.97, 0.98, 1.0), U.xf(Vector3(0, y + h * 0.11, 0), Vector3(0, f * 23.0, 0))])
			pine_meshes.append(U.merge(parts))
		return
	# Not every island grows palms: leafy round trees, toy trees and bare gnarled trees too
	var tree_kind: String = "palm"
	var tid: String = str(def["id"])
	if ["garden", "sky", "candy"].has(tid):
		tree_kind = "round"
	elif tid == "toy":
		tree_kind = "cone"
	elif ["spooky", "thunder", "ember", "dragon"].has(tid):
		tree_kind = "bare"
	print("ISLAND trees are ", tree_kind)
	for k in range(3):
		var trunk_h: float = 4.3 + float(k) * 1.0
		# A trunk that leans and curves, in ringed segments
		var trunk: Array = []
		var at: Transform3D = Transform3D.IDENTITY
		var seg: float = trunk_h / 7.0
		for i in range(7):
			var lean: float = 5.5 - float(i) * 0.6 + float(k)
			if tree_kind != "palm":
				lean = 1.2 if tree_kind == "bare" else 0.4
			at = at * U.xf(Vector3.ZERO, Vector3(0, 0, -lean))
			var wide: float = 0.34 - float(i) * 0.022
			var bark: Color = Color(0.56, 0.41, 0.23) if i % 2 == 0 else Color(0.49, 0.35, 0.19)
			if tree_kind == "round":
				wide *= 1.35
				bark = Color(0.45, 0.3, 0.17) if i % 2 == 0 else Color(0.41, 0.27, 0.15)
			elif tree_kind == "bare":
				bark = Color(0.2, 0.16, 0.16) if i % 2 == 0 else Color(0.17, 0.13, 0.14)
			elif tree_kind == "cone":
				bark = Color(0.78, 0.5, 0.25)
			trunk.append([U.cyl_low(wide - 0.03, wide, seg * 1.04, 8), bark, at * U.xf(Vector3(0, seg * 0.5, 0))])
			at = at * U.xf(Vector3(0, seg, 0))
		palm_trunks.append(U.merge(trunk))
		palm_tops.append(at.origin)
		# The crown: drooping fronds in two greens, and a few coconuts
		var crown: Array = []
		if tree_kind == "round":
			# green with clouds of blossom on the garden and sky islands; all sweet pink on Lollipop Lagoon
			var green: Color = leaf if tid == "candy" else Color(0.28, 0.6, 0.24)
			crown.append([U.ball(1.55, 10), green, U.xf(Vector3(0, 0.7, 0), Vector3.ZERO, Vector3(1.0, 0.85, 1.0))])
			for i in range(5):
				var ra: float = TAU * float(i) / 5.0 + float(k)
				crown.append([U.ball(1.05, 9), (leaf.lightened(0.12) if tid != "candy" else leaf.lightened(0.2)) if i % 2 == 0 else green.darkened(0.12), U.xf(Vector3(cos(ra) * 1.15, 0.25 + 0.3 * float(i % 2), sin(ra) * 1.15))])
			crown.append([U.ball(0.9, 9), green.lightened(0.15), U.xf(Vector3(0.3, 1.75, 0.1))])
			palm_crowns.append(U.merge(crown))
			continue
		if tree_kind == "cone":
			for i in range(3):
				crown.append([U.cyl_low(0.0, 1.7 - 0.45 * float(i), 1.6, 10), Color(0.15, 0.62, 0.3).lightened(0.08 * float(i)), U.xf(Vector3(0, 0.3 + 1.0 * float(i), 0))])
			crown.append([U.ball(0.26, 8), Color(1.0, 0.82, 0.15), U.xf(Vector3(0, 3.2, 0)), 0.3])
			for i in range(5):
				var ba: float = TAU * float(i) / 5.0
				crown.append([U.ball(0.25, 8), [Color(0.95, 0.2, 0.2), Color(0.2, 0.45, 0.95), Color(1.0, 0.8, 0.1)][i % 3], U.xf(Vector3(cos(ba) * 1.6, -0.5, sin(ba) * 1.6))])
				crown.append([U.ball(0.2, 8), [Color(1.0, 0.8, 0.1), Color(0.95, 0.2, 0.2), Color(0.2, 0.45, 0.95)][i % 3], U.xf(Vector3(cos(ba + 0.6) * 1.15, 0.5, sin(ba + 0.6) * 1.15))])
			palm_crowns.append(U.merge(crown))
			continue
		if tree_kind == "bare":
			var wood: Color = Color(0.2, 0.16, 0.16)
			for i in range(6):
				var limb: Transform3D = U.xf(Vector3(0, -0.2, 0), Vector3(0, 60.0 * float(i) + float(k) * 20.0, 0)) * U.xf(Vector3.ZERO, Vector3(0, 0, -(38.0 + 14.0 * float(i % 3))))
				var reach: float = 1.5 + 0.3 * float(i % 2)
				crown.append([U.cyl_low(0.04, 0.13, reach, 6), wood, limb * U.xf(Vector3(0, reach * 0.5, 0))])
				var twig: Transform3D = limb * U.xf(Vector3(0, reach * 0.95, 0), Vector3(0, 0, 42.0 if i % 2 == 0 else -40.0))
				crown.append([U.cyl_low(0.02, 0.05, 0.9, 5), wood, twig * U.xf(Vector3(0, 0.45, 0))])
				var twig2: Transform3D = limb * U.xf(Vector3(0, reach * 0.55, 0), Vector3(50, 0, 30))
				crown.append([U.cyl_low(0.02, 0.045, 0.7, 5), wood, twig2 * U.xf(Vector3(0, 0.35, 0))])
				if tid == "spooky" and i % 2 == 0:
					for leafy in range(3):
						crown.append([U.ball(0.3, 6), leaf if leafy != 1 else leaf.darkened(0.2), twig * U.xf(Vector3(0.22 * float(leafy - 1), 0.75 + 0.12 * float(leafy), 0.1 * float(leafy % 2)), Vector3(25.0 * float(leafy - 1), 0, 30.0 * float(leafy)), Vector3(1.0, 0.3, 0.7))])  # the last autumn leaves
			crown.append([U.ball(0.2, 7), wood, U.xf(Vector3(0, -0.1, 0))])
			palm_crowns.append(U.merge(crown))
			continue
		for i in range(9):
			var yaw: float = 40.0 * float(i) + float(k) * 13.0
			var cur: Transform3D = U.xf(Vector3.ZERO, Vector3(0, yaw, 0))
			var tone: Color = leaf if i % 2 == 0 else leaf.lightened(0.14)
			var pitch: Array = [-24.0, 16.0, 24.0, 26.0]
			if i % 3 == 1:
				pitch = [-38.0, 14.0, 20.0, 22.0]
			for j in range(4):
				cur = cur * U.xf(Vector3.ZERO, Vector3(pitch[j], 0, 0))
				var piece: float = 0.82 - float(j) * 0.06
				var width: float = 0.62 - float(j) * 0.15
				crown.append([U.box(Vector3(width, 0.06, piece + 0.08)), tone, cur * U.xf(Vector3(0, 0, piece * 0.5))])
				cur = cur * U.xf(Vector3(0, 0, piece))
		for c in [Vector3(0.24, -0.22, 0.1), Vector3(-0.2, -0.26, 0.16), Vector3(0.0, -0.24, -0.26)]:
			crown.append([U.ball(0.2, 8), Color(0.38, 0.25, 0.12), U.xf(c)])
		crown.append([U.ball(0.3, 8), leaf.darkened(0.15), U.xf(Vector3(0, 0.05, 0))])
		palm_crowns.append(U.merge(crown))


func _palm(pos: Vector3) -> void:
	var pick: int = rng.randi_range(0, 2)
	var turn: float = rng.randf_range(0.0, 360.0)
	if def["id"] == "frost":
		var pine: MeshInstance3D = U.baked(self, pine_meshes[pick], pos, Vector3(0, turn, 0))
		pine.visibility_range_begin = 3.2
		veils.append([pine, null, pos])
		var pine_h: float = 4.2 + float(pick) * 1.1
		var pshape: CylinderShape3D = CylinderShape3D.new()
		pshape.radius = 0.5
		pshape.height = pine_h
		U.solid(self, pshape, pos + Vector3(0, pine_h * 0.5, 0))
		return
	var trunk_h: float = 4.3 + float(pick) * 1.0
	var trunk: MeshInstance3D = U.baked(self, palm_trunks[pick], pos, Vector3(0, turn, 0))
	trunk.visibility_range_begin = 3.2  # hides when the camera is right against it
	var top: Vector3 = palm_tops[pick]
	var crown: MeshInstance3D = U.baked(self, palm_crowns[pick], pos + top.rotated(Vector3.UP, deg_to_rad(turn)), Vector3(0, turn, 0))
	crown.visibility_range_begin = 3.0
	crowns.append([crown, deg_to_rad(turn), rng.randf_range(0.0, 6.0)])
	veils.append([trunk, crown, pos + top.rotated(Vector3.UP, deg_to_rad(turn)) * 0.5])
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = 0.3
	shape.height = trunk_h
	U.solid(self, shape, pos + Vector3(0, trunk_h * 0.5, 0))


var _rock_peaks: Dictionary = {}
func _rock(pos: Vector3, size: float) -> void:
	var which: int = rng.randi_range(0, 3)
	var shade: float = rng.randf_range(0.0, 0.18)
	var yaw: float = rng.randf_range(0.0, 360.0)
	var rock: MeshInstance3D = U.mesh(self, rock_meshes[which], (Color(0.27, 0.23, 0.24) if ["ember", "thunder", "dragon"].has(str(def["id"])) else (Color(0.36, 0.32, 0.42) if def["id"] == "spooky" else Color(0.56, 0.55, 0.57))).darkened(shade), pos + Vector3(0, size * 0.3, 0), Vector3(0, yaw, 0))
	rock.scale = Vector3(size, size * 0.8, size)
	if def["id"] == "toy":
		# Toybox Island: giant toy blocks instead of boulders
		var paints: Array = [Color(0.92, 0.2, 0.18), Color(0.16, 0.45, 0.92), Color(1.0, 0.78, 0.1), Color(0.2, 0.7, 0.3)]
		var paint: Color = paints[which]
		var side: float = 1.5 * size
		rock.mesh = U.box(Vector3(side, side, side))
		rock.scale = Vector3.ONE
		rock.position = pos + Vector3(0, side * 0.5, 0)
		rock.material_override = U.mat(paint)
		for face in range(4):
			var turn: Transform3D = U.xf(Vector3.ZERO, Vector3(0, 90.0 * float(face), 0))
			var plate: MeshInstance3D = U.mesh(rock, U.box(Vector3(side * 0.66, side * 0.66, 0.04)), paint.lightened(0.5), Vector3.ZERO)
			plate.transform = turn * U.xf(Vector3(0, 0, side * 0.5))
			var dot: MeshInstance3D = U.mesh(rock, U.cyl_low(side * 0.16, side * 0.16, 0.05, 14), paints[(which + 1 + face % 3) % 4], Vector3.ZERO)
			dot.transform = turn * U.xf(Vector3(0, 0, side * 0.5 + 0.02), Vector3(90, 0, 0))
		var lid: MeshInstance3D = U.mesh(rock, U.box(Vector3(side * 0.66, 0.04, side * 0.66)), paint.lightened(0.5), Vector3(0, side * 0.5, 0))
		lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if size > 1.15:
			var small: float = side * 0.55
			var upper: MeshInstance3D = U.mesh(rock, U.box(Vector3(small, small, small)), paints[(which + 2) % 4], Vector3(side * 0.08, side * 0.5 + small * 0.5 + 0.03, -side * 0.05), Vector3(0, 28, 0))
			U.mesh(upper, U.box(Vector3(small * 0.66, 0.04, small * 0.66)), paints[(which + 2) % 4].lightened(0.5), Vector3(0, small * 0.5, 0))
	if not _rock_peaks.has(which):
		_rock_peaks[which] = U.rock_cap(rock_meshes[which])
	var skin: Transform3D = U.xf(pos + Vector3(0, size * 0.3, 0), Vector3(0, yaw, 0)) * U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(size, size * 0.8, size))
	var rid: String = str(def["id"])
	if rid == "frost":
		decor.append([_rock_peaks[which], Color(0.84, 0.9, 1.0), skin])  # a cap of snow that follows the rock
	if ["cove", "jungle", "garden", "marsh", "sky", "shoals"].has(rid) and size > 0.7:
		# moss over the top (no dice here: nothing else may move)
		var moss: Color = Color(0.2, 0.44, 0.4) if rid == "marsh" else Color(0.33, 0.56, 0.2)
		decor.append([_rock_peaks[which], moss, skin])
		if rid == "garden" or rid == "sky":
			var blooms: Array = [Color(1.0, 0.5, 0.7), Color(1.0, 0.85, 0.25), Color(1.0, 1.0, 1.0)]
			var faces: PackedVector3Array = _rock_peaks[which].get_faces()
			for k in range(5):
				var at: Vector3 = skin * faces[(k * 7 + int(absf(pos.x) * 3.0)) % faces.size()]
				if at.y - pos.y > size * 0.8:
					decor.append([U.ball(0.09, 6), blooms[k % 3], U.xf(at - Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1.0, 0.6, 1.0)), 0.15])
	# A couple of small stones at its foot
	for k in range(2):
		var a: float = rng.randf_range(0.0, TAU)
		var small: float = size * rng.randf_range(0.22, 0.38)
		decor.append([rock_meshes[k], Color(0.22, 0.19, 0.2) if ["ember", "thunder", "dragon"].has(str(def["id"])) else ([Color(0.92, 0.2, 0.18), Color(0.16, 0.45, 0.92), Color(1.0, 0.78, 0.1)][(which + k) % 3] if def["id"] == "toy" else (Color(0.3, 0.27, 0.34) if def["id"] == "spooky" else Color(0.5, 0.5, 0.53))), U.xf(pos + Vector3(cos(a) * size * 1.05, small * 0.3, sin(a) * size * 1.05), Vector3(0, a * 57.0, 0), Vector3(small, small * 0.75, small))])
	# A straight-sided shape, so Max slides around rocks instead of getting perched on top
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = size * 0.9
	shape.height = 3.0
	U.solid(self, shape, pos + Vector3(0, 1.5, 0))


var _scallops: Dictionary = {}
func _scallop(tone: Color, glow: float, soft: float = 0.45) -> ArrayMesh:
	var key: String = tone.to_html() + str(soft)
	if _scallops.has(key):
		return _scallops[key]
	var pale: Color = tone.lightened(soft if tone.b > 0.3 else minf(soft, 0.22))  # gold stays gold: at 0.45 it washed out to white
	var parts: Array = [[U.ball(0.085, 6), Color(1.0, 0.96, 0.97), U.xf(Vector3(0, 0.02, 0)), 0.3],
		[U.ball(1.0, 10), tone, U.xf(Vector3(0, 0.13, 0.012), Vector3.ZERO, Vector3(0.2, 0.16, 0.035)), glow]]  # the back of the shell
	for k in range(-3, 4):
		var lean: float = float(k) * 16.0  # close together: the ridges join into one fan with a scalloped edge
		var out: Vector3 = Vector3(sin(deg_to_rad(lean)), cos(deg_to_rad(lean)), 0.0)
		var reach: float = 0.27 - 0.012 * absf(float(k))
		parts.append([U.ball(1.0, 10), tone if k % 2 == 0 else pale, U.xf(out * reach * 0.82) * U.xf(Vector3.ZERO, Vector3(0, 0, -lean)) * U.xf(Vector3.ZERO, Vector3.ZERO, Vector3(0.075, reach, 0.06)), glow])
	var m: ArrayMesh = U.merge(parts)
	_scallops[key] = m
	return m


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
	if main._arg("--goldshell") and spots.size() > 10:
		spots[10] = Vector3(4.5, 0, z0 - 1.5)  # test hook: the first golden shell lies beside the landing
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
		# a scallop shell: a fan of ridges tipped back so it shows from above (golden ones are bigger and glow)
		var golden_shell: bool = i % 11 == 10
		var m: MeshInstance3D = U.baked(shell, _scallop(Color(1.0, 0.7, 0.06) if golden_shell else shell_color, 0.55 if golden_shell else 0.5))
		m.rotation_degrees = Vector3(-28, 0, 0)
		m.position = Vector3(0, 0.0 if golden_shell else -0.12, 0)
		m.scale = Vector3.ONE * (1.4 if golden_shell else 0.9)
		if golden_shell:
			U.twinkle(shell, Vector3(0, 0.35, 0), Color(1.0, 0.9, 0.5))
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
