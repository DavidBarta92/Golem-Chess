shader_type canvas_item;
render_mode blend_add, unshaded;

// The shine half of a whole-stamp foil: adds the band colour and the glitter as light,
// so the foil glows on dark parts too.

#include "res://Shaders/foil.gdshaderinc"
#include "res://Shaders/stamp_ink_blot.gdshaderinc"

// The printed square's shape (the square layer's texture), so the foil covers the
// print - the square, the art and the lettering on it - and leaves the white paper
// round it bare. It is read as the square reads its own: through the ink blot's
// wandering edge, which only bites into the shape (the square's COLOR carries the
// shape where it was), so the foil ends exactly where the square's colour does.
uniform sampler2D print_area_texture : repeat_disable, filter_linear;
uniform float edge_softness : hint_range(0.0, 0.08) = 0.015;
// The art's window (the role's mask, as the art layer reads it), for a stamp with art:
// the round window reaches past the square onto the paper at its sides, and that is
// print too.
uniform sampler2D art_area_texture : repeat_disable, filter_linear;
uniform bool has_art_area = false;

void vertex() {
	stamp_blot_position = stamp_blot_position_of(VERTEX);
}

float foil_mask_value(vec4 mask_sample) {
	return max(mask_sample.a, dot(mask_sample.rgb, vec3(0.2126, 0.7152, 0.0722)));
}

float foil_print_area(vec2 uv) {
	float wandered = foil_mask_value(texture(print_area_texture, stamp_blot_uv(uv, stamp_blot_position)));
	float shape = texture(print_area_texture, uv).a;
	float area = smoothstep(0.0, max(edge_softness, 0.0001), wandered) * shape;
	if (has_art_area) {
		area = max(area, smoothstep(0.0, max(edge_softness, 0.0001), foil_mask_value(texture(art_area_texture, uv))));
	}
	return area;
}

// The art's window, where the glitter lines may shine: the art layer cuts the art, and
// so the lines drawn on it, to its window.
float foil_art_window(vec2 uv) {
	if (!has_art_area) {
		return 1.0;
	}
	return smoothstep(0.0, max(edge_softness, 0.0001), foil_mask_value(texture(art_area_texture, uv)));
}

void fragment() {
	float surface = foil_print_area(UV);
	vec3 band = foil_band_color(UV);
	vec3 light = band * foil_shine_strength + mix(vec3(1.0), band, 0.35) * foil_sparkle(UV);
	if (foil_has_mask || foil_square_glitter > 0.0) {
		float window = foil_art_window(UV);
		light += foil_line_light(UV) * window;
		// The square's glitter stays on its colour, round the art's window.
		light += foil_square_light(UV) * (has_art_area ? 1.0 - window : 1.0);
	}
	// Added light times alpha: outside the stamp nothing is added, not even alpha.
	COLOR = vec4(light, surface * COLOR.a);
}
