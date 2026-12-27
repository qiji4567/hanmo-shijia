extends SceneTree

const Village = preload("res://life/village_world.gd")
var failed := false

func check(ok: bool, detail: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ",detail)

func _initialize() -> void:
	var v := Village.new()
	v.setup(190,2)
	check(v.state.people.gao_hu.place=="market" and v.state.people.gao_hu.daily_action=="work","更夫深夜值更")
	check(v.state.people.song_gui.activity=="安睡" and v.state.people.song_gui.place=="home_song","客栈通宵留客时掌柜也须就寝")
	v.setup(190,20)
	check(v.state.people.he_miao.activity=="安睡" and v.state.people.he_bo.activity=="安睡","孩童与长者早睡")
	check(v.state.people.song_qin.place=="entertainment","晚间乐舍仍有艺人当值")
	v.setup(190)
	check(v.state.people.gao_hu.activity=="安睡","更夫交班后白天补觉")
	check(v.state.hour == 10 and v.resident_ids().size() == 13 and v.state.households.size() == 5,"五户十三人的晨间户籍")
	check(v.state.people.he_zhao.place == "field" and v.state.people.lin_po.place == "market", "初看村民已在工作")
	var copy := Village.new()
	check(copy.restore(v.state) and copy.state == v.state, "初始村档可独立恢复")
	check(v.act("lin_qiao","move_he") == "", "车夫应邀投靠姐姐")
	check(v.state.hour == 10 and v.state.people.lin_qiao.home == "he" and v.state.people.lin_qiao.place == "home_he", "迁户不走钟")
	check(v.state.households.he.grain == copy.state.households.he.grain and v.state.people.lin_qiao.cash == copy.state.people.lin_qiao.cash,"迁户保留私财和两户粮仓")
	for item in v.state.wardrobe.items.values():
		if item.owner == "lin_qiao":
			check(item.at != "home_lin","原箱内的自有衣服迁入新户")
	check(v.act("lin_qiao","move_lin") != "", "同小时不能来回搬家")
	v.advance(1)
	check(v.state.people.lin_qiao.activity == "迁居" and v.actions("lin_qiao").has("move_lin"), "迁居花一工时，下一时辰可再行动")
	v.state.people.he_bo.illness = "风寒"
	v.state.people.he_bo.ill_days = 2
	var grain: int = v.state.households.he.grain
	var water: int = v.state.households.he.water
	check(v.act("he_zhao","care_he_bo") == "", "亲属可以带粮照护")
	check(v.state.households.he.grain == grain-1 and v.state.households.he.water == water-1, "照护真实扣家粮饮水")
	v.advance(13)
	check(v.state.people.he_bo.illness == "", "受照护者跨日康复")
	var old := Village.new()
	old.setup(190, 24*4500 + 10)
	check(old.state.events.is_empty() and old.state.people.lin_xiu.due_day > 4500 and old.state.people.he_miao.age_years == 9, "旧地图时刻立户不补发往年的事件")

	v.setup(190)
	copy.setup(190)
	var due: int = v.state.people.lin_xiu.due_day
	var span := maxi(35, due+2)*24
	v.advance(span)
	for i in range(0,span,6): copy.advance(mini(6,span-i))
	check(v.state == copy.state, "整月与分段每六时辰推进得到相同状态")
	check(v.state.deaths < 3 and v.resident_ids().size() >= 12,"缺省一家村可长期自主求食饮水")
	check(v.state.births == 1 and v.state.people.child_1.parents.has("lin_xiu") and v.state.people.child_1.parents.has("he_zhao"),"自然出生、双亲和身份可追溯")
	check(v.state.people.child_1.dressed.has("wrap") and v.state.people.child_1.place == "home_he","新生儿领家中襁褓并留在家中")
	check(copy.restore(v.state) and copy.state == v.state, "出生后的村档可恢复")

	var p: Dictionary = v.state.people.he_bo
	p.natural_end = floori(v.state.hour / 24.0) + 1
	p.cash = 19
	# Hold the elder and heir at home through this one night to isolate the estate transfer from wages.
	v.state.people.he_zhao.place = "home_he"
	v.state.people.he_zhao.busy_until = v.state.hour + 24
	p.busy_until = v.state.hour + 24
	var own_cash: int = v.state.people.he_zhao.cash
	var to_midnight := 24 - posmod(int(v.state.hour),24)
	check(copy.restore(v.state), "临终前存档可读")
	copy.advance(to_midnight)
	v.advance(to_midnight)
	check(v.state == copy.state, "跨日死生与继承在读档后重演")
	check(not p.alive and p.heir == "he_zhao" and v.state.people.he_zhao.cash == own_cash+19 and p.cash == 0, "遗产只从逝者交给继承人")
	check(v.state.deaths == 1 and v.state.births + 13 == v.resident_ids().size() + v.state.deaths,"在世与故人总数守恒")
	check(v.state.people.he_zhao.feeling.mood == "悲痛" and v.state.people.he_zhao.feeling.until > v.state.hour, "亲人离世后感受延续")
	check(v.actions("he_bo").is_empty() and v.resident_ids(true).has("he_bo") and not v.resident_ids().has("he_bo"), "故人留传记，退出活动演员")
	for item in v.state.wardrobe.items.values():
		check(item.owner != "he_bo","故人物品交接")
	check(copy.restore(v.state), "可保存含故人的家谱")
	v.advance(24)
	check(v.state.deaths == 1 and v.state.births == 1, "生死与继承均不重放")

	var child: Dictionary = v.state.people.child_1
	var day := floori(v.state.hour / 24.0)
	child.born_day = day + 1 - 3*Village.YEAR
	child.age_years = 2
	var wrap_id: String = child.dressed.wrap
	v.advance(24)
	check(child.age_years == 3 and child.job == "幼童" and not child.dressed.has("wrap"), "三岁归还襁褓")
	check(v.state.wardrobe.items[wrap_id].at == "home_he" and v.state.wardrobe.items[wrap_id].owner == "house:he", "襁褓实物回到家箱")
	var damaged := v.state.duplicate(true)
	damaged.people.child_1.parents = ["unknown"]
	check(not copy.restore(damaged), "亲缘断链拒收损坏档")
	damaged = v.state.duplicate(true)
	damaged.order.append("he_bo")
	check(not copy.restore(damaged), "不能凭重复户籍多出一人")
	damaged = v.state.duplicate(true)
	damaged.erase("wardrobe")
	check(not copy.restore(damaged), "衣物遗失不补发第二份")
	damaged = v.state.duplicate(true)
	damaged.season = 4
	check(not copy.restore(damaged), "坏季节不能进入演算")
	damaged.season = 0
	damaged.temperature = NAN
	check(not copy.restore(damaged), "非有限气温拒收")
	marriage_and_growth()
	food_and_water()
	clothing_loans()
	if not failed: print("PASS village clock, five households, shifts, migration, care, childbirth, illness, clothing loans, inheritance and consistent replay")
	quit(1 if failed else 0)

func clothing_loans() -> void:
	var v := Village.new()
	v.setup(190)
	var lender: Dictionary = v.state.people.he_zhao
	var borrower: Dictionary = v.state.people.lin_qiao
	var garment_count: int = v.state.wardrobe.items.size()
	lender.place = "home_he"
	borrower.place = "home_lin"
	var coat := ""
	for key: String in v.state.wardrobe.items:
		var item: Dictionary = v.state.wardrobe.items[key]
		if item.owner == lender.id and item.kind == "棉衣":
			coat = key
			break
	var worn_item: String = lender.dressed.coat
	check(not v.actions(lender.id).has("lend_" + worn_item + "_to_lin_qiao"),"身上穿着的衣物须先脱下才可借出")
	check(v.act(lender.id,"lend_" + coat + "_to_lin_qiao") == "","同村邻户之间可借棉衣")
	var item: Dictionary = v.state.wardrobe.items[coat]
	check(item.owner == lender.id and item.borrower == borrower.id and item.at == "home_lin","借出仅改变持有人和去处")
	check(v.act(borrower.id,"wear_" + coat) == "" and borrower.dressed.winter == coat and item.at == "worn:lin_qiao","借来的棉衣可穿，同一件实物仍由原主所有")

	var copy := Village.new()
	check(copy.restore(v.state) and copy.state == v.state,"借衣穿戴和物主跨存档保留")
	var damaged := v.state.duplicate(true)
	damaged.people.he_zhao.dressed.winter = coat
	check(not copy.restore(damaged),"同一件借衣不能在两个人身上")
	damaged = v.state.duplicate(true)
	damaged.wardrobe.items[coat].borrower = "unknown"
	check(not copy.restore(damaged),"借衣不可指向没有户籍的人")
	check(v.act(borrower.id,"return_" + coat) != "", "原主不在自己家时不能交还")
	v.advance(1)
	lender.place = "home_he"
	check(not v.actions(lender.id).has("wear_" + coat),"借出的棉衣不能从原主衣箱穿上")
	check(v.act(borrower.id,"remove_" + coat) == "" and item.at == "home_lin","脱下借衣放回借用者衣箱")
	v.advance(1)
	v.state.people.lin_po.place = "home_lin"
	check(not v.actions(borrower.id).keys().any(func(action: String): return action.begins_with("lend_" + coat) or action.begins_with("give_" + coat)),"不能转借或赠出借来的衣物")
	check(v.act(borrower.id,"move_he") == "" and item.at == "home_he" and item.owner == lender.id,"迁户时借衣仍跟随持有人")
	v.advance(1)
	lender.place = "home_he"
	check(v.act(borrower.id,"return_" + coat) == "","可从迁居后的衣箱原物归还")
	check(not item.has("borrower") and item.at == "home_he" and item.owner == lender.id and v.state.wardrobe.items.size() == garment_count,"归还清掉借用人且不生成新衣")
	check(copy.restore(v.state),"归还后的存档可读")

	for dead_id in ["he_zhao","lin_qiao"]:
		check(v.restore(copy.state),"同一份归还后的村档可反复恢复")
		lender = v.state.people.he_zhao
		borrower = v.state.people.lin_qiao
		lender.place = "home_he"
		borrower.place = "home_he"
		borrower.busy_until = v.state.hour
		check(v.act(lender.id,"lend_" + coat + "_to_lin_qiao") == "","原物归还后可再借出")
		check(v.act(borrower.id,"wear_" + coat) == "","归还再借后能穿原来的衣物")
		v._die(v.state.people[dead_id],"病殁")
		item = v.state.wardrobe.items[coat]
		var next_owner: String = lender.heir if dead_id == lender.id else lender.id
		check(not item.has("borrower") and item.owner == next_owner and item.at == "home_" + str(v.state.people[next_owner].home),"当事人身故时归还原主或转入其遗产")
		check(not borrower.dressed.has("winter") and Village.new().restore(v.state),"身故后借衣无重影且村档可读")

func marriage_and_growth() -> void:
	var w := Village.new()
	w.setup(190)
	w.advance(24*14)
	check(w.state.people.lin_qiao.spouse == "song_qin", "纯旁观时双向有意的旧识也会成家")
	w.setup(190)
	w.act("lin_qiao","withdraw_wish")
	w.advance(24*14)
	check(w.state.people.lin_qiao.spouse == "" and "song_qin" in w.state.people.lin_qiao.declined, "自主生活会尊重曾经明确的拒绝")
	# Choose a real generated seed whose first day meets the ordinary conception condition.
	var family_seed := 0
	for seed_value in range(1,12000):
		if posmod(("%s|song_qin|新孕|1" % seed_value).hash(),720) == 0:
			family_seed = seed_value
			break
	check(family_seed != 0, "存在可重演的成家样局")
	w.setup(family_seed)
	check(w.actions("lin_qiao").has("marry_song_qin"), "熟悉且双方有意才可成家")
	check(w.act("song_qin","withdraw_wish") == "" and w.act("lin_qiao","marry_song_qin") != "", "任一方可撤回婚意")
	w.advance(1)
	check(w.act("song_qin","wish_lin_qiao") == "", "本人可重新表达心意")
	w.advance(1)
	var stocks: Array = [w.state.households.song.grain,w.state.households.lin.grain,w.state.people.lin_qiao.cash,w.state.people.song_qin.cash]
	var headcount := w.resident_ids().size()
	check(w.act("lin_qiao","marry_song_qin") == "", "真实村民在现有住处成婚")
	check(w.state.people.lin_qiao.spouse == "song_qin" and w.state.people.song_qin.spouse == "lin_qiao" and w.state.people.lin_qiao.home == "song","双方户籍互认并同住")
	check(stocks == [w.state.households.song.grain,w.state.households.lin.grain,w.state.people.lin_qiao.cash,w.state.people.song_qin.cash] and headcount == w.resident_ids().size(),"婚配不搬公粮，不生成人或财物")
	check(w.act("lin_qiao","marry_song_qin") != "", "婚姻不可重复登记")
	w.advance(12)
	check(w.state.people.song_qin.due_day == 271 and w.state.people.song_qin.expecting_with == "lin_qiao", "新家庭自然进入有双亲记录的孕期")
	var copy := Village.new()
	check(copy.restore(w.state) and copy.state.people.song_qin.spouse == "lin_qiao", "结亲和孕期可续档")

	w.setup(190)
	var child: Dictionary = w.state.people.he_miao
	child.born_day = 1 - Village.YEAR * 18
	child.age_years = 17
	check(not w.actions("he_miao").has("visit_du_yan"), "未成年人无结亲操作")
	w.advance(14)
	check(child.age_years == 18 and child.job == "农人", "新一代成年后才有独立工作")
	# Both work inside the village. Meet during three available days, then each speaks for themself.
	var visits := 0
	for h in range(24*12):
		if w.actions("he_miao").has("visit_du_yan"):
			w.act("he_miao","visit_du_yan")
			visits += 1
			if visits >= 3: break
		w.advance(1)
	w.advance(1)
	check(visits == 3 and w.act("he_miao","wish_du_yan") == "", "跨日往来使下一代可以表明婚意")
	check(w.act("he_miao","marry_du_yan") != "", "单方愿意不能直接结婚")
	check(w.act("du_yan","wish_he_miao") == "", "对方需要自行作决定")
	w.advance(1)
	check(w.act("he_miao","marry_du_yan") == "", "成长后的村民可与新结识的人成家")
	w.setup(190)
	w.state.households.lin.capacity = 2
	w.state.households.song.capacity = 3
	check(not w.actions("lin_qiao").has("marry_song_qin"), "两边宅院满员不能硬塞一户")
	for pair in [["song_qin","song_yun"],["lin_qiao","lin_po"],["du_yan","du_qing"]]:
		w.state.people[pair[0]].familiarity[pair[1]] = 6
		w.state.people[pair[0]].marriage_wish = pair[1]
		w.state.people[pair[1]].marriage_wish = pair[0]
		check(not w.actions(pair[0]).has("marry_" + pair[1]), "母子、同胞、姨甥不得婚配")

func food_and_water() -> void:
	var w := Village.new()
	w.setup(190)
	w.state.economy.well_count = 0
	w.state.economy.well_water = 0
	for house in w.state.households.values(): house.water = 0
	w.advance(30)
	var farmer: Dictionary = w.state.people.he_zhao
	check(farmer.alive and farmer.get("drought_hours",0) > 0, "短期断水会留下持续时间，可挽回")
	var dry := w.state.duplicate(true)
	w.state.households.he.water = 20
	check(w.act("he_zhao","daily_drink") == "", "复水后本人可饮水")
	w.advance(1)
	check(farmer.alive and farmer.drought_hours == 0 and farmer.death_cause == "", "喝到水终止连续缺水")
	check(w.restore(dry), "断井途中读回")
	var again := Village.new()
	check(again.restore(dry), "另一份断井记录可恢复")
	w.advance(240)
	again.advance(103)
	again.advance(137)
	farmer = w.state.people.he_zhao
	check(not farmer.alive and farmer.death_cause == "因缺水去世" and farmer.died_hour > int(dry.hour), "长期断井后记明确缺水死因")
	check(w.state == again.state and w.resident_ids().size() + w.state.deaths == Village.FOUNDERS.size() + w.state.births, "途中读回后死亡继承和人数可重演")
	check(again.restore(w.state), "灾年身后户籍可保存")

	w.setup(190)
	w.state.economy.plots = 0
	w.state.economy.field_grain = 0
	w.state.economy.grain = 0
	for house in w.state.households.values(): house.grain = 0
	w.advance(40)
	check(w.state.people.he_zhao.alive and w.state.people.he_zhao.get("hungry_hours",0) > 0, "粮荒初期尚可补救")
	var hungry := w.state.duplicate(true)
	w.state.households.he.grain = 5
	check(w.act("he_zhao","daily_eat") == "", "重新到粮后可以进食")
	w.advance(1)
	check(w.state.people.he_zhao.hungry_hours == 0, "进食打断连续饥饿")
	w.restore(hungry)
	w.advance(280)
	check(not w.state.people.he_zhao.alive and w.state.people.he_zhao.death_cause == "因断粮去世", "无田无公私存粮，有水也会因断粮亡故")
