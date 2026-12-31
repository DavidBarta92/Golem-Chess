shader_type canvas_item;

uniform sampler2D surface_mask_texture : repeat_disable, filter_linear_mipmap;
uniform float strength : hint_range(0.0, 1.0) = 0.16;
uniform float speed = 0.65;
uniform float band_scale = 14.0;
uniform float corner_radius : hint_range(0.0, 0.5) = 0.075;

#include "res://Shaders/sheen_view.gdshaderinc"

// The bands' direction across the stamp.
const vec2 SHIMMER_DIRECTION = vec2(0.8115, 0.5843);

float random(vec2 uv) {
	return fract(sin(dot(uv, vec2(12.9898, 78.233))) * 43758.5453123);
}

float rounded_alpha(vec2 uv, float radius) {
	vec2 p = abs(uv * 2.0 - 1.0) - vec2(1.0 - radius);
	float d = length(max(p, vec2(0.0))) - radius;
	return 1.0 - smoothstep(0.0, 0.02, d);
}

void fragment() {
	float surface_alpha = texture(surface_mask_texture, UV).a;
	float band = sin((UV.x + UV.y * 0.72 + sheen_tilt_shift(UV, SHIMMER_DIRECTION) * speed) * band_scale);
	float fine_noise = random(floor(UV * 56.0) + sheen_view * 8.0);
	float mask = smoothstep(0.25, 1.0, band * 0.5 + 0.5);
	vec3 shine = mix(vec3(0.65, 0.88, 1.0), vec3(1.0, 0.86, 0.42), mask);
	float stamp_surface = smoothstep(0.02, 0.16, surface_alpha) * rounded_alpha(UV, corner_radius);
	float alpha = (mask * 0.75 + fine_noise * 0.25) * strength * stamp_surface * COLOR.a;
	COLOR = vec4(shine, alpha);
}
