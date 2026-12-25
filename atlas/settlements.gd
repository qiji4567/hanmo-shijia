extends Node3D

const Places = preload("res://atlas/settlement_catalog.gd")
const Layout = preload("res://atlas/city_layout.gd")
const REGIONAL_RANGE := 25.0
const RAMPART := Color("#977f63")
const TIMBER := Color("#866944")
const TILE := Color("#697277")
const THATCH := Color("#8f7848")
const EARTH := Color("#9a8464")
const STREET := Color("#a18c70")

var surface: SurfaceTool
var ground
var centre: Vector3
var east_units_per_metre: float
var south_units_per_metre := 2.4 / 111320.0

func build(cities:Array, relief) -> void:
	ground = relief
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .93
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	for city in cities:
		centre = relief.lonlat(city[1],city[2])
		east_units_per_metre = 2.8 / (111320.0 * cos(deg_to_rad(city[2])))
		var rank:int = city[3] if city.size()>3 else Places.tier(city[0])
		var plan := Layout.landmarks(rank, Places.fortified(city[0]))
		surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for road in plan.roads:
			strip(road.a,road.b,road.width,0.45,STREET)
		var fortified := Places.fortified(city[0])
		var wall_w := 3.2 if fortified else 4.0+rank*.7
		var wall_h := 4.2 if fortified else 4.6+rank*1.05
		for wall in plan.walls:
			strip(wall.a,wall.b,wall_w,wall_h,RAMPART)
		var roof := THATCH if rank<Places.Rank.COUNTY else TILE
		if plan.walled:
			for gate in plan.gates.values():
				hall(Vector3(gate.x,5.,gate.y),11.,6.,3.5,roof)
		hall(Vector3(0,0,-32.),8.+rank*2.3,6.+rank*.35,2.8+rank*.58,roof)
		for site in plan.sites:
			hall(Vector3(site.building.x,0,site.building.y),site.size.x,site.size.y,4.,roof)
		# At national scale most roofs are subpixel. Retain a real sample of the blocks.
		for j in range(0,plan.lots.size(),maxi(1,ceili(plan.lots.size()/80.))):
			var lot:Dictionary = plan.lots[j]
			hall(Vector3(lot.building.x,0,lot.building.y),lot.size.x,lot.size.y,3.,roof)
		surface.generate_normals()
		var block := MeshInstance3D.new()
		block.mesh = surface.commit()
		block.material_override = material
		block.position = centre
		block.name = str(city[0])
		block.visibility_range_end = REGIONAL_RANGE
		block.visibility_range_end_margin = 2.0
		block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(block)

func strip(a:Vector2,b:Vector2,width:float,height:float,color:Color) -> void:
	var middle := a.lerp(b,.5)
	var along := (b-a).abs()
	var span := along+Vector2(width if along.x==0. else 0.,width if along.y==0. else 0.)
	shape_box(Vector3(middle.x,0,middle.y),span.x,span.y,height,color)

func vertex(v: Vector3, color: Color) -> void:
	# Horizontal projection and vertically exaggerated atlas elevation are two
	# different scales; convert each explicitly before draping over the DEM.
	var x := v.x * east_units_per_metre
	var z := v.z * south_units_per_metre
	var base: float = ground.elevation(centre.x+x,centre.z+z)-centre.y
	surface.set_color(color)
	surface.add_vertex(Vector3(x,base + v.y / ground.METRES_PER_UNIT,z))

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	for point in [a,b,c,a,c,d]: vertex(point,color)

func shape_box(p: Vector3,width: float,depth: float,height: float,color: Color) -> void:
	var x := width*0.5
	var z := depth*0.5
	var h := Vector3.UP*height
	var a := p+Vector3(-x,0,-z)
	var b := p+Vector3(x,0,-z)
	var c := p+Vector3(x,0,z)
	var d := p+Vector3(-x,0,z)
	quad(a+h,b+h,c+h,d+h,color)
	quad(b,b+h,a+h,a,color)
	quad(c,c+h,b+h,b,color)
	quad(d,d+h,c+h,c,color)
	quad(a,a+h,d+h,d,color)

func hall(p: Vector3,w: float,d: float,h: float,roof:Color=TILE) -> void:
	shape_box(p,w*.86,d*.79,h,EARTH if roof==THATCH else TIMBER)
	var eave := p+Vector3.UP*h
	var end := w*0.5
	var side := d*0.5
	var ridge_h := d*.24
	var hip := w*.38
	var nw:=eave+Vector3(-end,0,-side)
	var ne:=eave+Vector3(end,0,-side)
	var sw:=eave+Vector3(-end,0,side)
	var se:=eave+Vector3(end,0,side)
	var rw:=eave+Vector3(-hip,ridge_h,0)
	var re:=eave+Vector3(hip,ridge_h,0)
	quad(nw,ne,re,rw,roof)
	quad(rw,re,se,sw,roof.darkened(.11))
	for point in [nw,rw,sw,ne,se,re]: vertex(point,roof.darkened(.07))
