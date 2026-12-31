// The stamps' ink blot (ink_blot.gdshaderinc). Every inked layer of a stamp
// works in the stamp's own units, so the blotches run across the square, the
// art and the lettering as one print. StampVisual sets the uniform on each
// layer's material. Each layer has a material of its own, so this is not an
// instance uniform: those are limited to 256 items under the Compatibility
// renderer, and at seven layers a stamp a collection page goes past that.

#include "res://Shaders/ink_blot.gdshaderinc"

// xy = the layer's top-left corner in the stamp, z = stamp units per layer
// unit (the stamp's usual height over its height now, so a smaller stamp
// shows the same blotches), w = the stamp's seed.
uniform vec4 stamp_blot_frame = vec4(0.0, 0.0, 1.0, 0.0);

// 1 on the printed layers of a stamp with an effect, 0 on everything else.
// The effect's dark postmark lies in the top right corner, so there one of the
// blot's pale blotches always falls under it. StampVisual sets it.
uniform float stamp_corner_blotch : hint_range(0.0, 1.0) = 0.0;

// The middle of the postmark's icon, and how far the pale blotch reaches from
// it on average; the blot's noise pushes its border in and out.
const vec2 STAMP_CORNER_BLOTCH_CENTER = vec2(143.0, 24.0);
const vec2 STAMP_CORNER_BLOTCH_REACH = vec2(40.0, 29.0);
// The share of the ink gone where the blotch is palest. The other blotches
// lose stamps_density of theirs (ink_blot_settings.tres).
const float STAMP_CORNER_BLOTCH_DENSITY = 0.62;
// The size of the bends in its border, and how far they push it, as a share
// of the reach.
const float STAMP_CORNER_BLOTCH_BENDS = 60.0;
const float STAMP_CORNER_BLOTCH_PUSH = 0.6;

// Set in vertex() with stamp_blot_position_of(VERTEX).
varying vec2 stamp_blot_position;

vec2 stamp_blot_position_of(vec2 layer_vertex) {
	return (layer_vertex + stamp_blot_frame.xy) * stamp_blot_frame.z;
}

// The share of the ink kept at a point of the stamp.
float stamp_blot_density(vec2 stamp_position) {
	float kept = ink_blot_density(ink_blot_stamps, stamp_position, stamp_blot_frame.w);
	if (stamp_corner_blotch <= 0.0) {
		return kept;
	}
	float bends = ink_blot_blotches(STAMP_CORNER_BLOTCH_BENDS, stamp_position, stamp_blot_frame.w + 0.25);
	float away = length((stamp_position - STAMP_CORNER_BLOTCH_CENTER) / STAMP_CORNER_BLOTCH_REACH);
	away += (bends - 0.5) * STAMP_CORNER_BLOTCH_PUSH;
	float pale = stamp_corner_blotch * (1.0 - smoothstep(0.35, 1.25, away));
	return mix(kept, 1.0 - STAMP_CORNER_BLOTCH_DENSITY, pale);
}

// The UV to sample the layer's texture at, so its edge wanders. Call it
// outside any branch.
vec2 stamp_blot_uv(vec2 uv, vec2 stamp_position) {
	vec2 shift = ink_blot_wander(ink_blot_stamps, stamp_position, stamp_blot_frame.w);
	return uv + ink_blot_uv_shift(shift, uv, stamp_position);
}
