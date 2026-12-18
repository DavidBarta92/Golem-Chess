extends Sprite2D

## Keeps its piece out of the board's print. It is a child of the piece's
## holder, so it is carried by every move, lift and squash the holder makes
## without being told, and it is drawn above the print
## (BoardVisualController.BOARD_PRINT_Z_INDEX) with
## Shaders/board_halftone_keep.gdshader: it lays the unprinted picture back
## over the printed board in the piece's own silhouette.
##
## It copies the holder's texture every frame rather than being told when it
## changes: a holder's texture is set from a dozen places (effects, respawns,
## freezes, the server's state), and a copy of one Sprite2D field for each
## square is cheaper than keeping all of those in step.
##
## What it cannot follow is the holder's own fading. `self_modulate` is copied,
## so a respawn-locked piece keeps the print in the same measure it is faded;
## a tint laid on `modulate` reaches this through the parent and fades the
## keep-out with it, which leaves a little of the print on a dimmed piece.

const Z_INDEX: int = 223

func _ready() -> void:
	z_as_relative = false
	z_index = Z_INDEX
	light_mask = 0
	# The holder is what the player sees; this only puts back what was already
	# drawn, so nothing here may add to it.
	show_behind_parent = false

func _process(_delta: float) -> void:
	var holder := get_parent() as Sprite2D
	if holder == null:
		return
	texture = holder.texture
	offset = holder.offset
	centered = holder.centered
	flip_h = holder.flip_h
	flip_v = holder.flip_v
	texture_filter = holder.texture_filter
	visible = holder.visible and holder.texture != null
	var tint: Color = self_modulate
	tint.a = holder.self_modulate.a
	self_modulate = tint
