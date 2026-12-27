extends RefCounted
## Only a sighting and the lines the player actually examined go into the travel save.
## Village state and scene nodes are sources, never part of a notebook entry.
const Population = preload("res://atlas/herbivore_population.gd")
const Cervids=preload("res://atlas/country_cervids.gd")
const RangeLife = preload("res://atlas/woodland_range.gd")
const WildlifeHistory = preload("res://atlas/wildlife_history.gd")
const Fauna = preload("res://atlas/fauna_stories.gd")
const OtherLife = preload("res://atlas/other_life_stories.gd")
const ROLES := ["deer", "willow", "farmer"]
const SOURCE_FACES := {"deer":4, "willow":0, "farmer":1}
const SOURCES := {
	"deer": ["去村外循鹿", "田埂 · 蹄印摹图", "沿着这只鹿走的缺口找过去，正好能对上旧簿里画的田埂。图上两瓣蹄印朝着东畦，其中一瓣只剩半边，另一半叫一道车辙压去了。画里分得出鹿与车的先后，数不出鹿吃了几穗。"],
	"willow": ["去村口看柳", "门柳 · 两道绳痕", "门柳朝路的一侧有两道旧勒痕。旧簿边上也画过这道树杈，旁记八个小字：“东畦陷毂，系此曳车。”画树的人记了系绳的位置，没记车上装的什么。"],
	"farmer": ["翻何昭的家录", "何家 · 一把青穗", "何昭留下过一句话：“那年车陷了，爹叫我把两行青粟贴根割了，铺在轮子底下。车过去，苗儿捡着半把穗，问我还能不能蒸。”他只肯认自己割的那两行。"]
}
const VERDICTS := [
	["暂留空栏", "在“鹿耗”旁点了一点朱砂，提醒下一个翻账的人，这笔损耗还有疑处。"],
	["照录鹿迹，数目存疑", "把蹄印另抄进田边见闻。损耗栏空着。有人若再说鹿群踏坏了两行粟，翻到这里，还得交代那道盖过蹄印的车辙。"],
	["另记两行青粟垫车", "把两行青粟记到了救车项下。蹄印仍留在原页。何家那半把没熟的穗，也第一次在这本账里有了去处。"]
]
var notes := {}
var animal_histories := {}
var deer_populations := {}
var zebra_population := {}
var zebra_encounter := {}
var meadow_birds := {}
# Liuxi keeps its legacy slot. Other settlements own independent flocks.
var regional_flocks:={}

func flock_for(town:String)->Dictionary:
	if town=="柳溪村":return meadow_birds
	if not regional_flocks.has(town):regional_flocks[town]={}
	return regional_flocks[town]

var poultry_yard := {}
var verdict := -1
var previous_verdict := -1

func encounter(subject: Dictionary, hour: int) -> Dictionary:
	var card: Dictionary = Fauna.profile(subject) if subject.kind == "animal" else OtherLife.profile(subject)
	var id: String = subject.id
	if not notes.has(id):
		notes[id] = {"seen": {}, "choice": -1, "visits": []}
	var entry: Dictionary = notes[id]
	# A player may already have annotated the older, shared occupation or herd tale.
	if card.get("local_story",false) and entry.has("title") and entry.title != card.title:
		var old := PackedStringArray([entry.title,entry.lead])
		for i in entry.labels.size():
			if entry.seen.has(i): old.append("%s　%s" % [entry.labels[i],entry.seen[i].text])
		if entry.choice >= 0:
			old.append("%s　%s" % [entry.readings[entry.choice].label,entry.readings[entry.choice].text])
		entry.old_page = "\n".join(old)
		var evidence_face: int = SOURCE_FACES.get(entry.role,-1)
		var clippings := {}
		if entry.seen.has(evidence_face):
			clippings[evidence_face] = entry.seen[evidence_face]
		entry.seen = clippings
		entry.choice = -1
	if subject.has("life_events"):
		entry.life_events = subject.life_events.duplicate(true)
	for key in ["kind","species","index","place","activity","name","id"]:
		entry[key] = subject.get(key, "" if key != "index" else 0)
	entry["role"] = subject.get("story_role","")
	entry["title"] = card.title
	entry["lead"] = card.lead
	entry["labels"] = []
	for lens in card.lenses:
		entry.labels.append(lens.label)
	entry["readings"] = card.readings.duplicate(true)
	entry["hour"] = hour
	var visit := {"hour":hour, "activity":entry.activity, "place":entry.place}
	var visits: Array = entry.visits
	if visits.is_empty() or visits.back() != visit:
		visits.append(visit)
		# Keep the first meeting and the three most recent sightings.
		if visits.size() > 4: visits.remove_at(1)
	return card

func examine(id: String, face: int, card: Dictionary) -> void:
	var note: Dictionary = notes[id]
	note.seen[face] = {"text":card.lenses[face].text, "hour":note.hour}

func record_choice(id: String, value: int) -> void:
	var note: Dictionary = notes[id]
	if note.seen.size() >= 2 and value >= 0 and value < note.readings.size():
		note.choice = value

func visit_market(id: String, card: Dictionary) -> void:
	var market: Dictionary = card.get("market",{})
	if market.get("id","") != id or not market.get("open",false) or not notes.has(id): return
	var note: Dictionary = notes[id]
	if not note.has("market_visit"):
		note.market_visit = {"due":int(market.day)+1,"reply":"","hour":-1}
	elif market.day >= note.market_visit.due and note.market_visit.reply.is_empty():
		note.market_visit.reply = market.reply
		note.market_visit.hour = note.hour

func source_note(role: String) -> Dictionary:
	for note: Dictionary in notes.values():
		if note.role == role and note.seen.has(SOURCE_FACES[role]):
			return note
	return {}

func can_rule(value: int) -> bool:
	match value:
		0: return true
		1: return not source_note("deer").is_empty()
		2:
			for role in ROLES:
				if source_note(role).is_empty(): return false
			return true
	return false

func rule(value: int) -> void:
	if value != verdict and can_rule(value):
		previous_verdict = verdict
		verdict = value

func snapshot() -> Dictionary:
	return {"notes":notes, "verdict":verdict, "previous":previous_verdict, "animal_histories":animal_histories,
		"deer_populations":deer_populations, "zebra_population":zebra_population, "zebra_encounter":zebra_encounter,
		"meadow_birds":meadow_birds, "regional_flocks":regional_flocks, "poultry_yard":poultry_yard}

func herd_for(town: String, world_seed: int, day: int) -> Dictionary:
	if town.is_empty():
		if zebra_population.is_empty(): zebra_population = Population.create("zebra",world_seed,day)
		Population.advance(zebra_population,day)
		return zebra_population
	if not deer_populations.has(town):
		var old_record: Dictionary = animal_histories.get(town,{})
		# Unvisited forests have their own history from campaign day zero.
		# Simulate it lazily, without keeping thirty live scenes on the map.
		var start := 0 if old_record.is_empty() else day
		var pop := Population.create("deer",hash([world_seed,town]),start)
		# Earlier travel saves recorded kills and positions but no demographic register.
		for id: int in old_record.get("fallen",{}):
			Population.kill(pop,id,day,"被狼捕食")
		deer_populations[town] = pop
	advance_town(town,day,false,-1)
	return deer_populations[town]

func advance_town(town: String, day: int, live_hunt: bool, season: int) -> void:
	var pop: Dictionary = deer_populations[town]
	RangeLife.attach(pop,town)
	Population.advance(pop,day,live_hunt,season,remember_hunt.bind(town))

func remember_hunt(deer: Dictionary, town: String) -> void:
	# Scene feeding resumes from this meal even if the player was travelling.
	var history := WildlifeHistory.new()
	history.entries = town_history(town)
	history.hour = deer.died*24
	history.entries.pack = {"hour":history.hour,"prey":-1,"meat":0.,
		"fullness":Population.deer_meal(deer_populations[town],deer,Cervids.settlement(town))}
	history.record("鹿",deer.id,"林缘的狼赶上了这只鹿，鹿群散入林间。")
	for i in 2:
		history.record("狼",i,"在林缘捕到%s，狼群分食了猎物。" % history.deer_name(deer.id))

func advance_herds(day: int, live_town := "", season := -1) -> void:
	for town: String in deer_populations: advance_town(town,day,town==live_town,season)
	if not zebra_population.is_empty(): Population.advance(zebra_population,day)

# The scene writes into its town's register even before an animal has a notebook page.
func town_history(town: String) -> Dictionary:
	if not animal_histories.has(town): animal_histories[town] = {}
	return animal_histories[town]

static func valid_events(events: Variant, latest: int) -> bool:
	if not events is Array or events.size() > 8: return false
	var last := -1
	for event in events:
		if not event is Dictionary or not event.get("text") is String or event.text.is_empty(): return false
		if not event.get("hour") is int or event.hour < 0 or event.hour < last or event.hour > latest: return false
		last = event.hour
	return true

static func valid_histories(histories: Variant, latest: int, populations := {}) -> bool:
	if not histories is Dictionary: return false
	for town in histories:
		if not town is String or town.is_empty() or not histories[town] is Dictionary: return false
		var residents: Dictionary = histories[town]
		var deer_count: int = populations[town].animals.size() if populations.has(town) else 5
		for key in residents:
			if key == "pack":
				var pack = residents[key]
				if not pack is Dictionary or not pack.get("hour") is int or pack.hour < 0 or pack.hour > latest: return false
				if pack.has("provided_day"):
					if not pack.provided_day is int or pack.provided_day<0 or pack.provided_day>floori(pack.hour/24.):return false
					var territory:Dictionary=populations.get(town,{}).get("range_state",{})
					if pack.provided_day>territory.get("last_hunt",-1):return false
				if not pack.get("prey") is int or pack.prey < -1 or pack.prey >= deer_count: return false
				if pack.prey >= 0 and (not residents.get("fallen") is Dictionary or not residents.fallen.has(pack.prey)): return false
				for field in ["meat","fullness"]:
					var amount = pack.get(field)
					if not amount is float or not is_finite(amount) or amount < 0. or amount > 1.: return false
				continue
			if key == "fallen":
				if not residents[key] is Dictionary: return false
				for index in residents[key]:
					var point = residents[key][index]
					if not index is int or index < 0 or index >= deer_count or not point is Vector3 or not point.is_finite(): return false
					if populations.has(town) and populations[town].animals[index].alive: return false
				continue
			if not key is String: return false
			var parts: PackedStringArray = key.split("/")
			if parts.size() != 2 or not parts[1].is_valid_int(): return false
			var count: int = {"鹿":deer_count,"狼":2,"草甸鸟":12}.get(parts[0],0)
			var index := parts[1].to_int()
			if index < 0 or index >= count or str(index) != parts[1]: return false
			if not valid_events(residents[key],latest): return false
	return true

func restore(data: Dictionary, latest: int = 9223372036854775807) -> bool:
	if not data.get("notes") is Dictionary: return false
	var populations: Variant = data.get("deer_populations",{})
	var savanna: Variant = data.get("zebra_population",{})
	var encounter: Variant = data.get("zebra_encounter",{})
	var meadow: Variant = data.get("meadow_birds",{})
	var regions:Variant=data.get("regional_flocks",{})
	if not regions is Dictionary:return false
	var allowed:={}
	for city in preload("res://atlas/settlement_catalog.gd").CITIES:
		if city[0]!="柳溪村":allowed[city[0]]=true
	for region in regions:
		if not region is String or not allowed.has(region):return false
		if not preload("res://atlas/meadow_raptors.gd").valid_state(regions[region],latest):return false
	var yard: Variant = data.get("poultry_yard",{})
	if not meadow is Dictionary or not yard is Dictionary: return false
	if not meadow.is_empty() and not preload("res://atlas/meadow_raptors.gd").valid_state(meadow,latest): return false
	if not yard.is_empty() and not preload("res://atlas/village_poultry.gd").valid_state(yard,latest): return false
	if not populations is Dictionary or not savanna is Dictionary or not encounter is Dictionary: return false
	var day := floori(latest/24.)
	for town in populations:
		if not town is String or town.is_empty(): return false
		var pop: Variant = populations[town]
		if not Population.valid(pop) or pop.kind!="deer" or pop.day>day: return false
		if pop.has("range_state") and pop.range_state.habitat!=RangeLife.habitat(town): return false
	if not savanna.is_empty():
		if not Population.valid(savanna) or savanna.kind!="zebra" or savanna.day>day: return false
	if not encounter.is_empty():
		if savanna.is_empty() or not preload("res://atlas/amboseli_watch.gd").valid_encounter(encounter,savanna): return false
	if not valid_histories(data.get("animal_histories",{}),latest,populations): return false
	for id in data.notes:
		if not id is String or id.is_empty() or not data.notes[id] is Dictionary: return false
		var note: Dictionary = data.notes[id]
		if note.get("id") != id or note.get("kind") not in ["person","animal","plant"]: return false
		for key in ["place","name","activity","species","title","lead","role"]:
			if not note.get(key) is String: return false
		if note.role != "" and note.role not in ROLES: return false
		if not note.get("index") is int or not note.get("hour") is int or note.hour < 0: return false
		if note.has("life_events") and not valid_events(note.life_events,note.hour): return false
		if note.has("old_page") and not note.old_page is String: return false
		if note.has("market_visit"):
			var visit = note.market_visit
			if note.species != "摊主" or not visit is Dictionary or not visit.get("due") is int or visit.due < 1: return false
			if not visit.get("reply") is String or not visit.get("hour") is int: return false
			if visit.reply.is_empty() and visit.hour != -1: return false
			if not visit.reply.is_empty() and (visit.hour < 0 or visit.hour > note.hour): return false
		if not note.get("visits") is Array or note.visits.is_empty() or note.visits.size() > 4: return false
		var previous_hour := -1
		for visit in note.visits:
			if not visit is Dictionary or not visit.get("hour") is int or visit.hour < previous_hour or visit.hour > note.hour: return false
			if not visit.get("place") is String or not visit.get("activity") is String: return false
			previous_hour = visit.hour
		if not note.get("labels") is Array or note.labels.size() != 5: return false
		for label in note.labels:
			if not label is String: return false
		if not note.get("seen") is Dictionary or not note.get("readings") is Array or note.readings.size() < 2: return false
		for face in note.seen:
			if not face is int or face < 0 or face >= 5: return false
			var sighting = note.seen[face]
			if not sighting is Dictionary or not sighting.get("text") is String or not sighting.get("hour") is int: return false
			if sighting.hour < 0 or sighting.hour > note.hour: return false
		for reading in note.readings:
			if not reading is Dictionary or not reading.get("label") is String or not reading.get("text") is String: return false
		if not note.get("choice") is int or note.choice < -1 or note.choice >= note.readings.size(): return false
		if note.choice >= 0 and note.seen.size() < 2: return false
	for key in ["verdict","previous"]:
		if not data.get(key) is int or data[key] < -1 or data[key] >= VERDICTS.size(): return false
	var candidate = get_script().new()
	candidate.notes = data.notes
	for choice in [data.verdict,data.previous]:
		if choice >= 0 and not candidate.can_rule(choice): return false
	notes = data.notes.duplicate(true)
	animal_histories = data.get("animal_histories",{}).duplicate(true)
	deer_populations = populations.duplicate(true)
	zebra_population = savanna.duplicate(true)
	zebra_encounter = encounter.duplicate(true)
	meadow_birds = meadow.duplicate(true)
	regional_flocks=regions.duplicate(true)
	poultry_yard = yard.duplicate(true)
	verdict = data.verdict
	previous_verdict = data.previous
	return true
