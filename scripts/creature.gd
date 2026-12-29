extends CharacterBody3D
# Island creatures. Snapper Crabs are awake by day and sleep at night.
# Gloomspikes sleep by day and hunt at night.

const U = preload("res://scripts/util.gd")
const GRAVITY = 22.0

var main
var kind: String = "crab"
var home: Vector3 = Vector3.ZERO

var hp: int = 4
var speed: float = 5.5
var damage: int = 1
var hit_range: float = 1.6
var stop_range: float = 1.2
var alive: bool = true
var stun_timer: float = 0.0
var full_hp: int = 0
var burst_told: bool = false
var gave_snacks: bool = false
var chasing_max: bool = false
var alert_timer: float = 0.0
var boss_guard: float = 0.0
var spark_at: float = -9.0
var flash_left: float = 0.0
var flash_parts: Array = []
static var flash_mat: StandardMaterial3D
static var flash_logged: bool = false
static var spark_mesh: SphereMesh
static var spark_mat: StandardMaterial3D
static var spark_logged: bool = false
static var spark_count: int = 0
static var bonk_at: float = -9.0
var attack_timer: float = 0.0
var rest_timer: float = 0.0  # stands still after biting Max
var wander_timer: float = 0.0
var wander_target: Vector3 = Vector3.ZERO
var anim_time: float = 0.0
var last_attacker = null
var model: Node3D
var big: float = 1.0  # resting model scale
var wind: float = 0.0  # the Tin Titan runs down every so often and has to stop
var wound_down: bool = false
var flights: int = 0
var stomps: int = 0  # Old Thunderjaw stomps now and then
var aloft: bool = false  # the Bumble Queen buzzes up out of reach now and then
var zlabel: Label3D
static var mark_logged: bool = false
var parts: Array = []  # model pieces, baked into one mesh so a creature is one draw


func _ready() -> void:
	add_to_group("targetable")
	collision_layer = 8
	collision_mask = 1
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = 0.55
	cs.shape = shape
	cs.position.y = 0.55
	add_child(cs)
	model = Node3D.new()
	add_child(model)
	if kind == "crab":
		hp = 4
		speed = 5.5
		_build_crab()
	elif kind == "thorn":
		hp = 9
		speed = 4.2
		_build_thorn()
	elif kind == "ember":
		hp = 5
		speed = 8.2
		_build_ember()
	elif kind == "goldbug":
		hp = 1
		speed = 8.8
		_build_crab(Color(1.0, 0.8, 0.1))
		big = 0.9
		var glow: OmniLight3D = OmniLight3D.new()
		glow.light_color = Color(1.0, 0.8, 0.2)
		glow.light_energy = 1.5
		glow.omni_range = 5.0
		glow.position.y = 1.0
		add_child(glow)
		U.mesh(model, U.sphere(0.22), Color(1.0, 0.9, 0.3), Vector3(0, 1.5, 0), Vector3.ZERO, 3.0)
	elif kind == "boss":
		hp = 40
		speed = 5.0
		damage = 2
		hit_range = 3.4
		stop_range = 2.6
		_build_crab()
		big = 2.6
		model.scale = Vector3(2.6, 2.6, 2.6)
	elif kind == "frost":
		hp = 6
		speed = 7.0
		_build_frost()
	elif kind == "alpha":
		hp = 32
		speed = 6.0
		damage = 2
		hit_range = 2.8
		stop_range = 2.1
		_build_frost()
		big = 1.9
		model.scale = Vector3(1.9, 1.9, 1.9)
	elif kind == "storm":
		hp = 8
		speed = 6.0
		_build_crab(Color(0.5, 0.3, 0.8))
		U.mesh(model, U.cyl(0.0, 0.14, 0.7), Color(1.0, 0.95, 0.3), Vector3(0, 1.2, 0.1), Vector3.ZERO, 2.0)
	elif kind == "stormking":
		hp = 50
		speed = 5.5
		damage = 2
		hit_range = 3.0
		stop_range = 2.3
		_build_crab(Color(0.35, 0.2, 0.7))
		U.mesh(model, U.cyl(0.0, 0.14, 0.7), Color(1.0, 0.95, 0.3), Vector3(0, 1.2, 0.1), Vector3.ZERO, 2.0)
		U.mesh(model, U.cyl(0.0, 0.1, 0.5), Color(1.0, 0.95, 0.3), Vector3(-0.4, 1.05, 0.1), Vector3(0, 0, 25), 2.0)
		U.mesh(model, U.cyl(0.0, 0.1, 0.5), Color(1.0, 0.95, 0.3), Vector3(0.4, 1.05, 0.1), Vector3(0, 0, -25), 2.0)
		big = 2.2
		model.scale = Vector3(2.2, 2.2, 2.2)
	elif kind == "drake":
		# The Lava Drake of Dragonspine Isle: a small dragon with a hot temper
		hp = 125
		speed = 6.5
		damage = 2
		hit_range = 3.2
		stop_range = 2.4
		_build_drake()
		big = 2.6
		model.scale = Vector3(2.6, 2.6, 2.6)
		var heat: OmniLight3D = OmniLight3D.new()
		heat.light_color = Color(1.0, 0.45, 0.15)
		heat.light_energy = 2.5
		heat.omni_range = 10.0
		heat.position.y = 2.5
		add_child(heat)
	elif kind == "queen":
		# The Bumble Queen of the Giant's Garden: a huge striped bee with a crown
		hp = 85
		speed = 6.0
		damage = 2
		hit_range = 3.0
		stop_range = 2.3
		_build_bee()
		big = 2.4
		model.scale = Vector3(2.4, 2.4, 2.4)
	elif kind == "gumcub":
		# Gummy Cubs: little jelly bears that tumble out of the Gummy King half way through the fight
		hp = 4
		speed = 5.0
		damage = 1
		_build_gummy()
		big = 0.6
		model.scale = Vector3(0.6, 0.6, 0.6)
	elif kind == "gummy":
		# The Gummy King of Lollipop Lagoon: a huge wobbly jelly bear with a crown
		hp = 112
		speed = 5.5
		damage = 2
		hit_range = 3.0
		stop_range = 2.3
		_build_gummy()
		big = 2.3
		model.scale = Vector3(2.3, 2.3, 2.3)
	elif kind == "tinbot":
		# The Tin Titan of Toybox Island: a giant wind-up toy robot
		hp = 118
		speed = 6.2
		damage = 2
		hit_range = 3.1
		stop_range = 2.4
		_build_tinbot()
		big = 2.5
		model.scale = Vector3(2.5, 2.5, 2.5)
	elif kind == "sprout":
		# Pumpkin Sprouts: little hopping pumpkins that roll out of the Pumpkin King half way through the fight
		hp = 4
		speed = 5.0
		damage = 1
		_build_pumpking()
		big = 0.55
		model.scale = Vector3(0.55, 0.55, 0.55)
	elif kind == "pumpking":
		# The Pumpkin King of Pumpkin Hollow: a huge grinning lantern on stubby legs, with a crown of vines
		hp = 115
		speed = 5.6
		damage = 2
		hit_range = 3.0
		stop_range = 2.3
		_build_pumpking()
		big = 2.4
		model.scale = Vector3(2.4, 2.4, 2.4)
	elif kind == "rex":
		# Old Thunderjaw of the Fossil Dunes: the last great thunder lizard, guarding the giant skull
		hp = 125
		speed = 6.4
		damage = 2
		hit_range = 3.2
		stop_range = 2.5
		_build_rex()
		big = 2.4
		model.scale = Vector3(2.4, 2.4, 2.4)
	elif kind == "starboss":
		# The Star Guardian of Starfall Atoll: a giant golden wisp
		hp = 90
		speed = 6.5
		damage = 2
		hit_range = 3.2
		stop_range = 2.4
		var star_gold: Color = Color(1.0, 0.85, 0.25)
		U.mesh(model, U.sphere(0.45), star_gold, Vector3(0, 1.0, 0), Vector3.ZERO, 2.5)
		U.mesh(model, U.cyl(0.0, 0.28, 0.8), star_gold, Vector3(0, 0.4, 0), Vector3(180, 0, 0), 1.5)
		for spike in range(5):
			var sa: float = TAU * float(spike) / 5.0
			U.mesh(model, U.cyl(0.0, 0.1, 0.5), Color(1.0, 1.0, 0.7), Vector3(cos(sa) * 0.55, 1.0 + sin(sa) * 0.55, 0), Vector3(0, 0, rad_to_deg(sa) - 90.0), 3.0)
		_eyes(Vector3(0, 1.08, -0.38), 0.16, 0.09, Color.WHITE, 0.0, 1.0)
		U.mesh(model, U.sphere(0.25), Color(1.0, 1.0, 0.85), Vector3(0, 1.0, 0.05), Vector3.ZERO, 4.0)
		for spike in range(5):
			var sb: float = TAU * (float(spike) + 0.5) / 5.0
			U.mesh(model, U.cyl(0.0, 0.06, 0.3), star_gold, Vector3(cos(sb) * 0.5, 1.0 + sin(sb) * 0.5, 0.08), Vector3(0, 0, rad_to_deg(sb) - 90.0), 2.0)
		big = 3.4
		model.scale = Vector3(3.4, 3.4, 3.4)
		var aura: OmniLight3D = OmniLight3D.new()
		aura.light_color = star_gold
		aura.light_energy = 3.0
		aura.omni_range = 12.0
		aura.position.y = 3.0
		add_child(aura)
	elif kind == "wisp":
		hp = 3
		speed = 9.0
		U.mesh(model, U.sphere(0.4), Color(0.4, 1.0, 0.9), Vector3(0, 1.0, 0), Vector3.ZERO, 2.5)
		U.mesh(model, U.cyl(0.0, 0.25, 0.7), Color(0.4, 1.0, 0.9), Vector3(0, 0.45, 0), Vector3(180, 0, 0), 1.5)
		_eyes(Vector3(0, 1.06, -0.34), 0.14, 0.08, Color.WHITE, 0.0, 0.0)
		U.mesh(model, U.sphere(0.2), Color(0.85, 1.0, 1.0), Vector3(0, 1.0, 0.05), Vector3.ZERO, 3.5)
		for side in [-1.0, 1.0]:
			U.mesh(model, U.cyl(0.0, 0.1, 0.34), Color(0.4, 1.0, 0.9), Vector3(0.42 * side, 0.95, 0), Vector3(0, 0, -75.0 * side), 2.0)
		big = 1.5
		model.scale = Vector3(1.5, 1.5, 1.5)
	else:
		hp = 6
		speed = 7.5
		_build_gloom()
	if parts.size() > 0:
		U.baked(model, U.merge(parts))
		parts = []
	full_hp = hp
	zlabel = U.label3d(self, "z z z", Vector3(0, 1.7, 0), 72, Color(0.8, 0.9, 1.0))
	zlabel.visible = false
	wander_target = home


# Puts the label over the creature's head back to its everyday look after a red !
func _calm_label() -> void:
	zlabel.text = "z z z"
	zlabel.modulate = Color(0.8, 0.9, 1.0)
	zlabel.font_size = 72
	zlabel.position.y = 1.7
	zlabel.no_depth_test = false


# One part of a creature model: mesh, colour, place, turn (degrees), stretch, glow.
func _p(m: Mesh, color: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, stretch: Vector3 = Vector3.ONE, glow: float = 0.0) -> void:
	parts.append([m, color, U.xf(pos, rot, stretch), glow])


# A pair of eyes looking forward (-Z). mood 1 = angry brows, 0 = none.
func _eyes(center: Vector3, gap: float, r: float, iris: Color, glow: float = 0.0, mood: float = 1.0) -> void:
	for side in [-1.0, 1.0]:
		var at: Vector3 = center + Vector3(gap * side, 0, 0)
		_p(U.sphere(r), Color(1.0, 1.0, 0.96) if glow == 0.0 else iris, at, Vector3.ZERO, Vector3.ONE, glow)
		_p(U.sphere(r * 0.55), Color(0.06, 0.05, 0.08), at + Vector3(-side * r * 0.12, -r * 0.05, -r * 0.62))
		_p(U.sphere(r * 0.2), Color.WHITE, at + Vector3(side * r * 0.2, r * 0.3, -r * 0.95), Vector3.ZERO, Vector3.ONE, 1.0)
		if mood > 0.0:
			_p(U.box(Vector3(r * 2.2, r * 0.45, r * 0.6)), Color(0.1, 0.08, 0.12), at + Vector3(0, r * 0.95, -r * 0.55), Vector3(0, 0, 22.0 * side))


func _build_frost() -> void:
	var fur: Color = Color(0.36, 0.52, 0.82)  # blue-grey so it shows against snow
	var pale: Color = Color(0.82, 0.9, 1.0)
	var dark: Color = Color(0.14, 0.2, 0.38)
	var ice: Color = Color(0.6, 0.9, 1.0)
	_p(U.sphere(0.5), fur, Vector3(0, 0.78, 0.05), Vector3.ZERO, Vector3(0.85, 0.78, 1.5))
	_p(U.sphere(0.45), fur, Vector3(0, 0.86, -0.45), Vector3.ZERO, Vector3(0.95, 0.95, 0.9))
	_p(U.sphere(0.36), pale, Vector3(0, 0.66, -0.5), Vector3.ZERO, Vector3(0.9, 0.8, 0.9))
	_p(U.sphere(0.36), fur, Vector3(0, 1.12, -0.9), Vector3.ZERO, Vector3(1.0, 0.92, 1.0))
	_p(U.sphere(0.2), pale, Vector3(0, 1.0, -1.2), Vector3.ZERO, Vector3(0.95, 0.75, 1.3))
	_p(U.sphere(0.08), dark, Vector3(0, 1.06, -1.45))
	_p(U.box(Vector3(0.26, 0.05, 0.3)), dark, Vector3(0, 0.9, -1.25))
	for side in [-1.0, 1.0]:
		_p(U.cyl_low(0.0, 0.13, 0.36, 5), fur, Vector3(0.2 * side, 1.5, -0.84), Vector3(10, 0, -14.0 * side))
		_p(U.cyl_low(0.0, 0.07, 0.22, 5), Color(0.95, 0.7, 0.8), Vector3(0.2 * side, 1.46, -0.89), Vector3(10, 0, -14.0 * side))
		_p(U.cyl_low(0.0, 0.035, 0.14, 5), Color.WHITE, Vector3(0.09 * side, 0.9, -1.36), Vector3(180, 0, 0))
		for z in [-0.42, 0.5]:
			_p(U.cyl_low(0.1, 0.085, 0.52, 7), fur, Vector3(0.26 * side, 0.3, z))
			_p(U.sphere(0.12), dark, Vector3(0.26 * side, 0.08, z - 0.05), Vector3.ZERO, Vector3(1.0, 0.65, 1.3))
	_eyes(Vector3(0, 1.2, -1.14), 0.16, 0.085, Color(1.0, 0.9, 0.2), 2.5)
	_p(U.sphere(0.2), fur, Vector3(0, 1.0, 0.85), Vector3(-40, 0, 0), Vector3(0.8, 0.8, 2.0))
	_p(U.sphere(0.13), pale, Vector3(0, 1.22, 1.12), Vector3(-40, 0, 0), Vector3(0.8, 0.8, 1.4))
	for z in [-0.45, -0.1, 0.25, 0.55]:
		_p(U.cyl_low(0.0, 0.1, 0.42 - absf(z) * 0.2, 5), ice, Vector3(0, 1.28 - absf(z) * 0.12, z), Vector3(18, 0, 0), Vector3.ONE, 1.0)


func _build_crab(red: Color = Color(0.9, 0.25, 0.15)) -> void:
	var deep: Color = red.darkened(0.3)
	var belly: Color = red.lerp(Color(1.0, 0.92, 0.75), 0.6)
	_p(U.sphere(0.6), red, Vector3(0, 0.52, 0), Vector3.ZERO, Vector3(1.3, 0.62, 1.0))
	_p(U.sphere(0.55), belly, Vector3(0, 0.42, -0.02), Vector3.ZERO, Vector3(1.2, 0.45, 0.95))
	for spot in [Vector3(-0.3, 0.83, 0.15), Vector3(0.28, 0.84, 0.2), Vector3(0.0, 0.88, 0.0), Vector3(-0.5, 0.74, -0.05), Vector3(0.5, 0.74, 0.0)]:
		_p(U.sphere(0.1), deep, spot, Vector3.ZERO, Vector3(1.0, 0.35, 1.0))
	for side in [-1.0, 1.0]:
		# eye on a stalk
		_p(U.cyl_low(0.04, 0.05, 0.3, 6), red, Vector3(0.22 * side, 0.88, -0.36))
		# claw: arm, then a pincer with two fingers
		_p(U.cyl_low(0.09, 0.11, 0.5, 7), red, Vector3(0.74 * side, 0.52, -0.38), Vector3(70, -35.0 * side, 0))
		_p(U.sphere(0.24), red, Vector3(0.9 * side, 0.6, -0.66), Vector3.ZERO, Vector3(0.9, 0.8, 1.2))
		_p(U.cyl_low(0.0, 0.12, 0.4, 6), deep, Vector3(0.96 * side, 0.7, -0.95), Vector3(-80, 0, 0), Vector3(1.0, 1.0, 0.7))
		_p(U.cyl_low(0.0, 0.09, 0.32, 6), deep, Vector3(0.84 * side, 0.52, -0.92), Vector3(-95, 0, 0), Vector3(1.0, 1.0, 0.7))
		# three jointed legs a side
		for z in [-0.12, 0.14, 0.4]:
			_p(U.cyl_low(0.045, 0.055, 0.38, 6), red, Vector3((0.78 + 0.02) * side, 0.42, z), Vector3(0, 0, 60.0 * side))
			_p(U.cyl_low(0.02, 0.045, 0.4, 6), deep, Vector3(1.0 * side, 0.2, z), Vector3(0, 0, -18.0 * side))
	_eyes(Vector3(0, 1.06, -0.36), 0.22, 0.11, Color.WHITE, 0.0, 1.0)
	_p(U.box(Vector3(0.22, 0.04, 0.05)), Color(0.2, 0.05, 0.05), Vector3(0, 0.5, -0.6))


func _build_drake() -> void:
	var red: Color = Color(0.78, 0.16, 0.1)
	var belly: Color = Color(1.0, 0.72, 0.25)
	var dark: Color = Color(0.3, 0.07, 0.07)
	# Body, belly, neck and head (facing -z)
	_p(U.sphere(0.55), red, Vector3(0, 0.75, 0.15), Vector3.ZERO, Vector3(1.0, 0.9, 1.4))
	_p(U.sphere(0.45), belly, Vector3(0, 0.6, 0.1), Vector3.ZERO, Vector3(0.85, 0.7, 1.25))
	_p(U.sphere(0.3), red, Vector3(0, 1.05, -0.5), Vector3.ZERO, Vector3(0.9, 1.2, 0.9))
	_p(U.sphere(0.34), red, Vector3(0, 1.35, -0.8), Vector3.ZERO, Vector3(0.95, 0.85, 1.2))
	_p(U.sphere(0.22), red, Vector3(0, 1.27, -1.12), Vector3.ZERO, Vector3(0.9, 0.7, 1.1))
	_eyes(Vector3(0, 1.45, -1.02), 0.16, 0.09, Color(1.0, 0.85, 0.1), 2.0, 1.0)
	for side in [-1.0, 1.0]:
		# nostril glow, horns, wings, legs
		_p(U.sphere(0.04), Color(1.0, 0.6, 0.1), Vector3(0.07 * side, 1.3, -1.33), Vector3.ZERO, Vector3.ONE, 3.0)
		_p(U.cyl_low(0.0, 0.07, 0.4, 6), Color(0.95, 0.9, 0.75), Vector3(0.17 * side, 1.68, -0.62), Vector3(-35, 0, -12.0 * side))
		_p(U.box(Vector3(0.9, 0.05, 0.6)), dark, Vector3(0.75 * side, 1.35, 0.2), Vector3(0, 0, 32.0 * side))
		_p(U.box(Vector3(0.6, 0.05, 0.45)), red, Vector3(1.35 * side, 1.62, 0.3), Vector3(0, 0, 8.0 * side))
		for leg in [-0.25, 0.5]:
			_p(U.cyl_low(0.1, 0.13, 0.5, 6), red, Vector3(0.38 * side, 0.26, float(leg)))
			_p(U.sphere(0.14), dark, Vector3(0.38 * side, 0.06, float(leg) - 0.06), Vector3.ZERO, Vector3(1.0, 0.5, 1.4))
	# Tail, getting thinner, and a row of back spikes
	for k in range(5):
		var f: float = float(k)
		_p(U.sphere(0.3 - f * 0.045), red, Vector3(0, 0.62 - f * 0.07, 0.85 + f * 0.32))
	_p(U.cyl_low(0.0, 0.12, 0.35, 5), belly, Vector3(0, 0.3, 2.35), Vector3(90, 0, 0), Vector3.ONE, 1.0)
	for k in range(6):
		var z: float = -0.45 + float(k) * 0.3
		_p(U.cyl_low(0.0, 0.07, 0.24, 5), belly, Vector3(0, 1.28 - absf(z) * 0.25, z + 0.1))


func _build_tinbot() -> void:
	var tin: Color = Color(0.55, 0.68, 0.78)
	var dark: Color = Color(0.25, 0.3, 0.38)
	var red: Color = Color(0.9, 0.2, 0.2)
	var gold: Color = Color(1.0, 0.82, 0.25)
	# Boxy body and head, facing -z
	_p(U.box(Vector3(0.8, 0.75, 0.55)), tin, Vector3(0, 0.82, 0))
	_p(U.box(Vector3(0.5, 0.36, 0.06)), dark, Vector3(0, 0.86, -0.28))
	_p(U.sphere(0.07), red, Vector3(-0.13, 0.9, -0.31), Vector3.ZERO, Vector3.ONE, 1.5)
	_p(U.sphere(0.07), gold, Vector3(0.0, 0.9, -0.31), Vector3.ZERO, Vector3.ONE, 1.5)
	_p(U.sphere(0.07), Color(0.3, 0.9, 0.4), Vector3(0.13, 0.9, -0.31), Vector3.ZERO, Vector3.ONE, 1.5)
	_p(U.cyl_low(0.1, 0.1, 0.1, 8), dark, Vector3(0, 1.24, 0))
	_p(U.box(Vector3(0.6, 0.48, 0.5)), tin, Vector3(0, 1.52, 0))
	_p(U.box(Vector3(0.36, 0.07, 0.05)), dark, Vector3(0, 1.38, -0.26))
	_eyes(Vector3(0, 1.58, -0.26), 0.14, 0.09, Color(1.0, 0.9, 0.2), 2.0, 1.0)
	_p(U.cyl_low(0.02, 0.02, 0.26, 5), dark, Vector3(0, 1.88, 0))
	_p(U.sphere(0.07), red, Vector3(0, 2.03, 0), Vector3.ZERO, Vector3.ONE, 2.0)
	for side in [-1.0, 1.0]:
		_p(U.sphere(0.09), dark, Vector3(0.33 * side, 1.52, 0), Vector3.ZERO, Vector3(0.6, 1.0, 1.0))
		_p(U.cyl_low(0.1, 0.1, 0.62, 8), dark, Vector3(0.52 * side, 0.82, -0.04), Vector3(12, 0, 0))
		_p(U.sphere(0.17), red, Vector3(0.52 * side, 0.48, -0.12))
		_p(U.cyl_low(0.12, 0.12, 0.42, 8), dark, Vector3(0.22 * side, 0.26, 0))
		_p(U.box(Vector3(0.3, 0.12, 0.44)), tin, Vector3(0.22 * side, 0.06, -0.05))
	# The wind-up key in its back
	_p(U.cyl_low(0.04, 0.04, 0.3, 6), gold, Vector3(0, 0.95, 0.42), Vector3(90, 0, 0), Vector3.ONE, 0.4)
	_p(U.cyl_low(0.2, 0.2, 0.05, 12), gold, Vector3(-0.17, 0.95, 0.58), Vector3(90, 0, 0), Vector3.ONE, 0.4)
	_p(U.cyl_low(0.2, 0.2, 0.05, 12), gold, Vector3(0.17, 0.95, 0.58), Vector3(90, 0, 0), Vector3.ONE, 0.4)


# A ring of dust races out over the ground from Old Thunderjaw's foot.
func _stomp_ring() -> void:
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 1.0
	torus.rings = 28
	torus.ring_segments = 6
	ring.mesh = torus
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.88, 0.66, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(ring)
	ring.global_position = global_position + Vector3(0, 0.25, 0)
	ring.scale = Vector3(1.0, 0.5, 1.0)
	var tw: Tween = ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(12.0, 0.5, 12.0), 0.55)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.55)
	tw.chain().tween_callback(ring.queue_free)


func _build_rex() -> void:
	var hide: Color = Color(0.36, 0.56, 0.24)
	var belly: Color = Color(0.86, 0.8, 0.5)
	var dark: Color = Color(0.2, 0.34, 0.16)
	var tooth: Color = Color(1.0, 0.98, 0.9)
	# Upright body on two big legs, heavy tail behind (toward +z), big head in front (toward -z)
	_p(U.sphere(0.5), hide, Vector3(0, 0.95, 0.05), Vector3(-25, 0, 0), Vector3(0.9, 1.15, 1.25))
	_p(U.sphere(0.4), belly, Vector3(0, 0.88, -0.2), Vector3(-25, 0, 0), Vector3(0.75, 1.05, 0.9))
	_p(U.cyl_low(0.07, 0.32, 1.1, 8), hide, Vector3(0, 0.76, 0.95), Vector3(93, 0, 0))
	# Neck and head with a long jaw
	_p(U.sphere(0.3), hide, Vector3(0, 1.45, -0.35), Vector3.ZERO, Vector3(0.85, 1.1, 0.9))
	_p(U.sphere(0.34), hide, Vector3(0, 1.75, -0.62), Vector3.ZERO, Vector3(0.85, 0.75, 1.25))
	_p(U.sphere(0.24), hide, Vector3(0, 1.72, -1.0), Vector3.ZERO, Vector3(0.85, 0.6, 1.1))
	_p(U.sphere(0.24), belly, Vector3(0, 1.52, -0.88), Vector3(12, 0, 0), Vector3(0.78, 0.4, 1.3))
	_eyes(Vector3(0, 1.9, -0.72), 0.2, 0.085, Color(1.0, 0.75, 0.1), 0.0, 1.0)
	for side in [-1.0, 1.0]:
		# angry brow ridges, nostrils, teeth
		_p(U.sphere(0.09), dark, Vector3(0.2 * side, 1.97, -0.74), Vector3(0, 0, 28.0 * side), Vector3(1.3, 0.3, 0.9))
		_p(U.sphere(0.03), dark, Vector3(0.08 * side, 1.8, -1.24))
		for k in range(4):
			_p(U.cyl_low(0.0, 0.035, 0.11, 5), tooth, Vector3(0.11 * side, 1.6, -0.74 - 0.13 * float(k)), Vector3(180, 0, 0))
		# tiny arms, big legs with clawed feet
		_p(U.cyl_low(0.04, 0.06, 0.3, 6), hide, Vector3(0.3 * side, 1.12, -0.45), Vector3(60, 0, 0))
		_p(U.sphere(0.24), hide, Vector3(0.36 * side, 0.62, 0.1), Vector3.ZERO, Vector3(0.75, 1.3, 1.0))
		_p(U.cyl_low(0.1, 0.13, 0.45, 7), hide, Vector3(0.36 * side, 0.26, 0.02))
		_p(U.sphere(0.17), hide, Vector3(0.36 * side, 0.08, -0.12), Vector3.ZERO, Vector3(1.0, 0.5, 1.5))
		for k in range(3):
			_p(U.cyl_low(0.0, 0.035, 0.12, 5), tooth, Vector3(0.36 * side + 0.09 * float(k - 1), 0.05, -0.38), Vector3(-90, 0, 0))
	# A row of dark plates down the back and tail, each sunk a little into the hide
	var plates: Array = [[1.5, -0.08, 0.28], [1.5, 0.18, 0.3], [1.38, 0.42, 0.28], [1.0, 0.7, 0.22], [0.94, 0.95, 0.2], [0.87, 1.2, 0.17]]
	for row in plates:
		var tall: float = row[2]
		_p(U.cyl_low(0.0, tall * 0.5, tall, 4), dark, Vector3(0, row[0] + tall * 0.5 - 0.06, row[1]), Vector3(12, 0, 0), Vector3(0.45, 1.0, 1.0))


func _build_pumpking() -> void:
	var orange: Color = Color(0.96, 0.5, 0.1)
	var dark: Color = Color(0.82, 0.38, 0.06)
	var vine: Color = Color(0.3, 0.5, 0.2)
	var glow: Color = Color(1.0, 0.85, 0.3)
	# a fat ribbed pumpkin for a body: five slices turned round the middle
	for k in range(5):
		_p(U.sphere(0.62), orange if k % 2 == 0 else dark, Vector3(0, 0.82, 0), Vector3(0, float(k) * 36.0, 0), Vector3(1.0, 0.86, 0.66))
	# the carved face looks forward (-z): two slanted eyes, a nose and a wide zigzag grin, all glowing
	for side in [-1.0, 1.0]:
		_p(U.cyl_low(0.0, 0.13, 0.17, 3), glow, Vector3(0.22 * side, 1.0, -0.52), Vector3(0, 0, -18.0 * side), Vector3.ONE, 1.3)
	_p(U.cyl_low(0.0, 0.06, 0.09, 3), glow, Vector3(0, 0.84, -0.6), Vector3.ZERO, Vector3.ONE, 1.3)
	for tooth in range(9):
		var along: float = (float(tooth) - 4.0) * 0.062
		_p(U.sphere(0.05), glow, Vector3(along, 0.6 + absf(along) * 0.32, -0.6 + absf(along) * 0.1), Vector3.ZERO, Vector3(1.0, 1.5 if tooth % 2 == 0 else 0.9, 0.6), 1.3)
	# stubby legs and curly vine arms
	for side in [-1.0, 1.0]:
		_p(U.sphere(0.2), dark, Vector3(0.24 * side, 0.2, -0.02), Vector3.ZERO, Vector3(0.9, 0.95, 1.25))
		_p(U.cyl_low(0.05, 0.07, 0.5, 6), vine, Vector3(0.68 * side, 0.92, -0.05), Vector3(0, 0, -55.0 * side))
		_p(U.sphere(0.1), vine, Vector3(0.9 * side, 1.08, -0.05))
		_p(U.sphere(0.16), vine, Vector3(0.3 * side, 1.36, 0.0), Vector3(0, 0, 25.0 * side), Vector3(1.5, 0.12, 0.9))
	# a thick stalk with a little golden crown round it
	_p(U.cyl_low(0.07, 0.12, 0.3, 7), vine, Vector3(0, 1.46, 0), Vector3(0, 0, 8))
	_p(U.cyl_low(0.2, 0.18, 0.09, 10), Color(1.0, 0.85, 0.3), Vector3(0, 1.38, 0), Vector3.ZERO, Vector3.ONE, 0.5)
	for k in range(5):
		var ca: float = TAU * float(k) / 5.0
		_p(U.cyl_low(0.0, 0.045, 0.13, 5), Color(1.0, 0.85, 0.3), Vector3(cos(ca) * 0.17, 1.48, sin(ca) * 0.17), Vector3.ZERO, Vector3.ONE, 0.5)


func _build_gummy() -> void:
	var jelly: Color = Color(0.95, 0.2, 0.3)
	var shine: Color = Color(1.0, 0.55, 0.6)
	var gold: Color = Color(1.0, 0.85, 0.3)
	# Round belly, head, stubby arms and legs, like a giant jelly sweet
	_p(U.sphere(0.5), jelly, Vector3(0, 0.62, 0), Vector3.ZERO, Vector3(1.0, 1.1, 0.85), 0.25)
	_p(U.sphere(0.3), shine, Vector3(0, 0.6, -0.22), Vector3.ZERO, Vector3(1.0, 1.1, 0.6), 0.25)
	_p(U.sphere(0.36), jelly, Vector3(0, 1.3, -0.05), Vector3.ZERO, Vector3(1.05, 0.95, 0.95), 0.25)
	_p(U.sphere(0.16), shine, Vector3(0, 1.22, -0.33), Vector3.ZERO, Vector3(1.1, 0.8, 0.8), 0.25)
	_p(U.sphere(0.05), Color(0.2, 0.05, 0.08), Vector3(0, 1.26, -0.47))
	_eyes(Vector3(0, 1.4, -0.32), 0.14, 0.085, Color(0.3, 0.1, 0.1), 0.0, 1.0)
	for side in [-1.0, 1.0]:
		_p(U.sphere(0.13), jelly, Vector3(0.27 * side, 1.62, -0.02), Vector3.ZERO, Vector3(1.0, 1.0, 0.6), 0.25)
		_p(U.sphere(0.07), shine, Vector3(0.27 * side, 1.62, -0.08), Vector3.ZERO, Vector3(1.0, 1.0, 0.5), 0.25)
		_p(U.sphere(0.17), jelly, Vector3(0.5 * side, 0.82, -0.1), Vector3(0, 0, 30.0 * side), Vector3(0.8, 1.4, 0.8), 0.25)
		_p(U.sphere(0.2), jelly, Vector3(0.24 * side, 0.16, -0.05), Vector3.ZERO, Vector3(0.9, 0.8, 1.2), 0.25)
	# A little golden crown between the ears
	_p(U.cyl_low(0.15, 0.13, 0.1, 10), gold, Vector3(0, 1.7, -0.02), Vector3.ZERO, Vector3.ONE, 0.5)
	for k in range(5):
		var ca: float = TAU * float(k) / 5.0
		_p(U.cyl_low(0.0, 0.04, 0.12, 5), gold, Vector3(cos(ca) * 0.12, 1.8, sin(ca) * 0.12 - 0.02), Vector3.ZERO, Vector3.ONE, 0.5)


func _build_bee() -> void:
	var yellow: Color = Color(1.0, 0.8, 0.12)
	var dark: Color = Color(0.13, 0.1, 0.08)
	var gold: Color = Color(1.0, 0.85, 0.3)
	# Fat striped body, head in front (toward -z)
	_p(U.sphere(0.55), yellow, Vector3(0, 0.85, 0.1), Vector3.ZERO, Vector3(1.0, 0.95, 1.3))
	_p(U.sphere(0.56), dark, Vector3(0, 0.85, 0.0), Vector3.ZERO, Vector3(1.02, 0.97, 0.2))
	_p(U.sphere(0.5), dark, Vector3(0, 0.85, 0.4), Vector3.ZERO, Vector3(1.02, 0.97, 0.2))
	_p(U.cyl_low(0.0, 0.12, 0.45, 7), dark, Vector3(0, 0.82, 0.95), Vector3(90, 0, 0))
	_p(U.sphere(0.38), yellow, Vector3(0, 0.98, -0.62))
	_eyes(Vector3(0, 1.05, -0.9), 0.17, 0.11, Color(1.0, 0.3, 0.2), 0.0, 1.0)
	# Feelers, wings, legs
	for side in [-1.0, 1.0]:
		_p(U.cyl_low(0.02, 0.025, 0.42, 5), dark, Vector3(0.13 * side, 1.44, -0.72), Vector3(-20, 0, -14.0 * side))
		_p(U.sphere(0.06), dark, Vector3(0.18 * side, 1.64, -0.8))
		_p(U.sphere(0.45), Color(0.86, 0.95, 1.0), Vector3(0.55 * side, 1.45, 0.1), Vector3(0, 0, 28.0 * side), Vector3(1.25, 0.07, 0.62), 0.5)
		_p(U.sphere(0.3), Color(0.86, 0.95, 1.0), Vector3(0.45 * side, 1.38, 0.5), Vector3(0, 0, 22.0 * side), Vector3(1.1, 0.07, 0.6), 0.5)
		for leg in [-0.3, 0.1, 0.45]:
			_p(U.cyl_low(0.03, 0.04, 0.45, 5), dark, Vector3(0.38 * side, 0.3, float(leg)), Vector3(0, 0, 24.0 * side))
	# Her crown
	_p(U.cyl_low(0.2, 0.17, 0.12, 8), gold, Vector3(0, 1.38, -0.6), Vector3.ZERO, Vector3.ONE, 1.0)
	for k in range(5):
		var a: float = TAU * float(k) / 5.0
		_p(U.cyl_low(0.0, 0.05, 0.16, 5), gold, Vector3(cos(a) * 0.17, 1.5, -0.6 + sin(a) * 0.17), Vector3.ZERO, Vector3.ONE, 1.0)


func _build_gloom() -> void:
	var purple: Color = Color(0.42, 0.22, 0.62)
	var dark: Color = Color(0.22, 0.09, 0.38)
	_p(U.sphere(0.6), purple, Vector3(0, 0.68, 0), Vector3.ZERO, Vector3(1.0, 0.92, 1.0))
	_p(U.sphere(0.5), Color(0.62, 0.45, 0.8), Vector3(0, 0.5, -0.12), Vector3.ZERO, Vector3(0.95, 0.7, 0.9))
	var n: int = 0
	for ring in [[78.0, 1], [52.0, 6], [26.0, 8]]:
		for k in range(int(ring[1])):
			var yaw: float = 360.0 * float(k) / float(ring[1]) + 20.0 * float(n)
			# no spikes on the face
			var front: float = absf(wrapf(yaw, -180.0, 180.0))
			if float(ring[0]) < 60.0 and front > 140.0:
				continue
			var spike: Transform3D = U.xf(Vector3(0, 0.68, 0), Vector3(0, yaw, 0)) * U.xf(Vector3.ZERO, Vector3(90.0 - float(ring[0]), 0, 0))
			parts.append([U.cyl_low(0.0, 0.11, 0.55, 6), dark, spike * U.xf(Vector3(0, 0.78, 0)), 0.0])
			parts.append([U.cyl_low(0.0, 0.035, 0.16, 5), Color(0.85, 0.6, 1.0), spike * U.xf(Vector3(0, 1.0, 0)), 1.2])
		n += 1
	_eyes(Vector3(0, 0.8, -0.5), 0.2, 0.12, Color(1.0, 0.9, 0.2), 2.2)
	for x in [-0.15, -0.05, 0.05, 0.15]:
		_p(U.cyl_low(0.0, 0.04, 0.12, 5), Color.WHITE, Vector3(x, 0.5, -0.56), Vector3(180, 0, 0))
	for side in [-1.0, 1.0]:
		_p(U.sphere(0.16), dark, Vector3(0.28 * side, 0.1, -0.1), Vector3.ZERO, Vector3(1.0, 0.6, 1.3))


func _build_ember() -> void:
	var orange: Color = Color(1.0, 0.45, 0.05)
	var yellow: Color = Color(1.0, 0.82, 0.15)
	var coal: Color = Color(0.2, 0.1, 0.08)
	_p(U.sphere(0.5), orange, Vector3(0, 0.62, 0), Vector3.ZERO, Vector3(1.0, 1.05, 1.0), 1.4)
	_p(U.sphere(0.36), yellow, Vector3(0, 0.5, -0.2), Vector3.ZERO, Vector3(1.0, 0.9, 0.8), 1.8)
	_p(U.cyl_low(0.0, 0.3, 0.85, 7), yellow, Vector3(0, 1.32, 0.02), Vector3(8, 0, 0), Vector3.ONE, 2.0)
	_p(U.cyl_low(0.0, 0.16, 0.5, 6), Color(1.0, 1.0, 0.7), Vector3(0, 1.2, -0.05), Vector3(8, 0, 0), Vector3.ONE, 2.6)
	for side in [-1.0, 1.0]:
		_p(U.cyl_low(0.0, 0.2, 0.55, 6), orange, Vector3(0.3 * side, 1.12, 0.1), Vector3(0, 0, -28.0 * side), Vector3.ONE, 2.0)
		_p(U.cyl_low(0.0, 0.13, 0.4, 6), yellow, Vector3(0.18 * side, 1.2, 0.28), Vector3(-25, 0, -12.0 * side), Vector3.ONE, 2.0)
		_p(U.cyl_low(0.0, 0.1, 0.36, 6), orange, Vector3(0.52 * side, 0.66, 0.0), Vector3(0, 0, -70.0 * side), Vector3.ONE, 1.6)
		_p(U.sphere(0.14), coal, Vector3(0.22 * side, 0.1, -0.05), Vector3.ZERO, Vector3(1.0, 0.6, 1.3))
	_p(U.cyl_low(0.0, 0.16, 0.5, 6), orange, Vector3(0, 0.95, 0.42), Vector3(-55, 0, 0), Vector3.ONE, 1.8)
	_eyes(Vector3(0, 0.74, -0.42), 0.18, 0.1, Color.WHITE, 0.0, 1.0)
	_p(U.box(Vector3(0.2, 0.05, 0.05)), coal, Vector3(0, 0.5, -0.5))


func _build_thorn() -> void:
	var green: Color = Color(0.27, 0.48, 0.17)
	var deep: Color = Color(0.17, 0.32, 0.12)
	var belly: Color = Color(0.72, 0.74, 0.42)
	var horn: Color = Color(0.86, 0.8, 0.55)
	_p(U.sphere(0.6), green, Vector3(0, 0.72, 0.05), Vector3.ZERO, Vector3(1.15, 0.85, 1.55))
	_p(U.sphere(0.55), belly, Vector3(0, 0.55, 0.0), Vector3.ZERO, Vector3(1.05, 0.6, 1.45))
	_p(U.sphere(0.42), green, Vector3(0, 0.78, -1.0), Vector3.ZERO, Vector3(1.05, 0.9, 1.0))
	_p(U.sphere(0.3), green, Vector3(0, 0.66, -1.34), Vector3.ZERO, Vector3(1.0, 0.75, 1.0))
	_p(U.cyl_low(0.0, 0.1, 0.34, 6), horn, Vector3(0, 0.95, -1.5), Vector3(-20, 0, 0))
	for side in [-1.0, 1.0]:
		_p(U.sphere(0.04), Color(0.08, 0.1, 0.05), Vector3(0.09 * side, 0.7, -1.62))
		_p(U.cyl_low(0.0, 0.07, 0.3, 6), horn, Vector3(0.32 * side, 1.16, -0.86), Vector3(15, 0, -30.0 * side))
		for z in [-0.5, 0.55]:
			_p(U.cyl_low(0.17, 0.15, 0.5, 7), deep, Vector3(0.48 * side, 0.26, z))
			for toe in [-0.08, 0.0, 0.08]:
				_p(U.cyl_low(0.0, 0.035, 0.12, 5), horn, Vector3(0.48 * side + toe, 0.05, z - 0.17), Vector3(-90, 0, 0))
	# shell plates and two rows of thorns down the back
	var i: int = 0
	for z in [-0.55, -0.15, 0.25, 0.62]:
		var w: float = 1.0 - absf(z - 0.05) * 0.5
		_p(U.sphere(0.3), deep, Vector3(0, 1.1 - absf(z - 0.05) * 0.14, z), Vector3.ZERO, Vector3(1.5 * w, 0.4, 0.75))
		for side in [-1.0, 1.0]:
			_p(U.cyl_low(0.0, 0.13, 0.5 + 0.1 * float(i % 2), 6), horn, Vector3(0.28 * side * w, 1.4 - absf(z - 0.05) * 0.16, z), Vector3(0, 0, -14.0 * side))
		i += 1
	_p(U.sphere(0.22), green, Vector3(0, 0.7, 1.05), Vector3(-15, 0, 0), Vector3(0.9, 0.8, 1.8))
	_p(U.sphere(0.18), horn, Vector3(0, 0.82, 1.42), Vector3.ZERO, Vector3(1.4, 1.0, 1.0))
	_eyes(Vector3(0, 0.92, -1.3), 0.22, 0.085, Color(1.0, 0.25, 0.1), 2.0)


func display_name() -> String:
	if kind == "crab":
		return "Snapper Crab"
	if kind == "thorn":
		return "Thornback"
	if kind == "ember":
		return "Cinderling"
	if kind == "boss":
		return "Old Snapjaw"
	if kind == "frost":
		return "Frostfang"
	if kind == "alpha":
		return "Frostfang Alpha"
	if kind == "storm":
		return "Stormcrab"
	if kind == "stormking":
		return "the Storm King"
	if kind == "goldbug":
		return "Gold Beetle"
	if kind == "starboss":
		return "the Star Guardian"
	if kind == "queen":
		return "the Bumble Queen"
	if kind == "gummy":
		return "the Gummy King"
	if kind == "gumcub":
		return "Gummy Cub"
	if kind == "pumpking":
		return "the Pumpkin King"
	if kind == "sprout":
		return "Pumpkin Sprout"
	if kind == "tinbot":
		return "the Tin Titan"
	if kind == "rex":
		return "Old Thunderjaw"
	if kind == "drake":
		return "the Lava Drake"
	if kind == "wisp":
		return "Marsh Wisp" if main != null and main.island_id == "marsh" else "Wisp"
	return "Gloomspike"


func is_awake() -> bool:
	if kind == "crab":
		return not main.is_night
	if kind == "gumcub" or kind == "thorn" or kind == "ember" or kind == "boss" or kind == "frost" or kind == "alpha" or kind == "storm" or kind == "stormking" or kind == "goldbug" or kind == "starboss" or kind == "queen" or kind == "drake" or kind == "gummy" or kind == "tinbot" or kind == "rex" or kind == "pumpking" or kind == "sprout":
		return true
	return main.is_night


func is_targetable() -> bool:
	return alive


func target_kind() -> String:
	return "fight"


func target_label() -> String:
	if kind == "goldbug":
		return "Gold Beetle  -  it runs away! Left-click: send Biscuit to catch it"
	var extra: String = ""
	if not is_awake():
		extra = " (asleep)"
	var shown: String = display_name()
	if big > 1.6:
		# Bosses show how much fight is left in them
		extra += "  (strength " + str(hp) + " of " + str(full_hp) + ")"
	if aloft:
		return shown.left(1).to_upper() + shown.substr(1) + extra + "  -  out of reach, wait for her to land"
	return shown.left(1).to_upper() + shown.substr(1) + extra + "  -  left-click: send Biscuit to fight"


func reach() -> float:
	return 1.6


func stun(seconds: float) -> void:
	if not alive or not is_awake():
		return
	if kind == "boss":
		seconds *= 0.5
	stun_timer = maxf(stun_timer, seconds)


const BAR_CODE = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;
uniform float fill = 1.0;
void vertex() {
	// always face the camera
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec2 edge = abs(UV - vec2(0.5)) * 2.0;
	float rim = step(0.94, edge.x) + step(0.72, edge.y);
	vec3 full = mix(vec3(0.9, 0.2, 0.15), vec3(0.3, 0.85, 0.3), smoothstep(0.25, 0.75, fill));
	vec3 col = UV.x < fill ? full : vec3(0.16, 0.14, 0.2);
	// colours are written as they should look on screen
	ALBEDO = pow(rim > 0.0 ? vec3(0.05, 0.04, 0.08) : col, vec3(2.2));
}
"""

static var bar_shader: Shader = null
var health_bar: MeshInstance3D = null
var health_shown: bool = false


# A small health bar over a creature once it has been hurt, so Max can see the fight going his way.
func _show_health() -> void:
	if full_hp <= 0:
		return
	if big > 1.6:
		# a boss's health goes on the screen itself, where no banner or antenna can cover it
		var title: String = display_name()
		main.hud.boss_bar(title.substr(0, 1).to_upper() + title.substr(1), float(hp) / float(full_hp))
		if not main.has_meta("boss_bar_said"):
			main.set_meta("boss_bar_said", true)
			print("HEALTH boss bar ", display_name(), " hp ", hp, " of ", full_hp)
		return
	if health_bar == null:
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2(1.5, 0.2) * clampf(big * 0.55, 0.8, 1.9)
		if bar_shader == null:
			bar_shader = Shader.new()
			bar_shader.code = BAR_CODE
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = bar_shader
		health_bar = MeshInstance3D.new()
		health_bar.mesh = quad
		health_bar.material_override = mat
		health_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# under the creature's "z z z" label: above the head of a small one, above the crown of a boss
		health_bar.position = Vector3(0, 1.25, 0)
		add_child(health_bar)
		if not main.has_meta("bar_said"):
			main.set_meta("bar_said", true)
			print("HEALTH bar shown over ", kind, " hp ", hp, " of ", full_hp)
	health_bar.material_override.set_shader_parameter("fill", clampf(float(hp) / float(full_hp), 0.0, 1.0))


# The whole creature blinks white for a moment when a blow lands.
func _hit_flash() -> void:
	if hp <= 0:
		return  # the last blow has its own show
	if flash_mat == null:
		flash_mat = StandardMaterial3D.new()
		flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		flash_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.55)
	if flash_parts.is_empty():
		var todo: Array = [model]
		while not todo.is_empty():
			var n: Node = todo.pop_back()
			if n is MeshInstance3D and n != health_bar:
				flash_parts.append(n)
			for c in n.get_children():
				todo.append(c)
	if flash_left <= 0.0:
		# a boss is hit many times a second: a softer blink, so he does not vanish in white
		flash_mat.albedo_color.a = 0.1 if big > 1.6 else 0.55
		for part in flash_parts:
			if is_instance_valid(part):
				part.material_overlay = flash_mat
		if not flash_logged:
			flash_logged = true
			print("HIT flash over ", kind, " parts ", flash_parts.size())
	flash_left = 0.09


# A quick burst of white stars where a blow lands, so every hit can be seen.
func _hit_spark() -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	if now - spark_at < 0.3:
		return
	spark_at = now
	if now - bonk_at > 0.14:
		bonk_at = now
		main.sfx.play("bonk", 0.12)
	if spark_mesh == null:
		spark_mesh = SphereMesh.new()
		spark_mesh.radius = 0.1
		spark_mesh.height = 0.2
		spark_mesh.radial_segments = 5
		spark_mesh.rings = 2
		spark_mat = StandardMaterial3D.new()
		spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spark_mat.albedo_color = Color(1.0, 0.97, 0.75)
	var p: CPUParticles3D = CPUParticles3D.new()
	p.mesh = spark_mesh
	p.material_override = spark_mat
	p.amount = 9
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3(0, 1, 0)
	p.spread = 85.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -7.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.position = position + Vector3(0, 0.9 * maxf(big, 1.0), 0)
	get_parent().add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)
	spark_count += 1
	if spark_count == 1 or spark_count % 25 == 0:
		print("HIT spark ", spark_count, " over ", kind)
	if big > 1.6 and not spark_logged and spark_count >= 10:
		spark_logged = true
		var to_max: Vector3 = main.player.global_position - global_position
		to_max.y = 0.0
		main.test_view("hit_spark", global_position + to_max.normalized() * (4.0 + 2.0 * big) + Vector3(0, 2.5, 0), global_position + Vector3(0, 0.6 * big, 0), 0.0)


var stomp_hit: bool = false


func take_hit(amount: int, attacker = null) -> void:
	if not alive:
		return
	if attacker != null:
		last_attacker = attacker
	if aloft:
		return  # nobody can reach her up there
	if big > 1.6:
		# A boss shrugs off blows that land in the same instant, so a big crew cannot flatten it at once
		if boss_guard > 0.0:
			return
		boss_guard = 0.22
		if not gave_snacks and hp <= full_hp / 2:
			# Half way: the boss stumbles and drops food, so a long fight cannot run Max out of snacks
			gave_snacks = true
			main.snacks = mini(main.max_snacks, main.snacks + 3)
			if kind != "gummy" and kind != "pumpking":
				main.hud.message("Half way there! The boss stumbles and drops 3 snacks. Keep going!", 4.0)
			if kind == "gummy" or kind == "pumpking":
				# two Gummy Cubs tumble out of the King (or three Pumpkin Sprouts out of the Pumpkin King)
				for k in range(2):
					var cub = get_script().new()
					cub.main = main
					cub.kind = "gumcub" if kind == "gummy" else "sprout"
					cub.stun_timer = 2.0  # cubs and sprouts sit dazed for a moment, so Max can step back
					var out: Vector3 = Vector3(cos(float(k) * 3.1 + 0.8), 0, sin(float(k) * 3.1 + 0.8)) * 3.5
					cub.home = position + out
					cub.position = position + out + Vector3(0, 0.6, 0)
					get_parent().call_deferred("add_child", cub)
				if kind == "gummy":
					main.hud.message_hold("Half way there! 3 snacks drop, and two Gummy Cubs tumble out of the King!", 5.0, 3.0)
					print("GUMMY cubs out 2")
				else:
					main.hud.message_hold("Half way there! 3 snacks drop, and two Pumpkin Sprouts roll out of the King!", 5.0, 3.0)
					main.sfx.play("cackle")
					print("PUMPKING sprouts out 2, cackle")
	hp -= amount
	model.scale = model.scale * 1.15
	_hit_spark()
	_hit_flash()
	_show_health()
	if hp <= 0:
		alive = false
		remove_from_group("targetable")
		main.on_creature_defeated(self)
		queue_free()


func _go(dest: Vector3, move_speed: float, stop_dist: float, delta: float) -> float:
	var to: Vector3 = dest - global_position
	to.y = 0.0
	var d: float = to.length()
	if d > 0.01:
		var dir: Vector3 = to / d
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 8.0 * delta))
		if d > stop_dist:
			velocity.x = dir.x * move_speed
			velocity.z = dir.z * move_speed
	return d


func _pick_victim():
	# Creatures leave Max alone until the tutorial has taught him about them
	if main.tutorial_step < 5:
		return null
	var best = null
	var best_d: float = 10.0
	if big > 1.6:
		best_d = 6.5  # a boss minds its own business until Max comes right up or sends the crew
	var dog = main.dog
	var player = main.player
	if last_attacker != null and is_instance_valid(last_attacker) and last_attacker.can_be_hit():
		if last_attacker.state == "fight" and last_attacker.target == self and last_attacker.no_defend < 1.5:
			return last_attacker
	# A whistled Biscuit gets a few seconds to slip away
	# In the crab lesson the crabs leave Biscuit alone until Max sends him, so there is time to read
	var dog_fair: bool = main.tutorial_step >= 7 or (dog != null and dog.target == self)
	if dog != null and dog.can_be_hit() and dog.no_defend < 1.5 and dog_fair:
		var dd: float = global_position.distance_to(dog.global_position)
		if dd < best_d and dog.global_position.distance_to(home) < 18.0:
			best = dog
			best_d = dd
	# During the crab lesson the creatures only tussle with Biscuit, never Max
	if player != null and main.tutorial_step >= 7:
		var pd: float = global_position.distance_to(player.global_position)
		if pd < best_d and player.global_position.distance_to(home) < 18.0:
			best = player
	return best


func _physics_process(delta: float) -> void:
	if zlabel != null and zlabel.visible:
		# the sleepy and dizzy marks shrink when the camera is close, so they never fill the screen
		var eye: Camera3D = get_viewport().get_camera_3d()
		if eye != null:
			var near_by: float = eye.global_position.distance_to(zlabel.global_position)
			var fit: float = clampf(near_by / 9.0, 0.3, 1.0)
			zlabel.scale = Vector3.ONE * fit
			if fit < 0.7 and not mark_logged:
				mark_logged = true
				print("MARK shrinks to ", snappedf(fit, 0.01), " at ", snappedf(near_by, 0.1), " m over ", kind)
	if flash_left > 0.0:
		flash_left -= delta
		if flash_left <= 0.0:
			for part in flash_parts:
				if is_instance_valid(part):
					part.material_overlay = null
	if not alive:
		return
	anim_time += delta
	boss_guard -= delta
	attack_timer -= delta
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	var rest_scale: float = big
	model.scale = model.scale.lerp(Vector3.ONE * rest_scale, minf(1.0, 8.0 * delta))

	if stun_timer > 0.0:
		# Dizzy from the big bark
		stun_timer -= delta
		if alert_timer > 0.0:
			alert_timer = 0.0
			_calm_label()
		zlabel.text = "wound down!" if wound_down else "@ @ @"
		if big > 1.6:
			zlabel.position.y = 2.05 * big  # just above a boss's head
			zlabel.no_depth_test = true
		if wound_down:
			zlabel.modulate = Color(1.0, 0.9, 0.3)
			zlabel.outline_modulate = Color(0.1, 0.1, 0.15)
			zlabel.outline_size = 28
		zlabel.visible = true
		if wound_down:
			# slumped forward and ticking while the key slowly turns
			model.rotation.x = lerpf(model.rotation.x, -0.35, minf(1.0, 4.0 * delta))
		else:
			model.rotation.y += delta * 9.0
		if kind == "queen":
			model.position.y = lerpf(model.position.y, 0.0, minf(1.0, 6.0 * delta))
		if stun_timer <= 0.0:
			zlabel.text = "z z z"
			model.rotation.y = 0.0
			model.rotation.x = 0.0
			if wound_down:
				_calm_label()
			wound_down = false
		move_and_slide()
		return
	if kind == "tinbot" and full_hp > 0 and hp < full_hp:
		wind += delta
		if wind > 11.0:
			wind = 0.0
			wound_down = true
			stun_timer = 3.5
			main.hud.message_hold("The Tin Titan has wound down!  Send everyone in!", 3.5, 2.5)
			main.sfx.play("clunk")
			print("TINBOT wound down hp ", hp)
			main.player.jolt(0.4)
			move_and_slide()
			return
	if kind == "queen" and full_hp > 0 and hp < full_hp:
		# The Bumble Queen buzzes up out of reach, then lands out of puff: that is the moment to send everyone in.
		var was: float = wind
		wind += delta
		if was < 12.0 and wind >= 12.0 and global_position.distance_to(main.player.global_position) > 28.0:
			wind = 9.0  # nobody is near enough to see it: save the flight for later
		elif was < 12.0 and wind >= 12.0:
			aloft = true
			flights += 1
			main.hud.message_hold("The Bumble Queen buzzes up out of reach!  Wait for her to land.", 3.5, 2.5)
			main.sfx.play("whoosh")
			print("QUEEN aloft hp ", hp)
			main.test_shot("queen_aloft_%d" % flights, 1.3)
		if wind >= 12.0 and wind < 14.5:
			model.position.y = lerpf(model.position.y, 2.0, minf(1.0, 4.0 * delta))
			model.rotation.y += delta * 2.5
			zlabel.text = "out of reach!"
			zlabel.modulate = Color(1.0, 0.9, 0.3)
			zlabel.outline_modulate = Color(0.1, 0.1, 0.15)
			zlabel.outline_size = 28
			zlabel.position.y = 1.7 * big
			zlabel.no_depth_test = true
			zlabel.visible = true
			velocity.x = 0.0
			velocity.z = 0.0
			move_and_slide()
			return
		if was < 14.5 and wind >= 14.5:
			aloft = false
			wind = 0.0
			model.rotation.y = 0.0
			_calm_label()
			stun_timer = 2.2
			main.hud.message_swap("She lands out of puff!  Send everyone in!", 2.5, 2.0)
			main.hud.forget(["out of reach"])
			print("QUEEN landed hp ", hp)
			main.player.jolt(0.45)
			move_and_slide()
			return
	var rush: float = 1.0
	if kind == "drake" and full_hp > 0 and hp < full_hp and (hp > full_hp / 8 or wind >= 12.0):
		# The Lava Drake rears back for a deep breath, then charges. The breath is Max's warning to get clear.
		var before: float = wind
		wind += delta
		if before < 12.0 and wind >= 12.0 and global_position.distance_to(main.player.global_position) > 28.0:
			wind = 9.0  # nobody is near enough to see it: save the breath for later
		elif before < 12.0 and wind >= 12.0:
			main.hud.message_hold("The Lava Drake takes a deep breath...  Get clear, it is about to charge!", 3.5, 2.5)
			main.sfx.play("whoosh")
			print("DRAKE breath hp ", hp)
			main.test_shot("drake_breath", 0.9)
		if wind >= 12.0 and wind < 13.8:
			model.rotation.x = lerpf(model.rotation.x, 0.4, minf(1.0, 5.0 * delta))
			zlabel.text = "deep breath..."
			zlabel.modulate = Color(1.0, 0.6, 0.15)
			zlabel.outline_modulate = Color(0.1, 0.1, 0.15)
			zlabel.outline_size = 28
			zlabel.position.y = 1.7 * big
			zlabel.no_depth_test = true
			zlabel.visible = true
			move_and_slide()
			return
		if before < 13.8 and wind >= 13.8:
			main.player.jolt(0.4)
			_calm_label()
		model.rotation.x = lerpf(model.rotation.x, 0.0, minf(1.0, 8.0 * delta))
		if wind >= 13.8:
			rush = 1.9
		if wind >= 15.0:
			wind = 0.0
	if kind == "rex" and full_hp > 0 and hp < full_hp:
		# Old Thunderjaw lifts a foot and stomps: a ring of dust knocks Max over unless he is in the air.
		var pre: float = wind
		wind += delta
		if pre < 12.0 and wind >= 12.0 and global_position.distance_to(main.player.global_position) > 28.0:
			wind = 9.0  # nobody is near enough to see it: save the stomp for later
		elif pre < 12.0 and wind >= 12.0:
			main.hud.message_hold("Old Thunderjaw lifts a giant foot...  JUMP (Space) when he stomps!", 3.5, 2.5)
			main.sfx.play("roar")
			print("REX lifts a foot hp ", hp)
			main.test_shot("rex_stomp", 0.9)
		if wind >= 12.0 and wind < 14.0:
			model.rotation.x = lerpf(model.rotation.x, 0.3, minf(1.0, 5.0 * delta))
			model.position.y = lerpf(model.position.y, 0.5, minf(1.0, 3.0 * delta))
			zlabel.text = "STOMP in 2..." if wind < 13.0 else "STOMP in 1..."
			zlabel.modulate = Color(1.0, 0.6, 0.15)
			zlabel.outline_modulate = Color(0.1, 0.1, 0.15)
			zlabel.outline_size = 28
			zlabel.position.y = 1.7 * big
			zlabel.no_depth_test = true
			zlabel.visible = true
			if pre < 13.6 and wind >= 13.6 and main._arg("--autoplay") and stomps % 2 == 1:
				main.player.velocity.y = 9.0  # the test captain jumps every other stomp
			move_and_slide()
			return
		if pre < 14.0 and wind >= 14.0:
			wind = 0.0
			stomps += 1
			model.rotation.x = 0.0
			model.position.y = 0.0
			_calm_label()
			main.sfx.play("thump")
			_stomp_ring()
			main.test_shot("rex_ring_%d" % stomps, 0.25)
			main.player.jolt(0.7 if global_position.distance_to(main.player.global_position) < 20.0 else 0.3)
			var gap: float = global_position.distance_to(main.player.global_position)
			if gap > 12.0:
				print("REX stomp ", stomps, " missed, Max ", snappedf(gap, 0.1), " m away")
			elif main.player.is_on_floor():
				stomp_hit = true
				main.player.take_hit(1, global_position, display_name())
				print("REX stomp ", stomps, " caught Max on the ground")
			else:
				main.gold += 5
				main.float_text(main.player.global_position + Vector3(0, 2.3, 0), "Nice jump!  +5", Color(0.5, 1.0, 0.5))
				main.sfx.play("chime")
				print("REX stomp ", stomps, " jumped over, gold ", main.gold)
			stun_timer = 2.2
			main.hud.message_swap(("Ouch, the stomp shook Max! Jump with [Space] next time.  " if stomp_hit and main.player.hearts > 0 else "") + "He is off balance!  Send everyone in!", 3.5 if stomp_hit else 2.5, 2.0)
			stomp_hit = false
			# the warning banner may have been pushed back into the queue by "Ouch!": drop it
			var keep: Array = []
			for row in main.hud.message_queue:
				if not str(row[0]).contains("giant foot"):
					keep.append(row)
			main.hud.message_queue = keep
			move_and_slide()
			return
	var awake: bool = is_awake()
	zlabel.visible = not awake
	if rest_timer > 0.0 and awake:
		rest_timer -= delta
		move_and_slide()
		return
	if awake:
		model.position.y = absf(sin(anim_time * 6.0)) * 0.08
		var victim = _pick_victim()
		# A red ! pops up the moment a creature starts coming for Max, so he sees trouble coming
		if victim == main.player and not chasing_max and kind != "goldbug":
			alert_timer = 1.8
			zlabel.text = "!"
			zlabel.modulate = Color(1.0, 0.15, 0.1)
			zlabel.font_size = 190
			zlabel.position.y = 2.9
			zlabel.no_depth_test = true
			if big > 1.6:
				main.sfx.play("roar")
		if big > 1.6 and victim != null:
			main.boss_near = 6.0
		chasing_max = victim == main.player
		if alert_timer > 0.0:
			alert_timer -= delta
			zlabel.visible = true
			if alert_timer <= 0.0:
				_calm_label()
				zlabel.visible = false
		if kind == "goldbug":
			# Never fights: scurries away from Max and Biscuit
			var scare = null
			var scare_d: float = 15.0
			for who in [main.player, main.dog]:
				if who != null and global_position.distance_to(who.global_position) < scare_d:
					scare = who
					scare_d = global_position.distance_to(who.global_position)
			if scare != null:
				var away: Vector3 = global_position - scare.global_position
				away.y = 0.0
				if away.length() < 0.1:
					away = Vector3(1, 0, 0)
				_go(global_position + away.normalized() * 6.0, speed, 0.2, delta)
			else:
				wander_timer -= delta
				if wander_timer <= 0.0:
					wander_timer = main.rng.randf_range(2.0, 5.0)
					var wa: float = main.rng.randf_range(0.0, TAU)
					wander_target = home + Vector3(cos(wa), 0, sin(wa)) * main.rng.randf_range(0.5, 5.0)
				_go(wander_target, speed * 0.4, 0.4, delta)
		elif main.decoy_timer > 0.0 and global_position.distance_to(main.decoy_pos) < 20.0:
			_go(main.decoy_pos, speed, 1.2, delta)
		elif victim != null:
			var d: float = _go(victim.global_position, speed * rush, stop_range, delta)
			if d < hit_range and attack_timer <= 0.0:
				attack_timer = 1.3
				if kind == "starboss":
					# Starburst: every deckhand crowding the Guardian feels it, so the crew tires and must be rested or re-sent
					main.sfx.play("thunder")
					main.player.jolt(0.5)
					if not burst_told:
						burst_told = true
						main.hud.message("STARBURST! It tires the deckhands close to the Guardian. Press G again to send the fresh ones in.", 5.0)
					for h in main.helpers:
						if is_instance_valid(h) and h != victim and h.global_position.distance_to(global_position) < 5.0:
							h.take_hit(1, global_position)
				if victim == main.player:
					victim.take_hit(damage, global_position, display_name())
					# Biscuit stands up for Max
					if main.dog != null and main.dog.has_method("fight_back"):
						main.dog.fight_back(self)
				else:
					victim.take_hit(damage, global_position)
				if victim == main.player:
					# Gives Max a moment to run or send Biscuit before the next bite
					rest_timer = 1.6
				else:
					attack_timer = 1.7
					if victim.has_method("fight_back"):
						victim.fight_back(self)
		else:
			wander_timer -= delta
			if wander_timer <= 0.0:
				wander_timer = main.rng.randf_range(2.0, 5.0)
				var angle: float = main.rng.randf_range(0.0, TAU)
				wander_target = home + Vector3(cos(angle), 0, sin(angle)) * main.rng.randf_range(0.5, 4.0)
			_go(wander_target, speed * 0.4, 0.4, delta)
	else:
		model.position.y = -0.12

	move_and_slide()
	main.clamp_to_island(self)
