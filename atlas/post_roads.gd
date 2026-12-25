extends RefCounted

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
const WEATHER_COST = [1.,1.,1.35,1.20,1.65]

var neighbors:Dictionary={}
var sites:Dictionary={}
var last_dispatch_day:Dictionary={}
var received:Dictionary={}

var cargo_by_origin: Dictionary

func _init(settlements: Array = Places.CITIES, routes: Array = [], goods: Dictionary = GOODS) -> void:
	cargo_by_origin = goods
	if routes.is_empty():
		routes = weave(settlements)
	for site in settlements:
		sites[site[0]]=site
		neighbors[site[0]]=[]
	for pair in routes:
		if not neighbors.has(pair[0]) or not neighbors.has(pair[1]):
			continue
		neighbors[pair[0]].append(pair[1])
		neighbors[pair[1]].append(pair[0])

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

func quote(origin:String,destination:String,kind:int,day:int)->Dictionary:
	if not neighbors.has(origin) or destination not in neighbors[origin]: return {}
	var a:Array=sites[origin]
	var b:Array=sites[destination]
	var lat_a:=deg_to_rad(float(a[2]))
	var lat_b:=deg_to_rad(float(b[2]))
	var arc:=pow(sin((lat_a-lat_b)*.5),2)+cos(lat_a)*cos(lat_b)*pow(sin(deg_to_rad(float(a[1])-float(b[1]))*.5),2)
	var km:=maxi(1,roundi(12742.*asin(sqrt(clampf(arc,0.,1.)))))
	var hours:=ceili(km/5.*float(WEATHER_COST[kind]))
	var cargo:=""
	if cargo_by_origin.has(origin) and cargo_by_origin[origin][0]==destination and last_dispatch_day.get(origin,-1)!=day:
		cargo=cargo_by_origin[origin][1]
	return {"origin":origin,"destination":destination,"km":km,"hours":hours,"day":day,"cargo":cargo}

func receive(trip:Dictionary)->String:
	var receipt:="%s → %s，行程 %d 小时" % [trip.origin,trip.destination,trip.hours]
	if trip.cargo!="" and last_dispatch_day.get(trip.origin,-1)!=trip.day:
		last_dispatch_day[trip.origin]=trip.day
		received[trip.destination]=int(received.get(trip.destination,0))+1
		receipt+="　%s入仓 1 批（累计 %d 批）" % [trip.cargo,received[trip.destination]]
	else:
		receipt+="　乡货累计 %d 批" % received.get(trip.destination,0)
	return receipt
