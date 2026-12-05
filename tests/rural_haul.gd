extends SceneTree

const Rural = preload("res://atlas/rural_farms.gd")
const Haul = preload("res://atlas/rural_haul.gd")
const Roads = preload("res://atlas/post_roads.gd")
const Layout = preload("res://atlas/road_layout.gd")
const Land = preload("res://atlas/country_land.gd")
const Farms = preload("res://atlas/regional_farms.gd")

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var rural := Rural.new()
	var cell := Vector2i(1650,60)
	var site := rural.visit_site(cell,180.,4,6,0)
	var junction: Vector2 = Land.unproject(Land.project(site.point)+Vector2(0,-140))
	var a := Land.unproject(Land.project(junction)-Vector2(5400,0))
	var b := Land.unproject(Land.project(junction)+Vector2(21600,0))
	var places := []
	var stations := {}
	for item in [["东市",a],["西市",b]]:
		var point: Vector2 = item[1]
		places.append([item[0],103.+point.x/2.8,34.-point.y/2.4,1])
		stations[item[0]] = {"position":point,"altitude":120.}
	var markets := Farms.new()
	markets.setup(places,stations,"")
	var roads := Roads.new(places,[["东市","西市"]],{})
	var layout := Layout.new()
	layout.routes.append({"a":"东市","b":"西市","points":PackedVector2Array([a,junction,b]),
		"distances":PackedFloat64Array([0.,5400.,27000.])})
	var offset: float = (103.+site.point.x/2.8-112.29)/15.
	var t := 6.-offset
	roads.bind_freight(markets,t)
	var haul := Haul.new()
	haul.setup(roads,layout,rural)
	var home: String = site.place
	var farm = site.book
	farm.deposit_grain(home,100)
	var before: int = farm.public_grain(home)
	var target := markets.public_grain("东市")
	assert(haul.register(site,junction,0,.2,140.))
	haul.advance(7.1-offset)
	var row: Dictionary = haul.party_points(site.point,.05,haul.hour)[0]
	assert(row.activity=="庄仓装粮" and row.units==12 and row.home==home and row.dropoff=="东市公仓")
	assert(farm.public_grain(home)==before-12 and markets.public_grain("东市")==target)
	haul.advance(8.-offset)
	var traveling: Dictionary = haul.party_points(site.point,20.,haul.hour)[0]
	assert(traveling.id==row.id and traveling.driver==row.driver and traveling.animal_id==row.animal_id)
	assert(traveling.km>0. and traveling.km<5.54 and traveling.moving)
	var saved := haul.snapshot()
	roads.services[0].set_held(true,haul.hour)
	haul.advance(9.-offset)
	var stopped: Dictionary = haul.party_points(site.point,20.,haul.hour)[0]
	assert(stopped.point==traveling.point and stopped.activity=="封路停等" and stopped.units==12)
	roads.services[0].set_held(false,haul.hour)
	var reloaded := Haul.new()
	reloaded.setup(roads,layout,rural)
	assert(reloaded.restore(haul.snapshot(),haul.hour))
	assert(reloaded.snapshot()==haul.snapshot())
	reloaded.advance(11.-offset)
	assert(markets.public_grain("东市")==target+12)
	assert(reloaded.links[cell].units==0 and reloaded.links[cell].delivered==12)
	var back: Dictionary = reloaded.party_points(site.point,20.,reloaded.hour)[0]
	assert(back.activity=="空车返庄" and back.cargo=="" and back.moving)
	reloaded.advance(12.-offset)
	var noon: Dictionary = reloaded.party_points(site.point,20.,reloaded.hour)[0]
	reloaded.advance(12.75-offset)
	assert(noon.point==reloaded.party_points(site.point,20.,reloaded.hour)[0].point)
	reloaded.advance(18.-offset)
	assert(reloaded.links[cell].worked==-1.)
	reloaded.advance(18.-offset)
	assert(reloaded.links[cell].delivered==12)
	assert(reloaded.party_points(site.point,.01,reloaded.hour)[0].point==site.point)
	reloaded.advance(24.*24.+18.-offset)
	assert(farm.public_grain(home)==12*farm.house_count(home))
	assert(farm.public_grain(home)+markets.public_grain("东市")==before+target)
	assert("已交" in reloaded.status(cell))
	var invalid := saved.duplicate(true)
	invalid.links[cell].delivered=2
	var validated := reloaded.snapshot()
	assert(not reloaded.restore(invalid,saved.hour) and reloaded.snapshot()==validated)
	var far := rural.visit_site(cell+Vector2i(1,0),180.,2,2,0)
	assert(not reloaded.register(far,junction,-1,.2,20.))
	layout.routes[0].distances[-1]=100000.
	assert(not reloaded.register(far,junction,0,.5,30.))
	print("PASS farmstead sends real grain over its measured lane to market; release, pause, noon, empty return, save and conservation")
	quit()
