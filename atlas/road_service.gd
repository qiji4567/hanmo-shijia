extends RefCounted

const Geography = preload("res://atlas/map_geography.gd")
const Places = preload("res://atlas/settlement_catalog.gd")
const Equids = preload("res://atlas/road_equids.gd")
const SPEED := {"马车":5., "驴车":3.6, "行人":4.}
const SHIFT_HOURS := 11.
# Hours of daylight work between departures at each terminal.
const HEADWAY := {
	"大马路":{"马车":5.5,"驴车":11.,"行人":3.67},
	"官马路":{"马车":11.,"驴车":11.,"行人":5.5},
	"民马路":{"驴车":5.5,"行人":3.67},
}

var index: int
var goods: Dictionary
var start: String
var end: String
var road_class: String
var distance_km: float
var solar_offset: float
var crews: Array[Dictionary] = []
var delay := 0.0
var held_since := -1.0

func _init(route_index:int, a:Array, b:Array, freight:Dictionary) -> void:
	index = route_index
	goods = freight
	start = a[0]
	end = b[0]
	var low_rank := mini(a[3], b[3])
	if low_rank < Places.Rank.COUNTY: road_class = "民马路"
	elif low_rank >= Places.Rank.COMMANDERY: road_class = "大马路"
	else: road_class = "官马路"
	var lat_a := deg_to_rad(float(a[2]))
	var lat_b := deg_to_rad(float(b[2]))
	var arc := pow(sin((lat_a-lat_b)*.5),2) + cos(lat_a)*cos(lat_b)*pow(sin(deg_to_rad(float(a[1])-float(b[1]))*.5),2)
	distance_km = maxf(.001,12742.*asin(sqrt(clampf(arc,0.,1.))))
	solar_offset = Geography.local_hour(12., (float(a[1])+float(b[1]))*.5) - 12.
	_plan()

func set_distance(km:float) -> void:
	if is_equal_approx(distance_km,km): return
	distance_km = maxf(.001,km)
	_plan()

func _plan() -> void:
	crews.clear()
	var cadence: Dictionary = HEADWAY[road_class]
	var lane := 0
	for kind:String in cadence:
		var from_end := lane%2==1
		if goods.has(end) and goods[end][0]==start: from_end = true
		elif goods.has(start) and goods[start][0]==end: from_end = false
		var origin := end if from_end else start
		var dest := start if from_end else end
		var freight := _freight(origin,dest,kind)
		var round_trip := 2.*(.8+distance_km/float(SPEED[kind]))
		var count := maxi(1,ceili(round_trip/float(cadence[kind])))
		var spacing := round_trip/count
		for departure in count:
			var offset := spacing*(departure+fmod(float(index)*.137+lane*.631,1.))
			_add_crew(kind,from_end,distance_km,.8,offset,freight,false)
		lane += 1
	# Both terminals have their own crew taking loads between market and road station.
	for side in 2:
		var kind := "马车" if road_class != "民马路" else "驴车"
		var length := minf(.42,distance_km*.24)
		var dwell := SHIFT_HOURS / 16. - length / float(SPEED[kind])
		_add_crew(kind, side==1, length, dwell, fmod((index+side)*.09,dwell), "转运货担",true)

func _freight(origin:String,dest:String,kind:String) -> String:
	if kind == "行人": return ""
	if goods.has(origin) and goods[origin][0] == dest: return goods[origin][1]
	return "驿站行李" if kind == "马车" else "集市杂货"

const SURNAMES := "陈李王杨张马许杜宋田赵韩卢范苏周曹郑沈袁顾钱崔何吴刘徐邓董姜"
const FIRST_NAMES := "安禾长伯允元子平世石文叔仲公明季正守"
const LAST_NAMES := "良生远庆和山宁成谦章川达真简秋信德宽"

func _add_crew(kind:String,from_end:bool,length:float,dwell:float,offset:float,freight:String,local:bool) -> void:
	var job := "马夫" if kind == "马车" else ("赶驴人" if kind == "驴车" else "脚夫")
	var id := "road-%d-%d" % [index,crews.size()]
	var name_seed := absi((start+end+id).hash())
	var full_name := SURNAMES[name_seed%SURNAMES.length()]+FIRST_NAMES[floori(float(name_seed)/31.)%FIRST_NAMES.length()]+LAST_NAMES[floori(float(name_seed)/577.)%LAST_NAMES.length()]
	crews.append({"id":id, "kind":kind,"driver":job+full_name,"home":end if from_end else start,
		"animal_name":"" if kind=="行人" else Equids.name_for(id,kind),
		"person_id":id+"/driver","animal_id":"" if kind=="行人" else id+"/animal","from_end":from_end,
		"length":length,"dwell":dwell,"offset":offset,"freight":freight,"local_haul":local})

# Integrated working hours. Distance stays constant at noon and through the night.
func work_clock(hour:float) -> float:
	var local := hour + solar_offset
	var tod := fposmod(local,24.)
	return floor(local/24.)*SHIFT_HOURS + clampf(tod-6.,0.,6.) + clampf(tod-13.,0.,5.)

# First whole elapsed hour by which the crew has completed the required work.
func elapsed_hours(departure:float,work:float) -> int:
	var target := work_clock(departure)+work
	var low := 1
	var high := ceili(work/SHIFT_HOURS+1.)*24
	while low < high:
		var mid := floori((low+high)*.5)
		if work_clock(departure+mid) >= target: high = mid
		else: low = mid+1
	return low

func set_held(held:bool,hour:float) -> void:
	if held and held_since < 0.:
		held_since = hour
	elif not held and held_since >= 0.:
		delay += work_clock(hour)-work_clock(held_since)
		held_since = -1.

func traffic(reverse:bool,hour:float) -> Array[Dictionary]:
	var tod := fposmod(hour + solar_offset,24.)
	var daytime := (tod>=6. and tod<12.) or (tod>=13. and tod<18.)
	var work := work_clock(held_since if held_since>=0. else hour)-delay
	var result: Array[Dictionary] = []
	for crew in crews:
		var speed:float = SPEED[crew.kind]
		var leg:float = crew.length/speed
		var half_cycle:float = leg + crew.dwell
		var phase := fposmod(work+crew.offset,2.*half_cycle)
		var outbound := phase < half_cycle
		var half_phase := fposmod(phase,half_cycle)
		var rolling:bool = half_phase>=crew.dwell
		var metres_fraction := clampf((half_phase-crew.dwell)/leg,0.,1.)
		var km:float = crew.length*(metres_fraction if outbound else 1.-metres_fraction)
		var base := end if crew.from_end else start
		var far := start if crew.from_end else end
		if crew.local_haul: far = base+"郊驿"
		var forward:bool = outbound != crew.from_end
		if crew.from_end: km = distance_km-km
		if reverse:
			km = distance_km-km
			forward = not forward
		var activity: String
		if held_since>=0.: activity = "封路等候"
		elif not daytime: activity = "午歇" if tod>=12. and tod<13. else "宿歇"
		elif not rolling: activity = ("歇脚" if crew.kind=="行人" else ("装车" if outbound else "卸车"))
		elif crew.kind=="行人": activity = "步行赶路"
		else: activity = "赶车送货" if outbound else "赶空车回程"
		var moving: bool = daytime and rolling and held_since<0.
		result.append({"animal_name":crew.animal_name,
			"animal_activity":"" if crew.kind=="行人" else Equids.duty(tod,moving,held_since>=0.),
			"person_activity":Equids.driver_duty(tod,moving,crew.kind=="行人",held_since>=0.),"id":crew.id,"kind":crew.kind,"driver":crew.driver,"local_haul":crew.local_haul,
			"home":crew.home,"person_id":crew.person_id,"animal_id":crew.animal_id,
			"origin":base if outbound else far, "destination":far if outbound else base,
			"progress":clampf(km/distance_km,0.,1.),"km":km,"forward":forward,"speed_kmh":speed,
			"activity":activity,"moving":moving,"dwell_fraction":clampf(half_phase/float(crew.dwell),0.,1.),
			"cargo":"","units":0,"planned_cargo":crew.freight if outbound else ""})
	return result
