shader_type canvas_item;
// Light, not paint: as bright on the dark board as the hint glow is.
render_mode unshaded;

// An arrow of light with soft edges (BoardVisualController.add_arrow). It is
// drawn as one shape, so it is just as see-through where its shaft meets its
// head as anywhere else. The polygon it is on runs along its own x axis, from
// the arrow's tail at 0 to its tip at arrow_length, in the board's pixels.

uniform vec4 color : source_color = vec4(1.0, 0.78, 0.22, 1.0);
uniform float arrow_length = 40.0;
uniform float shaft_half_width = 1.5;
uniform float head_length = 8.0;
uniform float head_half_width = 5.0;
// How far the edge fades, inwards and outwards alike.
uniform float edge_blur = 1.5;

varying vec2 point;

void vertex() {
	point = VERTEX;
}

// Both distances are negative inside.
float get_shaft_distance(vec2 from_tail) {
	float along = clamp(from_tail.x, 0.0, max(arrow_length - head_length, 0.0));
	return length(from_tail - vec2(along, 0.0)) - shaft_half_width;
}

float get_head_distance(vec2 from_tail) {
	// Across the arrow, and back from its tip.
	vec2 p = vec2(abs(from_tail.y), arrow_length - from_tail.x);
	vec2 corner = vec2(head_half_width, head_length);
	vec2 to_side = p - corner * clamp(dot(p, corner) / dot(corner, corner), 0.0, 1.0);
	vec2 to_base = p - vec2(clamp(p.x, 0.0, corner.x), corner.y);
	float outside_side = p.x * corner.y - p.y * corner.x;
	float outside_base = p.y - corner.y;
	float distance_to_edge = sqrt(min(dot(to_side, to_side), dot(to_base, to_base)));
	return max(outside_side, outside_base) > 0.0 ? distance_to_edge : -distance_to_edge;
}

void fragment() {
	float edge = min(get_shaft_distance(point), get_head_distance(point));
	COLOR = vec4(color.rgb, color.a * (1.0 - smoothstep(-edge_blur, edge_blur, edge)));
}
