extends SceneTree

const District = preload("res://atlas/district.gd")
const Country = preload("res://atlas/country.gd")
const Relief = preload("res://atlas/relief.gd")
const Places = preload("res://atlas/settlement_catalog.gd")
const Stories = preload("res://atlas/other_life_stories.gd")

var caught := {}

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var district := District.new()
	root.add_child(district)
	district.build("建业",190,230.,SystemFont.new())
	district.focus_farm()
	district.observation_requested.connect(func(record): caught = record)
	var last := {}
	for stage: String in ["sown","growing","heading","ripe","stubble","fallow"]:
		district.set_farm({"crop":"稻","stage":stage,"water":.88,"channel":.21})
		var rice := district.observation_subjects().filter(func(r): return r.species == "稻")
		assert(district.grain_rows.visible == (stage != "fallow"))
		assert(not rice.is_empty() == (stage not in ["stubble","fallow"]))
		assert(district.grain_material.get_shader_parameter("rice"))
		assert(is_equal_approx(district.grain_material.get_shader_parameter("field_water"),.88))
		assert(is_equal_approx(district.grain_material.get_shader_parameter("ditch_water"),.21))
		if not rice.is_empty():
			last = rice[0]
			assert(last.farm_stage == stage and not Stories.profile(last).is_empty())
			district.inspect_observation(last)
			assert(caught.activity == last.activity)
		else:
			caught = {}
			district.inspect_observation(last)
			assert(caught.is_empty())
	assert(district.get_node("FieldSoil").visible)
	district.set_farm({"crop":"稻","stage":"ripe","water":.6})
	var farmer: Dictionary = district.households.street_evening.routines[2]
	var site: Vector2 = district.Scenery.MILLET_PLOT
	var folk = district.households
	# An unseen town can start at any hour, including halfway along either commute.
	folk.street_evening.last_time = -1.
	folk.animate(0.,6.25)
	var commute: Vector3 = farmer.position
	assert(farmer.stage == "outward" and commute.distance_to(farmer.door) > 1.)
	folk.street_evening.last_time = -1.
	folk.animate(0.,17.25)
	assert(farmer.stage == "homeward" and farmer.position.distance_to(commute) < .1)
	folk.street_evening.last_time = -1.
	folk.animate(0.,10.1)
	district.camera.position = farmer.position + Vector3(2.,3.,4.)
	assert(farmer.stage == "duty" and farmer.action == "收割")
	assert(Vector2(farmer.position.x,farmer.position.z).distance_to(site) < 10.)
	for tick in range(1,250):
		var before: Vector3 = farmer.position
		folk.animate(tick*.1,12.25)
		assert(farmer.position.distance_to(before) < .17)
	assert(farmer.stage == "meal" and "歇晌" in farmer.action)
	var house: Dictionary = {}
	for item in district.hearths.sites:
		if item.porch.origin == farmer.home.origin: house = item
	assert(not house.is_empty())
	# Skip to night while the actor is in the field. Follow his feet to his own door.
	var returning := false
	var entering := false
	var swung := false
	for tick in range(250,1500):
		var before: Vector3 = farmer.position
		folk.animate(tick*.1,23.)
		district.hearths.present(.1,23.,farmer.row[0].position,Vector2.ZERO)
		assert(farmer.position.distance_to(before) < .17)
		returning = returning or farmer.stage == "homeward" and "收工" in farmer.action
		entering = entering or farmer.row[0].get_meta("doorway")
		swung = swung or house.angle > 1.
		if farmer.stage == "inside": break
		assert(farmer.row[0].visible)
	assert(returning and entering and swung)
	assert(farmer.stage == "inside" and not farmer.row[0].visible and (farmer.home.affine_inverse()*farmer.position).z < -3.4)
	# At normal clock speed the same threshold must be crossed from the evening yard.
	folk.street_evening.last_time = -1.
	folk.animate(0.,19.99)
	assert(farmer.stage == "porch")
	for tick in range(1,120):
		var before: Vector3 = farmer.position
		folk.animate(tick*.1,19.99+tick*.002)
		assert(farmer.position.distance_to(before) < .17)
		if farmer.stage != "inside": assert(farmer.row[0].visible)
	assert(farmer.stage == "inside" and (farmer.home.affine_inverse()*farmer.position).z < -3.4)
	folk.street_evening.field_weather = {"precip":.8}
	for tick in range(120,240):
		var before: Vector3 = farmer.position
		folk.animate(tick*.1,10.)
		assert(farmer.position.distance_to(before) < .17)
		if farmer.stage == "porch" and "檐下" in farmer.action: break
	assert(farmer.stage == "porch" and "檐下" in farmer.action)
	district.free()
	var source := Relief.new()
	source.build(190)
	var country := Country.new()
	root.add_child(country)
	country.build(source,Vector2(30.8,-2.4),.004,.2,.5,190,SystemFont.new(),Places.CITIES)
	country.set_farm({"crop":"稻","stage":"ripe","water":.65})
	# Wait for the streamed neighbourhood before sampling its planted fields.
	country.update_tiles()
	while not country.pending.is_empty() or country.building_settlement != null:
		country.update_tiles()
	var rice := country.observation_subjects().filter(func(r): return r.species == "稻")
	assert(not rice.is_empty() and rice[0].farm_stage == "ripe")
	country.set_farm({"crop":"粟","stage":"stubble","water":.18})
	assert(country.observation_subjects().all(func(r): return r.species not in ["粟","稻"]))
	country.free()
	print("PASS crop geometry, water, stubble, observations, and farmers walking home through their doors")
	quit()
