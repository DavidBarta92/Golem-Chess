shader_type canvas_item;

uniform float speed : hint_range(0.0, 2.0) = 0.24;
uniform float glow_strength : hint_range(0.0, 2.0) = 2.0;
uniform float edge_softness : hint_range(0.0, 1.0) = 0.85;
uniform float pulse_strength : hint_range(0.0, 1.0) = 1.0;
uniform float pulse_min_scale : hint_range(0.5, 1.5) = 0.88;
uniform float pulse_max_scale : hint_range(0.5, 1.5) = 1.18;
uniform vec4 color : source_color = vec4(1.0, 0.94, 0.78, 1.0);
// What glows: 0 the dot; 1 the stamps' capture star, for a piece that can be
// taken; 2 their move-and-capture mark, a disc with that star cut out of it.
uniform int mark : hint_range(0, 2) = 0;

// The star of Assets/stamp_pattern_capture_only.svg: its sides are the curve
// |x|^0.6 + |y|^0.6 = 1. Both marks are this big in the quad, which leaves
// their soft edge room; BoardMarkerController.SOFT_MARK_RADIUS is the same.
const float STAR_POWER = 0.6;
const float MARK_RADIUS = 0.37;
// Their edges are blurred over this much of the quad, so they glow like the
// dot rather than sit there as signs, and this is how bright they come out of
// it: about 1, so the pulse shows.
const float MARK_BLUR = 0.1;
const float MARK_GAIN = 0.58;

float get_pulse_wave() {
	return 0.5 + 0.5 * sin(TIME * speed * 6.0);
}

// How far out a point is as the star sees it: MARK_RADIUS all along its edge.
float get_star_distance(vec2 from_centre) {
	vec2 reach = pow(abs(from_centre), vec2(STAR_POWER));
	return pow(reach.x + reach.y, 1.0 / STAR_POWER);
}

float get_sharp_mark(vec2 from_centre) {
	float in_star = 1.0 - smoothstep(MARK_RADIUS * 0.85, MARK_RADIUS * 1.15, get_star_distance(from_centre));
	if (mark == 1) {
		return in_star;
	}
	return (1.0 - smoothstep(MARK_RADIUS * 0.95, MARK_RADIUS * 1.05, length(from_centre))) * (1.0 - in_star);
}

// The mark averaged over three rings of points around this one.
float get_soft_mark(vec2 from_centre) {
	float total = get_sharp_mark(from_centre);
	float weight = 1.0;
	for (int i = 0; i < 24; i++) {
		int ring = i / 8;
		float ring_weight = ring == 0 ? 0.8 : (ring == 1 ? 0.5 : 0.22);
		float ring_radius = (ring == 0 ? 0.4 : (ring == 1 ? 0.75 : 1.1)) * MARK_BLUR;
		float angle = (float(i % 8) + (ring == 1 ? 0.5 : 0.0)) * PI / 4.0;
		total += ring_weight * get_sharp_mark(from_centre + vec2(cos(angle), sin(angle)) * ring_radius);
		weight += ring_weight;
	}
	return total / weight;
}

void vertex() {
	float pulse_scale = mix(1.0, mix(pulse_min_scale, pulse_max_scale, get_pulse_wave()), pulse_strength);
	VERTEX *= pulse_scale;
}

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv);

	float fade = smoothstep(0.8, 0.2, dist);
	float edge = smoothstep(0.5, 0.5 - edge_softness, dist);
	float pulse = mix(1.0, mix(0.72, 1.18, get_pulse_wave()), pulse_strength);

	float shape = fade * edge;
	if (mark != 0) {
		shape = get_soft_mark(uv) * MARK_GAIN;
	}

	float final = shape * glow_strength * pulse;
	COLOR = vec4(color.rgb, final * color.a);
}
