extends SceneTree

const World = preload("res://world.gd")
const Save = preload("res://campaign_save.gd")
const PostRoads = preload("res://atlas/post_roads.gd")
var failed := false

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL ", message)
		failed = true

func fresh():
	var w := World.new()
	w.start_grain_campaign()
	return w

func _initialize() -> void:
	var w = fresh()
	check(w.grain_act("report") == "", "记录梁国来使的见闻日期")
	check(w.grain_act("aid") == "" and w.stores[0] == 1500 and w.stores[6] == 500, "梁仓实借、许县实收")
	check(w.grain_act("aid") != "" and w.grain_ledger().contains("1 月见闻：当时仓内有粮 600 石"), "旧讯保留当时数量，不能重复借出")
	check(w.grain_act("repay") == "" and w.stores[0] == 1390 and w.stores[6] == 610, "本息从许县一次回到梁仓")
	check(w.grain_act("repay") != "", "已偿粮援不能再还")
	w = fresh()
	w.grain_act("aid")
	w.grain_act("pass")
	w.send_grain(3, false)
	w.grain_act("repudiate")
	check("封渡" in w.grain_summary(), "盟方失信封渡原因可读")
	w.next_month()
	check(w.grain_campaign.orders.back().status == "退仓", "已签未过渡的货停止前进")
	check(w.grain_quote(3, false).reason.contains("封渡") and w.send_grain(3, true) == "", "被封直路仍有备用路线")
	w.next_month()
	w.next_month()
	check(w.grain_campaign.quarters[0][1] == 120, "绕谯县仍可按季到货")
	check(w.grain_act("pass") != "", "失信失去再租资格")
	w = fresh()
	w.grain_act("aid")
	w.next_month()
	w.next_month()
	check(w.grain_campaign.affairs.debt == "已偿" and w.stores[6] == 610, "到期从实仓清偿一次")
	w = fresh()
	w.next_month()
	w.next_month()
	w.next_month()
	check("停航" in w.grain_quote(3, false).reason, "普通局原有汛期")
	w.grain_act("pass")
	check(w.grain_quote(3, false).reason == "", "按约租得渡船可提前过汛")
	w.next_month()
	w.next_month()
	check(w.grain_quote(3, false).reason.contains("检修") and w.grain_quote(3, true).reason == "", "期满还船检修，原线路关闭一月")
	w.next_month()
	w.next_month()
	w.next_month()
	check(w.grain_quote(3, false).reason == "", "渡船检修后恢复日常路线")

	w = fresh()
	w.next_month()
	w.next_month()
	w.soldiers[3] = 1
	check(w.grain_act("truce") == "", "双方可订明期限的停战")
	check("停战" in w.dispatch([3, 1], 0, 60, 2), "停战期玩家不能进攻对方")
	w.invade(1, 3)
	check(w.owner[3] == 0, "敌方不可直接攻入停战城")
	w.next_month()
	w.next_month()
	check(w.owner[3] == 0, "第四月 AI 也遵守停战")
	w.invade(1, 3)
	check(w.owner[3] == 1, "停战期满可恢复争夺")

	var disk := Save.new()
	w = fresh()
	# Stage a larger home garrison using the existing recruitment action.
	for i in 4:
		w.act("募兵", 0)
	check(w.grain_act("pass") == "", "五月借船给军团过渡")
	check(w.dispatch([0,3,1], 2, 80, 1) == "", "仅携一月粮出征")
	check(not w.grain_actions().has("intercept"), "须先行至中转处")
	w.next_month()
	var before: int = w.stores[1]
	check(w.army.grain == 0 and w.army.step == 1, "同一军团已耗尽首月口粮")
	check(w.grain_act("intercept") == "", "截下一程敌仓的真实军需")
	var captured: int = w.army.grain
	check(captured == before - w.stores[1] and captured == w.monthly_ration(w.army.force, w.army.leader), "扣敌仓与入军团守恒")
	var resumed := disk.world_from(disk.snapshot(w))
	check(resumed != null and resumed.grain_act("intercept") != "" and resumed.army.grain == captured, "读档不重复截同一车")
	w = resumed
	w.next_month()
	check(w.battle != null and w.battle.control_points[1] == 1 and w.army.grain == 0, "同一军团利用截粮继续攻城，守军初始阵地受影响")
	# Keep both wings fighting all five rounds while the stronger centre holds.
	var extended := disk.world_from(disk.snapshot(w))
	extended.battle.friendly.assign([120, 450, 120])
	extended.battle.hostile.assign([120, 160, 120])
	while not extended.battle.done:
		extended.battle.clash(1, 1)
	var restored_battle := disk.world_from(disk.snapshot(extended))
	check(extended.battle.control_points[1] == 6 and restored_battle != null
		and restored_battle.battle.control_points == extended.battle.control_points, "截粮额外阵地可随已打完的会战读回")
	while w.battle != null and not w.battle.done:
		w.battle.clash(w.battle.enemy_lane, 1)
	check(w.battle.won, "实打会战胜利")
	var defenders: int = w.army.defenders_at_contact
	w.finish_battle()
	w.finish_battle()
	var cases: Array = w.grain_campaign.affairs.battles
	check(cases.size() == 1 and cases[0].enemy_loss + cases[0].disarmed == defenders, "战伤和解甲人数守恒，会战只结算一次")
	var postwar := disk.snapshot(w)
	var farmlands: int = w.fields[1]
	var stock: int = w.stores[1]
	check(w.grain_act("relief_1") == "" and w.fields[1] == farmlands + 1 and w.stores[1] == stock - 60, "赈粮复耕有实际代价")
	w = disk.world_from(disk.snapshot(w))
	check(w.grain_act("relief_1") != "" and w.grain_act("keep_1") != "", "读档不能二次处置")
	w = disk.world_from(postwar)
	check(w.grain_act("keep_1") == "" and w.stores[1] == stock and w.fields[1] == farmlands, "可保留军粮")
	w = disk.world_from(postwar)
	while w.month < 12:
		w.next_month()
	check(not w.finished() and w.grain_actions().has("keep_1"), "冬末允许先看完会战后果")
	var roads := PostRoads.new()
	roads.campaign_world = w
	var late_trip := roads.load_cargo(roads.quote("柳溪村", "洛阳", 0, 1, 100))
	check(late_trip.cargo == "粟米" and not late_trip.has("collect_month"), "冬末继续民运但不新开军粮接驳")
	roads.receive(late_trip)
	check(w.grain_campaign.atlas_supply.is_empty() and disk.world_from(disk.snapshot(w)) != null,
		"冬末民运回执不会破坏战役存档")
	w.next_month()
	check(w.finished() and w.month == 12 and w.grain_campaign.affairs.battles[0].decision.contains("冬末"), "冬末留粮封仓，不额外推演一月")
	var damaged := disk.snapshot(w)
	damaged.grain_campaign.affairs.debt_start = 120
	check(disk.world_from(damaged) == null, "拒绝坏协定期限")
	var legacy := disk.snapshot(fresh())
	legacy.grain_campaign.erase("affairs")
	w = disk.world_from(legacy)
	check(w != null and w.grain_campaign.affairs.battles.is_empty() and w.grain_actions().has("aid"), "既有粮道档迁入可选外交")
	ferry_crossings()
	if not failed: print("PASS dated reports, passage, aid, reciprocal truce, raid then siege and one-time relief")
	quit(1 if failed else 0)

func ferry_crossings() -> void:
	var w = fresh()
	for i in 2: w.next_month()
	var stores_before: Array = w.stores.duplicate()
	check("第 4 月" in w.dispatch([2,0,3,1], 0, 40, 3) and w.stores == stores_before, "军议按实际抵达渡口的月份估算")
	w.next_month()
	check("停航" in w.dispatch([0,3,1], 0, 40, 2), "四月无船，许县不能渡河到颍川")
	check("停航" in w.dispatch([3,0,2,6], 0, 40, 3), "反向过同一渡口也受阻")
	var ui = load("res://main.tscn").instantiate()
	ui.world = w
	ui.playing = true
	ui.draft()
	ui.route_click(3)
	check(ui.path == [0] and "停航" in ui.notice, "军议点击封渡提前显示原因")
	for city in [4,3,1]:
		ui.route_click(city)
	check(ui.path == [0,4,3,1] and ui.notice == "", "可直接在军议改经谯县陆路")
	ui.free()
	check(w.dispatch([0,4,3,1], 0, 40, 3) == "", "备用陆路实际可派兵")
	for i in 3: w.next_month()
	check(w.battle != null and w.battle.target == 1, "陆路三月抵达汝南")

	w = fresh()
	w.grain_act("aid")
	check(w.dispatch([4,0,3,1], 0, 40, 3) == "", "按当前渡况可行的三段路线")
	w.next_month()
	var returned: int = w.army.grain
	var force: int = w.army.force
	var old_garrison: int = w.soldiers[0]
	check(w.army.step == 1 and returned > 0, "车马和余粮已到许县")
	w.grain_act("repudiate")
	w.next_month()
	check(w.army.is_empty() and w.battle == null and "封渡" in w.log_text, "途中封渡前驻军收回")
	check(w.soldiers[0] == old_garrison + force, "遇封退到同岸己城，兵数守恒")
	var refunds := 0
	for row in w.grain_campaign.entries:
		if row.purpose == "收回军团余粮" and row.city == 0:
			refunds += int(row.delta)
	check(refunds == returned, "余粮在当前城入一次账，未行的路段不再耗粮")
