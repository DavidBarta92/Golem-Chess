shader_type canvas_item;

// The scene washes' ink blot (ink_blot.gdshaderinc) on a drawn picture: its
// texture drawn as it is, with blotchy density and a wandering edge. Shared
// through two materials: ink_blot_washes.tres for the grey washes under the
// line art, ink_blot_pictures.tres for the collection's pictures on their own
// paper.
//
// On top of that, the colour is painted as watercolour (watercolour.gdshaderinc,
// Docs/Style/INK_BLOT.md, "Watercolour"): a darker rim along each wash's edge,
// the pigment gathering and thinning in soft patches, and fine grains where a
// wash is narrow. All of it follows how much pigment a point carries, so a
// pale grey wash barely changes and the blue stripes and the brown board gain
// the most. Black ink is left alone.

#include "res://Shaders/ink_blot.gdshaderinc"
#include "res://Shaders/watercolour.gdshaderinc"

// A picture on its own paper (the collection's book and case): ink is taken
// away towards that paper's white instead of letting the scene through.
uniform bool opaque_paper = false;
// 0 leaves out the ink blot - the blotchy density and the wandering edge - and
// keeps only the watercolour: for art whose line work is in the same texture
// as its colour (Anna on the main menu), where a wandering edge would make the
// lines swim.
uniform float ink_blot : hint_range(0.0, 1.0) = 1.0;

group_uniforms watercolour;
// 0 turns the watercolour off: the colour is drawn flat, as before.
uniform float watercolour : hint_range(0.0, 1.0) = 1.0;
// How much darker the pigment dries along a wash's edge.
uniform float edge_darkening : hint_range(0.0, 1.5) = 0.5;
// How far in from the edge the darker rim reaches, in the item's units. Keep
// it under half a stripe's width: a thin stroke that is all rim darkens as a
// whole, and the blue stripes turn navy.
uniform float edge_width : hint_range(0.5, 20.0) = 2.0;
// How much the pigment gathers and thins across a wash, and how large its
// patches are, in the item's units.
uniform float flow : hint_range(0.0, 1.5) = 0.25;
uniform float flow_size : hint_range(2.0, 200.0) = 26.0;
// How much finer noise is in the patches and how soft their edges are. The
// pictures keep these; one large flat colour (a piece) wants the calm values
// the board uses (0.08, 0.34).
uniform float flow_detail : hint_range(0.0, 1.0) = 0.3;
uniform float flow_softness : hint_range(0.05, 0.5) = 0.2;
// How strongly the pigment gathers into grains, and their size in the item's
// units. Large patches of one colour keep only a quarter of them.
uniform float granulation : hint_range(0.0, 1.5) = 0.35;
uniform float grain_size : hint_range(0.3, 8.0) = 1.2;
// How wide a patch of one colour has to be, in the item's units, before it
// counts as large (and loses most of its grains).
uniform float interior_width : hint_range(2.0, 80.0) = 14.0;
group_uniforms;

varying vec2 local_position;
varying vec4 modulate_color;

void vertex() {
	local_position = VERTEX;
	modulate_color = COLOR;
}

void fragment() {
	vec2 shift = ink_blot_wander(ink_blot_washes, local_position, 1.0) * ink_blot;
	vec2 uv = UV + ink_blot_uv_shift(shift, UV, local_position);
	// One item unit as a step in UV, for sampling around the point. Taken from
	// screen-space derivatives, so outside any branch.
	vec2 unit_x = wc_units_to_uv(vec2(1.0, 0.0), UV, local_position);
	vec2 unit_y = wc_units_to_uv(vec2(0.0, 1.0), UV, local_position);
	vec4 texel = texture(TEXTURE, uv);
	vec4 color = texel * modulate_color;

	float pigment = wc_pigment(texel);
	float paintable = wc_paintable(pigment) * watercolour;
	if (paintable > 0.0) {
		float turn = wc_hash(floor(local_position)) * 0.785;
		float around = 0.0;
		float wide_around = 0.0;
		for (int i = 0; i < 8; i++) {
			vec2 offset = wc_ring_offset(i, turn, edge_width);
			around += wc_pigment(texture(TEXTURE, uv + unit_x * offset.x + unit_y * offset.y));
		}
		for (int i = 0; i < 4; i++) {
			vec2 offset = wc_ring_offset(i * 2, turn, interior_width);
			wide_around += wc_pigment(texture(TEXTURE, uv + unit_x * offset.x + unit_y * offset.y));
		}
		float rim = wc_rim(pigment, around / 8.0);
		float interior = wc_interior(pigment, wide_around / 4.0);
		float grains = wc_grains(local_position, grain_size, texel.rgb) * mix(1.0, 0.25, interior);
		float deepen = edge_darkening * rim
			+ flow * wc_flow_weight(pigment) * wc_flow(local_position, flow_size, flow_detail, flow_softness)
			+ granulation * grains;
		color.rgb = wc_deepen(color.rgb, deepen * paintable);
	}

	float keep = mix(1.0, ink_blot_density(ink_blot_washes, local_position, 1.0), ink_blot);
	if (opaque_paper) {
		color.rgb = mix(vec3(1.0), color.rgb, keep);
	} else {
		color.a *= keep;
	}
	COLOR = color;
}
