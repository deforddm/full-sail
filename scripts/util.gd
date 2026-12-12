extends RefCounted
# Small helpers for building the world out of simple shapes.


static func mat(color: Color, emission: float = 0.0, unshaded: bool = false) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func mesh(parent: Node, m: Mesh, color: Color, pos: Vector3 = Vector3.ZERO,
		rot_deg: Vector3 = Vector3.ZERO, emission: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat(color, emission)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func box(size: Vector3) -> BoxMesh:
	var b: BoxMesh = BoxMesh.new()
	b.size = size
	return b


static func sphere(radius: float) -> SphereMesh:
	var s: SphereMesh = SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	return s


static func cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	return c


static func label3d(parent: Node, text: String, pos: Vector3, font_size: int = 64,
		color: Color = Color.WHITE, billboard: bool = true) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = text
	l.font_size = font_size
	l.pixel_size = 0.01
	l.outline_size = 12
	l.modulate = color
	l.position = pos
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	else:
		l.double_sided = false
	parent.add_child(l)
	return l


static func solid(parent: Node, shape: Shape3D, pos: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.position = pos
	parent.add_child(body)
	return body


# The Marlin. Its bow points toward -X.
static func ship(parent: Node) -> Node3D:
	var wood: Color = Color(0.5, 0.32, 0.16)
	var dark_wood: Color = Color(0.35, 0.2, 0.1)
	var root: Node3D = Node3D.new()
	parent.add_child(root)
	mesh(root, box(Vector3(14.0, 2.4, 5.0)), wood, Vector3(0, 0.4, 0))
	mesh(root, box(Vector3(3.0, 2.0, 4.0)), wood, Vector3(-8.0, 0.9, 0), Vector3(0, 0, -25))
	mesh(root, box(Vector3(3.5, 3.2, 5.0)), dark_wood, Vector3(6.0, 1.6, 0))
	mesh(root, box(Vector3(14.2, 0.3, 5.2)), dark_wood, Vector3(0, 1.7, 0))
	mesh(root, cyl(0.25, 0.3, 12.0), dark_wood, Vector3(0, 7.5, 0))
	mesh(root, box(Vector3(7.0, 5.5, 0.15)), Color(0.97, 0.95, 0.88), Vector3(0, 8.5, -0.4), Vector3(0, 90, 0))
	mesh(root, box(Vector3(1.6, 1.0, 0.08)), Color(0.85, 0.1, 0.1), Vector3(0.8, 14.0, 0))
	var name_label: Label3D = label3d(root, "THE MARLIN", Vector3(0, 0.9, -2.56), 96, Color(1.0, 0.9, 0.5), false)
	name_label.rotation_degrees = Vector3(0, 180, 0)
	return root


# A simple crew member figure. Faces -Z.
static func person(parent: Node, coat: Color) -> Node3D:
	var skin: Color = Color(0.95, 0.76, 0.6)
	var dark: Color = Color(0.15, 0.13, 0.12)
	var root: Node3D = Node3D.new()
	parent.add_child(root)
	mesh(root, box(Vector3(0.24, 0.65, 0.27)), dark, Vector3(-0.16, 0.32, 0))
	mesh(root, box(Vector3(0.24, 0.65, 0.27)), dark, Vector3(0.16, 0.32, 0))
	mesh(root, box(Vector3(0.78, 0.75, 0.46)), coat, Vector3(0, 1.02, 0))
	mesh(root, box(Vector3(0.2, 0.65, 0.22)), coat, Vector3(-0.5, 1.02, 0))
	mesh(root, box(Vector3(0.2, 0.65, 0.22)), coat, Vector3(0.5, 1.02, 0))
	mesh(root, sphere(0.31), skin, Vector3(0, 1.66, 0))
	mesh(root, sphere(0.05), dark, Vector3(-0.1, 1.7, -0.28))
	mesh(root, sphere(0.05), dark, Vector3(0.1, 1.7, -0.28))
	# Bandana
	mesh(root, cyl(0.32, 0.33, 0.14), coat.darkened(0.3), Vector3(0, 1.86, 0))
	return root
