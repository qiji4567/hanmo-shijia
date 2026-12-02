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
	["寿春","建业"],["建业","会稽"],["建业","江浦镇"],["长沙","南海"],["南海","交趾"]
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

func _init(settlements: Array = Places.CITIES, routes: Array = ROADS, goods: Dictionary = GOODS) -> void:
	cargo_by_origin = goods
	for site in settlements:
		sites[site[0]]=site
		neighbors[site[0]]=[]
	for pair in routes:
		neighbors[pair[0]].append(pair[1])
		neighbors[pair[1]].append(pair[0])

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
	return receipt
