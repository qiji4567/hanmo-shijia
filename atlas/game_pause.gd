extends CanvasLayer

var font: Font

static func is_escape(event: InputEvent) -> bool:
	return event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed and not event.echo

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	hide()

	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.07, 0.06, 0.78)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var message := VBoxContainer.new()
	message.add_theme_constant_override("separation", 8)
	center.add_child(message)
	add_label(message, "已暂停", 34)
	add_label(message, "按 Esc 继续", 18)

func add_label(parent: Control, caption: String, size: int) -> void:
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("#f4e7cc"))
	parent.add_child(label)

func pause_game() -> void:
	show()
	get_tree().paused = true

func _input(event: InputEvent) -> void:
	if not visible or not is_escape(event): return
	get_viewport().set_input_as_handled()
	hide()
	get_tree().paused = false

func _exit_tree() -> void:
	if visible:
		get_tree().paused = false
