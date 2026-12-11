extends SceneTree

const Save = preload("res://campaign_save.gd")
const World = preload("res://world.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", message)

func fresh():
	var w := World.new()
	w.start_grain_campaign()
	return w

func _initialize() -> void:
	var base := World.new()
	check(base.grain_campaign.is_empty() and base.grain_actions().is_empty(), "普通八城规则保持独立")
	var world = fresh()
	check(world.valid_grain_campaign(world.grain_campaign), "可保存初始战役")
	check(world.grain_actions().has_all(["2_direct", "2_detour", "3_direct", "3_detour"]), "春季可选两城两路")
	check(world.send_grain(3, true) == "" and world.stores[0] == 1250, "出仓锁定货与脚粮")
	check(world.send_grain(3, false) != "" and world.stores[0] == 1250, "一队货只扣一次")
	var grain_issued: int = world.stores[0]
	check(world.dispatch([0,4,6], 0, 60, 2) == "", "军粮从同仓支出")
	check(world.stores[0] == grain_issued - world.army.grain, "军团不能复用在途货")
	world.next_month()
	check(world.grain_campaign.orders[0].step == 1 and world.grain_campaign.quarters[0][1] == 0, "谯县中转，未入受粮城")
	check(world.valid_grain_campaign(world.grain_campaign), "中转状态可存")
	world.owner[3] = 1
	world.next_month()
	check(world.grain_campaign.orders[0].status == "折返中", "受粮城失守，回程仍需时间")
	if world.battle != null:
		world.battle.done = true
		world.finish_battle()
	world.next_month()
	check(world.grain_campaign.orders[0].status == "退仓" and world.grain_campaign.quarters[0][1] == 0, "货退己仓，敌城不能签收")
	check(world.recall_grain() != "", "已退的仓单不能再折返")

	world = fresh()
	world.send_grain(3, true)
	world.next_month()
	world.owner[4] = 1
	world.next_month()
	check(world.grain_campaign.orders[0].status == "损失", "驻地失守记一笔损失")
	world = fresh()
	world.send_grain(2, false)
	check(world.recall_grain() == "" and world.stores[0] == 1388, "尚未离仓召回，仅扣脚粮")
	check(world.receive_atlas_grain(0, 100) and world.stores[0] == 1488, "接驳同仓")
	check(not world.receive_atlas_grain(0, 100) and world.stores[0] == 1488, "接驳按出发月去重")
	world.next_month()
	check(world.send_grain(3, true) == "", "季内允许运输")
	world.next_month()
	world.next_month()
	check(world.grain_campaign.orders.back().status == "签收", "季末当天签收算本季")
	check("停航" in world.grain_quote(3, false).reason and world.grain_quote(3, true).reason == "", "封一处渡口且有替代路线")

	world = fresh()
	world.next_month()
	world.next_month()
	world.send_grain(3, true)
	world.next_month()
	world.next_month()
	check(world.grain_campaign.orders[0].status == "迟到" and world.grain_campaign.quarters[1][1] == 0, "逾期有货无履约")
	world = fresh()
	for season in 4:
		var detour: bool = world.grain_quote(3, false).reason != ""
		check(world.send_grain(3, detour) == "", "受粮城一派车")
		world.next_month()
		if detour: world.next_month()
		check(world.send_grain(3, false) != "", "同季已签收不能再发")
		check(world.send_grain(2, false) == "", "受粮城二派车")
		world.next_month()
		if not detour: world.next_month()
	check(world.month == 12 and world.finished() and world.grain_campaign.result == "守住一州粮道", "四季八单、冬末守军余粮足，结算可达")
	check(world.valid_grain_campaign(world.grain_campaign), "终局可保存")
	check(world.grain_ledger().contains("8 号") and world.grain_ledger().contains("守粮实支"), "逐单与守军支出记载")
	var counted: Array = world.grain_campaign.opening_stocks.duplicate()
	for entry in world.grain_campaign.entries:
		counted[entry.city] += entry.delta
		check(counted[entry.city] == entry.balance, "逐笔账有库存余额")
	check(counted == world.stores, "四季收支与实际军仓相符")
	var snapshot: Array = world.stores.duplicate()
	world.next_month()
	check(world.month == 12 and world.stores == snapshot and world.send_grain(2, false) != "", "冬末封账")
	world = fresh()
	for i in 12: world.next_month()
	check(world.finished() and world.grain_campaign.result == "粮道未能保全", "未履约照常结算失败")
	world = fresh()
	world.send_grain(2, false)
	var invalid: Dictionary = world.grain_campaign.duplicate(true)
	invalid.orders[0].step = 9
	check(not world.valid_grain_campaign(invalid), "拒绝坏运单")
	office_succession()
	if failures == 0: print("PASS grain campaign accounting, roads, military stocks, receipts, recall and four seasons")
	quit(0 if failures == 0 else 1)

func office_succession() -> void:
	var world = fresh()
	var disk := Save.new("user://test_office_%d.save" % OS.get_process_id())
	check(world.grain_act("pledge_3") == "" and world.grain_act("pledge_2") != "", "立约只登记一份")
	check(world.grain_act("3_detour") == "", "老粮官签发去颍川的运单")
	world.next_month()
	var before: Array = world.stores.duplicate()
	check(world.grain_act("handover") == "", "在途可交印")
	check(world.stores == before and world.grain_campaign.orders[0].step == 1, "交接只移权限，货粮按原单")
	check(world.recall_grain() != "" and not world.grain_actions().has("recall"), "离任者无权调回在途粮")
	check(disk.save_world(world), "连同承诺和持印人存档")
	world = disk.load_world()
	check(world != null and world.grain_campaign.office.actor == World.FIRST_OFFICER, "读档恢复离任身份")
	world.next_month()
	var office: Dictionary = world.grain_campaign.office
	check(office.promise.status == "已履行" and office.promise.order_id == 1, "继任粮官用原单销约")
	check(office.promise.issuer == World.FIRST_OFFICER and office.promise.closed_by == World.HEIR, "旧承诺保留双方姓名")
	check(world.grain_campaign.orders[0].issuer == World.FIRST_OFFICER and world.grain_campaign.orders[0].closed_by == World.HEIR, "单据签发与结清可查")
	check(world.send_grain(2, false) != "" and world.grain_act("2_direct") != "", "原粮官无权发运")
	check(world.grain_act("switch_officer") == "" and world.grain_act("2_direct") == "", "接手继任者可调公粮")
	check(world.grain_actions().has("recall") and not world.grain_actions().has("handover"), "继任者接有粮权，交印不能重复")
	world.next_month()
	for season in range(1, 4):
		var detour: bool = world.grain_quote(3, false).reason != ""
		world.send_grain(3, detour)
		world.next_month()
		if detour: world.next_month()
		world.send_grain(2, false)
		world.next_month()
		if not detour: world.next_month()
	check(world.grain_campaign.result == "守住一州粮道" and world.grain_campaign.orders.size() == 8, "交接后四季账目连续，仍可通关")
	check(world.grain_ledger().contains("许宁凭 1 号单销约") and world.valid_grain_campaign(world.grain_campaign), "结局可查旧官立约和继任人回执")
	world = fresh()
	world.grain_act("pledge_2")
	for i in 3: world.next_month()
	check(world.grain_campaign.office.promise.status == "失约", "未运也有到期结论")
	world = fresh()
	world.send_grain(3, true)
	world.next_month()
	var legacy := disk.snapshot(world)
	legacy.grain_campaign.erase("office")
	for entry in legacy.grain_campaign.orders:
		entry.erase("issuer")
		entry.erase("closed_by")
	var resumed := disk.world_from(legacy)
	check(resumed != null and resumed.grain_campaign.office.holder == World.FIRST_OFFICER, "旧存档补上初任粮官")
	resumed.next_month()
	check(resumed.grain_campaign.orders[0].status == "签收" and resumed.grain_campaign.orders[0].closed_by == World.FIRST_OFFICER, "旧单迁移后按期入仓")
	var bad := disk.snapshot(resumed)
	bad.grain_campaign.office.holder = "unknown"
	check(disk.world_from(bad) == null, "身份无效的现版档拒绝载入")
	for ext in ["", ".bak"]:
		if FileAccess.file_exists(disk.slot.path + ext):
			DirAccess.remove_absolute(disk.slot.path + ext)
