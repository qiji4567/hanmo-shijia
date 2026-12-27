extends RefCounted

const Market = preload("res://framework/grain_market.gd")
const Ledger = preload("res://atlas/freight_ledger.gd")
const MERCH_PER_BATCH := 12
const Service = preload("res://atlas/road_service.gd")
const Places = preload("res://atlas/settlement_catalog.gd")
# Game itineraries. Pairs are undirected, and use the names in the atlas catalog.
const ROADS = [
	["洛阳","长安"],["洛阳","许县"],["洛阳","邺"],["洛阳","晋阳"],
	["洛阳","柳溪村"],["洛阳","桑田乡"],["洛阳","河津镇"],["柳溪村","桑田乡"],
	["长安","武威"],["长安","汉中"],["武威","敦煌"],["汉中","武都"],["汉中","梓潼"],
	["梓潼","成都"],["成都","永昌"],["成都","竹里村"],["成都","锦水乡"],
	["邺","晋阳"],["邺","蓟"],["蓟","辽东"],["邺","临淄"],["临淄","下邳"],
	["下邳","寿春"],["许县","寿春"],["许县","襄阳"],["襄阳","江陵"],["江陵","长沙"],
	["寿春","建业"],["建业","会稽"],["建业","江浦镇"],["长沙","南海"],["南海","交趾"],
	["洛阳","嵩山寨"],["许县","嵩山寨"],["长安","太白寨"],["汉中","太白寨"],
	["成都","青城寨"],["竹里村","青城寨"]
]
const GOODS = {
	"柳溪村":["洛阳","粟米"],"桑田乡":["洛阳","生丝"],"河津镇":["洛阳","陶器"],
	"竹里村":["成都","竹材"],"锦水乡":["成都","麻布"],"江浦镇":["建业","干鱼"]
}
const VILLAGE_GRAIN_PER_BATCH := 100
const ARMY_GRAIN_PER_BATCH := 100
const WEATHER_COST = [1.,1.,1.35,1.20,1.65]

var neighbors:Dictionary={}
var sites:Dictionary={}
var last_dispatch_day:Dictionary={}
var received:Dictionary={}
var closures:Dictionary={}

var freight: Ledger
var services: Array[Service] = []
var links := {}
var closure_revision := 0

var cargo_by_origin: Dictionary
var campaign_world
var source_village

func _init(settlements: Array = Places.CITIES, routes: Array = [], goods: Dictionary = GOODS) -> void:
	cargo_by_origin = goods
	if routes.is_empty():
		routes = weave(settlements)
	for site in settlements:
		sites[site[0]]=site
		neighbors[site[0]]=[]
		links[site[0]]={}
	for pair in routes:
		if not neighbors.has(pair[0]) or not neighbors.has(pair[1]):
			continue
		neighbors[pair[0]].append(pair[1])
		neighbors[pair[1]].append(pair[0])
		var line := Service.new(services.size(),sites[pair[0]],sites[pair[1]],goods)
		services.append(line)
		links[pair[0]][pair[1]] = line
		links[pair[1]][pair[0]] = line

func set_route_distance(a:String,b:String,km:float) -> void:
	links[a][b].set_distance(km)

func road_class(a:String,b:String) -> String:
	if not links.has(a) or not links[a].has(b): return ""
	return links[a][b].road_class

func traffic_on(a:String,b:String,absolute_hour:float) -> Array[Dictionary]:
	if not links.has(a) or not links[a].has(b): return []
	var line: Service = links[a][b]
	var rows := line.traffic(a != line.start, absolute_hour)
	if freight != null:
		for row: Dictionary in rows:
			if row.kind == "行人": continue
			var cargo: Dictionary = freight.loads.get(row.id,{})
			row.units = cargo.get("units",0)
			row.cargo = cargo.get("good","")
			if row.moving: row.activity = "赶空车" if cargo.is_empty() else "赶车送货"
			if row.activity in ["装车","卸车"]:
				var unloading: bool = row.dwell_fraction<.5
				var progress: float = row.dwell_fraction*2. if unloading else (row.dwell_fraction-.5)*2.
				if unloading and cargo.is_empty():
					row.activity = "查验空车"
				elif not unloading and cargo.is_empty():
					row.activity = "点货待装"
				else:
					row.activity = ("%s %d%%" % ["卸车" if unloading else "装车",floori(progress*100.)])
				row.person_activity = row.activity
			if not cargo.is_empty():
				row.shipment = cargo.duplicate()
				var store := "公仓" if cargo.good in Ledger.GRAINS else "货栈"
				row.pickup = str(cargo.origin)+(store if cargo.leg=="集货" else "郊驿")
				row.dropoff = str(cargo.dest)+(store if cargo.leg=="进城" else "郊驿")
				if cargo.leg=="集货": row.dropoff = str(cargo.origin)+"郊驿"
				if cargo.leg=="进城": row.pickup = str(cargo.dest)+"郊驿"
				row.activity += " · %s%s %d份" % [cargo.leg,row.cargo,row.units]
	return rows

func bind_freight(farms,hour:float) -> void:
	freight = Ledger.new()
	freight.setup(self,farms,hour)

func advance_freight(hour:float,season := 0,climate = null) -> void:
	if freight != null: freight.advance(hour,season,climate)

func freight_snapshot() -> Dictionary:
	return freight.snapshot()

func valid_freight_snapshot(data: Variant,hour: float) -> bool:
	return freight != null and freight.valid(data,hour)

func restore_freight(data: Dictionary) -> void:
	freight.restore(data)

func freight_report(place: String) -> String:
	return freight.report(place) if freight != null and sites.has(place) else ""

static func weave(settlements: Array, backbone: Array = ROADS) -> Array:
	var routes: Array = []
	var seen := {}
	var by_name := {}
	for site in settlements:
		by_name[str(site[0])] = site
	for pair in backbone:
		if by_name.has(str(pair[0])) and by_name.has(str(pair[1])):
			_link(routes, seen, str(pair[0]), str(pair[1]))
	var linked := {}
	for pair in routes:
		linked[pair[0]] = true
		linked[pair[1]] = true
	if linked.is_empty() and not settlements.is_empty():
		linked[str(settlements[0][0])] = true
	var missing: Array = []
	for site in settlements:
		if not linked.has(str(site[0])):
			missing.append(site)
	missing.sort_custom(func(a, b): return int(a[3]) > int(b[3]))
	for site in missing:
		var best := ""
		var best_d := INF
		for other_name in linked.keys():
			if not by_name.has(other_name):
				continue
			var gap := _km(site, by_name[other_name])
			if gap < best_d:
				best_d = gap
				best = other_name
		if best != "":
			_link(routes, seen, str(site[0]), best)
			linked[str(site[0])] = true
	for site in settlements:
		if int(site[3]) < Places.Rank.COUNTY:
			continue
		var nearby: Array = []
		for other in settlements:
			if str(other[0]) == str(site[0]) or int(other[3]) < Places.Rank.COUNTY:
				continue
			nearby.append([_km(site, other), str(other[0])])
		nearby.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		var added := 0
		for item in nearby:
			if added >= 2 or float(item[0]) > 220.0:
				break
			var key := _pair_key(str(site[0]), str(item[1]))
			if seen.has(key):
				continue
			_link(routes, seen, str(site[0]), str(item[1]))
			added += 1
	return routes

static func _link(routes: Array, seen: Dictionary, a: String, b: String) -> void:
	if a == b:
		return
	var key := _pair_key(a, b)
	if seen.has(key):
		return
	seen[key] = true
	routes.append([a, b])

static func _pair_key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

static func _km(a: Array, b: Array) -> float:
	var lat_a := deg_to_rad(float(a[2]))
	var lat_b := deg_to_rad(float(b[2]))
	var arc := pow(sin((lat_a - lat_b) * 0.5), 2) + cos(lat_a) * cos(lat_b) * pow(sin(deg_to_rad(float(a[1]) - float(b[1])) * 0.5), 2)
	return 12742.0 * asin(sqrt(clampf(arc, 0.0, 1.0)))

func set_closures(next:Dictionary,hour:float) -> void:
	advance_freight(hour)
	if freight != null: freight.wake_at = -INF
	closure_revision += 1
	closures = next
	for line in services:
		line.set_held(closures.has(line.start) or closures.has(line.end),hour)

func traffic_snapshot() -> Array:
	var result := []
	for line in services:
		result.append([line.delay,line.held_since])
	return result

func valid_traffic_snapshot(snapshot:Variant,hour:float) -> bool:
	if not snapshot is Array or snapshot.size() != services.size(): return false
	for row in snapshot:
		if not row is Array or row.size()!=2: return false
		for v in row:
			if not v is float or not is_finite(v): return false
		if row[0]<0. or row[0]>hour or (row[1]!=-1. and (row[1]<0. or row[1]>hour)): return false
	return true

func restore_traffic(snapshot:Array) -> void:
	for i in services.size():
		services[i].delay = snapshot[i][0]
		services[i].held_since = snapshot[i][1]

func closure_note(origin: String, destination: String) -> String:
	return closures.get(origin, closures.get(destination, ""))

func quote(origin:String,destination:String,kind:int,day:int,available_grain:int = -1,departure_hour:float = -1.)->Dictionary:
	if not neighbors.has(origin) or destination not in neighbors[origin]: return {}
	var km:=maxi(1,roundi(links[origin][destination].distance_km))
	var hours:=ceili(km/5.*float(WEATHER_COST[kind]))
	var cargo:=""
	if cargo_by_origin.has(origin) and cargo_by_origin[origin][0]==destination and last_dispatch_day.get(origin,-1)!=day:
		cargo=cargo_by_origin[origin][1]
	var trip := {"origin":origin,"destination":destination,"km":km,"hours":hours,"day":day,"cargo":cargo}
	if departure_hour >= 0.:
		var service: Service = links[origin][destination]
		var work_hours:float = service.distance_km/5.*float(WEATHER_COST[kind])
		trip.departure_hour = departure_hour
		trip.work_hours = work_hours
		trip.hours = service.elapsed_hours(departure_hour,work_hours)
	if cargo in Ledger.GRAINS:
		if available_grain < 0 and freight != null: available_grain = freight.grain_available(origin,cargo)
		elif available_grain < 0 and origin == "柳溪村" and source_village!=null: available_grain = source_village.state.economy.grain
		if available_grain >= 0 and available_grain < VILLAGE_GRAIN_PER_BATCH:
			trip.cargo = ""
			trip.supply_note = "柳溪公仓凑不足一批粟米，本程空车" if origin=="柳溪村" and cargo=="粟米" else "%s公仓凑不足一批%s，本程空车" % [origin,cargo]
			return trip
	if cargo != "" and not cargo in Ledger.GRAINS:
		var available := available_grain
		if available < 0 and freight != null: available = int(freight.yards[origin].market.get(cargo,0))
		if available >= 0 and available < MERCH_PER_BATCH:
			trip.cargo = ""
			trip.supply_note = "货栈凑不足一批，本程空车"
			return trip
	if _grain_active():
		var campaign: Dictionary = campaign_world.grain_campaign
		var depot: Dictionary = campaign.atlas_supply
		if cargo == "粟米" and origin == "柳溪村" and destination == "洛阳" and campaign_world.month < 12:
			if depot.is_empty() and not campaign.atlas_receipts.has(campaign_world.month) and not Market.sold(campaign, campaign_world.month):
				trip["collect_month"] = campaign_world.month
				trip["supply_note"] = "抵洛后可转运许县，折军粮 %d" % ARMY_GRAIN_PER_BATCH
		elif origin == "洛阳" and destination == "许县" and depot.get("month", -1) in range(12):
			trip["transfer_month"] = depot.month
			trip["supply_note"] = "随车转运许县军粮 %d" % ARMY_GRAIN_PER_BATCH
	return trip

func journey_fraction(trip:Dictionary,elapsed:float) -> float:
	if not trip.has("departure_hour"): return clampf(elapsed/float(trip.hours),0.,1.)
	var line: Service = links[trip.origin][trip.destination]
	var moved := line.work_clock(trip.departure_hour+elapsed)-line.work_clock(trip.departure_hour)
	return clampf(moved/float(trip.work_hours),0.,1.)

func journey_activity(trip:Dictionary,elapsed:float) -> String:
	if not trip.has("departure_hour"): return "赶路"
	var line: Service = links[trip.origin][trip.destination]
	var hour := fposmod(trip.departure_hour+elapsed+line.solar_offset,24.)
	if hour<6. or hour>=18.: return "夜间停宿"
	if hour>=12. and hour<13.: return "午间歇脚"
	return "赶路"

func load_cargo(quote_data: Dictionary) -> Dictionary:
	var trip := quote_data.duplicate()
	if trip.cargo in Ledger.GRAINS and (freight!=null or (source_village!=null and trip.origin=="柳溪村")):
		var stock: int = freight.grain_available(trip.origin,trip.cargo) if freight != null else source_village.state.economy.grain
		if stock < VILLAGE_GRAIN_PER_BATCH:
			var item: String = trip.cargo
			trip.cargo = ""
			trip.erase("collect_month")
			trip.supply_note = "柳溪公仓凑不足一批粟米，本程空车" if trip.origin=="柳溪村" and item=="粟米" else "%s公仓凑不足一批%s，本程空车" % [trip.origin,item]
			return trip
		if freight!=null: freight.withdraw_grain(trip.origin,trip.cargo,VILLAGE_GRAIN_PER_BATCH)
		else: source_village.state.economy.grain -= VILLAGE_GRAIN_PER_BATCH
		trip.grain_units = VILLAGE_GRAIN_PER_BATCH
	if freight != null and trip.cargo!="" and trip.cargo not in Ledger.GRAINS:
		var market: Dictionary = freight.yards[trip.origin].market
		if market.get(trip.cargo,0)<MERCH_PER_BATCH:
			trip.cargo = ""
			trip.supply_note = "货栈凑不足一批，本程空车"
		else:
			Ledger._add(market,trip.cargo,-MERCH_PER_BATCH)
			trip.merch_units = MERCH_PER_BATCH
	return trip

func return_cargo(trip: Dictionary) -> void:
	if freight != null and trip.has("merch_units"):
		Ledger._add(freight.yards[trip.origin].market,trip.cargo,trip.merch_units)
		trip.erase("merch_units")
	if trip.has("grain_units") and (freight!=null or source_village!=null):
		if freight!=null: freight.deposit(trip.origin,trip.cargo,trip.grain_units)
		else: source_village.state.economy.grain += trip.grain_units
		trip.erase("grain_units")

func _grain_active() -> bool:
	return campaign_world != null and not campaign_world.grain_campaign.is_empty() \
		and campaign_world.grain_campaign.result == "" and campaign_world.owner[0] == campaign_world.player

func receive(trip:Dictionary)->String:
	var receipt:="%s → %s，行程 %d 小时" % [trip.origin,trip.destination,trip.hours]
	if trip.cargo!="" and last_dispatch_day.get(trip.origin,-1)!=trip.day:
		var campaign_collect: bool = _grain_active() and trip.has("collect_month") and trip.collect_month in range(12) \
			and campaign_world.grain_campaign.atlas_supply.is_empty() \
			and not campaign_world.grain_campaign.atlas_receipts.has(trip.collect_month) \
			and not Market.sold(campaign_world.grain_campaign,trip.collect_month)
		if freight != null:
			if trip.has("merch_units"):
				Ledger._add(freight.yards[trip.destination].market,trip.cargo,trip.merch_units)
			elif trip.has("grain_units") and not campaign_collect:
				freight.deposit(trip.destination,trip.cargo,trip.grain_units)
		last_dispatch_day[trip.origin]=trip.day
		received[trip.destination]=int(received.get(trip.destination,0))+1
		receipt+="　%s入仓 1 批（累计 %d 批）" % [trip.cargo,received[trip.destination]]
		if campaign_collect:
			campaign_world.grain_campaign.atlas_supply["month"] = trip.collect_month
			receipt += "　粟米已存洛阳，沿驿路至许县可交军仓"
	else:
		receipt+="　乡货累计 %d 批" % received.get(trip.destination,0)
	if _grain_active() and trip.has("transfer_month"):
		var depot: Dictionary = campaign_world.grain_campaign.atlas_supply
		if depot.get("month", -1) == trip.transfer_month:
			if campaign_world.receive_atlas_grain(trip.transfer_month, ARMY_GRAIN_PER_BATCH):
				depot.clear()
				receipt += "　许县军仓实收 %d 粮" % ARMY_GRAIN_PER_BATCH
	return receipt
