extends CharacterBody3D
# Crew ashore. As a recruit (hired = false) the crew member waits at a spot
# until Max hires them. Big Otto, once hired, follows Max and hauls any
# treasure that is lying in the open back to the ship by himself.

const U = preload("res://scripts/util.gd")
const GRAVITY = 22.0

var main
var crew_id: String = ""
var crew_name: String = ""
var cost: int = 0
var pitch_line: String = ""
var hired: bool = false
var coat: Color = Color(0.2, 0.4, 0.8)

var state: String = "idle"
var target = null
var look_timer: float = 0.0
var anim_time: float = 0.0
var model: Node3D
var sign_label: Label3D
var go_prev: Vector3 = Vector3.ZERO  # for noticing when something blocks the way
var go_stuck: float = 0.0
var go_dodge: float = 0.0
var go_side: float = 1.0
var go_tries: int = 0
var go_free: float = 0.0


func _ready() -> void:
	collision_layer = 16
	collision_mask = 1
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	model = U.person(self, coat)
	# A few of the crew carry the tool of their trade, held in the hand so it swings with the arm
	var wood: Color = Color(0.5, 0.28, 0.12)
	var arms: Array = model.get_meta("limbs")
	if crew_id == "fiddler":
		# The fiddle hangs by its neck from one hand, the bow from the other
		U.baked(arms[2], U.merge([
			[U.cyl_low(0.035, 0.035, 0.42, 6), Color(0.2, 0.12, 0.06), U.xf(Vector3(0, -0.72, -0.13))],
			[U.ball(1.0, 10), wood, U.xf(Vector3(0, -0.98, -0.13), Vector3.ZERO, Vector3(0.15, 0.17, 0.08))],
			[U.ball(1.0, 10), wood, U.xf(Vector3(0, -1.2, -0.13), Vector3.ZERO, Vector3(0.2, 0.24, 0.09))]]))
		U.baked(arms[3], U.merge([
			[U.cyl_low(0.02, 0.02, 0.85, 5), Color(0.92, 0.88, 0.72), U.xf(Vector3(0, -0.85, -0.3), Vector3(40, 0, 0))]]))
	elif crew_id == "cook":
		# A tall white hat and a ladle
		U.baked(model, U.merge([
			[U.cyl_low(0.27, 0.24, 0.3, 10), Color(0.97, 0.97, 0.95), U.xf(Vector3(0, 2.02, 0))],
			[U.ball(1.0, 10), Color(0.97, 0.97, 0.95), U.xf(Vector3(0, 2.2, 0), Vector3.ZERO, Vector3(0.33, 0.2, 0.33))]]))
		U.baked(arms[3], U.merge([
			[U.cyl_low(0.025, 0.025, 0.6, 5), Color(0.75, 0.75, 0.78), U.xf(Vector3(0, -0.8, -0.2), Vector3(35, 0, 0))],
			[U.ball(1.0, 8), Color(0.75, 0.75, 0.78), U.xf(Vector3(0, -1.03, -0.37), Vector3.ZERO, Vector3(0.1, 0.07, 0.1))]]))
	elif crew_id == "navigator":
		# A rolled sea chart
		U.baked(arms[3], U.merge([
			[U.cyl_low(0.06, 0.06, 0.6, 8), Color(0.93, 0.87, 0.68), U.xf(Vector3(0, -0.62, -0.1), Vector3(80, 0, 0))],
			[U.cyl_low(0.065, 0.065, 0.08, 8), Color(0.75, 0.2, 0.2), U.xf(Vector3(0, -0.62, -0.1), Vector3(80, 0, 0))]]))
	elif crew_id == "lookout":
		# A brass spyglass
		U.baked(arms[3], U.merge([
			[U.cyl_low(0.05, 0.065, 0.42, 8), Color(0.85, 0.65, 0.2), U.xf(Vector3(0, -0.62, -0.18), Vector3(85, 0, 0))],
			[U.cyl_low(0.04, 0.05, 0.3, 8), Color(0.3, 0.22, 0.15), U.xf(Vector3(0, -0.6, -0.5), Vector3(85, 0, 0))]]))
	elif crew_id == "shipwright":
		# A hammer
		U.baked(arms[3], U.merge([
			[U.cyl_low(0.03, 0.03, 0.55, 6), wood, U.xf(Vector3(0, -0.78, -0.17), Vector3(35, 0, 0))],
			[U.cyl_low(0.07, 0.07, 0.24, 8), Color(0.45, 0.46, 0.5), U.xf(Vector3(0, -0.99, -0.33), Vector3(35, 0, 90))]]))
	elif crew_id == "medic":
		# A white doctor's case with a red cross, carried by its handle
		var red: Color = Color(0.85, 0.12, 0.12)
		U.baked(arms[3], U.merge([
			[U.ball(1.0, 10), Color(0.97, 0.97, 0.95), U.xf(Vector3(0, -0.92, -0.02), Vector3.ZERO, Vector3(0.13, 0.19, 0.26))],
			[U.ball(1.0, 8), red, U.xf(Vector3(-0.125, -0.92, -0.02), Vector3.ZERO, Vector3(0.02, 0.11, 0.035))],
			[U.ball(1.0, 8), red, U.xf(Vector3(-0.125, -0.92, -0.02), Vector3.ZERO, Vector3(0.02, 0.035, 0.11))],
			[U.ball(1.0, 8), red, U.xf(Vector3(0.125, -0.92, -0.02), Vector3.ZERO, Vector3(0.02, 0.11, 0.035))],
			[U.ball(1.0, 8), red, U.xf(Vector3(0.125, -0.92, -0.02), Vector3.ZERO, Vector3(0.02, 0.035, 0.11))]]))
	elif crew_id == "otto":
		# Big Otto carries a keg under one arm
		U.baked(arms[2], U.merge([
			[U.cyl_low(0.2, 0.2, 0.5, 10), wood, U.xf(Vector3(0.02, -0.5, -0.26), Vector3(90, 0, 0))],
			[U.cyl_low(0.205, 0.205, 0.05, 10), Color(0.3, 0.3, 0.33), U.xf(Vector3(0.02, -0.5, -0.4), Vector3(90, 0, 0))],
			[U.cyl_low(0.205, 0.205, 0.05, 10), Color(0.3, 0.3, 0.33), U.xf(Vector3(0.02, -0.5, -0.12), Vector3(90, 0, 0))]]))
	elif crew_id == "fisher":
		# The rod stands in her hand, with the line and a red float hanging from its tip
		U.baked(arms[3], U.merge([
			[U.cyl_low(0.03, 0.045, 2.3, 6), wood, U.xf(Vector3(0, 0.3, -0.27), Vector3(-9, 0, 0))],
			[U.cyl_low(0.008, 0.008, 1.0, 4), Color(0.95, 0.95, 0.95), U.xf(Vector3(0, 0.93, -0.46))],
			[U.ball(1.0, 8), Color(0.9, 0.2, 0.15), U.xf(Vector3(0, 0.42, -0.46), Vector3.ZERO, Vector3(0.08, 0.08, 0.08))]]))
	if hired:
		model.scale = Vector3(1.25, 1.25, 1.25)
		sign_label = U.label3d(self, crew_name, Vector3(0, 2.9, 0), 48, Color(0.8, 1.0, 0.8))
	else:
		sign_label = U.label3d(self, crew_name + "\n" + pitch_line + "\nPress E: hire for " + str(cost) + " gold",
			Vector3(0, 2.9, 0), 32, Color(1.0, 0.95, 0.6))
	sign_label.visibility_range_end = 12.0


# Keep the label the same size on screen when the camera is close.
func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or sign_label == null:
		return
	var d: float = cam.global_position.distance_to(sign_label.global_position)
	sign_label.pixel_size = 0.01 * clampf(d / 9.0, 0.15, 1.0)
	# Don't draw over the control list in the top right corner
	var size: Vector2 = get_viewport().get_visible_rect().size
	var at: Vector2 = cam.unproject_position(sign_label.global_position)
	var over_list: bool = main.hud.help_shown and at.x > size.x * 0.42 and at.y < size.y * 0.55
	# ... or over the status lines in the top left
	if at.x < size.x * 0.56 and at.y < size.y * 0.36:
		over_list = true
	sign_label.modulate.a = 0.0 if over_list else 1.0
	sign_label.outline_modulate.a = sign_label.modulate.a


func _go(dest: Vector3, speed: float, stop_dist: float, delta: float) -> float:
	var to: Vector3 = dest - global_position
	to.y = 0.0
	var d: float = to.length()
	if d > 0.01:
		var dir: Vector3 = to / d
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 8.0 * delta))
		if d > stop_dist and speed > 0.0:
			# Blocked by a boulder, tree or rock? Step sideways around it, a little longer each
			# time it does not work, and try the other side after two goes.
			var moved: float = Vector2(global_position.x - go_prev.x, global_position.z - go_prev.z).length()
			if delta > 0.0 and moved < speed * delta * 0.3:
				go_stuck += delta
				go_free = 0.0
			else:
				go_stuck = maxf(0.0, go_stuck - delta * 2.0)
				go_free += delta
				if go_free > 2.5:
					go_tries = 0
			if go_stuck > 0.3 and go_dodge <= 0.0:
				go_tries += 1
				go_dodge = 0.8 + 0.5 * float(mini(go_tries, 5))
				if go_tries % 2 == 1:
					go_side = -go_side
				go_stuck = 0.0
			if go_dodge > 0.0:
				go_dodge -= delta
				var side: Vector3 = Vector3(-dir.z, 0.0, dir.x) * go_side
				dir = (side + dir * 0.2).normalized()
			velocity.x = dir.x * speed
			velocity.z = dir.z * speed
		else:
			go_stuck = 0.0
	go_prev = global_position
	return d


func _physics_process(delta: float) -> void:
	anim_time += delta
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	if not hired:
		# Recruits turn to face Max when he is near
		var to_player: Vector3 = main.player.global_position - global_position
		if to_player.length() < 12.0:
			_go(main.player.global_position, 0.0, 999.0, delta)
		move_and_slide()
		return

	if state == "idle":
		var gap: float = _go(main.player.global_position, 6.5 if go_tries < 2 else 8.0, 5.0, delta)
		if gap > 40.0 or (gap > 14.0 and go_tries >= 7):
			# Hopelessly stuck or left far behind: catch up beside Max
			global_position = main.player.global_position + Vector3(1.8, 0.5, 1.8)
			go_tries = 0
			go_dodge = 0.0
		look_timer -= delta
		if look_timer <= 0.0:
			look_timer = 0.5
			target = _find_treasure()
			if target != null:
				state = "fetch"
	elif state == "fetch":
		if target == null or not is_instance_valid(target) or target.state != "ready":
			target = null
			state = "idle"
		else:
			var d: float = _go(target.global_position, 6.5, 1.5, delta)
			if d <= 1.8:
				target.pick_up()
				state = "carry"
	elif state == "carry":
		if target == null or not is_instance_valid(target):
			target = null
			state = "idle"
		else:
			var d2: float = _go(main.cargo_pos, 4.5, 1.8, delta)
			if d2 <= 2.0:
				var done = target
				target = null
				state = "idle"
				done.deliver()

	move_and_slide()
	main.clamp_to_island(self)
	if target != null and state == "carry" and is_instance_valid(target):
		target.global_position = global_position + Vector3(0, 2.5, 0)
	var moving: bool = Vector2(velocity.x, velocity.z).length() > 0.5
	if moving:
		U.swing(model.get_meta("limbs"), anim_time, 0.6)
	else:
		U.swing(model.get_meta("limbs"), 0.0, 0.0)


func _find_treasure():
	var best = null
	var best_d: float = 30.0
	for t in main.treasures:
		if not is_instance_valid(t) or t.state != "ready" or not t.gem.visible:
			continue
		if main.dog.target == t or t.weight > 0:
			continue
		var d: float = t.global_position.distance_to(main.player.global_position)
		if d >= best_d:
			continue
		if main.creature_near(t.global_position, 8.0):
			continue
		best_d = d
		best = t
	return best
