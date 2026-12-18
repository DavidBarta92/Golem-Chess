@tool
class_name InkBlotSettings
extends Resource

## The ink blot's values (Docs/Style/INK_BLOT.md): ink soaked unevenly into
## the paper - its density drifts in blotches, its edges wander in and out.
## One set of values per group, plus how crisp the blotches are, and the
## stamps' halftone screen: how their ink was put on the paper.
##
## Tune them in Shaders/ink_blot_settings.tres. The InkBlot autoload hands
## every change to the shaders at once, in the editor's view and, with
## Debug > Synchronize Scene Changes on, in the running game. Most framed
## controls' prints are baked from the UI values (the buttons' frames are
## not): run python tools/generate_ink_stamps.py after changing those.
##
## density: 0 = even ink, 1 = the palest blotches lose all their ink.
## edge: how far an edge is pushed in or out at most, in units.
## blotch size / wander size: how big the blotches and the edge's bends are.

@export_group("UI")
## Frames, fills, hover ink, titles and the top bar's drawn items.
@export_range(0.0, 1.0, 0.01) var ui_density: float = 0.25:
	set(value):
		ui_density = value
		emit_changed()
## Only the baked frames have a wandering edge: there is room for 1.4 units.
@export_range(0.0, 1.4, 0.05) var ui_edge: float = 0.6:
	set(value):
		ui_edge = value
		emit_changed()
@export_range(4.0, 400.0, 1.0) var ui_blotch_size: float = 72.0:
	set(value):
		ui_blotch_size = value
		emit_changed()
@export_range(1.0, 100.0, 0.5) var ui_wander_size: float = 6.0:
	set(value):
		ui_wander_size = value
		emit_changed()

@export_group("Scene lines")
## The scenes' black line art: the main menu, the match, the comics, the
## tutorial, the board's grid, the portrait frame.
@export_range(0.0, 1.0, 0.01) var lines_density: float = 0.35:
	set(value):
		lines_density = value
		emit_changed()
@export_range(0.0, 8.0, 0.05) var lines_edge: float = 0.8:
	set(value):
		lines_edge = value
		emit_changed()
@export_range(4.0, 400.0, 1.0) var lines_blotch_size: float = 105.0:
	set(value):
		lines_blotch_size = value
		emit_changed()
@export_range(1.0, 100.0, 0.5) var lines_wander_size: float = 8.0:
	set(value):
		lines_wander_size = value
		emit_changed()

@export_group("Scene washes")
## The grey washes under the line art, and the collection's drawn pictures.
@export_range(0.0, 1.0, 0.01) var washes_density: float = 0.35:
	set(value):
		washes_density = value
		emit_changed()
@export_range(0.0, 8.0, 0.05) var washes_edge: float = 2.0:
	set(value):
		washes_edge = value
		emit_changed()
@export_range(4.0, 400.0, 1.0) var washes_blotch_size: float = 135.0:
	set(value):
		washes_blotch_size = value
		emit_changed()
@export_range(1.0, 100.0, 0.5) var washes_wander_size: float = 14.0:
	set(value):
		washes_wander_size = value
		emit_changed()

@export_group("Stamps")
## The stamps' printed ink: the coloured square, the art, the lettering and
## the icons. Their paper, and the pattern's markers, stay as they are.
@export_range(0.0, 1.0, 0.01) var stamps_density: float = 0.25:
	set(value):
		stamps_density = value
		emit_changed()
@export_range(0.0, 8.0, 0.05) var stamps_edge: float = 0.8:
	set(value):
		stamps_edge = value
		emit_changed()
@export_range(4.0, 400.0, 1.0) var stamps_blotch_size: float = 90.0:
	set(value):
		stamps_blotch_size = value
		emit_changed()
@export_range(1.0, 100.0, 0.5) var stamps_wander_size: float = 8.0:
	set(value):
		stamps_wander_size = value
		emit_changed()

@export_group("Stamp halftone")
## The screen the stamps' ink is printed through: the colour separated into
## cyan, magenta, yellow and black, each laid down through a plate of its own
## angle, over bare paper. The same print runs over the square, the art, the
## icons and the lettering. 0 = the colour as it is, 1 = fully printed. This
## is the volume, not the ink strength below: it changes how far the print
## swings without moving the colour it averages to.
@export_range(0.0, 1.0, 0.01) var halftone_amount: float = 0.2:
	set(value):
		halftone_amount = value
		emit_changed()
## The screen's pitch, in units - the stamp is 229 units tall, so a unit is
## about a pixel at full size. This is the pitch on the paper: it is what the
## dots grow from when a stamp is magnified. On a stamp drawn smaller than
## full size the screen below takes over.
@export_range(1.0, 24.0, 0.1) var halftone_pitch: float = 2.2:
	set(value):
		halftone_pitch = value
		emit_changed()
## The finest the screen may be drawn on screen, in pixels, however small the
## stamp is. A dot near the size of a pixel cannot be drawn, only averaged
## away, and a guess at it changes as the stamp moves - which is seen as the
## surface crawling. Below about 2 the print turns to haze; above about 3.5
## the four plates make a visible weave. 0 turns the floor off and lets a
## small stamp's print go as fine as it likes, crawl and all.
@export_range(0.0, 8.0, 0.1) var halftone_min_screen_cell: float = 2.4:
	set(value):
		halftone_min_screen_cell = value
		emit_changed()
## The screen's angle, in degrees. The four plates are turned off it by 15,
## 75, 0 and 45, as a press turns them so their dots make a rosette.
@export_range(0.0, 90.0, 1.0) var halftone_angle: float = 15.0:
	set(value):
		halftone_angle = value
		emit_changed()
## How much of a colour's grey is printed as black ink instead of all three
## colours. High keeps the rosette calm; low makes it colourful.
@export_range(0.0, 1.0, 0.01) var halftone_black_generation: float = 1.0:
	set(value):
		halftone_black_generation = value
		emit_changed()
## How much of the screen the match board takes: a share of the amount above,
## so 1 prints the board exactly as strongly as a stamp and 0 leaves the board
## as it was. What takes it is the board's top face - its brown frame and
## every square, the squares that come and go included. Not the pieces, not
## their ice or crowns, not the near side, not the room: a piece stands on the
## board, it is not printed on it.
##
## The press comes after the board's paint pass, not before it. Printed under
## that pass the Kuwahara filter flattens the dots first of all - measured on
## the running board, the print then left the surface smoother than no print
## at all. Past about 2 the four plates stop being a grain and turn into a
## woven diamond: the board is one large plain surface, read whole rather than
## looked at. The same reason its watercolour is calmed in
## Shaders/board_kuwahara.gdshader.
@export_range(0.0, 3.0, 0.05) var halftone_board: float = 1.0:
	set(value):
		halftone_board = value
		emit_changed()
## The size of the board's screen on screen, in pixels, or 0 to print through
## a screen the size of the stamps' - which is what makes a stamp set down on
## the board read as the same press at work. It is fixed to the screen either
## way: a board is never magnified, so it has no pitch on paper to grow from.
## Finer than about 1.3 the dots are smaller than a pixel and there is nothing
## left to see; that was the first try here, and on the board it read as no
## print at all.
@export_range(0.0, 8.0, 0.1) var halftone_board_screen_cell: float = 0.0:
	set(value):
		halftone_board_screen_cell = value
		emit_changed()
## How far the four plates are out of register, as a share of a cell, as an
## offset press never quite lines them up. A share rather than a distance, so
## the press reads the same however coarse the screen has had to go.
@export_range(0.0, 0.5, 0.01) var halftone_misregister: float = 0.06:
	set(value):
		halftone_misregister = value
		emit_changed()
## How strong the process inks are: 1 their own colours, 0 no colour at all.
## It does not calm the print down, it only fades the colour towards the
## paper - measured, 0.7 already pulls a flat fill 13 of 255 towards white.
## To calm the print, lower the amount instead.
@export_range(0.0, 1.0, 0.01) var halftone_ink_strength: float = 1.0:
	set(value):
		halftone_ink_strength = value
		emit_changed()

@export_group("Blotches")
## How sharply a blotch's border is drawn: 0 soft, 1 crisp.
@export_range(0.0, 1.0, 0.01) var contrast: float = 0.35:
	set(value):
		contrast = value
		emit_changed()

## Sets the global shader uniforms of Shaders/ink_blot.gdshaderinc and
## Shaders/stamp_halftone.gdshaderinc.
func apply() -> void:
	RenderingServer.global_shader_parameter_set(&"ink_blot_ui", Vector4(ui_density, ui_edge, ui_blotch_size, ui_wander_size))
	RenderingServer.global_shader_parameter_set(&"ink_blot_lines", Vector4(lines_density, lines_edge, lines_blotch_size, lines_wander_size))
	RenderingServer.global_shader_parameter_set(&"ink_blot_washes", Vector4(washes_density, washes_edge, washes_blotch_size, washes_wander_size))
	RenderingServer.global_shader_parameter_set(&"ink_blot_stamps", Vector4(stamps_density, stamps_edge, stamps_blotch_size, stamps_wander_size))
	RenderingServer.global_shader_parameter_set(&"ink_blot_contrast", contrast)
	RenderingServer.global_shader_parameter_set(&"stamp_halftone", Vector4(halftone_amount, halftone_pitch, halftone_angle, halftone_black_generation))
	RenderingServer.global_shader_parameter_set(&"stamp_halftone_press", Vector4(halftone_misregister, halftone_ink_strength, halftone_min_screen_cell, 0.0))
	RenderingServer.global_shader_parameter_set(&"stamp_halftone_board", Vector4(halftone_board, halftone_board_screen_cell, 0.0, 0.0))
