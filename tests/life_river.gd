extends SceneTree

const River = preload("res://life/river.gd")
var failed := false


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ", message)


func settle_spring(river: RefCounted) -> void:
	for shift in 8:
		if river.state.stage == "evening":
			break
		check(river.act("", "advance"), "旁观也可推进到春季交割")
		check(river.state.warehouse + river.state.overland + river.state.aboard + river.state.delivered == 2, "在途货物守恒")
	check(river.state.stage == "evening", "如期结算")
	check(river.state.keeper_coin + river.state.fisher_coin == 1, "补偿有付有收")
	check(river.state.boat_pay + river.state.freight_escrow == 2, "船钱有据可查")


func _initialize() -> void:
	var river := River.new()
	river.setup(190, true)
	var initial := river.state.duplicate(true)
	check(river.actors().size() == 3 and river.actions("stranger").is_empty(), "三户接手权")
	check(not river.act("", "high") and not river.act("boat", "offer"), "非资产持有人不能直接搬货或付钱")
	check(river.state == initial, "越权不能改账")
	settle_spring(river)
	check(river.state.on_time == 2 and river.state.fisher_coin == 1 and river.state.reeds == 1, "一钱保交期")
	river.act("", "advance")
	check(river.state.fish == 1 and not river.act("fisher", "autumn"), "同一片芦滩只能起秋鱼一次")

	river.setup(190, true)
	check(river.act("keeper", "offer"), "付钱需先协商")
	check(river.state.fisher_coin == 0 and not river.act("boat", "accept"), "准许前不转钱")
	check(river.act("fisher", "protect"), "渔户可以拒绝")
	river.act("boat", "advance")
	# Exercise an actual JSON round trip between the first and second working shift.
	var restored := River.new()
	restored.state = JSON.parse_string(JSON.stringify(river.state))
	settle_spring(restored)
	check(restored.state.on_time == 1 and restored.state.warehouse == 1 and restored.state.boat_pay == 1, "绕行高埠欠一船")
	check("下游签收" not in restored.describe("fisher"), "渔户只知当地见闻")
	restored.act("", "advance")
	check(restored.state.warehouse == 0 and restored.state.delivered == 2 and restored.state.boat_pay == 2 and restored.state.on_time == 1, "迟货另班补交")
	restored.act("", "advance")
	check(restored.state.fish == 2, "护芦次季多得鱼")

	river.setup(191, true)
	settle_spring(river)
	check(river.state.on_time == 2 and river.state.reeds == 2 and river.state.fisher_coin == 0, "两队高埠保住芦带")
	river.setup(192, true)
	check(not river.actions("keeper").has("offer"), "低水时不可安排近埠")
	check("在旧埠并装两船" not in river.describe("keeper"), "低水时不提示无法使用的旧埠")
	river.act("", "advance")
	check("正走高埠" in river.describe("") and "清芦" not in river.describe(""), "定下路线后只显示当前工班")
	settle_spring(river)
	check(river.state.on_time == 1 and river.state.reeds == 2, "水深约束装船")
	river.setup(190, true)
	river.act("keeper", "offer")
	river.act("fisher", "waive")
	settle_spring(river)
	check(river.state.on_time == 2 and river.state.keeper_coin == 1, "渔户可自愿免偿")
	river.setup(190, true)
	river.act("boat", "defer")
	river.act("", "advance")
	check(river.state.on_time == 0 and river.state.delivered == 1 and river.state.freight_escrow == 1, "延到次班仍有高埠运力限制")
	river.act("", "advance")
	check(river.state.delivered == 2 and river.state.warehouse == 0 and river.state.day == 3, "余货依运力补完")
	river.setup(190, false)
	check(not river.actions("keeper").has("offer"), "无订单无委托")
	river.act("", "advance")
	check(river.state.day == 2 and river.state.warehouse == 2 and river.state.freight_escrow == 0, "寻常生活持续且无重复交割")
	river.act("fisher", "autumn")
	check(river.state.fish == 2, "无剧本亦能跨季")
	river.setup(193, true)
	check("邻居" in river.layout_summary() and "共同" in river.layout_summary(), "种子可以生成邻户共管")
	river.act("keeper", "offer")
	river.act("fisher", "accept")
	check(river.state.stage == "co_owner" and river.state.keeper_coin == 1 and river.state.reeds == 2, "一户同意不能清理共管芦段或交钱")
	var parley := river.state.duplicate(true)
	check(not river.act("keeper", "allow_reeds") and river.act("boat", "veto_reeds"), "另一户可以否决")
	settle_spring(river)
	check(river.state.reeds == 2 and river.state.fisher_coin == 0, "否决后改道并保留补偿")
	river.state = JSON.parse_string(JSON.stringify(parley))
	river.act("boat", "allow_reeds")
	settle_spring(river)
	check(river.state.reeds == 1 and river.state.fisher_coin == 1 and river.state.on_time == 2, "二户同意后受偿、发船")
	var families: Dictionary = river.state.households
	check("木匠" in river.describe("boat") and not river.act("keeper","repay"), "借款有具体缘由且不能替船户划款")
	check(river.act("boat", "repay") and not river.act("boat", "repay"), "修船债只付一次")
	check(river.state.keeper_coin == 1 and river._purse("boat", families) == 1, "船钱转回垫款人")

	river.setup(194, false)
	check(not river.act("boat","repay"), "无钱不能还款")
	check(river.act("boat","work_cash"), "摆渡收钱")
	families = river.state.households
	check(families.food.boat == 1 and river._purse("boat", families) == 1, "渡客收一钱同时消耗一份家粮")
	river.act("boat","repay")
	river.act("fisher","work_food")
	check(families.food.fisher == 2 and families.food.boat == 2 and families.food.keeper == 2, "撒网得粮，其余两户自主谋生")
	for i in 3:
		river.act("fisher","work_cash")
	check(families.food.fisher == 0 and families.spent.fisher == 1 and families.earned.fisher == 4, "无存粮时用工钱购食")
	check(river.state.warehouse == 2 and river.state.reeds == 2, "日常口粮和货单、跨季芦带分账")
	var legacy := river.state.duplicate(true)
	legacy.erase("households")
	river.state = legacy
	check(river.act("", "advance") and river.state.households.food.has("keeper"), "旧版样局能继续谋生")
	if not failed:
		print("PASS river households, dock rights, freight accounting, saved shifts and autumn fish")
	quit(1 if failed else 0)
