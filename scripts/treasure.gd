extends Node3D
# A big treasure. Biscuit has to carry it to the ship.
# cover: "none" (lying in the open), "mound" (buried), or "boulder".

const U = preload("res://scripts/util.gd")

var main
var tname: String = "Treasure"
var cover: String = "none"
var night_only: bool = false
var weight: int = 0  # how many deckhands must help Biscuit lift it
var color: Color = Color(1.0, 0.8, 0.2)

var state: String = "ready"  # covered, ready, carried, delivered
var revealed: bool = true
var gem: Node3D
var cover_node: Node3D
var spin: float = 0.0


func _ready() -> void:
	add_to_group("targetable")
	gem = Node3D.new()
	add_child(gem)
	var gold: Color = Color(0.95, 0.8, 0.2)
	var style: int = absi(tname.hash()) % 4
	if style == 0:
		# Chest with a jewel on top
		U.mesh(gem, U.box(Vector3(0.7, 0.45, 0.5)), Color(0.45, 0.28, 0.12), Vector3(0, 0.25, 0))
		U.mesh(gem, U.box(Vector3(0.74, 0.08, 0.54)), gold, Vector3(0, 0.5, 0))
		U.mesh(gem, U.sphere(0.28), color, Vector3(0, 0.85, 0), Vector3.ZERO, 1.6)
	elif style == 1:
		# Goblet
		U.mesh(gem, U.cyl(0.3, 0.34, 0.08), gold, Vector3(0, 0.06, 0))
		U.mesh(gem, U.cyl(0.07, 0.07, 0.45), gold, Vector3(0, 0.32, 0))
		U.mesh(gem, U.cyl(0.36, 0.14, 0.45), color, Vector3(0, 0.76, 0), Vector3.ZERO, 1.2)
		U.mesh(gem, U.sphere(0.1), gold, Vector3(0, 1.08, 0), Vector3.ZERO, 1.5)
	elif style == 2:
		# Crown
		U.mesh(gem, U.cyl(0.4, 0.4, 0.3), gold, Vector3(0, 0.35, 0))
		for i in range(5):
			var a: float = TAU * float(i) / 5.0
			U.mesh(gem, U.cyl(0.0, 0.1, 0.3), gold, Vector3(cos(a) * 0.34, 0.65, sin(a) * 0.34))
			U.mesh(gem, U.sphere(0.08), color, Vector3(cos(a) * 0.4, 0.36, sin(a) * 0.4), Vector3.ZERO, 2.0)
	else:
		# Glowing orb on a stand
		U.mesh(gem, U.cyl(0.2, 0.36, 0.3), Color(0.35, 0.3, 0.3), Vector3(0, 0.15, 0))
		U.mesh(gem, U.sphere(0.38), color, Vector3(0, 0.7, 0), Vector3.ZERO, 1.8)
		U.mesh(gem, U.cyl(0.42, 0.42, 0.05), gold, Vector3(0, 0.7, 0), Vector3(20, 0, 15))
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.2
	light.omni_range = 5.0
	light.position = Vector3(0, 1.0, 0)
	gem.add_child(light)
	U.twinkle(gem, Vector3(0, 0.8, 0), color.lightened(0.6))
	if weight > 0:
		gem.scale = Vector3(2.3, 2.3, 2.3)
		# Readable from far off, so Max knows to bring deckhands
		var tag: Label3D = U.label3d(gem, "HEAVY", Vector3(0, 0.9, 0), 40, Color(1.0, 0.8, 0.2), true)
		tag.visibility_range_end = 45.0
		tag.visibility_range_begin = 7.0  # never a giant word in Max's face
		tag.no_depth_test = true  # never hidden behind the treasure itself

	if cover == "mound":
		state = "covered"
		revealed = false
		gem.visible = false
		cover_node = Node3D.new()
		add_child(cover_node)
		var mound: MeshInstance3D = U.mesh(cover_node, U.sphere(1.0), Color(0.78, 0.66, 0.42), Vector3(0, 0.0, 0))
		mound.scale = Vector3(1.0, 0.3, 1.0)
		U.mesh(cover_node, U.box(Vector3(1.3, 0.06, 0.22)), Color(1.0, 0.12, 0.1), Vector3(0, 0.32, 0), Vector3(0, 45, 0), 2.5)
		U.mesh(cover_node, U.box(Vector3(1.3, 0.06, 0.22)), Color(1.0, 0.12, 0.1), Vector3(0, 0.32, 0), Vector3(0, -45, 0), 2.5)
		var x_glow: OmniLight3D = OmniLight3D.new()
		x_glow.light_color = Color(1.0, 0.35, 0.25)
		x_glow.light_energy = 1.2
		x_glow.omni_range = 4.0
		x_glow.position.y = 1.2
		cover_node.add_child(x_glow)
		cover_node.visible = false
	elif cover == "boulder":
		state = "covered"
		revealed = true
		gem.visible = false
		cover_node = Node3D.new()
		add_child(cover_node)
		var rock: MeshInstance3D = U.mesh(cover_node, U.rock_mesh(5.0, 0.16), Color(0.5, 0.5, 0.55), Vector3(0, 0.9, 0))
		rock.scale = Vector3(1.3, 1.17, 1.3)
		# Dark cracks so it reads as breakable
		U.mesh(cover_node, U.box(Vector3(0.08, 1.4, 0.08)), Color(0.1, 0.1, 0.1), Vector3(0.3, 1.0, 1.2), Vector3(0, 0, 25))
		U.mesh(cover_node, U.box(Vector3(0.08, 0.9, 0.08)), Color(0.1, 0.1, 0.1), Vector3(-0.2, 1.2, 1.22), Vector3(0, 0, -35))
		var shape: CylinderShape3D = CylinderShape3D.new()
		shape.radius = 1.2
		shape.height = 3.0
		U.solid(cover_node, shape, Vector3(0, 1.5, 0))


func _process(delta: float) -> void:
	if state == "delivered":
		return
	spin += delta
	gem.rotation.y = spin
	if state == "covered" and not revealed:
		if main.dog != null and main.dog.global_position.distance_to(global_position) < 14.0:
			revealed = true
			cover_node.visible = true
			main.hud.message("Biscuit found a dig spot! Look for the red X.", 3.5)
	if night_only and state == "ready":
		gem.visible = main.is_night


func is_targetable() -> bool:
	if state == "covered":
		return revealed
	if state == "ready":
		return gem.visible
	return false


func is_buried() -> bool:
	return state == "covered" and cover == "mound"


func target_kind() -> String:
	if state == "covered":
		if cover == "boulder":
			return "smash"
		return "dig"
	return "carry"


func target_label() -> String:
	if main.guardian_of(self) != null:
		return tname + "  -  guarded by the boss! Beat the boss first"
	if state == "covered":
		if cover == "boulder":
			return "Cracked boulder  -  left-click: Biscuit smashes it"
		return "Dig spot  -  left-click: Biscuit digs"
	if weight > 0:
		var who: String = " deckhands"
		if weight == 1:
			who = " deckhand"
		return tname + "  -  HEAVY! Needs " + str(weight) + who + " close by"
	return tname + "  -  left-click: Biscuit carries it to the ship"


func reach() -> float:
	if state == "covered" and cover == "boulder":
		return 2.3
	return 1.5


func finish_work() -> void:
	if state != "covered":
		return
	state = "ready"
	gem.visible = true
	if cover_node != null:
		cover_node.queue_free()
		cover_node = null
	main.on_uncovered(self)


func pick_up() -> void:
	state = "carried"
	gem.visible = true


func drop(pos: Vector3) -> void:
	state = "ready"
	global_position = pos


func deliver() -> void:
	state = "delivered"
	visible = false
	main.on_delivered(self)
