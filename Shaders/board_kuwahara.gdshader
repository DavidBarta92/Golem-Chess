shader_type canvas_item;

// The board's paint pass: one rect over the board and a margin around it
// (BoardEnvironmentController.create_board_shader_overlay), reading what is
// already drawn there - tiles, frame, pieces, their shadows, the board's
// shadow on the table - and painting it again.
//
// First a Kuwahara filter, which flattens small detail into strokes. Then
// watercolour (watercolour.gdshaderinc, Docs/Style/INK_BLOT.md,
// "Watercolour"), as on the drawn pictures: a darker rim along each patch of
// colour, the pigment gathering and thinning in soft patches, fine grains on
// narrow shapes. It works on the screen, so the grains and patches are fixed
// to the board, the way paper texture is fixed to the paper: a piece moves
// across them. The rim is worked out from the picture, so it moves with the
// piece.
//
// The sizes below are in the board's own units: a cell is 18, and one unit is
// about 3.2 of the comic pages' units, so a page's sizes divided by 3.2 look
// the same here.

#include "res://Shaders/watercolour.gdshaderinc"

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform int radius = 1;
uniform vec3 offset = vec3(0.0);

group_uniforms watercolour;
// 0 turns the watercolour off: the board is drawn as before.
uniform float watercolour : hint_range(0.0, 1.0) = 1.0;
uniform float edge_darkening : hint_range(0.0, 1.5) = 0.45;
uniform float edge_width : hint_range(0.1, 6.0) = 0.7;
// The board's patches are larger, rounder and softer-edged than the pictures'
// (flow_detail 0.3, flow_softness 0.2 there): a large plain surface with the
// grid drawn over it shows every small blotch, and reads as noise.
uniform float flow : hint_range(0.0, 1.5) = 0.24;
uniform float flow_size : hint_range(1.0, 80.0) = 30.0;
uniform float flow_detail : hint_range(0.0, 1.0) = 0.08;
uniform float flow_softness : hint_range(0.05, 0.5) = 0.34;
uniform float granulation : hint_range(0.0, 1.5) = 0.15;
uniform float grain_size : hint_range(0.05, 3.0) = 0.38;
uniform float interior_width : hint_range(0.5, 30.0) = 4.5;
// How far in from the rect's sides the paint fades in, as a share of the rect.
// The rect reaches past the board onto the room, whose washes are painted
// already; without this, the pass would stop at a straight line.
uniform float edge_fade : hint_range(0.0, 0.5) = 0.12;
group_uniforms;

varying vec2 local_position;

void vertex() {
	local_position = VERTEX;
}

vec3 kuwahara(vec2 uv, vec2 src_size) {
	float n = float((radius + 1) * (radius + 1));
	vec3 m0 = offset;
	vec3 m1 = offset;
	vec3 m2 = offset;
	vec3 m3 = offset;
	vec3 s0 = offset;
	vec3 s1 = offset;
	vec3 s2 = offset;
	vec3 s3 = offset;
	vec3 c;

	for (int j = -radius; j <= 0; ++j) {
		for (int i = -radius; i <= 0; ++i) {
			c = texture(SCREEN_TEXTURE, uv + vec2(float(i), float(j)) * src_size).rgb;
			m0 += c;
			s0 += c * c;
		}
	}

	for (int j = -radius; j <= 0; ++j) {
		for (int i = 0; i <= radius; ++i) {
			c = texture(SCREEN_TEXTURE, uv + vec2(float(i), float(j)) * src_size).rgb;
			m1 += c;
			s1 += c * c;
		}
	}

	for (int j = 0; j <= radius; ++j) {
		for (int i = 0; i <= radius; ++i) {
			c = texture(SCREEN_TEXTURE, uv + vec2(float(i), float(j)) * src_size).rgb;
			m2 += c;
			s2 += c * c;
		}
	}

	for (int j = 0; j <= radius; ++j) {
		for (int i = -radius; i <= 0; ++i) {
			c = texture(SCREEN_TEXTURE, uv + vec2(float(i), float(j)) * src_size).rgb;
			m3 += c;
			s3 += c * c;
		}
	}

	vec3 result = m0 / n;
	float min_sigma2 = 1e+2;

	m0 /= n;
	s0 = abs(s0 / n - m0 * m0);
	float sigma2 = s0.r + s0.g + s0.b;
	if (sigma2 < min_sigma2) {
		min_sigma2 = sigma2;
		result = m0;
	}

	m1 /= n;
	s1 = abs(s1 / n - m1 * m1);
	sigma2 = s1.r + s1.g + s1.b;
	if (sigma2 < min_sigma2) {
		min_sigma2 = sigma2;
		result = m1;
	}

	m2 /= n;
	s2 = abs(s2 / n - m2 * m2);
	sigma2 = s2.r + s2.g + s2.b;
	if (sigma2 < min_sigma2) {
		min_sigma2 = sigma2;
		result = m2;
	}

	m3 /= n;
	s3 = abs(s3 / n - m3 * m3);
	sigma2 = s3.r + s3.g + s3.b;
	if (sigma2 < min_sigma2) {
		min_sigma2 = sigma2;
		result = m3;
	}
	return result;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	// One board unit as a step on the screen, taken outside any branch.
	vec2 unit_x = wc_units_to_uv(vec2(1.0, 0.0), uv, local_position);
	vec2 unit_y = wc_units_to_uv(vec2(0.0, 1.0), uv, local_position);
	vec3 painted = kuwahara(uv, SCREEN_PIXEL_SIZE);

	vec2 from_side = min(UV, vec2(1.0) - UV);
	float fade_in = smoothstep(0.0, max(edge_fade, 0.0001), min(from_side.x, from_side.y));
	vec4 here = vec4(texture(SCREEN_TEXTURE, uv).rgb, 1.0);
	float pigment = wc_pigment(here);
	float paintable = wc_paintable(pigment) * watercolour * fade_in;
	if (paintable > 0.0) {
		float turn = wc_hash(floor(local_position * 3.0)) * 0.785;
		float around = 0.0;
		float wide_around = 0.0;
		for (int i = 0; i < 8; i++) {
			vec2 step_units = wc_ring_offset(i, turn, edge_width);
			around += wc_pigment(vec4(texture(SCREEN_TEXTURE, uv + unit_x * step_units.x + unit_y * step_units.y).rgb, 1.0));
		}
		for (int i = 0; i < 4; i++) {
			vec2 step_units = wc_ring_offset(i * 2, turn, interior_width);
			wide_around += wc_pigment(vec4(texture(SCREEN_TEXTURE, uv + unit_x * step_units.x + unit_y * step_units.y).rgb, 1.0));
		}
		float rim = wc_rim(pigment, around / 8.0);
		float interior = wc_interior(pigment, wide_around / 4.0);
		float grains = wc_grains(local_position, grain_size, here.rgb) * mix(1.0, 0.25, interior);
		float deepen = edge_darkening * rim
			+ flow * wc_flow_weight(pigment) * wc_flow(local_position, flow_size, flow_detail, flow_softness)
			+ granulation * grains;
		painted = wc_deepen(painted, deepen * paintable);
	}
	COLOR = vec4(painted, 1.0);
}
