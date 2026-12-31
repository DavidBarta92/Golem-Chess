shader_type canvas_item;
render_mode blend_mix;

uniform float strength : hint_range(0.0, 1.0) = 0.34;
uniform float speed = 0.72;
uniform float band_scale = 13.0;
uniform vec2 shimmer_origin = vec2(0.0, 0.0);
uniform vec2 shimmer_size = vec2(164.0, 229.0);

#include "res://Shaders/foil_on_white.gdshaderinc"
#include "res://Shaders/sheen_view.gdshaderinc"

// The bands' direction across the stamp.
const vec2 SHIMMER_DIRECTION = vec2(0.8115, 0.5843);

void vertex() {
	foil_stamp_uv = foil_stamp_uv_of(VERTEX);
}

float random(vec2 uv) {
	return fract(sin(dot(uv, vec2(12.9898, 78.233))) * 43758.5453123);
}

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	base.rgb = foil_on_white_tint(base.rgb, foil_stamp_uv);
	vec2 shimmer_uv = clamp((FRAGCOORD.xy - shimmer_origin) / max(shimmer_size, vec2(1.0)), vec2(0.0), vec2(1.0));
	float max_channel = max(base.r, max(base.g, base.b));
	float marker_mask = smoothstep(0.28, 0.55, base.a) * smoothstep(0.18, 0.52, max_channel);
	float band = sin((shimmer_uv.x + shimmer_uv.y * 0.72 + sheen_tilt_shift(shimmer_uv, SHIMMER_DIRECTION) * speed) * band_scale);
	float shimmer_mask = smoothstep(0.22, 1.0, band * 0.5 + 0.5);
	float noise = random(floor(shimmer_uv * 54.0) + sheen_view * 7.0);
	float shine_amount = marker_mask * (shimmer_mask * 0.8 + noise * 0.2) * strength;
	vec3 shine_color = mix(vec3(0.65, 0.88, 1.0), vec3(1.0, 0.9, 0.46), shimmer_mask);
	base.rgb = mix(base.rgb, max(base.rgb, shine_color), shine_amount);
	base.rgb += shine_color * shine_amount * 0.28;
	COLOR = base;
}
