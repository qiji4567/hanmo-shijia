extends RefCounted
## Registered farmsteads send their own surplus along a built access lane and
## the nearest end of its regional road. A dedicated carter stays with the cart.
const Layout = preload("res://atlas/road_layout.gd")
const Geo = preload("res://atlas/map_geography.gd")
const Land = preload("res://atlas/country_land.gd")
const Service = preload("res://atlas/road_service.gd")
const Equids = preload("res://atlas/road_equids.gd")
const SPEED: float = Service.SPEED["驴车"]
const LOAD_HOURS := .25
const DAYLIGHT := 10.0 # 07–12 and 13–18, including both handovers.
const CAPACITY := 12
const EPS := .0000001
var roads
var layout
var rural
var hour := 10.0
var links := {}

func setup(road_book, road_layout, farmsteads) -> void:
	roads = road_book
	layout = road_layout
	rural = farmsteads
	links.clear()
	hour = roads.freight.hour if roads.freight!=null else 10.0

func _bounds(index: int, share: float) -> bool:
	return index>=0 and index<layout.routes.size() and is_finite(share) and share>=0. and share<=1.

func _valid_lane(cell: Vector2i,pickup: Vector2,junction: Vector2,access_metres: float) -> bool:
	if not pickup.is_finite() or not junction.is_finite() or not is_finite(access_metres): return false
	if access_metres<0. or access_metres>1200.: return false
	if Land.project(pickup).distance_to(Vector2(cell)*512.)>800.: return false
	return absf(Land.project(pickup).distance_to(Land.project(junction))-access_metres)<=4.

func register(site: Dictionary,junction_geo: Vector2,road_index: int,share: float,access_metres: float) -> bool:
	if links.has(site.cell): return true
	if not rural.sites.has(site.cell) or not _bounds(road_index,share): return false
	var pickup: Vector2 = site.get("pickup",site.point)
	if not _valid_lane(site.cell,pickup,junction_geo,access_metres): return false
	var route: Dictionary = layout.routes[road_index]
	if Land.project(junction_geo).distance_to(Land.project(Layout.point_at(route,share)))>4.: return false
	var road_km: float = minf(share,1.-share)*route.distances[-1]/1000.
	var km := access_metres/1000.+road_km
	if km<=0. or _end_time(km)>DAYLIGHT: return false
	links[site.cell] = {"index":road_index,"share":share,"pickup":pickup,
		"junction":junction_geo,"access":access_metres,"km":km,"market":route.a if share<=.5 else route.b,
		"last_day":-1,"worked":-1.0,"units":0,"shipped":0,"delivered":0}
	return true

static func _end_time(km: float) -> float:
	return LOAD_HOURS*2.+2.*km/SPEED

static func _unload_time(km: float) -> float:
	return LOAD_HOURS*2.+km/SPEED

static func _work(local: float) -> float:
	return clampf(local-7.,0.,5.)+clampf(local-13.,0.,5.)

func _offset(site: Dictionary) -> float:
	return (Geo.longitude(site.point.x)-Geo.CLOCK_LONGITUDE)/15.

func _good(site: Dictionary) -> String:
	return "粟米" if site.book.sites[site.place].crop=="粟" else "稻米"

func _depart(site: Dictionary,link: Dictionary,day: int) -> void:
	link.last_day = day
	var surplus: int = site.book.public_grain(site.place)-12*site.book.house_count(site.place)
	if surplus<=0: return
	link.units = site.book.withdraw_grain(site.place,mini(surplus,CAPACITY))
	if link.units>0:
		link.worked = 0.
		link.shipped += link.units

func _work_for(site: Dictionary,link: Dictionary,elapsed: float) -> void:
	if link.worked<0.: return
	link.worked += elapsed
	if link.units>0 and link.worked+EPS>=_unload_time(link.km):
		var good := _good(site)
		roads.freight.deposit(link.market,good,link.units)
		link.delivered += link.units
		link.units = 0
	if link.worked+EPS>=_end_time(link.km): link.worked = -1.

func advance(absolute_hour: float) -> void:
	if absolute_hour<=hour or roads.freight==null: return
	for cell: Vector2i in links:
		var link: Dictionary = links[cell]
		if roads.services[link.index].held_since>=0.: continue
		var site: Dictionary = rural.sites[cell]
		var start := hour+_offset(site)
		var finish := absolute_hour+_offset(site)
		for day in range(floori(start/24.),floori(finish/24.)+1):
			var t0 := clampf(start-24.*day,0.,24.)
			var t1 := clampf(finish-24.*day,0.,24.)
			if t0<7. and t1>=7. and link.last_day<day and link.worked<0.:
				_depart(site,link,day)
			_work_for(site,link,_work(t1)-_work(t0))
	hour = absolute_hour

func _id(cell: Vector2i) -> String:
	return "rural-%d-%d" % [cell.x,cell.y]

func _driver(cell: Vector2i) -> String:
	var key: int = absi(hash(Vector3i(cell.x,cell.y,rural.seed_value)))
	var surname := Service.SURNAMES[key%Service.SURNAMES.length()]
	var first := Service.FIRST_NAMES[floori(float(key)/31.)%Service.FIRST_NAMES.length()]
	var last := Service.LAST_NAMES[floori(float(key)/577.)%Service.LAST_NAMES.length()]
	return "车夫"+surname+first+last

static func _from_home(link: Dictionary,worked: float) -> float:
	if worked<LOAD_HOURS: return 0.
	var arrival: float = LOAD_HOURS+link.km/SPEED
	if worked<=arrival: return (worked-LOAD_HOURS)*SPEED
	if worked<=arrival+LOAD_HOURS: return link.km
	return maxf(0.,link.km-(worked-arrival-LOAD_HOURS)*SPEED)

func _point(link: Dictionary,km: float) -> Vector2:
	var access_km: float = link.access/1000.
	if km<access_km:
		return link.pickup.lerp(link.junction,km/access_km)
	var route: Dictionary = layout.routes[link.index]
	var remain := maxf(0.,km-access_km)
	var fraction: float = remain*1000./route.distances[-1]
	return Layout.point_at(route,link.share+(-fraction if link.share<=.5 else fraction))

func _activity(link: Dictionary,tod: float,held: bool) -> String:
	if link.worked<0.: return "回庄歇车" if link.shipped>0 else "留庄候粮"
	if held: return "封路停等"
	if tod<7. or tod>=18.: return "宿歇"
	if tod>=12. and tod<13.: return "歇晌饮驴"
	if link.worked<LOAD_HOURS: return "庄仓装粮"
	if link.worked<LOAD_HOURS+link.km/SPEED: return "赶车送粮"
	if link.worked<_unload_time(link.km): return "到市卸粮"
	return "空车返庄"

func status(cell: Vector2i) -> String:
	if not links.has(cell): return ""
	var site: Dictionary = rural.sites[cell]
	var link: Dictionary = links[cell]
	var activity := _activity(link,fposmod(hour+_offset(site),24.),roads.services[link.index].held_since>=0.)
	return "%s · %s　%s → %s公仓 %.1f公里　%s　车载%s %d份，已交%d份" % [
		_driver(cell),Equids.name_for(_id(cell),"驴车"),site.get("title",site.place),link.market,link.km,activity,
		_good(site),link.units,link.delivered]

func party_points(map_geo: Vector2,radius_km: float,absolute_hour: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for cell: Vector2i in links:
		var link: Dictionary = links[cell]
		var site: Dictionary = rural.sites[cell]
		var id := _id(cell)
		var km := _from_home(link,link.worked)
		var p := _point(link,km)
		if Layout.TerrainGrid.distance_km(map_geo,p)>radius_km: continue
		var tod := fposmod(absolute_hour+_offset(site),24.)
		var held: bool = roads.services[link.index].held_since>=0.
		var activity := _activity(link,tod,held)
		var returning: bool = link.worked>=_unload_time(link.km)
		var moving := activity in ["赶车送粮","空车返庄"]
		var ahead_km := clampf(km+(-.004 if returning else .004),0.,link.km)
		var ahead := _point(link,ahead_km)
		if ahead.is_equal_approx(p):
			ahead = p+(p-_point(link,clampf(km+(.004 if returning else -.004),0.,link.km)))
		var duty := Equids.driver_duty(tod,moving,false,held)
		if activity in ["庄仓装粮","到市卸粮"]: duty = activity
		result.append({"id":id,"cell":cell,"point":p,"next_point":ahead,"km":km,"kind":"驴车","driver":_driver(cell),
			"home":site.place,"person_id":id+"/driver","animal_id":id+"/animal","animal_name":Equids.name_for(id,"驴车"),
			"activity":activity,"person_activity":duty,"animal_activity":Equids.duty(tod,moving,held),
			"moving":moving,"cargo":_good(site) if link.units>0 else "","units":link.units,
			"pickup":site.place+"公仓","dropoff":str(link.market)+"公仓"})
	return result

func snapshot() -> Dictionary:
	return {"hour":hour,"links":links.duplicate(true)}

func restore(data: Variant,clock: float) -> bool:
	if not data is Dictionary or not is_finite(clock) or clock<0.: return false
	if data.is_empty():
		links.clear()
		hour = clock
		return true
	if not data.get("hour") is float or not is_finite(data.hour) or absf(data.hour-clock)>.0001 or not data.get("links") is Dictionary: return false
	for cell: Variant in data.links:
		var row: Variant = data.links[cell]
		if not cell is Vector2i or not rural.sites.has(cell) or not row is Dictionary: return false
		if not row.get("index") is int or not row.get("share") is float or not _bounds(row.index,row.share): return false
		var route: Dictionary = layout.routes[row.index]
		if row.get("market")!=(route.a if row.share<=.5 else route.b): return false
		for key in ["pickup","junction"]:
			if not row.get(key) is Vector2 or not row[key].is_finite(): return false
		for key in ["access","km","worked"]:
			if not row.get(key) is float or not is_finite(row[key]): return false
		if row.km<=0. or row.km<row.access/1000. or _end_time(row.km)>DAYLIGHT+EPS: return false
		var site: Dictionary = rural.sites[cell]
		if not _valid_lane(cell,row.pickup,row.junction,row.access): return false
		if Land.project(row.junction).distance_to(Land.project(Layout.point_at(route,row.share)))>4.: return false
		var stationed_km: float = (row.access+minf(row.share,1.-row.share)*route.distances[-1])/1000.
		if not is_equal_approx(row.km,stationed_km): return false
		for key in ["units","shipped","delivered","last_day"]:
			if not row.get(key) is int: return false
		if row.worked!= -1. and (row.worked<0. or row.worked>=_end_time(row.km)): return false
		if row.last_day < -1 or row.last_day>floori((clock+_offset(site))/24.): return false
		if row.units<0 or row.units>CAPACITY or row.delivered<0 or row.shipped!=row.units+row.delivered: return false
		if (row.worked>=0. and row.worked+EPS<_unload_time(row.km))!=(row.units>0): return false
		if row.shipped>site.book.ledgers[site.place].exported: return false
	links = data.links.duplicate(true)
	hour = clock
	return true
