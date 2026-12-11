extends RefCounted
## 柳溪的一畦在一个农年里只长一茬粟。口粮、种粮和未脱粒的穗分仓计数。
const SEED_PER_PLOT := 24
const STANDS_PER_PLOT := 100
const RIPE_HEAT := 1050.
const STAGE_NAMES := {"fallow":"待播","sown":"已播种","growing":"青苗","heading":"抽穗灌浆","ripe":"熟穗待割","stubble":"收后留茬"}

static func season(world: Dictionary) -> int:
	return int(world.get("season", posmod(floori(int(world.hour) / (24.0 * 90.0)), 4)))

static func setup(e: Dictionary) -> void:
	if e.has("farm"):
		# Old ledgers recorded the latest field job, but not how each year's crop ended.
		if not e.farm.has("cut_this_crop"):
			e.farm.cut_this_crop = not e.farm.beds.is_empty() and "割穗脱粒" in e.farm.last_work
		return
	e.green_stand = 0
	e.farm = {"beds":[], "cut_this_crop":false, "temp_sum":0.0, "temp_hours":0, "seed":0, "irrigated_day":-100, "water":0.0, "last_season":-1,
		"last_dawn":-1, "harvested":0, "to_homes":0, "to_public":0, "to_seed":0,
		"last_work":"", "winter_loss":0}

static func water(world: Dictionary) -> float:
	var day := floori(world.hour / 24.0)
	var irrigation := clampf(1. - (day - int(world.economy.farm.irrigated_day)) / 6., 0., 1.)
	return clampf(float(world.get("soil_water", .5)) + .45 * irrigation, 0., 1.)

static func can_tend(world: Dictionary) -> bool:
	var hour := posmod(int(world.hour),24)
	if hour < 7 or hour == 12 or hour >= 17: return false
	if bool(world.get("field_shelter",false)): return false
	return season(world) != 3 or world.economy.field_grain > 0

# Available jobs are checked at the action boundary by Daily, including the worker's shift.
static func job(world: Dictionary) -> String:
	var e: Dictionary = world.economy
	var f: Dictionary = e.farm
	if e.field_grain > 0: return "harvest"
	match season(world):
		0:
			if f.beds.size() < e.plots and f.seed + e.grain >= SEED_PER_PLOT: return "sow"
		1:
			if e.green_stand > 0 and water(world) < .60 and floori(world.hour / 24.0) - f.irrigated_day >= 3 and e.well_water >= 2 * f.beds.size():
				return "irrigate"
	if season(world) != 3 and _weedy_bed(f) >= 0: return "weed"
	return ""

static func _weedy_bed(f: Dictionary) -> int:
	for i in f.beds.size():
		var bed: Dictionary = f.beds[i]
		if not bed.done and int(bed.days)-int(bed.get("last_weed",0)) >= 10:
			return i
	return -1

static func work(world: Dictionary, action: String, worker: Dictionary = {}) -> String:
	if action.is_empty() or job(world) != action: return ""
	var e: Dictionary = world.economy
	var f: Dictionary = e.farm
	var day := floori(world.hour / 24.0)
	var detail := ""
	var bed_index := 0
	match action:
		"sow":
			bed_index = f.beds.size()
			if f.beds.is_empty(): f.cut_this_crop = false
			var from_seed := mini(f.seed, SEED_PER_PLOT)
			f.seed -= from_seed
			e.grain -= SEED_PER_PLOT - from_seed
			f.beds.append({"days":0, "heat":0., "moisture":0., "done":false})
			e.green_stand += STANDS_PER_PLOT
			detail = "播下一畦粟，取种仓 %d 份、公仓 %d 份作种" % [from_seed, SEED_PER_PLOT - from_seed]
		"irrigate":
			var drawn: int = 2 * f.beds.size()
			e.well_water -= drawn
			f.irrigated_day = day
			detail = "从井中汲水 %d 份，沿沟灌入 %d 畦粟田" % [drawn, f.beds.size()]
		"weed":
			bed_index = _weedy_bed(f)
			f.beds[bed_index].last_weed = int(f.beds[bed_index].days)
			detail = "锄净第 %d 畦的杂草，给粟苗松土" % (bed_index+1)
		"harvest":
			# Prior saves may contain ripe bundles without a planted cohort.
			var cut := mini(80 if not f.beds.is_empty() else 5, int(e.field_grain))
			e.field_grain -= cut
			var seed := mini(cut, maxi(0, int(e.plots) * SEED_PER_PLOT - int(f.seed))) if not f.beds.is_empty() else 0
			f.seed += seed
			var for_households := floori((cut - seed) * .80) if not f.beds.is_empty() else 0
			var sent := _distribute(world, for_households)
			var public_grain := cut - seed - sent
			e.grain += public_grain
			f.cut_this_crop = true
			f.harvested += cut
			f.to_homes += sent
			f.to_public += public_grain
			f.to_seed += seed
			detail = "割穗脱粒 %d 份，留种 %d 份，分给各户 %d 份，收入公仓 %d 份" % [cut, seed, sent, public_grain]
	if not worker.is_empty():
		worker.field_job = action
		worker.field_bed = bed_index
	f.last_work = "第 %d 日 %02d 时　%s%s" % [day + 1, posmod(int(world.hour),24), worker.get("name",""), detail]
	return detail

# Send each basket to the household with the fewest days of food per resident.
static func _distribute(world: Dictionary, available: int) -> int:
	if available == 0: return 0
	var residents := {}
	for p in world.people.values():
		if p.alive: residents[p.home] = int(residents.get(p.home, 0)) + 1
	var poorest := ""
	var lowest := INF
	for home in residents:
		var per_head: float = float(world.households[home].grain) / residents[home]
		if per_head < lowest:
			lowest = per_head
			poorest = home
	if poorest.is_empty(): return 0
	world.households[poorest].grain += available
	return available

# The dawn settlement uses the whole day's temperature, including warm afternoons.
static func observe_hour(world: Dictionary) -> void:
	var f: Dictionary = world.economy.farm
	var temp := float(world.get("temperature", [18.,26.,16.,0.][season(world)]))
	f.temp_sum = float(f.get("temp_sum", 0.)) + temp
	f.temp_hours = int(f.get("temp_hours", 0)) + 1

static func dawn(world: Dictionary) -> int:
	var e: Dictionary = world.economy
	var f: Dictionary = e.farm
	var day := floori(world.hour / 24.0)
	if f.last_dawn == day: return 0
	f.last_dawn = day
	var s := season(world)
	var temp := float(world.get("temperature", [18.,26.,16.,0.][s]))
	if int(f.get("temp_hours", 0)) > 0:
		temp = float(f.temp_sum) / int(f.temp_hours)
	f.temp_sum = 0.
	f.temp_hours = 0
	f.water = water(world)
	if s == 3 and f.last_season != 3:
		# Winter ends the uncollected crop. Threshed stores and reserved seed carry over.
		f.winter_loss += int(e.field_grain)
		e.field_grain = 0
		e.green_stand = 0
		for bed in f.beds: bed.done = true
	if s == 0 and f.last_season != 0 and e.green_stand == 0 and e.field_grain == 0:
		f.beds.clear()
		f.cut_this_crop = false
	f.last_season = s
	if s == 3: return 0
	var green_beds := 0
	for bed in f.beds:
		if not bed.done: green_beds += 1
	var degree_days := clampf(temp - 7., 0., 26.) * lerpf(.50, 1., minf(1., f.water / .6))
	var ripened := 0
	for bed in f.beds:
		if bed.done: continue
		bed.days += 1
		var weed_days := maxi(0, int(bed.days)-int(bed.get("last_weed",0))-10)
		bed.heat += degree_days * (1.-minf(.15,weed_days*.005))
		bed.moisture += f.water
		if s == 2 and bed.days >= 65 and bed.heat >= RIPE_HEAT:
			var stands := roundi(float(e.green_stand) / green_beds)
			var avg_water: float = bed.moisture / bed.days
			var yield_factor := lerpf(.45, 1., smoothstep(.05, .65, avg_water)) * (1. - .25 * smoothstep(.80, 1., avg_water))
			ripened += roundi(stands * 20. * yield_factor)
			green_beds -= 1
			e.green_stand -= stands
			bed.done = true
	e.field_grain += ripened
	return ripened

static func view(world: Dictionary) -> Dictionary:
	var e: Dictionary = world.economy
	setup(e)
	var f: Dictionary = e.farm
	var stage := "stubble" if f.cut_this_crop else "fallow"
	var days := 0
	var heat := 0.
	for bed in f.beds:
		if bed.done or e.green_stand <= 0: continue
		days = maxi(days, bed.days)
		heat = maxf(heat, bed.heat)
		stage = "heading" if heat >= .68 * RIPE_HEAT else ("growing" if days >= 5 else "sown")
	if e.field_grain > 0: stage = "ripe"
	var lost_crop: bool = stage == "fallow" and not f.beds.is_empty()
	var label: String = "本茬失收，待耕" if lost_crop else STAGE_NAMES[stage]
	return {"crop":"粟", "stage":stage, "label":label, "water":water(world),
		"planted":f.beds.size(), "plots":e.plots, "ripe":e.field_grain, "seed":f.seed,
		"harvested":f.harvested, "to_homes":f.to_homes, "to_public":f.to_public, "to_seed":f.to_seed,
		"days":days, "heat":heat, "stand":e.green_stand, "last_work":f.last_work, "winter_loss":f.winter_loss}

static func valid(e: Dictionary, hour: int) -> bool:
	if not e.has("farm"): return not e.has("green_stand")
	if not e.farm is Dictionary or not e.get("green_stand") is int or e.green_stand < 0: return false
	var f: Dictionary = e.farm
	if f.has("cut_this_crop") and not f.cut_this_crop is bool: return false
	if f.has("temp_sum") or f.has("temp_hours"):
		if not f.get("temp_sum") is float or not is_finite(f.temp_sum): return false
		if not f.get("temp_hours") is int or f.temp_hours < 0 or f.temp_hours > 24: return false
	if not f.get("beds") is Array or f.beds.size() > e.plots: return false
	for key in ["seed","harvested","to_homes","to_public","to_seed","winter_loss"]:
		if not f.get(key) is int or f[key] < 0: return false
	if f.harvested != f.to_homes + f.to_public + f.to_seed: return false
	if not f.get("last_work") is String or not f.get("last_season") is int or f.last_season not in range(-1,4): return false
	for key in ["last_dawn","irrigated_day"]:
		if not f.get(key) is int or f[key] > floori(hour / 24.0): return false
	if not f.get("water") is float or not is_finite(f.water) or f.water < 0. or f.water > 1.: return false
	var green := 0
	for bed in f.beds:
		if not bed is Dictionary or not bed.get("done") is bool or not bed.get("days") is int or bed.days < 0: return false
		for key in ["heat","moisture"]:
			if not bed.get(key) is float or not is_finite(bed[key]) or bed[key] < 0.: return false
		if bed.has("last_weed") and (not bed.last_weed is int or bed.last_weed < 0 or bed.last_weed > bed.days): return false
		if not bed.done: green += STANDS_PER_PLOT
	return e.green_stand <= green
