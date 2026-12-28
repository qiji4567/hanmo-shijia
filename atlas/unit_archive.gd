extends RefCounted
## Read-only index over the records that already belong to this world.

const Land = preload("res://atlas/country_land.gd")
const KINDS := ["人物", "家户", "住宅", "田地", "衣物", "驿路班次", "动物", "植物"]
const NEARBY_METRES := 20000.

var entries: Dictionary = {}
var village_prefix := ""

func rebuild(atlas) -> void:
	entries.clear()
	var village: Dictionary = atlas.village_world.state
	village_prefix = "village/%d/" % village.seed
	add_village(village)
	add_rural(atlas.rural_farms, Vector2(atlas.village_site.x, atlas.village_site.z))
	add_roads(atlas.roads, atlas.atmosphere_time + 10.)
	for note: Dictionary in atlas.journal.notes.values():
		if str(note.place).get_slice(" · ", 0) == "柳溪村":
			add_observation(note, "万物手记 · 第 %d 日目击" % (int(note.hour / 24.) + 1))
	if atlas.district != null and atlas.district.town_name == "柳溪村":
		add_observation(atlas.district.gate_tree_subject(), "柳溪村口实地观察")
		for animal: Dictionary in atlas.district.observed_animals(true):
			add_observation(animal, "柳溪村实地观察")

func add_entry(id: String, kind: String, title: String, place: String, source: String, lines: PackedStringArray, links := PackedStringArray()) -> void:
	entries[id] = {"id":id, "kind":kind, "title":title, "place":place, "source":source, "lines":lines, "links":links}

func add_village(state: Dictionary) -> void:
	var members := {}
	for home: String in state.households:
		members[home] = PackedStringArray()
	for id: String in state.order:
		var person: Dictionary = state.people[id]
		var resident_id := village_prefix + id
		if person.alive: members[person.home].append(resident_id)
		var links := PackedStringArray([household_id(person.home)])
		for parent: String in person.parents: links.append(village_prefix + parent)
		if not person.spouse.is_empty(): links.append(village_prefix + person.spouse)
		for garment: String in person.dressed.values(): links.append(garment_id(garment))
		var birth_record := "出生地：旧籍未载"
		for event: Dictionary in state.events:
			if event.kind == "birth" and not event.who.is_empty() and event.who[0] == id:
				birth_record = "出生记录：" + event.text
				break
		var place := "柳溪村 · " + str(state.places.get(person.place, "位置未载")) if person.alive else "柳溪村 · 故人录"
		var age := "年龄：%d 岁" % person.age_years if person.alive else "享年：%d 岁" % person.age_years
		var activity := "近况：" + str(person.activity) if person.alive else "已故：" + str(person.death_cause)
		var lines := PackedStringArray([age, "生计：" + str(person.job), activity, birth_record])
		if not person.biography.is_empty(): lines.append("最近履历：" + str(person.biography.back()))
		add_entry(resident_id, "人物", person.name, place, "柳溪村户籍", lines, links)
		entries[resident_id].resident = id
	for home: String in state.households:
		var family: Dictionary = state.households[home]
		var residence: String = state.places["home_" + home]
		var home_links := PackedStringArray([residence_id(home)])
		home_links.append_array(members[home])
		var head: String = state.people.get(family.head, {}).get("name", "空缺")
		add_entry(household_id(home), "家户", family.name, "柳溪村", "柳溪村户籍",
			PackedStringArray(["户主：" + head, "在册活人：%d" % members[home].size()]), home_links)
		add_entry(residence_id(home), "住宅", residence, "柳溪村", "柳溪村户籍 · 居所登记",
			PackedStringArray(["所住家户：" + str(family.name), "住户容量：%d" % family.capacity, "营建来源：未载"]),
			PackedStringArray([household_id(home)]))
	for id: String in state.wardrobe.items:
		var item: Dictionary = state.wardrobe.items[id]
		var links := PackedStringArray()
		var owner := "未载"
		var owner_id: String = item.owner
		if owner_id.begins_with("house:"):
			var home := owner_id.trim_prefix("house:")
			owner = state.households.get(home, {}).get("name", "未载")
			links.append(household_id(home))
		elif state.people.has(owner_id):
			owner = state.people[owner_id].name
			links.append(village_prefix + owner_id)
		var location: String = item.at
		var where: String = state.places.get(location, "去处未载")
		if location.begins_with("worn:"):
			var wearer := location.trim_prefix("worn:")
			where = str(state.people.get(wearer, {}).get("name", "穿着者未载")) + "身上"
			if wearer != owner_id: links.append(village_prefix + wearer)
		elif location.begins_with("home_"):
			links.append(residence_id(location.trim_prefix("home_")))
		var lines := PackedStringArray(["原编号：" + id, "物主：" + owner, "制作来源：未载"])
		var borrower: String = item.get("borrower", "")
		if state.people.has(borrower):
			lines.append("借用者：" + str(state.people[borrower].name))
			links.append(village_prefix + borrower)
		add_entry(garment_id(id), "衣物", item.kind, "柳溪村 · " + where, "衣箱登记", lines, links)
	for index: int in int(state.economy.plots):
		add_entry(village_prefix + "field/%d" % (index + 1), "田地", "柳溪粟田第 %d 畦" % (index + 1),
			"柳溪村 · 粟田", "柳溪耕作簿 · 畦数登记", PackedStringArray(["作物：粟", "持有人与逐畦收支：未载"]))

func add_rural(farms, village: Vector2) -> void:
	var origin := Land.project(village)
	for site: Dictionary in farms.sites.values():
		if origin.distance_to(Land.project(site.point)) > NEARBY_METRES: continue
		var book = site.book
		var place: String = site.place
		var location := "%s · %s" % [site.title, place]
		for index: int in book.house_count(place):
			var home: Dictionary = book.house_info(place, index)
			var home_id := village_prefix + str(home.id)
			var links := PackedStringArray()
			for person: Dictionary in home.members:
				var id := village_prefix + str(person.id)
				links.append(id)
				add_entry(id, "人物", person.name, location, "田庄户籍",
					PackedStringArray(["年龄：%d 岁" % person.age, "生计：" + str(person.role), "出生地：未载"]), PackedStringArray([home_id]))
			for plot: int in home.plot_indices: links.append(village_prefix + "%s/畦%d" % [place, plot + 1])
			add_entry(home_id, "家户", home.name, location, "田庄户籍",
				PackedStringArray(["在册成员：%d" % home.members.size(), "照料田畦：%d" % home.plot_indices.size()]), links)
		for index: int in book.plot_count(place):
			var field: Dictionary = book.plot_view(place, index)
			var house: Dictionary = book.house_info(place, field.household_index)
			add_entry(village_prefix + "%s/畦%d" % [place, index + 1], "田地", field.plot_name, location, "田庄逐畦账簿",
				PackedStringArray(["田况：%s · %s" % [field.crop, field.label], "登记家户：" + str(field.household_name), "登记农人：" + str(field.worker_name)]),
				PackedStringArray([village_prefix + str(house.id), village_prefix + str(field.worker_id)]))

func add_roads(roads, hour: float) -> void:
	for line in roads.services:
		if line.start != "柳溪村" and line.end != "柳溪村": continue
		for crew: Dictionary in roads.traffic_on(line.start, line.end, hour):
			var route := "%s → %s" % [crew.origin, crew.destination]
			var links := PackedStringArray([crew.person_id])
			if not str(crew.animal_id).is_empty(): links.append(crew.animal_id)
			var lines := PackedStringArray(["当前班次：" + str(crew.activity), "籍贯：" + str(crew.home), "当班：" + str(crew.driver)])
			if crew.units > 0:
				lines.append("装载：%s %d 份，载于此班车" % [crew.cargo, crew.units])
				lines.append("运单发货地：%s · 物主未载" % crew.shipment.origin)
			add_entry(crew.id, "驿路班次", "%s · %s" % [crew.driver, crew.kind], route, "驿路班次和运单", lines, links)
			add_entry(crew.person_id, "人物", crew.driver, route, "驿路班次名册",
				PackedStringArray(["籍贯：" + str(crew.home), "当值：" + str(crew.person_activity), "出生地：未载"]), PackedStringArray([crew.id]))
			if not str(crew.animal_id).is_empty():
				add_entry(crew.animal_id, "动物", crew.animal_name, route, "驿路役畜名册",
					PackedStringArray(["当值：" + str(crew.animal_activity), "出生和物主：未载"]), PackedStringArray([crew.id]))

func add_observation(note: Dictionary, source: String) -> void:
	if note.is_empty() or note.kind not in ["plant", "animal"]: return
	var kind := "植物" if note.kind == "plant" else "动物"
	var title: String = note.name if not str(note.name).is_empty() else "%s · %d 号" % [note.species, note.index + 1]
	add_entry(note.id, kind, title, note.place, source,
		PackedStringArray(["种属：" + str(note.species), "所见：" + str(note.activity), "出生或栽植来源：未载"]))

func household_id(home: String) -> String:
	return village_prefix + "household/" + home

func residence_id(home: String) -> String:
	return village_prefix + "place/home_" + home

func garment_id(id: String) -> String:
	return village_prefix + "clothing/" + id
