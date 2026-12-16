extends Button
class_name DraggableBlockButton
## Touch-friendly block button supporting both tap-to-act and Godot native drag-and-drop.

var block_id: String = ""
var source_kind: String = "palette" # "palette" | "sequence"
var slot_index: int = -1
var display_label: String = ""

func _get_drag_data(_at_position: Vector2) -> Variant:
	if disabled or block_id.is_empty():
		return null

	var preview := PanelContainer.new()
	var lbl := Label.new()
	lbl.text = "  %s  " % (display_label if not display_label.is_empty() else block_id)
	lbl.add_theme_font_size_override("font_size", 18)
	preview.custom_minimum_size = Vector2(200, 48)
	preview.add_child(lbl)
	set_drag_preview(preview)

	return {
		"type": "code_block",
		"source": source_kind,
		"block_id": block_id,
		"slot_index": slot_index
	}
