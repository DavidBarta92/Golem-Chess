shader_type canvas_item;

// The stamp layers with no shader of their own: the name, the duration number,
// the effect and trigger icons and the role frame. They always get the stamps'
// ink blot (stamp_ink_blot.gdshaderinc) and halftone screen
// (stamp_halftone.gdshaderinc) - the blot's density only, since the lettering
// samples a font atlas, where a wandering edge would pull in its neighbours -
// and the white-parts foil while such a foil is on.

#include "res://Shaders/foil_on_white.gdshaderinc"
#include "res://Shaders/stamp_ink_blot.gdshaderinc"
#include "res://Shaders/stamp_halftone.gdshaderinc"

// Off on the effect's postmark: it is stamped on by hand after the printing, and
// its fine lines have to read.
uniform bool printed_through_screen = true;

void vertex() {
	foil_stamp_uv = foil_stamp_uv_of(VERTEX);
	stamp_blot_position = stamp_blot_position_of(VERTEX);
}

void fragment() {
	vec4 color = texture(TEXTURE, UV) * COLOR;
	// These layers lie over the square's ink, so the screen's bare paper is
	// drawn towards the stamp's white rather than taken out of the alpha:
	// letting them through would show the square beneath, not the paper, and
	// pale lettering - which separates to almost no ink - would disappear.
	vec3 drawn = color.rgb;
	vec4 printed = stamp_halftone_ink(color.rgb, stamp_blot_position);
	if (printed_through_screen) {
		color.rgb = mix(vec3(1.0), printed.rgb, printed.a);
	}
	color.a *= stamp_blot_density(stamp_blot_position);
	// A foil on the white parts is laid over the print, so white lettering and
	// icons keep their own edges rather than taking the screen's dots.
	COLOR = vec4(foil_on_white_over_print(color.rgb, drawn, foil_stamp_uv), color.a);
}
