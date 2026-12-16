extends Control
## Beginner Mode Block Coding Terminal UI.
## Supports tap-to-add AND drag-and-drop onto the sequence container, live step highlighting, hints, and always-visible RUN button.

signal run_requested(blocks: Array)
signal hint_requested()
signal closed()

@onready var title_label: Label = $Panel/Margin/VBox/HeaderRow/TitleLabel
@onready var mode_badge: Label = $Panel/Margin/VBox/HeaderRow/ModeBadge
@onready var close_button: Button = $Panel/Margin/VBox/HeaderRow/CloseButton
@onready var palette_box: VBoxContainer = $Panel/Margin/VBox/Columns/PalettePanel/PaletteMargin/PaletteVBox/PaletteList
@onready var sequence_scroll: ScrollContainer = $Panel/Margin/VBox/Columns/SequencePanel/SequenceMargin/SequenceVBox/Scroll
@onready var sequence_box: VBoxContainer = $Panel/Margin/VBox/Columns/SequencePanel/SequenceMargin/SequenceVBox/Scroll/SequenceList
@onready var hint_banner: Label = $Panel/Margin/VBox/HintBanner
@onready var hint_button: Button = $Panel/Margin/VBox/FooterRow/HintButton
@onready var clear_button: Button = $Panel/Margin/VBox/FooterRow/ClearButton
@onready var run_button: Button = $Panel/Margin/VBox/FooterRow/RunButton

var _mission: Dictionary = {}
var _sequence: Array[String] = []
var _hint_index: int = 0
var _max_blocks: int = 8
var _slot_buttons: Array[Button] = []

func _ready() -> void:
	visible = false
	close_button.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		emit_signal("closed")
	)
	clear_button.pressed.connect(_on_clear_pressed)
	hint_button.pressed.connect(_on_hint_pressed)
	run_button.pressed.connect(_on_run_pressed)
	if sequence_scroll != null and sequence_scroll.has_signal("block_dropped"):
		sequence_scroll.block_dropped.connect(_on_block_dropped)

	close_button.text = Localization.get_text("terminal_close", "Close")
	clear_button.text = Localization.get_text("terminal_clear", "Clear")
	hint_button.text = Localization.get_text("terminal_hint", "Hint")
	run_button.text = Localization.get_text("terminal_run", "RUN CODE")
	mode_badge.text = Localization.get_text("terminal_mode_badge_beginner", "OFFLINE BLOCKS")

func open_terminal(mission: Dictionary, initial_blocks: Array = []) -> void:
	_mission = mission
	_hint_index = 0
	hint_banner.visible = false
	title_label.text = str(mission.get("title", Localization.get_text("terminal_title")))

	var beginner_layer: Dictionary = mission.get("layers", {}).get("beginner", {})
	_max_blocks = int(beginner_layer.get("max_blocks", 8))

	_sequence.clear()
	for b in initial_blocks:
		_sequence.append(str(b))

	_rebuild_palette(beginner_layer.get("available_blocks", []))
	_rebuild_sequence_list()
	set_running_state(false)
	visible = true

func _rebuild_palette(block_ids: Array) -> void:
	for child in palette_box.get_children():
		child.queue_free()

	var mult := GameState.get_text_multiplier()
	for raw_id in block_ids:
		var bid := str(raw_id)
		var label_text := Localization.get_text("block_" + bid, bid)
		var btn := DraggableBlockButton.new()
		btn.block_id = bid
		btn.source_kind = "palette"
		btn.display_label = label_text
		btn.custom_minimum_size = Vector2(220, 56)
		btn.text = "+  " + label_text
		btn.add_theme_font_size_override("font_size", int(18 * mult))
		btn.pressed.connect(_on_palette_block_tapped.bind(bid))
		palette_box.add_child(btn)

func _rebuild_sequence_list() -> void:
	for child in sequence_box.get_children():
		child.queue_free()
	_slot_buttons.clear()

	var mult := GameState.get_text_multiplier()
	if _sequence.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = Localization.get_text("terminal_empty_slot", "Tap or drag a block on the left to add it here.")
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", int(17 * mult))
		sequence_box.add_child(empty_lbl)
		return

	for i in range(_sequence.size()):
		var bid := _sequence[i]
		var label_text := Localization.get_text("block_" + bid, bid)
		var slot_btn := DraggableBlockButton.new()
		slot_btn.block_id = bid
		slot_btn.source_kind = "sequence"
		slot_btn.slot_index = i
		slot_btn.display_label = label_text
		slot_btn.custom_minimum_size = Vector2(260, 52)
		slot_btn.text = "%d.  %s   [x]" % [i + 1, label_text]
		slot_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		slot_btn.add_theme_font_size_override("font_size", int(18 * mult))
		slot_btn.pressed.connect(_on_sequence_slot_tapped.bind(i))
		sequence_box.add_child(slot_btn)
		_slot_buttons.append(slot_btn)

func _on_palette_block_tapped(block_id: String) -> void:
	_insert_block_at(block_id, _sequence.size())

func _insert_block_at(block_id: String, index: int) -> void:
	if _sequence.size() >= _max_blocks:
		AudioManager.play_sfx("error_buzz")
		hint_banner.text = "Max %d blocks in this slot. Tap a block in the sequence to remove it." % _max_blocks
		hint_banner.visible = true
		return
	AudioManager.play_sfx("ui_click")
	GameState.trigger_haptic(15)
	var clamped_idx := clampi(index, 0, _sequence.size())
	_sequence.insert(clamped_idx, block_id)
	_rebuild_sequence_list()

func _on_block_dropped(data: Dictionary, target_index: int) -> void:
	var source := str(data.get("source", ""))
	var bid := str(data.get("block_id", ""))
	if bid.is_empty():
		return
	if source == "palette":
		_insert_block_at(bid, target_index)
	elif source == "sequence":
		var from_idx := int(data.get("slot_index", -1))
		if from_idx < 0 or from_idx >= _sequence.size():
			return
		var moved_id := _sequence[from_idx]
		_sequence.remove_at(from_idx)
		var insert_idx := clampi(target_index - (1 if target_index > from_idx else 0), 0, _sequence.size())
		_sequence.insert(insert_idx, moved_id)
		AudioManager.play_sfx("ui_click")
		GameState.trigger_haptic(15)
		_rebuild_sequence_list()

func _on_sequence_slot_tapped(index: int) -> void:
	if index >= 0 and index < _sequence.size():
		AudioManager.play_sfx("ui_click")
		_sequence.remove_at(index)
		_rebuild_sequence_list()

func _on_clear_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	_sequence.clear()
	_rebuild_sequence_list()

func _on_hint_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	var hints: Array = _mission.get("layers", {}).get("beginner", {}).get("hints", [])
	if hints.is_empty():
		return
	var key := str(hints[mini(_hint_index, hints.size() - 1)])
	hint_banner.text = "NOVA Hint: " + Localization.get_text(key, key)
	hint_banner.visible = true
	_hint_index = (_hint_index + 1) % hints.size()
	emit_signal("hint_requested")

func _on_run_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	GameState.trigger_haptic(25)
	emit_signal("run_requested", _sequence.duplicate())

func set_running_state(running: bool) -> void:
	run_button.disabled = running
	clear_button.disabled = running
	close_button.disabled = running

func highlight_step(step_index: int) -> void:
	for i in range(_slot_buttons.size()):
		if i == step_index:
			_slot_buttons[i].modulate = Color(0.3, 1.0, 0.6)
		else:
			_slot_buttons[i].modulate = Color(1.0, 1.0, 1.0)
