// A stamp's foil (see Scripts/FoilStyle.gd): bands of colour from a gradient, bent by a
// height-map pattern, moving with the stamp's tilt, with optional glitter.
// StampVisual fills these uniforms from the print's FoilStyle. Built on "Rainbow Flow
// (CanvasItem)" by muzi1983 and "2D Holographic Card Shader" by AquaBaby, both on
// godotshaders.com under CC0. Everything carries a foil_ prefix, so the shaders that
// include this keep their own uniform names.

uniform sampler2D foil_gradient : repeat_disable, filter_linear;
uniform bool foil_gradient_mirrored = true;
uniform sampler2D foil_height_map : repeat_enable, filter_linear;
uniform bool foil_has_height_map = false;
// A pattern taken from the stamp's own art (FoilStyle.pattern_from_art), in place of the
// height map: the art laid over the stamp the way the art layer lays it, its colours
// turned into heights. StampVisual sets these from the stamp's art.
uniform sampler2D foil_art_texture : repeat_disable, filter_linear;
uniform bool foil_has_art_pattern = false;
// Where the art lies on the stamp: art uv = stamp uv * zw + xy.
uniform vec4 foil_art_uv_transform = vec4(0.0, 0.0, 1.0, 1.0);
// A colour's height = dot(colour, xyz) + w, along the direction the art's own colours
// differ most in, so its pattern stands out whatever its colours are.
uniform vec4 foil_art_height_axis = vec4(0.2126, 0.7152, 0.0722, 0.0);
uniform float foil_pattern_scale = 1.0;
uniform float foil_pattern_bend = 0.5;
uniform float foil_band_density = 1.0;
uniform vec2 foil_band_direction = vec2(0.7071, 0.7071);
uniform float foil_speed = 0.5;
// How the stamp faces the light (StampVisual._get_sheen_view): its tilt, about 1 at a
// hover's full tilt to one side, and a little of its place on the screen. The colours
// are worked out from it alone, so a stamp tilted back shows the colours it had.
uniform vec2 foil_view = vec2(0.0);
uniform float foil_tint_strength : hint_range(0.0, 1.0) = 1.0;
uniform float foil_shine_strength : hint_range(0.0, 1.0) = 0.0;
uniform float foil_sparkle_amount : hint_range(0.0, 1.0) = 0.0;
uniform float foil_sparkle_size = 6.0;
uniform vec2 foil_stamp_size = vec2(168.7, 229.0);

// stamp_uv runs from 0 to 1 across the whole stamp in everything below.
float foil_pattern_height(vec2 stamp_uv) {
	if (foil_has_art_pattern) {
		vec2 art_uv = clamp(stamp_uv * foil_art_uv_transform.zw + foil_art_uv_transform.xy, vec2(0.0), vec2(1.0));
		vec4 art = texture(foil_art_texture, art_uv);
		float height = clamp(dot(art.rgb, foil_art_height_axis.xyz) + foil_art_height_axis.w, 0.0, 1.0);
		// Where the art is see-through the foil lies level.
		return mix(0.5, height, art.a);
	}
	if (!foil_has_height_map) {
		return 0.0;
	}
	// One tile spans foil_pattern_scale stamp heights, centred on the stamp, so a
	// centred pattern (waves, sunburst) sits in the stamp's middle.
	vec2 aspect = vec2(foil_stamp_size.x / max(foil_stamp_size.y, 1.0), 1.0);
	vec2 pattern_uv = (stamp_uv - 0.5) * aspect / max(foil_pattern_scale, 0.001) + 0.5;
	return texture(foil_height_map, pattern_uv).r;
}

// How far the tilt moves the colours, in gradient runs. Tilted across the bands, the
// stamp slides them; tilted along them, it turns them about its middle, so a tilt any
// way shows (one slide alone would leave one way still).
const float FOIL_TURN = 1.5;

float foil_tilt_run(vec2 stamp_uv) {
	vec2 along = vec2(-foil_band_direction.y, foil_band_direction.x);
	float slide = dot(foil_view, foil_band_direction);
	float turn = dot(foil_view, along) * dot(stamp_uv - 0.5, along) * FOIL_TURN;
	return (slide + turn) * foil_speed;
}

vec3 foil_band_color(vec2 stamp_uv) {
	float run = dot(stamp_uv - 0.5, foil_band_direction) * foil_band_density
		+ foil_tilt_run(stamp_uv)
		+ foil_pattern_height(stamp_uv) * foil_pattern_bend;
	float u = foil_gradient_mirrored ? abs(fract(run) * 2.0 - 1.0) : fract(run);
	return texture(foil_gradient, vec2(u, 0.5)).rgb;
}

float foil_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

// Glitter: at most one point per grid cell, each a flake facing its own way, so it flashes
// at its own tilt: a resting stamp keeps a few lit, a tilting one twinkles, and tilting
// back lights the same ones again.
float foil_sparkle(vec2 stamp_uv) {
	if (foil_sparkle_amount <= 0.0) {
		return 0.0;
	}
	vec2 grid = stamp_uv * foil_stamp_size / max(foil_sparkle_size, 0.5);
	vec2 cell = floor(grid);
	if (foil_hash(cell) > foil_sparkle_amount) {
		return 0.0;
	}
	float r1 = foil_hash(cell + vec2(17.3, 5.1));
	float r2 = foil_hash(cell + vec2(3.7, 29.9));
	vec2 local = fract(grid) - (vec2(r1, r2) * 0.6 + 0.2);
	float point = 1.0 - smoothstep(0.0, 0.3, length(local));
	float arm_x = (1.0 - smoothstep(0.0, 0.06, abs(local.y))) * (1.0 - smoothstep(0.0, 0.45, abs(local.x)));
	float arm_y = (1.0 - smoothstep(0.0, 0.06, abs(local.x))) * (1.0 - smoothstep(0.0, 0.45, abs(local.y)));
	float facing = foil_hash(cell + vec2(41.2, 13.3)) * 6.28318;
	float tilt = dot(foil_view, vec2(cos(facing), sin(facing)));
	float phase = fract(r1 * 13.7 + tilt * foil_speed * (0.6 + r2) * 1.5);
	float flash = smoothstep(0.0, 0.15, phase) * (1.0 - smoothstep(0.15, 0.5, phase));
	return clamp(point + (arm_x + arm_y) * 0.6, 0.0, 1.0) * flash;
}
