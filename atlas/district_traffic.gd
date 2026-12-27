extends Node3D

const Party = preload("res://atlas/road_party.gd")
const VIEW_KM := 1.4
var parties := {}
var book
var land
var town: String
var manifest := {}
var last_hour := -INF
var last_revision := -1

func setup(road_book,ground,place:String) -> void:
	book = road_book
	land = ground
	town = place


# Keep each unit's timetable and distance. Only the local street presentation
# uses a loading bay; release its reservation once the cart clears the row.
var bays:={}
var passes:={}
func _berth(id:String,metres:float,forward:bool)->Vector2:
	var seed=id.hash()
	var original=6.+float(seed%31)
	var lane=1.08 if forward else -1.08
	if metres>=125.:
		bays.erase(id)
		return Vector2(lane,original)
	if not bays.has(id):
		var best=-1
		var cost=INF
		var occupied=bays.values()
		for j in 12:
			if j in occupied:continue
			var score=absf(10.+floori(j*.5)*5.3-original)+(.16 if j%2!=seed%2 else 0.)
			if score<cost:
				best=j
				cost=score
		if best<0:
			best=12
			while best in occupied:best+=1
		bays[id]=best
	var slot:int=bays[id]
	var z=10.+floori(slot*.5)*5.3 if slot<12 else 55.+floori((slot-12)*.5)*5.3
	var x=3.52 if slot%2 else -3.52
	# Finish merging before the stone gate. Rear axles still need space.
	var ease=smoothstep(0.,clampf(41.-z,4.3,8.6),metres)
	return Vector2(lerpf(x,lane,ease),lerpf(z,original,smoothstep(18.,125.,metres)))

# A projected pass is locked to one side until the back of the vehicle
# clears the walker. Never reapply the previous frame's display offset.
static func _detour(along:float,clearance:float)->float:
	return clearance*(1.-smoothstep(1.7,6.3,along))*smoothstep(-7.4,-3.1,along)

func _steer(id:String,base:Vector3,yaw:float,walker:Vector3,cart:bool,mark:float)->Vector2:
	var axes=Basis(Vector3.UP,yaw)
	var gap=walker-base
	var along=gap.dot(axes.z)
	var across=gap.dot(axes.x)
	var state:Dictionary=passes.get(id,{})
	if not state.is_empty() and absf(mark-state.mark)>2.:
		passes.erase(id)
		state={}
	if state.is_empty():
		if not walker.is_finite() or absf(gap.y)>1.35 or along>6.3 or along<.25:return Vector2.ZERO
		var right=1.53 if cart else .87
		var left=1.24 if cart else .87
		if across>right or across< -left:return Vector2.ZERO
		var shift=across+left if across+left<right-across else across-right
		# Keep both the driver and the opposite wheel inside the gate.
		var limit=2.06 if cart else 2.56
		if absf(base.x+axes.x.x*shift)>limit and absf(base.z-45.)<12.:
			shift=across-right if shift>0. else across+left
		state={"offset":shift,"point":walker,"mark":mark}
		passes[id]=state
	var advance=absf(mark-state.mark)
	state.mark=mark
	var centre:Vector3=state.point
	along=(centre-base).dot(axes.z)
	if along< -7.4 or along>6.35:
		passes.erase(id)
		return Vector2.ZERO
	if walker.is_finite() and absf(gap.y)<1.35:
		var wanted=across+(1.24 if cart else .87) if state.offset>0. else across-(1.53 if cart else .87)
		state.offset=move_toward(state.offset,clampf(wanted,0.,1.85) if state.offset>0. else clampf(wanted,-1.85,0.),advance*.55)
	var shift=_detour(along,state.offset)
	var turn=atan2(_detour(along-.04,state.offset)-_detour(along+.04,state.offset),.08)
	return Vector2(shift,turn*.71)

func refresh(hour:float,walker:=Vector3.INF) -> void:
	if not book: return
	if hour==last_hour and last_revision==book.closure_revision: return
	last_hour = hour
	last_revision = book.closure_revision
	for dest:String in book.neighbors[town]:
		var rows: Array[Dictionary] = book.traffic_on(town,dest,hour)
		manifest[dest] = rows
		for crew in rows:
			var id: String = crew.id
			if crew.km > VIEW_KM:
				if parties.has(id):
					parties[id].hide()
					parties[id].queue_free()
					parties.erase(id)
					bays.erase(id)
					passes.erase(id)
				continue
			var actor: Party = parties.get(id)
			if not actor:
				actor = Party.new()
				add_child(actor)
				actor.build(crew.kind,crew.id)
				parties[id] = actor
			actor.show()
			# The market lane meets the actual south gate and the shader's sinuous post road.
			var metres:float = crew.km*1000.
			var cart=crew.kind!="行人"
			var berth=_berth(id,metres,crew.forward) if cart else Vector2(-2.3 if crew.forward else 2.3,6.+float(id.hash()%31))
			var z:float=berth.y+metres
			var x:float=_road_x(z)+berth.x
			var facing := atan2(_road_x(z+.5)-_road_x(z-.5),1.)
			if not crew.forward:facing+=PI
			var base=Vector3(x,land.height_at(x,z)+.05,z)
			if crew.moving and (passes.has(id) or (walker.is_finite() and base.distance_squared_to(walker)<65.)):
				var turn=_steer(id,base,facing,walker,cart,metres)
				base+=Basis(Vector3.UP,facing).x*turn.x
				base.y=land.height_at(base.x,base.z)+.05
				facing+=turn.y
			elif not crew.moving:passes.erase(id)
			actor.position=base
			actor.rotation.y=facing
			actor.pose(metres if crew.forward else -metres,crew.moving,crew.cargo!="",crew.animal_activity)
			actor.set_cargo(crew.cargo,crew.units)
			actor.set_meta("who",crew.driver+" · "+crew.kind)
			var care: String = "，"+crew.animal_name+"在"+crew.animal_activity if crew.animal_id!="" else ""
			actor.set_meta("activity","%s往%s · %s" % [crew.origin,crew.destination,crew.activity]+care)

func _road_x(z:float) -> float:
	return (sin(z*.006)*22.+sin(z*.016)*3.)*smoothstep(60.,220.,absf(z))

func describe(dest:String) -> String:
	var descriptions := PackedStringArray()
	var through: Array[Dictionary] = []
	var moving := 0
	for crew:Dictionary in manifest.get(dest,[]):
		if crew.local_haul: continue
		through.append(crew)
		if crew.moving: moving += 1
	through.sort_custom(func(a:Dictionary,b:Dictionary)->bool: return a.km<b.km)
	for i in mini(3,through.size()):
		var crew := through[i]
		descriptions.append("%s%s %s（%.1f 公里）" % [crew.driver,"赶"+crew.kind if crew.kind!="行人" else "",crew.activity,crew.km])
	return "长途共 %d 班，%d 班赶路。距%s最近：%s" % [through.size(),moving,town,"　".join(descriptions)]
