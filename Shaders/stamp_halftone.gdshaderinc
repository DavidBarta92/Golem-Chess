// The stamps' halftone screen (Docs/Style/INK_BLOT.md, "Halftone"): a stamp's
// ink is not laid down evenly but through a screen, the way an offset print
// is. The colour is separated into cyan, magenta, yellow and black, and each
// ink is laid down whole or not at all where its own turned screen says so,
// over bare paper. How much of a pixel an ink covers there is worked out,
// not sampled for: a screen near the size of a pixel cannot be sampled
// without the answer changing from frame to frame as the stamp moves, which
// is seen as the surface crawling.
//
// Built on "CMYK Halftone" by OskarGosbol,
// https://godotshaders.com/shader/canvas-item-halftone-shader/ - the four
// turned plates and the threshold screen are its method. That shader is for
// Godot 3, screens a whole texture or the screen at once, and samples the
// screen several times across a pixel; this works per stamp layer in the
// stamp's own units, draws the paper as transparency so the stamp's real
// paper shows through, and solves each ink's coverage instead of sampling
// for it. Its licence:
//
//   Copyright (c) OskarGosbol
//
//   Permission is hereby granted, free of charge, to any person obtaining a
//   copy of this software and associated documentation files (the
//   "Software"), to deal in the Software without restriction, including
//   without limitation the rights to use, copy, modify, merge, publish,
//   distribute, sublicense, and/or sell copies of the Software, and to permit
//   persons to whom the Software is furnished to do so, subject to the
//   following conditions:
//
//   The above copyright notice and this permission notice shall be included
//   in all copies or substantial portions of the Software.
//
//   THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS
//   OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
//   MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN
//   NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
//   DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
//   OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE
//   USE OR OTHER DEALINGS IN THE SOFTWARE.
//
// It sits under the ink blot (stamp_ink_blot.gdshaderinc): the blot is where
// the ink soaked unevenly into the paper, the screen is how it was put there.
// Every inked layer of a stamp works in the stamp's own units and shares one
// screen, so the plates run across the square, the art, the icons and the
// lettering as one print. The paper and the pattern's markers stay as they
// are.
//
// The values are three global shader uniforms, declared in project.godot and
// set by the InkBlot autoload from Shaders/ink_blot_settings.tres - tune them
// there.

// x = amount (0 = the colour as it is, 1 = printed through the screen),
// y = the screen's pitch in units, z = its angle in degrees, w = black
// generation (how much of a colour's grey is printed as black ink instead of
// all three colours).
global uniform vec4 stamp_halftone;
// x = how far the four plates are out of register, as a share of a cell,
// y = ink strength (1 = the process inks at full, 0 = no colour at all),
// z = the finest the screen may be drawn on screen, in pixels. w is spare.
global uniform vec4 stamp_halftone_press;
// The match board's own print (the end of Shaders/board_kuwahara.gdshader,
// after the paint, which is where it has to be; the stamps ignore this).
// x = how much of the screen the board takes, as a share of the amount above,
// y = the size of its screen on screen in pixels, or 0 for the stamps' floor
// above. z and w are spare.
global uniform vec4 stamp_halftone_board;

// The process inks, and the angles their screens are turned to, off each
// other so their dots make a rosette instead of lying on top of one another.
const vec3 STAMP_HALFTONE_INK_C = vec3(0.0, 1.0, 1.0);
const vec3 STAMP_HALFTONE_INK_M = vec3(1.0, 0.0, 1.0);
const vec3 STAMP_HALFTONE_INK_Y = vec3(1.0, 1.0, 0.0);
const vec3 STAMP_HALFTONE_INK_K = vec3(0.0, 0.0, 0.0);
const vec4 STAMP_HALFTONE_TURNS = vec4(15.0, 75.0, 0.0, 45.0);

vec2 stamp_halftone_turned(vec2 point, float degrees) {
	float angle = radians(degrees);
	vec2 along = vec2(cos(angle), sin(angle));
	return vec2(dot(point, along), dot(point, vec2(-along.y, along.x)));
}

// The share of a pixel one ink covers at a point.
//
// The screen's threshold is 0 at a cell's centre and climbs to 1 out in its
// corners, and the ink is laid where its share of the colour is over the
// threshold - so it fills a disc whose area is exactly that share, and the
// screen keeps the tone it screens. Each plate reads the screen turned to its
// own angle and slipped a little out of register, as an offset press never
// quite lines its plates up.
//
// The dot's edge is drawn rather than sampled for. The threshold climbs by
// `2 * PI * radius` across a cell, so across a pixel it climbs by that much
// again times the cells a pixel spans; half of that is how far the pixel
// reaches past the dot's edge, and the ramp across it is the share covered.
// Where a pixel holds most of a cell the ramp is wide and the dots are soft,
// which is what a screen too fine to draw really looks like - and, unlike a
// guess made from samples, it is the same answer wherever the pixel grid
// happens to fall, so the surface holds still while the stamp moves.
float stamp_halftone_cover(float ink, vec2 point, float pitch, float turn, float cells_per_pixel) {
	float wobble = radians(turn * 3.0 + 20.0);
	vec2 slip = stamp_halftone_press.x * pitch * vec2(cos(wobble), sin(wobble));
	vec2 cell = stamp_halftone_turned(point + slip, stamp_halftone.z + turn) / pitch;
	vec2 to_centre = fract(cell) - 0.5;
	float radius = length(to_centre);
	float threshold = min(PI * radius * radius, 1.0);
	float edge = max(PI * radius * cells_per_pixel, 0.0005);
	return smoothstep(threshold - edge, threshold + edge, ink);
}

// The same, through a screen of a given pitch and a given size on screen,
// for a surface with print settings of its own. `paper_pitch` is the pitch in
// the position's own units, which is what the dots grow from when the surface
// is magnified; `finest_pixels` is the size the screen is held to on screen
// when the surface is drawn smaller than that. Pass 0 for `paper_pitch` and
// the screen is fixed to the screen alone.
vec4 stamp_halftone_ink_through(vec3 color, vec2 print_position, float paper_pitch, float finest_pixels, float amount) {
	vec2 across = dFdx(print_position);
	vec2 down = dFdy(print_position);
	float units_per_pixel = max(length(across), length(down));
	amount = clamp(amount, 0.0, 1.0);
	if (amount <= 0.0) {
		return vec4(color, 1.0);
	}

	// However small the surface is drawn, the screen is never finer than this
	// on screen. A press works to the paper, not to the eye, but a dot near
	// the size of a pixel cannot be drawn at all, only averaged away - so on a
	// small stamp the screen is coarsened in the stamp's units to hold its
	// size on screen, and the print stays a print instead of turning to haze.
	// Magnified, the surface's own pitch is the coarser of the two and wins,
	// so the dots grow with it as a real print's would.
	float coarsest = max(finest_pixels, 0.0) * units_per_pixel;
	float pitch = max(max(paper_pitch, 0.1), coarsest);
	float cells_per_pixel = units_per_pixel / pitch;

	// The colour separated into the four inks.
	vec3 rgb = clamp(color, 0.0, 1.0);
	float black = (1.0 - max(rgb.r, max(rgb.g, rgb.b))) * clamp(stamp_halftone.w, 0.0, 1.0);
	float rest = max(1.0 - black, 0.001);
	vec4 cmyk = clamp(vec4((rest - rgb.r) / rest, (rest - rgb.g) / rest, (rest - rgb.b) / rest, black), 0.0, 1.0);

	vec4 cover = vec4(
		stamp_halftone_cover(cmyk.x, print_position, pitch, STAMP_HALFTONE_TURNS.x, cells_per_pixel),
		stamp_halftone_cover(cmyk.y, print_position, pitch, STAMP_HALFTONE_TURNS.y, cells_per_pixel),
		stamp_halftone_cover(cmyk.z, print_position, pitch, STAMP_HALFTONE_TURNS.z, cells_per_pixel),
		stamp_halftone_cover(cmyk.w, print_position, pitch, STAMP_HALFTONE_TURNS.w, cells_per_pixel));
	// Past a cell to the pixel even the ramp has a pattern left in it, and a
	// pattern that fine can only beat against the pixel grid. There each ink
	// covers its own even share of the pixel, which is the colour itself
	// again; the two are blended across the turn. With the screen held to a
	// size on screen above this never happens, and it is the floor's job to
	// see that it does not.
	cover = mix(cover, cmyk, clamp((cells_per_pixel - 0.5) / 0.5, 0.0, 1.0));

	// The inks lie over one another, so what the paper shows is their product.
	// The plates are turned off each other, so where one lands says nothing
	// about where the next does, and the average over a pixel is the product
	// of the averages: ideal inks therefore print back to the colour they
	// screen, and the stamp keeps the tone its set gave it.
	float strength = clamp(stamp_halftone_press.y, 0.0, 1.0);
	vec3 printed_over_white = mix(vec3(1.0), STAMP_HALFTONE_INK_C, strength * cover.x)
		* mix(vec3(1.0), STAMP_HALFTONE_INK_M, strength * cover.y)
		* mix(vec3(1.0), STAMP_HALFTONE_INK_Y, strength * cover.z)
		* mix(vec3(1.0), STAMP_HALFTONE_INK_K, strength * cover.w);
	// The share left bare is the share no plate reached; what is left is the
	// colour of the ink itself, with the paper's own share taken back out.
	float bare = (1.0 - cover.x) * (1.0 - cover.y) * (1.0 - cover.z) * (1.0 - cover.w);
	float covered = 1.0 - bare;
	vec3 printed = covered > 0.001 ? clamp((printed_over_white - vec3(bare)) / covered, 0.0, 1.0) : vec3(1.0);
	return vec4(mix(color, printed, amount), mix(1.0, covered, amount));
}

// What a stamp layer prints at a point: rgb the ink laid there, a the share of
// the point the ink covers - the rest is bare paper, which a layer leaves to
// its own alpha so the stamp's real paper shows through. Worked out from
// screen-space derivatives, so call it outside any branch.
vec4 stamp_halftone_ink(vec3 color, vec2 stamp_position) {
	return stamp_halftone_ink_through(color, stamp_position, stamp_halftone.y, stamp_halftone_press.z, stamp_halftone.x);
}
