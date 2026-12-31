shader_type spatial;
render_mode blend_mix, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.18, 0.44, 0.52);
uniform vec3 deep_color : source_color = vec3(0.09, 0.24, 0.35);

void fragment() {
	float t = TIME * 0.6;
	float w1 = sin(UV.x * 45.0 + t * 1.4) * cos(UV.y * 42.0 - t);
	float w2 = sin((UV.x + UV.y) * 32.0 - t * 1.1);
	float ripple = (w1 + w2) * 0.25 + 0.5;
	ALBEDO = mix(deep_color, shallow_color, clamp(ripple * 0.75 + 0.15, 0.0, 1.0));
	ROUGHNESS = 0.18;
	METALLIC = 0.12;
	ALPHA = 0.88;
}
