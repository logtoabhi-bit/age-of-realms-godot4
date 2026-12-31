shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D fog_texture : filter_linear, repeat_disable;
uniform float world_size = 160.0;
uniform vec3 grass_color : source_color = vec3(0.32, 0.45, 0.20);
uniform vec3 meadow_color : source_color = vec3(0.41, 0.51, 0.24);
uniform vec3 dirt_color : source_color = vec3(0.54, 0.45, 0.31);
uniform vec3 cliff_color : source_color = vec3(0.42, 0.39, 0.34);

varying vec3 world_pos;
varying vec3 world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Multi-scale painterly ground noise (completely seamless across terrain!)
	float macro_n = value_noise(world_pos.xz * 0.08);
	float mid_n = value_noise(world_pos.xz * 0.35);
	float micro_n = value_noise(world_pos.xz * 2.2);

	vec3 base_grass = mix(grass_color, meadow_color, smoothstep(0.32, 0.68, macro_n));
	base_grass = mix(base_grass, dirt_color, smoothstep(0.65, 0.88, mid_n) * 0.35);

	// Blend vertex color dirt/road plaza tint (COLOR.r = dirt weight)
	vec3 col = mix(base_grass, dirt_color, clamp(COLOR.r, 0.0, 1.0));

	// Slope-based rocky hillside shading
	float slope = 1.0 - clamp(world_normal.y, 0.0, 1.0);
	col = mix(col, cliff_color, smoothstep(0.14, 0.36, slope));

	// Fine organic grain
	col *= 0.92 + micro_n * 0.16;

	// Soft GPU Fog of War lookup (0.0 = unexplored black, 0.5 = shrouded, 1.0 = visible)
	vec2 fog_uv = clamp(world_pos.xz / world_size, vec2(0.0), vec2(1.0));
	float fog_val = texture(fog_texture, fog_uv).r;
	float visibility = mix(0.04, 1.0, smoothstep(0.05, 0.95, fog_val));

	ALBEDO = col * visibility;
	ROUGHNESS = 0.94;
}
