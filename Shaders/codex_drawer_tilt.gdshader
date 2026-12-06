shader_type canvas_item;
render_mode unshaded;

// A codex lying in the Collection's drawer (CollectionCodexRow). The codex's
// content is a canvas group: its art, name, stamps and buttons come in already
// drawn as one picture, and this shader lays that picture into the drawer.
//
// At rest (lift 0) the codex sits a little deeper than the drawer's top - a
// little smaller - and is tipped back about its top edge, so its bottom edge
// lies lower: in perspective, narrower and higher. The shadow of the drawer's
// left wall falls across it, the same stripe as on the drawer's floor
// (Assets/drawer _color.png), but narrower towards the codex's top edge, which
// is nearer the wall's top. Lifted (lift 1, under the mouse) the codex is flat
// and at its full size, above the wall, so no shadow falls on it.
//
// Sizes are in the codex's own units (CollectionSavedDeckListController's
// codex_size); the drawer's in its art's pixels.

#include "res://Shaders/ink_blot.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D shadow_texture : repeat_disable, filter_linear;

uniform vec2 codex_size = vec2(368.0, 139.0);
uniform float lift : hint_range(0.0, 1.0) = 0.0;

group_uniforms rest;
// Its size at rest, against the full size under the mouse.
uniform float rest_scale : hint_range(0.8, 1.0) = 0.95;
// How far it is tipped back at rest, and from how far it is seen, in codex
// widths: nearer makes the bottom edge narrower.
uniform float rest_tilt_degrees : hint_range(0.0, 40.0) = 14.0;
uniform float view_distance : hint_range(1.0, 20.0) = 3.0;
group_uniforms;

group_uniforms drawer;
// The drawer art (CollectionCodexDrawer): where its top-left corner is on
// the canvas, canvas units per art pixel, and its drawn height in art pixels
// - the middle stretches with the panel, its top and bottom bands do not.
uniform vec2 drawer_origin = vec2(0.0);
uniform float drawer_scale = 1.0;
uniform float drawer_height = 956.0;
uniform vec2 drawer_texture_size = vec2(615.0, 956.0);
uniform vec2 drawer_bands = vec2(40.0, 86.0);
group_uniforms;

group_uniforms shadow;
// Where the wall's shadow starts, in art pixels: the wall's inner side.
uniform float shadow_wall_x = 66.0;
// How much of the floor's stripe falls on the codex at its top and bottom edge.
uniform float shadow_top_share : hint_range(0.0, 1.0) = 0.75;
uniform float shadow_bottom_share : hint_range(0.0, 1.0) = 1.0;
// What the shadow multiplies the codex's colour by: the stripe's grey over
// the paper it lies on.
uniform vec3 shadow_tint : source_color = vec3(0.9, 0.92, 0.97);
group_uniforms;

varying vec2 local_position;
varying vec2 canvas_position;

void vertex() {
	local_position = VERTEX;
	canvas_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// The group's picture is premultiplied.
vec4 group_colour(vec2 uv) {
	vec4 c = texture(screen_texture, uv);
	if (c.a > 0.0001) {
		c.rgb /= c.a;
	}
	return c;
}

// A step in the codex's units as a step in the picture's UV.
vec2 units_to_uv(vec2 units, vec2 uv, vec2 position) {
	mat2 uv_per_pixel = mat2(dFdx(uv), dFdy(uv));
	mat2 units_per_pixel = mat2(dFdx(position), dFdy(position));
	if (abs(determinant(units_per_pixel)) < 1e-10) {
		return vec2(0.0);
	}
	return uv_per_pixel * inverse(units_per_pixel) * units;
}

// A height in the drawn drawer to the art's own: the middle band is stretched.
float drawer_art_y(float drawn_y) {
	float middle_drawn = max(drawer_height - drawer_bands.x - drawer_bands.y, 1.0);
	float middle_art = drawer_texture_size.y - drawer_bands.x - drawer_bands.y;
	if (drawn_y < drawer_bands.x) {
		return drawn_y;
	}
	if (drawn_y > drawer_height - drawer_bands.y) {
		return drawer_texture_size.y - (drawer_height - drawn_y);
	}
	return drawer_bands.x + (drawn_y - drawer_bands.x) * middle_art / middle_drawn;
}

void fragment() {
	float scale = mix(rest_scale, 1.0, lift);
	float tilt = radians(rest_tilt_degrees) * (1.0 - lift);
	vec2 centre = codex_size * 0.5;
	float top_y = centre.y * (1.0 - scale);
	float view_from = view_distance * codex_size.x;

	// Where on the flat codex this point of the tipped one comes from: tipped
	// back by `tilt` about the top edge, seen from `view_from` away.
	vec2 p = local_position;
	float drawn_y = p.y - top_y;
	float y = drawn_y * view_from / max(view_from * cos(tilt) - drawn_y * sin(tilt), 1.0);
	float nearness = view_from / (view_from + y * sin(tilt));
	vec2 flat_point = vec2(centre.x + (p.x - centre.x) / nearness, top_y + y);
	vec2 source = centre + (flat_point - centre) / scale;

	vec2 uv = SCREEN_UV + units_to_uv(source - p, SCREEN_UV, local_position);
	vec4 c = group_colour(uv);

	float shade = 1.0 - lift;
	if (shade > 0.0 && c.a > 0.0) {
		// This point in the drawer art: x in its pixels, y in its drawn height
		// (the floor stripe's own units, so its blotches line up with these).
		vec2 drawer_point = (canvas_position - drawer_origin) / drawer_scale;
		float share = mix(shadow_top_share, shadow_bottom_share, clamp(source.y / codex_size.y, 0.0, 1.0));
		float stripe_x = shadow_wall_x + (drawer_point.x - shadow_wall_x) / max(share, 0.01);
		vec2 stripe_uv = vec2(stripe_x, drawer_art_y(drawer_point.y)) / drawer_texture_size;
		float cover = texture(shadow_texture, stripe_uv).a * ink_blot_density(ink_blot_washes, drawer_point, 1.0);
		c.rgb *= mix(vec3(1.0), shadow_tint, cover * shade);
	}
	COLOR = vec4(c.rgb, c.a * COLOR.a);
}
