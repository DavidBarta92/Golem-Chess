shader_type canvas_item;
render_mode blend_mix;

// The warm, lit copy of a piece's back view, shown only where a light reaches
// it (Scripts/MatchView/PieceBacklight.gd, which sets the uniforms every frame).
// The shape map is built with the lit copy by tools/build_lit_backs.py: red and
// green are the figure's slope (0.5 = facing the viewer), blue a soft noise.
// Where the surface faces the light, past a threshold, the lit copy covers the
// piece; the change is quick and ragged, like the edge of a wash. A piece in
// the way of the light keeps it off the figure's lower part.

uniform sampler2D shape_map : filter_linear_mipmap, repeat_disable;
// Towards the light: x right, y down, z towards the viewer. Normalised.
uniform vec3 light_direction = vec3(0.0, 0.0, 1.0);
// Added to both edges: a weak light lights less of the figure, one beyond it
// only its rim. Large enough and nothing is lit.
uniform float threshold_shift = 2.0;
uniform float edge_low = 0.42;
uniform float edge_high = 0.52;
// How far the shape map's noise moves the edge, in units of the facing.
uniform float noise_amount = 0.48;
// A piece standing between the figure and the light shades it from the foot
// up to here (UV y, 0 the top of the picture): its cast shadow. Past the
// bottom (2.0) for none. Its edge is soft for shadow_band and moved by the
// same noise, shadow_noise times what noise_amount takes, so it is ragged too.
uniform float shadow_line = 2.0;
uniform float shadow_band = 0.04;
uniform float shadow_noise = 0.32;

void fragment() {
	vec3 shape = texture(shape_map, UV).rgb;
	vec2 slope = shape.rg * 2.0 - 1.0;
	vec3 normal = vec3(slope, sqrt(max(1.0 - dot(slope, slope), 0.0)));
	float facing = dot(normal, light_direction) + (shape.b - 0.5) * noise_amount;
	float lit = smoothstep(edge_low + threshold_shift, edge_high + threshold_shift, facing);
	float height = UV.y + (shape.b - 0.5) * shadow_noise;
	lit *= 1.0 - smoothstep(shadow_line - shadow_band, shadow_line, height);
	COLOR.a *= lit;
}
