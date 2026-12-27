extends VBoxContainer

const GRADES := ["大马路","官马路","民马路"]
const KINDS := ["马车","驴车","行人"]
signal visit_requested(cell: Vector2i)
var places := OptionButton.new()
var visits := HBoxContainer.new()
var shown_sites := -1
var shown_world: WeakRef
var toggle := Button.new()
var body := Label.new()
var source: WeakRef

func _init() -> void:
	toggle.text = "人畜点数"
	toggle.toggle_mode = true
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(toggle)
	add_child(body)
	body.hide()
	add_child(visits)
	visits.add_child(places)
	var visit := Button.new()
	visit.text = "重访田庄"
	visits.add_child(visit)
	visits.hide()
	visit.pressed.connect(func():
		if places.selected>=0: visit_requested.emit(places.get_selected_metadata()))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toggle.toggled.connect(func(open: bool):
		body.visible = open
		visits.visible = open and places.item_count>0
		if open and source != null and source.get_ref() != null: refresh(source.get_ref()))

static func _households() -> Dictionary:
	return {"places":0,"houses":0,"people":0,"plots":0}

static func _count_farms(book, place: String, totals: Dictionary) -> void:
	totals.places += 1
	totals.plots += book.plot_count(place)
	for home: Dictionary in book.registers[place].homes:
		var living := 0
		for member: Dictionary in home.members:
			if member.get("alive",true): living += 1
		if living>0:
			totals.houses += 1
			totals.people += living

static func census(atlas) -> Dictionary:
	var named := _households()
	var rural := _households()
	for place: String in atlas.farms.registers:
		_count_farms(atlas.farms,place,named)
	if atlas.village_world != null:
		var village: Dictionary = atlas.village_world.state
		var occupied := {}
		for member: Dictionary in village.people.values():
			if member.alive:
				occupied[member.home] = true
				named.people += 1
		named.places += 1
		named.houses += occupied.size()
		named.plots += village.economy.plots
	for site: Dictionary in atlas.rural_farms.sites.values(): _count_farms(site.book,site.place,rural)

	var hour: float = atlas.atmosphere_time+10.
	var network := {}
	var workers := {"马夫":{},"赶驴人":{},"脚夫":{},"马":{},"驴":{}}
	for grade: String in GRADES:
		network[grade] = {"routes":0,"km":0.,"crews":{"马车":0,"驴车":0,"行人":0},"rolling":{"马车":0,"驴车":0,"行人":0}}
	var freight := {"loads":0,"aboard":0,"rolling":0,"staged":0,"escorted":int(atlas.trip.get("grain_units",0))+int(atlas.trip.get("merch_units",0))}
	if atlas.roads!=null:
		for line in atlas.roads.services:
			var numbers: Dictionary = network[line.road_class]
			numbers.routes += 1
			numbers.km += line.distance_km
			for party: Dictionary in atlas.roads.traffic_on(line.start,line.end,hour):
				numbers.crews[party.kind] += 1
				if party.moving: numbers.rolling[party.kind] += 1
				var job: String = {"马车":"马夫","驴车":"赶驴人","行人":"脚夫"}[party.kind]
				workers[job][party.person_id] = true
				if party.animal_id!="": workers["马" if party.kind=="马车" else "驴"][party.animal_id] = true
				if party.units>0:
					freight.loads += 1
					freight.aboard += party.units
					if party.moving: freight.rolling += party.units
		if atlas.roads.freight!=null:
			for yard: Dictionary in atlas.roads.freight.yards.values():
				for bins: Dictionary in [yard.inbox,yard.outbox]:
					for goods: Dictionary in bins.values():
						for quantity: int in goods.values(): freight.staged += quantity
	var hamlet_freight := {"carts":atlas.rural_haul.links.size(),"loads":0,"aboard":0,"delivered":0}
	for link: Dictionary in atlas.rural_haul.links.values():
		if link.units>0: hamlet_freight.loads += 1
		hamlet_freight.aboard += link.units
		hamlet_freight.delivered += link.delivered
	var wildlife := {"herds":atlas.journal.deer_populations.size(),"deer":0,"pups":0,"wolves":0,"disturbed":0,"alert":0}
	for herd: Dictionary in atlas.journal.deer_populations.values():
		wildlife.wolves += 2
		wildlife.pups += int(herd.get("range_state",{}).get("pups",0))
		for animal: Dictionary in herd.animals:
			if animal.alive: wildlife.deer += 1
	for id: String in atlas.country_fauna.encounters:
		var species := id.get_slice("/",4)
		wildlife.disturbed += 1
		if atlas.country_fauna.alarm(id,species,hour)>0.: wildlife.alert += 1
	var roster := {}
	for kind: String in workers: roster[kind] = workers[kind].size()
	return {"named":named,"rural":rural,"roads":network,"workers":roster,"hamlet_freight":hamlet_freight,"freight":freight,"wildlife":wildlife}

static func _summary(label: String, number: Dictionary) -> String:
	return "%s %d 处　%d 户 · 在世 %d 人 · 实田 %d 畦" % [label,number.places,number.houses,number.people,number.plots]

func refresh(atlas) -> void:
	source = weakref(atlas)
	var rural = atlas.rural_farms
	if shown_world==null or shown_world.get_ref()!=rural or shown_sites!=rural.sites.size():
		shown_world = weakref(rural)
		shown_sites = rural.sites.size()
		var old: Variant = places.get_selected_metadata() if places.selected>=0 else null
		places.clear()
		for cell: Vector2i in rural.sites:
			var site: Dictionary = rural.sites[cell]
			places.add_item("%s　东经 %.3f° 北纬 %.3f°" % [site.title,103.+site.point.x/2.8,34.-site.point.y/2.4])
			places.set_item_metadata(places.item_count-1,cell)
			if old==cell: places.select(places.item_count-1)
	visits.visible = toggle.button_pressed and shown_sites>0
	var data := census(atlas)
	var lines := PackedStringArray([_summary("具名聚落",data.named),_summary("已到访田庄",data.rural)])
	for grade: String in GRADES:
		var row: Dictionary = data.roads[grade]
		var counts := PackedStringArray()
		for kind: String in KINDS:
			counts.append("%s %d/%d" % [kind,row.rolling[kind],row.crews[kind]])
		lines.append("%s　%d 路 · %.0f 公里　%s（行进中/在册）" % [grade,row.routes,row.km,"　".join(counts)])
	var staff: Dictionary = data.workers
	lines.append("道路在册　马夫 %d 人 · 赶驴人 %d 人 · 脚夫 %d 人 · 挽马 %d 匹 · 挽驴 %d 头" % [staff["马夫"],staff["赶驴人"],staff["脚夫"],staff["马"],staff["驴"]])
	var haul: Dictionary = data.freight
	lines.append("实货　%d 辆载货车共 %d 份，其中行进中 %d 份 · 郊驿待转 %d 份 · 随玩家押运 %d 份" % [haul.loads,haul.aboard,haul.rolling,haul.staged,haul.escorted])
	var h: Dictionary = data.hamlet_freight
	if h.carts>0: lines.append("田庄短驳　%d 辆驴车 · 装货 %d 辆共 %d 份 · 累计入城 %d 份" % [h.carts,h.loads,h.aboard,h.delivered])
	var wild: Dictionary = data.wildlife
	lines.append("已建档鹿群 %d 群，存活 %d 只 · 成狼 %d 匹 · 幼狼 %d 只" % [wild.herds,wild.deer,wild.wolves,wild.pups])
	lines.append("郊野受惊记录 %d 个体，其中 %d 只仍在躲避" % [wild.disturbed,wild.alert])
	body.text = "\n".join(lines)
