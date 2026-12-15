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
var attack_timer: float = 0.0
var rest_timer: float = 0.0  # stands still after biting Max
var wander_timer: float = 0.0
var wander_target: Vector3 = Vector3.ZERO
var anim_time: float = 0.0
var last_attacker = null
var model: Node3D
var big: float = 1.0  # resting model scale
var zlabel: Label3D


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
		U.mesh(model, U.sphere(0.08), Color.BLACK, Vector3(-0.16, 1.06, -0.4))
		U.mesh(model, U.sphere(0.08), Color.BLACK, Vector3(0.16, 1.06, -0.4))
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
		U.mesh(model, U.sphere(0.07), Color.BLACK, Vector3(-0.14, 1.05, -0.36))
		U.mesh(model, U.sphere(0.07), Color.BLACK, Vector3(0.14, 1.05, -0.36))
		big = 1.5
		model.scale = Vector3(1.5, 1.5, 1.5)
	else:
		hp = 6
		speed = 7.5
		_build_gloom()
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


func _build_frost() -> void:
	var fur: Color = Color(0.35, 0.5, 0.8)  # blue-grey so it shows against snow
	U.mesh(model, U.box(Vector3(0.7, 0.6, 1.4)), fur, Vector3(0, 0.7, 0))
	U.mesh(model, U.box(Vector3(0.55, 0.5, 0.6)), fur, Vector3(0, 1.0, -0.85))
	U.mesh(model, U.box(Vector3(0.3, 0.22, 0.4)), Color(0.15, 0.22, 0.4), Vector3(0, 0.9, -1.25))
	U.mesh(model, U.cyl(0.0, 0.12, 0.3), fur, Vector3(-0.18, 1.4, -0.8))
	U.mesh(model, U.cyl(0.0, 0.12, 0.3), fur, Vector3(0.18, 1.4, -0.8))
	U.mesh(model, U.sphere(0.1), Color(1.0, 0.9, 0.2), Vector3(-0.15, 1.1, -1.16), Vector3.ZERO, 2.5)
	U.mesh(model, U.sphere(0.1), Color(1.0, 0.9, 0.2), Vector3(0.15, 1.1, -1.16), Vector3.ZERO, 2.5)
	U.mesh(model, U.cyl(0.05, 0.14, 0.7), fur, Vector3(0, 0.95, 0.9), Vector3(-50, 0, 0))
	for x in [-0.25, 0.25]:
		for z in [-0.5, 0.5]:
			U.mesh(model, U.box(Vector3(0.18, 0.5, 0.18)), Color(0.15, 0.22, 0.4), Vector3(x, 0.25, z))
	for z in [-0.3, 0.1, 0.5]:
		U.mesh(model, U.cyl(0.0, 0.1, 0.35), Color(0.6, 0.9, 1.0), Vector3(0, 1.15, z), Vector3.ZERO, 1.0)


func _build_crab(red: Color = Color(0.9, 0.25, 0.15)) -> void:
	var body: MeshInstance3D = U.mesh(model, U.sphere(0.6), red, Vector3(0, 0.5, 0))
	body.scale = Vector3(1.3, 0.6, 1.0)
	U.mesh(model, U.sphere(0.09), Color.WHITE, Vector3(-0.2, 0.95, -0.35))
	U.mesh(model, U.sphere(0.09), Color.WHITE, Vector3(0.2, 0.95, -0.35))
	U.mesh(model, U.sphere(0.045), Color.BLACK, Vector3(-0.2, 0.96, -0.43))
	U.mesh(model, U.sphere(0.045), Color.BLACK, Vector3(0.2, 0.96, -0.43))
	U.mesh(model, U.box(Vector3(0.35, 0.25, 0.45)), red, Vector3(-0.85, 0.55, -0.5))
	U.mesh(model, U.box(Vector3(0.35, 0.25, 0.45)), red, Vector3(0.85, 0.55, -0.5))
	for x in [-0.7, 0.7]:
		for z in [-0.1, 0.25]:
			U.mesh(model, U.box(Vector3(0.4, 0.08, 0.08)), red, Vector3(x, 0.25, z))


func _build_gloom() -> void:
	var purple: Color = Color(0.4, 0.2, 0.6)
	U.mesh(model, U.sphere(0.6), purple, Vector3(0, 0.65, 0))
	var spike_dirs: Array = [
		Vector3(0, 0, 0), Vector3(60, 0, 0), Vector3(-60, 0, 0),
		Vector3(0, 0, 60), Vector3(0, 0, -60), Vector3(45, 0, 45), Vector3(-45, 0, -45)
	]
	for rot in spike_dirs:
		var holder: Node3D = Node3D.new()
		holder.position = Vector3(0, 0.65, 0)
		holder.rotation_degrees = rot
		model.add_child(holder)
		U.mesh(holder, U.cyl(0.0, 0.14, 0.6), Color(0.25, 0.1, 0.4), Vector3(0, 0.8, 0))
	U.mesh(model, U.sphere(0.1), Color(1.0, 0.9, 0.2), Vector3(-0.2, 0.75, -0.52), Vector3.ZERO, 2.0)
	U.mesh(model, U.sphere(0.1), Color(1.0, 0.9, 0.2), Vector3(0.2, 0.75, -0.52), Vector3.ZERO, 2.0)


func _build_ember() -> void:
	var orange: Color = Color(1.0, 0.45, 0.05)
	U.mesh(model, U.sphere(0.5), orange, Vector3(0, 0.6, 0), Vector3.ZERO, 1.5)
	U.mesh(model, U.cyl(0.0, 0.3, 0.8), Color(1.0, 0.8, 0.1), Vector3(0, 1.3, 0), Vector3.ZERO, 2.0)
	U.mesh(model, U.cyl(0.0, 0.18, 0.5), Color(1.0, 0.8, 0.1), Vector3(-0.3, 1.1, 0.1), Vector3(0, 0, 25), 2.0)
	U.mesh(model, U.cyl(0.0, 0.18, 0.5), Color(1.0, 0.8, 0.1), Vector3(0.3, 1.1, 0.1), Vector3(0, 0, -25), 2.0)
	U.mesh(model, U.sphere(0.09), Color.BLACK, Vector3(-0.18, 0.7, -0.44))
	U.mesh(model, U.sphere(0.09), Color.BLACK, Vector3(0.18, 0.7, -0.44))


func _build_thorn() -> void:
	var green: Color = Color(0.25, 0.45, 0.15)
	U.mesh(model, U.box(Vector3(1.3, 0.8, 1.7)), green, Vector3(0, 0.6, 0))
	U.mesh(model, U.box(Vector3(0.8, 0.6, 0.6)), green, Vector3(0, 0.7, -1.05))
	U.mesh(model, U.sphere(0.08), Color(1.0, 0.2, 0.1), Vector3(-0.22, 0.85, -1.36), Vector3.ZERO, 2.0)
	U.mesh(model, U.sphere(0.08), Color(1.0, 0.2, 0.1), Vector3(0.22, 0.85, -1.36), Vector3.ZERO, 2.0)
	for z in [-0.6, -0.1, 0.4]:
		for x in [-0.35, 0.35]:
			U.mesh(model, U.cyl(0.0, 0.16, 0.7), Color(0.75, 0.7, 0.4), Vector3(x, 1.3, z))
	for x in [-0.45, 0.45]:
		for z in [-0.5, 0.5]:
			U.mesh(model, U.box(Vector3(0.25, 0.4, 0.25)), green, Vector3(x, 0.2, z))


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
	if kind == "wisp":
		return "Marsh Wisp"
	return "Gloomspike"


func is_awake() -> bool:
	if kind == "crab":
		return not main.is_night
	if kind == "thorn" or kind == "ember" or kind == "boss" or kind == "frost" or kind == "alpha" or kind == "storm" or kind == "stormking" or kind == "goldbug" or kind == "starboss":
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
	return shown.left(1).to_upper() + shown.substr(1) + extra + "  -  left-click: send Biscuit to fight"


func reach() -> float:
	return 1.6


func stun(seconds: float) -> void:
	if not alive or not is_awake():
		return
	if kind == "boss":
		seconds *= 0.5
	stun_timer = maxf(stun_timer, seconds)


func take_hit(amount: int, attacker = null) -> void:
	if not alive:
		return
	if attacker != null:
		last_attacker = attacker
	if big > 1.6:
		# A boss shrugs off blows that land in the same instant, so a big crew cannot flatten it at once
		if boss_guard > 0.0:
			return
		boss_guard = 0.22
		if not gave_snacks and hp <= full_hp / 2:
			# Half way: the boss stumbles and drops food, so a long fight cannot run Max out of snacks
			gave_snacks = true
			main.snacks = mini(main.max_snacks, main.snacks + 3)
			main.hud.message("Half way there! The boss stumbles and drops 3 snacks. Keep going!", 4.0)
	hp -= amount
	model.scale = model.scale * 1.15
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
		zlabel.text = "@ @ @"
		zlabel.visible = true
		model.rotation.y += delta * 9.0
		if stun_timer <= 0.0:
			zlabel.text = "z z z"
			model.rotation.y = 0.0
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
			var d: float = _go(victim.global_position, speed, stop_range, delta)
			if d < hit_range and attack_timer <= 0.0:
				attack_timer = 1.3
				if kind == "starboss":
					# Starburst: every deckhand crowding the Guardian feels it, so the crew tires and must be rested or re-sent
					main.sfx.play("thunder")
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
