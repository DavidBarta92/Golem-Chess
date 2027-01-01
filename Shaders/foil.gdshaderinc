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

// Glitter dust (FoilStyle "Glitter Dust"): fine flakes that each flash at their own
// tilt, in the colour beneath them at full brightness, so dark colours glitter as surely
// as light ones. Like the rest of the foil they follow the tilt alone, so tilting back
// lights the same flakes again. Two places take it:
// - the lines of the print's own picture (StampPrint.foil_mask), laid where the art
//   lies: flakes, a grainy gloss and a few brighter stars;
// - the square's own colour round the art's window: flakes only.
uniform sampler2D foil_mask_texture : repeat_disable, filter_linear;
uniform bool foil_has_mask = false;
// Where the mask lies on the stamp: mask uv = stamp uv * zw + xy.
uniform vec4 foil_mask_uv_transform = vec4(0.0, 0.0, 1.0, 1.0);
uniform float foil_line_gloss : hint_range(0.0, 1.0) = 0.0;
uniform float foil_line_glitter : hint_range(0.0, 1.0) = 0.0;
uniform float foil_line_glitter_size = 1.5;
uniform float foil_square_glitter : hint_range(0.0, 1.0) = 0.0;
uniform float foil_square_glitter_size = 2.5;
uniform float foil_glitter_white : hint_range(0.0, 1.0) = 0.5;
// The square's two colours, spread across it as stamp_square_gradient.gdshader spreads
// them (its gradient_start and gradient_end).
uniform vec4 foil_square_color_a : source_color = vec4(0.0);
uniform vec4 foil_square_color_b : source_color = vec4(0.0);
const float FOIL_SQUARE_GRADIENT_START = 0.1021;
const float FOIL_SQUARE_GRADIENT_END = 0.8969;

vec4 foil_mask_at(vec2 stamp_uv) {
	vec2 mask_uv = stamp_uv * foil_mask_uv_transform.zw + foil_mask_uv_transform.xy;
	if (mask_uv.x < 0.0 || mask_uv.y < 0.0 || mask_uv.x > 1.0 || mask_uv.y > 1.0) {
		return vec4(0.0);
	}
	return texture(foil_mask_texture, mask_uv);
}

// A colour at full brightness, its hue kept.
vec3 foil_full_bright(vec3 color) {
	return color / max(max(color.r, color.g), max(color.b, 0.05));
}

// A flake's flash as the tilt passes the way it faces: 0 most of the time, 1 at its
// peak. `width` is the share of a cycle it is lit for.
float foil_flake_flash(vec2 cell, float width) {
	float facing = foil_hash(cell + vec2(41.2, 13.3)) * 6.28318;
	float r1 = foil_hash(cell + vec2(17.3, 5.1));
	float r2 = foil_hash(cell + vec2(3.7, 29.9));
	float tilt = dot(foil_view, vec2(cos(facing), sin(facing)));
	float phase = fract(r1 * 13.7 + tilt * foil_speed * (0.8 + r2) * 2.5);
	return smoothstep(0.0, width * 0.3, phase) * (1.0 - smoothstep(width * 0.3, width, phase));
}

// The glitter flakes, one per cell `size` stamp pixels wide, a dot somewhere in it, each
// with its own brightness; `salt` gives another layer its own flakes. `whiteness` is the
// flake's own share of white, 0 to 1.
float foil_flakes(vec2 stamp_uv, float size, vec2 salt, out float whiteness) {
	vec2 grid = stamp_uv * foil_stamp_size / max(size, 0.3);
	vec2 cell = floor(grid) + salt;
	vec2 centre = vec2(foil_hash(cell + vec2(7.1, 2.9)), foil_hash(cell + vec2(1.3, 8.7))) * 0.5 + 0.25;
	float flake = (1.0 - smoothstep(0.25, 0.55, length(fract(grid) - centre))) * foil_flake_flash(cell, 0.16);
	whiteness = foil_hash(cell + vec2(5.5, 9.9));
	return flake * (0.6 + 0.8 * foil_hash(cell + vec2(23.3, 61.7)));
}

// The light the glitter lines add at stamp_uv. Between flashes a line keeps its own colour.
vec3 foil_line_light(vec2 stamp_uv) {
	if (!foil_has_mask) {
		return vec3(0.0);
	}
	vec4 line = foil_mask_at(stamp_uv);
	vec3 bright_color = foil_full_bright(line.rgb);
	vec3 flash_color = mix(bright_color, vec3(1.0), foil_glitter_white);
	vec3 light = vec3(0.0);

	// The gloss: a narrow highlight, twice as dense as the bands and quicker. Glitter
	// shines grain by grain, so each flake's cell catches it at its own strength.
	vec2 cell = floor(stamp_uv * foil_stamp_size / max(foil_line_glitter_size, 0.3));
	float run = dot(stamp_uv - 0.5, foil_band_direction) * foil_band_density * 2.0 + foil_tilt_run(stamp_uv) * 1.6;
	float gloss = pow(0.5 + 0.5 * cos(run * 6.28318), 6.0);
	float grain = 0.25 + 1.1 * foil_hash(cell + vec2(12.7, 44.1));
	light += flash_color * gloss * grain * foil_line_gloss * line.a;

	float whiteness;
	float flake = foil_flakes(stamp_uv, foil_line_glitter_size, vec2(0.0), whiteness);
	vec3 flake_color = mix(bright_color, vec3(1.0), foil_glitter_white * whiteness * 1.4);
	light += flake_color * flake * foil_line_glitter * line.a;

	// Stars: a few bigger four-pointed flashes, each sitting on a line (the first of
	// three places in its cell that is on one); their arms reach past the line.
	float star_cell_size = max(foil_line_glitter_size, 0.3) * 7.0;
	vec2 star_grid = stamp_uv * foil_stamp_size / star_cell_size;
	vec2 star_cell = floor(star_grid);
	vec2 star_centre = vec2(-1.0);
	for (int i = 0; i < 3; i++) {
		vec2 seed = star_cell + vec2(float(i) * 11.9, float(i) * 4.3);
		vec2 place = vec2(foil_hash(seed + vec2(2.2, 7.7)), foil_hash(seed + vec2(9.1, 3.3))) * 0.6 + 0.2;
		if (star_centre.x < 0.0 && foil_mask_at((star_cell + place) * star_cell_size / foil_stamp_size).a > 0.5) {
			star_centre = place;
		}
	}
	if (star_centre.x >= 0.0) {
		vec2 local = fract(star_grid) - star_centre;
		float core = 1.0 - smoothstep(0.0, 0.12, length(local));
		float arm_x = (1.0 - smoothstep(0.0, 0.025, abs(local.y))) * (1.0 - smoothstep(0.0, 0.2, abs(local.x)));
		float arm_y = (1.0 - smoothstep(0.0, 0.025, abs(local.x))) * (1.0 - smoothstep(0.0, 0.2, abs(local.y)));
		float star = clamp(core + (arm_x + arm_y) * 0.8, 0.0, 1.0) * foil_flake_flash(star_cell + vec2(31.0, 17.0), 0.18);
		light += mix(flash_color, vec3(1.0), 0.5) * star * foil_line_glitter * 1.2;
	}
	return light;
}

// The light the glitter dust on the square's colour adds at stamp_uv; the caller keeps it
// to the square round the art's window.
vec3 foil_square_light(vec2 stamp_uv) {
	if (foil_square_glitter <= 0.0) {
		return vec3(0.0);
	}
	float local_x = clamp((stamp_uv.x - FOIL_SQUARE_GRADIENT_START) / (FOIL_SQUARE_GRADIENT_END - FOIL_SQUARE_GRADIENT_START), 0.0, 1.0);
	vec3 square = mix(foil_square_color_a.rgb, foil_square_color_b.rgb, local_x);
	float whiteness;
	float flake = foil_flakes(stamp_uv, foil_square_glitter_size, vec2(113.0, 71.0), whiteness);
	vec3 flake_color = mix(foil_full_bright(square), vec3(1.0), foil_glitter_white * whiteness * 1.4);
	return flake_color * flake * foil_square_glitter;
}
