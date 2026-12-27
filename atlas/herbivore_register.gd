extends VBoxContainer

signal days_requested(days: int)
signal stop_requested
signal place_changed

const Cervids=preload("res://atlas/country_cervids.gd")
const Population = preload("res://atlas/herbivore_population.gd")
var get_population: Callable
var locations := OptionButton.new()
var summary := Label.new()
var roster := Tree.new()
var events := Label.new()
var overview := Button.new()
var ranges := Tree.new()
var range_rows: Array[TreeItem] = []
var sort_field := -1
var descending := false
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
	locations.item_selected.connect(_select_town)
	row.add_child(overview)
	overview.text = "全境鹿群"
	overview.toggle_mode = true
	overview.toggled.connect(_switch_table)
	add_child(summary)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(roster)
	roster.custom_minimum_size.y = 170
	roster.hide_root = true
	roster.columns = 5
	roster.column_titles_visible = true
	roster.set_column_expand_ratio(3,2)
	var titles := ["个体","年龄","性别","状况","母兽"]
	for i in titles.size(): roster.set_column_title(i,titles[i])
	add_child(ranges)
	ranges.hide()
	ranges.custom_minimum_size.y = 284.
	ranges.hide_root = true
	ranges.column_titles_visible = true
	ranges.select_mode = Tree.SELECT_ROW
	var fields := ["聚落","栖息地","鹿群","幼鹿","草叶","虚弱","幼狼","窝粮","累计捕食","鹿种"]
	ranges.columns = fields.size()
	for i in fields.size():
		ranges.set_column_title(i,fields[i])
		ranges.set_column_expand_ratio(i, [12,17,9,9,10,9,9,10,13,11][i])
	ranges.column_title_clicked.connect(_sort_ranges)
	ranges.item_activated.connect(func():
		var item := ranges.get_selected()
		if item: _select_town.call_deferred(item.get_metadata(0)))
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
	if overview.button_pressed:
		_refresh_ranges()
		return
	var town: String = locations.get_item_metadata(locations.selected)
	var pop: Dictionary = get_population.call(town)
	var counts := {"幼年":0,"亚成体":0,"成年":0,"老年":0}
	var ill := 0
	var live := 0
	var losses := 0
	var thin := 0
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
			if individual.get("condition",100)<60:
				status += " · 虚弱"
				thin += 1
		else:
			if "捕食" in str(individual.cause): losses += 1
			status = "已死 · "+str(individual.cause)
		row.set_text(0,"%d 号" % (individual.id+1))
		row.set_text(1,age)
		row.set_text(2,"雌" if individual.sex=="F" else "雄")
		row.set_text(3,status)
		row.set_tooltip_text(3,"体力 %d%%" % individual.condition if individual.alive and individual.has("condition") else status)
		row.set_text(4,"%d 号" % (individual.mother+1) if individual.mother>=0 else "未记录")
	summary.text = "第 %d 日　存活 %d 只　｜　幼年 %d · 亚成体 %d · 成年 %d · 老年 %d　｜　患病 %d" % [
		pop.day+1,live,counts["幼年"],counts["亚成体"],counts["成年"],counts["老年"],ill]
	var founders: int = Population.RULES[pop.kind].founders
	summary.text += "\n初次登记 %d 只　｜　累计出生 %d · 被捕食 %d · 其他死亡 %d" % [
		founders,pop.animals.size()-founders,losses,pop.animals.size()-live-losses]
	if pop.has("range_state"):
		var state: Dictionary = pop.range_state
		summary.text += "\n%s · %s　草叶余量 %d%% · 虚弱 %d 只　｜　成狼 2 匹 · 幼狼 %d 只 · 狼窝储食 %d%%" % [
			state.habitat,Cervids.LABEL[Cervids.settlement(town)],state.food,thin,state.pups,state.reserves]
	var recent := PackedStringArray()
	for i in range(pop.events.size()-1,maxi(-1,pop.events.size()-7),-1):
		var event: Dictionary = pop.events[i]
		recent.append("第 %d 日　%s" % [event.day+1,event.text])
	events.text = "\n".join(recent)

func _select_town(index:int) -> void:
	locations.select(index)
	overview.set_pressed_no_signal(false)
	_switch_table(false)

func _switch_table(all_towns:bool) -> void:
	overview.text = "返回个体" if all_towns else "全境鹿群"
	roster.visible = not all_towns
	ranges.visible = all_towns
	place_changed.emit()
	refresh()

func _sort_ranges(field:int, button:int) -> void:
	if button!=MOUSE_BUTTON_LEFT: return
	descending = not descending if sort_field==field else field>=2
	sort_field = field
	_refresh_ranges()

func _refresh_ranges() -> void:
	var records: Array[Array] = []
	var total := 0
	var yearlings := 0
	var pups := 0
	var killed := 0
	var day := 0
	for i in locations.item_count:
		var town: String = locations.get_item_metadata(i)
		if town.is_empty(): continue # The zebra observation station has a separate register.
		var pop: Dictionary = get_population.call(town)
		if not pop.has("range_state"): continue
		var state: Dictionary = pop.range_state
		var living := 0
		var young := 0
		var weak := 0
		var losses := 0
		for animal: Dictionary in pop.animals:
			if animal.alive:
				living += 1
				if Population.stage(pop,animal)=="幼年": young += 1
				if animal.condition<60: weak += 1
			elif animal.cause=="被狼捕食":
				losses += 1
		day = pop.day+1
		total += living
		yearlings += young
		pups += state.pups
		killed += losses
		records.append([town,state.habitat,living,young,state.food,weak,state.pups,state.reserves,losses,Cervids.LABEL[Cervids.settlement(town)],i])
	if sort_field>=0:
		records.sort_custom(func(a:Array,b:Array):
			if a[sort_field]==b[sort_field]: return a[-1]<b[-1]
			return a[sort_field]>b[sort_field] if descending else a[sort_field]<b[sort_field])
	if not ranges.get_root(): ranges.create_item()
	for i in records.size():
		var data := records[i]
		if i>=range_rows.size(): range_rows.append(ranges.create_item(ranges.get_root()))
		var line := range_rows[i]
		line.set_metadata(0,data[-1])
		for j in ranges.columns:
			line.set_text(j,str(data[j])+("%" if j in [4,7] else ""))
			if j>=2: line.set_text_alignment(j,HORIZONTAL_ALIGNMENT_CENTER)
			if j==4 or j==7:
				line.set_custom_color(j,Color("#f3ae75") if data[j]<25 else Color("#add5b2"))
	summary.text = "第 %d 日　｜　%d 地共 %d 只鹿，含幼鹿 %d 只　·　幼狼 %d 只　·　累计被狼捕食 %d 只" % [
		day,records.size(),total,yearlings,pups,killed]
	events.text = "点击列名排序，双击聚落查看个体。草叶和窝粮低于四分之一时标为橙色。"
