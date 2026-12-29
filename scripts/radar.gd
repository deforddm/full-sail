extends Control
# A little round map in the corner: the island, the ship, Max, Biscuit,
# the crew, creatures, and any treasure that is out in the open.

var main


func _process(_delta: float) -> void:
	queue_redraw()


func _spot(world: Vector3, c: Vector2, k: float) -> Vector2:
	return c + Vector2(world.x, world.z) * k


func _draw() -> void:
	if main == null or main.mode != "island" or main.island == null:
		return
	var c: Vector2 = size * 0.5
	var rad: float = size.x * 0.5 - 3.0
	var k: float = rad / (float(main.island_radius) + 13.0)  # room round the island for the shallows Max can wade in
	draw_circle(c, rad, Color(0.08, 0.3, 0.5, 0.6))
	draw_circle(c, float(main.island_radius) * k, Color(0.86, 0.78, 0.52, 0.8))
	draw_arc(c, rad, 0.0, TAU, 48, Color(0.95, 0.8, 0.3), 2.0)
	# The ship
	var ship: Vector2 = _spot(main.cargo_pos, c, k)
	draw_rect(Rect2(ship - Vector2(5, 5), Vector2(10, 10)), Color(0.45, 0.25, 0.1))
	for node in get_tree().get_nodes_in_group("targetable"):
		if not is_instance_valid(node):
			continue
		var at: Vector2 = _spot(node.global_position, c, k)
		if node.has_method("stun"):
			if node.alive and node.kind == "goldbug":
				draw_circle(at, 4.5, Color(0.2, 0.15, 0.0))
				draw_circle(at, 3.0, Color(1.0, 0.6, 0.0))
			elif node.alive and (node.kind == "boss" or node.kind == "alpha" or node.kind == "stormking" or node.kind == "starboss" or node.kind == "queen" or node.kind == "drake" or node.kind == "gummy" or node.kind == "tinbot" or node.kind == "rex" or node.kind == "pumpking"):
				# The island's boss: a big red dot with a gold ring
				draw_circle(at, 7.5, Color(1.0, 0.85, 0.1))
				draw_circle(at, 5.5, Color(0.9, 0.1, 0.1))
			elif node.alive:
				draw_circle(at, 3.0, Color(0.9, 0.15, 0.1) if node.is_awake() else Color(0.45, 0.45, 0.5))
		elif node.is_targetable():
			if node.target_kind() == "carry":
				if node.weight > 0:
					draw_circle(at, 7.0, Color(0.35, 0.2, 0.0))
					draw_circle(at, 5.5, Color(1.0, 0.85, 0.1))
				else:
					draw_circle(at, 4.0, Color(1.0, 0.85, 0.1))
			else:
				draw_line(at - Vector2(4, 4), at + Vector2(4, 4), Color(0.8, 0.1, 0.1), 2.0)
				draw_line(at - Vector2(4, -4), at + Vector2(4, -4), Color(0.8, 0.1, 0.1), 2.0)
	for shard in get_tree().get_nodes_in_group("shard"):
		if is_instance_valid(shard):
			if shard.has_meta("dash"):
				# Coin Dash coins: white with a dark rim, so they stand apart from treasure
				draw_circle(_spot(shard.global_position, c, k), 4.5, Color(0.1, 0.2, 0.5))
				draw_circle(_spot(shard.global_position, c, k), 3.0, Color(1.0, 1.0, 1.0))
				continue
			draw_circle(_spot(shard.global_position, c, k), 3.5, Color(0.3, 0.75, 1.0) if shard.has_meta("pearl") else Color(1.0, 1.0, 0.7))
	for h in main.helpers:
		if is_instance_valid(h):
			draw_circle(_spot(h.global_position, c, k), 2.5, Color(0.2, 0.8, 0.8))
	if main.dog != null:
		draw_circle(_spot(main.dog.global_position, c, k), 3.5, Color(0.75, 0.5, 0.25))
	# Max: an arrow showing which way he looks
	var p: Vector2 = _spot(main.player.global_position, c, k)
	var yaw: float = main.player.yaw
	var f: Vector2 = Vector2(-sin(yaw), -cos(yaw))
	var side: Vector2 = Vector2(-f.y, f.x)
	draw_colored_polygon(PackedVector2Array([p + f * 8.0, p - f * 5.0 + side * 5.0, p - f * 5.0 - side * 5.0]), Color(1, 1, 1))
