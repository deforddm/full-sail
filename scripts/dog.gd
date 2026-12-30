extends CharacterBody3D
# Biscuit, Max's first mate. Follows, sniffs out buried treasure, digs,
# smashes boulders, carries treasure to the ship, and fights creatures.

const U = preload("res://scripts/util.gd")
const Look = preload("res://scripts/look.gd")
const RUN_SPEED = 10.0

var go_prev: Vector3 = Vector3.ZERO  # for noticing when something blocks the way
var go_stuck: float = 0.0
var go_dodge: float = 0.0
var go_side: float = 1.0
var go_tries: int = 0
var go_free: float = 0.0
const BASE_HP = 6
const GRAVITY = 22.0

var main
var state: String = "follow"
var target = null
var carrying = null
var max_hp: int = BASE_HP
var carry_speed: float = 5.5
var hp: int = BASE_HP
var work_timer: float = 0.0
var attack_timer: float = 0.0
var anim_time: float = 0.0
var paw_walked: float = 0.0
var paw_count: int = 0
var sniffing: bool = false
var no_defend: float = 0.0  # after a whistle he does not turn round to fight
var hit_recent: float = 0.0  # seconds since a creature last bit him, counted down
var model: Node3D
var sink: Node3D = null
var wade: float = 0.0
var wet_time: float = 0.0
var shake_time: float = 0.0
var shakes: int = 0
var bark: Label3D
var tail: MeshInstance3D
var still_time: float = 0.0
var cheer_time: float = 0.0
var sat_logged: bool = false
var legs: Array = []
var extras: Node3D = null

# Deckhands reuse this script: they follow Max in rows and take the same orders.
var is_helper: bool = false
static var ring_said: bool = false
var helper_index: int = 0
const TALENTS: Array = ["Swift (teal coat): lands blows faster", "Tough (purple): takes five knocks before resting", "Strong (green): carries treasure faster",
	"Lucky (yellow): shakes coins loose in a fight", "Brave (red): hits bosses twice as hard", "Swift (blue): lands blows faster"]
var rest_timer: float = 0.0
var trick: String = ""  # the trick Biscuit is showing off after a pat: spin, roll or jump
var trick_time: float = 0.0
const TRICK_SECS: float = 0.9
var hero_dest: Vector3 = Vector3.INF  # set while this deckhand runs to a hazard chest


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = 0.45
	cs.shape = shape
	cs.position.y = 0.45
	add_child(cs)
	if is_helper:
		max_hp = 3
		hp = 3
		carry_speed = 5.0
		var coats: Array = [Color(0.2, 0.6, 0.65), Color(0.6, 0.3, 0.6), Color(0.3, 0.6, 0.3),
			Color(0.75, 0.6, 0.2), Color(0.7, 0.3, 0.3), Color(0.35, 0.4, 0.75)]
		model = U.person(self, coats[helper_index % coats.size()])
		model.scale = Vector3(0.85, 0.85, 0.85)
		sink = Node3D.new()  # deckhands wade a little way out too
		add_child(sink)
		remove_child(model)
		sink.add_child(model)
		# Every deckhand has a talent of their own, by the colour of their coat
		if helper_index % 6 == 1:
			max_hp = 5
			hp = 5
		elif helper_index % 6 == 2:
			carry_speed = 6.5
	else:
		model = Node3D.new()
		sink = Node3D.new()  # lowers Biscuit when he paddles in the shallows, whatever his pose
		add_child(sink)
		sink.add_child(model)
		_build_model()
	bark = U.label3d(self, "!", Vector3(0, 1.9, 0), 120, Color(1.0, 0.9, 0.2))
	bark.visible = false


# Biscuit grows a little and earns gear as he levels up.
func dress(level: int) -> void:
	if is_helper:
		return
	if extras != null:
		extras.queue_free()
	extras = Node3D.new()
	model.add_child(extras)
	var grow: float = 1.0 + 0.06 * float(level - 1)
	model.scale = Vector3(grow, grow, grow)
	var gold: Color = Color(1.0, 0.82, 0.15)
	if level >= 2:
		# A gold tag on the bandana
		U.mesh(extras, U.sphere(0.12), gold, Vector3(0, 0.64, -0.5), Vector3.ZERO, 0.8)
	if level >= 3:
		# Spiked collar studs
		for x in [-0.2, 0.0, 0.2]:
			U.mesh(extras, U.cyl(0.0, 0.07, 0.18), Color(0.92, 0.92, 1.0), Vector3(x, 0.92, -0.42), Vector3.ZERO, 0.5)
	if level >= 4:
		# A little blue cape
		U.mesh(extras, U.box(Vector3(0.52, 0.04, 0.8)), Color(0.15, 0.3, 0.8), Vector3(0, 0.85, 0.1))
		U.mesh(extras, U.box(Vector3(0.04, 0.34, 0.8)), Color(0.15, 0.3, 0.8), Vector3(-0.27, 0.7, 0.1))
		U.mesh(extras, U.box(Vector3(0.04, 0.34, 0.8)), Color(0.15, 0.3, 0.8), Vector3(0.27, 0.7, 0.1))
		U.mesh(extras, U.box(Vector3(0.5, 0.04, 0.3)), Color(0.15, 0.3, 0.8), Vector3(0, 0.78, 0.6), Vector3(-35, 0, 0))
	if level >= 5:
		# A captain's hat
		U.mesh(extras, U.cyl(0.24, 0.24, 0.05), Color(0.1, 0.1, 0.2), Vector3(0, 1.2, -0.6))
		U.mesh(extras, U.cyl(0.14, 0.16, 0.14), Color(0.1, 0.1, 0.2), Vector3(0, 1.28, -0.6))
		U.mesh(extras, U.sphere(0.07), gold, Vector3(0, 1.28, -0.77), Vector3.ZERO, 0.8)
	if level >= 6:
		# Golden paws
		for x in [-0.18, 0.18]:
			for z in [-0.35, 0.35]:
				U.mesh(extras, U.box(Vector3(0.16, 0.1, 0.16)), gold, Vector3(x, 0.05, z), Vector3.ZERO, 0.6)


func _build_model() -> void:
	var fur: Color = Color(0.87, 0.63, 0.35)
	var cream: Color = Color(0.98, 0.9, 0.74)
	var dark: Color = Color(0.45, 0.28, 0.14)
	var black: Color = Color(0.08, 0.08, 0.08)
	# Body runs along Z. The head is at -Z, which is forward.
	var body: MeshInstance3D = U.mesh(model, U.sphere(0.34), fur, Vector3(0, 0.62, 0.02))
	body.scale = Vector3(0.86, 0.8, 1.55)
	var chest: MeshInstance3D = U.mesh(model, U.sphere(0.27), cream, Vector3(0, 0.55, -0.3))
	chest.scale = Vector3(0.9, 0.85, 0.85)
	var saddle_patch: MeshInstance3D = U.mesh(model, U.sphere(0.3), dark, Vector3(0, 0.7, 0.18))
	saddle_patch.scale = Vector3(0.8, 0.62, 1.0)
	# Head, muzzle, nose and tongue
	var head: Vector3 = Vector3(0, 0.95, -0.62)
	U.mesh(model, U.sphere(0.33), fur, head)
	var muzzle: MeshInstance3D = U.mesh(model, U.sphere(0.18), cream, head + Vector3(0, -0.09, -0.26))
	muzzle.scale = Vector3(1.05, 0.8, 1.15)
	U.mesh(model, U.sphere(0.07), black, head + Vector3(0, -0.04, -0.46))
	U.mesh(model, U.box(Vector3(0.09, 0.03, 0.12)), Color(1.0, 0.5, 0.55), head + Vector3(0, -0.2, -0.36), Vector3(20, 0, 0))
	for side in [-1.0, 1.0]:
		var eye: MeshInstance3D = U.mesh(model, U.sphere(0.08), Color(1.0, 1.0, 1.0), head + Vector3(0.13 * side, 0.08, -0.27))
		eye.scale = Vector3(1.0, 1.1, 0.6)
		U.mesh(model, U.sphere(0.05), black, head + Vector3(0.13 * side, 0.075, -0.31))
		U.mesh(model, U.sphere(0.017), Color(1.0, 1.0, 1.0), head + Vector3(0.13 * side - 0.015, 0.1, -0.35), Vector3.ZERO, 0.6)
		# Floppy ears
		U.mesh(model, U.box(Vector3(0.12, 0.34, 0.22)), dark, head + Vector3(0.31 * side, 0.02, 0.03), Vector3(0, 0, 16.0 * side))
	# A dark patch round one eye
	var patch: MeshInstance3D = U.mesh(model, U.sphere(0.13), dark, head + Vector3(0.13, 0.09, -0.2))
	patch.scale = Vector3(1.0, 1.0, 0.75)
	# Four legs that trot, with cream paws
	legs = []
	for x in [-0.18, 0.18]:
		for z in [-0.35, 0.35]:
			var leg: Node3D = U.limb(model, Vector3(x, 0.42, z), Vector3(0.15, 0.34, 0.15), fur)
			U.mesh(leg, U.box(Vector3(0.17, 0.11, 0.2)), cream, Vector3(0, -0.36, -0.02))
			legs.append(leg)
	# Red bandana
	U.mesh(model, U.box(Vector3(0.54, 0.12, 0.2)), Color(0.88, 0.1, 0.1), Vector3(0, 0.78, -0.42))
	U.mesh(model, U.box(Vector3(0.2, 0.2, 0.06)), Color(0.88, 0.1, 0.1), Vector3(0, 0.66, -0.54), Vector3(20, 0, 45))
	tail = U.mesh(model, U.box(Vector3(0.1, 0.1, 0.45)), dark, Vector3(0, 0.86, 0.62), Vector3(-40, 0, 0))  # root inside the rump, tip up and back
	U.mesh(tail, U.sphere(0.085), cream, Vector3(0, 0, 0.22))


# Legs swing in diagonal pairs, like a real trot.
func do_trick(which: String) -> void:
	trick = which
	trick_time = TRICK_SECS
	still_time = 0.0


# Tricks are drawn on top of whatever else he is doing, after the usual walk has set his pose.
func _process(delta: float) -> void:
	if trick == "":
		return
	trick_time -= delta
	var p: float = clampf(1.0 - trick_time / TRICK_SECS, 0.0, 1.0)
	if trick_time <= 0.0:
		trick = ""
		model.rotation.y = 0.0
		model.rotation.z = 0.0
		return
	if trick == "spin":
		model.rotation.y = p * TAU * 2.0
		model.position.y += sin(p * PI) * 0.25
	elif trick == "roll":
		model.rotation.z = p * TAU
		model.position.y += (1.0 - cos(p * TAU)) * 0.85  # he turns about his middle, not his paws
	else:
		model.position.y += sin(p * PI) * 1.3
		model.rotation.x = -sin(p * TAU) * 0.5


func _trot(amount: float, rate: float) -> void:
	if legs.size() < 4:
		return
	var a: float = sin(anim_time * rate) * amount
	legs[0].rotation.x = a
	legs[3].rotation.x = a
	legs[1].rotation.x = -a
	legs[2].rotation.x = -a


func can_carry_rider() -> bool:
	return state == "follow" and carrying == null


func command(new_target) -> void:
	if state == "tired":
		if not is_helper:
			main.hud.message("Biscuit is worn out. Toss a snack with F!", 3.0)
		return
	if carrying != null:
		_drop()
	target = new_target
	state = "goto"


# A creature bit Biscuit while he was just following: he stands up for himself.
func fight_back(attacker) -> void:
	if is_helper or state != "follow" or no_defend > 0.0 or main.player.riding:
		return
	if attacker.big > 1.6:
		return  # a boss is Max's call: Biscuit waits for the click
	if main.tutorial_step < 7:
		return  # the crab lesson has to be Max's own click
	command(attacker)


func recall() -> void:
	no_defend = 5.0  # called back: he comes, even if something is nipping at him
	if carrying != null:
		_drop()
	target = null
	if state != "tired":
		state = "follow"


func set_active(active: bool) -> void:
	visible = active
	set_physics_process(active)
	carrying = null
	target = null
	velocity = Vector3.ZERO
	if state != "tired":
		state = "follow"


func heal() -> void:
	hp = max_hp
	if state == "tired":
		state = "follow"


func can_be_hit() -> bool:
	return state != "tired"


func take_hit(amount: int, _from_pos: Vector3) -> void:
	if state == "tired":
		return
	if not is_helper and hit_recent > 1.3:
		return  # a pack cannot bite him more than once in the same moment
	if not is_helper:
		amount = mini(amount, 1)  # like Max, one point at a time even from the big ones
	hp -= amount
	hit_recent = 2.5
	if hp <= 0:
		hp = 0
		if carrying != null:
			_drop()
		target = null
		state = "tired"
		if is_helper:
			rest_timer = 15.0
			if main.crew.has("shipwright"):
				rest_timer = 7.0
			main.hud.message("A deckhand is worn out and sits down for a rest.", 3.0)
		else:
			main.hud.message("Biscuit is worn out! Toss a snack with F.", 4.0)
			main.tip("pet", "petting Biscuit with T gives him a little energy, and the cook's stew helps too.")


func status_text() -> String:
	if state == "tired":
		return "worn out, needs a snack"
	if state == "goto":
		return "on the way"
	if state == "work":
		return "working"
	if state == "carry":
		return "hauling treasure to the ship"
	if state == "fight":
		return "fighting"
	if hit_recent > 0.0:
		return "under attack! Left-click the creature or whistle with Q"
	if main.player.riding:
		return "giving Max a ride"
	if sniffing:
		return "smells buried treasure!"
	return "following"


func _drop() -> void:
	if carrying != null and is_instance_valid(carrying):
		carrying.drop(Vector3(global_position.x, 0.0, global_position.z))
	carrying = null


func _target_ok() -> bool:
	return target != null and is_instance_valid(target) and target.is_targetable()


func _go(dest: Vector3, speed: float, stop_dist: float, delta: float) -> float:
	var to: Vector3 = dest - global_position
	to.y = 0.0
	var d: float = to.length()
	if d > 0.01:
		var dir: Vector3 = to / d
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 10.0 * delta))
		if d > stop_dist:
			# Blocked by a tree or rock? Step sideways around it for a moment.
			var moved: float = Vector2(global_position.x - go_prev.x, global_position.z - go_prev.z).length()
			if delta > 0.0 and moved < speed * delta * 0.3:
				go_stuck += delta
				go_free = 0.0
			else:
				go_stuck = maxf(0.0, go_stuck - delta * 2.0)
				go_free += delta
				if go_free > 2.5:
					go_tries = 0
			if go_stuck > 0.35 and go_dodge <= 0.0:
				# A little longer each time it does not work; the other side after two goes
				go_tries += 1
				go_dodge = 0.6 + 0.45 * float(mini(go_tries, 5))
				if go_tries % 2 == 1:
					go_side = -go_side
				go_stuck = 0.0
			if go_dodge > 0.0:
				go_dodge -= delta
				var side: Vector3 = Vector3(-dir.z, 0.0, dir.x) * go_side
				dir = (side + dir * 0.25).normalized()
			velocity.x = dir.x * speed
			velocity.z = dir.z * speed
		else:
			go_stuck = 0.0
	go_prev = global_position
	return d


func _physics_process(delta: float) -> void:
	anim_time += delta
	if not is_helper and is_on_floor():
		# Biscuit leaves little paw prints
		var pace: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
		if pace.length() > 1.5:
			paw_walked += pace.length() * delta
			if paw_walked > 0.55:
				paw_walked = 0.0
				paw_count += 1
				if wade > 0.16:
					main.player._ripple(global_position)
					if not main.has_meta("dog_paddle"):
						main.set_meta("dog_paddle", true)
						print("WADE Biscuit paddles, depth ", snappedf(wade, 0.01))
				elif wade <= 0.0:
					main.player._footprint(pace, global_position, true)
				if paw_count == 10:
					print("PAWPRINT 10")
	hit_recent = maxf(0.0, hit_recent - delta)
	no_defend = maxf(0.0, no_defend - delta)
	attack_timer -= delta
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	sniffing = false

	if hero_dest != Vector3.INF:
		_go(hero_dest, 9.0, 0.8, delta)
		_trot(1.0, 16.0)
		move_and_slide()
		return

	if main.player.riding and not is_helper:
		# Max is on Biscuit's back: go exactly where he goes.
		global_position = main.player.global_position
		rotation.y = main.player.model.rotation.y
		velocity = main.player.velocity
		model.rotation.x = 0.0
		model.position.y = absf(sin(anim_time * 14.0)) * 0.1
		bark.visible = false
		tail.rotation.y = sin(anim_time * 14.0) * 0.6
		_trot(0.7, 14.0)
		return

	if state == "follow" or state == "tired":
		_do_follow(delta)
	elif state == "goto":
		_do_goto(delta)
	elif state == "work":
		_do_work(delta)
	elif state == "carry":
		_do_carry(delta)
	elif state == "fight":
		_do_fight(delta)

	var falling: float = velocity.y
	var was_up: bool = not is_on_floor()
	move_and_slide()
	if was_up and is_on_floor() and falling < -4.0:
		# back down from a hop: a small puff of dust at the feet
		Look.puff(get_parent(), global_position + Vector3(0, 0.1, 0), main.player._dust_color(), 4)
		if not main.has_meta("crew_puff"):
			main.set_meta("crew_puff", true)
			print("LANDING crew puff, helper ", is_helper)
	# Biscuit paddles out after Max; the deckhands wade in up to their knees
	main.clamp_to_island(self, 0.0 if (sink == null or main.player.riding) else (7.5 if is_helper else main.player.WADE_OUT))
	if sink != null:
		var out: float = Vector2(global_position.x, global_position.z).length() - (main.island_radius + 3.0)
		var on_dock: bool = absf(global_position.x) < 1.7 and global_position.z > 0.0
		wade = 0.0 if (on_dock or main.mode != "island") else (clampf(out * 0.13, 0.0, 0.4) if is_helper else clampf(out * 0.0825, 0.0, 0.5))
		sink.position.y = -wade
		if is_helper and wade > 0.12 and Vector2(velocity.x, velocity.z).length() > 1.5:
			paw_walked += Vector2(velocity.x, velocity.z).length() * delta
			if paw_walked > 0.9:
				paw_walked = 0.0
				main.player._ripple(global_position)
				if not main.has_meta("crew_wade"):
					main.set_meta("crew_wade", true)
					print("WADE deckhand wades, depth ", snappedf(wade, 0.01))
		# back on dry sand after a paddle, Biscuit shakes himself dry
		if wade > 0.15:
			wet_time += delta
		elif wade <= 0.0 and wet_time > 1.5 and not is_helper:
			wet_time = 0.0
			shake_time = 1.0
			Look.puff(get_parent(), global_position + Vector3(0, 0.7, 0), Color(0.8, 0.93, 1.0), 10)
			main.sfx.play("splash", 0.2, 10.0)
			shakes += 1
			if shakes == 1:
				print("WADE Biscuit shakes dry")
		if shake_time > 0.0:
			shake_time = maxf(0.0, shake_time - delta)
			sink.rotation.z = sin(shake_time * 42.0) * 0.28 * minf(1.0, shake_time * 2.5)
			if shake_time < 0.5 and shake_time + delta >= 0.5:
				Look.puff(get_parent(), global_position + Vector3(0, 0.7, 0), Color(0.8, 0.93, 1.0), 8)
	if global_position.y < -3.0:
		global_position = main.player.global_position + Vector3(1.0, 0.5, 1.0)
		velocity = Vector3.ZERO
	if carrying != null and is_instance_valid(carrying):
		carrying.global_position = global_position + Vector3(0, 1.15, 0)

	bark.visible = sniffing
	var moving: bool = Vector2(velocity.x, velocity.z).length() > 0.5
	if is_helper:
		if state == "tired":
			model.position.y = -0.35
			U.swing(model.get_meta("limbs"), 0.0, 0.0)
		elif moving or state == "work":
			model.position.y = 0.0
			U.swing(model.get_meta("limbs"), anim_time, 0.6)
		else:
			model.position.y = 0.0
			U.swing(model.get_meta("limbs"), 0.0, 0.0)
			# A waiting deckhand does not stand like a statue: now and then one waves at the captain.
			still_time += get_physics_process_delta_time()
			var beat: float = fmod(still_time + float(helper_index) * 2.3, 9.0)
			if still_time > 3.0 and beat < 1.4:
				var arm: Node3D = model.get_meta("limbs")[2]
				arm.rotation.x = 2.7
				arm.rotation.z = sin(beat * 14.0) * 0.35
				if not sat_logged:
					sat_logged = true
					print("DECKHAND waves, helper ", helper_index)
			else:
				model.get_meta("limbs")[2].rotation.z = 0.0
		if moving or state == "work" or state == "tired":
			still_time = 0.0
			model.get_meta("limbs")[2].rotation.z = 0.0
		if cheer_time > 0.0:
			# both arms straight up, waving, while the crew celebrates
			cheer_time -= get_physics_process_delta_time()
			var arms: Array = model.get_meta("limbs")
			arms[2].rotation.x = 2.9
			arms[3].rotation.x = 2.9
			arms[2].rotation.z = sin(anim_time * 16.0) * 0.3
			arms[3].rotation.z = -sin(anim_time * 16.0) * 0.3
			if cheer_time <= 0.0:
				arms[2].rotation.z = 0.0
				arms[3].rotation.z = 0.0
		return
	if state == "work":
		model.position.y = absf(sin(anim_time * 18.0)) * 0.12
		model.rotation.x = -0.35
		_trot(0.5, 18.0)
	elif moving:
		model.position.y = absf(sin(anim_time * 12.0)) * 0.1
		model.rotation.x = 0.0
		_trot(0.7, 12.0)
	else:
		model.position.y = 0.0
		model.rotation.x = 0.0
		_trot(0.0, 1.0)
	# After three quiet seconds Biscuit sits down, like a real dog waiting for his captain.
	if moving or state != "follow":
		still_time = 0.0
	else:
		still_time += get_physics_process_delta_time()
	var sit: float = clampf((still_time - 3.0) * 3.0, 0.0, 1.0)
	if main._arg("--sit") and anim_time > 4.0:
		sit = 1.0  # test hook: hold the sitting pose so a picture can show it
		still_time = 10.0
		_trot(0.0, 1.0)
	if sit > 0.0:
		model.rotation.x = 0.42 * sit
		model.position.y = -0.16 * sit
		if not sat_logged and sit >= 1.0:
			sat_logged = true
			print("BISCUIT sits after ", snappedf(still_time, 0.1), " s")
			var to_max: Vector3 = main.player.global_position - global_position
			to_max.y = 0.0
			var side_on: Vector3 = Vector3(-to_max.z, 0.0, to_max.x).normalized() * 3.2 - to_max.normalized() * 0.8
			main.test_view("biscuit_sit", global_position + side_on + Vector3(0, 1.0, 0), global_position + Vector3(0, 0.6, 0), 0.1)
	var wag: float = 12.0
	if state == "tired":
		wag = 2.0
	tail.rotation.y = sin(anim_time * wag) * 0.6


func _do_follow(delta: float) -> void:
	var player_pos: Vector3 = main.player.global_position
	var dist: float = global_position.distance_to(player_pos)
	if is_helper and state == "tired":
		rest_timer -= delta
		if rest_timer <= 0.0:
			heal()
		return
	if dist > 45.0:
		global_position = player_pos + Vector3(1.5, 0.5, 1.5)
		return
	if is_helper:
		# Fan out in a V behind Max
		var facing: float = main.player.model.rotation.y
		var back: Vector3 = Vector3(0, 0, 1).rotated(Vector3.UP, facing)
		var side: Vector3 = Vector3(1, 0, 0).rotated(Vector3.UP, facing)
		var row: float = float(helper_index / 2) + 1.0
		var col: float = -1.0
		if helper_index % 2 == 1:
			col = 1.0
		# A wide V, so nobody stands between Max and the camera
		var slot: Vector3 = player_pos + back * (0.8 + 1.0 * row) + side * ((1.6 + 0.9 * (row - 1.0)) * col)
		var pace: float = RUN_SPEED
		if dist > 6.0:
			pace = RUN_SPEED * 1.5  # keeps up when Max sprints
		_go(slot, pace, 0.6, delta)
		return
	var speed: float = RUN_SPEED
	if state == "tired":
		speed = 5.0
		_go(player_pos, speed, 3.0, delta)
		return
	var smell = main.nearest_buried(global_position, 30.0)
	if smell != null:
		sniffing = true
		var toward: Vector3 = smell.global_position - player_pos
		toward.y = 0.0
		if toward.length() > 0.1:
			toward = toward.normalized()
		var point_spot: Vector3 = player_pos + toward * 3.5
		var d: float = _go(point_spot, speed, 0.5, delta)
		if d <= 0.5:
			rotation.y = lerp_angle(rotation.y, atan2(-toward.x, -toward.z), minf(1.0, 10.0 * delta))
		return
	if dist > 14.0:
		speed = RUN_SPEED * 1.4
	_go(player_pos, speed, 2.8, delta)


func _do_goto(delta: float) -> void:
	if not _target_ok():
		target = null
		state = "follow"
		return
	var kind: String = target.target_kind()
	var d: float = _go(target.global_position, RUN_SPEED, target.reach(), delta)
	if d > target.reach() + 0.2:
		return
	if kind == "dig" or kind == "smash":
		work_timer = 2.5
		state = "work"
	elif kind == "carry":
		target.pick_up()
		carrying = target
		target = null
		state = "carry"
	elif kind == "fight":
		state = "fight"
	else:
		target = null
		state = "follow"


func _do_work(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		state = "follow"
		return
	work_timer -= delta
	if work_timer <= 0.0:
		target.finish_work()
		target = null
		state = "follow"


func _do_carry(delta: float) -> void:
	if carrying == null or not is_instance_valid(carrying):
		carrying = null
		state = "follow"
		return
	var d: float = _go(main.cargo_pos, carry_speed * (1.25 if main.crew.has("fiddler") else 1.0), 1.8, delta)  # Finn's tune quickens the haul
	if d <= 2.0:
		var done = carrying
		carrying = null
		state = "follow"
		done.deliver()


func _do_fight(delta: float) -> void:
	if not _target_ok():
		target = null
		state = "follow"
		return
	var d: float = 0.0
	var fight_reach: float = 1.8
	if is_helper:
		# each deckhand takes a place of their own round the creature, so they do not all stand in one spot
		var place: float = float(helper_index) * 1.047 + 0.5
		var flat: Vector3 = target.global_position - global_position
		flat.y = 0.0
		d = flat.length()
		var ring: float = 1.35
		if target.get("big") != null and float(target.get("big")) > 1.5:
			ring = 0.3 + 0.95 * float(target.get("big"))  # wide creatures: stand outside the body
		var spot: Vector3 = target.global_position + Vector3(cos(place), 0.0, sin(place)) * ring
		fight_reach = ring + 0.9
		if d > ring + 0.55 or Vector2(spot.x - global_position.x, spot.z - global_position.z).length() > 0.9:
			_go(spot, RUN_SPEED, 0.3, delta)
		else:
			_go(target.global_position, 0.0, 0.3, delta)  # in place: just face the creature
		if not ring_said:
			ring_said = true
			print("FIGHT deckhands take places round the creature")
	else:
		d = _go(target.global_position, RUN_SPEED, 1.4, delta)
	if d <= fight_reach and attack_timer <= 0.0:
		attack_timer = 0.7
		var blow: int = 1
		if is_helper:
			attack_timer = 1.0
			var gift: int = helper_index % 6
			if gift == 0 or gift == 5:
				attack_timer = 0.7  # Swift: lands blows faster
			elif gift == 4 and target.get("big") != null and float(target.big) > 1.6:
				blow = 2  # Brave: hits bosses twice as hard
			elif gift == 3 and main.rng.randf() < 0.25:
				main.gold += 1  # Lucky: shakes a coin loose now and then
				main.lucky_coins += 1
		model.position.y = 0.25
		target.take_hit(blow, self)
