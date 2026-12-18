shader_type canvas_item;

// The board's top face printed through the stamps' halftone screen
// (Shaders/stamp_halftone.gdshaderinc, Docs/Style/INK_BLOT.md, "Halftone"):
// the brown frame and every square, so a stamp set down on the board reads as
// the same press at work.
//
// It is a polygon the shape of the board's top face, laid over the board's
// paint pass and reading back what that pass left (BoardEnvironmentController
// .create_board_print_overlay). Three things decide that place:
//
// - **after the paint**, because printed under it the Kuwahara filter flattens
//   the dots first of all; measured on the running board, the print then left
//   the surface smoother than no print at all;
// - **the shape of the board's top face**, so the room around the board and
//   the board's near side keep out of it with no mask to maintain;
// - **under the pieces' own silhouettes**, which board_halftone_keep.gdshader
//   lays back over this from the same unprinted copy - a piece stands on the
//   board, it is not printed on it.

#include "res://Shaders/stamp_halftone.gdshaderinc"

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear;

// The stock the board is printed on: what the screen's bare gaps show. The
// board is not backed by the stamps' paper, so the gaps are filled here rather
// than left to the alpha - letting them through would show the room under the
// board.
uniform vec3 board_stock_color : source_color = vec3(0.878, 0.859, 0.792);

// Where this pixel is on the canvas, so one screen runs across the whole board
// instead of starting again with each polygon's own corner.
varying vec2 print_position;

void vertex() {
	print_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec3 painted = texture(SCREEN_TEXTURE, SCREEN_UV).rgb;
	float amount = max(stamp_halftone_board.x, 0.0) * stamp_halftone.x;
	if (amount <= 0.0) {
		COLOR = vec4(painted, COLOR.a);
	} else {
		// 0 means the size the stamps' screen is held to, so the board and a
		// stamp on it print through one screen. No paper pitch either way: a
		// board is never magnified, so it has nothing to grow from.
		float finest = stamp_halftone_board.y > 0.0 ? stamp_halftone_board.y : stamp_halftone_press.z;
		vec4 printed = stamp_halftone_ink_through(painted, print_position, 0.0, finest, amount);
		COLOR = vec4(mix(board_stock_color, printed.rgb, printed.a), COLOR.a);
	}
}
