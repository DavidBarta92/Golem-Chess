extends Resource
class_name StampSetLooks

## The look a whole stamp set shares, by set name (Stamp.Set), for whatever neither a
## stamp nor its print sets for itself: a print's own look wins over its stamp's, and the
## stamp's over its set's (StampVisual._get_look_font). The one in use is
## res://Data/stamp_set_looks.tres.

## The font of the stamps' names in each set.
@export var name_fonts: Dictionary[String, Font] = {}
## The size of the stamps' names in each set; a set left out keeps the scene's size.
@export var name_font_sizes: Dictionary[String, int] = {}
## The sets whose stamps' names are written in capitals, as on the stamps they take after.
@export var uppercase_name_sets: Array[String] = []

func get_name_font(set_name: String) -> Font:
	return name_fonts.get(set_name, null)

func get_name_font_size(set_name: String) -> int:
	return int(name_font_sizes.get(set_name, 0))

func is_name_uppercase(set_name: String) -> bool:
	return uppercase_name_sets.has(set_name)
