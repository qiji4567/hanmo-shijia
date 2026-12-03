extends Control

signal wardrobe_requested

var back_button:=Button.new()
var entrance:=Button.new()

func setup(bar:Container, settlement:String, font:Font) -> void:
	entrance.text="布市见闻"
	entrance.pressed.connect(open)
	bar.add_child(entrance)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_STOP
	hide()
	theme=Theme.new()
	theme.default_font=font
	var backdrop:=ColorRect.new()
	backdrop.color=Color("#151917")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var layout:=VBoxContainer.new()
	add_child(layout)
	layout.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation",0)
	var still:=TextureRect.new()
	still.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	still.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	still.texture=preload("res://art/cloth_market.jpg")
	still.size_flags_vertical=SIZE_EXPAND_FILL
	layout.add_child(still)
	var border:=ColorRect.new()
	border.custom_minimum_size.y=2
	border.color=Color("#a88a58")
	layout.add_child(border)
	var inset:=MarginContainer.new()
	inset.add_theme_constant_override("margin_left",30)
	inset.add_theme_constant_override("margin_right",30)
	inset.add_theme_constant_override("margin_top",12)
	inset.add_theme_constant_override("margin_bottom",16)
	layout.add_child(inset)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	inset.add_child(row)
	var caption:=VBoxContainer.new()
	caption.size_flags_horizontal=SIZE_EXPAND_FILL
	row.add_child(caption)
	var title_label:=Label.new()
	title_label.text=settlement+" · 布市见闻"
	title_label.add_theme_font_size_override("font_size",24)
	title_label.modulate=Color("#f1dfbd")
	caption.add_child(title_label)
	var description:=Label.new()
	description.text="织户抖开一匹茜红布，顺着布边逐寸查看经纬。"
	description.modulate=Color("#d1cbbb")
	caption.add_child(description)
	var try_on:=Button.new()
	try_on.text="去衣坊试穿"
	try_on.size_flags_vertical=SIZE_SHRINK_CENTER
	try_on.pressed.connect(func():
		hide()
		wardrobe_requested.emit())
	row.add_child(try_on)
	back_button.text="返回街市"
	back_button.size_flags_vertical=SIZE_SHRINK_CENTER
	back_button.pressed.connect(close)
	row.add_child(back_button)

func open() -> void:
	show()
	back_button.grab_focus()

func close() -> void:
	hide()
	entrance.grab_focus()

func _input(event:InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
