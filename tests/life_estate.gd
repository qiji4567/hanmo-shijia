extends SceneTree

const Estate = preload("res://life/estate.gd")
var failed := false

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ", message)

func deliver_all(estate) -> void:
	for person in estate.TENANTS:
		check(estate.act(person, "deliver"), "三户各自同意送租")

func stock(estate) -> int:
	var total := int(estate.state.warehouse) + int(estate.state.spent) + int(estate.state.wages)
	for amount in estate.state.grain.values():
		total += int(amount)
	return total

func _initialize() -> void:
	var estate := Estate.new()
	estate.setup(190, true)
	check(estate.actors().size() == 5 and estate.actions("陌生人").is_empty(), "五人可接手")
	check(not estate.describe("ahe").contains("陆宁私有冬粮"), "阿禾知道自己家的口粮")
	check(estate.act("scribe", "copy") and estate.act("ahe", "witness"), "见证与庄账")
	deliver_all(estate)
	check(estate.act("keeper", "handover") and not estate.act("keeper", "honor"), "交钥后原管事失去粮权")
	check(estate.state.grain.scribe == 2 and estate.state.warehouse == 4, "公私分账")
	check(estate.act("scribe", "honor") and not estate.act("ahe", "gift"), "只有私粮所有人可以垫付")
	check(estate.act("scribe", "gift") and not estate.act("scribe", "gift"), "垫粮不重复")
	var resumed := Estate.new()
	resumed.state = JSON.parse_string(JSON.stringify(estate.state))
	check(resumed.act("scribe", "repair") and not resumed.act("scribe", "repair"), "交接后拨粮修屋一次")
	check(resumed.state.grain.scribe == 0 and resumed.state.grain.ahe == 1 and stock(resumed) == 8, "四租加二私粮修屋")
	check(resumed.act("scribe", "overwinter") and resumed.act("scribe", "clear"), "春日回访")
	check(resumed.state.leaves == 4 and resumed.describe("").contains("屋顶完好"), "有足够劳力保桑")

	estate.setup(190, true)
	deliver_all(estate)
	check(estate.act("keeper", "honor") and estate.act("keeper", "overwinter"), "缓修过冬")
	check(estate.state.grain.scribe == 2 and estate.state.leaks == 2 and estate.state.warehouse == 4, "缓修保住冬储")

	var layouts := {}
	var found_wet := false
	var found_dry := false
	for seed_value in range(1, 256):
		estate.setup(seed_value, true)
		layouts[estate.layout_summary()] = true
		if not estate.state.host or not estate.state.lowland or not estate.state.labor_market:
			continue
		deliver_all(estate)
		check(estate.act("", "advance") and estate.state.stage == "dispute", "缺乏凭据的管事照常索租")
		check(estate.act("ahe", "move") and estate.act("lin", "refuse"), "迁居与拒交")
		check(estate.state.unsettled.size() == 2 and estate.state.grain.ahe == 1, "携粮带走，争执留账")
		estate.act("keeper", "overwinter")
		var saved := estate.state.duplicate(true)
		estate.act("scribe", "clear")
		check(estate.state.flooded == estate.state.heavy_rain, "留村两人，洼地遇雨积水")
		found_wet = found_wet or estate.state.flooded
		found_dry = found_dry or not estate.state.flooded
		estate.state = saved
		check(estate.act("scribe", "hire") and not estate.act("scribe", "hire"), "庄仓雇工一次")
		check("可雇一名" not in estate.layout_summary(), "短工受雇后不会重复招募")
		estate.act("scribe", "clear")
		check(not estate.state.flooded and estate.state.wages == 1 and stock(estate) == 8, "补雇一人清沟防涝")
		if found_dry and found_wet:
			break
	check(layouts.size() > 1 and found_dry and found_wet, "布局和当季雨势有差异")

	estate.setup(191, true)
	deliver_all(estate)
	estate.act("keeper", "demand")
	check(estate.act("ahe", "mediate") and estate.act("lin", "pay"), "可找人说和或自愿补租")
	check(estate.state.credited == 1 and estate.state.warehouse == 5 and stock(estate) == 8, "各户支出分开记")
	for with_story in [false, true]:
		estate.setup(190, with_story)
		for i in range(16):
			estate.act("", "advance")
		check(estate.state.stage == "village" and estate.state.day > 0, "旁观可走完秋冬春并继续生活")
		check(estate.state.copied == with_story, "普通年景不生成旧约")
		check(stock(estate) == (8 if with_story else 11), "两种开局存量守恒")
	if not failed:
		print("PASS estate witness, ownership, succession, disputed rent, drainage and ordinary days")
	quit(1 if failed else 0)
