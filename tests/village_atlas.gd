extends SceneTree
const Atlas = preload("res://atlas/atlas.tscn")
const Archive = preload("res://atlas/atlas_save.gd")
const Slot = preload("res://life/save_slot.gd")
const Clothes = preload("res://life/clothing.gd")
const Village = preload("res://life/village_world.gd")

func _initialize() -> void:
	call_deferred("run")

func press(root_node: Node, label: String) -> void:
	for node in root_node.find_children("*","Button",true,false):
		if node.text == label and node.is_visible_in_tree() and not node.disabled:
			node.pressed.emit()
			return
	assert(false,"缺少可用按钮 " + label)

func run() -> void:
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	var path := "user://village_integration_%d.save" % OS.get_process_id()
	var archive := Archive.new(path)
	var storage := Slot.new(path)
	var model: Village = atlas.village_world
	var farmer: Dictionary = model.state.people.he_zhao
	var garment: String = farmer.dressed.shoes
	press(atlas.atlas_ui,"柳溪村民")
	var panel = atlas.village_panel
	assert(panel.selected == farmer.id and not atlas.is_processing())
	var hour: int = model.state.hour
	var grain: int = model.state.households.he.grain
	press(panel,"用家粮吃饭（1 份）")
	assert(model.state.hour == hour + 1 and atlas.climate.hours == 1)
	assert(model.state.households.he.grain == grain - 1 and farmer.place == "home_he")
	press(panel,"衣箱")
	press(panel,"脱下草鞋，放入家中衣箱")
	assert(model.state.wardrobe.items[garment].at == "home_he" and farmer.dressed.get("shoes","") == "")
	assert(panel.preview.subject.person_id == farmer.id and not panel.preview.subject.layers.shoes[0].visible)
	panel.perform("wear_missing")
	assert(model.state.hour == hour + 2)
	press(panel,"穿戴草鞋")
	assert(farmer.dressed.shoes == garment and panel.preview.subject.layers.shoes[0].visible)
	press(panel,"家户与生平")
	press(panel,"村中记事")
	press(panel,"过一日")
	panel._process(0.01)
	assert(model.state.hour > hour + 3 and panel.remaining > 0)
	press(panel,"停在此刻")
	var stopped: int = model.state.hour
	panel._process(1.0)
	assert(model.state.hour == stopped)
	press(panel,"返回全国图")
	assert(atlas.is_processing() and atlas.village_layer == null and atlas.atlas_ui.visible)
	atlas.visit(24)
	press(atlas.district.controls,"村民名册")
	assert(atlas.village_world == model and not atlas.district.controls.visible)
	press(atlas.village_panel,"返回柳溪村")
	assert(atlas.district.controls.visible)
	atlas.district.resident_requested.emit("lin_po")
	assert(atlas.village_panel.selected == "lin_po")
	atlas.close_village_register()
	assert(archive.save_atlas(atlas))
	var saved: Dictionary = model.state.duplicate(true)
	atlas.return_to_map()
	atlas.advance_time(3.75)
	assert(archive.load_atlas(atlas),archive.message)
	assert(atlas.village_world.state == saved and atlas.district.households.village_world == atlas.village_world)
	var payload := storage._read(path)
	var damaged := payload.duplicate(true)
	damaged.village.wardrobe.items[garment].at = "worn:wrong"
	assert(storage.write(damaged))
	# Test primary payload rejection directly, bypassing the deliberate backup fallback.
	archive._atlas = atlas
	var before: Dictionary = atlas.village_world.state.duplicate(true)
	assert(not archive.restore(damaged))
	assert(atlas.village_world.state == before)
	archive._atlas = null
	assert(archive.load_atlas(atlas) and "备份" in archive.message)
	payload.version = 1
	payload.erase("village")
	assert(storage.write(payload))
	assert(archive.load_atlas(atlas))
	assert(atlas.village_world.state.registered_hour == saved.hour and atlas.village_world.state.hour == saved.hour)
	var legacy: Dictionary = atlas.village_world.state.duplicate(true)
	assert(archive.save_atlas(atlas) and archive.load_atlas(atlas) and atlas.village_world.state == legacy)
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	atlas.free()
	var village := Village.new()
	village.setup(190)
	farmer = village.state.people.he_zhao
	farmer.place = "home_he"
	var daughter: Dictionary = village.state.people.he_miao
	daughter.place = "home_he"
	var hat := ""
	for key: String in village.state.wardrobe.items:
		var item: Dictionary = village.state.wardrobe.items[key]
		if item.kind == "布帽" and item.owner == farmer.id: hat = key
	assert(hat != "" and village.act(farmer.id,"give_" + hat + "_to_" + str(daughter.id)) == "")
	assert(village.act(daughter.id,"wear_" + hat) == "")
	assert(village.state.wardrobe.items[hat].owner == daughter.id and Clothes.valid(village.state))
	var winter: Dictionary = village.state.wardrobe.items
	village.state.temperature = -5.0
	village.state.hour = 30
	farmer.place = "home_he"
	Clothes.prepare_for_day(village.state)
	assert(farmer.dressed.has("winter") and winter[farmer.dressed.winter].at == "worn:he_zhao")
	print("PASS playable resident register, shared time, clothing ownership, district views, save recovery and legacy migration")
	quit()
