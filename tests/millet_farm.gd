extends SceneTree
const Village = preload("res://life/village_world.gd")
const Farm = preload("res://life/millet_farm.gd")
const VillagePanel = preload("res://life/village_panel.gd")

func _initialize() -> void:
	call_deferred("run")

func total_food(s: Dictionary) -> int:
	var total: int = s.economy.farm.seed + s.economy.grain + s.economy.field_grain
	for home in s.households.values(): total += int(home.grain)
	return total

func run() -> void:
	var v := Village.new()
	v.setup(190)
	var s := v.state
	assert(v.farm_view().stage == "fallow" and s.economy.field_grain == 0)
	var panel := VillagePanel.new()
	panel.model = v
	panel.selected = "he_zhao"
	panel.advance_hour = func(): v.advance(1)
	root.add_child(panel)
	panel.choose_tab("田亩农事")
	var sow_button: Button = null
	for n in panel.details.find_children("*", "Button", true, false):
		if "春播" in n.text: sow_button = n
	assert(sow_button != null and not sow_button.disabled)
	var before := total_food(s)
	sow_button.pressed.emit()
	assert(s.hour == 11 and v.farm_view().stage == "sown")
	assert(v.farm_view().seed == (s.economy.plots-1)*Farm.SEED_PER_PLOT)
	# Other residents may eat or make wine during the hour spent on the field.
	assert(total_food(s) <= before-Farm.SEED_PER_PLOT and s.economy.field_grain == 0)
	panel.free()
	s.season = 2
	assert(not v.actions("he_zhao").has("daily_harvest") and v.farm_view().ripe == 0)
	s.season = 1
	s.soil_water = .1
	var well: int = s.economy.well_water
	assert(v.act("he_zhao","daily_irrigate") == "")
	assert(s.economy.well_water == well-2 and v.farm_view().water > .5)
	v.advance(1)
	assert(not v.actions("he_zhao").has("daily_irrigate"))
	# Two identical beds, only one tended. The tended plant gains more heat.
	var garden := s.duplicate(true)
	garden.season = 1
	garden.soil_water = .8
	garden.temperature = 25.
	var bed: Dictionary = garden.economy.farm.beds[0]
	bed.days = 28
	assert(Farm.job(garden) == "weed")
	var untended := garden.duplicate(true)
	assert("锄净" in Farm.work(garden,"weed",garden.people.he_zhao) and "何昭" in garden.economy.farm.last_work)
	assert(Farm.job(garden) != "weed" and garden.people.he_zhao.field_bed == 0)
	for sample in [garden,untended]:
		sample.hour += 24
		Farm.dawn(sample)
	assert(bed.heat > untended.economy.farm.beds[0].heat)
	assert(not Farm.can_tend({"hour":12}))
	garden.field_shelter = true
	assert(not Farm.can_tend(garden))
	var healthy := s.duplicate(true)
	var swarm := {"id":"field-1","kind":"locust","start":0,"end":48,"severity":3}
	assert(v.apply_hazard(swarm))
	var harmed: int = s.economy.green_stand
	assert(harmed < healthy.economy.green_stand and s.disaster_relief["field-1"].pending.has("green_stand"))
	assert(v.restore(s))
	# Follow identical planted fields through enough hot days, with and without crop damage.
	var damaged := v.state
	for field in [healthy, damaged]:
		for d in range(1, 91):
			field.hour = d*24+5
			field.temperature = 28.
			field.season = 1 if d < 90 else 2
			field.soil_water = .6
			Farm.dawn(field)
		var mature: int = field.economy.field_grain
		assert(mature > 0 and Farm.view(field).stage == "ripe" and Farm.dawn(field) == 0)
		assert(field.economy.field_grain == mature)
	assert(damaged.economy.field_grain < healthy.economy.field_grain)
	# Losing green plants, or abandoning ripe uncut grain in winter, leaves bare ground.
	var uncut := healthy.duplicate(true)
	uncut.season = 3
	uncut.hour += 24
	var lost_ripe: int = uncut.economy.field_grain
	Farm.dawn(uncut)
	assert(Farm.view(uncut).stage == "fallow" and "失收" in Farm.view(uncut).label)
	assert(uncut.economy.farm.harvested == 0 and uncut.economy.farm.winter_loss == lost_ripe)
	var bare := healthy.duplicate(true)
	bare.economy.field_grain = 0
	assert(Farm.view(bare).stage == "fallow")
	var green_loss := v.state.duplicate(true)
	green_loss.economy.green_stand = 0
	green_loss.economy.field_grain = 0
	green_loss.economy.farm.beds[0].done = false
	assert(Farm.view(green_loss).stage == "fallow" and "失收" in Farm.view(green_loss).label)
	green_loss.season = 3
	green_loss.hour += 24
	Farm.dawn(green_loss)
	assert(Farm.view(green_loss).stage == "fallow")
	uncut.economy.farm.erase("cut_this_crop")
	assert(Farm.valid(uncut.economy, uncut.hour) and Farm.view(uncut).stage == "fallow")
	# A household, the public granary and next year's seed must account for every bundle.
	var initial := total_food(healthy)
	var ripe: int = healthy.economy.field_grain
	while Farm.job(healthy) == "harvest": Farm.work(healthy, "harvest")
	var f := Farm.view(healthy)
	assert(total_food(healthy) == initial and f.harvested == ripe)
	assert(f.harvested == f.to_homes + f.to_public + f.to_seed and f.seed == healthy.economy.plots*Farm.SEED_PER_PLOT)
	assert(f.stage == "stubble" and f.ripe == 0 and f.to_homes > 0 and f.to_public > 0)
	healthy.hour += 24
	healthy.season = 3
	Farm.dawn(healthy)
	assert(Farm.job(healthy) == "" and total_food(healthy) == initial and Farm.view(healthy).stage == "stubble")
	var historic := healthy.duplicate(true)
	historic.economy.farm.erase("cut_this_crop")
	assert(Farm.valid(historic.economy, historic.hour) and Farm.view(historic).stage == "stubble")
	healthy.hour += 24
	healthy.season = 0
	Farm.dawn(healthy)
	assert(Farm.view(healthy).stage == "fallow" and Farm.job(healthy) == "sow")
	Farm.work(healthy, "sow")
	assert(total_food(healthy) == initial - Farm.SEED_PER_PLOT)
	# A legacy save keeps its ripe stock and spendable food when the new beds are first viewed.
	v.setup(127)
	var legacy := v.state.duplicate(true)
	legacy.economy.erase("farm")
	legacy.economy.erase("green_stand")
	legacy.economy.field_grain = 17
	legacy.economy.grain = 2
	assert(v.restore(legacy))
	assert(v.farm_view().ripe == 17 and v.farm_view().seed == 0 and v.state.economy.grain == 2)
	v.state.economy.field_grain = 0
	assert(not v.actions("he_zhao").has("daily_sow"))
	# Equal cold dawns, differing afternoons. The warm day's plot accumulates more heat.
	v.setup(190)
	assert(v.act("he_zhao","daily_sow") == "")
	var cold := v.state.duplicate(true)
	var warm := v.state.duplicate(true)
	for point in [cold, warm]:
		point.season = 0
	for step in 24:
		for point in [cold, warm]:
			point.hour += 1
			point.temperature = 3.
		if posmod(int(warm.hour),24) in range(8,19): warm.temperature = 23.
		Farm.observe_hour(cold)
		Farm.observe_hour(warm)
		if posmod(int(cold.hour),24) == 5:
			Farm.dawn(cold)
			Farm.dawn(warm)
	assert(Farm.view(warm).heat > Farm.view(cold).heat)
	# Emergency rations are transferred, including when a hungry resident has no money.
	v.setup(190)
	v.state.people.he_zhao.cash = 0
	v.state.people.he_zhao.needs.hunger = 96
	v.state.households.he.grain = 0
	before = total_food(v.state)
	var available := v.actions("he_zhao")
	assert(available.has("daily_food_help") and v.act("he_zhao", "daily_food_help") == "")
	assert(v.state.households.he.grain > 0 and total_food(v.state) == before)
	v.advance(1)
	for home in v.state.households.values(): home.grain = 0
	v.state.people.he_zhao.needs.hunger = 99
	var granary: int = v.state.economy.grain
	assert(v.act("he_zhao", "daily_food_help") == "")
	assert(v.state.economy.grain + v.state.households.he.grain == granary)
	# Real residents farm and eat on the ordinary hourly path over a year without player orders.
	v.setup(190)
	v.advance(180 * 24 - 10)
	assert(v.farm_view().planted == 8 and v.farm_view().stage == "heading")
	assert(v.state.events.filter(func(event): return "断粮" in event.text).is_empty())
	assert(v.resident_ids().size() >= 13 and v.farm_view().harvested == 0)
	v.advance(100 * 24)
	f = v.farm_view()
	assert(f.harvested > 1000 and f.seed == 8*Farm.SEED_PER_PLOT and f.to_public > 0)
	assert(f.stage == "stubble" and v.state.events.filter(func(event): return "断粮" in event.text).is_empty())
	v.advance(82 * 24)
	assert(v.farm_view().planted == 8 and v.farm_view().stage in ["sown","growing"])
	assert(v.resident_ids().size() >= 13)
	var resumed := Village.new()
	assert(resumed.restore(v.state))
	v.advance(24)
	resumed.advance(24)
	assert(v.state == resumed.state)
	print("PASS seed and water costs, season changes, crop damage, traceable harvest, winter storage, migration and a full autonomous village year")
	quit()
