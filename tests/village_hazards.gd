extends SceneTree

const Village = preload("res://life/village_world.gd")
const Hazards = preload("res://life/village_hazards.gd")
const VillagePanel = preload("res://life/village_panel.gd")

func incident(kind: String, id: String, strength: int = 2) -> Dictionary:
	return {"id":id, "kind":kind, "severity":strength, "start":0, "end":48}

func _initialize() -> void:
	call_deferred("run")

func early_clearance() -> void:
	var v := Village.new()
	v.setup(190)
	var upstream := incident("flood", "first", 1)
	var bend := incident("flood", "bend", 2)
	bend.start = 1
	bend.end = 60
	v.sync_hazards([upstream])
	v.advance(1)
	v.sync_hazards([upstream,bend])
	v.advance(1)
	v.sync_hazards([bend])
	assert(v.state.disaster_relief.size() == 1 and v.state.disaster_relief.first.end == 60)
	v.advance(1)
	v.sync_hazards([])
	assert(v.state.disaster_relief.first.end == 3 and v.state.disaster_relief.first.deadline == 22)
	assert(v.actions("he_zhao").has("relief_first"))
	var loaded := Village.new()
	assert(loaded.restore(v.state) and loaded.state == v.state)
	var later := incident("flood", "second", 2)
	later.start = 4
	for world in [v, loaded]:
		world.advance(1)
		world.sync_hazards([later])
		world.sync_hazards([later])
		assert(world.state.disaster_relief.size() == 2)
		assert(world.state.events.filter(func(e): return e.kind == "hazard").size() == 2)
		assert(world.state.disaster_relief.second.deadline == 26)
		assert(world.act("he_zhao","relief_first") == "")
		assert(not world.state.disaster_relief.second.pending.is_empty())
	assert(loaded.state == v.state)

func run() -> void:
	early_clearance()
	var village := Village.new()
	village.setup(190)
	village.state.economy.field_grain = 64 # Mature bundles exposed to each incident.
	var opening := village.state.duplicate(true)
	for kind: String in Hazards.KINDS:
		assert(village.restore(opening))
		var event := incident(kind, "first")
		var stocks: Dictionary = village.state.economy
		assert(village.apply_hazard(event))
		for key in Hazards.STOCK:
			var loss: int = opening.economy[key] - stocks[key]
			assert(loss == Hazards.KINDS[kind].exposure.get(key, 0))
		var before_retry := village.state.duplicate(true)
		assert(not village.apply_hazard(event) and village.state == before_retry)
		var neighbor := incident(kind, "neighbor")
		neighbor.end = 53
		assert(not village.apply_hazard(neighbor) and stocks == before_retry.economy)
		assert(village.state.disaster_relief.first.end == 53)
		assert(village.state.events.size() == 1 and village.restore(village.state))

	village.restore(opening)
	var swarm := incident("locust", "河津-7")
	village.apply_hazard(swarm)
	assert(not village.actions("he_miao").has("relief_河津-7"))
	var unprotected := Village.new()
	assert(unprotected.restore(village.state))
	var cash: int = village.state.economy.cash
	var pay: int = village.state.people.he_zhao.cash
	var grain: int = village.state.economy.field_grain
	village.state.economy.cash = 0
	assert(not village.actions("he_zhao").has("relief_河津-7"))
	village.state.economy.cash = cash
	var panel := VillagePanel.new()
	panel.model = village
	panel.selected = "he_zhao"
	panel.advance_hour = func():
		assert(village.state.economy.cash == cash - 4)
		village.advance(1)
	root.add_child(panel)
	panel.choose_tab("村中记事")
	var action: Button
	for item in panel.details.get_children():
		if item is Button and "驱蝗" in item.text: action = item
	assert(action != null and not action.disabled)
	action.pressed.emit()
	assert(village.state.hour == 11)
	assert(village.state.people.he_zhao.cash == pay + 4)
	assert(village.state.events.back().kind == "hazard_relief")
	assert(village.state.disaster_relief["河津-7"].pending.is_empty())
	assert(village.act("he_zhao","relief_河津-7") != "" and not village.apply_hazard(swarm))
	assert(village.restore(village.state))
	panel.free()
	village.advance(12)
	assert(village.state.events.filter(func(e): return e.kind == "hazard_loss").is_empty())
	unprotected.advance(12)
	assert(unprotected.state.events.filter(func(e): return e.kind == "hazard_loss").size() == 1)
	assert(unprotected.state.economy.field_grain <= grain)
	var replay := Village.new()
	assert(replay.restore(unprotected.state))
	assert(not replay.apply_hazard(swarm))
	replay.advance(36)
	assert(replay.state.disaster_relief.is_empty() and not replay.apply_hazard(swarm))

	village.restore(opening)
	village.state.economy.field_grain = 1
	assert(village.apply_hazard(incident("pests","thin")))
	assert(village.state.economy.field_grain == 0 and village.state.disaster_relief.thin.pending.is_empty())
	var broken := village.state.duplicate(true)
	broken.disaster_relief.thin.pending = {"cash":500}
	assert(not replay.restore(broken))
	assert(replay.restore(opening) and replay.state == opening)
	print("PASS village hazard losses, overlapping stations, rescue work, wages, deadlines, replay and older saves")
	quit()
