extends RefCounted
# Small helpers for building the world out of simple shapes.


static var _mat_cache: Dictionary = {}
static var _box_cache: Dictionary = {}


# Materials are shared by colour, so the renderer can draw look-alike pieces together.
static func mat(color: Color, emission: float = 0.0, unshaded: bool = false) -> StandardMaterial3D:
	var key: String = color.to_html() + "|" + str(snappedf(emission, 0.01)) + "|" + str(unshaded)
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.82
	m.metallic_specular = 0.35
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	elif not unshaded and emission <= 0.0:
		# A soft light around the edges makes simple shapes read as rounded and friendly
		m.rim_enabled = true
		m.rim = 0.3
		m.rim_tint = 0.65
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cache[key] = m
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


# A box with softly rounded edges and corners.
static func box(size: Vector3) -> Mesh:
	var key: String = str(snappedf(size.x, 0.005)) + "," + str(snappedf(size.y, 0.005)) + "," + str(snappedf(size.z, 0.005))
	if _box_cache.has(key):
		return _box_cache[key]
	var h: Vector3 = size * 0.5
	var r: float = clampf(minf(size.x, minf(size.y, size.z)) * 0.28, 0.003, 0.16)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in range(3):
		var a1: int = (axis + 1) % 3
		var a2: int = (axis + 2) % 3
		var us: Array = _bevel_steps(h[a1], r)
		var vs: Array = _bevel_steps(h[a2], r)
		for side in [-1.0, 1.0]:
			for i in range(us.size() - 1):
				for j in range(vs.size() - 1):
					var quad: Array = []
					for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var p: Vector3 = Vector3.ZERO
						p[axis] = side * h[axis]
						p[a1] = us[c[0]]
						p[a2] = vs[c[1]]
						quad.append(p)
					_round_tri(st, quad[0], quad[1], quad[2], h, r)
					_round_tri(st, quad[0], quad[2], quad[3], h, r)
	var m: ArrayMesh = st.commit()
	_box_cache[key] = m
	return m


static func _bevel_steps(half: float, r: float) -> Array:
	return [-half, -half + r * 0.5, -half + r, half - r, half - r * 0.5, half]


static func _round_point(p: Vector3, h: Vector3, r: float) -> Array:
	var inner: Vector3 = Vector3(clampf(p.x, -(h.x - r), h.x - r), clampf(p.y, -(h.y - r), h.y - r), clampf(p.z, -(h.z - r), h.z - r))
	var n: Vector3 = p - inner
	if n.length() < 0.00001:
		n = p
	n = n.normalized()
	return [inner + n * r, n]


static func _round_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, h: Vector3, r: float) -> void:
	var ra: Array = _round_point(a, h, r)
	var rb: Array = _round_point(b, h, r)
	var rc: Array = _round_point(c, h, r)
	var pa: Vector3 = ra[0]
	var pb: Vector3 = rb[0]
	var pc: Vector3 = rc[0]
	var out: Vector3 = ra[1] + rb[1] + rc[1]
	# Front faces wind clockwise: flip any triangle that came out the other way
	if (pb - pa).cross(pc - pa).dot(out) > 0.0:
		var keep: Array = rb
		rb = rc
		rc = keep
	for row in [ra, rb, rc]:
		st.set_normal(row[1])
		st.add_vertex(row[0])


# A position, a turn in degrees and a size, as one transform (for U.merge).
static func xf(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE) -> Transform3D:
	var b: Basis = Basis.from_euler(rot_deg * PI / 180.0) * Basis.from_scale(scale)
	return Transform3D(b, pos)


# Bakes many coloured pieces into one mesh, so a whole tree or a field of flowers
# draws in a couple of steps. parts: [[mesh, colour, transform, glow], ...]
static func merge(parts: Array) -> ArrayMesh:
	var tools: Dictionary = {}
	var mats: Dictionary = {}
	var order: Array = []
	for part in parts:
		var color: Color = part[1]
		var glow: float = 0.0
		if part.size() > 3:
			glow = part[3]
		var key: String = color.to_html() + "|" + str(glow)
		if not tools.has(key):
			var st: SurfaceTool = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key] = st
			mats[key] = mat(color, glow)
			order.append(key)
		tools[key].append_from(part[0], 0, part[2])
	var out: ArrayMesh = ArrayMesh.new()
	for key in order:
		tools[key].commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mats[key])
	return out


# Adds a baked mesh (from U.merge) to the scene.
static func baked(parent: Node, m: Mesh, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


# A chunky, faceted boulder shape. Each seed gives a different rock.
static func rock_mesh(seed_value: float, bump: float = 0.3, fine: bool = false) -> ArrayMesh:
	var s: SphereMesh = SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 14 if fine else 9
	s.rings = 8 if fine else 5
	var arr: Array = s.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if fine:
		st.set_smooth_group(-1)  # flat faces: chipped stone, not a smooth lump
	for i in idx:
		var v: Vector3 = verts[i]
		var n: float = sin(v.x * 3.1 + seed_value) * cos(v.y * 2.7 + seed_value * 1.3) + sin(v.z * 3.7 + seed_value * 0.7) * 0.6
		if fine:
			# a boulder seen close up: small crags on the big lumps, and shading painted into the stone
			# (dark at the foot and in the hollows, pale on the knobs, a few darker layers)
			var crag: float = sin(v.x * 7.3 + seed_value * 2.1) * sin(v.y * 6.1 + seed_value) * sin(v.z * 8.2 + seed_value * 0.4)
			var foot: float = lerpf(0.42, 1.0, smoothstep(-0.55, 0.5, v.y))
			var hollow: float = lerpf(0.55, 1.0, clampf(n * 0.7 + crag * 0.9 + 0.5, 0.0, 1.0))
			var layer: float = 0.8 if sin(v.y * 8.5 + seed_value + sin(v.x * 2.0 + v.z * 1.6) * 0.9) > 0.45 else 1.0
			var tone: float = foot * hollow * layer
			st.set_color(Color(tone, tone, tone * (1.0 + 0.04 * crag)))
			st.add_vertex(v * (1.0 + n * bump + crag * bump * 0.75))
		else:
			st.add_vertex(v * (1.0 + n * bump))
	st.generate_normals()
	return st.commit()


# Stone that shows the shading painted into a fine rock mesh.
static func rock_mat(color: Color) -> StandardMaterial3D:
	var key: String = "rock|" + color.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(minf(color.r * 1.18, 1.0), minf(color.g * 1.18, 1.0), minf(color.b * 1.18, 1.0))
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.metallic_specular = 0.25
	_mat_cache[key] = m
	return m


# A skin over the top of a rock mesh (snow or moss): the rock's own upper faces, lifted a little,
# so it follows the rock's shape exactly and can never hang out over the side.
static func rock_cap(rock: ArrayMesh, from_y: float = 0.45, lift: float = 0.06) -> ArrayMesh:
	var faces: PackedVector3Array = rock.get_faces()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var used: int = 0
	for t in range(faces.size() / 3):
		# cut each face off at one level, so the lower edge is a clean line round the rock
		var poly: Array = []
		for k in range(3):
			var a: Vector3 = faces[t * 3 + k]
			var b: Vector3 = faces[t * 3 + (k + 1) % 3]
			if a.y >= from_y:
				poly.append(a)
			if (a.y >= from_y) != (b.y >= from_y):
				poly.append(a.lerp(b, (from_y - a.y) / (b.y - a.y)))
		for k in range(1, poly.size() - 1):
			for v in [poly[0], poly[k], poly[k + 1]]:
				var out: Vector3 = Vector3(v.x, v.y * 0.5, v.z).normalized()
				st.add_vertex(v + out * lift * (0.35 + 0.65 * clampf((v.y - from_y) * 4.0, 0.0, 1.0)))
			used += 1
	if used == 0:
		return rock
	st.generate_normals()
	return st.commit()


# A low-detail ball for leaves and clouds (cheap, and reads as soft).
static func ball(radius: float, segments: int = 10) -> SphereMesh:
	var s: SphereMesh = SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = segments
	s.rings = maxi(3, segments / 2)
	return s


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


# A cylinder or cone with only a few sides: cheap, and right for small things.
static func cyl_low(top: float, bottom: float, height: float, sides: int = 8) -> CylinderMesh:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = sides
	c.rings = 1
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


# A sail full of wind: a cloth that bellies out toward -Z (the bow, once the ship turns it), with a
# curved foot. Both faces are in the mesh, so any plain material shows it from both sides.
static func sail_mesh(w: float, h: float, depth: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: int = 10
	var ny: int = 7
	var pts: Array = []
	var nrm: Array = []
	for j in range(ny + 1):
		var row: Array = []
		var nrow: Array = []
		for i in range(nx + 1):
			var u: float = float(i) / float(nx) - 0.5
			var v: float = float(j) / float(ny)
			var here: Vector3 = _sail_point(w, h, depth, u, v)
			var du: Vector3 = _sail_point(w, h, depth, u + 0.01, v) - _sail_point(w, h, depth, u - 0.01, v)
			var dv: Vector3 = _sail_point(w, h, depth, u, v + 0.01) - _sail_point(w, h, depth, u, v - 0.01)
			row.append(here)
			nrow.append(du.cross(dv).normalized())
		pts.append(row)
		nrm.append(nrow)
	# Each face gets its own normals (letting the tool work them out mixed the two faces into blotches)
	for face in [1.0, -1.0]:
		for j in range(ny):
			for i in range(nx):
				var quad: Array = [[j, i], [j, i + 1], [j + 1, i + 1], [j, i], [j + 1, i + 1], [j + 1, i]]
				if face < 0.0:
					quad = [[j, i], [j + 1, i + 1], [j, i + 1], [j, i], [j + 1, i], [j + 1, i + 1]]
				for q in quad:
					st.set_normal(nrm[q[0]][q[1]] * -face)
					st.add_vertex(pts[q[0]][q[1]])
	return st.commit()


static func _sail_point(w: float, h: float, depth: float, u: float, v: float) -> Vector3:
	var across: float = cos(u * PI)
	var foot: float = 0.04 * h * across * (1.0 - v)  # the bottom edge arcs up in the middle
	var y: float = -h * 0.5 + foot + (h - foot) * v
	var z: float = -depth * across * sin(clampf(0.12 + v * 0.88, 0.0, 1.0) * PI * 0.92)
	return Vector3(u * w, y, z)


# How far the sail made by sail_mesh bellies out at a point on it (for things pinned to the cloth).
static func sail_belly(w: float, h: float, depth: float, x: float, y: float) -> float:
	var v: float = clampf(y / h + 0.5, 0.0, 1.0)
	return -depth * cos(x / w * PI) * sin(clampf(0.12 + v * 0.88, 0.0, 1.0) * PI * 0.92)


# The Marlin. Its bow points toward -X.
# The pointed bow: a wedge from the hull's front face (at x = 0) to a tip ahead of it, level with the deck.
static func prow_mesh(length: float, half_h: float, half_w: float, tip_y: float, foot: float = 1.0) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var tip: Vector3 = Vector3(-length, tip_y, 0)
	var tl: Vector3 = Vector3(0, half_h, -half_w)
	var tr: Vector3 = Vector3(0, half_h, half_w)
	var bl: Vector3 = Vector3(0, -half_h, -half_w * foot)
	var br: Vector3 = Vector3(0, -half_h, half_w * foot)
	for tri in [[tl, tr, tip], [bl, br, tip], [tl, bl, tip], [tr, br, tip]]:
		for q in [tri[0], tri[1], tri[2], tri[0], tri[2], tri[1]]:
			st.add_vertex(q)
	st.generate_normals()
	return st.commit()


# One more mast with a single sail, for the bigger ships.
static func _extra_mast(root: Node3D, x: float, tall: float, sail_w: float, sail_h: float, dark_wood: Color) -> void:
	mesh(root, cyl(0.17, 0.24, tall), dark_wood, Vector3(x, 1.7 + tall * 0.5, 0))
	var top_y: float = 1.7 + tall - 0.7
	mesh(root, cyl_low(0.08, 0.08, sail_w + 0.5, 8), dark_wood, Vector3(x - 0.28, top_y, 0), Vector3(90, 0, 0))
	mesh(root, cyl_low(0.08, 0.08, sail_w + 0.5, 8), dark_wood, Vector3(x - 0.28, top_y - sail_h, 0), Vector3(90, 0, 0))
	var cloth: MeshInstance3D = mesh(root, sail_mesh(sail_w, sail_h, sail_w * 0.11), Color(0.97, 0.95, 0.88), Vector3(x - 0.36, top_y - sail_h * 0.5, 0), Vector3(0, 90, 0))
	cloth.add_to_group("sail")
	mesh(root, sphere(0.16), Color(0.98, 0.8, 0.22), Vector3(x, 1.7 + tall + 0.1, 0))


# rig: 1 for the Marlin (one mast), 2 adds a foremast (Brigantine), 3 adds a mizzen mast too (Galleon).
static func ship(parent: Node, rig: int = 1) -> Node3D:
	var wood: Color = Color(0.55, 0.34, 0.17)
	var dark_wood: Color = Color(0.36, 0.2, 0.1)
	var gold: Color = Color(0.98, 0.8, 0.22)
	var root: Node3D = Node3D.new()
	parent.add_child(root)
	# Hull, keel and a bow that narrows to a point
	mesh(root, box(Vector3(14.0, 2.4, 5.0)), wood, Vector3(0, 0.4, 0))
	mesh(root, box(Vector3(12.0, 1.0, 3.6)), dark_wood, Vector3(0.3, -0.9, 0))
	# hull, gold stripe and deck edge all run to one tip at deck height
	mesh(root, prow_mesh(4.6, 1.2, 2.5, 1.25, 0.8), wood, Vector3(-7.0, 0.4, 0))
	mesh(root, prow_mesh(4.66, 0.1, 2.52, 0.42), gold, Vector3(-7.0, 1.2, 0))
	mesh(root, prow_mesh(4.64, 0.15, 2.6, -0.06), dark_wood, Vector3(-7.0, 1.7, 0))
	if rig >= 2:
		_extra_mast(root, -4.5, 8.6, 5.0, 4.3, dark_wood)
	if rig >= 3:
		_extra_mast(root, 3.2, 7.2, 4.0, 3.3, dark_wood)
	mesh(root, cyl_low(0.1, 0.16, 5.0, 8), dark_wood, Vector3(-11.9, 2.75, 0), Vector3(0, 0, 65))
	mesh(root, sphere(0.3), gold, Vector3(-11.55, 1.8, 0))
	# Plank seams along the hull
	for seam_y in [-0.35, 0.15, 0.65]:
		mesh(root, box(Vector3(13.9, 0.05, 5.03)), dark_wood, Vector3(0, seam_y, 0))
	# A gold stripe all the way round
	mesh(root, box(Vector3(14.25, 0.2, 5.3)), gold, Vector3(0, 1.2, 0))
	# The captain's cabin at the stern, with lit windows
	mesh(root, box(Vector3(3.8, 3.4, 5.2)), dark_wood, Vector3(6.0, 1.7, 0))
	mesh(root, box(Vector3(4.3, 0.3, 5.7)), wood, Vector3(6.0, 3.5, 0))
	var glass: Color = Color(1.0, 0.86, 0.45)
	for z in [-1.5, 0.0, 1.5]:
		mesh(root, box(Vector3(0.12, 0.75, 0.85)), glass, Vector3(7.9, 2.3, z), Vector3.ZERO, 1.3)
	for side in [-1.0, 1.0]:
		mesh(root, box(Vector3(0.85, 0.65, 0.12)), glass, Vector3(5.3, 2.4, 2.6 * side), Vector3.ZERO, 1.3)
		mesh(root, box(Vector3(0.85, 0.65, 0.12)), glass, Vector3(6.8, 2.4, 2.6 * side), Vector3.ZERO, 1.3)
		# Railings along both sides
		mesh(root, box(Vector3(10.8, 0.1, 0.14)), dark_wood, Vector3(-1.3, 2.62, 2.42 * side))
		for i in range(10):
			mesh(root, cyl_low(0.06, 0.06, 0.8, 6), dark_wood, Vector3(-6.4 + float(i) * 1.15, 2.22, 2.42 * side))
		mesh(root, cyl_low(0.06, 0.06, 0.7, 6), dark_wood, Vector3(4.4, 3.95, 2.6 * side))
		mesh(root, cyl_low(0.06, 0.06, 0.7, 6), dark_wood, Vector3(7.8, 3.95, 2.6 * side))
		mesh(root, box(Vector3(3.6, 0.1, 0.12)), dark_wood, Vector3(6.1, 4.3, 2.6 * side))
	mesh(root, box(Vector3(14.2, 0.3, 5.2)), dark_wood, Vector3(0, 1.7, 0))
	mesh(root, box(Vector3(0.2, 2.4, 1.0)), dark_wood, Vector3(8.0, -0.3, 0))
	# A lantern on the cabin roof
	mesh(root, cyl_low(0.05, 0.05, 1.0, 6), dark_wood, Vector3(7.6, 4.2, 0))
	mesh(root, sphere(0.26), Color(1.0, 0.85, 0.4), Vector3(7.6, 4.85, 0), Vector3.ZERO, 2.2)
	# Mast, yards, crow's nest and rigging
	mesh(root, cyl(0.24, 0.32, 13.0), dark_wood, Vector3(0, 8.2, 0))
	mesh(root, cyl_low(0.1, 0.1, 7.6, 8), dark_wood, Vector3(-0.3, 11.3, 0), Vector3(90, 0, 0))
	mesh(root, cyl_low(0.1, 0.1, 7.6, 8), dark_wood, Vector3(-0.3, 5.5, 0), Vector3(90, 0, 0))
	mesh(root, cyl_low(0.95, 0.75, 0.6, 12), wood, Vector3(0, 12.2, 0))
	var rope: Color = Color(0.75, 0.68, 0.5)
	mesh(root, cyl_low(0.035, 0.035, 18.24, 5), rope, Vector3(-7.085, 9.555, 0), Vector3(0, 0, -50.96))  # mast head to the bowsprit's tip
	mesh(root, cyl_low(0.035, 0.035, 12.9, 5), rope, Vector3(3.75, 9.25, 0), Vector3(0, 0, 35.5))
	var sail: MeshInstance3D = mesh(root, sail_mesh(7.0, 5.8, 0.8), Color(0.97, 0.95, 0.88), Vector3(-0.4, 8.4, 0), Vector3(0, 90, 0))
	sail.add_to_group("sail")
	var top_sail: MeshInstance3D = mesh(root, sail_mesh(4.4, 1.9, 0.45), Color(0.97, 0.95, 0.88), Vector3(-0.35, 13.6, 0), Vector3(0, 90, 0))
	top_sail.add_to_group("sail")
	mesh(root, box(Vector3(1.7, 1.0, 0.08)), Color(0.85, 0.1, 0.1), Vector3(0.95, 14.9, 0))
	mesh(root, cyl_low(0.06, 0.06, 1.4, 6), dark_wood, Vector3(0, 15.0, 0))
	var name_label: Label3D = label3d(root, "THE MARLIN", Vector3(0, 0.52, -2.56), 80, Color(1.0, 0.9, 0.5), false)
	name_label.rotation_degrees = Vector3(0, 180, 0)
	return root


# A friendly face on a head whose centre is at head_pos. The face looks toward -Z.
static func face(root: Node, head_pos: Vector3, r: float, brow: Color) -> void:
	var dark: Color = Color(0.1, 0.09, 0.12)
	for side in [-1.0, 1.0]:
		var ex: float = 0.37 * r * side
		var eye: MeshInstance3D = mesh(root, sphere(0.25 * r), Color(1.0, 1.0, 1.0), head_pos + Vector3(ex, 0.12 * r, -0.84 * r))
		eye.scale = Vector3(1.0, 1.15, 0.6)
		mesh(root, sphere(0.15 * r), dark, head_pos + Vector3(ex, 0.1 * r, -0.97 * r))
		mesh(root, sphere(0.05 * r), Color(1.0, 1.0, 1.0), head_pos + Vector3(ex - 0.04 * r, 0.17 * r, -1.09 * r), Vector3.ZERO, 0.6)
		mesh(root, box(Vector3(0.36 * r, 0.09 * r, 0.09 * r)), brow, head_pos + Vector3(ex, 0.47 * r, -0.9 * r), Vector3(0, 0, -9.0 * side))
		var cheek: MeshInstance3D = mesh(root, sphere(0.15 * r), Color(1.0, 0.6, 0.55), head_pos + Vector3(0.62 * r * side, -0.22 * r, -0.76 * r))
		cheek.scale = Vector3(1.0, 0.8, 0.4)
		mesh(root, sphere(0.2 * r), Color(0.98, 0.76, 0.6), head_pos + Vector3(0.98 * r * side, 0.0, 0.0))
	mesh(root, box(Vector3(0.42 * r, 0.1 * r, 0.09 * r)), Color(0.6, 0.2, 0.2), head_pos + Vector3(0, -0.36 * r, -0.94 * r))


# A simple crew member figure. Faces -Z.
static func person(parent: Node, coat: Color) -> Node3D:
	var skin: Color = Color(0.95, 0.76, 0.6)
	var dark: Color = Color(0.2, 0.2, 0.28)
	var boot: Color = Color(0.3, 0.18, 0.1)
	var root: Node3D = Node3D.new()
	parent.add_child(root)
	var limbs: Array = [
		limb(root, Vector3(-0.17, 0.66, 0), Vector3(0.25, 0.52, 0.28), dark),
		limb(root, Vector3(0.17, 0.66, 0), Vector3(0.25, 0.52, 0.28), dark),
		limb(root, Vector3(0.51, 1.36, 0), Vector3(0.21, 0.52, 0.23), coat),
		limb(root, Vector3(-0.51, 1.36, 0), Vector3(0.21, 0.52, 0.23), coat),
	]
	for i in range(2):
		mesh(limbs[i], box(Vector3(0.29, 0.2, 0.38)), boot, Vector3(0, -0.56, -0.04))
	for i in range(2, 4):
		mesh(limbs[i], sphere(0.12), skin, Vector3(0, -0.6, 0))
	root.set_meta("limbs", limbs)
	mesh(root, box(Vector3(0.8, 0.76, 0.48)), coat, Vector3(0, 1.03, 0))
	for sx in [-1.0, 1.0]:
		mesh(root, sphere(0.16), coat, Vector3(0.48 * sx, 1.33, 0))  # round shoulders, like Max's
	# Striped sailor shirt showing at the front, and a belt
	mesh(root, box(Vector3(0.34, 0.5, 0.06)), Color(0.96, 0.95, 0.9), Vector3(0, 1.1, -0.23))
	mesh(root, box(Vector3(0.345, 0.07, 0.065)), coat.darkened(0.35), Vector3(0, 1.2, -0.232))
	mesh(root, box(Vector3(0.345, 0.07, 0.065)), coat.darkened(0.35), Vector3(0, 1.02, -0.232))
	mesh(root, box(Vector3(0.83, 0.12, 0.51)), boot, Vector3(0, 0.72, 0))
	mesh(root, sphere(0.32), skin, Vector3(0, 1.68, 0))
	face(root, Vector3(0, 1.68, 0), 0.32, Color(0.25, 0.16, 0.1))
	# Bandana with a knot at the back
	var wrap: MeshInstance3D = mesh(root, sphere(0.335), coat.darkened(0.3), Vector3(0, 1.8, 0.03))
	wrap.scale = Vector3(1.0, 0.62, 1.0)
	mesh(root, sphere(0.09), coat.darkened(0.3), Vector3(0.08, 1.78, 0.35))
	mesh(root, box(Vector3(0.08, 0.22, 0.05)), coat.darkened(0.3), Vector3(0.1, 1.64, 0.37), Vector3(15, 0, 12))
	return root


# An arm or leg that hangs from a joint, so it can swing.
static func limb(parent: Node, joint: Vector3, size: Vector3, color: Color) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = joint
	parent.add_child(pivot)
	mesh(pivot, box(size), color, Vector3(0, -size.y * 0.5, 0))
	return pivot


# Swings four limbs (left leg, right leg, right arm, left arm) for a walk.
static func swing(limbs: Array, time: float, amount: float) -> void:
	var a: float = sin(time * 10.0) * amount
	limbs[0].rotation.x = a
	limbs[1].rotation.x = -a
	limbs[2].rotation.x = a
	limbs[3].rotation.x = -a


# A one-off burst of glowing sparkles.
# A little star glint: a bead with six thin points, so it reads as a sparkle from any side.
static var _glints: Dictionary = {}
static func glint(size: float) -> ArrayMesh:
	if _glints.has(size):
		return _glints[size]
	var white: Color = Color(1, 1, 1)
	var parts: Array = [[ball(size * 0.3, 6), white, xf(Vector3.ZERO)]]
	for turn in [Vector3(0, 0, 0), Vector3(0, 0, 180), Vector3(0, 0, 90), Vector3(0, 0, -90), Vector3(90, 0, 0), Vector3(-90, 0, 0)]:
		var reach: float = size * (1.5 if turn.x == 0.0 and absf(turn.z) != 90.0 else 1.0)  # taller than wide
		parts.append([cyl_low(0.0, size * 0.22, reach, 4), white, xf(Vector3.ZERO, turn) * xf(Vector3(0, reach * 0.5, 0))])
	var m: ArrayMesh = merge(parts)
	_glints[size] = m
	return m


static func _pop_curve() -> Curve:
	var c: Curve = Curve.new()
	c.add_point(Vector2(0.0, 0.0))
	c.add_point(Vector2(0.25, 1.0))
	c.add_point(Vector2(0.7, 0.8))
	c.add_point(Vector2(1.0, 0.0))
	return c


static func sparkle(parent: Node, pos: Vector3, color: Color) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.mesh = glint(0.17)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # light does not cast a shadow
	p.scale_amount_curve = _pop_curve()
	p.particle_flag_rotate_y = false
	p.angular_velocity_min = -200.0
	p.angular_velocity_max = 200.0
	p.material_override = mat(color, 0.6, true)  # unshaded so the colour stays true
	p.amount = 28
	p.lifetime = 1.0
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3(0, 1, 0)
	p.spread = 70.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -9.0, 0)
	p.position = pos
	parent.add_child(p)
	p.emitting = true
	parent.get_tree().create_timer(2.5).timeout.connect(p.queue_free)


# A few little glints that keep rising off something precious.
static func twinkle(parent: Node, pos: Vector3, color: Color) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.mesh = glint(0.11)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # light does not cast a shadow
	p.scale_amount_curve = _pop_curve()
	p.material_override = mat(color, 3.0, true)
	p.amount = 7
	p.lifetime = 1.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.55
	p.direction = Vector3(0, 1, 0)
	p.spread = 30.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.8
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	p.position = pos
	parent.add_child(p)
	return p
