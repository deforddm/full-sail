extends RefCounted
# The look of the world: water, ground, grass, clouds, stars and fireflies.

const U = preload("res://scripts/util.gd")

const NOISE_CODE = """
float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm(vec2 p) {
	return vnoise(p) * 0.5 + vnoise(p * 2.1 + 17.0) * 0.3 + vnoise(p * 4.3 + 41.0) * 0.2;
}
"""

const WATER_CODE = """
shader_type spatial;
uniform vec3 shallow : source_color = vec3(0.16, 0.74, 0.76);
uniform vec3 deep : source_color = vec3(0.03, 0.27, 0.55);
uniform vec3 foam_color : source_color = vec3(1.0, 1.0, 1.0);
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
""" + NOISE_CODE + """
float swell(vec2 p, float t) {
	float h = sin(p.x * 0.33 + t * 1.1) * 0.5 + sin(p.y * 0.27 + t * 0.9 + 1.3) * 0.5;
	h += sin((p.x + p.y) * 0.71 + t * 1.6) * 0.25;
	h += (vnoise(p * 0.9 + vec2(t * 0.35, t * 0.2)) + vnoise(p * 2.3 - vec2(t * 0.5, t * 0.3)) * 0.5) * 0.7;
	return h * 0.16;
}
void fragment() {
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wpos.xz;
	float t = TIME;
	float e = 0.35;
	float h0 = swell(p, t);
	float hx = swell(p + vec2(e, 0.0), t);
	float hz = swell(p + vec2(0.0, e), t);
	vec3 n = normalize(vec3(h0 - hx, e, h0 - hz));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	behind.xyz /= behind.w;
	float gap = max(0.0, VERTEX.z - behind.z);
	float water_depth = clamp(gap / 7.0, 0.0, 1.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(shallow, deep, smoothstep(0.0, 1.0, water_depth));
	col = mix(col, vec3(0.7, 0.88, 1.0), fres * 0.4);
	// White foam where the water meets land, sliding in and out
	float shore = 1.0 - clamp(gap / 1.6, 0.0, 1.0);
	float lace = vnoise(p * 1.7 + vec2(t * 0.4, -t * 0.3));
	float foam = smoothstep(0.45, 0.8, shore + lace * 0.45 - 0.2 + sin(t * 1.4 + shore * 9.0) * 0.1);
	// A few bright crests out on the open water
	float crest = smoothstep(0.8, 0.97, vnoise(p * 0.45 + vec2(t * 0.2, 0.0)) * 0.6 + vnoise(p * 2.9 - vec2(0.0, t * 0.6)) * 0.5);
	col = mix(col, foam_color, clamp(foam + crest * 0.3, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(mix(0.62, 0.97, water_depth) + foam, 0.0, 1.0);
	ROUGHNESS = 0.07;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
"""

const GROUND_CODE = """
shader_type spatial;
uniform vec3 sand : source_color = vec3(0.93, 0.85, 0.6);
uniform vec3 grass : source_color = vec3(0.4, 0.7, 0.3);
uniform float grass_radius = 40.0;
uniform float isle_radius = 57.0;
uniform vec2 grass_center = vec2(0.0, -4.0);
varying vec3 lpos;
""" + NOISE_CODE + """
void vertex() {
	lpos = VERTEX;
}
void fragment() {
	vec2 p = lpos.xz;
	float d = length(p - grass_center);
	float edge = d + (fbm(p * 0.22) - 0.5) * 7.0 + (vnoise(p * 1.3) - 0.5) * 1.4;
	float g = 1.0 - smoothstep(grass_radius - 1.4, grass_radius + 0.8, edge);
	float big = fbm(p * 0.11);
	float mid = vnoise(p * 1.6);
	float fine = vnoise(p * 9.0);
	vec3 gcol = grass * mix(0.74, 1.16, big);
	gcol = mix(gcol, grass * vec3(1.14, 1.1, 0.78), smoothstep(0.55, 0.85, mid) * 0.4);
	gcol *= mix(0.9, 1.07, fine);
	vec3 scol = sand * mix(0.88, 1.07, big) * mix(0.95, 1.04, fine);
	// Little ripples in the sand
	scol *= 1.0 + sin(p.x * 2.6 + vnoise(p * 0.5) * 6.0) * 0.025;
	float r = length(p);
	float wet = smoothstep(isle_radius + 0.8, isle_radius + 3.2, r);
	scol = mix(scol, sand * vec3(0.66, 0.63, 0.6), wet);
	vec3 col = mix(scol, gcol, g);
	// A darker band of soil where grass meets sand
	float band = smoothstep(0.0, 0.5, g) * (1.0 - smoothstep(0.5, 1.0, g));
	col = mix(col, col * 0.78, band * 0.6);
	float top = step(0.7, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = mix(sand * 0.7, col, top);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
"""


static func water_material() -> ShaderMaterial:
	var sh: Shader = Shader.new()
	sh.code = WATER_CODE
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = sh
	return m


static var _ground_shader: Shader = null


static func ground_material(sand: Color, grass: Color, grass_radius: float, isle_radius: float) -> ShaderMaterial:
	if _ground_shader == null:
		_ground_shader = Shader.new()
		_ground_shader.code = GROUND_CODE
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _ground_shader
	m.set_shader_parameter("sand", sand)
	m.set_shader_parameter("grass", grass)
	m.set_shader_parameter("grass_radius", grass_radius)
	m.set_shader_parameter("isle_radius", isle_radius)
	m.set_shader_parameter("grass_center", Vector2(0.0, -4.0))
	return m


# Thousands of little grass tufts, drawn in one go. spots: Array of Vector3.
static func tufts(parent: Node, spots: Array, color: Color, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var blade: CylinderMesh = CylinderMesh.new()
	blade.top_radius = 0.0
	blade.bottom_radius = 0.06
	blade.height = 0.42
	blade.radial_segments = 4
	blade.rings = 1
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.metallic_specular = 0.1
	blade.material = m
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = blade
	mm.instance_count = spots.size()
	for i in range(spots.size()):
		var s: float = rng.randf_range(0.6, 1.5)
		var tilt: Vector3 = Vector3(rng.randf_range(-16.0, 16.0), rng.randf_range(0.0, 360.0), rng.randf_range(-16.0, 16.0))
		var at: Vector3 = spots[i]
		mm.set_instance_transform(i, U.xf(at + Vector3(0, 0.2 * s, 0), tilt, Vector3(s, s * rng.randf_range(0.8, 1.5), s)))
		var shade: float = rng.randf_range(-0.12, 0.2)
		var c: Color = color.lightened(shade) if shade > 0.0 else color.darkened(-shade)
		mm.set_instance_color(i, c)
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


# Puffy clouds that drift across the sky. Returns [root node, material].
static func clouds(parent: Node) -> Array:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 1.0, 1.0)
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.emission_enabled = true
	m.emission = Color(1.0, 1.0, 1.0)
	m.emission_energy_multiplier = 0.3
	m.disable_fog = true
	var root: Node3D = Node3D.new()
	parent.add_child(root)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	var puff: SphereMesh = U.ball(1.0, 12)
	for i in range(18):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lumps: int = rng.randi_range(5, 9)
		var x: float = -float(lumps) * 5.0
		for j in range(lumps):
			var r: float = rng.randf_range(9.0, 17.0) * (1.0 - absf(float(j) - float(lumps) * 0.5) / float(lumps) * 0.9)
			x += r * 0.9
			st.append_from(puff, 0, U.xf(Vector3(x, rng.randf_range(-2.0, 3.0) + r * 0.25, rng.randf_range(-6.0, 6.0)), Vector3.ZERO, Vector3(r, r * 0.62, r * 0.85)))
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(160.0, 520.0)
		mi.position = Vector3(cos(ang) * dist, rng.randf_range(85.0, 150.0), sin(ang) * dist)
		mi.rotation.y = rng.randf_range(-0.5, 0.5)
		root.add_child(mi)
	return [root, m]


# Clouds slide slowly on the wind and come back round the other side.
static func drift_clouds(root: Node3D, delta: float, around: Vector3) -> void:
	root.position = Vector3(around.x, 0.0, around.z)
	for c in root.get_children():
		c.position.x += delta * 2.2
		if c.position.x > 540.0:
			c.position.x = -540.0


# A dome of stars for the night sky. Returns [node, material].
static func stars(parent: Node) -> Array:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.disable_fog = true
	quad.material = m
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	var count: int = 420
	mm.instance_count = count
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2024
	for i in range(count):
		var dir: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.08, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
		var s: float = rng.randf_range(3.0, 6.5)
		if rng.randf() < 0.08:
			s = rng.randf_range(8.0, 11.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), dir * 1400.0))
		var tint: float = rng.randf()
		mm.set_instance_color(i, Color(1.0, 0.92 + tint * 0.08, 0.8 + tint * 0.2))
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.rotation_degrees = Vector3(45.0, 0.0, 0.0)
	parent.add_child(node)
	return [node, m]


# Slow glowing fireflies that come out around Max at night.
static func fireflies(parent: Node) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	var bit: SphereMesh = U.ball(0.06, 6)
	p.mesh = bit
	p.material_override = U.mat(Color(0.85, 1.0, 0.45), 3.0, true)
	p.amount = 46
	p.lifetime = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(16.0, 1.3, 16.0)
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.8
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	p.emitting = false
	parent.add_child(p)
	return p


# A puff of sand or grass dust, for landings and heavy steps.
static func puff(parent: Node, pos: Vector3, color: Color, amount: int = 10) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.mesh = U.ball(0.16, 6)
	p.material_override = U.mat(Color(color.r, color.g, color.b, 0.7))
	p.amount = amount
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 0.9
	p.direction = Vector3(0, 1, 0)
	p.spread = 80.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, -2.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.position = pos
	parent.add_child(p)
	p.emitting = true
	parent.get_tree().create_timer(1.5).timeout.connect(p.queue_free)
