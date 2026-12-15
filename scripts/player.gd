extends CharacterBody3D
# Captain Max. Keyboard and mouse controls, third-person camera.

const U = preload("res://scripts/util.gd")
const WALK_SPEED = 7.0
const SPRINT_SPEED = 11.0
const RIDE_SPEED = 15.0
const JUMP_SPEED = 8.5
const GRAVITY = 22.0
var MAX_HEARTS: int = 3  # the Captain's coat upgrade raises this

var main
var pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D
var model: Node3D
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
var anim_time: float = 0.0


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
	var coat: Color = Color(0.75, 0.12, 0.15)
	var skin: Color = Color(1.0, 0.82, 0.66)
	var dark: Color = Color(0.12, 0.12, 0.18)
	# Legs, coat, head
	limbs = [
		U.limb(model, Vector3(-0.15, 0.6, 0), Vector3(0.22, 0.6, 0.25), dark),
		U.limb(model, Vector3(0.15, 0.6, 0), Vector3(0.22, 0.6, 0.25), dark),
		U.limb(model, Vector3(0.45, 1.25, 0), Vector3(0.18, 0.6, 0.2), coat),
		U.limb(model, Vector3(-0.45, 1.25, 0), Vector3(0.18, 0.6, 0.2), coat),
	]
	U.mesh(model, U.box(Vector3(0.7, 0.7, 0.42)), coat, Vector3(0, 0.95, 0))
	U.mesh(model, U.box(Vector3(0.72, 0.1, 0.44)), Color(0.95, 0.8, 0.2), Vector3(0, 0.65, 0))
	U.mesh(model, U.sphere(0.3), skin, Vector3(0, 1.55, 0))
	# Eyes face forward, which is -Z
	U.mesh(model, U.sphere(0.05), dark, Vector3(-0.1, 1.6, -0.27))
	U.mesh(model, U.sphere(0.05), dark, Vector3(0.1, 1.6, -0.27))
	# Captain's hat
	U.mesh(model, U.cyl(0.42, 0.42, 0.06), dark, Vector3(0, 1.8, 0))
	U.mesh(model, U.cyl(0.24, 0.28, 0.22), dark, Vector3(0, 1.93, 0))
	U.mesh(model, U.box(Vector3(0.12, 0.12, 0.02)), Color(0.95, 0.8, 0.2), Vector3(0, 1.93, -0.27))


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


func _process(delta: float) -> void:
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
	else:
		velocity.y -= GRAVITY * delta

	move_and_slide()
	main.clamp_to_island(self)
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
		model.position.y = 0.0
		if dir.length() > 0.1 and is_on_floor():
			anim_time += delta * speed / WALK_SPEED
			U.swing(limbs, anim_time, 0.7)
		else:
			U.swing(limbs, 0.0, 0.0)

	if invuln > 0.0:
		invuln -= delta
		model.visible = fmod(invuln, 0.2) < 0.1
	else:
		model.visible = true

	pivot.global_position = global_position + Vector3(0, 1.5, 0)
	pivot.rotation = Vector3(pitch, yaw, 0.0)


func take_hit(amount: int, from_pos: Vector3, cause: String = "") -> void:
	if invuln > 0.0:
		return
	hearts -= 1  # never more than one heart at a time, even from the big ones
	last_cause = cause
	invuln = 7.0 if main.gentle else 3.5
	riding = false
	main.sfx.play("hit")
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
			biter = "The " + cause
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
