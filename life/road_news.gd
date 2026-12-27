extends RefCounted
## 柳溪村的收购条只记发信时的缺额。实际交割以书吏验收时的城仓为准。

const RoadBook = preload("res://atlas/post_roads.gd")
const NAMES := {"seller": "柳穗 · 村中货主", "porter": "石平 · 驿路脚夫", "buyer": "许掌柜 · 洛阳买家"}
const GRAIN_PRICE := 2
const STALL_PRICE := 1
const OPEN := 8
const CLOSE := 17

var state: Dictionary = {}

func setup(seed_value: int, scripted: bool) -> void:
	var layout := posmod(seed_value - 190, 4)
	var weather := 2 if layout % 2 == 1 else 0
	var quote := RoadBook.new().quote("柳溪村", "洛阳", weather, 1)
	# The local courier has already covered the full city-to-village journey by 11.
	var early_market := 35 - int(quote.hours) if layout < 2 else 33
	state = {
		"hour": 35, "phase": "village", "hours": quote.hours, "km": quote.km,
		"rain": weather == 2, "local_messenger": layout < 2,
		"message_hour": early_market, "message_need": 1 if scripted else 0, "kin_offered": false,
		"porter_visited": false, "known_kin_stock": 1,
		"village": 2 if scripted else layout % 2, "field": 1,
		"cart": 0, "inn": 0, "sold": 0, "spoiled": 0, "arrival": 0,
		"city": 1 if scripted else 2, "kin_stock": 1, "reserved": 0,
		"seller_cash": 2, "buyer_cash": 8, "porter_cash": 0, "kin_cash": 0,
		"reported": 2 if scripted else -1, "checked": false, "announced": false,
		"history": {"seller": [], "porter": [], "buyer": []}
	}
	if scripted:
		_note(["seller", "porter", "buyer"], "许掌柜托石平带收购条回村，缺粟两份，每份二钱。", 15)
		_note(["buyer"], "早市另购一份，城仓现有一份，只需再补一份。", early_market)
	else:
		_note(["buyer"], "清点城仓，今日已有两份粟，尚未求购。", early_market)
		_note(["seller"], "晨间点粮，院中还有一份粟等着收晒。", 33)

func actors() -> Dictionary:
	return NAMES.duplicate()

func layout_summary() -> String:
	var messenger := "回程信使已到村，查信花一小时" if state.local_messenger else "村里没有回程信使，问价需派人往返"
	return "柳溪村至洛阳 %d 公里，%s走一程需 %d 小时。%s。" % [
		state.km, "雨天" if state.rain else "晴天", state.hours, messenger]

func _date(hour: int) -> String:
	return "第%d日 %02d时" % [1 + floori(hour / 24.0), posmod(hour, 24)]

func _note(recipients: Array, body: String, hour: int = -1) -> void:
	var entry := "%s　%s" % [_date(int(state.hour) if hour < 0 else hour), body]
	for id in recipients:
		var history: Array = state.history[id]
		history.append(entry)
		if history.size() > 10:
			history.pop_front()

func _need() -> int:
	return maxi(0, 2 - int(state.city))

func _is_open() -> bool:
	var time := posmod(int(state.hour), 24)
	return time >= OPEN and time < CLOSE

func _advance(hours: int) -> void:
	var end_hour := int(state.hour) + hours
	while int(state.hour) < end_hour:
		var clock_hour := posmod(int(state.hour), 24)
		var next_event := OPEN if clock_hour < OPEN or clock_hour >= CLOSE else CLOSE
		var at := int(state.hour) + posmod(next_event - clock_hour, 24)
		if at > end_hour:
			break
		state.hour = at
		if next_event == OPEN:
			_open_shop()
		elif state.field > 0:
			state.spoiled += state.field
			state.field = 0
			_note(["seller"], "天晚未收晒，一份露天的谷受潮损耗。")
	state.hour = end_hour

func _report_hour() -> int:
	# Older saves lacked a dated summary. Keep their recorded witness accounts.
	return int(state.get("report_hour", 15 if state.reported == 2 and state.hour == 35 else -1))

func _receive_report(amount: int, signed_at: int) -> void:
	if signed_at < _report_hour():
		_note(["seller", "porter"], "这张底单早于手头的消息，柳家沿用较新的凭据。")
		return
	state.reported = amount
	state.report_hour = signed_at

func _inquiry_hours() -> int:
	var outward := int(state.hours)
	var arrival_hour := posmod(int(state.hour) + outward, 24)
	var wait := 0 if arrival_hour >= OPEN and arrival_hour < CLOSE else posmod(OPEN - arrival_hour, 24)
	return 2 * outward + wait

func describe(actor: String) -> String:
	var lines := PackedStringArray([_date(int(state.hour)), "洛阳书吏每日 08 至 17 时前验收。"])
	if actor == "" or actor == "seller":
		lines.append("柳家留村 %d 份，在途 %d 份，驿舍寄存 %d 份，院中待收晒 %d 份。钱袋 %d 钱。" % [
			state.village, state.cart, state.inn, state.field, state.seller_cash])
		if state.phase == "village" and state.village >= 2 and state.field > 0:
			lines.append("小车装一份，家里能留人收谷。装两份要全家推车。")
		if state.phase == "leftover" and _stall_can_buy():
			lines.append("街口食摊现缺一份粟，愿出 %d 钱。驿舍里的余粮仍由柳家处置。" % STALL_PRICE)
	if actor == "" or actor == "buyer":
		lines.append("城仓 %d 份，缺 %d 份，已为柳家留额 %d 份。柜上 %d 钱。" % [
			state.city, _need(), state.reserved, state.buyer_cash])
	if actor == "":
		lines.append("石平脚钱 %d 钱，亲友待售 %d 份粟。" % [state.porter_cash, state.kin_stock])
	elif actor == "porter":
		lines.append("石平脚钱 %d 钱，上回联络时亲友还有 %d 份粟待售。" % [state.porter_cash, state.known_kin_stock])
	if actor == "" or actor == "seller" or actor == "porter":
		if state.reported >= 0:
			var issued := _date(_report_hour()) if _report_hour() >= 0 else "日期未记"
			lines.append("货主手中最新凭据　%s，报缺 %d 份。" % [issued, state.reported])
		else:
			lines.append("村里还没有收到洛阳的收购条。")
	if state.phase == "road" and actor != "buyer":
		lines.append("车队预计 %s 到洛阳。" % _date(int(state.arrival)))
	if actor == "":
		# The observer can compare the three accounts in their own chronology.
		for id in NAMES:
			if not state.history[id].is_empty():
				lines.append("%s　%s" % [NAMES[id], state.history[id].back()])
	elif NAMES.has(actor):
		lines.append_array(PackedStringArray(state.history[actor]))
	return "\n".join(lines)

func actions(actor: String) -> Dictionary:
	if actor != "" and not NAMES.has(actor):
		return {}
	var options := {}
	match state.phase:
		"village":
			if actor == "seller":
				if state.village >= 1:
					options["cart_one"] = "运一份，留人收谷" if state.field > 0 else "装一份粟进城"
				if state.village >= 2:
					options["cart_two"] = "按大车装两份"
				if not state.checked and state.seller_cash >= 1:
					var cost := 1 if state.local_messenger else _inquiry_hours()
					options["check"] = "付一钱核实消息（%d 小时）" % cost
					options["reserve"] = "托脚夫往返求订，凭回执留额（%d 小时，一钱）" % _inquiry_hours()
				options["harvest"] = "留村收谷" if state.field > 0 else "留村歇工"
			if actor == "porter" and not state.checked:
				options["relay"] = "把信使的城仓底单送交柳家" if state.local_messenger else "进城问过，再捎信回村"
			if actor == "buyer" and not state.announced:
				options["announce"] = "托驿使送出今日确数"
			if actor == "buyer" and state.kin_stock > 0 and not state.kin_offered:
				options["kin"] = "向脚夫亲友收粟"
			if actor == "porter" and state.known_kin_stock > 0 and not state.porter_visited:
				options["kin"] = "进城替亲友卖粮"
			options["advance"] = "看各家怎么过这一班"
		"road":
			options["advance"] = "看各家怎么过这一班" if actor == "buyer" else "随行至洛阳"
			if actor == "buyer" and state.kin_stock > 0 and not state.kin_offered:
				options["kin"] = "向脚夫亲友收粟"
		"stored":
			options["advance"] = "等书吏开市验货" if not _is_open() else "请当班书吏验货"
		"leftover":
			options["advance"] = "随车把余粮运回柳溪村"
			if actor == "seller":
				options["wait_sale"] = "寄存至次日，等买家再开灶"
				if _stall_can_buy():
					options["sell_at_stall"] = "改卖一份给街口食摊（%d 钱）" % STALL_PRICE
		"rest":
			options["advance"] = "过一夜，看明日街市"
	return options

func act(actor: String, action: String) -> bool:
	if not actions(actor).has(action):
		return false
	if not state.has("report_hour"):
		state.report_hour = _report_hour()
	match action:
		"cart_one": _dispatch(1)
		"cart_two": _dispatch(2)
		"check", "reserve", "relay": _inquire(action)
		"announce": _announce()
		"kin": _kin_sale(actor)
		"harvest": _stay_home()
		"wait_sale":
			_next_morning()
			_settle()
		"sell_at_stall": _sell_at_stall()
		"advance":
			match state.phase:
				"village":
					var load_count := mini(int(state.reported), int(state.village))
					if load_count > 0:
						_dispatch(load_count)
					else:
						_stay_home()
				"road":
					_advance(int(state.arrival) - int(state.hour))
					state.inn = state.cart
					state.cart = 0
					if _is_open():
						_settle()
					else:
						state.phase = "stored"
						_note(["seller", "porter"], "书吏未当班，全车寄存驿舍，开市再验。")
				"stored":
					if not _is_open():
						_advance(posmod(OPEN - int(state.hour), 24))
					_settle()
				"leftover":
					_advance(int(state.hours))
					state.village += state.inn
					state.inn = 0
					state.phase = "rest"
					_note(["seller", "porter"], "余粟由原主运回村中。")
				"rest":
					_next_morning()
					state.phase = "village"
					if _need() > 0 and actor != "buyer":
						_announce()
	return true

func _harvest() -> void:
	if state.field > 0:
		state.village += state.field
		state.field = 0
		_note(["seller"], "留守的人收起一份晒谷，归入自家粮仓。")

func _stay_home() -> void:
	_harvest()
	_advance(1)
	state.phase = "rest"
	if state.reserved > 0:
		_advance(int(state.hours))
		state.reserved = 0
		_note(["seller", "porter", "buyer"], "柳家托人进城退订，掌柜将原留份额重新放出。")
	_note(["seller"], "今日收工，粮留家中。")

func _dispatch(quantity: int) -> void:
	state.village -= quantity
	state.cart = quantity
	state.arrival = int(state.hour) + int(state.hours)
	state.phase = "road"
	_note(["seller", "porter"], "柳家装车 %d 份，启程去洛阳。" % quantity)
	if quantity == 1:
		_harvest()

func _inquire(action: String) -> void:
	var local: bool = state.local_messenger and action != "reserve"
	if action != "relay":
		state.seller_cash -= 1
		state.porter_cash += 1
	if local:
		_advance(1)
	else:
		_advance(int(state.hours))
		if not _is_open():
			_advance(posmod(OPEN - int(state.hour), 24))
		state.known_kin_stock = state.kin_stock
	var amount := int(state.message_need) if local else _need()
	var signed_hour := int(state.message_hour) if local else int(state.hour)
	if action == "reserve":
		state.reserved = mini(amount, int(state.village))
	if not local:
		_advance(int(state.hours))
	var evidence := "回程信使带来的城仓底单" if local else "石平从洛阳带回书信"
	_note(["seller", "porter"], "%s，%s 载缺 %d 份。" % [evidence, _date(signed_hour), amount])
	if action == "reserve":
		_note(["seller", "buyer", "porter"], "买家签回预订单，替柳家留额 %d 份。" % state.reserved)
	_receive_report(amount, signed_hour)
	state.checked = true

func _announce() -> void:
	var amount := _need()
	var signed_at := int(state.hour)
	_note(["buyer"], "托驿使往柳溪村报缺 %d 份。" % amount)
	_advance(int(state.hours))
	_receive_report(amount, signed_at)
	state.announced = true
	_note(["seller", "porter"], "收到驿使递来的新信，许掌柜于 %s 报缺 %d 份。" % [_date(signed_at), amount])

func _kin_sale(actor: String) -> void:
	state.kin_offered = true
	if actor == "porter":
		_advance(int(state.hours))
	var witnesses := ["buyer", "porter"] if actor == "porter" else ["buyer"]
	if state.kin_stock <= 0:
		_note(witnesses, "石平抵达亲友家，得知这份粟已被买走。")
	elif _need() > int(state.reserved):
		state.kin_stock -= 1
		state.kin_cash += GRAIN_PRICE
		state.buyer_cash -= GRAIN_PRICE
		state.city += 1
		state.announced = false
		_note(witnesses, "亲友交粟一份，得二钱，原收购条已过时。")
	else:
		_note(witnesses, "可用缺额已满，亲友仍保有这份粟。")
	if actor == "porter":
		state.porter_visited = true
		state.known_kin_stock = state.kin_stock
		var signed_at := int(state.hour)
		var witnessed_need := _need()
		_advance(int(state.hours))
		_receive_report(witnessed_need, signed_at)
		_note(["seller", "porter"], "石平回村说起 %s 在城里见到的缺额，共 %d 份。" % [_date(signed_at), witnessed_need])

func _settle() -> void:
	var accepted := mini(int(state.inn), _need())
	state.inn -= accepted
	state.city += accepted
	state.sold += accepted
	state.buyer_cash -= accepted * GRAIN_PRICE
	state.seller_cash += accepted * GRAIN_PRICE
	state.reserved = 0
	_receive_report(_need(), int(state.hour))
	state.phase = "leftover" if state.inn > 0 else "rest"
	_note(["buyer", "porter", "seller"], "洛阳书吏签收 %d 份，结 %d 钱。驿舍余 %d 份仍归柳家。" % [
		accepted, accepted * GRAIN_PRICE, state.inn])

func _stall_can_buy() -> bool:
	return _is_open() and state.inn > 0 and not state.has("stall_receipt")

func _sell_at_stall() -> void:
	state.inn -= 1
	state.sold += 1
	state.seller_cash += STALL_PRICE
	state.stall_receipt = {"hour": state.hour, "grain": 1, "paid": STALL_PRICE}
	state.phase = "leftover" if state.inn > 0 else "rest"
	_note(["seller", "porter"], "街口食摊收余粟一份，付柳家 %d 钱。" % STALL_PRICE)
	_advance(1)

func _next_morning() -> void:
	# Ordinary demand comes from the cookshop actually using a unit of stock.
	var tomorrow := (floori(int(state.hour) / 24.0) + 1) * 24 + OPEN
	_advance(tomorrow - int(state.hour))

func _open_shop() -> void:
	if state.city > 0:
		state.city -= 1
		state.buyer_cash += GRAIN_PRICE
		_note(["buyer"], "开灶耗去一份粟，食客付二钱。")
	state.checked = false
	state.announced = false
	state.kin_offered = false
	state.porter_visited = false
	state.local_messenger = false
	state.field = 1
