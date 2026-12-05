extends SceneTree

const Farms = preload("res://atlas/regional_farms.gd")
const Climate = preload("res://atlas/regional_weather.gd")
const Relief = preload("res://atlas/relief.gd")
const Hazards = preload("res://atlas/regional_hazards.gd")
const Catalog = preload("res://atlas/settlement_catalog.gd")
const PLACES := ["辽东","会稽","南海","交趾"]

# Repeat each region's sampled morning through the season so this regression
# covers a whole crop year without computing 8640 country-wide weather grids.
class Morning:
	var values := {}
	func sample_at(x: float, z: float) -> Dictionary:
		return values[Vector2(x,z)]

class QuietSeason:
	func active() -> Array:
		return []

func _initialize() -> void:
	call_deferred("run")

func check_all_shifts(relief: Relief) -> void:
	var stations := Hazards.new()
	stations.setup(relief,Catalog.CITIES,190)
	var farms := Farms.new()
	farms.setup(Catalog.CITIES,stations.stations,"柳溪村")
	var clear := Morning.new()
	var quiet := QuietSeason.new()
	for site in farms.sites.values():
		clear.values[site.point] = {"temp":18.,"wetness":.6,"precip":0.,"kind":0}
	for hour in 24:
		farms.advance_hour(hour,0,0,0,clear,quiet)
		for place: String in farms.fields:
			var field: Dictionary = farms.fields[place]
			var local := Farms.Geography.local_hour(hour,farms.sites[place].longitude)
			if local < 9. and hour in range(3,16):
				assert(field.last_sow == -1, place+"田户尚未到岗")
			if floori(local) == 9:
				assert(field.last_sow == 0 and field.seed == 6 and "09时" in field.last_work, place)
	for field: Dictionary in farms.fields.values():
		assert(field.stage == "sown" and field.seed == 6 and field.store == 0)
	print("Checked ",farms.fields.size()," regional field crews against local working hours")

func check_daily_heat() -> void:
	var cities := [["早晚试田",112.29,35.,0]]
	var station := {"早晚试田":{"position":Vector2.ZERO,"altitude":80.}}
	var farms := Farms.new()
	farms.setup(cities,station,"",190,[1])
	var f: Dictionary = farms.fields["早晚试田"]
	f.stage = "sown"
	var sky := Morning.new()
	var quiet := QuietSeason.new()
	for h in 24:
		sky.values[Vector2.ZERO] = {"temp":20. if h>=8 and h<20 else 3.,"wetness":1.,"precip":0.,"kind":0}
		farms.advance_hour(h,0,0,0,sky,quiet)
	assert(f.heat>4. and f.heat<=8.)
	var saved: Dictionary = farms.snapshot()
	var copy := Farms.new()
	copy.setup(cities,station,"",190,[1])
	assert(copy.restore(saved,0) and copy.fields["早晚试田"].heat==f.heat)

func run() -> void:
	var relief := Relief.new()
	relief.build(190)
	check_all_shifts(relief)
	check_daily_heat()
	var cities := Catalog.CITIES.filter(func(city): return city[0] in PLACES)
	var hazards := Hazards.new()
	hazards.setup(relief,cities,190)
	var farms := Farms.new()
	farms.setup(cities,hazards.stations,"")
	var weather := Climate.new()
	var harvest_days := {}
	var sow_dates := {}
	var autumn_stock := {}
	var quiet := QuietSeason.new()
	for place in PLACES:
		harvest_days[place] = []
		sow_dates[place] = []
	for season in 4:
		weather.setup(relief,190,season)
		weather.advance(23.0,season)
		var mornings := Morning.new()
		var afternoons := Morning.new()
		for place in PLACES:
			var point: Vector2 = farms.sites[place].point
			mornings.values[point] = weather.sample_at(point.x,point.y)
			# Keep the seasonal temperatures but allow a dry afternoon for field work.
			var dry: Dictionary = mornings.values[point].duplicate()
			dry.precip = 0.
			dry.kind = 0
			afternoons.values[point] = dry
		for season_day in 90:
			var day: int = season*90+season_day+1
			for h in 24:
				var sky := mornings if h < 12 else afternoons
				farms.advance_hour(day*24+h,day,season,season_day,sky,quiet)
			for place in PLACES:
				var f: Dictionary = farms.fields[place]
				assert(f.water >= 0.0 and f.water <= 1.0)
				if f.last_sow == day: sow_dates[place].append(day)
				if f.reaped == day: harvest_days[place].append(day)
				if day == 270: autumn_stock[place] = f.store
	for place in PLACES:
		var f: Dictionary = farms.fields[place]
		var twice: bool = place in ["南海","交趾"]
		assert(harvest_days[place].size() == (2 if twice else 1))
		assert(sow_dates[place].size() == harvest_days[place].size() and sow_dates[place][0] <= 90)
		if twice:
			assert(harvest_days[place][0] in range(91,181) and sow_dates[place][1] in range(91,166))
		assert(harvest_days[place][-1] in range(181,271))
		assert(f.stage == "stubble" and f.seed == 12 and f.store == autumn_stock[place])
		assert(f.harvested == f.store + Farms.SOW_SEED*harvest_days[place].size())

	var dry_day := {"temp":22.0,"wetness":0.0,"precip":0.0}
	var wet_day := {"temp":22.0,"wetness":1.0,"precip":0.9}
	assert(farms.task("会稽",0,361,0,{"temp":6.0}).is_empty())
	for h in [4., 6.25, 12., 17.25, 22.]:
		assert(farms.work_shift("会稽",h,361,0,0,dry_day).is_empty())
	assert(farms.work_shift("会稽",9.,361,0,0,wet_day).is_empty())
	assert(farms.fields["会稽"].stage == "stubble")
	assert(farms.work_shift("会稽",9.,361,0,0,dry_day) == "播下种谷")
	assert("09时，南郊田庄农户" in farms.fields["会稽"].last_work)
	var copy := Farms.new()
	copy.setup(cities,hazards.stations,"")
	assert(copy.restore(farms.fields,361))
	for day in range(362,370):
		farms.grow("会稽",0,dry_day,true)
		copy.grow("会稽",0,wet_day,false)
	var dry: Dictionary = farms.fields["会稽"]
	assert(dry.health < copy.fields["会稽"].health and dry.water < copy.fields["会稽"].water)
	var soil_before: float = dry.water
	var total_water: float = dry.water + dry.channel
	assert(farms.work("会稽",1,370,0,dry_day) == "开沟引水" and dry.water > soil_before)
	assert(is_equal_approx(total_water,dry.water+dry.channel))
	assert(farms.work("会稽",1,370,0,dry_day).is_empty())
	dry.weeds = .65
	assert(farms.work_shift("会稽",15.,370,1,0,dry_day) == "沿垄除草")
	assert(dry.weeds == 0. and farms.work_shift("会稽",15.,370,1,0,dry_day).is_empty())
	farms.grow("会稽",3,{"temp":-2.0,"wetness":0.5,"precip":0.0},false)
	assert(dry.stage == "fallow" and dry.ripe == 0)
	assert(farms.task("辽东",0,407,46,{"temp":3.0}).is_empty())
	assert(farms.task("辽东",1,476,25,dry_day).is_empty())
	assert(farms.work("辽东",1,455,4,dry_day) == "播下种谷")
	print("PASS regional sowing and harvest days ",sow_dates," ",harvest_days,"; seed, grain, water, crop damage and frost")
	quit()
