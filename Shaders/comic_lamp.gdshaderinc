// The lamp over a story comic page (Scripts/Story/ComicLamp.gd): a soft pool
// of light around the panel that is drawing. Shared by the light itself
// (comic_lamp.gdshader) and the dust that floats in it
// (comic_lamp_dust.gdshader), so the dust shows exactly where the light falls.
//
// Everything is in the page's own units (the viewport's, 1280x720 at the base
// window), set by ComicLamp every frame.

// The overlay's size, so UV can be turned into units.
uniform vec2 overlay_size = vec2(1280.0, 720.0);
// The pool: its centre and half its size, the panel plus a margin.
uniform vec2 lamp_center = vec2(640.0, 360.0);
uniform vec2 lamp_half_size = vec2(200.0, 150.0);
// How round the pool's corners are, and how far beyond its edge the light
// takes to fade to nothing.
uniform float lamp_corner_radius = 70.0;
uniform float lamp_feather = 140.0;
// 0 = no lamp at all, 1 = the lamp as tuned.
uniform float lamp_strength : hint_range(0.0, 1.0) = 1.0;

// 1 inside the pool, falling smoothly to 0 at lamp_feather beyond its edge.
// A rounded box rather than an ellipse: panels are boxes, and an ellipse wide
// enough for a wide panel would light far above and below it.
float comic_lamp_light(vec2 uv) {
	vec2 point = uv * overlay_size;
	float radius = min(lamp_corner_radius, min(lamp_half_size.x, lamp_half_size.y));
	vec2 q = abs(point - lamp_center) - (lamp_half_size - vec2(radius));
	float distance_out = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	float light = 1.0 - smoothstep(-lamp_feather * 0.2, lamp_feather, distance_out);
	return light * light * (3.0 - 2.0 * light);
}
