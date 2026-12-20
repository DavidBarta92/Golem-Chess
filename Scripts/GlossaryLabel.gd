extends RichTextLabel
class_name GlossaryLabel

## A description whose marked words (Glossary.mark_terms) are underlined and
## explain themselves: hovering one opens a small box beside the cursor
## (ExplainBox).

var _box: ExplainBox

func _init() -> void:
	bbcode_enabled = true
	meta_underlined = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	meta_hover_started.connect(_open_box)
	meta_hover_ended.connect(func(_term: Variant) -> void: close_box())

func _notification(what: int) -> void:
	match what:
		# A marked word turns the cursor into the system's link hand, whatever
		# _get_cursor_shape says. Nothing happens on a click here, so the hand
		# wears the game's own cursor while the mouse is on the text.
		NOTIFICATION_MOUSE_ENTER:
			CursorManager.set_hand_as_default(true)
		NOTIFICATION_MOUSE_EXIT, NOTIFICATION_EXIT_TREE:
			CursorManager.set_hand_as_default(false)
			close_box()
		NOTIFICATION_VISIBILITY_CHANGED:
			if !is_visible_in_tree():
				CursorManager.set_hand_as_default(false)
				close_box()

func close_box() -> void:
	if _box != null:
		_box.close()

func _open_box(term: Variant) -> void:
	if _box == null:
		_box = ExplainBox.new()
		add_child(_box)
	_box.open(Glossary.explain(str(term)))
