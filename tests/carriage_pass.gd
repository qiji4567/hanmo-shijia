extends SceneTree
const Traffic=preload("res://atlas/district_traffic.gd")
const Space=preload("res://atlas/pedestrian_space.gd")
class Timetable:
	var neighbors={"甲":["乙"]}
	var closure_revision=0
	var kind="马车"
	var outward=true
	var count=1
	var near=false
	func traffic_on(_a,_b,t):
		var rows:Array[Dictionary]=[]
		for k in count:
			var m=0. if near else 190.+t*(1. if outward else -1.)
			rows.append({"id":"road-"+str(k),"driver":"测试","kind":kind,"km":m*.001,"forward":outward,"moving":not near,"cargo":"","animal_activity":"挽车","animal_id":"","origin":"甲","destination":"乙","activity":"赶路","units":0})
		return rows
func height_at(x,z):return .005*x+.01*z
func _initialize():run.call_deferred()
func run():
	var cases=0
	var margin=INF
	for kind in ["行人","马车","驴车"]:
		for outward in [true,false]:
			for side in [-.7,0.,.6]:
				var road=Traffic.new()
				root.add_child(road)
				var book=Timetable.new()
				book.kind=kind
				book.outward=outward
				road.setup(book,self,"甲")
				road.refresh(0.)
				var party=road.parties["road-0"]
				var base=party.position
				var visitor=base+party.basis.x*side
				var prev=Vector3.INF
				for i in 321:
					var mark=(i-160)*.05
					road.refresh(mark,visitor)
					if i>0:assert(party.position.distance_to(prev)<.09)
					prev=party.position
					var old=party.transform
					road.refresh(mark,visitor)
					assert(party.transform==old)
					for d in Space.traffic_space(visitor,Vector3.ZERO,road.parties):
						margin=minf(margin,Vector2(d.x,d.y).length()-d.z)
					assert(is_equal_approx(party.draft_metres,190.+mark) if kind!="行人" and outward else true)
				assert(road.passes.is_empty())
				cases+=1
				road.free()
	print("passes ",cases," tightest spare margin ",margin)
	assert(margin>.035)
	var r=Traffic.new()
	root.add_child(r)
	var book=Timetable.new()
	book.count=16
	book.near=true
	r.setup(book,self,"甲")
	r.refresh(0.)
	var occupied=[]
	for a in r.parties.values():
		for p in occupied:assert(p.distance_to(a.position)>5.)
		occupied.append(a.position)
	assert(occupied.size()==16)
	r.free()
	print("PASS both directions, guides, stops, time freeze, timetable and 16 loading positions")
	quit()
