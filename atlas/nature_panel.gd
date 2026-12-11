extends ColorRect

signal closed
signal watch_changed(open: bool)
signal advance_requested
signal site_requested(site: Dictionary)

const World = preload("res://atlas/natural_world.gd")
const Section = preload("res://atlas/land_section.gd")
const INK := Color("#f0ecda")
const LIGHT := Color("#b8cbb8")
var tabs := TabContainer.new()
var has_liuxi := false
var herd_ledger := preload("res://atlas/herbivore_register.gd").new()
var zebra_encounter := {}
var wildlife_watch: Control
var africa_button: Button
var book_frame := PanelContainer.new()
var observation := VBoxContainer.new()
var heading := Label.new()
var stage_view := Section.new()
var stage_note := Label.new()
var guide_note := Label.new()
var guide_entries: Array
var destinations: VBoxContainer
var disaster_report := preload("res://atlas/hazard_report.gd").new()

var farm_almanac := preload("res://atlas/farm_almanac.gd").new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("#0c1919ba")
	var frame := book_frame
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.anchor_left = .12
	frame.anchor_right = .88
	frame.anchor_top = .09
	frame.anchor_bottom = .91
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("#213834")
	paper.set_corner_radius_all(6)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: paper.set_content_margin(side, 20)
	frame.add_theme_stylebox_override("panel", paper)
	var page := VBoxContainer.new()
	frame.add_child(page)
	page.add_theme_constant_override("separation", 12)
	var header := HBoxContainer.new()
	page.add_child(header)
	var title := Label.new()
	title.text = "山川手记"
	title.add_theme_font_size_override("font_size", 28)
	title.modulate = INK
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := button(header, "合上手记", closed.emit)
	back.grab_focus()
	page.add_child(tabs)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var here := chapter("此地所见")
	here.add_child(heading)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.modulate = LIGHT
	here.add_child(observation)
	observation.add_theme_constant_override("separation", 8)
	var advance := button(here, "推演 8 小时，再观此地", advance_requested.emit)
	advance.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var origins := chapter("万物由来")
	guide_entries = World.guide()
	var topics := OptionButton.new()
	origins.add_child(topics)
	topics.add_item("海陆剖面 · 推演一段海岸的形成")
	for item in guide_entries: topics.add_item(item.title)
	var stages := VBoxContainer.new()
	origins.add_child(stages)
	stages.add_child(stage_view)
	var choices := HFlowContainer.new()
	stages.add_child(choices)
	var group := ButtonGroup.new()
	for i in Section.STAGES.size():
		var pick := button(choices, Section.STAGES[i], show_stage.bind(i))
		pick.toggle_mode = true
		pick.button_group = group
		pick.button_pressed = i == 0
	stages.add_child(stage_note)
	format_body(stage_note)
	show_stage(0)
	origins.add_child(guide_note)
	format_body(guide_note)
	guide_note.hide()
	topics.item_selected.connect(func(index: int):
		stages.visible = index == 0
		guide_note.visible = index > 0
		if index > 0: guide_note.text = guide_entries[index - 1].text)
	destinations = chapter("山河寻访")
	var hazards := chapter("地貌与灾情")
	hazards.add_child(disaster_report)
	disaster_report.site_requested.connect(site_requested.emit)
	chapter("四时农事").add_child(farm_almanac)
	var wildlife := chapter("动物观察")
	var visits := HFlowContainer.new()
	wildlife.add_child(visits)
	if has_liuxi:
		button(visits, "东亚 · 柳溪村林缘", site_requested.emit.bind({"town":"柳溪村","wildlife":true}))
		button(visits, "柳溪村 · 篱边观鹰", site_requested.emit.bind({"town":"柳溪村","bird_view":preload("res://atlas/district.gd").HAWK_VIEW}))
		button(visits, "柳溪村 · 何家鸡舍", site_requested.emit.bind({"town":"柳溪村","bird_view":preload("res://atlas/district.gd").YARD_VIEW}))
	africa_button = button(visits, "东非 · 安博塞利草原", open_wildlife_watch)
	wildlife.add_child(herd_ledger)
	tabs.tab_changed.connect(func(i: int):
		if tabs.get_tab_control(i).is_ancestor_of(herd_ledger): herd_ledger.refresh())

func open_wildlife_watch() -> void:
	if wildlife_watch != null: return
	var watch := preload("res://atlas/amboseli_watch.gd").new()
	if herd_ledger.get_population.is_valid():
		watch.population = herd_ledger.get_population.call("")
	watch.encounter = zebra_encounter
	wildlife_watch = watch
	book_frame.hide()
	watch.closed.connect(close_wildlife_watch)
	add_child(watch)
	watch_changed.emit(true)

func close_wildlife_watch() -> void:
	if wildlife_watch == null: return
	remove_child(wildlife_watch)
	wildlife_watch.queue_free()
	wildlife_watch = null
	book_frame.show()
	africa_button.grab_focus()
	herd_ledger.refresh()
	watch_changed.emit(false)

func show_sites(sites: Array) -> void:
	for child in destinations.get_children():
		destinations.remove_child(child)
		child.queue_free()
	for site: Dictionary in sites:
		var route := button(destinations, "前往　" + str(site.title), site_requested.emit.bind(site))
		route.alignment = HORIZONTAL_ALIGNMENT_LEFT

func chapter(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 14)
	scroll.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	margin.add_child(body)
	return body

func button(parent: Container, words: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func format_body(label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = INK
	label.add_theme_constant_override("line_spacing", 4)

func show_stage(index: int) -> void:
	stage_view.set_stage(index)
	stage_note.text = Section.NOTES[index]

func show_observation(location: String, entries: Array) -> void:
	heading.text = location
	for child in observation.get_children():
		observation.remove_child(child)
		child.queue_free()
	for item in entries:
		var title := Label.new()
		title.text = item.title
		title.modulate = Color("#ddc895")
		observation.add_child(title)
		var body := Label.new()
		body.text = item.text
		format_body(body)
		observation.add_child(body)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if wildlife_watch != null:
			close_wildlife_watch()
		else:
			closed.emit()
