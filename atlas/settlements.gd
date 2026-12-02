extends Node3D

# Footprints for cartographic readability, in metres. They describe a game
# settlement; the individual district plans are procedural, not a site survey.
const Places = preload("res://atlas/settlement_catalog.gd")
const WIDTH_METRES = [180., 360., 570., 1100., 1770., 2650., 4100.]
const REGIONAL_RANGE := 25.0
const RAMPART := Color("#977f63")
const TIMBER := Color("#866944")
const TILE := Color("#697277")
const STREET := Color("#a18c70")

var surface: SurfaceTool
var ground
var centre: Vector3
var east_units_per_metre: float
var south_units_per_metre := 2.4 / 110570.0

func build(cities: Array, relief) -> void:
	ground = relief
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.93
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	for city in cities:
		centre = relief.lonlat(city[1],city[2])
		east_units_per_metre = 2.8 / (111320.0 * cos(deg_to_rad(city[2])))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(city[0])
		var rank:int = city[3] if city.size()>3 else Places.tier(city[0])
		var width:float = WIDTH_METRES[rank] * rng.randf_range(.88,1.14)
		var depth := width * rng.randf_range(0.68,1.15)
		surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		if rank < Places.Rank.COUNTY:
			make_hamlet(width,depth,rank,rng)
		else:
			make_settlement(width,depth,rng,rank)
		surface.generate_normals()
		var block := MeshInstance3D.new()
		block.mesh = surface.commit()
		block.material_override = material
		block.position = centre
		block.name = str(city[0])
		# The bounds are per city. Combining every city into one MultiMesh
		# would use a single culling distance for the whole country.
		block.visibility_range_end = REGIONAL_RANGE
		block.visibility_range_end_margin = 2.0
		block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(block)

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

func hall(p: Vector3,w: float,d: float,h: float) -> void:
	shape_box(p,w*.86,d*.79,h,TIMBER)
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
	quad(nw,ne,re,rw,TILE)
	quad(rw,re,se,sw,TILE.darkened(.11))
	for point in [nw,rw,sw,ne,se,re]: vertex(point,TILE.darkened(.07))

func make_hamlet(width:float,depth:float,rank:int,rng:RandomNumberGenerator)->void:
	var plots := 4 + rank * 3
	for i in plots:
		var along := (float(i)+.5)/plots-.5
		var bend := sin(along*5.) * width*.11
		for side in [-1.,1.]:
			var pos := Vector3(bend+side*rng.randf_range(.10,.29)*width,.3,along*depth+rng.randf_range(-5.,5.))
			hall(pos,rng.randf_range(8.,13.),rng.randf_range(5.,8.),3.)
		if rank == Places.Rank.TOWN:
			hall(Vector3(bend-width*.38,.3,along*depth),16.,8.,4.5)

func make_settlement(width: float, depth: float, rng: RandomNumberGenerator, rank:int) -> void:
	var east := width*.5
	var south := depth*.5
	# Streets and quarters form the medium-range silhouette. Houses, flowers
	# and free-roaming animals are rendered by the metre-scale city scene.
	quad(Vector3(-east,.65,-south),Vector3(east,.65,-south),Vector3(east,.65,south),Vector3(-east,.65,south),STREET)
	var cols := 2 + rank
	var rows := rank
	var cell := Vector2(width/cols,depth/rows)
	for row in rows:
		for col in cols:
			var center := Vector3(-east+(col+.5)*cell.x,1.1,-south+(row+.5)*cell.y)
			var tint := Color("#837864").lerp(Color("#625e52"),rng.randf())
			var hw := cell.x*.45
			var hd := cell.y*.44
			quad(center+Vector3(-hw,0,-hd),center+Vector3(hw,0,-hd),center+Vector3(hw,0,hd),center+Vector3(-hw,0,hd),tint)
			hall(center, rng.randf_range(16.,32.),rng.randf_range(9.,16.),rng.randf_range(3.,6.))
	for sign_x in [-1,1]:
		shape_box(Vector3(sign_x*east,0,0),12.,depth,8.,RAMPART)
	for sign_z in [-1,1]:
		for sign_x in [-1,1]:
			shape_box(Vector3(sign_x*(east*.5+4.),0,sign_z*south),east-8.,12.,8.,RAMPART)
		hall(Vector3(0,8.,sign_z*south),30.,15.,5.)
	hall(Vector3(0,1.,-south*.43),14.*rank,5.*rank,2.*rank)
	if rank == Places.Rank.CAPITAL:
		for side in [-1.,1.]:
			hall(Vector3(side*85.,1.,-south*.43+44.),54.,21.,10.)
