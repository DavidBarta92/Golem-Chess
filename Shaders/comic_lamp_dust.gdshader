shader_type canvas_item;
render_mode unshaded;

// Dust floating in the lamp's light over a story comic page
// (Scripts/Story/ComicLamp.gd). The motes hang in the room, not on the page:
// the field drifts on its own, slowly upwards in the lamp's warmth, and the
// lamp lights whichever motes are in its pool - so moving the lamp lights
// other dust rather than carrying the same dust along.
//
// Four layers at different sizes and speeds give it depth: small far motes,
// nearer bigger ones, and a few large, faint, out-of-focus ones close to the
// eye. Each mote twinkles slowly, as a speck catches the light when it turns.

#include "res://Shaders/comic_lamp.gdshaderinc"

// Warm and a little golden: white motes vanish on the cream paper, which is
// near white already, so a mote shows through its colour as much as its light.
uniform vec4 dust_color : source_color = vec4(1.0, 0.94, 0.78, 1.0);
// Scales every mote's opacity; 0 turns the dust off.
uniform float dust_amount : hint_range(0.0, 3.0) = 1.0;
// Scales how many cells hold a mote.
uniform float dust_density : hint_range(0.0, 2.0) = 1.0;
// Scales every mote's size.
uniform float dust_size : hint_range(0.2, 3.0) = 1.0;
// The dust's own clock, advanced by ComicLamp so a change of speed does not
// make the field jump.
uniform float dust_time = 0.0;

// How far a mote wanders around its place, in units. Motes stay this far and
// their own size away from their cell's edge, so one cell is all a pixel needs.
const float WOBBLE = 7.0;
// The glow reaches this many times a mote's size; the margin keeps it whole.
const float GLOW_REACH = 2.6;

vec3 dust_hash(vec3 p3) {
	p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
}

// One layer of motes, one at most in each square cell. Returns its opacity at
// the point.
float dust_layer(vec2 point, float cell, float radius, vec2 drift, float chance, float softness, float seed) {
	float t = dust_time;
	vec2 q = point - drift * t;
	vec2 cell_id = floor(q / cell);
	vec2 local = q - cell_id * cell;
	vec3 h = dust_hash(vec3(cell_id, seed));
	if (h.z > chance * dust_density) {
		return 0.0;
	}
	vec3 place = dust_hash(vec3(cell_id + 17.0, seed + 3.0));
	float size = radius * dust_size * (0.65 + 0.7 * place.z);
	float margin = radius * dust_size * 1.35 * GLOW_REACH + WOBBLE;
	vec2 center = vec2(margin) + place.xy * max(cell - 2.0 * margin, 0.0);
	center += vec2(
		sin(t * (0.21 + h.x * 0.3) + h.y * 6.283),
		sin(t * (0.17 + h.y * 0.25) + h.x * 6.283)) * WOBBLE;
	float distance_to_mote = length(local - center);
	// A small bright core and a faint glow around it, the way a speck in a
	// beam of light looks larger than it is.
	float core = 1.0 - smoothstep(size * softness, size, distance_to_mote);
	float glow = 1.0 - smoothstep(0.0, size * GLOW_REACH, distance_to_mote);
	float turn = 0.5 + 0.5 * sin(t * (0.5 + h.x * 0.9) + h.z * 40.0);
	return (core + glow * glow * 0.35) * (0.4 + 0.6 * turn * turn * turn);
}

void fragment() {
	float light = comic_lamp_light(UV);
	if (light <= 0.001 || lamp_strength <= 0.0 || dust_amount <= 0.0) {
		COLOR = vec4(0.0);
	} else {
		vec2 point = UV * overlay_size;
		float dust = 0.0;
		dust += dust_layer(point, 44.0, 1.4, vec2(1.4, -3.0), 0.26, 0.35, 1.0) * 0.55;
		dust += dust_layer(point, 70.0, 2.0, vec2(2.4, -4.8), 0.30, 0.4, 2.0) * 0.75;
		dust += dust_layer(point, 112.0, 2.8, vec2(3.6, -7.0), 0.30, 0.45, 3.0) * 0.9;
		dust += dust_layer(point, 230.0, 8.0, vec2(5.5, -9.5), 0.22, 0.05, 4.0) * 0.2;
		// The motes show where the light is strongest, and go out as they drift
		// out of the pool.
		float lit = light * sqrt(light) * lamp_strength;
		COLOR = vec4(dust_color.rgb, clamp(dust * lit * dust_amount, 0.0, 1.0) * dust_color.a);
	}
}
