extends SceneTree

const World = preload("res://life/village_world.gd")
const District = preload("res://atlas/district.gd")
const Clothes = preload("res://life/clothing.gd")
var selected_id := "-"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world := World.new()
	world.setup(190)
	var d := District.new()
	root.add_child(d)
	d.build("柳溪村",190,100.,SystemFont.new(),0,world)
	d.resident_requested.connect(func(id): selected_id = id)
	var folk = d.households
	assert(folk.people.is_empty(), "Register villages must never add anonymous stand-ins")
	for id in world.resident_ids():
		var p: Dictionary = world.state.people[id]
		assert(folk.residents.has(id) == folk.public_sites.has(p.place))
	assert(not folk.residents.has("he_miao") and not d.focus_resident("he_miao"))
	assert(folk.residents.has("lin_po") and folk.residents.has("he_zhao"))
	assert(folk.residents["he_zhao"].position.distance_to(folk.residents["lin_po"].position) > 300.)
	assert(d.focus_resident("lin_po"))
	for n in 2:
		await physics_frame
	var actor = folk.residents.lin_po
	var screen_point := d.camera.unproject_position(actor.global_position + Vector3.UP*1.0)
	assert(folk.picked_resident(d.camera,screen_point) == "lin_po")
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = screen_point
		d._unhandled_input(click)
	assert(selected_id == "lin_po")
	for button in d.visit_actions.get_children():
		if button is Button and button.text == "村民名册": button.pressed.emit()
	assert(selected_id == "")

	# A farmer actually goes home, leaves shoes behind, puts on the family's quilt,
	# then returns to the field. Both the inventory and the visible meshes agree.
	assert(world.act("he_zhao","daily_rest") == "")
	folk.animate(0.)
	assert(not folk.residents.has("he_zhao"))
	world.advance(1)
	var farmer: Dictionary = world.state.people.he_zhao
	var shoe_id: String = farmer.dressed.shoes
	assert(world.act("he_zhao","remove_" + shoe_id) == "")
	world.advance(1)
	var winter_id := ""
	for id in world.state.wardrobe.items:
		var garment: Dictionary = world.state.wardrobe.items[id]
		if garment.kind == "棉衣" and garment.owner == "he_zhao": winter_id = id
	assert(winter_id != "" and world.act("he_zhao","wear_"+winter_id) == "")
	world.advance(1)
	assert(world.act("he_zhao","daily_work") == "")
	assert(d.focus_resident("he_zhao"))
	actor = folk.residents.he_zhao
	assert(actor.worn == Clothes.outfit(world.state,"he_zhao") and actor.worn.coat == "棉衣")
	assert(not actor.layers.shoes[0].visible and actor.layers.coat[0].visible)
	assert(actor.layers.coat[0].material_override == folk.mats.quilt)
	assert(world.state.wardrobe.items[shoe_id].at == "home_he")
	world._die(farmer,"病逝")
	folk.animate(0.)
	assert(not folk.residents.has("he_zhao"))
	var visitor: Dictionary = world.state.people.lin_po
	visitor.place = "entertainment"
	visitor.private_until = int(world.state.hour) + 1
	folk.animate(0.)
	assert(not folk.residents.has("lin_po"))
	visitor.place = "latrine"
	visitor.private_until = -1
	folk.animate(0.)
	assert(not folk.residents.has("lin_po"))
	d.free()
	print("PASS registered village bodies, occupied venues, close-up picking, clothing after return, privacy and death")
	quit()
