extends RefCounted
## The neutral Liang granary lends its own boats and grain. The opposing faction signs the truce.

const LIANG := 6
const AID := 100
const REPAYMENT := 110
const FERRY_FEE := 16
const TRUCE_GIFT := 40
const RELIEF := 60

static func initial() -> Dictionary:
	return {"pass_start": 0, "pass_end": 0, "debt_start": 0, "debt_due": 0,
		"debt": "", "closed_from": 0, "closed_to": 0, "truce_start": 0, "truce_end": 0,
		"report_month": 0, "reported_stock": 0, "battles": [], "raids": []}

static func ferry_reason(w, period: int) -> String:
	var a: Dictionary = w.grain_campaign.affairs
	if a.closed_from > 0 and period >= a.closed_from and period <= a.closed_to:
		return "梁国因欠粮封渡，可等开渡或经谯县绕行。"
	if a.pass_start > 0 and period >= a.pass_start:
		if period <= a.pass_end and a.debt != "失信" and w.owner[LIANG] == -1:
			return ""
		if period == a.pass_end + 1:
			return "梁国收船检修，本月封渡，可经谯县绕行。"
	if period in [4, 5, 7, 8]:
		return "汛期颍川渡口停航，可等水退或经谯县绕行。"
	return ""

static func bars_attack(w, attacker: int, defender: int, period: int) -> bool:
	if w.grain_campaign.is_empty() or attacker < 0 or defender < 0 or attacker == defender:
		return false
	var a: Dictionary = w.grain_campaign.affairs
	return a.truce_start > 0 and period >= a.truce_start and period <= a.truce_end

static func actions(w) -> Dictionary:
	var choices := {}
	if w.grain_campaign.is_empty() or w.finished() or w.battle != null:
		return choices
	var a: Dictionary = w.grain_campaign.affairs
	var period := int(w.month) + 1
	if w._holds_grain_office() and w.owner[0] == w.player and period <= 12:
		if w.owner[LIANG] == -1:
			if a.report_month != period:
				choices["report"] = "听梁国来使报仓数"
			if a.pass_start == 0 and a.debt != "失信" and w.stores[0] >= FERRY_FEE and period <= 10:
				choices["pass"] = "付 16 石租渡船两月"
			if a.debt == "" and w.stores[LIANG] >= AID and period <= 11:
				choices["aid"] = "向梁国借粮 100 石"
		if a.debt == "待偿":
			if w.stores[0] >= REPAYMENT:
				choices["repay"] = "归还本息 110 石"
			choices["repudiate"] = "拒还，承担封渡"
		if a.truce_start == 0 and w.capital(1 - w.player) >= 0 and w.army.is_empty() and w.stores[0] >= TRUCE_GIFT and period <= 11:
			choices["truce"] = "付 40 石与袁术停战两月"
		var target := raid_target(w)
		if target >= 0:
			choices["intercept"] = "截取%s军需，继续原路" % w.NAMES[target]
	for row in a.battles:
		if row.decision == "待处置" and w.owner[row.city] == w.player:
			choices["keep_%d" % row.id] = "%s留粮守城" % w.NAMES[row.city]
			if w._holds_grain_office() and w.stores[row.city] >= RELIEF:
				choices["relief_%d" % row.id] = "%s拨 60 石赈民复耕" % w.NAMES[row.city]
	return choices

static func raid_target(w) -> int:
	var army: Dictionary = w.army
	if army.is_empty() or army.has("raid") or army.step < 1 or army.step != army.route.size() - 2:
		return -1
	var here: int = army.route[army.step]
	var city: int = army.route.back()
	if w.owner[here] != w.player or w.owner[city] != 1 - w.player or w.stores[city] <= 0:
		return -1
	if bars_attack(w, w.player, w.owner[city], w.month + 1):
		return -1
	for raid in w.grain_campaign.affairs.raids:
		if raid.city == city and raid.month == w.month + 1:
			return -1
	return city

static func transfer(w, source: int, target: int, amount: int, purpose: String, period: int) -> void:
	w._book_grain(source, -amount, purpose, period)
	w._book_grain(target, amount, purpose, period)

static func act(w, id: String) -> void:
	var a: Dictionary = w.grain_campaign.affairs
	var period := mini(int(w.month) + 1, 12)
	match id:
		"intercept":
			var city := raid_target(w)
			var amount := mini(w.stores[city], w.monthly_ration(w.army.force, w.army.leader))
			var raid_id := int(a.raids.size()) + 1
			w._book_grain(city, -amount, "%d 号军需在途被截" % raid_id, period)
			w.army.grain += amount
			w.army.raid = raid_id
			a.raids.append({"id": raid_id, "city": city, "month": period, "amount": amount})
			w.log_text = "截下%s军需 %d 石，已装入原军团，敌军中路运粮受阻。" % [w.NAMES[city], amount]
		"report":
			a.report_month = period
			a.reported_stock = w.stores[LIANG]
			w.log_text = "梁国来使报过本月仓数。"
		"pass":
			transfer(w, 0, LIANG, FERRY_FEE, "梁国两月渡船租金", period)
			a.pass_start = period
			a.pass_end = period + 1
			w.log_text = "租期内梁国出船，汛期可渡；期满次月收船检修。"
		"aid":
			transfer(w, LIANG, 0, AID, "梁国援粮本金", period)
			a.debt = "待偿"
			a.debt_start = period
			a.debt_due = period + 1
			w.log_text = "梁仓交付百石，许县须于 %d 月底前还本息 110 石。" % a.debt_due
		"repay":
			transfer(w, 0, LIANG, REPAYMENT, "偿还梁国粮援本息", period)
			a.debt = "已偿"
			w.log_text = "梁仓收回本息，粮援约已履行。"
		"repudiate":
			_default_debt(a, period)
			w.log_text = "梁国记下失信，即日起封渡两月，不再借船。"
		"truce":
			transfer(w, 0, w.capital(1 - w.player), TRUCE_GIFT, "停战礼粮", period)
			a.truce_start = period
			a.truce_end = period + 1
			w.log_text = "许县已付礼粮，曹袁两方至 %d 月底互不攻城。" % a.truce_end
		_:
			var row: Dictionary = a.battles[int(id.get_slice("_", 1)) - 1]
			if id.begins_with("relief_"):
				w._book_grain(row.city, -RELIEF, "战后赈粮垦田", period)
				w.fields[row.city] += 1
				row.decision = "拨六十石赈民，复耕一田"
			else:
				row.decision = "粮留城中，暂缓复耕"
			w.log_text = "%s，%s。" % [w.NAMES[row.city], row.decision]

static func _default_debt(a: Dictionary, closed_month: int) -> void:
	a.debt = "失信"
	a.closed_from = closed_month
	a.closed_to = closed_month + 1

static func month_end(w) -> void:
	var a: Dictionary = w.grain_campaign.affairs
	if a.debt == "待偿" and w.month >= a.debt_due:
		# The borrower can repay early. At maturity, honor the contract if the source is still solvent.
		if w.owner[0] == w.player and w.stores[0] >= REPAYMENT:
			transfer(w, 0, LIANG, REPAYMENT, "到期归还梁国本息", w.month)
			a.debt = "已偿"
		else:
			_default_debt(a, int(w.month) + 1)
			w.log_text += "　粮援逾期，梁国下月起封渡。"
	for row in a.battles:
		if row.decision == "待处置" and w.owner[row.city] != w.player:
			row.decision = "城池失守，赈济撤销"

static func record_battle(w) -> void:
	var rows: Array = w.grain_campaign.affairs.battles
	var city: int = w.battle.target
	rows.append({"id": rows.size() + 1, "city": city, "month": w.month, "won": w.battle.won,
		"friendly_loss": maxi(0, int(w.army.force) - w.battle.friendly_sum()),
		"enemy_loss": maxi(0, int(w.army.get("defenders_at_contact", w.soldiers[city])) - w.battle.enemy_sum()),
		"disarmed": w.battle.enemy_sum() if w.battle.won else 0,
		"decision": "待处置" if w.battle.won else "退军，无权处置城仓"})

static func pending_relief(w) -> bool:
	for row in w.grain_campaign.affairs.battles:
		if row.decision == "待处置" and w.owner[row.city] == w.player:
			return true
	return false

static func close_relief(w) -> void:
	for row in w.grain_campaign.affairs.battles:
		if row.decision == "待处置":
			row.decision = "冬末封仓，留粮守城"

static func ledger(w) -> PackedStringArray:
	var a: Dictionary = w.grain_campaign.affairs
	var lines := PackedStringArray()
	if a.report_month > 0:
		lines.append("梁国来使 %d 月见闻：当时仓内有粮 %d 石。" % [a.report_month, a.reported_stock])
	if a.pass_start > 0:
		lines.append("%d 月渡约　许县已付 16 石。梁国 %d—%d 月供船，%d 月收船封渡检修。" % [a.pass_start, a.pass_start, a.pass_end, a.pass_end + 1])
	if a.debt != "":
		lines.append("%d 月粮援　梁国实借百石，许县须于 %d 月底付还 110 石。%s。" % [a.debt_start, a.debt_due, a.debt])
		if a.debt == "失信":
			lines.append("梁国停借渡船，%d—%d 月封渡。" % [a.closed_from, a.closed_to])
	if a.truce_start > 0:
		lines.append("%d 月停战　许县已付礼粮 40 石，曹袁双方至 %d 月底互不攻城。" % [a.truce_start, a.truce_end])
	for raid in a.raids:
		lines.append("%d 月截%s军需 %d 石，原军团接粮，守军中路失去先手。" % [raid.month, w.NAMES[raid.city], raid.amount])
	for row in a.battles:
		lines.append("%d 月%s战后　我军损 %d，敌军损 %d，解甲归乡 %d 人。%s。" % [row.month, w.NAMES[row.city], row.friendly_loss, row.enemy_loss, row.disarmed, row.decision])
	return lines

static func valid(a: Variant) -> bool:
	if not a is Dictionary:
		return false
	for key in ["pass_start", "pass_end", "debt_start", "debt_due", "closed_from", "closed_to", "truce_start", "truce_end", "report_month", "reported_stock"]:
		if not a.get(key) is int or a[key] < 0 or (key != "reported_stock" and a[key] > 14):
			return false
	for pair in [["pass_start","pass_end"], ["truce_start","truce_end"], ["debt_start","debt_due"]]:
		if a[pair[1]] != (0 if a[pair[0]] == 0 else a[pair[0]] + 1) or a[pair[1]] > 12:
			return false
	if a.get("debt") not in ["", "待偿", "已偿", "失信"] or (a.debt == "") != (a.debt_start == 0):
		return false
	if (a.debt == "失信") != (a.closed_from > 0) or a.closed_to != (0 if a.closed_from == 0 else a.closed_from + 1):
		return false
	if not a.get("raids") is Array:
		return false
	for i in a.raids.size():
		var raid = a.raids[i]
		if not raid is Dictionary or raid.get("id") != i + 1 or raid.get("city") not in range(8):
			return false
		if raid.get("month") not in range(1,13) or not raid.get("amount") is int or raid.amount <= 0:
			return false
	if not a.get("battles") is Array:
		return false
	for i in a.battles.size():
		var row = a.battles[i]
		if not row is Dictionary or row.get("id") != i + 1 or row.get("city") not in range(8):
			return false
		if row.get("month") not in range(1,13) or not row.get("won") is bool:
			return false
		for key in ["friendly_loss", "enemy_loss", "disarmed"]:
			if not row.get(key) is int or row[key] < 0:
				return false
		if row.get("decision") not in ["待处置", "退军，无权处置城仓", "拨六十石赈民，复耕一田", "粮留城中，暂缓复耕", "城池失守，赈济撤销", "冬末封仓，留粮守城"]:
			return false
	return true
