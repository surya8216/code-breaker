extends ScrollContainer
## Drop zone for the Program Sequence list, supporting palette insertion and sequence reordering.

signal block_dropped(data: Dictionary, target_index: int)

@onready var sequence_list: VBoxContainer = $SequenceList

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return typeof(data) == TYPE_DICTIONARY and str(data.get("type", "")) == "code_block"

func _drop_data(at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(at_position, data):
		return
	var target_index := _compute_insert_index(at_position)
	emit_signal("block_dropped", data as Dictionary, target_index)

func _compute_insert_index(local_pos: Vector2) -> int:
	if sequence_list == null:
		return 0
	var count := sequence_list.get_child_count()
	if count == 0:
		return 0

	var content_y := local_pos.y + float(scroll_vertical)
	var btn_index := 0
	for child in sequence_list.get_children():
		if not (child is Button):
			continue
		var ctrl := child as Control
		var midpoint := ctrl.position.y + ctrl.size.y * 0.5
		if content_y < midpoint:
			return btn_index
		btn_index += 1
	return btn_index
