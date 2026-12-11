extends Node3D

# Local metres: typical broadleaf 7–12 m, conifers 9–16 m, verge grasses
# 12–50 cm. The national map has its own symbols and level of detail.
const Region = preload("res://atlas/region_woodland.gd")
const Botany=preload("res://atlas/botany.gd")
const Builder=preload("res://atlas/local_mesh_builder.gd")
const Wildlife=preload("res://atlas/local_wildlife.gd")
const TILE_METRES=68.0
var rng:=RandomNumberGenerator.new()
var wildlife
var town := ""
var field_plants = preload("res://atlas/field_observations.gd").new()
const GateStories = preload("res://atlas/gate_tree_stories.gd")
var gate_tree_index := -1
var gate_tree_species := ""
const TREE_NAMES := ["阔叶树","阔叶树","松树","松树","柳树","柳树","樟树","榕树"]
var evergreen_leaf := ShaderMaterial.new()
var canopy:=ShaderMaterial.new()
var needles:=ShaderMaterial.new()
var deciduous_crowns:Node3D
var meadow:=ShaderMaterial.new()
var willow_leaf:=ShaderMaterial.new()
var granite:=ShaderMaterial.new()
var settlement_bounds:=Rect2()

func allowed(x:float,z:float,margin:float)->bool:
	if settlement_bounds.has_area() and settlement_bounds.grow(margin).has_point(Vector2(x,z)): return false
	if absf(x)<65.0+margin and absf(z)<50.0+margin: return false
	if absf(x)<6.0+margin: return false
	return x*x+z*z<340.*340.

func place(at:Vector3,size:Vector3,angle:float)->Transform3D:
	return Transform3D(Basis(Vector3.UP,angle).scaled_local(size),at)

func material(color:Color)->StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=.94
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m

func scatter(mesh:Mesh,mat:Material,instances:Array,begin:float,end:float,shadow:bool,parent:Node3D=self)->void:
	var tiles={}
	for pose in instances:
		var cell=Vector2i(floori(pose.origin.x/TILE_METRES),floori(pose.origin.z/TILE_METRES))
		if not tiles.has(cell): tiles[cell]=[]
		tiles[cell].append(pose)
	for cell in tiles:
		var transforms:Array=tiles[cell]
		var group=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=mesh
		mm.instance_count=transforms.size()
		for i in transforms.size(): mm.set_instance_transform(i,transforms[i])
		group.multimesh=mm
		group.material_override=mat
		group.visibility_range_begin=begin
		group.visibility_range_end=end
		group.visibility_range_end_margin=5.
		if not shadow: group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(group)

# A bent limb is sampled along a quadratic curve. Its side shoots attach to
# positions on this same curve so the bare crown stays connected in winter.
func willow_limb(b,root:Vector3,bend:Vector3,tip:Vector3,r0:float,r1:float,steps:int,sides:int)->void:
	var points:Array[Vector3]=[]
	var widths:Array[float]=[]
	for j in steps+1:
		var t:=float(j)/steps
		points.append(root.lerp(bend,t).lerp(bend.lerp(tip,t),t))
		widths.append(lerpf(r0,r1,t))
	willow_stem(b,points,widths,sides)

# Adjacent sections use the same ring at a bend. This also keeps the bark
# closed on a leaning trunk when it changes direction.
func willow_stem(b,points:Array,widths:Array,sides:int)->void:
	var normals:=PackedVector3Array()
	var vertices:=PackedVector3Array()
	var side:=Vector3.ZERO
	for j in points.size():
		var tangent:Vector3=(points[mini(j+1,points.size()-1)]-points[maxi(j-1,0)]).normalized()
		side=b.ring(tangent).x if j==0 else side.slide(tangent).normalized()
		var across:=side.cross(tangent)
		for i in sides:
			var angle:=TAU*i/sides
			var normal:=side*cos(angle)+across*sin(angle)
			normals.append(normal)
			vertices.append(points[j]+normal*widths[j])
	for j in range(points.size()-1):
		for i in sides:
			var a:=j*sides+i
			var c:=j*sides+(i+1)%sides
			for v in [a,c,c+sides,a,c+sides,a+sides]:
				b.bark.set_normal(normals[v])
				b.bark.add_vertex(vertices[v])

func willow(seed_value:int)->Array:
	var b:=Botany.new()
	var gen:=RandomNumberGenerator.new()
	gen.seed=seed_value
	b.bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean:=Vector3(gen.randf_range(.11,.26),0,gen.randf_range(-.18,.18))
	var crown_bias:=lean.normalized()*gen.randf_range(.12,.25)
	var spine:=[Vector3.DOWN*.024,Vector3.UP*.24-lean*.18,Vector3.UP*.47+lean*.18,
		Vector3.UP*.70+lean*.67,Vector3.UP*.92+lean*.76,Vector3.UP*1.13+lean*1.27]
	var radii:=[.063,.052,.044,.034,.020,.008]
	b.bark.set_color(Color.BLACK)
	willow_stem(b,spine,radii,7)
	var azimuth:=gen.randf()*TAU
	for i in 7:
		# Heavy limbs begin low; finer upper limbs lean into the open crown.
		var height:=clampf(.48+i*.67+gen.randf_range(-.29,.29),.26,4.86)
		var segment:=floori(height)
		var start:Vector3=spine[segment].lerp(spine[segment+1],height-segment)
		azimuth+=gen.randf_range(1.68,3.23)
		var out:=Vector3(cos(azimuth),0,sin(azimuth))
		var side:=Vector3(-out.z,0,out.x)
		var reach:=gen.randf_range(.30,.61)*(1.-.09*segment)
		var rise:=gen.randf_range(.23,.45)*(1.-.08*segment)
		var bend:=start+out*reach*.22+side*gen.randf_range(-.14,.14)+Vector3.UP*rise
		var shoulder:=start+out*reach+crown_bias+Vector3.UP*(rise+gen.randf_range(-.11,.10))
		b.bark.set_color(Color(.15,.15,.15))
		willow_limb(b,start,bend,shoulder,.031-.0035*segment,.007,4,5)
		var forks:=gen.randi_range(3,5)
		for j in forks:
			var at:=(j+gen.randf_range(.40,.92))/forks
			var crotch:=start.lerp(bend,at).lerp(bend.lerp(shoulder,at),at)
			var fan:=gen.randf_range(.12,.31)*(-1. if j%2 else 1.)
			var forward:=out*gen.randf_range(.09,.22)+side*fan
			var arc:=crotch+forward*.37+Vector3.UP*gen.randf_range(.14,.25)
			var tip:=crotch+forward+Vector3.UP*gen.randf_range(.03,.19)
			b.bark.set_color(Color(.40,.40,.40))
			willow_limb(b,crotch,arc,tip,.011,.003,3,4)
			var sprays:=gen.randi_range(2,4)
			for k in sprays:
				var u:=(k+gen.randf_range(.40,.90))/sprays
				var base:=crotch.lerp(arc,u).lerp(arc.lerp(tip,u),u)
				var spread:=side*gen.randf_range(-.105,.105)+out*gen.randf_range(.06,.17)
				var length:=gen.randf_range(.14,.47)*(1.+.12*u)
				var hook:=base+spread+Vector3.UP*gen.randf_range(.035,.115)
				var tail:=base+spread*1.35-Vector3.UP*length
				b.bark.set_color(Color(.85,.85,.85))
				willow_limb(b,base,hook,tail,.0037,.0011,4,3)
				var mid:=base.lerp(hook,.48).lerp(hook.lerp(tail,.48),.48)
				var spur:=mid+spread*.29+side*gen.randf_range(-.05,.05)-Vector3.UP*length*.43
				b.branch(mid,spur,.0024,.00085,3)
				b.sprig((mid+tail)*.5,side*.084,(mid-tail)*.60,Vector2.ZERO,gen.randf_range(.79,1.))
				b.sprig(base.lerp(mid,.58),side*.084,(Vector3.UP-out*.38)*.109,Vector2.ZERO,.94)
	return [b.bark.commit(),b.foliage.commit()]

func vegetation(land=null)->void:
	deciduous_crowns=Node3D.new()
	add_child(deciduous_crowns)
	canopy.shader=preload("res://atlas/local_leaves.gdshader")
	canopy.set_shader_parameter("sprigs",preload("res://atlas/foliage_sprigs.png"))
	canopy.set_shader_parameter("broadleaf",preload("res://atlas/surfaces/oak_leaves.png"))
	canopy.set_shader_parameter("needles",preload("res://atlas/surfaces/spruce_bough.png"))
	evergreen_leaf = canopy.duplicate()
	evergreen_leaf.set_shader_parameter("season_tint", Color("#386d50"))
	needles=canopy.duplicate()
	needles.set_shader_parameter("season_tint",Color("#44674f"))
	willow_leaf=canopy.duplicate()
	willow_leaf.set_shader_parameter("sprigs",preload("res://atlas/willow_spray.png"))
	willow_leaf.set_shader_parameter("willow",true)
	willow_leaf.set_shader_parameter("season_tint",Color("#799756"))
	var bark=ShaderMaterial.new()
	bark.shader=preload("res://atlas/local_bark.gdshader")
	var willow_bark:ShaderMaterial=bark.duplicate()
	willow_bark.set_shader_parameter("willow",true)
	var locations=[[],[],[],[],[],[],[],[]]
	# Irregular wooded belts surround open pastures. Clusters taper at their edges.
	for i in 125:
		var cx=rng.randf_range(-295,295)
		var cz=rng.randf_range(-260,310)
		if not allowed(cx,cz,5.): continue
		var species := Region.grove(town, rng)
		for j in rng.randi_range(4,10):
			var x=cx+rng.randfn(0.,10.)
			var z=cz+rng.randfn(0.,9.)
			if not allowed(x,z,5.): continue
			if absf(x)<24. and z>48. and z<91.: continue
			add_tree(locations,species,Vector3(x,0,z))
	# Mature roadside elms and willows create a frame without blocking the gate view.
	var gates := [Vector3(-14.,0,56.),Vector3(17.4,0,62.),Vector3(-22.,0,71.),Vector3(26.,0,68.),Vector3(-15.,0,93.),Vector3(23.,0,104.)]
	for i in gates.size():
		var variety := Region.gate(town, i)
		var index := add_tree(locations, variety, gates[i])
		if i == GateStories.SLOTS.get(town,-1):
			gate_tree_index = index
			gate_tree_species = TREE_NAMES[variety]
	if land!=null:
		var saved_state:=rng.state
		for bank_side in [-1.,1.]:
			for i in 20:
				var z:=rng.randf_range(-290.,185.)
				if absf(z+65.)<12.: continue
				var x:float=land.river_x(z)+bank_side*rng.randf_range(32.,44.)
				add_tree(locations,rng.randi_range(4,5),Vector3(x,land.height_at(x,z),z))
		rng.state=saved_state
	for variety in locations.size():
		if locations[variety].is_empty():
			continue
		var conifer := variety in [2,3]
		var willow_form := variety in [4,5]
		var evergreen := variety >= 6
		var mesh: Array
		var distant: Mesh
		if evergreen:
			mesh = Botany.new().evergreen_tree(variety == 7, 971 + variety)
			distant = Botany.new().distant_evergreen(variety == 7)
		else:
			mesh = willow(971+variety) if willow_form else Botany.new().tree(conifer,613+variety*101)
			distant = Botany.new().distant_tree(conifer)
		var parent:Node3D=self if conifer or evergreen else deciduous_crowns
		var leaves:ShaderMaterial = evergreen_leaf if evergreen else (needles if conifer else (willow_leaf if willow_form else canopy))
		scatter(mesh[0],willow_bark if willow_form else bark,locations[variety],0.,335. if conifer else 170.,true)
		if not conifer:
			scatter(Botany.new().distant_boughs(willow_form),bark,locations[variety],170.,0.,false)
		scatter(mesh[1],leaves,locations[variety],0.,170.,true,parent)
		scatter(distant,leaves,locations[variety],170.,0.,false,parent)

func add_tree(locations:Array,variety:int,point:Vector3)->int:
	# Geometry units differ by species. Scale to the target trunk and crown height.
	var height=rng.randf_range(8.,15.) if variety in [2,3] else rng.randf_range(6.5,11.6)
	var native_height=1.68 if variety in [2,3] else (1.34 if variety in [4,5,7] else 1.53)
	var size=height/native_height
	locations[variety].append(place(point,Vector3(size*rng.randf_range(.90,1.10),size,size),rng.randf()*TAU))

	return field_plants.add_plant(TREE_NAMES[variety], point)

func tuft(with_blossoms:bool,seed_value:int)->ArrayMesh:
	var b=Builder.new()
	var local_rng=RandomNumberGenerator.new()
	local_rng.seed=seed_value
	for i in 24:
		var a=local_rng.randf()*TAU
		var side=Vector3(cos(a),0,sin(a))
		var bend=Vector3(-side.z,0,side.x)
		var foot=Vector3(local_rng.randfn(0.,.19),0,local_rng.randfn(0.,.19))
		var h=local_rng.randf_range(.14,.48)
		var width=local_rng.randf_range(.007,.018)
		var mid=foot+Vector3.UP*h*.65+bend*h*.12
		var tip=foot+Vector3.UP*h+bend*h*.47
		var tint=Color("#65783b").lerp(Color("#a69350"),local_rng.randf()*.62)
		b.tri(foot-side*width,mid-side*width*.68,foot+side*width,tint.darkened(.20))
		b.tri(foot+side*width,mid-side*width*.68,mid+side*width*.68,tint)
		b.tri(mid-side*width*.68,tip,mid+side*width*.68,tint.lightened(.1))
	if with_blossoms:
		for j in 5:
			var foot=Vector3(local_rng.randfn(0.,.15),0,local_rng.randfn(0.,.15))
			var top=foot+Vector3(.045,local_rng.randf_range(.26,.54),-.025)
			b.tube(foot,top,.003,.002,Color("#677245"),4)
			var petal=Color("#e3b1a3") if j%3 else Color("#efe0ac")
			for i in 5:
				var theta=i*TAU/5.
				var out=Vector3(cos(theta),.24,sin(theta))
				var side=Vector3(-out.z,0,out.x)
				var tip=top+out*.025
				b.tri(top,tip-side*.009,tip+side*.009,petal)
			b.ellipsoid(top+Vector3.UP*.003,Vector3(.008,.006,.008),Color("#c7a24c"),6)
	return b.finish()

func meadow_and_stone(land=null)->void:
	var rocks=[[],[],[]]
	var plants=[[],[],[]]
	for i in 1060:
		var cx=rng.randf_range(-97,97)
		var cz=rng.randf_range(-100,170)
		if not allowed(cx,cz,1.): continue
		var variety=rng.randi_range(0,2)
		for j in rng.randi_range(4,13):
			var x=cx+rng.randfn(0,1.5)
			var z=cz+rng.randfn(0,1.3)
			if allowed(x,z,.45):
				var size=rng.randf_range(.55,1.30)
				plants[variety].append(place(Vector3(x,0,z),Vector3.ONE*size,rng.randf()*TAU))
	# Shoulder stones are below knee height. Large boulders live out in the woods.
	for i in 480:
		var x=rng.randf_range(-270,270)
		var z=rng.randf_range(-245,290)
		if not allowed(x,z,2.): continue
		for j in rng.randi_range(2,7):
			var f=Vector3(x+rng.randfn(0.,1.5),-.012,z+rng.randfn(0.,1.1))
			if not allowed(f.x,f.z,.7): continue
			var size=rng.randf_range(.13,1.05) if j else rng.randf_range(.8,2.2)
			rocks[i%3].append(place(f,Vector3(size, size*rng.randf_range(.75,1.20),size),rng.randf()*TAU))
	for i in 220:
		var side=1 if i%2 else -1
		var x=side*rng.randf_range(7.,13.)
		var z=rng.randf_range(50.4,100.)
		var size=rng.randf_range(.55,1.20)
		plants[i%3].append(place(Vector3(x,0,z),Vector3.ONE*size,rng.randf()*TAU))
		if i%8==0: rocks[i%3].append(place(Vector3(x,0,z),Vector3.ONE*rng.randf_range(.15,.85),rng.randf()*TAU))
	meadow.shader=preload("res://atlas/local_grass.gdshader")
	if land!=null:
		var sedges:Array=[]
		for i in 155:
			var patch_z:=rng.randf_range(-215.,115.)
			var side:float=-1. if i%2 else 1.
			var bank_width:=rng.randf_range(28.,36.)
			for j in 12:
				var z:=patch_z+rng.randfn(0.,2.4)
				if absf(z+65.)<5.: continue
				var x:float=land.river_x(z)+side*(bank_width+rng.randfn(0.,1.15))
				var point:=Vector3(x,land.height_at(x,z),z)
				var scale_value:=rng.randf_range(1.3,2.3)
				sedges.append(place(point,Vector3(scale_value,scale_value*1.35,scale_value),rng.randf()*TAU))
		scatter(tuft(false,831),meadow,sedges,0.,155.,false)
	granite=ShaderMaterial.new()
	granite.shader=preload("res://atlas/local_rock.gdshader")
	for i in 3:
		field_plants.add_plant_batch("野花" if i == 2 else "野草", plants[i])
		scatter(tuft(i==2,1721+i*55),meadow,plants[i],0.,70.,false)
		scatter(Botany.new().rock(935+i),granite,rocks[i],0.,190.,true)

func build(seed_value:int, town_or_land:Variant="", land=null)->void:
	if town_or_land is String:
		town = town_or_land
	else:
		land = town_or_land
		town = ""
	field_plants.plants.clear()
	gate_tree_index = -1
	gate_tree_species = ""
	for old in get_children():
		remove_child(old)
		old.queue_free()
	rng.seed=seed_value
	settlement_bounds=land.city_bounds if land!=null else Rect2()
	vegetation(land)
	meadow_and_stone(land)
	wildlife=Wildlife.new()
	add_child(wildlife)
	wildlife.build(seed_value+229)
	animate(0.,0.)

func animate(elapsed:float,dt:float,observer:Vector3 = Vector3.INF)->void:
	if wildlife: wildlife.animate(elapsed,dt,observer)



func set_wind(direction:Vector2) -> void:
	for material in [canopy,willow_leaf,needles,meadow]:
		material.set_shader_parameter("weather_wind",direction)

func set_climate(season:int, weather:Dictionary)->void:
	var seasons=[Color("#6e8c4e"),Color("#557346"),Color("#b4904c"),Color("#746f5d")]
	var tint:Color=seasons[clampi(season,0,3)]
	if weather.has("term_index"):
		tint=tint.lerp(Color(preload("res://atlas/almanac.gd").GRASS[weather.term_index]),0.48)
	var snow=clampf(weather.get("snow",0.),0.,1.)
	var damp=clampf(weather.get("wetness",0.),0.,1.)
	deciduous_crowns.visible=season!=3
	for leaf in [canopy,willow_leaf]:
		leaf.set_shader_parameter("season_tint",tint)
	for leaf in [canopy,willow_leaf,needles,evergreen_leaf]:
		leaf.set_shader_parameter("snow",snow)
		leaf.set_shader_parameter("damp",damp)
	meadow.set_shader_parameter("snow",snow)
	meadow.set_shader_parameter("dormancy",preload("res://atlas/seasonal_climate.gd").GRASS_DORMANCY[season])
	meadow.set_shader_parameter("blade_water",float(weather.get("blade_water",0.)))
	granite.set_shader_parameter("snow",snow)
	granite.set_shader_parameter("damp",damp)


