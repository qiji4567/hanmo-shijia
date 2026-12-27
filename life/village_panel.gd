extends PanelContainer
## Household register. Browsing pauses the map; a completed action spends one shared hour.
signal closed
signal observation_requested(id: String)
signal inspect_requested(id: String)

const Farm = preload("res://life/millet_farm.gd")
const Hazards = preload("res://life/village_hazards.gd")
const Clothing = preload("res://life/clothing.gd")
const INK := Color("#f0e8d3")
const GOLD := Color("#e9c98d")
const MUTED := Color("#a3b8a8")
const NEEDS := {"hunger":"饥饿","thirst":"口渴","bladder":"尿意","bowel":"便意","fatigue":"疲劳","social":"孤寂"}
const TABS := ["日常起居","田亩农事","衣箱","家户与生平","村中记事"]
var model
var selected := ""
var advance_hour: Callable
var exit_text := ""
var tab := "日常起居"
var remaining := 0
var status := Label.new()
var clock_label := Label.new()
var roster := VBoxContainer.new()
var details := VBoxContainer.new()
var detail_scroll := ScrollContainer.new()
var preview: SubViewportContainer
var pages := HBoxContainer.new()
var roll_scroll := ScrollContainer.new()
var tabs := HFlowContainer.new()
var step_buttons: Array[Button] = []
var stop_button := Button.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page := StyleBoxFlat.new()
	page.bg_color = Color("#192c29")
	for side in [SIDE_LEFT,SIDE_RIGHT]: page.set_content_margin(side,28)
	for side in [SIDE_TOP,SIDE_BOTTOM]: page.set_content_margin(side,18)
	add_theme_stylebox_override("panel",page)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",9)
	add_child(stack)
	var header := HBoxContainer.new()
	stack.add_child(header)
	line(header, "柳溪村 · 户籍", 30, GOLD)
	header.add_spacer(false)
	header.add_child(clock_label)
	button(header,exit_text,func(): closed.emit())
	stack.add_child(HSeparator.new())
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",18)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(columns)
	roll_scroll.custom_minimum_size.x = 218
	roll_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(roll_scroll)
	roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roll_scroll.add_child(roster)
	columns.add_child(VSeparator.new())
	var record := VBoxContainer.new()
	record.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(record)
	record.add_child(tabs)
	for name_text in TABS: button(tabs,name_text,choose_tab.bind(name_text))
	button(tabs,"五面看此人",func(): observation_requested.emit(selected))
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages.add_theme_constant_override("separation",14)
	record.add_child(pages)
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_child(detail_scroll)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation",8)
	detail_scroll.add_child(details)
	stack.add_child(HSeparator.new())
	var bar := HFlowContainer.new()
	stack.add_child(bar)
	for step in [[1,"过一小时"],[24,"过一日"],[720,"过三十日"]]:
		step_buttons.append(button(bar,step[1],request_hours.bind(step[0])))
	bar.add_child(stop_button)
	stop_button.text = "停在此刻"
	stop_button.pressed.connect(stop_forward)
	bar.add_child(status)
	if not model.state.people.has(selected): selected = model.state.order[0]
	refresh()

func line(parent: Container, words: String, font_size := 0, tint := INK) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_color_override("font_color",tint)
	if font_size > 0: label.add_theme_font_size_override("font_size",font_size)
	if parent is VBoxContainer:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func button(parent: Container, words: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func choose_person(id: String) -> void:
	selected = id
	detail_scroll.scroll_vertical = 0
	refresh()

func choose_tab(value: String) -> void:
	tab = value
	detail_scroll.scroll_vertical = 0
	refresh()

func refresh() -> void:
	var s: Dictionary = model.state
	clear_children(roster)
	clear_children(details)
	for b in tabs.get_children():
		b.disabled = b.text == tab
		b.add_theme_color_override("font_disabled_color",GOLD)
	clock_label.text = "第 %d 日   %02d 时   ·   %s季  %d°C    " % [1+floori(s.hour/24.0),int(s.hour)%24,["春","夏","秋","冬"][s.get("season",0)],roundi(s.get("temperature",18.0))]
	for home in s.households:
		line(roster,s.households[home].name,18,GOLD)
		for id in s.order:
			var resident: Dictionary = s.people[id]
			if resident.home != home: continue
			var entry := button(roster,"%s　%s" % [resident.name,resident.job if resident.alive else "已故"],choose_person.bind(id))
			entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
			entry.disabled = selected == id
			entry.add_theme_color_override("font_disabled_color",GOLD)
	var p: Dictionary = s.people[selected]
	if tab == "衣箱" and p.alive:
		if preview == null:
			preview = preload("res://life/wardrobe_preview.gd").new()
			preview.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			pages.add_child(preview)
		preview.show()
		preview.show_person(s,selected)
	elif preview != null: preview.hide()
	if tab == "田亩农事":
		show_farm(s, p)
	elif tab == "村中记事":
		line(details,"村中记事",26,GOLD)
		line(details,"%d 户　现居 %d 人　出生 %d 人　亡故 %d 人" % [s.households.size(),model.resident_ids().size(),s.births,s.deaths],0,MUTED)
		var e: Dictionary = s.economy
		line(details,"村中公仓　粟 %d 份　钱 %d　　田间可收 %d 份　井中可汲 %d 份" % [e.grain,e.cash,e.field_grain,e.well_water])
		var growth: Dictionary = e.get("last_growth", {})
		if growth.has("soil_water"):
			var condition := "偏干" if growth.soil_water < .35 else ("过湿" if growth.soil_water > .8 else "润泽")
			line(details, "清晨土壤%s，井中回水 %d 份，田间新熟 %d 份。" % [condition, growth.well_recharge, growth.ripe_grain], 0, MUTED)
		show_disaster_relief(s, p)
		if s.events.is_empty(): line(details,"立册以来，尚无新的户籍和家事记录。")
		for i in range(s.events.size()-1,maxi(-1,s.events.size()-61),-1):
			var event: Dictionary = s.events[i]
			line(details,"第 %d 日　%s" % [1+floori(event.hour/24.0),event.text])
	else:
		line(details,"%s　%s岁" % [p.name,p.age_years],26,GOLD)
		line(details,"%s　·　%s　·　%s" % [s.households[p.home].name,p.job,s.places[p.place] if p.alive else "已故"],0,MUTED)
		if tab == "日常起居":
			show_daily(s,p)
		elif tab == "衣箱":
			show_clothes(s,p)
		else:
			show_family(s,p)
	for b in step_buttons: b.disabled = remaining > 0
	stop_button.visible = remaining > 0

func show_farm(s: Dictionary, p: Dictionary) -> void:
	var f: Dictionary = model.farm_view()
	line(details, "柳溪粟田　·　" + f.label, 26, GOLD)
	line(details, "全村 %d 畦，本茬已播 %d 畦　　田土含水 %d%%" % [f.plots, f.planted, roundi(f.water * 100.)])
	if f.stand > 0:
		line(details, "最早一畦已长 %d 日，累计有效温度 %d 度日。田里还有 %d 份苗株。" % [f.days, roundi(f.heat), f.stand])
	var season: int = Farm.season(s)
	line(details, ["春日用上秋留下的粟种播田。每畦需 24 份，种仓用尽才从公仓取。新粟成熟前，各户吃仓中的陈粮。", "夏日粟苗拔节抽穗。雨水润土，田干时可从村井挑水入沟。", "秋日粟穗饱满才可割。脱粒后先留足下春的种，再分家粮、缴公仓。", "冬日田畦休耕，各户吃仓里的秋粟，种仓留到明春。"][season], 0, MUTED)
	line(details, "待割熟粟 %d 份　种仓 %d 份　公仓 %d 份　村井 %d 份" % [f.ripe, f.seed, s.economy.grain, s.economy.well_water])
	line(details, "立册以来共收 %d 份，其中留种 %d 份、分入各户 %d 份、入公仓 %d 份。" % [f.harvested, f.to_seed, f.to_homes, f.to_public])
	if f.winter_loss > 0: line(details, "入冬时尚未割回的熟穗累计损失 %d 份。" % f.winter_loss, 0, MUTED)
	if not f.last_work.is_empty(): line(details, f.last_work, 0, MUTED)
	line(details, "%s　·　%s粮仓有 %d 份" % [p.name, s.households[p.home].name, s.households[p.home].grain], 19, GOLD)
	var choices := HFlowContainer.new()
	details.add_child(choices)
	var options: Dictionary = model.actions(selected)
	for key in ["daily_sow","daily_irrigate","daily_weed","daily_harvest","daily_glean"]:
		if options.has(key): button(choices, options[key], perform.bind(key)).disabled = remaining > 0
	if choices.get_child_count() == 0:
		line(details, "这会儿没有可做的田间活。" if p.alive and p.age_years >= 18 and posmod(int(s.hour), 24) in range(6, 18) else "白天六时至十八时可从左侧名册选成年村民下田。", 0, MUTED)
	show_disaster_relief(s, p)

func show_disaster_relief(s: Dictionary, p: Dictionary) -> void:
	var reports: Dictionary = s.get("disaster_relief", {})
	for id in reports:
		var report: Dictionary = reports[id]
		var at_risk := Hazards.remaining_stock(s, report)
		if at_risk.is_empty(): continue
		var work: Dictionary = Hazards.KINDS[report.kind]
		line(details, "%s · 待抢护" % work.name, 19, GOLD)
		line(details, "%s面临追加损失。尚余 %d 小时。" % [Hazards.amounts(at_risk),report.deadline - s.hour])
		var action := button(details, "%s去%s · 工钱 %d" % [p.name,work.work,Hazards.wage(report)], perform.bind("relief_" + str(id)))
		action.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		action.disabled = remaining > 0 or not Hazards.can_work(s,p,report)
		if s.economy.cash < Hazards.wage(report):
			line(details, "公账不足以支付这次工钱。", 0, MUTED)
		elif not Hazards.can_work(s,p,report):
			line(details, "可从左侧名册另选有体力、能出工的成年村民。", 0, MUTED)

func show_daily(s: Dictionary, p: Dictionary) -> void:
	if not p.alive:
		line(details,"此人的户籍与经历可在「家户与生平」查看。")
		return
	line(details,"%s　·　%s" % [p.activity,p.mood],21)
	var public_place: bool = p.place in ["well","field","market","tavern","gaming","clinic","inn","entertainment"]
	if (public_place and p.get("daily_action","") not in ["lodge","private"] and p.get("private_until",-1) <= s.hour) or preload("res://atlas/village_street.gd").on_porch(p,s.hour):
		var visit := button(details,"到现场看此人",func(): inspect_requested.emit(selected))
		visit.disabled = remaining > 0
		visit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	line(details,"健康 %d / 100　　%s　　随身 %d 钱" % [p.health,"无病" if p.illness == "" else p.illness,p.cash])
	var feeling: Dictionary = p.get("feeling",{})
	if int(feeling.get("until",-1)) > s.hour:
		line(details,str(feeling.reason),0,GOLD)
	var meters := GridContainer.new()
	meters.columns = 3
	meters.add_theme_constant_override("h_separation",16)
	details.add_child(meters)
	for key in NEEDS:
		var cell := VBoxContainer.new()
		cell.custom_minimum_size.x = 160
		meters.add_child(cell)
		line(cell,"%s   %d" % [NEEDS[key],p.needs[key]])
		var meter := ProgressBar.new()
		meter.show_percentage = false
		meter.custom_minimum_size.y = 5
		meter.value = p.needs[key]
		var track := StyleBoxFlat.new()
		track.bg_color = Color("#314a42")
		meter.add_theme_stylebox_override("background",track)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("#be825f") if meter.value >= 70 else Color("#91aa91")
		meter.add_theme_stylebox_override("fill",fill)
		cell.add_child(meter)
	line(details,"数值越高，需求越急。选一件事，全村一同前进一小时。",0,MUTED)
	show_actions("daily")
	if not p.get("daily_log",[]).is_empty():
		line(details,"近日起居",18,GOLD)
		for i in range(p.daily_log.size()-1,-1,-1):
			line(details,p.daily_log[i],0,MUTED)

func show_clothes(s: Dictionary, p: Dictionary) -> void:
	var family: Dictionary = s.households[p.home]
	var chest := "home_" + str(p.home)
	var at_home: bool = p.alive and p.place == chest
	var options: Dictionary = model.actions(selected)
	var reserve := PackedStringArray()
	for item in s.wardrobe.items.values():
		if item.owner == "house:" + str(p.home) and item.at == chest: reserve.append(item.kind)
	line(details,"布 %d 份　填料 %d 份　麻 %d 束" % [family.cloth,family.padding,family.get("hemp",0)],0,MUTED)
	if reserve.size(): line(details,"全户备用　" + "、".join(reserve),0,MUTED)
	if p.alive and p.age_years >= 16:
		line(details,"借还衣物时，双方须在各自家中且有空。",0,MUTED)
	if not at_home and p.alive:
		var home := button(details,"回家开衣箱",perform.bind("daily_rest"))
		home.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		home.disabled = remaining > 0
	if p.dressed.is_empty() and p.alive: line(details,"身上未着衣物。")
	for id: String in s.wardrobe.items:
		var item: Dictionary = s.wardrobe.items[id]
		var holding_id := Clothing.holder(item)
		if selected not in [item.owner,holding_id]: continue
		var row := HFlowContainer.new()
		details.add_child(row)
		var worn: bool = item.at == "worn:" + holding_id
		var location := "身上" if worn else "衣箱"
		var caption_text := "%s　%s · %s" % [location,item.kind,id.trim_prefix("garment_")]
		if holding_id != selected:
			caption_text = "%s%s　%s · %s（已借出）" % [s.people[holding_id].name,location,item.kind,id.trim_prefix("garment_")]
		elif item.owner != selected:
			caption_text += "（借自%s）" % s.people[item.owner].name
		var caption := line(row,caption_text)
		caption.custom_minimum_size.x = 155
		if not at_home or holding_id != selected: continue
		var action := ("remove_" if worn else "wear_") + id
		if options.has(action): button(row,options[action],perform.bind(action)).disabled = remaining > 0
		if item.owner != selected:
			action = "return_" + id
			if options.has(action): button(row,options[action],perform.bind(action)).disabled = remaining > 0
		elif not worn:
			add_recipient_picker(row,"give_" + id + "_to_","赠给家人…",options)
			add_recipient_picker(row,"lend_" + id + "_to_","借给村民…",options)
	var crafts := HFlowContainer.new()
	details.add_child(crafts)
	for action: String in options:
		if action.begins_with("make_"): button(crafts,options[action],perform.bind(action)).disabled = remaining > 0

func add_recipient_picker(row: Container, prefix: String, prompt: String, options: Dictionary) -> void:
	var choices := PackedStringArray()
	for action: String in options:
		if action.begins_with(prefix): choices.append(action)
	if choices.is_empty(): return
	var picker := OptionButton.new()
	picker.add_item(prompt)
	for action in choices:
		picker.add_item(model.state.people[action.trim_prefix(prefix)].name)
		picker.set_item_metadata(picker.item_count-1,action)
	row.add_child(picker)
	picker.disabled = remaining > 0
	picker.item_selected.connect(func(index: int):
		if index > 0: perform(picker.get_item_metadata(index))
	)

func show_family(s: Dictionary, p: Dictionary) -> void:
	var family: Dictionary = s.households[p.home]
	line(details,"%s粮仓　存粮 %d 份　存水 %d 份" % [family.name,family.grain,family.water],20)
	var birthday := posmod(int(p.born_day),360)
	line(details,"生辰　%d 月 %d 日" % [1+floori(birthday/30.0),1+birthday%30])
	var children := PackedStringArray()
	for id in s.order:
		if p.id in s.people[id].parents: children.append(s.people[id].name)
	if children.size(): line(details,"子女　" + "、".join(children))
	var relations := PackedStringArray()
	for id in p.parents: relations.append(s.people[id].name)
	if relations.size(): line(details,"父母　" + "、".join(relations))
	if p.spouse != "": line(details,"配偶　" + str(s.people[p.spouse].name))
	if p.get("marriage_wish","") != "": line(details,"婚意　" + str(s.people[p.marriage_wish].name))
	if p.caregiver != "": line(details,"照料人　" + str(s.people[p.caregiver].name))
	if p.due_day >= 0: line(details,"家中待产　距产期约 %d 日" % maxi(0,p.due_day-floori(s.hour/24.0)),0,GOLD)
	if p.alive:
		show_actions("family")
	elif p.heir != "":
		line(details,"遗产承继人　%s　　所继钱款 %d" % [s.people[p.heir].name,p.bequest])
	line(details,"生平",18,GOLD)
	for i in range(p.biography.size()-1,-1,-1): line(details,p.biography[i])

func show_actions(group: String) -> void:
	var options: Dictionary = model.actions(selected)
	var choices := HFlowContainer.new()
	details.add_child(choices)
	for key: String in options:
		var category := "family"
		if key.begins_with("relief_"): continue # Relief is presented with its deadline in the village record.
		if key.begins_with("daily_"): category = "daily"
		elif key.get_slice("_",0) in ["wear","remove","make","give"]: category = "clothing"
		if category == group:
			button(choices,options[key],perform.bind(key)).disabled = remaining > 0

func perform(action: String) -> void:
	if remaining > 0: return
	var message: String = model.act(selected,action)
	if message == "":
		advance_hour.call()
		message = "%s　%s" % [model.state.people[selected].name,model.state.people[selected].activity]
	status.text = message
	refresh()

func request_hours(hours: int) -> void:
	if remaining > 0: return
	if hours == 1:
		advance_hour.call()
		status.text = "已过一小时"
	else:
		remaining = hours
		status.text = "正在推演，还余 %d 小时" % remaining
	refresh()

func stop_forward() -> void:
	remaining = 0
	status.text = "已停在此刻"
	refresh()

func _process(_dt: float) -> void:
	if remaining <= 0: return
	var started := Time.get_ticks_msec()
	var count := 0
	while remaining > 0 and count < 8:
		advance_hour.call()
		remaining -= 1
		count += 1
		if Time.get_ticks_msec() - started >= 24: break
	status.text = "正在推演，还余 %d 小时" % remaining if remaining else "已推演完毕"
	if remaining == 0 or model.state.hour % 24 < count: refresh()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
