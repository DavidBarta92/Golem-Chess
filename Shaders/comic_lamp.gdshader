shader_type canvas_item;
render_mode unshaded, blend_mul;

// The lamp's light on a story comic page (Scripts/Story/ComicLamp.gd). It
// multiplies what is under it: the pool keeps the page as drawn, a shade
// warmer, and the rest of the page goes a little darker and cooler. Nothing is
// brightened - the paper is near white already - so the light is the contrast
// between the two.

#include "res://Shaders/comic_lamp.gdshaderinc"

// What the page is multiplied by inside the pool, and outside it.
uniform vec4 lit_tint : source_color = vec4(1.0, 0.99, 0.965, 1.0);
uniform vec4 shade_tint : source_color = vec4(0.89, 0.9, 0.925, 1.0);

void fragment() {
	float light = comic_lamp_light(UV);
	vec3 tint = mix(shade_tint.rgb, lit_tint.rgb, light);
	COLOR = vec4(mix(vec3(1.0), tint, lamp_strength), 1.0);
}
