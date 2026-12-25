extends Node3D

const Catalog = preload("res://atlas/settlement_catalog.gd")
const Layout = preload("res://atlas/city_layout.gd")
const Farm = preload("res://atlas/country_settlement.gd")
const AtlasTowns = preload("res://atlas/settlements.gd")

var ground
var sites:Array
var coordinates := PackedVector2Array()
var footprints: Array[Rect2] = []
var active:Dictionary = {}
var typeface:Font
var paint := StandardMaterial3D.new()

func build(land,relief,font:Font,cities:Array=Catalog.CITIES) -> void:
	ground = land
	sites = cities
	typeface = font
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = .94
	for city in sites:
		var point:Vector3 = relief.lonlat(city[1],city[2])
		coordinates.append(land.from_map(Vector2(point.x,point.z)))
		var local := Layout.footprint(city[3])
		footprints.append(Rect2(coordinates[-1]+local.position,local.size))

func nearest(target:Vector2) -> int:
	var best := -1
	var best_distance := INF
	for i in coordinates.size():
		var d := distance_to_place(target,i)
		if d < best_distance:
			best = i
			best_distance = d
	return best

func distance_to_place(target:Vector2,index:int) -> float:
	if index < 0 or index >= footprints.size():
		return INF
	var bounds := footprints[index]
	return target.distance_to(target.clamp(bounds.position,bounds.end))

func update_view(target:Vector2,radius:float,show_labels:bool=true) -> void:
	# Keep faraway places as coordinate pairs; nearby meshes are freed with a margin at the boundary.
	var reach := maxf(2700.,radius*2.2)
	for i in coordinates.size():
		var range_m := distance_to_place(target,i)
		if range_m > reach*1.25:
			if active.has(i):
				active[i].root.queue_free()
				active.erase(i)
			continue
		if range_m > reach and not active.has(i): continue
		if not active.has(i): _mark_place(i)
		var entry:Dictionary = active[i]
		entry.root.position.y=ground.height_at(coordinates[i].x,coordinates[i].y)-ground.curve_drop(coordinates[i],target)
		var rank:int = sites[i][3]
		var show_buildings := range_m < 19000. and radius < 34000.
		if show_buildings and not entry.has("buildings"):
			var mesh_node := MeshInstance3D.new()
			mesh_node.mesh = _place_mesh(i)
			mesh_node.material_override = paint
			mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			entry.root.add_child(mesh_node)
			entry.buildings = mesh_node
		if entry.has("buildings"): entry.buildings.visible = show_buildings
		entry.label.visible = show_labels and range_m < reach and (radius < 32000. or rank>=Catalog.Rank.COUNTY)
		entry.label.position.y = 8.+clampf(radius*.004,0.,130.)

func _mark_place(index:int) -> void:
	var town := Node3D.new()
	var where := coordinates[index]
	town.name = "Place"+str(index)
	town.position = Vector3(where.x,ground.height_at(where.x,where.y),where.y)
	add_child(town)
	var label := Label3D.new()
	label.font = typeface
	label.font_size = 31
	label.pixel_size = .001
	label.fixed_size = true
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.outline_size = 6
	label.text = str(sites[index][0])
	label.modulate = Color("#fff0cd")
	label.outline_modulate = Color("#282e28")
	label.render_priority = 8
	town.add_child(label)
	active[index] = {"root":town,"label":label}

func pick(camera:Camera3D,screen_pos:Vector2) -> int:
	if not is_visible_in_tree() or not camera.get_viewport(): return -1
	var viewport := camera.get_viewport().get_visible_rect()
	if not viewport.has_point(screen_pos): return -1
	var best := -1
	var distance_squared := INF
	for i in active:
		var label:Label3D = active[i].label
		if not label.is_visible_in_tree() or not camera.is_position_in_frustum(label.global_position): continue
		var p := camera.unproject_position(label.global_position)
		var dx := maxf(18.,label.text.length()*9.5)
		var bounds := Rect2(p-Vector2(dx,15.),Vector2(dx*2.,30.))
		var d := p.distance_squared_to(screen_pos)
		if bounds.has_point(screen_pos) and d < distance_squared:
			best = i
			distance_squared = d
	return best

func _place_mesh(index:int) -> ArrayMesh:
	var b := Farm.Builder.new()
	var rank:int = sites[index][3]
	var origin := coordinates[index]
	var base:float = ground.height_at(origin.x,origin.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sites[index][0])
	var plan := Layout.landmarks(rank, Catalog.fortified(sites[index][0]))
	var fortified := Catalog.fortified(sites[index][0])
	var wall_w := 3.2 if fortified else minf(5.6,4.2+rank*.22)
	var wall_h := 4.0 if fortified else 4.4+rank*.85
	for wall in plan.walls:
		_strip(b,origin,base,wall.a,wall.b,wall_w,wall_h,AtlasTowns.RAMPART if not fortified else Farm.WOOD)
	for road in plan.roads:
		_strip(b,origin,base,road.a,road.b,road.width,.15,AtlasTowns.STREET)
	var house_roof := Farm.THATCH if rank<Catalog.Rank.COUNTY else AtlasTowns.TILE
	if plan.walled:
		var gate_roof := Farm.THATCH if fortified else AtlasTowns.TILE
		var gate_lift := 3.4 if fortified else 4.9
		for gate in plan.gates.values():
			_hall(b,_spot(origin,base,gate.x,gate.y)+Vector3.UP*gate_lift,9. if fortified else 12.,5. if fortified else 6.,2.6 if fortified else 3.8,gate_roof)
		for x in [-51.,-24.,24.,51.]:
			for z in [-32.,-12.,16.,35.]:
				_hall(b,_spot(origin,base,x,z),8.,5.,2.8,house_roof)
	else:
		for j in 4+2*rank:
			_hall(b,_spot(origin,base,(-1. if j%2==0 else 1.)*20.,-22.+floorf(j*.5)*16.),7.,4.4,2.7,Farm.THATCH)
	for lot in plan.lots:
		_hall(b,_spot(origin,base,lot.building.x,lot.building.y),lot.size.x,lot.size.y,3.,house_roof)
	for site in plan.sites:
		_hall(b,_spot(origin,base,site.building.x,site.building.y),site.size.x,site.size.y,4.,house_roof)
	_hall(b,_spot(origin,base,0.,-32.),8.+rank*2.3,6.+rank*.35,2.8+rank*.58,house_roof)
	# Outlying farm courts and strip fields express the town's larger agricultural footprint.
	var width:float = plan.bounds.size.x
	for j in 8+rank*5:
		var angle := TAU*j/(8.+rank*5.)+rng.randf_range(-.045,.045)
		var range_m := rng.randf_range(maxf(115.,width*.12),maxf(180.,width*.59))
		var court := Vector2(cos(angle),sin(angle)*.83)*range_m
		if plan.bounds.grow(85.).has_point(court): continue
		var world := origin+court
		if ground.habitat_at(world.x,world.y) in ["water","highland"]: continue
		var home := _spot(origin,base,court.x,court.y)
		_hall(b,home,rng.randf_range(5.,8.),4.8,2.8,Farm.THATCH)
		_hall(b,_spot(origin,base,court.x+9.,court.y+1.),4.1,4.0,2.4,Farm.TILE)
		for i in rng.randi_range(2,5):
			var field := court+Vector2(-32.-i*17.,0)
			_field(b,origin,base,field,Vector2(14.,rng.randf_range(28.,48.)),rng)
	return b.finish()

# Sample both sides on the underlying terrain. Long walls follow the slope,
# while the gateway still lines up with the metre-scale district.
func _strip(b,origin:Vector2,base:float,a:Vector2,c:Vector2,width:float,height:float,tint:Color) -> void:
	var perp := (c-a).normalized().orthogonal()*width*.5
	var slices := maxi(1,ceili(a.distance_to(c)/70.))
	var left := _spot(origin,base,a.x+perp.x,a.y+perp.y)
	var right := _spot(origin,base,a.x-perp.x,a.y-perp.y)
	var h := Vector3.UP*height
	for i in range(1,slices+1):
		var p := a.lerp(c,float(i)/slices)
		var next_left := _spot(origin,base,p.x+perp.x,p.y+perp.y)
		var next_right := _spot(origin,base,p.x-perp.x,p.y-perp.y)
		b.quad(left+h,right+h,next_right+h,next_left+h,tint,1.)
		if height>1.:
			b.quad(left,next_left,next_left+h,left+h,tint,1.)
			b.quad(right,right+h,next_right+h,next_right,tint,1.)
		left = next_left
		right = next_right

func _spot(origin:Vector2,base:float,x:float,z:float) -> Vector3:
	return Vector3(x,ground.height_at(x+origin.x,z+origin.y)-base,z)

func _field(b,origin:Vector2,base:float,center:Vector2,size:Vector2,rng:RandomNumberGenerator) -> void:
	var tint := Color("#716e43").lerp(Color("#8e9856"),rng.randf())
	var top := center-size*.5
	for j in 4:
		var start_z := top.y+size.y*j*.25
		var end_z := start_z+size.y*.25
		var world := origin+Vector2(center.x,(start_z+end_z)*.5)
		if ground.habitat_at(world.x,world.y) == "water": continue
		var a := _spot(origin,base,top.x,start_z)+Vector3.UP*.27
		var c := _spot(origin,base,top.x+size.x,end_z)+Vector3.UP*.27
		b.quad(a,_spot(origin,base,top.x+size.x,start_z)+Vector3.UP*.27,c,
			_spot(origin,base,top.x,end_z)+Vector3.UP*.27,tint,0.)

func _hall(b,p:Vector3,width:float,depth:float,height:float,roof:Color) -> void:
	var wall := Farm.SOIL.lightened(.08) if roof==Farm.THATCH else Farm.SOIL.lightened(.02)
	b.box(p+Vector3.UP*(height*.5-.15),Vector3(width,height+.3,depth),wall,1.)
	var x := width*.5+.78
	var z := depth*.5+.82
	var eave := p+Vector3.UP*height
	var nw := eave+Vector3(-x,0,-z)
	var ne := eave+Vector3(x,0,-z)
	var sw := eave+Vector3(-x,0,z)
	var se := eave+Vector3(x,0,z)
	var ridge_rise := z*(.72 if roof==Farm.THATCH else .56)
	var ridge_w := eave+Vector3(-x*.71,ridge_rise,0)
	var ridge_e := eave+Vector3(x*.71,ridge_rise,0)
	b.quad(nw,ne,ridge_e,ridge_w,roof,3.)
	b.quad(ridge_w,ridge_e,se,sw,roof.darkened(.07),3.)
	b.tri(nw,ridge_w,sw,roof.darkened(.12),3.)
	b.tri(ne,se,ridge_e,roof,3.)
