// How a stamp faces the light, for its shimmers (StampVisual._get_sheen_view): its tilt,
// about 1 at a hover's full tilt to one side, and a little of its place on the screen.
// A shimmer is worked out from it alone, so a stamp tilted back shines as it did. The
// foil (foil.gdshaderinc) gets the same value as foil_view.

uniform vec2 sheen_view = vec2(0.0);

// How far the tilt moves bands that run across `direction` (a unit vector), in the units
// `uv` is measured in, 0 to 1 across the stamp: tilted across the bands the stamp slides
// them, tilted along them it turns them about its middle, so a tilt any way shows.
float sheen_tilt_shift(vec2 uv, vec2 direction) {
	vec2 along = vec2(-direction.y, direction.x);
	return dot(sheen_view, direction) + dot(sheen_view, along) * dot(uv - 0.5, along) * 1.5;
}
