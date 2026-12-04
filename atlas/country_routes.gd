extends Node3D

const Layout = preload("res://atlas/city_layout.gd")
const Tiles = preload("res://atlas/country_settlement.gd")
const Crossing = preload("res://atlas/road_crossing.gd")
const Contact = preload("res://atlas/road_contact.gd")
const PAINT := [Color("#a58b66"), Color("#b99a70"), Color("#c9b38b")]
const WIDTH := [4.8, 6.8, 9.6]

class Link:
	var a:Vector2
	var b:Vector2
	var axis:Vector2
	var side:Vector2
	var reach:float
	var bend:float
	var direction:float
	var rank:int
	var bounds:Rect2

	func _init(start:Vector2,finish:Vector2,level:int,salt:int) -> void:
		a = start
		b = finish
		var travel := b-a
		axis = travel.normalized()
		side = Vector2(-axis.y,axis.x)
		reach = travel.length()
		rank = level
		bend = minf(12500.,reach*.046)
		direction = 1. if salt%2==0 else -1.
		bounds = Rect2(a.min(b),(a-b).abs()).grow(bend*1.25+20.)

	func at(distance:float) -> Vector2:
		var t := clampf(distance/reach,0.,1.)
		var wind := (sin(t*TAU)*.72+sin(3.*t*TAU)*.28)*sin(t*PI)
		var detail := .8*sin(distance*.005)+.25*sin(distance*.031)
		return a.lerp(b,t)+side*(bend*wind*direction+detail*sin(t*PI))

var land
var strips := MeshInstance3D.new()
var structures := MeshInstance3D.new()
var ink := ShaderMaterial.new()
var stone := ShaderMaterial.new()
var links:Array[Link] = []
var bridges:Array[Crossing] = []
var focus := Vector2.INF
var stride := -1.
var terrain_step := -1.
var road_contact := Contact.new()
var sampled_heights := {}

func _init() -> void:
	add_child(strips)
	add_child(structures)

func setup(ground,places,routes:Array) -> void:
	land = ground
	var index := {}
	for i in places.sites.size():
		index[places.sites[i][0]] = i
	for pair in routes:
		if not index.has(pair[0]) or not index.has(pair[1]): continue
		var i:int = index[pair[0]]
		var j:int = index[pair[1]]
		var a:Vector2 = places.coordinates[i]
		var b:Vector2 = places.coordinates[j]
		var rank_a:int = places.sites[i][3]
		var rank_b:int = places.sites[j][3]
		var start := a+_gate(rank_a,b-a)
		var finish := b+_gate(rank_b,a-b)
		if start.distance_squared_to(finish)<1.: continue
		var rank := clampi(mini(rank_a,rank_b)-2,0,2)
		links.append(Link.new(start,finish,rank,hash(pair)))
	if links.is_empty(): return
	ink.shader = preload("res://atlas/route_surface.gdshader")
	ink.set_shader_parameter("road_soil",preload("res://atlas/surfaces/brown_mud_dry.jpg"))
	stone.shader = Tiles.SURFACE
	stone.set_shader_parameter("soil_scan",preload("res://atlas/surfaces/brown_mud_dry.jpg"))
	stone.set_shader_parameter("timber_scan",preload("res://atlas/surfaces/brown_planks_03.jpg"))
	strips.material_override = ink
	structures.material_override = stone
	strips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _gate(rank:int,delta:Vector2) -> Vector2:
	var key := ("east" if delta.x>0. else "west") if absf(delta.x)>absf(delta.y) else ("south" if delta.y>0. else "north")
	return Layout.landmarks(rank).gates[key]

func update_view(center:Vector2,radius:float,weather:Dictionary={}) -> void:
	if links.is_empty(): return
	ink.set_shader_parameter("tangent_origin",center)
	ink.set_shader_parameter("view_distance",radius)
	ink.set_shader_parameter("snow",weather.get("snow",0.))
	ink.set_shader_parameter("wet",weather.get("wetness",0.))
	var scale := maxf(1.35,radius)
	var level := pow(1.65,floorf(log(scale)/log(1.65)))
	var next_stride := maxf(1.25,level*.060)
	var step_in_view := maxf(36.,level*.23)
	var next_terrain_step:float = land.finest_step
	if next_stride==stride and focus.distance_squared_to(center)<step_in_view*step_in_view and next_terrain_step==terrain_step:
		return
	stride = next_stride
	focus = center
	terrain_step = next_terrain_step
	var reach := maxf(180.,radius*2.9)
	var area := Rect2(center-Vector2.ONE*reach,Vector2.ONE*reach*2.)
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stonework := Tiles.Builder.new()
	var has_roads := false
	bridges.clear()
	road_contact.cells.clear()
	sampled_heights.clear()
	for link in links:
		if not area.intersects(link.bounds,true): continue
		if _draw_link(road,stonework,link,area,level):
			has_roads = true
	strips.extra_cull_margin = reach*reach/12742017.6
	strips.mesh = road.commit() if has_roads else null
	structures.mesh = stonework.finish() if stonework.triangles>0 else null

func _draw_link(road:SurfaceTool,stonework,link:Link,area:Rect2,level:float) -> bool:
	# Slice around the visible corridor before sampling. Each clipped route
	# still uses the same distances from its gate to keep markings in place.
	var bridge_limit := 132. if link.rank==0 else 320.
	var sample_area := area.grow(stride*2.+bridge_limit)
	var reach := area.size.x*.7071 + stride*3.+bridge_limit
	var along := (area.get_center()-link.a).dot(link.axis)
	var lo := maxi(0,floori((along-reach)/stride))
	var hi := mini(ceili(link.reach/stride),ceili((along+reach)/stride))
	var samples := PackedVector2Array()
	var wet := PackedByteArray()
	for i in range(lo,hi+1):
		var p := link.at(i*stride)
		if not sample_area.has_point(p):
			samples.append(Vector2.INF)
			wet.append(0)
			continue
		samples.append(p)
		wet.append(1 if land.habitat_at(p.x,p.y)=="water" else 0)
	var width := maxf(WIDTH[link.rank],level*(.0018+link.rank*.00034))
	var tint:Color = PAINT[link.rank]
	var has_roads := false
	var bank := -1
	for i in range(1,samples.size()):
		var a := samples[i-1]
		var b := samples[i]
		if not a.is_finite() or not b.is_finite():
			bank = -1
			continue
		if wet[i]==0 and wet[i-1]==0:
			if area.has_point((a+b)*.5):
				_ribbon(road,a,b,link,lo+i-1,width,tint)
				has_roads = true
		elif wet[i]>0 and wet[i-1]==0:
			bank = i-1
		elif wet[i]==0 and wet[i-1]>0 and bank>=0:
			var start := samples[bank]
			var distance := start.distance_to(b)
			if distance<=bridge_limit and level<1200.:
				_bridge(stonework,start,b,WIDTH[link.rank])
			elif level>=1200.:
				for j in range(bank,i):
					if (lo+j)%3!=1:
						_ribbon(road,samples[j],samples[j+1],link,lo+j,width*.65,Color("#d1cbb2"))
						has_roads = true
			bank = -1
	return has_roads

func _ground(p:Vector2) -> float:
	if not sampled_heights.has(p):
		sampled_heights[p] = land.drawn_height_at(p.x,p.y) if land.has_method("drawn_height_at") else land.height_at(p.x,p.y)
	return sampled_heights[p]

func _ribbon(road:SurfaceTool,a:Vector2,b:Vector2,link:Link,index:int,width:float,tint:Color) -> void:
	if a.distance_squared_to(b)<.00001: return
	var da := link.at((index+1)*stride)-link.at((index-1)*stride)
	var db := link.at((index+2)*stride)-link.at(index*stride)
	var sa := Vector2(-da.y,da.x).normalized()*width*.5
	var sb := Vector2(-db.y,db.x).normalized()*width*.5
	var points := [a-sa,b-sb,b+sb,a+sa]
	var lift := .063+stride*.045
	var verts := PackedVector3Array()
	for p:Vector2 in points:
		verts.append(Vector3(p.x,_ground(p)+lift,p.y))
	if stride<=4.:
		road_contact.add_quad(verts[0],verts[1],verts[2],verts[3])
	var normal := (verts[2]-verts[0]).cross(verts[1]-verts[0]).normalized()
	for k in [0,1,2,0,2,3]:
		road.set_normal(normal)
		road.set_uv(Vector2(-1. if k<2 else 1.,0.))
		road.set_color(tint)
		road.add_vertex(verts[k])

func _bridge(stonework,a:Vector2,b:Vector2,width:float) -> void:
	var middle := (a+b)*.5
	if land.is_marine(middle.x,middle.y): return
	var lift := .063+stride*.045
	var from := Vector3(a.x,maxf(land.height_at(a.x,a.y)+.12,_ground(a)+lift),a.y)
	var to := Vector3(b.x,maxf(land.height_at(b.x,b.y)+.12,_ground(b)+lift),b.y)
	if absf(from.y-to.y)>minf(5.,a.distance_to(b)*.26): return
	var water:float = land.water_height_at(middle.x,middle.y)
	var crossing := Crossing.new(from,to,width,water)
	crossing.append_to(stonework,Vector2.ZERO,water)
	bridges.append(crossing)

func deck_height(point:Vector2) -> float:
	var height := -INF
	for bridge in bridges:
		height = maxf(height,bridge.height_at(point))
	return height

func surface_height(point:Vector2) -> float:
	var ground_height := -INF
	if not road_contact.cells.is_empty():
		ground_height = road_contact.height_at(point)-land.curve_drop(point,focus)
	return maxf(deck_height(point),ground_height)
