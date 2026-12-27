extends RefCounted

const Market = preload("res://framework/grain_market.gd")

const NAMES = ["许县","汝南","陈留","颍川","谯县","寿春","梁国","下邳"]
const FACTIONS = ["曹操","袁术"]
var owner := [0,1,-1,-1,-1,-1,-1,-1]
var soldiers := [850,830,390,430,360,520,460,620]
var fields := [3,3,2,2,3,4,2,3]
var stores := [1400,1400,700,800,800,1100,600,900]
var month := 0
var player := 0
var child_age := 14
var training := 0
var appointed := false
var married := false
var births := 0
var marriage_month := -1
var log_text := "点选己方城池治理，或选择邻城出征。每月可下达一道政令。"

var battle
const Affairs = preload("res://framework/grain_affairs.gd")
const FIRST_OFFICER := "xu_cheng"
const HEIR := "xu_ning"
const OFFICERS := {"xu_cheng": "许成", "xu_ning": "许宁"}
var grain_campaign := {}:
	set(value):
		grain_campaign = value
		if not value.is_empty() and not value.has("office"):
			# Earlier campaigns had the same cargo ledger but a single anonymous office.
			grain_campaign = value.duplicate(true)
			grain_campaign.office = _first_office()
			for entry in grain_campaign.orders:
				entry.issuer = FIRST_OFFICER
				entry.closed_by = "" if entry.status in ["在途", "折返中"] else FIRST_OFFICER
		if not value.is_empty() and not value.has("affairs"):
			grain_campaign = grain_campaign.duplicate(true)
			grain_campaign.affairs = Affairs.initial()

const ROADS = [[0,2],[0,3],[0,4],[1,3],[1,5],[2,4],[2,6],[3,4],[3,5],[4,6],[5,7],[6,7]]
const POS = [Vector2(175,220),Vector2(755,368),Vector2(310,108),Vector2(436,326),Vector2(580,190),Vector2(976,310),Vector2(826,100),Vector2(1066,150)]

func adjacent(a: int,b: int) -> bool:
	return [a,b] in ROADS or [b,a] in ROADS

const LEADERS = ["沈衡","沈澜","沈峤"]
const TALENTS = ["筹粮 · 行军少耗两成","转运 · 己城可就地补粮","轻骑 · 首次突击更强"]
var merits := [0,0,0]
var army := {}

func monthly_ration(force: int, leader: int) -> int:
	return ceili(force * (0.24 if leader == 0 else 0.30))

func road_closure(source: int, destination: int, period: int) -> String:
	if grain_campaign.is_empty() or not ((source == 0 and destination == 3) or (source == 3 and destination == 0)):
		return ""
	var reason := Affairs.ferry_reason(self, period)
	return "第 %d 月，%s" % [period, reason] if reason != "" else ""

func dispatch(route: Array, leader: int, percent: int, months: int) -> String:
	if finished() or battle != null or not army.is_empty(): return "已有军务待结算，或战局已结束。"
	if not grain_campaign.is_empty() and month >= 12: return "冬末请先办结战后处置。"
	if route.size() < 2 or leader < 0 or leader >= LEADERS.size(): return "请选主将和行军路线。"
	if percent not in [40,60,80] or months not in [1,2,3]: return "兵粮编制无效。"
	var seen := {}
	for i in route.size():
		var city = route[i]
		if typeof(city)!=TYPE_INT or city<0 or city>=owner.size() or seen.has(city): return "路线无效。"
		seen[city]=true
		if i > 0:
			if not adjacent(route[i - 1], city): return "两城之间没有直接道路。"
			var closure := road_closure(route[i - 1], city, month + i)
			if closure != "": return closure
		if i<route.size()-1 and owner[city]!=player: return "中转城须由己方控制。"
	if owner[route.back()]==player: return "请选择外城作为目标。"
	if Affairs.bars_attack(self, player, owner[route.back()], month + 1): return "停战约仍有效，双方不得出兵攻城。"
	var origin: int=route.front()
	var force := floori(soldiers[origin]*percent/100.0)
	var grain := monthly_ration(force,leader)*months
	if force<100 or soldiers[origin]-force<50: return "至少出动百人，城内须留五十人。"
	if stores[origin]<grain: return "府库不足以装载所选口粮。"
	soldiers[origin]-=force
	_book_grain(origin, -grain, "军团出征装粮", month + 1)
	army={"route":route.duplicate(),"step":0,"leader":leader,"force":force,"grain":grain,"origin":origin}
	log_text="%s自%s领军出发。下个月推进一段道路。" % [LEADERS[leader],NAMES[origin]]
	return ""

func recover_army(force: int, grain: int) -> void:
	for i in range(int(army.step),-1,-1):
		var city: int=army.route[i]
		if owner[city]==player:
			soldiers[city]+=force
			_book_grain(city, grain, "收回军团余粮")
			return
	var fallback := capital(player)
	if fallback>=0:
		soldiers[fallback]+=force
		_book_grain(fallback, grain, "收容退军余粮")

func march() -> void:
	if army.is_empty() or battle!=null: return
	var here: int=army.route[army.step]
	var dest: int=army.route[army.step+1]
	var closure := road_closure(here, dest, month)
	if closure != "":
		recover_army(army.force, army.grain)
		army.clear()
		log_text += "　%s部队收回余粮，撤入己城。" % closure
		return
	if Affairs.bars_attack(self, player, owner[dest], month):
		recover_army(army.force,army.grain)
		army.clear()
		log_text += "　前路转属停战方，军团撤回。"
		return
	var need := monthly_ration(army.force,army.leader)
	if army.leader==1 and owner[here]==player:
		var topup := mini(stores[here],maxi(0,need-int(army.grain)))
		_book_grain(here, -topup, "为过境军团补粮")
		army.grain+=topup
	if army.grain<need or (army.step+1<army.route.size()-1 and owner[dest]!=player):
		recover_army(army.force,army.grain)
		army.clear()
		log_text+="　粮秣不足或前路失守，军团撤回。"
		return
	army.grain-=need
	army.step+=1
	log_text+="　%s行至%s。" % [LEADERS[army.leader],NAMES[dest]]
	if army.step==army.route.size()-1:
		if owner[dest]==player:
			recover_army(army.force,army.grain)
			army.clear()
			return
		battle=preload("res://battle.gd").new()
		battle.setup(army.origin,dest,army.force,soldiers[dest])
		battle.cavalry_charge=army.leader==2
		if not grain_campaign.is_empty():
			army.defenders_at_contact = soldiers[dest]
			if army.has("raid"):
				battle.control_points[1] += 1
				battle.last_report = "守军中路军需未到，我军先据一处阵地。"

func finish_battle() -> void:
	if battle==null or not battle.done: return
	var city: int=battle.target
	var leader: int=army.leader
	if not grain_campaign.is_empty():
		Affairs.record_battle(self)
	if battle.won:
		owner[city]=player
		soldiers[city]=battle.friendly_sum()
		_book_grain(city, int(army.grain), "得胜军团卸粮")
		merits[leader]+=1
	else:
		soldiers[city]=battle.enemy_sum()
		recover_army(battle.friendly_sum(),army.grain)
	log_text="%s领军%s，余兵 %d，累计攻城功 %d。" % [LEADERS[leader],"得胜" if battle.won else "撤回",battle.friendly_sum(),merits[leader]]
	battle=null
	army.clear()
	_check_grain_end()


func finished() -> bool:
	if not grain_campaign.is_empty():
		return grain_campaign.result != ""
	return (owner.count(player) == 0 and army.is_empty()) or owner.count(player) == owner.size()

func capital(side: int) -> int:
	var best := -1
	for i in owner.size():
		if owner[i] == side and (best < 0 or soldiers[i] > soldiers[best]):
			best = i
	return best

func invade(source: int,target: int, period: int = -1) -> void:
	var crossing_month := month + 1 if period < 0 else period
	if road_closure(source, target, crossing_month) != "": return
	if Affairs.bars_attack(self, owner[source], owner[target], crossing_month): return
	var force := int(soldiers[source]*0.68)
	soldiers[source] -= force
	_book_grain(source, -180, "出兵攻城")
	if force > soldiers[target]:
		soldiers[target] = maxi(1,force-int(soldiers[target]*0.65))
		owner[target] = owner[source]
		log_text += "　%s攻取%s。" % [NAMES[source],NAMES[target]]
	else:
		soldiers[target] -= int(force*0.55)
		soldiers[source] += int(force*0.28)
		log_text += "　%s守住城池。" % NAMES[target]

func act(order: String, city: int) -> void:
	if finished() or battle != null: return
	if not grain_campaign.is_empty() and month >= 12:
		next_month()
		return
	var own: bool = owner[city] == player
	log_text = ""
	match order:
		"垦田","募兵","授业","任官","联姻":
			if not own:
				log_text = "请先选择己方城池。"
				return
			var price := 220 if order == "募兵" else 120
			if stores[city] < price:
				log_text = "本城粮食不足，可休养一月。"
				return
			if order == "任官" and (appointed or child_age < 18):
				log_text = "子女成年后可首次任官。"
				return
			if order == "联姻" and (married or child_age < 18):
				log_text = "子女成年且尚未婚配时可议婚。"
				return
			_book_grain(city, -price, order, month + 1)
			match order:
				"垦田": fields[city] += 1
				"募兵": soldiers[city] += 230
				"授业": training += 1
				"任官": appointed = true
				"联姻":
					married = true
					marriage_month = month
			log_text = "%s已执行%s。" % [NAMES[city],order]
		"出征":
			log_text="请先在军议中配置路线。"
			return
		_: log_text = "诸城休养。"
	next_month()

func next_month() -> void:
	if not grain_campaign.is_empty() and (finished() or battle != null): return
	if not grain_campaign.is_empty() and month >= 12:
		Affairs.close_relief(self)
		_check_grain_end()
		return
	month += 1
	if month % 12 == 0: child_age += 1
	if married and births == 0 and month - marriage_month >= 10:
		births += 1
		log_text += "　族中新添后嗣。"
	for i in owner.size():
		if owner[i] >= 0:
			var bonus := 12*training if appointed and owner[i] == player else 0
			_book_grain(i, maxi(0,fields[i]*48+bonus-int(soldiers[i]/25.0)), "月末田赋")
	resolve_ai()
	march()
	if not grain_campaign.is_empty():
		_move_grain()
		_feed_garrisons()
		Affairs.month_end(self)
		_expire_promise(false)
		_check_grain_end()

func resolve_ai() -> void:
	var enemy := capital(1-player)
	if enemy < 0 or finished(): return
	if month % 4 == 0:
		for target in owner.size():
			if Affairs.bars_attack(self, owner[enemy], owner[target], month) or road_closure(enemy, target, month) != "": continue
			if adjacent(enemy,target) and owner[target] != 1-player and soldiers[target] < soldiers[enemy]*0.60 and stores[enemy] >= 180:
				invade(enemy,target,month)
				return
	if stores[enemy] >= 200 and soldiers[enemy] < 1600:
		soldiers[enemy] += 65
		_book_grain(enemy, -100, "募兵给粮")




const GRAIN_CITIES := [2, 3]
const SEASON_NAMES := ["春", "夏", "秋", "冬"]
const LOAD := 120

func start_grain_campaign() -> void:
	# Called on a new World by the scenario picker. Resuming always restores the existing ledger.
	if month != 0 or not grain_campaign.is_empty() or not army.is_empty() or battle != null:
		return
	player = 0
	for city in [0, 2, 3, 4]:
		owner[city] = player
	soldiers[2] = 520
	soldiers[3] = 960
	stores[2] = 110
	stores[3] = 520
	grain_campaign = {
		"orders": [], "quarters": [[0,0], [0,0], [0,0], [0,0]], "rations": [],
		"atlas_supply": {}, "atlas_receipts": {}, "result": "",
		"opening_stocks": stores.duplicate(), "entries": [], "office": _first_office(), "affairs": Affairs.initial()
	}
	log_text = "许县给陈留、颍川每季各送一车粮。四、五、七、八月颍川渡口停航。"

func _first_office() -> Dictionary:
	return {"holder": FIRST_OFFICER, "actor": FIRST_OFFICER, "handover_month": 0, "promise": {}}

func _holds_grain_office() -> bool:
	return not grain_campaign.is_empty() and grain_campaign.office.actor == grain_campaign.office.holder

func _office_actions() -> Dictionary:
	var result := {}
	if grain_campaign.is_empty() or finished() or battle != null:
		return result
	var office: Dictionary = grain_campaign.office
	var other := HEIR if office.actor == FIRST_OFFICER else FIRST_OFFICER
	result["switch_officer"] = "接手" + str(OFFICERS[other])
	if not _holds_grain_office() or month >= 12:
		return result
	if office.holder == FIRST_OFFICER:
		result["handover"] = "交印，由女儿许宁继任"
	if office.promise.is_empty():
		for city in GRAIN_CITIES:
			if owner[city] == player and grain_campaign.quarters[_quarter(month)][city - 2] == 0:
				result["pledge_" + str(city)] = "立约，本季供粮" + str(NAMES[city])
	return result

func _act_on_office(id: String) -> void:
	var office: Dictionary = grain_campaign.office
	match id:
		"switch_officer":
			office.actor = HEIR if office.actor == FIRST_OFFICER else FIRST_OFFICER
		"handover":
			office.holder = HEIR
			office.handover_month = month + 1
			log_text = "许成将粮印交给许宁，原签运单和待办粮约一并交接。"
		"pledge_2", "pledge_3":
			office.promise = {"issuer": office.holder, "city": 2 if id == "pledge_2" else 3,
				"season": _quarter(month), "status": "待履行", "order_id": 0, "closed_by": ""}
			log_text = "%s许诺本季给%s送足 %d 石。" % [OFFICERS[office.holder], NAMES[office.promise.city], LOAD]

func _settle_promise(order: Dictionary) -> void:
	var office: Dictionary = grain_campaign.office
	var promise: Dictionary = office.promise
	if promise.get("status") != "待履行" or promise.city != order.destination:
		return
	if promise.season == _quarter(int(order.issued) - 1) and order.status == "签收":
		promise.status = "已履行"
		promise.order_id = order.id
		promise.closed_by = office.holder

func _expire_promise(ending: bool) -> void:
	var office: Dictionary = grain_campaign.office
	var promise: Dictionary = office.promise
	if promise.get("status") == "待履行" and (ending or month >= (int(promise.season) + 1) * 3):
		promise.status = "失约"
		promise.closed_by = office.holder

func _book_grain(city: int, delta: int, purpose: String, period: int = -1) -> void:
	stores[city] += delta
	if not grain_campaign.is_empty() and delta != 0:
		grain_campaign.entries.append({
			"month": maxi(1, month) if period < 0 else period, "city": city,
			"delta": delta, "balance": stores[city], "purpose": purpose
		})

func grain_quote(destination: int, detour: bool) -> Dictionary:
	var route := [0, 4, destination] if detour else [0, destination]
	var quote := {"route": route, "months": route.size() - 1, "cargo": LOAD,
		"cost": 30 if detour else 12, "reason": ""}
	quote["cash_fee"] = mini(int(quote.cost), Market.balance(grain_campaign))
	if grain_campaign.is_empty() or finished() or month >= 12:
		quote.reason = "当前没有可发运的粮道任务。"
	elif battle != null:
		quote.reason = "先结清会战。"
	elif not _holds_grain_office():
		quote.reason = "须由现任粮官签发粮单。"
	elif destination not in GRAIN_CITIES:
		quote.reason = "受粮城为陈留和颍川。"
	elif not _active_grain().is_empty():
		quote.reason = "车队已在路上。"
	elif owner[0] != player or owner[destination] != player:
		quote.reason = "发仓或收粮城已失守。"
	elif detour and owner[4] != player:
		quote.reason = "谯县中转仓已失守。"
	elif not detour and destination == 3 and _ferry_closed():
		quote.reason = Affairs.ferry_reason(self, month + 1)
	elif grain_campaign.quarters[_quarter(month)][destination - 2] > 0:
		quote.reason = "本季这座城的粮单已签收。"
	elif stores[0] < LOAD + int(quote.cost) - int(quote.cash_fee):
		quote.reason = "许县仓粮不足以支付货载和脚粮。"
	return quote

func grain_actions() -> Dictionary:
	var available := {}
	for city in GRAIN_CITIES:
		for detour in [false, true]:
			if grain_quote(city, detour).reason == "":
				available[_grain_action_id(city, detour)] = ("绕送" if detour else "直送") + NAMES[city]
	if _holds_grain_office() and _active_grain().get("status") == "在途" and not finished() and battle == null:
		available["recall"] = "召回粮队"
	available.merge(_office_actions())
	available.merge(Affairs.actions(self))
	return available

func grain_act(id: String) -> String:
	if Affairs.actions(self).has(id):
		Affairs.act(self, id)
		if month >= 12: _check_grain_end()
		return ""
	if _office_actions().has(id):
		_act_on_office(id)
		return ""
	if id == "recall":
		return recall_grain()
	for city in GRAIN_CITIES:
		for detour in [false, true]:
			if id == _grain_action_id(city, detour):
				return send_grain(city, detour)
	return "没有这道粮令。"

func _grain_action_id(city: int, detour: bool) -> String:
	return str(city) + ("_detour" if detour else "_direct")

func _quarter(completed_months: int) -> int:
	return clampi(floori(completed_months / 3.0), 0, 3)

func _ferry_closed() -> bool:
	return Affairs.ferry_reason(self, month + 1) != ""

func _active_grain() -> Dictionary:
	if grain_campaign.is_empty() or grain_campaign.orders.is_empty():
		return {}
	var last: Dictionary = grain_campaign.orders.back()
	return last if last.status in ["在途", "折返中"] else {}

func send_grain(destination: int, detour: bool) -> String:
	var quote := grain_quote(destination, detour)
	if quote.reason != "":
		return quote.reason
	var id := int(grain_campaign.orders.size()) + 1
	_book_grain(0, -LOAD, "%d 号单装车" % id, month + 1)
	_book_grain(0, int(quote.cash_fee) - int(quote.cost), "%d 号单脚粮" % id, month + 1)
	grain_campaign.orders.append({"id": id, "issued": month + 1, "destination": destination,
		"cost": quote.cost, "cash_fee": quote.cash_fee, "route": quote.route, "step": 0, "status": "在途", "closed": 0,
		"issuer": grain_campaign.office.holder, "closed_by": "", "detail": "货载已出仓，脚费付讫"})
	log_text = "%d 号粮单发往%s，载粮 %d 石，脚费实付 %d 钱、%d 石。" % [id, NAMES[destination], LOAD, quote.cash_fee, int(quote.cost) - int(quote.cash_fee)]
	return ""

func recall_grain() -> String:
	if not _holds_grain_office():
		return "须由现任粮官召回车队。"
	var current := _active_grain()
	if current.get("status") != "在途" or finished() or battle != null:
		return "没有可召回的在途粮队。"
	_turn_grain_back(current, "召回粮队", month + 1)
	return ""

func _close_grain(current: Dictionary, status: String, detail: String) -> void:
	current.status = status
	current.closed = month
	current.detail = detail
	current.closed_by = grain_campaign.office.holder
	_settle_promise(current)
	log_text += "　%d 号粮单%s，%s。" % [current.id, status, detail]

func _turn_grain_back(current: Dictionary, reason: String, period: int = -1) -> void:
	var here: int = current.route[current.step]
	if owner[here] != player:
		_close_grain(current, "损失", reason + "，屯驻地失守，货载全损")
	elif current.step == 0 or owner[0] != player:
		_book_grain(here, LOAD, "%d 号单退仓" % current.id, period)
		_close_grain(current, "退仓", reason + "，货载退回%s，脚粮不返" % NAMES[here])
	else:
		current.status = "折返中"
		current.detail = reason + "，下一月沿原路返回许县"
		log_text += "　%d 号粮单%s。" % [current.id, current.detail]

func _move_grain() -> void:
	var current := _active_grain()
	if current.is_empty():
		return
	var here: int = current.route[current.step]
	if owner[here] != player:
		_close_grain(current, "损失", "%s途中失守，货载全损" % NAMES[here])
		return
	if current.status == "折返中":
		var receiving: int = 0 if owner[0] == player else here
		_book_grain(receiving, LOAD, "%d 号单退仓" % current.id)
		_close_grain(current, "退仓", "货载退回%s，已付脚粮不返" % NAMES[receiving])
		return
	var next: int = current.route[int(current.step) + 1]
	if here == 0 and next == 3:
		var reason := Affairs.ferry_reason(self, month)
		if reason != "":
			_turn_grain_back(current, reason)
			return
	if owner[next] != player:
		_turn_grain_back(current, "%s失守" % NAMES[next])
		return
	current.step = int(current.step) + 1
	if next != current.destination:
		current.detail = "车队已抵%s中转" % NAMES[next]
		log_text += "　%d 号粮单%s。" % [current.id, current.detail]
		return
	_book_grain(next, LOAD, "%d 号单卸货" % current.id)
	var season := _quarter(int(current.issued) - 1)
	if season == _quarter(month - 1):
		grain_campaign.quarters[season][next - 2] = LOAD
		_close_grain(current, "签收", "%s按期入仓 %d 石" % [NAMES[next], LOAD])
	else:
		_close_grain(current, "迟到", "%s入仓 %d 石，已误原季交期" % [NAMES[next], LOAD])

func _guard_ration(city: int) -> int:
	return maxi(1, ceili(soldiers[city] * 0.13))

func _feed_garrisons() -> void:
	var payments := []
	for city in GRAIN_CITIES:
		var needed := _guard_ration(city)
		var paid := mini(needed, stores[city])
		_book_grain(city, -paid, "守军口粮")
		var deserters := mini(soldiers[city], 2 * (needed - paid))
		soldiers[city] -= deserters
		payments.append({"need": needed, "paid": paid, "deserted": deserters})
		if deserters > 0:
			log_text += "　%s守军缺粮，%d 人离营。" % [NAMES[city], deserters]
	grain_campaign.rations.append(payments)

func _check_grain_end() -> void:
	if grain_campaign.is_empty() or finished() or battle != null:
		return
	if month < 12 and (owner.count(player) > 0 or not army.is_empty()):
		return
	if month >= 12 and Affairs.pending_relief(self):
		return
	var successful := month >= 12
	for city in GRAIN_CITIES:
		successful = successful and owner[city] == player and stores[city] >= _guard_ration(city)
	for row in grain_campaign.quarters:
		successful = successful and row[0] == LOAD and row[1] == LOAD
	grain_campaign.result = "守住一州粮道" if successful else ("州内据点尽失" if owner.count(player) == 0 else "粮道未能保全")
	var current := _active_grain()
	if not current.is_empty():
		var city: int = current.route[current.step]
		if owner[city] == player:
			_book_grain(city, LOAD, "%d 号单终局清点" % current.id)
			_close_grain(current, "退仓", "本局截止，货载清点入%s，未完成原单" % NAMES[city])
		else:
			_close_grain(current, "损失", "本局截止，车队所在地已失守")
	_expire_promise(true)
	log_text += "　%s。" % grain_campaign.result

func receive_atlas_grain(departure_month: int, amount: int) -> bool:
	# Campaign months are zero based, matching World.month. The relay retains its original dispatch month.
	if grain_campaign.is_empty() or finished() or owner[0] != player:
		return false
	if amount != 100 or departure_month < 0 or departure_month > month or departure_month >= 12:
		return false
	var key := departure_month
	if grain_campaign.atlas_receipts.has(key) or Market.sold(grain_campaign, key):
		return false
	grain_campaign.atlas_receipts[key] = amount
	_book_grain(0, amount, "洛阳接驳到货", mini(month + 1, 12))
	return true

func grain_summary() -> String:
	if grain_campaign.is_empty():
		return ""
	var season := _quarter(month)
	var counts: Array = grain_campaign.quarters[season]
	var lines := PackedStringArray(["%s季　陈留 %d/%d 石　颍川 %d/%d 石　许县存粮 %d 石" % [
		SEASON_NAMES[season], counts[0], LOAD, counts[1], LOAD, stores[0]
	]])
	var office: Dictionary = grain_campaign.office
	lines.append("当前接手%s　粮印归%s。%s" % [OFFICERS[office.actor], OFFICERS[office.holder],
		"可调公粮。" if _holds_grain_office() else "可查看运单，发运与召回须由粮官签发。"])
	lines.append("颍川渡口%s。直路一月、脚粮 12 石；经谯县两月、脚粮 30 石。" % ("停航" if _ferry_closed() else "通航"))
	if _ferry_closed():
		lines.append(Affairs.ferry_reason(self, month + 1))
	if month == 12 and Affairs.pending_relief(self):
		lines.append("请办结战后处置，或推进以留粮封仓。")
	if month < 12:
		lines.append("第 %d 月办理；本季第 %d 月底前，各城须签收一单。" % [month + 1, (season + 1) * 3])
	var current := _active_grain()
	if not current.is_empty():
		lines.append("%d 号单　%s → %s　%s　%s" % [current.id, NAMES[current.route[current.step]],
			NAMES[current.destination], current.status, current.detail])
	if finished():
		lines.append(grain_campaign.result)
	return "\n".join(lines)

func grain_ledger() -> String:
	if grain_campaign.is_empty():
		return ""
	var lines := PackedStringArray(["四季签收（石）　陈留／颍川"])
	for i in 4:
		lines.append("%s　%d ／ %d" % [SEASON_NAMES[i], grain_campaign.quarters[i][0], grain_campaign.quarters[i][1]])
	var office: Dictionary = grain_campaign.office
	if office.handover_month > 0:
		lines.append("%d 月许成交印，女儿许宁继任粮官，承接在途粮单和旧约。" % office.handover_month)
	lines.append_array(Affairs.ledger(self))
	var pledge: Dictionary = office.promise
	if not pledge.is_empty():
		var resolution := ""
		if pledge.status == "已履行":
			resolution = "，%s凭 %d 号单销约" % [OFFICERS[pledge.closed_by], pledge.order_id]
		elif pledge.status == "失约":
			resolution = "，到期由%s记入未履约账" % OFFICERS[pledge.closed_by]
		lines.append("%s立约：%s季供%s %d 石。%s%s。" % [OFFICERS[pledge.issuer], SEASON_NAMES[pledge.season],
			NAMES[pledge.city], LOAD, pledge.status, resolution])
	for city in GRAIN_CITIES:
		var paid := 0
		var lost := 0
		for payment in grain_campaign.rations:
			paid += int(payment[city - 2].paid)
			lost += int(payment[city - 2].deserted)
		lines.append("%s　守粮实支 %d 石，缺粮离营 %d 人；现存 %d 石，下月需 %d 石。" % [NAMES[city], paid, lost, stores[city], _guard_ration(city)])
	if grain_campaign.has("sales"):
		lines.append("洛阳市款结余 %d 钱，下次发车优先付脚费。" % Market.balance(grain_campaign))
		for key in grain_campaign.sales:
			var sale: Dictionary = grain_campaign.sales[key]
			lines.append("%d 月来货在 %d 月售出，收入 %d 钱。" % [int(key) + 1, sale.month + 1, sale.price])
	for key in grain_campaign.atlas_receipts:
		lines.append("%d 月接驳单　柳溪村经洛阳入许县 %d 石。" % [int(key) + 1, grain_campaign.atlas_receipts[key]])
	if grain_campaign.atlas_supply.get("month") == 12:
		lines.append("旧档交割记录：冬末逾期粟米一批留在洛阳，未计入军粮。")
	for entry in grain_campaign.orders:
		if entry.get("cash_fee", 0) > 0:
			lines.append("%d 号脚费实付 %d 钱、%d 石。" % [entry.id, entry.cash_fee, entry.cost - entry.cash_fee])
		lines.append("%d 号 %d 月发往%s%s　货 %d／脚粮 %d 石　%s　%s" % [
			entry.id, entry.issued, NAMES[entry.destination], "（经谯县）" if entry.route.size() == 3 else "（直路）",
			LOAD, entry.cost, entry.status, entry.detail
		])
		lines.append("　%s签发，%s。" % [OFFICERS[entry.issuer],
			(str(OFFICERS[entry.closed_by]) + "结单") if entry.closed_by != "" else (str(OFFICERS[office.holder]) + "经办")])
	lines.append("城仓流水（石）")
	for city in NAMES.size():
		lines.append("%s　期初 %d　期末 %d" % [NAMES[city], grain_campaign.opening_stocks[city], stores[city]])
	for entry in grain_campaign.entries:
		lines.append("%d 月 %s　%s　%+d　余 %d" % [entry.month, NAMES[entry.city], entry.purpose, entry.delta, entry.balance])
	return "\n".join(lines)

func valid_grain_campaign(data: Dictionary) -> bool:
	if data.is_empty():
		return true
	if not data.has_all(["orders", "quarters", "rations", "atlas_supply", "atlas_receipts", "result", "opening_stocks", "entries"]):
		return false
	if not data.opening_stocks is Array or data.opening_stocks.size() != NAMES.size() or not data.entries is Array:
		return false
	var balances: Array = data.opening_stocks.duplicate()
	for quantity in balances:
		if not quantity is int or quantity < 0:
			return false
	for entry in data.entries:
		if not entry is Dictionary or not entry.get("city") is int or entry.city < 0 or entry.city >= NAMES.size():
			return false
		if not entry.get("delta") is int or not entry.get("balance") is int or not entry.get("purpose") is String:
			return false
		if not entry.get("month") is int or entry.month < 1 or entry.month > 12:
			return false
		balances[entry.city] += entry.delta
		if balances[entry.city] != entry.balance or entry.balance < 0:
			return false
	if not data.orders is Array or not data.quarters is Array or not data.rations is Array:
		return false
	if not data.atlas_supply is Dictionary or not data.atlas_receipts is Dictionary or not data.result is String:
		return false
	if not data.result in ["", "守住一州粮道", "州内据点尽失", "粮道未能保全"]:
		return false
	if not data.atlas_supply.is_empty():
		var dispatch_month: Variant = data.atlas_supply.get("month")
		if not dispatch_month is int or dispatch_month < 0 or dispatch_month > 12:
			return false
		# Older games could record a batch after the year's final settlement.
		# Keep that record readable without turning it into an army shipment.
		if dispatch_month == 12 and (month != 12 or data.atlas_supply.size() != 1):
			return false
	for key in data.atlas_receipts:
		if not key is int or not key in range(12) or data.atlas_receipts[key] != 100:
			return false
	if data.quarters.size() != 4 or data.rations.size() > 12:
		return false
	for pair in data.quarters:
		if not pair is Array or pair.size() != 2 or pair[0] not in [0, LOAD] or pair[1] not in [0, LOAD]:
			return false
	for pair in data.rations:
		if not pair is Array or pair.size() != 2:
			return false
		for payment in pair:
			if not payment is Dictionary:
				return false
			for key in ["need", "paid", "deserted"]:
				if not payment.get(key) is int or payment[key] < 0:
					return false
			if payment.paid > payment.need:
				return false
	for i in data.orders.size():
		var entry = data.orders[i]
		if not entry is Dictionary or entry.get("id") != i + 1:
			return false
		for key in ["issued", "destination", "step", "cost", "closed"]:
			if not entry.get(key) is int:
				return false
		if entry.destination not in GRAIN_CITIES or entry.issued < 1 or entry.issued > 12:
			return false
		if entry.get("route") != [0, entry.destination] and entry.get("route") != [0, 4, entry.destination]:
			return false
		if entry.cost != (12 if entry.route.size() == 2 else 30) or entry.step < 0 or entry.step >= entry.route.size():
			return false
		if not entry.get("detail") is String or not entry.get("status") in ["在途", "折返中", "签收", "迟到", "退仓", "损失"]:
			return false
		if entry.status in ["在途", "折返中"]:
			if i != data.orders.size() - 1 or entry.closed != 0 or entry.step == entry.route.size() - 1:
				return false
		elif entry.closed < 0 or entry.closed > 12:
			return false
		if data.has("office"):
			if not OFFICERS.has(entry.get("issuer")):
				return false
			if entry.status in ["在途", "折返中"]:
				if entry.get("closed_by") != "":
					return false
			elif not OFFICERS.has(entry.get("closed_by")):
				return false
	if data.has("affairs") and not Affairs.valid(data.affairs):
		return false
	if data.has("office"):
		return _valid_office(data.office, data.orders)
	return Market.valid(data)

func _valid_office(office: Variant, orders: Array) -> bool:
	if not office is Dictionary or not OFFICERS.has(office.get("actor")) or not OFFICERS.has(office.get("holder")):
		return false
	if not office.get("handover_month") is int or office.handover_month < 0 or office.handover_month > 12:
		return false
	if (office.holder == FIRST_OFFICER) != (office.handover_month == 0):
		return false
	if not office.get("promise") is Dictionary:
		return false
	var pledge: Dictionary = office.promise
	if pledge.is_empty():
		return true
	if not OFFICERS.has(pledge.get("issuer")) or pledge.get("city") not in GRAIN_CITIES:
		return false
	if not pledge.get("season") is int or pledge.season not in range(4) or not pledge.get("order_id") is int:
		return false
	match pledge.get("status"):
		"待履行":
			return pledge.order_id == 0 and pledge.get("closed_by") == ""
		"失约":
			return pledge.order_id == 0 and OFFICERS.has(pledge.get("closed_by"))
		"已履行":
			if pledge.order_id < 1 or pledge.order_id > orders.size():
				return false
			var receipt: Dictionary = orders[pledge.order_id - 1]
			return (receipt.status == "签收" and receipt.destination == pledge.city
				and receipt.closed_by == pledge.get("closed_by") and _quarter(receipt.issued - 1) == pledge.season)
	return false
