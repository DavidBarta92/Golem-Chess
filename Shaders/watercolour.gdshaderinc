// Watercolour (Docs/Style/INK_BLOT.md, "Watercolour"): flat colour painted as
// a wash. Shared by the drawn pictures (ink_blot_art.gdshader) and the board's
// paint pass (board_kuwahara.gdshader), so one rule paints the whole game.
//
// Four things make a flat fill read as a wash:
// - the rim: pigment pools along a wash's edge and dries darker;
// - the flow: a wash is never even - the pigment gathers here and thins out
//   there, in soft, organic patches;
// - the grains: some pigments settle into the paper in fine grains;
// - all of it in proportion to the pigment: a pale wash barely changes, a
//   strong colour the most, and black ink not at all.
//
// The caller samples its own texture (a function cannot take TEXTURE or the
// screen texture under gl_compatibility): it measures the pigment around a
// point on the rings wc_ring_offset gives, then hands the result to
// wc_paint.

// How much pigment a colour carries: none on bare paper, more the darker it is.
float wc_pigment(vec4 colour) {
	float wc_luminance = dot(colour.rgb, vec3(0.299, 0.587, 0.114));
	return colour.a * (1.0 - wc_luminance);
}

// Colour fills only: not bare paper, not black ink drawn into the same
// picture.
float wc_paintable(float pigment) {
	return smoothstep(0.02, 0.12, pigment) * (1.0 - smoothstep(0.72, 0.9, pigment));
}

float wc_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float wc_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(wc_hash(cell), wc_hash(cell + vec2(1.0, 0.0)), u.x),
		mix(wc_hash(cell + vec2(0.0, 1.0)), wc_hash(cell + vec2(1.0, 1.0)), u.x),
		u.y);
}

// Where the i-th of eight samples around a point lies, in units: every other
// one on the inner ring at half the radius. turn rotates the rings from point
// to point, which roughens the rim the way a drying edge is rough.
vec2 wc_ring_offset(int i, float turn, float reach) {
	float wc_angle = float(i) * 0.785398 + turn;
	float wc_ring = (i % 2 == 0) ? reach : reach * 0.5;
	return vec2(cos(wc_angle), sin(wc_angle)) * wc_ring;
}

// A step in units as a step in uv, from screen-space derivatives, for
// sampling around a point. Call it outside any branch.
vec2 wc_units_to_uv(vec2 units, vec2 uv, vec2 position) {
	mat2 uv_per_pixel = mat2(dFdx(uv), dFdy(uv));
	mat2 units_per_pixel = mat2(dFdx(position), dFdy(position));
	if (abs(determinant(units_per_pixel)) < 1e-10) {
		return vec2(0.0);
	}
	return uv_per_pixel * inverse(units_per_pixel) * units;
}

// The flow, -1..1: patches where the pigment gathered and where it thinned
// out. Each is fairly even inside with a soft edge - a puddle that dried, not
// a gradient - and the outlines are bent a little by a second noise so they
// look poured rather than generated. Bent much more, they turn into veins of
// marble.
//
// detail is how much of a finer noise is mixed in (0.3 on the drawn pictures;
// less gives calmer, rounder patches), softness how gradually a patch's edge
// fades (0.2 on the pictures; more gives softer edges).
float wc_flow(vec2 position, float size, float detail, float softness) {
	vec2 p = position / max(size, 0.001);
	vec2 warp = vec2(wc_noise(p * 0.6 + vec2(3.1, 7.7)), wc_noise(p * 0.6 + vec2(11.4, 2.3))) - 0.5;
	p += warp * 0.9;
	float wc_patch = mix(wc_noise(p), wc_noise(p * 2.7 + vec2(5.2, 1.7)), clamp(detail, 0.0, 1.0));
	return smoothstep(0.5 - softness, 0.5 + softness, wc_patch) * 2.0 - 1.0;
}

// How much of the grains to keep when the picture is drawn small: a grain
// smaller than a screen pixel shimmers as the picture moves, so it fades out
// from about a pixel and a half down. footprint is how many units one screen
// pixel covers (length(fwidth(position)), taken outside any branch).
float wc_grain_visible(float footprint, float size) {
	return 1.0 - smoothstep(0.7, 1.2, footprint / max(size, 0.001));
}

// How much of the flow a colour takes. Dark colours are built up in layers
// and lie evener; on a large dark patch (the opponent in the match room) the
// same flow reads as tie-dye.
float wc_flow_weight(float pigment) {
	return 1.0 - 0.75 * smoothstep(0.45, 0.8, pigment);
}

// The grains, about -0.25..0.95: a few darker specks and slightly lighter paper
// between them. Blues and earth browns granulate and yellows hardly do, as
// with real paint: a grainy yellow reads as dirt.
float wc_grains(vec2 position, float size, vec3 colour) {
	float wc_grain = wc_noise(position / size) * 0.65
		+ wc_noise(position / (size * 0.45) + vec2(17.3, 5.1)) * 0.35;
	float wc_specks = smoothstep(0.45, 0.85, wc_grain) * 1.2 - 0.25;
	float wc_yellow = clamp((min(colour.r, colour.g) - colour.b) * 3.0, 0.0, 1.0)
		* clamp(1.0 - abs(colour.r - colour.g) * 3.0, 0.0, 1.0);
	return wc_specks * (1.0 - 0.85 * wc_yellow);
}

// More pigment deepens a colour the way layered paint does: raised to a power,
// so it grows darker and richer rather than greyer; less pigment (a negative
// amount) lightens it towards the paper.
vec3 wc_deepen(vec3 colour, float amount) {
	return pow(max(colour, vec3(0.0)), vec3(max(1.0 + amount, 0.05)));
}

// How far into the edge band a point is, 0..1, from its own pigment and the
// mean pigment around it. Only the side with more pigment gets a rim: a blue
// stripe against a pale wash does, the wash does not.
float wc_rim(float pigment, float around) {
	return smoothstep(0.04, 0.45, (pigment - around) / max(pigment, 0.001));
}

// How deep inside a large patch of its own colour a point is, 0..1, from the
// pigment on a wide ring around it. Large patches get fewer grains and more
// flow: a broad wash speckled all over looks like sandpaper.
float wc_interior(float pigment, float wide_around) {
	return smoothstep(0.75, 0.97, wide_around / max(pigment, 0.001));
}
