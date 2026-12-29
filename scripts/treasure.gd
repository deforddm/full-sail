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
var parts: Array = []
var display: bool = false  # a trophy on a stand: just for show, it cannot be picked up


static var crack_said: bool = false

func _ready() -> void:
	gem = Node3D.new()
	add_child(gem)
	_build_gem()
	if display:
		state = "delivered"
		U.twinkle(gem, Vector3(0, 0.8, 0), color.lightened(0.6))
		return
	add_to_group("targetable")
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
		# Dark cracks so it reads as breakable: they run down the rock's own edges from the top, on every side
		var faces: PackedVector3Array = rock.mesh.get_faces()
		var near: Dictionary = {}
		var top: Vector3 = faces[0]
		for t in range(faces.size() / 3):
			for k in range(3):
				var a: Vector3 = faces[t * 3 + k].snapped(Vector3(0.001, 0.001, 0.001))
				var b: Vector3 = faces[t * 3 + (k + 1) % 3].snapped(Vector3(0.001, 0.001, 0.001))
				if a.y > top.y:
					top = a
				if not near.has(a):
					near[a] = []
				if not near.has(b):
					near[b] = []
				if a != b and not near[a].has(b):
					near[a].append(b)
				if a != b and not near[b].has(a):
					near[b].append(a)
		var cracks: int = 0
		for walk in range(5):
			var cur: Vector3 = top
			for step in range(4):
				var lower: Array = []
				for nb in near.get(cur, []):
					if nb.y < cur.y - 0.08:
						lower.append(nb)
				if lower.is_empty():
					break
				var nxt: Vector3 = lower[(walk * 3 + step * (1 + walk % 2)) % lower.size()]
				var p1: Vector3 = Vector3(cur.x * 1.3, cur.y * 1.17, cur.z * 1.3) * 1.012 + Vector3(0, 0.9, 0)
				var p2: Vector3 = Vector3(nxt.x * 1.3, nxt.y * 1.17, nxt.z * 1.3) * 1.012 + Vector3(0, 0.9, 0)
				cur = nxt
				if p2.y < 0.25 or p1.distance_to(p2) < 0.05:
					break
				var line: MeshInstance3D = U.mesh(cover_node, U.box(Vector3(0.062 - 0.012 * float(step), 0.062 - 0.012 * float(step), p1.distance_to(p2) + 0.03)), Color(0.07, 0.06, 0.07), (p1 + p2) * 0.5)
				var dir: Vector3 = (p2 - p1).normalized()
				line.transform = Transform3D(Basis.looking_at(dir, (Vector3(dir.z, 0.0, -dir.x) + Vector3(0.3, 0.0, 0.1)).normalized()), (p1 + p2) * 0.5)
				line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				cracks += 1
		if not crack_said:
			crack_said = true
			print("BOULDER cracks ", cracks)
		var shape: CylinderShape3D = CylinderShape3D.new()
		shape.radius = 1.2
		shape.height = 3.0
		U.solid(cover_node, shape, Vector3(0, 1.5, 0))


func _process(delta: float) -> void:
	if display:
		spin += delta
		gem.rotation.y = spin * 0.6
		return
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


# ---------------------------------------------------------------- the treasure's own shape

func _g(m: Mesh, col: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, stretch: Vector3 = Vector3.ONE, glow: float = 0.0) -> void:
	parts.append([m, col, U.xf(pos, rot, stretch), glow])


func _has(words: Array) -> bool:
	var low: String = tname.to_lower()
	for w in words:
		if low.find(w) >= 0:
			return true
	return false


# Picks a shape from the treasure's name, so a crown looks like a crown and a lantern like a lantern.
func _build_gem() -> void:
	var gold: Color = Color(0.96, 0.78, 0.2)
	var deep: Color = Color(0.72, 0.5, 0.1)
	var wood: Color = Color(0.45, 0.28, 0.12)
	var pale: Color = color.lightened(0.45)
	if _has(["crown", "tiara"]):
		_g(U.cyl_low(0.42, 0.4, 0.26, 16), gold, Vector3(0, 0.4, 0))
		_g(U.cyl_low(0.44, 0.44, 0.06, 16), deep, Vector3(0, 0.29, 0))
		_g(U.cyl_low(0.36, 0.36, 0.2, 16), Color(0.6, 0.1, 0.2), Vector3(0, 0.5, 0))
		for i in range(6):
			var a: float = TAU * float(i) / 6.0
			_g(U.cyl_low(0.0, 0.1, 0.34, 4), gold, Vector3(cos(a) * 0.38, 0.69, sin(a) * 0.38))
			_g(U.ball(0.06, 6), pale, Vector3(cos(a) * 0.38, 0.88, sin(a) * 0.38), Vector3.ZERO, Vector3.ONE, 1.5)
			_g(U.ball(0.08, 6), color, Vector3(cos(a + 0.52) * 0.43, 0.4, sin(a + 0.52) * 0.43), Vector3.ZERO, Vector3.ONE, 2.0)
	elif _has(["chest", "lockbox", "box", "anvil", "diary", "drum", "kettle"]):
		_g(U.box(Vector3(0.8, 0.42, 0.52)), wood, Vector3(0, 0.25, 0))
		_g(U.cyl_low(0.26, 0.26, 0.8, 10), wood.lightened(0.08), Vector3(0, 0.46, 0), Vector3(0, 0, 90), Vector3(0.75, 1.0, 1.0))
		for x in [-0.3, 0.3]:
			_g(U.box(Vector3(0.08, 0.46, 0.56)), gold, Vector3(x, 0.25, 0))
			_g(U.cyl_low(0.275, 0.275, 0.08, 10), gold, Vector3(x, 0.46, 0), Vector3(0, 0, 90), Vector3(0.75, 1.0, 1.0))
		_g(U.box(Vector3(0.16, 0.18, 0.06)), gold, Vector3(0, 0.42, 0.27))
		_g(U.ball(0.05, 6), color, Vector3(0, 0.42, 0.31), Vector3.ZERO, Vector3.ONE, 2.0)
		# coins and a jewel peeking out
		for c in [Vector3(-0.15, 0.7, 0.05), Vector3(0.12, 0.72, -0.05), Vector3(0.0, 0.76, 0.08)]:
			_g(U.cyl_low(0.09, 0.09, 0.03, 8), gold, c, Vector3(25, 0, 20), Vector3.ONE, 0.8)
		_g(U.ball(0.14, 6), color, Vector3(0.05, 0.84, 0), Vector3.ZERO, Vector3(1.0, 1.3, 1.0), 1.8)
	elif _has(["goblet"]):
		_g(U.cyl_low(0.26, 0.32, 0.07, 12), gold, Vector3(0, 0.05, 0))
		_g(U.cyl_low(0.06, 0.1, 0.4, 8), gold, Vector3(0, 0.28, 0))
		_g(U.ball(0.1, 8), deep, Vector3(0, 0.3, 0))
		_g(U.cyl_low(0.36, 0.12, 0.46, 12), gold, Vector3(0, 0.72, 0))
		_g(U.cyl_low(0.33, 0.33, 0.03, 12), color, Vector3(0, 0.95, 0), Vector3.ZERO, Vector3.ONE, 1.6)
		for i in range(5):
			var ga: float = TAU * float(i) / 5.0
			_g(U.ball(0.06, 6), color, Vector3(cos(ga) * 0.27, 0.74, sin(ga) * 0.27), Vector3.ZERO, Vector3.ONE, 2.0)
	elif _has(["lantern", "lamp", "jar", "bottle", "globe", "hourglass", "clock"]):
		_g(U.cyl_low(0.3, 0.34, 0.1, 8), deep, Vector3(0, 0.08, 0))
		_g(U.cyl_low(0.24, 0.24, 0.56, 8), pale, Vector3(0, 0.42, 0), Vector3.ZERO, Vector3.ONE, 1.4)
		_g(U.ball(0.14, 8), color, Vector3(0, 0.42, 0), Vector3.ZERO, Vector3(1.0, 1.4, 1.0), 3.0)
		for i in range(4):
			var la: float = TAU * float(i) / 4.0 + 0.4
			_g(U.box(Vector3(0.04, 0.6, 0.04)), deep, Vector3(cos(la) * 0.25, 0.42, sin(la) * 0.25))
		_g(U.cyl_low(0.1, 0.32, 0.2, 8), gold, Vector3(0, 0.8, 0))
		_g(U.cyl_low(0.12, 0.12, 0.03, 10), gold, Vector3(0, 1.0, 0), Vector3(90, 0, 0), Vector3(1.0, 1.0, 1.0))
	elif _has(["sword", "sabre", "dagger", "hook", "tusk", "tooth", "icicle"]):
		_g(U.cyl_low(0.3, 0.36, 0.14, 8), Color(0.4, 0.38, 0.4), Vector3(0, 0.07, 0))
		_g(U.box(Vector3(0.14, 0.9, 0.04)), pale, Vector3(0, 0.6, 0), Vector3.ZERO, Vector3.ONE, 0.6)
		_g(U.cyl_low(0.0, 0.1, 0.2, 4), pale, Vector3(0, 1.15, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.3), 0.6)
		_g(U.box(Vector3(0.5, 0.08, 0.1)), gold, Vector3(0, 1.0 - 0.75, 0))
		_g(U.cyl_low(0.05, 0.05, 0.1, 6), wood, Vector3(0, 0.18, 0))
		_g(U.ball(0.08, 6), color, Vector3(0, 0.25, 0.06), Vector3.ZERO, Vector3.ONE, 2.0)
	elif _has(["scepter", "trident", "flute", "telescope", "spyglass", "horn", "feather", "net", "weathervane", "harp"]):
		_g(U.cyl_low(0.22, 0.3, 0.12, 8), deep, Vector3(0, 0.06, 0))
		_g(U.cyl_low(0.05, 0.06, 1.0, 8), gold, Vector3(0, 0.6, 0), Vector3(0, 0, 12))
		_g(U.ball(0.16, 8), color, Vector3(-0.11, 1.14, 0), Vector3.ZERO, Vector3.ONE, 2.2)
		for side in [-1.0, 1.0]:
			_g(U.cyl_low(0.0, 0.05, 0.3, 5), gold, Vector3(-0.11 + 0.2 * side, 1.22, 0), Vector3(0, 0, -30.0 * side))
		_g(U.cyl_low(0.09, 0.09, 0.06, 8), deep, Vector3(-0.06, 0.92, 0), Vector3(0, 0, 12))
	elif _has(["map", "chart", "ribbon"]):
		_g(U.cyl_low(0.09, 0.09, 0.9, 8), Color(0.93, 0.85, 0.62), Vector3(0, 0.45, 0), Vector3(0, 0, 78))
		_g(U.box(Vector3(0.7, 0.03, 0.5)), Color(0.96, 0.9, 0.7), Vector3(0, 0.36, 0.26), Vector3(-12, 0, -12))
		_g(U.box(Vector3(0.22, 0.035, 0.05)), Color(0.8, 0.15, 0.12), Vector3(0.05, 0.37, 0.3), Vector3(-12, 40, -12), Vector3.ONE, 1.0)
		_g(U.box(Vector3(0.22, 0.035, 0.05)), Color(0.8, 0.15, 0.12), Vector3(0.05, 0.37, 0.3), Vector3(-12, -40, -12), Vector3.ONE, 1.0)
		for x in [-0.46, 0.46]:
			_g(U.ball(0.11, 6), gold, Vector3(x, 0.45 + x * 0.21, 0))
		_g(U.ball(0.1, 6), color, Vector3(-0.2, 0.42, 0.2), Vector3.ZERO, Vector3.ONE, 2.0)
	elif _has(["statue", "idol", "prince", "figurehead", "owl"]):
		_g(U.box(Vector3(0.6, 0.18, 0.6)), Color(0.45, 0.43, 0.46), Vector3(0, 0.09, 0))
		_g(U.ball(0.26, 8), color, Vector3(0, 0.46, 0), Vector3.ZERO, Vector3(1.0, 1.25, 1.0), 0.8)
		_g(U.ball(0.2, 8), color, Vector3(0, 0.88, -0.03), Vector3.ZERO, Vector3.ONE, 0.8)
		_g(U.cyl_low(0.0, 0.07, 0.2, 4), gold, Vector3(0, 0.86, -0.24), Vector3(-90, 0, 0))
		for side in [-1.0, 1.0]:
			_g(U.ball(0.05, 6), Color(0.08, 0.07, 0.1), Vector3(0.09 * side, 0.94, -0.17))
			_g(U.ball(0.12, 6), color.darkened(0.2), Vector3(0.26 * side, 0.5, 0.02), Vector3.ZERO, Vector3(0.5, 1.5, 1.0), 0.8)
			_g(U.cyl_low(0.0, 0.06, 0.16, 4), color.darkened(0.2), Vector3(0.1 * side, 1.1, -0.02), Vector3.ZERO, Vector3.ONE, 0.8)
	elif _has(["mask", "shield", "mirror", "compass", "brooch", "goggles", "comb", "charm", "bell", "conch", "rose"]):
		_g(U.cyl_low(0.2, 0.28, 0.1, 8), Color(0.4, 0.38, 0.4), Vector3(0, 0.05, 0))
		_g(U.cyl_low(0.04, 0.04, 0.3, 6), deep, Vector3(0, 0.25, 0))
		_g(U.cyl_low(0.42, 0.42, 0.08, 14), gold, Vector3(0, 0.78, 0), Vector3(90, 0, 0))
		_g(U.cyl_low(0.34, 0.34, 0.1, 14), color, Vector3(0, 0.78, 0), Vector3(90, 0, 0), Vector3.ONE, 1.2)
		_g(U.ball(0.1, 6), pale, Vector3(0, 0.78, -0.07), Vector3.ZERO, Vector3.ONE, 2.0)
		_g(U.ball(0.1, 6), pale, Vector3(0, 0.78, 0.07), Vector3.ZERO, Vector3.ONE, 2.0)
		for i in range(8):
			var ma: float = TAU * float(i) / 8.0
			_g(U.ball(0.045, 5), deep, Vector3(cos(ma) * 0.42, 0.78 + sin(ma) * 0.42, 0))
	elif _has(["ring", "earring"]):
		_g(U.box(Vector3(0.5, 0.2, 0.5)), Color(0.35, 0.12, 0.2), Vector3(0, 0.1, 0))
		for i in range(12):
			var ra: float = TAU * float(i) / 12.0
			_g(U.ball(0.07, 6), gold, Vector3(cos(ra) * 0.28, 0.58 + sin(ra) * 0.28, 0))
		_g(U.ball(0.16, 6), color, Vector3(0, 0.94, 0), Vector3.ZERO, Vector3(1.0, 1.2, 1.0), 2.4)
	elif _has(["pearl", "egg", "sun", "core"]):
		# A glowing ball resting in an open shell
		_g(U.ball(0.42, 10), Color(0.95, 0.85, 0.8), Vector3(0, 0.12, 0), Vector3.ZERO, Vector3(1.0, 0.3, 1.0))
		_g(U.ball(0.42, 10), Color(0.9, 0.75, 0.75), Vector3(0, 0.45, 0.32), Vector3(70, 0, 0), Vector3(1.0, 0.25, 1.0))
		_g(U.ball(0.3, 12), color, Vector3(0, 0.46, 0), Vector3.ZERO, Vector3.ONE, 2.0)
		_g(U.ball(0.08, 6), Color.WHITE, Vector3(-0.1, 0.6, -0.2), Vector3.ZERO, Vector3.ONE, 2.5)
	else:
		# A big cut jewel on a golden stand
		_g(U.cyl_low(0.26, 0.34, 0.12, 8), deep, Vector3(0, 0.06, 0))
		_g(U.cyl_low(0.18, 0.22, 0.12, 8), gold, Vector3(0, 0.18, 0))
		_g(U.cyl_low(0.34, 0.0, 0.42, 6), color, Vector3(0, 0.5, 0), Vector3.ZERO, Vector3.ONE, 1.8)
		_g(U.cyl_low(0.2, 0.34, 0.16, 6), pale, Vector3(0, 0.79, 0), Vector3.ZERO, Vector3.ONE, 1.8)
		for i in range(3):
			var ja: float = TAU * float(i) / 3.0
			_g(U.cyl_low(0.0, 0.05, 0.3, 4), gold, Vector3(cos(ja) * 0.26, 0.36, sin(ja) * 0.26), Vector3(0, 0, 0))
	U.baked(gem, U.merge(parts))
	parts = []
