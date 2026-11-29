shader_type canvas_item;
render_mode unshaded;

// A portrait's CanvasGroup (PortraitView): its layers - body, head, hair,
// face, the background - come in already drawn as one picture, and are painted
// as watercolour (watercolour.gdshaderinc, Docs/Style/INK_BLOT.md,
// "Watercolour"). Painting the finished picture rather than each layer puts
// the rims where the colours meet - hair against skin, collar against neck -
// and keeps one wash across the layers.
//
// Sizes are in the portrait's own units: the picture is 449 x 178
// (PortraitView.PICTURE_SIZE), shown at about half that in a match, so a unit
// is a little under a pixel at 1080p. The grains fade out where the portrait
// is drawn so small that they would shimmer.

#include "res://Shaders/watercolour.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

group_uniforms watercolour;
uniform float watercolour : hint_range(0.0, 1.0) = 1.0;
uniform float edge_darkening : hint_range(0.0, 1.5) = 0.5;
uniform float edge_width : hint_range(0.5, 20.0) = 2.5;
// A portrait's background is one large flat colour, like the board: it gets
// the board's calmer patches (large, round, soft-edged) rather than the
// pictures' (flow_detail 0.3, flow_softness 0.2), which read as noise there.
uniform float flow : hint_range(0.0, 1.5) = 0.2;
uniform float flow_size : hint_range(2.0, 200.0) = 70.0;
uniform float flow_detail : hint_range(0.0, 1.0) = 0.08;
uniform float flow_softness : hint_range(0.05, 0.5) = 0.34;
uniform float granulation : hint_range(0.0, 1.5) = 0.25;
uniform float grain_size : hint_range(0.3, 8.0) = 2.0;
uniform float interior_width : hint_range(2.0, 80.0) = 16.0;
group_uniforms;

varying vec2 local_position;

void vertex() {
	local_position = VERTEX;
}

// The group's picture is premultiplied; the pigment wants the colour itself.
vec4 group_colour(vec2 uv) {
	vec4 c = textureLod(screen_texture, uv, 0.0);
	if (c.a > 0.0001) {
		c.rgb /= c.a;
	}
	return c;
}

void fragment() {
	vec2 unit_x = wc_units_to_uv(vec2(1.0, 0.0), SCREEN_UV, local_position);
	vec2 unit_y = wc_units_to_uv(vec2(0.0, 1.0), SCREEN_UV, local_position);
	float footprint = length(fwidth(local_position));
	vec4 c = group_colour(SCREEN_UV);

	float pigment = wc_pigment(c);
	float paintable = wc_paintable(pigment) * watercolour;
	if (paintable > 0.0) {
		// The rim's roughness in steps of three units: per unit, a background's
		// straight edge came out speckled.
		float turn = wc_hash(floor(local_position / 3.0)) * 0.785;
		float around = 0.0;
		float wide_around = 0.0;
		for (int i = 0; i < 8; i++) {
			vec2 offset = wc_ring_offset(i, turn, edge_width);
			around += wc_pigment(group_colour(SCREEN_UV + unit_x * offset.x + unit_y * offset.y));
		}
		for (int i = 0; i < 4; i++) {
			vec2 offset = wc_ring_offset(i * 2, turn, interior_width);
			wide_around += wc_pigment(group_colour(SCREEN_UV + unit_x * offset.x + unit_y * offset.y));
		}
		float rim = wc_rim(pigment, around / 8.0);
		float interior = wc_interior(pigment, wide_around / 4.0);
		float grains = wc_grains(local_position, grain_size, c.rgb)
			* mix(1.0, 0.25, interior)
			* wc_grain_visible(footprint, grain_size);
		float deepen = edge_darkening * rim
			+ flow * wc_flow_weight(pigment) * wc_flow(local_position, flow_size, flow_detail, flow_softness)
			+ granulation * grains;
		c.rgb = wc_deepen(c.rgb, deepen * paintable);
	}
	COLOR *= c;
}
