extends RefCounted

const Crop = preload("res://atlas/field_crop.gd")
const Geography = preload("res://atlas/map_geography.gd")
const Climate = preload("res://atlas/seasonal_climate.gd")
const STAGES := {"fallow":"待耕", "sown":"已播种", "growing":"长苗", "heading":"抽穗灌浆", "ripe":"谷熟待收", "stubble":"收后留茬"}
const SOW_SEED := 6
const Households = preload("res://atlas/farm_households.gd")
const RATIONS_PER_GRAIN := 8
const RIPE_HEAT := 1100.0
var registers := {}
var ledgers := {}
var sites := {}
var fields := {}

static func crop_at(lon: float, lat: float, altitude: float) -> String:
	return "稻" if lat <= 33.15 and lon >= 97. and altitude < 1250. else "粟"

func setup(cities: Array, stations: Dictionary, village_name: String, world_seed := 190, plot_counts: Array = []) -> void:
	sites.clear()
	registers.clear()
	ledgers.clear()
	fields.clear()
	for city: Array in cities:
		var place: String = city[0]
		var station: Dictionary = stations[place]
		var lat := float(city[2])
		var alt := float(station.altitude)
		var crop := crop_at(city[1], lat, alt)
		var zone := Climate.zone(lat, alt)
		sites[place] = {"crop":crop, "double":crop == "稻" and zone == "warm",
			"field_address":station.get("field_address","南郊田庄"), "longitude":float(city[1]), "zone":zone, "point":station.position, "waterside":station.get("waterside",false)}
		if place == village_name: continue
		var reg := Households.register(place,city[3],world_seed,plot_counts)
		registers[place] = reg
		ledgers[place] = _new_town(reg,true)
		# Older callers inspect the first field directly. Its 'store' is the
		# cumulative grain sent to stores after reserving seed (a delivery receipt).
		fields[place] = ledgers[place].plots[0]

func _new_town(register: Dictionary, opening_stocks: bool) -> Dictionary:
	var town := {"plots":[],"pantries":[],"public":0,"opening_public":0,"crop_dues":0,
		"imported":0,"exported":0,"relief":0,"seed_issued":0,"prior_receipts":0,"last_hour":-1}
	for home: Dictionary in register.homes:
		var grain: int = home.opening_grain if opening_stocks else 0
		town.pantries.append({"grain":grain,"opening":grain,"crop_income":0,"relief":0,
			"milled":0,"rations":0,"consumed":0,"shortage":0})
		if opening_stocks: town.opening_public += home.opening_public
	town.public = town.opening_public
	for index in register.owners.size():
		town.plots.append({"stage":"fallow","seed":12 if opening_stocks else 0,"store":0,
			"harvested":0,"water":0.45,"health":1.0,"days":0,"heat":0.0,"ripe":0,
			"last_sow":-1,"last_water":-1,"reaped":-1,"sow_season":-1,"channel":0.65,
			"last_work":"种谷已备，等候播期。" if opening_stocks else "新入田簿，等候分种。"})
	return town

func plot_count(place: String) -> int:
	return ledgers[place].plots.size() if ledgers.has(place) else 0

func house_count(place: String) -> int:
	return registers[place].homes.size() if registers.has(place) else 0

func house_info(place: String, index: int) -> Dictionary:
	var house: Dictionary = registers[place].homes[index].duplicate()
	house.merge(ledgers[place].pantries[index])
	return house

func public_grain(place: String) -> int:
	return ledgers[place].public if ledgers.has(place) else 0

func withdraw_grain(place: String, amount: int) -> int:
	if not ledgers.has(place) or amount <= 0: return 0
	var town: Dictionary = ledgers[place]
	var drawn := mini(town.public,amount)
	town.public -= drawn
	town.exported += drawn
	return drawn

func deposit_grain(place: String, amount: int) -> void:
	if amount > 0 and ledgers.has(place):
		ledgers[place].public += amount
		ledgers[place].imported += amount

func view(place: String, plot_index := 0) -> Dictionary:
	return plot_view(place,plot_index)

func plot_view(place: String, plot_index: int) -> Dictionary:
	var town: Dictionary = ledgers[place]
	var f: Dictionary = town.plots[plot_index].duplicate()
	var reg: Dictionary = registers[place]
	var owner: int = reg.owners[plot_index]
	var house := house_info(place,owner)
	var worker: Dictionary = reg.workers[plot_index]
	f.plot_index = plot_index
	f.ripe_heat = RIPE_HEAT
	f.household_index = owner
	f.household_name = house.name
	f.plot_name = "%s第%d畦" % [house.name,house.plot_indices.find(plot_index)+1]
	f.worker_name = worker.name
	f.worker_id = worker.id
	f.members = house.members
	f.house_count = house_count(place)
	f.house_grain = house.grain
	f.public_grain = town.public
	f.house_consumed = house.consumed
	f.house_shortage = house.shortage
	f.house_rations = house.rations
	f.public_imported = town.imported
	f.public_exported = town.exported
	f.store = town.public
	f.crop = sites[place].crop
	f.label = STAGES[f.stage]
	if f.get("weeds",0.) >= .24: f.weeding_due = true
	f.plots = town.plots.size()
	f.planted = 0
	for plot: Dictionary in town.plots:
		if plot.stage not in ["fallow","stubble"]: f.planted += 1
	return f

func worker_plot(place: String, worker_id: String, absolute_hour: float) -> int:
	var local := Geography.local_hour(absolute_hour,sites[place].longitude)
	return _assignment(place,worker_id,floori(absolute_hour/24.),local)

func _assignment(place: String, id: String, day: int, hour: float) -> int:
	var indices: Array = registers[place].assignments.get(id,[])
	if indices.is_empty(): return -1
	# The cultivator alternates between their assigned strips after the midday meal.
	return indices[posmod(day+(1 if hour>=13. else 0),indices.size())]

func scheduled_plot(place: String, plot_index: int, day: int, local_hour: float) -> bool:
	var worker: Dictionary = registers[place].workers[plot_index]
	return _assignment(place,worker.id,day,local_hour) == plot_index

func task(place: String, season: int, day: int, season_day: int, weather: Dictionary, plot_index := 0) -> String:
	var f: Dictionary = ledgers[place].plots[plot_index]
	var site: Dictionary = sites[place]
	if f.stage == "ripe": return "收割入仓"
	if f.stage in ["fallow","stubble"]:
		var missed_spring: bool = f.last_sow < 0 or day - f.last_sow > 180
		var catch_up := season == 1 and season_day < 25 and missed_spring
		var late: bool = site.double and season == 1 and season_day < 75 and (f.sow_season != 1 or missed_spring)
		if (season == 0 or catch_up or late) and f.seed >= SOW_SEED and day != f.reaped and (f.last_sow < 0 or day - f.last_sow >= 65):
			if weather.temp >= (12. if site.crop == "稻" else 7.): return "播下种谷"
	elif f.water < (0.72 if site.crop == "稻" else 0.42) and f.channel >= 0.12 and f.last_water != day and weather.temp > 2.:
		return "开沟引水"
	if f.stage in ["growing","heading"] and float(f.get("weeds",0.)) >= .24:
		return "沿垄除草"
	return ""

func work(place: String, season: int, day: int, season_day: int, weather: Dictionary, plot_index := 0) -> String:
	var f: Dictionary = ledgers[place].plots[plot_index]
	var action := task(place, season, day, season_day, weather,plot_index)
	match action:
		"播下种谷":
			f.seed -= SOW_SEED
			f.stage = "sown"
			f.last_sow = day
			f.sow_season = season
			f.weeds = 0.
			f.heat = 0.
			f.days = 0
			f.health = 1.
			f.last_work = "从种仓取 %d 份%s种，整田下种。" % [SOW_SEED, sites[place].crop]
		"开沟引水":
			var drawn := minf(.30, minf(f.channel, 1.-f.water))
			f.channel -= drawn
			f.water += drawn
			f.last_water = day
			f.last_work = "疏通田沟，引水入畦。"
		"沿垄除草":
			f.weeds = 0.
			f.last_work = "锄净田垄杂草，给苗根松土。"
		"收割入仓":
			var grain := int(f.ripe)
			var kept := mini(SOW_SEED, grain)
			f.seed += kept
			f.store += grain - kept
			f.harvested += grain
			var public_share := floori((grain-kept)*.20)
			var pantry: Dictionary = ledgers[place].pantries[registers[place].owners[plot_index]]
			pantry.grain += grain-kept-public_share
			pantry.crop_income += grain-kept-public_share
			ledgers[place].public += public_share
			ledgers[place].crop_dues += public_share
			f.ripe = 0
			f.stage = "stubble"
			f.reaped = day
			f.last_work = "割穗、脱粒、晒谷，共得 %d 份，留种 %d 份，家仓收 %d 份，公仓收 %d 份。" % [grain, kept, grain-kept-public_share,public_share]
	return action

func shift(place: String, hour: float, season: int, weather: Dictionary, plot_index := 0) -> String:
	return Crop.field_phase(hour, season, ledgers[place].plots[plot_index].stage, weather)

func work_shift(place: String, hour: float, day: int, season: int, season_day: int, weather: Dictionary, plot_index := 0) -> String:
	if not scheduled_plot(place,plot_index,day,hour) or shift(place,hour,season,weather,plot_index) != "field": return ""
	var action := work(place, season, day, season_day, weather,plot_index)
	if not action.is_empty():
		var field: Dictionary = ledgers[place].plots[plot_index]
		var register: Dictionary = registers[place]
		var home: Dictionary = register.homes[register.owners[plot_index]]
		var local_plot: int = home.plot_indices.find(plot_index)+1
		field.last_work = "第%d日 %02d时，%s农户%s在第%d畦%s" % [day+1, floori(hour),sites[place].field_address,register.workers[plot_index].name,local_plot,field.last_work]
	return action

# Each station samples its own clock. Crop growth and human work are separate
# events so dawn can leave ripe ears standing until a farmer can go out.
func advance_hour(absolute_hour: int, day: int, season: int, season_day: int, climate, hazards) -> void:
	var affected := {}
	for event: Dictionary in hazards.active():
		if event.kind in ["pests","locust","drought","flood","snowstorm"]:
			affected[event.place] = true
	for place: String in fields:
		var town: Dictionary = ledgers[place]
		if absolute_hour <= town.last_hour: continue
		town.last_hour = absolute_hour
		var site: Dictionary = sites[place]
		var hour := floori(Geography.local_hour(absolute_hour, site.longitude))
		if hour == 18:
			_feed(place)
		var w: Dictionary = climate.sample_at(site.point.x, site.point.y)
		var base_temperature := 7. if site.crop == "稻" else 4.
		var heat_per_hour := maxf(0.,float(w.temp)-base_temperature)/24.
		for plot: Dictionary in town.plots:
			if plot.stage in ["sown","growing","heading"]:
				plot.heat += heat_per_hour * clampf(.55+float(plot.water),.55,1.)
		if hour not in [5,9,15]: continue
		for index in town.plots.size():
			if hour == 5:
				grow(place,season,w,affected.has(place),index,false)
				var plot: Dictionary = town.plots[index]
				if season in [0,1] and plot.stage in ["stubble","fallow"] and plot.seed<SOW_SEED:
					var seed_aid := mini(town.public,SOW_SEED-int(plot.seed))
					plot.seed += seed_aid
					town.public -= seed_aid
					town.seed_issued += seed_aid
			else:
				work_shift(place,hour,day,season,season_day,w,index)

func _feed(place: String) -> void:
	var town: Dictionary = ledgers[place]
	for i in town.pantries.size():
		var pantry: Dictionary = town.pantries[i]
		var mouths: int = registers[place].homes[i].members.size()
		if pantry.rations<mouths:
			var grain_needed := ceili((mouths-int(pantry.rations))/float(RATIONS_PER_GRAIN))
			var aid := mini(town.public,maxi(0,grain_needed-int(pantry.grain)))
			pantry.relief += aid
			town.relief += aid
			town.public -= aid
			pantry.grain += aid
			var milled := mini(grain_needed,pantry.grain)
			pantry.grain -= milled
			pantry.milled += milled
			pantry.rations += milled*RATIONS_PER_GRAIN
		var eaten := mini(pantry.rations,mouths)
		pantry.rations -= eaten
		pantry.consumed += eaten
		pantry.shortage += mouths-eaten

func grow(place: String, season: int, w: Dictionary, damaged: bool, plot_index := 0, sample_whole_day := true) -> void:
	var f: Dictionary = ledgers[place].plots[plot_index]
	var site: Dictionary = sites[place]
	var growing: bool = f.stage in ["sown","growing","heading"]
	var uptake := .035 if growing and site.crop == "稻" else (.016 if growing else 0.)
	var recharge: float = w.precip*.22 + maxf(0.,w.wetness-.45)*.12
	if site.waterside: recharge += w.wetness*.04
	f.channel = clampf(f.channel + recharge, 0., 1.)
	f.water = clampf(.88*f.water + .12*w.wetness + .12*w.precip - maxf(0.,w.temp)*.0023 - uptake, 0., 1.)
	if f.stage in ["fallow","stubble","ripe"]: return
	if season == 3 and w.temp <= 0.0:
		f.stage = "fallow"
		f.last_work = "霜冻伤苗，这一茬没有收成。"
		return
	f.days += 1
	f.weeds = minf(1., float(f.get("weeds",0.)) + .017 + .011*f.water)
	if f.weeds > .42: f.health = maxf(.12, f.health-.003)
	if damaged: f.health = maxf(.12, f.health - .006)
	if f.water < .12: f.health = maxf(.12, f.health - .012)
	var rice: bool = site.crop == "稻"

	# Standalone daily updates use their supplied temperature for the whole day.
	# The world clock has already accumulated the actual 24 hourly readings.
	if sample_whole_day:
		f.heat += maxf(0., w.temp - (7. if rice else 4.)) * clampf(.55 + f.water, .55, 1.)
	if f.heat >= 830.: f.stage = "heading"
	elif f.days >= 5 and f.heat >= 14.: f.stage = "growing"
	var harvest_time := season == 2
	if site.double:
		harvest_time = season in [1,2] if f.sow_season == 0 else season in [2,3]
	if harvest_time and f.days >= 65 and f.heat >= RIPE_HEAT:
		f.stage = "ripe"
		f.ripe = maxi(1, roundi((150. if rice else 120.) * f.health))
		f.last_work = "谷穗已熟，可以开镰。"

func snapshot() -> Dictionary:
	return {"format":1,"towns":ledgers.duplicate(true)}

func _balances(row: Variant, keys: Array) -> bool:
	if not row is Dictionary: return false
	for key in keys:
		if not row.get(key) is int or row[key]<0: return false
	return true

func _valid_plot(f: Variant, day: int) -> bool:
	if not f is Dictionary or not STAGES.has(f.get("stage")) or not f.get("last_work") is String: return false
	if not _balances(f,["seed","store","harvested","days","ripe"]): return false
	for key in ["last_sow","last_water","reaped"]:
		if not f.get(key) is int or f[key]<-1 or f[key]>day: return false
	if f.days > day+1 or f.get("sow_season") not in [-1,0,1]: return false
	for key in ["water","channel","health","heat"]:
		if not f.get(key) is float or not is_finite(f[key]) or f[key]<0.: return false
	if f.has("weeds") and (not f.weeds is float or not is_finite(f.weeds) or f.weeds<0. or f.weeds>1.): return false
	return f.water<=1. and f.channel<=1. and f.health<=1. and f.store<=f.harvested and (f.stage=="ripe")== (f.ripe>0)

func _valid_town(place: String, town: Variant, day: int) -> bool:
	if not _balances(town,["public","opening_public","crop_dues","imported","exported","relief","seed_issued","prior_receipts"]): return false
	if not town.get("plots") is Array or town.plots.size()!=plot_count(place): return false
	if not town.get("pantries") is Array or town.pantries.size()!=house_count(place): return false
	if not town.get("last_hour") is int or town.last_hour < -1 or town.last_hour >= (day+1)*24: return false
	if town.public!=town.opening_public+town.crop_dues+town.imported-town.exported-town.relief-town.seed_issued: return false
	var delivered := 0
	for plot in town.plots:
		if not _valid_plot(plot,day): return false
		delivered += plot.store
	var relief_total := 0
	var home_income := 0
	for pantry in town.pantries:
		if not _balances(pantry,["grain","opening","crop_income","relief","milled","rations","consumed","shortage"]): return false
		if pantry.grain!=pantry.opening+pantry.crop_income+pantry.relief-pantry.milled: return false
		if pantry.rations!=pantry.milled*RATIONS_PER_GRAIN-pantry.consumed: return false
		relief_total += pantry.relief
		home_income += pantry.crop_income
	return relief_total==town.relief and delivered==town.crop_dues+home_income+town.prior_receipts

func restore(data: Variant, day: int) -> bool:
	if not data is Dictionary: return false
	var replacement := {}
	if data.get("format") is int:
		if data.format!=1 or not data.get("towns") is Dictionary or data.towns.size()!=ledgers.size(): return false
		for place: String in ledgers:
			if not _valid_town(place,data.towns.get(place),day): return false
		replacement = data.towns.duplicate(true)
	else:
		if data.size()!=ledgers.size(): return false
		for place: String in ledgers:
			if not _valid_plot(data.get(place),day): return false
		# A v5 ledger held only one field and one common granary. Transfer its
		# contents once. Additional fields start empty and can draw public seed.
		for place: String in ledgers:
			var town := _new_town(registers[place],false)
			town.public = data[place].store
			town.opening_public = town.public
			town.prior_receipts = town.public
			town.plots[0] = data[place].duplicate(true)
			replacement[place] = town
	ledgers = replacement
	for place: String in ledgers: fields[place] = ledgers[place].plots[0]
	return true
