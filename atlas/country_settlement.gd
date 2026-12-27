extends Node3D

# All layout coordinates are horizontal metres relative to the centre of a 512 m cell.
# Published anchors are in the parent landscape coordinate system.
const CELL_SIZE := 512.0
const Crop := preload("res://atlas/field_crop.gd")
const SURFACE := preload("res://atlas/country_farm.gdshader")
const Crossing := preload("res://atlas/road_crossing.gd")
const Contact := preload("res://atlas/road_contact.gd")
const Places := preload("res://atlas/settlement_catalog.gd")
const SOIL := Color("#927552")
const STONE := Color("#787365")
const WOOD := Color("#684d35")
const PLASTER := Color("#c4ad86")
const TILE := Color("#565c5c")
const THATCH := Color("#aa925f")
const DARK := Color("#382f29")

class RouteBuild:
	var points:PackedVector2Array
	var width:float
	var limit:Vector2
	var stone:bool
	var clip_to_tile:bool
	var before := -1
	var first_bank := -1

class HomeBuild:
	var origin:Vector2
	var road:Vector2
	var first:Vector2
	var market:Vector2
	var turn:Vector2
	var farm:Vector2
	var side:float
	var fields := 0
	var plots := 0
	var fallback := false

class Builder:
	var surface := SurfaceTool.new()
	var triangles := 0
	var stem_id:=-1

	func _init() -> void:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	func tri(a:Vector3,b:Vector3,c:Vector3,tint:Color,kind:float,weights:PackedFloat32Array = []) -> void:
		if stem_id>=0:tint.a=stem_id/255.
		var n := (c-a).cross(b-a).normalized()
		if n.length_squared() < .9: return
		var points := [a,b,c]
		for i in 3:
			var p:Vector3 = points[i]
			surface.set_normal(n)
			surface.set_uv(Vector2(p.x,p.z))
			surface.set_uv2(Vector2(kind,weights[i] if not weights.is_empty() else (p.y if kind >= 7. else 0.)))
			surface.set_color(tint)
			surface.add_vertex(p)
		triangles += 1

	func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,kind:float) -> void:
		tri(a,b,c,tint,kind)
		tri(a,c,d,tint,kind)

	func feather(inner_a:Vector3,outer_a:Vector3,outer_b:Vector3,inner_b:Vector3,tint:Color) -> void:
		tri(inner_a,outer_a,outer_b,tint,-1.,[1.,0.,0.])
		tri(inner_a,outer_b,inner_b,tint,-1.,[1.,0.,1.])

	func box(p:Vector3,s:Vector3,tint:Color,kind:=2.) -> void:
		var e := s*.5
		var a := p+Vector3(-e.x,-e.y,-e.z)
		var b := p+Vector3(e.x,-e.y,-e.z)
		var c := p+Vector3(e.x,-e.y,e.z)
		var d := p+Vector3(-e.x,-e.y,e.z)
		var h := Vector3.UP*s.y
		quad(a+h,b+h,c+h,d+h,tint,kind)
		quad(a,b,b+h,a+h,tint,kind)
		quad(b,c,c+h,b+h,tint,kind)
		quad(c,d,d+h,c+h,tint,kind)
		quad(d,a,a+h,d+h,tint,kind)
		quad(d,c,b,a,tint,kind)

	func beam(a:Vector3,b:Vector3,width:float,tint:Color) -> void:
		var axis := (b-a).normalized()
		var normal := Vector3.FORWARD if absf(axis.z)<.8 else Vector3.UP
		var side := axis.cross(normal).normalized()*width*.5
		var across := axis.cross(side)
		for offset_pair in [[side,across],[across,-side],[-side,-across],[-across,side]]:
			var edge:Vector3 = offset_pair[0]+offset_pair[1]
			var end:Vector3 = offset_pair[0]-offset_pair[1]
			quad(a+edge,a+end,b+end,b+edge,tint,2.)

	func vessel(p:Vector3,profile:Array,tint:Color,kind:float,sides:int) -> void:
		for j in range(profile.size()-1):
			var lo:Vector2 = profile[j]
			var hi:Vector2 = profile[j+1]
			for i in sides:
				var a := Vector3(cos(TAU*i/sides),0,sin(TAU*i/sides))
				var b := Vector3(cos(TAU*(i+1)/sides),0,sin(TAU*(i+1)/sides))
				quad(p+a*lo.x+Vector3.UP*lo.y,p+b*lo.x+Vector3.UP*lo.y,
					p+b*hi.x+Vector3.UP*hi.y,p+a*hi.x+Vector3.UP*hi.y,tint,kind)

	func finish() -> ArrayMesh:
		surface.index()
		return surface.commit()

static var models:Dictionary = {}
static var cereals := {}
var crop_stand: MultiMeshInstance3D
var farm_state: Dictionary = Crop.DEFAULT
var anchors:Dictionary = {}
var exclusion:Array[Rect2] = []
var land
var rng := RandomNumberGenerator.new()
var material := ShaderMaterial.new()
var bounds:StaticBody3D
var soil_model:Builder
var offset:Vector2
var regional_roads
var market_junction := {}
var cart_span := Vector2.ZERO
var lane_span := Vector2.ZERO
var joined := {}
var road_heights := PackedFloat32Array()
var named_site:Variant
var work_point := Vector3.ZERO
var hearth_point := Vector3.ZERO
var houses: Array[Dictionary] = []
var world_offset:Vector2
var field_crops: PackedVector3Array = []
var parcels: Array[Dictionary] = []
var belt := 0
var footprints:Array[Rect2] = []
var wall_angles := PackedFloat32Array()
var crossings:Array[Crossing] = []
var road_contact := Contact.new()

func build(ground, cell:Vector2i, seed_value:int, named_center:Variant=null) -> void:
	for step in build_steps(ground,cell,seed_value,named_center):
		step.call()

func build_steps(ground, cell:Vector2i, seed_value:int, named_center:Variant=null) -> Array[Callable]:
	var steps:Array[Callable] = []
	land = ground
	offset = Vector2(cell)*CELL_SIZE
	var world_cell := cell
	if "grid_offset" in land: world_cell += Vector2i(land.grid_offset)
	rng.seed = hash(Vector3i(world_cell.x,seed_value,world_cell.y))
	named_site = named_center
	world_offset = Vector2(world_cell)*CELL_SIZE
	# Both neighbours derive the same roadside crossing from its world coordinate.
	for i in range(-4,5):
		var node := Vector2i(world_cell.x*2+i,world_cell.y)
		road_heights.append(_draw(node,seed_value)*202.-101.)
	soil_model = Builder.new()
	material.shader = SURFACE
	material.set_shader_parameter("soil_scan",preload("res://atlas/surfaces/brown_mud_dry.jpg"))
	material.set_shader_parameter("timber_scan",preload("res://atlas/surfaces/brown_planks_03.jpg"))
	material.set_shader_parameter("clay_wall",preload("res://atlas/surfaces/rammed_earth.jpg"))
	var bx := (_draw(world_cell,seed_value+19)*2.-1.)*50.
	var origin := Vector2(bx,_lane(bx))
	# Gullies and arable land carry a narrower side road to adjoining hamlets.
	# A discontinued cart track ends at the local farms; neighbouring road ends agree.
	var west_open := _cart_link(world_cell, Vector2(-256.,0.), seed_value)
	var east_open := _cart_link(world_cell+Vector2i.RIGHT, Vector2(256.,0.), seed_value)
	var cart_start := -256 if west_open else -96
	var cart_end := 256 if east_open else 96
	cart_span = Vector2(cart_start,cart_end)
	var cart := PackedVector2Array()
	# Looking past an open tile edge lets both sides locate the same dry abutments.
	for x in range(cart_start-(140 if west_open else 0),cart_end+(141 if east_open else 1),4):
		cart.append(Vector2(x,_lane(x)))
	var cart_width := 5.4 if _draw(Vector2i(0,world_cell.y),seed_value+45)<.26 else 3.55
	var geo:Vector2 = land.to_map(offset) if land.has_method("to_map") else Vector2.INF
	var jiangnan := geo.x>38. and geo.x<54. and geo.y>3. and geo.y<14.
	if geo.is_finite():
		belt = Places.climate_belt_at(103.+geo.x/2.8, 34.-geo.y/2.4)
	else:
		belt = 0
	_queue_route(steps,cart,cart_width,Vector2(cart_start,cart_end),jiangnan,true)
	for direction in [-1,1]:
		var edge := world_cell + (Vector2i.DOWN if direction>0 else Vector2i.ZERO)
		if _draw(edge,seed_value+23) > .58: continue
		var meet_x := bx+(67. if _draw(edge,seed_value+29)>.5 else -62.)
		var junction := Vector2(meet_x,_lane(meet_x))
		var endpoint := Vector2(_draw(edge,seed_value+31)*252.-126.,direction*256.)
		var bend := 20.+38.*_draw(edge,seed_value+37)
		var path := PackedVector2Array()
		var segments := maxi(8,ceili(junction.distance_to(endpoint)/3.))
		for step in segments+1:
			var t := float(step)/segments
			path.append(Vector2(lerpf(junction.x,endpoint.x,smoothstep(0.,1.,t))+sin(t*TAU)*sin(t*PI)*bend,
				lerpf(junction.y,endpoint.y,t)))
		var path_width := 2.3 if _draw(edge,seed_value+41)<.52 else 1.05
		_queue_route(steps,path,path_width,Vector2(-256.,256.),jiangnan,false)
	var home := HomeBuild.new()
	home.origin = origin
	steps.append(_build_home_site.bind(home,world_cell))
	for plot in 8:
		steps.append(_build_home_plot.bind(home,plot))
	steps.append(_finish_home.bind(home))
	if jiangnan: steps.append(_build_canal_houses)
	steps.append(_commit_landworks)
	return steps

func _build_home_site(home:HomeBuild,world_cell:Vector2i) -> void:
	var origin := home.origin
	var biome := _habitat(origin)
	var inhabited := biome in ["plain","shore","arid","woodland"]
	var chance := .58 if biome in ["plain","shore"] else (.21 if biome == "woodland" else .13)
	if inhabited and (world_cell == Vector2i.ZERO or rng.randf() < chance) and _level(origin,Vector2(36,24),3.0):
		_farmstead(home,rng.randi_range(3,7))
	elif biome == "plain" and rng.randf() < .63:
		home.fallback = true
		home.plots = 2

func _build_home_plot(home:HomeBuild,index:int) -> void:
	if index>=home.plots: return
	if home.fallback:
		var offset_from_home := Vector2(-36,-47) if index==0 else Vector2(18,-44)
		var size := Vector2(50,24) if index==0 else Vector2(49,20)
		_field(home.origin+offset_from_home,size)
		return
	var row := floori(index/3.)
	var px := home.farm.x-25.-(index%3)*49.+row*8.+rng.randf_range(-2.8,2.8)
	var pz := home.farm.y+home.side*(16.+row*31.+(index%3)*2.8+rng.randf_range(-2.2,2.2))
	var size := Vector2(rng.randf_range(32.,43.),rng.randf_range(18.,28.))
	if _field(Vector2(px,pz),size):
		if home.fields == 0:
			work_point = _anchor(Vector2(px+size.x*.5-1.5,pz-home.side*(size.y*.5-1.5)))
		home.fields += 1

func _finish_home(home:HomeBuild) -> void:
	if home.fields == 0 or not _level(home.farm,Vector2(4.,4.),1.): return
	for i in 9:
		if not _dry(home.turn.lerp(home.farm,i/8.)): return
	_track(home.turn,home.farm,2.5)
	anchors = {"home":_anchor(home.first+Vector2(0,4.2)),"road":_anchor(home.road),"market":_anchor(home.market),"farm":_anchor(home.farm)}
	var route := PackedVector3Array([_anchor(home.road)])
	for i in range(1,6):
		var x := lerpf(home.road.x,home.turn.x,i/5.)
		route.append(_anchor(Vector2(x,_lane(x))))
	route.append(_anchor(home.farm))
	anchors.farm_path = route
	anchors.field_work = work_point
	if not hearth_point.is_zero_approx(): anchors.hearth = hearth_point

func _build_canal_houses() -> void:
	if not land.has_method("stream_bank_distance"): return
	for crossing in crossings:
		var crest := crossing.point(.5)
		if land.stream_bank_distance(Vector2(crest.x,crest.z))<0.:
			_canal_bank(crossing,-1.)
			_canal_bank(crossing,1.)

func _commit_landworks() -> void:
	if not houses.is_empty():
		var low := 0.
		var high := 0.
		for house: Dictionary in houses:
			low = minf(low,house.lane.x)
			high = maxf(high,house.lane.x)
		if not anchors.is_empty():
			low = minf(low,anchors.farm_path[-2].x-offset.x)
			high = maxf(high,anchors.road.x-offset.x+6.)
		lane_span = Vector2(low,high)
		_draw_lane(low,high)
		if regional_roads:
			var p: Vector2 = offset+Vector2(high,_lane(high))
			var junction: Dictionary = regional_roads.nearest_junction(p,190.)
			if not junction.is_empty() and _access_track(p-offset,junction.point-offset):
				market_junction = junction
				market_junction.pickup = land.to_map(p)
				market_junction.access_metres = p.distance_to(junction.point)
	if soil_model.triangles > 0:
		var patch := _show_mesh(soil_model.finish(),Transform3D.IDENTITY)
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	soil_model = null


func set_conditions(_season:int,wet:float,snow:float,wind:Vector2=Vector2.ZERO) -> void:
	material.set_shader_parameter("plant_wind",wind)
	material.set_shader_parameter("wet",wet)
	material.set_shader_parameter("snow",snow)
	for parcel: Dictionary in parcels:
		parcel.material.set_shader_parameter("plant_wind",wind)
		parcel.material.set_shader_parameter("wet",wet)
		parcel.material.set_shader_parameter("snow",snow)
		for key in ["crop_loss","leaf_pests","drought"]:
			parcel.material.set_shader_parameter(key,material.get_shader_parameter(key))

func _inside_settlement(point:Vector2) -> bool:
	if named_site is Rect2:
		return named_site.has_point(point)
	return named_site is Vector2 and point.distance_squared_to(named_site)<22500.

func occupied(x:float,z:float) -> bool:
	if _inside_settlement(Vector2(x,z)): return true
	if regional_roads and regional_roads.along_road(Vector2(x,z),1.5): return true
	var p := Vector2(x,z)-offset
	for area in exclusion:
		if area.has_point(p): return true
	return false

func blocks_walker(x:float,z:float) -> bool:
	var p := Vector2(x,z)-offset
	for i in footprints.size():
		var wall := footprints[i]
		var center := wall.get_center()
		if wall.has_point((p-center).rotated(wall_angles[i])+center): return true
	return false

func _lane(x:float) -> float:
	var segment := clampi(floori(x/256.),-2,1)
	var i := 4+segment
	var t := x/256.-segment
	return cubic_interpolate(road_heights[i],road_heights[i+1],road_heights[i-1],road_heights[i+2],t)

func _draw(key:Vector2i,salt:int) -> float:
	return float(hash(Vector3i(key.x,salt,key.y))%65521)/65521.

func _cart_link(edge:Vector2i,point:Vector2,salt:int) -> bool:
	if land.has_method("stream_bank_distance") and absf(land.stream_bank_distance(offset+point))<500.:
		return true
	return _draw(edge,salt+11)<.74

func _road_ground(p:Vector2) -> int:
	if _inside_settlement(p+offset): return 0
	var kind := _habitat(p)
	if kind == "water": return 2
	return 1 if kind != "highland" else 0

func _queue_route(steps:Array[Callable],points:PackedVector2Array,width:float,x_bounds:Vector2,stone:bool,clip_to_tile:bool) -> void:
	if points.size()<2: return
	var route := RouteBuild.new()
	route.points = points
	route.width = width
	route.limit = x_bounds
	route.stone = stone
	route.clip_to_tile = clip_to_tile
	for first in range(1,points.size(),24):
		steps.append(_build_route.bind(route,first,mini(points.size(),first+24)))

func _build_route(route:RouteBuild,first:int,end:int) -> void:
	var points := route.points
	var width := route.width
	var clip_to_tile := route.clip_to_tile
	var stone := route.stone
	if route.before<0: route.before = _road_ground(points[0])
	for i in range(first,end):
		var a := points[i-1]
		var b := points[i]
		var after := _road_ground(b)
		var middle := (a+b)*.5
		if route.before==1 and after==1 and (not clip_to_tile or (middle.x>=route.limit.x and middle.x<route.limit.y)):
			var surface := _road_ground(middle)
			var raised := _road_lift(middle)>.075
			if surface==1 and (raised or absf(_y(a)-_y(b)) < a.distance_to(b)*.29):
				var tangent_a := b-points[maxi(0,i-2)]
				var tangent_b := points[mini(i+1,points.size()-1)]-a
				_track(a,b,width,5. if stone and width<3. else 0.,tangent_a,tangent_b,raised)
			elif surface==2:
				_cross_water(a,b,width)
		if route.before==1 and after==2: route.first_bank = i-1
		if route.before==2 and after!=2 and route.first_bank>=0:
			if after==1:
				var from := points[route.first_bank]
				var mid := (from+b)*.5
				if not clip_to_tile or (mid.x>=route.limit.x and mid.x<route.limit.y):
					_cross_water(from,b,width)
			route.first_bank = -1
		route.before = after

func _cross_water(a:Vector2,b:Vector2,width:float) -> void:
	var length := a.distance_to(b)
	if length<1. or length>132. or absf(_y(a)-_y(b))>minf(5.,length*.26): return
	var mid := (a+b)*.5+offset
	if land.has_method("is_marine") and land.is_marine(mid.x,mid.y): return
	if width>=5. and length>=12. and length<42. and land.has_method("stream_bank_distance") and land.stream_bank_distance(mid)<0.:
		# The wider cart road has raised approaches over the floodplain.
		var approach := (b-a).normalized()*(42.-length)*.5
		if _dry(a-approach) and _dry(b+approach) and absf(_y(a-approach)-_y(b+approach))<5.:
			a -= approach
			b += approach
	var water:float = land.water_height_at(mid.x,mid.y) if land.has_method("water_height_at") else minf(_y(a),_y(b))
	var crossing := Crossing.new(_anchor(a)+Vector3.UP*_road_lift(a),_anchor(b)+Vector3.UP*_road_lift(b),maxf(1.35,width),water)
	crossings.append(crossing)
	crossing.append_to(soil_model,offset,water)
	var margin := Vector2.ONE*(width*.5+.7)
	exclusion.append(Rect2(a.min(b)-margin,(a-b).abs()+margin*2.))

func deck_height(x:float,z:float) -> float:
	var elevation := -INF
	var p := Vector2(x,z)
	for crossing in crossings:
		elevation = maxf(elevation,crossing.height_at(p))
	return elevation

func surface_height(x:float,z:float) -> float:
	return maxf(deck_height(x,z),road_contact.height_at(Vector2(x,z)-offset))

func _canal_bank(crossing:Crossing,direction:float) -> void:
	var foot := crossing.a if direction<0. else crossing.b
	var pavement := Vector2(foot.x,foot.z)-offset+crossing.axis*direction*8.
	var bank := pavement+crossing.axis*direction*11.
	var along := Vector2(-crossing.axis.y,crossing.axis.x)
	for i in [-1,1]:
		var yard:Vector2 = bank+along*i*15.
		if not _level(yard,Vector2(4.6,3.4),1.25): continue
		if occupied(yard.x+offset.x,yard.y+offset.y): continue
		var facing := atan2(-crossing.axis.x*direction,-crossing.axis.y*direction)
		_building("canal_house",yard,facing)
		var doorstep:Vector2 = yard-crossing.axis*direction*3.1
		var quay:Vector2 = pavement+along*i*15.
		if _dry(quay):
			_track(doorstep,quay,1.65,5.)
			if _dry((quay+pavement)*.5):
				_track(quay,pavement,1.85,5.)

func _draw_lane(start: float, end: float) -> void:
	var count := maxi(1,ceili(absf(end-start)/8.))
	for i in count:
		var x := lerpf(start,end,float(i)/count)
		var nx := lerpf(start,end,float(i+1)/count)
		if (x+nx)*.5 >= cart_span.x and (x+nx)*.5 <= cart_span.y: continue
		_land_track(Vector2(x,_lane(x)),Vector2(nx,_lane(nx)),3.55)

func _access_track(a: Vector2, b: Vector2) -> bool:
	var steps := maxi(1,ceili(a.distance_to(b)/6.))
	for i in range(steps+1):
		var p := a.lerp(b,float(i)/steps)
		if not _dry(p) or blocks_walker(p.x+offset.x,p.y+offset.y): return false
		if i > 0 and absf(_y(p)-_y(a.lerp(b,float(i-1)/steps))) > 1.3: return false
	_track(a,b,2.9)
	return true

func join_lane(other, east: bool) -> void:
	if houses.is_empty() or other.houses.is_empty() or joined.has(east): return
	# Neighbouring cells share the exact street centre at their common boundary.
	# Only extend the street once both farmsteads and their doorways exist.
	joined[east] = true
	soil_model = Builder.new()
	_draw_lane(lane_span.y if east else lane_span.x, 256. if east else -256.)
	if soil_model.triangles:
		_show_mesh(soil_model.finish(),Transform3D.IDENTITY).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	soil_model = null

func _land_track(a:Vector2,b:Vector2,width:float) -> void:
	if _dry(a) and _dry(b) and _dry((a+b)*.5) and absf(_y(a)-_y(b)) < a.distance_to(b)*.22:
		_track(a,b,width)

func _habitat(p:Vector2) -> String:
	return land.habitat_at(p.x+offset.x,p.y+offset.y)

func _dry(p:Vector2) -> bool:
	if _inside_settlement(p+offset): return false
	return _habitat(p) in ["plain","shore","woodland","arid"]

func _y(p:Vector2) -> float:
	return land.height_at(p.x+offset.x,p.y+offset.y)

func _point(p:Vector2,lift:=0.) -> Vector3:
	return Vector3(p.x,_y(p)+lift,p.y)

func _anchor(p:Vector2) -> Vector3:
	return _point(p)+Vector3(offset.x,0,offset.y)

func _level(center:Vector2,half:Vector2,tolerance:float) -> bool:
	if regional_roads and regional_roads.along_road(center+offset,half.length()): return false
	var y := _y(center)
	for side in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1),Vector2.ZERO]:
		var p:Vector2 = center+side*half
		if not _dry(p) or absf(_y(p)-y) > tolerance: return false
	return true

func _reserve(center:Vector2,size:Vector2) -> void:
	exclusion.append(Rect2(center-size*.5,size))

func _track(a:Vector2,b:Vector2,width:float,material_kind:=0.,start_tangent:=Vector2.ZERO,end_tangent:=Vector2.ZERO,raised:=false) -> void:
	if a.is_equal_approx(b): return
	var crosswise := (b-a).normalized().orthogonal()
	var span := a.distance_to(b)
	var parts := maxi(1,ceili(span/6.))
	var start_edge := crosswise if start_tangent.is_zero_approx() else start_tangent.normalized().orthogonal()
	var end_edge := crosswise if end_tangent.is_zero_approx() else end_tangent.normalized().orthogonal()
	var near := _track_section(a,start_edge,width,raised)
	for i in parts:
		var q := a.lerp(b,float(i+1)/parts)
		var far := _track_section(q,end_edge if i+1==parts else crosswise,width,raised)
		for j in near.size()-1:
			var tint := (STONE if material_kind==5. else SOIL).darkened(.19 if j in [2,4] else .08)
			var left := near[j]
			var right := near[j+1]
			var far_right := far[j+1]
			var far_left := far[j]
			if j == 0:
				soil_model.feather(right,left,far_left,far_right,tint)
			elif j == 6:
				soil_model.feather(left,right,far_right,far_left,tint)
			else:
				soil_model.quad(left,right,far_right,far_left,tint,material_kind)
				road_contact.add_quad(left,right,far_right,far_left)
		near = far
	var margin := Vector2.ONE*(width*.5+.7)
	exclusion.append(Rect2(a.min(b)-margin,(a-b).abs()+margin*2.))

func _road_lift(p:Vector2) -> float:
	if not land.has_method("stream_bank_distance"): return .075
	var bank:float = land.stream_bank_distance(p+offset)
	return .075+.62*(1.-smoothstep(4.,23.,bank))

func _track_section(center:Vector2,crosswise:Vector2,width:float,raised:bool) -> PackedVector3Array:
	# Verges change width at field gates; soil gives way to a mottled grassy shoulder.
	var section := PackedVector3Array()
	var edges := [-width*.5-_verge(center),-width*.5,-width*.24,-width*.17,width*.17,width*.24,width*.5,width*.5+_verge(center+Vector2.ONE*81.)]
	var lift := _road_lift(center) if raised else .075
	for i in edges.size():
		section.append(_point(center+crosswise*float(edges[i]),lift if i>0 and i<edges.size()-1 else .075))
	return section

func _verge(p:Vector2) -> float:
	var wp := world_offset+p
	return .33+.27*sin(wp.x*.39+wp.y*.28)+.24*(1.+cos(wp.x*.18-wp.y*.73))

func _dooryard(site:Vector2,facing:float,width:float,depth:float) -> void:
	# Worn earth is deepest near the threshold, with grazing and weeds on its outskirts.
	var center := site+Vector2(0,1.35).rotated(-facing)
	var previous := Vector2.ZERO
	var first := Vector2.ZERO
	for j in 13:
		var a := fmod(j*TAU/12.,TAU)
		var radial := Vector2(cos(a)*width,sin(a)*depth).rotated(-facing)
		var edge := center+radial*(.84+_verge(center+radial)*.12)
		if j == 0: first = edge
		elif j == 12: edge = first
		if j > 0:
			var left := center.lerp(previous,.79)
			var right := center.lerp(edge,.79)
			soil_model.tri(_point(center,.051),_point(left,.051),_point(right,.051),SOIL.darkened(.13),0.)
			soil_model.feather(_point(left,.051),_point(previous,.044),_point(edge,.044),_point(right,.051),SOIL.darkened(.13))
		previous = edge

func _farmstead(home:HomeBuild,count:int) -> void:
	var origin := home.origin
	home.side = 1. if rng.randf()>.5 else -1.
	var road := Vector2(origin.x,_lane(origin.x))
	var choices := ["granary","cottage","workshop","homestead"]
	var variation := rng.randi_range(0,choices.size()-1)
	var first := Vector2(origin.x-7.,_lane(origin.x-7.)-8.5)
	var market := Vector2(origin.x+5.,_lane(origin.x+5.)+4.3)
	var stand := market+Vector2(0,2.1)
	if not _level(first,Vector2(5.6,3.7),.9) or not _level(stand,Vector2(2.,1.5),.5): return
	# Each facade faces its lane. The central yard stays clear for carts and walkers.
	for i in count:
		var row := i%2
		var flank := -1. if row == 0 else 1.
		var hx := first.x + floorf(i*.5)*18. + (0. if i == 0 else rng.randf_range(-3.,3.))
		var hz := _lane(hx) + flank*(8.5 if i == 0 else rng.randf_range(10.8,21.3))
		var site := Vector2(hx,hz)
		if not _level(site,Vector2(5.6,3.7),.9): continue
		var kind:String = "homestead" if i == 0 else choices[(variation+i-1)%choices.size()]
		var facing := (0. if row == 0 else PI)-atan((_lane(hx+1.)-_lane(hx-1.))*.5)+rng.randf_range(-.23,.23)
		_building(kind,site,facing)
		if kind not in ["granary","market"]:
			var facade := Transform3D(Basis(Vector3.UP,facing),_point(site))
			var hinge := Node3D.new()
			hinge.transform = facade.translated_local(Vector3(-2.05,_house_floor(),2.56))
			add_child(hinge)
			if not models.has("shutter_door"):
				var leaf := Builder.new()
				leaf.box(Vector3(.61,1.02,0),Vector3(1.22,2.04,.075),WOOD.darkened(.28))
				for y in [.35,1.66]: leaf.box(Vector3(.61,y,.052),Vector3(1.18,.095,.065),WOOD.darkened(.40))
				models.shutter_door = leaf.finish()
			var door := MeshInstance3D.new()
			door.mesh = models.shutter_door
			door.material_override = material
			hinge.add_child(door)
			houses.append({"facade":facade, "floor_y":_house_floor(), "door":door, "lane":_point(Vector2(hx,_lane(hx)))})
		if i == 0: hearth_point = _anchor(site)+Vector3(2.5,4.65,0).rotated(Vector3.UP,facing)
		_dooryard(site,facing,7.,6.1)
		var doorstep := site+Vector2(-1.25,3.34).rotated(-facing)
		_track(doorstep,Vector2(hx,_lane(hx)),2.1)
	_dooryard(stand,PI,6.1,5.1)
	_building("market",stand,PI)
	var well := Vector2(origin.x-17.,_lane(origin.x-17.)+5.3)
	if _level(well,Vector2.ONE*1.5,.45): _build_prop("well",well)
	var end_x := origin.x-35.
	home.road = road
	home.first = first
	home.market = market
	home.turn = Vector2(end_x,_lane(end_x))
	home.farm = home.turn+Vector2(-4.,home.side*28.)
	home.plots = rng.randi_range(4,8)

func _field(center:Vector2,size:Vector2) -> bool:
	var half := size*.5
	if absf(center.x)+half.x>=CELL_SIZE*.5 or absf(center.y)+half.y>=CELL_SIZE*.5: return false
	var plot := Rect2(center-half,size)
	for area in exclusion:
		if area.intersects(plot): return false
	if not _level(center,half,2.2): return false
	_reserve(center,size+Vector2.ONE)
	var tint := Color.from_hsv(.21,rng.randf_range(.41,.57),rng.randf_range(.56,.74))
	var start := center-half
	var bed := Builder.new()
	var nx := ceili(size.x/5.)
	var nz := ceili(size.y/5.)
	var grid := PackedVector3Array()
	for i in nx+1:
		for j in nz+1:
			grid.append(_point(start+Vector2(i,j)*size/Vector2(nx,nz),.09))
	for i in nx:
		for j in nz:
			var lo := i*(nz+1)+j
			var hi := lo+nz+1
			bed.quad(grid[lo],grid[hi],grid[hi+1],grid[lo+1],tint,6.)
	# Low bunds follow all four field edges, with weeds/cereals inside.
	for pair in [[start,start+Vector2(size.x,0)],[start,start+Vector2(0,size.y)],[center+half,start+Vector2(size.x,0)],[center+half,start+Vector2(0,size.y)]]:
		var a:Vector2 = pair[0]
		var b:Vector2 = pair[1]
		var edge := (b-a).normalized().orthogonal()*.31
		var steps := ceili(a.distance_to(b)/5.)
		for i in steps:
			var p := a.lerp(b,float(i)/steps)
			var q := a.lerp(b,float(i+1)/steps)
			soil_model.quad(_point(p-edge,.08),_point(p,.26),_point(q,.26),_point(q-edge,.08),SOIL,0.)
			soil_model.quad(_point(p,.26),_point(p+edge,.08),_point(q+edge,.08),_point(q,.26),SOIL,0.)
	var points := PackedVector3Array()
	for j in floori((size.y-1.5)/2.28):
		for i in floori((size.x-1.5)/2.4):
			var p := start+Vector2(1.4+i*2.4,1.4+j*2.28)
			points.append(_point(p,.095))
	var surface: ShaderMaterial = material.duplicate()
	var soil := _show_mesh(bed.finish(),Transform3D.IDENTITY)
	soil.material_override = surface
	var grain := _plant_cereal(points,surface)
	if crop_stand == null: crop_stand = grain
	parcels.append({"center":center,"size":size,"material":surface,"points":points,"stand":grain,"state":{}})
	field_crops.append_array(points)
	set_plot_farm(parcels.size()-1,farm_state)
	return true

func _building(kind:String,site:Vector2,yaw:float) -> void:
	var size := Vector2(8,5)
	if kind == "granary": size = Vector2(4.2,3.5)
	elif kind == "market": size = Vector2(3.2,2.2)
	_build_prop(kind,site,yaw)
	_reserve(site,size+Vector2(2.6,2.6))
	if not bounds:
		bounds = StaticBody3D.new()
		bounds.name = "BuildingWalls"
		add_child(bounds)
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x,3.,size.y)
	var hit := CollisionShape3D.new()
	hit.shape = shape
	hit.position = _point(site,1.2)
	hit.rotation.y = yaw
	bounds.add_child(hit)
	wall_angles.append(yaw)
	footprints.append(Rect2(site-size*.5-Vector2.ONE*.22,size+Vector2.ONE*.44))

func _build_prop(kind:String,site:Vector2,yaw:=0.) -> void:
	var key := kind if kind in ["well","market"] else "%s/%d" % [kind,belt]
	if not models.has(key): models[key] = _model(kind)
	_show_mesh(models[key],Transform3D(Basis(Vector3.UP,yaw),_point(site)))

func _show_mesh(mesh:Mesh,placement:Transform3D) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.transform = placement
	model.material_override = material
	add_child(model)
	return model

func _roof(b:Builder,w:float,d:float,height:float,rise:float,reed:bool) -> void:
	var tint := THATCH if reed else TILE
	var kind := 4. if reed else 3.
	var ridge := w*.5-d*.27
	var hip_a := Vector3(-ridge,height+rise,0)
	var hip_b := Vector3(ridge,height+rise,0)
	for side in [-1.,1.]:
		var z:float = side*d*.5
		var a := Vector3(-w*.5,height+.115,z)
		var e := Vector3(w*.5,height+.115,z)
		# Two pitches give the eaves a shallower flare than the upper rafter.
		var mid_a := a.lerp(hip_a,.42)-Vector3.UP*.13
		var mid_b := e.lerp(hip_b,.42)-Vector3.UP*.13
		if side < 0.:
			b.quad(a,e,mid_b,mid_a,tint,kind)
			b.quad(mid_a,mid_b,hip_b,hip_a,tint,kind)
		else:
			b.quad(mid_a,mid_b,e,a,tint,kind)
			b.quad(hip_a,hip_b,mid_b,mid_a,tint,kind)
		b.box(Vector3(0,height,z),Vector3(w,.18,.16),WOOD)
		for i in ceili(w/.59):
			var rafter_x := -w*.5 + (i+.5)*.59
			b.box(Vector3(rafter_x,height-.12,z-side*.22),Vector3(.105,.105,.55),WOOD)
	for side in [-1.,1.]:
		var x:float = side*w*.5
		b.tri(Vector3(x,height+.11,-d*.5),Vector3(x,height+.11,d*.5),Vector3(side*ridge,height+rise,0),tint.darkened(.07),kind)
	b.box(Vector3(0,height+rise+.06,0),Vector3(ridge*2.+.32,.20,.23),tint.darkened(.16),kind)

func _house_floor() -> float:
	return .78 if belt==1 else (.14 if belt==2 else .24)

func _model(kind:String) -> Mesh:
	var b := Builder.new()
	if kind == "well":
		b.vessel(Vector3.ZERO,[Vector2(.94,-.24),Vector2(.9,.62),Vector2(.98,.73),Vector2(.97,.87),Vector2(.64,.87),Vector2(.62,.30)],STONE,5.,14)
		for side in [-1.,1.]: b.box(Vector3(side*1.05,1.03,0),Vector3(.18,2.35,.20),WOOD)
		b.box(Vector3(0,2.12,0),Vector3(2.55,.22,.20),WOOD)
		b.box(Vector3(0,1.42,0),Vector3(.034,1.53,.034),THATCH)
		return b.finish()
	if kind == "market":
		for x in [-1.6,1.6]:
			for z in [-1.,1.]: b.box(Vector3(x,1.08,z),Vector3(.13,2.4,.13),WOOD)
		_roof(b,3.9,2.8,2.26,.62,true)
		b.box(Vector3(0,.84,.36),Vector3(3.25,.16,1.3),WOOD)
		for i in 4:
			b.vessel(Vector3(-1.15+i*.72,.91,.25),[Vector2(.15,0),Vector2(.27,.27),Vector2(.23,.38),Vector2(.185,.40)],Color("#99674d"),5.,10)
		return b.finish()
	var raised := kind == "granary"
	var w := 4.2 if raised else 8.
	var d := 3.5 if raised else 5.
	var floor_y := .92 if raised else _house_floor()
	var eave := floor_y + (2.0 if raised else (3.08 if belt==1 else (2.42 if belt==2 else 2.72)))
	if raised:
		for x in [-1.6,1.6]:
			for z in [-1.27,1.27]:
				b.box(Vector3(x,.04,z),Vector3(.4,1.85,.4),WOOD)
				b.box(Vector3(x,.68,z),Vector3(.76,.18,.76),STONE,5.)
	else:
		b.box(Vector3(0,(floor_y-.86)*.5,0),Vector3(w+.48,floor_y+.86,d+.5),STONE,5.)
	var walls := WOOD.lightened(.11) if raised else (PLASTER if kind != "cottage" else SOIL.lightened(.10))
	if kind == "canal_house": walls = SOIL.lightened(.16)
	if raised:
		b.box(Vector3(0,(eave+floor_y)*.5,0),Vector3(w,eave-floor_y,d),walls,2.)
	else:
		# Recess the entry far enough for the last step to land behind the jamb.
		var wall_height := eave-floor_y
		var mid := (eave+floor_y)*.5
		b.box(Vector3(0,mid,-.62),Vector3(w,wall_height,d-1.24),walls,1.)
		for span in [Vector2(-w*.5,-2.05),Vector2(-.83,w*.5)]:
			b.box(Vector3((span.x+span.y)*.5,mid,d*.5-.62),Vector3(span.y-span.x,wall_height,1.24),walls,1.)
		b.box(Vector3(-1.44,floor_y+2.04+(wall_height-2.04)*.5,d*.5-.62),
			Vector3(1.22,wall_height-2.04,1.24),walls,1.)
	for x in [-.48*w,0.,.48*w]:
		for z in [-.5*d,.5*d]:
			b.box(Vector3(x,(eave+floor_y)*.5,z),Vector3(.16,eave-floor_y,.19),WOOD)
	var front := d*.5+.06
	if raised: b.box(Vector3(-w*.18,floor_y+1.02,front),Vector3(1.22,2.04,.09),DARK)
	b.box(Vector3(-w*.18,floor_y+2.06,front),Vector3(1.5,.16,.24),WOOD)
	# Lintels, braced gable frames and shuttered side windows remain legible on foot.
	for xside in [-1.,1.]:
		var x:float = xside*(w*.5+.045)
		b.box(Vector3(x,floor_y+1.49,.12),Vector3(.095,.72,1.02),DARK)
		for i in 5: b.box(Vector3(x+xside*.065,floor_y+1.49,-.35+.23*i),Vector3(.06,.77,.065),WOOD)
		b.box(Vector3(x,floor_y+1.91,.12),Vector3(.17,.14,1.20),WOOD)
		b.box(Vector3(x,eave-.32,0),Vector3(.15,.15,d),WOOD)
		b.box(Vector3(x,eave*.50,-d*.34),Vector3(.14,eave,.16),WOOD)
		b.beam(Vector3(x,eave-.37,-d*.34),Vector3(x,eave-1.16,-d*.49),.11,WOOD)
	b.box(Vector3(0,eave-.15,front),Vector3(w+.13,.21,.17),WOOD)
	if kind == "homestead":
		# Behind the kitchen is a drying rail and a wattle screen with a side opening.
		for i in 7:
			var fx := -3.75+i*1.17
			b.box(Vector3(fx,.50,-5.35),Vector3(.09,1.20+.08*sin(i),.12),WOOD)
			if i < 6:
				for j in 6:
					b.beam(Vector3(fx,.20+j*.14,-5.30+.04*sin(i+j)),Vector3(fx+1.17,.20+j*.14+.038*cos(i),-5.30-.04*sin(i+j)),.055,THATCH.darkened(.21))
		for i in 4:
			b.box(Vector3(3.27,.50,-5.35+i*.91),Vector3(.10,1.17,.11),WOOD)
		for j in 6:
			b.beam(Vector3(3.27,.2+j*.14,-5.39),Vector3(3.27,.2+j*.14,-2.59),.055,THATCH.darkened(.18))
		b.box(Vector3(2.5,4.15,0),Vector3(.44,1.05,.44),SOIL,1.)
	if not raised:
		b.box(Vector3(-w*.18,floor_y*.42,front+.29),Vector3(1.52,.16,.68),STONE,5.)
		for x in [w*.18,w*.36]:
			b.box(Vector3(x,floor_y+1.47,front),Vector3(.94,.80,.11),DARK)
			b.box(Vector3(x,floor_y+1.47,front+.07),Vector3(.99,.073,.08),WOOD)
			for i in 4: b.box(Vector3(x-.42+.28*i,floor_y+1.47,front+.07),Vector3(.07,.86,.08),WOOD)
		b.box(Vector3(-w*.18-.52,floor_y+1.02,front+.11),Vector3(.15,1.91,.16),WOOD)
		if kind == "workshop":
			for x in [-3.,3.]:
				b.box(Vector3(x,1.04,front+1.06),Vector3(.14,2.20,.14),WOOD)
			b.quad(Vector3(-3.35,2.12,front+1.4),Vector3(3.35,2.12,front+1.4),Vector3(3.35,2.43,front),Vector3(-3.35,2.43,front),Color("#967856"),4.)
		elif kind == "homestead":
			# An open covered bay shelters split fuel at the back of the dwelling.
			var rear := -d*.5
			for x in [-3.,.15]:
				b.box(Vector3(x,.81,rear-1.22),Vector3(.16,1.98,.17),WOOD)
			b.quad(Vector3(-3.35,1.82,rear-1.61),Vector3(.47,1.82,rear-1.61),Vector3(.47,2.43,rear),Vector3(-3.35,2.43,rear),THATCH,4.)
			for j in 3:
				for k in (5-j):
					var log_start := Vector3(-2.76+k*.43+j*.19,.12+j*.24,rear-1.13)
					b.beam(log_start,log_start+Vector3(.04,.035,.91),.23,WOOD.lightened(.05*k))
			b.vessel(Vector3(w*.40,floor_y-.15,front+.40),[Vector2(.19,0),Vector2(.37,.44),Vector2(.29,.69),Vector2(.21,.74)],Color("#935f47"),5.,10)
	var rise := .95 if raised else (2.12 if belt==1 else (1.16 if belt==2 else 1.66))
	_roof(b,w+(1.96 if belt==1 else (1.06 if belt==2 else 1.42)),d+(1.96 if belt==1 else (1.06 if belt==2 else 1.45)),eave,rise,kind in ["granary","cottage"])
	return b.finish()

static func dress_field(stand:MultiMeshInstance3D,rice:bool):
	if stand.multimesh.mesh!=cereal_mesh(rice) or stand.material_override.get_shader_parameter("crop_stage")!=4:
		preload("res://atlas/cut_stalks.gd").reset(stand)
	stand.multimesh.mesh=cereal_mesh(rice)
	preload("res://atlas/grain_heads.gd").install(stand,cereal_mesh(rice,true))

static func cereal_mesh(rice := false,detail:=false) -> Mesh:
	var key=int(rice)+2*int(detail)
	if cereals.has(key): return cereals[key]
	var b := Builder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 173
	var stems:=PackedVector3Array()
	for row in 4:
		for i in 6:
			var p := Vector3(-1.+i*.38+rng.randf_range(-.07,.07),0,-.84+row*.57+rng.randf_range(-.06,.06))
			var h := rng.randf_range(.79,1.12) * (.88 if rice else 1.)
			var tint := Color("#c2cc83").darkened(rng.randf_range(0.,.28))
			var angle := rng.randf_range(-1.5,1.5)
			var side := Vector3(cos(angle),0,sin(angle))
			b.stem_id=stems.size()
			stems.append(p+Vector3.UP*h+side*.026)
			if detail:
				preload("res://atlas/grain_heads.gd").plant(b,p,h,side,tint,rice)
				continue
			var across := Vector3(-side.z,0,side.x)
			var top := p+Vector3.UP*h+side*.055
			b.quad(p-across*.014,p+across*.014,top+across*.010,top-across*.010,tint,9.)
			for j in (4 if rice else 3):
				var axis := side if j % 2 == 0 else -side
				if rice: axis = axis.rotated(Vector3.UP,(j/2)*1.12)
				var base := p+Vector3.UP*h*(.07+j*.12)
				var mid := base+axis*.13+Vector3.UP*h*.28
				var tip := mid+axis*(.14 if rice else .19)+Vector3.UP*h*(.12 if rice else -.038)
				var width := across*(.016 if rice else .024)
				b.tri(base,mid-width,mid+width,tint,7.)
				b.tri(mid+width,mid-width,tip,tint,7.)
			if rice:
				for branch in 3:
					var join := top-Vector3.UP*.026*branch-side*.012*branch
					var end := join+side*(.095+.027*branch)-Vector3.UP*(.09+.041*branch)+across*.030*(branch-1)
					b.tri(join,end+across*.019+Vector3.UP*.031,end,THATCH,8.)
			else:
				var bend := top+side*.064-Vector3.UP*.022
				var end := top+side*.13-Vector3.UP*.19
				b.quad(top,bend+across*.023,end+across*.018,end-across*.017,THATCH,8.)
				b.tri(bend+across*.023,bend-across*.024,end-across*.017,THATCH,8.)
	cereals[key] = b.finish()
	cereals[key].set_meta("stems",stems)
	return cereals[key]

func set_farm(farm: Dictionary) -> void:
	farm_state = farm
	Crop.set_material(material,farm)
	for i in parcels.size(): set_plot_farm(i,farm)

func set_plot_farm(index: int, farm: Dictionary) -> void:
	var parcel := parcels[index]
	var state := Crop.state(farm)
	if state == parcel.state: return
	parcel.state = state
	Crop.set_material(parcel.material,state)
	parcel.material.set_shader_parameter("ditch_water",state.channel)
	var plants: MultiMeshInstance3D = parcel.stand
	dress_field(plants,state.crop=="稻")
	plants.visible = state.stage != "fallow"

func _plant_cereal(points: PackedVector3Array, surface: ShaderMaterial) -> MultiMeshInstance3D:
	var stand := MultiMesh.new()
	stand.transform_format = MultiMesh.TRANSFORM_3D
	stand.mesh = cereal_mesh()
	stand.instance_count = points.size()
	for i in points.size(): stand.set_instance_transform(i,Transform3D(Basis.IDENTITY,points[i]))
	var plants := MultiMeshInstance3D.new()
	plants.multimesh = stand
	plants.set_meta("grain_origins",points)
	plants.material_override = surface
	plants.visibility_range_end = 145.
	plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plants)
	return plants
