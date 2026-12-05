extends PanelContainer

signal closed
const Pref = preload("res://atlas/map_preferences.gd")
const CAPTIONS := {"forward":"前进", "back":"后退", "left":"向左", "right":"向右", "run":"加快"}
var awaiting := ""
var bindings := {}
var instruction := Label.new()

func _ready() -> void:
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	add_child(layout)
	var heading := Label.new()
	heading.text = "游历设置"
	heading.add_theme_font_size_override("font_size", 26)
	layout.add_child(heading)
	var size_row := row(layout, "地图操作字号")
	var sizes := OptionButton.new()
	for pt in [14,16,18,20]: sizes.add_item("%d" % pt, pt)
	sizes.select(sizes.get_item_index(Pref.font_size))
	sizes.item_selected.connect(func(index): Pref.font_size = sizes.get_item_id(index))
	size_row.add_child(sizes)
	var speed_row := row(layout, "镜头跟随")
	var speed := OptionButton.new()
	var options := [.5, 1., 1.5, 2.]
	for title in ["舒缓", "标准", "轻快", "紧随"]: speed.add_item(title)
	speed.select(options.find(Pref.response))
	speed.item_selected.connect(func(index): Pref.response = options[index])
	speed_row.add_child(speed)
	var controls := HBoxContainer.new()
	layout.add_child(controls)
	for action in CAPTIONS:
		var key := Button.new()
		key.text = "%s · %s" % [CAPTIONS[action], Pref.key_name(action)]
		key.pressed.connect(prompt_key.bind(action))
		bindings[action] = key
		controls.add_child(key)
	instruction.text = "点选动作可改键，Esc 取消改键。"
	layout.add_child(instruction)
	var done := Button.new()
	done.text = "保存并返回"
	done.pressed.connect(func():
		if Pref.save() == OK: closed.emit()
		else: instruction.text = "设置写入失败，请重试。")
	layout.add_child(done)
	set_process_input(true)

func row(layout: VBoxContainer, caption: String) -> HBoxContainer:
	var box := HBoxContainer.new()
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 140
	box.add_child(label)
	layout.add_child(box)
	return box

func prompt_key(action: String) -> void:
	awaiting = action
	instruction.text = "请按下用于「%s」的按键。" % CAPTIONS[action]

func _input(event: InputEvent) -> void:
	if awaiting == "" or not event is InputEventKey or not event.pressed or event.echo: return
	get_viewport().set_input_as_handled()
	if event.keycode == KEY_ESCAPE:
		awaiting = ""
		instruction.text = "已取消改键。"
	elif Pref.bind_key(awaiting, event.physical_keycode):
		bindings[awaiting].text = "%s · %s" % [CAPTIONS[awaiting], Pref.key_name(awaiting)]
		awaiting = ""
		instruction.text = "已更新按键。"
	else:
		instruction.text = "该键已有用途，请换一个按键。"
