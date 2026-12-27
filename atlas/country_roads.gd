extends MeshInstance3D

const Layout = preload("res://atlas/road_layout.gd")
const RoadAtlas = preload("res://atlas/road_atlas.gd")
const Party = preload("res://atlas/road_party.gd")
const BUCKET := 8192.0
const REACH := 1050.0
const LANE := .75
var land
var rural_haul
var book
var layout: Layout
var bins := {}
var drawn_at := Vector2.INF
var nearby_routes := {}
var actors := {}
var followed := ""
var followed_route: Dictionary = {}
var caption := ""

func setup(ground, road_book, geometry: Layout) -> void:
	land = ground
	book = road_book
	layout = geometry
	for i in layout.routes.size():
		var route := layout.routes[i]
		var points: PackedVector2Array = route.points
		var grade: String = book.road_class(route.a,route.b)
		for j in range(1,points.size()):
			var a: Vector2 = land.from_map(points[j-1])
			var b: Vector2 = land.from_map(points[j])
			if a.is_equal_approx(b): continue
			var segment := {"a":a,"b":b,"width":RoadAtlas.WIDTHS[grade],"route":i,"segment":j}
			# A margin lets one lookup find all nearby segments for a camera or a farm plot.
			var low := Vector2i(((a.min(b)-Vector2.ONE*1600.)/BUCKET).floor())
			var high := Vector2i(((a.max(b)+Vector2.ONE*1600.)/BUCKET).floor())
			for y in range(low.y,high.y+1):
				for x in range(low.x,high.x+1):
					var key := Vector2i(x,y)
					if not bins.has(key): bins[key] = []
					bins[key].append(segment)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://atlas/road_earth.gdshader")
	mat.set_shader_parameter("packed_scan",preload("res://atlas/surfaces/brown_mud.jpg"))
	mat.set_shader_parameter("lane",LANE)
	mat.set_shader_parameter("half_axle",Party.RunningGear.TRACK*.5)
	mat.set_shader_parameter("small_axle",Party.RunningGear.TRACK*.5*Party.DONKEY_SCALE)
	mat.set_shader_parameter("soil_scan",preload("res://atlas/surfaces/brown_mud_dry.jpg"))
	mat.set_shader_parameter("timber_scan",preload("res://atlas/surfaces/brown_planks_03.jpg"))
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func nearest_junction(p: Vector2, reach: float) -> Dictionary:
	var closest := {}
	for seg: Dictionary in bins.get(Vector2i((p/BUCKET).floor()),[]):
		var near := Geometry2D.get_closest_point_to_segment(p,seg.a,seg.b)
		var d := near.distance_to(p)
		if d >= reach: continue
		reach = d
		var lengths: PackedFloat64Array = layout.routes[seg.route].distances
		var fraction: float = seg.a.distance_to(near)/seg.a.distance_to(seg.b)
		var metres := lerpf(lengths[seg.segment-1],lengths[seg.segment],fraction)
		var share := metres/lengths[-1]
		closest = {"route":seg.route,"point":near,"share":share,"geo":Layout.point_at(layout.routes[seg.route],share)}
	return closest

func along_road(p: Vector2, clearance := 0.0) -> bool:
	for seg: Dictionary in bins.get(Vector2i((p/BUCKET).floor()),[]):
		var near := Geometry2D.get_closest_point_to_segment(p,seg.a,seg.b)
		if p.distance_to(near) < seg.width*.5+clearance: return true
	return false

func surface_y(p: Vector2) -> float:
	var y: float = land.height_at(p.x,p.y)
	if land.habitat_at(p.x,p.y) == "water":
		return maxf(y,land.water_height_at(p.x,p.y)+.75)
	return y+.10

func _strip(p: Vector2, side: Vector2, size_m: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	var verge := .25 + .18*sin(p.x*.28+p.y*.31)
	for lateral: float in [-size_m*.5-verge,-size_m*.5,-.84,-.61,.61,.84,size_m*.5,size_m*.5+verge]:
		var xz := p+side*lateral
		points.append(Vector3(xz.x,surface_y(xz),xz.y))
	return points

func redraw(center: Vector2) -> void:
	nearby_routes.clear()
	drawn_at = center
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var used := false
	for seg: Dictionary in bins.get(Vector2i((center/BUCKET).floor()),[]):
		var p := Geometry2D.get_closest_point_to_segment(center,seg.a,seg.b)
		if center.distance_to(p) > REACH: continue
		nearby_routes[seg.route] = true
		var dir: Vector2 = seg.a.direction_to(seg.b)
		var a := p.move_toward(seg.a, REACH)
		var b := p.move_toward(seg.b, REACH)
		var steps := maxi(1,ceili(a.distance_to(b)/10.))
		var side:=dir.orthogonal()
		var prev := _strip(a,side,seg.width)
		var prev_xz:=a
		for j in range(1,steps+1):
			var next_xz := a.lerp(b,float(j)/steps)
			var next := _strip(next_xz,side,seg.width)
			var crossing: bool = land.habitat_at(next_xz.x,next_xz.y)=="water"
			for k in range(prev.size()-1):
				var tint := Color("#927b5e")
				var verge := not crossing and (k==0 or k==prev.size()-2)
				var indices := [k,k+1,k,k,k+1,k+1]
				var vertices := [prev[k],prev[k+1],next[k],next[k],prev[k+1],next[k+1]]
				for v in vertices.size():
					var edge: bool = indices[v]==0 or indices[v]==prev.size()-1
					st.set_color(Color("#70593f") if crossing else tint)
					st.set_uv2(Vector2(-1. if verge else (2. if crossing else 0.),0. if edge else 1.))
					var xz:=Vector2(vertices[v].x,vertices[v].z)
					var mid:=prev_xz if v in [0,1,4] else next_xz
					st.set_uv(Vector2((xz-mid).dot(side),(mid-seg.a).dot(dir)))
					st.add_vertex(vertices[v])
			prev = next
			prev_xz=next_xz
		used = true
	if used: st.generate_normals()
	mesh = st.commit() if used else null

func watch(route: Dictionary, id: String) -> void:
	followed_route = route
	followed = id

# Interpolate the actual road strip in metres. Interpolating longitudes
# before projection quantizes a slow cart to jumps of several centimetres.
func route_position(route:Dictionary,fraction:float)->Vector2:
	var lengths:PackedFloat64Array=route.distances
	var metres:=clampf(fraction,0.,1.)*lengths[-1]
	var j:=clampi(lengths.bsearch(metres),1,lengths.size()-1)
	var a:Vector2=land.from_map(route.points[j-1])
	var b:Vector2=land.from_map(route.points[j])
	var u:=inverse_lerp(lengths[j-1],lengths[j],metres) if lengths[j]>lengths[j-1] else 0.
	return Vector2(float(a.x)+(b.x-a.x)*u,float(a.y)+(b.y-a.y)*u)

func follow_position(hour: float) -> Variant:
	if followed.is_empty(): return null
	for crew: Dictionary in book.traffic_on(followed_route.a,followed_route.b,hour):
		if crew.id == followed:
			caption = "%s—%s　%s · %s · %s" % [followed_route.a,followed_route.b,crew.driver,crew.kind,crew.activity]
			if crew.animal_id!="": caption += "　"+crew.animal_name+" · "+crew.animal_activity
			return route_position(followed_route,crew.progress)
	followed = ""
	return null

func refresh(center: Vector2, radius: float, hour: float) -> void:
	if not book: return
	visible = radius < 3800.
	if not visible: return
	if not drawn_at.is_finite() or drawn_at.distance_to(center) >= 200.: redraw(center)
	var active := {}
	for idx: int in nearby_routes:
		var route := layout.routes[idx]
		for crew: Dictionary in book.traffic_on(route.a,route.b,hour):
			var p: Vector2 = route_position(route,crew.progress)
			if p.distance_squared_to(center) > 750.*750.: continue
			var actor: Party = actors.get(crew.id)
			if not actor:
				actor = Party.new()
				add_child(actor)
				actor.build(crew.kind,crew.id)
				actors[crew.id] = actor
			active[crew.id] = true
			var before: Vector2 = route_position(route,crew.progress-.00015)
			var after: Vector2 = route_position(route,crew.progress+.00015)
			var dir := before.direction_to(after)
			if not crew.forward: dir = -dir
			p += dir.orthogonal() * (1.35 if crew.kind == "行人" else LANE)
			actor.position = Vector3(p.x,surface_y(p),p.y)
			actor.rotation.y = atan2(dir.x,dir.y)
			actor.pose(crew.km*(1000. if crew.forward else -1000.),crew.moving,crew.cargo!="",crew.animal_activity)
			actor.set_cargo(crew.cargo,crew.units)
	if rural_haul != null:
		var geo: Vector2 = land.to_map(center)
		for wagon: Dictionary in rural_haul.party_points(geo,.75,hour):
			var p: Vector2 = land.from_map(wagon.point)
			var next: Vector2 = land.from_map(wagon.next_point)
			var actor: Party = actors.get(wagon.id)
			if actor == null:
				actor = Party.new()
				add_child(actor)
				actor.build(wagon.kind,wagon.id)
				actors[wagon.id] = actor
			active[wagon.id] = true
			var direction := p.direction_to(next)
			p += direction.orthogonal()*.8
			actor.position = Vector3(p.x,surface_y(p),p.y)
			if not direction.is_zero_approx(): actor.rotation.y = atan2(direction.x,direction.y)
			actor.pose(wagon.km*1000.,wagon.moving,wagon.units>0,wagon.animal_activity)
			actor.set_cargo(wagon.cargo,wagon.units)
			actor.set_meta("who",wagon.driver)
			actor.set_meta("activity",wagon.activity)
	for id: String in actors.keys():
		if not active.has(id):
			actors[id].queue_free()
			actors.erase(id)
