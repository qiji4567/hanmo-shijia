extends SceneTree

const World = preload("res://world.gd")
const CampaignSave = preload("res://campaign_save.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var path := "user://campaign_test_%d.save" % OS.get_process_id()
	for ext in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + ext):
			DirAccess.remove_absolute(path + ext)
	var disk := CampaignSave.new(path)
	assert(not disk.available() and disk.load_world() == null)
	var world := World.new()
	world.player = 1
	world.owner[3] = 1
	world.child_age = 21
	world.training = 3
	world.appointed = true
	world.married = true
	world.marriage_month = 0
	world.births = 1
	assert(world.dispatch([1, 3, 4], 2, 60, 3).is_empty())
	world.next_month()
	assert(world.army.step == 1 and world.battle == null)
	assert(disk.save_world(world) and disk.available())
	var marching := disk.load_world()
	assert(marching != null and marching.army == world.army)
	assert(marching.married and marching.appointed and marching.training == 3 and marching.child_age == 21)
	marching.next_month()
	world.next_month()
	assert(world.battle != null and marching.battle.hostile == world.battle.hostile)
	world.battle.clash(0, 1)
	assert(disk.save_world(world))
	var fighting := disk.load_world()
	assert(fighting.battle.round_no == 2 and fighting.battle.enemy_lane == world.battle.enemy_lane)
	assert(fighting.battle.cavalry_charge and fighting.battle.last_report == world.battle.last_report)
	for i in 4:
		world.battle.clash(i % 3, 0)
		fighting.battle.clash(i % 3, 0)
	assert(fighting.battle.done and fighting.battle.friendly == world.battle.friendly)
	assert(fighting.battle.control_points == world.battle.control_points)
	assert(disk.save_world(fighting))
	var pending := disk.load_world()
	var replay := disk.load_world()
	pending.finish_battle()
	pending.finish_battle()
	replay.finish_battle()
	world.finish_battle()
	assert(pending.owner == world.owner and pending.stores == world.stores and pending.soldiers == world.soldiers)
	assert(pending.merits == world.merits and replay.merits == pending.merits)
	assert(disk.save_world(pending) and disk.load_world().battle == null)

	var raw := disk.slot._read(path)
	raw.version = 1
	raw.erase("grain_campaign")
	assert(disk.restore(raw))
	raw.owner = [-1]
	assert(not disk.restore(raw))
	raw = disk.slot._read(path + ".bak")
	raw.army.step = 100
	assert(not disk.restore(raw))
	raw = disk.slot._read(path + ".bak")
	raw.battle.friendly = []
	assert(not disk.restore(raw))

	var damaged := FileAccess.open(path, FileAccess.WRITE)
	damaged.store_string("truncated")
	damaged.close()
	assert(disk.load_world().battle.done and "备份" in disk.message)

	world = World.new()
	world.start_grain_campaign()
	assert(world.send_grain(3, true).is_empty())
	world.next_month()
	assert(disk.save_world(world))
	var caravan := disk.load_world()
	assert(caravan.grain_campaign == world.grain_campaign and caravan.stores == world.stores)
	caravan.next_month()
	world.next_month()
	assert(caravan.stores == world.stores and caravan.grain_campaign == world.grain_campaign)
	assert(disk.save_world(caravan))
	for i in 2:
		var arrived := disk.load_world()
		assert(arrived.grain_campaign == caravan.grain_campaign and arrived.stores == caravan.stores)

	var winter := World.new()
	winter.start_grain_campaign()
	winter.month = 12
	winter.grain_campaign.atlas_supply = {"month": 12}
	assert(disk.save_world(winter))
	for i in 2:
		var restored_winter := disk.load_world()
		assert(restored_winter != null and disk.message == "已读取上次存档")
		assert(restored_winter.month == 12 and restored_winter.stores == winter.stores)
		assert(restored_winter.grain_campaign.atlas_supply == {"month": 12})
		assert(not restored_winter.receive_atlas_grain(12, 100))
		assert(restored_winter.grain_campaign.atlas_receipts.is_empty())
		assert("逾期粟米一批留在洛阳" in restored_winter.grain_ledger())
	var invalid_winter := disk.snapshot(winter)
	invalid_winter.month = 11
	assert(not disk.restore(invalid_winter))

	for ext in ["", ".bak"]:
		DirAccess.remove_absolute(path + ext)
	print("PASS campaign save, restored march, battle rounds, one-time settlement, legacy slot, backup and grain transfers")
	quit()
