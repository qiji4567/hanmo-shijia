extends SceneTree

const Village = preload("res://life/village_world.gd")
const District = preload("res://atlas/district.gd")
const Street = preload("res://atlas/village_street.gd")
const Atlas = preload("res://atlas/atlas.tscn")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world := Village.new()
	world.setup(190,17)
	var scene := District.new()
	root.add_child(scene)
	scene.build("柳溪村",190,100.,SystemFont.new(),0,world)
	var folk = scene.households
	assert(scene.focus_resident("lin_po"))
	var actor = folk.residents.lin_po
	var stall: Vector3 = actor.position
	var stock: int = world.state.households.lin.grain
	assert(world.act("lin_po","daily_eat") == "")
	var tick := 0
	# Follow the same registered woman from the stall to her real household steps.
	while tick < 350:
		tick += 1
		var old: Vector3 = actor.position
		folk.animate(tick*.1)
		assert(folk.residents.lin_po == actor and old.distance_to(actor.position) < .25)
		if actor.bowl.visible and actor.kneeling > .95: break
	assert(tick < 350 and actor.position.distance_to(stall) > 3.)
	assert(actor.high_detail and actor.near_body.activity=="eat")
	var body=actor.near_body
	var lowest:=INF
	var highest:=-INF
	for frame in 36:
		tick+=1
		folk.animate(tick*.1)
		assert(actor.high_detail and actor.near_body==body and body.kneel>.98)
		var palms:Vector3=(body.palm(0)+body.palm(1))*.5
		assert(actor.bowl.global_position.distance_to(palms)<.06)
		lowest=minf(lowest,actor.bowl.global_position.y)
		highest=maxf(highest,actor.bowl.global_position.y)
		for b in body.limbs:
			var knee:Vector3=body.rig.get_bone_global_pose(b+5).origin
			assert(knee.z>.34 and knee.y>.045 and knee.y<.19)
	assert(highest-lowest>.21)
	var front: Transform3D = folk.public_sites[Street.HOUSE_ROOMS.lin]
	assert(actor.position.distance_to(front.origin) < 3. and "林家门前" in actor.get_meta("activity"))
	assert(world.state.households.lin.grain == stock-1, "Playing the meal must not spend another ration")
	# Evening fast-forward can conclude a meal; keep its on-screen walk to
	# the door, even when several simulation hours elapsed in a single frame.
	world.advance(8)
	assert(world.act("lin_po","daily_sleep") == "")
	var before_bed: Vector3 = actor.position
	tick += 1
	folk.animate(tick*.1)
	assert(folk.residents.lin_po == actor and before_bed.distance_to(actor.position) < .25)
	var last: Vector3 = actor.position
	var crossed_door := false
	var lin_house: Dictionary = {}
	for house in scene.hearths.sites:
		if house.get("house","") == "lin": lin_house = house
	assert(not lin_house.is_empty())
	var swung_open := false
	for i in 80:
		tick += 1
		folk.animate(tick*.1)
		scene.hearths.present(.1,1.,front.origin,Vector2.ZERO)
		swung_open = swung_open or lin_house.angle > 1.0
		if not folk.residents.has("lin_po"): break
		assert(last.distance_to(actor.position) < .25)
		last = actor.position
		if actor.get_meta("doorway",false): crossed_door = true
	assert(crossed_door and swung_open and not folk.residents.has("lin_po") and (front.affine_inverse()*last).z < -3.4)
	scene.free()
	assert(check_dusk_button())
	print("PASS registered evening walk, doorstep bowl and kneeling, eight-hour jump through the actual door, dusk button retains visible paths")
	quit()

func check_dusk_button() -> bool:
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	atlas.visit(atlas.scenario.cities.find(atlas.roads.sites["柳溪村"]))
	var scene = atlas.district
	assert(scene.focus_resident("he_zhao"))
	atlas._process(.1)
	var folk = scene.households
	var farmer = folk.residents.he_zhao
	var seller = folk.residents.lin_po
	var field: Vector3 = farmer.position
	var market: Vector3 = seller.position
	scene.dusk_button.pressed.emit()
	assert(is_equal_approx(scene.local_hour,17.75))
	assert(farmer.position.is_equal_approx(field) and seller.position.is_equal_approx(market))
	atlas._process(.1)
	assert(folk.residents.he_zhao == farmer and folk.residents.lin_po == seller)
	assert("沿路回何家" in farmer.get_meta("activity") and "沿路回林家" in seller.get_meta("activity"))
	assert(field.distance_to(farmer.position) > .01 and field.distance_to(farmer.position) < .16)
	assert(market.distance_to(seller.position) > .01 and market.distance_to(seller.position) < .25)
	atlas.free()
	return true
