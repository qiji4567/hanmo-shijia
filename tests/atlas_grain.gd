extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func finish_trip(atlas) -> void:
	assert(not atlas.trip.is_empty())
	var hours: int = atlas.trip.hours
	for _tick in hours + 1:
		if atlas.trip.is_empty(): break
		atlas.progress_journey(1.0)
	assert(atlas.trip.is_empty())

func run() -> void:
	var atlas = preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	atlas.open_campaign()
	var ui = atlas.campaign_screen
	ui.begin_grain_campaign()
	var world = ui.world
	var initial: int = world.stores[0]
	ui.return_to_atlas()
	assert(not atlas.campaign_layer.visible and atlas.roads.campaign_world == world)
	atlas.visit(24)
	atlas.start_journey("洛阳")
	assert(atlas.trip.get("collect_month") == 0)
	atlas.finish_journey(false)
	assert(world.grain_campaign.atlas_supply.is_empty())
	atlas.start_journey("洛阳")
	finish_trip(atlas)
	assert(atlas.district.town_name == "洛阳" and world.grain_campaign.atlas_supply.month == 0)
	# The atlas can be browsed and the strategic month can change while grain waits in the depot.
	atlas.return_to_map()
	atlas.open_campaign()
	ui.order("休养")
	var before: int = world.stores[0]
	assert(before != initial and ui.world == world)
	ui.return_to_atlas()
	atlas.visit(0)
	atlas.start_journey("许县")
	var waybill: Dictionary = atlas.trip.duplicate()
	assert(waybill.get("transfer_month") == 0)
	atlas.finish_journey(false)
	assert(world.stores[0] == before and world.grain_campaign.atlas_receipts.is_empty())
	atlas.start_journey("许县")
	finish_trip(atlas)
	assert("实收 100" in atlas.district.receipt_label.text and world.stores[0] == before + 100)
	assert(world.grain_campaign.atlas_supply.is_empty() and world.grain_campaign.atlas_receipts == {0: 100})
	atlas.roads.receive(waybill)
	assert(world.stores[0] == before + 100)
	atlas.return_to_map()
	atlas.open_campaign()
	assert(ui.world.stores[0] == before + 100 and "接驳单" in ui.world.grain_ledger())
	ui.return_to_atlas()
	atlas.visit(24)
	# A real station closure can outlast the return trip. Cargo must wait for reopening.
	for hour in 240:
		if atlas.roads.closure_note("柳溪村","洛阳").is_empty(): break
		atlas.start_journey("洛阳")
		assert(atlas.trip.is_empty())
		atlas.advance_time(1.)
	atlas.start_journey("洛阳")
	finish_trip(atlas)
	assert(atlas.district.sell_batch.visible and not world.grain_campaign.atlas_supply.is_empty())
	atlas.district.sell_batch.pressed.emit()
	var proceeds: int = world.Market.balance(world.grain_campaign)
	assert(proceeds > 0 and not atlas.district.sell_batch.visible)
	assert(not world.receive_atlas_grain(1, 100))
	var empty_wagon: Dictionary = atlas.roads.quote("洛阳", "许县", 0, atlas.travel_day())
	assert(not empty_wagon.has("transfer_month"))
	atlas.return_to_map()
	atlas.open_campaign()
	var bushels: int = world.stores[0]
	assert(world.send_grain(2, false) == "")
	assert(world.stores[0] == bushels - world.LOAD and world.Market.balance(world.grain_campaign) == proceeds - 12)
	assert(world.valid_grain_campaign(world.grain_campaign) and "洛阳市款" in world.grain_ledger())
	print("PASS village shipment, transfer depot, strategic time, return journey, army stock and unique receipt")
	quit()
