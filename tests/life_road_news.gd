extends SceneTree

const Road = preload("res://life/road_news.gd")

func _initialize() -> void:
	call_deferred("run")

func press(panel: Node, title: String) -> void:
	for button in panel.find_children("*", "Button", true, false):
		if button.text == title and not button.disabled:
			button.pressed.emit()
			return
	assert(false, "找不到按钮 " + title)

func run() -> void:
	var road := Road.new()
	road.setup(190, true)
	assert(road.state.km == 16 and road.state.hours == 4)
	assert("缺粟两份" in road.describe("seller") and "早市另购" not in road.describe("seller"))
	assert("早市另购" in road.describe("buyer"))
	assert(not road.act("buyer", "cart_one"))
	assert(road.act("", "advance") and road.state.cart == 2)
	var resumed := Road.new()
	resumed.state = JSON.parse_string(JSON.stringify(road.state))
	assert(resumed.act("", "advance"))
	assert(resumed.state.hour == 39 and resumed.state.sold == 1 and resumed.state.inn == 1)
	assert(resumed.state.seller_cash == 4 and resumed.state.buyer_cash == 6)
	assert(not resumed.act("buyer", "cart_two"))
	assert(resumed.act("seller", "advance") and resumed.state.village == 1 and resumed.state.inn == 0)
	assert(resumed.state.spoiled == 1)

	road.setup(190, true)
	assert(road.act("seller", "cart_two") and road.act("", "advance"))
	assert(road.state.inn == 1 and road.state.city == 2)
	assert(not road.act("porter", "sell_at_stall"))
	assert(road.act("seller", "sell_at_stall"))
	assert(road.state.hour == 40 and road.state.inn == 0 and road.state.phase == "rest")
	assert(road.state.stall_receipt == {"hour": 39, "grain": 1, "paid": 1})
	assert(road.state.sold == 2 and road.state.city == 2 and road.state.seller_cash == 5 and road.state.buyer_cash == 6)
	resumed.state = JSON.parse_string(JSON.stringify(road.state))
	assert(not resumed.act("seller", "sell_at_stall") and resumed.state.seller_cash == 5)

	road.setup(191, true)
	assert(road.state.hours == 5)
	assert(road.act("seller", "check") and road.state.hour == 36 and road.state.reported == 1)
	assert(road.state.seller_cash == 1 and road.state.porter_cash == 1)
	assert(road.act("seller", "cart_one") and road.state.village == 2)
	assert(road.act("", "advance") and road.state.hour == 41 and road.state.phase == "stored")
	assert(road.state.sold == 0 and road.state.inn == 1)
	assert(road.act("", "advance") and road.state.hour == 56 and road.state.sold == 1)
	assert(road.state.inn == 0 and road.state.phase == "rest")

	road.setup(192, true)
	assert(road.act("seller", "reserve") and road.state.hour == 43)
	assert(road.state.reserved == 1 and road.state.reported == 1)
	assert(road.act("seller", "cart_one"))
	assert(road.act("buyer", "kin") and road.state.kin_stock == 1 and road.state.city == 1)
	assert(not road.act("buyer", "kin"))
	assert(road.act("", "advance") and road.state.phase == "stored")
	assert(road.act("", "advance") and road.state.sold == 1 and road.state.reserved == 0)

	road.setup(190, true)
	assert(road.act("buyer", "kin") and road.state.city == 2 and road.state.kin_stock == 0)
	assert(road.state.reported == 2)
	# The letter already at the village cannot know about the later kin sale.
	assert(road.act("porter", "relay") and road.state.reported == 1)
	assert(road.act("seller", "cart_one"))
	assert(road.act("", "advance") and road.state.sold == 0 and road.state.inn == 1)
	assert(road.act("seller", "wait_sale") and road.state.sold == 1 and road.state.inn == 0)

	road.setup(190, false)
	assert(road.state.reported == -1 and not road.actions("seller").has("cart_one"))
	assert(road.act("", "advance") and road.state.village == 1)
	assert(road.act("", "advance") and road.state.city == 1 and road.state.reported == 1)
	assert(road.act("", "advance") and road.state.cart == 1)
	assert(not road.act("other", "advance"))
	# In the playable roster, a later announcement can arrive before someone
	# brings the earlier morning receipt in from a local courier.
	var panel := preload("res://life/life_panel.gd").new()
	root.add_child(panel)
	press(panel, "路上的消息")
	press(panel, "进入此局")
	var model = panel.session.model
	press(panel, model.actors()["buyer"])
	press(panel, model.actions("buyer").kin)
	press(panel, model.actions("buyer").announce)
	assert(model.state.reported == 0 and model.state.report_hour == 35)
	press(panel, model.actors()["porter"])
	press(panel, model.actions("porter").relay)
	assert(model.state.reported == 0 and model.state.report_hour == 35)
	press(panel, model.actors()["seller"])
	assert("第2日 11时，报缺 0 份" in model.describe("seller"))
	assert("早于手头的消息" in model.describe("seller"))
	panel.queue_free()

	road.setup(191, true)
	assert(int(road.state.message_hour) + int(road.state.hours) <= road.state.hour)
	road.act("seller", "check")
	road.act("seller", "cart_one")
	road.act("", "advance")
	road.act("", "advance")
	assert("开灶耗去" in road.describe("buyer"))
	assert(road.state.city == 1, "驿舍等候的早晨，食铺也照常用粮")
	print("PASS dated road news, role permissions, local and round-trip couriers, reservations, rain, storage and daily trade")
	quit()
