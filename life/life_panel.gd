extends PanelContainer

signal closed

const Session = preload("res://life/session.gd")
const Slot = preload("res://life/save_slot.gd")
const INK := Color("#f0e6cf")
const MUTED := Color("#c5c9b8")
const GOLD := Color("#e4c388")

var session := Session.new()
var slot := Slot.new()
var selected_kind := "river"
var first_seed := 190
var with_story := true
var layout_count := 3
var choosing := true
var notice := ""
var exit_label := "返回全国图"
var body: VBoxContainer
var picker: SpinBox
var observation := Timer.new()

func _ready() -> void:
	add_child(observation)
	observation.wait_time = 2.0
	observation.timeout.connect(func():
		if not is_visible_in_tree() or choosing or session.actor != "":
			observation.stop()
		else:
			perform("advance"))
	visibility_changed.connect(func():
		if not is_visible_in_tree(): observation.stop())
	if theme == null: theme = Theme.new()
	var active := StyleBoxFlat.new()
	active.bg_color = Color("#476251")
	active.set_border_width_all(1)
	active.border_color = GOLD
	active.set_content_margin(SIDE_LEFT, 9)
	active.set_content_margin(SIDE_RIGHT, 9)
	theme.set_stylebox("disabled", "Button", active)
	theme.set_color("font_disabled_color", "Button", INK)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = Color("#172e30")
	for edge in [SIDE_LEFT, SIDE_RIGHT]: sheet.set_content_margin(edge, 44)
	for edge in [SIDE_TOP, SIDE_BOTTOM]: sheet.set_content_margin(edge, 28)
	add_theme_stylebox_override("panel", sheet)
	redraw()

func line(parent: Container, value: String, points: int, color: Color = INK) -> Label:
	var item := Label.new()
	item.text = value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", points)
	item.add_theme_color_override("font_color", color)
	parent.add_child(item)
	return item

func button(parent: Container, value: String, callback: Callable) -> Button:
	var item := Button.new()
	item.text = value
	item.custom_minimum_size.y = 38
	item.pressed.connect(callback)
	parent.add_child(item)
	return item

func redraw() -> void:
	for child in get_children():
		if child == observation: continue
		remove_child(child)
		child.queue_free()
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	add_child(page)
	var top := HBoxContainer.new()
	page.add_child(top)
	var heading := line(top, "人物生活" if choosing else Session.TITLES[session.kind], 32, GOLD)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not choosing:
		button(top, "选择样局", select_menu)
	if slot.available():
		button(top, "读档", load_game)
	button(top, exit_label, func(): closed.emit())
	page.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	scroll.add_child(body)
	if choosing:
		draw_choices()
	else:
		draw_life()
	if not notice.is_empty():
		line(page, notice, 16, GOLD)

func select_menu() -> void:
	observation.stop()
	choosing = true
	notice = ""
	redraw()

func draw_choices() -> void:
	var modes := HBoxContainer.new()
	body.add_child(modes)
	for id in Session.MODELS:
		button(modes, Session.TITLES[id], select_kind.bind(id)).disabled = id == selected_kind
	line(body, Session.LOCATIONS[selected_kind], 22)
	var options := HBoxContainer.new()
	body.add_child(options)
	var label_seed := Label.new()
	label_seed.text = "起始种子"
	options.add_child(label_seed)
	picker = SpinBox.new()
	picker.min_value = 1
	picker.max_value = 999999
	picker.value = first_seed
	picker.update_on_text_changed = true
	options.add_child(picker)
	button(options, "查看布局", apply_seed)
	button(options, "换一组", roll_layouts)
	var count := OptionButton.new()
	for n in [1,3,6,9]:
		count.add_item("%d 份布局" % n, n)
	count.select(count.get_item_index(layout_count))
	count.item_selected.connect(func(index):
		layout_count = count.get_item_id(index)
		apply_seed())
	options.add_child(count)
	var story_check := CheckButton.new()
	story_check.text = "带剧本开局"
	story_check.button_pressed = with_story
	story_check.toggled.connect(toggle_story)
	options.add_child(story_check)
	# Keep preview separate from the active game so browsing seeds cannot alter a household.
	for i in layout_count:
		var sample := Session.new()
		var sample_seed := wrapi(first_seed + i, 1, 1000000)
		sample.begin(selected_kind, sample_seed, with_story)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		body.add_child(row)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		line(details, "种子 %d" % sample_seed, 18, GOLD)
		line(details, sample.model.layout_summary(), 17, MUTED)
		button(row, "进入此局", begin.bind(sample_seed))
		body.add_child(HSeparator.new())
	var footer := HFlowContainer.new()
	body.add_child(footer)
	button(footer, "随机进入一局", func(): begin(wrapi(first_seed + randi_range(0, layout_count - 1), 1, 1000000)))
	if session.model != null:
		button(footer, "继续 · " + str(Session.TITLES[session.kind]), resume_game)

func select_kind(id: String) -> void:
	selected_kind = id
	notice = ""
	redraw()

func apply_seed() -> void:
	first_seed = int(picker.value)
	redraw()

func roll_layouts() -> void:
	first_seed = randi_range(1, 999997)
	redraw()

func toggle_story(enabled: bool) -> void:
	with_story = enabled
	apply_seed()

func begin(value: int) -> void:
	session.begin(selected_kind, value, with_story)
	resume_game()

func resume_game() -> void:
	observation.stop()
	choosing = false
	notice = ""
	redraw()

func draw_life() -> void:
	line(body, "%s　·　种子 %d　·　%s" % [Session.LOCATIONS[session.kind], session.world_seed,
		"剧本" if session.scripted else "寻常日子"], 18, MUTED)
	line(body, session.model.layout_summary(), 18)
	var roles := HFlowContainer.new()
	body.add_child(roles)
	button(roles, "旁观", set_actor.bind("")).disabled = session.actor == ""
	var people: Dictionary = session.model.actors()
	for id in people:
		button(roles, people[id], set_actor.bind(id)).disabled = session.actor == id
	body.add_child(HSeparator.new())
	var scene := HBoxContainer.new()
	scene.add_theme_constant_override("separation", 24)
	body.add_child(scene)
	var map := preload("res://life/coast_chart.gd").new() if session.kind == "coast" else preload("res://life/local_map.gd").new()
	map.session = session
	scene.add_child(map)
	var account := VBoxContainer.new()
	account.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	account.add_theme_constant_override("separation", 14)
	scene.add_child(account)
	var description := line(account, session.model.describe(session.actor), 19)
	description.add_theme_constant_override("line_spacing", 6)
	var actions_box := HFlowContainer.new()
	account.add_child(actions_box)
	var available: Dictionary = session.model.actions(session.actor)
	for id in available:
		button(actions_box, available[id], perform.bind(id))
	if session.actor == "" and available.has("advance"):
		button(actions_box, "连续旁观" if observation.is_stopped() else "暂停旁观", toggle_observation)
	body.add_child(HSeparator.new())
	var footer := HFlowContainer.new()
	body.add_child(footer)
	button(footer, "保存当前进度", save_game)
	for other in Session.MODELS:
		if other != session.kind:
			button(footer, "走访" + str(Session.LOCATIONS[other]), visit_story.bind(other))

func visit_story(id: String) -> void:
	if session.visit_story(id):
		selected_kind = session.kind
		resume_game()

func set_actor(id: String) -> void:
	if session.take_role(id):
		observation.stop()
		notice = ""
		redraw()

func toggle_observation() -> void:
	if observation.is_stopped():
		observation.start()
	else:
		observation.stop()
	redraw()

func perform(id: String) -> void:
	if session.model.act(session.actor, id):
		notice = ""
		redraw()

func save_game() -> void:
	notice = "已保存当前人物和进度" if slot.write(session.snapshot()) else "写入存档失败"
	redraw()

func load_game() -> void:
	observation.stop()
	var loaded := Session.new()
	notice = slot.read_into(loaded)
	if loaded.model != null:
		session = loaded
		selected_kind = session.kind
		first_seed = session.world_seed
		with_story = session.scripted
		choosing = false
	redraw()
