class_name TerrainShaders
extends Node

static func create_terrain_shader_material(
	grass_a: Color,
	grass_b: Color,
	path_col: Color,
	rock_col: Color
) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec3 grass_light : source_color;
uniform vec3 grass_dark : source_color;
uniform vec3 dirt_color : source_color;
uniform vec3 rock_color : source_color;
varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n1 = noise(v_world_pos.xz * 0.14);
	float n2 = noise(v_world_pos.xz * 0.55);
	float n3 = noise(v_world_pos.xz * 2.4);
	float n_micro = noise(v_world_pos.xz * 8.5);
	float blend_g = clamp(n1 * 0.55 + n2 * 0.30 + n3 * 0.15, 0.0, 1.0);
	vec3 col = mix(grass_dark, grass_light, blend_g);
	col *= (0.94 + n_micro * 0.12);

	// Winding dirt/stone path near center axes
	float path_w = abs(v_world_pos.x - sin(v_world_pos.z * 0.08) * 4.0);
	float path_mask = 1.0 - smoothstep(1.8, 3.6 + n2 * 1.2, path_w);
	col = mix(col, dirt_color * (0.88 + n3 * 0.22), path_mask * 0.85);

	// Slope-based cliff rock
	float slope = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);
	float rock_mask = smoothstep(0.18, 0.42, slope);
	col = mix(col, rock_color * (0.85 + n2 * 0.25), rock_mask);

	// Micro-normal perturbation for crisp surface lighting
	float hx = noise((v_world_pos.xz + vec2(0.08, 0.0)) * 6.0) - noise((v_world_pos.xz - vec2(0.08, 0.0)) * 6.0);
	float hz = noise((v_world_pos.xz + vec2(0.0, 0.08)) * 6.0) - noise((v_world_pos.xz - vec2(0.0, 0.08)) * 6.0);
	NORMAL = normalize(NORMAL + vec3(hx, 0.0, hz) * (0.28 + rock_mask * 0.35));

	ALBEDO = col;
	ROUGHNESS = mix(0.84, 0.94, rock_mask) - n_micro * 0.04;
	AO = mix(0.74, 1.0, n2 * 0.6 + 0.4);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("grass_light", grass_a)
	mat.set_shader_parameter("grass_dark", grass_b)
	mat.set_shader_parameter("dirt_color", path_col)
	mat.set_shader_parameter("rock_color", rock_col)
	return mat

static func create_water_material(deep: Color, shallow: Color, foam: Color, speed: float = 1.5) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec3 deep_color : source_color;
uniform vec3 shallow_color : source_color;
uniform vec3 foam_color : source_color;
uniform float flow_speed = 1.5;
varying vec3 v_pos;
void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(v_pos.x * 1.4 + TIME * 1.8) * 0.035 + cos(v_pos.z * 1.2 + TIME * 1.4) * 0.035;
}
void fragment() {
	float w1 = sin(v_pos.x * 2.4 + TIME * flow_speed) * cos(v_pos.z * 2.2 - TIME * flow_speed * 0.8);
	float w2 = sin(v_pos.x * 5.8 - TIME * flow_speed * 1.3 + v_pos.z * 3.1) * 0.5;
	float glint = smoothstep(0.56, 0.98, (w1 + w2) * 0.35 + 0.5);

	// Dual-wave normal perturbation for realistic water reflections
	float nx = cos(v_pos.x * 3.2 + TIME * flow_speed) * 0.14 + cos(v_pos.x * 7.0 - TIME * 2.0) * 0.08;
	float nz = sin(v_pos.z * 3.0 - TIME * flow_speed * 0.9) * 0.14 + sin(v_pos.z * 6.5 + TIME * 1.7) * 0.08;
	NORMAL = normalize(NORMAL + vec3(nx, 0.0, nz));

	// Fresnel reflection boost at grazing angles
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(deep_color, shallow_color, 0.35 + w1 * 0.15 + fresnel * 0.35);
	col = mix(col, foam_color, glint * 0.45 + fresnel * 0.18);

	ALBEDO = col;
	ROUGHNESS = 0.22;
	METALLIC = 0.08;
	SPECULAR = 0.35;
	ALPHA = 0.86;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("deep_color", deep)
	mat.set_shader_parameter("shallow_color", shallow)
	mat.set_shader_parameter("foam_color", foam)
	mat.set_shader_parameter("flow_speed", speed)
	return mat
