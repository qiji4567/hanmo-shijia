extends SceneTree

const Daily = preload("res://life/daily_life.gd")

func person(id: String, years: int, home: String, job_place: String) -> Dictionary:
	return {"id":id, "name":id, "age_years":years, "born_day":-years*360, "alive":true,
		"home":home, "job":"农人", "place":job_place, "work_place":job_place, "cash":10,
		"needs":{"hunger":25, "thirst":25, "bladder":8, "bowel":8, "fatigue":15, "social":23},
		"health":90, "mood":"安稳", "activity":"在岗", "memories":[]}

func village() -> Dictionary:
	var v := {"hour":18, "seed":190, "people":{}, "places":{}, "households":{}, "economy":{}}
	for place in ["field","market","latrine","well","gaming","tavern","inn","clinic","entertainment","home_a","home_b","home_c"]:
		v.places[place] = place
	for home in ["a","b","c"]:
		v.households[home] = {"grain":4, "water":8}
	for row in [["visitor",28,"a","field"],["child",5,"a","home_a"],["junior",17,"a","home_a"],
		["doctor",32,"b","clinic"],["host",25,"b","entertainment"],["banker",45,"c","gaming"],["keeper",50,"c","tavern"],["clerk",45,"b","market"]]:
		v.people[row[0]] = person(row[0],row[1],row[2],row[3])
	v.people.host.intimacy_willing = true
	v.people.clerk.job = "摊主"
	v.people.clerk.activity = "摊主当值"
	v.people.clerk.daily_action = "work"
	v.economy.owners = {"market":"clerk","gaming":"banker", "tavern":"keeper", "entertainment":"host", "clinic":"doctor"}
	Daily.setup(v)
	v.economy.field_grain = 64 # Stock of ripe bundles for the market and gleaning fixtures.
	return v

func cash(v: Dictionary) -> int:
	var sum := int(v.economy.cash)
	for p in v.people.values(): sum += int(p.cash)
	return sum

func check_shortages(water: bool) -> void:
	var w := village()
	var p: Dictionary = w.people.visitor
	w.people = {"visitor":p}
	w.economy.owners = {}
	w.economy.well_count = 0
	w.economy.well_water = 0
	w.economy.plots = 0
	w.economy.field_grain = 0
	w.economy.grain = 0
	var h: Dictionary = w.households.a
	h.grain = 100 if water else 0
	h.water = 0 if water else 100
	var timer := "drought_hours" if water else "hungry_hours"
	var threshold := 48 if water else 120
	while p.get(timer, 0) < threshold - 1:
		w.hour += 1
		Daily.tick(w)
	assert(p.health > 0 and not p.has("need_fatal"))
	var rescued := w.duplicate(true)
	var supply := "water" if water else "grain"
	rescued.households.a[supply] = 20
	rescued.hour += 1
	Daily.tick(rescued)
	assert(rescued.people.visitor[timer] == 0 and not rescued.people.visitor.has("need_fatal"))
	while not p.has("need_fatal") and p.get(timer, 0) <= 168:
		w.hour += 1
		Daily.tick(w)
	assert(p.health == 0 and p.need_fatal == ("缺水" if water else "断粮"))
	assert(w.economy.well_water == 0 and w.economy.field_grain == 0)

func check_social_preferences() -> void:
	var activities := {}
	for seed_value in range(64):
		var w := village()
		w.seed = seed_value
		var p: Dictionary = w.people.visitor
		p.erase("seeks_company")
		p.needs.social = 76
		Daily.setup(w)
		var willing: bool = p.seeks_company
		Daily.tick(w)
		activities[p.daily_action] = true
		if p.daily_action == "private": assert(willing)
		if activities.has_all(["tavern","gamble","private"]): break
	assert(activities.has_all(["tavern","gamble","private"]), "种子偏好应使三个营业场所都能接到自主客人")
	var w := village()
	assert(not w.people.junior.has("seeks_company"))
	w.people.junior.age_years = 18
	Daily.setup(w)
	assert(w.people.junior.seeks_company is bool)
	var other := not bool(w.people.junior.seeks_company)
	w.people.junior.seeks_company = other
	Daily.setup(w)
	assert(w.people.junior.seeks_company == other)

func run() -> void:
	check_shortages(true)
	check_shortages(false)
	check_social_preferences()
	var w := village()
	var p: Dictionary = w.people.visitor
	var offer := "daily_private_host"
	assert(Daily.actions(w,"visitor").has(offer))
	assert(not Daily.act(w, "junior", offer).is_empty())
	assert(not Daily.act(w, "junior", "daily_gamble").is_empty())
	assert(not Daily.act(w, "junior", "daily_tavern").is_empty())
	w.people.host.intimacy_willing = false
	assert(not Daily.act(w,"visitor",offer).is_empty())
	assert(w.people.host.cash == 10 and p.cash == 10)
	w.people.host.intimacy_willing = true
	w.people.host.needs.bladder = 98
	assert(not Daily.actions(w,"visitor").has(offer))
	w.people.host.needs.bladder = 0
	w.people.host.age_years = 17
	assert(not Daily.actions(w,"visitor").has(offer))
	w.people.host.age_years = 25
	var total := cash(w)
	assert(Daily.act(w, "visitor", offer) == "")
	assert(p.cash == 6 and w.people.host.cash == 14 and cash(w) == total)
	assert(w.people.host.activity == "私室会客" and p.place == "entertainment")
	assert(not Daily.act(w,"banker",offer).is_empty() and cash(w) == total)
	w.hour += 1
	Daily.tick(w)
	assert(p.place == "entertainment" and w.people.host.place == "entertainment")
	assert(Daily.act(w,"visitor","daily_rest") == "")
	w.hour += 1
	Daily.tick(w)
	assert(p.place == "home_a" and p.activity == "在家歇息")
	w.hour = 10
	assert(not Daily.actions(w,"visitor").has(offer))

	w = village()
	p = w.people.visitor
	var wine := int(w.economy.wine)
	assert(Daily.act(w,"visitor","daily_tavern") == "" and p.cash == 8 and w.people.keeper.cash == 12)
	assert(w.economy.wine == wine - 1 and cash(w) == total)
	w.hour += 1
	assert(not Daily.actions(w,"visitor").has(offer))
	var outcomes := {}
	for seed_value in range(12):
		var table := village()
		table.seed = seed_value
		var saved := table.duplicate(true)
		assert(Daily.act(table, "visitor","daily_gamble") == "")
		assert(Daily.act(saved, "visitor","daily_gamble") == "")
		assert(saved == table and cash(table) == total)
		assert(table.people.visitor.mood == ("喜悦" if table.people.visitor.cash == 11 else "恼怒"))
		assert(table.people.visitor.feeling.until == table.hour + 5)
		outcomes[table.people.visitor.cash] = true
		assert(table.people.visitor.cash + table.people.banker.cash == 20)
		table.hour += 1
		assert(not Daily.act(table, "visitor", "daily_gamble").is_empty())
	assert(outcomes.has(9) and outcomes.has(11))

	w = village()
	w.hour = 10
	var h: Dictionary = w.households.a
	p = w.people.visitor
	var crops := int(w.economy.field_grain)
	assert(Daily.act(w, "visitor","daily_glean") == "" and h.grain == 8 and w.economy.field_grain == crops - 4)
	w.hour += 1
	var water := int(w.economy.well_water)
	assert(Daily.act(w,"visitor","daily_draw_water") == "" and h.water == 14 and w.economy.well_water == water - 6)
	w.hour += 1
	var city_grain := int(w.economy.grain)
	var public_cash := int(w.economy.cash)
	var clerk_cash := int(w.people.clerk.cash)
	assert("入公账" in Daily.actions(w,"visitor").daily_buy)
	assert(Daily.act(w,"visitor","daily_buy") == "" and h.grain == 12 and w.economy.grain == city_grain - 4)
	assert(w.economy.cash == public_cash + 8 and w.people.clerk.cash == clerk_cash)
	assert("经收8钱入公账" in w.people.clerk.daily_log.back())
	assert(cash(w) == total)
	w.hour += 1
	var store := int(w.economy.grain)
	assert(Daily.act(w, "visitor", "daily_work") == "" and w.economy.grain == store + 5 and cash(w) == total)
	w.hour += 1
	p.needs.bowel = 95
	p.needs.bladder = 90
	assert(Daily.act(w, "visitor", "daily_toilet") == "" and p.needs.bowel == 0 and p.needs.bladder == 0)
	w.hour += 1
	p.health = 50
	assert(Daily.act(w, "visitor", "daily_treat") == "" and p.health == 60 and w.people.doctor.cash == 12)

	w = village()
	w.people.child.needs.thirst = 90
	w.hour = 11
	Daily.tick(w)
	assert(w.people.child.activity == "在家饮水" and w.people.child.place == "home_a")
	assert(w.people.visitor.daily_action == "care" and w.people.visitor.place == "home_a")
	var once := w.duplicate(true)
	Daily.tick(w)
	assert(w == once)
	w.people.visitor.alive = false
	var dead: Dictionary = w.people.visitor.duplicate(true)
	w.hour += 1
	Daily.tick(w)
	assert(w.people.visitor == dead and Daily.actions(w,"visitor").is_empty())
	assert(Daily.valid(w))
	w.people.child.needs.thirst = -2
	assert(not Daily.valid(w))
	w = village()
	p = w.people.visitor
	Daily.feel(w, p, "悲痛", "家中长辈过世。", 4)
	Daily.feel(w, p, "愉快", "遇见旧友。", 2)
	for i in 3:
		w.hour += 1
		Daily.tick(w)
		assert(p.mood == "悲痛" and p.feeling.reason == "家中长辈过世。")
	w.hour += 1
	Daily.tick(w)
	assert(p.mood != "悲痛" and not p.has("feeling"))

	w = village()
	w.temperature = -3.0
	p = w.people.visitor
	p.warmth = 3
	p.busy_until = w.hour + 1
	var bundled := w.duplicate(true)
	bundled.people.visitor.warmth = 6
	w.hour += 1
	bundled.hour += 1
	Daily.tick(w)
	Daily.tick(bundled)
	assert(p.health + 1 == bundled.people.visitor.health and p.mood == "受寒")

	w = village()
	w.economy.field_grain = 0
	w.economy.plots = 3
	w.hour = 5
	for resident in w.people.values(): resident.busy_until = w.hour
	var more_people := w.duplicate(true)
	var drought := w.duplicate(true)
	drought.soil_water = 0.
	drought.economy.well_water = 0
	var rain_fed := drought.duplicate(true)
	rain_fed.soil_water = .65
	Daily.tick(drought)
	Daily.tick(rain_fed)
	assert(drought.economy.last_growth.well_recharge < rain_fed.economy.last_growth.well_recharge)
	assert(drought.economy.last_growth.ripe_grain == 0 and rain_fed.economy.last_growth.ripe_grain == 0)
	more_people.people.newcomer = person("newcomer", 25, "a", "market")
	Daily.tick(w)
	Daily.tick(more_people)
	assert(w.economy.field_grain == 0 and more_people.economy.field_grain == w.economy.field_grain)
	w.hour = 270 * 24 + 5
	w.economy.field_grain = 0
	Daily.tick(w)
	assert(w.economy.last_growth.season == 3 and w.economy.last_growth.ripe_grain == 0)
	w = village()
	w.hour = 10
	w.people.visitor.job = "织工"
	w.people.visitor.work_place = "home_a"
	w.households.a.cloth = 0
	w.households.a.hemp = 1
	assert(Daily.act(w,"visitor","daily_work") == "" and w.households.a.cloth == 1 and w.households.a.hemp == 0)
	w.hour += 1
	assert(Daily.act(w,"visitor","daily_work") == "" and w.households.a.cloth == 1)
	w = village()
	w.hour = 12
	w.people.clerk.place = "home_b"
	w.economy.owners.erase("market")
	var before := w.duplicate(true)
	assert(not Daily.act(w, "visitor", "daily_buy").is_empty() and w == before)
	var deputy := person("deputy", 28, "c", "market")
	deputy.job = "车夫"
	deputy.market_deputy = true
	deputy.daily_action = "play"
	w.people.deputy = deputy
	assert(not Daily.actions(w,"visitor").has("daily_buy"), "在集上闲逛的人不能替公仓成交")
	deputy.daily_action = "work"
	deputy.activity = "车夫当值，实领一钱"
	w.economy.owners.market = "clerk"
	assert("deputy值摊" in Daily.actions(w,"visitor").daily_buy)
	deputy.activity = "与乡邻叙话"
	assert(not Daily.actions(w,"visitor").has("daily_buy"), "代班者离开柜前叙话时暂停售粮")
	deputy.activity = "车夫当值"
	w.people.junior.cash = 2
	assert(not Daily.actions(w,"junior").has("daily_buy"))
	w.people.junior.cash = 4
	assert(Daily.act(w,"junior","daily_buy") == "" and w.people.junior.cash == 2 and w.households.a.grain == 5)

	w = village()
	w.hour = 13
	var passerby: Dictionary = w.people.visitor
	assert("杂耍" not in Daily.actions(w,"visitor").daily_play)
	Daily.act(w,"visitor","daily_play")
	assert("逛集" in passerby.activity and "杂耍" not in passerby.feeling.reason)
	w.people.host.job = "艺人"
	Daily.act(w,"host","daily_perform")
	w.hour += 1
	assert("host" in Daily.actions(w,"visitor").daily_play)
	assert(Daily.act(w,"visitor","daily_play") == "" and "host在村集表演" in passerby.activity)
	w.people.host.activity = "与乡邻叙话"
	assert("逛集" in Daily.actions(w,"junior").daily_play)

	w = village()
	w.hour = 7
	w.people.clerk.alive = false
	w.households.a.grain = 0
	w.people.visitor.needs.hunger = 95
	w.people.junior.cash = 10
	var grain_before := int(w.economy.grain)
	var crop_before := int(w.economy.field_grain)
	Daily.tick(w)
	assert(w.households.a.grain > 0 and w.economy.field_grain < crop_before)
	assert(w.economy.grain >= grain_before and w.people.junior.cash == 10)
	w.hour += 1
	Daily.tick(w)
	assert(w.people.visitor.needs.hunger < 55 and w.people.visitor.daily_action == "eat", "无人开摊时，家人仍可从公田收成吃饭")
	print("PASS needs, shortage recovery and fatal exposure, childcare, staffed grain sales, spontaneous leisure, and consent")
	quit()

func _initialize() -> void:
	call_deferred("run")
