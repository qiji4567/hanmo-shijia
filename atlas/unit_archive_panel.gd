extends PanelContainer

signal closed
signal resident_requested(id: String)

const Archive = preload("res://atlas/unit_archive.gd")
var archive: Archive
var exit_text := "返回全国图"
var search := LineEdit.new()
var kind := OptionButton.new()
var list := ItemList.new()
var count := Label.new()
var title := Label.new()
var details := RichTextLabel.new()
var related := HFlowContainer.new()
var resident := Button.new()
var selected_id := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#172f30")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]: background.set_content_margin(side, 20.)
	add_theme_stylebox_override("panel", background)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	add_child(rows)
	var header := HBoxContainer.new()
	rows.add_child(header)
	var heading := Label.new()
	heading.text = "万物档案 · 柳溪村与近郊"
	heading.add_theme_font_size_override("font_size", 25)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var back := Button.new()
	back.text = exit_text
	back.pressed.connect(closed.emit)
	header.add_child(back)
	var filters := HBoxContainer.new()
	rows.add_child(filters)
	search.placeholder_text = "查找姓名、称呼、地点或编号"
	search.clear_button_enabled = true
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_changed.connect(func(_query: String): refresh())
	filters.add_child(search)
	kind.add_item("全部类别")
	for label: String in Archive.KINDS: kind.add_item(label)
	kind.item_selected.connect(func(_index: int): refresh())
	filters.add_child(kind)
	filters.add_child(count)
	var columns := HSplitContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(columns)
	list.custom_minimum_size.x = 325.
	list.item_selected.connect(func(index: int): show_entry(list.get_item_metadata(index)))
	columns.add_child(list)
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 345.
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(content)
	title.add_theme_font_size_override("font_size", 22)
	content.add_child(title)
	details.selection_enabled = true
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(details)
	content.add_child(related)
	resident.text = "打开村民名册"
	resident.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	resident.pressed.connect(func(): resident_requested.emit(archive.entries[selected_id].resident))
	content.add_child(resident)
	refresh()
	search.grab_focus()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not kind.get_popup().visible:
		get_viewport().set_input_as_handled()
		closed.emit()

func refresh() -> void:
	var query := search.text.strip_edges()
	var category := kind.get_item_text(kind.selected) if kind.selected > 0 else ""
	var chosen := -1
	list.clear()
	for entry: Dictionary in archive.entries.values():
		if category != "" and entry.kind != category: continue
		if query != "" and ("%s %s %s %s %s" % [entry.id, entry.title, entry.kind, entry.place, " ".join(entry.lines)]).findn(query) < 0: continue
		var index := list.add_item("%s  ·  %s" % [entry.title, entry.kind])
		list.set_item_metadata(index, entry.id)
		if entry.id == selected_id: chosen = index
	count.text = "%d 条" % list.item_count
	if list.item_count == 0:
		show_entry("")
		return
	chosen = maxi(0, chosen)
	list.select(chosen)
	list.ensure_current_is_visible()
	show_entry(list.get_item_metadata(chosen))

func show_entry(id: String) -> void:
	selected_id = id
	for item in related.get_children():
		related.remove_child(item)
		item.queue_free()
	var entry: Dictionary = archive.entries.get(id, {})
	resident.visible = entry.has("resident")
	if entry.is_empty():
		title.text = "没有匹配的档案"
		details.text = ""
		return
	title.text = entry.title
	var lines := PackedStringArray(["编号：" + id, "类别：" + str(entry.kind), "所在：" + str(entry.place), "依据：" + str(entry.source), ""])
	lines.append_array(entry.lines)
	details.text = "\n".join(lines)
	var added := {}
	for target: String in entry.links:
		if added.has(target) or not archive.entries.has(target): continue
		added[target] = true
		var link: Dictionary = archive.entries[target]
		var button := Button.new()
		button.text = "%s · %s" % [link.kind, link.title]
		button.pressed.connect(follow.bind(target))
		related.add_child(button)

func follow(id: String) -> void:
	selected_id = id
	search.text = ""
	kind.select(0)
	refresh()
