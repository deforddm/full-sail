extends CharacterBody3D
# Captain Max. Keyboard and mouse controls, third-person camera.

const U = preload("res://scripts/util.gd")
const Look = preload("res://scripts/look.gd")
const WALK_SPEED = 7.0
const SPRINT_SPEED = 11.0
const RIDE_SPEED = 15.0
const JUMP_SPEED = 8.5
const GRAVITY = 22.0
var MAX_HEARTS: int = 3  # the Captain's coat upgrade raises this

var main
var pivot: Node3D
var arm: SpringArm3D
var see_through: float = 0.0
var squeeze_time: float = 0.0
var fade_parts: Array = []
var fade_logged: bool = false
var camera: Camera3D
var shake: float = 0.0  # camera shake left, fades in well under a second
var jolts: int = 0
var model: Node3D
var fringe: MeshInstance3D = null
var hats: Array = []  # the hats Max can wear; only one shows at a time
var feather: Node3D
var parrot: Node3D
var parrot_time: float = 0.0
var yaw: float = 0.0
var pitch: float = -0.35
var hearts: int = 3
var auto_to = null  # test autoplay: a Vector3 to walk toward, or null
var invuln: float = 0.0
var last_cause: String = ""  # what hurt Max last, for the knock-out message
var knock: Vector3 = Vector3.ZERO
var walked: float = 0.0
var riding: bool = false
var limbs: Array = []
var said_tread: bool = false
var anim_time: float = 0.0
var dust_timer: float = 0.0
var squash: float = 0.0
const WADE_OUT: float = 12.0  # how far past the island's edge Max may wade
var wade: float = 0.0  # how deep Max stands in the water now
var ripples: int = 0
var wade_shot: bool = false
var shake_shot: bool = false
var ripple_mesh: TorusMesh = null
var glow_mat: StandardMaterial3D = null
var night_glow_seen: bool = false
var ripple_mat: StandardMaterial3D = null
var landings: int = 0


# What Max kicks up depends on the ground: snow, mud, ash or sand.
func _dust_color() -> Color:
	match main.island_id:
		"frost":
			return Color(1.0, 1.0, 1.0)
		"marsh":
			return Color(0.45, 0.42, 0.3)
		"ember", "dragon":
			return Color(0.4, 0.36, 0.34)
		"candy":
			return Color(1.0, 0.8, 0.88)
	return Color(0.93, 0.89, 0.78)
var lantern: OmniLight3D = null
var lantern_glass: MeshInstance3D = null
var lantern_told: bool = false
var foot_mesh: CylinderMesh = null
var foot_mat: StandardMaterial3D = null
var foot_side: float = 1.0
var foot_count: int = 0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.85
	add_child(cs)

	model = Node3D.new()
	add_child(model)
	_build_model()

	pivot = Node3D.new()
	pivot.top_level = true
	add_child(pivot)
	arm = SpringArm3D.new()
	arm.spring_length = 7.5
	arm.collision_mask = 64  # ground only, so trees and rocks don't shove the camera into Max
	arm.margin = 0.3
	pivot.add_child(arm)
	camera = Camera3D.new()
	camera.fov = 70.0
	arm.add_child(camera)
	camera.current = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_model() -> void:
	var coat: Color = Color(0.8, 0.13, 0.16)
	var skin: Color = Color(1.0, 0.82, 0.66)
	var dark: Color = Color(0.13, 0.14, 0.24)
	var gold: Color = Color(0.98, 0.8, 0.2)
	var boot: Color = Color(0.32, 0.19, 0.1)
	var hair: Color = Color(0.4, 0.24, 0.1)
	# Legs with boots, arms with gold cuffs and hands
	limbs = [
		U.limb(model, Vector3(-0.16, 0.62, 0), Vector3(0.24, 0.5, 0.27), dark),
		U.limb(model, Vector3(0.16, 0.62, 0), Vector3(0.24, 0.5, 0.27), dark),
		U.limb(model, Vector3(0.47, 1.27, 0), Vector3(0.2, 0.5, 0.22), coat),
		U.limb(model, Vector3(-0.47, 1.27, 0), Vector3(0.2, 0.5, 0.22), coat),
	]
	for sx in [-1.0, 1.0]:
		U.mesh(model, U.sphere(0.15), coat, Vector3(0.44 * sx, 1.24, 0))  # shoulders, so a raised arm stays joined
	for i in range(2):
		U.mesh(limbs[i], U.box(Vector3(0.29, 0.22, 0.38)), boot, Vector3(0, -0.52, -0.05))
		U.mesh(limbs[i], U.box(Vector3(0.3, 0.07, 0.3)), gold, Vector3(0, -0.4, 0))
	for i in range(2, 4):
		U.mesh(limbs[i], U.box(Vector3(0.23, 0.09, 0.25)), gold, Vector3(0, -0.46, 0))
		U.mesh(limbs[i], U.sphere(0.12), skin, Vector3(0, -0.6, 0))
	# The red captain's coat: shirt front, gold buttons, belt and coat tails
	U.mesh(model, U.box(Vector3(0.74, 0.72, 0.45)), coat, Vector3(0, 0.97, 0))
	U.mesh(model, U.box(Vector3(0.24, 0.52, 0.06)), Color(0.97, 0.96, 0.92), Vector3(0, 1.04, -0.215))
	for y in [0.9, 1.1]:
		for x in [-0.2, 0.2]:
			U.mesh(model, U.sphere(0.04), gold, Vector3(x, y, -0.235), Vector3.ZERO, 0.4)
	U.mesh(model, U.box(Vector3(0.77, 0.13, 0.48)), boot, Vector3(0, 0.67, 0))
	U.mesh(model, U.box(Vector3(0.17, 0.15, 0.06)), gold, Vector3(0, 0.67, -0.24), Vector3.ZERO, 0.4)
	for x in [-0.19, 0.19]:
		U.mesh(model, U.box(Vector3(0.32, 0.36, 0.08)), coat.darkened(0.12), Vector3(x, 0.47, 0.21), Vector3(-14, 0, 0))
	U.mesh(model, U.box(Vector3(0.52, 0.12, 0.42)), Color(0.2, 0.45, 0.9), Vector3(0, 1.33, 0))
	# Head, hair and a friendly face. He looks toward -Z.
	var head: Vector3 = Vector3(0, 1.6, 0)
	U.mesh(model, U.sphere(0.33), skin, head)
	var mop: MeshInstance3D = U.mesh(model, U.sphere(0.34), hair, head + Vector3(0, 0.06, 0.07))
	mop.scale = Vector3(1.03, 0.98, 1.0)
	fringe = U.mesh(model, U.box(Vector3(0.3, 0.1, 0.1)), hair, head + Vector3(-0.08, 0.27, -0.25), Vector3(0, 0, 12))
	U.face(model, head, 0.33, hair)
	# Captain's hat with a gold band and badge
	var hat: Node3D = Node3D.new()
	hat.position = Vector3(0, 1.84, 0)
	hat.rotation_degrees = Vector3(-5, 0, 3)
	model.add_child(hat)
	U.mesh(hat, U.cyl(0.5, 0.5, 0.06), dark, Vector3(0, 0, 0))
	U.mesh(hat, U.cyl(0.26, 0.31, 0.27), dark, Vector3(0, 0.15, 0))
	U.mesh(hat, U.cyl(0.318, 0.318, 0.07), gold, Vector3(0, 0.07, 0), Vector3.ZERO, 0.3)
	U.mesh(hat, U.box(Vector3(0.14, 0.14, 0.04)), gold, Vector3(0, 0.17, -0.29), Vector3(0, 0, 45), 0.5)
	for side in [-1.0, 1.0]:
		U.mesh(hat, U.box(Vector3(0.08, 0.16, 0.7)), dark, Vector3(0.44 * side, 0.07, 0.0), Vector3(0, 0, -24.0 * side))
	hats = [hat]
	# A red bandana tied at the back
	var red: Color = Color(0.85, 0.15, 0.15)
	var bandana: Node3D = _new_hat()
	U.mesh(bandana, U.sphere(1.0), red, Vector3(0, 0.09, 0.03)).scale = Vector3(0.38, 0.16, 0.38)
	U.mesh(bandana, U.sphere(0.09), red, Vector3(0, -0.08, 0.37))
	U.mesh(bandana, U.box(Vector3(0.09, 0.3, 0.04)), red, Vector3(0.07, -0.24, 0.4), Vector3(18, 0, 14))
	U.mesh(bandana, U.box(Vector3(0.09, 0.26, 0.04)), red, Vector3(-0.07, -0.22, 0.4), Vector3(18, 0, -14))
	for dot in [Vector3(0.18, 0.2, -0.2), Vector3(-0.2, 0.19, -0.12), Vector3(0.0, 0.245, 0.1), Vector3(0.24, 0.18, 0.12), Vector3(-0.16, 0.2, 0.2)]:
		U.mesh(bandana, U.sphere(0.04), Color(1, 1, 1), dot)
	# A golden crown with gems
	var crown: Node3D = _new_hat()
	U.mesh(crown, U.cyl(0.31, 0.29, 0.16), gold, Vector3(0, 0.08, 0), Vector3.ZERO, 0.4)
	for k in range(6):
		var ca: float = TAU * float(k) / 6.0
		U.mesh(crown, U.cyl(0.0, 0.07, 0.2), gold, Vector3(cos(ca) * 0.27, 0.25, sin(ca) * 0.27), Vector3.ZERO, 0.4)
		U.mesh(crown, U.sphere(0.045), Color(0.9, 0.15, 0.3) if k % 2 == 0 else Color(0.2, 0.5, 1.0), Vector3(cos(ca + 0.52) * 0.3, 0.09, sin(ca + 0.52) * 0.3), Vector3.ZERO, 0.6)
	# An explorer's hat with a wide brim
	var tan: Color = Color(0.8, 0.68, 0.45)
	var explorer: Node3D = _new_hat()
	U.mesh(explorer, U.cyl(0.55, 0.55, 0.04), tan, Vector3(0, 0.0, 0))
	U.mesh(explorer, U.sphere(1.0), tan, Vector3(0, 0.03, 0)).scale = Vector3(0.33, 0.27, 0.33)
	U.mesh(explorer, U.cyl(0.335, 0.335, 0.06), Color(0.4, 0.26, 0.14), Vector3(0, 0.06, 0))
	# A wizard's hat with a star
	var blue: Color = Color(0.25, 0.25, 0.7)
	var wizard: Node3D = _new_hat()
	U.mesh(wizard, U.cyl(0.52, 0.52, 0.04), blue, Vector3(0, 0.0, 0))
	U.mesh(wizard, U.cyl(0.02, 0.31, 0.75), blue, Vector3(0, 0.39, 0))
	U.mesh(wizard, U.cyl(0.318, 0.318, 0.06), gold, Vector3(0, 0.06, 0), Vector3.ZERO, 0.3)
	U.mesh(wizard, U.sphere(0.07), Color(1.0, 0.9, 0.3), Vector3(0, 0.4, -0.18), Vector3.ZERO, 1.0)
	U.mesh(wizard, U.sphere(0.05), Color(1.0, 0.9, 0.3), Vector3(0.14, 0.24, -0.2), Vector3.ZERO, 1.0)
	# A horned helmet
	var steel: Color = Color(0.6, 0.62, 0.66)
	var helmet: Node3D = _new_hat()
	U.mesh(helmet, U.sphere(1.0), steel, Vector3(0, 0.17, 0)).scale = Vector3(0.37, 0.24, 0.37)
	U.mesh(helmet, U.cyl(0.345, 0.345, 0.07), gold, Vector3(0, 0.02, 0), Vector3.ZERO, 0.2)
	for side in [-1.0, 1.0]:
		U.mesh(helmet, U.cyl(0.08, 0.1, 0.2), Color(0.95, 0.93, 0.85), Vector3(0.38 * side, 0.2, 0), Vector3(0, 0, -70.0 * side))
		U.mesh(helmet, U.sphere(0.08), Color(0.95, 0.93, 0.85), Vector3(0.47 * side, 0.235, 0))
		U.mesh(helmet, U.cyl(0.0, 0.08, 0.26), Color(0.95, 0.93, 0.85), Vector3(0.5 * side, 0.36, 0), Vector3(0, 0, -14.0 * side))
	# Prize hats, won from bosses: the Tin Titan's helmet and the Gummy King's ears
	var tin: Color = Color(0.55, 0.68, 0.78)
	var robot: Node3D = _new_hat()
	U.mesh(robot, U.box(Vector3(0.62, 0.3, 0.62)), tin, Vector3(0, 0.15, 0))
	U.mesh(robot, U.box(Vector3(0.66, 0.06, 0.66)), Color(0.25, 0.3, 0.38), Vector3(0, 0.02, 0))
	U.mesh(robot, U.cyl(0.02, 0.02, 0.3), Color(0.25, 0.3, 0.38), Vector3(0, 0.44, 0))
	U.mesh(robot, U.sphere(0.07), Color(0.9, 0.2, 0.2), Vector3(0, 0.62, 0), Vector3.ZERO, 2.0)
	U.mesh(robot, U.box(Vector3(0.44, 0.13, 0.04)), Color(0.2, 0.24, 0.32), Vector3(0, 0.17, -0.31))
	U.mesh(robot, U.sphere(0.04), Color(0.9, 0.2, 0.2), Vector3(-0.12, 0.17, -0.34), Vector3.ZERO, 1.5)
	U.mesh(robot, U.sphere(0.04), Color(1.0, 0.85, 0.2), Vector3(0, 0.17, -0.34), Vector3.ZERO, 1.5)
	U.mesh(robot, U.sphere(0.04), Color(0.3, 0.9, 0.4), Vector3(0.12, 0.17, -0.34), Vector3.ZERO, 1.5)
	for side in [-1.0, 1.0]:
		U.mesh(robot, U.sphere(0.07), Color(1.0, 0.82, 0.25), Vector3(0.33 * side, 0.15, 0), Vector3.ZERO, 0.5)
	var jelly: Color = Color(0.95, 0.25, 0.45)
	var ears: Node3D = _new_hat()
	U.mesh(ears, U.sphere(1.0), jelly, Vector3(0, 0.13, 0)).scale = Vector3(0.36, 0.2, 0.36)
	for side in [-1.0, 1.0]:
		U.mesh(ears, U.sphere(0.13), jelly, Vector3(0.24 * side, 0.34, 0))
		U.mesh(ears, U.sphere(0.07), jelly.lightened(0.45), Vector3(0.24 * side, 0.34, -0.09))
	U.mesh(ears, U.cyl(0.0, 0.05, 0.14), Color(1.0, 0.85, 0.2), Vector3(0, 0.38, 0), Vector3.ZERO, 0.6)
	# The Bumble Queen's antennae: a striped cap with two bobbles
	var bee: Node3D = _new_hat()
	U.mesh(bee, U.sphere(1.0), Color(1.0, 0.8, 0.15), Vector3(0, 0.13, 0)).scale = Vector3(0.36, 0.2, 0.36)
	U.mesh(bee, U.cyl(0.352, 0.365, 0.08), Color(0.12, 0.1, 0.1), Vector3(0, 0.07, 0))
	U.mesh(bee, U.cyl(0.305, 0.345, 0.07), Color(0.12, 0.1, 0.1), Vector3(0, 0.21, 0))
	for side in [-1.0, 1.0]:
		U.mesh(bee, U.cyl(0.015, 0.02, 0.36), Color(0.12, 0.1, 0.1), Vector3(0.16 * side, 0.45, -0.06), Vector3(-12, 0, -18.0 * side))
		U.mesh(bee, U.sphere(0.07), Color(1.0, 0.8, 0.15), Vector3(0.22 * side, 0.64, -0.1), Vector3.ZERO, 0.8)
	# The Lava Drake's horns: a red scaly cap with two horns and a row of spikes
	var scale_red: Color = Color(0.78, 0.16, 0.1)
	var drake: Node3D = _new_hat()
	U.mesh(drake, U.sphere(1.0), scale_red, Vector3(0, 0.13, 0)).scale = Vector3(0.37, 0.22, 0.37)
	for side in [-1.0, 1.0]:
		U.mesh(drake, U.cyl(0.0, 0.08, 0.4), Color(0.95, 0.9, 0.75), Vector3(0.25 * side, 0.4, -0.05), Vector3(10, 0, -24.0 * side))
		U.mesh(drake, U.sphere(0.045), Color(1.0, 0.75, 0.1), Vector3(0.12 * side, 0.2, -0.33), Vector3.ZERO, 2.0)
	for k in range(4):
		U.mesh(drake, U.cyl(0.0, 0.06, 0.16), Color(1.0, 0.72, 0.25), Vector3(0, 0.37 - absf(float(k) - 1.0) * 0.035, -0.12 + float(k) * 0.12))
	# Bunny ears, for a captain with ten animal friends
	var bunny: Node3D = _new_hat()
	var fur: Color = Color(0.97, 0.95, 0.93)
	U.mesh(bunny, U.sphere(1.0), fur, Vector3(0, 0.12, 0)).scale = Vector3(0.36, 0.19, 0.36)
	for side in [-1.0, 1.0]:
		U.mesh(bunny, U.sphere(1.0), fur, Vector3(0.15 * side, 0.55, 0), Vector3(0, 0, -10.0 * side)).scale = Vector3(0.085, 0.34, 0.06)
		U.mesh(bunny, U.sphere(1.0), Color(1.0, 0.7, 0.78), Vector3(0.15 * side, 0.55, -0.035), Vector3(0, 0, -10.0 * side)).scale = Vector3(0.05, 0.27, 0.04)
	# A builder's hard hat, for a captain who built all fourteen things
	var hard: Node3D = _new_hat()
	var yellow: Color = Color(1.0, 0.8, 0.1)
	U.mesh(hard, U.sphere(1.0), yellow, Vector3(0, 0.14, 0)).scale = Vector3(0.38, 0.27, 0.38)
	U.mesh(hard, U.cyl(0.47, 0.47, 0.04), yellow, Vector3(0, 0.1, -0.05))
	U.mesh(hard, U.sphere(1.0), Color(1.0, 0.9, 0.35), Vector3(0, 0.33, 0)).scale = Vector3(0.07, 0.1, 0.3)
	# Old Thunderjaw's dino hood: a green hood with a snout, eyes, teeth and a row of back plates
	var hood: Node3D = _new_hat()
	var dino_green: Color = Color(0.36, 0.56, 0.24)
	var plate_green: Color = Color(0.2, 0.34, 0.16)
	U.mesh(hood, U.sphere(1.0), dino_green, Vector3(0, 0.14, 0)).scale = Vector3(0.38, 0.25, 0.38)
	U.mesh(hood, U.sphere(1.0), dino_green, Vector3(0, 0.2, -0.3)).scale = Vector3(0.26, 0.13, 0.26)
	for side in [-1.0, 1.0]:
		U.mesh(hood, U.sphere(0.075), Color(1.0, 1.0, 0.96), Vector3(0.17 * side, 0.35, -0.2))
		U.mesh(hood, U.sphere(0.04), Color(0.1, 0.08, 0.05), Vector3(0.18 * side, 0.36, -0.265))
		U.mesh(hood, U.sphere(0.025), plate_green, Vector3(0.07 * side, 0.26, -0.53))
		for k in range(3):
			U.mesh(hood, U.cyl(0.0, 0.035, 0.1), Color(1.0, 0.98, 0.9), Vector3((0.2 - 0.06 * float(k)) * side, 0.09, -0.36 - 0.07 * float(k)), Vector3(180, 0, 0))
	for k in range(4):
		U.mesh(hood, U.cyl(0.0, 0.09, 0.24), plate_green, Vector3(0, 0.47 - float(k) * float(k) * 0.02, -0.04 + float(k) * 0.13), Vector3(20.0 * float(k), 0, 0))
	# The eggshell cap: half a speckled dinosaur egg with a jagged rim, for a captain who found every egg on three days
	var eggcap: Node3D = _new_hat()
	var eggshell: Color = Color(0.97, 0.94, 0.84)
	var half: SphereMesh = SphereMesh.new()
	half.radius = 0.37
	half.height = 0.34
	half.is_hemisphere = true
	half.radial_segments = 20
	half.rings = 8
	U.mesh(eggcap, half, eggshell, Vector3(0, 0.12, 0))
	# the broken rim: big shell points hanging down all round, but not over his eyes
	# over his forehead the points are small, so his eyes stay clear
	for k in range(5):
		var brow: float = -PI / 2.0 + (float(k) - 2.0) * 0.3
		U.mesh(eggcap, U.cyl(0.0, 0.06, 0.09), eggshell.darkened(0.06), Vector3(cos(brow) * 0.33, 0.085, sin(brow) * 0.33), Vector3(180, 0, 0))
	for k in range(11):
		var around: float = float(k) * TAU / 11.0 + 0.1
		if sin(around) < -0.75:
			continue
		U.mesh(eggcap, U.cyl(0.0, 0.1, 0.17), eggshell.darkened(0.06), Vector3(cos(around) * 0.3, 0.045, sin(around) * 0.3), Vector3(180, 0, 0))
	for k in range(7):
		var spot_a: float = float(k) * 0.9 + 0.4
		var spot_up: float = 0.08 + 0.07 * float(k % 3)
		var spot_out: float = 0.355 * sqrt(maxf(0.05, 1.0 - pow(spot_up / 0.34, 2.0)))
		U.mesh(eggcap, U.sphere(1.0), [Color(0.45, 0.7, 0.4), Color(0.85, 0.5, 0.3), Color(0.5, 0.6, 0.85)][k % 3], Vector3(cos(spot_a) * spot_out, 0.12 + spot_up, sin(spot_a) * spot_out)).scale = Vector3(0.04, 0.04, 0.04)
	# The star catcher's headband: a night-blue band with a glowing star, for finding every fallen star on three days
	var starband: Node3D = _new_hat()
	var band_ring: TorusMesh = TorusMesh.new()
	band_ring.inner_radius = 0.3
	band_ring.outer_radius = 0.375
	band_ring.rings = 24
	band_ring.ring_segments = 8
	U.mesh(starband, band_ring, Color(0.16, 0.2, 0.5), Vector3(0, 0.03, 0)).scale = Vector3(1.0, 1.7, 1.0)
	var star_gold: Color = Color(1.0, 0.86, 0.3)
	var star_at: Vector3 = Vector3(0, 0.17, -0.37)
	U.mesh(starband, U.sphere(0.06), star_gold, star_at, Vector3.ZERO, 1.0)
	for k in range(5):
		var lean: float = float(k) * 72.0
		var out: Vector3 = Vector3(-sin(deg_to_rad(lean)), cos(deg_to_rad(lean)), 0.0)
		U.mesh(starband, U.cyl(0.0, 0.05, 0.13), star_gold, star_at + out * 0.1, Vector3(0, 0, lean), 1.0)
	for k in range(7):
		var dot_a: float = float(k) * TAU / 7.0 + 0.45
		if sin(dot_a) < -0.7:
			continue
		U.mesh(starband, U.sphere(0.025), Color(1.0, 0.95, 0.7), Vector3(cos(dot_a) * 0.385, 0.03, sin(dot_a) * 0.385), Vector3.ZERO, 1.0)
	# The Pumpkin King's lantern hat: a small grinning pumpkin worn on the head, the prize for beating him
	var lanternhat: Node3D = _new_hat()
	var squash: Color = Color(0.95, 0.5, 0.1)
	for k in range(4):
		var slice: MeshInstance3D = U.mesh(lanternhat, U.sphere(0.36), squash if k % 2 == 0 else squash.darkened(0.1), Vector3(0, 0.26, 0), Vector3(0, float(k) * 45.0, 0))
		slice.scale = Vector3(1.0, 0.8, 0.68)
	U.mesh(lanternhat, U.cyl(0.035, 0.055, 0.14), Color(0.3, 0.45, 0.2), Vector3(0, 0.6, 0), Vector3(0, 0, 10))
	var lantern_glow: Color = Color(1.0, 0.86, 0.3)
	for side in [-1.0, 1.0]:
		U.mesh(lanternhat, U.cyl(0.0, 0.065, 0.09), lantern_glow, Vector3(0.12 * side, 0.34, -0.33), Vector3(0, 0, -15.0 * side), 1.2)
	for k in range(7):
		var along: float = (float(k) - 3.0) * 0.04
		U.mesh(lanternhat, U.sphere(0.03), lantern_glow, Vector3(along, 0.17 + absf(along) * 0.35, -0.335 + absf(along) * 0.12), Vector3.ZERO, 1.2)
	# A little lantern on Max's belt that glows warm when night falls
	lantern = OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.82, 0.5)
	lantern.omni_range = 16.0
	lantern.omni_attenuation = 0.9
	lantern.light_energy = 0.0
	lantern.shadow_enabled = false
	lantern.position = Vector3(0.0, 3.0, 0.5)  # above and a little behind him: right in front of his face it bleached him white
	lantern.visible = false
	model.add_child(lantern)
	lantern_glass = U.mesh(model, U.sphere(0.07), Color(1.0, 0.85, 0.45), Vector3(0.33, 0.8, -0.12))
	var lamp_mat: StandardMaterial3D = StandardMaterial3D.new()
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_mat.albedo_color = Color(1.0, 0.88, 0.5)
	lantern_glass.material_override = lamp_mat
	lantern_glass.visible = false
	set_hat(0)


func _new_hat() -> Node3D:
	var h: Node3D = Node3D.new()
	h.position = Vector3(0, 1.84, 0)
	h.rotation_degrees = Vector3(-5, 0, 3)
	model.add_child(h)
	hats.append(h)
	return h


func set_hat(which: int) -> void:
	for i in range(hats.size()):
		hats[i].visible = i == which
	if fringe != null:
		fringe.visible = which == 0  # the loose lock of hair only suits the captain's hat


# Pip the parrot circles Max's head and fetches shells.
func set_parrot(on: bool) -> void:
	if parrot == null:
		parrot = Node3D.new()
		add_child(parrot)
		var green: Color = Color(0.15, 0.8, 0.25)
		var body: MeshInstance3D = U.mesh(parrot, U.sphere(0.2), green, Vector3.ZERO)
		body.scale = Vector3(0.8, 1.0, 1.3)
		U.mesh(parrot, U.sphere(0.14), Color(0.95, 0.2, 0.15), Vector3(0, 0.16, -0.2))
		U.mesh(parrot, U.cyl(0.0, 0.05, 0.14), Color(1.0, 0.8, 0.1), Vector3(0, 0.14, -0.36), Vector3(-90, 0, 0))
		U.mesh(parrot, U.box(Vector3(0.1, 0.03, 0.4)), Color(0.1, 0.4, 0.9), Vector3(0, -0.05, 0.4))
		parrot.set_meta("wings", [
			U.mesh(parrot, U.box(Vector3(0.4, 0.03, 0.22)), Color(0.1, 0.6, 0.9), Vector3(-0.3, 0.05, 0)),
			U.mesh(parrot, U.box(Vector3(0.4, 0.03, 0.22)), Color(0.1, 0.6, 0.9), Vector3(0.3, 0.05, 0)),
		])
	parrot.visible = on


# A short camera shake for big moments: a stomp, a hit, a boss falling.
func jolt(amount: float) -> void:
	if shake <= 0.0 and jolts < 3:
		print("CAMERA jolt ", amount)
	jolts += 1
	shake = maxf(shake, amount * (0.4 if main.gentle else 1.0))  # gentle mode shakes much less


func _process(delta: float) -> void:
	if shake > 0.0:
		shake = maxf(0.0, shake - delta * 1.5)
		camera.h_offset = randf_range(-1.0, 1.0) * shake * 0.3
		camera.v_offset = randf_range(-1.0, 1.0) * shake * 0.3
		if shake <= 0.0:
			camera.h_offset = 0.0
			camera.v_offset = 0.0
	if parrot != null and parrot.visible:
		parrot_time += delta
		var a: float = parrot_time * 1.6
		parrot.position = Vector3(cos(a) * 1.3, 2.5 + sin(parrot_time * 2.3) * 0.2, sin(a) * 1.3)
		parrot.rotation.y = -a
		var wings: Array = parrot.get_meta("wings")
		wings[0].rotation.z = sin(parrot_time * 14.0) * 0.7
		wings[1].rotation.z = -sin(parrot_time * 14.0) * 0.7


# The golden feather upgrade: a tall plume on the captain's hat.
func set_feather(on: bool) -> void:
	if feather == null:
		feather = Node3D.new()
		model.add_child(feather)
		var gold_col: Color = Color(1.0, 0.82, 0.15)
		U.mesh(feather, U.box(Vector3(0.05, 0.6, 0.16)), gold_col, Vector3(0.22, 2.25, 0.05), Vector3(0, 0, -18), 1.2)
		U.mesh(feather, U.box(Vector3(0.05, 0.3, 0.22)), gold_col.lightened(0.3), Vector3(0.28, 2.42, 0.05), Vector3(0, 0, -30), 1.2)
	feather.visible = on


# In the air Max reaches up and kicks his legs on the way up, then spreads his arms to land
# (a bug report asked: "animate jumping").
var air_time: float = 0.0
var air: float = 0.0
var jumps_shown: int = 0
func _jump_pose(delta: float) -> void:
	var up: bool = not is_on_floor() and not riding
	air_time = air_time + delta if up else 0.0
	var was: float = air
	air = move_toward(air, 1.0 if air_time > 0.05 else 0.0, delta * 9.0)
	if air <= 0.0:
		if was > 0.0:
			limbs[2].rotation.z = 0.0
			limbs[3].rotation.z = 0.0
			if squash <= 0.0:
				model.scale = Vector3.ONE
		return
	if was == 0.0:
		jumps_shown += 1
		if jumps_shown == 1:
			print("JUMP pose begins, speed up ", snappedf(velocity.y, 0.1))
			if main._arg("--jump"):
				main.test_shot("jump", 0.22)
	var rise: float = clampf(velocity.y / JUMP_SPEED * 0.5 + 0.5, 0.0, 1.0)  # 1 on the way up, 0 coming down
	var arm_up: float = lerpf(0.4, 2.7, rise)
	var arm_out: float = lerpf(1.5, 0.3, rise)
	limbs[0].rotation.x = lerpf(limbs[0].rotation.x, lerpf(0.3, 1.0, rise), air)
	limbs[1].rotation.x = lerpf(limbs[1].rotation.x, lerpf(-0.3, -0.7, rise), air)
	limbs[2].rotation.x = lerpf(limbs[2].rotation.x, arm_up, air)
	limbs[3].rotation.x = lerpf(limbs[3].rotation.x, arm_up, air)
	limbs[2].rotation.z = arm_out * air
	limbs[3].rotation.z = -arm_out * air
	if squash <= 0.0:
		var tall: float = 1.0 + 0.08 * rise * air
		model.scale = Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))


func _unhandled_input(event: InputEvent) -> void:
	if main.paused:
		return
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion:
		if captured:
			var sens: float = 0.003 * float(main.mouse_speed) / 5.0
			yaw -= event.relative.x * sens
			pitch = clampf(pitch - event.relative.y * sens, -1.2, 0.1)
	elif event is InputEventMouseButton:
		if not event.pressed:
			return
		if not captured:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if main.menu_open:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			main.command_dog()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			main.throw_decoy()
	elif event is InputEventJoypadButton:
		if not event.pressed or main.menu_open:
			return
		var b: int = event.button_index
		if b == JOY_BUTTON_X:
			main.command_dog()
		elif b == JOY_BUTTON_Y:
			main.command_crew()
		elif b == JOY_BUTTON_B:
			main.throw_decoy()
		elif b == JOY_BUTTON_LEFT_SHOULDER:
			main.whistle()
		elif b == JOY_BUTTON_RIGHT_SHOULDER:
			main.big_bark()
		elif b == JOY_BUTTON_DPAD_UP:
			main.toss_snack()
		elif b == JOY_BUTTON_DPAD_DOWN:
			main.pet_dog()
		elif b == JOY_BUTTON_DPAD_LEFT:
			main.toggle_ride()
	elif event is InputEventKey:
		if not event.pressed or event.echo:
			return
		if event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.physical_keycode == KEY_Q:
			main.whistle()
		elif event.physical_keycode == KEY_F:
			main.toss_snack()
		elif event.physical_keycode == KEY_R:
			main.toggle_ride()
		elif event.physical_keycode == KEY_G:
			main.command_crew()
		elif event.physical_keycode == KEY_C:
			main.big_bark()
		elif event.physical_keycode == KEY_T:
			main.pet_dog()


func _physics_process(delta: float) -> void:
	var input: Vector2 = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		input.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		input.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		input.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		input.x += 1.0
	# Gamepad: left stick moves, right stick looks
	var stick: Vector2 = Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() > 0.25:
		input += stick
	var look: Vector2 = Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if look.length() > 0.2 and not main.menu_open:
		var turn: float = 2.6 * delta * float(main.mouse_speed) / 5.0
		yaw -= look.x * turn
		pitch = clampf(pitch - look.y * turn * 0.7, -1.2, 0.1)
	if main.menu_open:
		input = Vector2.ZERO
	if input.length() > 1.0:
		input = input.normalized()

	var dir: Vector3 = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)
	if main._arg("--wade") and main.mode == "island":
		# test hook: Max paddles up and down in the shallows beside the landing
		var beat: float = float(Time.get_ticks_msec()) / 1000.0
		auto_to = Vector3(10.0 + 5.0 * sin(beat * 0.6), 0.0, main.island_radius + 7.5 + 1.0 * sin(beat * 0.37))
		if main._arg("--shake") and beat > 16.0:
			auto_to = Vector3(10.0, 0.0, main.island_radius - 8.0)  # then back up the beach, so Biscuit comes out and shakes
			if not shake_shot:
				shake_shot = true
				main.test_view("shake", Vector3(13.0, 1.6, main.island_radius - 1.0), Vector3(10.0, 0.5, main.island_radius - 5.0), 3.2)
		if not wade_shot:
			wade_shot = true
			main.test_view("wade", Vector3(4.0, 2.4, main.island_radius + 0.5), Vector3(10.0, 0.3, main.island_radius + 6.5), 9.0)
			main.test_view("wade_2", Vector3(16.0, 1.6, main.island_radius + 2.0), Vector3(10.0, 0.4, main.island_radius + 6.5), 12.0)
	if auto_to != null and not main.menu_open:
		var away_to: Vector3 = auto_to - global_position
		away_to.y = 0.0
		if away_to.length() > 0.5:
			dir = away_to.normalized()
			yaw = lerp_angle(yaw, atan2(-dir.x, -dir.z), minf(1.0, 3.0 * delta))
			pitch = -0.35
	var speed: float = WALK_SPEED
	if Input.is_physical_key_pressed(KEY_SHIFT) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.5 or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_STICK):
		speed = SPRINT_SPEED
	if riding:
		speed = RIDE_SPEED
	velocity.x = dir.x * speed + knock.x
	velocity.z = dir.z * speed + knock.z
	knock = knock.lerp(Vector3.ZERO, minf(1.0, 6.0 * delta))

	if is_on_floor():
		if (Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)) and not main.menu_open:
			velocity.y = JUMP_SPEED
		elif main._arg("--jump") and fmod(main.hitch_clock, 2.5) < 0.1 and main.hitch_clock > 5.0:
			velocity.y = JUMP_SPEED  # test hook: hop every few seconds
	else:
		velocity.y -= GRAVITY * delta

	var falling: float = velocity.y
	var was_up: bool = not is_on_floor()
	move_and_slide()
	if was_up and is_on_floor() and falling < -5.0:
		# a soft landing: dust at his feet and a little squash
		Look.puff(get_parent(), global_position + Vector3(0, 0.1, 0), _dust_color(), 8)
		main.sfx.play("step", 0.1)
		squash = 1.0
		landings += 1
		if landings == 1:
			print("LANDING puff, fall speed ", snappedf(-falling, 0.1))
			if main._arg("--bounce"):
				main.test_shot("landing", 0.06)
	if squash > 0.0:
		squash = maxf(0.0, squash - delta * 5.0)
		model.scale = Vector3(1.0 + 0.12 * squash, 1.0 - 0.2 * squash, 1.0 + 0.12 * squash)
	# Max may wade out into the shallows (not on Biscuit's back); everyone else stays ashore
	main.clamp_to_island(self, 0.0 if riding else WADE_OUT)
	var out: float = Vector2(global_position.x, global_position.z).length() - (main.island_radius + 3.0)
	var on_dock: bool = absf(global_position.x) < 1.7 and global_position.z > 0.0
	wade = 0.0 if (on_dock or riding or main.mode != "island") else clampf(out * 0.0825, 0.0, 0.6)
	if global_position.y < -3.0:
		global_position = main.spawn_pos
		velocity = Vector3.ZERO

	walked += dir.length() * speed * delta
	if dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 12.0 * delta))
	if riding:
		model.position.y = 0.75
		U.swing(limbs, 0.0, 0.0)
	else:
		model.position.y = -wade
		if dir.length() > 0.1 and is_on_floor():
			var before: float = anim_time
			anim_time += delta * speed / WALK_SPEED
			U.swing(limbs, anim_time, 0.7)
			# A soft footstep each time a foot comes down
			if floorf(anim_time * 10.0 / PI) != floorf(before * 10.0 / PI):
				# snow crunches on Frostfang Peak and the marsh squelches
				var tread: String = "crunch" if main.island_id == "frost" else ("squelch" if main.island_id == "marsh" else "step")
				main.sfx.play(tread, 0.12)
				if not said_tread:
					said_tread = true
					print("TREAD ", tread, " on ", main.island_id)
			if floorf(anim_time * 20.0 / PI) != floorf(before * 20.0 / PI):
				if wade > 0.16:
					_ripple()
				elif wade <= 0.0:
					_footprint(dir)
			# Little puffs of dust at Max's heels when he runs
			if speed > WALK_SPEED * 1.2:
				dust_timer -= delta
				if dust_timer <= 0.0:
					dust_timer = 0.3
					Look.puff(get_parent(), global_position + Vector3(0, 0.1, 0), _dust_color(), 3)
		else:
			U.swing(limbs, 0.0, 0.0)
	_jump_pose(delta)

	if lantern != null:
		var dark: float = clampf((0.45 - main.daylight) * 4.0, 0.0, 1.0)
		lantern.light_energy = dark * (1.8 if main.island_id == "frost" else 4.0)
		lantern.visible = dark > 0.02
		lantern_glass.visible = lantern.visible
		if lantern.visible and not lantern_told:
			lantern_told = true
			print("LANTERN lit ", snappedf(lantern.light_energy, 0.01))
	if invuln > 0.0:
		invuln -= delta
		model.visible = fmod(invuln, 0.2) < 0.1
	else:
		model.visible = true

	pivot.global_position = global_position + Vector3(0, 1.5, 0)
	pivot.rotation = Vector3(pitch, yaw, 0.0)
	if main._arg("--squeeze"):
		squeeze_time += get_process_delta_time()  # test hook: camera close from 8 to 16 s, then back
		arm.spring_length = 1.4 if (squeeze_time > 8.0 and squeeze_time < 16.0) else 7.5
	# When the ground squeezes the camera right up behind Max, he turns see-through so he never fills the screen.
	var near: float = clampf((2.9 - arm.get_hit_length()) / 1.2, 0.0, 1.0)  # gone entirely inside 1.7 m: a half-faded Max shows his face through the back of his head
	if absf(near - see_through) > 0.02:
		see_through = near
		if fade_parts.is_empty():
			var todo: Array = [model]
			while not todo.is_empty():
				var n: Node = todo.pop_back()
				if n is GeometryInstance3D:
					fade_parts.append(n)
				for c in n.get_children():
					todo.append(c)
		for part in fade_parts:
			if is_instance_valid(part):
				part.transparency = near
		if near > 0.5 and not fade_logged and Time.get_ticks_msec() > 6000:
			fade_logged = true
			print("CAMERA close, Max fades ", snappedf(near, 0.01), " parts ", fade_parts.size())


func take_hit(amount: int, from_pos: Vector3, cause: String = "") -> void:
	if invuln > 0.0:
		return
	hearts -= 1  # never more than one heart at a time, even from the big ones
	jolt(0.35)
	last_cause = cause
	invuln = 7.0 if main.gentle else 3.5
	riding = false
	main.sfx.play("hit")
	main.float_text(global_position + Vector3(0, 2.1, 0), "Ouch!", Color(1.0, 0.4, 0.35))
	squash = 1.0
	var away: Vector3 = global_position - from_pos
	away.y = 0.0
	if away.length() > 0.01:
		knock = away.normalized() * 14.0
	if hearts <= 0:
		main.player_knocked_out()
	else:
		if cause == "lava":
			main.hud.message_now("Ouch! The LAVA burned Max! Hearts left: " + str(hearts) + ". Stay off the glowing orange pools!", 3.5)
			return
		var biter: String = "A creature"
		if cause != "":
			biter = "The " + cause.trim_prefix("the ")
			if cause.begins_with("Old "):
				biter = cause  # a name of his own takes no "the"
		main.hud.message_now("Ouch! " + biter + " got Max! Hearts left: " + str(hearts) + ". Run, or send Biscuit!", 3.0)
		main.tip("bark", "press C for Biscuit's big bark. Dizzy creatures cannot bite.")


func set_active(active: bool) -> void:
	visible = active
	riding = false
	set_physics_process(active)
	set_process_unhandled_input(active)
	velocity = Vector3.ZERO
	knock = Vector3.ZERO
	if active:
		camera.current = true


func respawn() -> void:
	hearts = MAX_HEARTS
	invuln = 2.5
	knock = Vector3.ZERO
	velocity = Vector3.ZERO
	global_position = main.spawn_pos


# A ring spreads on the water at each step when Max wades in the shallows.
func _ripple(at: Vector3 = Vector3.INF) -> void:
	var own: bool = at == Vector3.INF
	if own:
		at = global_position
	if ripple_mesh == null:
		ripple_mesh = TorusMesh.new()
		ripple_mesh.inner_radius = 0.285
		ripple_mesh.outer_radius = 0.325
		ripple_mesh.rings = 24
		ripple_mesh.ring_segments = 4
		ripple_mat = StandardMaterial3D.new()
		ripple_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ripple_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ripple_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.7)
		# at night the sea glows where anyone steps
		glow_mat = StandardMaterial3D.new()
		glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow_mat.albedo_color = Color(0.1, 0.5, 0.5, 0.85)
		glow_mat.emission_enabled = true
		glow_mat.emission = Color(0.25, 1.0, 0.85)
		glow_mat.emission_energy_multiplier = 1.6
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.mesh = ripple_mesh
	var dark: bool = main.daylight < 0.45
	ring.material_override = glow_mat if dark else ripple_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(ring)
	ring.global_position = Vector3(at.x, -0.11, at.z)
	ring.scale = Vector3(1.0, 0.15, 1.0)
	var spread: Tween = ring.create_tween()
	spread.set_parallel(true)
	spread.tween_property(ring, "scale", Vector3(3.6, 0.15, 3.6), 1.1)
	spread.tween_property(ring, "transparency", 1.0, 1.1)
	spread.chain().tween_callback(ring.queue_free)
	if dark:
		if not night_glow_seen:
			night_glow_seen = true
			print("WADE night glow")
			main.hud.message("The sea sparkles where you step at night!")
	if not own:
		return
	ripples += 1
	if ripples % 2 == 1:
		main.sfx.play("splash", 0.15, 14.0)
	if ripples == 1:
		print("WADE first ripple, depth ", snappedf(wade, 0.01))
		main.hud.message("Splish splash! Max can wade in the shallows.")


func _footprint(dir: Vector3, at: Vector3 = Vector3.INF, paw: bool = false) -> void:
	# a soft dark print where each foot comes down; it fades away after a few seconds
	if foot_mesh == null:
		foot_mesh = CylinderMesh.new()
		foot_mesh.top_radius = 0.12
		foot_mesh.bottom_radius = 0.12
		foot_mesh.height = 0.01
		foot_mesh.radial_segments = 16
		foot_mesh.rings = 1
		foot_mat = StandardMaterial3D.new()
		foot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		foot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		foot_mat.albedo_color = Color(0.1, 0.08, 0.06, 0.5)
	if at == Vector3.INF:
		at = global_position
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z).normalized()
	var side: Vector3 = Vector3(-flat.z, 0.0, flat.x)
	foot_side = -foot_side
	var print_mesh: MeshInstance3D = MeshInstance3D.new()
	print_mesh.mesh = foot_mesh
	print_mesh.material_override = foot_mat
	print_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(print_mesh)
	print_mesh.global_position = at + side * (0.2 if paw else 0.19) * foot_side + Vector3(0, 0.035, 0)
	print_mesh.rotation.y = atan2(flat.x, flat.z)
	print_mesh.scale = Vector3(0.6, 1.0, 0.7) if paw else Vector3(0.8, 1.0, 1.5)
	var fade: Tween = print_mesh.create_tween()
	fade.tween_interval(6.0)
	fade.tween_property(print_mesh, "transparency", 1.0, 5.0)
	fade.tween_callback(print_mesh.queue_free)
	if paw:
		return
	foot_count += 1
	if foot_count == 1 or foot_count == 20:
		print("FOOTPRINT ", foot_count, " speed ", snappedf(velocity.length(), 0.1))
