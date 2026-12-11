class_name WorldEffects
extends Node

static func create_sky_environment(world_id: int, quality_idx: int = 2, is_forward_plus: bool = false) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	var sh := Shader.new()

	if world_id == 1:
		sh.code = """
shader_type sky;
void sky() {
	float h = clamp(EYEDIR.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 top_col = vec3(0.957, 0.788, 0.851);
	vec3 hor_col = vec3(1.0, 0.957, 0.910);
	vec3 col = mix(hor_col, top_col, pow(h, 0.75));
	// Soft stylized clouds
	float c = sin(EYEDIR.x * 6.0 + TIME * 0.05) * cos(EYEDIR.z * 6.0 - TIME * 0.04);
	col = mix(col, vec3(1.0, 0.99, 0.98), smoothstep(0.45, 0.92, c * 0.5 + 0.5) * smoothstep(0.05, 0.45, EYEDIR.y) * 0.35);
	COLOR = col;
}
"""
		env.ambient_light_energy = 0.24
		env.tonemap_exposure = 0.42
		env.fog_enabled = true
		env.fog_light_color = Color(0.96, 0.86, 0.90)
		env.fog_density = 0.0045
	elif world_id == 2:
		sh.code = """
shader_type sky;
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}
void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 night_top = vec3(0.09, 0.11, 0.24);
	vec3 night_hor = vec3(0.24, 0.23, 0.44);
	vec3 col = mix(night_hor, night_top, pow(h, 0.65));

	// Procedural twinkling stars
	vec2 uv = EYEDIR.xz / max(0.15, abs(EYEDIR.y) + 0.35) * 42.0;
	vec2 cell = floor(uv);
	vec2 f = fract(uv) - 0.5;
	float rnd = hash(cell);
	if (rnd > 0.92 && EYEDIR.y > 0.02) {
		float d = length(f);
		float twinkle = 0.65 + 0.35 * sin(TIME * 2.5 + rnd * 40.0);
		float star = smoothstep(0.22, 0.02, d) * twinkle;
		col += vec3(1.0, 0.96, 0.86) * star * 1.4;
	}

	// Glowing Moon
	vec3 moon_dir = normalize(vec3(0.0, 0.42, -0.9));
	float m_dot = dot(normalize(EYEDIR), moon_dir);
	float moon_disc = smoothstep(0.994, 0.9965, m_dot);
	float moon_halo = pow(max(0.0, m_dot), 48.0) * 0.45;
	col += vec3(1.0, 0.96, 0.90) * moon_disc + vec3(0.82, 0.78, 0.98) * moon_halo;
	COLOR = col;
}
"""
		env.ambient_light_energy = 0.22
		env.tonemap_exposure = 0.56
		env.fog_enabled = true
		env.fog_light_color = Color(0.18, 0.20, 0.38)
		env.fog_density = 0.0065
	else:
		sh.code = """
shader_type sky;
void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 sky_top = vec3(0.55, 0.66, 0.88);
	vec3 sky_mid = vec3(0.96, 0.77, 0.65);
	vec3 sky_low = vec3(0.98, 0.85, 0.62);
	vec3 col = mix(sky_low, sky_mid, smoothstep(0.0, 0.28, h));
	col = mix(col, sky_top, smoothstep(0.28, 0.85, h));

	// Low Horizon Sunrise Sun & Glow
	vec3 sun_dir = normalize(vec3(0.0, 0.22, -0.97));
	float s_dot = dot(normalize(EYEDIR), sun_dir);
	float sun_disc = smoothstep(0.992, 0.9955, s_dot);
	float sun_halo = pow(max(0.0, s_dot), 18.0) * 0.55;
	col += vec3(1.0, 0.94, 0.78) * sun_disc + vec3(0.96, 0.75, 0.46) * sun_halo;
	COLOR = col;
}
"""
		env.ambient_light_energy = 0.24
		env.tonemap_exposure = 0.42
		env.fog_enabled = true
		env.fog_light_color = Color(0.96, 0.80, 0.64)
		env.fog_density = 0.005

	mat.shader = sh
	sky.sky_material = mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES

	# Glow / Bloom (Supported in both Forward+ and Compatibility WebGL 2.0)
	if quality_idx >= 1:
		env.glow_enabled = true
		env.glow_intensity = 0.28 if quality_idx == 1 else (0.34 if quality_idx == 2 else 0.32)
		env.glow_bloom = 0.05 if quality_idx < 3 else 0.06
		env.glow_hdr_threshold = 1.35
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Forward+ Desktop Advanced Pipeline (SDFGI, SSAO, SSIL, SSR, Volumetric Fog)
	if is_forward_plus:
		if quality_idx >= 2:
			env.ssao_enabled = true
			env.ssao_radius = 1.1
			env.ssao_intensity = 1.35
			env.volumetric_fog_enabled = true
			env.volumetric_fog_density = 0.006 if world_id != 2 else 0.010
			env.volumetric_fog_albedo = env.fog_light_color
			env.volumetric_fog_anisotropy = 0.35
		if quality_idx >= 3:
			env.ambient_light_sky_contribution = 0.18
			env.sdfgi_enabled = true
			env.sdfgi_use_occlusion = true
			env.sdfgi_energy = 0.18
			env.sdfgi_bounce_feedback = 0.12
	return env

static func create_water_material(deep: Color, foam: Color, speed: float = 1.6) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec3 deep_color : source_color;
uniform vec3 foam_color : source_color;
uniform float flow_speed = 1.6;
void vertex() {
	VERTEX.y += sin(VERTEX.x * 1.8 + TIME * 2.0) * 0.035;
}
void fragment() {
	float r = sin(UV.x * 32.0 + TIME * flow_speed) * cos(UV.y * 32.0 - TIME * flow_speed * 0.8);
	float glint = smoothstep(0.58, 0.98, r * 0.5 + 0.5);
	ALBEDO = mix(deep_color, foam_color, glint * 0.42);
	ROUGHNESS = 0.14;
	ALPHA = 0.84;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("deep_color", deep)
	mat.set_shader_parameter("foam_color", foam)
	mat.set_shader_parameter("flow_speed", speed)
	return mat

static func populate_instanced_flowers(
	parent: Node3D,
	count: int,
	area_radius: float,
	center_offset: Vector3,
	colors: Array[Color],
	glow: bool = false
) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = count

	var mesh: Mesh = null
	var fl_scene: PackedScene = load("res://assets/models/flower_petal.glb")
	if fl_scene:
		var tmp := fl_scene.instantiate()
		for c in tmp.get_children():
			if c is MeshInstance3D:
				mesh = c.mesh
				break
		tmp.queue_free()
	if not mesh:
		var sm := SphereMesh.new()
		sm.radius = 0.14
		sm.height = 0.12
		mesh = sm

	var fsh := Shader.new()
	fsh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform float glow_amt = 0.0;
varying vec4 v_col;
void vertex() {
	v_col = COLOR;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y * 2.5, 0.0, 1.0);
	VERTEX.x += sin(TIME * 2.2 + wp.x * 0.7 + wp.z * 0.5) * 0.045 * h;
	VERTEX.z += cos(TIME * 1.9 + wp.z * 0.6) * 0.035 * h;
}
void fragment() {
	ALBEDO = v_col.rgb;
	ROUGHNESS = 0.52;
	if (glow_amt > 0.01) {
		EMISSION = v_col.rgb * glow_amt;
	}
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = fsh
	mat.set_shader_parameter("glow_amt", 0.65 if glow else 0.0)
	mm.mesh = mesh

	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(count):
		var a := rng.randf_range(0.0, TAU)
		var r := sqrt(rng.randf()) * area_radius
		var px := center_offset.x + cos(a) * r
		var pz := center_offset.z + sin(a) * r
		if Vector2(px, pz).length() < 9.5:
			px += 11.0
		var s := rng.randf_range(0.8, 1.65)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(px, center_offset.y + 0.04, pz)))
		mm.set_instance_color(i, colors[i % colors.size()])

	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)
	return mmi

static func populate_ambient_motes(
	parent: Node3D,
	count: int,
	spread: float,
	color: Color
) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count

	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	mesh.radial_segments = 5
	mesh.rings = 3

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.6
	mesh.material = mat
	mm.mesh = mesh

	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	for i in range(count):
		var t := Transform3D(
			Basis.IDENTITY,
			Vector3(
				rng.randf_range(-spread, spread),
				rng.randf_range(0.6, 5.5),
				rng.randf_range(-spread, spread)
			)
		)
		mm.set_instance_transform(i, t)

	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)
	return mmi
