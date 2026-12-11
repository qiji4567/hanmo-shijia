extends VBoxContainer

signal days_requested(days: int)
signal stop_requested
signal place_changed

const Population = preload("res://atlas/herbivore_population.gd")
var get_population: Callable
var locations := OptionButton.new()
var summary := Label.new()
var roster := Tree.new()
var events := Label.new()
var day_button := Button.new()
var month_button := Button.new()
var stop_button := Button.new()
var progress := Label.new()
var shown_town: Variant
var rows: Array[TreeItem] = []

func setup(towns: Array[String], lookup: Callable) -> void:
	get_population = lookup
	for town in towns:
		locations.add_item(town+" · 鹿群")
		locations.set_item_metadata(locations.item_count-1,town)
	locations.add_item("安博塞利 · 平原斑马")
	locations.set_item_metadata(locations.item_count-1,"")

func _ready() -> void:
	var row := HBoxContainer.new()
	add_child(row)
	var heading := Label.new()
	heading.text = "种群记录"
	row.add_child(heading)
	row.add_child(locations)
	locations.item_selected.connect(func(_index: int): place_changed.emit(); refresh())
	add_child(summary)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(roster)
	roster.custom_minimum_size.y = 170
	roster.hide_root = true
	roster.columns = 5
	roster.column_titles_visible = true
	var titles := ["个体","年龄","性别","状况","母兽"]
	for i in titles.size(): roster.set_column_title(i,titles[i])
	var controls := HFlowContainer.new()
	add_child(controls)
	for b in [day_button,month_button,stop_button]: controls.add_child(b)
	day_button.text = "全境过一日"
	month_button.text = "全境过三十日"
	stop_button.text = "停止推演"
	day_button.pressed.connect(days_requested.emit.bind(1))
	month_button.pressed.connect(days_requested.emit.bind(30))
	stop_button.pressed.connect(stop_requested.emit)
	stop_button.hide()
	add_child(progress)
	progress.hide()
	add_child(events)
	events.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func waiting(remaining: int) -> void:
	day_button.disabled = remaining>0
	month_button.disabled = remaining>0
	stop_button.visible = remaining>0
	progress.visible = remaining>0
	progress.text = "各地时钟一同推进，还剩 %d 日。" % remaining

func refresh() -> void:
	if not get_population.is_valid() or locations.selected < 0: return
	var town: String = locations.get_item_metadata(locations.selected)
	var pop: Dictionary = get_population.call(town)
	var counts := {"幼年":0,"亚成体":0,"成年":0,"老年":0}
	var ill := 0
	var live := 0
	var losses := 0
	if shown_town != town or roster.get_root()==null:
		shown_town = town
		rows.clear()
		roster.clear()
		roster.create_item()
	for individual: Dictionary in pop.animals:
		if rows.size() == individual.id: rows.append(roster.create_item(roster.get_root()))
		var row := rows[individual.id]
		var last_day: int = pop.day if individual.alive else individual.died
		var days_old: int = last_day-individual.born
		var age := "%d 日" % days_old if days_old<360 else "%d 岁 %d 月" % [floori(days_old/360.),floori((days_old%360)/30.)]
		var status: String = Population.stage(pop,individual)
		if individual.alive:
			live += 1
			counts[status] += 1
			if individual.sick:
				ill += 1
				status += " · 患病"
			if individual.due>=0: status += " · 怀孕"
		else:
			if "捕食" in str(individual.cause): losses += 1
			status = "已死 · "+str(individual.cause)
		row.set_text(0,"%d 号" % (individual.id+1))
		row.set_text(1,age)
		row.set_text(2,"雌" if individual.sex=="F" else "雄")
		row.set_text(3,status)
		row.set_text(4,"%d 号" % (individual.mother+1) if individual.mother>=0 else "未记录")
	summary.text = "第 %d 日　存活 %d 只　｜　幼年 %d · 亚成体 %d · 成年 %d · 老年 %d　｜　患病 %d" % [
		pop.day+1,live,counts["幼年"],counts["亚成体"],counts["成年"],counts["老年"],ill]
	var founders: int = Population.RULES[pop.kind].founders
	summary.text += "\n初次登记 %d 只　｜　累计出生 %d · 被捕食 %d · 其他死亡 %d" % [
		founders,pop.animals.size()-founders,losses,pop.animals.size()-live-losses]
	var recent := PackedStringArray()
	for i in range(pop.events.size()-1,maxi(-1,pop.events.size()-7),-1):
		var event: Dictionary = pop.events[i]
		recent.append("第 %d 日　%s" % [event.day+1,event.text])
	events.text = "\n".join(recent)
