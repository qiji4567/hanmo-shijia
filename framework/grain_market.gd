extends RefCounted
## A batch held in Luoyang can be sold once or forwarded to the army granary.

static func balance(campaign: Dictionary) -> int:
	var amount := 0
	for sale in campaign.get("sales", {}).values():
		amount += int(sale.price)
	for order in campaign.get("orders", []):
		amount -= int(order.get("cash_fee", 0))
	return amount

static func sold(campaign: Dictionary, dispatch_month: int) -> bool:
	return campaign.get("sales", {}).has(dispatch_month)

static func price(world) -> int:
	var g: Dictionary = world.grain_campaign
	if g.is_empty() or g.atlas_supply.is_empty() or world.month >= 12 or world.finished() or not world._holds_grain_office():
		return 0
	var batch_month: int = g.atlas_supply.month
	if g.atlas_receipts.has(batch_month) or sold(g, batch_month):
		return 0
	# The two garrisons each seek one month's food. Recent local sales ease demand.
	var demand := 0
	for city in world.GRAIN_CITIES:
		demand += maxi(0, world._guard_ration(city) - int(world.stores[city]))
	var recent := 0
	for sale in g.get("sales", {}).values():
		if int(sale.month) + 2 >= world.month: recent += 1
	return clampi(36 + ceili(demand / 5.0) - recent * 6, 18, 72)

static func sell(world) -> int:
	var offer := price(world)
	if offer == 0: return 0
	var g: Dictionary = world.grain_campaign
	if not g.has("sales"): g.sales = {}
	g.sales[g.atlas_supply.month] = {"month": world.month, "price": offer}
	g.atlas_supply.clear()
	return offer

static func valid(campaign: Dictionary) -> bool:
	var sales: Variant = campaign.get("sales", {})
	if not sales is Dictionary: return false
	for key in sales:
		var sale: Variant = sales[key]
		if not key is int or key < 0 or key >= 12 or campaign.atlas_receipts.has(key): return false
		if not sale is Dictionary or not sale.get("price") is int or not sale.get("month") is int: return false
		if sale.price < 18 or sale.price > 72 or sale.month < key or sale.month >= 12: return false
	for order in campaign.orders:
		if not order.get("cash_fee", 0) is int or order.get("cash_fee", 0) < 0 or order.get("cash_fee", 0) > int(order.cost):
			return false
	return balance(campaign) >= 0
