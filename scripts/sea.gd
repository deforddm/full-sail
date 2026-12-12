extends Node3D
# The open sea. Max steers the Marlin between islands.

const U = preload("res://scripts/util.gd")
const Data = preload("res://scripts/data.gd")

var main
var start_id: String = "cove"
var boat: Node3D
var boat_model: Node3D
var camera: Camera3D
var heading: float = PI
var speed_now: float = 0.0
var max_speed: float = 20.0
var near = null  # the island definition the ship is next to, or null
var crates: Array = []
var bob: float = 0.0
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
	boat_model = U.ship(boat)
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
	U.mesh(self, U.cyl(r + 3.0, r + 7.0, 4.0), def["sand"], center + Vector3(0, -2.0, 0))
	U.mesh(self, U.cyl(r * 0.75, r * 0.77, 0.4), def["grass"], center + Vector3(0, 0.1, -4.0))
	var title: String = def["name"]
	if def.has("volcano"):
		U.mesh(self, U.cyl(4.0, 13.0, 30.0), Color(0.2, 0.17, 0.17), center + Vector3(0, 15.0, -12.0))
		U.mesh(self, U.cyl(3.8, 3.8, 0.6), Color(1.0, 0.4, 0.1), center + Vector3(0, 30.0, -12.0), Vector3.ZERO, 3.0)
	if not main.can_land(def):
		title += "\n(needs a bigger ship)"
	if true:
		var count: int = int(def["trees"]) / 3
		var trng: RandomNumberGenerator = RandomNumberGenerator.new()
		trng.seed = int(def["seed"]) + 1
		for i in range(count):
			var a: float = trng.randf_range(0.0, TAU)
			var d: float = sqrt(trng.randf()) * r * 0.7
			var p: Vector3 = center + Vector3(cos(a) * d, 0, sin(a) * d - 4.0)
			U.mesh(self, U.cyl(0.25, 0.3, 5.0), Color(0.55, 0.4, 0.22), p + Vector3(0, 2.5, 0))
			U.mesh(self, U.cyl(0.2, 2.6, 2.4), def["leaf"], p + Vector3(0, 5.6, 0))
		var total: int = def["treasures"].size()
		var got: int = main.found.get(def["id"], []).size()
		if main.upgrades.has("spyglass"):
			title += "\n" + str(total - got) + " treasures left"
		elif got >= total:
			title += "\n(all treasure found)"
	var title_label: Label3D = U.label3d(self, title, center + Vector3(0, 52.0, 0), 128, Color(1.0, 0.95, 0.7))
	title_label.pixel_size = 0.06
	title_label.visibility_range_begin = 130.0


func _physics_process(delta: float) -> void:
	bob += delta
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
	speed_now = move_toward(speed_now, thrust * max_speed, 14.0 * delta)
	heading += turn * 1.1 * delta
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
			speed_now *= 0.9
		if d < r + 30.0:
			near = def
	var from_center: Vector2 = Vector2(pos.x, pos.z)
	if from_center.length() > 560.0:
		from_center = from_center.normalized() * 560.0
		pos.x = from_center.x
		pos.z = from_center.y
	boat.position = pos
	boat_model.position.y = sin(bob * 1.4) * 0.25
	boat_model.rotation.x = sin(bob * 1.1) * 0.04 - turn * 0.06 * absf(speed_now) / max_speed

	for i in range(crates.size() - 1, -1, -1):
		var crate: MeshInstance3D = crates[i]
		crate.position.y = sin(bob * 1.7 + float(i)) * 0.3 - 0.4
		if crate.position.distance_to(pos) < 9.0:
			crates.remove_at(i)
			crate.queue_free()
			main.add_gold(8, "Fished a floating crate out of the sea: +8 gold!")


# A simple spoken chart: where each island is from the ship.
func chart_text() -> String:
	var text: String = ""
	var fwd: Vector3 = Vector3(0, 0, -1).rotated(Vector3.UP, heading)
	for def in main.open_islands():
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
		text += "\n" + str(def["name"]) + ": " + str(int(dist)) + " m " + where
	return text


func prompt() -> String:
	if near == null:
		return ""
	if not main.can_land(near):
		return near["name"] + "  -  the sea is too rough here for this ship. Buy the Brigantine!"
	return "Press E to land on " + near["name"]
