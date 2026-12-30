extends RefCounted
# The look of the world: water, ground, grass, clouds, stars and fireflies.

const U = preload("res://scripts/util.gd")

const NOISE_CODE = """
vec2 ghash(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}
// Smooth gradient noise, 0..1, with no blocky look
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(ghash(i), f);
	float b = dot(ghash(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(ghash(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(ghash(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return clamp(0.5 + 0.75 * mix(mix(a, b, u.x), mix(c, d, u.x), u.y), 0.0, 1.0);
}
float fbm(vec2 p) {
	mat2 turn = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8));
	float v = vnoise(p) * 0.5;
	p = turn * p * 2.03 + 17.0;
	v += vnoise(p) * 0.3;
	p = turn * p * 2.01 + 41.0;
	v += vnoise(p) * 0.2;
	return v;
}
"""

# Grass that sways in the wind: blade tips lean with slow waves that roll across the island.
const GRASS_CODE = """
shader_type spatial;
render_mode cull_back;
""" + NOISE_CODE + """
uniform vec3 walkers[8];
uniform int walker_count = 0;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lift = VERTEX.y;
	float w = sin(TIME * 1.6 + wp.x * 0.31 + wp.z * 0.23) + 0.45 * sin(TIME * 3.3 + wp.x * 0.83 - wp.z * 0.61);
	VERTEX.x += w * lift * 0.3;
	VERTEX.z += w * lift * 0.12;
	// Grass leans away from Max, Biscuit and the deckhands as they push through it
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 push = vec2(0.0);
	float pressed = 0.0;
	for (int k = 0; k < walker_count; k++) {
		vec2 off = root.xz - walkers[k].xz + vec2(0.0001, 0.0);
		float nearby = (1.0 - smoothstep(0.25, 1.25, length(off))) * step(abs(root.y - walkers[k].y), 2.0);
		push += normalize(off) * nearby;
		pressed += nearby;
	}
	pressed = clamp(pressed, 0.0, 1.0);
	if (length(push) > 1.0) {
		push = normalize(push);
	}
	vec3 lean = vec3(push.x, 0.0, push.y) * lift * 1.6;
	lean.y = -lift * 0.55 * pressed;
	// back into the tuft's own space: undo its turn and its size
	float sx = dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	float sy = dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz);
	vec3 local = (vec4(lean, 0.0) * MODEL_MATRIX).xyz;
	VERTEX += vec3(local.x / sx, local.y / sy, local.z / sx);
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	// The same drifting cloud shadows as the ground below
	float shade = smoothstep(0.4, 0.62, fbm(wp.xz * 0.035 + vec2(TIME * 0.02, TIME * 0.012)));
	COLOR.rgb *= mix(1.0, 0.74, shade);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

static var _grass_mat: ShaderMaterial = null


# Tell the grass who is walking through it (up to 8), so it leans out of their way.
static func grass_walkers(spots: PackedVector3Array) -> void:
	if _grass_mat != null:
		var count: int = mini(spots.size(), 8)
		var padded: PackedVector3Array = spots.slice(0, count)
		while padded.size() < 8:
			padded.append(Vector3(0, -99, 0))
		_grass_mat.set_shader_parameter("walkers", padded)
		_grass_mat.set_shader_parameter("walker_count", count)

# Darker corners pull the eye to the middle of the picture.
const VIGNETTE_CODE = """
shader_type canvas_item;
uniform float strength = 0.34;
void fragment() {
	float d = length((UV - 0.5) * vec2(1.15, 1.0));
	COLOR = vec4(0.01, 0.02, 0.07, smoothstep(0.38, 0.86, d) * strength);
}
"""


static func vignette(parent: Node) -> ColorRect:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 1
	parent.add_child(layer)
	var rect: ColorRect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: Shader = Shader.new()
	sh.code = VIGNETTE_CODE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	layer.add_child(rect)
	return rect

const WATER_CODE = """
shader_type spatial;
uniform vec3 shallow : source_color = vec3(0.2, 0.8, 0.78);
uniform vec3 deep : source_color = vec3(0.03, 0.25, 0.52);
uniform vec3 foam_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float night = 0.0;
uniform float shore_r = 0.0;
uniform float rain = 0.0;
uniform vec3 isles[24];  // at sea: each island's x, z and radius
uniform int isle_count = 0;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
""" + NOISE_CODE + """
float rhash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}
float swell(vec2 p, float t) {
	float h = sin(p.x * 0.33 + t * 1.1) * 0.5 + sin(p.y * 0.27 + t * 0.9 + 1.3) * 0.5;
	h += sin((p.x + p.y) * 0.71 + t * 1.6) * 0.25;
	h += (vnoise(p * 0.5 + vec2(t * 0.25, t * 0.15)) + vnoise(p * 1.3 - vec2(t * 0.4, t * 0.25)) * 0.5) * 0.9;
	return h * 0.16;
}
void fragment() {
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wpos.xz;
	float t = TIME;
	float away = smoothstep(50.0, 260.0, length(VERTEX));
	float e = 0.35;
	float h0 = swell(p, t);
	float hx = swell(p + vec2(e, 0.0), t);
	float hz = swell(p + vec2(0.0, e), t);
	vec3 n = normalize(vec3(h0 - hx, e, h0 - hz));
	n = normalize(mix(n, vec3(0.0, 1.0, 0.0), away * 0.85));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// How much water lies straight below this spot
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	behind.xyz /= behind.w;
	vec3 floor_pos = (INV_VIEW_MATRIX * vec4(behind.xyz, 1.0)).xyz;
	float down = max(0.0, wpos.y - floor_pos.y);
	float water_depth = clamp(down / 3.2, 0.0, 1.0);
	float from_mid = length(p);
	if (shore_r > 0.0) {
		// the sandy floor round an island ends under water: the sea turns deep before that edge, so it never shows
		water_depth = max(water_depth, smoothstep(shore_r + 12.5, shore_r + 18.5, from_mid));
	} else if (isle_count > 0) {
		// the same from the ship, round every island
		float keep = 1.0;
		for (int i = 0; i < isle_count; i++) {
			keep = min(keep, smoothstep(isles[i].z + 12.5, isles[i].z + 18.5, length(p - isles[i].xy)));
		}
		water_depth = max(water_depth, keep);
	}
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(shallow, deep, smoothstep(0.0, 1.0, water_depth));
	col = mix(col, vec3(0.72, 0.9, 1.0), fres * 0.45);
	// Foam: a solid white lip at the sand, then lines of foam rolling in to shore
	// (round an island the foam goes by the beach's own slope, so Max's legs and the dock posts
	// standing in the water do not get a white lip of their own)
	float fdown = down;
	if (shore_r > 0.0 && from_mid < shore_r + 21.0) {
		fdown = max(0.0, (from_mid - shore_r - 2.6) * 0.0825 - 0.14 + h0 * 0.25);
	}
	float near_shore = 1.0 - smoothstep(0.0, 1.1, fdown);
	float lace = vnoise(p * 1.4 + vec2(t * 0.3, -t * 0.25));
	float rolling = sin((fdown * 5.5 + t * 0.9) * 2.0 + lace * 2.5) * 0.5 + 0.5;
	float foam = near_shore * smoothstep(0.55, 0.9, rolling * 0.7 + lace * 0.5);
	foam = max(foam, 1.0 - smoothstep(0.03, 0.14, fdown + lace * 0.05));
	// A few soft crests out on the open water
	float crest = smoothstep(0.72, 0.9, vnoise(p * 0.3 + vec2(t * 0.15, 0.0)) * 0.6 + vnoise(p * 1.1 - vec2(0.0, t * 0.4)) * 0.5) * (1.0 - away);
	col = mix(col, foam_color, clamp(foam + crest * 0.22, 0.0, 1.0));
	// Rain: little rings where the drops land, on the water near the camera
	if (rain > 0.01) {
		float close = 1.0 - smoothstep(14.0, 34.0, length(VERTEX));
		vec2 cp = p * 0.95;
		vec2 ci = floor(cp);
		vec2 cf = fract(cp);
		float beat = t * 1.1 + rhash(ci) * 7.0;
		float ph = fract(beat);
		float turn = floor(beat);
		vec2 centre = vec2(0.32) + 0.36 * vec2(rhash(ci + turn * 1.7), rhash(ci.yx + turn * 2.3 + 5.0));
		float d = length(cf - centre);
		float ring = (1.0 - smoothstep(0.0, max(0.03, fwidth(d) * 1.6), abs(d - ph * 0.3))) * (1.0 - ph) * step(rhash(ci + turn + 9.0), rain * 0.8);
		col = mix(col, vec3(0.92, 0.97, 1.0), ring * 0.65 * close);
	}
	ALBEDO = col * mix(1.0, 0.3, night);
	// Glitter: little points of sunlight (or moonlight) that twinkle on the near water
	float glit = vnoise(p * 5.0 + vec2(t * 0.9, t * 0.6)) * vnoise(p * 7.3 - vec2(t * 0.7, -t * 0.5));
	EMISSION = vec3(1.0, 0.96, 0.82) * smoothstep(0.56, 0.7, glit) * (1.0 - smoothstep(20.0, 110.0, length(VERTEX))) * mix(0.45, 0.2, night);
	ALPHA = clamp(mix(0.55, 0.97, water_depth) + foam, 0.0, 1.0);
	ROUGHNESS = mix(0.17, 0.34, away);
	METALLIC = 0.0;
	SPECULAR = 0.5;
}
"""

const GROUND_CODE = """
shader_type spatial;
uniform vec3 sand : source_color = vec3(0.93, 0.85, 0.6);
uniform vec3 grass : source_color = vec3(0.4, 0.7, 0.3);
uniform float grass_gain = 0.62;
uniform float grass_radius = 40.0;
uniform float isle_radius = 57.0;
uniform vec2 grass_center = vec2(0.0, -4.0);
uniform float ember = 0.0;
uniform vec4 glint = vec4(0.0);
varying vec3 lpos;
""" + NOISE_CODE + """
void vertex() {
	lpos = VERTEX;
}
void fragment() {
	vec2 p = lpos.xz;
	float d = length(p - grass_center);
	float edge = d + (fbm(p * 0.16) - 0.5) * 9.0;
	float g = 1.0 - smoothstep(grass_radius - 1.6, grass_radius + 0.6, edge);
	vec3 gbase = grass * grass_gain;
	// Broad light and dark meadow patches
	float big = fbm(p * 0.06);
	vec3 gcol = mix(gbase * 0.52, gbase * 1.18, smoothstep(0.3, 0.7, big));
	// Sunny yellow-green clover patches
	float clover = smoothstep(0.56, 0.7, fbm(p * 0.17 + 31.0));
	gcol = mix(gcol, gbase * vec3(1.32, 1.2, 0.62), clover * 0.55);
	// Dark tufty speckle and fine blade streaks
	float speck = vnoise(p * 2.7);
	gcol *= mix(0.8, 1.1, speck);
	float streak = vnoise(vec2(p.x * 13.0 + vnoise(p * 1.9) * 4.0, p.y * 2.4));
	gcol *= mix(0.88, 1.08, streak);
	// Sand: soft dunes, ripples and grains
	float dune = fbm(p * 0.09 + 9.0);
	vec3 scol = sand * 0.9 * mix(0.84, 1.06, dune);
	scol *= 1.0 + sin(p.x * 2.3 + p.y * 0.8 + vnoise(p * 0.4) * 7.0) * 0.035;
	scol *= mix(0.93, 1.03, vnoise(p * 17.0));
	scol = mix(scol, sand * 0.55, smoothstep(0.78, 0.9, vnoise(p * 6.0)) * 0.35);
	float r = length(p);
	float wet = smoothstep(isle_radius + 3.4, isle_radius + 5.4, r);
	scol = mix(scol, sand * vec3(0.6, 0.58, 0.55), wet);
	// Under the shallow water, wobbling lines of light dance on the sand
	float caus = vnoise(p * 0.9 + vec2(TIME * 0.35, TIME * 0.2)) * vnoise(p * 1.3 - vec2(TIME * 0.3, -TIME * 0.25));
	scol += vec3(0.2, 0.26, 0.2) * (1.0 - abs(smoothstep(0.18, 0.34, caus) * 2.0 - 1.0)) * wet;
	// Patches of bare earth in the meadow
	// (these reuse noise already worked out above, to keep the ground cheap to draw)
	float grit = mix(0.84, 1.1, vnoise(p * 5.0));
	vec3 soil = mix(sand, grass, 0.22) * 0.6 * grit;
	float bare = smoothstep(0.6, 0.72, dune * 0.62 + (1.0 - big) * 0.38);
	gcol = mix(gcol, soil, bare * 0.55);
	vec3 col = mix(scol, gcol, g);
	// A trodden path winds from the landing to the middle of the island (island.gd on_path has the same wiggle)
	float taper = 1.0 - smoothstep(isle_radius - 22.0, isle_radius - 6.0, p.y);
	float pcx = (sin(p.y * 0.11) * 4.5 + sin(p.y * 0.045 + 1.3) * 3.0) * taper;
	float pd = abs(p.x - pcx) + (speck - 0.5) * 0.7;
	float trail = (1.0 - smoothstep(0.8, 1.5, pd)) * smoothstep(-8.0, -4.5, p.y) * (1.0 - smoothstep(isle_radius - 1.0, isle_radius + 2.0, p.y));
	col = mix(col, sand * vec3(0.66, 0.58, 0.5) * grit, trail * 0.85 * g);
	// A darker band of soil and dry grass where meadow meets sand
	float band = smoothstep(0.0, 0.5, g) * (1.0 - smoothstep(0.5, 1.0, g));
	col = mix(col, mix(scol, gcol, 0.5) * 0.7, band * 0.75);
	// Soft cloud shadows drift slowly across the island
	float shade = smoothstep(0.4, 0.62, fbm(p * 0.035 + vec2(TIME * 0.02, TIME * 0.012)));
	col *= mix(1.0, 0.74, shade);
	float top = step(0.6, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	if (ember > 0.0) {
		// Volcano islands: thin glowing cracks wander through the scorched ground
		// (the cracks run along the borders of uneven cells, so they are one width, meet in real forks and have corners)
		vec2 cp = p * 0.3 + 50.0 + (vec2(vnoise(p * 0.55), vnoise(p * 0.55 + 7.3)) - 0.5) * 0.3;
		vec2 ci = floor(cp);
		vec2 cf = fract(cp);
		vec2 near_off = vec2(0.0);
		vec2 near_to = vec2(0.0);
		float best = 8.0;
		for (int cy = -1; cy <= 1; cy++) {
			for (int cx = -1; cx <= 1; cx++) {
				vec2 off = vec2(float(cx), float(cy));
				vec2 to = off + (ghash(ci + off) * 0.5 + 0.5) - cf;
				float dd = dot(to, to);
				if (dd < best) {
					best = dd;
					near_to = to;
					near_off = off;
				}
			}
		}
		float seam = 8.0;
		for (int cy = -2; cy <= 2; cy++) {
			for (int cx = -2; cx <= 2; cx++) {
				vec2 off = near_off + vec2(float(cx), float(cy));
				vec2 to = off + (ghash(ci + off) * 0.5 + 0.5) - cf;
				vec2 gap = to - near_to;
				if (dot(gap, gap) > 0.0001) {
					seam = min(seam, dot(0.5 * (near_to + to), normalize(gap)));
				}
			}
		}
		float patchy = smoothstep(0.42, 0.6, vnoise(p * 0.07 + 20.0));
		float keep = g * (1.0 - trail) * top * ember * step(0.02, patchy);
		// cracks narrow to a point where a patch ends
		// (and some stretches close up, so the cracks do not join into a net)
		float wide = mix(0.2, 1.0, patchy) * smoothstep(0.3, 0.5, vnoise(p * 0.3 + 90.0));
		keep *= step(0.06, wide);
		wide = max(wide, 0.05);
		col *= 1.0 - 0.6 * (1.0 - smoothstep(0.015 * wide, 0.16 * wide, seam)) * keep * patchy;
		float soft = fwidth(seam) * 1.5;  // a softer edge up close, where a hard one showed as saw teeth
		float glow = (1.0 - smoothstep(0.012 * wide - soft, 0.032 * wide + soft, seam)) * keep;
		EMISSION = vec3(1.0, 0.15, 0.01) * glow * (1.0 + 0.3 * sin(TIME * 1.4 + p.x * 0.35 + p.y * 0.2));
	}
	if (glint.a > 0.0) {
		// Snow crystals and star dust: sparse specks in the ground that twinkle one after another
		vec2 gp = p * 2.6;
		vec2 gi = floor(gp);
		vec2 seed2 = ghash(gi + 300.0);
		vec2 spot = seed2 * 0.3 + 0.5;
		float lit = step(0.72, fract(seed2.x * 7.31 + seed2.y * 3.17 + 0.5));
		float wink = pow(0.5 + 0.5 * sin(TIME * (1.2 + seed2.y) + seed2.x * 40.0), 6.0);
		float dotty = 1.0 - smoothstep(0.03, 0.11, length(fract(gp) - spot));
		EMISSION += glint.rgb * dotty * lit * wink * glint.a * top;
	}
	ALBEDO = mix(sand * 0.6, col, top);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
"""


const LAVA_CODE = """
shader_type spatial;
render_mode unshaded;
""" + NOISE_CODE + """
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wpos.xz * 0.45;
	float slow = TIME * 0.05;
	// two layers of noise sliding past each other make a crawling, cracked crust
	float a = fbm(p + vec2(slow, -slow * 0.7));
	float b = fbm(p * 1.9 - vec2(slow * 1.3, slow));
	float heat = smoothstep(0.32, 0.62, a * 0.6 + b * 0.5);
	float pulse = 0.85 + 0.15 * sin(TIME * 1.7 + a * 9.0);
	vec3 crust = vec3(0.16, 0.03, 0.01);
	vec3 hot = vec3(1.0, 0.36, 0.03);
	vec3 white = vec3(1.0, 0.86, 0.35);
	vec3 col = mix(crust, hot, heat);
	col = mix(col, white, smoothstep(0.75, 1.0, heat) * 0.8);
	ALBEDO = col * pulse * 1.7;
}
"""

static var _lava_mat: ShaderMaterial = null


# Glowing lava that slowly crawls, with dark crust and bright cracks.
static func lava_material() -> ShaderMaterial:
	if _lava_mat == null:
		var sh: Shader = Shader.new()
		sh.code = LAVA_CODE
		_lava_mat = ShaderMaterial.new()
		_lava_mat.shader = sh
	return _lava_mat


# White foam churned up behind a moving ship. Stays on the water where it was made.
static var _soft_dot: GradientTexture2D = null


# A round white dot that fades softly to nothing at its rim: foam, dust and mist are made of these.
static func soft_dot() -> GradientTexture2D:
	if _soft_dot == null:
		var g: Gradient = Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.8))
		_soft_dot = GradientTexture2D.new()
		_soft_dot.gradient = g
		_soft_dot.width = 64
		_soft_dot.height = 64
		_soft_dot.fill = GradientTexture2D.FILL_RADIAL
		_soft_dot.fill_from = Vector2(0.5, 0.5)
		_soft_dot.fill_to = Vector2(1.0, 0.5)
	return _soft_dot


static func wake(parent: Node, pos: Vector3) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	var blob: PlaneMesh = PlaneMesh.new()
	blob.size = Vector2(1.5, 1.5)
	p.mesh = blob
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = soft_dot()
	m.albedo_color = Color(1.0, 1.0, 1.0, 0.95)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	p.material_override = m
	p.amount = 420
	p.lifetime = 4.2
	p.local_coords = false
	p.direction = Vector3(0, 0, 1)
	p.spread = 75.0
	p.flatness = 1.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 2.6
	p.gravity = Vector3.ZERO
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.1, 0.02, 0.4)
	p.scale_amount_min = 0.9
	p.scale_amount_max = 2.2
	# Each patch of foam spreads wider as it thins out, so the patches run together into one trail
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0.0, 0.5))
	shrink.add_point(Vector2(0.3, 1.0))
	shrink.add_point(Vector2(1.0, 1.5))
	p.scale_amount_curve = shrink
	# The foam melts away into the water instead of popping out
	var melt: Gradient = Gradient.new()
	melt.set_color(0, Color(1.0, 1.0, 1.0, 0.9))
	melt.set_color(1, Color(0.85, 0.95, 1.0, 0.0))
	melt.add_point(0.35, Color(1.0, 1.0, 1.0, 0.7))
	p.color_ramp = melt
	p.position = pos
	p.emitting = false
	parent.add_child(p)
	return p


# White spray thrown up where the bow cuts the water.
static func spray(parent: Node, pos: Vector3) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	var dot: QuadMesh = QuadMesh.new()
	dot.size = Vector2(0.7, 0.7)
	p.mesh = dot
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = soft_dot()
	m.albedo_color = Color(1.0, 1.0, 1.0, 0.7)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	p.material_override = m
	p.amount = 40
	p.lifetime = 0.9
	p.local_coords = false
	p.direction = Vector3(0, 1, 0.3)
	p.spread = 55.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.6
	p.gravity = Vector3(0, -7.0, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.9, 0.05, 0.3)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var melt: Gradient = Gradient.new()
	melt.set_color(0, Color(1.0, 1.0, 1.0, 0.8))
	melt.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	p.color_ramp = melt
	p.position = pos
	p.emitting = false
	parent.add_child(p)
	return p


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
	m.set_shader_parameter("grass_gain", 0.95 if grass.get_luminance() > 0.8 else 0.62)
	return m


# Thousands of little grass tufts, drawn in one go. spots: Array of Vector3.
static func tufts(parent: Node, spots: Array, color: Color, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	# One tuft: a fan of thin blades. Their normals point up, so they take the light like the ground.
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in range(6):
		var a: float = TAU * float(b) / 6.0 + 0.4
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-sin(a), 0.0, cos(a))
		var h: float = 0.2 + 0.07 * float(b % 3)
		var root: Vector3 = out * 0.04
		var tip: Vector3 = out * (0.1 + 0.04 * float(b % 2)) + Vector3(0, h, 0)
		# Each blade is drawn twice, once for each side, both with the normal up: a blade seen
		# from behind would otherwise be lit from below and turn black
		var corners: Array = [[root - side * 0.035, 0.8], [root + side * 0.035, 0.8], [tip, 1.12]]
		for order in [[0, 1, 2], [1, 0, 2]]:
			for idx in order:
				var corner: Array = corners[idx]
				st.set_normal(Vector3.UP)
				var shade: float = corner[1]
				st.set_color(Color(shade, shade, shade))
				st.add_vertex(corner[0])
	var blade: ArrayMesh = st.commit()
	if _grass_mat == null:
		var sh: Shader = Shader.new()
		sh.code = GRASS_CODE
		_grass_mat = ShaderMaterial.new()
		_grass_mat.shader = sh
	blade.surface_set_material(0, _grass_mat)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = blade
	mm.instance_count = spots.size()
	for i in range(spots.size()):
		var s: float = rng.randf_range(0.7, 1.5)
		var at: Vector3 = spots[i]
		mm.set_instance_transform(i, U.xf(at, Vector3(0, rng.randf_range(0.0, 360.0), 0), Vector3(s, s * rng.randf_range(0.8, 1.4), s)))
		var tone: float = rng.randf_range(-0.1, 0.25)
		var c: Color = color.lightened(tone) if tone > 0.0 else color.darkened(-tone)
		if rng.randf() < 0.07:
			c = c.lerp(Color(0.85, 0.8, 0.3), 0.5)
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
	# round stars with a small bright heart and a faint glow round it, instead of little squares
	var sg: Gradient = Gradient.new()
	sg.set_color(0, Color(1, 1, 1, 1))
	sg.set_color(1, Color(1, 1, 1, 0))
	sg.add_point(0.2, Color(1, 1, 1, 0.85))
	sg.add_point(0.42, Color(1, 1, 1, 0.16))
	var star_tex: GradientTexture2D = GradientTexture2D.new()
	star_tex.gradient = sg
	star_tex.width = 32
	star_tex.height = 32
	star_tex.fill = GradientTexture2D.FILL_RADIAL
	star_tex.fill_from = Vector2(0.5, 0.5)
	star_tex.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = star_tex
	quad.material = m
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	var count: int = 650
	mm.instance_count = count
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2024
	for i in range(count):
		var dir: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.08, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
		var s: float = rng.randf_range(12.0, 20.0)
		if rng.randf() < 0.08:
			s = rng.randf_range(24.0, 30.0)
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


# Bright butterflies that flutter around Max on sunny days.
static func butterflies(parent: Node) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	# a real butterfly: two pairs of wings and a dark body, flapping in the shader
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white: Color = Color(1, 1, 1)
	var edge: Color = Color(0.3, 0.3, 0.34)
	var low: Color = Color(0.85, 0.85, 0.85)
	var dark: Color = Color(0.12, 0.09, 0.09)
	for side in [1.0, -1.0]:
		var pts: Array = [
			[Vector3(0.012, 0, 0.02), white], [Vector3(0.15, 0, 0.13), edge], [Vector3(0.19, 0, 0.03), edge],
			[Vector3(0.012, 0, 0.02), white], [Vector3(0.19, 0, 0.03), edge], [Vector3(0.11, 0, -0.02), white],
			[Vector3(0.012, 0, -0.01), low], [Vector3(0.11, 0, -0.02), low], [Vector3(0.12, 0, -0.12), edge],
			[Vector3(0.012, 0, -0.01), low], [Vector3(0.12, 0, -0.12), edge], [Vector3(0.04, 0, -0.1), low]]
		for pt in pts:
			st.set_color(pt[1])
			st.add_vertex(Vector3(pt[0].x * side, 0.0, pt[0].z))
	for tri in [[Vector3(0.016, 0.004, 0.0), Vector3(0, 0.004, 0.11), Vector3(-0.016, 0.004, 0.0)], [Vector3(0.016, 0.004, 0.0), Vector3(-0.016, 0.004, 0.0), Vector3(0, 0.004, -0.1)]]:
		for v in tri:
			st.set_color(dark)
			st.add_vertex(v)
	p.mesh = st.commit()
	var sh: Shader = Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex() {
	float id = float(INSTANCE_ID);
	float flap = sin(TIME * 15.0 + id * 1.7) * 0.85 + 0.3;
	VERTEX.y += abs(VERTEX.x) * flap;
	VERTEX.x *= 1.0 - 0.25 * abs(flap);
	float yaw = id * 2.4 + TIME * 0.35;
	VERTEX.xz = vec2(VERTEX.x * cos(yaw) - VERTEX.z * sin(yaw), VERTEX.x * sin(yaw) + VERTEX.z * cos(yaw));
}
void fragment() {
	if (length(VERTEX) < 1.8) {
		discard;  // one right in front of the camera would fill the view
	}
	ALBEDO = pow(clamp(COLOR.rgb, vec3(0.0), vec3(1.0)), vec3(2.2));  // edge smoothing can hand over colours a hair below zero, and pow of those is not a number
}
"""
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = sh
	p.material_override = m
	var hues: Gradient = Gradient.new()
	hues.set_color(0, Color(1.0, 0.72, 0.05))
	hues.set_color(1, Color(0.2, 0.55, 1.0))
	hues.add_point(0.35, Color(1.0, 0.25, 0.55))
	hues.add_point(0.7, Color(1.0, 1.0, 1.0))
	p.color_initial_ramp = hues
	p.amount = 16
	p.lifetime = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(15.0, 0.8, 15.0)
	p.direction = Vector3(1, 0.2, 0)
	p.spread = 180.0
	p.flatness = 0.8
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.5
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.9
	p.scale_amount_max = 1.5
	var fade: Curve = Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.08, 1.0))
	fade.add_point(Vector2(0.92, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = fade
	p.local_coords = false
	p.emitting = false
	parent.add_child(p)
	return p


# Things that drift in the air around Max: "snow", "embers" or "leaves".
static func drift(parent: Node, kind: String) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	var leaf_shape: Mesh = null
	var bit: BoxMesh = BoxMesh.new()
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Bits that drift right past the camera fade out, so they never fill the view
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = 2.5
	m.distance_fade_max_distance = 7.0
	var hues: Gradient = Gradient.new()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.spread = 25.0
	p.angular_velocity_min = -120.0
	p.angular_velocity_max = 120.0
	if kind == "snow":
		bit.size = Vector3(0.07, 0.07, 0.07)
		hues.set_color(0, Color(1.0, 1.0, 1.0))
		hues.set_color(1, Color(0.85, 0.93, 1.0))
		p.amount = 170
		p.lifetime = 6.0
		p.emission_box_extents = Vector3(17.0, 0.5, 17.0)
		p.direction = Vector3(0.25, -1, 0.1)
		p.initial_velocity_min = 1.6
		p.initial_velocity_max = 2.6
		p.gravity = Vector3.ZERO
	elif kind == "embers":
		bit.size = Vector3(0.06, 0.06, 0.06)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.45, 0.1)
		m.emission_energy_multiplier = 2.5
		hues.set_color(0, Color(1.0, 0.75, 0.25))
		hues.set_color(1, Color(1.0, 0.3, 0.08))
		p.amount = 60
		p.lifetime = 5.0
		p.emission_box_extents = Vector3(16.0, 0.4, 16.0)
		p.direction = Vector3(0.2, 1, 0.1)
		p.initial_velocity_min = 0.8
		p.initial_velocity_max = 2.0
		p.gravity = Vector3(0.3, 0.25, 0.0)
	elif kind == "sprinkles":
		# sugar sprinkles in every colour, tumbling down slowly
		bit.size = Vector3(0.28, 0.075, 0.075)
		hues.set_color(0, Color(1.0, 0.08, 0.4))
		hues.set_color(1, Color(0.1, 0.35, 1.0))
		hues.add_point(0.25, Color(1.0, 0.7, 0.0))
		hues.add_point(0.5, Color(0.05, 0.75, 0.25))
		hues.add_point(0.75, Color(0.6, 0.15, 0.9))
		p.amount = 150
		p.preprocess = 4.0
		p.lifetime = 5.0
		p.emission_box_extents = Vector3(20.0, 0.5, 20.0)
		p.direction = Vector3(0.3, -1, 0.15)
		p.spread = 35.0
		p.initial_velocity_min = 1.3
		p.initial_velocity_max = 2.2
		p.gravity = Vector3.ZERO
		p.angular_velocity_min = -300.0
		p.angular_velocity_max = 300.0
	else:
		# a real leaf shape: a pointed oval folded a little along its middle, with a darker rib
		var lt: SurfaceTool = SurfaceTool.new()
		lt.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rim: Array = [Vector3(-0.2, 0, 0), Vector3(-0.08, 0.035, 0.08), Vector3(0.07, 0.03, 0.072), Vector3(0.2, 0, 0), Vector3(0.07, 0.03, -0.072), Vector3(-0.08, 0.035, -0.08)]
		for k in range(6):
			var a: Vector3 = rim[k]
			var b: Vector3 = rim[(k + 1) % 6]
			for v in [Vector3(0, 0, 0), a, b]:
				lt.set_color(Color(0.62, 0.62, 0.62) if absf(v.z) < 0.01 else Color(1, 1, 1))
				lt.add_vertex(v)
		leaf_shape = lt.commit()
		hues.set_color(0, Color(0.3, 0.75, 0.2))
		hues.set_color(1, Color(0.95, 0.6, 0.15))
		hues.add_point(0.6, Color(0.6, 0.85, 0.25))
		p.amount = 40
		p.lifetime = 7.0
		p.emission_box_extents = Vector3(15.0, 0.5, 15.0)
		p.direction = Vector3(0.5, -1, 0.2)
		p.spread = 40.0
		p.initial_velocity_min = 0.7
		p.initial_velocity_max = 1.4
		p.gravity = Vector3.ZERO
		p.angular_velocity_min = -260.0
		p.angular_velocity_max = 260.0
	p.mesh = leaf_shape if leaf_shape != null else bit
	p.material_override = m
	p.color_initial_ramp = hues
	var fade: Curve = Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.1, 1.0))
	fade.add_point(Vector2(0.85, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = fade
	p.local_coords = false
	p.emitting = false
	parent.add_child(p)
	return p


# A puff of sand or grass dust, for landings and heavy steps.
static func puff(parent: Node, pos: Vector3, color: Color, amount: int = 10) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	var dot: QuadMesh = QuadMesh.new()
	dot.size = Vector2(0.5, 0.5)
	p.mesh = dot
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = soft_dot()
	m.albedo_color = Color(color.r, color.g, color.b, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	p.material_override = m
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


# A seagull: a small white bird with two wings that flap. Returns the node; wings are in meta "wings".
static func gull(parent: Node) -> Node3D:
	var bird: Node3D = Node3D.new()
	parent.add_child(bird)
	var white: Color = Color(0.97, 0.97, 0.98)
	var body: MeshInstance3D = U.mesh(bird, U.ball(0.22, 8), white, Vector3.ZERO)
	body.scale = Vector3(0.8, 0.8, 1.9)
	U.mesh(bird, U.ball(0.13, 8), white, Vector3(0, 0.07, -0.42))
	U.mesh(bird, U.cyl_low(0.0, 0.04, 0.16, 5), Color(1.0, 0.7, 0.15), Vector3(0, 0.05, -0.6), Vector3(-90, 0, 0))
	var wings: Array = []
	for side in [-1.0, 1.0]:
		var pivot: Node3D = Node3D.new()
		pivot.position = Vector3(0.1 * side, 0.05, 0.0)
		bird.add_child(pivot)
		U.mesh(pivot, U.box(Vector3(0.95, 0.04, 0.34)), white, Vector3(0.5 * side, 0, 0))
		U.mesh(pivot, U.box(Vector3(0.3, 0.04, 0.2)), Color(0.25, 0.25, 0.3), Vector3(1.05 * side, 0, 0.02))
		wings.append(pivot)
	bird.set_meta("wings", wings)
	return bird


# A pterosaur for Fossil Dunes: a leathery flier with a long beak and a head crest. Same shape of
# node as the gull (wings in meta "wings"), so the island flies it the same way.
# A bat for Pumpkin Hollow: round dark body, big ears, scalloped wings. Same shape of node as the gull.
static func bat(parent: Node) -> Node3D:
	var bird: Node3D = Node3D.new()
	parent.add_child(bird)
	var fur: Color = Color(0.2, 0.15, 0.28)
	var skin: Color = Color(0.55, 0.38, 0.68)
	var body: MeshInstance3D = U.mesh(bird, U.ball(0.2, 8), fur, Vector3.ZERO)
	body.scale = Vector3(0.9, 0.85, 1.3)
	U.mesh(bird, U.ball(0.14, 8), fur, Vector3(0, 0.06, -0.26))
	for side in [-1.0, 1.0]:
		U.mesh(bird, U.cyl_low(0.0, 0.06, 0.18, 4), fur, Vector3(0.08 * side, 0.22, -0.26), Vector3(0, 0, -14.0 * side))
		U.mesh(bird, U.ball(0.03, 6), Color(1.0, 0.85, 0.3), Vector3(0.06 * side, 0.08, -0.38), Vector3.ZERO, 1.0)
	var wings: Array = []
	for side in [-1.0, 1.0]:
		var pivot: Node3D = Node3D.new()
		pivot.position = Vector3(0.12 * side, 0.04, 0.0)
		bird.add_child(pivot)
		U.mesh(pivot, U.box(Vector3(0.55, 0.03, 0.5)), skin, Vector3(0.3 * side, 0, 0.0), Vector3.ZERO, 0.12)
		U.mesh(pivot, U.box(Vector3(0.45, 0.03, 0.36)), skin, Vector3(0.75 * side, 0, -0.03), Vector3.ZERO, 0.12)
		# three points along the back edge make the wing look scalloped
		for k in range(3):
			U.mesh(pivot, U.cyl_low(0.0, 0.11, 0.22, 4), skin, Vector3((0.2 + 0.3 * float(k)) * side, 0, 0.3 - 0.05 * float(k)), Vector3(90, 0, 0)).scale = Vector3(1.0, 1.0, 0.2)
		U.mesh(pivot, U.box(Vector3(1.0, 0.04, 0.06)), fur, Vector3(0.5 * side, 0.01, -0.22))
		wings.append(pivot)
	bird.set_meta("wings", wings)
	return bird


static func ptero(parent: Node) -> Node3D:
	var bird: Node3D = Node3D.new()
	parent.add_child(bird)
	var hide: Color = Color(0.72, 0.42, 0.22)
	var skin: Color = Color(0.9, 0.68, 0.38)
	var body: MeshInstance3D = U.mesh(bird, U.ball(0.2, 8), hide, Vector3.ZERO)
	body.scale = Vector3(0.8, 0.8, 2.1)
	U.mesh(bird, U.ball(0.13, 8), hide, Vector3(0, 0.08, -0.46))
	# long beak forward, crest swept back over the neck
	U.mesh(bird, U.cyl_low(0.0, 0.055, 0.5, 5), Color(0.95, 0.8, 0.35), Vector3(0, 0.06, -0.8), Vector3(-90, 0, 0))
	U.mesh(bird, U.cyl_low(0.0, 0.05, 0.36, 5), Color(0.85, 0.25, 0.15), Vector3(0, 0.2, -0.3), Vector3(62, 0, 0))
	U.mesh(bird, U.cyl_low(0.0, 0.05, 0.3, 5), hide, Vector3(0, 0.0, 0.52), Vector3(90, 0, 0))
	var wings: Array = []
	for side in [-1.0, 1.0]:
		var pivot: Node3D = Node3D.new()
		pivot.position = Vector3(0.1 * side, 0.05, 0.0)
		bird.add_child(pivot)
		U.mesh(pivot, U.box(Vector3(0.8, 0.04, 0.62)), skin, Vector3(0.42 * side, 0, 0.05))
		U.mesh(pivot, U.box(Vector3(0.6, 0.04, 0.4)), skin, Vector3(1.05 * side, 0, -0.04))
		U.mesh(pivot, U.box(Vector3(0.4, 0.04, 0.2)), hide, Vector3(1.5 * side, 0, -0.12))
		U.mesh(pivot, U.box(Vector3(1.6, 0.05, 0.07)), hide, Vector3(0.85 * side, 0.01, -0.25))
		wings.append(pivot)
	bird.set_meta("wings", wings)
	return bird


# A red and white lighthouse on a rock. The child named "beam" holds two light beams:
# turn it and show it at night.
static func lighthouse(parent: Node, pos: Vector3) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = pos
	parent.add_child(root)
	var white: Color = Color(0.96, 0.95, 0.9)
	var red: Color = Color(0.85, 0.18, 0.15)
	var parts: Array = []
	parts.append([U.ball(1.0, 12), Color(0.42, 0.4, 0.4), U.xf(Vector3(0, -0.6, 0), Vector3.ZERO, Vector3(5.0, 2.4, 5.0))])
	parts.append([U.ball(1.0, 8), Color(0.36, 0.35, 0.36), U.xf(Vector3(3.2, -0.5, 1.5), Vector3.ZERO, Vector3(2.2, 1.4, 2.0))])
	parts.append([U.ball(1.0, 8), Color(0.47, 0.45, 0.44), U.xf(Vector3(-2.8, -0.6, -2.0), Vector3.ZERO, Vector3(2.4, 1.3, 2.2))])
	# The tower narrows as it climbs, in four painted bands
	var widths: Array = [2.3, 2.05, 1.8, 1.55, 1.3]
	for i in range(4):
		var band: CylinderMesh = U.cyl(widths[i + 1], widths[i], 3.6)
		band.radial_segments = 16
		parts.append([band, white if i % 2 == 0 else red, U.xf(Vector3(0, 3.0 + i * 3.6, 0))])
	var deck: CylinderMesh = U.cyl(2.2, 2.2, 0.35)
	deck.radial_segments = 16
	parts.append([deck, Color(0.25, 0.25, 0.28), U.xf(Vector3(0, 15.75, 0))])
	var roof: CylinderMesh = U.cyl(0.0, 1.7, 1.6)
	roof.radial_segments = 16
	parts.append([roof, red, U.xf(Vector3(0, 19.1, 0))])
	parts.append([U.box(Vector3(0.9, 1.7, 0.2)), Color(0.35, 0.22, 0.12), U.xf(Vector3(0, 2.0, 2.25))])
	U.baked(root, U.merge(parts))
	var lamp: CylinderMesh = U.cyl(1.25, 1.25, 2.4)
	lamp.radial_segments = 12
	U.mesh(root, lamp, Color(1.0, 0.92, 0.55), Vector3(0, 17.1, 0), Vector3.ZERO, 2.2)
	var beam: Node3D = Node3D.new()
	beam.name = "beam"
	beam.position = Vector3(0, 17.1, 0)
	root.add_child(beam)
	# The beam is brightest at the lamp, fades to nothing along its length, and has soft edges
	var beam_shader: Shader = Shader.new()
	beam_shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float along = clamp(1.0 - UV.y * 2.0, 0.0, 1.0);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = vec3(1.0, 0.93, 0.62);
	ALPHA = 0.3 * along * along * smoothstep(0.1, 0.9, facing);
}
"""
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = beam_shader
	for side in [-1.0, 1.0]:
		var cone: CylinderMesh = U.cyl(0.5, 3.6, 70.0)
		cone.radial_segments = 12
		cone.cap_top = false
		cone.cap_bottom = false
		var ray: MeshInstance3D = MeshInstance3D.new()
		ray.mesh = cone
		ray.material_override = mat
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray.rotation = Vector3(0, 0, side * (PI * 0.5 - 0.05))
		ray.position = Vector3(side * 35.2, -1.75, 0)
		beam.add_child(ray)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.light_color = Color(1.0, 0.9, 0.6)
	glow.light_energy = 2.5
	glow.omni_range = 30.0
	beam.add_child(glow)
	beam.visible = false
	return root


# Northern lights: tall glowing curtains that ripple slowly across the night sky.
const AURORA_CODE = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float strength = 0.0;
uniform float phase = 0.0;
uniform vec3 low_color : source_color = vec3(0.2, 1.0, 0.5);
uniform vec3 high_color : source_color = vec3(0.6, 0.3, 1.0);
void vertex() {
	VERTEX.z += sin(VERTEX.x * 0.012 + TIME * 0.12 + phase) * 45.0 + sin(VERTEX.x * 0.031 - TIME * 0.07 + phase * 2.0) * 18.0;
}
void fragment() {
	float rays = 0.55 + 0.45 * sin(UV.x * 90.0 + TIME * 0.5 + phase) * sin(UV.x * 37.0 - TIME * 0.23);
	float rise = pow(clamp(UV.y, 0.0, 1.0), 1.6) * smoothstep(1.0, 0.93, UV.y);
	float ends = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	ALBEDO = mix(high_color, low_color, UV.y);
	ALPHA = clamp(rise * rays * ends * strength * 0.75, 0.0, 1.0);
}
"""

static func aurora(parent: Node) -> Node3D:
	var root: Node3D = Node3D.new()
	parent.add_child(root)
	var sh: Shader = Shader.new()
	sh.code = AURORA_CODE
	var rows: Array = [[Vector3(-40, 105, -330), 8.0, 0.0, 560.0], [Vector3(230, 120, -200), -48.0, 2.1, 460.0], [Vector3(-260, 112, -150), 55.0, 4.4, 420.0]]
	for row in rows:
		var plane: PlaneMesh = PlaneMesh.new()
		plane.orientation = PlaneMesh.FACE_Z
		plane.size = Vector2(float(row[3]), 130.0)
		plane.subdivide_width = 48
		plane.subdivide_depth = 2
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("phase", float(row[2]))
		mat.set_shader_parameter("strength", 0.0)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = plane
		mi.material_override = mat
		mi.position = row[0]
		mi.rotation_degrees = Vector3(0, float(row[1]), 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 80.0
		root.add_child(mi)
	return root


static func set_aurora(root: Node3D, strength: float) -> void:
	root.visible = strength > 0.01
	for mi in root.get_children():
		mi.material_override.set_shader_parameter("strength", strength)


# One of the kraken's arms rising out of the sea (also shown round the island from the ship)
static func tentacle(tall: float) -> Mesh:
	var skin: Color = Color(0.42, 0.1, 0.22)
	var parts: Array = []
	var at: Vector3 = Vector3(0, -1.6, 0)
	var lean: float = 0.0
	for j in range(17):
		var t: float = float(j) / 16.0
		var thick: float = lerpf(1.0, 0.16, pow(t, 0.8)) * tall
		var tone: Color = skin.darkened(0.12 * float(j % 2))
		parts.append([U.ball(1.0, 10), tone, U.xf(at, Vector3(0, 0, -rad_to_deg(lean)), Vector3(thick, thick * 1.25, thick))])
		if j > 2:
			# pale suckers down the inside of the curl
			var inward: Vector3 = Vector3(cos(lean), -sin(lean), 0.0)
			for side in [-1.0, 1.0]:
				parts.append([U.ball(thick * 0.3, 6), Color(0.95, 0.72, 0.78), U.xf(at + inward * thick * 0.88 + Vector3(0, 0, side * thick * 0.33), Vector3.ZERO, Vector3(1.0, 1.0, 1.0))])
		lean += 0.02 + 0.3 * t * t * 1.9
		at += Vector3(sin(lean), cos(lean), 0.0) * thick * 0.95
	return U.merge(parts)


# The ring of cloud that Skyreach Isle floats on, with a gap where the ship lies
static func cloud_bank(radius: float) -> Mesh:
	var puffs: Array = []
	for k in range(46):
		var around: float = TAU * float(k) / 46.0
		if absf(angle_difference(around, PI * 0.5)) < 0.3:
			continue  # a gap where the ship lies
		var out: float = radius + 9.0 + 7.0 * absf(sin(float(k) * 1.9))
		var mid: Vector3 = Vector3(cos(around) * out, 0.2, sin(around) * out)
		for j in range(4):
			var r: float = 2.4 + 1.5 * absf(sin(float(k * 3 + j) * 1.3))
			var off: Vector3 = Vector3(sin(float(k + j) * 2.1) * 3.2, 0.5 * float(j % 2), cos(float(k * 2 + j) * 1.7) * 3.2)
			puffs.append([U.ball(1.0, 10), Color(1.0, 1.0, 1.0) if j % 2 == 0 else Color(0.9, 0.94, 1.0), U.xf(mid + off, Vector3.ZERO, Vector3(r, r * 0.62, r)), 0.25])
			# smaller billows on top, so it reads as cloud and not as a snowdrift
			for b in range(2):
				var br: float = r * (0.5 - 0.12 * float(b))
				puffs.append([U.ball(1.0, 8), Color(1.0, 1.0, 1.0), U.xf(mid + off + Vector3(sin(float(j + b) * 2.6) * r * 0.5, r * 0.5 + br * 0.3, cos(float(k + b) * 1.9) * r * 0.5), Vector3.ZERO, Vector3(br, br * 0.8, br)), 0.25])
	return U.merge(puffs)


static func rainbow(radius: float) -> MeshInstance3D:
	# the rainbow: seven ribbons in a half circle, standing across the island behind the meadow
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bands: Array = [Color(0.95, 0.2, 0.2), Color(1.0, 0.55, 0.1), Color(1.0, 0.9, 0.2), Color(0.25, 0.8, 0.3), Color(0.2, 0.6, 1.0), Color(0.3, 0.3, 0.85), Color(0.6, 0.3, 0.85)]
	var arc_r: float = radius * 0.72
	for b in range(7):
		var r1: float = arc_r - 1.1 * float(b)
		var r0: float = r1 - 1.1
		for i in range(48):
			var a0: float = PI * float(i) / 48.0
			var a1: float = PI * float(i + 1) / 48.0
			var q: Array = [Vector3(cos(a0) * r0, sin(a0) * r0, 0), Vector3(cos(a0) * r1, sin(a0) * r1, 0), Vector3(cos(a1) * r1, sin(a1) * r1, 0), Vector3(cos(a1) * r0, sin(a1) * r0, 0)]
			for v in [q[0], q[1], q[2], q[0], q[2], q[3]]:
				# the feet of the bow melt away instead of stopping in a hard edge
				var band: Color = bands[b]
				band.a = smoothstep(0.0, 0.4, v.y / arc_r)
				st.set_color(band)
				st.add_vertex(v)
	var bow: MeshInstance3D = MeshInstance3D.new()
	bow.mesh = st.commit()
	var bm: StandardMaterial3D = StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1, 1, 1, 0.7)
	bm.disable_fog = true  # the haze washed the colours out to cream
	bm.render_priority = 2  # after the sea, which otherwise painted over it at the horizon
	bow.material_override = bm
	bow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bow.position = Vector3(0, -1.5, -radius * 0.35)
	return bow
