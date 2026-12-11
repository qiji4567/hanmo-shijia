extends RefCounted
## Scenario establishments. Opening stocks are the previous season's materials;
## subsequent output is processed from a measured stock and added to the local market.
const Geo := preload("res://atlas/map_geography.gd")
const PLANTS := {
	"桑田乡":{"good":"生丝","person":"桑户陶素","source":"桑园蚕棚","raw":"蚕茧","make":"缫丝","gather_seasons":[0,1],"ratio":3},
	"河津镇":{"good":"陶器","person":"陶工陈钧","source":"河阶泥坑","raw":"坯泥","make":"制陶","gather_seasons":[0,1,2,3],"ratio":3},
	"竹里村":{"good":"竹材","person":"竹工邓篁","source":"山边竹林","raw":"竹竿","make":"剖竹","gather_seasons":[0,1,2,3],"ratio":2},
	"锦水乡":{"good":"麻布","person":"织户田素","source":"河边麻田","raw":"麻纤","make":"纺织","gather_seasons":[1,2],"ratio":4},
	"江浦镇":{"good":"干鱼","person":"渔户孙川","source":"江湾渔场","raw":"鲜鱼","make":"晾鱼","gather_seasons":[0,1,2],"ratio":3},
}
var shops := {}
var offsets := {}

func setup(sites: Dictionary,contracts: Dictionary) -> void:
	for place: String in PLANTS:
		var plant: Dictionary = PLANTS[place]
		if not contracts.has(place) or contracts[place][1]!=plant.good: continue
		var opening := 1800 if plant.raw=="坯泥" else 60
		shops[place] = {"source":opening,"opening":opening,"renewed":0,"gathered":0,
			"raw":0,"made":0,"note":"上季所产已交货栈"}
		offsets[place] = (float(sites[place][1])-Geo.CLOCK_LONGITUDE)/15.

func queue_shifts(from: float,to: float,events: Array) -> float:
	var earliest := INF
	for place: String in shops:
		var offset: float = offsets[place]
		var day := floori((from+offset)/24.)
		for shift: int in [7,15]:
			var next := day*24.+shift-offset
			if next<=from: next += 24.
			while next<=to:
				events.append({"hour":next,"shop":place,"shift":shift})
				next += 24.
			earliest = minf(earliest,next)
	return earliest

func work(place: String,shift: int,season: int,weather: Dictionary) -> int:
	var plant: Dictionary = PLANTS[place]
	var s: Dictionary = shops[place]
	var cold: bool = weather.get("temp",16.)<1.
	var wet: bool = weather.get("kind",0) in [2,4]
	if shift==7:
		if not season in plant.gather_seasons:
			s.note = "未到取%s的季节" % plant.raw
			return 0
		if plant.raw!="坯泥" and not cold:
			# Breeding, regrowth and maturing fibre replenish harvestable resources
			# at their own sites. A worked clay pit does not renew in the game.
			var growth := mini(8,120-int(s.source))
			s.renewed += growth
			s.source += growth
		if cold or (wet and plant.raw=="鲜鱼"):
			s.note = "因天候留在作坊整具"
			return 0
		var drawn := mini(12,s.source)
		s.source -= drawn
		s.raw += drawn
		s.gathered += drawn
		s.note = "自%s取%s %d份" % [plant.source,plant.raw,drawn]
		return 0
	if wet and plant.raw in ["鲜鱼","坯泥"]:
		s.note = "等天晴再晾晒"
		return 0
	var made := mini(4,floori(float(s.raw)/int(plant.ratio)))
	s.raw -= made*int(plant.ratio)
	s.made += made
	s.note = "%s，一次交栈%d份" % [plant.make,made] if made>0 else "原料不足，等下次取料"
	return made

func valid(data: Variant) -> bool:
	if not data is Dictionary or data.size()!=shops.size(): return false
	for place: String in shops:
		var s = data.get(place)
		if not s is Dictionary or s.get("opening")!=shops[place].opening or not s.get("note") is String: return false
		for key in ["source","renewed","gathered","raw","made"]:
			if not s.get(key) is int or s[key]<0: return false
		if s.source!=s.opening+s.renewed-s.gathered or s.raw!=s.gathered-s.made*PLANTS[place].ratio: return false
	return true
