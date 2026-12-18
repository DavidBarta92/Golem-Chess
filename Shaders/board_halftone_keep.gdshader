shader_type canvas_item;

// Keeps a piece out of the board's print. PieceDisplayController gives every
// piece holder a child with this material and the holder's own texture, drawn
// just above board_halftone.gdshader: it lays the unprinted picture back over
// the printed board in the piece's own silhouette, edges and all.
//
// It works because the print does not go through the back buffer. The buffer
// still holds what the paint pass left, so what this draws is the painted
// piece exactly as it was, and the texture's own alpha blends it in - no mask
// to keep in step with the pieces, no second viewport. The piece's shadow is
// not in this silhouette and keeps the print: a shadow lies on the board.

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear;

void fragment() {
	COLOR = vec4(texture(SCREEN_TEXTURE, SCREEN_UV).rgb, texture(TEXTURE, UV).a * COLOR.a);
}
